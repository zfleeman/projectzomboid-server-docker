# Project Zomboid Server (Build 41 & 42 Supported)

A Dockerized Project Zomboid dedicated server. Installs and runs the server via Steam (using
DepotDownloader) from **any Steam branch** you choose — set `SERVER_BRANCH` to target a specific
branch (e.g. `unstable` for Build 42 Unstable, `legacy41` for Build 41), or leave it unset to
install from the default public, non-beta branch. Build 42 has been confirmed working with this
image. Also handles RCON and first-boot config seeding, so you just supply env vars and volumes.

> [!IMPORTANT]
> Using Docker Desktop with WSL2 on Windows will result in a very slow download!

Full documentation, environment variable reference, and source live on GitHub:
**https://github.com/zfleeman/projectzomboid-server-docker**

## Server Requirements

| Resource | Minimum | Recommended                             |
|----------|---------|------------------------------------------|
| CPU      | 4 cores | 4+ cores                                |
| RAM      | 4GB     | Recommend over 8GB for stable operation |
| Storage  | 5GB     | 10GB                                    |

## Tags

- `latest` / `<shortsha>` — built from `main` on every merge. `<shortsha>` (e.g. `a1b2c3d`) is an
  immutable pin to that exact build; `latest` floats to whatever merged most recently.
- `vX`, `vX.Y`, `vX.Y.Z` — semver tags cut from GitHub Releases.

If you want reproducible upgrades rather than automatically picking up whatever merged most
recently, pin a `<shortsha>` or semver tag in your compose file instead of `latest`.

## Quick start

Copy [`.env.example`](https://github.com/zfleeman/projectzomboid-server-docker/blob/main/.env.example)
to `.env` and set at least `RCON_PASSWORD`, `ADMIN_USERNAME`, `ADMIN_PASSWORD`, and
`SERVER_PASSWORD` before starting the server.

```yaml
services:
  projectzomboid:
    image: zachfleeman/projectzomboid-server-docker:latest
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

```bash
docker compose up -d
```

The `server-config-template` mount is optional — use it to seed your own pre-made `.ini`/`.lua`
files on first boot instead of the game's generated defaults. See the
[Configuration Files](https://github.com/zfleeman/projectzomboid-server-docker#configuration-files)
section on GitHub for details.

## Environment variables

See the full, categorized environment variable reference (always-applied, first-boot-only, secret
overrides, and world-identity overrides) on GitHub:
**https://github.com/zfleeman/projectzomboid-server-docker#environment-variables**

## Source & Issues

Source, Dockerfile, and issue tracker: https://github.com/zfleeman/projectzomboid-server-docker
