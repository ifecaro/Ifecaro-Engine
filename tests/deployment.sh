#!/usr/bin/env bash
# Real Compose interpolation, isolated SSH / Docker runtime / HTTP fixtures.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cargo build --quiet --manifest-path tools/deploy-remote/Cargo.toml --target-dir "$tmp/target"
export HOME=$tmp REAL_DOCKER DEPLOY_ENV_FILE=/dev/null
REAL_DOCKER=$(command -v docker)
export STAGING_SSH_PROFILE=fixture STAGING_DEPLOY_PATH="$tmp/reader's staging"
export DEPLOY_PATH="$tmp/production" SSH_PROFILE=fixture
export PB_ENCRYPTION_KEY=00000000000000000000000000000000
export DEPLOY_EXPECTED_GIT_SHA=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
export DIGEST=sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
export REF=ghcr.io/ifecaro/ifecaro-engine@$DIGEST
export PATH="$tmp/bin:$PATH"
mkdir -p "$tmp/bin" "$STAGING_DEPLOY_PATH" "$DEPLOY_PATH"
cp -R nginx docker-compose.staging.yml "$STAGING_DEPLOY_PATH"
cp -R nginx docker-compose.production.yml "$DEPLOY_PATH"

# No credentials or daemon are required.
for target in staging production deploy; do
    "$REAL_DOCKER" compose --env-file /dev/null -p "test-$target" \
        -f "$root/docker-compose.$target.yml" config --format json |
        jq -e --arg target "$target" '
            ($target == "production") as $prod |
            .services as $s |
            $s.frontend.image == ("ghcr.io/ifecaro/ifecaro-engine:" + (if $prod then "latest" else "latest-staging" end))
            and ([$s.nginx.image,$s.pocketbase.image] | all(test("@sha256:[0-9a-f]{64}$")))
            and $s.frontend.depends_on.pocketbase.condition == "service_healthy"
            and (if $prod then $s.pocketbase.ports[0].host_ip == "127.0.0.1"
                else $s.pocketbase.ports[0].published == "18090" end)' >/dev/null
done

cat > "$tmp/bin/ssh" <<'SH'
#!/usr/bin/env bash
set -eu
[[ ${*: -2:1} == fixture && $* == *StrictHostKeyChecking=yes* && $* != */root/.ssh/id_rsa* ]]
exec bash -c "${!#}"
SH
cat > "$tmp/bin/docker" <<'SH'
#!/usr/bin/env bash
set -eu
sha=$DEPLOY_EXPECTED_GIT_SHA
case "$*" in
    "pull ghcr.io/ifecaro/ifecaro-engine:latest-staging") ;;
    "image inspect ghcr.io/ifecaro/ifecaro-engine:latest-staging")
        printf '[{"RepoDigests":["%s"]}]\n' "$REF" ;;
    "image inspect $REF") ;;
    "image inspect --format "*"$REF")
        printf '{"org.opencontainers.image.environment":"%s","org.opencontainers.image.revision":"%s"}\n' \
            "${IMAGE_ENV:-staging}" "${LABEL_SHA:-$sha}" ;;
    "run --network none --pull never --rm --entrypoint cat $REF /dist/version.json")
        printf '{"git_sha":"%s","runtime_deployment_config":true}\n' "${FILE_SHA:-$sha}" ;;
    "compose "*" config --format json")
        [[ $FRONTEND_IMAGE == "$REF" ]]
        exec "$REAL_DOCKER" "$@" ;;
    "ps -aq --filter label=com.docker.compose.service=nginx") echo web ;;
    "ps -aq --filter label=com.docker.compose.service=pocketbase") echo db ;;
    "ps -aq --filter label=com.docker.compose.service=frontend") ;;
    "inspect --type container --format "*" web")
        printf '{"project":"%s","service":"nginx","name":"/nginx-staging","running":true,"mounts":[{"Name":"ifecaro-staging_frontend_assets_staging","Destination":"/usr/share/nginx/html"}]}\n' "${OWNER:-ifecaro-staging}" ;;
    "inspect --type container --format "*" db")
        printf '{"project":"ifecaro-production","service":"pocketbase","name":"/pocketbase","mounts":[{"Source":"%s/data","Destination":"/pb_data"}]}\n' "$DEPLOY_PATH" ;;
    "compose "*" pull pocketbase"|"compose "*" pull nginx"|"compose "*" up -d --pull never --no-build")
        echo stack >> "$HOME/changes" ;;
    "compose "*" run "*" --no-deps --pull never "*" --entrypoint sh frontend "*)
        [[ $FRONTEND_IMAGE == "$REF" ]]
        cat > "$HOME/publish"
        echo frontend >> "$HOME/changes" ;;
    "compose "*" ps -a") ;;
    "compose "*" exec -T nginx cat /usr/share/nginx/html/version.json")
        printf '{"git_sha":"%s"}\n' "${NGINX_SHA:-$sha}" ;;
    *) echo "Unexpected Docker command $1 $2" >&2; exit 1 ;;
esac
SH
cat > "$tmp/bin/curl" <<'SH'
#!/usr/bin/env bash
set -eu
while [[ $1 != -o ]]; do shift; done
out=$2
base=https://ifecaro.com
prefix=/staging
if [[ ${IMAGE_ENV:-staging} == production ]]; then prefix=; fi
case "${!#}" in
    "$base$prefix/version.json") printf '{"git_sha":"%s"}' "$DEPLOY_EXPECTED_GIT_SHA" > "$out"; type=application/json ;;
    "$base$prefix/db/api/health") echo '{"code":200}' > "$out"; type=application/json ;;
    "$base$prefix/") printf '<meta name="ifecaro-base-path" content="%s"><script src="%s/ifecaro.js"></script>' "$prefix" "$prefix" > "$out"; type=text/html ;;
    "$base$prefix/tailwind.css") type=text/css ;;
    "$base$prefix/ifecaro.js") printf 'module_or_path:"%s/test.wasm"' "$prefix" > "$out"; type=application/javascript ;;
    "$base$prefix/test.wasm") type=${WASM_TYPE:-application/wasm} ;;
    *) exit 1 ;;
esac
printf '200 %s' "$type"
SH
printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/sleep"
chmod +x "$tmp"/bin/*
cd "$tmp"
reject() {
    local reason=$1
    shift
    : > changes
    if "$@" >result 2>&1 || [[ -s changes ]] || ! grep -Fq -- "$reason" result; then
        cat result >&2
        echo "Expected rejection before deployment: $reason" >&2
        exit 1
    fi
    ! grep -Fq "$PB_ENCRYPTION_KEY" result
}
termux=(bash "$root/scripts/deploy-termux.sh" staging)
recovery=("${termux[@]}" "$DIGEST" "$DEPLOY_EXPECTED_GIT_SHA" --frontend-only)
reject 'immutable digest' "${termux[@]}" latest-staging "$DEPLOY_EXPECTED_GIT_SHA" --frontend-only
reject 'Image environment' env IMAGE_ENV=production "${recovery[@]}"
reject 'revision label' env LABEL_SHA=wrong "${recovery[@]}"
reject 'invalid version metadata' env FILE_SHA=invalid "${recovery[@]}"
reject 'Image commit' "${termux[@]}" "$DIGEST" cccccccccccccccccccccccccccccccccccccccc
reject 'Public URL conflicts' env STAGING_PUBLIC_URL=https://ifecaro.com "${termux[@]}"
reject 'Public URL conflicts' env STAGING_PUBLIC_URL=https://IFECARO.COM.:443/ "${termux[@]}"
reject 'Public URL conflicts' env STAGING_PUBLIC_URL=https://ifecaro.com/staging/extra "${termux[@]}"
reject 'Invalid public URL mount' env STAGING_PUBLIC_URL=https://example.test/test/.. "${termux[@]}"
reject '32-byte' env PB_ENCRYPTION_KEY=short "${termux[@]}"
reject 'Missing Nginx' env NGINX_CONF_PATH=./absent.conf "${termux[@]}"
reject 'Missing Nginx' env NGINX_CONF_PATH=./nginx/conf.d "${termux[@]}"
reject 'different service names' env NGINX_CONTAINER_NAME=nginx-alias "${termux[@]}"
reject 'frontend volume' env OWNER=ifecaro-production "${recovery[@]}"
reject 'overlapping PocketBase' env PB_DATA_DIR="$DEPLOY_PATH/data" "${termux[@]}"
mkdir -p "$DEPLOY_PATH/data"
ln -s "$DEPLOY_PATH/data" "$tmp/alias"
reject 'overlapping PocketBase' env PB_DATA_DIR="$tmp/alias/nested" "${termux[@]}"
reject 'reserved for the other' env NGINX_CONTAINER_NAME=nginx "${termux[@]}"

production=(bash "$root/scripts/deploy-termux.sh" production "$DIGEST" "$DEPLOY_EXPECTED_GIT_SHA")
reject 'Public URL conflicts' env PRODUCTION_PUBLIC_URL=https://ifecaro.com/staging "${production[@]}"
reject 'Image environment' "${production[@]}"
IMAGE_ENV=production "${production[@]}" >result
grep -q 'Deployed production' result
grep -q stack changes
: > changes
"${termux[@]}" >result
grep -q 'Deployed staging' result
grep -q stack changes
for launcher in termux rust; do
    : > changes
    if [[ $launcher == termux ]]; then
        "${recovery[@]}" >result
    else
        FRONTEND_IMAGE=$REF "$tmp/target/debug/deploy-remote" staging --frontend-only >result
    fi
    [[ $(cat changes) == frontend ]]
    grep -q 'Deployed staging' result
    grep -q 'mv -f' publish
done
if WASM_TYPE=text/html "${recovery[@]}" >result 2>&1; then exit 1; fi
grep -q 'Public verification failed' result
if NGINX_SHA=invalid "${recovery[@]}" >result 2>&1; then exit 1; fi
grep -q 'Nginx has invalid version metadata' result
echo 'Compose, deployment guards and frontend-only checks passed'
