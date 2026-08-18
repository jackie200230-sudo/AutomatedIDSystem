# Version 2.0.6 plan (why Setup still says 2.0.5)

You still see **Version 2.0.5** because that is the last **compiled** Setup.exe.
The tunnel fix lives in this repo as source. Inno Setup does not change until
`Build-Lite-2.0.6.ps1` runs on the Windows PC that has ISCC and the publish tree.

Do **not** finish the 2.0.5 wizard that is currently open. Cancel it.

## Plan

| Step | What | Result |
|------|------|--------|
| 1 | Close the 2.0.5 Setup window | Avoid installing the pack that leaves tunnels off |
| 2 | On the Windows dev PC, pull this branch | `ops/tunnel-autostart` is present |
| 3 | Run `Build-Lite-2.0.6.ps1` as Administrator | Desktop Setup EXEs show ProductVersion **2.0.6** |
| 4 | Install **only** the new Desktop `AutomatedIDSystem-Setup-3307-Lite.exe` | Welcome page says Version 2.0.6 |
| 5 | Launch the app, wait ~30s | Task Manager shows **cloudflared.exe** |
| 6 | Refresh Cloud HQ | Gate is live, not OFFLINE |

## Build command (Windows)

```powershell
cd C:\Users\Jack Russell\AutomatedIDSystem
git fetch origin
git checkout cursor/tunnel-autostart-f4c6
cd ops\tunnel-autostart\scripts
powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-Lite-2.0.6.ps1
```

The script stamps `#define MyAppVersion "2.0.6"`, bundles `hub-tunnel-policy.js`,
sets Lite `cloudTunnels: true`, and compiles 3304/3305/3306/3307 Lite Setup to the Desktop.

Confirm before installing:

```powershell
(Get-Item "$env:USERPROFILE\Desktop\AutomatedIDSystem-Setup-3307-Lite.exe").VersionInfo.ProductVersion
```

That must print `2.0.6`. If it still prints `2.0.5`, you opened the old file.

## Already installed 2.0.5 (no rebuild yet)

```powershell
cd ops\tunnel-autostart\scripts
.\Apply-TunnelAutoStartFix.ps1 -InstallRoot "C:\Program Files\AutomatedIDSystem" -Restart
```

That patches Program Files, stamps `app-version.json` to 2.0.6, and starts cloudflared.
It does **not** change the Setup.exe you already have on the Desktop until you run the build script.

## Opt out (one PC only)

Create `C:\Program Files\AutomatedIDSystem\disable-tunnels.flag` and restart.
