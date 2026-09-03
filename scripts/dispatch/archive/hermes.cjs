#!/usr/bin/env node
// ARCHIVED: Phase 18 — gsd-dispatch-hermes.sh (pure bash) replaces this adapter for
// runtime dispatch. Kept for reference; test-hermes-workflow.sh assertions preserved
// against this file (workflow/DAG engine remains the canonical implementation).
// hermes.cjs — Hermes runtime adapter for gsd-dispatch (Phase 17)
//
// Two subcommands:
//   dispatch  — single-run adapter wrapping `hermes chat` (RUNTIME=hermes path)
//   workflow  — self-contained JSON DAG runner (see 17-02)
//
// Zero-dependency (PROJECT.md:127): Node v22 native only. The opencode run at
// gsd-dispatch.sh:691-697 is swapped for this adapter when RUNTIME=hermes; the
// surrounding run_with_timeout / tee / manifest pipeline is untouched so the
// 0/124/125 exit-code contract is preserved.
'use strict';

const child_process = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

// ARCHIVED at scripts/dispatch/archive/ → repo root is three levels up (../.. would land on scripts/)
const PROJECT_DIR = path.resolve(__dirname, '../../..');
const HERMES_CLI = 'hermes';
// opencode VARIANT {high,max,minimal} → hermes --reasoning (RESEARCH D4)
const REASONING_MAP = { minimal: 'low', high: 'medium', max: 'max' };
const DEFAULT_REASONING = 'medium';
// Hermes 未安裝時 fail-fast 的 HINT(RESEARCH P6, 已驗證的 Nous Research 資訊)
const HERMES_HINT = [
  '✗ hermes CLI 未安裝',
  'HINT: 安裝 Nous Research Hermes Agent v0.20.6+ (https://hermes-agent.nousresearch.com)',
  '      CLI 位於 ~/.local/bin/hermes(macOS/Linux 通用)',
  '      RUNTIME=hermes 需要 Hermes 才能派工;使用預設 RUNTIME=opencode 則無需安裝',
].join('\n');

function parseArgs(argv) {
  const args = { _: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    switch (a) {
      case '--prompt-file': args.promptFile = argv[++i]; break;
      case '-m': case '--model': args.model = argv[++i]; break;
      case '-v': case '--variant': args.variant = argv[++i]; break;
      case '--in': args.in = argv[++i]; break;
      case '--budget': args.budget = parseInt(argv[++i], 10) || 3600; break;
      case '--phases':
        args.phases = (argv[++i] || '').split(',').map((x) => x.trim()).filter(Boolean).map(Number);
        break;
      case '--file': args.file = argv[++i]; break;
      case '--dry-run': args.dryRun = true; break;
      default: args._.push(a);
    }
  }
  return args;
}

// Pre-check: hermes 存在(ENOENT 才視為未安裝——stub 或 --version 非零仍繼續)。
// exit 127 是 fail-fast 的專用碼,不在 0/124/125 契約內(RESEARCH I4)。
function checkHermesCli() {
  const res = child_process.spawnSync(HERMES_CLI, ['--version'], { encoding: 'utf8', timeout: 10000 });
  if (res.error && res.error.code === 'ENOENT') {
    console.error(HERMES_HINT);
    process.exit(127);
  }
}

function sigNum(sig) {
  return sig === 'SIGINT' ? 2 : sig === 'SIGTERM' ? 15 : 15;
}

// ---------------- dispatch ----------------
// node hermes.cjs dispatch --prompt-file <f> -m <model> -v <variant> --in <dir> --budget <secs>
function cmdDispatch(args) {
  checkHermesCli();
  const promptFile = args.promptFile;
  if (!promptFile || !fs.existsSync(promptFile)) {
    console.error('✗ --prompt-file 必須指向存在的檔案' + (promptFile ? ': ' + promptFile : ''));
    process.exit(2);
  }
  const model = args.model || process.env.MODEL || 'agnes-2.5-flash';
  const variant = args.variant || process.env.VARIANT || 'high';
  const reasoning = REASONING_MAP[variant] || DEFAULT_REASONING;
  const budget = args.budget || 3600;
  const workdir = args.in ? path.resolve(args.in) : process.cwd();

  // RESEARCH D2/verified contract: --query-file 避免 argv escaping 邊界情況;
  // --oneshot/--quiet/--source tool 避免 TTY spinner 污染 soldier log + idle watcher
  // (RESEARCH P10);--yolo 避免 approval prompt 卡住被 idle watcher 判定 125 (P2)。
  const hermesArgs = [
    'chat',
    '--query-file', promptFile,
    '-m', model,
    '--in', workdir,
    '--oneshot',
    '--quiet',
    '--source', 'tool',
    '--yolo',
    '--run-budget', String(budget),
    '--reasoning', reasoning,
  ];

  let sessionId = null;
  let signaled = null;
  // W1(PLAN-CHECK):單一 spawn 規格——detached process group(以便 signal 時 group-kill)+
  // stdout+stderr 均 pipe：--quiet 模式下 session_id 走 stderr，非 quiet 下 Session: 走 stdout。
  const child = child_process.spawn(HERMES_CLI, hermesArgs, {
    detached: true,
    stdio: ['ignore', 'pipe', 'pipe'],
  });

  const captureSessionId = (text) => {
    // --quiet 模式: "session_id: 20260904_..."（stderr）
    // 非 quiet 模式: "Session:        20260904_..."（stdout）
    const m = text.match(/\bsession_id:\s*([A-Za-z0-9_-]+)/) || text.match(/\bSession:\s+([A-Za-z0-9_-]+)/);
    if (m && !sessionId) sessionId = m[1];
  };

  child.stdout.on('data', (chunk) => {
    process.stdout.write(chunk);
    captureSessionId(chunk.toString());
  });

  child.stderr.on('data', (chunk) => {
    process.stderr.write(chunk);
    captureSessionId(chunk.toString());
  });

  // Heartbeat: --quiet --source tool 模式下 hermes 不輸出到 stdout，
  // idle watcher 監控 LOG_FILE 增長，看不到活動會在 600s 後 kill。
  // 每 30s 輸出一行 heartbeat，讓 idle watcher 知道 hermes 還活著。
  const heartbeat = setInterval(() => {
    process.stdout.write(`[hermes-heartbeat] ${new Date().toISOString()} session=${sessionId || 'pending'}\n`);
  }, 30000);
  heartbeat.unref();

  const finish = (code) => {
    clearInterval(heartbeat);
    const sid = sessionId || ('ses_unknown-' + Math.floor(Date.now() / 1000));
    console.log('HERMES_SESSION_ID=' + sid);
    process.exit(code);
  };
  const killGroup = (sig) => {
    try { process.kill(-child.pid, sig); } catch (e) { /* process group 已不存在 */ }
  };

  child.on('close', (code, sig) => {
    if (signaled) {
      finish(128 + sigNum(signaled));
    } else if (sig) {
      finish(128 + sigNum(sig));
    } else {
      finish(code == null ? 1 : code);
    }
  });

  // 外層 run_with_timeout 的 SIGTERM 被 Node 捕獲 → 殺整個 hermes process group,
  // 確保 hermes 及其子進程終止、stdout pipe 關閉、tee 能返回,DISPATCH_RC 正確映射
  // 124/125(RESEARCH W4/W3)。143/130 = 128+signal,由 gsd-dispatch.sh 轉 124/125。
  process.on('SIGTERM', () => {
    signaled = 'SIGTERM';
    killGroup('SIGTERM');
    setTimeout(() => finish(128 + sigNum('SIGTERM')), 1500).unref();
  });
  process.on('SIGINT', () => {
    signaled = 'SIGINT';
    killGroup('SIGINT');
    setTimeout(() => finish(128 + sigNum('SIGINT')), 1500).unref();
  });
}

// ---------------- 共用插值工具(workflow 子命令也會用到) ----------------
function interpolateDeep(value, ctx, stepPhase) {
  if (typeof value === 'string') return interpolateString(value, ctx, stepPhase);
  if (Array.isArray(value)) return value.map((v) => interpolateDeep(v, ctx, stepPhase));
  if (value && typeof value === 'object') {
    const out = {};
    for (const [k, v] of Object.entries(value)) out[k] = interpolateDeep(v, ctx, stepPhase);
    return out;
  }
  return value;
}

function interpolateString(s, ctx, stepPhase) {
  let out = String(s);
  for (let i = 0; i < 20; i++) {
    const next = out.replace(/\{\{\s*([^{}]+?)\s*\}\}/g, (m, expr) => {
      const v = resolveExpr(expr.trim(), ctx, stepPhase);
      return v === undefined ? m : (typeof v === 'object' ? JSON.stringify(v) : String(v));
    });
    if (next === out) return out;
    out = next;
  }
  return out;
}

function resolveExpr(expr, ctx, stepPhase) {
  const padIdx = expr.match(/^padded\[(.+)\]$/);
  if (padIdx) {
    const inner = evalPath(ctx, padIdx[1].trim());
    const key = String(inner);
    return (ctx.padded && ctx.padded[key]) || key.padStart(2, '0');
  }
  if (expr === 'padded') {
    // 裸 {{ padded }} = padded[目前 step 的 phase](17-02 I10 修正)
    if (stepPhase === undefined) return undefined;
    const key = String(stepPhase);
    return (ctx.padded && ctx.padded[key]) || key.padStart(2, '0');
  }
  return evalPath(ctx, expr);
}

function evalPath(ctx, expr) {
  const parts = expr.replace(/\[(\d+)\]/g, '.$1').split('.');
  let val = ctx;
  for (const p of parts) {
    if (p === '') continue;
    if (val == null) return undefined;
    val = val[p];
  }
  return val;
}

function sleep(ms) {
  return new Promise((r) => setTimeout(r, ms));
}

// ---------------- workflow 子命令(17-02) ----------------
// node hermes.cjs workflow <template.json> [--in <dir>] [--dry-run] [--phases 11,12]
function cmdWorkflow(args) {
  const templatePath = args._[0];
  if (!templatePath) {
    console.error('✗ 用法: hermes.cjs workflow <template.json> [--in <dir>] [--dry-run] [--phases 11,12]');
    process.exit(2);
  }
  let raw;
  try {
    raw = JSON.parse(fs.readFileSync(templatePath, 'utf8'));
  } catch (e) {
    console.error('✗ 無法解析 workflow 模板 ' + templatePath + ': ' + e.message);
    process.exit(2);
  }
  const targetDir = args.in ? path.resolve(args.in) : process.cwd();
  const dryRun = !!args.dryRun;

  const envCtx = {
    MODEL: process.env.MODEL || '',
    VARIANT: process.env.VARIANT || '',
    TARGET_DIR: targetDir,
  };

  // 參數解析:parameter 預設值也參與插值(17-02 W7);PHASE 來自 workflow parameters,
  // 不從外部環境取(17-02 W4)。
  let params = {};
  for (const [k, v] of Object.entries(raw.parameters || {})) params[k] = v;
  params = interpolateDeep(params, { ...envCtx, ...params }, undefined);

  // CLI --phases 覆寫 parameters.phases(17-02 I2/I5)
  if (args.phases && args.phases.length > 0) params.phases = args.phases;

  // padded mapping:collect 所有 phase 值 → zero-padded(phase 1 → "01")
  const phases = collectPhases(raw, params);
  const padded = {};
  for (const p of phases) padded[String(p)] = String(p).padStart(2, '0');
  const ctx = { ...envCtx, ...params, padded };

  // 插值 steps(裸 {{ padded }} 需要目前 step 的 resolved phase → stepPhase 傳入)
  const steps = [];
  for (const rawStep of raw.steps || []) {
    const phaseExpr = typeof rawStep.phase === 'string' ? rawStep.phase : null;
    const resolvedPhase = phaseExpr
      ? interpolateString(phaseExpr, ctx, undefined)
      : (rawStep.phase != null ? String(rawStep.phase) : undefined);
    const stepCtx = { ...ctx, step: { ...rawStep, phase: resolvedPhase } };
    steps.push(interpolateDeep(rawStep, stepCtx, resolvedPhase));
  }
  const parallel = (raw.parallel || []).map((batch) =>
    batch.map((id) => interpolateString(id, ctx, undefined))
  );

  // 丟棄解析不出參數的 step(例如 --phases 11,12 覆寫後第 3 步參照 phases[2])
  const dropped = steps.filter((s) => String(s.id).includes('{{') ||
    (s.phase != null && String(s.phase).includes('{{')));
  const keep = steps.filter((s) => !String(s.id).includes('{{') &&
    (s.phase == null || !String(s.phase).includes('{{')));

  const validation = validateDag(keep);
  if (validation.error) {
    console.error('✗ 工作流 DAG 驗證失敗: ' + validation.error);
    process.exit(1);
  }

  if (dryRun) {
    console.log('WORKFLOW_DRY_RUN: ' + (raw.name || path.basename(templatePath)));
    console.log('WORKFLOW_DRY_RUN: target_dir=' + targetDir);
    console.log('WORKFLOW_DRY_RUN: parameters=' + JSON.stringify(params));
    console.log('WORKFLOW_DRY_RUN: steps=' + keep.length + ' (dropped=' + dropped.length + ')');
    for (const s of validation.order) {
      console.log('  step ' + s.id + ' [action=' + s.action + ' phase=' + (s.phase || '') +
        ' machine=' + (s.machine || 'localhost') + ' file=' + (s.file || '') + ']');
    }
    if (parallel.length) console.log('WORKFLOW_DRY_RUN: parallel_batches=' + JSON.stringify(parallel));
    process.exit(0);
  }

  executeWorkflow(raw.name || path.basename(templatePath, '.json'), keep, parallel, validation.order, targetDir)
    .then(() => {})
    .catch((e) => {
      console.error('✗ workflow 執行失敗: ' + e.message);
      process.exit(1);
    });
}

function collectPhases(raw, params) {
  const set = new Set();
  const add = (v) => {
    if (v == null || v === '') return;
    const n = parseInt(String(v), 10);
    if (!Number.isNaN(n)) set.add(n);
  };
  if (params.phase != null) add(params.phase);
  for (const key of ['phases', 'wave1', 'wave2']) {
    if (Array.isArray(params[key])) params[key].forEach(add);
  }
  for (const s of raw.steps || []) {
    if (s.phase != null) add(interpolateString(String(s.phase), { ...params }, undefined));
  }
  return [...set];
}

function validateDag(steps) {
  const ids = new Set(steps.map((s) => s.id));
  for (const s of steps) {
    for (const dep of s.depends_on || []) {
      if (!ids.has(dep)) return { error: 'step "' + s.id + '" 依賴不存在的 step "' + dep + '"' };
    }
  }
  const indeg = {};
  const adj = {};
  for (const s of steps) { indeg[s.id] = 0; adj[s.id] = []; }
  for (const s of steps) {
    for (const dep of s.depends_on || []) { adj[dep].push(s.id); indeg[s.id]++; }
  }
  const queue = steps.filter((s) => indeg[s.id] === 0).map((s) => s.id);
  const order = [];
  const byId = new Map(steps.map((s) => [s.id, s]));
  while (queue.length) {
    const id = queue.shift();
    order.push(byId.get(id));
    for (const next of adj[id]) {
      if (--indeg[next] === 0) queue.push(next);
    }
  }
  if (order.length !== steps.length) return { error: '偵測到循環依賴 (cycle)' };
  return { order };
}

function resolveMachine(machineName) {
  if (!machineName) return { type: 'local', name: 'localhost' };
  const file = process.env.GSD_MACHINES_JSON || path.join(os.homedir(), '.config', 'gsd-addon', 'machines.json');
  try {
    const data = JSON.parse(fs.readFileSync(file, 'utf8'));
    const m = (data.machines || {})[machineName];
    if (!m) return { type: 'local', name: machineName };
    return { type: m.type || 'local', name: machineName, spec: m };
  } catch (e) {
    // machines.json 不存在/格式錯誤 → 回退內建預設(localhost local)
    return { type: 'local', name: machineName };
  }
}

// check_file action:B1 修正的 find-based 匹配,容納 <N>-<slug>/ 目錄與所有
// SUMMARY 檔名變異(-type f 只查檔案;*-SUMMARY.md 匹配 11-SUMMARY.md/11-01-SUMMARY.md 等)。
function checkFileExistsFindBased(pattern, expectContent, targetDir) {
  if (!pattern) return 1;
  const match = String(pattern).match(/phases\/(\d+)/);
  if (!match) return 1;
  const phase = match[1];
  const isVerification = String(pattern).includes('VERIFICATION');
  const fileName = isVerification ? '*-VERIFICATION.md' : '*-SUMMARY.md';
  const base = path.join(targetDir, '.planning', 'phases');
  const cmd = 'find "' + base + '/' + phase + '-"* -type f -name "' + fileName + '" 2>/dev/null | head -1';
  try {
    const res = child_process.execSync(cmd, { encoding: 'utf8', stdio: ['pipe', 'pipe', 'ignore'], timeout: 15000 });
    const file = res.trim();
    if (!file) return 1;
    if (expectContent) {
      const content = fs.readFileSync(file, 'utf8');
      return content.includes(expectContent) ? 0 : 1;
    }
    return 0;
  } catch (e) {
    return 1;
  }
}

function runDispatch(step, targetDir) {
  const model = step.model || process.env.MODEL || '';
  const variant = step.variant || process.env.VARIANT || 'high';
  const env = { ...process.env, RUNTIME: 'hermes', MODE: 'execute', TARGET_DIR: targetDir };
  if (model) env.MODEL = model;
  if (variant) env.VARIANT = variant;
  const res = child_process.spawnSync(
    path.join(PROJECT_DIR, 'scripts', 'gsd-dispatch.sh'),
    [String(step.phase)],
    { stdio: 'inherit', env, timeout: 7200 * 1000 }
  );
  return res.status == null ? 1 : res.status;
}

function sendTelegram(message) {
  const res = child_process.spawnSync('hermes', ['send', '--to', 'telegram', String(message)], { stdio: 'inherit' });
  return res.status == null ? 1 : res.status;
}

// dispatch step 完成後,從 TARGET_DIR 最新的 manifest 讀 runtime_session_id
// (I3/17-02:per-step session 追蹤)
function readLatestSessionId(targetDir, phase) {
  try {
    const dir = path.join(targetDir, '.planning', 'soldier-logs');
    const files = fs.readdirSync(dir)
      .filter((f) => f.startsWith('phase-' + phase + '-') && f.endsWith('-manifest.json'))
      .sort();
    if (!files.length) return undefined;
    const m = JSON.parse(fs.readFileSync(path.join(dir, files[files.length - 1]), 'utf8'));
    return m.runtime_session_id || m.opencode_session_id || undefined;
  } catch (e) {
    return undefined;
  }
}

function executeStep(step, targetDir) {
  if (step.action === 'dispatch') {
    return { exit_code: runDispatch(step, targetDir) };
  }
  if (step.action === 'check_file') {
    return { exit_code: checkFileExistsFindBased(step.file, step.expect_content, targetDir) };
  }
  if (step.action === 'send_telegram') {
    if (!step.message) return { exit_code: 1, error: 'send_telegram 缺少 message' };
    return { exit_code: sendTelegram(step.message) };
  }
  return { exit_code: 1, error: 'unknown action: ' + step.action };
}

async function executeWorkflow(name, steps, parallel, order, targetDir) {
  const startedAt = Date.now();
  const state = {
    workflow: name,
    status: 'running',
    started_at: new Date(startedAt).toISOString(),
    completed_at: null,
    duration_ms: 0,
    steps: [],
  };
  const byId = new Map(steps.map((s) => [s.id, s]));
  const results = new Map();
  const done = new Set();
  const remaining = new Set(steps.map((s) => s.id));
  let lastExitCode = 0;
  let halted = false;

  const batchMembers = new Map();
  parallel.forEach((batch, i) => batchMembers.set(i, new Set(batch)));

  const record = (step, status, extra) => {
    state.steps.push({ id: step.id, status, action: step.action, ...extra });
    results.set(step.id, { status, exit_code: extra && extra.exit_code != null ? extra.exit_code : -1 });
  };

  const shouldSkip = (step) => {
    const when = step.when;
    if (!when) return false;
    if (when.file_exists != null) {
      return checkFileExistsFindBased(when.file_exists, when.expect_content, targetDir) !== 0;
    }
    if (when.file_not_exists != null) {
      return checkFileExistsFindBased(when.file_not_exists, when.expect_content, targetDir) === 0;
    }
    if (when.exit_code_last_step != null) {
      return lastExitCode !== Number(when.exit_code_last_step);
    }
    return false;
  };

  const runStep = async (step) => {
    const stepStart = Date.now();
    const maxAttempts = step.retry && step.retry.max != null ? step.retry.max + 1 : 1;
    const backoff = step.retry && step.retry.backoff_ms != null ? step.retry.backoff_ms : 5000;
    const machine = resolveMachine(step.machine);

    // SSH scaffold(Phase 17 dry-run;真實 VM 派工 = human checkpoint, Phase 18+)
    if (machine.type === 'ssh') {
      record(step, 'dry-run', {
        machine: step.machine || 'localhost',
        exit_code: 0,
        duration_ms: Date.now() - stepStart,
        note: 'ssh-dispatch-scaffold (Phase 18+ live VM checkpoint)',
      });
      lastExitCode = 0;
      return;
    }

    let lastExit = -1;
    let lastError = '';
    let usedAttempts = 0;
    for (let attempt = 1; attempt <= maxAttempts; attempt++) {
      usedAttempts = attempt;
      const res = executeStep(step, targetDir);
      lastExit = res.exit_code;
      lastError = res.error || '';
      if (lastExit === 0) break;
      if (attempt < maxAttempts) await sleep(backoff);
    }

    const stepStatus = lastExit === 0 ? 'success' : 'failed';
    record(step, stepStatus, {
      machine: step.machine || 'localhost',
      exit_code: lastExit,
      attempts: usedAttempts,
      duration_ms: Date.now() - stepStart,
      start_time: new Date(stepStart).toISOString(),
      ...(step.action === 'dispatch' ? { session_id: readLatestSessionId(targetDir, step.phase) } : {}),
      ...(lastError ? { error: lastError } : {}),
    });
    lastExitCode = lastExit;

    if (lastExit !== 0 && step.error_policy === 'halt') {
      halted = true;
      throw new Error('step ' + step.id + ' failed with error_policy=halt');
    }
  };

  const executeOne = async (step) => {
    if (halted) {
      record(step, 'skipped', { machine: step.machine || 'localhost', note: 'halted by prior error_policy=halt' });
      return;
    }
    if (shouldSkip(step)) {
      record(step, 'skipped', { machine: step.machine || 'localhost' });
      return;
    }
    try {
      await runStep(step);
    } catch (e) {
      record(step, 'failed', { machine: step.machine || 'localhost', error: e.message });
    }
  };

  while (remaining.size > 0 && !halted) {
    const ready = [...remaining].filter((id) =>
      (byId.get(id).depends_on || []).every((d) => done.has(d))
    );
    if (!ready.length) {
      for (const id of remaining) record(byId.get(id), 'blocked', { machine: byId.get(id).machine || 'localhost' });
      break;
    }
    let executed = false;
    // 優先執行完整就緒的 parallel batch(Promise.allSettled 無 silent failures)
    for (const members of batchMembers.values()) {
      if ([...members].every((id) => ready.includes(id))) {
        await Promise.allSettled([...members].map((id) => executeOne(byId.get(id))));
        for (const id of members) { done.add(id); remaining.delete(id); }
        executed = true;
        break;
      }
    }
    if (!executed) {
      const id = ready[0];
      await executeOne(byId.get(id));
      done.add(id);
      remaining.delete(id);
    }
  }

  const failedCount = state.steps.filter((s) => s.status === 'failed').length;
  const skippedCount = state.steps.filter((s) => s.status === 'skipped').length;
  if (halted) {
    state.status = 'failed';
  } else if (failedCount > 0) {
    state.status = 'partial';
  } else {
    state.status = 'complete';
  }
  state.completed_at = new Date().toISOString();
  state.duration_ms = Date.now() - startedAt;
  const statePath = path.join(targetDir, 'workflow-state.json');
  fs.writeFileSync(statePath, JSON.stringify(state, null, 2));
  console.log('workflow ' + name + ': status=' + state.status +
    ' (steps=' + state.steps.length + ', failed=' + failedCount + ', skipped=' + skippedCount + ')');
}

// ---------------- main ----------------
const cmd = process.argv[2];
const args = parseArgs(process.argv.slice(3));
if (cmd === 'dispatch') {
  cmdDispatch(args);
} else if (cmd === 'workflow') {
  cmdWorkflow(args);
} else {
  console.error('✗ 用法: hermes.cjs <dispatch|workflow> ...');
  process.exit(2);
}