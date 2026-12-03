// Fully synthesized ambience. No audio files.
export class GameAudio {
  constructor(listener) {
    this.listener = listener;
    this.ctx = listener.context;
    this.out = listener.getInput();
    this.started = false;
  }

  start() {
    const ctx = this.ctx;
    if (ctx.state !== 'running') ctx.resume();
    if (this.started) return;
    this.started = true;

    this.noise = this._noiseBuffer(2);
    this.reverb = ctx.createConvolver();
    this.reverb.buffer = this._impulse(3.5, 2.2);
    const rev = ctx.createGain();
    rev.gain.value = 0.6;
    this.revGain = rev;
    this.reverb.connect(rev).connect(this.out);

    // Low rumble of the earth above
    const brown = ctx.createBufferSource();
    brown.buffer = this._brownBuffer(4);
    brown.loop = true;
    const lp = ctx.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.value = 150;
    const g = ctx.createGain();
    g.gain.value = 0.45;
    brown.connect(lp).connect(g).connect(this.out);
    brown.start();

    for (const f of [55, 55.6]) {
      const o = ctx.createOscillator();
      o.frequency.value = f;
      const og = ctx.createGain();
      og.gain.value = 0.03;
      o.connect(og).connect(this.out);
      o.start();
    }

    // Air moving through the galleries: band-passed noise with a slow, wandering sweep
    const air = ctx.createBufferSource();
    air.buffer = this.noise;
    air.loop = true;
    const bp = ctx.createBiquadFilter();
    bp.type = 'bandpass';
    bp.frequency.value = 400;
    bp.Q.value = 2.5;
    this.airGain = ctx.createGain();
    this.airGain.gain.value = 0.0;
    air.connect(bp).connect(this.airGain).connect(this.out);
    const lfo = ctx.createOscillator();
    lfo.frequency.value = 0.05;
    const lfoGain = ctx.createGain();
    lfoGain.gain.value = 220;
    lfo.connect(lfoGain).connect(bp.frequency);
    lfo.start();
    air.start();

    const now = ctx.currentTime;
    this.next = { drip: now + 1.5, groan: now + 15, steps: now + 50 + Math.random() * 40, scrape: now + 30 + Math.random() * 30, air: now + 5 };
  }

  update() {
    if (!this.started) return;
    const now = this.ctx.currentTime;
    const n = this.next;
    if (now > n.drip) {
      this.drip();
      n.drip = now + 1 + Math.random() * 4;
    }
    if (now > n.groan) {
      this.groan();
      n.groan = now + 20 + Math.random() * 30;
    }
    if (now > n.steps) {
      this.distantSteps();
      n.steps = now + 70 + Math.random() * 80;
    }
    if (now > n.scrape) {
      this.scrape();
      n.scrape = now + 45 + Math.random() * 60;
    }
    if (now > n.air) {
      this.airGain.gain.setTargetAtTime(0.02 + Math.random() * 0.07, now, 4);
      n.air = now + 8 + Math.random() * 10;
    }
  }

  _noiseBuffer(sec) {
    const ctx = this.ctx;
    const buf = ctx.createBuffer(1, ctx.sampleRate * sec, ctx.sampleRate);
    const d = buf.getChannelData(0);
    for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    return buf;
  }

  _brownBuffer(sec) {
    const ctx = this.ctx;
    const buf = ctx.createBuffer(1, ctx.sampleRate * sec, ctx.sampleRate);
    const d = buf.getChannelData(0);
    let last = 0;
    for (let i = 0; i < d.length; i++) {
      last = (last + 0.02 * (Math.random() * 2 - 1)) / 1.02;
      d[i] = last * 3.5;
    }
    return buf;
  }

  _impulse(sec, decay) {
    const ctx = this.ctx;
    const len = ctx.sampleRate * sec;
    const buf = ctx.createBuffer(2, len, ctx.sampleRate);
    for (let ch = 0; ch < 2; ch++) {
      const d = buf.getChannelData(ch);
      for (let i = 0; i < len; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / len, decay);
    }
    return buf;
  }

  _env(gainNode, t, attack, peak, release) {
    const g = gainNode.gain;
    g.setValueAtTime(0.0001, t);
    g.exponentialRampToValueAtTime(peak, t + attack);
    g.exponentialRampToValueAtTime(0.0001, t + attack + release);
  }

  _route(node, dry, wet, pan) {
    const p = this.ctx.createStereoPanner();
    p.pan.value = pan;
    node.connect(p);
    const d = this.ctx.createGain();
    d.gain.value = dry;
    p.connect(d).connect(this.out);
    const w = this.ctx.createGain();
    w.gain.value = wet;
    p.connect(w).connect(this.reverb);
  }

  _noise({ dur = 0.1, type = 'lowpass', freq = 800, freqEnd = null, q = 1, peak = 0.3, attack = 0.005, dry = 1, wet = 0.2, pan = 0, delay = 0 }) {
    if (!this.started) return;
    const ctx = this.ctx;
    const t = ctx.currentTime + delay;
    const src = ctx.createBufferSource();
    src.buffer = this.noise;
    const f = ctx.createBiquadFilter();
    f.type = type;
    f.frequency.setValueAtTime(freq, t);
    if (freqEnd) f.frequency.exponentialRampToValueAtTime(freqEnd, t + attack + dur);
    f.Q.value = q;
    const g = ctx.createGain();
    this._env(g, t, attack, peak, dur);
    src.connect(f).connect(g);
    this._route(g, dry, wet, pan);
    src.start(t, Math.random());
    src.stop(t + attack + dur + 0.05);
  }

  _tone({ freq, freqEnd = null, dur = 0.3, type = 'sine', peak = 0.2, attack = 0.01, dry = 1, wet = 0.4, delay = 0, pan = 0 }) {
    if (!this.started) return;
    const ctx = this.ctx;
    const t = ctx.currentTime + delay;
    const o = ctx.createOscillator();
    o.type = type;
    o.frequency.setValueAtTime(freq, t);
    if (freqEnd) o.frequency.exponentialRampToValueAtTime(freqEnd, t + dur);
    const g = ctx.createGain();
    this._env(g, t, attack, peak, dur);
    o.connect(g);
    this._route(g, dry, wet, pan);
    o.start(t);
    o.stop(t + attack + dur + 0.05);
  }

  drip() {
    const f = 900 + Math.random() * 1500;
    this._tone({ freq: f, freqEnd: f * 0.45, dur: 0.12, peak: 0.07, attack: 0.002, wet: 1.3, pan: Math.random() * 2 - 1 });
    if (Math.random() < 0.3) this._tone({ freq: f * 1.1, freqEnd: f * 0.5, dur: 0.1, peak: 0.04, attack: 0.002, wet: 1.3, delay: 0.25 + Math.random() * 0.3, pan: Math.random() * 2 - 1 });
  }

  // A drop landing in a puddle somewhere near the player.
  dropAt(pan, volume) {
    const f = 1200 + Math.random() * 1200;
    this._tone({ freq: f, freqEnd: f * 0.4, dur: 0.1, peak: 0.12 * volume, attack: 0.002, wet: 0.9, pan });
  }

  squeak(pan) {
    for (let k = 0; k < 2 + Math.floor(Math.random() * 2); k++) {
      const f = 2800 + Math.random() * 1500;
      this._tone({ freq: f, freqEnd: f * 1.3, dur: 0.06, type: 'triangle', peak: 0.05, attack: 0.005, wet: 0.5, pan, delay: k * 0.09 });
    }
    this._noise({ dur: 0.5, type: 'highpass', freq: 3000, peak: 0.03, attack: 0.05, wet: 0.3, pan });
  }

  groan() {
    this._noise({ dur: 2.4, freq: 220, freqEnd: 80, q: 4, peak: 0.22, attack: 0.7, wet: 1, pan: Math.random() * 1.6 - 0.8 });
  }

  // Someone else walking, far away. Probably.
  distantSteps() {
    const pan = Math.random() * 1.6 - 0.8;
    const n = 4 + Math.floor(Math.random() * 6);
    for (let k = 0; k < n; k++) this._noise({ dur: 0.06, freq: 260 + Math.random() * 80, q: 1, peak: 0.07, dry: 0.15, wet: 1.4, pan, delay: k * (0.55 + Math.random() * 0.08) });
  }

  scrape() {
    this._noise({ dur: 1.6 + Math.random(), type: 'bandpass', freq: 600, freqEnd: 350, q: 6, peak: 0.12, attack: 0.3, dry: 0.3, wet: 1.2, pan: Math.random() * 1.6 - 0.8 });
  }

  footstep(sprint, soft) {
    this._noise({ dur: soft ? 0.09 : 0.06, freq: (soft ? 260 : 420) + Math.random() * 200, q: 0.8, peak: sprint ? 0.3 : 0.2, wet: 0.25, pan: Math.random() * 0.3 - 0.15 });
  }

  // Wading through shin-deep water: a slosh plus a few bright droplets.
  splash(sprint) {
    const k = sprint ? 1.3 : 1;
    this._noise({ dur: 0.22 * k, type: 'bandpass', freq: 700 + Math.random() * 300, freqEnd: 350, q: 0.9, peak: 0.22 * k, attack: 0.03, wet: 0.45, pan: Math.random() * 0.3 - 0.15 });
    this._noise({ dur: 0.12, type: 'highpass', freq: 2600, peak: 0.05 * k, attack: 0.01, wet: 0.5, delay: 0.05 });
    for (let i = 0; i < 2; i++) {
      const f = 900 + Math.random() * 1400;
      this._tone({ freq: f, freqEnd: f * 0.6, dur: 0.05, peak: 0.03, attack: 0.002, wet: 0.6, delay: 0.08 + Math.random() * 0.15, pan: Math.random() * 0.6 - 0.3 });
    }
  }

  // Low, cramped chambers swallow the echo.
  setCramped(on) {
    if (!this.started || on === this.cramped) return;
    this.cramped = on;
    this.revGain.gain.setTargetAtTime(on ? 0.2 : 0.6, this.ctx.currentTime, 0.6);
  }

  chalk() {
    for (let k = 0; k < 3; k++) this._noise({ dur: 0.12, type: 'bandpass', freq: 2500 + Math.random() * 1500, q: 3, peak: 0.12, wet: 0.2, delay: k * 0.16 });
  }
}
