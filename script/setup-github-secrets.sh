#!/usr/bin/env bash
# Uploads the signing credentials from .env to the GitHub Secrets that .github/workflows/release.yml uses.
# The values are passed via stdin and never printed.
#
# Usage: ./script/setup-github-secrets.sh [--repo owner/name]
cd "$(dirname "$0")/.."
set -euo pipefail
# Don't source setup.sh. It removes gh from PATH

repo='belizariogr/aerospace-repack'
while test $# -gt 0; do
    case $1 in
        --repo) repo="$2"; shift 2;;
        *) echo "Unknown option $1" > /dev/stderr; exit 1;;
    esac
done

if ! test -f .env; then echo ".env is missing. See .env.example" > /dev/stderr; exit 1; fi
source ./.env

names=(MACOS_P12_PASSWORD MACOS_CODESIGN_IDENTITY MACOS_TEAM_ID MACOS_NOTARY_APPLE_ID MACOS_NOTARY_PASSWORD)
for name in MACOS_P12_FILE "${names[@]}"; do
    if test -z "${!name:-}"; then echo "$name is not set in .env" > /dev/stderr; exit 1; fi
done
if ! test -f "$MACOS_P12_FILE"; then echo "MACOS_P12_FILE doesn't exist" > /dev/stderr; exit 1; fi

for name in "${names[@]}"; do
    printf '%s' "${!name}" | gh secret set "$name" --repo "$repo"
done
/usr/bin/base64 -i "$MACOS_P12_FILE" | gh secret set MACOS_P12_BASE64 --repo "$repo"
