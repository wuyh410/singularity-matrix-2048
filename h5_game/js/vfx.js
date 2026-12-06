(function (root) {
  'use strict';
  root.SM = root.SM || {};

  let canvas = null;
  let ctx = null;
  let dpr = 1;
  const bolts = [];
  const particles = [];
  const rings = [];
  const sheets = new Map();
  const accents = [];
  const lastContact = new Map();
  const still = window.matchMedia('(prefers-reduced-motion: reduce)');
  function accent(name, from, width, delay = 0, to = from) {
    accents.push({ name, from, to, width, start: performance.now() + delay });
  }

  function drawAccents(now) {
    for (let i = accents.length - 1; i >= 0; i--) {
      const a = accents[i], ms = now - a.start;
      if (ms < 0) continue;
      const phase = a.name === 'mirror' || a.name === 'gravity';
      const frames = phase ? 32 : a.name.startsWith('nova_') ? 24 : 8;
      const travel = a.name === 'counter';
      if (ms >= (travel ? 86 : frames * 1000 / 32)) { accents.splice(i, 1); continue; }
      if (travel) {
        if (still.matches) continue;
        const p = ms / 86, dx = a.to.x - a.from.x, dy = a.to.y - a.from.y;
        const tail = Math.max(0, p - .35);
        ctx.save(); ctx.translate(a.from.x + dx * tail, a.from.y + dy * tail);
        ctx.rotate(Math.atan2(dy, dx));
        const len = Math.hypot(dx, dy) * (p - tail);
        ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(len*.72, -3.5); ctx.lineTo(len, 0);
        ctx.lineTo(len*.68, 2); ctx.closePath(); ctx.fillStyle = '#ffdf99'; ctx.fill(); ctx.restore();
      } else {
        const img = sheets.get(a.name);
        if (!img || !img.complete || !img.naturalWidth) continue;
        const frame = still.matches ? (phase ? 14 : frames === 24 ? 5 : 2) : Math.floor(ms * .032);
        ctx.save();
        if (still.matches) ctx.globalAlpha = .65 * (1-ms/(frames*1000/32));
        ctx.drawImage(img,(frame%8)*112,Math.floor(frame/8)*112,112,112,
          a.from.x-a.width/2,a.from.y-a.width/2,a.width,a.width);
        ctx.restore();
      }
    }
  }

  let running = false;

  function init(canvasEl) {
    canvas = canvasEl;
    ctx = canvas.getContext('2d');
    for (const name of ['red','blue','pure','latch','impact','mirror','gravity','strike','charge','guard','fracture','nova_red','nova_blue']) {
      const image = new Image();
      image.src = 'assets/battle_fx/' + name + '.svg';
      sheets.set(name, image);
    }
    resize();
    window.addEventListener('resize', resize);
    if (!running) {
      running = true;
      requestAnimationFrame(tick);
    }
  }

  function resize() {
    if (!canvas) return;
    dpr = Math.min(window.devicePixelRatio || 1, 2.5);
    canvas.width = Math.floor(window.innerWidth * dpr);
    canvas.height = Math.floor(window.innerHeight * dpr);
    canvas.style.width = window.innerWidth + 'px';
    canvas.style.height = window.innerHeight + 'px';
    if (ctx) ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  }

  function spawnAttackBolt(fromPos, toPos, color, power, kind = 'strike', loss = 0) {
    const mid = {
      x: (fromPos.x + toPos.x) * 0.5 + (Math.random() - 0.5) * 140,
      y: (fromPos.y + toPos.y) * 0.5 + (Math.random() - 0.5) * 60
    };
    bolts.push({
      p0: fromPos, p1: mid, p2: toPos, t: 0, dur: 0.24,
      color: color || '#FF4D4F', kind, loss, trail: [],
      size: Math.max(4.5, Math.min(9.5, 4.0 + (power || 8) * 0.03))
    });
    if (kind === 'strike' || kind === 'void') SM.Audio.playLaser();
  }

  function spawnShieldArc(fromPos, toPos) {
    const mid = {
      x: (fromPos.x + toPos.x) * 0.5 + (Math.random() - 0.5) * 110,
      y: (fromPos.y + toPos.y) * 0.5 + 35
    };
    bolts.push({
      p0: fromPos, p1: mid, p2: toPos, t: 0, dur: 0.16,
      color: '#00E5FF', kind: 'charge', trail: [], size: 5.5
    });
  }

  function spawnBurst(pos, color, count, kind) {
    if (kind === 'supernova') {
      rings.push({ pos, r: 14, maxR: 420, t: 0, dur: 0.62, color, width: 8 });
      rings.push({ pos, r: 8, maxR: 260, t: 0, dur: 0.45, color: '#FFFFFF', width: 4 });
      const flashEl = document.getElementById('supernova-flash');
      if (flashEl) {
        flashEl.classList.remove('active');
        void flashEl.offsetWidth;
        flashEl.classList.add('active');
      }
    } else if (kind === 'annihilate' || kind === 'pure') {
      rings.push({ pos, r: 8, maxR: 78, t: 0, dur: 0.28, color, width: 3.5 });
    }

    const n = count || 14;
    for (let i = 0; i < n; i++) {
      const ang = Math.random() * Math.PI * 2;
      const spd = kind === 'supernova' ? (160 + Math.random() * 380) : (90 + Math.random() * 190);
      particles.push({
        x: pos.x, y: pos.y,
        vx: Math.cos(ang) * spd, vy: Math.sin(ang) * spd,
        t: 0, dur: kind === 'supernova' ? (0.45 + Math.random() * 0.4) : (0.28 + Math.random() * 0.28),
        color: Math.random() > 0.22 ? color : '#FFFFFF',
        size: kind === 'supernova' ? (3.5 + Math.random() * 4.5) : (2.5 + Math.random() * 3)
      });
    }
  }

  function contact(b) {
    const now = performance.now();
    if ((b.kind === 'strike' || b.kind === 'charge') && now - (lastContact.get(b.kind) ?? -Infinity) < 40) return;
    lastContact.set(b.kind, now);
    if (b.kind === 'hurt' || b.kind === 'void') {
      spawnBurst(b.p2, b.color, 12, 'merge');
      SM.Audio.playHit();
    } else {
      const board = document.getElementById('tile-layer').getBoundingClientRect();
      const width = (board.width - 24) / 5;
      accent(b.kind, b.p2, width * (b.kind === 'charge' ? .85 : 1.65));
      SM.Audio.playContact(b.kind);
    }
    if (b.kind === 'guard' || b.kind === 'fracture' || b.kind === 'hurt') {
      if (!still.matches && b.kind !== 'guard') shakeScreen(b.kind === 'hurt');
      floatText(b.kind === 'guard' ? '完美格挡!' : '受击 -' + b.loss, b.kind === 'guard' ? '#87e8d8' : '#f18770', b.p2);
    }
  }

  function floatText(text, color, pos) {
    const el = document.createElement('div');
    el.className = 'float-text';
    el.textContent = text;
    el.style.color = color || '#FFFFFF';
    el.style.left = Math.max(40, Math.min(window.innerWidth - 40, pos.x + (Math.random() - 0.5) * 44)) + 'px';
    el.style.top = pos.y + 'px';
    document.body.appendChild(el);
    setTimeout(() => el.remove(), 950);
  }

  function shakeScreen(heavy) {
    const app = document.getElementById('app-shell');
    if (!app) return;
    app.classList.remove('shake-sm', 'shake-lg');
    void app.offsetWidth;
    app.classList.add(heavy ? 'shake-lg' : 'shake-sm');
  }

  let lastTs = performance.now();
  function tick(now) {
    const dt = Math.min(0.05, (now - lastTs) / 1000);
    lastTs = now;

    if (ctx && (bolts.length || particles.length || rings.length)) {
      ctx.clearRect(0, 0, window.innerWidth, window.innerHeight);

      for (let i = rings.length - 1; i >= 0; i--) {
        const rg = rings[i];
        rg.t += dt / rg.dur;
        if (rg.t >= 1) { rings.splice(i, 1); continue; }
        const alpha = 1 - rg.t;
        const rad = rg.r + (rg.maxR - rg.r) * (1 - Math.pow(1 - rg.t, 2));
        ctx.save();
        ctx.globalAlpha = alpha * 0.9;
        ctx.strokeStyle = rg.color;
        ctx.lineWidth = rg.width * alpha + 1;
        ctx.beginPath();
        ctx.arc(rg.pos.x, rg.pos.y, rad, 0, Math.PI * 2);
        ctx.stroke();
        ctx.restore();
      }

      for (let i = bolts.length - 1; i >= 0; i--) {
        const b = bolts[i];
        b.t += dt / b.dur;
        const t = Math.min(1, b.t);
        const om = 1 - t;
        const px = om * om * b.p0.x + 2 * om * t * b.p1.x + t * t * b.p2.x;
        const py = om * om * b.p0.y + 2 * om * t * b.p1.y + t * t * b.p2.y;
        b.trail.push({ x: px, y: py });
        if (b.trail.length > 8) b.trail.shift();

        if (b.trail.length > 1) {
          const tail = b.trail[0], dx = px - tail.x, dy = py - tail.y;
          const length = Math.hypot(dx, dy);
          ctx.save(); ctx.translate(tail.x, tail.y); ctx.rotate(Math.atan2(dy, dx));
          ctx.fillStyle = b.color;
          ctx.beginPath(); ctx.moveTo(0,0); ctx.lineTo(length*.77,-b.size*.68);
          ctx.lineTo(length+3,0); ctx.lineTo(length*.65,b.size*.35); ctx.closePath(); ctx.fill();
          ctx.restore();
        }
        for (let j = 0; j < b.trail.length; j++) {
          const frac = (j + 1) / b.trail.length;
          ctx.save();
          ctx.globalAlpha = frac * 0.72;
          ctx.fillStyle = b.color;
          ctx.beginPath();
          ctx.arc(b.trail[j].x, b.trail[j].y, b.size * frac * 0.78, 0, Math.PI * 2);
          ctx.fill();
          ctx.restore();
        }
        ctx.save();
        ctx.fillStyle = '#FFFFFF';
        ctx.shadowColor = b.color;
        ctx.shadowBlur = 14;
        ctx.beginPath();
        ctx.arc(px, py, b.size * 0.85, 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();

        if (t >= 1) {
          contact(b);
          bolts.splice(i, 1);
        }
      }

      for (let i = particles.length - 1; i >= 0; i--) {
        const p = particles[i];
        p.t += dt / p.dur;
        if (p.t >= 1) { particles.splice(i, 1); continue; }
        p.x += p.vx * dt;
        p.y += p.vy * dt;
        p.vx *= 0.92;
        p.vy *= 0.92;
        ctx.save();
        ctx.globalAlpha = 1 - p.t * p.t;
        ctx.fillStyle = p.color;
        ctx.beginPath();
        ctx.arc(p.x, p.y, p.size * (1 - p.t * 0.5), 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();
      }
    } else if (ctx) {
      ctx.clearRect(0, 0, window.innerWidth, window.innerHeight);
    }

    drawAccents(now);
    requestAnimationFrame(tick);
  }

  root.SM.Vfx = { init, accent, clearAccents: () => { accents.length = 0; bolts.length = 0; lastContact.clear(); }, spawnAttackBolt, spawnShieldArc, spawnBurst, floatText, shakeScreen };
})(window);
