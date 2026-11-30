import { BalanceConfig } from '../types/game'

export const BALANCE_CONFIG: BalanceConfig = {
  maxSanity: 100,
  maxBond: 100,
  initialBond: 25,
  initialExpValue: 20,
  soloInitialExpValue: 20,
  dualRoleStaminaDeduction: 42,
  minPhysique: -5,

  basePsyRate: 2,
  baseTrustRate: 3,
  cardBuyCost: 3,

  baseAutonomyDailyLimit: 1,
  talkOpportunityCost: 1,
  talkTrustCost: 3,
  placeVisitOpportunityCost: 1,
  buildRelationTrustCost: 4,
  buyMapClueCost: 4,
  maxSeatsPerPanel: 2,

  advanceRouteClueCost: 4,
  advanceChaosHazardCost: 4,

  midRingAuthorityReq: 3,
  coreRingAuthorityReq: 5,
  midRingSanityPenalty: 12,
  coreRingSanityPenalty: 24,

  routeMax: 12,
  authorityMax: 7,
  chaosMax: 9,

  chaosTrackBonuses: [
    { step: 3, reward: { resourcesGain: { stamina: 5 } } },
    { step: 6, reward: { resourcesGain: { clue: 2 } } },
    {
      step: 8,
      reward: { advanceAuthority: 1 },
      fallbackReward: { resourcesGain: { stamina: 5 } }
    }
  ],

  standardActions: {
    discardCardStaminaGain: 1,
    actCuteStaminaCost: 12,
    actCuteFreedomGain: 1,
    meditateStaminaCost: 10,
    meditateSanityGain: 15,
    cooperateStaminaCost: 16,
    scoutRouteStaminaCost: 18,
    sabotageStaminaCost: 14
  },

  milestoneClaimStaminaCost: 8,
  maxClaimedMilestones: 3,
  awardFundStaminaCosts: [6, 12, 18],
  maxFundedAwards: 3,

  setupDraftHandRounds: 2,
  setupDraftHandSize: 5,
  setupTalentsPerPlayer: 4,
  setupPickTalentsCount: 2,
  setupRolesPerPlayer: 4,
  setupDualRolesPerPlayer: 5,
  morningDrawCount: 4,

  soloMaxDays: 10,
  soloRankThresholds: [
    { rank: 'S', minVp: 98 },
    { rank: 'A', minVp: 88 },
    { rank: 'B', minVp: 78 },
    { rank: 'C', minVp: 0 }
  ],

  // 严格对齐 01_白屋数值基准与公共版图定标草案 第三章同心三环拓扑配置
  mapNodes: [
    {
      id: 'anchor_left',
      name: 'E2西病房',
      ring: 1,
      x: 168,
      y: 202,
      isStartAnchor: 'p1',
      neighbors: ['o_nw', 'o_sw']
    },
    {
      id: 'anchor_right',
      name: 'E2东病房',
      ring: 1,
      x: 452,
      y: 202,
      isStartAnchor: 'p2',
      neighbors: ['o_ne', 'o_se']
    },
    // 外环 6 处节点（无门槛，0 节点分）
    {
      id: 'o_nw',
      name: '配餐走廊',
      ring: 1,
      x: 210,
      y: 102,
      neighbors: ['anchor_left', 'o_n', 'm_nw'],
      reward: { resourcesGain: { stamina: 4 } },
      vp: 0
    },
    {
      id: 'o_n',
      name: '观察甬道',
      ring: 1,
      x: 310,
      y: 60,
      neighbors: ['o_nw', 'o_ne', 'm_n'],
      reward: { drawCards: 1 },
      vp: 0
    },
    {
      id: 'o_ne',
      name: '荧光拐角',
      ring: 1,
      x: 410,
      y: 102,
      neighbors: ['o_n', 'anchor_right', 'm_ne'],
      reward: { sanityGain: 5, resourcesGain: { clue: 1 } },
      vp: 0
    },
    {
      id: 'o_se',
      name: '制剂库门',
      ring: 1,
      x: 410,
      y: 302,
      neighbors: ['anchor_right', 'o_s', 'm_se'],
      reward: { resourcesGain: { stamina: 4 } },
      vp: 0
    },
    {
      id: 'o_s',
      name: '通风竖井',
      ring: 1,
      x: 310,
      y: 344,
      neighbors: ['o_se', 'o_sw', 'm_s'],
      reward: { drawCards: 1 },
      vp: 0
    },
    {
      id: 'o_sw',
      name: '静默隔间',
      ring: 1,
      x: 210,
      y: 302,
      neighbors: ['o_s', 'anchor_left', 'm_sw'],
      reward: { sanityGain: 5, resourcesGain: { clue: 1 } },
      vp: 0
    },
    // 中环 6 处节点（需权限 3，不足扣 12 理智，各 1 点终局节点分）
    {
      id: 'm_nw',
      name: '心感评估厅',
      ring: 2,
      x: 234,
      y: 158,
      neighbors: ['o_nw', 'm_n', 'm_sw', 'c_n'],
      reward: { resourcesGain: { psy: 3 } },
      vp: 1
    },
    {
      id: 'm_n',
      name: '档案阅览室',
      ring: 2,
      x: 310,
      y: 114,
      neighbors: ['o_n', 'm_nw', 'm_ne', 'c_n'],
      reward: { drawCards: 1, resourcesGain: { stamina: 2 } },
      vp: 1
    },
    {
      id: 'm_ne',
      name: '外联会客室',
      ring: 2,
      x: 386,
      y: 158,
      neighbors: ['o_ne', 'm_n', 'm_se', 'c_n'],
      reward: { resourcesGain: { trust: 2 } },
      vp: 1
    },
    {
      id: 'm_se',
      name: '脑波调谐室',
      ring: 2,
      x: 386,
      y: 246,
      neighbors: ['o_se', 'm_ne', 'm_s', 'c_s'],
      reward: { resourcesGain: { psy: 3 } },
      vp: 1
    },
    {
      id: 'm_s',
      name: '监控值班室',
      ring: 2,
      x: 310,
      y: 290,
      neighbors: ['o_s', 'm_se', 'm_sw', 'c_s'],
      reward: { drawCards: 1, resourcesGain: { stamina: 2 } },
      vp: 1
    },
    {
      id: 'm_sw',
      name: '行政办公区',
      ring: 2,
      x: 234,
      y: 246,
      neighbors: ['o_sw', 'm_s', 'm_nw', 'c_s'],
      reward: { resourcesGain: { trust: 2 } },
      vp: 1
    },
    // 中枢 2 处节点（需权限 5，不足扣 24 理智，各 3 点终局节点分）
    {
      id: 'c_n',
      name: '玛茵之脑机房',
      ring: 3,
      x: 310,
      y: 170,
      neighbors: ['m_nw', 'm_n', 'm_ne', 'c_s'],
      reward: { drawCards: 2 },
      vp: 3
    },
    {
      id: 'c_s',
      name: '地底升降闸门',
      ring: 3,
      x: 310,
      y: 234,
      neighbors: ['m_sw', 'm_s', 'm_se', 'c_n'],
      reward: { resourcesGain: { psy: 2, trust: 2 } },
      vp: 3
    }
  ],

  // 首批 7 块外围面板正式定标数组（叶老师独占 1 个常驻席位，其余面板设 2 个常驻席位）
  autonomyPanels: [
    {
      id: 'nurse',
      name: '护士',
      category: 'person',
      maxSeats: 2,
      relationCost: 4,
      visitQuote: '得到了护士的悉心照料',
      relationReward: { effect: { attributes: { physique: 2 } } },
      trackValues: [2, 4, 6, 8, 11, 14, 17],
      trackRewardType: 'stamina',
      residentBonus: { resourcesGain: { stamina: 2 } },
      initialCursor: 1
    },
    {
      id: 'kishimoto',
      name: '岸本',
      category: 'person',
      maxSeats: 2,
      relationCost: 4,
      visitQuote: '得到了岸本的调谐指导',
      relationReward: { effect: { attributes: { compute: 1 } } },
      trackValues: [1, 2, 3, 4, 5, 7, 9],
      trackRewardType: 'psy',
      residentBonus: { resourcesGain: { psy: 1 } },
      initialCursor: 1
    },
    {
      id: 'yangdai',
      name: '杨代',
      category: 'person',
      maxSeats: 2,
      relationCost: 5,
      visitQuote: '得到了杨代的赏识',
      relationReward: { effect: { attributes: { charm: 1 } } },
      trackValues: [0, 1, 1, 2, 3, 4, 5],
      trackRewardType: 'trust',
      residentBonus: { resourcesGain: { trust: 1 } },
      initialCursor: 1
    },
    {
      id: 'liulan',
      name: '刘岚',
      category: 'person',
      maxSeats: 2,
      relationCost: 4,
      visitQuote: '与刘岚达成了私下默契',
      relationReward: { effect: { attributes: { scheme: 1 } } },
      trackValues: [1, 2, 3, 4, 5, 7, 9],
      trackRewardType: 'hazard',
      residentBonus: { resourcesGain: { hazard: 1 } },
      initialCursor: 1
    },
    {
      id: 'teacher_ye',
      name: '叶老师',
      category: 'person',
      maxSeats: 1,
      relationCost: 6,
      visitQuote: '得到了叶老师的青睐',
      relationReward: { effect: { advanceAuthority: 1 } },
      trackValues: [0, 1, 1, 2, 2, 3, 3],
      trackRewardType: 'draw',
      residentBonus: { drawThenDiscard: 1 },
      initialCursor: 1
    },
    {
      id: 'sky_tree',
      name: '天空之树',
      category: 'place',
      maxSeats: 2,
      relationCost: 4,
      visitQuote: '在天空之树得到了久违的放松',
      relationReward: { effect: { attributes: { freedom: 1 } } },
      trackValues: [6, 10, 14, 18, 22, 26, 30],
      trackRewardType: 'sanity',
      residentBonus: { sanityGain: 4 },
      initialCursor: 1
    },
    {
      id: 'wooden_cabin',
      name: '荒废木屋',
      category: 'place',
      maxSeats: 2,
      relationCost: 4,
      visitQuote: '在荒废木屋揭开了尘封往事的一角',
      relationReward: { grantTag: 'truth' },
      trackValues: [1, 2, 3, 4, 5, 6, 7],
      trackRewardType: 'salvage',
      residentBonus: { peekTopBuyOrDiscard: true },
      initialCursor: 1
    }
  ],

  milestones: [
    { id: 'ms_route', name: '摸清外围', iconTag: 'place', metric: 'lit_nodes', targetValue: 3, vp: 4 },
    { id: 'ms_truth', name: '拼凑秘密', iconTag: 'truth', metric: 'truth_tags', targetValue: 3, vp: 4 },
    { id: 'ms_social', name: '熟稔院内', iconTag: 'trust', metric: 'autonomy_seats', targetValue: 3, vp: 4 },
    { id: 'ms_cards', name: '筹码齐备', iconTag: 'item', metric: 'in_play_cards', targetValue: 6, vp: 4 },
    { id: 'ms_bond', name: '隔墙交心', iconTag: 'bond', metric: 'bond_value', targetValue: 55, vp: 4 },
    { id: 'ms_sanity', name: '清醒防线', iconTag: 'sanity', metric: 'sanity_value', targetValue: 85, vp: 4 },
    { id: 'ms_stock', name: '暗藏机锋', iconTag: 'clue', metric: 'sub_resources_stock', targetValue: 8, vp: 4 },
    { id: 'ms_exp', name: '重点样本', iconTag: 'outside', metric: 'exp_value', targetValue: 26, vp: 4 }
  ],

  awards: [
    { id: 'aw_truth', name: '揭开黑幕', iconTag: 'truth', metric: 'truth_tags', soloThreshold: 5, firstPlaceVp: 4 },
    { id: 'aw_seats', name: '长袖善舞', iconTag: 'trust', metric: 'autonomy_seats', soloThreshold: 4, firstPlaceVp: 4 },
    { id: 'aw_bond', name: '生死相托', iconTag: 'bond', metric: 'bond_value', soloThreshold: 75, firstPlaceVp: 4 },
    { id: 'aw_events', name: '风波推手', iconTag: 'event', metric: 'settled_events', soloThreshold: 4, firstPlaceVp: 4 },
    { id: 'aw_attrs', name: '潜能开发', iconTag: 'psy', metric: 'algebraic_attributes', soloThreshold: 10, firstPlaceVp: 4 },
    { id: 'aw_inner', name: '核心渗透', iconTag: 'place', metric: 'inner_lit_nodes', soloThreshold: 4, firstPlaceVp: 4 },
    { id: 'aw_sanity', name: '精神砥柱', iconTag: 'sanity', metric: 'sanity_value', soloThreshold: 80, firstPlaceVp: 4 },
    { id: 'aw_items', name: '器物巧思', iconTag: 'item', metric: 'item_outside_tags', soloThreshold: 5, firstPlaceVp: 4 }
  ]
}
