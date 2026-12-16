#!/usr/bin/env bash
# Sends alerts to Slack. Create a webhook first: https://api.slack.com/messaging/webhooks
set -e
cd "$(dirname "$0")"
if [ ! -f compose/.env ]; then echo "Run ./start.sh first."; exit 1; fi
read -rsp "Paste your Slack webhook URL (it stays hidden): " url
echo
case "$url" in
  https://hooks.slack.com/*) ;;
  *) echo "That doesn't look like a Slack webhook. It should start with https://hooks.slack.com/"; exit 1 ;;
esac
mkdir -p compose/secrets
printf '%s' "$url" > compose/secrets/slack_webhook
chmod 644 compose/secrets/slack_webhook # the alerting container has to read it
grep -q '^ALERTS_TO=' compose/.env || echo "ALERTS_TO=slack" >> compose/.env
docker compose -f compose/compose.yaml up --detach alertmanager
echo "Done. Alerts now go to Slack."
