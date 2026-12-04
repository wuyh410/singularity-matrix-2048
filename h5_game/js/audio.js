(function (root) {
  'use strict';
  root.SM = root.SM || {};

  const PENTATONIC = [261.63, 293.66, 329.63, 392.00, 440.00, 523.25, 587.33, 659.25];
  let ctx = null;
  let bgmGain = null;
  let sfxGain = null;
  let bgmEnabled = true;
  let sfxEnabled = true;
  let bgmMode = '';
  let bgmSource = null;
  const bgmBuffers = {};

  function ensureCtx() {
    if (!ctx) {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return null;
      ctx = new AC();
      bgmGain = ctx.createGain();
      bgmGain.gain.value = bgmEnabled ? 0.28 : 0.0;
      bgmGain.connect(ctx.destination);

      sfxGain = ctx.createGain();
      sfxGain.gain.value = sfxEnabled ? 0.55 : 0.0;
      sfxGain.connect(ctx.destination);
    }
    if (ctx.state === 'suspended') {
      ctx.resume().catch(() => {});
    }
    return ctx;
  }

  function unlock() {
    const c = ensureCtx();
    if (c && bgmMode && !bgmSource && bgmEnabled) {
      playBgm(bgmMode, true);
    }
  }

  function bakeBgmBuffer(mode) {
    if (!ctx) return null;
    if (bgmBuffers[mode]) return bgmBuffers[mode];

    const sr = ctx.sampleRate;
    const isCombat = (mode !== 'lobby');
    const beat = 60.0 / 116.0;
    const dur = isCombat ? beat * 16.0 : 8.0;
    const len = Math.floor(sr * dur);
    const buf = ctx.createBuffer(2, len, sr);
    const L = buf.getChannelData(0);
    const R = buf.getChannelData(1);

    if (!isCombat) {
      const chords = [
        [146.83, 220.00, 261.63, 329.63],
        [116.54, 174.61, 220.00, 293.66],
        [130.81, 196.00, 246.94, 293.66],
        [110.00, 164.81, 196.00, 261.63]
      ];
      const arp = [293.66, 349.23, 440.00, 523.25, 440.00, 349.23, 329.63, 261.63];
      for (let i = 0; i < len; i++) {
        const t = i / sr;
        const cIdx = Math.floor(t / 2.0) % 4;
        const c = chords[cIdx];
        const ct = t % 2.0;
        const env = Math.sin(Math.PI * Math.min(1, ct / 2.0)) * 0.55 + 0.45;
        let pl = 0, pr = 0;
        for (let k = 0; k < c.length; k++) {
          pl += Math.sin(2 * Math.PI * c[k] * t) * 0.075;
          pr += Math.sin(2 * Math.PI * (c[k] * 1.003) * t) * 0.075;
        }
        pl *= env; pr *= env;
        const st = t % 0.25;
        const sIdx = Math.floor(t / 0.25) % arp.length;
        const af = arp[sIdx];
        const pluck = Math.sin(2 * Math.PI * af * t + 0.6 * Math.sin(2 * Math.PI * af * 2 * t)) * Math.exp(-st * 9.5) * 0.11;
        L[i] = pl + pluck * 0.85;
        R[i] = pr + pluck * 1.15;
      }
    } else {
      const bassNotes = [73.42, 73.42, 87.31, 65.41];
      const leadNotes = [293.66, 349.23, 440.00, 392.00, 523.25, 440.00, 349.23, 329.63];
      let seed = 2048;
      const rand = () => { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646 * 2 - 1; };
      for (let i = 0; i < len; i++) {
        const t = i / sr;
        const bPos = t % beat;
        const beatIdx = Math.floor(t / beat) % 16;
        const eigT = t % (beat * 0.5);
        const s16Idx = Math.floor(t / (beat * 0.25)) % 8;
        const s16T = t % (beat * 0.25);

        const kf = 135.0 + (44.0 - 135.0) * Math.min(1.0, bPos / 0.14);
        const kick = Math.sin(2 * Math.PI * kf * bPos) * Math.exp(-bPos * 18.0) * 0.34;
        const nVal = rand();
        const hat = nVal * Math.exp(-eigT * 36.0) * 0.07;
        const snare = (beatIdx % 2 === 1 && bPos < 0.16) ? nVal * Math.exp(-bPos * 22.0) * 0.14 : 0;

        const bf = bassNotes[Math.floor(beatIdx / 4) % 4];
        const saw = 2.0 * ((bf * t) % 1.0) - 1.0;
        const bass = (Math.sin(2 * Math.PI * bf * t) * 0.65 + saw * 0.35) * Math.exp(-eigT * 6.5) * 0.24;

        const lf = leadNotes[s16Idx];
        const arp = Math.sin(2 * Math.PI * lf * t + 0.9 * Math.sin(2 * Math.PI * lf * 2 * t)) * Math.exp(-s16T * 14.0) * 0.13;

        L[i] = kick + bass + hat * 0.8 + snare + arp * 0.85;
        R[i] = kick + bass + hat * 1.1 + snare + arp * 1.15;
      }
    }
    bgmBuffers[mode] = buf;
    return buf;
  }

  function playBgm(mode, forceRestart) {
    if (!forceRestart && mode === bgmMode) return;
    bgmMode = mode;
    const c = ensureCtx();
    if (!c || !bgmEnabled) return;
    const key = (mode === 'lobby') ? 'lobby' : 'combat';
    const buf = bakeBgmBuffer(key);
    if (!buf) return;
    if (bgmSource) {
      try { bgmSource.stop(); } catch (_) {}
      bgmSource = null;
    }
    const src = c.createBufferSource();
    src.buffer = buf;
    src.loop = true;
    src.playbackRate.value = (mode === 'boss_p2') ? 1.07 : 1.0;
    src.connect(bgmGain);
    src.start(0);
    bgmSource = src;
  }

  function toggleBgm() {
    bgmEnabled = !bgmEnabled;
    const c = ensureCtx();
    if (bgmGain && c) bgmGain.gain.setValueAtTime(bgmEnabled ? 0.28 : 0.0, c.currentTime);
    if (bgmEnabled && bgmMode && !bgmSource) playBgm(bgmMode, true);
    return bgmEnabled;
  }

  function toggleSfx() {
    sfxEnabled = !sfxEnabled;
    const c = ensureCtx();
    if (sfxGain && c) sfxGain.gain.setValueAtTime(sfxEnabled ? 0.55 : 0.0, c.currentTime);
    return sfxEnabled;
  }

  function tone(fStart, fEnd, dur, type, gainVal, delay) {
    if (!sfxEnabled) return;
    const c = ensureCtx();
    if (!c) return;
    const now = c.currentTime + (delay || 0);
    const osc = c.createOscillator();
    const g = c.createGain();
    osc.type = type || 'sine';
    osc.frequency.setValueAtTime(fStart, now);
    if (fEnd !== fStart) osc.frequency.exponentialRampToValueAtTime(Math.max(20, fEnd), now + dur);
    g.gain.setValueAtTime(0.001, now);
    g.gain.linearRampToValueAtTime(gainVal || 0.25, now + 0.008);
    g.gain.exponentialRampToValueAtTime(0.0008, now + dur);
    osc.connect(g);
    g.connect(sfxGain);
    osc.start(now);
    osc.stop(now + dur + 0.02);
  }

  function playSlide() { tone(240, 110, 0.09, 'triangle', 0.14); }
  function playMerge(idx, isPure) {
    const f = PENTATONIC[Math.max(0, Math.min(7, idx || 0))] * (0.97 + Math.random() * 0.06);
    tone(f, f * 1.03, 0.18, 'triangle', 0.24);
    tone(f * 0.5, f * 0.5, 0.10, 'sine', 0.18);
    if (isPure) tone(f * 2.0, f * 2.02, 0.22, 'sine', 0.15, 0.02);
  }
  function playLaser() { tone(980, 240, 0.14, 'sawtooth', 0.14); }
  function playHit() { tone(180, 48, 0.16, 'triangle', 0.34); tone(120, 42, 0.12, 'sawtooth', 0.14); }
  function playShield() { tone(392, 587, 0.16, 'sine', 0.20); tone(784, 784, 0.18, 'sine', 0.10, 0.03); }
  function playIceFreeze() { tone(1800, 920, 0.22, 'sine', 0.18); }
  function playIceShatter() { tone(2400, 1200, 0.14, 'triangle', 0.20); tone(3100, 800, 0.12, 'sawtooth', 0.10, 0.02); }
  function playAnnihilate() { tone(960, 110, 0.30, 'sawtooth', 0.22); tone(1320, 330, 0.26, 'sine', 0.18); }
  function playSupernova() {
    tone(130, 34, 0.58, 'sine', 0.45);
    tone(523.25, 1046.5, 0.42, 'triangle', 0.22);
    tone(1046.5, 1567.98, 0.46, 'sine', 0.16, 0.04);
  }
  function playBossPhase() { tone(92.5, 138.6, 0.45, 'sawtooth', 0.28); tone(277.2, 220, 0.40, 'triangle', 0.20); }
  function playRotate90() { tone(220, 660, 0.28, 'sine', 0.22); }
  function playUiClick() { tone(820, 960, 0.05, 'sine', 0.14); }
  function playShopBuy() { tone(880, 880, 0.09, 'triangle', 0.20); tone(1318.5, 1318.5, 0.15, 'triangle', 0.22, 0.07); }
  function playVictory() { [523.25, 659.25, 783.99, 1046.5].forEach((f, i) => tone(f, f, 0.24, 'triangle', 0.22, i * 0.09)); }
  function playDefeat() { tone(260, 62, 0.52, 'sawtooth', 0.26); }

  root.SM.Audio = {
    unlock, playBgm, toggleBgm, toggleSfx,
    isBgmEnabled: () => bgmEnabled,
    isSfxEnabled: () => sfxEnabled,
    playSlide, playMerge, playLaser, playHit, playShield,
    playIceFreeze, playIceShatter, playAnnihilate, playSupernova,
    playBossPhase, playRotate90, playUiClick, playShopBuy, playVictory, playDefeat
  };
})(window);
