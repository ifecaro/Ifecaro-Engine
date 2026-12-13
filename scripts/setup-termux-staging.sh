#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 0 ]]; then
    printf '%s\n' 'Usage: bash scripts/setup-termux-staging.sh'
    [[ $# == 1 && $1 == --help ]] && exit 0
    exit 2
fi

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
exec bash "$script_dir/setup-termux-widget.sh" staging
