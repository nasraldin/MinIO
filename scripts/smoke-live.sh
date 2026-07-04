#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ ! -f "${ROOT_DIR}/.env" ]]; then
  echo "Missing .env. Copy .env.example to .env and set credentials first." >&2
  exit 1
fi

S3_PORT_VALUE="9000"
while IFS='=' read -r key value; do
  case "${key}" in
    S3_PORT) S3_PORT_VALUE="${value}" ;;
  esac
done <"${ROOT_DIR}/.env"

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Missing required command: $1" >&2
    exit 1
  fi
}

require_command curl
require_command docker
docker compose version >/dev/null

echo "Checking host-facing health endpoints..."
curl -fsS "http://localhost:${S3_PORT_VALUE}/minio/health/live" >/dev/null
curl -fsS "http://localhost:${S3_PORT_VALUE}/minio/health/ready" >/dev/null

echo "Provisioning required buckets..."
docker compose --env-file "${ROOT_DIR}/.env" -f "${ROOT_DIR}/docker-compose.yml" run --rm --no-deps mc '/scripts/provision-buckets.sh'

echo "Checking cluster state and S3 object workflow..."
docker compose --env-file "${ROOT_DIR}/.env" -f "${ROOT_DIR}/docker-compose.yml" run --rm --no-deps mc '
set -eu

alias_name="live"
bucket="live-smoke-test"
object="smoke-object.txt"
payload="live MinIO smoke payload"

mc alias set "${alias_name}" http://nginx:9000 "${MINIO_ROOT_USER}" "${MINIO_ROOT_PASSWORD}" >/dev/null
mc admin info "${alias_name}"

for required_bucket in \
  "${GITLAB_OBJECT_BUCKET_ARTIFACTS:-gitlab-artifacts}" \
  "${GITLAB_OBJECT_BUCKET_LFS:-gitlab-lfs}" \
  "${GITLAB_OBJECT_BUCKET_UPLOADS:-gitlab-uploads}" \
  "${GITLAB_OBJECT_BUCKET_PACKAGES:-gitlab-packages}" \
  "${GITLAB_OBJECT_BUCKET_DEPENDENCY_PROXY:-gitlab-dependency-proxy}" \
  "${GITLAB_OBJECT_BUCKET_TERRAFORM_STATE:-gitlab-terraform-state}" \
  "${GITLAB_OBJECT_BUCKET_CI_SECURE_FILES:-gitlab-ci-secure-files}" \
  "${GITLAB_OBJECT_BUCKET_PAGES:-gitlab-pages}" \
  "${GITLAB_OBJECT_BUCKET_EXTERNAL_DIFFS:-gitlab-external-diffs}" \
  "${GITLAB_OBJECT_BUCKET_REGISTRY:-gitlab-registry}" \
  "${RUNNER_CACHE_BUCKET:-runner-cache}"
do
  mc stat "${alias_name}/${required_bucket}" >/dev/null
done

mc rm --recursive --force "${alias_name}/${bucket}" >/dev/null 2>&1 || true
mc rb --force "${alias_name}/${bucket}" >/dev/null 2>&1 || true
mc mb "${alias_name}/${bucket}" >/dev/null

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

echo "Live MinIO smoke test passed."
