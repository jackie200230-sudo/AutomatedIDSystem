'use strict';

/**
 * Decide whether this school PC should run cloudflared gate tunnels on boot.
 *
 * Rules (in order):
 * 1. Remote Cloud HQ / admin hub URL in admin-hub.json => tunnels ON (required for
 *    live Admin Web console access from other networks).
 * 2. performance-profile cloudTunnels=false can still opt out only when no remote hub.
 * 3. enable-tunnels.flag / AIDS_ENABLE_TUNNELS=1 forces ON.
 * 4. disable-tunnels.flag / AIDS_DISABLE_TUNNELS=1 forces OFF.
 */

const fs = require('fs');
const path = require('path');

function readJson(filePath) {
    try {
        if (!filePath || !fs.existsSync(filePath)) return null;
        return JSON.parse(fs.readFileSync(filePath, 'utf8'));
    } catch (e) {
        return null;
    }
}

function mergeAdminHub(appDir) {
    const base = readJson(path.join(appDir, 'admin-hub.json')) || {};
    const overlayPath = process.env.LOCALAPPDATA
        ? path.join(process.env.LOCALAPPDATA, 'AutomatedIDSystem', 'admin-hub.overlay.json')
        : '';
    const overlay = overlayPath ? readJson(overlayPath) : null;
    return Object.assign({}, base, overlay || {});
}

function isRemoteHubUrl(url) {
    if (!url || typeof url !== 'string') return false;
    const u = url.trim().toLowerCase();
    if (!u.startsWith('http://') && !u.startsWith('https://')) return false;
    return !(u.indexOf('127.0.0.1') >= 0 || u.indexOf('localhost') >= 0);
}

function cloudHubConfigured(appDir) {
    const hub = mergeAdminHub(appDir);
    return isRemoteHubUrl(hub.cloudHubUrl) || isRemoteHubUrl(hub.adminWebUrl);
}

function wantCloudTunnels(appDir, perf) {
    let want = !(perf && perf.cloudTunnels === false);

    if (cloudHubConfigured(appDir)) {
        want = true;
    }

    try {
        if (process.env.AIDS_ENABLE_TUNNELS === '1' ||
            fs.existsSync(path.join(appDir, 'enable-tunnels.flag'))) {
            want = true;
        }
        if (process.env.AIDS_DISABLE_TUNNELS === '1' ||
            fs.existsSync(path.join(appDir, 'disable-tunnels.flag'))) {
            want = false;
        }
    } catch (e) {
        // ignore
    }

    return want;
}

module.exports = {
    wantCloudTunnels: wantCloudTunnels,
    cloudHubConfigured: cloudHubConfigured,
    mergeAdminHub: mergeAdminHub,
};
