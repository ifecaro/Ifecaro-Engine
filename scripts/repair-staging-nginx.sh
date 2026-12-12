#!/usr/bin/env bash
set -euo pipefail

if [[ $# -gt 1 || ${1:-} == --help ]]; then
    printf '%s\n' 'Usage: bash scripts/repair-staging-nginx.sh [ssh-profile]'
    exit "$(( $# > 1 ))"
fi

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
staging_config=$(<"$script_dir/../nginx/vps/staging/conf.d/default.conf")

{
    printf 'staging_config=%q\n' "$staging_config"
    cat <<'VPS_REPAIR'
set -euo pipefail

# Read the whole repair script before Docker gets access to stdin.
{
fail() {
    printf 'Staging Nginx repair failed: %s\n' "$*" >&2
    exit 1
}

for dependency in docker jq flock curl; do
    command -v "$dependency" >/dev/null || fail "Missing $dependency on the VPS."
done

container=nginx-staging
override=.ifecaro-staging-nginx.compose.json
site_dir=.ifecaro-staging-nginx
running=$(docker inspect --type container "$container")
jq -e '.[0].State.Running' <<< "$running" >/dev/null || fail 'nginx-staging is stopped.'
jq -e 'any(.[0].NetworkSettings.Ports["80/tcp"][]?; .HostPort == "18080")' <<< "$running" >/dev/null \
    || fail 'nginx-staging does not publish host port 18080 to 80/tcp.'

label() {
    jq -er --arg key "com.docker.compose.$1" '.[0].Config.Labels[$key] | select(length > 0)' <<< "$running"
}

project=$(label project) || fail 'nginx-staging has no Compose project label.'
service=$(label service) || fail 'nginx-staging has no Compose service label.'
[[ $service == nginx ]] || fail "Expected service nginx, found $service."
[[ $project != ifecaro-production ]] || fail 'nginx-staging belongs to the production Compose project.'
project_dir=$(label project.working_dir) || fail 'Could not find the staging Compose working directory.'
compose_file=$(label project.config_files) || fail 'Could not find the staging Compose file.'
printf 'Found staging Nginx in Compose project %s, service %s\n' "$project" "$service"
cd -- "$project_dir"
exec 9> .ifecaro-deploy.lock
flock -n 9 || fail 'A deployment is already running in this directory.'
service_containers=$(docker ps -a --no-trunc --filter "label=com.docker.compose.project=$project" \
    --filter "label=com.docker.compose.service=$service" \
    --format '{{.ID}} {{.Label "com.docker.compose.oneoff"}}' | awk 'tolower($2) != "true" {print $1}')
[[ $service_containers == "$(jq -r '.[0].Id' <<< "$running")" ]] \
    || fail "Compose project $project service $service is not exclusive to the inspected staging container."

local_version_response() {
    curl --noproxy '*' -sS --max-time 5 -H 'Host: ifecaro.com' \
        -o /dev/null -w '%{http_code} %{redirect_url}' http://127.0.0.1:18080/version.json
}

response=$(local_version_response) || fail 'Unable to reach staging Nginx on port 18080.'
if [[ $response == '200 ' ]]; then
    printf 'Staging Nginx already serves /version.json on port 18080 (HTTP 200).\n'
    exit 0
fi
[[ $response == '301 https://ifecaro.com/version.json' ]] || fail "Unexpected staging response: $response"
[[ ! -L $site_dir && ! -L $site_dir/default.conf && ! -L $override ]] \
    || fail 'The staging repair paths must be local files or directories.'
if [[ -e $override ]]; then
    fail "Staging override already exists at $PWD/$override."
fi
[[ $compose_file != *,* && -f $compose_file ]] || fail 'Expected a single existing staging Compose file.'
compose=(docker compose -p "$project" -f "$compose_file")
if [[ -f .env.staging ]]; then
    compose+=(--env-file .env.staging)
fi

compose_model=$("${compose[@]}" config --format json)
nginx_model=$(jq -e '.services.nginx' <<< "$compose_model") || fail 'Compose file does not define service nginx.'
mount_target=$(jq -er '
    [.volumes[]? | select(.type == "bind" and
        (.target == "/etc/nginx/conf.d" or .target == "/etc/nginx/conf.d/default.conf")) | .target]
    | select(length == 1) | .[0]
' <<< "$nginx_model") || fail 'Expected one Nginx server configuration bind mount.'

live_ports=$(jq -c '.[0].HostConfig.PortBindings | to_entries |
    [.[] | .key as $port | .value[]? | [$port, .HostPort, (.HostIp // "")]] | unique' <<< "$running")
compose_ports=$(jq -c '[.ports[]? | ["\(.target)/\(.protocol // "tcp")", (.published | tostring), (.host_ip // "")]] | unique' <<< "$nginx_model")
[[ $live_ports == "$compose_ports" ]] || fail 'Compose Nginx ports differ from the running staging container.'
jq -e --arg name "$container" '.container_name == $name' <<< "$nginx_model" >/dev/null \
    || fail 'Compose does not target the existing staging Nginx container.'

live_mounts=$(jq -c '[.[0].Mounts[] | select(.Type == "volume" or .Type == "bind")
    | select(.Destination != "/etc/nginx/conf.d" and .Destination != "/etc/nginx/conf.d/default.conf")
    | [.Destination, .Type, (if .Type == "volume" then .Name else .Source end), (.RW | not)]] | sort' <<< "$running")
compose_mounts=$(jq -c '.volumes as $volumes | [.services.nginx.volumes[]?
    | select(.type == "volume" or .type == "bind")
    | select(.target != "/etc/nginx/conf.d" and .target != "/etc/nginx/conf.d/default.conf")
    | [.target, .type, (if .type == "volume" then $volumes[.source].name else .source end), (.read_only // false)]] | sort' <<< "$compose_model")
[[ $live_mounts == "$compose_mounts" ]] || fail 'Compose Nginx mounts differ from the running staging container.'

mkdir -p -- "$site_dir"
site_file=$site_dir/default.conf
if [[ -e $site_file ]]; then
    [[ $(<"$site_file") == "$staging_config" ]] || fail "A different file already exists at $PWD/$site_file."
else
    printf '%s\n' "$staging_config" > "$site_file"
fi

mount_source=$PWD/$site_dir
if [[ $mount_target == /etc/nginx/conf.d/default.conf ]]; then
    mount_source=$PWD/$site_file
fi
candidate=$(mktemp "$PWD/$override.XXXXXXXX.json")
trap 'rm -f -- "$candidate"' EXIT
jq -n --arg project "$project" --arg source "$mount_source" --arg target "$mount_target" '
    {name: $project, services: {nginx: {volumes: [{type: "bind", source: $source, target: $target,
        read_only: true, bind: {create_host_path: false}}]}}}
' > "$candidate"

printf 'Testing the dedicated staging Nginx configuration\n'
"${compose[@]}" -f "$candidate" run --rm -T --no-deps --pull never --entrypoint nginx nginx -t

restart=(up -d --no-deps --force-recreate --pull never --no-build nginx)
mv -- "$candidate" "$override"
if ! "${compose[@]}" -f "$override" "${restart[@]}"; then
    mv -- "$override" "$candidate"
    "${compose[@]}" "${restart[@]}" || fail 'Unable to recreate staging Nginx with the original configuration.'
    fail 'Reverted to the original staging Nginx configuration after recreation failed.'
fi

printf 'STAGING_DEPLOY_PATH=%q\nSTAGING_DEPLOY_COMPOSE_FILE=%q\n' "$PWD" "$compose_file"
for attempt in 1 2 3 4 5; do
    response=$(local_version_response) || response='000 '
    if [[ $response == '200 ' ]]; then
        printf 'Staging Nginx is serving /version.json on port 18080 (HTTP 200).\n'
        exit 0
    fi
    if [[ $attempt != 5 ]]; then
        sleep 2
    fi
done
fail "The dedicated mount is active, but the local staging version endpoint returned $response."
} </dev/null
VPS_REPAIR
} | ssh -T -o StrictHostKeyChecking=yes -o ConnectTimeout=15 -- "${1:-ifecaro-staging}" 'bash -s'
