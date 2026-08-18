# Tunnel auto-start fix (2.0.6)

## Problem
Lite 2.0.5 turned **cloudflared** off by default (`cloudTunnels: false`) to save RAM on
low-end PCs. After a clean reinstall, Cloud HQ shows the gate **OFFLINE** because the
remote admin console cannot reach the PC without a gate tunnel.

RFID on the local PC still works. Only remote Cloud HQ live access is affected.

## Fix
1. `hub-tunnel-policy.js` — if `admin-hub.json` has a remote `cloudHubUrl` or
   `adminWebUrl`, tunnels start automatically when `fast-boot.js` runs.
2. `performance-profile.ship.json` — Lite profile sets `cloudTunnels: true` again.
3. `Apply-TunnelAutoStartFix.ps1` — patches an existing install under Program Files.

## On the school PC (immediate)
Run in **Administrator** PowerShell from the publish/installer folder:

```powershell
cd ops\tunnel-autostart\scripts
.\Apply-TunnelAutoStartFix.ps1 -Restart
```

Or if only Program Files exists:

```powershell
cd ops\tunnel-autostart\scripts
.\Apply-TunnelAutoStartFix.ps1 -InstallRoot "C:\Program Files\AutomatedIDSystem" -Restart
```

Then confirm **cloudflared.exe** appears in Task Manager within ~30 seconds.

## Rebuild installers (2.0.6)
After merging this branch on the dev PC:
1. Copy `hub-tunnel-policy.js` into publish root.
2. Patch `fast-boot.js` to use `tunnelPolicy.wantCloudTunnels(APP, perf)` (or run Apply script against publish tree).
3. Recompile Lite `.iss` files with `hub-tunnel-policy.js` in `[Files]`.
4. Bump `#define MyAppVersion` to `2.0.6`.

## Opt out (one PC only)
Create `C:\Program Files\AutomatedIDSystem\disable-tunnels.flag` and restart the app.
