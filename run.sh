#!/bin/sh
# Herdr's server does not inherit an interactive shell's PATH, so a node
# installed by nvm, fnm, volta or mise is usually invisible to it. Find one, then
# hand over to the script named as the first argument (the notifier by default).
# Node 18+ is required (fetch, ?? and ?.).

dir=$(dirname "$0")
script="$dir/${1:-notify.mjs}"
# Keep the remaining arguments so hooks can select a mode such as --startup.
if [ "$#" -gt 0 ]; then shift; fi

# Ensure Homebrew keg-only util-linux (flock) and user local bins are on PATH.
PATH="$PATH:/opt/homebrew/opt/util-linux/bin:$HOME/.local/bin"
export PATH

# Clear inherited proxy and custom CA vars (e.g. stale Herdr/llmtrim env) so
# Node fetch reaches api.telegram.org directly with system root CAs.
unset HTTP_PROXY HTTPS_PROXY http_proxy https_proxy ALL_PROXY all_proxy NODE_USE_ENV_PROXY NODE_EXTRA_CA_CERTS SSL_CERT_FILE

# Load TELEGRAM_BOT_TOKEN from macOS Keychain when configured in plugin .env
# via TELEGRAM_BOT_TOKEN_KEYCHAIN (keeps secrets out of plaintext .env files).
if [ -z "${TELEGRAM_BOT_TOKEN:-}" ] && [ -n "${HERDR_PLUGIN_CONFIG_DIR:-}" ] && [ -f "$HERDR_PLUGIN_CONFIG_DIR/.env" ]; then
  kc_svc=$(sed -n 's/^[[:space:]]*TELEGRAM_BOT_TOKEN_KEYCHAIN[[:space:]]*=[[:space:]]*//p' "$HERDR_PLUGIN_CONFIG_DIR/.env" | head -1 | sed -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//")
  if [ -n "$kc_svc" ] && [ -x /usr/bin/security ]; then
    tok=$(/usr/bin/security find-generic-password -s "$kc_svc" -w 2>/dev/null || true)
    if [ -n "$tok" ]; then
      TELEGRAM_BOT_TOKEN="$tok"
      export TELEGRAM_BOT_TOKEN
    fi
    unset tok
  fi
  unset kc_svc
fi

# /usr/bin/node on an old distribution can be far behind what this needs, and the
# failure it produces is a syntax error rather than anything that names a
# version — so a candidate has to prove itself before it is used.
usable() {
  [ -x "$1" ] || return 1
  "$1" -e 'process.exit(Number(process.versions.node.split(".")[0]) >= 18 ? 0 : 1)' 2>/dev/null
}

if command -v node >/dev/null 2>&1 && usable "$(command -v node)"; then
  exec node "$script" "$@"
fi

for candidate in \
  "$HOME"/.nvm/versions/node/*/bin/node \
  "$HOME"/.config/nvm/versions/node/*/bin/node \
  "$HOME"/.local/share/mise/installs/node/*/bin/node \
  "$HOME"/.volta/bin/node \
  "$HOME"/.local/share/fnm/node-versions/*/installation/bin/node \
  "$HOME/Library/Application Support/fnm"/node-versions/*/installation/bin/node \
  /opt/homebrew/bin/node \
  /usr/local/bin/node \
  /usr/bin/node
do
  if usable "$candidate"; then
    exec "$candidate" "$script" "$@"
  fi
done

echo "herdr-telegram-notify: no Node 18+ found on PATH or in the usual install locations" >&2
exit 1
