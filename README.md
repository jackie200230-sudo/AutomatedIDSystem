# Automated ID System

## You still see Version 2.0.5 because Setup was not rebuilt

2.0.5 is the last compiled installer. The Cloud HQ tunnel auto-start fix is
**2.0.6**. Cancel any 2.0.5 Setup window, then on the Windows PC:

```powershell
cd ops\tunnel-autostart\scripts
powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-Lite-2.0.6.ps1
```

Install the new Desktop `AutomatedIDSystem-Setup-3307-Lite.exe` only after
its ProductVersion is `2.0.6`. Full plan: `ops/tunnel-autostart/TUNNEL-AUTOSTART.md`.
