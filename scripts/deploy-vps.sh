#!/usr/bin/env bash
# Streamed to the VPS by both launchers. Keep the enclosing block so Docker
# commands cannot consume any remaining script on SSH stdin.
set -euo pipefail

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
frontend_script=$7
mode=$8
[[ $target == staging || $target == production ]] || fail 'Unknown deployment environment.'
[[ $mode == stack || $mode == frontend-only ]] || fail 'Unknown deployment mode.'
if [[ $mode == frontend-only && ( $tagged_image != *@sha256:* || -z $expected_sha ) ]]; then
    fail 'Frontend-only deployment requires an immutable digest and expected commit.'
fi
if [[ -n $expected_sha && ! $expected_sha =~ ^[0-9a-f]{40}$ ]]; then
    fail 'Expected Git SHA must be a full 40-character lowercase commit SHA.'
fi

for dependency in docker curl jq flock realpath; do
    command -v "$dependency" >/dev/null || fail "Missing $dependency on the VPS."
done
compose_project=${9:-ifecaro-$target}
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
authority=${public_host_and_path%%/*}
[[ $authority != *@* && $authority != *\\* && $authority != *%* ]] || fail 'Invalid public URL host.'
if [[ $public_path == *//* || $public_path/ == */./* || $public_path/ == */../* ||
      ${public_path,,} == *%2e* || ${public_path,,} == *%2f* ]]; then
    fail 'Invalid public URL mount.'
fi
# Match the browser's deployment_mount checks before changing any volume.
if [[ $target == staging && -z $public_path && ${authority,,} =~ ^ifecaro\.com\.*(:[0-9]+)?$ ]] ||
   [[ $public_path == /staging/* || ( $target == production && $public_path == /staging ) ]]; then
    fail 'Public URL conflicts with deployment environment.'
fi
case $public_path in
    *'&'*|*'"'*|*"'"*|*'<'*|*'>'*|*\\*)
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
[[ $compose_project =~ ^[a-z0-9][a-z0-9_-]*$ ]] || fail 'Invalid Compose project.'
if [[ $target == production ]]; then
    [[ $compose_project != ifecaro-staging ]] || fail 'Refusing staging project for production.'
else
    [[ $compose_project != ifecaro-production ]] || fail 'Refusing production project for staging.'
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
    if [[ $compose_project != ifecaro-staging && ( -n $detected_project || -f $staging_override ) ]]; then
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
        ghcr.io/ifecaro/ifecaro-engine:*|ghcr.io/ifecaro/ifecaro-engine@*|ghcr.io/muchobien/pocketbase|ghcr.io/muchobien/pocketbase:*|ghcr.io/muchobien/pocketbase@*) return 0 ;;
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
if [[ $tagged_image == *@sha256:* ]] && docker image inspect "$tagged_image" >/dev/null 2>&1; then
    printf 'Using cached frontend digest %s\n' "$tagged_image"
elif pull_output=$(docker pull "$tagged_image" 2>&1); then
    printf '%s\n' "$pull_output"
else
    printf '%s\n' "$pull_output" >&2
    if ! public_ghcr_image "$tagged_image" || ! registry_auth_denied "$pull_output"; then
        fail "Could not pull frontend image $tagged_image."
    fi
    pull_public_ghcr "$tagged_image"
fi
# Resolve a mutable tag exactly once. Check the pinned object, not the tag.
if [[ $tagged_image == *@* ]]; then
    image_digest=$tagged_image
else
    image_digest=$(docker image inspect "$tagged_image" | jq -er --arg repo "${tagged_image%:*}" '
        first(.[0].RepoDigests[]? | select(startswith($repo + "@sha256:")))
    ') || fail "Could not resolve the registry digest for $tagged_image."
fi
[[ $image_digest =~ @sha256:[0-9a-f]{64}$ ]] || fail 'Invalid frontend image digest.'
labels=$(docker image inspect --format '{{json .Config.Labels}}' "$image_digest")
image_environment=$(jq -r '.["org.opencontainers.image.environment"] // ""' <<< "$labels")
[[ $image_environment == "$target" ]] || fail "Image environment is '${image_environment:-missing}', expected '$target'."

version_sha() {
    jq -er '.git_sha | select(type == "string" and test("^[0-9a-f]{40}$"))' "$@"
}

image_version=$(docker run --network none --pull never --rm --entrypoint cat "$image_digest" /dist/version.json)
revision=$(version_sha <<< "$image_version") || fail 'The frontend image has invalid version metadata.'
jq -e --arg revision "$revision" '.["org.opencontainers.image.revision"] == $revision' \
    <<< "$labels" >/dev/null || fail 'Image revision label disagrees with version.json.'
if [[ -n $expected_sha && $revision != "$expected_sha" ]]; then
    fail "Image commit is $revision, expected $expected_sha."
fi
runtime_config=$(jq -r '.runtime_deployment_config == true' <<< "$image_version")
if [[ $public_url != "$default_public_url" && $runtime_config != true ]]; then
    fail "A custom $target URL requires an image with runtime deployment configuration. Rebuild the frontend image first."
fi
deployment_meta=
if [[ $runtime_config == true ]]; then
    deployment_meta="<meta name=\"ifecaro-base-path\" content=\"$public_path\">"
fi
printf 'Verified frontend commit %s (%s)\n' "$revision" "$image_digest"

# All Compose commands use the digest we just verified, even if CI moves the tag.
export FRONTEND_IMAGE=$image_digest
compose_model=$("${compose[@]}" config --format json)
jq -e --arg image "$FRONTEND_IMAGE" '
    .services.frontend.image == $image
    and any(.services.frontend.command[]?; contains("/dist"))
    and all(.services.frontend.volumes[]?; .target != "/frontend" and .target != "/dist")
' <<< "$compose_model" >/dev/null || fail 'Compose frontend must use the verified image and copy /dist to /shared.'
if [[ $legacy_staging_project == true ]]; then
    jq -e '.services.nginx | .container_name == "nginx-staging"
        and any(.ports[]?; .target == 80 and (.published | tostring) == "18080")' \
        <<< "$compose_model" >/dev/null || fail 'Saved staging project must define nginx-staging on host port 18080.'
elif [[ -n $detected_project ]]; then
    jq -e --arg container "$nginx_container" '.services.nginx.container_name == $container' \
        <<< "$compose_model" >/dev/null || fail "Detected $target Compose files must define $nginx_container."
fi

# Compare resolved storage, including stopped Compose projects. Never emit the
# full model or inspect environment, which may contain PocketBase credentials.
if [[ $mode == stack ]]; then
    jq -e '.services.pocketbase.environment.ENCRYPTION | strings | utf8bytelength == 32' \
        <<< "$compose_model" >/dev/null || fail 'PocketBase requires a 32-byte encryption key on the VPS.'
    conf=$(jq -er '.services.nginx.volumes[] | select(.type == "bind" and
        (.target == "/etc/nginx/conf.d" or .target == "/etc/nginx/conf.d/default.conf"))
        | [.target, .source] | @tsv' <<< "$compose_model") || fail 'Missing Nginx configuration mount.'
    IFS=$'\t' read -r destination conf_path <<< "$conf"
    if [[ $destination == /etc/nginx/conf.d ]]; then
        compgen -G "$conf_path/*.conf" >/dev/null || fail 'Missing Nginx configuration directory or .conf files.'
    else
        [[ -s $conf_path && -f $conf_path ]] || fail 'Missing Nginx configuration file.'
    fi
fi

asset_volume=$(jq -er '
    def volume($service; $dest):
        .volumes as $volumes
        | [.services[$service].volumes[]? | select(.type == "volume" and .target == $dest)
            | $volumes[.source].name] | select(length == 1) | .[0] | strings | select(length > 0);
    volume("frontend"; "/shared") as $source
    | select(volume("nginx"; "/usr/share/nginx/html") == $source)
    | $source
' <<< "$compose_model") || fail 'Frontend and Nginx must share one named frontend volume.'
data_dir=$(jq -er '
    [.services.pocketbase.volumes[]? | select(.target == "/pb_data" and .type == "bind") | .source]
    | select(length == 1) | .[0] | strings | select(startswith("/") and . != "/")
' <<< "$compose_model") || fail 'Expected a dedicated PocketBase /pb_data bind directory.'
data_dir=$(realpath -m -- "$data_dir")
[[ $data_dir != / ]] || fail 'Invalid PocketBase data directory.'

public_dir=$(jq -r '.services.pocketbase.volumes[]? | select(.target == "/pb_public" and .type == "bind") | .source' <<< "$compose_model")
if [[ -n $public_dir ]]; then
    public_dir=$(realpath -m -- "$public_dir")
    [[ $data_dir/ != "$public_dir/"* ]] || fail 'PocketBase data cannot be under its public directory.'
fi

opposite_suffix=-staging
if [[ $target == staging ]]; then opposite_suffix=; fi
jq -e --arg suffix "$opposite_suffix" '
    .services as $services | all(["frontend","nginx","pocketbase"][];
        $services[.].container_name != (. + $suffix))
' <<< "$compose_model" >/dev/null || fail 'Compose targets a container name reserved for the other environment.'

# Use Docker's actual mount name, not the logical Compose key. A frontend-only
# switch must write to the volume mounted by the running target Nginx.
live_nginx=false
nginx_name=$(jq -er '.services.nginx.container_name' <<< "$compose_model")
pocketbase_name=$(jq -er '.services.pocketbase.container_name' <<< "$compose_model")
ids=$(docker ps -aq --filter label=com.docker.compose.service=nginx)
ids+=" $(docker ps -aq --filter label=com.docker.compose.service=pocketbase)"
ids+=" $(docker ps -aq --filter label=com.docker.compose.service=frontend)"
for id in $ids; do
    info=$(docker inspect --type container --format \
        '{"project":{{json (index .Config.Labels "com.docker.compose.project")}},"service":{{json (index .Config.Labels "com.docker.compose.service")}},"name":{{json .Name}},"running":{{json .State.Running}},"mounts":{{json .Mounts}}}' "$id")
    owner=$(jq -r '.project' <<< "$info")
    if [[ $owner == "$compose_project" ]]; then
        jq -e --arg nginx "/$nginx_name" --arg pb "/$pocketbase_name" '
            (.service != "nginx" or .name == $nginx) and
            (.service != "pocketbase" or .name == $pb)
        ' <<< "$info" >/dev/null || fail 'Existing Compose project uses different service names.'
        if jq -e --arg volume "$asset_volume" '
            .service == "nginx" and .running and
            any(.mounts[]; .Destination == "/usr/share/nginx/html" and .Name == $volume)
        ' <<< "$info" >/dev/null; then
            live_nginx=true
        fi
    elif jq -e --arg volume "$asset_volume" 'any(.mounts[]; .Name == $volume)' <<< "$info" >/dev/null; then
        fail 'Another Compose project mounts this frontend volume.'
    fi
    existing=$(jq -r '.mounts[] | select(.Destination == "/pb_data") | .Source' <<< "$info")
    [[ -n $existing ]] || continue
    existing=$(realpath -m -- "$existing")
    if [[ $owner == "$compose_project" ]]; then
        [[ $existing == "$data_dir" ]] || fail 'Refusing to switch the existing PocketBase data directory.'
    elif [[ $existing/ == "$data_dir/"* || $data_dir/ == "$existing/"* || $existing -ef $data_dir ]]; then
        fail 'Another Compose project uses an overlapping PocketBase data directory.'
    fi
done

deploy_stack() {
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
        "${compose[@]}" run -T -i --rm --no-deps --pull never --workdir /shared --entrypoint sh frontend -s -- "$public_path" "$deployment_meta" <<< "$frontend_script"
    fi
}

if [[ $mode == frontend-only ]]; then
    [[ $live_nginx == true ]] || fail 'Frontend-only mode requires the running Nginx to mount the target volume.'
    # Prepare in the disposable image filesystem. Retain old fingerprinted files
    # for readers using the previous index. Publish the version marker last.
    # Expand variables in the disposable container.
    # shellcheck disable=SC2016
    publish_script='
test -s index.html
test -s version.json
for file in *; do
    case "$file" in index.html|version.json) continue ;; esac
    cp -R "$file" /shared/
done
for file in index.html version.json; do
    cp "$file" "/shared/.$file.new"
    mv -f "/shared/.$file.new" "/shared/$file"
done'
    "${compose[@]}" run -T -i --rm --no-deps --pull never --workdir /dist \
        --entrypoint sh frontend -s -- "$public_path" "$deployment_meta" <<< "$frontend_script$publish_script"
else
    deploy_stack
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
    if [[ $url != "$public_url/"* || $path == *'/../'* || $path == */.. || ${path,,} == *'%2e'* ||
          ${path,,} == *'%2f'* || $path == *\\* || ( $target == production && $path == "$public_origin/staging/"* ) ]]; then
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
    fetch_public "$public_url/tailwind.css" "$checks/tailwind.css" '^text/css([;[:space:]]|$)' || return 1
    loader_ref=$(jq -Rers '
        [scan("<script\\b[^>]*[[:space:]]src[[:space:]]*=[[:space:]]*[\"\\x27]([^\"\\x27]+)[\"\\x27]") | .[0]
            | select(test("(^|/)ifecaro[^/]*\\.js(\\?|$)"))][0] // empty
    ' "$checks/index.html") || { printf '%s HTML is missing the frontend loader.\n' "${target^}" >&2; return 1; }
    loader_url=$(frontend_asset_url "$loader_ref" "$public_url") || return 1
    fetch_public "$loader_url" "$checks/frontend.js" '^(application|text)/javascript([;[:space:]]|$)' || return 1

    wasm_ref=$(jq -Rrs '
        [scan("module_or_path[[:space:]]*:[[:space:]]*[\"\\x27]([^\"\\x27]+\\.wasm(?:\\?[^\"\\x27]*)?)[\"\\x27]") | .[0]][0] // ""
    ' "$checks/frontend.js") || return 1
    if [[ -z $wasm_ref ]]; then
        printf 'Missing WASM reference in frontend loader.\n' >&2
        return 1
    fi
    loader_path=${loader_url%%[?#]*}
    wasm_url=$(frontend_asset_url "$wasm_ref" "${loader_path%/*}") || return 1
    fetch_public "$wasm_url" "$checks/frontend.wasm" '^application/wasm([;[:space:]]|$)'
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
fail 'Public verification failed. No automatic rollback was attempted. Check the serving revision and data compatibility before recovery.'
} </dev/null
