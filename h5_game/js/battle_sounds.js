// Shared PCM instruments. Run this file with Node to render the Godot WAV bank.
(function () {
  'use strict';
  const rate = 32000;
  const tau = Math.PI * 2;
  const frequency = midi => 440 * 2 ** ((midi - 69) / 12);
  const lengths = { merge: .28, pure: .33, defuse: .55, boss_phase: 1.04, strike: .24, charge: .26, guard: .32, fracture: .30, nova_red: .74, nova_blue: .74 };

  function render(name) {
    const pcm = new Float32Array(Math.ceil(lengths[name] * rate));
    function strike(start, midi, decay, gain, brightness, bend = 0) {
      const offset = Math.round(start * rate);
      const freq = frequency(midi);
      for (let i = offset; i < pcm.length; i++) {
        const t = (i - offset) / rate;
        const env = Math.min(1, t / .003, (pcm.length - 1 - i) / (rate * .009)) * Math.exp(-t / decay);
        const phase = tau * (freq * t + bend * .024 * (1 - Math.exp(-t / .024)));
        const partials = Math.sin(phase * 2) * .54 + Math.sin(phase * 3.01) * .28 + Math.sin(phase * 5.02) * .18;
        pcm[i] += gain * env * (Math.sin(phase) + brightness * partials * Math.exp(-t / .045));
      }
    }
    if (name === 'merge' || name === 'pure') {
      strike(0, 50, .025, .19, .2, 42);       // wooden attack
      strike(.006, 62, .066, .40, .83);        // D string
      if (name === 'pure') strike(.042, 74, .065, .17, .62);
    } else if (name === 'strike') {
      strike(0, 43, .047, .48, .8, 180);
      strike(.009, 81, .033, .23, 1.1, -95);
    } else if (name === 'charge') {
      strike(0, 69, .040, .19, .45);
      strike(.036, 74, .065, .23, .47);
    } else if (name === 'guard' || name === 'fracture') {
      strike(0, 50, .047, .38, 1.2, 86);
      strike(.007, 81, .084, .33, 1.0);
      if (name === 'guard') strike(.026, 86, .079, .20, .67);
      else strike(.052, 46, .060, .36, .92, 72);
    } else if (name === 'nova_red' || name === 'nova_blue') {
      const blue = name === 'nova_blue';
      strike(0, 69, .028, .19, .66);
      strike(.058, 81, .040, .23, .77);
      strike(.125, blue ? 50 : 38, .115, .50, .64, blue ? 32 : 110);
      strike(.132, blue ? 74 : 62, .12, .31, .75);
      strike(.205, blue ? 81 : 57, .105, .23, .52);
    } else if (name === 'defuse') {
      strike(0, 91, .009, .24, .8, -130);     // latch and release
      strike(.044, 86, .012, .23, .9);
      strike(.106, 69, .058, .33, .78);
      strike(.192, 74, .088, .43, .5);
    } else if (name === 'boss_phase') {
      strike(0, 38, .15, .52, .45, 75);       // drum downbeat
      strike(.018, 81, .083, .22, .94);
      strike(.10, 77, .095, .21, .8);
      strike(.20, 74, .10, .24, .7);
      strike(.405, 50, .14, .39, .62);        // quarter at 148 bpm
      strike(.405, 57, .145, .23, .56);
      strike(.425, 74, .16, .25, .62);
    }
    return pcm;
  }
  if (typeof window !== 'undefined') {
    window.SM = window.SM || {};
    window.SM.BattleSounds = { rate, render };
  } else if (require.main === module) {
    const fs = require('node:fs');
    const path = require('node:path');
    const dir = path.resolve(__dirname, '../../godot_project/assets/sfx');
    fs.mkdirSync(dir, { recursive: true });
    for (const name of Object.keys(lengths)) {
      const pcm = render(name);
      const wav = Buffer.alloc(44 + pcm.length * 2);
      wav.write('RIFF'); wav.writeUInt32LE(wav.length - 8, 4); wav.write('WAVEfmt ', 8);
      wav.writeUInt32LE(16, 16); wav.writeUInt16LE(1, 20); wav.writeUInt16LE(1, 22);
      wav.writeUInt32LE(rate, 24); wav.writeUInt32LE(rate * 2, 28);
      wav.writeUInt16LE(2, 32); wav.writeUInt16LE(16, 34);
      wav.write('data', 36); wav.writeUInt32LE(pcm.length * 2, 40);
      pcm.forEach((v, i) => wav.writeInt16LE(Math.round(v * 32767), 44 + i * 2));
      fs.writeFileSync(path.join(dir, name + '.wav'), wav);
    }
  }
})();
