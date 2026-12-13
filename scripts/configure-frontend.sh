#!/bin/sh
set -eu
# Run in the frontend public directory, with the public prefix and optional
# mount tag. An empty tag is only for legacy Termux images.
test -f index.html

escape_replacement() {
    printf '%s' "$1" | sed 's/[\\&#]/\\&/g'
}

prefix=$(escape_replacement "$1")
built_prefix='((\./)?staging/)?(\./)?'
sed -i -E "s#([\"'=])(/|\./)?${built_prefix}(assets/|wasm/|tailwind\.css|manifest\.json)#\1${prefix}/\6#g" index.html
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

root_asset="(['\"])(/|\./)?${built_prefix}(assets/|wasm/)"
for loader in assets/ifecaro-*.js wasm/ifecaro.js; do
    grep -Fq -- "$loader" index.html || continue
    [ -f "$loader" ] || continue
    grep -Eq "$root_asset" "$loader" || continue

    patched_loader=$(mktemp assets/.staging-loader.XXXXXX)
    sed -E "s#$root_asset#\1${prefix}/\6#g" "$loader" > "$patched_loader"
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
