#!/usr/bin/env bash
# Fetch the pinned framework and release tools used by both builds and CI.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION=2.11.0
SHA256=34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e
CACHE="${ROOT}/.build"
ARCHIVE="${CACHE}/Sparkle-${VERSION}.tar.xz"
DEST="${1:?Specify a directory for Sparkle}"
mkdir -p "${CACHE}" "${DEST}"
if [[ ! -f "${ARCHIVE}" ]]; then
    PART="$(mktemp "${CACHE}/sparkle.XXXXXX")"
    trap 'rm -f "${PART}"' EXIT
    curl --fail --silent --show-error --location --proto '=https' --retry 3 --connect-timeout 15 --max-time 180 \
        "https://github.com/sparkle-project/Sparkle/releases/download/${VERSION}/Sparkle-${VERSION}.tar.xz" -o "${PART}"
    echo "${SHA256}  ${PART}" | shasum -a 256 -c -
    mv "${PART}" "${ARCHIVE}"
fi
echo "${SHA256}  ${ARCHIVE}" | shasum -a 256 -c -
tar -xf "${ARCHIVE}" -C "${DEST}"
