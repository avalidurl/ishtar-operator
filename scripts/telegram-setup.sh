#!/usr/bin/env bash
# One-time setup for the ONE Telegram bot that fronts both Ishtar agents.
#   bash ~/GitHub/gokhan-vc/ishtar-operator/scripts/telegram-setup.sh
# Asks for the BotFather token (hidden input), stores it + a fresh webhook secret +
# a one-time pairing code as Worker secrets on ishtar-operator, registers the
# webhook, and prints the /start line to send the bot. Nothing secret is echoed.
set -euo pipefail
cd "$(dirname "$0")/.."
WORKER_URL="https://ishtar-operator.cloudflare-ooc0z.workers.dev"
set -a; . "$HOME/.config/agent-secrets/cloudflare/.env"; set +a
export CLOUDFLARE_API_TOKEN="${CLOUDFLARE_API_TOKEN:-${CF_API_TOKEN:-}}" CLOUDFLARE_ACCOUNT_ID=f67860843758c41ea966d6658df62ca8

read -rsp "Paste the bot token from @BotFather (hidden): " TOKEN; echo
[[ "$TOKEN" =~ ^[0-9]+:[A-Za-z0-9_-]{30,}$ ]] || { echo "That doesn't look like a bot token."; exit 1; }
ME=$(curl -fsS "https://api.telegram.org/bot${TOKEN}/getMe" | python3 -c 'import json,sys;print(json.load(sys.stdin)["result"]["username"])') \
  || { echo "Telegram rejected the token."; exit 1; }

WEBHOOK_SECRET=$(openssl rand -hex 32)
PAIRING_CODE=$(openssl rand -hex 4)
printf %s "$TOKEN"          | npx wrangler secret put TELEGRAM_BOT_TOKEN      >/dev/null
printf %s "$WEBHOOK_SECRET" | npx wrangler secret put TELEGRAM_WEBHOOK_SECRET >/dev/null
printf %s "$PAIRING_CODE"   | npx wrangler secret put TELEGRAM_PAIRING_CODE   >/dev/null

# Keep a local copy (600) for re-registration; never printed.
F="$HOME/.config/agent-secrets/telegram/ishtar-bot.env"
umask 077; printf 'ISHTAR_TG_BOT_TOKEN=%s\nISHTAR_TG_WEBHOOK_SECRET=%s\nISHTAR_TG_BOT=%s\n' "$TOKEN" "$WEBHOOK_SECRET" "$ME" > "$F"

sleep 5  # let the new secrets reach the edge
curl -fsS "https://api.telegram.org/bot${TOKEN}/setWebhook" \
  -H 'content-type: application/json' \
  -d "{\"url\":\"${WORKER_URL}/telegram\",\"secret_token\":\"${WEBHOOK_SECRET}\",\"allowed_updates\":[\"message\"],\"drop_pending_updates\":true}" \
  | python3 -c 'import json,sys;d=json.load(sys.stdin);print("webhook:", "ok" if d.get("ok") else d)'
curl -fsS "https://api.telegram.org/bot${TOKEN}/setMyCommands" -H 'content-type: application/json' -d '{"commands":[
  {"command":"operator","description":"Talk to Ishtar (operator)"},
  {"command":"intern","description":"Talk to the Moltbook intern"},
  {"command":"who","description":"Which agent is answering"},
  {"command":"status","description":"Intern status (in /intern mode)"}]}' >/dev/null

echo
echo "Done. Open https://t.me/${ME} and send exactly:"
echo "    /start ${PAIRING_CODE}"
echo "The first chat that sends it becomes the only one the bot answers."
