#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"
if ! docker info >/dev/null 2>&1; then
  echo "Docker isn't running. Start Docker Desktop (or on Linux: sudo systemctl start docker), then try again."
  exit 1
fi
docker compose -f compose/compose.yaml up --build --detach --wait
echo
echo "The shop is open: http://localhost:8081"
