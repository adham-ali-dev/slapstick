'use strict';

/* =========================================================================
   Slapstick - core: constants, helpers, canvas, input, audio, particles
   ========================================================================= */

const W = 1280;
const H = 720;
const GROUND_Y = 620;
const WALL_L = 30;
const WALL_R = W - 30;
const TAU = Math.PI * 2;

const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
const lerp = (a, b, t) => a + (b - a) * t;
const rand = (a, b) => a + Math.random() * (b - a);
const randInt = (a, b) => Math.floor(a + Math.random() * (b - a + 1));
const pick = (arr) => arr[Math.floor(Math.random() * arr.length)];
const approach = (cur, tgt, d) => (cur < tgt ? Math.min(cur + d, tgt) : Math.max(cur - d, tgt));

function rectsOverlap(a, b) {
  return a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;
}

/* ------------------------------ storage ------------------------------ */

const Store = {
  key: 'slapstick.save.v1',
  data: { coins: 0, owned: ['fist', 'hammer', 'sword'], p1Skin: 0, p2Skin: 2 },

  load() {
    try {
      const raw = localStorage.getItem(this.key);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (parsed && typeof parsed === 'object') {
          if (typeof parsed.coins === 'number') this.data.coins = Math.max(0, Math.floor(parsed.coins));
          if (Array.isArray(parsed.owned)) {
            const owned = parsed.owned.filter((id) => typeof id === 'string' && WEAPON_ORDER.includes(id));
            this.data.owned = owned.includes('fist') ? owned : ['fist', ...owned];
          }
          if (typeof parsed.p1Skin === 'number') this.data.p1Skin = clamp(parsed.p1Skin, 0, SKINS.length - 1);
          if (typeof parsed.p2Skin === 'number') this.data.p2Skin = clamp(parsed.p2Skin, 0, SKINS.length - 1);
        }
      }
    } catch (err) {
      /* storage can be blocked (private mode, file://); the session still works in memory */
    }
  },

  save() {
    try {
      localStorage.setItem(this.key, JSON.stringify(this.data));
    } catch (err) {
      /* ignore: nothing breaks, progress just will not persist */
    }
  }
};

/* ------------------------------- audio ------------------------------- */

const Sound = {
  ctx: null,
  master: null,
  noiseBuf: null,
  volume: 0.32,

  init() {
    if (this.ctx) {
      if (this.ctx.state === 'suspended') this.ctx.resume();
      return;
    }
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return;
    try {
      this.ctx = new AC();
      this.master = this.ctx.createGain();
      this.master.gain.value = this.volume;
      this.master.connect(this.ctx.destination);
      const len = Math.floor(this.ctx.sampleRate * 0.7);
      const buf = this.ctx.createBuffer(1, len, this.ctx.sampleRate);
      const data = buf.getChannelData(0);
      for (let i = 0; i < len; i++) data[i] = Math.random() * 2 - 1;
      this.noiseBuf = buf;
    } catch (err) {
      this.ctx = null;
    }
  },

  tone(freq, dur, type, gain, slideTo, delay) {
    if (!this.ctx) return;
    const t = this.ctx.currentTime + (delay || 0);
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = type || 'sine';
    osc.frequency.setValueAtTime(freq, t);
    if (slideTo) osc.frequency.exponentialRampToValueAtTime(Math.max(20, slideTo), t + dur);
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(Math.max(0.0002, gain), t + 0.01);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    osc.connect(g);
    g.connect(this.master);
    osc.start(t);
    osc.stop(t + dur + 0.03);
  },

  noise(dur, opts) {
    if (!this.ctx || !this.noiseBuf) return;
    const o = opts || {};
    const t = this.ctx.currentTime + (o.delay || 0);
    const src = this.ctx.createBufferSource();
    src.buffer = this.noiseBuf;
    const filter = this.ctx.createBiquadFilter();
    filter.type = o.type || 'bandpass';
    filter.frequency.setValueAtTime(o.freq || 900, t);
    if (o.slideTo) filter.frequency.exponentialRampToValueAtTime(Math.max(40, o.slideTo), t + dur);
    filter.Q.value = o.q || 1;
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(Math.max(0.0002, o.gain || 0.2), t + 0.008);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    src.connect(filter);
    filter.connect(g);
    g.connect(this.master);
    src.start(t);
    src.stop(t + dur + 0.02);
  },

  click() {
    this.tone(520, 0.06, 'square', 0.1);
  },

  swing(heavy) {
    this.noise(heavy ? 0.18 : 0.12, { freq: heavy ? 1400 : 2200, slideTo: 400, gain: heavy ? 0.16 : 0.1, q: 1.4 });
  },

  hit(power) {
    const p = clamp(power, 0.35, 1.6);
    this.tone(150, 0.16, 'sine', 0.42 * p, 55);
    this.noise(0.13, { freq: 1100, slideTo: 300, gain: 0.3 * p, q: 0.8 });
    this.tone(320, 0.06, 'square', 0.09 * p, 180);
  },

  superHit() {
    this.tone(180, 0.34, 'sine', 0.5, 40);
    this.tone(90, 0.4, 'triangle', 0.4, 30);
    this.noise(0.3, { freq: 1600, slideTo: 200, gain: 0.4, q: 0.7 });
  },

  block() {
    this.tone(1180, 0.09, 'square', 0.12, 720);
    this.noise(0.08, { freq: 3200, gain: 0.12, q: 2 });
  },

  jump() {
    this.tone(300, 0.11, 'sine', 0.13, 560);
  },

  land() {
    this.noise(0.08, { freq: 500, type: 'lowpass', gain: 0.14 });
  },

  pickup() {
    this.tone(660, 0.08, 'triangle', 0.16);
    this.tone(990, 0.11, 'triangle', 0.14, 1200, 0.07);
  },

  coin() {
    this.tone(880, 0.06, 'square', 0.11);
    this.tone(1320, 0.1, 'square', 0.09, 1500, 0.06);
  },

  ready() {
    this.tone(520, 0.16, 'triangle', 0.12, 980);
    this.tone(780, 0.2, 'sine', 0.08, 1400, 0.06);
  },

  ko() {
    this.tone(260, 0.7, 'sawtooth', 0.2, 55);
    this.noise(0.5, { freq: 800, slideTo: 120, gain: 0.22, q: 0.6 });
  },

  explode() {
    this.noise(0.7, { freq: 1400, type: 'lowpass', slideTo: 120, gain: 0.5, q: 0.5 });
    this.tone(120, 0.6, 'sine', 0.45, 35);
  },

  tick() {
    this.tone(1200, 0.03, 'square', 0.05);
  },

  throwWhoosh() {
    this.noise(0.16, { freq: 700, slideTo: 1800, gain: 0.1, q: 1.2 });
  }
};

/* ----------------------------- particles ----------------------------- */

class Particles {
  constructor() {
    this.items = [];
    this.rings = [];
  }

  clear() {
    this.items.length = 0;
    this.rings.length = 0;
  }

  spark(x, y, count, color, dir, power) {
    for (let i = 0; i < count; i++) {
      if (this.items.length > 460) return;
      const angle = dir
        ? rand(-0.9, 0.9) + (dir > 0 ? 0 : Math.PI)
        : rand(0, TAU);
      const speed = rand(140, 520) * (power || 1);
      this.items.push({
        type: 'spark',
        x, y,
        vx: Math.cos(angle) * speed,
        vy: Math.sin(angle) * speed - rand(0, 90),
        life: rand(0.18, 0.42),
        max: 0.42,
        size: rand(1.6, 3.4),
        color: color || '#ffd166',
        grav: 900,
        drag: 2.4
      });
    }
  }

  dust(x, y, count) {
    for (let i = 0; i < count; i++) {
      if (this.items.length > 460) return;
      this.items.push({
        type: 'dust',
        x: x + rand(-16, 16),
        y: y - rand(0, 6),
        vx: rand(-90, 90),
        vy: rand(-140, -20),
        life: rand(0.25, 0.5),
        max: 0.5,
        size: rand(3, 7),
        color: '#7f8aa6',
        grav: -40,
        drag: 2.6
      });
    }
  }

  text(x, y, str, color) {
    this.items.push({
      type: 'text',
      x, y, str,
      vx: rand(-10, 10),
      vy: -80,
      life: 0.9,
      max: 0.9,
      size: 22,
      color: color || '#ffffff',
      grav: 40,
      drag: 1.2
    });
  }

  ring(x, y, maxR, color, dur, width) {
    this.rings.push({ x, y, r: 0, maxR, color, life: dur, max: dur, width: width || 5 });
  }

  update(dt) {
    for (let i = this.items.length - 1; i >= 0; i--) {
      const p = this.items[i];
      p.life -= dt;
      if (p.life <= 0) {
        this.items.splice(i, 1);
        continue;
      }
      p.vy += p.grav * dt;
      const damp = Math.max(0, 1 - p.drag * dt);
      p.vx *= damp;
      p.vy *= damp;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
    }
    for (let i = this.rings.length - 1; i >= 0; i--) {
      const r = this.rings[i];
      r.life -= dt;
      if (r.life <= 0) {
        this.rings.splice(i, 1);
        continue;
      }
      const t = 1 - r.life / r.max;
      r.r = r.maxR * (1 - Math.pow(1 - t, 2.2));
    }
  }

  draw(ctx) {
    for (const p of this.items) {
      const a = clamp(p.life / p.max, 0, 1);
      ctx.globalAlpha = a;
      if (p.type === 'spark') {
        ctx.strokeStyle = p.color;
        ctx.lineWidth = p.size;
        ctx.lineCap = 'round';
        ctx.beginPath();
        ctx.moveTo(p.x, p.y);
        ctx.lineTo(p.x - p.vx * 0.022, p.y - p.vy * 0.022);
        ctx.stroke();
      } else if (p.type === 'dust') {
        ctx.fillStyle = p.color;
        ctx.beginPath();
        ctx.arc(p.x, p.y, p.size * (1.4 - a * 0.4), 0, TAU);
        ctx.fill();
      } else if (p.type === 'text') {
        ctx.fillStyle = p.color;
        ctx.font = '800 ' + p.size + 'px ui-sans-serif, system-ui, sans-serif';
        ctx.textAlign = 'center';
        ctx.fillText(p.str, p.x, p.y);
      }
    }
    for (const r of this.rings) {
      const a = clamp(r.life / r.max, 0, 1);
      ctx.globalAlpha = a * 0.85;
      ctx.strokeStyle = r.color;
      ctx.lineWidth = r.width * a + 1;
      ctx.beginPath();
      ctx.arc(r.x, r.y, r.r, 0, TAU);
      ctx.stroke();
      ctx.globalAlpha = a * 0.12;
      ctx.fillStyle = r.color;
      ctx.fill();
    }
    ctx.globalAlpha = 1;
  }
}

/* ------------------------------- input ------------------------------- */

function blankControl() {
  return { left: false, right: false, jump: false, attack: false, super: false };
}

const Input = {
  kb: { p1: blankControl(), p2: blankControl() },
  tc: { p1: blankControl(), p2: blankControl() },
  /* A tap shorter than one frame still registers: presses are latched until
     the frame that reads them has run. */
  latch: { p1: {}, p2: {} },
  onPause: null,

  keyMap: {
    KeyA: ['p1', 'left'],
    KeyD: ['p1', 'right'],
    KeyW: ['p1', 'jump'],
    KeyS: ['p1', 'attack'],
    KeyE: ['p1', 'super'],
    ArrowLeft: ['p2', 'left'],
    ArrowRight: ['p2', 'right'],
    ArrowUp: ['p2', 'jump'],
    ArrowDown: ['p2', 'attack'],
    Space: ['p2', 'super']
  },

  press(player, action) {
    this.latch[player][action] = true;
  },

  control(player) {
    const kb = this.kb[player];
    const tc = this.tc[player];
    const la = this.latch[player];
    return {
      left: kb.left || tc.left,
      right: kb.right || tc.right,
      jump: kb.jump || tc.jump || !!la.jump,
      attack: kb.attack || tc.attack || !!la.attack,
      super: kb.super || tc.super || !!la.super
    };
  },

  endFrame() {
    this.latch.p1 = {};
    this.latch.p2 = {};
  },

  clear() {
    this.kb.p1 = blankControl();
    this.kb.p2 = blankControl();
    this.tc.p1 = blankControl();
    this.tc.p2 = blankControl();
    this.latch.p1 = {};
    this.latch.p2 = {};
    document.querySelectorAll('.tbtn.on').forEach((b) => b.classList.remove('on'));
  },

  init() {
    window.addEventListener('keydown', (e) => {
      if (e.code === 'Escape' || e.code === 'KeyP') {
        e.preventDefault();
        if (this.onPause) this.onPause();
        return;
      }
      const map = this.keyMap[e.code];
      if (!map) return;
      e.preventDefault();
      if (!e.repeat) {
        this.kb[map[0]][map[1]] = true;
        this.press(map[0], map[1]);
      }
    });

    window.addEventListener('keyup', (e) => {
      const map = this.keyMap[e.code];
      if (!map) return;
      e.preventDefault();
      this.kb[map[0]][map[1]] = false;
    });

    window.addEventListener('blur', () => this.clear());

    document.querySelectorAll('.tbtn').forEach((btn) => {
      const player = btn.dataset.player;
      const action = btn.dataset.action;

      const press = (e) => {
        e.preventDefault();
        Sound.init();
        this.tc[player][action] = true;
        this.press(player, action);
        btn.classList.add('on');
        try {
          btn.setPointerCapture(e.pointerId);
        } catch (err) {
          /* pointer capture is a nicety, not a requirement */
        }
      };

      const release = (e) => {
        e.preventDefault();
        this.tc[player][action] = false;
        btn.classList.remove('on');
      };

      btn.addEventListener('pointerdown', press);
      btn.addEventListener('pointerup', release);
      btn.addEventListener('pointercancel', release);
      btn.addEventListener('lostpointercapture', release);
      btn.addEventListener('contextmenu', (e) => e.preventDefault());
    });
  }
};

/* ------------------------------- canvas ------------------------------- */

const canvas = document.getElementById('game');
const ctx = canvas.getContext('2d');
const stageEl = document.getElementById('stage');
let viewScale = 1;

function resizeCanvas() {
  const availW = window.innerWidth;
  const availH = window.innerHeight;
  let cssW = availW;
  let cssH = (availW * H) / W;
  if (cssH > availH) {
    cssH = availH;
    cssW = (availH * W) / H;
  }
  cssW = Math.floor(cssW);
  cssH = Math.floor(cssH);
  stageEl.style.width = cssW + 'px';
  stageEl.style.height = cssH + 'px';

  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  canvas.width = Math.max(320, Math.round(cssW * dpr));
  canvas.height = Math.max(180, Math.round(cssH * dpr));
  viewScale = canvas.width / W;
}

window.addEventListener('resize', resizeCanvas);
window.addEventListener('orientationchange', resizeCanvas);
