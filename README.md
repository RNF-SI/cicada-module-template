# Template de module externe CICADA

Dépôt modèle **minimaliste et agnostique de langage** pour créer un module externe Docker compatible avec **CICADA**.

Le contrat CICADA repose uniquement sur **Docker, HTTP/JSON** (et optionnellement **PostgreSQL/PostGIS**) : vous êtes libre de développer votre module en Python, Node.js, Go, Rust, PHP, C++ ou toute autre pile technique.

---

## Structure du template

```text
cicada-module-template/
├── Dockerfile                 # Squelette d'image + labels OCI CICADA + durcissement non-root
├── .dockerignore              # Exclusions génériques pour le build Docker
├── .gitignore                 # Exclusions génériques (à compléter selon votre langage)
├── .env.example               # Référence des variables injectées par CICADA
├── LICENSE                    # Licence GNU GPL v3.0
├── README.md                  # Ce guide (à remplacer par la doc de votre module)
├── backend/
│   └── README.md              # Contrat HTTP, sécurité, pont RO et PostgreSQL (tous langages)
└── frontend/
    ├── index.html             # Page HTML5 minimale conforme CSP & iframe sandboxée
    ├── styles.css             # Tokens graphiques et thèmes de la charte CICADA
    └── cicada-bridge.js       # Helper postMessage sécurisé (X-Cicada-Host-Origin)
```

---

## Démarrer depuis ce template (5 étapes)

1. **Personnaliser les labels OCI dans `Dockerfile`** :
   - Remplacez `org.cicada.module.code="mon_module"` par votre identifiant unique (`^[a-z][a-z0-9_-]{1,49}$`), puis ajustez `name`, `description`, `version`, `icon`, `color` (`primary`, `terra-cotta`, `salmon` ou `yellow`), `requires_access` et `access_mode`.
   - Décommentez `database="postgres"` et/ou `storage="volume"` si votre module a besoin d'un schéma PostgreSQL dédié (`mod_<code>`) ou d'un volume persistant (`/module/data`).
2. **Choisir votre pile technique dans `Dockerfile`** :
   - Remplacez `FROM scratch` par l'image de base de votre langage (Python, Node.js, Go, Rust, PHP, C++…), ajoutez l'installation de vos dépendances, décommentez la création de l'utilisateur non-root `moduleuser` (UID `10001`), le `HEALTHCHECK` et la commande `CMD`.
3. **Implémenter le contrat minimal dans `backend/`** (voir [`backend/README.md`](backend/README.md)) :
   - Écouter sur `0.0.0.0:$PORT` ;
   - Exposer `GET /health` → `200 OK` (sans exiger de secret interne) ;
   - Vérifier en temps constant `X-Cicada-Internal-Secret` == `CICADA_INTERNAL_SECRET` sur toutes les autres routes (`403` sinon) ;
   - Servir `frontend/index.html` sur `GET /` en injectant l'en-tête serveur `X-Cicada-Host-Origin` dans `<meta name="cicada-host-origin" content="..." />`.
4. **Adapter l'interface dans `frontend/`** :
   - Conservez des **chemins strictement relatifs** (`./styles.css`, `./cicada-bridge.js`, `fetch('./api/...', { credentials: 'same-origin' })`) ;
   - N'utilisez jamais `alert()`, `confirm()`, `prompt()` ni `window.open()` (bloqués par le sandbox de l'iframe) ;
   - N'utilisez ni `<script>` inline ni CDN bloqué par la CSP du proxy CICADA.
5. **Construire, vérifier et installer l'image dans CICADA** :

```bash
# Construire l'image localement
docker build -t cicada-module-mon-module:0.1.0 .

# Vérifier les labels OCI détectés par CICADA
docker inspect --format '{{json .Config.Labels}}' cicada-module-mon-module:0.1.0

# Lancer l'audit automatisé de conformité et de sécurité (depuis le dépôt CICADA)
python3 scripts/verifier-module.py cicada-module-mon-module:0.1.0
```

Ensuite, dans votre instance CICADA locale (**Administration › Accès modules › Installer un module › Image locale**), sélectionnez votre image et cliquez sur **Installer le module**.

---

## Rappel des garanties d'exécution CICADA

- **Conteneur durci** : utilisateur **non-root** obligatoire (`USER moduleuser`), système de fichiers racine en **lecture seule** (`ReadonlyRootfs`, `/tmp` en `tmpfs` 64 Mo), `CapDrop: ALL`, `no-new-privileges`, `PidsLimit: 256`, réseau interne isolé sans accès Internet sortant et aucun port publié sur l'hôte.
- **Zéro fuite de secrets** : ne renvoyez et ne loggez jamais `X-Cicada-Internal-Secret` ni `X-Cicada-Bridge-Token`.
- **Persistance** : le schéma PostgreSQL `mod_<code>` (si `database="postgres"`) et le volume `/module/data` (si `storage="volume"`) survivent aux redémarrages et aux mises à jour de l'image.
- **Noyau immuable** : la lecture des données CICADA passe par le pont HTTP lecture seule (`CICADA_CORE_API_URL` + `X-Cicada-Bridge-Token`) qui applique automatiquement les droits de l'utilisateur connecté.

---

## Ressources

- **Guide complet de développement** : `documentation/docs/developpement/creer-module.md` dans le dépôt principal CICADA.
- **Catalogue officiel des modules** : [RNF-SI/cicada-catalogue-modules](https://github.com/RNF-SI/cicada-catalogue-modules) (publication d'images GHCR publiques et archives `.tar.gz` / `.sha256` via GitHub Releases).
