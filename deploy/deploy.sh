#!/usr/bin/env bash
# Deploy a release on the Azure VM.
#
#   /opt/banking/deploy.sh <image-tag>        e.g. 1.0.0 or 1.0.0-3f2a9c1
#
# Expects /opt/banking/.env and /opt/banking/docker-compose.yml to exist.
# Logs in to Azure Container Registry with the VM's managed identity.
# If the new release does not become healthy it rolls back to the previous tag.
set -euo pipefail

APP_DIR=/opt/banking
TAG="${1:?usage: deploy.sh <image-tag>}"

cd "$APP_DIR"
set -a
. ./.env
set +a

log() { echo "[$(date '+%F %T')] $*"; }

registry_login() {
  az login --identity --output none
  az acr login --name "${REGISTRY%%.*}" --output none
}

start_release() {
  export IMAGE_TAG="$1"
  log "Pulling images for $IMAGE_TAG"
  docker compose pull --quiet
  log "Starting containers"
  docker compose up -d --no-build --remove-orphans
}

wait_healthy() {
  for _ in $(seq 1 30); do
    if curl -fsS "http://localhost:${HTTP_PORT:-80}/health/" >/dev/null 2>&1; then
      return 0
    fi
    sleep 5
  done
  return 1
}

previous="$(cat .current-release 2>/dev/null || true)"

log "Logging in to $REGISTRY"
registry_login
start_release "$TAG"

log "Waiting for /health/"
if wait_healthy; then
  echo "$TAG" > .current-release
  echo "$(date '+%F %T') $TAG" >> releases.log
  docker image prune -f >/dev/null
  log "Release $TAG is live"
  docker compose ps
  exit 0
fi

log "Release $TAG failed health check"
docker compose logs --tail 50 web || true

if [ -n "$previous" ] && [ "$previous" != "$TAG" ]; then
  log "Rolling back to $previous"
  start_release "$previous"
  wait_healthy && log "Rolled back to $previous"
fi
exit 1
