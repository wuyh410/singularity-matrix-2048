(function (root) {
  'use strict';
  root.SM = root.SM || {};

  const MAX_SIZE = 5;
  let _nextId = 1;

  function nextTileId() {
    return _nextId++;
  }

  function createEmptyGrid() {
    const g = [];
    for (let r = 0; r < MAX_SIZE; r++) {
      g.push([null, null, null, null, null]);
    }
    return g;
  }

  function cloneTile(t) {
    if (!t) return null;
    return Object.assign({}, t);
  }

  function cloneGrid(grid) {
    const g = createEmptyGrid();
    for (let r = 0; r < MAX_SIZE; r++) {
      for (let c = 0; c < MAX_SIZE; c++) {
        if (grid[r][c]) g[r][c] = cloneTile(grid[r][c]);
      }
    }
    return g;
  }

  function makeTile(val, colorType) {
    return {
      id: nextTileId(),
      val: val,
      colorType: colorType || 'red', // 'red' | 'blue' | 'neutral' | 'void'
      isAegis: false,
      isAnvil: false,
      isPrism: false,
      isHolo: false,
      holoTurns: 0,
      isFlask: false,
      flaskTurns: 0,
      isCrit: false,
      frozenTurns: 0,
      iceHp: 0,
      isBomb: false,
      bombTurns: 0,
      isStone: false,
      gravityTurns: 0
    };
  }

  function isPositiveRegular(t) {
    return t && t.val > 0 && !t.isBomb && !t.isStone;
  }

  function canMerge(target, impactor) {
    if (!target || !impactor) return false;
    if (target.frozenTurns > 0 || impactor.frozenTurns > 0) return false;
    if (target.isStone || impactor.isStone || target.isAnvil || impactor.isAnvil) return false;
    if (target.isBomb && impactor.isBomb) return false;
    if (target.isPrism && !impactor.isBomb && impactor.val > 0 && impactor.val <= 32) return true;
    if (impactor.isPrism && !target.isBomb && target.val > 0 && target.val <= 32) return true;
    return target.val === impactor.val && target.val > 0;
  }

  function canAnnihilate(a, b) {
    if (!a || !b) return false;
    if (a.frozenTurns > 0 || b.frozenTurns > 0) return false;
    if (a.isStone || b.isStone || a.isBomb || b.isBomb || a.isAnvil || b.isAnvil) return false;
    return (a.val < 0 && b.val === -a.val) || (b.val < 0 && a.val === -b.val);
  }

  function coord(dir, line, pos, activeRows, activeCols) {
    if (dir === 'left') return { x: pos, y: line };
    if (dir === 'right') return { x: activeCols - 1 - pos, y: line };
    if (dir === 'up') return { x: line, y: pos };
    return { x: line, y: activeRows - 1 - pos };
  }

  function resolveImpactAffinity(target, impactor) {
    let outputColor = 'red';
    if (impactor.colorType === 'red' || impactor.colorType === 'blue') {
      outputColor = impactor.colorType;
    } else if (target.colorType === 'red' || target.colorType === 'blue') {
      outputColor = target.colorType;
    }
    const bothColored = (impactor.colorType === 'red' || impactor.colorType === 'blue') &&
                        (target.colorType === 'red' || target.colorType === 'blue');
    const hasWildPure = impactor.isHolo || target.isHolo || impactor.isPrism || target.isPrism;
    const isPureColor = hasWildPure || (bothColored && impactor.colorType === target.colorType);
    const isCrossOverride = bothColored && impactor.colorType !== target.colorType && !hasWildPure;
    return { outputColor, isPureColor, isCrossOverride };
  }

  function simulateSlide(grid, dir, options) {
    options = options || {};
    const activeRows = options.activeRows || 4;
    const activeCols = options.activeCols || 4;
    const supernovaThreshold = options.supernovaThreshold || 256;
    const hasSpatialWarper = !!options.hasSpatialWarper;
    const dryRun = !!options.dryRun;
    const terrainGrid = options.terrainGrid || null;

    const srcGrid = dryRun ? cloneGrid(grid) : grid;
    const newGrid = createEmptyGrid();
    const events = [];
    const merges = [];
    const annihilations = [];
    const iceCracks = [];
    const anvilShocks = [];
    const supernovas = [];
    let moved = false;

    const lines = (dir === 'left' || dir === 'right') ? activeRows : activeCols;
    const llen = (dir === 'left' || dir === 'right') ? activeCols : activeRows;

    for (let line = 0; line < lines; line++) {
      const staticPositions = [];
      for (let p = 0; p < llen; p++) {
        const pt = coord(dir, line, p, activeRows, activeCols);
        const t = srcGrid[pt.y][pt.x];
        if (t && (t.frozenTurns > 0 || t.isAnvil)) {
          staticPositions.push(p);
          newGrid[pt.y][pt.x] = t;
        }
      }

      const bounds = [-1].concat(staticPositions).concat([llen]);
      let lineMergedEndpoints = false;

      for (let bIdx = 0; bIdx < bounds.length - 1; bIdx++) {
        const segStart = bounds[bIdx] + 1;
        const segEnd = bounds[bIdx + 1] - 1;
        if (segStart > segEnd) continue;

        const items = [];
        for (let p = segStart; p <= segEnd; p++) {
          const pt = coord(dir, line, p, activeRows, activeCols);
          if (srcGrid[pt.y][pt.x]) {
            items.push({ tile: srcGrid[pt.y][pt.x], origPos: p, origPt: pt });
          }
        }

        const wallPos = bounds[bIdx];
        let startIdx = 0;

        if (wallPos >= 0 && items.length > 0) {
          const wpt = coord(dir, line, wallPos, activeRows, activeCols);
          const wallTile = newGrid[wpt.y][wpt.x];
          if (wallTile && wallTile.frozenTurns > 0) {
            iceCracks.push(wpt);
          } else if (wallTile && wallTile.isAnvil) {
            const firstItem = items[0];
            const impTile = firstItem.tile;
            if (impTile.val === wallTile.val && isPositiveRegular(impTile)) {
              const aff = resolveImpactAffinity(wallTile, impTile);
              const newVal = wallTile.val * 2;
              wallTile.val = newVal;
              wallTile.colorType = aff.outputColor;
              moved = true;
              const dist = Math.abs(firstItem.origPos - wallPos);
              const mInfo = {
                val: newVal, cell: wpt, fromA: wpt, fromB: firstItem.origPt, dist,
                outputColor: aff.outputColor, isPureColor: aff.isPureColor, isCrossOverride: aff.isCrossOverride,
                critUsed: !!(impTile.isCrit || wallTile.isCrit), bombDefused: false,
                hasAegis: !!impTile.isAegis, hasFlask: !!impTile.isFlask, hasPrism: !!impTile.isPrism, isWarpCrit: false
              };
              wallTile.isCrit = false;
              merges.push(mInfo);
              anvilShocks.push(wpt);
              events.push({
                type: 'TILE_MERGED', fromA: wpt, fromB: firstItem.origPt, to: wpt,
                val: newVal, outputColor: aff.outputColor, isPureColor: aff.isPureColor, tileId: wallTile.id
              });
              if (Math.abs(newVal) >= supernovaThreshold) {
                supernovas.push({ cell: wpt, colorType: aff.outputColor, val: newVal });
              }
              startIdx = 1;
            }
          }
        }

        let writePos = segStart;
        let i = startIdx;
        while (i < items.length) {
          const cur = items[i];
          const curT = cur.tile;
          const hasNext = (i + 1) < items.length;
          const nextItem = hasNext ? items[i + 1] : null;
          const nextT = nextItem ? nextItem.tile : null;

          if (hasNext && canMerge(curT, nextT)) {
            const dest = coord(dir, line, writePos, activeRows, activeCols);
            const dist = Math.max(Math.abs(cur.origPos - writePos), Math.abs(nextItem.origPos - writePos));
            let newVal = 4;
            if (curT.isPrism && nextT.isPrism) newVal = 4;
            else if (curT.isPrism) newVal = nextT.val * 2;
            else newVal = curT.val * 2;

            const aff = resolveImpactAffinity(curT, nextT);
            const merged = makeTile(newVal, aff.outputColor);
            if (dryRun) merged.id = curT.id;
            merged.isFlask = !!(curT.isFlask || nextT.isFlask);
            merged.flaskTurns = merged.isFlask ? 3 : 0;

            newGrid[dest.y][dest.x] = merged;
            moved = true;
            if (writePos === 0 || writePos === llen - 1) lineMergedEndpoints = true;

            const mInfo = {
              val: newVal, cell: dest, fromA: cur.origPt, fromB: nextItem.origPt, dist,
              outputColor: aff.outputColor, isPureColor: aff.isPureColor, isCrossOverride: aff.isCrossOverride,
              critUsed: !!(curT.isCrit || nextT.isCrit),
              bombDefused: !!(curT.isBomb || nextT.isBomb),
              hasAegis: !!(curT.isAegis || nextT.isAegis),
              hasFlask: merged.isFlask,
              hasPrism: !!(curT.isPrism || nextT.isPrism),
              isWarpCrit: false
            };
            merges.push(mInfo);
            events.push({
              type: 'TILE_MERGED', fromA: cur.origPt, fromB: nextItem.origPt, to: dest,
              val: newVal, outputColor: aff.outputColor, isPureColor: aff.isPureColor, tileId: merged.id
            });
            if (Math.abs(newVal) >= supernovaThreshold) {
              supernovas.push({ cell: dest, colorType: aff.outputColor, val: newVal });
            }
            writePos += 1;
            i += 2;
          } else if (hasNext && canAnnihilate(curT, nextT)) {
            const dest = coord(dir, line, writePos, activeRows, activeCols);
            moved = true;
            const absV = Math.abs(curT.val);
            annihilations.push({ absVal: absV, cell: dest, fromA: cur.origPt, fromB: nextItem.origPt });
            events.push({ type: 'ANNIHILATE', cell: dest, fromA: cur.origPt, fromB: nextItem.origPt, absVal: absV });
            i += 2;
          } else {
            let targetPos = writePos;
            if (terrainGrid) {
              for (let scanP = cur.origPos - 1; scanP >= writePos; scanP--) {
                const spt = coord(dir, line, scanP, activeRows, activeCols);
                if (terrainGrid[spt.y][spt.x] === 'slime') {
                  targetPos = scanP;
                  break;
                }
              }
            }
            const dest = coord(dir, line, targetPos, activeRows, activeCols);
            if (targetPos !== cur.origPos) {
              moved = true;
              events.push({ type: 'TILE_MOVED', tileId: curT.id, from: cur.origPt, to: dest });
            }
            newGrid[dest.y][dest.x] = curT;
            writePos = targetPos + 1;
            i += 1;
          }
        }
      }

      if (hasSpatialWarper && staticPositions.length === 0 && !lineMergedEndpoints && llen >= 3) {
        const ptHead = coord(dir, line, 0, activeRows, activeCols);
        const ptTail = coord(dir, line, llen - 1, activeRows, activeCols);
        const headT = newGrid[ptHead.y][ptHead.x];
        const tailT = newGrid[ptTail.y][ptTail.x];
        if (headT && tailT && canMerge(headT, tailT)) {
          const aff = resolveImpactAffinity(headT, tailT);
          const newVal = headT.val * 2;
          const merged = makeTile(newVal, aff.outputColor);
          if (dryRun) merged.id = headT.id;
          newGrid[ptHead.y][ptHead.x] = merged;
          newGrid[ptTail.y][ptTail.x] = null;
          moved = true;
          merges.push({
            val: newVal, cell: ptHead, fromA: ptHead, fromB: ptTail, dist: llen - 1,
            outputColor: aff.outputColor, isPureColor: aff.isPureColor, isCrossOverride: aff.isCrossOverride,
            critUsed: true, bombDefused: !!(headT.isBomb || tailT.isBomb),
            hasAegis: !!(headT.isAegis || tailT.isAegis), hasFlask: !!(headT.isFlask || tailT.isFlask),
            hasPrism: !!(headT.isPrism || tailT.isPrism), isWarpCrit: true
          });
          events.push({
            type: 'TILE_MERGED', fromA: ptHead, fromB: ptTail, to: ptHead,
            val: newVal, outputColor: aff.outputColor, isPureColor: aff.isPureColor, tileId: merged.id
          });
          if (Math.abs(newVal) >= supernovaThreshold) {
            supernovas.push({ cell: ptHead, colorType: aff.outputColor, val: newVal });
          }
        }
      }
    }

    return {
      moved: moved || iceCracks.length > 0,
      grid: newGrid,
      merges,
      annihilations,
      iceCracks,
      anvilShocks,
      supernovas,
      events
    };
  }

  function getEmptyCells(grid, activeRows, activeCols) {
    const empties = [];
    for (let r = 0; r < activeRows; r++) {
      for (let c = 0; c < activeCols; c++) {
        if (!grid[r][c]) empties.push({ x: c, y: r });
      }
    }
    return empties;
  }

  function spawnTilesAdaptive(grid, activeRows, activeCols, redRatio, highSpawnBonus, charId, act, forceDouble) {
    const empties = getEmptyCells(grid, activeRows, activeCols);
    if (empties.length === 0) return [];
    const spawnCount = Math.min(empties.length, (empties.length >= 10 || forceDouble) ? 2 : 1);
    const colors = [];
    if (spawnCount === 2) {
      colors.push('red', 'blue');
      if (Math.random() < 0.5) colors.reverse();
    } else {
      colors.push(Math.random() < redRatio ? 'red' : 'blue');
    }

    const baseFour = act === 1 ? 0.10 : (act === 2 ? 0.30 : 0.45);
    const fourChance = Math.max(0, Math.min(0.85, baseFour + (highSpawnBonus || 0)));
    const spawned = [];

    for (let idx = 0; idx < spawnCount; idx++) {
      const pick = Math.floor(Math.random() * empties.length);
      const cell = empties.splice(pick, 1)[0];
      const val = Math.random() < fourChance ? 4 : 2;
      const t = makeTile(val, colors[idx]);
      const spRoll = Math.random();
      if (charId === 'barton' && spRoll < 0.12) {
        t.isAegis = true;
        t.colorType = 'neutral';
      } else if (charId === 'vera' && spRoll < 0.11) {
        t.isPrism = true;
        t.colorType = 'neutral';
      } else if (charId === 'solen' && spRoll < 0.13) {
        t.isFlask = true;
        t.flaskTurns = 3;
      }
      grid[cell.y][cell.x] = t;
      spawned.push({ cell, tile: t });
    }
    return spawned;
  }

  function rotate90CW(grid, terrainGrid, activeRows, activeCols) {
    const newGrid = createEmptyGrid();
    const newTerrain = [];
    for (let r = 0; r < MAX_SIZE; r++) newTerrain.push(['', '', '', '', '']);
    for (let r = 0; r < activeRows; r++) {
      for (let c = 0; c < activeCols; c++) {
        const nr = c;
        const nc = activeRows - 1 - r;
        newGrid[nr][nc] = grid[r][c];
        if (terrainGrid) newTerrain[nr][nc] = terrainGrid[r][c] || '';
      }
    }
    return { grid: newGrid, terrainGrid: newTerrain, activeRows: activeCols, activeCols: activeRows };
  }

  function hasAnyValidMove(grid, activeRows, activeCols, hasSpatialWarper) {
    const dirs = ['left', 'right', 'up', 'down'];
    for (const dir of dirs) {
      const sim = simulateSlide(grid, dir, { activeRows, activeCols, hasSpatialWarper: !!hasSpatialWarper, dryRun: true });
      if (sim.moved) return true;
    }
    return false;
  }

  function countObstacles(grid, activeRows, activeCols) {
    let cnt = 0;
    for (let r = 0; r < activeRows; r++) {
      for (let c = 0; c < activeCols; c++) {
        const t = grid[r][c];
        if (t && (t.frozenTurns > 0 || t.isStone || t.isBomb)) cnt++;
      }
    }
    return cnt;
  }

  function getColorRatios(grid, activeRows, activeCols) {
    let red = 0, blue = 0, total = 0;
    for (let r = 0; r < activeRows; r++) {
      for (let c = 0; c < activeCols; c++) {
        const t = grid[r][c];
        if (isPositiveRegular(t)) {
          total++;
          if (t.colorType === 'red') red++;
          else if (t.colorType === 'blue') blue++;
        }
      }
    }
    if (total === 0) return { redRatio: 0, blueRatio: 0 };
    return { redRatio: red / total, blueRatio: blue / total };
  }

  // 4-Layer Isolated Multiplier Damage Pipeline
  function computeStepOutput(merges, ctx) {
    ctx = ctx || {};
    const n = merges.length;
    if (n === 0) {
      return { damage: 0, shield: 0, comboMult: 1.0, hasRed: false, hasBlue: false, pureCount: 0 };
    }

    let hasRed = false, hasBlue = false, pureCount = 0;
    for (const m of merges) {
      if (m.hasAegis || ctx.phaseUnity) {
        hasRed = true;
        hasBlue = true;
      } else if (m.outputColor === 'red') hasRed = true;
      else if (m.outputColor === 'blue') hasBlue = true;
      if (m.isPureColor) pureCount++;
    }

    const hasRelic = ctx.hasRelic || (() => false);
    const lastAff = ctx.lastStepAffinity || '';
    const alternated = (hasRed && hasBlue) || (hasRed && lastAff === 'blue') || (hasBlue && lastAff === 'red');

    let comboMult = 1.0 + 0.2 * Math.min(n - 1, 3);
    if (hasRelic('combo_metronome') && n >= 2) {
      comboMult = Math.pow(1.4, Math.min(n - 1, 4));
    }

    let addMultDmg = 1.0 + (ctx.supernovaStacks || 0) * 0.15;
    let addMultShd = 1.0 + (ctx.supernovaStacks || 0) * 0.15;
    if (hasRelic('absolute_zero_core') && (ctx.obstacleCount || 0) > 0) {
      addMultDmg += 0.25 * ctx.obstacleCount;
      addMultShd += 0.50 * ctx.obstacleCount;
    }
    if (hasRelic('pure_domain')) {
      if ((ctx.redRatio || 0) >= 0.65) addMultDmg += 0.30;
      if ((ctx.blueRatio || 0) >= 0.65) addMultShd += 0.30;
    }

    let indMultDmg = 1.0;
    let indMultShd = 1.0;
    if (hasRelic('bipolar_resonance') && alternated) {
      indMultDmg *= 2.0;
      indMultShd *= 2.0;
    }

    let totalDmg = 0;
    let totalShd = (hasRelic('twin_dice') && n >= 2) ? 6 : 0;
    if (hasRed && (ctx.bartonCarryBonus || 0) > 0) {
      totalDmg += ctx.bartonCarryBonus;
    }

    const flatBonus = ctx.detachmentBonus || 0;
    const terrainGrid = ctx.terrainGrid || null;
    const gravityCells = ctx.gravityCells || [];
    const reqDist = (ctx.longAxis || 4) - 1;

    for (const m of merges) {
      let splitAtk = m.hasAegis ? 0.7 : (m.outputColor === 'red' ? 1.0 : 0.0);
      let splitShd = m.hasAegis ? 0.7 : (m.outputColor === 'blue' ? 1.0 : 0.0);
      if (ctx.phaseUnity) { splitAtk = 1.0; splitShd = 1.0; }

      let unitMult = 1.0;
      if (m.isPureColor) unitMult *= 1.2;
      if (m.critUsed) unitMult *= 2.0;
      if (hasRelic('counter_takeover') && m.isCrossOverride) unitMult *= 1.35;
      if (ctx.charId === 'barton' && m.dist >= reqDist) unitMult *= 1.4;

      if (m.cell && terrainGrid && terrainGrid[m.cell.y] && terrainGrid[m.cell.y][m.cell.x] === 'amp') {
        unitMult *= 1.4;
      }
      if (m.cell && gravityCells.some(g => g.x === m.cell.x && g.y === m.cell.y)) {
        unitMult *= 1.3;
      }

      const baseScaled = (Math.abs(m.val) + flatBonus) * unitMult * comboMult;
      totalDmg += baseScaled * addMultDmg * indMultDmg * splitAtk;
      totalShd += baseScaled * addMultShd * indMultShd * splitShd;
    }

    return {
      damage: Math.round(totalDmg),
      shield: Math.round(totalShd),
      comboMult,
      hasRed,
      hasBlue,
      pureCount,
      alternated
    };
  }

  root.SM.Sim = {
    MAX_SIZE,
    createEmptyGrid,
    cloneGrid,
    makeTile,
    isPositiveRegular,
    canMerge,
    canAnnihilate,
    simulateSlide,
    getEmptyCells,
    spawnTilesAdaptive,
    rotate90CW,
    hasAnyValidMove,
    countObstacles,
    getColorRatios,
    computeStepOutput
  };

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = root.SM.Sim;
  }
})(typeof window !== 'undefined' ? window : globalThis);
