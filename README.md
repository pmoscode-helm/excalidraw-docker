# Excalidraw Docker

This repository provides a Docker-based setup to run the web application [**Excalidraw**](https://github.com/excalidraw/excalidraw) in a containerized environment, which differs in one aspect: The hard coded backend URLs (collab server and share link storage) can be customized.  

---

## Repository Structure

- `Dockerfile` – Defines the build process for Excalidraw.
- `docker-compose.yml` – Configuration for Docker Compose to orchestrate the app and its services.
- `nginx-init-scripts/` – Scripts for initializing and configuring Nginx (override the hard coded server URL).
- `Taskfile.yaml` – Automates build and development tasks.
- `.github/workflows/` – CI/CD workflows for automating tests and deployments.

---

## Usage

You can start Excalidraw using the provided Docker and Docker Compose configurations:

### Using Docker Compose

```bash
docker-compose up
```

Directly with Docker

```bash
docker build -t excalidraw .
docker run -p 3000:3000 excalidraw
```

This starts Excalidraw on port 3000.

---

## Configuration

The URLs are replaced in the built bundle when the container starts.

| Variable                 | Default                                | Description                                                                                                                                       |
|--------------------------|----------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------|
| `APP_WS_NEW_SERVER_URL`  | `http://localhost:3002`                | URL of the collaboration server ([excalidraw-collab-server](https://github.com/pmoscode-helm/excalidraw-collab-server-docker))                     |
| `APP_BACKEND_V2_NEW_URL` | *(empty: keep `json.excalidraw.com`)*  | URL of the share link storage ([excalidraw-storage-server](https://github.com/pmoscode-helm/excalidraw-storage-server-docker)), e.g. `/api/v2/` |
| `APP_FIREBASE_STORAGE_NEW_HOST` | *(empty: keep Firebase Storage)* | Host (`host[:port]`, always HTTPS) for images in share links and collaboration rooms, served by the same [excalidraw-storage-server](https://github.com/pmoscode-helm/excalidraw-storage-server-docker) |

For share links, the simplest setup is to route `/api/v2/` and `/v0/b/` on the Excalidraw host to the storage server and set:

```sh
APP_BACKEND_V2_NEW_URL=/api/v2/
APP_FIREBASE_STORAGE_NEW_HOST=excalidraw.example.com
```

The images use the Firebase Storage SDK, which always connects via HTTPS. Without HTTPS, share links work only for
drawings without images.
