#!/usr/bin/env sh
set -eu

MINIO_ENDPOINT="${MINIO_ENDPOINT:-http://nginx:9000}"
: "${MINIO_ROOT_USER:?Set MINIO_ROOT_USER}"
: "${MINIO_ROOT_PASSWORD:?Set MINIO_ROOT_PASSWORD}"

log() {
  printf '[minio-setup] %s\n' "$*"
}

log "Waiting for MinIO at ${MINIO_ENDPOINT} ..."
attempts=0
until mc alias set local "${MINIO_ENDPOINT}" "${MINIO_ROOT_USER}" "${MINIO_ROOT_PASSWORD}" >/dev/null 2>&1; do
  attempts=$((attempts + 1))
  if [ "${attempts}" -ge 60 ]; then
    log "MinIO did not become ready in time"
    exit 1
  fi
  sleep 2
done
log "MinIO is ready."

for bucket in \
  gitlab-artifacts \
  gitlab-lfs \
  gitlab-uploads \
  gitlab-packages \
  gitlab-dependency-proxy \
  gitlab-terraform-state \
  gitlab-ci-secure-files \
  gitlab-pages \
  gitlab-external-diffs \
  gitlab-registry \
  runner-cache
do
  mc mb --ignore-existing "local/${bucket}" >/dev/null
  log "bucket '${bucket}' ready"
done

log "All buckets provisioned."
