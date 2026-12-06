(function (root) {
  'use strict';
  root.SM = root.SM || {};

  const { Data, Sim, Audio, Vfx } = root.SM;
  const $ = (id) => document.getElementById(id);

  const Run = {
    charId: 'barton', act: 1, nodeIndex: 0, gold: 45, maxHp: 95, hp: 95,
    activeRows: 4, activeCols: 4, expansionCount: 0,
    supernovaThreshold: 256, supernovaMult: 1.5, supernovaOverride: false,
    redRatio: 0.5, highSpawnBonus: 0,
    ratioTuneCount: 0, terrainBuyCount: 0, spawnCalCount: 0, repairCount: 0,
    carryTiles: [], relics: [],
    scrolls: { hammer: 1, swap: 1, hourglass: 1, phase_unity: 1 },
    terrainGrid: Array.from({ length: 5 }, () => ['', '', '', '', ''])
  };

  const Combat = {
    grid: Sim.createEmptyGrid(),
    shield: 0, turnCount: 0, novaStacks: 0, phaseUnity: false, lastAff: '',
    detachmentStacks: 0, bartonBonus: 0, veraAlt: 0, solenCharge: 0, quantumCd: 0,
    targetMode: '', swapFirst: null, busy: false,
    enemy: {
      data: null, hp: 85, maxHp: 85, poison: 0, phase: 1, phaseTriggered: false,
      intentIdx: 0, countdown: 3, intent: null, filterMode: '', lastMaxHit: 0,
      lockedDir: '', lockedTurns: 0, gravityActive: false, enrageStacks: 0, telegraphs: []
    }
  };

  function hasRelic(id) { return Run.relics.includes(id); }
  function isCellActive(r, c) { return r >= 0 && r < Run.activeRows && c >= 0 && c < Run.activeCols; }
  function isModalOpen() {
    return $('reward-modal').classList.contains('active') || $('end-modal').classList.contains('active');
  }

  let impactAnimation;
  let bossCutUntil = 0;
  function showImpact(label, portrait, phase = false) {
    if (!phase && performance.now() < bossCutUntil) return;
    if (phase) bossCutUntil = performance.now() + 650;
    const panel = $('impact-panel');
    if (impactAnimation) impactAnimation.cancel();
    panel.firstElementChild.src = portrait;
    panel.lastElementChild.textContent = label;
    panel.style.visibility = 'visible';
    const still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    impactAnimation = panel.animate([
      { transform: still ? 'none' : 'translateX(-6%)', opacity: 0 },
      { transform: 'none', opacity: 1, offset: .14 },
      { transform: 'none', opacity: 1, offset: .78 },
      { transform: still ? 'none' : 'translateX(3%)', opacity: 0 }
    ], {duration: 920, easing: 'ease-out'});
    impactAnimation.onfinish = () => { panel.style.visibility = 'hidden'; };
  }

  function showScreen(name) {
    Vfx.clearAccents();
    bossCutUntil = 0;
    if (impactAnimation) impactAnimation.cancel();
    $('impact-panel').style.visibility = 'hidden';
    ['select', 'combat', 'event', 'shop'].forEach(s => {
      $('screen-' + s).classList.toggle('active', s === name);
    });
    if (name === 'combat') Audio.playBgm(Combat.enemy.phase === 2 ? 'boss_p2' : (Combat.enemy.data.tier === 'boss' ? 'boss' : 'combat'));
    else Audio.playBgm('lobby');
  }

  function syncAudioButtons() {
    document.querySelectorAll('.js-bgm-btn').forEach(b => { b.textContent = Audio.isBgmEnabled() ? '🎵音' : '🔇静'; });
    document.querySelectorAll('.js-sfx-btn').forEach(b => { b.textContent = Audio.isSfxEnabled() ? '🔊效' : '🔈静'; });
  }

  function initCharacterSelect() {
    let selected;
    const tabs = $('roster-tabs');
    function select(c) {
      selected = c;
      const [role, name] = c.name.split(' · ');
      $('hero-art').src = c.portrait;
      $('hero-role').textContent = role;
      $('hero-name').textContent = name;
      $('hero-stats').textContent = '体力 ' + c.hp + '  ·  ' + c.difficulty;
      $('hero-relic').textContent = c.starterRelic.name;
      $('hero-desc').textContent = c.starterRelic.desc;
      $('hero-special').textContent = '专属方块 · ' + c.specialTiles;
      for (const b of tabs.children) b.setAttribute('aria-pressed', String(b.dataset.id === c.id));
    }
    for (const c of Data.CHARACTERS) {
      const tab = document.createElement('button');
      tab.className = 'roster-tab';
      tab.dataset.id = c.id;
      tab.innerHTML = '<img alt="" src="' + c.portrait + '"><span>' + c.name.split(' · ')[1] + '</span>';
      tab.onclick = () => { Audio.unlock(); Audio.playUiClick(); select(c); };
      tabs.appendChild(tab);
    }
    select(Data.CHARACTERS[0]);
    $('hero-start').onclick = () => { Audio.unlock(); Audio.playUiClick(); startNewRun(selected.id); };
  }

  function startNewRun(charId) {
    const c = Data.CHARACTERS.find(x => x.id === charId) || Data.CHARACTERS[0];
    Object.assign(Run, {
      charId, act: 1, nodeIndex: 0, gold: 45, maxHp: c.hp, hp: c.hp,
      activeRows: 4, activeCols: 4, expansionCount: 0,
      supernovaThreshold: 256, supernovaMult: 1.5, supernovaOverride: false,
      redRatio: 0.5, highSpawnBonus: 0,
      ratioTuneCount: 0, terrainBuyCount: 0, spawnCalCount: 0, repairCount: 0,
      carryTiles: [], relics: [],
      scrolls: { hammer: 1, swap: 1, hourglass: 1, phase_unity: 1 },
      terrainGrid: Array.from({ length: 5 }, () => ['', '', '', '', ''])
    });
    enterCurrentNode();
  }

  function enterCurrentNode() {
    const node = Data.VERTICAL_SLICE_NODES[Run.nodeIndex];
    if (!node) { showEnding(true); return; }
    Run.act = node.act;
    if (node.type === 'combat') {
      startBattle(Data.ENEMIES[node.enemyId], node.label);
    } else if (node.type === 'event') {
      renderEvent();
      showScreen('event');
    } else {
      openShop();
      showScreen('shop');
    }
  }

  // --- Enemy Helpers ---
  function setupEnemy(ed) {
    const e = Combat.enemy;
    e.data = ed; e.maxHp = ed.hp; e.hp = ed.hp; e.poison = 0; e.phase = 1; e.phaseTriggered = false;
    e.intentIdx = 0; e.filterMode = (ed.id === 'twin_mirror') ? 'HIGH_CAP_36' : '';
    e.lastMaxHit = 0; e.lockedDir = ''; e.lockedTurns = 0; e.gravityActive = false; e.enrageStacks = 0;
    loadNextIntent();
  }

  function loadNextIntent() {
    const e = Combat.enemy;
    const pool = (e.phase === 2 && e.data.p2Intents) ? e.data.p2Intents : e.data.intents;
    e.intent = pool[e.intentIdx % pool.length];
    e.intentIdx++;
    e.countdown = e.intent.steps;
    e.telegraphs = [];
  }

  function getProjectedAtk() {
    const e = Combat.enemy;
    let atk = e.intent ? e.intent.atk : 12;
    if (e.intent && e.intent.action === 'MIRROR_COPY') {
      atk += Math.min(48, Math.round(e.lastMaxHit * 0.4));
    }
    return Math.round(atk * (1 + 0.25 * e.enrageStacks));
  }

  function getGravityCells() {
    if (!Combat.enemy.gravityActive) return [];
    const cells = [];
    const r0 = Math.floor((Run.activeRows - 1) / 2);
    const c0 = Math.floor((Run.activeCols - 1) / 2);
    for (let dr = 0; dr < 2; dr++) for (let dc = 0; dc < 2; dc++) {
      const rr = Math.min(Run.activeRows - 1, r0 + dr);
      const cc = Math.min(Run.activeCols - 1, c0 + dc);
      if (!cells.some(p => p.x === cc && p.y === rr)) cells.push({ x: cc, y: rr });
    }
    return cells;
  }

  function updateTelegraphs() {
    const e = Combat.enemy;
    e.telegraphs = [];
    if (e.countdown !== 1 || !e.intent) return;
    const act = e.intent.action;
    let cnt = (Run.activeRows >= 5 && Run.activeCols >= 5) ? 2 : 1;
    if (act === 'BOMB_4_DOUBLE') cnt = 2;

    if (act === 'FREEZE') {
      const cands = [];
      for (let r = 0; r < Run.activeRows; r++) for (let c = 0; c < Run.activeCols; c++) {
        const t = Combat.grid[r][c];
        if (t && t.frozenTurns === 0 && !t.isStone) cands.push({ x: c, y: r });
      }
      cands.sort(() => Math.random() - 0.5);
      for (let i = 0; i < Math.min(cnt, cands.length); i++) e.telegraphs.push({ cell: cands[i], kind: 'FREEZE' });
    } else if (act === 'BOMB_4' || act === 'BOMB_4_DOUBLE' || act === 'DROP_STONE') {
      const empties = Sim.getEmptyCells(Combat.grid, Run.activeRows, Run.activeCols);
      empties.sort(() => Math.random() - 0.5);
      const kind = act === 'DROP_STONE' ? 'STONE' : 'BOMB';
      for (let i = 0; i < Math.min(cnt, empties.length); i++) e.telegraphs.push({ cell: empties[i], kind });
    }
  }

  function getEnemyCenter() {
    const rect = $('e-portrait-box').getBoundingClientRect();
    return { x: rect.left + rect.width * 0.5, y: rect.top + rect.height * 0.5 };
  }
  function getPlayerShieldCenter() {
    const rect = $('p-shield').getBoundingClientRect();
    return { x: rect.left + rect.width * 0.5, y: rect.top + rect.height * 0.5 };
  }
  function getCellCenter(cell) {
    const layer = $('tile-layer').getBoundingClientRect();
    const cs = (layer.width - 6 * 4) / 5;
    return { x: layer.left + cell.x * (cs + 6) + cs * 0.5, y: layer.top + cell.y * (cs + 6) + cs * 0.5 };
  }

  function filterHit(raw) {
    if (Combat.enemy.filterMode === 'HIGH_CAP_36') return Math.min(36, raw);
    if (Combat.enemy.filterMode === 'LOW_IMMUNE_16' && raw < 16) return 0;
    return raw;
  }

  function damageEnemy(raw, isTrue) {
    const e = Combat.enemy;
    if (raw <= 0 || e.hp <= 0) return;
    let dmg = raw;
    let filtered = false;
    if (!isTrue) {
      dmg = filterHit(raw);
      filtered = dmg !== raw;
      if (dmg === 0) {
        Vfx.floatText('滤波免疫!', '#C084FC', getEnemyCenter());
        return;
      }
      if (dmg > e.lastMaxHit) e.lastMaxHit = dmg;
    }

    const lockHp = Math.floor(e.maxHp * (e.data.phaseLock || 0.5));
    let phaseTrig = false;
    if (e.data.tier === 'boss' && e.phase === 1 && !e.phaseTriggered && (e.hp - dmg) <= lockHp) {
      dmg = Math.max(0, e.hp - lockHp);
      e.hp = lockHp;
      e.phase = 2; e.phaseTriggered = true; e.poison = 0; e.filterMode = ''; e.intentIdx = 0;
      if (e.data.id === 'gravity_overlord') e.gravityActive = true;
      loadNextIntent();
      phaseTrig = true;
    } else {
      e.hp = Math.max(0, e.hp - dmg);
    }

    const box = $('e-portrait-box');
    box.classList.remove('hit'); void box.offsetWidth; box.classList.add('hit');
    if (dmg > 0) Vfx.floatText(filtered ? `滤波 -${dmg}` : `-${dmg}`, isTrue ? '#c39ac9' : '#f18770', getEnemyCenter());
    if (phaseTrig) {
      showImpact(e.data.id === "twin_mirror" ? "裂镜觉醒" : "引力觉醒", "assets/art/boss_" + e.data.id + "_p2.jpg", true);
      Vfx.accent(e.data.id === 'twin_mirror' ? 'mirror' : 'gravity', getEnemyCenter(), $('e-portrait-box').getBoundingClientRect().height * 1.55);
      Audio.playBossPhase();
      Audio.playBgm('boss_p2');
      Vfx.floatText(e.data.id === 'twin_mirror' ? '裂镜 · 滤波解除，复制反击蓄力' : '重力核心开启 · 留意矩阵旋转', '#eaca89', getEnemyCenter());
      if (!window.matchMedia("(prefers-reduced-motion: reduce)").matches) Vfx.shakeScreen(false);
    }
  }

  function notifyTileDestroyed(val, cell, colorType, count) {
    const cnt = count || 1;
    if (Run.charId === 'solen') {
      for (let i = 0; i < cnt; i++) {
        const wasFull = Run.hp >= Run.maxHp;
        const before = Run.hp;
        Run.hp = Math.min(Run.maxHp, Run.hp + 2);
        const over = 2 - (Run.hp - before);
        if (over > 0 && hasRelic('blood_distiller') && wasFull) {
          Combat.shield += over * 3;
          damageEnemy(over * 3, true);
        }
        Combat.solenCharge = Math.min(5, Combat.solenCharge + 1);
      }
    }
    if (hasRelic('detachment_blade')) Combat.detachmentStacks += cnt;
    if (hasRelic('phoenix_ash') && val >= 4 && cell && isCellActive(cell.y, cell.x) && !Combat.grid[cell.y][cell.x]) {
      const pt = Sim.makeTile(Math.max(2, Math.floor(val / 4)), (colorType === 'red' || colorType === 'blue') ? colorType : 'red');
      pt.isCrit = true;
      Combat.grid[cell.y][cell.x] = pt;
    }
  }

  // --- Battle Start & Turn Execution ---
  function startBattle(ed, label) {
    $('c-node-lbl').textContent = label;
    $('p-avatar').src = Data.CHARACTERS.find(c => c.id === Run.charId).portrait;
    Combat.grid = Sim.createEmptyGrid();
    Combat.shield = 0; Combat.turnCount = 0; Combat.novaStacks = 0; Combat.phaseUnity = false; Combat.lastAff = '';
    Combat.detachmentStacks = 0; Combat.bartonBonus = 0; Combat.veraAlt = 0; Combat.solenCharge = 0; Combat.quantumCd = 0;
    Combat.targetMode = ''; Combat.swapFirst = null; Combat.busy = false;
    $('target-banner').classList.remove('active');
    $('board-shell').classList.remove('targeting');
    $('danger-vignette').classList.remove('active');
    setupEnemy(ed);

    const empties = Sim.getEmptyCells(Combat.grid, Run.activeRows, Run.activeCols).sort(() => Math.random() - 0.5);
    if (ed.id === 'frost_sentry' && !Run.carryTiles.length) {
      const opening = [{x:0,y:3}, {x:3,y:0}, {x:2,y:1}, {x:1,y:1}];
      const remaining = empties.filter(p => !opening.some(q => q.x === p.x && q.y === p.y));
      empties.splice(0, empties.length, ...remaining, ...opening);
    }
    let placed = 0;
    for (const ct of Run.carryTiles) {
      if (!empties.length) break;
      const cell = empties.pop();
      Combat.grid[cell.y][cell.x] = Sim.makeTile(ct.val, ct.colorType);
      placed++;
    }
    const needed = Math.max(2, 4 - placed);
    for (let i = 0; i < needed; i++) {
      if (!empties.length) break;
      const cell = empties.pop();
      Combat.grid[cell.y][cell.x] = Sim.makeTile((Run.act >= 2 && i === 0) ? 4 : 2, i % 2 === 0 ? 'red' : 'blue');
    }

    if (hasRelic('masterwork_anvil') && empties.length) {
      const ac = empties.pop();
      const anv = Sim.makeTile(4, 'red'); anv.isAnvil = true;
      Combat.grid[ac.y][ac.x] = anv;
    }

    updateTelegraphs();
    showScreen('combat');
    renderCombat();
  }

  function previewSlide(dir) {
    if (Combat.targetMode || Combat.busy || isModalOpen()) return { valid: false, blocked: false };
    if (Combat.enemy.lockedDir === dir) return { valid: false, blocked: true };
    const sim = Sim.simulateSlide(Combat.grid, dir, {
      activeRows: Run.activeRows, activeCols: Run.activeCols,
      supernovaThreshold: Run.supernovaThreshold,
      hasSpatialWarper: hasRelic('spatial_warper'),
      terrainGrid: Run.terrainGrid, dryRun: true
    });
    if (!sim.moved) return { valid: false, blocked: false };
    const ratios = Sim.getColorRatios(sim.grid, Run.activeRows, Run.activeCols);
    const out = Sim.computeStepOutput(sim.merges, {
      charId: Run.charId, hasRelic, longAxis: Math.max(Run.activeRows, Run.activeCols),
      supernovaStacks: Combat.novaStacks, detachmentBonus: Combat.detachmentStacks * 4,
      phaseUnity: Combat.phaseUnity, lastStepAffinity: Combat.lastAff,
      obstacleCount: Sim.countObstacles(sim.grid, Run.activeRows, Run.activeCols),
      redRatio: ratios.redRatio, blueRatio: ratios.blueRatio,
      terrainGrid: Run.terrainGrid, gravityCells: getGravityCells(),
      bartonCarryBonus: Combat.bartonBonus
    });
    const blastDamage = Combat.enemy.data.id === 'void_bomber' && !sim.supernovas.length
      ? sim.grid.flat().filter(t => t && t.isBomb && t.bombTurns <= 1).length * 26 : 0;
    return { valid: true, blocked: false, blastDamage, merges: sim.merges, annihilations: sim.annihilations, supernovas: sim.supernovas, out };
  }

  function executeTurn(dir) {
    if (Combat.targetMode || Combat.busy || isModalOpen()) return;
    if (Combat.enemy.lockedDir === dir) {
      Vfx.floatText('方向被封锁!', '#f18770', { x: window.innerWidth * 0.5, y: 400 });
      Audio.playHit();
      return;
    }

    const sim = Sim.simulateSlide(Combat.grid, dir, {
      activeRows: Run.activeRows, activeCols: Run.activeCols,
      supernovaThreshold: Run.supernovaThreshold,
      hasSpatialWarper: hasRelic('spatial_warper'),
      terrainGrid: Run.terrainGrid, dryRun: false
    });
    if (!sim.moved) return;

    Audio.playSlide();
    Combat.grid = sim.grid;
    Combat.turnCount++;

    // Ice cracks & adjacent stone shatter
    const cracked = sim.iceCracks.slice();
    const dirs4 = [{ x: 1, y: 0 }, { x: -1, y: 0 }, { x: 0, y: 1 }, { x: 0, y: -1 }];
    for (const m of sim.merges) {
      for (const d of dirs4) {
        const nb = { x: m.cell.x + d.x, y: m.cell.y + d.y };
        if (isCellActive(nb.y, nb.x)) {
          const nt = Combat.grid[nb.y][nb.x];
          if (nt && nt.frozenTurns > 0) cracked.push(nb);
          else if (nt && nt.isStone) { Combat.grid[nb.y][nb.x] = null; notifyTileDestroyed(0, nb, 'void', 1); }
        }
      }
    }
    for (const c of cracked) {
      const t = Combat.grid[c.y][c.x];
      if (t && t.frozenTurns > 0) {
        t.iceHp--;
        if (t.iceHp <= 0) { t.frozenTurns = 0; t.iceHp = 0; Audio.playIceShatter(); Vfx.spawnBurst(getCellCenter(c), '#BAE6FD', 14, 'ice'); }
      }
    }
    for (const sc of sim.anvilShocks) {
      let hits = 0;
      for (const d of dirs4) {
        const nb = { x: sc.x + d.x, y: sc.y + d.y };
        if (!isCellActive(nb.y, nb.x)) { hits++; continue; }
        const nt = Combat.grid[nb.y][nb.x];
        if (nt && (nt.isStone || nt.frozenTurns > 0)) {
          if (nt.isStone) Combat.grid[nb.y][nb.x] = null;
          else { nt.frozenTurns = 0; nt.iceHp = 0; }
          hits++;
        }
      }
      if (hits > 0 && hasRelic('masterwork_anvil')) Combat.shield += hits * 10;
    }

    // Output Pipeline & VFX
    const ratios = Sim.getColorRatios(Combat.grid, Run.activeRows, Run.activeCols);
    const out = Sim.computeStepOutput(sim.merges, {
      charId: Run.charId, hasRelic, longAxis: Math.max(Run.activeRows, Run.activeCols),
      supernovaStacks: Combat.novaStacks, detachmentBonus: Combat.detachmentStacks * 4,
      phaseUnity: Combat.phaseUnity, lastStepAffinity: Combat.lastAff,
      obstacleCount: Sim.countObstacles(Combat.grid, Run.activeRows, Run.activeCols),
      redRatio: ratios.redRatio, blueRatio: ratios.blueRatio,
      terrainGrid: Run.terrainGrid, gravityCells: getGravityCells(),
      bartonCarryBonus: Combat.bartonBonus
    });
    if (out.hasRed && Combat.bartonBonus > 0) Combat.bartonBonus = 0;
    Combat.phaseUnity = false;

    const ePos = getEnemyCenter();
    const sPos = getPlayerShieldCenter();
    if (sim.merges.some(m => m.bombDefused)) Audio.playDefuse();
    sim.merges.forEach((m, idx) => {
      if (!m.bombDefused) Audio.playMerge(idx, m.isPureColor);
      const mp = getCellCenter(m.cell);
      const width = ($('tile-layer').getBoundingClientRect().width - 24) / 5;
      if (m.bombDefused) {
        Vfx.accent('latch', mp, width * 1.25);
        Vfx.accent('counter', mp, width, 106, ePos);
        Vfx.accent('impact', ePos, width * 1.55, 192);
      } else {
        Vfx.accent(m.isPureColor ? 'pure' : m.outputColor, mp, width * 1.25, Math.min(idx, 3) * 45);
      }
      if (!m.bombDefused && (m.outputColor === 'red' || m.hasAegis)) Vfx.spawnAttackBolt(mp, ePos, '#f18770', m.val);
      if (m.outputColor === 'blue' || m.hasAegis) Vfx.spawnShieldArc(mp, sPos);
      if (m.bombDefused) {
        showImpact("拆弹反击", $('p-avatar').src);
        damageEnemy(32, true);
      }
      if (m.hasFlask) { Combat.enemy.poison += Math.max(4, Math.floor(m.val * 0.5)); }
      if (hasRelic('prism_assimilate') && m.isPureColor) {
        for (const d of dirs4) {
          const nb = { x: m.cell.x + d.x, y: m.cell.y + d.y };
          if (isCellActive(nb.y, nb.x)) {
            const nt = Combat.grid[nb.y][nb.x];
            if (nt && Sim.isPositiveRegular(nt) && nt.colorType !== m.outputColor && nt.val <= 16) {
              nt.colorType = m.outputColor; break;
            }
          }
        }
      }
    });

    for (const ann of sim.annihilations) {
      const ap = getCellCenter(ann.cell);
      Audio.playAnnihilate();
      Vfx.spawnBurst(ap, '#c39ac9', 26, 'annihilate');
      Vfx.spawnAttackBolt(ap, ePos, '#c39ac9', ann.absVal * 4, 'void');
      damageEnemy(ann.absVal * 4, true);
      Vfx.shakeScreen(false);
      notifyTileDestroyed(ann.absVal, ann.cell, 'void', 2);
    }

    if (out.shield > 0) { Combat.shield += out.shield; Vfx.floatText(`+${out.shield} 护盾`, '#82cfc1', sPos); }
    if (out.damage > 0) damageEnemy(out.damage, false);

    // Post-slide Vera & Scavenger
    const emptyNow = Sim.getEmptyCells(Combat.grid, Run.activeRows, Run.activeCols).length;
    if (Run.charId === 'vera' && out.alternated) {
      const he = Sim.getEmptyCells(Combat.grid, Run.activeRows, Run.activeCols);
      if (he.length) {
        const hc = he[Math.floor(Math.random() * he.length)];
        const ht = Sim.makeTile(2, 'neutral'); ht.isHolo = true; ht.holoTurns = 2;
        Combat.grid[hc.y][hc.x] = ht;
      }
      Combat.veraAlt++;
      if (Combat.veraAlt >= 3) {
        Combat.veraAlt = 0; Combat.enemy.countdown += 1; Combat.enemy.telegraphs = [];
        if (hasRelic('chrono_rebound')) { damageEnemy(14, true); Combat.shield += 10; }
      }
    }
    if (hasRelic('overload_scavenger') && sim.merges.length > 0 && emptyNow / (Run.activeRows * Run.activeCols) <= 0.21) {
      damageEnemy(15, true);
      for (let r = 0; r < Run.activeRows; r++) {
        let done = false;
        for (let c = 0; c < Run.activeCols; c++) {
          if (Combat.grid[r][c] && Combat.grid[r][c].val === 2) { Combat.grid[r][c] = null; notifyTileDestroyed(2, { x: c, y: r }, 'red', 1); done = true; break; }
        }
        if (done) break;
      }
    }

    if (out.hasRed && !out.hasBlue) Combat.lastAff = 'red';
    else if (out.hasBlue && !out.hasRed) Combat.lastAff = 'blue';
    else if (out.hasRed && out.hasBlue) Combat.lastAff = 'dual';

    // Supernova
    for (const nv of sim.supernovas) {
      const power = Math.round(nv.val * Run.supernovaMult);
      Combat.novaStacks++;
      showImpact(nv.colorType === "blue" ? "壁垒超新星" : "红莲超新星", $('p-avatar').src);
      const blue = nv.colorType === 'blue';
      const cue = blue ? 'nova_blue' : 'nova_red';
      const width = ($('tile-layer').getBoundingClientRect().width - 24) / 5;
      Vfx.accent(cue, getCellCenter(nv.cell), width * 3);
      Vfx.accent(blue ? 'guard' : 'strike', blue ? sPos : ePos, width * 1.85, 205);
      Audio.playContact(cue);
      for (let r = 0; r < Run.activeRows; r++) for (let c = 0; c < Run.activeCols; c++) {
        const t = Combat.grid[r][c];
        if (t && (t.isStone || t.isBomb)) { Combat.grid[r][c] = null; notifyTileDestroyed(t.val, { x: c, y: r }, 'void', 1); }
        else if (t && t.frozenTurns > 0) { t.frozenTurns = 0; t.iceHp = 0; }
      }
      const col16 = Sim.makeTile(16, nv.colorType); col16.isCrit = true;
      Combat.grid[nv.cell.y][nv.cell.x] = col16;
      if (nv.colorType === 'blue') { Combat.shield += power; Vfx.floatText(`壁垒超新星 +${power}盾!`, '#82cfc1', sPos); }
      else { damageEnemy(power, false); Vfx.floatText(`红莲超新星 ${power}!`, '#eaca89', ePos); }
    }

    if (checkVictory()) return;

    let extraTurn = false;
    if (hasRelic('quantum_entanglement')) {
      if (Combat.quantumCd > 0) Combat.quantumCd--;
      else if (sim.merges.length >= 3) { extraTurn = true; Combat.quantumCd = 2; Vfx.floatText('量子纠缠: 追加步!', '#82cfc1', { x: window.innerWidth * 0.5, y: 380 }); }
    }

    tickTimersAndTerrains();
    if (checkVictory() || Run.hp <= 0) { if (Run.hp <= 0) triggerDefeat(); return; }

    Sim.spawnTilesAdaptive(Combat.grid, Run.activeRows, Run.activeCols, Run.redRatio, Run.highSpawnBonus, Run.charId, Run.act, hasRelic('twin_dice'));

    if (!extraTurn) {
      const e = Combat.enemy;
      if (e.lockedTurns > 0) { e.lockedTurns--; if (e.lockedTurns <= 0) e.lockedDir = ''; }
      if (Combat.turnCount > (e.data.enrageTurn || 20) && (Combat.turnCount - (e.data.enrageTurn || 20)) % 5 === 0) e.enrageStacks++;
      e.countdown--;
      if (e.countdown <= 0) {
        resolveEnemyTurn();
        if (checkVictory() || Run.hp <= 0) { if (Run.hp <= 0) triggerDefeat(); return; }
      }
      updateTelegraphs();
    }

    runDeadlockGuard();
    if (Run.hp <= 0) { triggerDefeat(); return; }
    renderCombat(sim.events);
  }

  function tickTimersAndTerrains() {
    const gCells = getGravityCells();
    for (let r = 0; r < Run.activeRows; r++) for (let c = 0; c < Run.activeCols; c++) {
      const t = Combat.grid[r][c];
      if (!t) continue;
      const terr = Run.terrainGrid[r][c];
      if (terr === 'shield' && Sim.isPositiveRegular(t)) Combat.shield += 4;
      else if (terr === 'recycle' && t.val === 2 && !t.isBomb && Combat.turnCount % 3 === 0) {
        Combat.grid[r][c] = null; notifyTileDestroyed(2, { x: c, y: r }, t.colorType, 1); continue;
      }
      if (t.frozenTurns > 0) { t.frozenTurns--; if (t.frozenTurns <= 0) t.iceHp = 0; }
      if (t.isHolo) { t.holoTurns--; if (t.holoTurns <= 0) { Combat.grid[r][c] = null; continue; } }
      if (t.isFlask) {
        t.flaskTurns--;
        if (t.flaskTurns <= 0) { damageEnemy(Math.round(t.val * 2.5), true); Combat.grid[r][c] = null; notifyTileDestroyed(t.val, { x: c, y: r }, t.colorType, 1); continue; }
      }
      if (t.isBomb) {
        t.bombTurns--;
        if (t.bombTurns <= 0) {
          Run.hp = Math.max(0, Run.hp - 26); Audio.playHit(); Vfx.shakeScreen(true);
          Vfx.floatText('炸弹引爆 -26HP!', '#f18770', getPlayerShieldCenter());
          const st = Sim.makeTile(0, 'void'); st.isStone = true; Combat.grid[r][c] = st; continue;
        }
      }
      if (gCells.some(g => g.x === c && g.y === r)) {
        t.gravityTurns++;
        if (t.gravityTurns > 3 && Sim.isPositiveRegular(t)) { Combat.grid[r][c] = null; notifyTileDestroyed(t.val, { x: c, y: r }, t.colorType, 1); }
      } else t.gravityTurns = 0;
    }
  }

  function resolveEnemyTurn() {
    const e = Combat.enemy;
    if (e.poison > 0) { damageEnemy(e.poison, true); e.poison = Math.max(0, e.poison - 2); if (e.hp <= 0) return; }
    const atk = getProjectedAtk();
    if (atk > 0) {
      const blocked = Math.min(Combat.shield, atk);
      Combat.shield -= blocked;
      const loss = atk - blocked;
      const box = $('e-portrait-box');
      box.classList.remove('lunge'); void box.offsetWidth; box.classList.add('lunge');
      const kind = loss === 0 ? 'guard' : blocked > 0 ? 'fracture' : 'hurt';
      Vfx.spawnAttackBolt(getEnemyCenter(), getPlayerShieldCenter(), '#f18770', atk, kind, loss);
      if (loss > 0) Run.hp = Math.max(0, Run.hp - loss);
    }
    if (Combat.shield > 0) {
      if (hasRelic('equivalent_scale')) damageEnemy(Combat.shield, true);
      if (Run.charId === 'barton') {
        const kept = Math.min(Combat.shield, 15);
        Combat.bartonBonus = Math.max(1, Math.round(kept * 0.5));
        Combat.shield = kept;
      } else Combat.shield = 0;
    }

    const act = e.intent ? e.intent.action : 'NONE';
    if (act === 'FREEZE') {
      for (const tg of e.telegraphs) { const t = Combat.grid[tg.cell.y][tg.cell.x]; if (t) { t.frozenTurns = 2; t.iceHp = 2; } }
      Audio.playIceFreeze();
    } else if (act === 'BOMB_4' || act === 'BOMB_4_DOUBLE') {
      for (const tg of e.telegraphs) if (!Combat.grid[tg.cell.y][tg.cell.x]) { const b = Sim.makeTile(4, 'void'); b.isBomb = true; b.bombTurns = 4; Combat.grid[tg.cell.y][tg.cell.x] = b; }
    } else if (act === 'TOGGLE_FILTER') {
      e.filterMode = (e.filterMode === 'HIGH_CAP_36') ? 'LOW_IMMUNE_16' : 'HIGH_CAP_36';
    } else if (act === 'LOCK_DIR') {
      const ds = ['left', 'right', 'up', 'down'];
      e.lockedDir = ds[Math.floor(Math.random() * ds.length)]; e.lockedTurns = 2;
    } else if (act === 'DROP_STONE') {
      for (const tg of e.telegraphs) if (!Combat.grid[tg.cell.y][tg.cell.x]) { const s = Sim.makeTile(0, 'void'); s.isStone = true; Combat.grid[tg.cell.y][tg.cell.x] = s; }
    } else if (act === 'ROTATE_90') {
      const rot = Sim.rotate90CW(Combat.grid, Run.terrainGrid, Run.activeRows, Run.activeCols);
      Combat.grid = rot.grid; Run.terrainGrid = rot.terrainGrid; Run.activeRows = rot.activeRows; Run.activeCols = rot.activeCols;
      Audio.playRotate90();
      const shell = $('board-shell'); shell.classList.remove('rotate-pulse'); void shell.offsetWidth; shell.classList.add('rotate-pulse');
    }
    loadNextIntent();
  }

  function runDeadlockGuard() {
    if (Sim.hasAnyValidMove(Combat.grid, Run.activeRows, Run.activeCols, hasRelic('spatial_warper'))) return;
    for (let r = 0; r < Run.activeRows; r++) for (let c = 0; c < Run.activeCols; c++) {
      if (Combat.grid[r][c] && Combat.grid[r][c].isHolo) Combat.grid[r][c] = null;
    }
    if (Sim.hasAnyValidMove(Combat.grid, Run.activeRows, Run.activeCols, hasRelic('spatial_warper'))) return;
    const cost = Math.max(1, Math.round(Run.maxHp * 0.25));
    Run.hp = Math.max(0, Run.hp - cost);
    Audio.playHit(); Vfx.shakeScreen(true);
    Vfx.floatText(`空间过载! -${cost} HP`, '#f18770', { x: window.innerWidth * 0.5, y: 420 });
    for (let r = 0; r < Run.activeRows; r++) for (let c = 0; c < Run.activeCols; c++) {
      const t = Combat.grid[r][c];
      if (t && (t.isStone || t.val <= 8)) Combat.grid[r][c] = null;
    }
  }

  function checkVictory() {
    if (Combat.enemy.hp > 0) return false;
    Combat.busy = true;
    $('danger-vignette').classList.remove('active');
    const pos = [];
    for (let r = 0; r < Run.activeRows; r++) for (let c = 0; c < Run.activeCols; c++) {
      const t = Combat.grid[r][c];
      if (t && t.val > 0 && !t.isBomb && !t.isHolo && !t.isStone && !t.isAnvil) pos.push({ val: t.val, colorType: (t.colorType === 'red' || t.colorType === 'blue') ? t.colorType : 'red' });
    }
    pos.sort((a, b) => b.val - a.val);
    const cap = Run.act === 1 ? 32 : (Run.act === 2 ? 64 : 128);
    Run.carryTiles = pos.slice(0, 2).map(p => ({ val: Math.max(4, Math.min(cap, Math.floor(p.val / 2))), colorType: p.colorType }));

    const rewardGold = (Combat.enemy.data.gold || 40) + (Combat.turnCount <= 12 ? 12 : 0);
    Run.gold += rewardGold;
    Audio.playVictory();
    if (!Data.VERTICAL_SLICE_NODES[Run.nodeIndex + 1]) showEnding(true);
    else openRewardModal(rewardGold);
    return true;
  }

  function triggerDefeat() {
    Combat.busy = true;
    $('danger-vignette').classList.remove('active');
    Audio.playDefeat();
    showEnding(false);
  }

  // --- Rendering ---
  function renderCombat(events) {
    $('preview-capsule').textContent = battleHint();
    syncAudioButtons();
    $('c-gold').textContent = `${Run.gold} G`;
    const rp = Math.round(Run.redRatio * 100);
    $('c-meta-lbl').textContent = `步:${Combat.turnCount} | ${Run.activeRows}×${Run.activeCols} | 超新星:${Run.supernovaThreshold} | 红${rp}%/青${100 - rp}%`;

    const tray = $('c-relic-tray'); tray.innerHTML = '';
    for (const rid of Run.relics) {
      const r = Data.getRelic(rid);
      const img = document.createElement('img');
      img.className = 'relic-chip' + (r && r.rarity === 'rare' ? ' rare' : '');
      img.src = Data.getRelicIcon(rid);
      img.title = r ? `${r.name}：${r.desc}` : rid;
      tray.appendChild(img);
    }

    const e = Combat.enemy;
    const portrait = e.data.tier === 'boss' && e.phase === 2 ? 'assets/art/boss_' + e.data.id + '_p2.jpg' : e.data.portrait;
    if ($('e-portrait').getAttribute('src') !== portrait) $('e-portrait').src = portrait;
    const frame = $('boss-crest');
    let crest = '';
    if (e.data.id === 'twin_mirror') crest = e.phase === 2 ? 'mirror_split' : (e.filterMode === 'HIGH_CAP_36' ? 'mirror_cap' : 'mirror_gate');
    if (e.data.id === 'gravity_overlord') crest = e.phase === 2 ? 'orbit_open' : 'orbit';
    frame.hidden = !crest;
    if (crest && frame.dataset.crest !== crest) {
      frame.src = 'assets/boss_frames/' + crest + '.svg';
      frame.dataset.crest = crest;
    }
    $('e-portrait-box').style.borderColor = e.data.color;
    $('e-portrait-box').classList.toggle('imminent', e.countdown <= 1);
    $('e-name').textContent = e.data.name;
    $('e-tier').textContent = e.data.tier === 'boss' ? `◆ BOSS P${e.phase}` : (e.data.tier === 'elite' ? '★ 精英' : '普通');
    $('e-tier').style.color = e.data.tier === 'boss' ? '#eaca89' : (e.data.tier === 'elite' ? '#c39ac9' : '#bcb5ae');
    const ePct = Math.max(0, (e.hp / e.maxHp) * 100) + '%';
    $('e-hp-fill').style.width = ePct; $('e-hp-trail').style.width = ePct;
    $('e-hp-text').textContent = `HP ${e.hp} / ${e.maxHp}`;
    $('e-phase-lock').style.display = (e.data.tier === 'boss' && e.phase === 1) ? 'block' : 'none';

    const urgent = e.countdown <= 1;
    const atk = getProjectedAtk();
    const actMap = { FREEZE: `寒冰冻结 + 攻 ${atk}`, BOMB_4: `掷炸弹[4] + 攻 ${atk}`, BOMB_4_DOUBLE: `双炸弹 + 攻 ${atk}`, TOGGLE_FILTER: `切滤波盾 + 攻 ${atk}`, MIRROR_COPY: `镜像反击 + 攻 ${atk}`, LOCK_DIR: `封锁方向 + 攻 ${atk}`, DROP_STONE: `坠落碎石 + 攻 ${atk}`, ROTATE_90: `90°旋转 + 攻 ${atk}` };
    const intentTxt = (e.intent && actMap[e.intent.action]) ? actMap[e.intent.action] : `重击 ${atk}`;
    $('e-intent-pill').textContent = urgent ? `⚠ 即将发动：${intentTxt}` : `意图：${intentTxt}`;
    $('e-intent-pill').classList.toggle('urgent', urgent);
    $('e-cd-val').textContent = e.countdown;
    $('e-cd-box').classList.toggle('urgent', urgent);

    const tags = [];
    if (e.poison > 0) tags.push(`☠剧毒${e.poison}`);
    if (e.data.tier === 'boss' && e.phase === 1) tags.push('半血转阶段');
    if (e.data.id === 'twin_mirror' && e.phase === 2) tags.push('裂镜 · 滤波解除，反击借用最高单击');
    if (e.filterMode === 'HIGH_CAP_36') tags.push('高频盾 · 每次普通伤害最多 36');
    else if (e.filterMode === 'LOW_IMMUNE_16') tags.push('低频盾 · 普通伤害不足 16 全免');
    if (e.gravityActive) tags.push('🌀引力井(+30%)');
    if (e.lockedDir) tags.push(`🔒封锁${e.lockedDir.toUpperCase()}`);
    $('e-status').textContent = tags.length ? tags.join('  ') : e.data.desc;

    // Player Zone 4
    const pPct = Math.max(0, (Run.hp / Run.maxHp) * 100) + '%';
    $('p-hp-fill').style.width = pPct; $('p-hp-trail').style.width = pPct;
    $('p-hp-text').textContent = `${Run.hp} / ${Run.maxHp}`;
    $('p-shield').textContent = Combat.shield;
    const loss = Math.max(0, atk - Combat.shield);
    if (urgent) {
      $('p-predict').textContent = loss === 0 ? `✓ 安全抵挡 (${atk})` : `⚠ 破防 -${loss} HP`;
      $('p-predict').style.color = loss === 0 ? '#82cfc1' : '#f18770';
      $('danger-vignette').classList.toggle('active', loss > 0);
    } else {
      $('p-predict').textContent = `来袭 ${atk} (${e.countdown}步)`;
      $('p-predict').style.color = '#bcb5ae';
      $('danger-vignette').classList.remove('active');
    }

    $('solen-btns').style.display = 'none';
    if (Run.charId === 'barton') $('p-passive').textContent = `重锤惯性：滑≥${Math.max(Run.activeRows, Run.activeCols) - 1}格+40% | 余盾+${Combat.bartonBonus}伤`;
    else if (Run.charId === 'vera') $('p-passive').textContent = `相位残影：交替生全息2 | 延后 ${Combat.veraAlt}/3`;
    else {
      $('p-passive').textContent = `等价烧瓶：销毁回2HP | 充能 ${Combat.solenCharge}/5`;
      $('solen-btns').style.display = 'flex';
      $('btn-solen-dbl').disabled = Combat.solenCharge < 5;
      $('btn-solen-inv').disabled = Combat.solenCharge < 5;
    }

    // Dock Scrolls
    const dock = $('dock-row'); dock.innerHTML = '';
    for (const sd of Data.SCROLL_DEFS) {
      const cnt = Run.scrolls[sd.id] || 0;
      const b = document.createElement('button');
      b.className = 'btn'; b.disabled = cnt <= 0; b.title = sd.tip;
      b.innerHTML = `<img class="btn-icon" src="${sd.icon}" alt=""><span>${sd.name}×${cnt}</span>`;
      b.onclick = () => activateScroll(sd.id);
      dock.appendChild(b);
    }
    if (hasRelic('alchemy_crucible')) {
      const cb = document.createElement('button');
      cb.className = 'btn'; cb.title = '【炼金坩埚】点击 ≥64 方块引爆 3× 伤害';
      cb.innerHTML = `<img class="btn-icon" src="${Data.getRelicIcon('alchemy_crucible')}" alt=""><span>坩埚</span>`;
      cb.onclick = () => enterTarget('crucible', '【炼金坩埚】点击 ≥64 方块立刻引爆');
      dock.appendChild(cb);
    }

    renderBoard(events || []);
  }

  function renderBoard(events) {
    const bg = $('grid-bg'); bg.innerHTML = '';
    const gCells = getGravityCells();
    const tMap = {};
    for (const tg of Combat.enemy.telegraphs) tMap[`${tg.cell.x},${tg.cell.y}`] = tg.kind;

    for (let r = 0; r < 5; r++) for (let c = 0; c < 5; c++) {
      const cell = document.createElement('div');
      cell.className = 'grid-cell';
      if (!isCellActive(r, c)) { cell.classList.add('locked'); cell.textContent = '锁'; }
      else {
        const terr = Run.terrainGrid[r][c];
        if (gCells.some(g => g.x === c && g.y === r)) { cell.classList.add('terr-gravity'); cell.textContent = '引力+30%'; }
        else if (terr === 'amp') { cell.classList.add('terr-amp'); cell.textContent = '增幅×1.4'; }
        else if (terr === 'shield') { cell.classList.add('terr-shield'); cell.textContent = '护盾+4'; }
        else if (terr === 'recycle') { cell.classList.add('terr-recycle'); cell.textContent = '回收格'; }
        if (tMap[`${c},${r}`]) { cell.classList.add('telegraph'); cell.textContent = tMap[`${c},${r}`] === 'FREEZE' ? '❄预警' : '⚠预警'; }
        if (Combat.targetMode) {
          cell.classList.add('targetable');
          cell.onclick = () => handleCellClick({ x: c, y: r });
        }
      }
      bg.appendChild(cell);
    }

    const layer = $('tile-layer'); layer.innerHTML = '';
    const lw = layer.clientWidth || 388;
    const cs = (lw - 6 * 4) / 5;
    const compact = Run.activeRows >= 5 || Run.activeCols >= 5;
    const motions = new Map(events.filter(e => e.type === 'TILE_MOVED').map(e => [e.tileId, e]));
    const mergedIds = new Map(events.filter(e => e.type === 'TILE_MERGED').map((e, i) => [e.tileId, i]));

    for (let r = 0; r < Run.activeRows; r++) for (let c = 0; c < Run.activeCols; c++) {
      const t = Combat.grid[r][c];
      if (!t) continue;
      const el = document.createElement('div');
      el.className = 'tile' + (compact ? ' compact' : '');
      el.style.width = cs + 'px'; el.style.height = cs + 'px';
      el.style.left = c * (cs + 6) + 'px'; el.style.top = r * (cs + 6) + 'px';

      if (t.isStone) el.classList.add('is-stone');
      else if (t.isBomb) el.classList.add('is-bomb');
      else if (t.val < 0) el.classList.add('is-void');
      else if (t.isAnvil) el.classList.add('is-anvil');
      else if (t.isAegis) el.classList.add('is-aegis');
      else if (t.isPrism) el.classList.add('is-prism');
      else if (t.isHolo) el.classList.add('is-holo');
      else {
        const av = Math.abs(t.val);
        if (av <= 4) el.classList.add(t.colorType === 'red' ? 'red-low' : 'blue-low');
        else el.classList.add(t.colorType === 'red' ? 'red-mid' : 'blue-mid');
        if (av >= 64) el.classList.add('tier-high');
      }
      if (t.frozenTurns > 0) el.classList.add('is-frozen');
      if (mergedIds.has(t.id)) {
        el.classList.add('pop-merge');
        el.style.animationDelay = Math.min(3, mergedIds.get(t.id)) * 45 + 'ms';
      }

      el.textContent = t.isStone ? '碎石' : (t.isPrism ? '★' : String(t.val));
      if (t.isCrit) el.innerHTML += '<span class="tile-badge-tl">2×</span>';
      else if (t.isAnvil) el.innerHTML += '<span class="tile-badge-tl">铁砧</span>';
      else if (t.isHolo) el.innerHTML += `<span class="tile-badge-tl">全息</span>`;
      if (t.frozenTurns > 0) el.innerHTML += `<span class="tile-badge-bot">❄撞${t.iceHp}</span>`;
      else if (t.isBomb) el.innerHTML += `<span class="tile-badge-bot">💣${t.bombTurns}步</span>`;
      else if (t.isFlask) el.innerHTML += `<span class="tile-badge-bot">🧪${t.flaskTurns}步</span>`;

      if (tMap[c + ',' + r]) el.classList.add('incoming-target');
      layer.appendChild(el);
      const move = motions.get(t.id);
      if (move && el.animate && !window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
        const dx = (move.from.x - c) * (cs + 6), dy = (move.from.y - r) * (cs + 6);
        el.animate([{ transform: 'translate(' + dx + 'px,' + dy + 'px)' }, { transform: 'none' }],
          { duration: 100, easing: 'ease-out' });
      }
    }
  }

  // --- Scrolls & Targeting ---
  function enterTarget(mode, msg) {
    Combat.targetMode = mode; Combat.swapFirst = null;
    $('target-msg').textContent = msg;
    $('target-banner').classList.add('active');
    $('board-shell').classList.add('targeting');
    renderBoard([]);
  }
  function cancelTarget() {
    Combat.targetMode = ''; Combat.swapFirst = null;
    $('target-banner').classList.remove('active');
    $('board-shell').classList.remove('targeting');
    renderBoard([]);
  }
  function activateScroll(id) {
    if (Combat.targetMode) return;
    if ((Run.scrolls[id] || 0) <= 0) return;
    if (id === 'hourglass') {
      Run.scrolls.hourglass--; Combat.enemy.countdown += 2; Combat.enemy.telegraphs = [];
      if (hasRelic('chrono_rebound')) { damageEnemy(14, true); Combat.shield += 10; }
      Audio.playUiClick(); Vfx.floatText('时停沙漏 +2步!', '#82cfc1', getEnemyCenter()); renderCombat();
    } else if (id === 'phase_unity') {
      Run.scrolls.phase_unity--; Combat.phaseUnity = true;
      Audio.playUiClick(); Vfx.floatText('相位合一: 下步双效!', '#eaca89', getPlayerShieldCenter()); renderCombat();
    } else if (id === 'hammer') enterTarget('hammer', '【碎石重锤】点击任意方块或障碍物销毁/破冰');
    else if (id === 'swap') enterTarget('swap1', '【量子换位】点击第 1 个要交换的格子');
  }

  function handleCellClick(cell) {
    const t = Combat.grid[cell.y][cell.x];
    if (Combat.targetMode === 'hammer') {
      if (!t) return;
      Run.scrolls.hammer--;
      if (t.frozenTurns > 0) { t.frozenTurns = 0; t.iceHp = 0; Audio.playIceShatter(); }
      else { const v = t.val, c = t.colorType; Combat.grid[cell.y][cell.x] = null; notifyTileDestroyed(v, cell, c, 1); Audio.playHit(); }
      cancelTarget(); renderCombat();
    } else if (Combat.targetMode === 'swap1') {
      Combat.swapFirst = cell; enterTarget('swap2', '【量子换位】点击第 2 个格子完成互换');
    } else if (Combat.targetMode === 'swap2') {
      if (cell.x === Combat.swapFirst.x && cell.y === Combat.swapFirst.y) return;
      Run.scrolls.swap--;
      const tmp = Combat.grid[Combat.swapFirst.y][Combat.swapFirst.x];
      Combat.grid[Combat.swapFirst.y][Combat.swapFirst.x] = Combat.grid[cell.y][cell.x];
      Combat.grid[cell.y][cell.x] = tmp;
      Audio.playUiClick(); cancelTarget(); renderCombat();
    } else if (Combat.targetMode === 'crucible') {
      if (!t || t.val < 64) return;
      const v = t.val, c = t.colorType; Combat.grid[cell.y][cell.x] = null;
      damageEnemy(v * 3, false); notifyTileDestroyed(v, cell, c, 1);
      Audio.playSupernova(); Vfx.shakeScreen(true); cancelTarget();
      if (!checkVictory()) renderCombat();
    } else if (Combat.targetMode === 'solen_dbl') {
      if (!t || !Sim.isPositiveRegular(t)) return;
      t.val *= 2; Combat.solenCharge = 0; Audio.playAnnihilate(); cancelTarget(); renderCombat();
    } else if (Combat.targetMode === 'solen_inv') {
      if (!t || !Sim.isPositiveRegular(t)) return;
      t.val = -t.val; t.colorType = 'void'; Combat.solenCharge = 0; Audio.playAnnihilate(); cancelTarget(); renderCombat();
    }
  }

  // --- Drag Preview & Input ---
  function battleHint() {
    if (Combat.enemy.data.id === 'void_bomber') {
      const fuses = Combat.grid.flat().filter(t => t && t.isBomb).map(t => t.bombTurns);
      return fuses.length ? '最近引信剩 ' + Math.min(...fuses) + ' 步 · 用普通 4 拆弹，反击 32 真伤' : '留一个 4 撞炸弹 4 · 拆除造成 32 真伤';
    }
    if (Combat.enemy.data.id === 'frost_sentry') return Combat.turnCount === 0 ? '左右拖动试试：后方红块撞出攻击，青块撞出护盾' : '撞冰或在冰旁合并可破冰 · 拖动预览，松手行动';
    return '拖动预览攻防 · 方向键 / WASD 直接滑动';
  }

  function drawPreview(pdata) {
    const cvs = $('preview-canvas');
    const shell = $('board-shell');
    const dpr = Math.min(window.devicePixelRatio || 1, 2.5);
    const w = shell.clientWidth, h = shell.clientHeight;
    if (cvs.width !== Math.floor(w * dpr)) { cvs.width = Math.floor(w * dpr); cvs.height = Math.floor(h * dpr); }
    const ctx = cvs.getContext('2d');
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.clearRect(0, 0, w, h);

    const cap = $('preview-capsule');
    if (pdata.blocked) {
      cap.textContent = '🔒 该方向已被 Boss 封锁！'; cap.style.borderColor = '#f18770'; cap.style.color = '#FCA5A5'; return;
    }
    if (!pdata.valid) {
      cap.textContent = battleHint(); cap.style.borderColor = 'rgba(148,163,184,0.28)'; cap.style.color = '#bcb5ae'; return;
    }

    const layer = $('tile-layer');
    const inset = layer.offsetLeft;
    const cs = (layer.clientWidth - 24) / 5;
    const centerOf = (pt) => ({ x: inset + pt.x * (cs + 6) + cs * 0.5, y: layer.offsetTop + pt.y * (cs + 6) + cs * 0.5 });

    for (const m of pdata.merges) {
      const p0 = centerOf(m.fromB), p1 = centerOf(m.cell);
      const col = m.hasAegis ? '#eaca89' : (m.outputColor === 'red' ? '#f18770' : '#82cfc1');
      ctx.save();
      ctx.strokeStyle = col; ctx.lineWidth = 3.5; ctx.shadowColor = col; ctx.shadowBlur = 10;
      ctx.beginPath(); ctx.moveTo(p0.x, p0.y); ctx.lineTo(p1.x, p1.y); ctx.stroke();
      ctx.fillStyle = col; ctx.beginPath(); ctx.arc(p1.x, p1.y, 7, 0, Math.PI * 2); ctx.fill();
      if (m.bombDefused) {
        ctx.fillStyle = '#ffe3a5'; ctx.font = 'bold 12px sans-serif'; ctx.textAlign = 'center';
        ctx.fillText('拆弹', p1.x, p1.y + 18);
      }
      if (m.isPureColor) {
        ctx.fillStyle = '#eaca89'; ctx.font = 'bold 11px sans-serif'; ctx.textAlign = 'center';
        ctx.fillText('★+20%', p1.x, p1.y - 12);
      }
      ctx.restore();
    }

    const parts = [];
    const defused = pdata.merges.filter(m => m.bombDefused).length;
    if (defused) parts.push("拆弹 +" + (32 * defused) + " 真伤");
    if (pdata.out.damage > 0) {
      const raw = pdata.out.damage, e = Combat.enemy;
      parts.push(e.filterMode ? '合并攻 ' + raw + ' → 滤后 ' + filterHit(raw) : '⚔ 伤害 ' + raw);
      if (e.filterMode && filterHit(raw) >= e.hp - Math.floor(e.maxHp * e.data.phaseLock)) parts.push('触达半血 · 裂镜');
    }
    if (pdata.out.shield > 0) parts.push(`🛡 护盾 +${pdata.out.shield}`);
    if (pdata.out.pureCount > 0) parts.push(`★纯色×${pdata.out.pureCount}`);
    if (pdata.supernovas.length) parts.push('☀ 触发超新星!');
    const enemySurvives = pdata.out.damage + defused * 32 < Combat.enemy.hp;
    if (enemySurvives && pdata.blastDamage) parts.push('引爆 −' + pdata.blastDamage + ' HP');
    if (enemySurvives && Combat.enemy.countdown === 1 && Combat.enemy.data.act === 1) {
      const missing = Math.max(0, getProjectedAtk() - Combat.shield - pdata.out.shield);
      parts.push(missing ? '迎击缺盾 ' + missing : '盾可挡本击');
    }
    cap.textContent = parts.length ? parts.join('   ') : '仅位移（无合并）';
    cap.style.borderColor = pdata.supernovas.length ? '#eaca89' : (pdata.out.damage >= pdata.out.shield && pdata.out.damage > 0 ? '#f18770' : '#82cfc1');
    cap.style.color = '#FFFFFF';
  }

  function bindInputs() {
    const shell = $('board-shell');
    let dragging = false, sx = 0, sy = 0, prevDir = '';

    shell.addEventListener('pointerdown', (ev) => {
      Audio.unlock();
      if (Combat.targetMode || Combat.busy || isModalOpen()) return;
      dragging = true; sx = ev.clientX; sy = ev.clientY; prevDir = '';
      shell.setPointerCapture(ev.pointerId);
    });
    shell.addEventListener('pointermove', (ev) => {
      if (!dragging || Combat.targetMode) return;
      const dx = ev.clientX - sx, dy = ev.clientY - sy, dist = Math.hypot(dx, dy);
      if (dist < 12) { if (prevDir) { prevDir = ''; drawPreview({ valid: false }); } return; }
      if (dist >= 18) {
        const dir = Math.abs(dx) >= Math.abs(dy) ? (dx > 0 ? 'right' : 'left') : (dy > 0 ? 'down' : 'up');
        if (dir !== prevDir) { prevDir = dir; drawPreview(previewSlide(dir)); }
      }
    });
    const endDrag = () => {
      if (!dragging) return;
      const dir = prevDir; dragging = false; prevDir = ''; drawPreview({ valid: false });
      if (dir) executeTurn(dir);
    };
    shell.addEventListener('pointerup', endDrag);
    shell.addEventListener('pointercancel', () => { dragging = false; prevDir = ''; drawPreview({ valid: false }); });

    window.addEventListener('keydown', (ev) => {
      Audio.unlock();
      if (!$('screen-combat').classList.contains('active') || Combat.targetMode || Combat.busy || isModalOpen()) return;
      const map = { ArrowLeft: 'left', a: 'left', A: 'left', ArrowRight: 'right', d: 'right', D: 'right', ArrowUp: 'up', w: 'up', W: 'up', ArrowDown: 'down', s: 'down', S: 'down' };
      if (map[ev.key]) { ev.preventDefault(); executeTurn(map[ev.key]); }
    });
  }

  // --- Reward / Event / Shop / Ending ---
  function openRewardModal(goldGained) {
    $('rw-summary').textContent = `获得赏金 +${goldGained} G（当前：${Run.gold} G） | HP：${Run.hp} / ${Run.maxHp}`;
    $('rw-carry').textContent = Run.carryTiles.length ? ('半衰继承：' + Run.carryTiles.map(t => `[${t.colorType === 'red' ? '红' : '青'} ${t.val}]`).join(' ')) : '无高阶方块留存';
    const box = $('rw-choices'); box.innerHTML = '';
    const pool = Data.COMMON_RELICS.concat(Data.CLASS_RELICS[Run.charId] || []).filter(r => !hasRelic(r.id)).sort(() => Math.random() - 0.5).slice(0, 3);
    for (const r of pool) {
      const card = document.createElement('div'); card.className = 'panel reward-card';
      card.style.borderColor = r.rarity === 'rare' ? '#eaca89' : '#82cfc1';
      card.innerHTML = `
        <img class="reward-icon" style="border-color:${r.rarity === 'rare' ? '#eaca89' : '#82cfc1'}" src="${Data.getRelicIcon(r.id)}" alt="">
        <div style="flex:1;min-width:0;">
          <div style="font-weight:800;font-size:14px;color:${r.rarity === 'rare' ? '#eaca89' : '#82cfc1'}">${r.name} [${r.rarity === 'rare' ? '稀有' : '普通'}]</div>
          <div style="font-size:11.5px;color:#CBD5E1;margin:3px 0;">${r.desc}</div>
          <button class="btn btn-sm btn-primary">装配此遗物</button>
        </div>
      `;
      card.querySelector('button').onclick = () => { Audio.playUiClick(); Run.relics.push(r.id); $('reward-modal').classList.remove('active'); Run.nodeIndex++; enterCurrentNode(); };
      box.appendChild(card);
    }
    $('reward-modal').classList.add('active');
  }

  function expandMatrix(axis) {
    const key = axis === 'row' ? 'activeRows' : 'activeCols';
    if (Run[key] >= 5) return;
    Run[key]++;
    Run.expansionCount++;
    if (!Run.supernovaOverride && Run.activeRows === 5 && Run.activeCols === 5) {
      Run.supernovaThreshold = 512;
      Run.supernovaMult = 1.8;
    }
  }

  function renderEvent(chooseMatrix = false) {
    $('ev-prompt').textContent = chooseMatrix ? '进入双生镜魔前，选择矩阵形状' : '奇点钟有两道刻度。先选钟的馈赠，再决定棋盘形状。';
    $('ev-status').textContent = `HP ${Run.hp}/${Run.maxHp} | 💰 ${Run.gold} G | 超新星阈值 ${Run.supernovaThreshold}`;
    const box = $('ev-choices'); box.innerHTML = '';
    const opts = chooseMatrix ? [
      { t: '横向扩列 · 4 行 × 5 列', d: '免费增加一列，左右滑动有更长的助跑距离。', c: '#82cfc1', fn: () => expandMatrix('column') },
      { t: '纵向扩行 · 5 行 × 4 列', d: '免费增加一行，上下滑动有更长的助跑距离。', c: '#82cfc1', fn: () => expandMatrix('row') },
      { t: '保持紧凑 · 4 行 × 4 列', d: '立即回复 18 HP，稍后仍可在黑市扩盘。', c: '#9ac998', fn: () => { Run.hp = Math.min(Run.maxHp, Run.hp + 18); } }
    ] : [
      { t: '【压缩奇点钟】超新星阈值降至 128（基础威力 85%）', d: '高频引爆超新星与清障。', c: '#82cfc1', fn: () => { Run.supernovaOverride = true; Run.supernovaThreshold = 128; Run.supernovaMult = 0.85; } },
      { t: '【延展奇点钟】回满 HP，超新星阈值升至 512（2.0×威力）', d: '蓄力终局核爆秒杀 Boss。', c: '#eaca89', fn: () => { Run.supernovaOverride = true; Run.supernovaThreshold = 512; Run.supernovaMult = 2.0; Run.hp = Run.maxHp; } },
      { t: '【嵌入贪婪磁芯】扣 12 HP，(1,1) 嵌入增幅格并获 +55 G', d: '为黑市 5×5 扩容攒足资金。', c: '#f18770', fn: () => { Run.hp = Math.max(1, Run.hp - 12); Run.terrainGrid[1][1] = 'amp'; Run.gold += 55; } },
      { t: '【稳妥离开】获得 1 张「时停沙漏」卷轴与 +35 G', d: '稳健备战双生镜魔。', c: '#9ac998', fn: () => { Run.scrolls.hourglass++; Run.gold += 35; } }
    ];
    for (const o of opts) {
      const card = document.createElement('div'); card.className = 'panel choice-card'; card.style.borderColor = o.c;
      card.innerHTML = `<div style="font-size:13px;font-weight:800;color:${o.c}">${o.t}</div><div style="font-size:11px;color:#bcb5ae">${o.d}</div><button class="btn btn-sm">选择此项</button>`;
      card.querySelector('button').onclick = () => {
        Audio.playUiClick();
        o.fn();
        if (chooseMatrix) { Run.nodeIndex++; enterCurrentNode(); }
        else renderEvent(true);
      };
      box.appendChild(card);
    }
  }

  let shopBrush = 'amp';
  let shopRelics = [];
  function openShop() {
    shopRelics = Data.COMMON_RELICS.filter(r => !hasRelic(r.id)).sort(() => Math.random() - 0.5).slice(0, 3).map((r, i) => Object.assign({}, r, { salePrice: i === 0 ? Math.round(r.price * 0.6) : r.price, sold: false }));
    renderShop();
  }
  function renderShop() {
    const rp = Math.round(Run.redRatio * 100);
    $('shop-head').textContent = `💰 ${Run.gold} G | HP ${Run.hp}/${Run.maxHp} | 矩阵 ${Run.activeRows}×${Run.activeCols} | 超新星 ${Run.supernovaThreshold} | 红${rp}%/青${100 - rp}%`;
    const body = $('shop-body'); body.innerHTML = '';

    const expCost = Run.expansionCount === 0 ? 90 : 110;
    const ratioCost = 55 + Run.ratioTuneCount * 25;
    const calCost = 65 + Run.spawnCalCount * 30;
    const repCost = 50 + Run.repairCount * 25;
    const terrCost = 80 + Run.terrainBuyCount * 35;
    const healAmt = Math.round(Run.maxHp * 0.30);

    // 1. Expansion
    const s1 = document.createElement('div'); s1.className = 'panel shop-sec'; s1.style.borderColor = '#82cfc1';
    s1.innerHTML = `<div style="font-size:12px;font-weight:800;color:#82cfc1">【v2.1 维度扩容】逐轴解锁 5×5 母盘（空格≥10 双刷）</div>
      <div class="shop-grid-2">
        <button id="sh-ec" class="btn btn-sm" ${Run.activeCols >= 5 || Run.gold < expCost ? 'disabled' : ''}>${Run.activeCols >= 5 ? '列已满(5)' : `横向 +1 列 (${expCost}G)`}</button>
        <button id="sh-er" class="btn btn-sm" ${Run.activeRows >= 5 || Run.gold < expCost ? 'disabled' : ''}>${Run.activeRows >= 5 ? '行已满(5)' : `纵向 +1 行 (${expCost}G)`}</button>
      </div>`;
    body.appendChild(s1);
    s1.querySelector('#sh-ec').onclick = () => { Run.gold -= expCost; expandMatrix('column'); Audio.playSupernova(); renderShop(); };
    s1.querySelector('#sh-er').onclick = () => { Run.gold -= expCost; expandMatrix('row'); Audio.playSupernova(); renderShop(); };

    // 2. Tune & Repair
    const s2 = document.createElement('div'); s2.className = 'panel shop-sec'; s2.style.borderColor = '#f18770';
    s2.innerHTML = `<div style="font-size:12px;font-weight:800;color:#f18770">【牌库调谐与战备】</div>
      <div class="shop-grid-2">
        <button id="sh-tr" class="btn btn-sm" ${Run.gold < ratioCost || Run.redRatio >= 0.79 ? 'disabled' : ''}>红攻+15% (${ratioCost}G)</button>
        <button id="sh-tb" class="btn btn-sm" ${Run.gold < ratioCost || Run.redRatio <= 0.21 ? 'disabled' : ''}>青盾+15% (${ratioCost}G)</button>
        <button id="sh-cal" class="btn btn-sm" ${Run.gold < calCost ? 'disabled' : ''}>4刷出率+12% (${calCost}G)</button>
        <button id="sh-rep" class="btn btn-sm" ${Run.gold < repCost || Run.hp >= Run.maxHp ? 'disabled' : ''}>维修+${healAmt}HP (${repCost}G)</button>
      </div>`;
    body.appendChild(s2);
    s2.querySelector('#sh-tr').onclick = () => { Run.gold -= ratioCost; Run.redRatio = Math.min(0.8, Run.redRatio + 0.15); Run.ratioTuneCount++; Audio.playShopBuy(); renderShop(); };
    s2.querySelector('#sh-tb').onclick = () => { Run.gold -= ratioCost; Run.redRatio = Math.max(0.2, Run.redRatio - 0.15); Run.ratioTuneCount++; Audio.playShopBuy(); renderShop(); };
    s2.querySelector('#sh-cal').onclick = () => { Run.gold -= calCost; Run.highSpawnBonus = Math.min(0.4, Run.highSpawnBonus + 0.12); Run.spawnCalCount++; Audio.playShopBuy(); renderShop(); };
    s2.querySelector('#sh-rep').onclick = () => { Run.gold -= repCost; Run.hp = Math.min(Run.maxHp, Run.hp + healAmt); Run.repairCount++; Audio.playShield(); renderShop(); };

    // 3. Interactive Terrain Grid
    const s3 = document.createElement('div'); s3.className = 'panel shop-sec'; s3.style.borderColor = '#eaca89';
    s3.innerHTML = `<div style="font-size:12px;font-weight:800;color:#eaca89">【交互式棋盘改造】(${terrCost}G/格)</div>
      <div style="display:flex;gap:5px;">
        <button class="btn btn-sm ${shopBrush === 'amp' ? 'btn-primary' : ''}" data-b="amp" style="flex:1">增幅×1.4</button>
        <button class="btn btn-sm ${shopBrush === 'shield' ? 'btn-primary' : ''}" data-b="shield" style="flex:1">护盾+4</button>
        <button class="btn btn-sm ${shopBrush === 'recycle' ? 'btn-primary' : ''}" data-b="recycle" style="flex:1">回收格</button>
      </div>
      <div class="terr-grid-5"></div>`;
    s3.querySelectorAll('[data-b]').forEach(b => { b.onclick = () => { shopBrush = b.dataset.b; Audio.playUiClick(); renderShop(); }; });
    const tg = s3.querySelector('.terr-grid-5');
    for (let r = 0; r < 5; r++) for (let c = 0; c < 5; c++) {
      const tb = document.createElement('button'); tb.className = 'btn terr-btn';
      const cur = Run.terrainGrid[r][c];
      if (!isCellActive(r, c)) { tb.textContent = '锁'; tb.disabled = true; }
      else {
        tb.textContent = cur === 'amp' ? '增幅' : (cur === 'shield' ? '护盾' : (cur === 'recycle' ? '回收' : `${r},${c}`));
        tb.disabled = Run.gold < terrCost;
        tb.onclick = () => { Run.gold -= terrCost; Run.terrainBuyCount++; Run.terrainGrid[r][c] = shopBrush; Audio.playShopBuy(); renderShop(); };
      }
      tg.appendChild(tb);
    }
    body.appendChild(s3);

    // 4. Relics & Scrolls
    const s4 = document.createElement('div'); s4.className = 'panel shop-sec'; s4.style.borderColor = '#c39ac9';
    s4.innerHTML = '<div style="font-size:12px;font-weight:800;color:#c39ac9">【遗物与卷轴货架】</div>';
    for (const item of shopRelics) {
      const row = document.createElement('div'); row.style.cssText = 'display:flex;align-items:center;gap:8px;';
      row.innerHTML = `<img style="width:36px;height:36px;border-radius:7px;border:1px solid #c39ac9;background:#19191e;padding:2px" src="${Data.getRelicIcon(item.id)}" alt="">
        <div style="flex:1;font-size:11.5px;"><strong>${item.name}</strong>：${item.desc}</div>
        <button class="btn btn-sm" ${item.sold || Run.gold < item.salePrice ? 'disabled' : ''}>${item.sold ? '已购' : item.salePrice + 'G'}</button>`;
      row.querySelector('button').onclick = () => { Run.gold -= item.salePrice; item.sold = true; Run.relics.push(item.id); Audio.playShopBuy(); renderShop(); };
      s4.appendChild(row);
    }
    const scrRow = document.createElement('div'); scrRow.style.cssText = 'display:flex;gap:5px;margin-top:4px;';
    for (const sd of Data.SCROLL_DEFS) {
      const sb = document.createElement('button'); sb.className = 'btn btn-sm'; sb.style.flex = '1';
      sb.disabled = Run.gold < sd.cost;
      sb.innerHTML = `<img style="width:16px;height:16px" src="${sd.icon}" alt=""><span>${sd.name} ${sd.cost}G</span>`;
      sb.onclick = () => { Run.gold -= sd.cost; Run.scrolls[sd.id] = (Run.scrolls[sd.id] || 0) + 1; Audio.playShopBuy(); renderShop(); };
      scrRow.appendChild(sb);
    }
    s4.appendChild(scrRow);
    body.appendChild(s4);
  }

  function showEnding(victory) {
    Audio.playBgm('lobby');
    $('end-title').textContent = victory ? '✦ 奇点矩阵 · 垂直切片通关！' : '✕ 矩阵崩溃 · 潜入失败';
    $('end-title').style.color = victory ? '#eaca89' : '#f18770';
    $('end-desc').textContent = victory
      ? `恭喜击败终极 Boss「奇点主宰·重力畸变体」！\n最终矩阵：${Run.activeRows}×${Run.activeCols} | 遗物：${Run.relics.length} 件 | 剩余 HP：${Run.hp}/${Run.maxHp}`
      : `你在节点 ${Run.nodeIndex + 1} / 6 倒下了。调整红青攻防撞击节奏，善用卷轴与 5×5 扩容再试一次！`;
    $('end-modal').classList.add('active');
  }

  document.addEventListener('DOMContentLoaded', () => {
    Vfx.init($('vfx-canvas'));
    initCharacterSelect();
    new ResizeObserver(() => {
      if ($('screen-combat').classList.contains('active') && Combat.enemy.data) renderBoard([]);
    }).observe($('tile-layer'));
    bindInputs();
    syncAudioButtons();

    document.querySelectorAll('.js-bgm-btn').forEach(b => { b.onclick = () => { Audio.unlock(); Audio.toggleBgm(); syncAudioButtons(); }; });
    document.querySelectorAll('.js-sfx-btn').forEach(b => { b.onclick = () => { Audio.unlock(); Audio.toggleSfx(); syncAudioButtons(); }; });
    $('btn-restart').onclick = () => { Audio.playUiClick(); $('danger-vignette').classList.remove('active'); showScreen('select'); };
    $('btn-cancel-target').onclick = cancelTarget;
    $('btn-solen-dbl').onclick = () => enterTarget('solen_dbl', '【等价烧瓶】点击任意正数方块使其翻倍');
    $('btn-solen-inv').onclick = () => enterTarget('solen_inv', '【等价烧瓶】点击任意正数方块翻转为反物质负块');
    $('btn-rw-skip').onclick = () => { Audio.playUiClick(); Run.hp = Math.min(Run.maxHp, Run.hp + 18); $('reward-modal').classList.remove('active'); Run.nodeIndex++; enterCurrentNode(); };
    $('btn-shop-done').onclick = () => { Audio.playUiClick(); Run.nodeIndex++; enterCurrentNode(); };
    $('btn-end-restart').onclick = () => { Audio.playUiClick(); $('end-modal').classList.remove('active'); showScreen('select'); };

    showScreen('select');
  });
})(window);
