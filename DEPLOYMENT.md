# Déploiement MaxUp

## Architecture

MaxUp est une application Angular 20 + API Express/Node 22 + PostgreSQL 17.
Le frontend, l’API et PostgreSQL sont déployés dans deux namespaces Kubernetes
distincts : `maxup-staging` et `maxup-production`. Les volumes, secrets et bases
ne sont jamais partagés.

Le flux nominal est : `push develop/main -> CI -> images GHCR sha-<commit> -> déploiement automatique`.
`main` déploie automatiquement la production après réussite de la CI ; aucune
promotion individuelle n’est demandée. Les protections contre suppression et
force-push restent à configurer dans GitHub. Si elles bloquent les pushes directs,
elles doivent être ajustées par un administrateur, jamais supprimées silencieusement.

## Première installation

1. Préparer un cluster avec Ingress Nginx, stockage persistant et sauvegarde distante.
   Remplacer les domaines `*.example.com` dans les Ingress et configurer DNS/TLS.
2. Créer les namespaces :

   ```bash
   kubectl apply -f k8s/overlays/staging/namespace.yaml
   kubectl apply -f k8s/overlays/production/namespace.yaml
   ```

3. Créer, séparément dans chaque namespace, le secret `maxup-runtime` (jamais versionné) :

   ```bash
   kubectl -n maxup-staging create secret generic maxup-runtime --from-literal=POSTGRES_PASSWORD='<mot-de-passe-staging>' --from-literal=PGPASSWORD='<mot-de-passe-staging>' --from-literal=PGHOST=maxup-postgres --from-literal=PGPORT=5432 --from-literal=PGDATABASE=maxup --from-literal=PGUSER=maxup --from-literal=FRONTEND_ORIGIN=https://staging.example.com
   kubectl -n maxup-production create secret generic maxup-runtime --from-literal=POSTGRES_PASSWORD='<mot-de-passe-production>' --from-literal=PGPASSWORD='<mot-de-passe-production>' --from-literal=PGHOST=maxup-postgres --from-literal=PGPORT=5432 --from-literal=PGDATABASE=maxup --from-literal=PGUSER=maxup --from-literal=FRONTEND_ORIGIN=https://example.com
   ```

   Pour un GHCR privé, créer aussi un `imagePullSecret` différent par namespace.
4. Créer le secret GitHub `KUBE_CONFIG_B64` dans les environnements `staging` et
   `production`. Le kubeconfig doit être limité au namespace correspondant.
5. Configurer `develop` comme staging et `main` comme production dans les règles
   de branche, sans imposer de Pull Request si les pushes directs sont voulus.

## CI/CD

- `ci.yml` installe avec les lockfiles, compile Angular, teste l’API, audite npm
  et recherche les secrets avec Gitleaks. Toute erreur bloque la publication.
- `deploy.yml` ne s’exécute qu’après une CI réussie, déploie exactement les deux
  images `sha-<commit>` et verrouille les déploiements par branche.
- `latest` n’est jamais déployé. Le registre doit autoriser le cluster à tirer
  les images.

## Développement local

```powershell
Copy-Item .env.example .env
docker compose up --build
```

La base est locale et isolée ; les migrations sont exécutées par l’API au démarrage.
Les ports sont 4200, 3000 et 5432. Ne jamais réutiliser ces secrets à distance.

## Migrations, sauvegarde et rollback

Les migrations `api/migrations/*.sql` sont ordonnées. Le runner crée
`schema_migrations`, calcule un SHA-256, utilise un verrou PostgreSQL et refuse
une migration historique modifiée. Utiliser expand/contract ; toute migration
destructive exige une procédure d’incident et une sauvegarde restaurée avec succès.

Installer Restic vers un dépôt distant chiffré, planifier une sauvegarde quotidienne
de PostgreSQL, volumes et configuration, avec rétention et test périodique de
restauration dans un namespace temporaire. Une sauvegarde non restaurée n’est pas fiable.

En cas d’échec de rollout, revenir à la version précédente seulement si le schéma
reste compatible :

```bash
kubectl -n maxup-production rollout undo deployment/maxup-api
kubectl -n maxup-production rollout undo deployment/maxup-frontend
kubectl -n maxup-production rollout status deployment/maxup-api
```

Ne jamais restaurer automatiquement une ancienne base pouvant effacer des données
récentes. Conserver les anciennes images GHCR pour un rollback.

## Arrêt d’urgence

```bash
kubectl -n maxup-staging patch configmap maxup-deployment-control --type merge -p '{"data":{"enabled":"false"}}'
kubectl -n maxup-production patch configmap maxup-deployment-control --type merge -p '{"data":{"enabled":"false"}}'
```

Réactiver avec `enabled: "true"` après analyse. Les droits doivent être réservés
au compte CI/CD et aux administrateurs.

## Supervision et VPS

Installer une supervision HTTP/HTTPS (Uptime Kuma ou équivalent), métriques
ressources (Netdata/Prometheus), certificats, logs et alertes de jobs. Sur Ubuntu,
conserver l’accès administrateur, activer UFW, Fail2ban, mises à jour de sécurité,
SSH par clé et aucun port PostgreSQL public. Ces opérations distantes restent à
exécuter par l’administrateur.

## Commandes quotidiennes

```powershell
git checkout develop
git add .
git commit -m "feat: ..."
git push origin develop
```

Après validation du staging, le même flux vers `main` déploie automatiquement la
production. Aucune connexion SSH ou modification manuelle de Compose n’est requise.
