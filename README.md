# 🎬 MediaOnDemand — Documentation complète

> **Plateforme de streaming vidéo et ebooks, 100% Docker, 100% gratuit.**
> Repo : https://github.com/sanjai-su/mediaondemand

---

## 🎯 C'est quoi ce projet ?

MediaOnDemand est une plateforme de streaming (vidéos + ebooks) construite entièrement avec des services managés open-source orchestrés par Docker. L'objectif : **zéro code backend**, tout fonctionne par configuration.

Un utilisateur peut :
- Parcourir un catalogue de vidéos et ebooks
- Rechercher instantanément du contenu
- Se connecter via SSO (Keycloak)
- Regarder des vidéos en streaming et télécharger des ebooks

Un administrateur peut :
- Ajouter/modifier/supprimer des contenus via Directus (interface admin)
- Gérer les utilisateurs via Keycloak
- Monitorer toute l'infrastructure via Grafana
- Voir les fichiers stockés dans MinIO

---

## 🏗️ Architecture globale

```
                         ┌─────────────────┐
                         │   Utilisateur    │
                         │   (Navigateur)   │
                         └────────┬─────────┘
                                  │
                                  ▼
                         ┌─────────────────┐
                         │    Traefik       │  ← Reverse proxy (port 80)
                         │  (Port 80/8080) │    Route le trafic, métriques
                         └────────┬─────────┘
                                  │
                    ┌─────────────┼─────────────┐
                    ▼             ▼              ▼
             ┌────────────┐ ┌──────────┐ ┌────────────┐
             │  Frontend   │ │ Directus │ │  Keycloak  │
             │   (Nginx)   │ │  (API)   │ │   (Auth)   │
             │  Port 3000  │ │ Port 8055│ │  Port 8081 │
             └──────┬──────┘ └────┬─────┘ └──────┬─────┘
                    │             │               │
                    │             ▼               │
                    │     ┌──────────────┐        │
                    │     │  PostgreSQL   │◄───────┘
                    │     │  (3 bases)    │
                    │     │  - directus   │
                    │     │  - keycloak   │
                    │     │  - gitea      │
                    │     └──────────────┘
                    │             │
                    │             ▼
        ┌───────────┼──────┬──────────────┐
        ▼           ▼      ▼              ▼
  ┌──────────┐ ┌────────┐ ┌─────────┐ ┌───────┐
  │  MinIO   │ │ Redis  │ │ Meili-  │ │ Gitea │
  │(Stockage)│ │(Cache) │ │ search  │ │(CI/CD)│
  │Port 9001 │ │interne │ │Port 7700│ │P. 3002│
  └──────────┘ └────────┘ └─────────┘ └───┬───┘
                                           │
                                    ┌──────┴──────┐
                                    │Gitea Runner │
                                    │ (Pipeline)  │
                                    └─────────────┘

  ┌─────────────────────────────────────────────┐
  │         OBSERVABILITÉ                        │
  │  Grafana (Port 3001) ◄── Prometheus (9090)  │
  │         ▲                                    │
  │         └──── Loki ◄── Promtail             │
  │              (Logs de tous les conteneurs)   │
  └─────────────────────────────────────────────┘
```

---

## 📦 Les 14 services et leur rôle

### 🌐 Frontend — Nginx (port 3000)
**Rôle** : Sert le site web que les utilisateurs voient.
C'est un simple fichier HTML/CSS/JS (`frontend/index.html`) servi par Nginx. Il appelle l'API Directus pour afficher les contenus et Meilisearch pour la recherche. Nginx fait aussi office de proxy vers Directus (`/api/`) pour contourner les restrictions de sécurité des navigateurs (CSP).

### 🔧 Directus — CMS / API Backend (port 8055)
**Rôle** : Le cerveau du contenu. Gère les vidéos et ebooks sans écrire une seule ligne de code.
Directus génère automatiquement une API REST + GraphQL à partir de la base PostgreSQL. Il fournit aussi une interface admin pour ajouter/modifier du contenu. Les fichiers uploadés (vidéos, ebooks, thumbnails) sont stockés automatiquement dans MinIO.

### 🔐 Keycloak — Authentification SSO (port 8081)
**Rôle** : Gère les comptes utilisateurs et l'authentification.
Keycloak implémente le protocole OpenID Connect (OIDC). Quand un utilisateur clique "Se connecter" sur le frontend, il est redirigé vers Keycloak pour s'authentifier, puis renvoyé vers le site avec un token. C'est du Single Sign-On : un seul compte pour tous les services.

### 📦 MinIO — Stockage S3 (ports 9000/9001)
**Rôle** : Stocke tous les fichiers (vidéos, ebooks, images) dans un bucket S3.
MinIO est un clone open-source d'Amazon S3. Directus y envoie automatiquement les fichiers uploadés. On peut voir les fichiers via la console web (port 9001). Les métriques de stockage (taille, nombre d'objets) sont visibles dans le dashboard Grafana.

### 🔍 Meilisearch — Recherche instantanée (port 7700)
**Rôle** : Moteur de recherche ultra-rapide et tolérant aux fautes de frappe.
Quand un utilisateur tape dans la barre de recherche, le frontend interroge Meilisearch qui renvoie les résultats en temps réel. Les données sont synchronisées depuis Directus via le script `scripts/sync-to-meili.sh`.

### 🗄️ PostgreSQL — Base de données
**Rôle** : Stocke toutes les métadonnées de l'application.
PostgreSQL héberge 3 bases de données distinctes :
- `directus` : les collections (vidéos, ebooks), les utilisateurs admin, les permissions
- `keycloak` : les comptes utilisateurs, les sessions, les realms
- `gitea` : les repos git, les utilisateurs, les pipelines

Le script `scripts/init-multi-db.sh` crée automatiquement ces 3 bases au premier démarrage.

### ⚡ Redis — Cache
**Rôle** : Accélère les réponses de l'API Directus.
Quand Directus reçoit une requête, il vérifie d'abord dans Redis si la réponse est déjà en cache. Si oui, il la renvoie instantanément sans interroger PostgreSQL. Ça réduit la charge sur la base de données.

### 🔀 Traefik — Reverse Proxy (ports 80/8080)
**Rôle** : Point d'entrée unique qui route le trafic vers les bons services.
Traefik détecte automatiquement les conteneurs Docker et route les requêtes. Il expose aussi des métriques Prometheus (nombre de requêtes, latence, erreurs) visibles dans Grafana.

### 📈 Grafana — Dashboard Monitoring (port 3001)
**Rôle** : Tableau de bord visuel pour surveiller toute l'infrastructure.
Le dashboard "MediaOnDemand — Monitoring Complet" affiche :
- Status UP/DOWN de chaque service
- Requêtes Traefik (total, erreurs 4xx/5xx, latence)
- Stockage MinIO (taille, nombre d'objets, trafic réseau)
- Logs de tous les conteneurs en temps réel
- Logs d'erreurs filtrés
- Logs par service (Directus, Keycloak, Nginx, Meilisearch, PostgreSQL, MinIO)

### 📊 Prometheus — Métriques (port 9090)
**Rôle** : Collecte les métriques numériques de chaque service toutes les 15 secondes.
Prometheus scrape (interroge) Traefik, MinIO, Loki et Grafana pour récupérer leurs métriques (CPU, requêtes, latence, stockage). Ces données alimentent les graphiques dans Grafana.

### 📝 Loki — Logs centralisés (port 3100)
**Rôle** : Agrège et stocke les logs de tous les conteneurs Docker.
Loki reçoit les logs de Promtail et les rend consultables dans Grafana. On peut filtrer par conteneur, chercher des erreurs, visualiser le volume de logs par service.

### 📝 Promtail — Collecteur de logs
**Rôle** : Lit les logs de chaque conteneur Docker et les envoie à Loki.
Promtail se connecte au socket Docker pour capturer automatiquement les logs de tous les conteneurs, sans configuration par service.

### 🔄 Gitea — Git self-hosted (port 3002)
**Rôle** : Serveur Git privé hébergé dans l'infrastructure.
Gitea est un clone léger de GitHub. Le code du projet y est poussé et versionné. L'onglet Actions montre les pipelines CI/CD.

### 🤖 Gitea Runner — Exécuteur CI/CD
**Rôle** : Exécute les pipelines CI/CD automatiquement à chaque `git push`.
Quand du code est poussé sur Gitea, le runner récupère le workflow (`.gitea/workflows/deploy.yml`), lance un conteneur, et exécute les étapes de validation (vérification des fichiers, validation YAML, résumé de l'architecture).

---

## 📁 Arborescence et rôle de chaque fichier

```
mediaondemand/
│
├── docker-compose.yml                    ← LE fichier principal : définit les 14 services
│
├── frontend/
│   └── index.html                        ← Le site web (HTML/CSS/JS en un seul fichier)
│                                           Appelle Directus API + Meilisearch
│
├── config/
│   ├── nginx/
│   │   └── nginx.conf                    ← Config Nginx : sert le frontend + proxy vers
│   │                                       Directus (/api/) en supprimant le header CSP
│   │
│   ├── prometheus/
│   │   └── prometheus.yml                ← Config Prometheus : liste des services à scraper
│   │                                       (Traefik, MinIO, Loki, Grafana)
│   │
│   ├── loki/
│   │   └── loki-config.yml              ← Config Loki : stockage des logs sur le filesystem
│   │
│   ├── promtail/
│   │   └── promtail-config.yml          ← Config Promtail : capture les logs Docker
│   │                                       via le socket /var/run/docker.sock
│   │
│   ├── grafana/
│   │   └── provisioning/
│   │       ├── datasources/
│   │       │   └── datasources.yml       ← Auto-configure Prometheus + Loki dans Grafana
│   │       └── dashboards/
│   │           ├── dashboards.yml        ← Dit à Grafana où trouver les dashboards JSON
│   │           └── mediaondemand-        ← Le dashboard complet avec tous les panels
│   │               dashboard.json          (19 panels : status, métriques, logs)
│   │
│   └── gitea-runner/
│       └── config.yaml                   ← Config du runner CI/CD : réseau Docker
│                                           pour accéder à Gitea
│
├── scripts/
│   ├── init-multi-db.sh                  ← Script lancé au démarrage de PostgreSQL
│   │                                       Crée les 3 bases : directus, keycloak, gitea
│   │
│   └── sync-to-meili.sh                 ← Script de synchro Directus → Meilisearch
│                                           À lancer après ajout de contenu
│
├── .gitea/
│   └── workflows/
│       └── deploy.yml                    ← Pipeline CI/CD Gitea Actions
│                                           Vérifie fichiers + valide YAML à chaque push
│
└── .gitignore                            ← Exclut les fichiers lourds (mp4, epub, pdf)
```

---

## 🔄 Comment les données circulent

### Quand un admin ajoute une vidéo :
```
Admin → Directus (port 8055)
         │
         ├─→ Métadonnées (titre, genre...) → PostgreSQL
         │
         └─→ Fichier vidéo (.mp4) → MinIO (bucket "media")
```

### Quand un utilisateur regarde une vidéo :
```
Utilisateur → Frontend (port 3000)
               │
               ├─→ GET /api/items/videos → Nginx proxy → Directus → PostgreSQL
               │                                          (liste les vidéos)
               │
               ├─→ Recherche → Meilisearch (port 7700)
               │                (résultats instantanés)
               │
               └─→ Clic sur vidéo → GET /api/assets/{id} → Nginx proxy → Directus → MinIO
                                                             (stream la vidéo)
```

### Quand un utilisateur se connecte :
```
Utilisateur → Clic "Se connecter"
               │
               └─→ Redirigé vers Keycloak (port 8081)
                    │
                    ├─→ Page de login Keycloak
                    │
                    └─→ Authentification OK → Token OIDC
                         │
                         └─→ Redirigé vers Frontend avec le token
                              → Affiche "✅ Connecté"
```

---

## 🚀 Installation rapide (pour les collègues)

```bash
# 1. Cloner
git clone https://github.com/sanjai-su/mediaondemand.git
cd mediaondemand

# 2. Lancer (première fois = 5-10 min de téléchargement)
docker compose up -d

# 3. Attendre 2 minutes que tout démarre

# 4. Vérifier
docker compose ps
```

### Après le lancement, il faut configurer :

**Keycloak** (http://localhost:8081 — admin/admin) :
1. Créer un realm `mediaondemand`
2. Créer un client `mediaondemand-front` (OpenID Connect, public)
3. Valid redirect URIs : `http://localhost:3000/*`
4. Créer un utilisateur de test

**Directus** (http://localhost:8055) :
1. Créer un compte admin à la première connexion
2. Créer la collection `videos` (title, description, genre, duration, file, thumbnail, status)
3. Créer la collection `ebooks` (title, description, author, genre, file, thumbnail, status)
4. Settings → Access Policies → Public → Read sur videos, ebooks, directus_files
5. Ajouter du contenu de test

**Meilisearch** — Lancer la synchro :
```bash
chmod +x scripts/sync-to-meili.sh
./scripts/sync-to-meili.sh
```

---

## 🌐 Toutes les URLs

| Service | URL | Login |
|---------|-----|-------|
| **Frontend** | http://localhost:3000 | via Keycloak |
| **Directus** | http://localhost:8055 | créé au 1er lancement |
| **Keycloak** | http://localhost:8081 | admin / admin |
| **MinIO** | http://localhost:9001 | minioadmin / minioadmin |
| **Meilisearch** | http://localhost:7700 | masterKey123 |
| **Grafana** | http://localhost:3001 | admin / admin |
| **Prometheus** | http://localhost:9090 | — |
| **Traefik** | http://localhost:8080 | — |
| **Gitea** | http://localhost:3002 | à créer |

---

## 💡 Points clés pour le TP

- **0 ligne de code backend** : Directus génère l'API automatiquement
- **~250 lignes de HTML/JS** pour le frontend
- **~30 lignes de shell** pour les scripts
- **Tout le reste = configuration YAML**
- **14 services Docker** orchestrés par un seul `docker-compose.yml`
- **Observabilité complète** : métriques + logs + dashboard
- **CI/CD fonctionnel** : pipeline automatique à chaque push
- **Stockage S3** : les fichiers sont dans MinIO, pas sur le disque local
- **SSO** : authentification centralisée via Keycloak (OIDC)
