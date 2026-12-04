'use strict';
const assert = require('assert');
const Sim = require('../js/sim.js');
const Data = require('../js/data.js');

let passed = 0;
function test(name, fn) {
  fn();
  passed++;
  console.log('[PASS]', name);
}

test('Data integrity: 3 chars, 14 common relics, 4 enemies, 6 nodes', () => {
  assert.strictEqual(Data.CHARACTERS.length, 3);
  assert.strictEqual(Data.COMMON_RELICS.length, 14);
  assert.strictEqual(Object.keys(Data.ENEMIES).length, 4);
  assert.strictEqual(Data.VERTICAL_SLICE_NODES.length, 6);
});

test('v2.1 3-in-a-row [Blue4, Red4, Blue4, Empty] slide right -> Red 8 attack', () => {
  const g = Sim.createEmptyGrid();
  g[0][0] = Sim.makeTile(4, 'blue');
  g[0][1] = Sim.makeTile(4, 'red');
  g[0][2] = Sim.makeTile(4, 'blue');
  const res = Sim.simulateSlide(g, 'right', { activeRows: 4, activeCols: 4 });
  assert.strictEqual(res.moved, true);
  assert.strictEqual(res.merges.length, 1);
  assert.strictEqual(res.merges[0].val, 8);
  assert.strictEqual(res.merges[0].outputColor, 'red');
  assert.strictEqual(res.merges[0].isCrossOverride, true);
  assert.strictEqual(res.grid[0][3].val, 8);
  assert.strictEqual(res.grid[0][3].colorType, 'red');
  assert.strictEqual(res.grid[0][2].val, 4);
  assert.strictEqual(res.grid[0][2].colorType, 'blue');
});

test('Pure-color mastery +20% on Blue 8 + Blue 8 -> 19 shield', () => {
  const g = Sim.createEmptyGrid();
  g[0][0] = Sim.makeTile(8, 'blue');
  g[0][1] = Sim.makeTile(8, 'blue');
  const res = Sim.simulateSlide(g, 'left', { activeRows: 4, activeCols: 4 });
  assert.strictEqual(res.merges[0].isPureColor, true);
  const out = Sim.computeStepOutput(res.merges, {});
  assert.strictEqual(out.damage, 0);
  assert.strictEqual(out.shield, 19);
});

test('5x5 Adaptive Dual-Spawn (>=10 empty spawns 2 tiles, <10 spawns 1)', () => {
  const g = Sim.createEmptyGrid();
  const s1 = Sim.spawnTilesAdaptive(g, 5, 5, 0.5, 0, 'barton', 1, false);
  assert.strictEqual(s1.length, 2);
  const g2 = Sim.createEmptyGrid();
  for (let r = 0; r < 4; r++) for (let c = 0; c < 2; c++) g2[r][c] = Sim.makeTile(2, 'red');
  const s2 = Sim.spawnTilesAdaptive(g2, 4, 4, 0.5, 0, 'barton', 1, false);
  assert.strictEqual(s2.length, 1);
});

test('4x5 rotate90CW -> 5x4 rectangular transform', () => {
  const g = Sim.createEmptyGrid();
  const terr = Array.from({ length: 5 }, () => ['', '', '', '', '']);
  g[0][4] = Sim.makeTile(64, 'red');
  terr[0][4] = 'amp';
  const rot = Sim.rotate90CW(g, terr, 4, 5);
  assert.strictEqual(rot.activeRows, 5);
  assert.strictEqual(rot.activeCols, 4);
  assert.strictEqual(rot.grid[4][3].val, 64);
  assert.strictEqual(rot.terrainGrid[4][3], 'amp');
});

test('4-layer isolated multiplier pipeline matches Godot formula (46 dmg, 17 shd)', () => {
  const terr = Array.from({ length: 5 }, () => ['', '', '', '', '']);
  terr[1][1] = 'amp';
  const merges = [
    { val: 16, cell: { x: 1, y: 1 }, dist: 2, outputColor: 'red', isPureColor: true, isCrossOverride: false, critUsed: false, hasAegis: false },
    { val: 8, cell: { x: 0, y: 0 }, dist: 1, outputColor: 'blue', isPureColor: false, isCrossOverride: true, critUsed: false, hasAegis: false }
  ];
  const out = Sim.computeStepOutput(merges, { supernovaStacks: 1, detachmentBonus: 4, terrainGrid: terr });
  assert.strictEqual(out.damage, 46);
  assert.strictEqual(out.shield, 17);
});

test('Supernova dual-form & 256 vs 512 threshold', () => {
  const g = Sim.createEmptyGrid();
  g[0][0] = Sim.makeTile(128, 'red');
  g[0][1] = Sim.makeTile(128, 'blue');
  const res = Sim.simulateSlide(g, 'left', { activeRows: 4, activeCols: 4, supernovaThreshold: 256 });
  assert.strictEqual(res.supernovas.length, 1);
  assert.strictEqual(res.supernovas[0].colorType, 'blue');

  const g2 = Sim.createEmptyGrid();
  g2[0][0] = Sim.makeTile(128, 'red');
  g2[0][1] = Sim.makeTile(128, 'red');
  const res2 = Sim.simulateSlide(g2, 'left', { activeRows: 5, activeCols: 5, supernovaThreshold: 512 });
  assert.strictEqual(res2.supernovas.length, 0);
});

test('Antimatter annihilation (+16 vs -16)', () => {
  const g = Sim.createEmptyGrid();
  g[0][0] = Sim.makeTile(16, 'red');
  g[0][1] = Sim.makeTile(-16, 'void');
  const res = Sim.simulateSlide(g, 'left', { activeRows: 4, activeCols: 4 });
  assert.strictEqual(res.annihilations.length, 1);
  assert.strictEqual(res.annihilations[0].absVal, 16);
  assert.strictEqual(res.grid[0][0], null);
  assert.strictEqual(res.grid[0][1], null);
});

console.log(`=== H5 Sim Unit Tests: ${passed} PASSED, 0 FAILED ===`);
