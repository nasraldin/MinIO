#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${ROOT_DIR}/.env"
EXAMPLE_FILE="${ROOT_DIR}/.env.example"

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Missing required command: $1" >&2
    exit 1
  fi
}

require_command awk
require_command openssl

if [[ ! -f "${EXAMPLE_FILE}" ]]; then
  echo "Missing ${EXAMPLE_FILE}" >&2
  exit 1
fi

if [[ ! -f "${ENV_FILE}" ]]; then
  cp "${EXAMPLE_FILE}" "${ENV_FILE}"
  chmod 600 "${ENV_FILE}"
  echo "Created .env from .env.example"
fi

has_key() {
  local key="$1"
  awk -F= -v key="${key}" '$1 == key { found = 1 } END { exit(found ? 0 : 1) }' "${ENV_FILE}"
}

get_value() {
  local key="$1"
  awk -F= -v key="${key}" '$1 == key { sub(/^[^=]*=/, ""); print; exit }' "${ENV_FILE}"
}

set_key() {
  local key="$1"
  local value="$2"
  local tmp_file
  tmp_file="$(mktemp "${TMPDIR:-/tmp}/minio-env.XXXXXX")"

  awk -v key="${key}" -v value="${value}" '
    BEGIN { updated = 0 }
    index($0, key "=") == 1 {
      print key "=" value
      updated = 1
      next
    }
    { print }
    END {
      if (!updated) {
        print key "=" value
      }
    }
  ' "${ENV_FILE}" >"${tmp_file}"

  mv "${tmp_file}" "${ENV_FILE}"
  chmod 600 "${ENV_FILE}"
}

while IFS= read -r line; do
  case "${line}" in
    "" | \#*) continue ;;
    *=*)
      key="${line%%=*}"
      if ! has_key "${key}"; then
        printf '%s\n' "${line}" >>"${ENV_FILE}"
      fi
      ;;
  esac
done <"${EXAMPLE_FILE}"

root_user="$(get_value MINIO_ROOT_USER || true)"
root_password="$(get_value MINIO_ROOT_PASSWORD || true)"

if [[ -z "${root_user}" ]]; then
  set_key MINIO_ROOT_USER "minioadmin$(openssl rand -hex 4)"
elif [[ "${root_user}" == "minioadmin" ]]; then
  echo "Warning: MINIO_ROOT_USER uses MinIO's default username. Keeping existing .env value." >&2
fi

if [[ -z "${root_password}" ]]; then
  set_key MINIO_ROOT_PASSWORD "$(openssl rand -hex 32)"
elif [[ "${root_password}" == "minioadmin" ]]; then
  echo "Warning: MINIO_ROOT_PASSWORD uses MinIO's default password. Keeping existing .env value." >&2
fi

echo ".env is ready"
