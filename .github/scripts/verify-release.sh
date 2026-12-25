#!/usr/bin/env bash
set -euo pipefail

# Inputs arrive via environment variables, never interpolated into shell code.
[[ "$RELEASE_COMMIT" =~ ^[0-9a-f]{40}$ ]] || { echo 'Expected a full commit SHA' >&2; exit 1; }
[[ "$RELEASE_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Expected a stable version' >&2; exit 1; }
[[ "$(git rev-parse HEAD)" == "$RELEASE_COMMIT" && "$GITHUB_SHA" == "$RELEASE_COMMIT" ]] || { echo 'Commit mismatch' >&2; exit 1; }
for manifest in Cargo.toml crates/xieqi-python/pyproject.toml; do
  version="$(sed -nE 's/^version = "([^"]+)"$/\1/p' "$manifest")"
  [[ "$version" == "$RELEASE_VERSION" ]] || { echo "Version mismatch in $manifest" >&2; exit 1; }
done
case "$PUBLISH_REQUEST" in
  true)
    [[ "$GITHUB_REF" == refs/heads/main ]] || { echo 'Publication requires main' >&2; exit 1; }
    [[ "$(git ls-remote --exit-code origin refs/heads/main | cut -f1)" == "$RELEASE_COMMIT" ]] || { echo 'main has moved' >&2; exit 1; }
    ;;
  false) ;;
  *) echo 'Invalid publication flag' >&2; exit 1 ;;
esac
