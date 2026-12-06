FROM node:26 AS build

# Node >= 25 images no longer ship corepack; install it so the pnpm version
# pinned by "packageManager" in excalidraw/package.json is used
ENV COREPACK_ENABLE_DOWNLOAD_PROMPT=0
RUN npm install -g corepack && corepack enable

WORKDIR /opt/node_app

COPY ./excalidraw .

# do not ignore optional dependencies:
# Error: Cannot find module @rollup/rollup-linux-x64-gnu
RUN pnpm install --frozen-lockfile --config.fetch-timeout=600000

ARG NODE_ENV=production

RUN pnpm build:app:docker

FROM nginx:1.31-alpine

ENV APP_WS_OLD_SERVER_URL="https://oss-collab.excalidraw.com"
ENV APP_WS_NEW_SERVER_URL="http://localhost:3002"

# Share links: set APP_BACKEND_V2_NEW_URL (e.g. "/api/v2/") to use a self-hosted
# pmoscode/excalidraw-storage-server instead of json.excalidraw.com
ENV APP_BACKEND_V2_OLD_URL="https://json.excalidraw.com/api/v2/"
ENV APP_BACKEND_V2_NEW_URL=""

COPY --from=build /opt/node_app/excalidraw-app/build /usr/share/nginx/html

COPY nginx-init-scripts/hack_it.sh /docker-entrypoint.d/99_hack_it.sh
RUN chmod +x /docker-entrypoint.d/99_hack_it.sh

HEALTHCHECK CMD wget -q -O /dev/null http://localhost || exit 1
