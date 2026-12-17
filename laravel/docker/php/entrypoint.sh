#!/bin/sh
set -eu

cd /var/www/html
mkdir -p storage/app storage/framework/cache storage/framework/sessions storage/framework/views storage/logs bootstrap/cache
chown -R www-data:www-data storage bootstrap/cache

keys_file=storage/app/docker-keys.env
if [ ! -f "$keys_file" ]; then
    app_key="${APP_KEY:-}"
    mfa_key="${MFA_ENCRYPTION_KEY:-${TOTP_ENCRYPTION_KEY:-}}"
    if [ -z "$app_key" ]; then
        app_key="base64:$(php -r 'echo base64_encode(random_bytes(32));')"
    fi
    if [ -z "$mfa_key" ]; then
        mfa_key="base64:$(php -r 'echo base64_encode(random_bytes(32));')"
    fi
    umask 077
    tmp_file="${keys_file}.tmp"
    printf 'APP_KEY=%s\nMFA_ENCRYPTION_KEY=%s\n' "$app_key" "$mfa_key" > "$tmp_file"
    mv "$tmp_file" "$keys_file"
fi

set -a
. "$keys_file"
set +a
export APP_KEY="${APP_KEY:-$(sed -n 's/^APP_KEY=//p' "$keys_file" | head -n 1)}"
export MFA_ENCRYPTION_KEY="${MFA_ENCRYPTION_KEY:-${TOTP_ENCRYPTION_KEY:-$(sed -n 's/^MFA_ENCRYPTION_KEY=//p' "$keys_file" | head -n 1)}}"
export TOTP_ENCRYPTION_KEY="$MFA_ENCRYPTION_KEY"

exec "$@"
