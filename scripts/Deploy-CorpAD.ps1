<#
.SYNOPSIS
    Provisionnement de la structure Active Directory pour l'ESN Corp (domaine corp.lab).
.DESCRIPTION
    Ce script cree :
    - L'Unite d'Organisation racine 'Corp'
    - Les sous-OU 'Utilisateurs', 'Postes' et 'Groupes' dans 'Corp'
    - Les groupes de securite globaux par service (Direction, Administration, Techniciens, Alternants)
    - Les 8 comptes utilisateurs a partir du fichier 'employes_corp.csv' avec un mot de passe fixe pour le lab.
.PARAMETER CsvPath
    Chemin vers le fichier CSV contenant la liste des 8 employes.
.EXAMPLE
    .\Deploy-CorpAD-v2.ps1 -CsvPath ".\employes_corp.csv"
.NOTES
    Auteur  : Administrateur Systeme (Lab VMware corp.lab)
    Prerequis : Executer en tant qu'Administrateur sur le controleur de domaine AD01.
#>

[CmdletBinding()]
param (
    [Parameter(Mandatory = $false)]
    [string]$CsvPath = "$PSScriptRoot\employes_corp.csv"
)

# Arret en cas d'erreur critique et import du module Active Directory
$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

# --- 1. CONFIGURATION DE BASE ---
$DomainDN = (Get-ADDomain).DistinguishedName
$RootOUName = "Corp"
$RootOUDN = "OU=$RootOUName,$DomainDN"
$DefaultPassword = ConvertTo-SecureString "azerty1*" -AsPlainText -Force

Write-Host "=== Demarrage du deploiement Active Directory pour corp.lab ===" -ForegroundColor Cyan

# --- 2. CREATION DE L'ARBORESCENCE DES UNITES D'ORGANISATION (OU) ---
$SubOUs = @("Utilisateurs", "Postes", "Groupes")

try {
    # Creation de l'OU racine 'Corp' si elle n'existe pas
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$RootOUName'" -SearchBase $DomainDN -ErrorAction SilentlyContinue)) {
        New-ADOrganizationalUnit -Name $RootOUName -Path $DomainDN -ProtectedFromAccidentalDeletion $true
        Write-Host "[OK] OU racine creee : $RootOUDN" -ForegroundColor Green
    }
    else {
        Write-Host "[INFO] L'OU racine existe deja : $RootOUDN" -ForegroundColor Yellow
    }

    # Creation des sous-OU 'Utilisateurs', 'Postes' et 'Groupes' dans 'Corp'
    foreach ($SubOU in $SubOUs) {
        $TargetDN = "OU=$SubOU,$RootOUDN"
        if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$SubOU'" -SearchBase $RootOUDN -ErrorAction SilentlyContinue)) {
            New-ADOrganizationalUnit -Name $SubOU -Path $RootOUDN -ProtectedFromAccidentalDeletion $true
            Write-Host "[OK] Sous-OU creee : $TargetDN" -ForegroundColor Green
        }
        else {
            Write-Host "[INFO] La sous-OU existe deja : $TargetDN" -ForegroundColor Yellow
        }
    }
}
catch {
    Write-Error "Erreur lors de la creation des OU : $_"
    exit 1
}

$UsersOUDN = "OU=Utilisateurs,$RootOUDN"
$GroupsOUDN = "OU=Groupes,$RootOUDN"

# --- 3. CREATION DES GROUPES DE SECURITE ---
$SecurityGroups = @(
    @{ Name = "GG_Direction";      Description = "Groupe de securite - Direction ESN Corp" },
    @{ Name = "GG_Administration"; Description = "Groupe de securite - Administration et RH" },
    @{ Name = "GG_Techniciens";    Description = "Groupe de securite - Equipe Technique et Consultants" },
    @{ Name = "GG_Alternants";     Description = "Groupe de securite - Alternants et Stagiaires" }
)

foreach ($Group in $SecurityGroups) {
    try {
        if (-not (Get-ADGroup -Filter "Name -eq '$($Group.Name)'" -ErrorAction SilentlyContinue)) {
            New-ADGroup -Name $Group.Name `
                        -SamAccountName $Group.Name `
                        -GroupCategory Security `
                        -GroupScope Global `
                        -Path $GroupsOUDN `
                        -Description $Group.Description
            Write-Host "[OK] Groupe cree : $($Group.Name)" -ForegroundColor Green
        }
        else {
            Write-Host "[INFO] Le groupe existe deja : $($Group.Name)" -ForegroundColor Yellow
        }
    }
    catch {
        Write-Warning "Impossible de creer le groupe $($Group.Name) : $_"
    }
}

# --- 4. IMPORTATION ET CREATION DES 8 EMPLOYES ---
if (-not (Test-Path -Path $CsvPath)) {
    Write-Error "Fichier CSV introuvable a l'emplacement : $CsvPath"
    exit 1
}

$Employes = Import-Csv -Path $CsvPath -Delimiter ";" -Encoding UTF8
$DnsRoot = (Get-ADDomain).DNSRoot

foreach ($Emp in $Employes) {
    $SamAccount = $Emp.Login.Trim()
    $UPN = "$SamAccount@$DnsRoot"
    $DisplayName = "$($Emp.Prenom.Trim()) $($Emp.Nom.Trim())"

    try {
        if (-not (Get-ADUser -Filter "SamAccountName -eq '$SamAccount'" -ErrorAction SilentlyContinue)) {
            New-ADUser -Name $DisplayName `
                       -GivenName $Emp.Prenom.Trim() `
                       -Surname $Emp.Nom.Trim() `
                       -SamAccountName $SamAccount `
                       -UserPrincipalName $UPN `
                       -DisplayName $DisplayName `
                       -Title $Emp.Fonction.Trim() `
                       -Department $Emp.Departement.Trim() `
                       -Description $Emp.Description.Trim() `
                       -Path $UsersOUDN `
                       -AccountPassword $DefaultPassword `
                       -Enabled $true `
                       -ChangePasswordAtLogon $false

            Write-Host "[OK] Utilisateur cree : $DisplayName ($SamAccount)" -ForegroundColor Green
        }
        else {
            Write-Host "[INFO] L'utilisateur existe deja : $SamAccount" -ForegroundColor Yellow
        }

        # Ajout de l'utilisateur dans son groupe de securite
        if (-not [string]::IsNullOrWhiteSpace($Emp.Groupe_Securite)) {
            Add-ADGroupMember -Identity $Emp.Groupe_Securite.Trim() -Members $SamAccount -ErrorAction Stop
            Write-Host "     -> Ajoute au groupe $($Emp.Groupe_Securite.Trim())" -ForegroundColor DarkGray
        }
    }
    catch {
        Write-Warning "Erreur lors du traitement de $SamAccount : $_"
    }
}

Write-Host "=== Deploiement termine avec succes ! ===" -ForegroundColor Cyan
