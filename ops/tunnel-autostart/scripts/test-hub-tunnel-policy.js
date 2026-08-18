// Minimal sanity check for hub-tunnel-policy (run: node test-hub-tunnel-policy.js)
'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');
const policy = require('../hub-tunnel-policy.js');

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'aids-tunnel-'));
fs.writeFileSync(path.join(tmp, 'admin-hub.json'), JSON.stringify({
    cloudHubUrl: 'https://mnhs.mnhsautomatedidsystem.com',
    hostHub: false,
    serverId: 3307
}));

const want = policy.wantCloudTunnels(tmp, { cloudTunnels: false });
if (!want) {
    console.error('FAIL: expected tunnels ON when remote cloudHubUrl is set');
    process.exit(1);
}

fs.writeFileSync(path.join(tmp, 'admin-hub.json'), JSON.stringify({ hostHub: true }));
const wantLocal = policy.wantCloudTunnels(tmp, { cloudTunnels: false });
if (wantLocal) {
    console.error('FAIL: expected tunnels OFF with no remote hub and profile false');
    process.exit(1);
}

fs.writeFileSync(path.join(tmp, 'disable-tunnels.flag'), '1');
const wantOff = policy.wantCloudTunnels(tmp, { cloudTunnels: true });
if (wantOff) {
    console.error('FAIL: disable-tunnels.flag should force OFF');
    process.exit(1);
}

console.log('OK hub-tunnel-policy tests passed');
fs.rmSync(tmp, { recursive: true, force: true });
