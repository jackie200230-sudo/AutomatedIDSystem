; Add to [Files] in each AutomatedIDSystem-Lite-*.iss (after hub-secret.js):
;
; Source: "{#SrcApp}\hub-tunnel-policy.js"; DestDir: "{app}"; Flags: ignoreversion
;
; performance-profile.ship.json should ship with cloudTunnels: true (see repo copy).
; hub-tunnel-policy.js is required by patched fast-boot.js.
