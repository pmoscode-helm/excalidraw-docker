FROM node:26 AS build

# Node >= 25 images no longer ship corepack; install it so the pnpm/yarn version
# pinned by "packageManager" in excalidraw/package.json is used
ENV COREPACK_ENABLE_DOWNLOAD_PROMPT=0
RUN npm install -g corepack && corepack enable

# yarn based tags declare "node": "18.0.0 - 22.x.x" in engines, but build fine on newer Node
ENV YARN_IGNORE_ENGINES=true

WORKDIR /opt/node_app

COPY ./excalidraw .

# Excalidraw master uses pnpm, but release tags up to v0.18.x still use yarn 1:
# use the package manager pinned by "packageManager" in package.json.
# Do not ignore optional dependencies:
# Error: Cannot find module @rollup/rollup-linux-x64-gnu
RUN if grep -q '"packageManager": *"pnpm@' package.json; then \
        pnpm install --frozen-lockfile --config.fetch-timeout=600000; \
    else \
        yarn install --frozen-lockfile --network-timeout 600000; \
    fi

# Collaboration rooms on a self-hosted storage server instead of Firestore
# (APP_ROOM_STORAGE_URL below); fails the build if firebase.ts changed upstream
COPY patches /opt/patches
RUN node /opt/patches/room-storage.mjs excalidraw-app/data/firebase.ts

ARG NODE_ENV=production

RUN if grep -q '"packageManager": *"pnpm@' package.json; then \
        pnpm build:app:docker; \
    else \
        yarn build:app:docker; \
    fi

FROM nginx:1.31-alpine

ENV APP_WS_OLD_SERVER_URL="https://oss-collab.excalidraw.com"
ENV APP_WS_NEW_SERVER_URL="http://localhost:3002"

# Share links: set APP_BACKEND_V2_NEW_URL (e.g. "/api/v2/") to use a self-hosted
# pmoscode/excalidraw-storage-server instead of json.excalidraw.com
ENV APP_BACKEND_V2_OLD_URL="https://json.excalidraw.com/api/v2/"
ENV APP_BACKEND_V2_NEW_URL=""

# Images in share links and rooms: set APP_FIREBASE_STORAGE_NEW_HOST (host[:port], https only)
# to use pmoscode/excalidraw-storage-server instead of Firebase Storage
ENV APP_FIREBASE_STORAGE_OLD_HOST="firebasestorage.googleapis.com"
ENV APP_FIREBASE_STORAGE_NEW_HOST=""

# Scenes of collaboration rooms: set APP_ROOM_STORAGE_URL (e.g. "/api/v2/rooms/")
# to store them on pmoscode/excalidraw-storage-server instead of Firestore
ENV APP_ROOM_STORAGE_PLACEHOLDER="__EXCALIDRAW_ROOM_STORAGE_URL__"
ENV APP_ROOM_STORAGE_URL=""

COPY --from=build /opt/node_app/excalidraw-app/build /usr/share/nginx/html

COPY nginx-init-scripts/hack_it.sh /docker-entrypoint.d/99_hack_it.sh
RUN chmod +x /docker-entrypoint.d/99_hack_it.sh

HEALTHCHECK CMD wget -q -O /dev/null http://localhost || exit 1
