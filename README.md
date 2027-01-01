# 🏗️ Lab Infrastructure Système & Réseau — `corp.lab`

![Windows Server 2025](https://img.shields.io/badge/Windows_Server-2025-0078D6?style=flat-square&logo=windows)
![Debian 12](https://img.shields.io/badge/Debian-12.9-A81D33?style=flat-square&logo=debian)
![VyOS](https://img.shields.io/badge/Router-VyOS-FF6600?style=flat-square)
![GLPI 12](https://img.shields.io/badge/ITSM-GLPI_12.0.3-2C3E50?style=flat-square)
![FreePBX 17](https://img.shields.io/badge/VoIP-FreePBX_17_/_Asterisk_22-27AE60?style=flat-square)
![MicroSIP](https://img.shields.io/badge/Softphone-MicroSIP_PJSIP-009688?style=flat-square)
![PowerShell](https://img.shields.io/badge/Automation-PowerShell-5391FE?style=flat-square&logo=powershell)

Ce dépôt regroupe l'architecture, les scripts d'automatisation et les guides techniques détaillés d'une infrastructure d'entreprise virtualisée sous **VMware Workstation**.

L'objectif de ce projet est de déployer un environnement complet et sécurisé intégrant le routage inter-réseaux, la gestion centralisée des identités (**Active Directory**), le provisionnement automatisé (**PowerShell**), une solution ITSM (**GLPI 12**) ainsi qu'une infrastructure de téléphonie IP (**FreePBX 17 / Asterisk 22** et clients **MicroSIP**) sur **Linux Debian 12**.

---

## 🗺️ Architecture du Lab

L'infrastructure repose sur un segment réseau interne isolé (`VMnet1` — `192.168.50.0/24`) interconnecté à Internet via un routeur virtuel **VyOS**.

```text
                       [ Internet / Réseau Hôte ]
                                   │
                            (DHCP - eth0 WAN)
                           ┌───────┴───────┐
                           │     VyOS      │
                           │  192.168.50.1 │
                           └───────┬───────┘
                            (eth1 LAN - NAT)
                                   │
      ┌────────────────────────────┼────────────────────────────┐
      │                    Réseau VMnet1                        │
      │                  (192.168.50.0/24)                      │
      ▼                            ▼                            ▼
┌─────────────────────┐  ┌─────────────────────┐  ┌─────────────────────┐
│   dc01.corp.lab     │  │  vm-glpi.corp.lab   │  │  vm-voip.corp.lab   │
│  (192.168.50.10)    │  │  (192.168.50.20)    │  │  (192.168.50.30)    │
│                     │  │                     │  │                     │
│ • Win Server 2025   │  │ • Debian 12.9       │  │ • Debian 12.9       │
│ • AD DS / DNS / DHCP│  │ • Apache2 / MariaDB │  │ • FreePBX 17        │
│ • AD CS (PKI)       │  │ • PHP 8.3 / GLPI 12 │  │ • Asterisk 22.12.0  │
│ • MicroSIP (101)    │  │ • SSSD / Kerberos   │  │ • PJSIP (101, 102)  │
└─────────────────────┘  └─────────────────────┘  └─────────────────────┘
         ▲                          ▲                        ▲
         └────── LDAPS / SSSD ──────┘                        │
         ├────────────── Résolution DNS (A) ─────────────────┤
         └────────────── SIP / RTP (UDP 5060) ───────────────┘
```

### Inventaire des machines virtuelles

| Machine | OS / Rôle | Interfaces & IP | Services clés |
| :--- | :--- | :--- | :--- |
| **VyOS** | Routeur / Passerelle | `eth0` (WAN DHCP)<br>`eth1` (`192.168.50.1/24`) | Routage, NAT Masquerade, SSH |
| **dc01** | Windows Server 2025 | `LAN` (`192.168.50.10/24`) | Contrôleur de domaine (`corp.lab`), DNS, AD CS (PKI interne), client **MicroSIP** (extension `101`) |
| **vm-glpi** | Debian 12.9.0 | `ens33` (`192.168.50.20/24`) | GLPI 12.0.3, Apache2, PHP 8.3, MariaDB, `realmd` / `sssd` |
| **vm-voip** | Debian 12.9.0 | `ens33` (`192.168.50.30/24`) | IPBX FreePBX 17, Asterisk 22.12.0, PJSIP (`101`, `102`), Fail2Ban, `sngrep`, `chrony` |

---

## 📂 Structure du dépôt

```text
├── docs/                                                                   # Documentation technique & Retours d'expérience (PDF)
│   ├── 01_Guide_Installation_Configuration_VyOS.pdf                        # Déploiement routeur, NAT Masquerade et intégration DHCP/DNS
│   ├── 02_Guide_Diagnostic_Reseau_ARP_VyOS.pdf                             # Méthodologie de dépannage réseau (conflit cache ARP)
│   ├── 03_Guide_Integration_AD_Debian12_vm-glpi.pdf                        # Jonction domaine via realmd, SSSD, Kerberos et Chrony
│   ├── 04_Guide_Installation_Securisee_GLPI_12.pdf                         # Déploiement LAMP, PHP 8.3 et durcissement des répertoires
│   ├── 05_Guide_Integration_AD_LDAPS_SSH_GLPI.pdf                          # Chiffrement LDAPS (AD CS), import LDAP et SSH AD
│   └── 06_Technique_Déploiement_Dépannage_VoIP_FreePBX 17_Asterisk 22.pdf  # Déploiement IPBX FreePBX 17 / Asterisk 22, PJSIP, MicroSIP & dépannage
├── scripts/
│   ├── Deploy-CorpAD.ps1                                                   # Script idempotent de création d'OU, groupes et utilisateurs AD
│   └── employes_corp.csv                                                   # Jeu de données RH pour le provisionnement automatisé
├── .gitignore
└── README.md
```

---

## 🚀 Fonctionnalités & Compétences mises en œuvre

### 1. Réseau & Routage (`VyOS`)
* Déploiement persistant sur disque (`install image`) et configuration clavier FR.
* Configuration d'une passerelle NAT (`masquerade`) pour isoler le lab tout en maintenant l'accès aux dépôts Internet.
* Résolution d'un conflit de passerelle virtuelle VMware par analyse de la table de routage et purge du cache ARP (`ip neigh flush`).

### 2. Identités & Automatisation (`Windows Server 2025` & `PowerShell`)
* Déploiement de la forêt/domaine **`corp.lab`**.
* **Automatisation du provisionnement (`Deploy-CorpAD.ps1`) :**
  * Création de l'arborescence d'Unités d'Organisation (`OU=Corp` -> `Utilisateurs`, `Postes`, `Groupes`) avec protection contre la suppression accidentelle.
  * Création des groupes de sécurité globaux par métier (`GG_Direction`, `GG_Administration`, `GG_Techniciens`, `GG_Alternants`).
  * Importation en masse des collaborateurs depuis `employes_corp.csv` et affectation automatique aux groupes.
* Déploiement d'une Autorité de Certification interne (**AD CS**) pour signer les certificats LDAPS.

### 3. Intégration Linux & Authentification Centralisée (`Debian 12`)
* Synchronisation horaire stricte avec le contrôleur de domaine via **Chrony** (prérequis Kerberos).
* Jonction de la machine `vm-glpi` au domaine AD via **`realmd`**, **`adcli`** et **`SSSD`**.
* Contrôle d'accès SSH restreint aux groupes d'administration AD (`realm permit`) et création dynamique des répertoires personnels (`pam_mkhomedir`).

### 4. Déploiement & Durcissement ITSM (`GLPI 12.0.3`)
* Mise à niveau de la pile PHP vers **PHP 8.3** via le dépôt officiel Sury et activation des extensions requises (`ldap`, `bcmath`, `intl`, `gd`, `apcu`).
* **Durcissement (Hardening) de l'installation :**
  * Isolation de la racine web Apache sur `/var/www/glpi/public`.
  * Externalisation des fichiers sensibles hors de l'arborescence web (`/etc/glpi` et `/var/lib/glpi`).
  * Suppression du répertoire `/var/www/glpi/install` et sécurisation des cookies de session (`HttpOnly`).
* **Interconnexion sécurisée avec Active Directory :**
  * Intégration du certificat racine `corp-ca.crt` dans le magasin de confiance Linux et configuration d'OpenLDAP (`TLS_REQCERT demand`).
  * Authentification chiffrée (**LDAPS / StartTLS**) via un compte de service dédié (`ldap@corp.lab`) avec filtrage des comptes actifs uniquement (`userAccountControl`).

### 5. Téléphonie sur IP / VoIP (`FreePBX 17`, `Asterisk 22` & `MicroSIP`)
* Déploiement d'un serveur IPBX dédié (`vm-voip` — `192.168.50.30/24`) isolé du domaine AD par bonne pratique de résilience, référencé dans le DNS interne (`voip.corp.lab`).
* Configuration IPv4 statique persistante sur Debian 12 (`auto ens33`), synchronisation NTP via `chrony` et installation des outils d'analyse SIP (`sngrep`).
* Déploiement automatisé d'**Asterisk 22.12.0** et **FreePBX 17** via le script officiel Sangoma (`sng_freepbx_debian_install.sh`).
* Création et validation des extensions **PJSIP** (`101` et `102`) sur le port UDP `5060`.
* Installation et enregistrement du client softphone **MicroSIP** (extension `101` enregistrée en ligne sur `dc01`), ainsi que sécurisation du sous-réseau interne `192.168.50.0/24` dans **Fail2Ban** (`ignoreip`).

---

## 🛠️ Utilisation rapide du script de provisionnement AD

Sur le contrôleur de domaine `dc01.corp.lab`, ouvrir une console PowerShell en tant qu'Administrateur :

```powershell
Set-Location C:\scripts
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope Process
.\Deploy-CorpAD.ps1 -CsvPath ".\employes_corp.csv"
```

> **Note de sécurité :** Avant de publier ou déployer ce script dans un environnement partagé ou réel, remplacez le mot de passe par défaut défini dans `$DefaultPassword` par une saisie sécurisée (`Read-Host -AsSecureString`) ou un secret géré hors du dépôt.

---

## 🔍 Retours d'expérience & Dépannage (Troubleshooting)

Chaque guide PDF documente les incidents réels rencontrés lors de la construction du lab ainsi que la démarche de diagnostic associée :
* **Coupure Internet isolée sur Debian :** Conflit d'adresse MAC sur `192.168.50.1` entre l'interface virtuelle VMware et l'interface LAN de VyOS.
* **Erreur de téléchargement GitHub (`wget`) :** Résolution DNS défaillante sur la redirection CDN contournée via `curl --resolve`.
* **Incompatibilité PHP & QR Codes GLPI 12 :** Passage de PHP 8.2 à PHP 8.3 et ajout de l'extension `php8.3-bcmath`.
* **Échec du Bind LDAPS (`Can't contact LDAP server -1`) :** Résolution des conflits entre le port `636` (LDAPS natif) et l'option StartTLS, et alignement du `CN` du compte de service.
* **Déploiement & Configuration VoIP (`vm-voip` & `MicroSIP`) :**
  * Validation du dépôt officiel Sangoma (`FreePBX/sng_freepbx_debian_install`) et résolution DNS sur `deb.freepbx.org`.
  * Restauration de l'IPv4 `192.168.50.30/24` sur `ens33` et pérennisation via `auto ens33` dans `/etc/network/interfaces`.
  * Débannissement de `192.168.50.10` dans la prison `fail2ban-SIP` (`icmp-port-unreachable`) et ajout de `192.168.50.0/24` dans `ignoreip` de `/etc/fail2ban/jail.local`.
  * Synchronisation du *Secret* PJSIP et validation de l'enregistrement en ligne du poste `101` dans MicroSIP.

---

## 👤 Auteur

Projet réalisé dans le cadre d'un laboratoire d'administration systèmes, réseaux et sécurité.