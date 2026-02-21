
#!/usr/bin/env bash
set -euo pipefail

# update.sh - NameCheap DDNS updater
# Run context: this script runs inside the `ddns` container built by the Dockerfile.
# The container is built and started on the Docker host machine via `docker compose up -d`.
# Host volume mapping: the container writes last-ip state to `/data/last_ip` which maps to
#   ./ddns/data/last_ip on the Docker host.

# Environment (from .env or docker env on the Docker host)
NAMECHEAP_DOMAIN="${NAMECHEAP_DOMAIN:-example.com}"
NAMECHEAP_HOST="${NAMECHEAP_HOST:-@}"
NAMECHEAP_PASSWORD="${NAMECHEAP_PASSWORD:-}"
CHECK_URL="${CHECK_URL:-https://api.ipify.org}"
CHECK_INTERVAL="${CHECK_INTERVAL:-300}"
LAST_IP_FILE="/data/last_ip"

if [ -z "$NAMECHEAP_PASSWORD" ]; then
  echo "ERROR: NAMECHEAP_PASSWORD not set" >&2
  exit 2
fi

get_pub_ip() {
  curl -fsS "$CHECK_URL" || return 1
}

update_namecheap() {
  local ip="$1"
  local url
  url="https://dynamicdns.park-your-domain.com/update?domain=${NAMECHEAP_DOMAIN}&host=${NAMECHEAP_HOST}&password=${NAMECHEAP_PASSWORD}&ip=${ip}"
  echo "Calling NameCheap update URL..."
  curl -fsS "$url" || return 1
}

last_ip() {
  if [ -f "$LAST_IP_FILE" ]; then
    cat "$LAST_IP_FILE"
  fi
}

save_ip() {
  echo "$1" > "$LAST_IP_FILE"
}

main_loop() {
  mkdir -p "$(dirname "$LAST_IP_FILE")"
  while true; do
    ip=$(get_pub_ip) || { echo "Failed to get public IP"; sleep 60; continue; }
    old=$(last_ip || true)
    if [ "$ip" = "$old" ]; then
      echo "IP unchanged ($ip). Next check in ${CHECK_INTERVAL}s"
    else
      echo "IP changed: $old -> $ip"
      if update_namecheap "$ip"; then
        echo "Update succeeded"
        save_ip "$ip"
      else
        echo "Update failed" >&2
      fi
    fi
    sleep "$CHECK_INTERVAL"
  done
}

main_loop
