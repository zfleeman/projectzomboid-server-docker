#!/bin/bash

#================
# Log Definitions
#================
export LINE='\n'                        # Line Break
export RESET='\033[0m'                  # Text Reset
export WhiteText='\033[0;37m'           # White

# Bold
export RedBoldText='\033[1;31m'         # Red
export GreenBoldText='\033[1;32m'       # Green
export YellowBoldText='\033[1;33m'      # Yellow
export CyanBoldText='\033[1;36m'        # Cyan
#================
# End Log Definitions
#================

LogInfo() {
  Log "$1" "$WhiteText"
}
LogWarn() {
  Log "$1" "$YellowBoldText"
}
LogError() {
  Log "$1" "$RedBoldText"
}
LogSuccess() {
  Log "$1" "$GreenBoldText"
}
LogAction() {
  Log "$1" "$CyanBoldText" "====" "===="
}
Log() {
  local message="$1"
  local color="$2"
  local prefix="$3"
  local suffix="$4"
  printf "$color%s$RESET$LINE" "$prefix$message$suffix"
}

install() {
  LogAction "Starting server install"

  local args=(-app 380870 -dir /project-zomboid -validate)

  if [ -n "${SERVER_BRANCH}" ]; then
    LogInfo "Installing branch: ${SERVER_BRANCH}"
    args+=(-branch "${SERVER_BRANCH}")
  else
    LogInfo "Installing stable branch"
  fi

  if ! /depotdownloader/DepotDownloader "${args[@]}"; then
    LogError "Failed to install server"
    exit 1
  fi

  chmod +x /project-zomboid/start-server.sh /project-zomboid/ProjectZomboid64 2>/dev/null
  find /project-zomboid/jre64/bin /project-zomboid/jre/bin \
    -type f -exec chmod +x {} + 2>/dev/null

  LogSuccess "Server install complete"
}

# rcon call
rcon-call() {
  local args="$1"
  rcon-cli -c /home/steam/server/rcon.yml "$args"
}

# Saves the server
# Returns 0 if it saves
# Returns 1 if it is not able to save
save_server() {
    local return_val=0
    if ! rcon-call save; then
        return_val=1
    fi
    return "$return_val"
}

# Saves then shutdowns the server
# Returns 0 if it is shutdown
# Returns 1 if it is not able to be shutdown
shutdown_server() {
    local return_val=0
    # Do not shutdown if not able to save
    if save_server; then
        if ! rcon-call "quit"; then
            return_val=1
        fi
    else
        return_val=1
    fi
    return "$return_val"
}

# Insert key=value only if the key is not already present; never overwrites
# an existing value. This lets a user-provided or previously-seeded config
# file remain authoritative across restarts.
seed_ini_value() {
    local file="$1"
    local key="$2"
    local value="$3"

    if ! grep -q "^${key}=" "$file" 2>/dev/null; then
        echo "${key}=${value}" >> "$file"
    fi
}

# Overwrite key=value unconditionally, inserting it if absent. Unlike
# seed_ini_value, this always wins over whatever the ini currently has. Use
# only for values that should be managed purely via the environment (e.g.
# secrets kept in .env) rather than ever committed to a config file. Filters
# the existing line out with grep and appends the new one via a plain echo
# (not sed), so arbitrary values - including sed-special characters like
# & | \ - can't corrupt the file.
force_ini_value() {
    local file="$1"
    local key="$2"
    local value="$3"
    local tmp

    tmp=$(mktemp)
    grep -v "^${key}=" "$file" 2>/dev/null > "$tmp"
    echo "${key}=${value}" >> "$tmp"
    mv "$tmp" "$file"
}

# Read a key's current value out of an ini file, falling back to a default
# if the file or key is absent. Presence is detected via grep's exit status
# (not string emptiness) so an intentionally-empty value (e.g. RCONPassword=)
# is preserved rather than replaced by the fallback.
get_ini_value() {
    local file="$1"
    local key="$2"
    local default="$3"
    local line

    if [ -f "$file" ] && line=$(grep -m1 "^${key}=" "$file" 2>/dev/null); then
        printf '%s' "${line#*=}" | tr -d '\r'
    else
        printf '%s' "$default"
    fi
}

# Remove per-deployment world/character identity fields (ResetID,
# ServerPlayerID, Seed) from a freshly seeded ini. These are generated once
# by the game engine for a specific world instance and must never be copied
# in verbatim from a template/backup ini - doing so would make a genuinely
# new deployment (or a post-wipe redeploy) silently inherit another world's
# identity instead of getting fresh values. RESET_ID/SERVER_PLAYER_ID/
# WORLD_SEED env vars can still repopulate them afterward for a deliberate
# restore/migration where the matching save data is also being restored.
strip_world_identity() {
    local file="$1"
    local tmp

    tmp=$(mktemp)
    grep -vE '^(ResetID|ServerPlayerID|Seed)=' "$file" > "$tmp"
    mv "$tmp" "$file"
    LogWarn "Stripped ResetID/ServerPlayerID/Seed from seeded $(basename "$file") - fresh values will be generated unless RESET_ID/SERVER_PLAYER_ID/WORLD_SEED are set"
}

# Copy any pre-made config files from CONFIG_TEMPLATE_DIR into
# CONFIG_DIR/Server, but only when the destination file doesn't already
# exist. Lets a user bind-mount their own maintained .ini/.lua files and
# have the server use them from the very first boot, without ever
# clobbering runtime state on subsequent restarts.
seed_config_files() {
    local template_dir="${CONFIG_TEMPLATE_DIR:-/project-zomboid-config-template}"
    local dest_dir="$CONFIG_DIR/Server"

    [ -d "$template_dir" ] || return 0

    LogAction "Seeding config files from $template_dir"
    mkdir -p "$dest_dir"

    local f base dest
    for f in "$template_dir"/*; do
        [ -f "$f" ] || continue
        base="$(basename "$f")"
        dest="$dest_dir/$base"
        if [ -e "$dest" ]; then
            LogInfo "Skipping $base (already present in $dest_dir)"
        else
            cp "$f" "$dest"
            LogSuccess "Seeded $base"
            if [ "$base" = "${SERVER_NAME}.ini" ]; then
                strip_world_identity "$dest"
            fi
        fi
    done
}

# Check if the admin password has been changed
check_admin_password() {
    if [ -z "${ADMIN_PASSWORD}" ] ||  [ "${ADMIN_PASSWORD}" == "admin" ] || [ "${ADMIN_PASSWORD}" == "CHANGEME" ]; then
        LogWarn "ADMIN_PASSWORD is not set or is insecure. Please set this in the environment variables."
    fi
}

configure_vm_args() {
    if [ -z "${VM_ARGS}" ]; then
        return 0
    fi

    local json_file="/project-zomboid/ProjectZomboid64.json"

    if [ ! -f "$json_file" ]; then
        LogError "ProjectZomboid64.json not found at $json_file"
        return 1
    fi

    LogAction "Adding extra VM args"

    local arg

    for arg in $(printf '%s' "${VM_ARGS}" | tr -d "[:space:]\"'" | tr ',' ' '); do
        if jq -e --arg arg "$arg" 'any(.vmArgs[]; . == $arg)' "$json_file" >/dev/null; then
            continue
        fi

        jq --arg arg "$arg" '.vmArgs += [$arg]' "$json_file" > "$json_file.tmp" &&
            mv "$json_file.tmp" "$json_file"
    done
    return 0
}

# Configure JVM memory settings in ProjectZomboid64.json
configure_memory() {
    local json_file="/project-zomboid/ProjectZomboid64.json"
    local memory_xmx_gb=${MEMORY_XMX_GB:-8}
    local memory_xms_gb=${MEMORY_XMS_GB:-""}
    
    if [ ! -f "$json_file" ]; then
        LogError "ProjectZomboid64.json not found at $json_file"
        return 1
    fi
    
    LogAction "Configuring memory settings to ${memory_xmx_gb}GB"
    
    # Update Xmx
    jq ".vmArgs |= map(if startswith(\"-Xmx\") then \"-Xmx${memory_xmx_gb}G\" else . end)" "$json_file" > "$json_file.tmp" && mv "$json_file.tmp" "$json_file"
    
    # Update or add Xms if specified
    if [ -n "$memory_xms_gb" ]; then
        jq ".vmArgs |= if (map(select(startswith(\"-Xms\"))) | length) > 0 then map(if startswith(\"-Xms\") then \"-Xms${memory_xms_gb}G\" else . end) else . + [\"-Xms${memory_xms_gb}G\"] end" "$json_file" > "$json_file.tmp" && mv "$json_file.tmp" "$json_file"
        LogSuccess "Xmx: ${memory_xmx_gb}GB, Xms: ${memory_xms_gb}GB"
    else
        jq ".vmArgs |= map(select(startswith(\"-Xms\") | not))" "$json_file" > "$json_file.tmp" && mv "$json_file.tmp" "$json_file"
        LogSuccess "Xmx: ${memory_xmx_gb}GB"
    fi
    return 0
}
