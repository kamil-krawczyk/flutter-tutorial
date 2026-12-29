#!/usr/bin/env bash
# Plik: packages/taskboard_server/tool/start_https.sh
# Projekt końcowy (moduł 9.1): serwer po HTTPS z lokalnym CA, przekierowanie
# z HTTP, logi w JSON. Certyfikaty powstają przy pierwszym uruchomieniu.
#   bash tool/start_https.sh            # https://localhost:8443
# Klient: dart run taskboard_client --server https://localhost:8443 \
#           --ca packages/taskboard_server/certs/ca.crt <polecenie>
set -euo pipefail
cd "$(dirname "$0")/.."

[ -f certs/server.crt ] || bash tool/certs.sh certs

export PORT="${PORT:-8443}"
export HTTP_REDIRECT_PORT="${HTTP_REDIRECT_PORT:-8080}"
export TLS_CERT=certs/server.crt TLS_KEY=certs/server.key
export PUBLIC_URL="${PUBLIC_URL:-https://localhost:$PORT}"
export LOG_FORMAT="${LOG_FORMAT:-json}"
export BACKUP_DIR="${BACKUP_DIR:-data/backups}"
export WEBHOOKS_ALLOW_LOCALHOST="${WEBHOOKS_ALLOW_LOCALHOST:-true}" # ćwiczenia

exec dart run bin/server.dart
