# Changelog

## 2.11.5-3

Cleanuparr 2.11.5 ([upstream release notes](https://github.com/Cleanuparr/Cleanuparr/releases/tag/v2.11.5)).

### Features

- Clearer install form: the port comes first, and the port and External access each have a short explanation. ([c8c55cf](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/c8c55cf))
- The Port setting says in plain words what the port is for. ([56f1270](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/56f1270))
- The App Center description names Sonarr and Radarr instead of "*arr apps". ([d350c3e](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/d350c3e))

### Fixes

- The "Desktop icon opens" setting is removed: FygoOS does not apply a change of this setting (seen with Sonarr). The icon opens the FygoOS window, also after an update from an install that had "New browser tab" saved. With External access on, Cleanuparr still opens in a browser at the address of the NAS and the port. ([0607518](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/0607518))

### Core

- Shared gateway updated: gateway-fygoos v1.3.0. ([ee7c1d3](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/ee7c1d3))

## 2.11.5-2

Cleanuparr 2.11.5 ([upstream release notes](https://github.com/Cleanuparr/Cleanuparr/releases/tag/v2.11.5)).

### Core

- Security update of the shared gateway: gateway-fygoos v1.2.1. ([8d2ad4e](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/8d2ad4e))

## 2.11.5-1

Cleanuparr 2.11.5 ([upstream release notes](https://github.com/Cleanuparr/Cleanuparr/releases/tag/v2.11.5)).

### Fixes

- A long start (database update, slow NAS) no longer ends in an error: the window shows that Cleanuparr is starting. ([cf15644](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/cf15644))
- Stop and start work after an update even if the previous version is still running. ([2821a22](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/2821a22))
- After a power cut or a forced stop, a gateway that fails to start is reported instead of the app looking started. ([7330818](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/7330818))
- The chosen port is kept when the settings are saved without it, instead of going back to 11011. ([8f3b675](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/8f3b675))
- The startup log no longer grows without limit: only the current and the previous one are kept. ([9391e63](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/9391e63))
- Uninstalling with "Delete it" removes only Cleanuparr's files: your other files in the shared folder are kept. ([53caf7d](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/53caf7d))

### Core

- Cleanuparr updated from 2.11.4 to 2.11.5: fixes high CPU usage caused by a large job history. ([72139ee](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/72139ee))
- Shared gateway gateway-fygoos v1.2.0. ([bb3447f](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/bb3447f))

## 2.11.4-2

Cleanuparr 2.11.4 ([upstream release notes](https://github.com/Cleanuparr/Cleanuparr/releases/tag/v2.11.4)).

### Features

- Cleanuparr in a FygoOS window, one package for ARM64 and x86-64. ([716a812](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/716a812))
- Port for the other apps on the NAS, optional External access. ([716a812](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/716a812))

### Fixes

- Installation on FygoOS 1.2.1010, which refused the package. ([01a86a4](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/01a86a4))
- External access is shown as off in the install form when it is off. ([01a86a4](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/01a86a4))

### Core

- Cleanuparr updated from 2.11.3 to 2.11.4. ([281c7b6](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/281c7b6))
- Shared gateway gateway-fygoos v1.1.3. ([c83d040](https://github.com/ValentinDoche/Cleanuparr-fygoos/commit/c83d040))
