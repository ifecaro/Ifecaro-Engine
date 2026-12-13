#!/usr/bin/env bash
set -euo pipefail
umask 077

fail() {
    printf 'Staging shortcut setup failed: %s\n' "$*" >&2
    exit 1
}

if [[ $# -ne 0 ]]; then
    printf '%s\n' 'Usage: bash scripts/setup-termux-staging.sh'
    [[ $# == 1 && $1 == --help ]] && exit 0
    exit 2
fi

for dependency in ssh ssh-keygen ssh-copy-id; do
    command -v "$dependency" >/dev/null || fail 'Install OpenSSH in Termux with pkg install openssh.'
done

config=${IFECARO_DEPLOY_CONFIG:-$HOME/.config/ifecaro/deploy.sh}
if [[ -f $config ]]; then
    source "$config"
elif [[ -n ${IFECARO_DEPLOY_CONFIG:-} ]]; then
    fail "Configuration file not found: $config"
fi

profile=${STAGING_SSH_PROFILE:-ifecaro-staging}
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
bash_path=$(type -P bash)
key=$HOME/.ssh/ifecaro-staging-ed25519
shortcut_dir=$HOME/.shortcuts
shortcut=$shortcut_dir/ifecaro-staging

[[ ! -L $HOME/.ssh && ! -L $shortcut_dir ]] || fail 'SSH and shortcut directories must be local to Termux.'
mkdir -p -- "$HOME/.ssh" "$shortcut_dir"
chmod 700 "$shortcut_dir"
launcher=$(mktemp "$shortcut_dir/.ifecaro-staging.XXXXXXXX")
trap 'rm -f -- "$launcher"' EXIT
{
    printf '#!%s\n' "$bash_path"
    printf 'export STAGING_SSH_PROFILE=%q STAGING_SSH_KEY_FILE=%q\n' "$profile" "$key"
    if [[ -n ${IFECARO_DEPLOY_CONFIG:-} ]]; then
        config_path=$(realpath -- "$config")
        printf 'export IFECARO_DEPLOY_CONFIG=%q\n' "$config_path"
    fi
    printf 'exec %q %q staging\n' "$bash_path" "$script_dir/deploy-termux.sh"
} > "$launcher"
chmod 700 "$launcher"
if [[ -e $shortcut || -L $shortcut ]]; then
    [[ -f $shortcut && ! -L $shortcut && $(<"$launcher") == "$(<"$shortcut")" ]] \
        || fail "A different shortcut already exists at $shortcut. Rename it before running setup again."
fi

for key_file in "$key" "$key.pub"; do
    [[ ! -L $key_file && ( ! -e $key_file || -f $key_file ) ]] || fail "Invalid staging key file at $key_file."
done
if [[ ! -e $key ]]; then
    [[ ! -e $key.pub ]] || fail "A public key exists at $key.pub without its private key."
    ssh-keygen -q -t ed25519 -N '' -C ifecaro-staging-termux -f "$key"
fi
chmod 600 "$key"
public_key=$(ssh-keygen -y -P '' -f "$key" </dev/null) \
    || fail "The private key at $key must be usable without a passphrase for the shortcut."
if [[ ! -e $key.pub ]]; then
    (set -o noclobber; printf '%s\n' "$public_key" > "$key.pub")
fi
read -r key_type key_data _ <<< "$public_key"
read -r file_type file_data _ <<< "$(<"$key.pub")"
[[ $key_type == ssh-ed25519 && $file_type == "$key_type" && $file_data == "$key_data" ]] \
    || fail "Public key $key.pub does not match the staging Ed25519 private key."

probe=(ssh -n -T -o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=15
    -o IdentitiesOnly=yes -o IdentityAgent=none -o ControlPath=none -o PreferredAuthentications=publickey -i "$key")
if ! "${probe[@]}" -- "$profile" true; then
    printf 'Registering the staging key on %s. Enter your VPS SSH password if prompted.\n' "$profile"
    ssh-copy-id -i "$key.pub" -o BatchMode=no -o StrictHostKeyChecking=yes -o ConnectTimeout=15 \
        -o ControlPath=none -- "$profile"
    "${probe[@]}" -- "$profile" true || fail "Passwordless SSH verification failed for $profile."
fi

if [[ ! -e $shortcut ]]; then
    ln -- "$launcher" "$shortcut"
fi
chmod 700 "$shortcut"
printf 'Passwordless staging SSH verified. Select ifecaro-staging in the Termux:Widget home-screen widget.\n'
