# Automated ID System

Production sources live on the school/dev PC. This repository carries operational
patches and tooling.

## Tunnel auto-start (Cloud HQ OFFLINE fix)

If Cloud HQ shows a gate as **OFFLINE** after a fresh Lite 2.0.5 install, run on the
school PC as Administrator:

```powershell
cd ops\tunnel-autostart\scripts
.\Apply-TunnelAutoStartFix.ps1 -InstallRoot "C:\Program Files\AutomatedIDSystem" -Restart
```

See `ops/tunnel-autostart/TUNNEL-AUTOSTART.md` for details.
