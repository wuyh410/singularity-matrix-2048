(function (root) {
  'use strict';
  root.SM = root.SM || {};

  const CHARACTERS = [
    {
      id: 'barton',
      name: '铸炉重甲 · 巴顿',
      title: 'The Forgemaster',
      hp: 95,
      difficulty: '上手：低（高容错）',
      accent: '#F59E0B',
      portrait: 'assets/art/char_barton.jpg',
      starterRelic: {
        id: 'hammer_inertia',
        name: '重锤惯性',
        desc: '滑行 ≥ 长轴-1 格合并产出 +40%；敌袭后保留至多 15 余盾，下次红攻附加 50% 余盾伤害。'
      },
      specialTiles: '铁砧块（钉死震荡清障）/ 熔铸盾块（金边双效 70%攻+70%盾）'
    },
    {
      id: 'vera',
      name: '幽影织梭 · 薇拉',
      title: 'The Phase Weaver',
      hp: 70,
      difficulty: '上手：中（高频节奏）',
      accent: '#00E5FF',
      portrait: 'assets/art/char_vera.jpg',
      starterRelic: {
        id: 'phase_afterimage',
        name: '相位残影',
        desc: '红青攻防交替或单步双色时生成 2 步「全息 2」（必享纯色 +20%）；每交替 3 次令敌倒计时 +1 步。'
      },
      specialTiles: '百变幻影块（通配 ≤32 且纯色 +20%）/ 全息 2（不占死局）'
    },
    {
      id: 'solen',
      name: '熵增炼金师 · 索伦',
      title: 'The Void Alchemist',
      hp: 80,
      difficulty: '上手：高（风险核爆）',
      accent: '#A855F7',
      portrait: 'assets/art/char_solen.jpg',
      starterRelic: {
        id: 'equiv_flask',
        name: '等价烧瓶',
        desc: '任意方块销毁/湮灭回 2 HP 并充能 1 点；满 5 点可免费令 1 个方块翻倍或翻转为反物质负块（4×真伤湮灭）。'
      },
      specialTiles: '不稳定药瓶（3 步自爆 2.5× 伤）/ 反物质负块（正负对撞 4× 真伤）'
    }
  ];

  const COMMON_RELICS = [
    { id: 'twin_dice', name: '双生骰子', rarity: 'common', price: 110, desc: '每步至少刷 2 块（1红+1青）；单步 2 连合及以上额外获 6 点护盾。' },
    { id: 'combo_metronome', name: '连击节拍器', rarity: 'rare', price: 150, desc: '单步每多 1 次合并总产出乘以 1.4 倍（替代默认 +0.2 线性连携）。' },
    { id: 'bipolar_resonance', name: '双极共振', rarity: 'rare', price: 165, desc: '单步同时打出红攻与青盾，或本步主导属性与上步相反时，本次总产出 ×2.0。' },
    { id: 'overload_scavenger', name: '过载清道夫', rarity: 'common', price: 115, desc: '有效空格占比 ≤20%（4×4 为 ≤3 格、5×5 为 ≤5 格）时，合并追加 15 伤飞弹并销毁 1 个 2。' },
    { id: 'alchemy_crucible', name: '炼金坩埚', rarity: 'rare', price: 155, desc: '【主动】点击场上 ≥64 方块立刻引爆：造成 3 倍伤害并震碎十字相邻障碍物。' },
    { id: 'detachment_blade', name: '断舍离之刃', rarity: 'common', price: 120, desc: '本战每通过任意方式销毁/湮灭 1 个方块，后续每次合并基础产出永久 +4。' },
    { id: 'phoenix_ash', name: '凤凰灰烬', rarity: 'rare', price: 145, desc: '数字方块被销毁时，原位生成 1/4 数值（最低 2）且带 2× 暴击印记的灼热方块。' },
    { id: 'absolute_zero_core', name: '绝对零度核', rarity: 'common', price: 120, desc: '场上每有 1 个冰冻/碎石/炸弹障碍，合并伤害 +25%、护盾获取 +50%。' },
    { id: 'spatial_warper', name: '空间折跃仪', rarity: 'rare', price: 160, desc: '边缘方块允许穿墙与对侧同值方块合并，触发 2.0× 折跃暴击。' },
    { id: 'equivalent_scale', name: '等价天平', rarity: 'common', price: 125, desc: '敌袭后未被击破的剩余护盾直接转化为等额真实伤害反击敌人。' },
    { id: 'counter_takeover', name: '反客为主', rarity: 'common', price: 125, desc: '触发异色覆盖合并（红撞青 / 青撞红）时获得 +35% 突袭暴击（×1.35）。' },
    { id: 'pure_domain', name: '纯色领域', rarity: 'rare', price: 145, desc: '棋盘上同色方块占比 ≥65% 时，该属性的所有合并产出额外 +30%。' },
    { id: 'prism_assimilate', name: '染血/淬冰棱镜', rarity: 'common', price: 115, desc: '每次触发纯色合并后，随机将相邻 1 个异色低阶方块同化为相同颜色。' },
    { id: 'quantum_entanglement', name: '量子纠缠', rarity: 'rare', price: 175, desc: '单步触发 3 次及以上合并时获得 1 次免费追加步（敌人倒计时不减，每 3 步限 1 次）。' }
  ];

  const CLASS_RELICS = {
    barton: [{ id: 'masterwork_anvil', name: '百炼铁砧', rarity: 'rare', price: 150, desc: '每战开局生成 1 个 4 级铁砧块；震荡波每击中障碍或边缘获得 10 点护盾。' }],
    vera: [{ id: 'chrono_rebound', name: '时空折返仪', rarity: 'rare', price: 150, desc: '每次延后敌人倒计时 1 步，立刻造成 14 点真伤并获得 10 点护盾。' }],
    solen: [{ id: 'blood_distiller', name: '鲜血蒸馏器', rarity: 'rare', price: 150, desc: '等价烧瓶触发过量治疗时，每溢出 1 点立刻转化为 3 点护盾与 3 点真伤。' }]
  };

  const ENEMIES = {
    frost_sentry: {
      id: 'frost_sentry', name: '冰霜哨兵', tier: 'normal', act: 1, hp: 85, gold: 48,
      color: '#7AA2F7', portrait: 'assets/art/enemy_frost_sentry.jpg', enrageTurn: 20,
      desc: '每 3 步冻结随机格（提前 1 步红框预警），撞击或邻格合并 2 次即可破冰。',
      intents: [
        { steps: 3, atk: 11, action: 'FREEZE', label: '寒冰冻结 + 11 伤' },
        { steps: 3, atk: 15, action: 'NONE', label: '冰锥重击 15 伤' }
      ]
    },
    void_bomber: {
      id: 'void_bomber', name: '虚空爆破手', tier: 'elite', act: 1, hp: 165, gold: 72,
      color: '#A855F7', portrait: 'assets/art/enemy_void_bomber.jpg', enrageTurn: 45,
      desc: '投掷 4 步腐化炸弹 [4]：用普通 4 合并拆弹可反弹 32 真伤，引爆则造 26 真伤并留碎石。',
      intents: [
        { steps: 3, atk: 14, action: 'BOMB_4', label: '投掷炸弹[4] + 14 伤' },
        { steps: 3, atk: 20, action: 'NONE', label: '虚空震荡 20 伤' },
        { steps: 3, atk: 14, action: 'BOMB_4_DOUBLE', label: '双连投弹 + 14 伤' }
      ]
    },
    twin_mirror: {
      id: 'twin_mirror', name: '双生镜魔', tier: 'boss', act: 2, hp: 620, gold: 115,
      color: '#C084FC', portrait: 'assets/art/boss_twin_mirror.jpg', phaseLock: 0.5, enrageTurn: 45,
      desc: 'P1 轮换高频滤波（单步限伤 36）与低频滤波（免 <16 伤）；50% 锁血进入 P2 复制反击。',
      intents: [
        { steps: 3, atk: 26, action: 'TOGGLE_FILTER', label: '切换滤波盾 + 26 伤' },
        { steps: 3, atk: 32, action: 'TOGGLE_FILTER', label: '镜像折射 + 32 伤' }
      ],
      p2Intents: [
        { steps: 3, atk: 30, action: 'MIRROR_COPY', label: '镜像复制反击 + 30 伤' },
        { steps: 2, atk: 34, action: 'NONE', label: '裂镜斩击 34 伤' }
      ]
    },
    gravity_overlord: {
      id: 'gravity_overlord', name: '奇点主宰 · 重力畸变体', tier: 'boss', act: 3, hp: 1250, gold: 180,
      color: '#FACC15', portrait: 'assets/art/boss_gravity_overlord.jpg', phaseLock: 0.5, enrageTurn: 45,
      desc: 'P1 封锁方向与坠石；50% 锁血后开启中心引力井（+30% 产出）且每 4 步顺时针 90° 旋转整个矩阵。',
      intents: [
        { steps: 3, atk: 38, action: 'LOCK_DIR', label: '方向封锁(2步) + 38 伤' },
        { steps: 3, atk: 44, action: 'DROP_STONE', label: '陨石坠落 + 44 伤' }
      ],
      p2Intents: [
        { steps: 2, atk: 42, action: 'GRAVITY_PULSE', label: '引力重击 42 伤' },
        { steps: 2, atk: 48, action: 'ROTATE_90', label: '90° 维度翻转 + 48 伤' }
      ]
    }
  };

  const VERTICAL_SLICE_NODES = [
    { index: 0, act: 1, type: 'combat', enemyId: 'frost_sentry', label: '1-1 浅层矩阵 · 冰霜哨兵' },
    { index: 1, act: 1, type: 'combat', enemyId: 'void_bomber', label: '1-2 浅层精英 · 虚空爆破手' },
    { index: 2, act: 2, type: 'event', eventId: 'singularity_clock', label: '2-1 矩阵奇遇 · 静止的奇点钟' },
    { index: 3, act: 2, type: 'combat', enemyId: 'twin_mirror', label: '2-2 畸变首领 · 双生镜魔' },
    { index: 4, act: 3, type: 'shop', label: '3-1 矩阵黑市 · 维度扩容站' },
    { index: 5, act: 3, type: 'combat', enemyId: 'gravity_overlord', label: '3-2 奇点终战 · 奇点主宰' }
  ];

  const SCROLL_DEFS = [
    { id: 'hammer', name: '重锤', cost: 35, icon: 'assets/icons/scroll_hammer.svg', tip: '销毁任意格或破冰（不耗步）' },
    { id: 'swap', name: '换位', cost: 40, icon: 'assets/icons/scroll_swap.png', tip: '互换任意两格位置（不耗步）' },
    { id: 'hourglass', name: '时停', cost: 40, icon: 'assets/icons/scroll_hourglass.svg', tip: '敌人倒计时 +2 步（不耗步）' },
    { id: 'phase_unity', name: '合一', cost: 60, icon: 'assets/icons/scroll_phase_unity.svg', tip: '下步红青均产 100% 攻+盾' }
  ];

  function getRelic(id) {
    const c = COMMON_RELICS.find(r => r.id === id);
    if (c) return c;
    for (const cls of Object.keys(CLASS_RELICS)) {
      const found = CLASS_RELICS[cls].find(r => r.id === id);
      if (found) return found;
    }
    return null;
  }

  function getRelicIcon(id) {
    return 'assets/icons/relics/' + id + '.svg';
  }

  root.SM.Data = {
    CHARACTERS,
    COMMON_RELICS,
    CLASS_RELICS,
    ENEMIES,
    VERTICAL_SLICE_NODES,
    SCROLL_DEFS,
    getRelic,
    getRelicIcon
  };

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = root.SM.Data;
  }
})(typeof window !== 'undefined' ? window : globalThis);
