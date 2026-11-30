import { describe, expect, it } from 'vitest'
import { BALANCE_CONFIG } from '../../data/balanceConfig'
import { CARD_MAP, CARDS, ROLE_MAP, ROLES, TALENTS } from '../../data/cards'
import {
  activateRoleAction,
  buildAutonomyRelation,
  buildSetupPreviewPlayer,
  calculateScores,
  confirmMorningBuy,
  confirmSetupSelection,
  createDeckBoxGameState,
  executeStandardAction,
  getValidNextMapNodes,
  passDayAction,
  playHandCard,
  resolvePendingPrompt,
  spendClueAdvanceRoute,
  spendHazardAdvanceChaos,
  startMatch,
  submitDraftPick,
  visitAutonomyPanel
} from '../gameEngine'
import {
  buildDefaultPaymentPlan,
  countPlayerInPlayTags,
  getEffectiveCardCost,
  getPsyConversionRate,
  getStandardActionCost,
  getTrustConversionRate
} from '../payment'
import { canSafelyUndoTransition, commitStateWithUndoGuard } from '../undo'

function autoResolveSetupPrompts(initialState: ReturnType<typeof startMatch>) {
  let state = initialState
  let guard = 0
  while (state.pendingPrompt !== null && guard < 10) {
    guard += 1
    const p = state.pendingPrompt
    if (p.kind === 'select_autonomy_panel') {
      state = resolvePendingPrompt(state, {
        kind: 'select_autonomy_panel',
        panelId: p.validPanelIds[0]
      })
    } else if (p.kind === 'select_map_node') {
      state = resolvePendingPrompt(state, {
        kind: 'select_map_node',
        nodeId: p.validNodeIds[0]
      })
    } else {
      break
    }
  }
  return state
}

describe('白屋硬核模式 v0.2 核心状态机与 v3.0 模块化卡池单元测试', () => {
  it('正式卡池与牌盒配置：6+2 角色、14 天赋、148 张模块化卡池（60 基础 + 48 第一卷六幕 + 40 四套扩展）结构与洗牌准确', () => {
    expect(ROLES.filter((r) => r.isCoreTestRole).length).toBe(6)
    expect(ROLES.length).toBe(8)
    expect(TALENTS.length).toBe(14)
    expect(CARDS.length).toBe(148)

    const baseCards = CARDS.filter((c) => c.pack === 'base')
    const memCards = CARDS.filter((c) => c.pack === 'memory')
    const s1Cards = memCards.filter((c) => c.storyEpisode?.startsWith('Episode-'))
    const extCards = memCards.filter((c) => !c.storyEpisode?.startsWith('Episode-'))
    expect(baseCards.length).toBe(60)
    expect(memCards.length).toBe(88)
    expect(s1Cards.length).toBe(48)
    expect(extCards.length).toBe(40)
    expect(CARDS.filter((c) => c.type === 'green').length).toBe(74)
    expect(CARDS.filter((c) => c.type === 'blue').length).toBe(44)
    expect(CARDS.filter((c) => c.type === 'red').length).toBe(30)

    const defaultBox = createDeckBoxGameState('solo')
    expect(defaultBox.enabledMemoryIds.length).toBe(48)

    const sNoMem = startMatch('solo', [], 42)
    expect(sNoMem.players[0].draftedCards.length + sNoMem.drawPile.length).toBe(60)

    const ep1Ids = memCards
      .filter((c) => c.storyEpisode === 'Episode-01')
      .map((c) => c.id)
    expect(ep1Ids.length).toBe(8)
    const sEp1 = startMatch('solo', ep1Ids, 42)
    expect(sEp1.players[0].draftedCards.length + sEp1.drawPile.length).toBe(60 + 8)

    const s2Ids = memCards
      .filter((c) => c.storyEpisode === 'S2-穹窿')
      .map((c) => c.id)
    expect(s2Ids.length).toBe(10)
    const sS2 = startMatch('solo', s2Ids, 42)
    expect(sS2.players[0].draftedCards.length + sS2.drawPile.length).toBe(60 + 10)
  })

  it('双人对战：完整跑通 5x2 手牌轮抽 -> 4 天赋轮抽 -> 4 角色轮抽 -> 开局选配与首日初始机会发放', () => {
    const allMems = CARDS.filter((c) => c.pack === 'memory').map((c) => c.id)
    let state = startMatch('pvp', allMems, 1001)

    expect(state.phase).toBe('setup_draft_hand_1')
    expect(state.players[0].initialDealtRoles.length).toBe(4)
    expect(state.players[1].initialDealtRoles.length).toBe(4)
    expect(state.players[0].initialDealtTalents.length).toBe(4)
    expect(state.players[1].initialDealtTalents.length).toBe(4)

    while (
      state.phase === 'setup_draft_hand_1' ||
      state.phase === 'setup_draft_hand_2'
    ) {
      const p = state.players[state.activePlayerIndex]
      state = submitDraftPick(state, p.id, p.draftPack[0])
    }
    expect(state.phase).toBe('setup_draft_talent')
    expect(state.players[0].draftedCards.length).toBe(10)
    expect(state.players[1].draftedCards.length).toBe(10)

    while (state.phase === 'setup_draft_talent') {
      const p = state.players[state.activePlayerIndex]
      state = submitDraftPick(state, p.id, p.draftPack[0])
    }
    expect(state.phase).toBe('setup_draft_role')

    while (state.phase === 'setup_draft_role') {
      const p = state.players[state.activePlayerIndex]
      state = submitDraftPick(state, p.id, p.draftPack[0])
    }
    expect(state.phase).toBe('setup_select')
    expect(state.players[0].draftedRoles.length).toBe(4)
    expect(state.players[1].draftedRoles.length).toBe(4)

    const p1 = state.players[0]
    state = confirmSetupSelection(
      state,
      p1.id,
      p1.draftedRoles[0],
      p1.draftedTalents.slice(0, 2),
      p1.draftedCards.slice(0, 3)
    )
    expect(state.phase).toBe('setup_select')

    const p2 = state.players[1]
    state = confirmSetupSelection(
      state,
      p2.id,
      p2.draftedRoles[0],
      p2.draftedTalents.slice(0, 2),
      p2.draftedCards.slice(0, 2)
    )
    state = autoResolveSetupPrompts(state)

    expect(state.phase).toBe('day_action')
    expect(state.day).toBe(1)
    expect(state.players[0].actionsTakenThisTurn).toBe(0)
    expect(state.players[0].resources.opp).toBeGreaterThanOrEqual(
      state.players[0].attributes.freedom
    )
    expect(state.discardPile.length).toBe(15)
  })

  it('双角色模式：发 5 张选 2 名角色，起始体力之和固定减 42、理智向下取整平均、负体质与正体质角色代数求和顺序无关、实时预览与开局结算完全一致', () => {
    expect(BALANCE_CONFIG.dualRoleStaminaDeduction).toBe(42)

    let state = startMatch('solo', [], 2027, BALANCE_CONFIG, { dualRoleMode: true })
    expect(state.dualRoleMode).toBe(true)
    expect(state.players[0].draftedRoles.length).toBe(5)

    state.players[0].draftedRoles = ['R01', 'R02', 'R04', 'R08', 'R05']
    state.players[0].draftedTalents = ['T01', 'T02', 'T03', 'T05']

    const invalidSingle = confirmSetupSelection(
      state,
      'p1',
      ['R01'],
      ['T01', 'T02'],
      []
    )
    expect(invalidSingle.phase).toBe('setup_select')

    // 校验 R04(体质 -1) 与 R08(体质 +1) 正反两种选角顺序下代数求和均为 0，且与实时预览面板一致
    const orderAB = confirmSetupSelection(
      state,
      'p1',
      ['R04', 'R08'],
      ['T02', 'T03'],
      []
    )
    const orderBA = confirmSetupSelection(
      state,
      'p1',
      ['R08', 'R04'],
      ['T02', 'T03'],
      []
    )
    expect(orderAB.players[0].attributes.physique).toBe(0)
    expect(orderBA.players[0].attributes.physique).toBe(0)
    expect(orderAB.players[0].resources.stamina).toBe(
      ROLE_MAP.R04.startingStamina + ROLE_MAP.R08.startingStamina - 42
    )

    const boughtTwo = state.players[0].draftedCards.slice(0, 2)
    const previewP1 = buildSetupPreviewPlayer(
      state.players[0],
      'solo',
      true,
      ['R01', 'R02'],
      ['T01', 'T02'],
      boughtTwo
    )

    state = confirmSetupSelection(
      state,
      'p1',
      ['R01', 'R02'],
      ['T01', 'T02'],
      boughtTwo
    )

    expect(state.phase).toBe('day_action')
    const p1 = state.players[0]
    expect(p1.roleIds).toEqual(['R01', 'R02'])
    expect(p1.sanity).toBe(previewP1.sanity)
    expect(p1.resources.stamina).toBe(previewP1.resources.stamina)
    expect(p1.attributes).toEqual(previewP1.attributes)
    expect(p1.sanity).toBe(
      Math.floor(
        (ROLE_MAP.R01.startingSanity + ROLE_MAP.R02.startingSanity) / 2
      )
    )
    const expectedStartSta =
      ROLE_MAP.R01.startingStamina +
      ROLE_MAP.R02.startingStamina -
      42 +
      8 -
      6
    expect(p1.resources.stamina).toBe(expectedStartSta)
    expect(p1.attributes.compute).toBe(3)
    expect(p1.resources.clue).toBe(2)

    const tags = countPlayerInPlayTags(p1)
    expect(tags.truth).toBe(1)
    expect(tags.psy).toBe(2)

    // 双角色被动同时生效：打出带【异能】与【真相】的 C04 -> 单小伊减 2 费，单小林返 +1 线索
    p1.hand = ['C04']
    p1.resources.psy = 0
    const effCost = getEffectiveCardCost(p1, CARD_MAP.C04)
    expect(effCost).toBe(CARD_MAP.C04.cost - 2)
    const staBefore = p1.resources.stamina
    const clueBefore = p1.resources.clue
    state = playHandCard(state, 'p1', 'C04')
    if (state.pendingPrompt?.kind === 'peek_buy_cards') {
      state = resolvePendingPrompt(state, { kind: 'peek_buy_cards', boughtCardIds: [] })
    }
    expect(state.players[0].resources.stamina).toBe(staBefore - effCost)
    expect(state.players[0].resources.clue).toBe(clueBefore + 1)
  })

  it('殖民火星式选牌混合支付与安全撤回守卫（Undo Guard）：无抽牌无随机可无损撤回，一旦抽牌或看牌或动随机数立即锁定清空撤回栈', () => {
    const allMems = CARDS.filter((c) => c.pack === 'memory').map((c) => c.id)
    let state = startMatch('solo', allMems, 8848)
    let history: ReturnType<typeof startMatch>[] = []

    state.players[0].draftedRoles = ['R04', 'R01', 'R02', 'R05']
    state.players[0].draftedTalents = ['T01', 'T02', 'T03', 'T05']

    // 开局选配切换进入第 1 天时，撤回栈必须保持为空（禁止悔开局）
    const setupRes = commitStateWithUndoGuard(
      state,
      history,
      confirmSetupSelection(state, 'p1', 'R04', ['T01', 'T02'], [])
    )
    state = setupRes.state
    history = setupRes.history
    expect(state.phase).toBe('day_action')
    expect(history.length).toBe(0)

    state.players[0].resources.stamina = 40
    state.players[0].resources.psy = 4
    state.players[0].resources.clue = 8
    state.players[0].hand = ['C01', 'C31']

    // 1. 选牌确认并用 2 点异能（抵 4 体力）+ 6 点体力混合支付打出无摸牌蓝牌 C01：允许安全撤回！
    const planC01 = buildDefaultPaymentPlan(state.players[0], CARD_MAP.C01, BALANCE_CONFIG)
    expect(planC01.psy).toBeGreaterThan(0)
    const beforeC01 = structuredClone(state)
    const playC01Res = commitStateWithUndoGuard(
      state,
      history,
      playHandCard(state, 'p1', 'C01', { stamina: 6, psy: 2, trust: 0 })
    )
    state = playC01Res.state
    history = playC01Res.history
    expect(history.length).toBe(1)
    expect(state.players[0].inPlayBlues).toContain('C01')
    expect(state.players[0].resources.stamina).toBe(34)
    expect(state.players[0].resources.psy).toBe(2)

    // 执行撤回：手牌、体力、异能、动作计数完整无损回退！
    state = history[history.length - 1]
    history = history.slice(0, -1)
    expect(history.length).toBe(0)
    expect(state.players[0].hand).toEqual(beforeC01.players[0].hand)
    expect(state.players[0].resources).toEqual(beforeC01.players[0].resources)
    expect(state.players[0].inPlayBlues).toEqual([])

    // 2. 复合子步骤确定性操作：花 4 线索探路 -> 点选不抽牌的配餐走廊 o_nw (+4 体力)，保持单一原子撤回锚点！
    const step1Route = commitStateWithUndoGuard(
      state,
      history,
      spendClueAdvanceRoute(state, 'p1')
    )
    state = step1Route.state
    history = step1Route.history
    expect(state.pendingPrompt?.kind).toBe('select_map_node')
    expect(history.length).toBe(1)

    const step2NodeNoDraw = commitStateWithUndoGuard(
      state,
      history,
      resolvePendingPrompt(state, { kind: 'select_map_node', nodeId: 'o_nw' })
    )
    state = step2NodeNoDraw.state
    history = step2NodeNoDraw.history
    expect(state.pendingPrompt).toBeNull()
    expect(state.mapNodeOwners.o_nw).toBe('p1')
    expect(history.length).toBe(1)

    // 点一次撤回即可完整退回花线索探路之前的状态
    const restoredBeforeRoute = history[0]
    expect(restoredBeforeRoute.mapNodeOwners.o_nw).toBeUndefined()
    expect(restoredBeforeRoute.players[0].resources.clue).toBe(8)

    // 3. 若接着花 4 线索点选带摸 1 张牌奖励的观察甬道 o_n：drawPile 变动，立即清空整条撤回栈！
    const step3Route = commitStateWithUndoGuard(
      state,
      history,
      spendClueAdvanceRoute(state, 'p1')
    )
    expect(step3Route.history.length).toBe(2)
    const step4NodeDraw = commitStateWithUndoGuard(
      step3Route.state,
      step3Route.history,
      resolvePendingPrompt(step3Route.state, { kind: 'select_map_node', nodeId: 'o_n' })
    )
    expect(step4NodeDraw.state.mapNodeOwners.o_n).toBe('p1')
    expect(step4NodeDraw.history.length).toBe(0)

    // 4. 发动珂珂看牌顶主动技能 / 打出摸牌红牌 C31 / 前往荒废木屋触发随机打捞：均立即锁定不可撤回！
    state = step4NodeDraw.state
    history = [structuredClone(state)]
    const kekeRes = commitStateWithUndoGuard(
      state,
      history,
      activateRoleAction(state, 'p1', 'R04')
    )
    expect(kekeRes.state.pendingPrompt?.kind).toBe('peek_pick_one')
    expect(kekeRes.history.length).toBe(0)

    if (kekeRes.state.pendingPrompt?.kind === 'peek_pick_one') {
      state = resolvePendingPrompt(kekeRes.state, {
        kind: 'peek_pick_one',
        cardId: kekeRes.state.pendingPrompt.candidateCardIds[0]
      })
    }

    state.players[0].sanity = 80
    history = [structuredClone(state)]
    const playDrawCardRes = commitStateWithUndoGuard(
      state,
      history,
      playHandCard(state, 'p1', 'C31')
    )
    expect(playDrawCardRes.history.length).toBe(0)

    // 荒废木屋随机翻找公共弃牌堆（rngState 推进）同样不可撤回
    state = playDrawCardRes.state
    state.discardPile.push('C02', 'C03')
    state.players[0].resources.opp = 2
    state.players[0].autonomyUsedToday = 0
    expect(
      canSafelyUndoTransition(
        state,
        visitAutonomyPanel(state, 'p1', 'wooden_cabin', false)
      )
    ).toBe(false)
  })

  it('外围面板独立 maxSeats：叶老师独占 1 席被抢后封锁，其余面板支持 2 席共享', () => {
    const allMems = CARDS.filter((c) => c.pack === 'memory').map((c) => c.id)
    let state = startMatch('pvp', allMems, 3030)
    while (state.phase !== 'setup_select') {
      const p = state.players[state.activePlayerIndex]
      state = submitDraftPick(state, p.id, p.draftPack[0])
    }
    state.players[0].draftedTalents = ['T01', 'T02', 'T03', 'T05']
    state.players[1].draftedTalents = ['T01', 'T02', 'T03', 'T05']
    state = confirmSetupSelection(
      state,
      'p1',
      state.players[0].draftedRoles[0],
      ['T01', 'T02'],
      []
    )
    state = confirmSetupSelection(
      state,
      'p2',
      state.players[1].draftedRoles[0],
      ['T01', 'T02'],
      []
    )

    state.players[0].resources.trust = 20
    state.players[1].resources.trust = 20

    // P1 先与叶老师(maxSeats=1)和岸本(maxSeats=2)打好关系，满 2 动轮到 P2
    state = buildAutonomyRelation(state, 'p1', 'teacher_ye')
    state = buildAutonomyRelation(state, 'p1', 'kishimoto')
    expect(state.autonomyPanels.teacher_ye.seats).toEqual(['p1'])
    expect(state.autonomyPanels.kishimoto.seats).toEqual(['p1'])
    expect(state.activePlayerIndex).toBe(1)

    // P2 尝试与叶老师打好关系应被拒绝，与岸本打好关系可正常落座第 2 席
    const tryYe = buildAutonomyRelation(state, 'p2', 'teacher_ye')
    expect(tryYe.autonomyPanels.teacher_ye.seats).toEqual(['p1'])

    state = buildAutonomyRelation(state, 'p2', 'kishimoto')
    expect(state.autonomyPanels.kishimoto.seats).toEqual(['p1', 'p2'])
    expect(state.autonomyPanels.kishimoto.cursorIndex).toBe(2)
  })

  it('原著 6 名正式角色技能全验证：单小林木屋联动、单小伊双标不重减、单小喵扣理智返体力与减费、珂珂每日主动选牌、诗琪关系减费、小丑面具混乱隐患', () => {
    let state = startMatch(
      'solo',
      CARDS.filter((c) => c.pack === 'memory').map((c) => c.id),
      5152
    )
    state.players[0].draftedRoles = ['R01', 'R02', 'R03', 'R04']
    state.players[0].draftedTalents = ['T01', 'T02', 'T03', 'T05']
    state = confirmSetupSelection(state, 'p1', 'R01', ['T01', 'T02'], [])

    // 1. R01 单小林：熟悉荒废木屋获得真相标志时立即 +1 线索
    state.players[0].resources.clue = 4
    state = buildAutonomyRelation(state, 'p1', 'wooden_cabin')
    expect(state.players[0].resources.clue).toBe(1)

    // 2. R02 单小伊：同时带【异能】与【羁绊】的 C45 只减 2 费，绝不重复减 4 费
    state.players[0].roleIds = ['R02']
    state.players[0].roleId = 'R02'
    expect(getEffectiveCardCost(state.players[0], CARD_MAP.C45)).toBe(
      CARD_MAP.C45.cost - 2
    )
    expect(getEffectiveCardCost(state.players[0], CARD_MAP.C03)).toBe(
      CARD_MAP.C03.cost - 2
    )
    expect(getEffectiveCardCost(state.players[0], CARD_MAP.C48)).toBe(
      CARD_MAP.C48.cost - 2
    )

    // 3. R03 单小喵：侦查路线与蓄意破坏各减 4 费，扣理智红牌与越权点亮中环均返 +3 体力
    state.players[0].roleIds = ['R03']
    state.players[0].roleId = 'R03'
    expect(
      getStandardActionCost(state.players[0], 'scout_route', BALANCE_CONFIG)
    ).toBe(BALANCE_CONFIG.standardActions.scoutRouteStaminaCost - 4)
    expect(
      getStandardActionCost(state.players[0], 'sabotage', BALANCE_CONFIG)
    ).toBe(BALANCE_CONFIG.standardActions.sabotageStaminaCost - 4)

    state.players[0].sanity = 60
    state.players[0].resources.stamina = 10
    const c31Cost = CARD_MAP.C31.cost
    const c31SanSpend = CARD_MAP.C31.immediateEffect?.sanitySpend ?? 20
    const c31StaGain = CARD_MAP.C31.immediateEffect?.resourcesGain?.stamina ?? 0
    state.players[0].hand = ['C31']
    state = playHandCard(state, 'p1', 'C31')
    expect(state.players[0].sanity).toBe(60 - c31SanSpend)
    expect(state.players[0].resources.stamina).toBe(10 - c31Cost + c31StaGain + 3)

    // 单小喵越权点亮中环节点 m_nw 扣 12 理智触发 +3 体力
    state.players[0].resources.clue = 10
    const sanBeforeMid = state.players[0].sanity
    state = spendClueAdvanceRoute(state, 'p1', 'o_nw')
    const staBeforeMid = state.players[0].resources.stamina
    state = spendClueAdvanceRoute(state, 'p1', 'm_nw')
    expect(state.players[0].sanity).toBe(
      sanBeforeMid - BALANCE_CONFIG.midRingSanityPenalty
    )
    expect(state.players[0].resources.stamina).toBe(staBeforeMid + 3)

    // 4. R04 珂珂：每日限 1 次消耗 2 点异能看牌顶 2 张选 1 张免费进手，另 1 张入弃牌堆
    state.players[0].roleIds = ['R04']
    state.players[0].roleId = 'R04'
    state.players[0].resources.psy = 5
    const handCountBeforeKeke = state.players[0].hand.length
    const discardBeforeKeke = state.discardPile.length
    state = activateRoleAction(state, 'p1', 'R04')
    expect(state.pendingPrompt?.kind).toBe('peek_pick_one')
    if (state.pendingPrompt?.kind === 'peek_pick_one') {
      const chosen = state.pendingPrompt.candidateCardIds[0]
      const dumped = state.pendingPrompt.candidateCardIds[1]
      state = resolvePendingPrompt(state, { kind: 'peek_pick_one', cardId: chosen })
      expect(state.players[0].hand.length).toBe(handCountBeforeKeke + 1)
      expect(state.players[0].hand).toContain(chosen)
      expect(state.discardPile.length).toBe(discardBeforeKeke + 1)
      expect(state.discardPile).toContain(dumped)
    }
    expect(state.players[0].resources.psy).toBe(3)
    const afterSecondTry = activateRoleAction(state, 'p1', 'R04')
    expect(afterSecondTry.players[0].resources.psy).toBe(3)

    // 5. R05 诗琪：与护士打好关系少花 1 信任度(4->3)，打信任牌返 1 信任度
    state.players[0].roleIds = ['R05']
    state.players[0].roleId = 'R05'
    state.players[0].resources.trust = 3
    state = buildAutonomyRelation(state, 'p1', 'nurse')
    expect(state.autonomyPanels.nurse.seats).toContain('p1')
    expect(state.players[0].resources.trust).toBe(0)
    state.players[0].resources.stamina = 20
    state.players[0].hand = ['C10']
    state = playHandCard(state, 'p1', 'C10', {
      stamina: CARD_MAP.C10.cost,
      psy: 0,
      trust: 0
    })
    expect(state.players[0].resources.trust).toBe(
      (CARD_MAP.C10.immediateEffect?.resourcesGain?.trust ?? 0) + 1
    )

    // 6. R06 小丑面具：打筹谋牌或推进混乱均 +1 隐患，C22(筹谋+推混乱)单次不重复翻倍
    state.players[0].roleIds = ['R06']
    state.players[0].roleId = 'R06'
    state.players[0].resources.hazard = 6
    state.players[0].resources.stamina = 30
    state.players[0].hand = ['C22']
    state = playHandCard(state, 'p1', 'C22')
    expect(state.players[0].resources.hazard).toBe(7)
    state = executeStandardAction(state, 'p1', 'sabotage')
    expect(state.players[0].resources.hazard).toBe(8)
  })

  it('核心单卡机制验证：汇率升级、C12 游标右移 1 格、C13 信任交谈返体力、C40 联动选择、C57 内环奖线索、C30 入夜高理智与 C90 先升权限再点图', () => {
    const allMems = CARDS.filter((c) => c.pack === 'memory').map((c) => c.id)
    let state = startMatch('solo', allMems, 6161)
    state.players[0].draftedRoles = ['R01', 'R02', 'R03', 'R04']
    state.players[0].draftedTalents = ['T01', 'T02', 'T03', 'T05']
    state = confirmSetupSelection(state, 'p1', 'R01', ['T01', 'T02'], [])

    const p = state.players[0]
    p.sanity = 90
    p.resources.stamina = 150
    p.resources.trust = 20
    p.resources.opp = 3
    p.extraAutonomyLimit = 3
    p.bonusTags.push('truth', 'truth', 'truth')

    // 1. C01 + C09 汇率升级
    p.hand = ['C01', 'C09', 'C12', 'C13', 'C40', 'C03', 'C57', 'C30', 'C44']
    state = playHandCard(state, 'p1', 'C01', {
      stamina: CARD_MAP.C01.cost,
      psy: 0,
      trust: 0
    })
    state = playHandCard(state, 'p1', 'C09', {
      stamina: CARD_MAP.C09.cost,
      psy: 0,
      trust: 0
    })
    expect(getPsyConversionRate(state.players[0], BALANCE_CONFIG)).toBe(3)
    expect(getTrustConversionRate(state.players[0], BALANCE_CONFIG)).toBe(4)

    // 2. 与护士打好关系(游标在下标 1)，打出 C12(游标+1 视为下标 2 拿 6 体力)与 C13(信任度交谈额外 +2 体力)
    state = buildAutonomyRelation(state, 'p1', 'nurse')
    state = playHandCard(state, 'p1', 'C12', {
      stamina: CARD_MAP.C12.cost,
      psy: 0,
      trust: 0
    })
    state = playHandCard(state, 'p1', 'C13', {
      stamina: CARD_MAP.C13.cost,
      psy: 0,
      trust: 0
    })
    const staBeforeNurse = state.players[0].resources.stamina
    state = visitAutonomyPanel(state, 'p1', 'nurse', true)
    // 轨道下标 2(6 体力) + 常驻收获(2 体力) + C13 信任交谈被动(2 体力) = +10 体力
    expect(state.players[0].resources.stamina).toBe(staBeforeNurse + 6 + 2 + 2)
    expect(state.autonomyPanels.nurse.cursorIndex).toBe(1)

    // 3. C40 阿尔贝正交映射：打出另一张异能牌 C03 时触发二选一奖励
    state = playHandCard(state, 'p1', 'C40', {
      stamina: CARD_MAP.C40.cost,
      psy: 0,
      trust: 0
    })
    expect(state.pendingPrompt).toBeNull()
    const psyBeforeC03 = state.players[0].resources.psy
    state = playHandCard(state, 'p1', 'C03', {
      stamina: CARD_MAP.C03.cost,
      psy: 0,
      trust: 0
    })
    expect(state.pendingPrompt?.kind).toBe('choose_effect')
    if (state.pendingPrompt?.kind === 'choose_effect') {
      state = resolvePendingPrompt(state, {
        kind: 'choose_effect',
        optionId: state.pendingPrompt.options[0].id
      })
    }
    expect(state.players[0].resources.psy).toBe(psyBeforeC03 + 1 + 1)

    // 4. C57 环形走廊监控死角 + C90 高仿制式配枪模型（权限 2->3 解锁中环免扣理智点亮 m_nw，C57 返 2 体力 + 1 线索）
    state = playHandCard(state, 'p1', 'C57', {
      stamina: CARD_MAP.C57.cost,
      psy: 0,
      trust: 0
    })
    state.players[0].resources.clue = 4
    state = spendClueAdvanceRoute(state, 'p1', 'o_nw')
    state.tracks.authority = 2
    state.players[0].sanity = 10
    state.players[0].resources.stamina = 40
    state.players[0].hand.push('C90')
    const clueBeforeC90 = state.players[0].resources.clue
    state = playHandCard(state, 'p1', 'C90', {
      stamina: CARD_MAP.C90.cost,
      psy: 0,
      trust: 0
    })
    expect(state.tracks.authority).toBe(3)
    expect(state.pendingPrompt?.kind).toBe('select_map_node')
    if (state.pendingPrompt?.kind === 'select_map_node') {
      expect(state.pendingPrompt.validNodeIds).toContain('m_nw')
      state = resolvePendingPrompt(state, { kind: 'select_map_node', nodeId: 'm_nw' })
    }
    expect(state.players[0].sanity).toBe(10)
    expect(state.players[0].resources.stamina).toBe(40 - CARD_MAP.C90.cost + 2)
    expect(state.players[0].resources.clue).toBe(clueBeforeC90 + 1)

    // 5. 羁绊归 0 后妥协牌 C44 仍可正常打出，随后打出 C30 验证夜间高理智奖励
    state.players[0].bond = 0
    state.players[0].sanity = 88
    state.players[0].resources.stamina = 40
    state = playHandCard(state, 'p1', 'C44', {
      stamina: CARD_MAP.C44.cost,
      psy: 0,
      trust: 0
    })
    expect(state.players[0].bond).toBe(0)
    state = playHandCard(state, 'p1', 'C30', {
      stamina: CARD_MAP.C30.cost,
      psy: 0,
      trust: 0
    })
    const c30ImmBond = CARD_MAP.C30.immediateEffect?.bondGain ?? 10
    const c30NightBond = CARD_MAP.C30.passive?.nightHighSanityBonus?.bondGain ?? 4
    expect(state.players[0].bond).toBe(c30ImmBond)

    state = passDayAction(state, 'p1')
    expect(state.players[0].bond).toBe(c30ImmBond + c30NightBond)
  })

  it('理智归 0 疯狂状态与日间 1 动即过 / 2 动续权规则验证', () => {
    const allMems = CARDS.filter((c) => c.pack === 'memory').map((c) => c.id)
    let state = startMatch('pvp', allMems, 2026)
    while (state.phase !== 'setup_select') {
      const p = state.players[state.activePlayerIndex]
      state = submitDraftPick(state, p.id, p.draftPack[0])
    }
    state.players[0].draftedTalents = ['T01', 'T02', 'T03', 'T05']
    state.players[1].draftedTalents = ['T01', 'T02', 'T03', 'T05']
    state = confirmSetupSelection(
      state,
      'p1',
      state.players[0].draftedRoles[0],
      ['T01', 'T02'],
      []
    )
    state = confirmSetupSelection(
      state,
      'p2',
      state.players[1].draftedRoles[0],
      ['T01', 'T02'],
      []
    )

    state.players[0].sanity = 0
    state.players[0].resources.stamina = 50
    state.players[0].hand = ['C17']

    const blocked = playHandCard(state, 'p1', 'C17')
    expect(blocked.players[0].hand).toContain('C17')

    state = executeStandardAction(state, 'p1', 'meditate')
    expect(state.players[0].sanity).toBe(
      BALANCE_CONFIG.standardActions.meditateSanityGain
    )
    expect(state.activePlayerIndex).toBe(0)
    expect(state.players[0].actionsTakenThisTurn).toBe(1)

    state = playHandCard(state, 'p1', 'C17')
    expect(state.activePlayerIndex).toBe(1)
    expect(state.players[0].passedToday).toBe(false)

    state.players[1].resources.stamina = 40
    state = executeStandardAction(state, 'p2', 'act_cute')
    state = passDayAction(state, 'p2')
    expect(state.players[1].passedToday).toBe(true)
    expect(state.activePlayerIndex).toBe(0)
  })

  it('端到端双人全流程仿真：真实抽取并打出红牌绝不回流弃牌堆与手牌，历经多天重洗推满三轨结算胜负', () => {
    const allMems = CARDS.filter((c) => c.pack === 'memory').map((c) => c.id)
    let state = startMatch('pvp', allMems, 9527)

    while (state.phase !== 'setup_select') {
      const p = state.players[state.activePlayerIndex]
      state = submitDraftPick(state, p.id, p.draftPack[0])
    }

    for (let i = 0; i < state.players.length; i++) {
      const curP = state.players[i]
      state = confirmSetupSelection(
        state,
        curP.id,
        curP.draftedRoles[0],
        curP.draftedTalents.slice(0, 2),
        curP.draftedCards.slice(0, 3)
      )
    }
    state = autoResolveSetupPrompts(state)
    expect(state.firstPlayerIndex).toBe(0)

    // 从真实牌堆移动唯一一张无前置条件红牌 C08 至 P1 手牌，确保不制造重复卡牌 ID
    const targetRedId = 'C08'
    state.drawPile = state.drawPile.filter((id) => id !== targetRedId)
    state.discardPile = state.discardPile.filter((id) => id !== targetRedId)
    state.players[0].hand = state.players[0].hand.filter((id) => id !== targetRedId)
    state.players[1].hand = state.players[1].hand.filter((id) => id !== targetRedId)
    state.players[0].hand.push(targetRedId)

    state.players[0].sanity = 85
    state.players[0].resources.stamina = 60
    state = playHandCard(state, 'p1', targetRedId, {
      stamina: getEffectiveCardCost(state.players[0], CARD_MAP[targetRedId]),
      psy: 0,
      trust: 0
    })
    expect(state.players[0].settledEvents).toContain(targetRedId)
    expect(state.discardPile).not.toContain(targetRedId)

    let safetyGuard = 0
    while (state.phase !== 'game_over' && safetyGuard < 35) {
      safetyGuard += 1

      if (state.phase === 'morning_draft') {
        let draftSteps = 0
        while (state.phase === 'morning_draft' && draftSteps < 20) {
          draftSteps += 1
          const p = state.players[state.activePlayerIndex]
          state = submitDraftPick(state, p.id, p.draftPack[0])
        }
      }

      if (state.phase === 'morning_buy') {
        for (let i = 0; i < state.players.length; i++) {
          const p = state.players[state.activePlayerIndex]
          const buyOne =
            p.resources.stamina >= BALANCE_CONFIG.cardBuyCost &&
            p.morningCandidates.length > 0
              ? [p.morningCandidates[0]]
              : []
          state = confirmMorningBuy(state, p.id, buyOne)
        }
      }

      if (state.phase === 'day_action') {
        if (state.drawPile.length > 4) {
          const dumped = state.drawPile.splice(0, state.drawPile.length - 2)
          state.discardPile.push(...dumped)
        }

        const pAId = state.players[state.activePlayerIndex].id
        state = passDayAction(state, pAId)

        if (state.phase === 'day_action') {
          const pBId = state.players[state.activePlayerIndex].id
          let stepBudget = 4
          while (stepBudget > 0) {
            stepBudget -= 1
            const curPB = state.players.find((p) => p.id === pBId)!
            curPB.sanity = 95
            curPB.resources.stamina = 80
            curPB.resources.clue = 20
            curPB.resources.hazard = 20

            if (state.tracks.authority < BALANCE_CONFIG.authorityMax) {
              state = executeStandardAction(state, pBId, 'cooperate_exp')
            } else if (state.tracks.chaos < BALANCE_CONFIG.chaosMax) {
              state = spendHazardAdvanceChaos(state, pBId)
            } else if (state.tracks.route < BALANCE_CONFIG.routeMax) {
              const nodes = getValidNextMapNodes(state, curPB)
              if (nodes.length > 0) {
                state = spendClueAdvanceRoute(state, pBId, nodes[0].id)
              }
            }
          }
          state = passDayAction(state, pBId)
        }
      }
    }

    expect(state.phase).toBe('game_over')
    expect(state.escapeSucceeded).toBe(true)
    expect(state.tracks.route).toBe(BALANCE_CONFIG.routeMax)
    expect(state.tracks.authority).toBe(BALANCE_CONFIG.authorityMax)
    expect(state.tracks.chaos).toBe(BALANCE_CONFIG.chaosMax)

    expect(state.players[0].settledEvents).toContain(targetRedId)
    expect(state.drawPile).not.toContain(targetRedId)
    expect(state.discardPile).not.toContain(targetRedId)
    expect(state.players[0].hand).not.toContain(targetRedId)
    expect(state.players[1].hand).not.toContain(targetRedId)

    const finalScores = calculateScores(state)
    expect(finalScores.length).toBe(2)
    expect(finalScores[0].totalVp).toBeGreaterThan(20)
  })
})
