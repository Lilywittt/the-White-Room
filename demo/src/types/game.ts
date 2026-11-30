export type GameMode = 'solo' | 'pvp'

export type CardType = 'green' | 'blue' | 'red'

export type CardTag =
  | 'psy'
  | 'trust'
  | 'clue'
  | 'scheme'
  | 'freedom'
  | 'sanity'
  | 'truth'
  | 'bond'
  | 'outside'
  | 'place'
  | 'item'
  | 'event'

export type AttributeKey =
  | 'physique'
  | 'compute'
  | 'charm'
  | 'freedom'
  | 'perception'
  | 'scheme'

export type ResourceKey =
  | 'stamina'
  | 'psy'
  | 'trust'
  | 'opp'
  | 'clue'
  | 'hazard'

export type GlobalTrackKey = 'route' | 'authority' | 'chaos'

export type MapRing = 1 | 2 | 3

export type StandardActionKey =
  | 'discard_card'
  | 'act_cute'
  | 'meditate'
  | 'cooperate_exp'
  | 'scout_route'
  | 'sabotage'

export interface RequirementSpec {
  minTruth?: number
  minTag?: { tag: CardTag, count: number }
  minSanity?: number
  minChaos?: number
  maxChaos?: number
  minAuthority?: number
  minRoute?: number
  minBond?: number
  minHazardStock?: number
  minFreedomAttr?: number
  hasPersonRelation?: boolean
  minResource?: { resource: ResourceKey, count: number }
  minPersonRelations?: number
  familiarWithPanelOrMinTag?: {
    panelId: string
    tag: CardTag
    count: number
  }
}

export interface ChoiceEffectOption {
  id: string
  effect: EffectSpec
}

export interface EffectSpec {
  expValue?: number
  sanityGain?: number
  sanitySpend?: number
  bondGain?: number
  bondLose?: number
  attributes?: Partial<Record<AttributeKey, number>>
  resourcesGain?: Partial<Record<ResourceKey, number>>
  resourcesSpend?: Partial<Record<ResourceKey, number>>
  scaledGain?: {
    resource: ResourceKey | 'sanity' | 'expValue'
    perTag?: CardTag
    perAllSpendResource?: ResourceKey
    amount: number
  }
  drawCards?: number
  drawThenDiscard?: number
  salvageFromDiscard?: number
  peekTopBuyOrDiscard?: boolean
  peekTopCount?: number
  peekTop2Pick1Free?: boolean
  peekTopBuyCount?: number
  lookTopPickOne?: number
  advanceAuthority?: number
  advanceChaos?: number
  lightMapNodes?: number
  lightOuterMapNodes?: number
  freeRelationCategory?: 'person_except_ye' | 'place'
  chooseOne?: ChoiceEffectOption[]
  burstResource?: {
    resource: ResourceKey
    min: number
    max: number
    staminaPerUnit: number
    bonusDrawAtLeast?: number
  }
  addSelfTokens?: number
  addAnyItemTokens?: number
  spendSelfTokens?: number
  extraAutonomyLimit?: number
}

export interface PlayTagTriggerSpec {
  tags: CardTag[]
  includeSelf?: boolean
  reward?: Partial<Record<ResourceKey | 'sanity' | 'bond', number>>
  chooseOne?: ChoiceEffectOption[]
  addSelfTokens?: number
}

export interface PassiveSpec {
  psyRateBonus?: number
  trustRateBonus?: number
  globalCardDiscount?: number
  tagDiscounts?: Partial<Record<CardTag, number>>
  anyTagDiscounts?: {
    tags: CardTag[]
    amount: number
  }[]
  standardActionDiscounts?: Partial<Record<StandardActionKey, number>>
  scoutSabotageDiscount?: number
  buildRelationTrustDiscount?: number
  relationTrustDiscount?: number
  talkTrustDiscount?: number
  onTrustTalkReward?: Partial<Record<ResourceKey, number>>
  autonomyCursorBonus?: number
  autonomyTrackOffset?: number
  extraAutonomyLimit?: number
  onSanityLostGainStamina?: number
  onSanityLossStamina?: number
  onChaosAdvanceHazard?: number
  onGainBonusTagTrigger?: {
    tag: CardTag
    reward: Partial<Record<ResourceKey, number>>
  }
  onSchemeOrAdvanceChaosGainHazard?: number
  onLightMapNode?: {
    staminaGain: number
    innerRingClueGain?: number
  }
  addSelfTokenOnVisitPanels?: {
    panelIds: string[]
    amount: number
  }
  nightHighSanityBonus?: {
    minSanity: number
    staminaGain: number
    bondGain: number
  }
  onPlayTagTrigger?: {
    tag?: CardTag
    tags?: CardTag[]
    reward?: Partial<Record<ResourceKey | 'sanity' | 'bond', number>>
    addSelfTokens?: number
  }
  onPlayTagTriggers?: PlayTagTriggerSpec[]
}

export interface TokenRedeemSpec {
  minTokens: number
  staminaPerToken: number
}

export interface VpSpec {
  fixed?: number
  perBond?: number
  perSelfToken?: number
  perTag?: { tag: CardTag, per: number }
  multiplier?: number
  maxTotal?: number
  maxVp?: number
}

export interface CardDef {
  id: string
  code?: string
  name: string
  pack: 'base' | 'memory'
  storyEpisode?: string
  chapterIndex?: number
  memoryQuote?: string
  type: CardType
  cost: number
  tags: CardTag[]
  requirements?: RequirementSpec
  immediateEffect?: EffectSpec
  blueAction?: EffectSpec
  tokenRedeem?: TokenRedeemSpec
  passive?: PassiveSpec
  hasItemTokens?: boolean
  tokenName?: string
  vp?: VpSpec
}

export interface RoleDef {
  id: string
  code?: string
  name: string
  isCoreTestRole?: boolean
  startingStamina: number
  startingSanity: number
  startingAttributes?: Partial<Record<AttributeKey, number>>
  startingResources?: Partial<Record<ResourceKey, number>>
  tags: CardTag[]
  passive?: PassiveSpec
  roleAction?: EffectSpec
  activeAction?: EffectSpec
  quote?: string
}

export interface TalentDef {
  id: string
  code?: string
  name: string
  tags: CardTag[]
  effect: EffectSpec
  quote?: string
}

export interface MapNodeDef {
  id: string
  name: string
  ring: MapRing
  x: number
  y: number
  isStartAnchor?: 'p1' | 'p2'
  neighbors: string[]
  reward?: EffectSpec
  vp?: number
}

export interface TrackBonusDef {
  step: number
  reward: EffectSpec
  fallbackReward?: EffectSpec
}

export interface AutonomyPanelDef {
  id: string
  name: string
  category: 'person' | 'place'
  maxSeats: number
  relationCost?: number
  customRelationCost?: number
  visitQuote: string
  relationReward: {
    effect?: EffectSpec
    grantTag?: CardTag
  }
  trackValues: [number, number, number, number, number, number, number]
  trackRewardType: ResourceKey | 'sanity' | 'draw' | 'salvage'
  residentBonus: EffectSpec
  initialCursor: number
}

export type MilestoneMetric =
  | 'lit_nodes'
  | 'truth_tags'
  | 'autonomy_seats'
  | 'in_play_cards'
  | 'bond_value'
  | 'sanity_value'
  | 'exp_value'
  | 'total_attributes'
  | 'algebraic_attributes'
  | 'settled_events'
  | 'inner_lit_nodes'
  | 'sub_resources_stock'
  | 'item_tokens'
  | 'item_outside_tags'

export interface MilestoneDef {
  id: string
  name: string
  iconTag?: CardTag
  targetValue: number
  soloTargetValue?: number
  minDay?: number
  metric: MilestoneMetric
  vp: number
}

export interface AwardDef {
  id: string
  name: string
  iconTag?: CardTag
  metric: MilestoneMetric
  soloThreshold: number
  firstPlaceVp: number
}

export interface MatchOptions {
  dualRoleMode?: boolean
}

export interface BalanceConfig {
  maxSanity: number
  maxBond: number
  initialBond: number
  initialExpValue: number
  soloInitialExpValue?: number
  pvpInitialExpValue?: number
  dualRoleStaminaDeduction: number
  minPhysique: number
  basePsyRate: number
  baseTrustRate: number
  cardBuyCost: number
  baseAutonomyDailyLimit: number
  talkOpportunityCost: number
  talkTrustCost: number
  minTalkTrustCost?: number
  placeVisitOpportunityCost: number
  buildRelationTrustCost: number
  buyMapClueCost: number
  maxSeatsPerPanel: number
  advanceRouteClueCost: number
  advanceChaosHazardCost: number
  midRingAuthorityReq: number
  coreRingAuthorityReq: number
  midRingSanityPenalty: number
  coreRingSanityPenalty: number
  routeMax: number
  authorityMax: number
  chaosMax: number
  chaosTrackBonuses: TrackBonusDef[]
  standardActions: {
    discardCardStaminaGain: number
    actCuteStaminaCost: number
    actCuteFreedomGain: number
    meditateStaminaCost: number
    meditateSanityGain: number
    cooperateStaminaCost: number
    scoutRouteStaminaCost: number
    sabotageStaminaCost: number
  }
  milestoneClaimStaminaCost: number
  maxClaimedMilestones: number
  awardFundStaminaCosts: number[]
  maxFundedAwards: number
  awardTieVp?: number
  setupDraftHandRounds: number
  setupDraftHandSize: number
  setupTalentsPerPlayer: number
  setupPickTalentsCount: number
  setupRolesPerPlayer: number
  setupDualRolesPerPlayer: number
  morningDrawCount: number
  soloMaxDays: number
  soloRankThresholds: { rank: string, minVp: number }[]
  mapNodes: MapNodeDef[]
  autonomyPanels: AutonomyPanelDef[]
  milestones: MilestoneDef[]
  awards: AwardDef[]
}

export type GamePhase =
  | 'deck_box'
  | 'setup_draft_hand_1'
  | 'setup_draft_hand_2'
  | 'setup_draft_talent'
  | 'setup_draft_role'
  | 'setup_select'
  | 'morning_draft'
  | 'morning_buy'
  | 'day_action'
  | 'game_over'

export interface PaymentPlan {
  stamina: number
  psy: number
  trust: number
}

export type PendingPrompt =
  | {
      kind: 'discard_hand'
      playerId: string
      count: number
      sourceLabel: string
    }
  | {
      kind: 'salvage_discard'
      playerId: string
      candidateCardIds: string[]
      sourceLabel: string
    }
  | {
      kind: 'peek_two_pick_one'
      playerId: string
      candidateCardIds: string[]
      sourceLabel: string
    }
  | {
      kind: 'peek_top_buy'
      playerId: string
      cardId: string
      buyCost: number
      sourceLabel: string
    }
  | {
      kind: 'peek_buy_cards'
      playerId: string
      cardIds: string[]
      buyCost: number
      sourceLabel: string
    }
  | {
      kind: 'peek_pick_one'
      playerId: string
      candidateCardIds: string[]
      sourceLabel: string
    }
  | {
      kind: 'select_map_node'
      playerId: string
      validNodeIds: string[]
      sourceLabel: string
    }
  | {
      kind: 'select_item_card'
      playerId: string
      validCardIds: string[]
      tokensToAdd: number
      sourceLabel: string
    }
  | {
      kind: 'select_autonomy_panel'
      playerId: string
      validPanelIds: string[]
      sourceLabel: string
    }
  | {
      kind: 'choose_effect'
      playerId: string
      options: ChoiceEffectOption[]
      sourceLabel: string
    }
  | {
      kind: 'choose_burst_amount'
      playerId: string
      resource: ResourceKey
      min: number
      max: number
      staminaPerUnit: number
      bonusDrawAtLeast?: number
      sourceLabel: string
    }

export interface DeferredTask {
  priority: number
  playerId: string
  kind:
    | 'draw_then_discard'
    | 'salvage_discard'
    | 'peek_two_pick_one'
    | 'peek_top_buy'
    | 'peek_buy_cards'
    | 'look_top_pick_one'
    | 'light_map_node'
    | 'light_outer_map_node'
    | 'add_any_item_token'
    | 'free_autonomy_relation'
    | 'choose_effect'
    | 'burst_resource'
    | 'reset_panel_cursor'
  amount?: number
  panelId?: string
  relationCategory?: 'person_except_ye' | 'place'
  options?: ChoiceEffectOption[]
  burstSpec?: {
    resource: ResourceKey
    min: number
    max: number
    staminaPerUnit: number
    bonusDrawAtLeast?: number
  }
  sourceLabel: string
}

export interface SetupPlayerSelection {
  roleId: string | null
  roleIds: string[]
  talentIds: string[]
  boughtCardIds: string[]
  confirmed: boolean
}

export interface MorningBuySelection {
  boughtCardIds: string[]
  confirmed: boolean
}

export interface PlayerState {
  id: string
  name: string
  color: 'blue' | 'pink'
  roleId: string | null
  roleIds: string[]
  talentIds: string[]
  expValue: number
  sanity: number
  bond: number
  attributes: Record<AttributeKey, number>
  resources: Record<ResourceKey, number>
  hand: string[]
  inPlayGreens: string[]
  inPlayBlues: string[]
  settledEvents: string[]
  cardTokens: Record<string, number>
  bonusTags: CardTag[]
  extraAutonomyLimit: number
  autonomyUsedToday: number
  activatedBluesToday: string[]
  activatedRolesToday: string[]
  roleActionUsedToday?: boolean
  passedToday: boolean
  actionsTakenThisTurn: number
  draftPack: string[]
  draftPickedId: string | null
  draftedCards: string[]
  draftedTalents: string[]
  draftedRoles: string[]
  initialDealtRoles: string[]
  initialDealtTalents: string[]
  setupSelection: SetupPlayerSelection
  morningCandidates: string[]
  morningSelection: MorningBuySelection
}

export interface AutonomyPanelState {
  id: string
  seats: string[]
  cursorIndex: number
  visitedTodayBy: string | null
}

export interface ClaimedMilestone {
  milestoneId: string
  playerId: string
}

export interface FundedAward {
  awardId: string
  fundedByPlayerId: string
}

export interface ScoreBreakdown {
  playerId: string
  playerName: string
  expValueVp: number
  mapNodesVp: number
  cardsVp: number
  milestonesVp: number
  awardsVp: number
  totalVp: number
}

export interface DailyPlayerPoint {
  karma: number
  expValue: number
  sanity: number
  bond: number
  inPlayCount: number
}

export interface DailySnapshot {
  label: string
  day: number
  tracks: Record<GlobalTrackKey, number>
  players: Record<string, DailyPlayerPoint>
}

export interface PlayerMatchStats {
  actionsTaken: number
  routeSteps: number
  authoritySteps: number
  chaosSteps: number
  autonomyVisits: number
  relationsBuilt: number
  staminaSpent: number
  sanityLost: number
  madnessCount: number
}

export interface KeyMoment {
  day: number
  playerId: string
  kind: 'role' | 'relation' | 'ring' | 'milestone' | 'award' | 'memory' | 'crisis' | 'escape'
  text: string
}

export interface GameState {
  mode: GameMode
  dualRoleMode: boolean
  isSetupResolution?: boolean
  seed: number
  rngState: number
  enabledMemoryIds: string[]
  phase: GamePhase
  day: number
  firstPlayerIndex: number
  activePlayerIndex: number
  drawPile: string[]
  discardPile: string[]
  tracks: Record<GlobalTrackKey, number>
  claimedChaosSteps: number[]
  mapNodeOwners: Record<string, string>
  autonomyPanels: Record<string, AutonomyPanelState>
  claimedMilestones: ClaimedMilestone[]
  fundedAwards: FundedAward[]
  players: PlayerState[]
  pendingPrompt: PendingPrompt | null
  deferredQueue: DeferredTask[]
  logs: string[]
  escapeSucceeded: boolean | null
  dailySnapshots?: DailySnapshot[]
  playerStats?: Record<string, PlayerMatchStats>
  keyMoments?: KeyMoment[]
}
