<div align="center">

<img src="package/ICON_256.PNG" width="96" alt="Cleanuparr icon">

# Cleanuparr for FygoOS

[Cleanuparr](https://cleanuparr.github.io/Cleanuparr/), which cleans up stalled, slow and unwanted downloads for the *arr apps and download clients, packaged natively for the FygoOS (fnOS) App Center.

[![Release](https://img.shields.io/github/v/release/ValentinDoche/Cleanuparr-fygoos?include_prereleases&label=release)](../../releases/latest)

</div>

## Features

- **Opens in a FygoOS window** through the system gateway: no port to open, FygoOS login required, then Cleanuparr's own login.
- **API for other apps on the NAS** at `http://127.0.0.1:<port>/app/cleanuparr`, always on.
- **Optional external access** on the same port, for other devices, remote access or a reverse proxy, and the choice to open the desktop icon in a FygoOS window or a new browser tab. Changes apply within 5 seconds.
- **No Docker**: the official Cleanuparr release plus the shared FygoOS gateway. One package for ARM64 and x86-64.
- **Follows the FygoOS theme** when Cleanuparr's theme is on **System** (the default).
- **Data in a `Cleanuparr` shared folder**, visible in Files.
- **Updates through the package**: new Cleanuparr releases are detected automatically and shipped as new packages.
- **Admin-only** desktop entry.

## Install

1. Download `cleanuparr.fpk` from the [latest release](../../releases/latest), or [build it](#build).
2. In FygoOS, open **App Center → Manual install** and pick the file. The package is unsigned, so FygoOS shows a warning.
3. Open **Cleanuparr** from the desktop and create an account.

## Port and external access

The desktop window uses the FygoOS gateway at `/app/cleanuparr/`, so it needs no port. Cleanuparr also has a port (default 11011), set in **App Settings → Settings → Edit**:

- **External access off**: the port only answers on the NAS itself.
- **External access on**: other devices, remote access or a reverse proxy can reach Cleanuparr on the port. You can then choose whether the desktop icon opens a FygoOS window or a new browser tab.

Cleanuparr's base path is `/app/cleanuparr`; requests without it get it added, so `http://<NAS IP>:<port>/` works too.

### Connecting the other apps

Cleanuparr reaches the other FygoOS packages on the NAS through their localhost ports. In **Settings → Media Managers** and **Download Clients**, use:

- Sonarr, Radarr, Prowlarr: `http://127.0.0.1:<app port>/app/<app>` (e.g. `http://127.0.0.1:8989/app/sonarr`).
- qBittorrent (package `qbittorrent-nox`): `http://127.0.0.1:<qBittorrent port>`, without a path.

### Security

- The FygoOS window runs on the FygoOS origin: a flaw in Cleanuparr's web UI could act with your FygoOS session. For a separate origin, turn on External access and open Cleanuparr in a new browser tab, or use a reverse proxy on its own subdomain with HTTPS. The gateway also enforces a Content-Security-Policy that blocks injected scripts, which reduces but does not remove the risk.
- The new browser tab is plain HTTP. Beyond your LAN, put HTTPS in front with a reverse proxy.
- Keep **Disable authentication for local addresses** off: through the gateway, every request comes from the NAS itself.
- Cleanuparr's databases (with the API keys of your apps and download clients) are in the `Cleanuparr` shared folder: anyone who can open that folder in Files can read them.
- The package sets Cleanuparr's port, bind address and base path; `cleanuparr.json` in the shared folder must not set `PORT`, `BIND_ADDRESS` or `BASE_PATH`.

## Updates

Cleanuparr has no built-in updater; its **Status Check** setting only shows when a new version is out. New versions come as new packages in the App Center. A GitHub workflow checks for new Cleanuparr releases every 8 hours and opens an issue when one is out.

## Build

Requirements: Go, Python 3, curl, unzip and [fnpack](https://developer.fnnas.com/docs/cli/fnpack/).

```bash
FNPACK=/path/to/fnpack ./build.sh
```

The script downloads the Cleanuparr releases set in `build.sh` (`CLEANUPARR_VERSION`), checks each archive against the SHA-256 published by GitHub, compiles the gateway and packs `dist/cleanuparr.fpk` (unsigned, for local install).

## How it works

Cleanuparr can't listen on a Unix socket, which the FygoOS gateway needs. So Cleanuparr listens on `127.0.0.1:41111` with base path `/app/cleanuparr`, and the shared gateway ([gateway-fygoos](https://github.com/ValentinDoche/gateway-fygoos)) forwards to it from the gateway socket and from the chosen port. Cleanuparr itself is never exposed directly. The package holds both runtimes (`cleanuparr-arm64/`, `cleanuparr-amd64/`) and starts the one for the NAS.

| Path | Content |
|---|---|
| `src/go.mod` | Pins the [gateway-fygoos](https://github.com/ValentinDoche/gateway-fygoos) version that `build.sh` compiles. |
| `package/manifest` | App metadata. |
| `package/cmd/` | Lifecycle scripts. `main` starts, stops and checks Cleanuparr and the gateway; the callbacks save the settings; uninstall can delete Cleanuparr's data. |
| `package/wizard/` | Install, settings and uninstall forms. |
| `package/app/ui/config` | Desktop entry using the FygoOS gateway (`/app/cleanuparr`). |
| `tests/integration.sh` | Installs and runs the built package, then checks the socket, port, External access and desktop entry. |
| `tools/fixperms.py` | Sets file owners and modes in the `.fpk` (needed when building on Windows). |

## Credits

[Cleanuparr](https://github.com/Cleanuparr/Cleanuparr) by the Cleanuparr contributors, GPL-3.0. This package ships the unmodified official release; its source is at https://github.com/Cleanuparr/Cleanuparr. The icon is Cleanuparr's. This repository adds the FygoOS packaging.
