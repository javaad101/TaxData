#!/bin/sh
#
#  fetch_seed_db.sh
#  TaxCode
#
#  Created by Javaad Ali.
#  Copyright © 2026 Javaad Ali. All rights reserved.
#

set -euo pipefail

SEED_TAG="${TAXCODE_SEED_TAG:-v1.0.0}"
SEED_REPO="${TAXCODE_SEED_REPO:-javaad101/TaxData}"
SEED_ASSET="taxlaw-seed.sqlite.zlib"
EXPECTED_SHA256="ac09b84ed20eadb4d82b359e03a7a0e7c2c06a34e0096ed9e6432ecd006130b1"

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
DEST_DIR="${SRCROOT:-${SCRIPT_DIR}/..}/Resources"
DEST_FILE="${DEST_DIR}/${SEED_ASSET}"

mkdir -p "${DEST_DIR}"

if [ -f "${DEST_FILE}" ]; then
  ACTUAL_SHA256="$(shasum -a 256 "${DEST_FILE}" | awk '{print $1}')"
  if [ "${ACTUAL_SHA256}" = "${EXPECTED_SHA256}" ]; then
    exit 0
  fi
  echo "note: Existing ${DEST_FILE} checksum mismatch (${ACTUAL_SHA256}); re-downloading ${SEED_TAG} asset..."
fi

TMP_FILE="${DEST_FILE}.downloading.$$"
trap 'rm -f "${TMP_FILE}"' EXIT

DOWNLOAD_URL="https://github.com/${SEED_REPO}/releases/download/${SEED_TAG}/${SEED_ASSET}"
echo "Downloading ${SEED_ASSET} from ${DOWNLOAD_URL}..."

if ! curl -fsSL --retry 3 --retry-delay 2 -o "${TMP_FILE}" "${DOWNLOAD_URL}"; then
  if command -v gh >/dev/null 2>&1; then
    echo "Direct download failed; trying gh release download..."
    gh release download "${SEED_TAG}" --repo "${SEED_REPO}" --pattern "${SEED_ASSET}" --output "${TMP_FILE}" --clobber
  else
    echo "error: Failed to download ${DOWNLOAD_URL} and gh CLI is not available." >&2
    exit 1
  fi
fi

ACTUAL_SHA256="$(shasum -a 256 "${TMP_FILE}" | awk '{print $1}')"
if [ "${ACTUAL_SHA256}" != "${EXPECTED_SHA256}" ]; then
  echo "error: SHA-256 mismatch for ${SEED_ASSET}: expected ${EXPECTED_SHA256}, got ${ACTUAL_SHA256}" >&2
  exit 1
fi

mv "${TMP_FILE}" "${DEST_FILE}"
echo "Verified ${DEST_FILE} (${ACTUAL_SHA256})."
