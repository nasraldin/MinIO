#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_NAME="${COMPOSE_PROJECT_NAME:-minio-e2e}"
ENV_FILE="$(mktemp "${TMPDIR:-/tmp}/minio-e2e.XXXXXX")"

cleanup() {
  if [[ "${KEEP_STACK:-0}" == "1" ]]; then
    echo "KEEP_STACK=1 set; leaving Docker Compose project '${PROJECT_NAME}' running."
    echo "Clean it up with: docker compose --env-file '${ENV_FILE}' -p '${PROJECT_NAME}' down -v --remove-orphans"
    return
  fi

  docker compose --env-file "${ENV_FILE}" -f "${ROOT_DIR}/docker-compose.yml" -p "${PROJECT_NAME}" down -v --remove-orphans >/dev/null 2>&1 || true
  rm -f "${ENV_FILE}"
}
trap cleanup EXIT

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Missing required command: $1" >&2
    exit 1
  fi
}

require_command docker
require_command openssl
docker compose version >/dev/null

E2E_ROOT_USER="e2eadmin$(openssl rand -hex 4)"
E2E_ROOT_PASSWORD="$(openssl rand -hex 32)"

cat >"${ENV_FILE}" <<ENV
MINIO_ROOT_USER=${E2E_ROOT_USER}
MINIO_ROOT_PASSWORD=${E2E_ROOT_PASSWORD}
MINIO_SERVER_URL=http://localhost:19000
MINIO_BROWSER_REDIRECT_URL=http://localhost:19001
S3_PORT=19000
CONSOLE_PORT=19001
MINIO_IMAGE=quay.io/minio/minio:RELEASE.2025-09-07T16-13-09Z
MC_IMAGE=quay.io/minio/mc:RELEASE.2025-08-13T08-35-41Z
NGINX_IMAGE=nginx:1.31.2-alpine
ENV

echo "Starting MinIO cluster..."
docker compose --env-file "${ENV_FILE}" -f "${ROOT_DIR}/docker-compose.yml" -p "${PROJECT_NAME}" up -d --wait nginx

if [[ "${PROVISION_BUCKETS:-0}" == "1" ]]; then
  echo "Provisioning buckets..."
  docker compose --env-file "${ENV_FILE}" -f "${ROOT_DIR}/docker-compose.yml" -p "${PROJECT_NAME}" run --rm --no-deps mc '/scripts/provision-buckets.sh'
fi

echo "Running S3 object workflow..."
docker compose --env-file "${ENV_FILE}" -f "${ROOT_DIR}/docker-compose.yml" -p "${PROJECT_NAME}" run --rm --no-deps mc '
set -eu

alias_name="local"
bucket="e2e-bucket"
object="e2e-object.txt"
payload="minio e2e payload"

mc alias set "${alias_name}" http://nginx:9000 "${MINIO_ROOT_USER}" "${MINIO_ROOT_PASSWORD}" >/dev/null
mc mb --ignore-existing "${alias_name}/${bucket}" >/dev/null
printf "%s\n" "${payload}" >/tmp/payload.txt
mc cp /tmp/payload.txt "${alias_name}/${bucket}/${object}" >/dev/null

downloaded="$(mc cat "${alias_name}/${bucket}/${object}")"
if [ "${downloaded}" != "${payload}" ]; then
  echo "Downloaded object content did not match uploaded payload." >&2
  exit 1
fi

mc stat "${alias_name}/${bucket}/${object}" >/dev/null
mc rm --force "${alias_name}/${bucket}/${object}" >/dev/null
mc rb --force "${alias_name}/${bucket}" >/dev/null
'

echo "End-to-end MinIO test passed."
