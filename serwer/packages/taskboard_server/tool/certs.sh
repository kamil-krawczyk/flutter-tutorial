#!/usr/bin/env bash
# Plik: packages/taskboard_server/tool/certs.sh
# Lokalne CA i certyfikat serwera dla localhost — TYLKO do pracy lokalnej.
set -euo pipefail
dir="${1:-certs}"
mkdir -p "$dir"
cd "$dir"

# 1. Własny urząd certyfikacji (CA): klucz i certyfikat ważny 10 lat.
openssl req -x509 -new -nodes -newkey ec -pkeyopt ec_paramgen_curve:P-256 \
  -keyout ca.key -out ca.crt -days 3650 -subj "/CN=Taskboard Dev CA"

# 2. Klucz serwera i wniosek o certyfikat (CSR).
openssl req -new -nodes -newkey ec -pkeyopt ec_paramgen_curve:P-256 \
  -keyout server.key -out server.csr -subj "/CN=localhost"

# 3. Certyfikat serwera podpisany przez CA. Nazwy, pod którymi serwer
#    jest dostępny, MUSZĄ być w subjectAltName — samo CN nie wystarcza.
cat > server.ext <<'EXT'
subjectAltName = DNS:localhost, IP:127.0.0.1
basicConstraints = CA:FALSE
keyUsage = digitalSignature
extendedKeyUsage = serverAuth
EXT
openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
  -out server.crt -days 365 -extfile server.ext

rm server.csr server.ext
chmod 600 ca.key server.key
echo "Gotowe: $dir/ca.crt (zaufaj mu w klientach), $dir/server.crt, $dir/server.key"
