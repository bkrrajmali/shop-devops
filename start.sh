#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"
if ! docker info >/dev/null 2>&1; then
  echo "Docker isn't running. Start it with: sudo systemctl start docker"
  exit 1
fi

# The first run creates a Grafana password. compose/.env is never sent to GitHub.
mkdir -p compose/secrets
touch compose/.env
chmod 600 compose/.env
if ! grep -q '^GRAFANA_PASSWORD=' compose/.env; then
  echo "GRAFANA_PASSWORD=$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')" >> compose/.env
fi

free_mb=$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo 2>/dev/null || true)
if [ -n "$free_mb" ] && [ "$free_mb" -lt 1500 ] && [ -z "$(docker compose -f compose/compose.yaml ps -q grafana 2>/dev/null)" ]; then
  echo "Only ${free_mb} MB of memory is free. The monitoring may be slow or stop. Give the VM more memory if you can."
fi

docker compose -f compose/compose.yaml up --build --detach --wait

ip=$(hostname -I 2>/dev/null | awk '{print $1}')
port=$(grep '^GRAFANA_PORT=' compose/.env | tail -1 | cut -d= -f2 || true)
echo
echo "Shop:     http://${ip:-localhost}:8081"
echo "Grafana:  http://${ip:-localhost}:${port:-3000}"
echo "Login:    admin / $(grep '^GRAFANA_PASSWORD=' compose/.env | tail -1 | cut -d= -f2)"
