#!/usr/bin/env bash

set -euo pipefail

require_env() {
  local name="$1"

  if [ -z "${!name:-}" ]; then
    echo "DEPLOY_CONFIGURATION_MISSING: $name is required" >&2
    exit 1
  fi
}

for required_env in \
  BACKEND_DEPLOY_HOST \
  BACKEND_DEPLOY_USER \
  BACKEND_DEPLOY_SSH_PRIVATE_KEY; do
  require_env "$required_env"
done

SSH_PORT="${BACKEND_DEPLOY_SSH_PORT:-233}"

for file in public/index.html server/dist/main.js server/node_modules/typeorm/cli.js migrate.mjs; do
  test -s "deploy-artifact/$file"
done

install -d -m 700 ~/.ssh
printf '%s\n' "$BACKEND_DEPLOY_SSH_PRIVATE_KEY" > ~/.ssh/deploy_key
chmod 600 ~/.ssh/deploy_key
ssh-keyscan -p "$SSH_PORT" "$BACKEND_DEPLOY_HOST" >> ~/.ssh/known_hosts

cat > ~/.ssh/config <<EOF
Host deploy-host
  HostName $BACKEND_DEPLOY_HOST
  User $BACKEND_DEPLOY_USER
  Port $SSH_PORT
  IdentityFile ~/.ssh/deploy_key
  StrictHostKeyChecking yes
  ServerAliveInterval 10
  ServerAliveCountMax 3
  ConnectTimeout 30
EOF
chmod 600 ~/.ssh/config

app=fjcpc-teps
release="${CNB_COMMIT:?}-${CNB_BUILD_ID:?}"
[[ "$release" =~ ^[0-9a-f]{7,64}-[a-zA-Z0-9_-]{1,90}$ ]] || exit 2
remote=/opt/deploy/bin/deploy
root=$(ssh deploy-host "$remote root $app")
[[ $root == "/srv/apps/$app" || $root == "/www/wwwroot/$app" ]] || exit 1
ssh deploy-host "$remote prepare $app $release"
# Reuse identical files locally without hard-linking writable release data.
echo 'Uploading release'
time rsync -azc --copy-dest="$root/current/" --exclude='/.env' \
  deploy-artifact/ "deploy-host:$root/incoming/$release/"
ssh deploy-host "$remote publish $app $release false false"
