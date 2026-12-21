# Contrat Backend d'un module CICADA (agnostique de langage)

Placez ici le serveur HTTP de votre module dans le langage de votre choix (Python, Node.js, Go, Rust, PHP, C++, Java…).

---

## 1. Routes obligatoires et recommandées

| Route | Authentification requise | Réponse attendue |
|-------|--------------------------|------------------|
| `GET /health` | **Aucune** (appelée par Docker `HEALTHCHECK` et CICADA) | `200 OK` (ex. `{"status": "ok"}`). |
| `GET /` | `X-Cicada-Internal-Secret` valide | Sert `frontend/index.html` (`Content-Type: text/html; charset=utf-8`) après injection de l'en-tête serveur `X-Cicada-Host-Origin` dans `<meta name="cicada-host-origin" content="..." />` (échappé HTML). |
| `GET /<assets>` | `X-Cicada-Internal-Secret` valide | Sert les fichiers statiques (`styles.css`, `cicada-bridge.js`, etc.) avec des types MIME explicites (`text/css; charset=utf-8`, `application/javascript; charset=utf-8`). |
| `GET /_cicada/resources/<resource_id>` | **Uniquement si `access_mode="resource"`** : `X-Cicada-Internal-Call: 1` **et** `X-Cicada-Internal-Secret` valide | `200 OK` avec `{"resource_id": "...", "label": "...", "requestable": true}` (ou `404` si la ressource n'existe pas). |

---

## 2. Règles de sécurité indispensables

1. **Écoute réseau** : liez votre serveur sur `0.0.0.0:$PORT` (par défaut `8080`), jamais sur `127.0.0.1` uniquement.
2. **Vérification du secret interne** : sur toutes les requêtes **hors `GET /health`**, comparez `X-Cicada-Internal-Secret` avec la variable d'environnement `CICADA_INTERNAL_SECRET` en **temps constant** (`hmac.compare_digest`, `crypto.timingSafeEqual`, `subtle.ConstantTimeCompare`, etc.). Renvoie `403 Forbidden` si absent ou invalide.
3. **Protection de `/_cicada/*`** : même si le proxy public CICADA bloque ce préfixe, exigez à la fois `X-Cicada-Internal-Call == "1"` et `X-Cicada-Internal-Secret` valide (sinon `403`).
4. **Ne jamais exposer ni logger les secrets** : `X-Cicada-Internal-Secret` et `X-Cicada-Bridge-Token` sont strictement réservés aux échanges serveur-à-serveur. Ne les écrivez jamais dans les réponses HTTP ni dans les logs.
5. **Système de fichiers en lecture seule (`ReadonlyRootfs`)** :
   - Écrivez les fichiers temporaires uniquement dans `/tmp` (`tmpfs` 64 Mo, `noexec,nosuid,nodev`).
   - Écrivez les fichiers persistants uniquement dans `DATA_DIR` (`/module/data`), avec `LABEL org.cicada.module.storage="volume"`.

---

## 3. En-têtes HTTP injectés par le proxy CICADA

| En-tête | Rôle |
|---------|------|
| `X-Cicada-Internal-Secret` | Secret HMAC 256 bits prouvant que la requête provient de CICADA. |
| `X-Cicada-Bridge-Token` | Jeton éphémère (5 min) à transmettre lors des appels `GET` vers `CICADA_CORE_API_URL`. |
| `X-Cicada-User-Id` | Identifiant numérique (`id_role`) de l'utilisateur connecté. |
| `X-Cicada-User-Name` | Nom complet (ou e-mail) de l'utilisateur connecté. |
| `X-Cicada-Host-Origin` | Origine parente certifiée de CICADA (à injecter dans le HTML pour `postMessage`). |
| `X-Cicada-Module-Code` | Code du module (`org.cicada.module.code`). |
| `X-Cicada-Base-Path` | Préfixe public du proxy (`/api/modules/proxy/<code>/`). |
| `X-Cicada-Max-Upload-MB` | Limite active de taille d'upload de l'instance (en Mo). |

---

## 4. Pont HTTP lecture seule (`CICADA_CORE_API_URL`)

Pour lire des données du noyau CICADA selon les droits réels de l'utilisateur courant, effectuez un `GET` côté backend avec l'en-tête `X-Cicada-Bridge-Token` :

- `${CICADA_CORE_API_URL}me/` — identité, niveau de rôle (`role_level`), organisme et `max_upload_mb`.
- `${CICADA_CORE_API_URL}access/` — état `requires_access`, `access_mode`, `has_module_wide_access` et liste `items` des accès approuvés/en attente (en mode `access_mode="resource"`, appliquez un comportement **fail-closed** : si le pont est indisponible, refusez l'accès en `403`).
- `${CICADA_CORE_API_URL}sites/` — sites accessibles à l'utilisateur (supporte `?geom=0`, `?search=`, `?limit=`, `?offset=`).
- `${CICADA_CORE_API_URL}plans/` — plans de gestion accessibles à l'utilisateur.
- `${CICADA_CORE_API_URL}organismes/` — organismes gestionnaires.
- `${CICADA_CORE_API_URL}nomenclatures/` — nomenclatures actives (`?type=`, `?prefix=`, `?search=`).

---

## 5. Base de données PostgreSQL / PostGIS (optionnelle)

Si votre `Dockerfile` déclare `LABEL org.cicada.module.database="postgres"` :

- Connectez-vous via `DATABASE_URL` (ou `MODULE_DB_HOST`, `MODULE_DB_PORT`, `MODULE_DB_NAME`, `MODULE_DB_USER`, `MODULE_DB_PASSWORD`, `MODULE_DB_SCHEMA`).
- Le `search_path` est configuré sur `mod_<code>, public` : créez vos tables de manière idempotente dans `mod_<code>` (`CREATE TABLE IF NOT EXISTS ...` ou outil de migrations).
- Ne posez **aucune clé étrangère SQL (`FOREIGN KEY`)** vers les schémas du noyau CICADA (stockez des identifiants logiques `id_site`, `uuid_plan`, `id_organisme`).
- Respectez le quota de **10 connexions simultanées** maximum par module (dimensionnez votre pool en conséquence).
