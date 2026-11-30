import React, { useEffect, useRef, useState } from 'react'
import { CARD_MAP } from '../data/cards'
import {
  canActivateBlueCard,
  canActivateRoleAction,
  canRedeemCardTokens,
  getMapNodeSanityCost,
  getMilestoneMetricValue,
  getMilestoneTarget,
  getNextAwardFundCost,
  getPanelMaxSeats,
  getPlayerAutonomyLimit,
  getValidNextMapNodes,
  PromptResponse
} from '../engine/gameEngine'
import {
  getAutonomyCursorBonus,
  getBuildRelationTrustCost,
  getEffectiveCardCost,
  getPlayerRoles,
  getStandardActionCost,
  getTalkTrustCost
} from '../engine/payment'
import { canPlayCard } from '../engine/requirements'
import {
  BalanceConfig,
  GameState,
  PaymentPlan,
  StandardActionKey
} from '../types/game'
import { ProjectCardView } from './CardView'
import {
  ActionArrow,
  EffectIconsStrip,
  ProductionBox,
  RES_LABELS,
  ResourceIcon,
  TAG_LABELS,
  TagMedallion
} from './Icons'
import { InlinePlayBar } from './InlinePlayBar'

export type DayActionCategory =
  | 'play_card'
  | 'active_skill'
  | 'visit_autonomy'
  | 'build_relation'
  | 'clue_route'
  | 'hazard_chaos'
  | 'claim_milestone'
  | 'fund_award'
  | 'standard_project'
  | 'discard_for_stamina'
  | 'pass_day'

interface ActiveSkillOption {
  uid: string
  kind: 'role' | 'blue' | 'redeem'
  targetId: string
  title: string
  subNode: React.ReactNode
}

/**
 * 严格对标殖民火星 WaitingFor.vue + OrOptions.vue + PlayerInputFactory.vue 的唯一行动决策中枢：
 * - 晨间轮抽、晨间买牌、日间行动单选折叠菜单、以及所有出牌后衍生选点/选牌子步骤全部在此处原地完成
 * - 绝不用黑底全屏 Modal 遮挡左侧地图、话事人轨道与上方个人面板
 */
export const WaitingForPanel: React.FC<{
  state: GameState
  config: BalanceConfig
  privacyShield: boolean
  canUndo: boolean
  externalFocusedHandCardId: string | null
  onClearExternalFocus: () => void
  onBoardHighlightPanelsChange?: (
    selectableIds: string[],
    selectedId: string | null,
    onPick: ((pid: string) => void) | undefined
  ) => void
  onTogglePrivacy: () => void
  onUndo: () => void
  onSubmitMorningDraft: (playerId: string, cardId: string) => void
  onConfirmMorningBuy: (playerId: string, cardIds: string[]) => void
  onPlayHandCard: (cardId: string, plan: PaymentPlan) => void
  onActivateRole: (roleId: string) => void
  onActivateBlue: (cardId: string) => void
  onRedeemTokens: (cardId: string) => void
  onVisitPanel: (panelId: string, payWithTrust: boolean) => void
  onBuildRelation: (panelId: string) => void
  onAdvanceRouteByClue: () => void
  onAdvanceChaosByHazard: () => void
  onExecuteStandard: (
    key: StandardActionKey,
    opts?: { discardCardId?: string }
  ) => void
  onClaimMilestone: (msId: string) => void
  onFundAward: (awId: string) => void
  onPassDay: () => void
  onResolvePrompt: (res: PromptResponse) => void
}> = ({
  state,
  config,
  privacyShield,
  canUndo,
  externalFocusedHandCardId,
  onClearExternalFocus,
  onBoardHighlightPanelsChange,
  onTogglePrivacy,
  onUndo,
  onSubmitMorningDraft,
  onConfirmMorningBuy,
  onPlayHandCard,
  onActivateRole,
  onActivateBlue,
  onRedeemTokens,
  onVisitPanel,
  onBuildRelation,
  onAdvanceRouteByClue,
  onAdvanceChaosByHazard,
  onExecuteStandard,
  onClaimMilestone,
  onFundAward,
  onPassDay,
  onResolvePrompt
}) => {
  const decidingPlayer = state.pendingPrompt
    ? state.players.find((p) => p.id === state.pendingPrompt?.playerId) ??
      state.players[state.activePlayerIndex]
    : state.players[state.activePlayerIndex]

  const [shieldUnlockedFor, setShieldUnlockedFor] = useState<string | null>(
    decidingPlayer.id
  )
  const [selectedCategory, setSelectedCategory] =
    useState<DayActionCategory>('play_card')
  const [selectedHandCardId, setSelectedHandCardId] = useState<string | null>(null)
  const [showDisabledHand, setShowDisabledHand] = useState<boolean>(false)
  const [selectedSkillUid, setSelectedSkillUid] = useState<string | null>(null)
  const [selectedVisitKey, setSelectedVisitKey] = useState<string | null>(null)
  const [selectedRelationPanelId, setSelectedRelationPanelId] = useState<
    string | null
  >(null)
  const [selectedMilestoneId, setSelectedMilestoneId] = useState<string | null>(
    null
  )
  const [selectedAwardId, setSelectedAwardId] = useState<string | null>(null)
  const [selectedStdKey, setSelectedStdKey] = useState<StandardActionKey | null>(
    null
  )
  const [selectedDiscardCardId, setSelectedDiscardCardId] = useState<
    string | null
  >(null)

  // 晨间与子步骤局部状态
  const [draftPickId, setDraftPickId] = useState<string | null>(null)
  const [morningBuyIds, setMorningBuyIds] = useState<string[]>([])
  const [promptMultiIds, setPromptMultiIds] = useState<string[]>([])
  const [promptSingleId, setPromptSingleId] = useState<string | null>(null)
  const [burstAmount, setBurstAmount] = useState<number>(1)
  const lastTurnResetKeyRef = useRef<string>('')
  const wfCardRef = useRef<HTMLElement | null>(null)

  // 当决策区切换阶段或弹出衍生子步骤且顶部标题栏滑入吸顶条下方时，自动微调避让吸顶栏
  useEffect(() => {
    const el = wfCardRef.current
    if (!el) return
    const rect = el.getBoundingClientRect()
    if (rect.top < 74) {
      window.scrollBy({ top: rect.top - 82, behavior: 'instant' as ScrollBehavior })
    }
  }, [state.phase, state.day, state.pendingPrompt?.kind, state.activePlayerIndex, selectedCategory])

  // 双人隐私遮罩交接检测
  useEffect(() => {
    if (state.mode === 'pvp' && privacyShield) {
      setShieldUnlockedFor(null)
    } else {
      setShieldUnlockedFor(decidingPlayer.id)
    }
  }, [decidingPlayer.id, state.phase, privacyShield, state.mode])

  useEffect(() => {
    setDraftPickId(null)
    setMorningBuyIds([])
    setPromptMultiIds([])
    setPromptSingleId(null)
    if (state.pendingPrompt?.kind === 'choose_burst_amount') {
      setBurstAmount(state.pendingPrompt.max)
    }
    if (state.pendingPrompt?.kind === 'choose_effect') {
      setPromptSingleId(state.pendingPrompt.options[0]?.id ?? null)
    }
  }, [state.phase, state.day, state.activePlayerIndex, state.pendingPrompt])

  // 当玩家从下方手牌参考区点选一张可打出的手牌时，自动联动切入「打出一张手牌」单选项
  useEffect(() => {
    if (externalFocusedHandCardId) {
      setSelectedCategory('play_card')
      setSelectedHandCardId(externalFocusedHandCardId)
      onClearExternalFocus()
    }
  }, [externalFocusedHandCardId, onClearExternalFocus])

  const activePlayer = state.players[state.activePlayerIndex]
  const isMad = activePlayer.sanity <= 0
  const sa = config.standardActions

  // 计算当前玩家可打出与暂不可打出的手牌列表
  const playableHandIds: string[] = []
  const disabledHandEntries: { id: string, reason: string }[] = []

  if (state.phase === 'day_action' && state.pendingPrompt === null) {
    for (const cid of activePlayer.hand) {
      const card = CARD_MAP[cid]
      if (!card) continue
      const sanityReserve = card.immediateEffect?.sanitySpend ?? 0
      const authBoost = card.immediateEffect?.advanceAuthority ?? 0
      const needsOuter = (card.immediateEffect?.lightOuterMapNodes ?? 0) > 0
      const needsNode =
        (card.immediateEffect?.lightMapNodes ?? 0) > 0 || needsOuter
      const hasMapNode =
        !needsNode ||
        getValidNextMapNodes(
          state,
          activePlayer,
          config,
          sanityReserve,
          needsOuter,
          authBoost
        ).length > 0 ||
        state.tracks.route >= config.routeMax
      const chk = canPlayCard(state, activePlayer, card, config, hasMapNode)
      if (chk.ok) {
        playableHandIds.push(cid)
      } else {
        disabledHandEntries.push({ id: cid, reason: chk.reason ?? '条件未满足' })
      }
    }
  }

  // 计算可发动的角色/蓝牌/兑现主动技能
  const skillOptions: ActiveSkillOption[] = []
  if (state.phase === 'day_action' && state.pendingPrompt === null && !isMad) {
    for (const role of getPlayerRoles(activePlayer)) {
      if (
        role.activeAction &&
        !activePlayer.activatedRolesToday.includes(role.id) &&
        canActivateRoleAction(state, activePlayer, role.id)
      ) {
        skillOptions.push({
          uid: `role:${role.id}`,
          kind: 'role',
          targetId: role.id,
          title: `角色技能 · ${role.name}`,
          subNode: (
            <EffectIconsStrip
              blueAction={role.activeAction}
              compact={true}
              showNativeNames={true}
            />
          )
        })
      }
    }
    for (const cid of activePlayer.inPlayBlues) {
      const card = CARD_MAP[cid]
      if (!card) continue
      if (
        card.blueAction &&
        !activePlayer.activatedBluesToday.includes(cid) &&
        canActivateBlueCard(activePlayer, cid, state)
      ) {
        skillOptions.push({
          uid: `blue:${cid}`,
          kind: 'blue',
          targetId: cid,
          title: `常驻行动 · ${card.name}`,
          subNode: (
            <EffectIconsStrip
              blueAction={card.blueAction}
              compact={true}
              showNativeNames={true}
            />
          )
        })
      }
      if (card.tokenRedeem && canRedeemCardTokens(activePlayer, cid)) {
        const tokCnt = activePlayer.cardTokens[cid] ?? 0
        skillOptions.push({
          uid: `redeem:${cid}`,
          kind: 'redeem',
          targetId: cid,
          title: `兑现标记 · ${card.name} · ${tokCnt}`,
          subNode: (
            <span className="wh-fx-token wh-fx-pos">
              <ResourceIcon
                type="stamina"
                size={19}
                value={`+${tokCnt * card.tokenRedeem.staminaPerToken}`}
              />
              <span>体力</span>
            </span>
          )
        })
      }
    }
  }

  // 计算可访问的外围面板选项
  const dailyLimit = getPlayerAutonomyLimit(activePlayer, config)
  const remainingVisits = Math.max(0, dailyLimit - activePlayer.autonomyUsedToday)
  const talkTrustCost = getTalkTrustCost(activePlayer, config)
  const cursorOffset = getAutonomyCursorBonus(activePlayer)

  const visitOptions: {
    key: string
    panelId: string
    payTrust: boolean
    label: string
    costNode: React.ReactNode
    gainNode: React.ReactNode
  }[] = []

  if (
    state.phase === 'day_action' &&
    state.pendingPrompt === null &&
    !isMad &&
    remainingVisits > 0
  ) {
    for (const panel of config.autonomyPanels) {
      const ps = state.autonomyPanels[panel.id]
      if (!ps || ps.visitedTodayBy !== null) continue
      const effIdx = Math.min(6, ps.cursorIndex + cursorOffset)
      const val = panel.trackValues[effIdx]
      const hasSeat = ps.seats.includes(activePlayer.id)
      const oppNeed =
        panel.category === 'person'
          ? config.talkOpportunityCost
          : config.placeVisitOpportunityCost

      const gainNode =
        panel.trackRewardType === 'draw' ? (
          <span className="wh-fx-token wh-fx-pos">
            <b>+{val}</b>
            <ResourceIcon type="card" size={14} />
            {hasSeat && <ResourceIcon type="seat" size={12} />}
          </span>
        ) : panel.trackRewardType === 'salvage' ? (
          <span className="wh-fx-token wh-fx-pos">
            <b>{val}</b>
            <ResourceIcon type="discard" size={14} />
            <ActionArrow size={12} />
            <b>+1</b>
            <ResourceIcon type="card" size={14} />
            {hasSeat && <ResourceIcon type="seat" size={12} />}
          </span>
        ) : panel.trackRewardType === 'sanity' ? (
          <span className="wh-fx-token wh-fx-pos">
            <b>+{val}</b>
            <ResourceIcon type="sanity" size={14} />
            {hasSeat && <ResourceIcon type="seat" size={12} />}
          </span>
        ) : panel.trackRewardType === 'stamina' ? (
          <span className="wh-fx-token wh-fx-pos">
            <ResourceIcon type="stamina" size={18} value={`+${val}`} />
            {hasSeat && <ResourceIcon type="seat" size={12} />}
          </span>
        ) : (
          <span className="wh-fx-token wh-fx-pos">
            <b>+{val}</b>
            <ResourceIcon type={panel.trackRewardType} size={14} />
            {hasSeat && <ResourceIcon type="seat" size={12} />}
          </span>
        )

      if (activePlayer.resources.opp >= oppNeed) {
        visitOptions.push({
          key: `${panel.id}:opp`,
          panelId: panel.id,
          payTrust: false,
          label: `${panel.category === 'person' ? '交谈' : '前往'} · ${panel.name}`,
          costNode: (
            <span className="wh-fx-token wh-fx-neg">
              <b>-{oppNeed}</b>
              <ResourceIcon type="opp" size={15} />
            </span>
          ),
          gainNode
        })
      }
      if (
        panel.category === 'person' &&
        hasSeat &&
        activePlayer.resources.trust >= talkTrustCost
      ) {
        visitOptions.push({
          key: `${panel.id}:trust`,
          panelId: panel.id,
          payTrust: true,
          label: `交谈 · ${panel.name}`,
          costNode: (
            <span className="wh-fx-token wh-fx-neg">
              <b>-{talkTrustCost}</b>
              <ResourceIcon type="trust" size={15} />
            </span>
          ),
          gainNode
        })
      }
    }
  }

  // 计算可建立常驻关系/买地图的外围面板选项
  const buildRelationOptions: {
    panelId: string
    label: string
    costNode: React.ReactNode
    rewardNode: React.ReactNode
  }[] = []

  if (state.phase === 'day_action' && state.pendingPrompt === null && !isMad) {
    for (const panel of config.autonomyPanels) {
      const ps = state.autonomyPanels[panel.id]
      if (!ps || ps.seats.includes(activePlayer.id)) continue
      if (ps.seats.length >= getPanelMaxSeats(panel, config)) continue

      if (panel.category === 'person') {
        const trustCost = getBuildRelationTrustCost(activePlayer, config, panel)
        if (activePlayer.resources.trust < trustCost) continue
        buildRelationOptions.push({
          panelId: panel.id,
          label: `打好关系 · ${panel.name}`,
          costNode: (
            <span className="wh-fx-token wh-fx-neg">
              <ResourceIcon type="trust" size={15} />
              <span>信任度 -{trustCost}</span>
            </span>
          ),
          rewardNode: panel.relationReward.effect ? (
            <EffectIconsStrip
              effect={panel.relationReward.effect}
              compact={true}
              showNativeNames={true}
            />
          ) : null
        })
      } else {
        const clueCost = panel.relationCost ?? config.buyMapClueCost
        if (activePlayer.resources.clue < clueCost) continue
        buildRelationOptions.push({
          panelId: panel.id,
          label: `熟悉环境 · ${panel.name}`,
          costNode: (
            <span className="wh-fx-token wh-fx-neg">
              <ResourceIcon type="clue" size={15} />
              <span>线索 -{clueCost}</span>
            </span>
          ),
          rewardNode: panel.relationReward.grantTag ? (
            <span className="wh-fx-token wh-fx-pos">
              <TagMedallion tag={panel.relationReward.grantTag} size={16} />
              <span>{TAG_LABELS[panel.relationReward.grantTag]}标志 +1</span>
            </span>
          ) : panel.relationReward.effect ? (
            <EffectIconsStrip
              effect={panel.relationReward.effect}
              compact={true}
              showNativeNames={true}
            />
          ) : null
        })
      }
    }
  }

  const validMapNodes = getValidNextMapNodes(state, activePlayer, config)
  const canClueRoute =
    state.phase === 'day_action' &&
    state.pendingPrompt === null &&
    !isMad &&
    activePlayer.resources.clue >= config.advanceRouteClueCost &&
    validMapNodes.length > 0

  const canHazardChaos =
    state.phase === 'day_action' &&
    state.pendingPrompt === null &&
    !isMad &&
    activePlayer.resources.hazard >= config.advanceChaosHazardCost &&
    state.tracks.chaos < config.chaosMax

  const claimableMilestones =
    state.phase === 'day_action' &&
    state.pendingPrompt === null &&
    !isMad &&
    state.claimedMilestones.length < config.maxClaimedMilestones &&
    activePlayer.resources.stamina >= config.milestoneClaimStaminaCost
      ? config.milestones.filter((ms) => {
          const already = state.claimedMilestones.some(
            (c) => c.milestoneId === ms.id
          )
          if (already) return false
          if (ms.minDay !== undefined && state.day < ms.minDay) return false
          const cur = getMilestoneMetricValue(state, activePlayer, ms.metric, config)
          return cur >= getMilestoneTarget(state, ms)
        })
      : []

  const nextAwardCost = getNextAwardFundCost(state, config)
  const fundableAwards =
    state.phase === 'day_action' &&
    state.pendingPrompt === null &&
    !isMad &&
    state.fundedAwards.length < config.maxFundedAwards &&
    activePlayer.resources.stamina >= nextAwardCost
      ? config.awards.filter(
          (aw) => !state.fundedAwards.some((f) => f.awardId === aw.id)
        )
      : []

  // 公共标准行动（除舍弃外）
  const cuteCost = getStandardActionCost(activePlayer, 'act_cute', config)
  const medCost = getStandardActionCost(activePlayer, 'meditate', config)
  const coopCost = getStandardActionCost(activePlayer, 'cooperate_exp', config)
  const scoutCost = getStandardActionCost(activePlayer, 'scout_route', config)
  const sabCost = getStandardActionCost(activePlayer, 'sabotage', config)

  const affordableStandardProjects: {
    key: StandardActionKey
    name: string
    cost: number
    effectNode: React.ReactNode
  }[] = []

  if (state.phase === 'day_action' && state.pendingPrompt === null) {
    if (
      activePlayer.resources.stamina >= medCost &&
      activePlayer.sanity < config.maxSanity
    ) {
      affordableStandardProjects.push({
        key: 'meditate',
        name: '冥想',
        cost: medCost,
        effectNode: (
          <span className="wh-fx-token wh-fx-pos">
            <ResourceIcon type="sanity" size={16} />
            <span>理智 +{sa.meditateSanityGain}</span>
          </span>
        )
      })
    }
    if (activePlayer.resources.stamina >= cuteCost) {
      affordableStandardProjects.push({
        key: 'act_cute',
        name: '卖萌',
        cost: cuteCost,
        effectNode: (
          <ProductionBox
            attr="freedom"
            amount={sa.actCuteFreedomGain}
            showLabel={true}
            iconSize={14}
            mini={true}
          />
        )
      })
    }
    if (
      activePlayer.resources.stamina >= coopCost &&
      state.tracks.authority < config.authorityMax
    ) {
      affordableStandardProjects.push({
        key: 'cooperate_exp',
        name: '配合实验',
        cost: coopCost,
        effectNode: (
          <span className="wh-fx-token wh-fx-amber">
            <ResourceIcon type="authority" size={16} />
            <span>权限 +1</span>
          </span>
        )
      })
    }
    if (
      activePlayer.resources.stamina >= scoutCost &&
      validMapNodes.length > 0
    ) {
      affordableStandardProjects.push({
        key: 'scout_route',
        name: '侦查路线',
        cost: scoutCost,
        effectNode: (
          <span className="wh-fx-token wh-fx-pos">
            <ResourceIcon type="route" size={16} />
            <span>路线 +1</span>
          </span>
        )
      })
    }
    if (
      activePlayer.resources.stamina >= sabCost &&
      state.tracks.chaos < config.chaosMax
    ) {
      affordableStandardProjects.push({
        key: 'sabotage',
        name: '蓄意破坏',
        cost: sabCost,
        effectNode: (
          <span className="wh-fx-token wh-fx-danger">
            <ResourceIcon type="chaos" size={16} />
            <span>混乱 +1</span>
          </span>
        )
      })
    }
  }

  // 构建当前合法的单选大类列表（严格对齐殖民火星 OrOptions）
  const availableCategories: { key: DayActionCategory, title: string }[] = []
  if (playableHandIds.length > 0 || disabledHandEntries.length > 0) {
    availableCategories.push({
      key: 'play_card',
      title: '打出手牌'
    })
  }
  if (skillOptions.length > 0) {
    availableCategories.push({
      key: 'active_skill',
      title: '发动技能'
    })
  }
  if (visitOptions.length > 0) {
    availableCategories.push({
      key: 'visit_autonomy',
      title: '自主行动'
    })
  }
  if (buildRelationOptions.length > 0) {
    availableCategories.push({
      key: 'build_relation',
      title: '打好关系'
    })
  }
  if (canClueRoute) {
    availableCategories.push({
      key: 'clue_route',
      title: '线索探路'
    })
  }
  if (canHazardChaos) {
    availableCategories.push({
      key: 'hazard_chaos',
      title: '制造混乱'
    })
  }
  if (claimableMilestones.length > 0) {
    availableCategories.push({
      key: 'claim_milestone',
      title: '宣告里程碑'
    })
  }
  if (fundableAwards.length > 0) {
    availableCategories.push({
      key: 'fund_award',
      title: '开启奖项'
    })
  }
  if (affordableStandardProjects.length > 0) {
    availableCategories.push({
      key: 'standard_project',
      title: '标准行动'
    })
  }
  if (activePlayer.hand.length > 0) {
    availableCategories.push({
      key: 'discard_for_stamina',
      title: '舍弃手牌'
    })
  }
  const allTracksMax =
    state.tracks.route >= config.routeMax &&
    state.tracks.authority >= config.authorityMax &&
    state.tracks.chaos >= config.chaosMax

  availableCategories.push({
    key: 'pass_day',
    title: allTracksMax ? '结束今日 · 越狱结算' : '结束今日'
  })

  // 自动校准默认选中的单选大类：每逢进入新一天或换手，强制脱离昨日残留的「结束今日」
  useEffect(() => {
    if (state.phase !== 'day_action' || state.pendingPrompt !== null) return
    const turnKey = `${state.day}:${state.phase}:${state.activePlayerIndex}`
    const isFreshTurn = lastTurnResetKeyRef.current !== turnKey
    if (isFreshTurn) {
      lastTurnResetKeyRef.current = turnKey
    }
    const exists = availableCategories.some((c) => c.key === selectedCategory)
    const onlyDisabledPlay =
      selectedCategory === 'play_card' &&
      playableHandIds.length === 0 &&
      availableCategories.length > 1
    const stuckOnPassFromPrevDay =
      isFreshTurn &&
      selectedCategory === 'pass_day' &&
      availableCategories.some(
        (c) =>
          c.key !== 'pass_day' &&
          (c.key !== 'play_card' || playableHandIds.length > 0)
      )

    if (!exists || onlyDisabledPlay || stuckOnPassFromPrevDay) {
      const preferred =
        playableHandIds.length > 0
          ? 'play_card'
          : availableCategories.find(
              (c) => c.key !== 'play_card' && c.key !== 'pass_day'
            )?.key ?? 'pass_day'
      setSelectedCategory(preferred)
    }
  }, [
    state.day,
    state.phase,
    state.pendingPrompt,
    state.activePlayerIndex,
    activePlayer.actionsTakenThisTurn,
    playableHandIds.length,
    availableCategories.length
  ])

  useEffect(() => {
    if (
      playableHandIds.length > 0 &&
      (!selectedHandCardId || !playableHandIds.includes(selectedHandCardId))
    ) {
      setSelectedHandCardId(playableHandIds[0])
    } else if (playableHandIds.length === 0) {
      setSelectedHandCardId(null)
    }
  }, [playableHandIds.join(',')])

  useEffect(() => {
    if (
      skillOptions.length > 0 &&
      (!selectedSkillUid || !skillOptions.some((s) => s.uid === selectedSkillUid))
    ) {
      setSelectedSkillUid(skillOptions[0].uid)
    }
  }, [skillOptions.map((s) => s.uid).join(',')])

  useEffect(() => {
    if (
      visitOptions.length > 0 &&
      (!selectedVisitKey || !visitOptions.some((v) => v.key === selectedVisitKey))
    ) {
      setSelectedVisitKey(visitOptions[0].key)
    }
  }, [visitOptions.map((v) => v.key).join(',')])

  useEffect(() => {
    if (
      buildRelationOptions.length > 0 &&
      (!selectedRelationPanelId ||
        !buildRelationOptions.some((b) => b.panelId === selectedRelationPanelId))
    ) {
      setSelectedRelationPanelId(buildRelationOptions[0].panelId)
    }
  }, [buildRelationOptions.map((b) => b.panelId).join(',')])

  useEffect(() => {
    if (
      claimableMilestones.length > 0 &&
      (!selectedMilestoneId ||
        !claimableMilestones.some((m) => m.id === selectedMilestoneId))
    ) {
      setSelectedMilestoneId(claimableMilestones[0].id)
    }
  }, [claimableMilestones.map((m) => m.id).join(',')])

  useEffect(() => {
    if (
      fundableAwards.length > 0 &&
      (!selectedAwardId || !fundableAwards.some((a) => a.id === selectedAwardId))
    ) {
      setSelectedAwardId(fundableAwards[0].id)
    }
  }, [fundableAwards.map((a) => a.id).join(',')])

  useEffect(() => {
    if (
      affordableStandardProjects.length > 0 &&
      (!selectedStdKey ||
        !affordableStandardProjects.some((s) => s.key === selectedStdKey))
    ) {
      setSelectedStdKey(affordableStandardProjects[0].key)
    }
  }, [affordableStandardProjects.map((s) => s.key).join(',')])

  useEffect(() => {
    if (
      activePlayer.hand.length > 0 &&
      (!selectedDiscardCardId || !activePlayer.hand.includes(selectedDiscardCardId))
    ) {
      setSelectedDiscardCardId(activePlayer.hand[0])
    }
  }, [activePlayer.hand.join(',')])

  // 联动左侧外围版图的高亮与点击选中
  useEffect(() => {
    if (!onBoardHighlightPanelsChange) return
    if (state.pendingPrompt?.kind === 'select_autonomy_panel') {
      const validIds = state.pendingPrompt.validPanelIds
      onBoardHighlightPanelsChange(validIds, promptSingleId, (pid) =>
        onResolvePrompt({ kind: 'select_autonomy_panel', panelId: pid })
      )
      return
    }
    if (state.phase === 'day_action' && state.pendingPrompt === null) {
      if (selectedCategory === 'visit_autonomy') {
        const ids = Array.from(new Set(visitOptions.map((v) => v.panelId)))
        const curPid = visitOptions.find((v) => v.key === selectedVisitKey)?.panelId ?? null
        onBoardHighlightPanelsChange(ids, curPid, (pid) => {
          const match = visitOptions.find((v) => v.panelId === pid)
          if (match) setSelectedVisitKey(match.key)
        })
        return
      }
      if (selectedCategory === 'build_relation') {
        const ids = buildRelationOptions.map((b) => b.panelId)
        onBoardHighlightPanelsChange(ids, selectedRelationPanelId, (pid) =>
          setSelectedRelationPanelId(pid)
        )
        return
      }
    }
    onBoardHighlightPanelsChange([], null, undefined)
  }, [
    state.phase,
    state.pendingPrompt,
    selectedCategory,
    selectedVisitKey,
    selectedRelationPanelId,
    promptSingleId,
    visitOptions.length,
    buildRelationOptions.length
  ])

  // 双人同屏隐私遮罩交接保护
  if (state.mode === 'pvp' && privacyShield && shieldUnlockedFor !== decidingPlayer.id) {
    return (
      <section ref={wfCardRef} className={`wh-wf-card wh-wf-border-${decidingPlayer.color}`}>
        <div className="wh-wf-handover">
          <span className={`wh-player-pill wh-pill-${decidingPlayer.color}`}>
            {decidingPlayer.name}
          </span>
          <h3>请交接操作权</h3>
          <div className="wh-wf-handover-btns">
            <button
              type="button"
              className="wh-btn wh-btn-primary"
              onClick={() => setShieldUnlockedFor(decidingPlayer.id)}
            >
              准备就绪
            </button>
            <button
              type="button"
              className="wh-btn wh-btn-xs wh-btn-outline"
              onClick={onTogglePrivacy}
            >
              切换明牌
            </button>
          </div>
        </div>
      </section>
    )
  }

  // ==================== 1. 晨间轮抽阶段（原地展示，不遮挡左侧版图与上方个人面板） ====================
  if (state.phase === 'morning_draft') {
    return (
      <section ref={wfCardRef} className={`wh-wf-card wh-wf-border-${decidingPlayer.color}`}>
        <div className="wh-wf-header">
          <div className="wh-wf-hdr-left">
            <span className={`wh-player-pill wh-pill-${decidingPlayer.color}`}>
              {decidingPlayer.name}
            </span>
            <span className="wh-wf-title">第 {state.day} 天 · 晨间轮抽留牌</span>
          </div>
          <button
            type="button"
            className="wh-btn wh-btn-primary"
            disabled={!draftPickId}
            onClick={() =>
              draftPickId && onSubmitMorningDraft(decidingPlayer.id, draftPickId)
            }
          >
            确认留牌
          </button>
        </div>

        <div className="wh-wf-body">
          <div className="wh-cards-grid wh-wf-cards-grid">
            {decidingPlayer.draftPack.map((cid) => {
              const c = CARD_MAP[cid]
              if (!c) return null
              return (
                <ProjectCardView
                  key={cid}
                  card={c}
                  effectiveCost={getEffectiveCardCost(decidingPlayer, c)}
                  selected={draftPickId === cid}
                  onClick={() => setDraftPickId(cid)}
                />
              )
            })}
          </div>

          {decidingPlayer.morningCandidates.length > 0 && (
            <div className="wh-wf-sub-preview">
              <div className="wh-section-heading">
                今晨已留候选牌 {decidingPlayer.morningCandidates.length}
              </div>
              <div className="wh-cards-grid wh-grid-compact">
                {decidingPlayer.morningCandidates.map((cid) => (
                  <ProjectCardView key={cid} card={CARD_MAP[cid]} compact={true} />
                ))}
              </div>
            </div>
          )}
        </div>
      </section>
    )
  }

  // ==================== 2. 晨间买牌阶段（对标 Research 买牌，版图与面板全程可见） ====================
  if (state.phase === 'morning_buy') {
    const buyCost = morningBuyIds.length * config.cardBuyCost
    const remainingSta = decidingPlayer.resources.stamina - buyCost
    const allSelected =
      decidingPlayer.morningCandidates.length > 0 &&
      morningBuyIds.length === decidingPlayer.morningCandidates.length

    return (
      <section ref={wfCardRef} className={`wh-wf-card wh-wf-border-${decidingPlayer.color}`}>
        <div className="wh-wf-header">
          <div className="wh-wf-hdr-left">
            <span className={`wh-player-pill wh-pill-${decidingPlayer.color}`}>
              {decidingPlayer.name}
            </span>
            <span className="wh-wf-title">第 {state.day} 天 · 晨间购买手牌</span>
          </div>

          <div className="wh-wf-hdr-right">
            <span
              className={`wh-budget-item ${remainingSta < 0 ? 'wh-text-danger' : 'wh-text-ok'}`}
            >
              买后剩余{' '}
              <ResourceIcon type="stamina" size={20} value={remainingSta} />
            </span>
            {decidingPlayer.morningCandidates.length > 1 && (
              <button
                type="button"
                className="wh-btn wh-btn-xs wh-btn-outline"
                onClick={() =>
                  setMorningBuyIds(
                    allSelected ? [] : [...decidingPlayer.morningCandidates]
                  )
                }
              >
                {allSelected ? '清空选择' : '全选'}
              </button>
            )}
            <button
              type="button"
              className="wh-btn wh-btn-primary"
              disabled={remainingSta < 0}
              onClick={() => onConfirmMorningBuy(decidingPlayer.id, morningBuyIds)}
            >
              确认买留 {morningBuyIds.length} 张
            </button>
          </div>
        </div>

        <div className="wh-wf-body">
          <div className="wh-cards-grid wh-wf-cards-grid">
            {decidingPlayer.morningCandidates.map((cid) => {
              const c = CARD_MAP[cid]
              if (!c) return null
              return (
                <ProjectCardView
                  key={cid}
                  card={c}
                  effectiveCost={getEffectiveCardCost(decidingPlayer, c)}
                  selected={morningBuyIds.includes(cid)}
                  onClick={() =>
                    setMorningBuyIds((prev) =>
                      prev.includes(cid)
                        ? prev.filter((x) => x !== cid)
                        : [...prev, cid]
                    )
                  }
                />
              )
            })}
          </div>
        </div>
      </section>
    )
  }

  // ==================== 3. 衍生子步骤待决策态（pendingPrompt !== null，绝不弹全屏黑罩） ====================
  if (state.pendingPrompt !== null) {
    const prompt = state.pendingPrompt

    return (
      <section ref={wfCardRef} className={`wh-wf-card wh-wf-border-${decidingPlayer.color}`}>
        <div className="wh-wf-header">
          <div className="wh-wf-hdr-left">
            <span className={`wh-player-pill wh-pill-${decidingPlayer.color}`}>
              {decidingPlayer.name}
            </span>
            <span className="wh-wf-title">{prompt.sourceLabel}</span>
          </div>
          {canUndo && (
            <button
              type="button"
              className="wh-btn wh-btn-xs wh-btn-outline"
              onClick={onUndo}
            >
              撤回此步
            </button>
          )}
        </div>

        <div className="wh-wf-body">
          {prompt.kind === 'select_map_node' && (
            <div className="wh-wf-substep">
              <div className="wh-wf-instruction">选择地图节点</div>
              <div className="wh-wf-node-list">
                {prompt.validNodeIds.map((nid) => {
                  const node = config.mapNodes.find((n) => n.id === nid)
                  if (!node) return null
                  const sanCost = getMapNodeSanityCost(state, node, config)
                  const ringLbl =
                    node.ring === 3 ? '中枢' : node.ring === 2 ? '中环' : '外环'
                  return (
                    <button
                      key={nid}
                      type="button"
                      className="wh-wf-node-btn"
                      onClick={() =>
                        onResolvePrompt({ kind: 'select_map_node', nodeId: nid })
                      }
                    >
                      <span className={`wh-node-ring-tag wh-nrt-${node.ring}`}>
                        {ringLbl}
                      </span>
                      <span className="wh-wf-node-name">{node.name}</span>
                      {sanCost > 0 && (
                        <span className="wh-fx-token wh-fx-neg">
                          <ResourceIcon type="sanity" size={14} />
                          <b>-{sanCost}</b>
                        </span>
                      )}
                      {node.reward && (
                        <EffectIconsStrip
                          effect={node.reward}
                          compact={true}
                          showNativeNames={false}
                        />
                      )}
                      {(node.vp ?? 0) > 0 && (
                        <ResourceIcon type="karma" size={17} value={node.vp} />
                      )}
                    </button>
                  )
                })}
              </div>
            </div>
          )}

          {prompt.kind === 'discard_hand' && (
            <div className="wh-wf-substep">
              <div className="wh-wf-instruction">
                弃置手牌 {promptMultiIds.length}/{prompt.count}
              </div>
              <div className="wh-cards-grid wh-wf-cards-grid">
                {decidingPlayer.hand.map((cid) => (
                  <ProjectCardView
                    key={cid}
                    card={CARD_MAP[cid]}
                    selected={promptMultiIds.includes(cid)}
                    onClick={() =>
                      setPromptMultiIds((prev) => {
                        if (prev.includes(cid)) return prev.filter((x) => x !== cid)
                        if (prev.length >= prompt.count) {
                          return [...prev.slice(1), cid]
                        }
                        return [...prev, cid]
                      })
                    }
                  />
                ))}
              </div>
              <div className="wh-wf-submit-row">
                <button
                  type="button"
                  className="wh-btn wh-btn-primary"
                  disabled={promptMultiIds.length !== prompt.count}
                  onClick={() =>
                    onResolvePrompt({
                      kind: 'discard_hand',
                      cardIds: promptMultiIds
                    })
                  }
                >
                  确认弃置
                </button>
              </div>
            </div>
          )}

          {(prompt.kind === 'salvage_discard' ||
            prompt.kind === 'peek_pick_one' ||
            prompt.kind === 'peek_two_pick_one') && (
            <div className="wh-wf-substep">
              <div className="wh-wf-instruction">选择 1 张手牌</div>
              <div className="wh-cards-grid wh-wf-cards-grid">
                {prompt.candidateCardIds.map((cid) => (
                  <ProjectCardView
                    key={cid}
                    card={CARD_MAP[cid]}
                    selected={promptSingleId === cid}
                    onClick={() => setPromptSingleId(cid)}
                  />
                ))}
              </div>
              <div className="wh-wf-submit-row">
                <button
                  type="button"
                  className="wh-btn wh-btn-primary"
                  disabled={!promptSingleId}
                  onClick={() => {
                    if (!promptSingleId) return
                    if (prompt.kind === 'salvage_discard') {
                      onResolvePrompt({
                        kind: 'salvage_discard',
                        cardId: promptSingleId
                      })
                    } else {
                      onResolvePrompt({
                        kind: 'peek_pick_one',
                        cardId: promptSingleId
                      })
                    }
                  }}
                >
                  确认
                </button>
              </div>
            </div>
          )}

          {prompt.kind === 'peek_buy_cards' && (
            <div className="wh-wf-substep">
              <div className="wh-wf-instruction">购买手牌</div>
              <div className="wh-cards-grid wh-wf-cards-grid">
                {prompt.cardIds.map((cid) => (
                  <ProjectCardView
                    key={cid}
                    card={CARD_MAP[cid]}
                    selected={promptMultiIds.includes(cid)}
                    onClick={() =>
                      setPromptMultiIds((prev) =>
                        prev.includes(cid)
                          ? prev.filter((x) => x !== cid)
                          : [...prev, cid]
                      )
                    }
                  />
                ))}
              </div>
              <div className="wh-wf-submit-row">
                <span className="wh-budget-item">
                  体力{' '}
                  <ResourceIcon
                    type="stamina"
                    size={20}
                    value={`-${promptMultiIds.length * prompt.buyCost}`}
                  />
                </span>
                <button
                  type="button"
                  className="wh-btn wh-btn-primary"
                  disabled={
                    decidingPlayer.resources.stamina <
                    promptMultiIds.length * prompt.buyCost
                  }
                  onClick={() =>
                    onResolvePrompt({
                      kind: 'peek_buy_cards',
                      boughtCardIds: promptMultiIds
                    })
                  }
                >
                  确认
                </button>
              </div>
            </div>
          )}

          {prompt.kind === 'peek_top_buy' && (
            <div className="wh-wf-substep">
              <div className="wh-wf-single-card">
                <ProjectCardView card={CARD_MAP[prompt.cardId]} />
              </div>
              <div className="wh-wf-submit-row">
                <button
                  type="button"
                  className="wh-btn wh-btn-primary"
                  disabled={decidingPlayer.resources.stamina < prompt.buyCost}
                  onClick={() => onResolvePrompt({ kind: 'peek_top_buy', buy: true })}
                >
                  购买
                  <ResourceIcon
                    type="stamina"
                    size={17}
                    value={`-${prompt.buyCost}`}
                  />
                </button>
                <button
                  type="button"
                  className="wh-btn wh-btn-outline"
                  onClick={() =>
                    onResolvePrompt({ kind: 'peek_top_buy', buy: false })
                  }
                >
                  弃置
                </button>
              </div>
            </div>
          )}

          {prompt.kind === 'select_item_card' && (
            <div className="wh-wf-substep">
              <div className="wh-wf-instruction">选择物品牌</div>
              <div className="wh-cards-grid wh-wf-cards-grid">
                {prompt.validCardIds.map((cid) => (
                  <ProjectCardView
                    key={cid}
                    card={CARD_MAP[cid]}
                    tokensOnCard={decidingPlayer.cardTokens[cid] ?? 0}
                    selected={promptSingleId === cid}
                    onClick={() => setPromptSingleId(cid)}
                  />
                ))}
              </div>
              <div className="wh-wf-submit-row">
                <button
                  type="button"
                  className="wh-btn wh-btn-primary"
                  disabled={!promptSingleId}
                  onClick={() =>
                    promptSingleId &&
                    onResolvePrompt({
                      kind: 'select_item_card',
                      cardId: promptSingleId
                    })
                  }
                >
                  确认
                </button>
              </div>
            </div>
          )}

          {prompt.kind === 'select_autonomy_panel' && (
            <div className="wh-wf-substep">
              <div className="wh-wf-instruction">选择面板</div>
              <div className="wh-wf-node-list">
                {prompt.validPanelIds.map((pid) => {
                  const pDef = config.autonomyPanels.find((p) => p.id === pid)
                  if (!pDef) return null
                  return (
                    <button
                      key={pid}
                      type="button"
                      className="wh-wf-node-btn"
                      onClick={() =>
                        onResolvePrompt({
                          kind: 'select_autonomy_panel',
                          panelId: pid
                        })
                      }
                    >
                      <span className="wh-wf-node-name">{pDef.name}</span>
                      {pDef.relationReward.grantTag && (
                        <TagMedallion tag={pDef.relationReward.grantTag} size={16} />
                      )}
                      {pDef.relationReward.effect && (
                        <EffectIconsStrip
                          effect={pDef.relationReward.effect}
                          compact={true}
                          showNativeNames={true}
                        />
                      )}
                    </button>
                  )
                })}
              </div>
            </div>
          )}

          {prompt.kind === 'choose_effect' && (
            <div className="wh-wf-substep">
              <div className="wh-wf-instruction">选择效果</div>
              <div className="wh-wf-radio-sublist">
                {prompt.options.map((opt) => (
                  <label key={opt.id} className="wh-wf-sub-radio">
                    <input
                      type="radio"
                      name="choose-effect-opt"
                      checked={promptSingleId === opt.id}
                      onChange={() => setPromptSingleId(opt.id)}
                    />
                    <EffectIconsStrip
                      effect={opt.effect}
                      compact={true}
                      showNativeNames={true}
                    />
                  </label>
                ))}
              </div>
              <div className="wh-wf-submit-row">
                <button
                  type="button"
                  className="wh-btn wh-btn-primary"
                  disabled={!promptSingleId}
                  onClick={() =>
                    promptSingleId &&
                    onResolvePrompt({
                      kind: 'choose_effect',
                      optionId: promptSingleId
                    })
                  }
                >
                  确认
                </button>
              </div>
            </div>
          )}

          {prompt.kind === 'choose_burst_amount' && (
            <div className="wh-wf-substep">
              <div className="wh-ipb-unit">
                <ResourceIcon type={prompt.resource} size={18} />
                <span>{RES_LABELS[prompt.resource]}</span>
                <button
                  type="button"
                  className="wh-btn wh-btn-xs"
                  disabled={burstAmount <= prompt.min}
                  onClick={() =>
                    setBurstAmount((v) => Math.max(prompt.min, v - 1))
                  }
                >
                  -
                </button>
                <b className="wh-ipb-count">{burstAmount}</b>
                <button
                  type="button"
                  className="wh-btn wh-btn-xs"
                  disabled={burstAmount >= prompt.max}
                  onClick={() =>
                    setBurstAmount((v) => Math.min(prompt.max, v + 1))
                  }
                >
                  +
                </button>
                <ActionArrow size={14} />
                <ResourceIcon
                  type="stamina"
                  size={22}
                  value={`+${burstAmount * prompt.staminaPerUnit}`}
                />
                {prompt.bonusDrawAtLeast &&
                  burstAmount >= prompt.bonusDrawAtLeast && (
                    <span className="wh-fx-token wh-fx-pos">
                      <ResourceIcon type="card" size={16} />
                      <b>+1</b>
                    </span>
                  )}
              </div>
              <div className="wh-wf-submit-row">
                <button
                  type="button"
                  className="wh-btn wh-btn-primary"
                  onClick={() =>
                    onResolvePrompt({
                      kind: 'choose_burst_amount',
                      amount: burstAmount
                    })
                  }
                >
                  确认
                </button>
              </div>
            </div>
          )}
        </div>
      </section>
    )
  }

  // ==================== 4. 日间标准回合：殖民火星式 OrOptions 单选折叠决策面板 ====================
  const activeSelectedCard =
    selectedHandCardId && playableHandIds.includes(selectedHandCardId)
      ? CARD_MAP[selectedHandCardId]
      : null

  return (
    <section ref={wfCardRef} className={`wh-wf-card wh-wf-border-${activePlayer.color}`}>
      <div className="wh-wf-header">
        <div className="wh-wf-hdr-left">
          <span className={`wh-player-pill wh-pill-${activePlayer.color}`}>
            {activePlayer.name}
          </span>
          <span className="wh-wf-title">
            动作 {activePlayer.actionsTakenThisTurn + 1} / 2
          </span>
          <span className="wh-wf-pips" aria-hidden="true">
            {[0, 1].map((i) => (
              <i key={i} className={i <= activePlayer.actionsTakenThisTurn ? 'on' : ''} />
            ))}
          </span>
          {isMad && <span className="wh-mad-badge">疯狂</span>}
        </div>

        {canUndo && (
          <button
            type="button"
            className="wh-btn wh-btn-xs wh-btn-outline"
            onClick={onUndo}
          >
            撤回
          </button>
        )}
      </div>

      <div className="wh-wf-or-options">
        {availableCategories.map((cat) => {
          const isSelected = selectedCategory === cat.key
          return (
            <div
              key={cat.key}
              className={`wh-wf-option-block ${isSelected ? 'wh-wf-option-open' : ''}`}
            >
              <label className="wh-wf-radio-row">
                <input
                  type="radio"
                  name="wh-day-action-or"
                  checked={isSelected}
                  onChange={() => setSelectedCategory(cat.key)}
                />
                <span className="wh-wf-radio-title">{cat.title}</span>
              </label>

              {isSelected && (
                <div className="wh-wf-option-content">
                  {/* ① 打出一张手牌（SelectProjectCardToPlay + PaymentForm） */}
                  {cat.key === 'play_card' && (
                    <div>
                      {playableHandIds.length > 0 && (
                        <div className="wh-cards-grid wh-wf-cards-grid">
                          {playableHandIds.map((cid) => {
                            const card = CARD_MAP[cid]
                            if (!card) return null
                            return (
                              <ProjectCardView
                                key={cid}
                                card={card}
                                effectiveCost={getEffectiveCardCost(
                                  activePlayer,
                                  card
                                )}
                                selected={selectedHandCardId === cid}
                                onClick={() => setSelectedHandCardId(cid)}
                              />
                            )
                          })}
                        </div>
                      )}

                      {activeSelectedCard && (
                        <div className="wh-wf-payment-wrap">
                          <InlinePlayBar
                            player={activePlayer}
                            card={activeSelectedCard}
                            config={config}
                            onConfirmPlay={(plan) =>
                              onPlayHandCard(activeSelectedCard.id, plan)
                            }
                            onCancel={() => setSelectedHandCardId(null)}
                          />
                        </div>
                      )}

                      {disabledHandEntries.length > 0 && (
                        <div className="wh-wf-disabled-hand-box">
                          <button
                            type="button"
                            className="wh-btn wh-btn-xs wh-btn-outline"
                            onClick={() => setShowDisabledHand((v) => !v)}
                          >
                            不可用 {disabledHandEntries.length}
                          </button>

                          {showDisabledHand && (
                            <div className="wh-cards-grid wh-wf-cards-grid wh-mt-8">
                              {disabledHandEntries.map(({ id, reason }) => {
                                const c = CARD_MAP[id]
                                if (!c) return null
                                return (
                                  <div
                                    key={id}
                                    className="wh-disabled-card-item"
                                    title={reason}
                                  >
                                    <ProjectCardView
                                      card={c}
                                      effectiveCost={getEffectiveCardCost(
                                        activePlayer,
                                        c
                                      )}
                                      disabled={true}
                                      compact={true}
                                    />
                                  </div>
                                )
                              })}
                            </div>
                          )}
                        </div>
                      )}
                    </div>
                  )}

                  {/* ② 发动在场角色或常驻蓝牌主动技能 */}
                  {cat.key === 'active_skill' && (
                    <div>
                      <div className="wh-wf-radio-sublist">
                        {skillOptions.map((sk) => (
                          <label key={sk.uid} className="wh-wf-sub-radio">
                            <input
                              type="radio"
                              name="wh-skill-pick"
                              checked={selectedSkillUid === sk.uid}
                              onChange={() => setSelectedSkillUid(sk.uid)}
                            />
                            <span className="wh-wf-sub-lbl">{sk.title}</span>
                            {sk.subNode}
                          </label>
                        ))}
                      </div>
                      <div className="wh-wf-submit-row">
                        <button
                          type="button"
                          className="wh-btn wh-btn-primary"
                          disabled={!selectedSkillUid}
                          onClick={() => {
                            const chosen = skillOptions.find(
                              (s) => s.uid === selectedSkillUid
                            )
                            if (!chosen) return
                            if (chosen.kind === 'role') {
                              onActivateRole(chosen.targetId)
                            } else if (chosen.kind === 'blue') {
                              onActivateBlue(chosen.targetId)
                            } else {
                              onRedeemTokens(chosen.targetId)
                            }
                          }}
                        >
                          发动技能
                        </button>
                      </div>
                    </div>
                  )}

                  {/* ③ 外出访问话事人或特殊地点（SelectColony） */}
                  {cat.key === 'visit_autonomy' && (
                    <div>
                      <div className="wh-wf-radio-sublist">
                        {visitOptions.map((vo) => (
                          <label key={vo.key} className="wh-wf-sub-radio">
                            <input
                              type="radio"
                              name="wh-visit-pick"
                              checked={selectedVisitKey === vo.key}
                              onChange={() => setSelectedVisitKey(vo.key)}
                            />
                            <span className="wh-wf-sub-lbl">{vo.label}</span>
                            {vo.costNode}
                            <ActionArrow size={13} />
                            {vo.gainNode}
                          </label>
                        ))}
                      </div>
                      <div className="wh-wf-submit-row">
                        <button
                          type="button"
                          className="wh-btn wh-btn-primary"
                          disabled={!selectedVisitKey}
                          onClick={() => {
                            const chosen = visitOptions.find(
                              (v) => v.key === selectedVisitKey
                            )
                            if (chosen) {
                              onVisitPanel(chosen.panelId, chosen.payTrust)
                            }
                          }}
                        >
                          确认
                        </button>
                      </div>
                    </div>
                  )}

                  {/* ④ 打好关系或购买地点地图 */}
                  {cat.key === 'build_relation' && (
                    <div>
                      <div className="wh-wf-radio-sublist">
                        {buildRelationOptions.map((bo) => (
                          <label key={bo.panelId} className="wh-wf-sub-radio">
                            <input
                              type="radio"
                              name="wh-rel-pick"
                              checked={selectedRelationPanelId === bo.panelId}
                              onChange={() => setSelectedRelationPanelId(bo.panelId)}
                            />
                            <span className="wh-wf-sub-lbl">{bo.label}</span>
                            {bo.costNode}
                            <ActionArrow size={13} />
                            {bo.rewardNode}
                          </label>
                        ))}
                      </div>
                      <div className="wh-wf-submit-row">
                        <button
                          type="button"
                          className="wh-btn wh-btn-primary"
                          disabled={!selectedRelationPanelId}
                          onClick={() =>
                            selectedRelationPanelId &&
                            onBuildRelation(selectedRelationPanelId)
                          }
                        >
                          确认
                        </button>
                      </div>
                    </div>
                  )}

                  {/* ⑤ 线索探路 */}
                  {cat.key === 'clue_route' && (
                    <div className="wh-wf-submit-row">
                      <span className="wh-fx-token wh-fx-neg">
                        <b>-{config.advanceRouteClueCost}</b>
                        <ResourceIcon type="clue" size={16} />
                      </span>
                      <ActionArrow size={14} />
                      <span className="wh-fx-token wh-fx-pos">
                        <b>+1</b>
                        <ResourceIcon type="route" size={16} />
                      </span>
                      <span className="wh-fx-token wh-fx-amber">
                        <b>+1</b>
                        <ResourceIcon type="expValue" size={16} />
                      </span>
                      <button
                        type="button"
                        className="wh-btn wh-btn-primary"
                        onClick={onAdvanceRouteByClue}
                      >
                        选择节点
                      </button>
                    </div>
                  )}

                  {/* ⑥ 隐患推进混乱 */}
                  {cat.key === 'hazard_chaos' && (
                    <div className="wh-wf-submit-row">
                      <span className="wh-fx-token wh-fx-neg">
                        <b>-{config.advanceChaosHazardCost}</b>
                        <ResourceIcon type="hazard" size={16} />
                      </span>
                      <ActionArrow size={14} />
                      <span className="wh-fx-token wh-fx-danger">
                        <b>+1</b>
                        <ResourceIcon type="chaos" size={16} />
                      </span>
                      <span className="wh-fx-token wh-fx-amber">
                        <b>+1</b>
                        <ResourceIcon type="expValue" size={16} />
                      </span>
                      <button
                        type="button"
                        className="wh-btn wh-btn-primary"
                        onClick={onAdvanceChaosByHazard}
                      >
                        确认
                      </button>
                    </div>
                  )}

                  {/* ⑦ 宣告里程碑 */}
                  {cat.key === 'claim_milestone' && (
                    <div>
                      <div className="wh-wf-radio-sublist">
                        {claimableMilestones.map((ms) => {
                          const cur = getMilestoneMetricValue(
                            state,
                            activePlayer,
                            ms.metric,
                            config
                          )
                          const target = getMilestoneTarget(state, ms)
                          return (
                            <label key={ms.id} className="wh-wf-sub-radio">
                              <input
                                type="radio"
                                name="wh-ms-pick"
                                checked={selectedMilestoneId === ms.id}
                                onChange={() => setSelectedMilestoneId(ms.id)}
                              />
                              {ms.iconTag && (
                                <TagMedallion tag={ms.iconTag} size={16} />
                              )}
                              <span className="wh-wf-sub-lbl">{ms.name}</span>
                              <span>
                                {cur}/{target}
                              </span>
                              <ResourceIcon type="karma" size={17} value={ms.vp} />
                            </label>
                          )
                        })}
                      </div>
                      <div className="wh-wf-submit-row">
                        <button
                          type="button"
                          className="wh-btn wh-btn-primary"
                          disabled={!selectedMilestoneId}
                          onClick={() =>
                            selectedMilestoneId &&
                            onClaimMilestone(selectedMilestoneId)
                          }
                        >
                          确认
                        </button>
                      </div>
                    </div>
                  )}

                  {/* ⑧ 开启奖项 */}
                  {cat.key === 'fund_award' && (
                    <div>
                      <div className="wh-wf-radio-sublist">
                        {fundableAwards.map((aw) => (
                          <label key={aw.id} className="wh-wf-sub-radio">
                            <input
                              type="radio"
                              name="wh-aw-pick"
                              checked={selectedAwardId === aw.id}
                              onChange={() => setSelectedAwardId(aw.id)}
                            />
                            {aw.iconTag && (
                              <TagMedallion tag={aw.iconTag} size={16} />
                            )}
                            <span className="wh-wf-sub-lbl">{aw.name}</span>
                            <span className="wh-wf-gain-pill">
                              {state.mode === 'solo'
                                ? `${getMilestoneMetricValue(state, activePlayer, aw.metric, config)}/${aw.soloThreshold}`
                                : state.players
                                    .map(
                                      (p) =>
                                        `${p.name} ${getMilestoneMetricValue(state, p, aw.metric, config)}`
                                    )
                                    .join(' · ')}
                            </span>
                          </label>
                        ))}
                      </div>
                      <div className="wh-wf-submit-row">
                        <button
                          type="button"
                          className="wh-btn wh-btn-primary"
                          disabled={!selectedAwardId}
                          onClick={() =>
                            selectedAwardId && onFundAward(selectedAwardId)
                          }
                        >
                          确认
                        </button>
                      </div>
                    </div>
                  )}

                  {/* ⑨ 公共标准行动 */}
                  {cat.key === 'standard_project' && (
                    <div>
                      <div className="wh-wf-radio-sublist">
                        {affordableStandardProjects.map((sp) => (
                          <label key={sp.key} className="wh-wf-sub-radio">
                            <input
                              type="radio"
                              name="wh-std-pick"
                              checked={selectedStdKey === sp.key}
                              onChange={() => setSelectedStdKey(sp.key)}
                            />
                            <span className="wh-wf-sub-lbl">{sp.name}</span>
                            <ResourceIcon
                              type="stamina"
                              size={20}
                              value={`-${sp.cost}`}
                            />
                            <ActionArrow size={13} />
                            {sp.effectNode}
                          </label>
                        ))}
                      </div>
                      <div className="wh-wf-submit-row">
                        <button
                          type="button"
                          className="wh-btn wh-btn-primary"
                          disabled={!selectedStdKey}
                          onClick={() =>
                            selectedStdKey && onExecuteStandard(selectedStdKey)
                          }
                        >
                          确认
                        </button>
                      </div>
                    </div>
                  )}

                  {/* ⑩ 舍弃手牌换取体力（对标 Sell patents） */}
                  {cat.key === 'discard_for_stamina' && (
                    <div>
                      <div className="wh-cards-grid wh-grid-compact">
                        {activePlayer.hand.map((cid) => {
                          const c = CARD_MAP[cid]
                          if (!c) return null
                          return (
                            <ProjectCardView
                              key={cid}
                              card={c}
                              compact={true}
                              selected={selectedDiscardCardId === cid}
                              onClick={() => setSelectedDiscardCardId(cid)}
                            />
                          )
                        })}
                      </div>
                      <div className="wh-wf-submit-row">
                        <button
                          type="button"
                          className="wh-btn wh-btn-primary"
                          disabled={!selectedDiscardCardId}
                          onClick={() =>
                            selectedDiscardCardId &&
                            onExecuteStandard('discard_card', {
                              discardCardId: selectedDiscardCardId
                            })
                          }
                        >
                          舍弃
                          <ResourceIcon
                            type="stamina"
                            size={17}
                            value={`+${sa.discardCardStaminaGain}`}
                          />
                        </button>
                      </div>
                    </div>
                  )}

                  {/* ⑪ 结束今日行动 */}
                  {cat.key === 'pass_day' && (
                    <div className="wh-wf-submit-row">
                      <button
                        type="button"
                        className={`wh-btn ${allTracksMax ? 'wh-btn-primary' : 'wh-btn-slate'}`}
                        onClick={onPassDay}
                      >
                        {allTracksMax ? '结束今日 · 越狱结算' : '结束今日'}
                      </button>
                    </div>
                  )}
                </div>
              )}
            </div>
          )
        })}
      </div>
    </section>
  )
}
