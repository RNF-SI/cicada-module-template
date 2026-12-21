# ==============================================================================
# Template de module externe Docker pour CICADA (agnostique de langage)
# ==============================================================================
# Ce Dockerfile est un squelette volontairement minimal qui n'impose aucun
# langage de programmation. Pour démarrer :
#   1. Décommentez (ou remplacez par) l'image de base de votre pile technique.
#   2. Personnalisez les labels OCI `org.cicada.module.*` ci-dessous.
#   3. Ajoutez l'installation de vos dépendances, la copie de `backend/` et
#      `frontend/`, le `HEALTHCHECK` et la commande `CMD` de votre serveur HTTP.
#
# Documentation complète : documentation/docs/developpement/creer-module.md
# ==============================================================================

# ------------------------------------------------------------------------------
# 1. Image de base (TODO : remplacer `scratch` par votre langage / runtime)
# ------------------------------------------------------------------------------
# `scratch` est l'image vide officielle de Docker : elle rend ce Dockerfile
# syntaxiquement valide sans imposer aucun langage ni OS. Remplacez-la par
# l'image adaptée à votre pile :
#   - Python      : FROM python:3.12-slim
#   - Node.js     : FROM node:24-slim
#   - PHP         : FROM php:8.4-cli-bookworm
#   - Go / Rust / C++ (build multi-étapes recommandé) :
#       FROM golang:1.23-alpine AS builder
#       ...
#       FROM alpine:3.21
FROM scratch

# ------------------------------------------------------------------------------
# 2. Contrat de métadonnées OCI reconnu automatiquement par CICADA
# ------------------------------------------------------------------------------
# TODO : remplacez `mon_module` (format requis : ^[a-z][a-z0-9_-]{1,49}$)
LABEL org.cicada.module.code="mon_module"
LABEL org.cicada.module.name="Mon module"
LABEL org.cicada.module.description="Description courte affichée sur la tuile d'accueil CICADA."
LABEL org.cicada.module.version="0.1.0"

# Apparence de la tuile sur la page d'accueil CICADA
#   icon  : icône Flaticon Uicons 2.6.0 (^fi-rr-[a-z0-9-]+$)
#   color : primary | terra-cotta | salmon | yellow
LABEL org.cicada.module.icon="fi-rr-box"
LABEL org.cicada.module.color="primary"

# Port HTTP interne écouté par votre serveur sur 0.0.0.0:$PORT (aucun port hôte publié)
LABEL org.cicada.module.port="8080"

# Contrôle d'accès CICADA :
#   requires_access : "false" (ouvert à tous) | "true" (accès sur demande)
#   access_mode     : "module" (bloqué par le proxy) | "resource" (filtrage fin via /bridge/access/ et /_cicada/resources/<id>)
LABEL org.cicada.module.requires_access="false"
LABEL org.cicada.module.access_mode="module"

# Ressources persistantes optionnelles (décommentez selon vos besoins) :
#   database="postgres" -> provisionne le rôle `cicada_mod_<code>` et le schéma `mod_<code>`
#   storage="volume"    -> monte un volume persistant dédié sur `/module/data`
# LABEL org.cicada.module.database="postgres"
# LABEL org.cicada.module.storage="volume"

# Limites de ressources demandées (bornées par les plafonds de l'instance CICADA)
LABEL org.cicada.module.memory="512M"
LABEL org.cicada.module.cpus="1.0"

# ------------------------------------------------------------------------------
# 3. Configuration et copie de votre application (TODO)
# ------------------------------------------------------------------------------
ENV PORT=8080 \
    DATA_DIR=/module/data

WORKDIR /module

# TODO : installez vos dépendances et copiez votre code (backend + frontend).
# Exemple Python :
#   COPY backend/requirements.txt /module/backend/requirements.txt
#   RUN pip install --no-cache-dir -r /module/backend/requirements.txt
#   COPY backend /module/backend
#   COPY frontend /module/frontend
#
# Exemple Node.js :
#   COPY backend/package.json backend/package-lock.json /module/backend/
#   RUN npm --prefix /module/backend ci --omit=dev
#   COPY backend /module/backend
#   COPY frontend /module/frontend
#
# Exemple binaire compilé (Go / Rust / C++ multi-étapes) :
#   COPY --from=builder /build/app /module/bin/app
#   COPY frontend /module/frontend

# ------------------------------------------------------------------------------
# 4. Durcissement obligatoire : utilisateur non-root (refusé par CICADA si root)
# ------------------------------------------------------------------------------
# Variante Debian / Ubuntu :
# RUN mkdir -p /module/data && \
#     useradd -r -u 10001 -s /sbin/nologin moduleuser && \
#     chown -R moduleuser:moduleuser /module
#
# Variante Alpine :
# RUN mkdir -p /module/data && \
#     adduser -S -D -u 10001 -s /sbin/nologin moduleuser && \
#     chown -R moduleuser:moduleuser /module

# Utilisateur non-root (UID 10001 = `moduleuser` une fois la commande ci-dessus décommentée)
USER 10001:10001

EXPOSE 8080

# ------------------------------------------------------------------------------
# 5. Sonde de santé (GET /health -> 200 OK sans secret interne) et démarrage
# ------------------------------------------------------------------------------
# TODO : décommentez le HEALTHCHECK adapté à votre image de base :
#   Python : CMD python3 -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/health')" || exit 1
#   Node   : CMD node -e "fetch('http://127.0.0.1:8080/health').then(r => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"
#   Alpine : CMD wget -q -O /dev/null http://127.0.0.1:8080/health || exit 1
#   Curl   : CMD curl -fsS http://127.0.0.1:8080/health > /dev/null || exit 1
#
# HEALTHCHECK --interval=30s --timeout=3s --start-period=10s \
#   CMD <commande-healthcheck>

# TODO : commande de lancement de votre serveur HTTP écoutant sur 0.0.0.0:$PORT
# CMD ["<votre-commande>", "<arguments>"]
