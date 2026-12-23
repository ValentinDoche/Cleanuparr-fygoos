<div align="center">

<img src="package/ICON_256.PNG" width="96" alt="Cleanuparr icon">

# Cleanuparr for FygoOS

[Cleanuparr](https://cleanuparr.github.io/Cleanuparr/) removes stalled, slow, failed and unwanted downloads from Sonarr, Radarr, similar apps and your download client. This package installs it on FygoOS (fnOS), without Docker.

[![Release](https://img.shields.io/github/v/release/ValentinDoche/Cleanuparr-fygoos?label=release)](../../releases/latest)
[![Support me on Ko-fi](https://img.shields.io/badge/Ko--fi-Support_me-2EA44F?logo=kofi&logoColor=white)](https://ko-fi.com/valentindoche/donate)

<img src="docs/screenshots/hero-2.11.5-2.png" width="860" alt="Cleanuparr running in a FygoOS window">

</div>

## Features

- Opens in a window on the FygoOS desktop, for administrators.
- Closed to your network by default.
- Can be opened to other devices if you want.
- Follows the light or dark theme of FygoOS, when Cleanuparr's theme is on **System** (the default).
- Works on ARM64 and x86-64 NAS, with the same package.
- Keeps its data in a `Cleanuparr` shared folder, visible in Files.

## Install

You need **FygoOS 1.2.1010 or later** (System Settings → Device Information shows your version).

1. Download `cleanuparr.fpk` from the [latest release](../../releases/latest).
2. In FygoOS, open **App Center → Manual install** and pick the file. FygoOS shows a warning because the package is not signed.
3. Open **Cleanuparr** from the desktop and create an account.
4. In Cleanuparr, [add your apps](#connecting-the-other-apps).
5. Open **Settings → Queue Cleaner** and turn on **Enabled**.
6. On the same page, choose what to remove. [Cleanuparr's documentation](https://cleanuparr.github.io/docs/configuration/queue-cleaner/) explains the choices.

Don't skip steps 4 to 6: by default, Cleanuparr cleans nothing.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/install-2.11.5-2.png" alt="Install form"></td>
    <td width="50%"><img src="docs/screenshots/app-center-2.11.5-2.png" alt="Cleanuparr in the App Center"></td>
  </tr>
  <tr>
    <td align="center"><sub>Install form</sub></td>
    <td align="center"><sub>Cleanuparr in the App Center</sub></td>
  </tr>
</table>

## Who can open Cleanuparr

After the install, only FygoOS administrators can open Cleanuparr, from the desktop. Nothing is open on your network.

To open it from other devices, open **App Center → Installed → Cleanuparr → App Settings**, then **Settings → Edit**, and turn on **External access**. Then go to `http://<NAS IP>:11011`, for example `http://192.168.1.20:11011`, and sign in to Cleanuparr.

| | External access off | External access on |
|---|---|---|
| FygoOS desktop | Yes | Yes |
| Other apps on the NAS, at `http://127.0.0.1:11011` | Yes | Yes |
| Other devices on your network | No | Yes |

<div align="center">

<img src="docs/screenshots/settings-2.11.5-2.png" width="640" alt="Cleanuparr settings in FygoOS: Port, External access, Desktop icon opens">

<sub>The port, External access and what the desktop icon opens</sub>

</div>

### Other settings

You find these in the same place, **App Center → Installed → Cleanuparr → App Settings**, then **Settings → Edit**:

- **Port**: 11011 by default. Change it if another app already uses it.
- **Desktop icon opens**: a FygoOS window, or a new browser tab. The tab only works with External access on.

### Connecting the other apps

In Cleanuparr, add your apps in **Settings → Media Managers** and **Download Clients**. For the FygoOS packages of this series, use:

| App | Address |
|---|---|
| Sonarr | `http://127.0.0.1:8989` |
| Radarr | `http://127.0.0.1:7878` |
| Prowlarr | `http://127.0.0.1:9696` |
| qBittorrent | `http://127.0.0.1:8080` |

These are the default ports. Use yours if you changed them.

### Security

- Port 11011 uses HTTP, without encryption. To use Cleanuparr from the internet, put a reverse proxy with HTTPS in front of it.
- The FygoOS window shares its address with FygoOS, so a security flaw in Cleanuparr could reach your FygoOS session. The package blocks injected scripts to reduce this risk. Opening Cleanuparr in a new browser tab avoids it.
- In Cleanuparr, keep **Disable authentication for local addresses** off. Every visit goes through the gateway on the NAS, so Cleanuparr would let everyone in without a login.
- The `Cleanuparr` shared folder contains the API keys of your apps and download clients. Only share it with people you trust.
- Don't set `PORT`, `BIND_ADDRESS` or `BASE_PATH` in `cleanuparr.json`: Cleanuparr would not start. The package sets them.

## Updates

Download the new `cleanuparr.fpk` from the [latest release](../../releases/latest) and install it over the old one. Your data stays.

Cleanuparr's **Status Check** setting can announce a new version before this package has it.

When you uninstall, you choose whether to keep Cleanuparr's data or delete it. If you delete it, your other files in the `Cleanuparr` shared folder stay, except those in its `logs` and `DataProtection-Keys` folders.

## For developers

### Build

You need Go, Python 3, curl, unzip and [fnpack](https://developer.fnnas.com/docs/cli/fnpack/).

```bash
FNPACK=/path/to/fnpack ./build.sh
```

The result is `dist/cleanuparr.fpk`. The script downloads the official Cleanuparr version set in `build.sh` (`CLEANUPARR_VERSION`), checks it and adds the gateway.

### How it works

Two programs run on the NAS:

1. **Cleanuparr**, on port 41111. This port only answers on the NAS itself, even with External access on.
2. **The gateway** ([gateway-fygoos](https://github.com/ValentinDoche/gateway-fygoos)), which receives the visits from the FygoOS window and from the Cleanuparr port, and passes them to Cleanuparr.

FygoOS serves the app under `/app/cleanuparr`, which is set as Cleanuparr's base path. On port 11011, the gateway adds `/app/cleanuparr` by itself.

| Path | Content |
|---|---|
| `package/` | What FygoOS installs: app details, start and stop scripts, settings forms, icons. |
| `src/go.mod` | The gateway version. |
| `tests/integration.sh` | Installs and runs the package, then checks it. |
| `tools/` | Scripts used by `build.sh`. |

## Credits

[Cleanuparr](https://github.com/Cleanuparr/Cleanuparr) is made by the Cleanuparr contributors (GPL-3.0 license), and so is the icon. This package contains the unmodified official release; its source code is at https://github.com/Cleanuparr/Cleanuparr. This repository only adds what FygoOS needs.
