#!/usr/bin/env bash
# Plik: packages/taskboard_app/tool/local_config.sh
# Tworzy local.json dla --dart-define-from-file: adres serwera i lokalne
# CA (moduł 4.1) jako base64 w jednej linii. Wartości ze spacjami
# i znakami nowej linii psują budowanie na macOS.
set -euo pipefail
cd "$(dirname "$0")/.."
ca=../taskboard_server/certs/ca.crt
[ -f "$ca" ] || { echo "Brak $ca: uruchom najpierw tool/start_https.sh serwera"; exit 1; }
jq -n --arg server "${1:-https://localhost:8443}" \
      --arg ca "$(base64 < "$ca" | tr -d '\n')" \
      '{TASKBOARD_SERVER: $server, TASKBOARD_CA: $ca}' > local.json
echo "Zapisano local.json"
