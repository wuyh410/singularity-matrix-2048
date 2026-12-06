(function (root) {
  'use strict';
  root.SM = root.SM || {};

  const mergeSteps = [0, 3, 7, 12];
  const battleBuffers = new Map();
  let ctx = null;
  let sfxGain = null;
  let bgmEnabled = true;
  let sfxEnabled = true;
  let bgmMode = '';
  // HTML media playback also works when index.html is opened directly from disk.
  const music = new Map();
  let musicRevision = 0;
  let fadeTimer = 0;
  const musicLevel = 0.44;

  function ensureCtx() {
    if (!ctx) {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return null;
      ctx = new AC();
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
    ensureCtx();
    if (bgmEnabled && bgmMode && (!music.has(bgmMode) || music.get(bgmMode).paused)) {
      playBgm(bgmMode, true);
    }
  }

  function playBgm(mode, retry = false) {
    if (mode === bgmMode && !retry) return;
    bgmMode = mode;
    const revision = ++musicRevision;
    clearInterval(fadeTimer);
    if (!bgmEnabled) return;
    if (!music.has(mode)) {
      const track = new window.Audio('assets/music/' + mode + '.ogg');
      track.loop = true;
      track.volume = 0;
      music.set(mode, track);
    }
    const next = music.get(mode);
    next.play().then(() => {
      if (revision !== musicRevision) {
        if (!bgmEnabled || bgmMode !== mode) next.pause();
        return;
      }
      clearInterval(fadeTimer);
      const levels = [...music.values()].map(track => [track, track.volume]);
      const start = performance.now();
      function fade() {
        const progress = Math.min(1, (performance.now() - start) / 380);
        for (const [track, initial] of levels) {
          track.volume = initial + ((track === next ? musicLevel : 0) - initial) * progress;
          if (progress === 1 && track !== next) {
            track.pause();
            track.currentTime = 0;
          }
        }
        if (progress === 1) clearInterval(fadeTimer);
      }
      fadeTimer = setInterval(fade, 20);
      fade();
    }).catch(() => { /* Browser autoplay policy: unlock retries on the next gesture. */ });
  }

  function toggleBgm() {
    bgmEnabled = !bgmEnabled;
    ++musicRevision;
    clearInterval(fadeTimer);
    if (bgmEnabled && bgmMode) playBgm(bgmMode, true);
    else for (const track of music.values()) { track.pause(); track.volume = 0; }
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
  function playBattleSound(name, pitch = 1, delay = 0, level = 1) {
    if (!sfxEnabled) return;
    const c = ensureCtx();
    if (!c) return;
    if (!battleBuffers.has(name)) {
      const { rate, render } = root.SM.BattleSounds;
      const pcm = render(name);
      const buffer = c.createBuffer(1, pcm.length, rate);
      buffer.copyToChannel(pcm, 0);
      battleBuffers.set(name, buffer);
    }
    const voice = c.createBufferSource();
    voice.buffer = battleBuffers.get(name);
    voice.playbackRate.value = pitch;
    const gain = c.createGain();
    gain.gain.value = level;
    voice.connect(gain);
    gain.connect(sfxGain);
    voice.onended = () => { voice.disconnect(); gain.disconnect(); };
    voice.start(c.currentTime + delay);
  }
  function playMerge(idx, isPure) {
    if (idx >= mergeSteps.length) return;
    playBattleSound(isPure ? 'pure' : 'merge', 2 ** (mergeSteps[idx] / 12), .045 * idx, .85 ** idx);
  }
  function playDefuse() { playBattleSound('defuse'); }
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
  function playBossPhase() { playBattleSound('boss_phase'); }
  function playRotate90() { tone(220, 660, 0.28, 'sine', 0.22); }
  function playUiClick() { tone(820, 960, 0.05, 'sine', 0.14); }
  function playShopBuy() { tone(880, 880, 0.09, 'triangle', 0.20); tone(1318.5, 1318.5, 0.15, 'triangle', 0.22, 0.07); }
  function playVictory() { [523.25, 659.25, 783.99, 1046.5].forEach((f, i) => tone(f, f, 0.24, 'triangle', 0.22, i * 0.09)); }
  function playDefeat() { tone(260, 62, 0.52, 'sawtooth', 0.26); }

  root.SM.Audio = {
    unlock, playBgm, toggleBgm, toggleSfx,
    isBgmEnabled: () => bgmEnabled,
    isSfxEnabled: () => sfxEnabled,
    playContact: playBattleSound, playSlide, playMerge, playDefuse, playLaser, playHit, playShield,
    playIceFreeze, playIceShatter, playAnnihilate, playSupernova,
    playBossPhase, playRotate90, playUiClick, playShopBuy, playVictory, playDefeat
  };
})(window);
