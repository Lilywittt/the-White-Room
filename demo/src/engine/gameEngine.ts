import { BALANCE_CONFIG } from '../data/balanceConfig'
import {
  CARD_MAP,
  CARDS,
  MEMORY_CHAPTERS,
  ROLE_MAP,
  ROLES,
  TALENT_MAP,
  TALENTS
} from '../data/cards'
import {
  AttributeKey,
  AutonomyPanelDef,
  AutonomyPanelState,
  AwardDef,
  BalanceConfig,
  CardDef,
  CardTag,
  DailyPlayerPoint,
  DeferredTask,
  EffectSpec,
  GameMode,
  GameState,
  KeyMoment,
  MapNodeDef,
  MatchOptions,
  MilestoneDef,
  PaymentPlan,
  PlayerMatchStats,
  PlayerState,
  ResourceKey,
  ScoreBreakdown,
  StandardActionKey
} from '../types/game'
import {
  buildDefaultPaymentPlan,
  countPlayerInPlayTags,
  getAutonomyCursorBonus,
  getBuildRelationTrustCost,
  getPlayerPassiveEntries,
  getPlayerRoles,
  getStandardActionCost,
  getTalkTrustCost,
  validatePaymentPlan
} from './payment'
import { canPlayCard } from './requirements'
import { SeededRng } from './rng'

const PRIORITY = {
  CHOOSE_EFFECT: 8,
  BURST_RESOURCE: 9,
  DIRECT_DRAW: 10,
  FREE_RELATION: 12,
  SELECT_ITEM_TOKEN: 15,
  LIGHT_MAP_NODE: 20,
  LOOK_TOP_PICK_ONE: 22,
  SALVAGE_DISCARD: 25,
  DRAW_THEN_DISCARD: 30,
  PEEK_TOP_BUY: 35,
  RESET_PANEL_CURSOR: 50
} as const

type EffectSourceKind = 'card' | 'talent' | 'board' | 'role'

function createEmptyStats(): PlayerMatchStats {
  return {
    actionsTaken: 0,
    routeSteps: 0,
    authoritySteps: 0,
    chaosSteps: 0,
    autonomyVisits: 0,
    relationsBuilt: 0,
    staminaSpent: 0,
    sanityLost: 0,
    madnessCount: 0
  }
}

function ensureStatsMutable(state: GameState, playerId: string): PlayerMatchStats {
  if (!state.playerStats) state.playerStats = {}
  if (!state.playerStats[playerId]) {
    state.playerStats[playerId] = createEmptyStats()
  }
  return state.playerStats[playerId]
}

function recordMomentMutable(
  state: GameState,
  playerId: string,
  kind: KeyMoment['kind'],
  text: string
) {
  if (!state.keyMoments) state.keyMoments = []
  state.keyMoments.push({ day: state.day, playerId, kind, text })
}

function recordDailySnapshotMutable(
  state: GameState,
  config: BalanceConfig,
  label: string
) {
  if (!state.dailySnapshots) state.dailySnapshots = []
  const scores = calculateScores(state, config)
  const scoreMap = new Map(scores.map((s) => [s.playerId, s.totalVp]))
  const playersSnap: Record<string, DailyPlayerPoint> = {}
  for (const p of state.players) {
    playersSnap[p.id] = {
      karma: scoreMap.get(p.id) ?? p.expValue,
      expValue: p.expValue,
      sanity: p.sanity,
      bond: p.bond,
      inPlayCount:
        p.inPlayGreens.length + p.inPlayBlues.length + p.settledEvents.length
    }
  }
  const existingIdx = state.dailySnapshots.findIndex((s) => s.label === label)
  const snap = {
    label,
    day: state.day,
    tracks: { ...state.tracks },
    players: playersSnap
  }
  if (existingIdx >= 0) {
    state.dailySnapshots[existingIdx] = snap
  } else {
    state.dailySnapshots.push(snap)
  }
}

function createEmptyPlayer(
  id: string,
  name: string,
  color: 'blue' | 'pink',
  initialExp: number,
  config: BalanceConfig
): PlayerState {
  return {
    id,
    name,
    color,
    roleId: null,
    roleIds: [],
    talentIds: [],
    expValue: initialExp,
    sanity: 70,
    bond: config.initialBond,
    attributes: {
      physique: 0,
      compute: 0,
      charm: 0,
      freedom: 0,
      perception: 0,
      scheme: 0
    },
    resources: {
      stamina: 0,
      psy: 0,
      trust: 0,
      opp: 0,
      clue: 0,
      hazard: 0
    },
    hand: [],
    inPlayGreens: [],
    inPlayBlues: [],
    settledEvents: [],
    cardTokens: {},
    bonusTags: [],
    extraAutonomyLimit: 0,
    autonomyUsedToday: 0,
    activatedBluesToday: [],
    activatedRolesToday: [],
    passedToday: false,
    actionsTakenThisTurn: 0,
    draftPack: [],
    draftPickedId: null,
    draftedCards: [],
    draftedTalents: [],
    draftedRoles: [],
    initialDealtRoles: [],
    initialDealtTalents: [],
    setupSelection: {
      roleId: null,
      roleIds: [],
      talentIds: [],
      boughtCardIds: [],
      confirmed: false
    },
    morningCandidates: [],
    morningSelection: {
      boughtCardIds: [],
      confirmed: false
    }
  }
}

export function createDeckBoxGameState(
  mode: GameMode = 'solo',
  enabledMemoryIds?: string[],
  seed: number = 20261129,
  config: BalanceConfig = BALANCE_CONFIG,
  options?: MatchOptions
): GameState {
  const season1Keys = new Set(
    MEMORY_CHAPTERS.filter((ch) => ch.group === 'season1').map((ch) => ch.key)
  )
  const defaultMemories =
    enabledMemoryIds ??
    CARDS.filter(
      (c) => c.pack === 'memory' && Boolean(c.storyEpisode && season1Keys.has(c.storyEpisode))
    ).map((c) => c.id)
  const dualRoleMode = Boolean(options?.dualRoleMode)
  const initExp =
    mode === 'solo'
      ? config.soloInitialExpValue ?? config.initialExpValue
      : config.initialExpValue

  const panels: Record<string, AutonomyPanelState> = {}
  for (const p of config.autonomyPanels) {
    panels[p.id] = {
      id: p.id,
      seats: [],
      cursorIndex: p.initialCursor,
      visitedTodayBy: null
    }
  }

  return {
    mode,
    dualRoleMode,
    isSetupResolution: false,
    seed,
    rngState: seed,
    enabledMemoryIds: [...defaultMemories],
    phase: 'deck_box',
    day: 1,
    firstPlayerIndex: 0,
    activePlayerIndex: 0,
    drawPile: [],
    discardPile: [],
    tracks: {
      route: 0,
      authority: 0,
      chaos: 0
    },
    claimedChaosSteps: [],
    mapNodeOwners: {},
    autonomyPanels: panels,
    claimedMilestones: [],
    fundedAwards: [],
    players:
      mode === 'solo'
        ? [createEmptyPlayer('p1', '实验体 P1', 'blue', initExp, config)]
        : [
            createEmptyPlayer('p1', '玩家 1', 'blue', initExp, config),
            createEmptyPlayer('p2', '玩家 2', 'pink', initExp, config)
          ],
    pendingPrompt: null,
    deferredQueue: [],
    logs: [],
    escapeSucceeded: null,
    dailySnapshots: [],
    playerStats:
      mode === 'solo'
        ? { p1: createEmptyStats() }
        : { p1: createEmptyStats(), p2: createEmptyStats() },
    keyMoments: []
  }
}

export function drawCardsMutable(state: GameState, count: number): string[] {
  const drawn: string[] = []
  const rng = new SeededRng(state.rngState)

  for (let i = 0; i < count; i++) {
    if (state.drawPile.length === 0 && state.discardPile.length > 0) {
      state.drawPile = rng.shuffle(state.discardPile)
      state.discardPile = []
      state.logs.push('抽牌堆已空，将公共弃牌堆重洗生成新抽牌堆')
    }
    if (state.drawPile.length === 0) {
      break
    }
    const top = state.drawPile.shift()!
    drawn.push(top)
  }

  state.rngState = rng.getState()
  return drawn
}

export function startMatch(
  mode: GameMode,
  enabledMemoryIds: string[],
  seed: number = Date.now() >>> 0,
  config: BalanceConfig = BALANCE_CONFIG,
  options?: MatchOptions
): GameState {
  const state = createDeckBoxGameState(mode, enabledMemoryIds, seed, config, options)
  const rng = new SeededRng(seed)

  const enabledSet = new Set(enabledMemoryIds)
  const deckCardIds = CARDS.filter(
    (c) => c.pack === 'base' || enabledSet.has(c.id)
  ).map((c) => c.id)

  state.drawPile = rng.shuffle(deckCardIds)
  state.discardPile = []

  const allTalentIds = rng.shuffle(TALENTS.map((t) => t.id))
  const desiredRolesPerPlayer = state.dualRoleMode
    ? config.setupDualRolesPerPlayer
    : config.setupRolesPerPlayer
  const pickRoleCount = state.dualRoleMode ? 2 : 1

  if (mode === 'solo') {
    const coreRoles = ROLES.filter((r) => r.isCoreTestRole).map((r) => r.id)
    const extraRoles = ROLES.filter((r) => !r.isCoreTestRole).map((r) => r.id)
    const rolePool = [...rng.shuffle(coreRoles), ...rng.shuffle(extraRoles)]
    const roleCount = Math.min(desiredRolesPerPlayer, rolePool.length)
    const talentCount = Math.min(config.setupTalentsPerPlayer, allTalentIds.length)

    state.rngState = rng.getState()
    const p1 = state.players[0]
    p1.draftedRoles = rolePool.slice(0, roleCount)
    p1.initialDealtRoles = [...p1.draftedRoles]
    p1.draftedTalents = allTalentIds.slice(0, talentCount)
    p1.initialDealtTalents = [...p1.draftedTalents]
    p1.draftedCards = drawCardsMutable(
      state,
      config.setupDraftHandRounds * config.setupDraftHandSize
    )
    p1.setupSelection.roleIds = p1.draftedRoles.slice(0, pickRoleCount)
    p1.setupSelection.roleId = p1.setupSelection.roleIds[0] ?? null
    p1.setupSelection.talentIds = p1.draftedTalents.slice(0, config.setupPickTalentsCount)

    state.phase = 'setup_select'
    state.logs.push(
      state.dualRoleMode
        ? '单人双角色模式开局：请选定 2 名角色与 2 张天赋并购买起始手牌'
        : '单人模式开局：请选定 1 名角色与 2 张天赋并购买起始手牌'
    )
    return state
  }

  // 双人对战：先发初始角色与天赋供双方预览，再依次进行三步逆向轮抽
  const shuffledRoles = rng.shuffle(ROLES.map((r) => r.id))
  const rolesEach = Math.min(
    desiredRolesPerPlayer,
    Math.floor(shuffledRoles.length / 2)
  )
  const talentsEach = Math.min(
    config.setupTalentsPerPlayer,
    Math.floor(allTalentIds.length / 2)
  )

  state.rngState = rng.getState()
  const [p1, p2] = state.players

  p1.initialDealtRoles = shuffledRoles.slice(0, rolesEach)
  p2.initialDealtRoles = shuffledRoles.slice(rolesEach, rolesEach * 2)

  p1.initialDealtTalents = allTalentIds.slice(0, talentsEach)
  p2.initialDealtTalents = allTalentIds.slice(talentsEach, talentsEach * 2)

  const r1PackSize = Math.min(
    config.setupDraftHandSize,
    Math.floor(state.drawPile.length / 2)
  )
  p1.draftPack = drawCardsMutable(state, r1PackSize)
  p2.draftPack = drawCardsMutable(state, r1PackSize)

  state.phase = 'setup_draft_hand_1'
  state.activePlayerIndex = 0
  state.logs.push('双人对战开局：进入第 1 轮起始手牌轮抽')
  return state
}

export function submitDraftPick(
  prevState: GameState,
  playerId: string,
  pickedId: string,
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  const validPhases = [
    'setup_draft_hand_1',
    'setup_draft_hand_2',
    'setup_draft_talent',
    'setup_draft_role',
    'morning_draft'
  ]
  if (!validPhases.includes(state.phase)) {
    return state
  }

  const pIdx = state.players.findIndex((p) => p.id === playerId)
  if (pIdx < 0) return state
  const player = state.players[pIdx]

  if (!player.draftPack.includes(pickedId)) {
    return state
  }
  player.draftPickedId = pickedId

  const otherIdx = state.players.findIndex((p) => p.draftPickedId === null)
  if (otherIdx !== -1) {
    state.activePlayerIndex = otherIdx
    return state
  }

  const pushToTargetPool = (p: PlayerState, id: string) => {
    if (state.phase === 'setup_draft_hand_1' || state.phase === 'setup_draft_hand_2') {
      p.draftedCards.push(id)
    } else if (state.phase === 'setup_draft_talent') {
      p.draftedTalents.push(id)
    } else if (state.phase === 'setup_draft_role') {
      p.draftedRoles.push(id)
    } else if (state.phase === 'morning_draft') {
      p.morningCandidates.push(id)
    }
  }

  for (const p of state.players) {
    const pick = p.draftPickedId!
    const idx = p.draftPack.indexOf(pick)
    if (idx >= 0) p.draftPack.splice(idx, 1)
    pushToTargetPool(p, pick)
    p.draftPickedId = null
  }

  if (state.players.length === 2) {
    const pack0 = state.players[0].draftPack
    state.players[0].draftPack = state.players[1].draftPack
    state.players[1].draftPack = pack0
  }

  if (state.players.every((p) => p.draftPack.length === 1)) {
    for (const p of state.players) {
      const lastId = p.draftPack.pop()!
      pushToTargetPool(p, lastId)
    }
  }

  if (state.players.some((p) => p.draftPack.length > 0)) {
    state.activePlayerIndex = state.firstPlayerIndex
    return state
  }

  // 当前步轮抽全部完成，推进至下一步
  if (state.phase === 'setup_draft_hand_1') {
    const r2PackSize = Math.min(
      config.setupDraftHandSize,
      Math.floor((state.drawPile.length + state.discardPile.length) / 2)
    )
    if (r2PackSize <= 1) {
      for (const p of state.players) {
        p.draftedCards.push(...drawCardsMutable(state, r2PackSize))
      }
      state.players[0].draftPack = [...state.players[0].initialDealtTalents]
      state.players[1].draftPack = [...state.players[1].initialDealtTalents]
      state.phase = 'setup_draft_talent'
      state.activePlayerIndex = 0
      state.logs.push('起始手牌分发完毕，进入天赋轮抽')
    } else {
      state.players[0].draftPack = drawCardsMutable(state, r2PackSize)
      state.players[1].draftPack = drawCardsMutable(state, r2PackSize)
      state.phase = 'setup_draft_hand_2'
      state.activePlayerIndex = 1
      state.logs.push('进入第 2 轮起始手牌轮抽')
    }
  } else if (state.phase === 'setup_draft_hand_2') {
    state.players[0].draftPack = [...state.players[0].initialDealtTalents]
    state.players[1].draftPack = [...state.players[1].initialDealtTalents]
    state.phase = 'setup_draft_talent'
    state.activePlayerIndex = 0
    state.logs.push('起始手牌轮抽完毕，进入天赋轮抽')
  } else if (state.phase === 'setup_draft_talent') {
    state.players[0].draftPack = [...state.players[0].initialDealtRoles]
    state.players[1].draftPack = [...state.players[1].initialDealtRoles]
    state.phase = 'setup_draft_role'
    state.activePlayerIndex = 1
    state.logs.push('天赋轮抽完毕，进入角色轮抽')
  } else if (state.phase === 'setup_draft_role') {
    const pickRoleCount = state.dualRoleMode ? 2 : 1
    for (const p of state.players) {
      p.setupSelection.roleIds = p.draftedRoles.slice(0, pickRoleCount)
      p.setupSelection.roleId = p.setupSelection.roleIds[0] ?? null
      p.setupSelection.talentIds = p.draftedTalents.slice(0, config.setupPickTalentsCount)
    }
    state.phase = 'setup_select'
    state.activePlayerIndex = 0
    state.logs.push('三步轮抽全部完成：请双方确认选配并购买起始手牌')
  } else if (state.phase === 'morning_draft') {
    state.phase = 'morning_buy'
    state.activePlayerIndex = state.firstPlayerIndex
    state.logs.push(`第 ${state.day} 天晨间轮抽完毕：请选择购买手牌`)
  }

  return state
}

function normalizeRoleSelection(roleInput: string | string[] | null): string[] {
  if (Array.isArray(roleInput)) {
    return roleInput.filter(Boolean)
  }
  return roleInput ? [roleInput] : []
}

export function getRolesBaseStartingStamina(
  roleIds: string[],
  dualRoleMode: boolean,
  config: BalanceConfig = BALANCE_CONFIG
): number {
  const roles = roleIds.map((id) => ROLE_MAP[id]).filter(Boolean)
  if (roles.length === 0) return 0
  const sum = roles.reduce((acc, r) => acc + r.startingStamina, 0)
  if (dualRoleMode && roles.length >= 2) {
    return Math.max(0, sum - config.dualRoleStaminaDeduction)
  }
  return sum
}

export function getSetupPreviewStamina(
  roleInput: string | string[] | null,
  talentIds: string[],
  dualRoleMode: boolean = false,
  config: BalanceConfig = BALANCE_CONFIG
): number {
  const roleIds = normalizeRoleSelection(roleInput)
  let total = getRolesBaseStartingStamina(roleIds, dualRoleMode, config)
  for (const rid of roleIds) {
    const r = ROLE_MAP[rid]
    if (r?.startingResources?.stamina) {
      total += r.startingResources.stamina
    }
  }
  for (const tid of talentIds) {
    const t = TALENT_MAP[tid]
    if (t?.effect.resourcesGain?.stamina) {
      total += t.effect.resourcesGain.stamina
    }
  }
  return total
}

const ALL_ATTRIBUTE_KEYS: AttributeKey[] = [
  'physique',
  'compute',
  'charm',
  'freedom',
  'perception',
  'scheme'
]

/**
 * 计算开局界面顶部单一面板的实时合并预览状态（严格与 confirmSetupSelection 公式一致）
 */
export function buildSetupPreviewPlayer(
  basePlayer: PlayerState,
  mode: GameMode,
  dualRoleMode: boolean,
  roleInput: string | string[] | null,
  talentIds: string[],
  boughtCardIds: string[],
  config: BalanceConfig = BALANCE_CONFIG
): PlayerState {
  const preview = structuredClone(basePlayer)
  const roleIds = normalizeRoleSelection(roleInput)
  const chosenRoles = roleIds.map((rid) => ROLE_MAP[rid]).filter(Boolean)

  preview.roleIds = chosenRoles.map((r) => r.id)
  preview.roleId = preview.roleIds[0] ?? null
  preview.talentIds = [...talentIds]

  const initExp =
    mode === 'solo'
      ? config.soloInitialExpValue ?? config.initialExpValue
      : config.initialExpValue

  preview.expValue = initExp
  preview.bond = config.initialBond
  preview.sanity =
    chosenRoles.length > 0
      ? Math.floor(
          chosenRoles.reduce((acc, r) => acc + r.startingSanity, 0) /
            chosenRoles.length
        )
      : 0

  preview.attributes = {
    physique: 0,
    compute: 0,
    charm: 0,
    freedom: 0,
    perception: 0,
    scheme: 0
  }
  preview.resources = {
    stamina: getRolesBaseStartingStamina(preview.roleIds, dualRoleMode, config),
    psy: 0,
    trust: 0,
    opp: 0,
    clue: 0,
    hazard: 0
  }

  // 先对所选全部角色的初始六门属性做代数求和，求和后再统一按底限截断
  const roleAttrSum: Record<AttributeKey, number> = {
    physique: 0,
    compute: 0,
    charm: 0,
    freedom: 0,
    perception: 0,
    scheme: 0
  }
  for (const role of chosenRoles) {
    if (role.startingAttributes) {
      for (const k of ALL_ATTRIBUTE_KEYS) {
        roleAttrSum[k] += role.startingAttributes[k] ?? 0
      }
    }
    if (role.startingResources) {
      for (const k of Object.keys(role.startingResources) as ResourceKey[]) {
        preview.resources[k] += role.startingResources[k] ?? 0
      }
    }
  }
  for (const k of ALL_ATTRIBUTE_KEYS) {
    const minVal = k === 'physique' ? config.minPhysique : 0
    preview.attributes[k] = Math.max(minVal, roleAttrSum[k])
  }

  // 叠加所选天赋的即时数值与标志效果
  for (const tid of talentIds) {
    const talent = TALENT_MAP[tid]
    if (!talent) continue
    const ef = talent.effect
    if (ef.sanitySpend && chosenRoles.length > 0) {
      preview.sanity = Math.max(0, preview.sanity - ef.sanitySpend)
    }
    if (ef.sanityGain && chosenRoles.length > 0) {
      preview.sanity = Math.min(config.maxSanity, preview.sanity + ef.sanityGain)
    }
    if (ef.bondLose) {
      preview.bond = Math.max(0, preview.bond - ef.bondLose)
    }
    if (ef.bondGain) {
      preview.bond = Math.min(config.maxBond, preview.bond + ef.bondGain)
    }
    if (ef.expValue) {
      preview.expValue += ef.expValue
    }
    if (ef.advanceAuthority) {
      preview.expValue += ef.advanceAuthority
    }
    if (ef.lightOuterMapNodes || ef.lightMapNodes) {
      preview.expValue += (ef.lightOuterMapNodes ?? 0) + (ef.lightMapNodes ?? 0)
    }
    if (ef.attributes) {
      for (const k of ALL_ATTRIBUTE_KEYS) {
        if (ef.attributes[k] !== undefined) {
          const minVal = k === 'physique' ? config.minPhysique : 0
          preview.attributes[k] = Math.max(
            minVal,
            preview.attributes[k] + (ef.attributes[k] ?? 0)
          )
        }
      }
    }
    if (ef.resourcesGain) {
      for (const k of Object.keys(ef.resourcesGain) as ResourceKey[]) {
        preview.resources[k] += ef.resourcesGain[k] ?? 0
      }
    }
  }

  preview.resources.opp += Math.max(0, preview.attributes.freedom)
  preview.resources.stamina -= boughtCardIds.length * config.cardBuyCost
  preview.hand = [...boughtCardIds]

  return preview
}

export function validateSetupSelection(
  player: PlayerState,
  roleInput: string | string[] | null,
  talentIds: string[],
  boughtCardIds: string[],
  config: BalanceConfig = BALANCE_CONFIG,
  dualRoleMode: boolean = false
): { ok: boolean, reason?: string, remainingStamina: number } {
  const roleIds = normalizeRoleSelection(roleInput)
  const requiredRoles = Math.min(dualRoleMode ? 2 : 1, player.draftedRoles.length)

  if (
    roleIds.length !== requiredRoles ||
    new Set(roleIds).size !== requiredRoles ||
    roleIds.some((id) => !player.draftedRoles.includes(id))
  ) {
    return {
      ok: false,
      reason: `请选择 ${requiredRoles} 名角色`,
      remainingStamina: 0
    }
  }

  const requiredTalents = Math.min(config.setupPickTalentsCount, player.draftedTalents.length)
  if (
    talentIds.length !== requiredTalents ||
    new Set(talentIds).size !== requiredTalents ||
    talentIds.some((id) => !player.draftedTalents.includes(id))
  ) {
    return {
      ok: false,
      reason: `请选择 ${requiredTalents} 张天赋`,
      remainingStamina: 0
    }
  }
  if (boughtCardIds.some((cid) => !player.draftedCards.includes(cid))) {
    return { ok: false, reason: '包含非候选起始牌', remainingStamina: 0 }
  }

  const startSta = getSetupPreviewStamina(roleIds, talentIds, dualRoleMode, config)
  const cost = boughtCardIds.length * config.cardBuyCost
  const remaining = startSta - cost
  if (remaining < 0) {
    return {
      ok: false,
      reason: '起始体力不足以支付所勾选的手牌费用',
      remainingStamina: remaining
    }
  }

  return { ok: true, remainingStamina: remaining }
}

export function confirmSetupSelection(
  prevState: GameState,
  playerId: string,
  roleInput: string | string[] | null,
  talentIds: string[],
  boughtCardIds: string[],
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  if (state.phase !== 'setup_select') return state

  const pIdx = state.players.findIndex((p) => p.id === playerId)
  if (pIdx < 0) return state
  const player = state.players[pIdx]

  const roleIds = normalizeRoleSelection(roleInput)
  const check = validateSetupSelection(
    player,
    roleIds,
    talentIds,
    boughtCardIds,
    config,
    state.dualRoleMode
  )
  if (!check.ok) return state

  player.setupSelection = {
    roleId: roleIds[0] ?? null,
    roleIds: [...roleIds],
    talentIds: [...talentIds],
    boughtCardIds: [...boughtCardIds],
    confirmed: true
  }

  const nextUnconfirmed = state.players.findIndex((p) => !p.setupSelection.confirmed)
  if (nextUnconfirmed !== -1) {
    state.activePlayerIndex = nextUnconfirmed
    return state
  }

  const initExp =
    state.mode === 'solo'
      ? config.soloInitialExpValue ?? config.initialExpValue
      : config.initialExpValue

  // 所有人已确认，统一结算角色（支持单角色或双角色叠加）、天赋与买牌扣费
  for (const p of state.players) {
    const sel = p.setupSelection
    const chosenRoles = sel.roleIds.map((rid) => ROLE_MAP[rid]).filter(Boolean)
    p.roleIds = chosenRoles.map((r) => r.id)
    p.roleId = p.roleIds[0] ?? null
    p.talentIds = [...sel.talentIds]

    const avgSanity = Math.floor(
      chosenRoles.reduce((acc, r) => acc + r.startingSanity, 0) /
        Math.max(1, chosenRoles.length)
    )
    p.sanity = avgSanity
    p.bond = config.initialBond
    p.expValue = initExp
    p.resources.stamina = getRolesBaseStartingStamina(
      p.roleIds,
      state.dualRoleMode,
      config
    )

    const roleAttrSum: Record<AttributeKey, number> = {
      physique: 0,
      compute: 0,
      charm: 0,
      freedom: 0,
      perception: 0,
      scheme: 0
    }
    for (const role of chosenRoles) {
      if (role.startingAttributes) {
        for (const k of ALL_ATTRIBUTE_KEYS) {
          roleAttrSum[k] += role.startingAttributes[k] ?? 0
        }
      }
      if (role.startingResources) {
        for (const k of Object.keys(role.startingResources) as ResourceKey[]) {
          p.resources[k] += role.startingResources[k] ?? 0
        }
      }
    }
    for (const k of ALL_ATTRIBUTE_KEYS) {
      const minVal = k === 'physique' ? config.minPhysique : 0
      p.attributes[k] = Math.max(minVal, p.attributes[k] + roleAttrSum[k])
    }

    for (const tid of sel.talentIds) {
      const talent = TALENT_MAP[tid]
      if (talent) {
        applyEffectMutable(state, p, talent.effect, config, talent.name, undefined, 'talent')
      }
    }

    // 开局第 1 天初始【机会】按角色与天赋叠加后的初始【自由】发放（再保留即时赠送的额外机会）
    p.resources.opp += Math.max(0, p.attributes.freedom)

    const boughtSet = new Set(sel.boughtCardIds)
    const buyCost = sel.boughtCardIds.length * config.cardBuyCost
    p.resources.stamina -= buyCost
    ensureStatsMutable(state, p.id).staminaSpent += buyCost

    for (const cid of p.draftedCards) {
      if (boughtSet.has(cid)) {
        p.hand.push(cid)
      } else {
        state.discardPile.push(cid)
      }
    }

    const roleNames = chosenRoles.map((r) => `【${r.name}】`).join(' + ')
    recordMomentMutable(
      state,
      p.id,
      'role',
      `作为 ${chosenRoles.map((r) => r.name).join(' · ')} 苏醒`
    )
    state.logs.push(
      `${p.name} 选定 ${roleNames}，购入 ${sel.boughtCardIds.length} 张起始手牌，剩余体力 ${p.resources.stamina}`
    )
  }

  state.day = 1
  state.phase = 'day_action'
  state.activePlayerIndex = state.firstPlayerIndex
  state.isSetupResolution = true
  drainDeferredQueueMutable(state, config)
  if (state.pendingPrompt === null && state.deferredQueue.length === 0) {
    state.isSetupResolution = false
    recordDailySnapshotMutable(state, config, '开局')
  }
  state.logs.push('第 1 天开始：进入日间阶段')
  return state
}

export function confirmMorningBuy(
  prevState: GameState,
  playerId: string,
  boughtCardIds: string[],
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  if (state.phase !== 'morning_buy') return state

  const pIdx = state.players.findIndex((p) => p.id === playerId)
  if (pIdx < 0) return state
  const player = state.players[pIdx]

  if (boughtCardIds.some((cid) => !player.morningCandidates.includes(cid))) {
    return state
  }
  const totalCost = boughtCardIds.length * config.cardBuyCost
  if (player.resources.stamina < totalCost) {
    return state
  }

  player.morningSelection = {
    boughtCardIds: [...boughtCardIds],
    confirmed: true
  }

  const nextUnconfirmed = state.players.findIndex((p) => !p.morningSelection.confirmed)
  if (nextUnconfirmed !== -1) {
    state.activePlayerIndex = nextUnconfirmed
    return state
  }

  for (const p of state.players) {
    const boughtSet = new Set(p.morningSelection.boughtCardIds)
    const cost = p.morningSelection.boughtCardIds.length * config.cardBuyCost
    p.resources.stamina -= cost
    ensureStatsMutable(state, p.id).staminaSpent += cost
    for (const cid of p.morningCandidates) {
      if (boughtSet.has(cid)) {
        p.hand.push(cid)
      } else {
        state.discardPile.push(cid)
      }
    }
    p.morningCandidates = []
    p.morningSelection = { boughtCardIds: [], confirmed: false }
    state.logs.push(
      `${p.name} 在晨间购入 ${boughtSet.size} 张手牌，消耗 ${cost} 点体力`
    )
  }

  state.phase = 'day_action'
  state.activePlayerIndex = state.firstPlayerIndex
  state.logs.push(`第 ${state.day} 天进入日间阶段`)
  return state
}

export function getPanelMaxSeats(
  panelDef: AutonomyPanelDef,
  config: BalanceConfig = BALANCE_CONFIG
): number {
  return panelDef.maxSeats ?? config.maxSeatsPerPanel
}

export function getMapNodeSanityCost(
  state: GameState,
  node: MapNodeDef,
  config: BalanceConfig = BALANCE_CONFIG,
  authorityBoost: number = 0
): number {
  const effAuth = state.tracks.authority + authorityBoost
  if (node.ring === 2 && effAuth < config.midRingAuthorityReq) {
    return config.midRingSanityPenalty
  }
  if (node.ring === 3 && effAuth < config.coreRingAuthorityReq) {
    return config.coreRingSanityPenalty
  }
  return 0
}

export function getValidNextMapNodes(
  state: GameState,
  player: PlayerState,
  config: BalanceConfig = BALANCE_CONFIG,
  reservedSanity: number = 0,
  outerRingOnly: boolean = false,
  authorityBoost: number = 0
): MapNodeDef[] {
  const nodeMap = new Map(config.mapNodes.map((n) => [n.id, n]))
  const availableSanity = player.sanity - reservedSanity

  const ownAnchorTag = player.id === 'p2' ? 'p2' : 'p1'
  const ownConnectedIds = new Set<string>()
  for (const n of config.mapNodes) {
    if (n.isStartAnchor === ownAnchorTag) {
      ownConnectedIds.add(n.id)
    }
    if (state.mapNodeOwners[n.id] === player.id) {
      ownConnectedIds.add(n.id)
    }
  }

  const collectAdjacentUnlit = (connectedSet: Set<string>): MapNodeDef[] => {
    const candidateIds = new Set<string>()
    for (const cid of connectedSet) {
      const node = nodeMap.get(cid)
      if (!node) continue
      for (const nbId of node.neighbors) {
        const nb = nodeMap.get(nbId)
        if (!nb || nb.isStartAnchor) continue
        if (outerRingOnly && nb.ring !== 1) continue
        if (state.mapNodeOwners[nbId] === undefined) {
          candidateIds.add(nbId)
        }
      }
    }
    return Array.from(candidateIds)
      .map((id) => nodeMap.get(id)!)
      .filter(
        (node) =>
          getMapNodeSanityCost(state, node, config, authorityBoost) <= availableSanity
      )
  }

  return collectAdjacentUnlit(ownConnectedIds)
}

function spendPlayerSanityMutable(
  state: GameState,
  player: PlayerState,
  amount: number,
  triggerRoleSanityLoss: boolean
) {
  if (amount <= 0) return
  const before = player.sanity
  player.sanity = Math.max(0, player.sanity - amount)
  const lost = before - player.sanity
  if (lost > 0) {
    const st = ensureStatsMutable(state, player.id)
    st.sanityLost += lost
    if (before > 0 && player.sanity === 0) {
      st.madnessCount += 1
      recordMomentMutable(state, player.id, 'crisis', '理智归零，陷入疯狂状态')
    }
  }
  if (player.sanity < before && triggerRoleSanityLoss) {
    for (const { passive } of getPlayerPassiveEntries(player)) {
      if (passive.onSanityLostGainStamina) {
        player.resources.stamina += passive.onSanityLostGainStamina
        state.logs.push(
          `${player.name} 因理智降低触发角色被动，获得 ${passive.onSanityLostGainStamina} 点体力`
        )
      }
    }
  }
}

function grantBonusTagMutable(
  state: GameState,
  player: PlayerState,
  tag: CardTag
) {
  player.bonusTags.push(tag)
  for (const { passive } of getPlayerPassiveEntries(player)) {
    const trig = passive.onGainBonusTagTrigger
    if (trig && trig.tag === tag) {
      for (const rk of Object.keys(trig.reward) as ResourceKey[]) {
        const add = trig.reward[rk] ?? 0
        if (add > 0) {
          player.resources[rk] += add
          state.logs.push(`${player.name} 获得常驻标志触发被动，额外入账资源`)
        }
      }
    }
  }
}

function advanceAuthorityMutable(
  state: GameState,
  player: PlayerState,
  steps: number,
  config: BalanceConfig
) {
  for (let i = 0; i < steps; i++) {
    if (state.tracks.authority < config.authorityMax) {
      state.tracks.authority += 1
      player.expValue += 1
      ensureStatsMutable(state, player.id).authoritySteps += 1
      state.logs.push(
        `${player.name} 推进 1 格【权限】（${state.tracks.authority}/${config.authorityMax}），实验价值 +1`
      )
    }
  }
}

function advanceChaosMutable(
  state: GameState,
  player: PlayerState,
  steps: number,
  config: BalanceConfig,
  suppressChaosPassiveTrigger: boolean = false
) {
  let advancedAny = false
  for (let i = 0; i < steps; i++) {
    if (state.tracks.chaos < config.chaosMax) {
      state.tracks.chaos += 1
      player.expValue += 1
      ensureStatsMutable(state, player.id).chaosSteps += 1
      advancedAny = true
      state.logs.push(
        `${player.name} 推进 1 格【混乱】（${state.tracks.chaos}/${config.chaosMax}），实验价值 +1`
      )
      for (const bonus of config.chaosTrackBonuses) {
        if (
          bonus.step === state.tracks.chaos &&
          !state.claimedChaosSteps.includes(bonus.step)
        ) {
          state.claimedChaosSteps.push(bonus.step)
          state.logs.push(`${player.name} 触发【混乱】第 ${bonus.step} 格先手收获`)
          const useFallback =
            Boolean(bonus.reward.advanceAuthority) &&
            state.tracks.authority >= config.authorityMax &&
            Boolean(bonus.fallbackReward)
          applyEffectMutable(
            state,
            player,
            useFallback ? bonus.fallbackReward! : bonus.reward,
            config,
            `混乱轨道第 ${bonus.step} 格`,
            undefined,
            'board'
          )
        }
      }
    }
  }

  if (advancedAny && !suppressChaosPassiveTrigger) {
    for (const { passive } of getPlayerPassiveEntries(player)) {
      if (passive.onSchemeOrAdvanceChaosGainHazard) {
        player.resources.hazard += passive.onSchemeOrAdvanceChaosGainHazard
        state.logs.push(
          `${player.name} 推进混乱触发被动，获得 ${passive.onSchemeOrAdvanceChaosGainHazard} 点隐患`
        )
      }
    }
  }
}

function lightSpecificMapNodeMutable(
  state: GameState,
  player: PlayerState,
  nodeId: string,
  config: BalanceConfig
) {
  const node = config.mapNodes.find((n) => n.id === nodeId)
  if (!node || node.isStartAnchor || state.mapNodeOwners[nodeId] !== undefined) {
    return
  }

  const sanityCost = getMapNodeSanityCost(state, node, config)
  if (sanityCost > 0) {
    state.logs.push(
      `${player.name} 强行越权探索【${node.name}】，额外扣除 ${sanityCost} 点理智`
    )
    spendPlayerSanityMutable(state, player, sanityCost, true)
  }

  const hadMidBefore =
    node.ring === 2 &&
    Object.entries(state.mapNodeOwners).some(
      ([nid, oid]) =>
        oid === player.id && config.mapNodes.find((n) => n.id === nid)?.ring === 2
    )

  state.mapNodeOwners[nodeId] = player.id
  if (node.ring === 2 && !hadMidBefore) {
    recordMomentMutable(state, player.id, 'ring', `首次踏入中环 · ${node.name}`)
  } else if (node.ring === 3) {
    recordMomentMutable(state, player.id, 'ring', `突入核心中枢 · ${node.name}`)
  }

  if (state.tracks.route < config.routeMax) {
    state.tracks.route += 1
    player.expValue += 1
    ensureStatsMutable(state, player.id).routeSteps += 1
    state.logs.push(
      `${player.name} 点亮地图节点【${node.name}】，推进【路线】（${state.tracks.route}/${config.routeMax}），实验价值 +1`
    )
  } else {
    state.logs.push(`${player.name} 点亮地图节点【${node.name}】`)
  }

  if (node.reward) {
    applyEffectMutable(state, player, node.reward, config, node.name, undefined, 'board')
  }

  // C57 等点亮地图节点被动触发器
  for (const { passive } of getPlayerPassiveEntries(player)) {
    if (passive.onLightMapNode) {
      player.resources.stamina += passive.onLightMapNode.staminaGain
      if (
        (node.ring === 2 || node.ring === 3) &&
        passive.onLightMapNode.innerRingClueGain
      ) {
        player.resources.clue += passive.onLightMapNode.innerRingClueGain
      }
    }
  }
}

function placeFreeRelationSeatMutable(
  state: GameState,
  player: PlayerState,
  panelId: string,
  config: BalanceConfig
) {
  const panelDef = config.autonomyPanels.find((p) => p.id === panelId)
  const panelState = state.autonomyPanels[panelId]
  if (!panelDef || !panelState) return
  if (panelState.seats.includes(player.id)) return
  if (panelState.seats.length >= getPanelMaxSeats(panelDef, config)) return

  panelState.seats.push(player.id)
  ensureStatsMutable(state, player.id).relationsBuilt += 1
  recordMomentMutable(
    state,
    player.id,
    'relation',
    panelDef.category === 'person'
      ? `与${panelDef.name}打好关系`
      : `购买${panelDef.name}地图`
  )
  if (panelState.cursorIndex < panelState.seats.length) {
    panelState.cursorIndex = panelState.seats.length
  }

  const freedomBefore = player.attributes.freedom
  if (panelDef.relationReward.grantTag) {
    grantBonusTagMutable(state, player, panelDef.relationReward.grantTag)
  }
  if (panelDef.relationReward.effect) {
    applyEffectMutable(
      state,
      player,
      panelDef.relationReward.effect,
      config,
      panelDef.name,
      undefined,
      'board'
    )
  }

  // 若在开局配置解析阶段通过 T12 选了天空之树提升自由，同步补齐第 1 天初始机会
  if (state.isSetupResolution && player.attributes.freedom > freedomBefore) {
    player.resources.opp += player.attributes.freedom - freedomBefore
  }

  state.logs.push(`${player.name} 免费在【${panelDef.name}】放置个人常驻标记`)
}

function enqueueTask(state: GameState, task: DeferredTask) {
  state.deferredQueue.push(task)
  state.deferredQueue.sort((a, b) => a.priority - b.priority)
}

function applyEffectMutable(
  state: GameState,
  player: PlayerState,
  effect: EffectSpec,
  config: BalanceConfig,
  sourceLabel: string,
  selfCardId?: string,
  sourceKind: EffectSourceKind = 'card',
  suppressChaosPassiveTrigger: boolean = false
) {
  if (effect.sanitySpend) {
    spendPlayerSanityMutable(
      state,
      player,
      effect.sanitySpend,
      sourceKind === 'card'
    )
  }
  if (effect.resourcesSpend) {
    for (const k of Object.keys(effect.resourcesSpend) as ResourceKey[]) {
      player.resources[k] = Math.max(0, player.resources[k] - (effect.resourcesSpend[k] ?? 0))
    }
  }
  if (effect.spendSelfTokens && selfCardId) {
    player.cardTokens[selfCardId] = Math.max(
      0,
      (player.cardTokens[selfCardId] ?? 0) - effect.spendSelfTokens
    )
  }

  // 妥协扣减羁绊：宽容降到 0，归 0 后仍照常生效
  if (effect.bondLose) {
    player.bond = Math.max(0, player.bond - effect.bondLose)
  }
  if (effect.bondGain) {
    player.bond = Math.min(config.maxBond, player.bond + effect.bondGain)
  }
  if (effect.sanityGain) {
    player.sanity = Math.min(config.maxSanity, player.sanity + effect.sanityGain)
  }
  if (effect.expValue) {
    player.expValue += effect.expValue
  }

  if (effect.attributes) {
    for (const k of Object.keys(effect.attributes) as AttributeKey[]) {
      const minVal = k === 'physique' ? config.minPhysique : 0
      player.attributes[k] = Math.max(minVal, player.attributes[k] + (effect.attributes[k] ?? 0))
    }
  }

  if (effect.resourcesGain) {
    for (const k of Object.keys(effect.resourcesGain) as ResourceKey[]) {
      player.resources[k] += effect.resourcesGain[k] ?? 0
    }
  }

  if (effect.scaledGain) {
    const sg = effect.scaledGain
    let factor = 0
    if (sg.perTag) {
      const tags = countPlayerInPlayTags(player)
      factor = tags[sg.perTag]
    } else if (sg.perAllSpendResource) {
      factor = player.resources[sg.perAllSpendResource]
      player.resources[sg.perAllSpendResource] = 0
    }
    const delta = factor * sg.amount
    if (delta > 0) {
      if (sg.resource === 'sanity') {
        player.sanity = Math.min(config.maxSanity, player.sanity + delta)
      } else if (sg.resource === 'expValue') {
        player.expValue += delta
      } else {
        player.resources[sg.resource] += delta
      }
    }
  }

  if (effect.addSelfTokens && selfCardId) {
    player.cardTokens[selfCardId] = (player.cardTokens[selfCardId] ?? 0) + effect.addSelfTokens
  }

  if (effect.extraAutonomyLimit) {
    player.extraAutonomyLimit += effect.extraAutonomyLimit
  }

  if (effect.advanceAuthority) {
    advanceAuthorityMutable(state, player, effect.advanceAuthority, config)
  }

  if (effect.advanceChaos) {
    advanceChaosMutable(
      state,
      player,
      effect.advanceChaos,
      config,
      suppressChaosPassiveTrigger
    )
  }

  if (effect.drawCards) {
    const drawn = drawCardsMutable(state, effect.drawCards)
    player.hand.push(...drawn)
  }

  if (effect.chooseOne && effect.chooseOne.length > 0) {
    enqueueTask(state, {
      priority: PRIORITY.CHOOSE_EFFECT,
      playerId: player.id,
      kind: 'choose_effect',
      options: effect.chooseOne,
      sourceLabel
    })
  }

  if (effect.burstResource) {
    enqueueTask(state, {
      priority: PRIORITY.BURST_RESOURCE,
      playerId: player.id,
      kind: 'burst_resource',
      burstSpec: effect.burstResource,
      sourceLabel
    })
  }

  if (effect.freeRelationCategory) {
    enqueueTask(state, {
      priority: PRIORITY.FREE_RELATION,
      playerId: player.id,
      kind: 'free_autonomy_relation',
      relationCategory: effect.freeRelationCategory,
      sourceLabel
    })
  }

  if (effect.addAnyItemTokens) {
    enqueueTask(state, {
      priority: PRIORITY.SELECT_ITEM_TOKEN,
      playerId: player.id,
      kind: 'add_any_item_token',
      amount: effect.addAnyItemTokens,
      sourceLabel
    })
  }

  if (effect.lightOuterMapNodes) {
    for (let i = 0; i < effect.lightOuterMapNodes; i++) {
      enqueueTask(state, {
        priority: PRIORITY.LIGHT_MAP_NODE,
        playerId: player.id,
        kind: 'light_outer_map_node',
        sourceLabel
      })
    }
  }

  if (effect.lightMapNodes) {
    for (let i = 0; i < effect.lightMapNodes; i++) {
      enqueueTask(state, {
        priority: PRIORITY.LIGHT_MAP_NODE,
        playerId: player.id,
        kind: 'light_map_node',
        sourceLabel
      })
    }
  }

  if (effect.lookTopPickOne) {
    enqueueTask(state, {
      priority: PRIORITY.LOOK_TOP_PICK_ONE,
      playerId: player.id,
      kind: 'look_top_pick_one',
      amount: effect.lookTopPickOne,
      sourceLabel
    })
  }

  if (effect.salvageFromDiscard) {
    enqueueTask(state, {
      priority: PRIORITY.SALVAGE_DISCARD,
      playerId: player.id,
      kind: 'salvage_discard',
      amount: effect.salvageFromDiscard,
      sourceLabel
    })
  }

  if (effect.drawThenDiscard) {
    enqueueTask(state, {
      priority: PRIORITY.DRAW_THEN_DISCARD,
      playerId: player.id,
      kind: 'draw_then_discard',
      amount: effect.drawThenDiscard,
      sourceLabel
    })
  }

  if (effect.peekTopBuyCount && effect.peekTopBuyCount > 1) {
    enqueueTask(state, {
      priority: PRIORITY.PEEK_TOP_BUY,
      playerId: player.id,
      kind: 'peek_buy_cards',
      amount: effect.peekTopBuyCount,
      sourceLabel
    })
  } else if (effect.peekTopBuyOrDiscard || effect.peekTopBuyCount === 1) {
    enqueueTask(state, {
      priority: PRIORITY.PEEK_TOP_BUY,
      playerId: player.id,
      kind: 'peek_top_buy',
      sourceLabel
    })
  }
}

function drainDeferredQueueMutable(state: GameState, config: BalanceConfig) {
  while (state.pendingPrompt === null && state.deferredQueue.length > 0) {
    const task = state.deferredQueue.shift()!
    const player = state.players.find((p) => p.id === task.playerId)
    if (!player) continue

    if (task.kind === 'reset_panel_cursor') {
      const panel = task.panelId ? state.autonomyPanels[task.panelId] : undefined
      if (panel) {
        panel.cursorIndex = Math.min(6, panel.seats.length)
      }
      continue
    }

    if (task.kind === 'choose_effect') {
      const opts = task.options ?? []
      if (opts.length === 0) continue
      if (opts.length === 1) {
        applyEffectMutable(state, player, opts[0].effect, config, task.sourceLabel)
        continue
      }
      state.pendingPrompt = {
        kind: 'choose_effect',
        playerId: player.id,
        options: opts,
        sourceLabel: task.sourceLabel
      }
      break
    }

    if (task.kind === 'burst_resource') {
      const bs = task.burstSpec
      if (!bs) continue
      const avail = player.resources[bs.resource]
      if (avail < bs.min) continue
      const maxAllow = Math.min(bs.max, avail)
      if (maxAllow === bs.min) {
        player.resources[bs.resource] -= bs.min
        player.resources.stamina += bs.min * bs.staminaPerUnit
        if (bs.bonusDrawAtLeast && bs.min >= bs.bonusDrawAtLeast) {
          player.hand.push(...drawCardsMutable(state, 1))
        }
        continue
      }
      state.pendingPrompt = {
        kind: 'choose_burst_amount',
        playerId: player.id,
        resource: bs.resource,
        min: bs.min,
        max: maxAllow,
        staminaPerUnit: bs.staminaPerUnit,
        bonusDrawAtLeast: bs.bonusDrawAtLeast,
        sourceLabel: task.sourceLabel
      }
      break
    }

    if (task.kind === 'free_autonomy_relation') {
      const eligible = config.autonomyPanels.filter((pd) => {
        const ps = state.autonomyPanels[pd.id]
        if (!ps || ps.seats.includes(player.id)) return false
        if (ps.seats.length >= getPanelMaxSeats(pd, config)) return false
        if (task.relationCategory === 'person_except_ye') {
          return pd.category === 'person' && pd.id !== 'teacher_ye'
        }
        return pd.category === 'place'
      })
      if (eligible.length === 0) continue
      if (eligible.length === 1) {
        placeFreeRelationSeatMutable(state, player, eligible[0].id, config)
        continue
      }
      state.pendingPrompt = {
        kind: 'select_autonomy_panel',
        playerId: player.id,
        validPanelIds: eligible.map((p) => p.id),
        sourceLabel: task.sourceLabel
      }
      break
    }

    if (task.kind === 'add_any_item_token') {
      const itemBlues = player.inPlayBlues.filter((cid) => CARD_MAP[cid]?.hasItemTokens)
      if (itemBlues.length === 0) {
        continue
      }
      if (itemBlues.length === 1) {
        const targetId = itemBlues[0]
        const add = task.amount ?? 1
        player.cardTokens[targetId] = (player.cardTokens[targetId] ?? 0) + add
        state.logs.push(
          `${player.name} 在【${CARD_MAP[targetId].name}】上放置了 ${add} 枚标记`
        )
        continue
      }
      state.pendingPrompt = {
        kind: 'select_item_card',
        playerId: player.id,
        validCardIds: itemBlues,
        tokensToAdd: task.amount ?? 1,
        sourceLabel: task.sourceLabel
      }
      break
    }

    if (task.kind === 'light_outer_map_node' || task.kind === 'light_map_node') {
      const outerOnly = task.kind === 'light_outer_map_node'
      const validNodes = getValidNextMapNodes(state, player, config, 0, outerOnly)
      if (validNodes.length === 0) {
        continue
      }
      state.pendingPrompt = {
        kind: 'select_map_node',
        playerId: player.id,
        validNodeIds: validNodes.map((n) => n.id),
        sourceLabel: task.sourceLabel
      }
      break
    }

    if (task.kind === 'look_top_pick_one') {
      const n = task.amount ?? 2
      const drawn = drawCardsMutable(state, n)
      if (drawn.length === 0) continue
      if (drawn.length === 1) {
        player.hand.push(drawn[0])
        state.logs.push(`${player.name} 将牌堆顶仅剩的 1 张牌纳入手牌`)
        continue
      }
      state.pendingPrompt = {
        kind: 'peek_pick_one',
        playerId: player.id,
        candidateCardIds: drawn,
        sourceLabel: task.sourceLabel
      }
      break
    }

    if (task.kind === 'salvage_discard') {
      const n = task.amount ?? 1
      if (state.discardPile.length === 0 || n <= 0) {
        state.logs.push(`${player.name} 翻找公共弃牌堆，但当前弃牌堆为空`)
        continue
      }
      const rng = new SeededRng(state.rngState)
      const shuffledDiscard = rng.shuffle(state.discardPile)
      state.rngState = rng.getState()
      const candidates = shuffledDiscard.slice(0, Math.min(n, shuffledDiscard.length))

      if (candidates.length === 1) {
        const picked = candidates[0]
        const idx = state.discardPile.indexOf(picked)
        if (idx >= 0) state.discardPile.splice(idx, 1)
        player.hand.push(picked)
        state.logs.push(`${player.name} 从公共弃牌堆取回 1 张手牌`)
        continue
      }

      state.pendingPrompt = {
        kind: 'salvage_discard',
        playerId: player.id,
        candidateCardIds: candidates,
        sourceLabel: task.sourceLabel
      }
      break
    }

    if (task.kind === 'draw_then_discard') {
      const count = task.amount ?? 1
      const drawn = drawCardsMutable(state, count)
      player.hand.push(...drawn)
      if (player.hand.length === 0) {
        continue
      }
      state.pendingPrompt = {
        kind: 'discard_hand',
        playerId: player.id,
        count: Math.min(count, player.hand.length),
        sourceLabel: task.sourceLabel
      }
      break
    }

    if (task.kind === 'peek_buy_cards') {
      const count = task.amount ?? 2
      const drawn = drawCardsMutable(state, count)
      if (drawn.length === 0) continue
      if (drawn.length === 1) {
        state.pendingPrompt = {
          kind: 'peek_top_buy',
          playerId: player.id,
          cardId: drawn[0],
          buyCost: config.cardBuyCost,
          sourceLabel: task.sourceLabel
        }
        break
      }
      state.pendingPrompt = {
        kind: 'peek_buy_cards',
        playerId: player.id,
        cardIds: drawn,
        buyCost: config.cardBuyCost,
        sourceLabel: task.sourceLabel
      }
      break
    }

    if (task.kind === 'peek_top_buy') {
      const drawn = drawCardsMutable(state, 1)
      if (drawn.length === 0) continue
      const topCardId = drawn[0]
      state.pendingPrompt = {
        kind: 'peek_top_buy',
        playerId: player.id,
        cardId: topCardId,
        buyCost: config.cardBuyCost,
        sourceLabel: task.sourceLabel
      }
      break
    }
  }
}

function finalizeSingleDayActionIfIdleMutable(state: GameState) {
  if (state.phase !== 'day_action' || state.pendingPrompt !== null) {
    return
  }
  if (state.isSetupResolution) {
    return
  }
  const activePlayer = state.players[state.activePlayerIndex]
  if (!activePlayer || activePlayer.passedToday) {
    return
  }

  activePlayer.actionsTakenThisTurn += 1
  ensureStatsMutable(state, activePlayer.id).actionsTaken += 1

  if (activePlayer.actionsTakenThisTurn >= 2) {
    activePlayer.actionsTakenThisTurn = 0
    const nextIdx = findNextActivePlayerIndex(state, state.activePlayerIndex)
    if (nextIdx !== -1) {
      state.activePlayerIndex = nextIdx
    }
  }
}

function findNextActivePlayerIndex(state: GameState, fromIdx: number): number {
  const n = state.players.length
  for (let offset = 1; offset <= n; offset++) {
    const idx = (fromIdx + offset) % n
    if (!state.players[idx].passedToday) {
      return idx
    }
  }
  return -1
}

export type PromptResponse =
  | { kind: 'discard_hand', cardIds: string[] }
  | { kind: 'salvage_discard', cardId: string }
  | { kind: 'peek_top_buy', buy: boolean }
  | { kind: 'peek_buy_cards', boughtCardIds: string[] }
  | { kind: 'peek_pick_one', cardId: string }
  | { kind: 'select_map_node', nodeId: string }
  | { kind: 'select_item_card', cardId: string }
  | { kind: 'select_autonomy_panel', panelId: string }
  | { kind: 'choose_effect', optionId: string }
  | { kind: 'choose_burst_amount', amount: number }

export function resolvePendingPrompt(
  prevState: GameState,
  response: PromptResponse,
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  const prompt = state.pendingPrompt
  if (!prompt || prompt.kind !== response.kind) {
    return state
  }

  const player = state.players.find((p) => p.id === prompt.playerId)
  if (!player) return state

  if (prompt.kind === 'discard_hand' && response.kind === 'discard_hand') {
    if (response.cardIds.length !== prompt.count) return state
    if (response.cardIds.some((cid) => !player.hand.includes(cid))) return state

    for (const cid of response.cardIds) {
      const idx = player.hand.indexOf(cid)
      if (idx >= 0) {
        player.hand.splice(idx, 1)
        state.discardPile.push(cid)
      }
    }
    state.logs.push(`${player.name} 弃置 ${response.cardIds.length} 张手牌入公共弃牌堆`)
    state.pendingPrompt = null
  } else if (prompt.kind === 'salvage_discard' && response.kind === 'salvage_discard') {
    if (!prompt.candidateCardIds.includes(response.cardId)) return state
    const idx = state.discardPile.indexOf(response.cardId)
    if (idx >= 0) {
      state.discardPile.splice(idx, 1)
    }
    player.hand.push(response.cardId)
    state.logs.push(`${player.name} 从公共弃牌堆挑回 1 张手牌`)
    state.pendingPrompt = null
  } else if (prompt.kind === 'peek_top_buy' && response.kind === 'peek_top_buy') {
    if (response.buy && player.resources.stamina >= prompt.buyCost) {
      player.resources.stamina -= prompt.buyCost
      player.hand.push(prompt.cardId)
      state.logs.push(`${player.name} 花 ${prompt.buyCost} 点体力买下牌堆顶卡牌`)
    } else {
      state.discardPile.push(prompt.cardId)
      state.logs.push(`${player.name} 未购买牌堆顶卡牌，置入公共弃牌堆`)
    }
    state.pendingPrompt = null
  } else if (prompt.kind === 'peek_buy_cards' && response.kind === 'peek_buy_cards') {
    if (response.boughtCardIds.some((cid) => !prompt.cardIds.includes(cid))) {
      return state
    }
    const boughtSet = new Set(response.boughtCardIds)
    const totalCost = boughtSet.size * prompt.buyCost
    if (player.resources.stamina < totalCost) return state

    player.resources.stamina -= totalCost
    for (const cid of prompt.cardIds) {
      if (boughtSet.has(cid)) {
        player.hand.push(cid)
      } else {
        state.discardPile.push(cid)
      }
    }
    state.logs.push(
      `${player.name} 查看牌顶后买留 ${boughtSet.size} 张，消耗 ${totalCost} 点体力`
    )
    state.pendingPrompt = null
  } else if (prompt.kind === 'peek_pick_one' && response.kind === 'peek_pick_one') {
    if (!prompt.candidateCardIds.includes(response.cardId)) return state
    for (const cid of prompt.candidateCardIds) {
      if (cid === response.cardId) {
        player.hand.push(cid)
      } else {
        state.discardPile.push(cid)
      }
    }
    state.logs.push(`${player.name} 查看牌顶选取 1 张纳入手牌，其余置入公共弃牌堆`)
    state.pendingPrompt = null
  } else if (prompt.kind === 'select_map_node' && response.kind === 'select_map_node') {
    if (!prompt.validNodeIds.includes(response.nodeId)) return state
    state.pendingPrompt = null
    lightSpecificMapNodeMutable(state, player, response.nodeId, config)
  } else if (prompt.kind === 'select_item_card' && response.kind === 'select_item_card') {
    if (!prompt.validCardIds.includes(response.cardId)) return state
    player.cardTokens[response.cardId] =
      (player.cardTokens[response.cardId] ?? 0) + prompt.tokensToAdd
    state.logs.push(
      `${player.name} 在【${CARD_MAP[response.cardId].name}】上放置了 ${prompt.tokensToAdd} 枚标记`
    )
    state.pendingPrompt = null
  } else if (
    prompt.kind === 'select_autonomy_panel' &&
    response.kind === 'select_autonomy_panel'
  ) {
    if (!prompt.validPanelIds.includes(response.panelId)) return state
    state.pendingPrompt = null
    placeFreeRelationSeatMutable(state, player, response.panelId, config)
  } else if (prompt.kind === 'choose_effect' && response.kind === 'choose_effect') {
    const opt = prompt.options.find((o) => o.id === response.optionId)
    if (!opt) return state
    state.pendingPrompt = null
    applyEffectMutable(state, player, opt.effect, config, prompt.sourceLabel)
  } else if (
    prompt.kind === 'choose_burst_amount' &&
    response.kind === 'choose_burst_amount'
  ) {
    const amt = response.amount
    if (
      !Number.isInteger(amt) ||
      amt < prompt.min ||
      amt > prompt.max ||
      player.resources[prompt.resource] < amt
    ) {
      return state
    }
    player.resources[prompt.resource] -= amt
    const staGain = amt * prompt.staminaPerUnit
    player.resources.stamina += staGain
    if (prompt.bonusDrawAtLeast && amt >= prompt.bonusDrawAtLeast) {
      player.hand.push(...drawCardsMutable(state, 1))
    }
    state.logs.push(
      `${player.name} 引爆 ${amt} 点资源，换取 ${staGain} 点体力`
    )
    state.pendingPrompt = null
  }

  drainDeferredQueueMutable(state, config)

  if (state.isSetupResolution) {
    if (state.pendingPrompt === null && state.deferredQueue.length === 0) {
      state.isSetupResolution = false
      state.activePlayerIndex = state.firstPlayerIndex
      recordDailySnapshotMutable(state, config, '开局')
    }
    return state
  }

  if (state.phase === 'day_action') {
    finalizeSingleDayActionIfIdleMutable(state)
  }
  return state
}

// ==================== 日间核心行动与主动角色/物品技能入口 ====================

export function playHandCard(
  prevState: GameState,
  playerId: string,
  cardId: string,
  customPlan?: PaymentPlan,
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  if (state.phase !== 'day_action' || state.pendingPrompt !== null) return state

  const player = state.players[state.activePlayerIndex]
  if (!player || player.id !== playerId || player.passedToday) return state
  if (!player.hand.includes(cardId)) return state

  const card = CARD_MAP[cardId]
  if (!card) return state

  const sanityReserve = card.immediateEffect?.sanitySpend ?? 0
  const authBoost = card.immediateEffect?.advanceAuthority ?? 0
  const needsOuterOnly = (card.immediateEffect?.lightOuterMapNodes ?? 0) > 0
  const needsAnyNode =
    (card.immediateEffect?.lightMapNodes ?? 0) > 0 || needsOuterOnly
  const hasMapNode =
    !needsAnyNode ||
    getValidNextMapNodes(
      state,
      player,
      config,
      sanityReserve,
      needsOuterOnly,
      authBoost
    ).length > 0 ||
    state.tracks.route >= config.routeMax

  const playCheck = canPlayCard(state, player, card, config, hasMapNode)
  if (!playCheck.ok) return state

  const plan = customPlan ?? buildDefaultPaymentPlan(player, card, config)
  const planCheck = validatePaymentPlan(player, card, plan, config)
  if (!planCheck.ok) return state

  // 1. 先扣除支付费用
  player.resources.stamina -= plan.stamina
  player.resources.psy -= plan.psy
  player.resources.trust -= plan.trust
  ensureStatsMutable(state, player.id).staminaSpent += plan.stamina
  if (card.cost >= 16 || (card.pack === 'memory' && card.vp)) {
    recordMomentMutable(state, player.id, 'memory', `打出【${card.name}】`)
  }

  // 2. 先将卡牌从手牌移入对应区域（严格保证入场时序在结算效果与触发器之前）
  const handIdx = player.hand.indexOf(cardId)
  player.hand.splice(handIdx, 1)

  if (card.type === 'green') {
    player.inPlayGreens.push(cardId)
  } else if (card.type === 'blue') {
    player.inPlayBlues.push(cardId)
    if (card.hasItemTokens && player.cardTokens[cardId] === undefined) {
      player.cardTokens[cardId] = 0
    }
  } else {
    // 红牌（事件牌）翻面单独叠放在个人已结算事件区，绝不进公共弃牌堆
    player.settledEvents.push(cardId)
  }

  state.logs.push(
    `${player.name} 打出【${card.name}】（付体力 ${plan.stamina}${plan.psy > 0 ? ` · 异能 ${plan.psy}` : ''}${plan.trust > 0 ? ` · 信任度 ${plan.trust}` : ''}）`
  )

  const chaosBefore = state.tracks.chaos

  // 3. 结算卡牌即时效果
  if (card.immediateEffect) {
    applyEffectMutable(
      state,
      player,
      card.immediateEffect,
      config,
      card.name,
      card.id,
      'card',
      true
    )
  }

  // 4. 结算小丑面具等「打出筹谋牌或推进混乱」合并被动（同一张牌兼备两者时只触发一次）
  const didAdvanceChaos = state.tracks.chaos > chaosBefore
  if (card.tags.includes('scheme') || didAdvanceChaos) {
    for (const { passive } of getPlayerPassiveEntries(player)) {
      if (passive.onSchemeOrAdvanceChaosGainHazard) {
        player.resources.hazard += passive.onSchemeOrAdvanceChaosGainHazard
      }
    }
  }

  // 5. 结算角色与在场蓝牌的出牌标志联动触发器（红牌打出瞬间标志同样触发）
  for (const { passive, sourceCardId } of getPlayerPassiveEntries(player)) {
    const legacyTrig = passive.onPlayTagTrigger
    if (
      legacyTrig &&
      legacyTrig.tag &&
      legacyTrig.reward &&
      sourceCardId !== cardId &&
      card.tags.includes(legacyTrig.tag)
    ) {
      for (const rk of Object.keys(legacyTrig.reward) as (ResourceKey | 'sanity' | 'bond')[]) {
        const val = legacyTrig.reward[rk] ?? 0
        if (rk === 'sanity') {
          player.sanity = Math.min(config.maxSanity, player.sanity + val)
        } else if (rk === 'bond') {
          player.bond = Math.min(config.maxBond, player.bond + val)
        } else {
          player.resources[rk] += val
        }
      }
    }

    if (passive.onPlayTagTriggers) {
      for (const trig of passive.onPlayTagTriggers) {
        if (!trig.includeSelf && sourceCardId === cardId) continue
        if (!card.tags.some((t) => trig.tags.includes(t))) continue

        if (trig.reward) {
          for (const rk of Object.keys(trig.reward) as (ResourceKey | 'sanity' | 'bond')[]) {
            const val = trig.reward[rk] ?? 0
            if (rk === 'sanity') {
              player.sanity = Math.min(config.maxSanity, player.sanity + val)
            } else if (rk === 'bond') {
              player.bond = Math.min(config.maxBond, player.bond + val)
            } else {
              player.resources[rk] += val
            }
          }
        }

        if (trig.addSelfTokens && sourceCardId) {
          player.cardTokens[sourceCardId] =
            (player.cardTokens[sourceCardId] ?? 0) + trig.addSelfTokens
        }

        if (trig.chooseOne && trig.chooseOne.length > 0) {
          enqueueTask(state, {
            priority: PRIORITY.CHOOSE_EFFECT,
            playerId: player.id,
            kind: 'choose_effect',
            options: trig.chooseOne,
            sourceLabel: sourceCardId ? CARD_MAP[sourceCardId]?.name ?? card.name : card.name
          })
        }
      }
    }
  }

  drainDeferredQueueMutable(state, config)
  finalizeSingleDayActionIfIdleMutable(state)
  return state
}

export function canActivateRoleAction(
  state: GameState,
  player: PlayerState,
  roleId: string
): boolean {
  if (player.sanity <= 0) return false
  const hasRole = getPlayerRoles(player).some((r) => r.id === roleId)
  if (!hasRole) return false
  if (player.activatedRolesToday.includes(roleId)) return false

  const role = ROLE_MAP[roleId]
  const act = role?.activeAction
  if (!role || !act) return false

  if (act.sanitySpend && player.sanity < act.sanitySpend) return false
  if (act.resourcesSpend) {
    for (const k of Object.keys(act.resourcesSpend) as ResourceKey[]) {
      if (player.resources[k] < (act.resourcesSpend[k] ?? 0)) return false
    }
  }
  if (
    act.lookTopPickOne &&
    state.drawPile.length + state.discardPile.length === 0
  ) {
    return false
  }
  return true
}

export function activateRoleAction(
  prevState: GameState,
  playerId: string,
  roleId: string,
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  if (state.phase !== 'day_action' || state.pendingPrompt !== null) return state

  const player = state.players[state.activePlayerIndex]
  if (!player || player.id !== playerId || player.passedToday) return state
  if (!canActivateRoleAction(state, player, roleId)) return state

  const role = ROLE_MAP[roleId]!
  player.activatedRolesToday.push(roleId)
  state.logs.push(`${player.name} 发动角色技能【${role.name}】`)

  applyEffectMutable(state, player, role.activeAction!, config, role.name, undefined, 'role')
  drainDeferredQueueMutable(state, config)
  finalizeSingleDayActionIfIdleMutable(state)
  return state
}

export function canActivateBlueCard(
  player: PlayerState,
  cardId: string,
  state?: GameState
): boolean {
  if (player.sanity <= 0) return false
  if (!player.inPlayBlues.includes(cardId)) return false
  if (player.activatedBluesToday.includes(cardId)) return false

  const card = CARD_MAP[cardId]
  const act = card?.blueAction
  if (!card || !act) return false

  if (act.sanitySpend && player.sanity < act.sanitySpend) return false
  if (act.spendSelfTokens && (player.cardTokens[cardId] ?? 0) < act.spendSelfTokens) {
    return false
  }
  if (act.resourcesSpend) {
    for (const k of Object.keys(act.resourcesSpend) as ResourceKey[]) {
      if (player.resources[k] < (act.resourcesSpend[k] ?? 0)) return false
    }
  }
  if (act.burstResource) {
    if (player.resources[act.burstResource.resource] < act.burstResource.min) {
      return false
    }
  }
  if (
    act.lookTopPickOne &&
    state &&
    state.drawPile.length + state.discardPile.length === 0
  ) {
    return false
  }
  return true
}

export function activateBlueCard(
  prevState: GameState,
  playerId: string,
  cardId: string,
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  if (state.phase !== 'day_action' || state.pendingPrompt !== null) return state

  const player = state.players[state.activePlayerIndex]
  if (!player || player.id !== playerId || player.passedToday) return state
  if (!canActivateBlueCard(player, cardId, state)) return state

  const card = CARD_MAP[cardId]!
  player.activatedBluesToday.push(cardId)
  state.logs.push(`${player.name} 激活常驻牌【${card.name}】`)

  applyEffectMutable(state, player, card.blueAction!, config, card.name, cardId, 'card')
  drainDeferredQueueMutable(state, config)
  finalizeSingleDayActionIfIdleMutable(state)
  return state
}

export function canRedeemCardTokens(
  player: PlayerState,
  cardId: string
): boolean {
  if (player.sanity <= 0) return false
  if (!player.inPlayBlues.includes(cardId)) return false
  const card = CARD_MAP[cardId]
  if (!card?.tokenRedeem) return false
  const cur = player.cardTokens[cardId] ?? 0
  return cur >= card.tokenRedeem.minTokens
}

export function redeemCardTokens(
  prevState: GameState,
  playerId: string,
  cardId: string,
  count?: number,
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  void config
  const state = structuredClone(prevState)
  if (state.phase !== 'day_action' || state.pendingPrompt !== null) return state

  const player = state.players[state.activePlayerIndex]
  if (!player || player.id !== playerId || player.passedToday) return state
  if (!canRedeemCardTokens(player, cardId)) return state

  const card = CARD_MAP[cardId]!
  const spec = card.tokenRedeem!
  const cur = player.cardTokens[cardId] ?? 0
  const toSpend = count !== undefined ? count : cur
  if (!Number.isInteger(toSpend) || toSpend < spec.minTokens || toSpend > cur) {
    return state
  }

  player.cardTokens[cardId] = cur - toSpend
  const staGain = toSpend * spec.staminaPerToken
  player.resources.stamina += staGain
  state.logs.push(
    `${player.name} 移去【${card.name}】上 ${toSpend} 枚标记，换取 ${staGain} 点体力`
  )
  return state
}

export function getPlayerAutonomyLimit(
  player: PlayerState,
  config: BalanceConfig = BALANCE_CONFIG
): number {
  let passiveBonus = 0
  for (const { passive } of getPlayerPassiveEntries(player)) {
    if (passive.extraAutonomyLimit) {
      passiveBonus += passive.extraAutonomyLimit
    }
  }
  return config.baseAutonomyDailyLimit + player.extraAutonomyLimit + passiveBonus
}

export function visitAutonomyPanel(
  prevState: GameState,
  playerId: string,
  panelId: string,
  payWithTrust: boolean = false,
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  if (state.phase !== 'day_action' || state.pendingPrompt !== null) return state

  const player = state.players[state.activePlayerIndex]
  if (!player || player.id !== playerId || player.passedToday) return state
  if (player.sanity <= 0) return state

  if (player.autonomyUsedToday >= getPlayerAutonomyLimit(player, config)) {
    return state
  }

  const panelDef = config.autonomyPanels.find((p) => p.id === panelId)
  const panelState = state.autonomyPanels[panelId]
  if (!panelDef || !panelState || panelState.visitedTodayBy !== null) {
    return state
  }

  if (panelDef.category === 'person') {
    if (payWithTrust) {
      if (!panelState.seats.includes(player.id)) return state
      const trustCost = getTalkTrustCost(player, config)
      if (player.resources.trust < trustCost) return state
      player.resources.trust -= trustCost
      for (const { passive } of getPlayerPassiveEntries(player)) {
        if (passive.onTrustTalkReward) {
          for (const rk of Object.keys(passive.onTrustTalkReward) as ResourceKey[]) {
            player.resources[rk] += passive.onTrustTalkReward[rk] ?? 0
          }
        }
      }
    } else {
      if (player.resources.opp < config.talkOpportunityCost) return state
      player.resources.opp -= config.talkOpportunityCost
    }
  } else {
    if (payWithTrust) return state
    if (player.resources.opp < config.placeVisitOpportunityCost) return state
    player.resources.opp -= config.placeVisitOpportunityCost
  }

  player.autonomyUsedToday += 1
  ensureStatsMutable(state, player.id).autonomyVisits += 1
  panelState.visitedTodayBy = player.id

  // C12 等外围访问游标偏移加成（最高不超过下标 6）
  const cursorOffset = getAutonomyCursorBonus(player)
  const effectiveCursor = Math.min(6, panelState.cursorIndex + cursorOffset)
  const trackVal = panelDef.trackValues[effectiveCursor]
  state.logs.push(`${player.name}：${panelDef.visitQuote}`)

  // 1. 发放当前轨道格主【收获】
  if (trackVal > 0) {
    if (panelDef.trackRewardType === 'sanity') {
      applyEffectMutable(state, player, { sanityGain: trackVal }, config, panelDef.name, undefined, 'board')
    } else if (panelDef.trackRewardType === 'draw') {
      applyEffectMutable(state, player, { drawCards: trackVal }, config, panelDef.name, undefined, 'board')
    } else if (panelDef.trackRewardType === 'salvage') {
      applyEffectMutable(
        state,
        player,
        { salvageFromDiscard: trackVal },
        config,
        panelDef.name,
        undefined,
        'board'
      )
    } else {
      applyEffectMutable(
        state,
        player,
        { resourcesGain: { [panelDef.trackRewardType]: trackVal } },
        config,
        panelDef.name,
        undefined,
        'board'
      )
    }
  }

  // 2. 向所有在该面板拥有常驻标记的玩家同步发放一份常驻【收获】
  for (const seatPlayerId of panelState.seats) {
    const seatPlayer = state.players.find((p) => p.id === seatPlayerId)
    if (seatPlayer) {
      applyEffectMutable(
        state,
        seatPlayer,
        panelDef.residentBonus,
        config,
        `${panelDef.name}常驻收获`,
        undefined,
        'board'
      )
    }
  }

  // 3. 结算访问指定外围面板充能标记被动（C36 荒废木屋 +1 书页，C53 护士/刘岚 +2 药片）
  for (const cid of player.inPlayBlues) {
    const vTrig = CARD_MAP[cid]?.passive?.addSelfTokenOnVisitPanels
    if (vTrig && vTrig.panelIds.includes(panelId)) {
      player.cardTokens[cid] = (player.cardTokens[cid] ?? 0) + vTrig.amount
    }
  }

  // 4. 在所有收获结算完毕后，将游标回退至当前已占常驻标记数对应格
  enqueueTask(state, {
    priority: PRIORITY.RESET_PANEL_CURSOR,
    playerId: player.id,
    kind: 'reset_panel_cursor',
    panelId,
    sourceLabel: panelDef.name
  })

  drainDeferredQueueMutable(state, config)
  finalizeSingleDayActionIfIdleMutable(state)
  return state
}

export function buildAutonomyRelation(
  prevState: GameState,
  playerId: string,
  panelId: string,
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  if (state.phase !== 'day_action' || state.pendingPrompt !== null) return state

  const player = state.players[state.activePlayerIndex]
  if (!player || player.id !== playerId || player.passedToday) return state
  if (player.sanity <= 0) return state

  const panelDef = config.autonomyPanels.find((p) => p.id === panelId)
  const panelState = state.autonomyPanels[panelId]
  if (!panelDef || !panelState) return state
  if (panelState.seats.includes(player.id)) return state
  if (panelState.seats.length >= getPanelMaxSeats(panelDef, config)) return state

  if (panelDef.category === 'person') {
    const relCost = getBuildRelationTrustCost(player, config, panelDef)
    if (player.resources.trust < relCost) return state
    player.resources.trust -= relCost
    state.logs.push(`${player.name} 与【${panelDef.name}】打好关系`)
  } else {
    const placeCost = panelDef.relationCost ?? config.buyMapClueCost
    if (player.resources.clue < placeCost) return state
    player.resources.clue -= placeCost
    state.logs.push(`${player.name} 购买【${panelDef.name}】地图熟悉环境`)
  }

  panelState.seats.push(player.id)
  ensureStatsMutable(state, player.id).relationsBuilt += 1
  recordMomentMutable(
    state,
    player.id,
    'relation',
    panelDef.category === 'person'
      ? `与${panelDef.name}打好关系`
      : `购买${panelDef.name}地图`
  )
  if (panelState.cursorIndex < panelState.seats.length) {
    panelState.cursorIndex = panelState.seats.length
  }

  if (panelDef.relationReward.grantTag) {
    grantBonusTagMutable(state, player, panelDef.relationReward.grantTag)
  }
  if (panelDef.relationReward.effect) {
    applyEffectMutable(
      state,
      player,
      panelDef.relationReward.effect,
      config,
      panelDef.name,
      undefined,
      'board'
    )
  }

  drainDeferredQueueMutable(state, config)
  finalizeSingleDayActionIfIdleMutable(state)
  return state
}

export function spendClueAdvanceRoute(
  prevState: GameState,
  playerId: string,
  targetNodeId?: string,
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  if (state.phase !== 'day_action' || state.pendingPrompt !== null) return state

  const player = state.players[state.activePlayerIndex]
  if (!player || player.id !== playerId || player.passedToday) return state
  if (player.sanity <= 0) return state
  if (player.resources.clue < config.advanceRouteClueCost) return state

  const validNodes = getValidNextMapNodes(state, player, config)
  if (validNodes.length === 0) return state

  player.resources.clue -= config.advanceRouteClueCost

  if (targetNodeId && validNodes.some((n) => n.id === targetNodeId)) {
    lightSpecificMapNodeMutable(state, player, targetNodeId, config)
  } else {
    enqueueTask(state, {
      priority: PRIORITY.LIGHT_MAP_NODE,
      playerId: player.id,
      kind: 'light_map_node',
      sourceLabel: '线索探路'
    })
  }

  drainDeferredQueueMutable(state, config)
  finalizeSingleDayActionIfIdleMutable(state)
  return state
}

export function spendHazardAdvanceChaos(
  prevState: GameState,
  playerId: string,
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  if (state.phase !== 'day_action' || state.pendingPrompt !== null) return state

  const player = state.players[state.activePlayerIndex]
  if (!player || player.id !== playerId || player.passedToday) return state
  if (player.sanity <= 0) return state
  if (state.tracks.chaos >= config.chaosMax) return state
  if (player.resources.hazard < config.advanceChaosHazardCost) return state

  player.resources.hazard -= config.advanceChaosHazardCost
  advanceChaosMutable(state, player, 1, config)

  drainDeferredQueueMutable(state, config)
  finalizeSingleDayActionIfIdleMutable(state)
  return state
}

export function executeStandardAction(
  prevState: GameState,
  playerId: string,
  actionKey: StandardActionKey,
  options?: { discardCardId?: string, targetNodeId?: string },
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  if (state.phase !== 'day_action' || state.pendingPrompt !== null) return state

  const player = state.players[state.activePlayerIndex]
  if (!player || player.id !== playerId || player.passedToday) return state

  // 理智归 0 处于疯狂状态时，【标准行动】是唯一允许正常执行的行动类别
  const sa = config.standardActions
  const cost = getStandardActionCost(player, actionKey, config)

  if (actionKey === 'discard_card') {
    if (player.hand.length === 0) return state
    if (options?.discardCardId && player.hand.includes(options.discardCardId)) {
      const idx = player.hand.indexOf(options.discardCardId)
      player.hand.splice(idx, 1)
      state.discardPile.push(options.discardCardId)
      player.resources.stamina += sa.discardCardStaminaGain
      state.logs.push(
        `${player.name} 执行标准行动【舍弃】，弃置 1 张手牌换取 ${sa.discardCardStaminaGain} 点体力`
      )
    } else {
      player.resources.stamina += sa.discardCardStaminaGain
      state.pendingPrompt = {
        kind: 'discard_hand',
        playerId: player.id,
        count: 1,
        sourceLabel: '标准行动 · 舍弃'
      }
      return state
    }
  } else if (actionKey === 'act_cute') {
    if (player.resources.stamina < cost) return state
    player.resources.stamina -= cost
    ensureStatsMutable(state, player.id).staminaSpent += cost
    player.attributes.freedom += sa.actCuteFreedomGain
    state.logs.push(
      `${player.name} 执行标准行动【卖萌】，消耗 ${cost} 点体力，自由 +${sa.actCuteFreedomGain}`
    )
  } else if (actionKey === 'meditate') {
    if (player.resources.stamina < cost) return state
    if (player.sanity >= config.maxSanity) return state
    player.resources.stamina -= cost
    ensureStatsMutable(state, player.id).staminaSpent += cost
    player.sanity = Math.min(config.maxSanity, player.sanity + sa.meditateSanityGain)
    state.logs.push(
      `${player.name} 执行标准行动【冥想】，消耗 ${cost} 点体力，理智恢复至 ${player.sanity}`
    )
  } else if (actionKey === 'cooperate_exp') {
    if (player.resources.stamina < cost) return state
    if (state.tracks.authority >= config.authorityMax) return state
    player.resources.stamina -= cost
    ensureStatsMutable(state, player.id).staminaSpent += cost
    state.logs.push(`${player.name} 执行标准行动【配合实验】`)
    advanceAuthorityMutable(state, player, 1, config)
  } else if (actionKey === 'scout_route') {
    if (player.resources.stamina < cost) return state
    const validNodes = getValidNextMapNodes(state, player, config)
    if (validNodes.length === 0) return state
    player.resources.stamina -= cost
    ensureStatsMutable(state, player.id).staminaSpent += cost
    state.logs.push(`${player.name} 执行标准行动【侦查路线】`)
    if (options?.targetNodeId && validNodes.some((n) => n.id === options.targetNodeId)) {
      lightSpecificMapNodeMutable(state, player, options.targetNodeId, config)
    } else {
      enqueueTask(state, {
        priority: PRIORITY.LIGHT_MAP_NODE,
        playerId: player.id,
        kind: 'light_map_node',
        sourceLabel: '标准行动 · 侦查路线'
      })
    }
  } else if (actionKey === 'sabotage') {
    if (player.resources.stamina < cost) return state
    if (state.tracks.chaos >= config.chaosMax) return state
    player.resources.stamina -= cost
    ensureStatsMutable(state, player.id).staminaSpent += cost
    state.logs.push(`${player.name} 执行标准行动【蓄意破坏】`)
    advanceChaosMutable(state, player, 1, config)
  }

  drainDeferredQueueMutable(state, config)
  finalizeSingleDayActionIfIdleMutable(state)
  return state
}

export function getMilestoneMetricValue(
  state: GameState,
  player: PlayerState,
  metric: MilestoneDef['metric'] | AwardDef['metric'],
  config: BalanceConfig = BALANCE_CONFIG
): number {
  if (metric === 'lit_nodes') {
    return Object.values(state.mapNodeOwners).filter((id) => id === player.id).length
  }
  if (metric === 'inner_lit_nodes') {
    const nodeRingMap = new Map(config.mapNodes.map((n) => [n.id, n.ring]))
    return Object.entries(state.mapNodeOwners).filter(([nid, ownerId]) => {
      const r = nodeRingMap.get(nid)
      return ownerId === player.id && (r === 2 || r === 3)
    }).length
  }
  if (metric === 'truth_tags') {
    return countPlayerInPlayTags(player).truth
  }
  if (metric === 'autonomy_seats') {
    return Object.values(state.autonomyPanels).filter((p) =>
      p.seats.includes(player.id)
    ).length
  }
  if (metric === 'in_play_cards') {
    return player.inPlayGreens.length + player.inPlayBlues.length
  }
  if (metric === 'bond_value') {
    return player.bond
  }
  if (metric === 'sanity_value') {
    return player.sanity
  }
  if (metric === 'exp_value') {
    return player.expValue
  }
  if (metric === 'settled_events') {
    return player.settledEvents.length
  }
  if (metric === 'total_attributes') {
    return (
      Math.max(0, player.attributes.physique) +
      player.attributes.compute +
      player.attributes.charm +
      player.attributes.freedom +
      player.attributes.perception +
      player.attributes.scheme
    )
  }
  if (metric === 'algebraic_attributes') {
    return (
      player.attributes.physique +
      player.attributes.compute +
      player.attributes.charm +
      player.attributes.freedom +
      player.attributes.perception +
      player.attributes.scheme
    )
  }
  if (metric === 'item_outside_tags') {
    const tags = countPlayerInPlayTags(player)
    return tags.item + tags.outside
  }
  if (metric === 'sub_resources_stock') {
    return (
      player.resources.psy +
      player.resources.trust +
      player.resources.clue +
      player.resources.hazard
    )
  }
  if (metric === 'item_tokens') {
    let sum = 0
    for (const cid of player.inPlayBlues) {
      if (CARD_MAP[cid]?.hasItemTokens) {
        sum += player.cardTokens[cid] ?? 0
      }
    }
    return sum
  }
  return 0
}

export function getMilestoneTarget(
  state: GameState,
  mDef: MilestoneDef
): number {
  return state.mode === 'solo' && mDef.soloTargetValue !== undefined
    ? mDef.soloTargetValue
    : mDef.targetValue
}

export function claimMilestone(
  prevState: GameState,
  playerId: string,
  milestoneId: string,
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  if (state.phase !== 'day_action' || state.pendingPrompt !== null) return state

  const player = state.players[state.activePlayerIndex]
  if (!player || player.id !== playerId || player.passedToday) return state
  if (player.sanity <= 0) return state

  if (state.claimedMilestones.length >= config.maxClaimedMilestones) return state
  if (state.claimedMilestones.some((m) => m.milestoneId === milestoneId)) return state
  if (player.resources.stamina < config.milestoneClaimStaminaCost) return state

  const mDef = config.milestones.find((m) => m.id === milestoneId)
  if (!mDef) return state
  if (mDef.minDay !== undefined && state.day < mDef.minDay) return state

  const target = getMilestoneTarget(state, mDef)
  if (getMilestoneMetricValue(state, player, mDef.metric, config) < target) {
    return state
  }

  player.resources.stamina -= config.milestoneClaimStaminaCost
  ensureStatsMutable(state, player.id).staminaSpent += config.milestoneClaimStaminaCost
  state.claimedMilestones.push({ milestoneId, playerId: player.id })
  recordMomentMutable(state, player.id, 'milestone', `宣告里程碑【${mDef.name}】`)
  state.logs.push(`${player.name} 宣告锁定里程碑【${mDef.name}】`)

  finalizeSingleDayActionIfIdleMutable(state)
  return state
}

export function getNextAwardFundCost(
  state: GameState,
  config: BalanceConfig = BALANCE_CONFIG
): number {
  const idx = Math.min(
    state.fundedAwards.length,
    config.awardFundStaminaCosts.length - 1
  )
  return config.awardFundStaminaCosts[idx]
}

export function fundAward(
  prevState: GameState,
  playerId: string,
  awardId: string,
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  if (state.phase !== 'day_action' || state.pendingPrompt !== null) return state

  const player = state.players[state.activePlayerIndex]
  if (!player || player.id !== playerId || player.passedToday) return state
  if (player.sanity <= 0) return state

  if (state.fundedAwards.length >= config.maxFundedAwards) return state
  if (state.fundedAwards.some((a) => a.awardId === awardId)) return state

  const aDef = config.awards.find((a) => a.id === awardId)
  if (!aDef) return state

  const cost = getNextAwardFundCost(state, config)
  if (player.resources.stamina < cost) return state

  player.resources.stamina -= cost
  ensureStatsMutable(state, player.id).staminaSpent += cost
  state.fundedAwards.push({ awardId, fundedByPlayerId: player.id })
  recordMomentMutable(state, player.id, 'award', `开启奖项【${aDef.name}】`)
  state.logs.push(`${player.name} 花 ${cost} 点体力开启奖项【${aDef.name}】`)

  finalizeSingleDayActionIfIdleMutable(state)
  return state
}

export function passDayAction(
  prevState: GameState,
  playerId: string,
  config: BalanceConfig = BALANCE_CONFIG
): GameState {
  const state = structuredClone(prevState)
  if (state.phase !== 'day_action' || state.pendingPrompt !== null) return state

  const player = state.players[state.activePlayerIndex]
  if (!player || player.id !== playerId || player.passedToday) return state

  player.passedToday = true
  player.actionsTakenThisTurn = 0
  state.logs.push(`${player.name} 宣布结束今日行动`)

  if (state.players.every((p) => p.passedToday)) {
    runNightPhaseMutable(state, config)
    return state
  }

  const nextIdx = findNextActivePlayerIndex(state, state.activePlayerIndex)
  if (nextIdx !== -1) {
    state.activePlayerIndex = nextIdx
  }
  return state
}

function runNightPhaseMutable(state: GameState, config: BalanceConfig) {
  recordDailySnapshotMutable(state, config, `D${state.day}`)

  const allTracksMax =
    state.tracks.route >= config.routeMax &&
    state.tracks.authority >= config.authorityMax &&
    state.tracks.chaos >= config.chaosMax

  if (allTracksMax) {
    state.phase = 'game_over'
    state.escapeSucceeded = true
    for (const p of state.players) {
      recordMomentMutable(state, p.id, 'escape', '三轨全满，冲破圣心医院封锁')
    }
    state.logs.push(
      `第 ${state.day} 天入夜：路线、权限、混乱三根进度条全部推满，成功逃离圣心医院`
    )
    return
  }

  if (state.mode === 'solo' && state.day >= config.soloMaxDays) {
    state.phase = 'game_over'
    state.escapeSucceeded = false
    recordMomentMutable(state, state.players[0].id, 'crisis', '封锁合拢，未能在时限内逃离')
    state.logs.push(
      `第 ${state.day} 天入夜：已达规定天数上限仍未推满全部进度条，越狱失败`
    )
    return
  }

  state.logs.push(`第 ${state.day} 天进入夜间休整阶段`)

  // 夜间阶段开始时触发高理智常驻蓝牌（如 C30 碧蓝无垠的海平面）
  for (const p of state.players) {
    for (const { passive } of getPlayerPassiveEntries(p)) {
      const nb = passive.nightHighSanityBonus
      if (nb && p.sanity >= nb.minSanity) {
        p.resources.stamina += nb.staminaGain
        p.bond = Math.min(config.maxBond, p.bond + nb.bondGain)
        state.logs.push(
          `${p.name} 保持高理智触发夜间被动，获得 ${nb.staminaGain} 点体力并提升 ${nb.bondGain} 点羁绊`
        )
      }
    }
  }

  // 第一步：清空当天剩余未用的【机会】，等额恢复【理智】（不超过上限 100）
  for (const p of state.players) {
    const unusedOpp = p.resources.opp
    if (unusedOpp > 0) {
      const before = p.sanity
      p.sanity = Math.min(config.maxSanity, p.sanity + unusedOpp)
      p.resources.opp = 0
      state.logs.push(
        `${p.name} 将闲置的 ${unusedOpp} 点机会转化为理智（${before} ➔ ${p.sanity}）`
      )
    } else {
      p.resources.opp = 0
    }
  }

  // 第二步：按【实验价值】+【体质】补充【体力】，按四门属性累加库存，最后按【自由】刷新新一天【机会】
  for (const p of state.players) {
    const staGain = Math.max(0, p.expValue + p.attributes.physique)
    p.resources.stamina += staGain
    p.resources.psy += p.attributes.compute
    p.resources.trust += p.attributes.charm
    p.resources.clue += p.attributes.perception
    p.resources.hazard += p.attributes.scheme
    p.resources.opp = p.attributes.freedom
  }

  // 第三步：当天无人访问的外围面板游标自动右移一格，被访问面板解除关闭，重置玩家每日次数与技能状态
  for (const panelDef of config.autonomyPanels) {
    const ps = state.autonomyPanels[panelDef.id]
    if (!ps) continue
    if (ps.visitedTodayBy === null) {
      ps.cursorIndex = Math.min(6, ps.cursorIndex + 1)
    } else {
      ps.visitedTodayBy = null
    }
  }

  for (const p of state.players) {
    p.autonomyUsedToday = 0
    p.activatedBluesToday = []
    p.activatedRolesToday = []
    p.passedToday = false
    p.actionsTakenThisTurn = 0
  }

  // 进入新一天的晨间阶段
  state.day += 1
  if (state.mode === 'pvp' && state.players.length === 2) {
    state.firstPlayerIndex = 1 - state.firstPlayerIndex
  }
  state.activePlayerIndex = state.firstPlayerIndex

  if (state.mode === 'solo') {
    const p1 = state.players[0]
    p1.morningCandidates = drawCardsMutable(state, config.morningDrawCount)
    p1.morningSelection = { boughtCardIds: [], confirmed: false }
    state.phase = 'morning_buy'
    state.logs.push(`第 ${state.day} 天晨间：抽取 ${p1.morningCandidates.length} 张候选牌`)
  } else {
    state.players[0].draftPack = drawCardsMutable(state, config.morningDrawCount)
    state.players[1].draftPack = drawCardsMutable(state, config.morningDrawCount)
    state.players[0].morningCandidates = []
    state.players[1].morningCandidates = []
    state.players[0].morningSelection = { boughtCardIds: [], confirmed: false }
    state.players[1].morningSelection = { boughtCardIds: [], confirmed: false }

    if (
      state.players[0].draftPack.length <= 1 ||
      state.players[1].draftPack.length <= 1 ||
      state.players[0].draftPack.length !== state.players[1].draftPack.length
    ) {
      state.players[0].morningCandidates = [...state.players[0].draftPack]
      state.players[1].morningCandidates = [...state.players[1].draftPack]
      state.players[0].draftPack = []
      state.players[1].draftPack = []
      state.phase = 'morning_buy'
    } else {
      state.phase = 'morning_draft'
    }
    state.logs.push(
      `第 ${state.day} 天晨间：${state.players[state.firstPlayerIndex].name} 接过先手标记，开始晨间轮抽`
    )
  }
}

// ==================== 终局与实时【因果力】四部分计分 ====================

export function calculateCardVp(player: PlayerState, card: CardDef): number {
  const vp = card.vp
  if (!vp) return 0

  let score = vp.fixed ?? 0
  const mult = vp.multiplier ?? 1

  if (vp.perBond) {
    score += Math.floor(player.bond / vp.perBond) * mult
  }
  if (vp.perSelfToken) {
    const tokens = player.cardTokens[card.id] ?? 0
    score += Math.floor(tokens / vp.perSelfToken) * mult
  }
  if (vp.perTag) {
    const tags = countPlayerInPlayTags(player)
    score += Math.floor(tags[vp.perTag.tag] / vp.perTag.per) * mult
  }

  if (vp.maxTotal !== undefined) {
    score = Math.min(vp.maxTotal, score)
  }

  return score
}

export function calculateScores(
  state: GameState,
  config: BalanceConfig = BALANCE_CONFIG
): ScoreBreakdown[] {
  const nodeMap = new Map(config.mapNodes.map((n) => [n.id, n]))

  return state.players.map((player) => {
    const expValueVp = player.expValue

    let mapNodesVp = 0
    for (const [nodeId, ownerId] of Object.entries(state.mapNodeOwners)) {
      if (ownerId === player.id) {
        mapNodesVp += nodeMap.get(nodeId)?.vp ?? 0
      }
    }

    let cardsVp = 0
    for (const cid of [
      ...player.inPlayGreens,
      ...player.inPlayBlues,
      ...player.settledEvents
    ]) {
      const c = CARD_MAP[cid]
      if (c) {
        cardsVp += calculateCardVp(player, c)
      }
    }

    let milestonesVp = 0
    for (const cm of state.claimedMilestones) {
      if (cm.playerId === player.id) {
        const mDef = config.milestones.find((m) => m.id === cm.milestoneId)
        milestonesVp += mDef?.vp ?? 4
      }
    }

    let awardsVp = 0
    for (const fa of state.fundedAwards) {
      const aDef = config.awards.find((a) => a.id === fa.awardId)
      if (!aDef) continue

      if (state.mode === 'solo') {
        if (
          getMilestoneMetricValue(state, player, aDef.metric, config) >=
          aDef.soloThreshold
        ) {
          awardsVp += aDef.firstPlaceVp
        }
      } else {
        const values = state.players.map((p) => ({
          id: p.id,
          val: getMilestoneMetricValue(state, p, aDef.metric, config)
        }))
        const maxVal = Math.max(...values.map((v) => v.val))
        if (maxVal > 0) {
          const winners = values.filter((v) => v.val === maxVal)
          if (winners.some((w) => w.id === player.id)) {
            awardsVp +=
              winners.length > 1
                ? Math.floor(aDef.firstPlaceVp / 2)
                : aDef.firstPlaceVp
          }
        }
      }
    }

    const totalVp = expValueVp + mapNodesVp + cardsVp + milestonesVp + awardsVp
    return {
      playerId: player.id,
      playerName: player.name,
      expValueVp,
      mapNodesVp,
      cardsVp,
      milestonesVp,
      awardsVp,
      totalVp
    }
  })
}
