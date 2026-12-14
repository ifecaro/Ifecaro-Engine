#!/usr/bin/env bash
set -euo pipefail

fail() {
    printf 'Deploy failed: %s\n' "$*" >&2
    exit 1
}

usage() {
    printf '%s\n' 'Usage: bash scripts/deploy-termux.sh <staging|production> [image-tag|sha256:digest] [expected-git-sha] [--frontend-only]'
}

if [[ ${1:-} == --help || ${1:-} == -h ]]; then
    usage
    exit 0
fi
mode=stack
if [[ ${!#} == --frontend-only ]]; then
    mode=frontend-only
    set -- "${@:1:$#-1}"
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
    # shellcheck source=/dev/null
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
[[ $tag =~ ^sha256:[0-9a-f]{64}$ || $tag =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127}$ ]] || fail "Invalid image tag: $tag"
if [[ -n $expected_sha && ! $expected_sha =~ ^[0-9a-f]{40}$ ]]; then
    fail 'Expected Git SHA must be a full 40-character lowercase commit SHA.'
fi
command -v ssh >/dev/null || fail 'Install OpenSSH in Termux with pkg install openssh.'

# OpenSSH passes a command string to the VPS login shell. Quote each argument there.
repo=${IFECARO_IMAGE_REPO:-ghcr.io/ifecaro/ifecaro-engine}
image="$repo:$tag"
if [[ $tag == sha256:* ]]; then
    image="$repo@$tag"
fi
script_dir=$(cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd)
frontend_script=$(<"$script_dir/configure-frontend.sh")
remote_command='bash -s --'
for value in "$target" "$deploy_path" "$compose_file" "$image" "$expected_sha" "${public_url%/}" "$frontend_script" "$mode"; do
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
exec ssh "${ssh_options[@]}" -- "$ssh_profile" "$remote_command" < "$script_dir/deploy-vps.sh"
