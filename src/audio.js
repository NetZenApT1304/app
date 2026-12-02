// Fully synthesized sound: no audio files. Uses the AudioContext owned by THREE.AudioListener
// so positional wraith voices share the same graph.
import * as THREE from 'three';

export class GameAudio {
  constructor(listener) {
    this.listener = listener;
    this.ctx = listener.context;
    this.out = listener.getInput();
    this.started = false;
    this.nextDrip = 0;
    this.nextGroan = 0;
  }

  start() {
    const ctx = this.ctx;
    if (ctx.state !== 'running') ctx.resume();
    if (this.started) return;
    this.started = true;

    this.noise = this._noiseBuffer(2);
    this.reverb = ctx.createConvolver();
    this.reverb.buffer = this._impulse(3.2, 2.2);
    const rev = ctx.createGain();
    rev.gain.value = 0.55;
    this.reverb.connect(rev).connect(this.out);

    // Low rumbling drone: brown noise through a low-pass
    const brown = ctx.createBufferSource();
    brown.buffer = this._brownBuffer(4);
    brown.loop = true;
    const lp = ctx.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.value = 160;
    const g = ctx.createGain();
    g.gain.value = 0.5;
    brown.connect(lp).connect(g).connect(this.out);
    brown.start();

    // Two detuned sub tones that beat slowly
    for (const f of [55, 55.7]) {
      const o = ctx.createOscillator();
      o.frequency.value = f;
      const og = ctx.createGain();
      og.gain.value = 0.035;
      o.connect(og).connect(this.out);
      o.start();
    }
    this.nextDrip = ctx.currentTime + 1.5;
    this.nextGroan = ctx.currentTime + 12;
  }

  update() {
    if (!this.started) return;
    const now = this.ctx.currentTime;
    if (now > this.nextDrip) {
      this.drip();
      this.nextDrip = now + 1.2 + Math.random() * 4.5;
    }
    if (now > this.nextGroan) {
      this.groan();
      this.nextGroan = now + 18 + Math.random() * 25;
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

  _send(node, dry = 1, wet = 0.4) {
    const d = this.ctx.createGain();
    d.gain.value = dry;
    node.connect(d).connect(this.out);
    if (wet > 0) {
      const w = this.ctx.createGain();
      w.gain.value = wet;
      node.connect(w).connect(this.reverb);
    }
  }

  _noiseBurst({ dur = 0.1, type = 'lowpass', freq = 800, q = 1, peak = 0.3, attack = 0.005, wet = 0.2, pan = 0, freqEnd = null }) {
    if (!this.started) return;
    const ctx = this.ctx;
    const t = ctx.currentTime;
    const src = ctx.createBufferSource();
    src.buffer = this.noise;
    const f = ctx.createBiquadFilter();
    f.type = type;
    f.frequency.setValueAtTime(freq, t);
    if (freqEnd) f.frequency.exponentialRampToValueAtTime(freqEnd, t + dur);
    f.Q.value = q;
    const g = ctx.createGain();
    this._env(g, t, attack, peak, dur);
    const p = ctx.createStereoPanner();
    p.pan.value = pan;
    src.connect(f).connect(g).connect(p);
    this._send(p, 1, wet);
    src.start(t, Math.random());
    src.stop(t + dur + attack + 0.05);
  }

  _tone({ freq, freqEnd = null, dur = 0.3, type = 'sine', peak = 0.2, attack = 0.01, wet = 0.4, delay = 0, pan = 0 }) {
    if (!this.started) return;
    const ctx = this.ctx;
    const t = ctx.currentTime + delay;
    const o = ctx.createOscillator();
    o.type = type;
    o.frequency.setValueAtTime(freq, t);
    if (freqEnd) o.frequency.exponentialRampToValueAtTime(freqEnd, t + dur);
    const g = ctx.createGain();
    this._env(g, t, attack, peak, dur);
    const p = ctx.createStereoPanner();
    p.pan.value = pan;
    o.connect(g).connect(p);
    this._send(p, 1, wet);
    o.start(t);
    o.stop(t + attack + dur + 0.05);
  }

  drip() {
    const f = 900 + Math.random() * 1400;
    this._tone({ freq: f, freqEnd: f * 0.45, dur: 0.12, peak: 0.08, attack: 0.002, wet: 1.2, pan: Math.random() * 2 - 1 });
  }

  groan() {
    // distant stone shifting
    this._noiseBurst({ dur: 2.2, type: 'lowpass', freq: 220, freqEnd: 90, q: 4, peak: 0.25, attack: 0.6, wet: 1, pan: Math.random() * 1.6 - 0.8 });
  }

  footstep(sprint) {
    this._noiseBurst({ dur: 0.07, freq: 380 + Math.random() * 260, q: 0.8, peak: sprint ? 0.32 : 0.22, wet: 0.25, pan: Math.random() * 0.3 - 0.15 });
  }

  pickup() {
    [523.25, 659.25, 783.99, 1046.5].forEach((f, k) => this._tone({ freq: f, dur: 0.9, type: 'triangle', peak: 0.12, delay: k * 0.09, wet: 0.8 }));
  }

  unlock() {
    [261.63, 329.63, 392, 523.25, 659.25].forEach((f) => this._tone({ freq: f, dur: 3, type: 'sine', peak: 0.07, attack: 0.8, wet: 1 }));
  }

  oil() {
    for (let k = 0; k < 4; k++) this._tone({ freq: 180 + Math.random() * 120, freqEnd: 90, dur: 0.08, peak: 0.15, delay: k * 0.09, wet: 0.3 });
  }

  flare() {
    this._noiseBurst({ dur: 0.9, type: 'bandpass', freq: 300, freqEnd: 3500, q: 1.2, peak: 0.6, attack: 0.03, wet: 0.7 });
    this._tone({ freq: 90, freqEnd: 40, dur: 0.6, peak: 0.3, wet: 0.5 });
  }

  fizzle() {
    this._noiseBurst({ dur: 0.25, type: 'highpass', freq: 2000, peak: 0.12, wet: 0.2 });
  }

  extinguish() {
    this._noiseBurst({ dur: 1.2, type: 'highpass', freq: 1500, freqEnd: 4000, peak: 0.25, attack: 0.02, wet: 0.5 });
  }

  hurt() {
    this._tone({ freq: 110, freqEnd: 45, dur: 0.35, peak: 0.35, wet: 0.2 });
    this._noiseBurst({ dur: 0.3, type: 'bandpass', freq: 900, freqEnd: 300, q: 3, peak: 0.15, wet: 0.5 });
  }

  heartbeat() {
    this._tone({ freq: 60, freqEnd: 40, dur: 0.15, peak: 0.4, wet: 0 });
    this._tone({ freq: 55, freqEnd: 38, dur: 0.15, peak: 0.3, wet: 0, delay: 0.22 });
  }

  death() {
    this._noiseBurst({ dur: 3, type: 'lowpass', freq: 1200, freqEnd: 80, q: 6, peak: 0.5, attack: 0.05, wet: 1 });
    [220, 207.65, 196].forEach((f, k) => this._tone({ freq: f, freqEnd: f / 2, dur: 3, type: 'sawtooth', peak: 0.05, delay: k * 0.2, wet: 1 }));
  }

  win() {
    [392, 493.88, 587.33, 783.99, 987.77].forEach((f, k) => this._tone({ freq: f, dur: 2.5, type: 'triangle', peak: 0.1, delay: k * 0.15, wet: 1 }));
  }

  // A moaning voice attached to a wraith; returns a THREE.PositionalAudio and a setter.
  createWraithVoice() {
    const ctx = this.ctx;
    const pa = new THREE.PositionalAudio(this.listener);
    pa.setRefDistance(1.5);
    pa.setRolloffFactor(1.6);
    pa.setMaxDistance(30);

    const base = 140 + Math.random() * 80;
    const o1 = ctx.createOscillator();
    o1.type = 'sawtooth';
    o1.frequency.value = base;
    const o2 = ctx.createOscillator();
    o2.type = 'sawtooth';
    o2.frequency.value = base * 1.007;
    const vib = ctx.createOscillator();
    vib.frequency.value = 0.3 + Math.random() * 0.4;
    const vibGain = ctx.createGain();
    vibGain.gain.value = base * 0.08;
    vib.connect(vibGain);
    vibGain.connect(o1.frequency);
    vibGain.connect(o2.frequency);

    const bp = ctx.createBiquadFilter();
    bp.type = 'bandpass';
    bp.frequency.value = 500;
    bp.Q.value = 9;
    const formant = ctx.createOscillator();
    formant.frequency.value = 0.15 + Math.random() * 0.2;
    const formantGain = ctx.createGain();
    formantGain.gain.value = 250;
    formant.connect(formantGain).connect(bp.frequency);

    const mix = ctx.createGain();
    mix.gain.value = 0.6;
    o1.connect(bp);
    o2.connect(bp);
    bp.connect(mix);
    pa.setNodeSource(mix);
    pa.setVolume(0);
    const oscs = [o1, o2, vib, formant];
    oscs.forEach((o) => o.start());

    return {
      audio: pa,
      set(volume, chasing) {
        pa.setVolume(volume);
        bp.frequency.setTargetAtTime(chasing ? 900 : 500, ctx.currentTime, 0.3);
      },
      stop() {
        oscs.forEach((o) => {
          try {
            o.stop();
          } catch (e) {
            /* already stopped */
          }
        });
        try {
          pa.disconnect();
        } catch (e) {
          /* not connected */
        }
      },
    };
  }
}
