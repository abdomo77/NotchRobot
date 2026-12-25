import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';

// Only account reads: no threads, prompts, tools, reset redemption, or raw provider diagnostics.
const [executable] = process.argv.slice(2);
let child, finished = false, nextID = 0;
const pending = new Map();
const deadline = setTimeout(() => finish({ error: 'timeout' }), 40000);
function stop() {
  if (child?.pid) {
    const pid = child.pid;
    try { process.kill(-pid, 'SIGTERM'); } catch {}
    setTimeout(() => {
      if (child.exitCode === null && child.signalCode === null) {
        try { process.kill(-pid, 'SIGKILL'); } catch {}
      }
    }, 750).unref();
  }
}
function finish(result) {
  if (finished) return;
  finished = true; clearTimeout(deadline);
  process.stdout.write(JSON.stringify(result) + '\n');
  stop();
}
function rpc(method, params = {}) {
  return new Promise((resolve, reject) => {
    const id = ++nextID;
    pending.set(id, { resolve, reject });
    child.stdin.write(JSON.stringify({ id, method, params }) + '\n');
  });
}
function window(raw) {
  if (!raw || !Number.isFinite(raw.usedPercent) || raw.usedPercent < 0) return null;
  return {
    usedPercent: raw.usedPercent,
    windowDurationMins: Number.isFinite(raw.windowDurationMins) ? raw.windowDurationMins : null,
    resetsAt: Number.isFinite(raw.resetsAt) ? raw.resetsAt : null
  };
}
function normalize(result) {
  // Choose the ordinary Codex bucket; never label another product's quota as Codex.
  const bucket = result.rateLimitsByLimitId?.codex ?? result.rateLimits;
  if (!bucket || (bucket.limitId && bucket.limitId !== 'codex')) throw new Error('unavailable');
  const windows = [window(bucket.primary), window(bucket.secondary)].filter(Boolean);
  const reset = result.rateLimitResetCredits;
  const resetCount = Number.isInteger(reset?.availableCount) && reset.availableCount >= 0 ? reset.availableCount : null;
  const resets = Array.isArray(reset?.credits) ? reset.credits.filter(c => c.status === 'available').map(c => ({
    id: String(c.id), expiresAt: Number.isFinite(c.expiresAt) ? c.expiresAt : null
  })) : null;
  return {
    windows, resetCount, resets,
    plan: typeof bucket.planType === 'string' ? bucket.planType : null,
    accountId: typeof result.accountId === 'string' ? result.accountId : null
  };
}
for (const signal of ['SIGTERM', 'SIGINT']) process.once(signal, () => { stop(); process.exit(0); });
try {
  if (!executable) throw new Error('unavailable');
  child = spawn(executable, ['app-server', '--listen', 'stdio://', '-c', 'cli_auth_credentials_store="file"', '-c', 'analytics.enabled=false'], {
    env: process.env, detached: true, stdio: ['pipe', 'pipe', 'pipe']
  });
  child.stderr.resume();
  child.on('error', () => finish({ error: 'unavailable' }));
  child.on('exit', () => { if (!finished) finish({ error: 'unavailable' }); });
  child.stdin.on('error', () => finish({ error: 'unavailable' }));
  createInterface({ input: child.stdout }).on('line', line => {
    if (finished || line.length > 1000000) return;
    let m; try { m = JSON.parse(line); } catch { return; }
    if (m.id !== undefined && !m.method) {
      const p = pending.get(m.id); if (!p) return;
      pending.delete(m.id);
      if (m.error) p.reject(new Error('signin')); else p.resolve(m.result);
    } else if (m.id !== undefined && m.method) {
      child.stdin.write(JSON.stringify({ id: m.id, error: { code: -32601, message: 'Account usage reader does not handle tool requests.' } }) + '\n');
    }
  });
  await rpc('initialize', { clientInfo: { name: 'notchrobot_usage', title: 'NotchRobot account usage', version: '2.6' } });
  child.stdin.write(JSON.stringify({ method: 'initialized', params: {} }) + '\n');
  finish(normalize(await rpc('account/rateLimits/read')));
} catch (error) {
  finish({ error: error.message === 'signin' ? 'signin' : 'unavailable' });
}
