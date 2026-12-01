let keysAttached = false;
let lookAttached = false;

export function setTimeout(cb, ms) {
  return globalThis.setTimeout(cb, ms);
}

export function nowMs() {
  return Date.now();
}

// Victory jingle (rising arpeggio + shimmer). Also releases pointer lock so the
// "Play again" button can be clicked.
export function playWin() {
  try {
    document.exitPointerLock?.();
  } catch (_) {}
  try {
    const Ctx = window.AudioContext || window.webkitAudioContext;
    if (!Ctx) return;
    const ctx = new Ctx();
    const notes = [523.25, 659.25, 783.99, 1046.5, 1318.5];
    notes.forEach((freq, i) => {
      const t = ctx.currentTime + i * 0.11;
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = i === notes.length - 1 ? "sine" : "triangle";
      osc.frequency.value = freq;
      gain.gain.setValueAtTime(0.0001, t);
      gain.gain.exponentialRampToValueAtTime(0.18, t + 0.02);
      gain.gain.exponentialRampToValueAtTime(0.0001, t + (i === notes.length - 1 ? 1.4 : 0.35));
      osc.connect(gain).connect(ctx.destination);
      osc.start(t);
      osc.stop(t + 1.5);
    });
    setTimeout(() => ctx.close?.(), 2500);
  } catch (_) {}
}

// Heartbeat that quickens and gets louder as the awake angel closes in. The
// angel is invisible, so this is how you feel it coming. Silent beyond 9 cells.
const HEARTBEAT_RANGE = 9;
let heartbeatDistance = Infinity;
let heartbeatPan = 0;
let heartbeatBehind = false;
let heartbeatCtx = null;
let heartbeatRunning = false;

// `pan` is -1 (left) .. 1 (right) and `behind` muffles the sound, so you can
// tell which way the angel is coming from.
export function setAngelDistance(d, pan, behind) {
  heartbeatDistance = d < HEARTBEAT_RANGE ? d : Infinity;
  heartbeatPan = Math.max(-1, Math.min(1, pan));
  heartbeatBehind = behind;
  if (heartbeatDistance !== Infinity && !heartbeatRunning) {
    heartbeatRunning = true;
    heartbeatBeat();
  }
}

// Background horror audio:
// - "eerie": unsettling dark ambient drone + ghostly high dissonance until the
//   key is picked up.
// - "shepard": continuous rising Shepard-Risset tone once you have the key.
// - "off": silent (lidar off, won, or caught).
let musicMode = "off";
let musicCtx = null;
let musicNodes = null;
let shepardTimer = null;
let musicUnlockBound = false;

function ensureMusicUnlock() {
  if (musicUnlockBound) return;
  musicUnlockBound = true;
  const resume = () => {
    if (musicCtx && musicCtx.state === "suspended") {
      musicCtx.resume().catch(() => {});
    }
  };
  window.addEventListener("pointerdown", resume, { passive: true });
  window.addEventListener("keydown", resume, { passive: true });
}

function stopMusicNodes() {
  if (shepardTimer !== null) {
    clearTimeout(shepardTimer);
    shepardTimer = null;
  }
  if (!musicNodes) return;
  const { ctx, master, oscs } = musicNodes;
  musicNodes = null;
  try {
    const t = ctx.currentTime;
    master.gain.cancelScheduledValues(t);
    master.gain.setValueAtTime(Math.max(master.gain.value, 0.0001), t);
    master.gain.exponentialRampToValueAtTime(0.0001, t + 0.35);
    setTimeout(() => {
      for (const o of oscs) {
        try { o.stop(); } catch (_) {}
      }
      try { master.disconnect(); } catch (_) {}
    }, 420);
  } catch (_) {}
}

function startEerie(ctx) {
  const t = ctx.currentTime;
  const master = ctx.createGain();
  master.gain.setValueAtTime(0.0001, t);
  master.gain.exponentialRampToValueAtTime(0.16, t + 1.4);
  master.connect(ctx.destination);

  // Dark detuned drone (A1 + Bb1 minor second + Eb2 tritone) through a sweeping lowpass.
  const lowpass = ctx.createBiquadFilter();
  lowpass.type = "lowpass";
  lowpass.frequency.setValueAtTime(190, t);
  lowpass.Q.value = 3.5;
  lowpass.connect(master);

  const lfo = ctx.createOscillator();
  const lfoGain = ctx.createGain();
  lfo.type = "sine";
  lfo.frequency.value = 0.09;
  lfoGain.gain.value = 110;
  lfo.connect(lfoGain).connect(lowpass.frequency);

  const oscs = [lfo];
  const droneSpec = [
    ["sawtooth", 55.0, 0.35],
    ["triangle", 58.27, 0.28],
    ["sine", 77.78, 0.22],
  ];
  for (const [type, freq, amp] of droneSpec) {
    const o = ctx.createOscillator();
    const g = ctx.createGain();
    o.type = type;
    o.frequency.setValueAtTime(freq, t);
    g.gain.value = amp;
    o.connect(g).connect(lowpass);
    oscs.push(o);
  }

  // Hollow high dissonant shimmer that drifts in and out.
  const shimmerBus = ctx.createGain();
  shimmerBus.gain.setValueAtTime(0.035, t);
  const band = ctx.createBiquadFilter();
  band.type = "bandpass";
  band.frequency.value = 520;
  band.Q.value = 4.0;
  shimmerBus.connect(band).connect(master);

  const shimmerLfo = ctx.createOscillator();
  const shimmerLfoGain = ctx.createGain();
  shimmerLfo.type = "sine";
  shimmerLfo.frequency.value = 0.065;
  shimmerLfoGain.gain.value = 0.03;
  shimmerLfo.connect(shimmerLfoGain).connect(shimmerBus.gain);
  oscs.push(shimmerLfo);

  for (const freq of [311.13, 329.63, 466.16]) {
    const o = ctx.createOscillator();
    o.type = "sine";
    o.frequency.setValueAtTime(freq, t);
    o.connect(shimmerBus);
    oscs.push(o);
  }

  for (const o of oscs) o.start(t);
  musicNodes = { ctx, master, oscs };
}

function startShepard(ctx) {
  const t0 = ctx.currentTime;
  const master = ctx.createGain();
  master.gain.setValueAtTime(0.0001, t0);
  master.gain.exponentialRampToValueAtTime(0.16, t0 + 0.25);
  master.connect(ctx.destination);

  // Long noise buffer (~2.8s) for big, dark crashing cymbals (not a bright hi-hat).
  const noiseLen = Math.floor(ctx.sampleRate * 2.8);
  const noiseBuf = ctx.createBuffer(1, noiseLen, ctx.sampleRate);
  const data = noiseBuf.getChannelData(0);
  for (let i = 0; i < noiseLen; i++) data[i] = Math.random() * 2 - 1;

  // Deep booming & shrouding suspense bass impact.
  const boomBass = (now, urgency) => {
    const lp = ctx.createBiquadFilter();
    lp.type = "lowpass";
    lp.frequency.setValueAtTime(200 + 80 * urgency, now);
    lp.frequency.exponentialRampToValueAtTime(58, now + 1.8);
    lp.Q.value = 2.0;
    lp.connect(master);

    const dur = 2.2 - 0.9 * urgency;
    const sub = ctx.createOscillator();
    const subGain = ctx.createGain();
    sub.type = "sine";
    sub.frequency.setValueAtTime(68, now);
    sub.frequency.exponentialRampToValueAtTime(26, now + 0.4);
    subGain.gain.setValueAtTime(0.0001, now);
    subGain.gain.exponentialRampToValueAtTime(0.75, now + 0.03);
    subGain.gain.exponentialRampToValueAtTime(0.0001, now + dur);
    sub.connect(subGain).connect(lp);
    sub.start(now);
    sub.stop(now + dur + 0.1);

    // Shrouding dark dissonant rumble that swells & lingers.
    for (const [f0, f1, amp] of [[41.2, 34.0, 0.28], [43.9, 36.2, 0.24]]) {
      const o = ctx.createOscillator();
      const g = ctx.createGain();
      o.type = "sawtooth";
      o.frequency.setValueAtTime(f0, now);
      o.frequency.exponentialRampToValueAtTime(f1, now + dur);
      g.gain.setValueAtTime(0.0001, now);
      g.gain.exponentialRampToValueAtTime(amp, now + 0.12);
      g.gain.exponentialRampToValueAtTime(0.0001, now + dur);
      o.connect(g).connect(lp);
      o.start(now);
      o.stop(now + dur + 0.1);
    }
  };

  // Full, dark orchestral crash cymbal (low bronze body + warm shimmer wash,
  // tamed top end so it sounds like a big crash rather than a hi-hat).
  const crashCymbal = (now, urgency) => {
    const src = ctx.createBufferSource();
    src.buffer = noiseBuf;
    const hp = ctx.createBiquadFilter();
    hp.type = "highpass";
    hp.frequency.setValueAtTime(900, now);
    const body = ctx.createBiquadFilter();
    body.type = "peaking";
    body.frequency.setValueAtTime(2600, now);
    body.Q.value = 0.9;
    body.gain.value = 5;
    const lp = ctx.createBiquadFilter();
    lp.type = "lowpass";
    lp.frequency.setValueAtTime(6800, now);
    lp.frequency.exponentialRampToValueAtTime(2200, now + 2.1);

    const dur = 2.3 - 0.8 * urgency;
    const g = ctx.createGain();
    g.gain.setValueAtTime(0.0001, now);
    g.gain.exponentialRampToValueAtTime(0.26, now + 0.028);
    g.gain.exponentialRampToValueAtTime(0.11, now + 0.45);
    g.gain.exponentialRampToValueAtTime(0.0001, now + dur);
    src.connect(hp).connect(body).connect(lp).connect(g).connect(master);
    src.start(now);
    src.stop(now + dur + 0.1);

    // Lower bronze-gong / crash cymbal inharmonic partials.
    for (const f of [430, 620, 890, 1270, 1790]) {
      const o = ctx.createOscillator();
      const og = ctx.createGain();
      o.type = "triangle";
      o.frequency.setValueAtTime(f, now);
      og.gain.setValueAtTime(0.0001, now);
      og.gain.exponentialRampToValueAtTime(0.022, now + 0.02);
      og.gain.exponentialRampToValueAtTime(0.0001, now + dur * 0.85);
      o.connect(og).connect(lp);
      o.start(now);
      o.stop(now + dur);
    }
  };

  let hitCount = 0;
  musicNodes = { ctx, master, oscs: [] };

  const scheduleNext = () => {
    if (!musicNodes) return;
    // When the angel is still (frozen/observed) or far away, heartbeatDistance
    // is Infinity -> normal slow suspense pace. As it moves closer, speed up.
    const movingClose = heartbeatDistance < HEARTBEAT_RANGE;
    const urgency = movingClose
      ? Math.max(0, Math.min(1, 1 - heartbeatDistance / HEARTBEAT_RANGE))
      : 0;
    try {
      const now = ctx.currentTime;
      boomBass(now, urgency);
      if (hitCount % 2 === 0 || urgency > 0.65) {
        crashCymbal(now, urgency);
      }
      hitCount += 1;
    } catch (_) {}
    // Normal (still/far): ~2.6s..3.2s. Closing in: speeds up down to ~0.55s.
    const baseMs = movingClose ? 2400 - 1850 * urgency : 2600;
    const jitter = movingClose ? Math.floor(Math.random() * 250) : Math.floor(Math.random() * 600);
    shepardTimer = setTimeout(scheduleNext, baseMs + jitter);
  };

  scheduleNext();
}

export function setMusicMode(mode) {
  if (mode === musicMode) {
    if (mode !== "off" && musicCtx && musicCtx.state === "suspended") {
      musicCtx.resume().catch(() => {});
    }
    return;
  }
  musicMode = mode;
  stopMusicNodes();
  if (mode === "off") return;
  try {
    ensureMusicUnlock();
    const Ctx = window.AudioContext || window.webkitAudioContext;
    if (!Ctx) return;
    musicCtx = musicCtx || new Ctx();
    if (musicCtx.state === "suspended") {
      musicCtx.resume().catch(() => {});
    }
    if (mode === "eerie") startEerie(musicCtx);
    else if (mode === "shepard") startShepard(musicCtx);
  } catch (_) {}
}

function heartbeatBeat() {
  if (heartbeatDistance === Infinity) {
    heartbeatRunning = false;
    return;
  }
  const closeness = 1 - heartbeatDistance / HEARTBEAT_RANGE; // 0 far .. 1 touching
  try {
    const Ctx = window.AudioContext || window.webkitAudioContext;
    if (Ctx) {
      heartbeatCtx = heartbeatCtx || new Ctx();
      const ctx = heartbeatCtx;
      const t = ctx.currentTime;
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = "sine";
      osc.frequency.setValueAtTime(70 + 40 * closeness, t);
      osc.frequency.exponentialRampToValueAtTime(35, t + 0.18);
      const peak = 0.05 + 0.3 * closeness;
      gain.gain.setValueAtTime(0.0001, t);
      gain.gain.exponentialRampToValueAtTime(peak, t + 0.01);
      gain.gain.exponentialRampToValueAtTime(0.0001, t + 0.2);
      // Behind you the beat is muffled; then it is panned to its side.
      const filter = ctx.createBiquadFilter();
      filter.type = "lowpass";
      filter.frequency.value = heartbeatBehind ? 180 : 900;
      const panner = ctx.createStereoPanner
        ? ctx.createStereoPanner()
        : null;
      if (panner) panner.pan.value = heartbeatPan;
      osc.connect(gain).connect(filter);
      (panner ? filter.connect(panner).connect(ctx.destination) : filter.connect(ctx.destination));
      osc.start(t);
      osc.stop(t + 0.22);
    }
  } catch (_) {}
  // Far away: one beat per second. Touching: about four per second.
  const gap = 1000 - 750 * closeness;
  setTimeout(heartbeatBeat, gap);
}

// Jumpscare horror sting when the weeping angel catches you (sub-bass slam +
// FM-modulated dissonant shriek + distorted bandpass roar); also releases
// pointer lock so buttons can be clicked.
export function playLose() {
  try {
    document.exitPointerLock?.();
  } catch (_) {}
  try {
    const Ctx = window.AudioContext || window.webkitAudioContext;
    if (!Ctx) return;
    const ctx = new Ctx();
    const t = ctx.currentTime;
    const dur = 0.85;

    // Master soft-clipping distortion bus at comfortable jumpscare level.
    const shaper = ctx.createWaveShaper();
    const curve = new Float32Array(256);
    for (let i = 0; i < 256; i++) {
      const x = (i * 2) / 255 - 1;
      curve[i] = Math.tanh(x * 2.2);
    }
    shaper.curve = curve;

    const master = ctx.createGain();
    master.gain.setValueAtTime(0.0001, t);
    master.gain.exponentialRampToValueAtTime(0.28, t + 0.005);
    master.gain.exponentialRampToValueAtTime(0.18, t + 0.35);
    master.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    shaper.connect(master).connect(ctx.destination);

    // 1. Sub-bass slam (120 Hz -> 24 Hz).
    const slam = ctx.createOscillator();
    const slamGain = ctx.createGain();
    slam.type = "sine";
    slam.frequency.setValueAtTime(120, t);
    slam.frequency.exponentialRampToValueAtTime(24, t + 0.35);
    slamGain.gain.setValueAtTime(0.95, t);
    slamGain.gain.exponentialRampToValueAtTime(0.001, t + 0.75);
    slam.connect(slamGain).connect(shaper);
    slam.start(t);
    slam.stop(t + dur);

    // 2. FM-modulated dissonant metallic horror shriek cluster.
    const fmOsc = ctx.createOscillator();
    const fmGain = ctx.createGain();
    fmOsc.type = "sine";
    fmOsc.frequency.setValueAtTime(37, t);
    fmGain.gain.setValueAtTime(48, t);
    fmOsc.connect(fmGain);
    fmOsc.start(t);
    fmOsc.stop(t + dur);

    for (const [f, a] of [
      [311.1, 0.16],
      [440.0, 0.14],
      [622.3, 0.2],
      [659.3, 0.2],
      [1174.7, 0.16],
      [1760.0, 0.12],
    ]) {
      const o = ctx.createOscillator();
      const g = ctx.createGain();
      o.type = "sawtooth";
      o.frequency.setValueAtTime(f, t);
      fmGain.connect(o.frequency);
      g.gain.setValueAtTime(a, t);
      g.gain.exponentialRampToValueAtTime(0.001, t + dur);
      o.connect(g).connect(shaper);
      o.start(t);
      o.stop(t + dur);
    }

    // 3. Harsh bandpass-filtered static/roar burst.
    const noiseLen = Math.floor(ctx.sampleRate * dur);
    const noiseBuf = ctx.createBuffer(1, noiseLen, ctx.sampleRate);
    const data = noiseBuf.getChannelData(0);
    for (let i = 0; i < noiseLen; i++) data[i] = Math.random() * 2 - 1;
    const noise = ctx.createBufferSource();
    noise.buffer = noiseBuf;
    const hp = ctx.createBiquadFilter();
    hp.type = "highpass";
    hp.frequency.setValueAtTime(450, t);
    const lp = ctx.createBiquadFilter();
    lp.type = "lowpass";
    lp.frequency.setValueAtTime(5500, t);
    const ng = ctx.createGain();
    ng.gain.setValueAtTime(0.55, t);
    ng.gain.exponentialRampToValueAtTime(0.001, t + dur);
    noise.connect(hp).connect(lp).connect(ng).connect(shaper);
    noise.start(t);
    noise.stop(t + dur);

    setTimeout(() => ctx.close?.(), 1500);
  } catch (_) {}
}

export function debugLog(s) {
  console.log("[animator]", s);
  globalThis.__animatorLog = (globalThis.__animatorLog || []).concat([s]);
}

/** Drop duplicate toggle events (automation / double-bound handlers). */
export function shouldToggle() {
  const now = performance.now();
  if (now - (globalThis.__animatorLastToggle || 0) < 400) return false;
  globalThis.__animatorLastToggle = now;
  return true;
}

/**
 * Document-level lidar actions. Bypasses Lustre's vdom event-path cache
 * (which breaks when the DOM is instrumented). Callbacks are swapped on
 * every attach; the listener is registered once.
 */
export function attachActions(setLidar, onScan) {
  globalThis.__animatorSetLidar = setLidar;
  globalThis.__animatorOnScan = onScan;
  if (globalThis.__animatorActionsBound) return;
  globalThis.__animatorActionsBound = true;
  let lastToggleAt = 0;
  globalThis.__animatorActionHandler = (e) => {
    const el = e.target?.closest?.("[data-action]");
    if (!el) return;
    const action = el.getAttribute("data-action");
    if (action === "lidar-toggle") {
      e.preventDefault();
      e.stopPropagation();
      const now = performance.now();
      if (now - lastToggleAt < 250) return;
      lastToggleAt = now;
      const wantOn = document.querySelector(".app")?.dataset?.lidar !== "on";
      try {
        globalThis.__animatorSetLidar?.(wantOn);
      } catch (err) {
        console.error("lidar toggle failed", err);
      }
    } else if (action === "lidar-scan") {
      e.preventDefault();
      e.stopPropagation();
      try {
        globalThis.__animatorOnScan?.();
      } catch (err) {
        console.error("lidar scan failed", err);
      }
    }
  };
  document.addEventListener("click", globalThis.__animatorActionHandler, true);
}

// Short crystalline chime when collecting a purple soul shard.
export function playShard() {
  try {
    const Ctx = window.AudioContext || window.webkitAudioContext;
    if (!Ctx) return;
    musicCtx = musicCtx || new Ctx();
    const ctx = musicCtx;
    if (ctx.state === "suspended") ctx.resume().catch(() => {});
    const t = ctx.currentTime;
    const notes = [880, 1318.5];
    notes.forEach((freq, i) => {
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = "triangle";
      osc.frequency.setValueAtTime(freq, t + i * 0.045);
      gain.gain.setValueAtTime(0.0001, t + i * 0.045);
      gain.gain.exponentialRampToValueAtTime(0.11, t + i * 0.045 + 0.012);
      gain.gain.exponentialRampToValueAtTime(0.0001, t + i * 0.045 + 0.16);
      osc.connect(gain).connect(ctx.destination);
      osc.start(t + i * 0.045);
      osc.stop(t + i * 0.045 + 0.18);
    });
  } catch (_) {}
}

export function attachKeys(onKey) {
  if (keysAttached) return;
  keysAttached = true;
  window.addEventListener("keydown", (e) => {
    if (isTyping(e)) return;
    if (e.key === "l" || e.key === "L" || e.key === "m" || e.key === "M") {
      e.preventDefault();
      onKey(e.key);
    }
  });
}

function isTyping(e) {
  const tag = (e.target && e.target.tagName) || "";
  return tag === "TEXTAREA" || tag === "INPUT" || !!e.target?.isContentEditable;
}

function lidarOn() {
  return document.querySelector(".app")?.dataset.lidar === "on";
}

// Movement keys → [walk, strafe, turn] contribution while held.
// W/S walk, A/D strafe, arrows (or Q/E) turn; the mouse looks.
const MOVE_KEYS = {
  w: [1, 0, 0], s: [-1, 0, 0],
  a: [0, -1, 0], d: [0, 1, 0],
  arrowup: [1, 0, 0], arrowdown: [-1, 0, 0],
  arrowleft: [0, 0, -1], arrowright: [0, 0, 1],
  q: [0, 0, -1], e: [0, 0, 1],
};

/**
 * Click canvas to pointer-lock (look with mouse).
 * Hold left-click (while locked) or Space to stream lidar points; hold
 * W/S to walk, A/D to strafe, arrows or Q/E to turn smoothly. The click that acquires the lock
 * does not scan.
 *
 * While any input is active, calls onFrame(lookDx, scanning, walk, strafe, turn, dt,
 * spaceHeld) once per animation frame (dt in seconds), and onStreamEnd() when a
 * held scan is released. Holding the mouse only ever sprays; the standing
 * top-to-bottom sweep belongs to Space.
 */
export function attachMouseLook(onFrame, onStreamEnd) {
  if (lookAttached) return;
  lookAttached = true;

  let lockAt = 0;
  let pendingDx = 0;
  let mouseHeld = false;
  let rightHeld = false;
  let spaceHeld = false;
  let shiftHeld = false;
  const movesHeld = new Set();
  let frameScheduled = false;
  let lastTs = 0;

  const scanning = () => mouseHeld || rightHeld || spaceHeld;
  const axes = () => {
    let walk = 0;
    let strafe = 0;
    let turn = 0;
    for (const k of movesHeld) {
      walk += MOVE_KEYS[k][0];
      strafe += MOVE_KEYS[k][1];
      turn += MOVE_KEYS[k][2];
    }
    const clamp = (v) => Math.max(-1, Math.min(1, v));
    return [clamp(walk), clamp(strafe), clamp(turn)];
  };
  const active = () => scanning() || movesHeld.size > 0;

  const schedule = () => {
    if (frameScheduled) return;
    frameScheduled = true;
    requestAnimationFrame((ts) => {
      frameScheduled = false;
      // First frame after idle: assume one 60 Hz frame rather than a huge gap.
      const dt = lastTs ? Math.min((ts - lastTs) / 1000, 0.05) : 1 / 60;
      const dx = pendingDx;
      pendingDx = 0;
      const [walk, strafe, turn] = axes();
      const held = scanning();
      if (dx !== 0 || active() || lidarOn()) {
        onFrame(dx, held, walk, strafe, turn, dt, spaceHeld, shiftHeld, rightHeld);
      }
      if (active() || lidarOn()) {
        lastTs = ts;
        schedule();
      } else {
        lastTs = 0;
      }
    });
  };

  const release = (which) => {
    const was = scanning();
    if (which === "mouse") mouseHeld = false;
    else if (which === "right") rightHeld = false;
    else spaceHeld = false;
    if (was && !scanning()) onStreamEnd();
  };

  window.addEventListener("keydown", (e) => {
    if (isTyping(e) || !lidarOn()) return;
    if (e.key === "Shift") {
      shiftHeld = true;
      return;
    }
    shiftHeld = e.shiftKey;
    const k = e.key.toLowerCase();
    if (e.key === " ") {
      e.preventDefault();
      if (spaceHeld) return;
      spaceHeld = true;
      schedule();
    } else if (k in MOVE_KEYS) {
      e.preventDefault();
      movesHeld.add(k);
      schedule();
    }
  });
  window.addEventListener("keyup", (e) => {
    if (e.key === "Shift") {
      shiftHeld = false;
      return;
    }
    shiftHeld = e.shiftKey;
    if (e.key === " ") release("space");
    else movesHeld.delete(e.key.toLowerCase());
  });
  window.addEventListener("blur", () => {
    movesHeld.clear();
    shiftHeld = false;
    release("mouse");
    release("right");
    release("space");
  });

  const bind = (canvas) => {
    if (!canvas || canvas.dataset.lookBound === "1") return;
    canvas.dataset.lookBound = "1";
    canvas.style.cursor = "crosshair";
    canvas.title =
      "Click to mouse-look · while locked, hold click = stream scan · Esc releases";

    canvas.addEventListener("click", () => {
      if (document.pointerLockElement !== canvas) {
        canvas.requestPointerLock?.();
      }
    });

    document.addEventListener("contextmenu", (e) => {
      if (document.pointerLockElement === canvas || lidarOn()) {
        e.preventDefault();
      }
    });

    document.addEventListener("mousedown", (e) => {
      if (document.pointerLockElement !== canvas) return;
      if (e.button !== 0 && e.button !== 2) return;
      if (performance.now() - lockAt < 350) return;
      e.preventDefault();
      if (e.button === 0) mouseHeld = true;
      else rightHeld = true;
      schedule();
    });
    document.addEventListener("mouseup", (e) => {
      if (e.button === 0) release("mouse");
      else if (e.button === 2) release("right");
    });

    document.addEventListener("pointerlockchange", () => {
      const locked = document.pointerLockElement === canvas;
      canvas.style.cursor = locked ? "none" : "crosshair";
      if (locked) lockAt = performance.now();
      else {
        release("mouse");
        release("right");
      }
    });

    document.addEventListener("mousemove", (e) => {
      if (document.pointerLockElement !== canvas) return;
      if (e.movementX === 0) return;
      pendingDx += e.movementX;
      schedule();
    });
  };

  const tryBind = () => {
    const canvas = document.getElementById("animation-canvas");
    if (canvas) bind(canvas);
    else requestAnimationFrame(tryBind);
  };
  tryBind();
  // While lidar is on the loop keeps ticking even when you stand still, so the
  // weeping angel can move whenever you are not looking at it.
  setInterval(() => {
    if (lidarOn()) schedule();
  }, 250);
}
