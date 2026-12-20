# MaxUp — Déploiement Docker Compose

## Architecture retenue

MaxUp utilise une image applicative fusionnée et multi-stage : Angular 22 est compilé avec Node.js 24, puis l’API Node.js sert l’API et les ressources frontend statiques. PostgreSQL 17 reste un conteneur séparé, uniquement sur le réseau interne. Aucun port PostgreSQL ou applicatif n’est publié sur l’hôte ; Traefik atteint l’application par le réseau Docker.

Le Compose installé sur le VPS est strictement pull-only : il ne contient aucun bloc `build`. Le déploiement exige un digest SHA256 et ne peut utiliser que `ghcr.io/ginojm/maxup`.

Le VPS existant est Ubuntu 24.04 avec Docker, Docker Compose, Traefik `ginot-traefik`, Authelia, Restic, Netdata et Uptime Kuma. MaxUp ne réutilise aucun volume, secret ou réseau privé de StayCraft.

```text
/opt/projects/maxup/staging/
  compose.yml  .env  AUTO  AUTO.disabled
  backups/  deployment-logs/  releases/  secrets/  database/
/opt/projects/maxup/production/
  compose.yml  .env  AUTO  AUTO.disabled
  backups/  deployment-logs/  releases/  secrets/  database/
```

- Staging : réseau externe `ginot-proxy`, domaine `maxup.demo.ginot-solutions.fr`.
- Production : réseau externe dédié `maxup-production-proxy`, domaine à définir par l’administrateur.
- Mailpit existe uniquement dans le profil Staging et reste sur `maxup-internal`, sans route Traefik ni port public.

À chaque déploiement Staging, `maxup-deploy` démarre `mailpit` avec `--profile staging --wait --wait-timeout 120` avant l’application. En Production, le script refuse la présence du conteneur Mailpit et ne démarre jamais ce profil.

Vérification locale de l’envoi : après migration et démarrage du Staging, envoyer une requête `POST /api/inquiries`. L’API doit répondre `201`, puis `GET http://mailpit:8025/api/v1/messages` depuis le réseau Docker interne doit retourner `messages_count > 0`. Aucun port Mailpit n’est publié dans le Compose VPS.

- Les utilisateurs existants `maxup-staging-deploy` et `maxup-production-deploy` sont conservés et ne sont pas ajoutés au groupe `docker`.

## Installation initiale du VPS

Les commandes ci-dessous sont préparées mais ne sont pas exécutées par cet agent. Elles doivent être lancées par l’administrateur sur le VPS, depuis un checkout validé.

```bash
sudo bash deploy/vps/install.sh staging
sudo bash deploy/vps/install.sh production
```

Le script refuse l’installation si l’utilisateur de déploiement attendu n’existe pas. Il installe les fichiers Compose et les scripts en root, avec `.env` en `0600`, installe le sudoers restreint, vérifie le réseau staging et crée `maxup-production-proxy` puis y rattache `ginot-traefik`.

Pour rendre le rattachement Production persistant, ajouter aussi `maxup-production-proxy` à la configuration déclarative actuelle de Traefik avant tout recréation de `ginot-traefik`. Ne pas modifier les réseaux StayCraft.

Le fichier `.env` de chaque environnement doit être créé à partir de [staging.env.example](./deploy/env/staging.env.example) ou [production.env.example](./deploy/env/production.env.example), puis complété hors Git :

```bash
sudo install -o root -g root -m 600 deploy/env/staging.env.example /opt/projects/maxup/staging/.env
sudo install -o root -g root -m 600 deploy/env/production.env.example /opt/projects/maxup/production/.env
sudoedit /opt/projects/maxup/staging/.env
sudoedit /opt/projects/maxup/production/.env
# À exécuter une seule fois, uniquement si les fichiers n’existent pas déjà.
sudo sh -c '[ -e /opt/projects/maxup/staging/secrets/restic-password ] || (umask 077; openssl rand -hex 32 > /opt/projects/maxup/staging/secrets/restic-password)'
sudo sh -c '[ -e /opt/projects/maxup/production/secrets/restic-password ] || (umask 077; openssl rand -hex 32 > /opt/projects/maxup/production/secrets/restic-password)'
sudo chmod 600 /opt/projects/maxup/staging/secrets/restic-password /opt/projects/maxup/production/secrets/restic-password
```

Remplacer toutes les valeurs `REPLACE_*`. Les mots de passe PostgreSQL, le mot de passe Restic et les clés privées restent hors du dépôt.

Chaque environnement utilise deux identités PostgreSQL distinctes : `maxup_admin` pour les opérations d’administration et les sauvegardes, et `maxup_app` pour l’application et les migrations. `POSTGRES_ADMIN_PASSWORD` et `POSTGRES_APP_PASSWORD` doivent être uniques, non vides, différents et non par défaut. Les secrets Restic sont également séparés : `/opt/projects/maxup/staging/secrets/restic-password` et `/opt/projects/maxup/production/secrets/restic-password`, tous deux en mode `600`.

Le Staging utilise `SMTP_HOST=mailpit`, le port interne `1025`, `SMTP_SECURE=false` et un destinataire `INQUIRY_RECIPIENT`. La Production doit fournir son relais SMTP réel et ses variables `SMTP_USER`, `SMTP_PASSWORD`, `SMTP_FROM` et `INQUIRY_RECIPIENT` ; elle ne démarre jamais Mailpit.

Restic est appelé exclusivement via les wrappers root-only [maxup-staging-restic](./deploy/restic/maxup-staging-restic) et [maxup-production-restic](./deploy/restic/maxup-production-restic). Le wrapper Staging fixe le dépôt OVH `s3:https://s3.eu-west-par.io.cloud.ovh.net/ginot-maxup-staging-backups`, les options `s3.bucket-lookup=dns` et `s3.region=eu-west-par`, ainsi que les chemins d’identifiants et de mot de passe Staging. Le wrapper Production utilise `/etc/restic/maxup-production/repository`, sans valeur inventée dans Git. Les identifiants sont des fichiers root:root en `0600`; les wrappers sont installés root:root en `0750`.

## Précontrôle et activation AUTO

Le contrôle préalable ne nécessite pas encore `AUTO` :

```bash
sudo maxup-staging-check
sudo maxup-production-check
```

Après validation du réseau, de Traefik, du domaine, de Restic et de la configuration Compose, activer séparément :

```bash
printf 'enabled\n' | sudo tee /opt/projects/maxup/staging/AUTO >/dev/null
printf 'enabled\n' | sudo tee /opt/projects/maxup/production/AUTO >/dev/null
sudo chmod 600 /opt/projects/maxup/staging/AUTO /opt/projects/maxup/production/AUTO
```

Arrêt d’urgence :

```bash
sudo mv /opt/projects/maxup/staging/AUTO /opt/projects/maxup/staging/AUTO.disabled
sudo mv /opt/projects/maxup/production/AUTO /opt/projects/maxup/production/AUTO.disabled
```

Le fichier `AUTO` est conservé après une release réussie ; il reste donc persistant pendant le fonctionnement normal.

`install.sh` installe les unités Restic mais ne les active pas. Après configuration des deux secrets, exécuter le précontrôle puis activer uniquement le timer de l’environnement validé :

```bash
sudo bash deploy/vps/enable-backup-timer.sh staging
sudo bash deploy/vps/enable-backup-timer.sh production
```

Cette commande refuse l’activation si les secrets, le réseau, Traefik, Restic ou la configuration ne sont pas valides.

## Traefik et Authelia

Le répertoire file-provider réel est `/opt/infrastructure/traefik/dynamic`. Après validation du DNS Production, installer les fichiers :

```bash
export MAXUP_TRAEFIK_DYNAMIC_DIR=/opt/infrastructure/traefik/dynamic
export MAXUP_STAGING_DOMAIN=maxup.demo.ginot-solutions.fr
sudo -E bash deploy/vps/install-traefik.sh staging
```

L’installation Staging ne demande aucun domaine Production. Utiliser `install-traefik.sh production` séparément lorsque le domaine Production aura été défini, ou `install-traefik.sh all` lorsque les deux domaines sont disponibles.

Le fichier [maxup-staging.yml](./deploy/traefik/maxup-staging.yml) utilise exclusivement `maxup-forwardauth@file`, `security-headers@file` et `staging-noindex@file`. Il ne réutilise pas `ginot-forwardauth@file` ni le cookie StayCraft.

Le fichier [maxup-authelia.yml](./deploy/traefik/maxup-authelia.yml) prépare le forward-auth vers `ginot-authelia`. Le fragment [maxup-session.yml.example](./deploy/authelia/maxup-session.yml.example) doit être fusionné manuellement dans la configuration Authelia existante après vérification de la version et de l’API `forward-auth`. Il définit le cookie indépendant `ginot_maxup_session` et le portail `auth.maxup.demo.ginot-solutions.fr`. Cette étape est conditionnelle à la validation DNS et ne modifie pas le portail ou les sessions StayCraft.

## GitHub Actions et SSH

Les workflows versionnés sont exactement :

- [maxup-staging.yml](./.github/workflows/maxup-staging.yml) — `MaxUp - CI/CD Staging`, uniquement sur `push` vers `develop`.
- [maxup-production.yml](./.github/workflows/maxup-production.yml) — `MaxUp - CI/CD Production`, uniquement sur `push` vers `main`.

Aucun déploiement n’est déclenché par une Pull Request. Chaque workflow installe Node 24, exécute `npm ci`, les tests, les audits npm, le build Angular, la validation Compose, Gitleaks, construit et publie l’image GHCR, récupère son digest puis appelle la passerelle SSH forcée.

La clé SSH GitHub Actions doit être dédiée à MaxUp et utiliser un `known_hosts` vérifié hors bande. La passerelle [maxup-ssh-gateway](./deploy/vps/maxup-ssh-gateway) n’autorise que :

- `maxup-staging-check` et `maxup-production-check` ;
- `maxup-staging-deploy <sha256:...> <commit>` et `maxup-production-deploy <sha256:...> <commit>`.

Toute autre commande est refusée. Le sudoers [maxup-sudoers](./deploy/vps/maxup-sudoers) n’autorise que les scripts check/deploy dédiés ; les comptes CI/CD n’ont pas accès au socket Docker. Les scripts root, Compose, `.env` et secrets sont protégés contre leur modification.

Secrets GitHub à configurer dans les environnements correspondants :

| Environnement | Secrets |
|---|---|
| staging | `MAXUP_STAGING_SSH_KEY`, `MAXUP_STAGING_KNOWN_HOSTS`, `MAXUP_STAGING_SSH_HOST`, `MAXUP_STAGING_SSH_USER` |
| production | `MAXUP_PRODUCTION_SSH_KEY`, `MAXUP_PRODUCTION_KNOWN_HOSTS`, `MAXUP_PRODUCTION_SSH_HOST`, `MAXUP_PRODUCTION_SSH_USER` |

## Migrations, sauvegarde et rollback

Le script [migrate.js](./api/migrate.js) vérifie le checksum de chaque migration et utilise un verrou PostgreSQL. Une migration historique modifiée est refusée. Avant migration, [maxup-backup](./deploy/bin/maxup-backup) produit un dump PostgreSQL, le chiffre et le transmet à Restic ; une vérification Restic est exécutée.

Chaque release enregistre `SCHEMA_FINGERPRINT`, calculée depuis l’historique réel `schema_migrations`. [maxup-rollback](./deploy/bin/maxup-rollback) compare cette empreinte au schéma courant avant de redéployer une image précédente. Il ne se fie pas à une variable globale `MAXUP_SCHEMA_COMPATIBLE`. En cas de doute, l’opération crée `SUSPENDED` et bloque les déploiements suivants ; aucune ancienne base n’est restaurée automatiquement.

Les migrations ne sont jamais lancées par le démarrage du conteneur applicatif. Le déploiement démarre ou attend PostgreSQL, crée/répare idempotemment le rôle `maxup_app`, effectue la sauvegarde Restic, puis lance `npm run migrate` dans un conteneur ponctuel avant de démarrer la nouvelle application.

Le premier déploiement est donc pris en charge : le volume PostgreSQL est initialisé avec `maxup_admin`, le rôle `maxup_app` est créé, la base est sauvegardée même si elle est vide, puis les migrations sont appliquées. Les déploiements suivants réutilisent le volume et ne réappliquent pas les migrations déjà enregistrées.

Commandes administratives installées :

```bash
maxup-staging
maxup-prod
maxup-staging-deploy
maxup-production-deploy
maxup-production-release
maxup-staging-rollback [commit]
maxup-production-rollback [commit]
maxup-staging-backup
maxup-production-backup
maxup-staging-ssh
maxup-production-ssh
```

Le verrou `.deploy.lock` empêche les déploiements concurrents. [maxup-staging-backup.timer](./deploy/systemd/maxup-staging-backup.timer) et [maxup-production-backup.timer](./deploy/systemd/maxup-production-backup.timer) sont installés par `install.sh`, puis activés explicitement par `enable-backup-timer.sh` après précontrôle ; les sauvegardes s’exécutent même si AUTO est suspendu. La rétention Restic est limitée au tag de l’environnement MaxUp.

Chaque sauvegarde contient le dump PostgreSQL et une archive de configuration (`compose.yml`, `.env`, `database/`). Les noms locaux sont horodatés. La rétention utilise `--group-by host,tags` pour éviter qu’un nouveau nom de fichier crée un groupe Restic distinct. Une récupération administrative se fait avec `maxup-restore <environment> <snapshot> /opt/projects/maxup/<environment>/restore`; la restauration PostgreSQL reste une opération manuelle contrôlée et n’écrase jamais automatiquement les données récentes.

## Transfert depuis Windows PowerShell

Depuis la racine du dépôt, après validation locale :

```powershell
$Vps = '139.99.40.148'
$Repo = (Get-Location).Path
ssh $Vps 'mkdir -p /tmp/maxup-release'
scp -r deploy DEPLOYMENT.md Dockerfile compose.yaml package.json package-lock.json api ${Vps}:/tmp/maxup-release/
ssh $Vps 'sudo mkdir -p /opt/src/maxup && sudo cp -a /tmp/maxup-release/. /opt/src/maxup/'
```

Cette procédure ne lance pas l’installation. Elle transfère seulement les fichiers ; l’administrateur exécute ensuite les commandes d’installation et vérifie les secrets.

## Validation locale et limites

Validations déjà réalisées : Angular 20→21 puis 21→22, `npm ci`, audits frontend/backend avec et sans dépendances de développement, build Angular, image fusionnée Node 24, `docker compose config`, démarrage PostgreSQL 17 avec `maxup_admin`/`maxup_app`, migrations, healthcheck et service frontend/API. Le scénario de base vide a confirmé la création des deux rôles distincts.

Les scripts contrôlent aussi leurs arguments lorsqu’ils sont appelés directement en root : environnement limité à `staging|production`, digest au format `sha256:<64 hex>`, commit de 40 caractères et nombre d’arguments strict. La passerelle SSH n’est donc pas l’unique barrière.

Les validations nécessitant le VPS réel — connexion SSH, Restic distant, DNS/TLS, rattachement Traefik persistant, Authelia, Netdata et Uptime Kuma — restent à exécuter par l’administrateur. Aucun VPS, secret, commit, push ou déploiement réel n’a été modifié par cet agent.

## Commandes quotidiennes

```powershell
git checkout develop
git add .
git commit -m "feat: ..."
git push origin develop
```

Après validation du Staging, un push vers `main` déclenche le pipeline Production.
