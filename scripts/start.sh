#!/bin/bash
# shellcheck source=scripts/functions.sh
source "/home/steam/server/functions.sh"

config_file="$CONFIG_DIR/Server/${SERVER_NAME}.ini"
mkdir -p "$(dirname "$config_file")"
touch "$config_file"

seed_ini_value "$config_file" DefaultPort "${DEFAULT_PORT}"
seed_ini_value "$config_file" UDPPort "${UDP_PORT}"
seed_ini_value "$config_file" RCONPort "${RCON_PORT}"
seed_ini_value "$config_file" RCONPassword "${RCON_PASSWORD}"
if [ -n "${MAX_PLAYERS}" ]; then
    seed_ini_value "$config_file" MaxPlayers "${MAX_PLAYERS}"
fi

# SERVER_PASSWORD is managed purely via the environment (e.g. .env), never
# committed to the ini - when set, it always overrides whatever's in the
# file. When unset, the ini's existing Password is left untouched.
if [ -n "${SERVER_PASSWORD}" ]; then
    force_ini_value "$config_file" Password "${SERVER_PASSWORD}"
fi

# ResetID/ServerPlayerID/Seed are per-deployment world/character identity,
# not template config - left unset, the game engine generates fresh values
# on its own (matching a real fresh deployment or post-wipe redeploy). Only
# set these if you're deliberately restoring/migrating a specific world and
# know the exact values that match its save data.
if [ -n "${RESET_ID}" ]; then
    seed_ini_value "$config_file" ResetID "${RESET_ID}"
fi
if [ -n "${SERVER_PLAYER_ID}" ]; then
    seed_ini_value "$config_file" ServerPlayerID "${SERVER_PLAYER_ID}"
fi
if [ -n "${WORLD_SEED}" ]; then
    seed_ini_value "$config_file" Seed "${WORLD_SEED}"
fi

# The ini is authoritative once populated (seeded or hand-edited); fall back
# to the env vars only if it still lacks these keys.
effective_default_port=$(get_ini_value "$config_file" DefaultPort "${DEFAULT_PORT}")
effective_rcon_port=$(get_ini_value "$config_file" RCONPort "${RCON_PORT}")
effective_rcon_password=$(get_ini_value "$config_file" RCONPassword "${RCON_PASSWORD}")

# Configure RCON settings
LogAction "Configuring RCON settings"
cat >/home/steam/server/rcon.yml  <<EOL
default:
  address: "127.0.0.1:${effective_rcon_port}"
  password: "${effective_rcon_password}"
EOL

cd /project-zomboid || exit

LogAction "Starting server"
./start-server.sh \
    -cachedir="$CONFIG_DIR" \
    -adminusername "$ADMIN_USERNAME" \
    -adminpassword "$ADMIN_PASSWORD" \
    -port "$effective_default_port" \
    -servername "$SERVER_NAME" \
    -steamvac "$STEAM_VAC" "$USE_STEAM"
