<!-- markdownlint-disable-next-line -->
![marketing_assets_banner](https://github.com/user-attachments/assets/b8b4ae5c-06bb-46a7-8d94-903a04595036)
[![GitHub License](https://img.shields.io/github/license/indifferentbroccoli/projectzomboid-server-docker?style=for-the-badge&color=6aa84f)](https://github.com/indifferentbroccoli/projectzomboid-server-docker/blob/main/LICENSE)
[![GitHub Release](https://img.shields.io/github/v/release/indifferentbroccoli/projectzomboid-server-docker?style=for-the-badge&color=6aa84f)](https://github.com/indifferentbroccoli/projectzomboid-server-docker/releases)
[![GitHub Repo stars](https://img.shields.io/github/stars/indifferentbroccoli/projectzomboid-server-docker?style=for-the-badge&color=6aa84f)](https://github.com/indifferentbroccoli/projectzomboid-server-docker)
[![Discord](https://img.shields.io/discord/798321161082896395?style=for-the-badge&label=Discord&labelColor=5865F2&color=6aa84f)](https://discord.gg/indifferentbroccoli)
[![Docker Pulls](https://img.shields.io/docker/pulls/indifferentbroccoli/projectzomboid-server-docker?style=for-the-badge&color=6aa84f)](https://hub.docker.com/r/indifferentbroccoli/projectzomboid-server-docker)

Game server hosting

Fast RAM, high-speed internet

Eat lag for breakfast

[Try our Project Zomboid Server hosting free for 2 days!](https://indifferentbroccoli.com/project-zomboid-server-hosting)

# Project Zomboid Server Docker (Build 41 & 42 Supported)

This image installs and runs the Project Zomboid dedicated server via Steam (using
DepotDownloader) and can install and run **any Steam branch** of the app, not just the default
one — set `SERVER_BRANCH` to target a specific branch (e.g. `unstable` for Build 42 Unstable,
`legacy41` for Build 41). Leave it unset to install from the default public, non-beta branch.
Build 42 has been confirmed working with this image.

> [!IMPORTANT]
> Using Docker Desktop with WSL2 on Windows will result in a very slow download!

## Server Requirements

| Resource | Minimum | Recommended                             |
|----------|---------|-----------------------------------------|
| CPU      | 4 cores | 4+ cores                                |
| RAM      | 4GB     | Recommend over 8GB for stable operation |
| Storage  | 5GB     | 10GB                                    |

## How to use

Copy the .env.example file to a new file called .env file. Then use either `docker compose` or `docker run`

> [!IMPORTANT]
> Please make sure to change the following in the .env:
> RCON_PASSWORD/ADMIN_USERNAME/ADMIN_PASSWORD/SERVER_PASSWORD

### Docker compose

Starting the server with Docker Compose:

```yaml
services:
  projectzomboid:
    image: indifferentbroccoli/projectzomboid-server-docker
    restart: unless-stopped
    container_name: projectzomboid
    stop_grace_period: 30s
    ports:
      - 16261:16261/udp
      - 16262:16262/udp
      - 27015:27015/tcp
    env_file:
      - .env
    volumes:
      - ./server-files:/project-zomboid
      - ./server-data:/project-zomboid-config
      - ./server-config-template:/project-zomboid-config-template:ro
```

The `server-config-template` mount is optional — see [Configuration Files](#configuration-files) below.

Then run:

```bash
docker-compose up -d
```

### Docker Run

```bash
docker run -d \
    --restart unless-stopped \
    --name projectzomboid \
    --stop-timeout 30 \
    -p 16261:16261/udp \
    -p 16262:16262/udp \
    --env-file .env \
    -v ./server-files:/project-zomboid \
    -v ./server-data:/project-zomboid-config \
    -v ./server-config-template:/project-zomboid-config-template:ro \
    indifferentbroccoli/projectzomboid-server-docker
```

## Environment Variables

The following environment variables control server behaviour, in four groups:

- **Always applied** — docker/infra-level settings, or JVM settings in `ProjectZomboid64.json`.
- **First-boot seed defaults only** — once the `<SERVER_NAME>.ini` has a value for that key
  (whether seeded from these defaults, seeded from your own [config files](#configuration-files),
  or hand-edited), the ini owns it and these env vars are ignored on every subsequent restart.
- **Secret overrides** — always win over the ini when set, so the value can be managed purely via
  `.env` and never committed to a config file. Leave unset to let the ini's existing value stand.
- **World identity overrides** — normally left unset so the game engine generates fresh values for
  a new deployment. Only set these for a deliberate restore/migration. See
  [Configuration Files](#configuration-files).

**Always applied:**

| Variable                                          | Default                                                                                       | Info                                                                                                                                                |
|---------------------------------------------------|-----------------------------------------------------------------------------------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------|
| PUID                                              | 1000                                                                                          | User ID the server runs as. Required.                                                                                                               |
| PGID                                              | 1000                                                                                          | Group ID the server runs as. Required.                                                                                                              |
| ADMIN_USERNAME                                    | admin                                                                                         | Admin username                                                                                                                                      |
| ADMIN_PASSWORD                                    | CHANGEME                                                                                      | Admin password. Please change this before starting the server.                                                                                      |
| SERVER_NAME                                       | pzserver                                                                                      | Name of the server/map. Determines the `<SERVER_NAME>.ini`/`.lua` filenames — can't be sourced from the ini itself.                                 |
| CONFIG_TEMPLATE_DIR                               | /project-zomboid-config-template                                                             | Optional directory of pre-made `.ini`/`.lua` files to seed into `server-data/Server/` on first boot. See [Configuration Files](#configuration-files).|
| MEMORY_XMX_GB                                     | 8                                                                                             | Server maximum memory allocation in GB. Sets -Xmx in ProjectZomboid64.json                                                                         |
| MEMORY_XMS_GB                                     |                                                                                               | Optional: Server initial memory allocation in GB. Sets -Xms in ProjectZomboid64.json. If not specified, only -Xmx is configured                    |
| VM_ARGS                                           |                                                                                               | Optional: extra JVM args (comma-separated) added to vmArgs in ProjectZomboid64.json. Applied idempotently — an arg already present is skipped, so restarts don't duplicate it. |
| UPDATE_ON_START                                   | true                                                                                          | If set to false, skips downloading and validating server files from Steam on startup. The server will always be installed if start-server.sh is missing. |
| SERVER_BRANCH                                     | ""                                                                                            | Steam branch to install (e.g. "unstable" for Build 42 Unstable, "legacy41" for Build 41). Leave empty for the default public branch.                |
| STEAM_VAC                                         | true                                                                                          | Enable Steam VAC anti-cheat.                                                                                                                        |
| USE_STEAM                                         | true                                                                                          | Whether the server is Steam-enabled.                                                                                                                |

**Secret overrides (always wins over the ini when set):**

| Variable                                          | Default                                                                                       | Info                                                                                                                                                |
|---------------------------------------------------|-----------------------------------------------------------------------------------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------|
| SERVER_PASSWORD                                   |                                                                                               | Password clients need to join the server (the ini's `Password` field).                                                                              |

**First-boot seed defaults only (ini owns it thereafter):**

| Variable                                          | Default                                                                                       | Info                                                                                                                                                |
|---------------------------------------------------|-----------------------------------------------------------------------------------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------|
| RCON_PASSWORD                                     |                                                                                               | RCON password. Seeds `RCONPassword` in the ini; the effective (ini) value is what's actually used to connect internally for graceful save/shutdown. |
| RCON_PORT                                         | 27015                                                                                         | The port for the RCON (Remote Console). Seeds `RCONPort` in the ini; same effective-value behavior as RCON_PASSWORD.                                |
| DEFAULT_PORT                                      | 16261                                                                                         | Default starting port for player data. Seeds `DefaultPort` in the ini.                                                                              |
| UDP_PORT                                          | 16262                                                                                         | UDP port. Minimum=0 Maximum=65535. Seeds `UDPPort` in the ini.                                                                                       |
| MAX_PLAYERS                                       | 32                                                                                            | Maximum number of players that can be on the server at one time. Seeds `MaxPlayers` in the ini.                                                     |

> [!IMPORTANT]
> If a seeded or hand-edited ini's `DefaultPort`/`UDPPort`/`RCONPort` ends up different from what
> you've published in your compose file's `ports:` mapping, external connectivity breaks. Keep them
> in sync manually — this image has no way to know what's published on the host.

**World identity overrides (restore/migration only):**

| Variable                                          | Default                                                                                       | Info                                                                                                                                                |
|---------------------------------------------------|-----------------------------------------------------------------------------------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------|
| RESET_ID                                          |                                                                                               | Seeds the ini's `ResetID`. Leave unset for a new/wiped deployment.                                                                                   |
| SERVER_PLAYER_ID                                  |                                                                                               | Seeds the ini's `ServerPlayerID`. Leave unset for a new/wiped deployment.                                                                            |
| WORLD_SEED                                        |                                                                                               | Seeds the ini's `Seed` (world generation seed). Leave unset for a new/wiped deployment.                                                              |

## Configuration Files

These files live in your `server-data` volume (`./server-data` on the host), under `Server/`. They
persist across container restarts and can be edited directly while the server is stopped.

To avoid the game server generating blank templated files on first run, mount a directory of your
own pre-made files at `CONFIG_TEMPLATE_DIR` (default `/project-zomboid-config-template`, e.g.
`./server-config-template` in the compose example above). On startup, any file in that directory is
copied into `server-data/Server/` **only if a file of that name isn't already there** — so this only
matters for a brand-new server/map. Once a file exists (seeded or hand-edited), it's never
overwritten again, including by the env vars above.

> [!IMPORTANT]
> `ResetID`, `ServerPlayerID`, and `Seed` in `<SERVER_NAME>.ini` identify a specific world/character
> instance — they're generated once by the game engine and are not template config. If you're
> seeding a template ini copied from another deployment (or redeployed after a wipe), these three
> fields are automatically stripped out of the copy so the engine generates fresh ones, exactly like
> a genuinely new server would get. If you're deliberately restoring or migrating a specific world
> (and are also restoring its matching save data), set `RESET_ID`/`SERVER_PLAYER_ID`/`WORLD_SEED` to
> the original values to preserve that world's identity instead.

### `<SERVER_NAME>.ini`

**Path:** `server-data/Server/<SERVER_NAME>.ini`

The main server settings file. Controls gameplay options such as PvP, loot respawn, safehouse rules, anti-cheat, player limits, and more. Edit it directly (or provide your own via `CONFIG_TEMPLATE_DIR`) to configure anything not covered by an always-applied environment variable.

### `<SERVER_NAME>_SandboxVars.lua`

**Path:** `server-data/Server/<SERVER_NAME>_SandboxVars.lua`

Controls sandbox/world settings such as zombie population, loot abundance, season, time of day, and other in-world difficulty options. Changes take effect on server restart.

### `<SERVER_NAME>_spawnregions.lua`

**Path:** `server-data/Server/<SERVER_NAME>_spawnregions.lua`

Defines the spawn regions available to players when they first join. Each region maps to a named area on the map. Each entry can either point at a bundled map's own `spawnpoints.lua`, or at a custom `serverfile` — see below.

### `<SERVER_NAME>_spawnpoints.lua`

**Path:** `server-data/Server/<SERVER_NAME>_spawnpoints.lua`

Optional. Defines a custom set of spawn coordinates (`worldX`/`worldY`/`posX`/`posY`) for a spawn region, for when you want players spawning somewhere other than a bundled map's default spawnpoints. Only takes effect if `_spawnregions.lua` has an entry with a matching `serverfile` pointing at it.

## Developer information

### Building the image

You can build the image from the Dockerfile using the following command:

```bash
docker build -t indifferentbroccoli/projectzomboid-server-docker .
```


