#!/usr/bin/env bash
set -euo pipefail

fail() {
    printf 'Deploy failed: %s\n' "$*" >&2
    exit 1
}

usage() {
    printf '%s\n' 'Usage: bash scripts/deploy-termux.sh <staging|production> [image-tag] [expected-git-sha]'
}

if [[ ${1:-} == --help || ${1:-} == -h ]]; then
    usage
    exit 0
fi
if [[ $# -lt 1 || $# -gt 3 || ( $1 != staging && $1 != production ) ]]; then
    usage >&2
    exit 2
fi

target=$1
case $target in
    staging) profile_var=STAGING_SSH_PROFILE; key_var=STAGING_SSH_KEY_FILE ;;
    production) profile_var=SSH_PROFILE; key_var=PRODUCTION_SSH_KEY_FILE ;;
esac

# The launcher or command environment can select SSH settings explicitly.
unset termux_profile_override termux_key_override
if [[ -v $profile_var ]]; then
    termux_profile_override=${!profile_var}
fi
if [[ -v $key_var ]]; then
    termux_key_override=${!key_var}
fi
config=${IFECARO_DEPLOY_CONFIG:-$HOME/.config/ifecaro/deploy.sh}
if [[ -f $config ]]; then
    source "$config"
elif [[ -n ${IFECARO_DEPLOY_CONFIG:-} ]]; then
    fail "Configuration file not found: $config"
fi
ssh_profile=${termux_profile_override-${!profile_var-}}
ssh_profile=${ssh_profile:-ifecaro-$target}
ssh_key=${termux_key_override-${!key_var-}}

case $target in
    staging)
        deploy_path=${STAGING_DEPLOY_PATH:-}
        compose_file=${STAGING_DEPLOY_COMPOSE_FILE:-}
        public_url=${STAGING_PUBLIC_URL:-https://ifecaro.com/staging}
        default_tag=latest-staging
        ;;
    production)
        deploy_path=${DEPLOY_PATH:-}
        compose_file=${DEPLOY_COMPOSE_FILE:-}
        public_url=${PRODUCTION_PUBLIC_URL:-https://ifecaro.com}
        default_tag=latest
        ;;
esac

tag=${2-$default_tag}
expected_sha=${3-}
[[ $tag =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127}$ ]] || fail "Invalid image tag: $tag"
if [[ -n $expected_sha && ! $expected_sha =~ ^[0-9a-f]{40}$ ]]; then
    fail 'Expected Git SHA must be a full 40-character lowercase commit SHA.'
fi
command -v ssh >/dev/null || fail 'Install OpenSSH in Termux with pkg install openssh.'

# OpenSSH passes a command string to the VPS login shell. Quote each argument there.
image="${IFECARO_IMAGE_REPO:-ghcr.io/ifecaro/ifecaro-engine}:$tag"
remote_command='bash -s --'
for value in "$target" "$deploy_path" "$compose_file" "$image" "$expected_sha" "${public_url%/}"; do
    remote_command+=" '${value//\'/\'\\\'\'}'"
done

printf 'Deploying %s from %s via %s\n' "$target" "$image" "$ssh_profile"
ssh_options=(-T -o StrictHostKeyChecking=yes -o ConnectTimeout=15
    -o ServerAliveInterval=20 -o ServerAliveCountMax=3)
# SSH uses the local terminal for authentication prompts while stdin carries the script.
if [[ -n $ssh_key ]]; then
    [[ -r $ssh_key ]] || fail "SSH key file is not readable: $ssh_key"
    ssh_options+=(-i "$ssh_key" -o IdentitiesOnly=yes -o IdentityAgent=none
        -o ControlPath=none -o PreferredAuthentications=publickey -o BatchMode=yes)
elif ! ( : </dev/tty ) 2>/dev/null; then
    ssh_options+=(-o BatchMode=yes)
fi
exec ssh "${ssh_options[@]}" -- "$ssh_profile" "$remote_command" <<'VPS_DEPLOY'
set -euo pipefail

# Parse the full streamed script before any Docker command can read SSH stdin.
{
fail() {
    printf 'Deploy failed: %s\n' "$*" >&2
    exit 1
}

target=$1
deploy_path=$2
compose_file=$3
tagged_image=$4
expected_sha=$5
public_url=$6

for dependency in docker curl jq flock; do
    command -v "$dependency" >/dev/null || fail "Missing $dependency on the VPS."
done
compose_project="ifecaro-$target"
nginx_container=nginx
default_deploy_path=ifecaro
default_public_url=https://ifecaro.com
if [[ $target == staging ]]; then
    nginx_container=nginx-staging
    default_deploy_path=ifecaro-staging
    default_public_url+=/staging
fi
detected_project=
base_files=()
recorded_env_files=()
if [[ -z $deploy_path ]] && existing_nginx=$(docker inspect --type container "$nginx_container" 2>/dev/null); then
    labels=$(jq -ce '.[0].Config.Labels | select(.["com.docker.compose.service"] == "nginx")' \
        <<< "$existing_nginx") || fail "$nginx_container is missing its Compose service label."
    detected_project=$(jq -er '.["com.docker.compose.project"] | strings | select(length > 0)' <<< "$labels") \
        || fail "Could not detect the $target Compose project."
    if [[ $target == production && $detected_project != "$compose_project" ]]; then
        fail "$nginx_container belongs to $detected_project, expected $compose_project. Set DEPLOY_PATH to select a different production setup."
    fi
    if [[ $target == staging && $detected_project != ifecaro-staging ]]; then
        jq -e 'any(.[0].HostConfig.PortBindings["80/tcp"][]?; .HostPort == "18080")' \
            <<< "$existing_nginx" >/dev/null || fail 'Detected a custom staging project without host port 18080.'
    fi
    deploy_path=$(jq -er '.["com.docker.compose.project.working_dir"] | strings | select(startswith("/"))' <<< "$labels") \
        || fail "Could not detect the $target deployment directory."
    if [[ -z $compose_file ]]; then
        files=$(jq -r '.["com.docker.compose.project.config_files"] // ""' <<< "$labels")
        IFS=, read -r -a base_files <<< "$files"
    fi
    env_files=$(jq -r '.["com.docker.compose.project.environment_file"] // ""' <<< "$labels")
    IFS=, read -r -a recorded_env_files <<< "$env_files"
    compose_project=$detected_project
    printf 'Found %s Compose project %s in %s\n' "$target" "$compose_project" "$deploy_path"
fi
deploy_path=${deploy_path:-$default_deploy_path}
if [[ -n $compose_file || ${#base_files[@]} -eq 0 ]]; then
    base_files=("${compose_file:-docker-compose.$target.yml}")
fi
cd -- "$deploy_path" || fail "VPS deployment directory not found: $deploy_path"
[[ $public_url =~ ^https://[^/?#[:space:]]+(/[^?#[:space:]]*)?$ ]] \
    || fail 'The public URL must be an HTTPS origin or path without a query or fragment.'
public_host_and_path=${public_url#https://}
public_origin=https://${public_host_and_path%%/*}
public_path=${public_url#"$public_origin"}
case $public_path in
    *'&'*|*'"'*|*"'"*|*'<'*|*'>'*|*'\'*)
        fail 'Percent-encode ampersands, quotes, angle brackets, and backslashes in the public URL path.'
        ;;
esac

exec 9> .ifecaro-deploy.lock
flock -n 9 || fail "A deployment is already running in $PWD."

compose_files=()
has_staging_override=false
staging_override=.ifecaro-staging-nginx.compose.json
for file in "${base_files[@]}"; do
    [[ -f $file ]] || fail "VPS Compose file not found: $file"
    compose_files+=(-f "$file")
    if [[ $file -ef $staging_override ]]; then
        has_staging_override=true
    fi
done
if [[ $target == staging && -f $staging_override ]]; then
    compose_project=$(jq -er --arg default "$compose_project" '.name // $default' "$staging_override")
    if [[ $has_staging_override == false ]]; then
        compose_files+=(-f "$staging_override")
    fi
fi
if [[ $target == staging ]]; then
    [[ $compose_project =~ ^[a-z0-9][a-z0-9_-]*$ && $compose_project != ifecaro-production ]] \
        || fail "Invalid staging Compose project: $compose_project"
    [[ -z $detected_project || $detected_project == "$compose_project" ]] \
        || fail 'The staging override project differs from the existing staging Nginx project.'
fi
compose=(docker compose -p "$compose_project" "${compose_files[@]}")
if [[ -n $detected_project ]]; then
    compose+=(--project-directory "$PWD")
fi
if [[ ${#recorded_env_files[@]} -gt 0 ]]; then
    for env_file in "${recorded_env_files[@]}"; do
        [[ -f $env_file ]] || fail "VPS Compose environment file not found: $env_file"
        compose+=(--env-file "$env_file")
    done
elif [[ -f .env.$target ]]; then
    compose+=(--env-file ".env.$target")
fi

legacy_staging_project=false
if [[ $target == staging && ( $compose_project != ifecaro-staging || -n $detected_project ) ]]; then
    if [[ $compose_project != ifecaro-staging ]]; then
        legacy_staging_project=true
    fi
    project_label='{{index .Config.Labels "com.docker.compose.project"}}'
    if production_project=$(docker inspect --type container --format "$project_label" nginx 2>/dev/null); then
        [[ $compose_project != "$production_project" ]] || fail 'Staging and production Nginx share a Compose project.'
    fi
    if running_project=$(docker inspect --type container --format "$project_label" nginx-staging 2>/dev/null); then
        [[ $compose_project == "$running_project" ]] || fail 'The saved project differs from the existing staging Nginx project.'
    fi
fi

registry_auth_denied() {
    case ${1,,} in
        *'permission denied'*) return 1 ;;
        *denied*|*unauthorized*|*'authentication required'*) return 0 ;;
        *) return 1 ;;
    esac
}

public_ghcr_image() {
    case $1 in
        ghcr.io/ifecaro/ifecaro-engine:*|ghcr.io/muchobien/pocketbase|ghcr.io/muchobien/pocketbase:*|ghcr.io/muchobien/pocketbase@*) return 0 ;;
        *) return 1 ;;
    esac
}

pull_public_ghcr() (
    image=$1
    shift
    daemon_id=$(docker info --format '{{.ID}}') || fail 'Could not identify the active Docker daemon.'
    auth_config=$(mktemp -d) || fail 'Could not create temporary Docker configuration.'
    trap 'rm -rf -- "$auth_config"' EXIT
    # A placeholder prevents Docker from discovering the machine's default credential helper.
    printf '%s\n' '{"auths":{"example.invalid":{}}}' > "$auth_config/config.json" \
        || fail 'Could not initialize temporary Docker configuration.'
    unset DOCKER_AUTH_CONFIG
    anonymous_docker=(docker --config "$auth_config")
    anonymous_daemon_id=$("${anonymous_docker[@]}" info --format '{{.ID}}') \
        || fail 'Anonymous Docker configuration could not reach the active daemon.'
    [[ -n $daemon_id && $daemon_id == "$anonymous_daemon_id" ]] \
        || fail 'Anonymous Docker configuration selected a different daemon.'

    printf 'Retrying public GHCR image anonymously: %s\n' "$image"
    "${anonymous_docker[@]}" pull "$@" "$image"
)

printf 'Pulling frontend image\n'
if pull_output=$(docker pull "$tagged_image" 2>&1); then
    printf '%s\n' "$pull_output"
else
    printf '%s\n' "$pull_output" >&2
    if ! public_ghcr_image "$tagged_image" || ! registry_auth_denied "$pull_output"; then
        fail "Could not pull frontend image $tagged_image."
    fi
    pull_public_ghcr "$tagged_image"
fi
image_info=$(docker image inspect "$tagged_image")
image_environment=$(jq -r '.[0].Config.Labels["org.opencontainers.image.environment"] // ""' <<< "$image_info")
[[ $image_environment == "$target" ]] || fail "Image environment is '${image_environment:-missing}', expected '$target'."
image_digest=$(jq -er --arg repo "${tagged_image%:*}" '
    first(.[0].RepoDigests[]? | select(startswith($repo + "@sha256:")))
' <<< "$image_info") || fail "Could not resolve the registry digest for $tagged_image."

version_sha() {
    jq -er '.git_sha | select(type == "string" and test("^[0-9a-f]{40}$"))' "$@"
}

image_version=$(docker run --pull never --rm --entrypoint cat "$image_digest" /dist/version.json)
revision=$(version_sha <<< "$image_version") || fail 'The frontend image has invalid version metadata.'
if [[ -n $expected_sha && $revision != "$expected_sha" ]]; then
    fail "Image commit is $revision, expected $expected_sha."
fi
runtime_config=$(jq -r '.runtime_deployment_config == true' <<< "$image_version")
if [[ $public_url != "$default_public_url" && $runtime_config != true ]]; then
    fail "A custom $target URL requires an image with runtime deployment configuration. Rebuild the frontend image first."
fi
deployment_meta=
if [[ $runtime_config == true && ( $target == staging || $public_url != "$default_public_url" ) ]]; then
    deployment_meta="<meta name=\"ifecaro-base-path\" content=\"$public_path\">"
fi
printf 'Verified frontend commit %s (%s)\n' "$revision" "$image_digest"

# All Compose commands use the digest we just verified, even if CI moves the tag.
export FRONTEND_IMAGE=$image_digest
compose_model=$("${compose[@]}" config --format json)
jq -e --arg image "$FRONTEND_IMAGE" '
    .services.frontend.image == $image
    and any(.services.frontend.command[]?; contains("/dist"))
    and any(.services.frontend.volumes[]?; .target == "/shared")
' <<< "$compose_model" >/dev/null || fail 'Compose frontend must use the verified image and copy /dist to /shared.'
if [[ $legacy_staging_project == true ]]; then
    jq -e '.services.nginx | .container_name == "nginx-staging"
        and any(.ports[]?; .target == 80 and (.published | tostring) == "18080")' \
        <<< "$compose_model" >/dev/null || fail 'Saved staging project must define nginx-staging on host port 18080.'
elif [[ -n $detected_project ]]; then
    jq -e --arg container "$nginx_container" '.services.nginx.container_name == $container' \
        <<< "$compose_model" >/dev/null || fail "Detected $target Compose files must define $nginx_container."
fi

if pull_output=$("${compose[@]}" pull pocketbase 2>&1); then
    printf '%s\n' "$pull_output"
else
    printf '%s\n' "$pull_output" >&2
    pocketbase_image=$(jq -r '.services.pocketbase.image // ""' <<< "$compose_model")
    if ! public_ghcr_image "$pocketbase_image" || ! registry_auth_denied "$pull_output"; then
        fail 'Could not pull the PocketBase image.'
    fi
    pocketbase_platform=$(jq -r '.services.pocketbase.platform // ""' <<< "$compose_model")
    pull_options=()
    if [[ -n $pocketbase_platform ]]; then
        pull_options+=(--platform "$pocketbase_platform")
    fi
    pull_public_ghcr "$pocketbase_image" "${pull_options[@]}"
fi
"${compose[@]}" pull nginx
if ! "${compose[@]}" up -d --pull never --no-build; then
    "${compose[@]}" ps -a >&2 || true
    fail 'Compose failed to start the services.'
fi

# Serve the app at its public mount point regardless of the build prefix.
if [[ $target == staging || -n $deployment_meta ]]; then
    "${compose[@]}" run -T -i --rm --no-deps --pull never --entrypoint sh frontend -s -- "$public_path" "$deployment_meta" <<'FRONTEND_INDEX'
set -eu
cd /shared

escape_replacement() {
    printf '%s' "$1" | sed 's/[\\&#]/\\&/g'
}

prefix=$(escape_replacement "$1")
built_prefix='((\./)?staging/)?(\./)?'
sed -i -E "s#([\"'=])/${built_prefix}(assets/|tailwind\.css|manifest\.json)#\1${prefix}/\5#g" index.html
if [ -n "$2" ]; then
    meta_tag=$(escape_replacement "$2")
    sed -i -E \
        -e 's#<meta name="ifecaro-base-path" content="[^"]*">##g' \
        -e "s#(<head([[:space:]][^>]*)?>)#\1${meta_tag}#" index.html
    grep -Fq -- "$2" index.html
else
    sed -i -E \
        -e 's|https://ifecaro.com/db/api|https://ifecaro.com/staging/db/api|g' \
        -e 's|"/db/api"|"/staging/db/api"|g' -e "s|'/db/api'|'/staging/db/api'|g" index.html
fi

root_asset="(['\"])/${built_prefix}assets/"
for loader in assets/ifecaro-*.js; do
    [ -f "$loader" ] || continue
    grep -Eq "$root_asset" "$loader" || continue

    patched_loader=$(mktemp assets/.staging-loader.XXXXXX)
    sed -E "s#$root_asset#\1${prefix}/assets/#g" "$loader" > "$patched_loader"
    if cmp -s "$loader" "$patched_loader"; then
        rm -f "$patched_loader"
        continue
    fi

    # Give corrected bundles a new URL so an already cached loader cannot be reused.
    fingerprint=$(sha256sum "$patched_loader" | cut -c1-12)
    published_loader="${loader%.js}-staging-$fingerprint.js"
    chmod 644 "$patched_loader"
    mv "$patched_loader" "$published_loader"
    sed -i "s#${loader%.js}\.js#$published_loader#g" index.html
done
FRONTEND_INDEX
fi

"${compose[@]}" ps -a
nginx_version=$("${compose[@]}" exec -T nginx cat /usr/share/nginx/html/version.json)
nginx_sha=$(version_sha <<< "$nginx_version") || fail 'Nginx has invalid version metadata.'
[[ $nginx_sha == "$revision" ]] || fail "Nginx is serving $nginx_sha, expected $revision."

checks=$(mktemp -d)
trap 'rm -rf -- "$checks"' EXIT

fetch_public() {
    local url=$1 file=$2 content_pattern=${3:-} response status content_type
    response=$(curl -sS --max-time 15 -H 'Cache-Control: no-cache' -o "$file" -w '%{http_code} %{content_type}' -- "$url") || return 1
    status=${response%% *}
    content_type=${response#* }
    if [[ $status != 200 ]]; then
        printf 'Expected HTTP 200 from %s, received %s\n' "$url" "$status" >&2
        return 1
    fi
    if [[ -n $content_pattern && ! $content_type =~ $content_pattern ]]; then
        printf 'Unexpected content type from %s: %s\n' "$url" "$content_type" >&2
        return 1
    fi
}

frontend_asset_url() {
    local reference=$1 directory=$2 url path
    case $reference in
        https://*) url=$reference ;;
        //*) url="https:$reference" ;;
        /*) url="$public_origin$reference" ;;
        *) url="$directory/$reference" ;;
    esac
    path=${url%%[?#]*}
    if [[ $url != "$public_url/"* || $path == *'/../'* || $path == */.. || ${path,,} == *'%2e'* || $path == *\\* ]]; then
        printf '%s asset points outside the %s URL: %s\n' "${target^}" "$target" "$url" >&2
        return 1
    fi
    printf '%s\n' "$url"
}

verify_frontend_assets() {
    local loader_ref loader_url loader_path wasm_ref wasm_url
    fetch_public "$public_url/" "$checks/index.html" '^text/html' || return 1
    if [[ -n $deployment_meta ]] && ! grep -Fq -- "$deployment_meta" "$checks/index.html"; then
        printf 'Public %s page lacks the routing and API configuration for %s.\n' "$target" "$public_url" >&2
        return 1
    fi
    loader_ref=$(jq -Rers '
        [scan("<script\\b[^>]*[[:space:]]src[[:space:]]*=[[:space:]]*[\"\\x27]([^\"\\x27]+)[\"\\x27]") | .[0]
            | select(test("(^|/)ifecaro[^/]*\\.js(\\?|$)"))][0] // empty
    ' "$checks/index.html") || { printf '%s HTML is missing the frontend loader.\n' "${target^}" >&2; return 1; }
    loader_url=$(frontend_asset_url "$loader_ref" "$public_url") || return 1
    fetch_public "$loader_url" "$checks/frontend.js" '^(application|text)/javascript([;[:space:]]|$)' || return 1

    wasm_ref=$(jq -Rrs '
        [scan("module_or_path[[:space:]]*:[[:space:]]*[\"\\x27]([^\"\\x27]+\\.wasm(?:\\?[^\"\\x27]*)?)[\"\\x27]") | .[0]][0] // ""
    ' "$checks/frontend.js") || return 1
    if [[ -n $wasm_ref ]]; then
        loader_path=${loader_url%%[?#]*}
        wasm_url=$(frontend_asset_url "$wasm_ref" "${loader_path%/*}") || return 1
        fetch_public "$wasm_url" "$checks/frontend.wasm" '^application/wasm([;[:space:]]|$)' || return 1
    fi
}

verify_public() {
    local public_sha
    fetch_public "$public_url/version.json" "$checks/version.json" || return 1
    public_sha=$(version_sha "$checks/version.json") || return 1
    if [[ $public_sha != "$revision" ]]; then
        printf 'Public site is serving %s, expected %s\n' "$public_sha" "$revision" >&2
        return 1
    fi
    fetch_public "$public_url/db/api/health" "$checks/health.json" || return 1
    jq -e '.code == 200' "$checks/health.json" >/dev/null || return 1
    verify_frontend_assets
}

for attempt in 1 2 3 4 5; do
    if verify_public; then
        printf 'Deployed %s at %s (commit %s, PocketBase healthy)\n' "$target" "$public_url" "$revision"
        exit 0
    fi
    if [[ $attempt != 5 ]]; then
        sleep 2
    fi
done
fail 'Compose started the services, but public version, PocketBase, or frontend verification failed.'
} </dev/null
VPS_DEPLOY
