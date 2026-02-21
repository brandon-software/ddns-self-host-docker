#!/usr/bin/env bash
set -euo pipefail

# verify_deployment.sh
# Run this on the Docker host machine at:
#   /path/to/game-prototype-lab/servers/ddns-self-host-docker
# It validates .env, mount paths, that containers are running, and prints recent ddns logs.

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$BASE_DIR"

echo "Running verification in $BASE_DIR"

if [ ! -f .env ]; then
  echo "ERROR: .env not found in $BASE_DIR. Copy .env.example and fill it in." >&2
  exit 1
fi

echo "Checking required env variables in .env"
required=(NAMECHEAP_DOMAIN NAMECHEAP_HOST NAMECHEAP_PASSWORD)
missing=()
for v in "${required[@]}"; do
  if ! grep -q "^${v}=" .env; then
    missing+=("$v")
  fi
done
if [ ${#missing[@]} -gt 0 ]; then
  echo "Missing env vars in .env: ${missing[*]}" >&2
else
  echo "All required env vars present (basic check)"
fi

echo "Checking host volume directories"
for d in ddns/data nginx/certs; do
  if [ -d "$d" ]; then
    echo "OK: $d exists"
  else
    echo "WARN: $d does not exist on Docker host (create if needed): $BASE_DIR/$d"
  fi
done

echo "Checking Docker and Compose"
if ! command -v docker >/dev/null 2>&1; then
  echo "ERROR: docker CLI not found" >&2
  exit 2
fi

echo "Listing expected containers"
expected=(ddns-namecheap-updater ddns-nginx ddns-hello)
for c in "${expected[@]}"; do
  if docker ps --format '{{.Names}}' | grep -q "^${c}$"; then
    echo "Container ${c}: running"
  else
    echo "Container ${c}: NOT running"
  fi
done

echo
echo "Tail of ddns updater logs (last 50 lines):"
docker compose logs --no-color --tail=50 ddns || echo "Failed to get ddns logs (container may not be up)"

echo
echo "Testing HTTP through nginx via localhost:80 (from Docker host)"
if curl -sS -I http://localhost/ >/dev/null 2>&1; then
  echo "HTTP request to localhost succeeded (nginx listening)"
else
  echo "HTTP request to localhost failed (nginx may not be bound to host or firewall blocks)"
fi

echo
echo "Verify completed. If containers are not running, start them on the Docker host with:"
echo "  docker compose up -d --build"

exit 0
