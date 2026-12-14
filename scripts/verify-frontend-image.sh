#!/usr/bin/env bash
# Verify the published digest without starting the image or moving a release tag.
set -euo pipefail
ref=$1
target=$2
sha=$3
version=$4
case $target in
    staging) mount=/staging ;;
    production) mount= ;;
    *) exit 2 ;;
esac
[[ $ref =~ @sha256:[0-9a-f]{64}$ && $sha =~ ^[0-9a-f]{40}$ && -n $version ]]
docker pull "$ref"
docker image inspect "$ref" | jq -e --arg env "$target" --arg sha "$sha" --arg version "$version" '
    .[0].Config.Labels | .["org.opencontainers.image.environment"] == $env
        and .["org.opencontainers.image.revision"] == $sha
        and .["org.opencontainers.image.version"] == $version'
tmp=$(mktemp -d)
container=
cleanup() {
    if [[ -n $container ]]; then docker rm "$container" >/dev/null; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
container=$(docker create --network none "$ref")
docker cp "$container:/dist/version.json" "$tmp/version.json"
docker cp "$container:/dist/index.html" "$tmp/index.html"
jq -e --arg sha "$sha" --arg version "$version" '
    .git_sha == $sha and .app_version == $version and .runtime_deployment_config == true
' "$tmp/version.json"
grep -Fq -- "<meta name=\"ifecaro-base-path\" content=\"$mount\">" "$tmp/index.html"
printf 'Verified %s %s (%s) at %s\n' "$target" "$version" "$sha" "$ref"
