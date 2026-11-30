import React, { useCallback, useEffect, useState } from 'react'
import { AutonomyBoard } from './components/AutonomyBoard'
import { CardDisplayOptionsContext, ProjectCardView } from './components/CardView'
import { CentralBoard } from './components/CentralBoard'
import { DeckBoxScreen } from './components/DeckBoxScreen'
import { EndgameScreen } from './components/EndgameScreen'
import { HudPanel } from './components/HudPanel'
import { IconCodexModal, ResourceIcon, TreeEmblem } from './components/Icons'
import { MilestonesAwardsBoard } from './components/MilestonesAwardsBoard'
import { CardZoneViewerModal } from './components/PromptModal'
import { SetupDraftScreen } from './components/SetupDraftScreen'
import { WaitingForPanel } from './components/WaitingForPanel'
import { BALANCE_CONFIG } from './data/balanceConfig'
import { CARD_MAP } from './data/cards'
import {
  activateBlueCard,
  activateRoleAction,
  buildAutonomyRelation,
  calculateScores,
  claimMilestone,
  confirmMorningBuy,
  confirmSetupSelection,
  createDeckBoxGameState,
  executeStandardAction,
  fundAward,
  getValidNextMapNodes,
  passDayAction,
  playHandCard,
  redeemCardTokens,
  resolvePendingPrompt,
  spendClueAdvanceRoute,
  spendHazardAdvanceChaos,
  startMatch,
  submitDraftPick,
  visitAutonomyPanel
} from './engine/gameEngine'
import { getEffectiveCardCost } from './engine/payment'
import { canPlayCard } from './engine/requirements'
import { commitStateWithUndoGuard } from './engine/undo'
import { GameMode, GameState } from './types/game'

type HandSortMode = 'default' | 'cost' | 'type'

const PHASE_LABELS: Record<string, string> = {
  morning_draft: '晨间轮抽',
  morning_buy: '晨间买牌',
  day_action: '日间行动'
}

export const App: React.FC = () => {
  const config = BALANCE_CONFIG
  const [state, setState] = useState<GameState>(() => createDeckBoxGameState())
  const [history, setHistory] = useState<GameState[]>([])
  const [viewingIdx, setViewingIdx] = useState<number>(0)
  const [privacyShield, setPrivacyShield] = useState<boolean>(false)
  const [externalFocusedHandCardId, setExternalFocusedHandCardId] = useState<
    string | null
  >(null)
  const [showCardViewer, setShowCardViewer] = useState<boolean>(false)
  const [showIconCodex, setShowIconCodex] = useState<boolean>(false)
  const [showCardDesc, setShowCardDesc] = useState<boolean>(true)
  const cardDisplayCtx = {
    showDescription: showCardDesc,
    toggleDescription: () => setShowCardDesc((v) => !v)
  }

  // 对标殖民火星 PlayerHome.vue 的手牌与三色已出牌折叠筛选开关
  const [showHandSection, setShowHandSection] = useState<boolean>(true)
  const [handSort, setHandSort] = useState<HandSortMode>('default')
  const [showActiveBlues, setShowActiveBlues] = useState<boolean>(true)
  const [showAutomatedGreens, setShowAutomatedGreens] = useState<boolean>(true)
  const [showSettledReds, setShowSettledReds] = useState<boolean>(false)

  // 右侧 WaitingFor 与左侧外围话事人面板的高亮联动
  const [boardHighlightPanels, setBoardHighlightPanels] = useState<{
    selectableIds: string[]
    selectedId: string | null
    onPick?: (pid: string) => void
  }>({ selectableIds: [], selectedId: null })

  const handleBoardHighlightChange = useCallback(
    (
      selectableIds: string[],
      selectedId: string | null,
      onPick: ((pid: string) => void) | undefined
    ) => {
      setBoardHighlightPanels({ selectableIds, selectedId, onPick })
    },
    []
  )

  const clearFocusCallback = useCallback(() => {
    setExternalFocusedHandCardId(null)
  }, [])

  useEffect(() => {
    setViewingIdx(state.activePlayerIndex)
    setExternalFocusedHandCardId(null)
  }, [state.activePlayerIndex, state.phase, state.day])

  const commitState = (nextState: GameState) => {
    const res = commitStateWithUndoGuard(state, history, nextState, {
      privacyShield
    })
    setExternalFocusedHandCardId(null)
    setHistory(res.history)
    setState(res.state)
  }

  const handleUndo = () => {
    if (history.length === 0) return
    const prev = history[history.length - 1]
    setHistory((h) => h.slice(0, -1))
    setExternalFocusedHandCardId(null)
    setState(prev)
  }

  const handleTogglePrivacy = () => {
    setPrivacyShield((prev) => {
      const next = !prev
      if (next && state.mode === 'pvp') {
        setHistory((h) =>
          h.filter((snap) => snap.activePlayerIndex === state.activePlayerIndex)
        )
      }
      return next
    })
  }

  const handleStartGame = (
    mode: GameMode,
    enabledMemoryIds: string[],
    dualRoleMode: boolean
  ) => {
    const fresh = startMatch(mode, enabledMemoryIds, Date.now() >>> 0, config, {
      dualRoleMode
    })
    setHistory([])
    setExternalFocusedHandCardId(null)
    setViewingIdx(0)
    setState(fresh)
  }

  if (state.phase === 'deck_box') {
    return (
      <CardDisplayOptionsContext.Provider value={cardDisplayCtx}>
        <DeckBoxScreen
          initialMode={state.mode}
          initialDualRole={state.dualRoleMode}
          initialMemories={state.enabledMemoryIds}
          onOpenCodex={() => setShowIconCodex(true)}
          onStartGame={handleStartGame}
        />
        {showIconCodex && (
          <IconCodexModal onClose={() => setShowIconCodex(false)} />
        )}
      </CardDisplayOptionsContext.Provider>
    )
  }

  if (
    state.phase === 'setup_draft_hand_1' ||
    state.phase === 'setup_draft_hand_2' ||
    state.phase === 'setup_draft_talent' ||
    state.phase === 'setup_draft_role' ||
    state.phase === 'setup_select'
  ) {
    return (
      <CardDisplayOptionsContext.Provider value={cardDisplayCtx}>
        <SetupDraftScreen
          state={state}
          config={config}
          privacyShield={privacyShield}
          onTogglePrivacy={handleTogglePrivacy}
          onOpenCodex={() => setShowIconCodex(true)}
          onBackToDeckBox={() => {
            setHistory([])
            setExternalFocusedHandCardId(null)
            setState(
              createDeckBoxGameState(
                state.mode,
                state.enabledMemoryIds,
                Date.now() >>> 0,
                config,
                { dualRoleMode: state.dualRoleMode }
              )
            )
          }}
          onSubmitDraft={(pid, pick) =>
            commitState(submitDraftPick(state, pid, pick, config))
          }
          onConfirmSetup={(pid, rIds, tIds, bIds) =>
            commitState(confirmSetupSelection(state, pid, rIds, tIds, bIds, config))
          }
        />
        {showIconCodex && (
          <IconCodexModal onClose={() => setShowIconCodex(false)} />
        )}
      </CardDisplayOptionsContext.Provider>
    )
  }

  if (state.phase === 'game_over') {
    return (
      <CardDisplayOptionsContext.Provider value={cardDisplayCtx}>
        <EndgameScreen
          state={state}
          config={config}
          onBackToDeckBox={() => {
            setHistory([])
            setExternalFocusedHandCardId(null)
            setState(
              createDeckBoxGameState(
                state.mode,
                state.enabledMemoryIds,
                Date.now() >>> 0,
                config,
                { dualRoleMode: state.dualRoleMode }
              )
            )
          }}
          onRematch={() =>
            handleStartGame(state.mode, state.enabledMemoryIds, state.dualRoleMode)
          }
        />
        {showIconCodex && (
          <IconCodexModal onClose={() => setShowIconCodex(false)} />
        )}
      </CardDisplayOptionsContext.Provider>
    )
  }

  const activePlayer = state.players[state.activePlayerIndex]
  const safeViewingIdx = Math.min(viewingIdx, state.players.length - 1)
  const viewingPlayer = state.players[safeViewingIdx]
  const scores = calculateScores(state, config)
  const viewingKarma =
    scores.find((s) => s.playerId === viewingPlayer.id)?.totalVp ??
    viewingPlayer.expValue

  const canActNow =
    state.phase === 'day_action' &&
    state.pendingPrompt === null &&
    safeViewingIdx === state.activePlayerIndex

  const selectableNodeIds =
    state.pendingPrompt?.kind === 'select_map_node'
      ? state.pendingPrompt.validNodeIds
      : []

  const isCardPlayableByActive = (cardId: string): boolean => {
    if (state.phase !== 'day_action' || state.pendingPrompt !== null) return false
    const card = CARD_MAP[cardId]
    if (!card) return false
    const sanityReserve = card.immediateEffect?.sanitySpend ?? 0
    const authBoost = card.immediateEffect?.advanceAuthority ?? 0
    const needsOuter = (card.immediateEffect?.lightOuterMapNodes ?? 0) > 0
    const needsNode = (card.immediateEffect?.lightMapNodes ?? 0) > 0 || needsOuter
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
    return canPlayCard(state, activePlayer, card, config, hasMapNode).ok
  }

  // 对手牌参考区进行排序
  const sortedViewingHand = [...viewingPlayer.hand].sort((a, b) => {
    if (handSort === 'default') return 0
    const ca = CARD_MAP[a]
    const cb = CARD_MAP[b]
    if (!ca || !cb) return 0
    if (handSort === 'cost') {
      return (
        getEffectiveCardCost(viewingPlayer, ca) -
        getEffectiveCardCost(viewingPlayer, cb)
      )
    }
    const typeOrder = { blue: 0, green: 1, red: 2 }
    return typeOrder[ca.type] - typeOrder[cb.type] || ca.cost - cb.cost
  })

  const handleClickGalleryHandCard = (cid: string) => {
    if (safeViewingIdx !== state.activePlayerIndex) return
    if (!isCardPlayableByActive(cid)) return
    setExternalFocusedHandCardId(cid)
    const wfEl = document.getElementById('wh-actions-hub')
    wfEl?.scrollIntoView({ behavior: 'smooth', block: 'nearest' })
  }

  return (
    <CardDisplayOptionsContext.Provider value={cardDisplayCtx}>
      <div className="wh-tabletop-root">
      {/* 1. 吸顶全局状态与快捷导航条（对标殖民火星 TopBar + Sidebar） */}
      <header className="wh-topbar wh-topbar-sticky">
        <div className="wh-topbar-left">
          <span className="wh-topbar-brand">
            <TreeEmblem size={20} />
            <span className="wh-topbar-title">白屋</span>
          </span>
          <span className="wh-stat-pill wh-pill-day">
            第 {state.mode === 'solo' ? `${state.day}/${config.soloMaxDays}` : state.day}{' '}
            天 · {PHASE_LABELS[state.phase] ?? state.phase}
          </span>
          {(
            [
              { key: 'route', label: '路线', val: state.tracks.route, max: config.routeMax },
              {
                key: 'authority',
                label: '权限',
                val: state.tracks.authority,
                max: config.authorityMax
              },
              { key: 'chaos', label: '混乱', val: state.tracks.chaos, max: config.chaosMax }
            ] as const
          ).map((tr) => (
            <span
              key={tr.key}
              className={`wh-stat-pill ${tr.val >= tr.max ? 'wh-pill-track-done' : ''}`}
            >
              <ResourceIcon type={tr.key} size={16} />
              <span>{tr.label}</span>
              <b>
                {tr.val}/{tr.max}
              </b>
              <span className={`wh-top-meter wh-top-meter-${tr.key}`}>
                <i style={{ width: `${Math.min(100, (tr.val / tr.max) * 100)}%` }} />
              </span>
            </span>
          ))}
          <span className="wh-topbar-sep" />
          <span className="wh-stat-pill">
            <ResourceIcon type="card" size={15} />
            <span>抽牌堆</span>
            <b>{state.drawPile.length}</b>
          </span>
          <span className="wh-stat-pill">
            <ResourceIcon type="discard" size={15} />
            <span>弃牌堆</span>
            <b>{state.discardPile.length}</b>
          </span>
        </div>

        <div className="wh-topbar-right">
          <a href="#wh-actions-hub" className="wh-jump-link">
            行动区
          </a>
          <a href="#wh-board-zone" className="wh-jump-link">
            版图
          </a>
          <a href="#wh-hand-zone" className="wh-jump-link">
            手牌
          </a>
          {state.mode === 'pvp' && (
            <button
              type="button"
              className="wh-btn wh-btn-xs wh-btn-outline"
              onClick={handleTogglePrivacy}
            >
              {privacyShield ? '遮罩：开' : '遮罩：关'}
            </button>
          )}
          <button
            type="button"
            className="wh-btn wh-btn-xs wh-btn-outline"
            disabled={history.length === 0}
            onClick={handleUndo}
          >
            撤回
          </button>
          <button
            type="button"
            className="wh-btn wh-btn-xs wh-btn-outline"
            onClick={() => setShowCardDesc((v) => !v)}
          >
            {showCardDesc ? '隐藏说明' : '显示说明'}
          </button>
          <button
            type="button"
            className="wh-btn wh-btn-xs wh-btn-outline"
            onClick={() => setShowIconCodex(true)}
          >
            图鉴
          </button>
          <button
            type="button"
            className="wh-btn wh-btn-xs wh-btn-outline"
            onClick={() => {
              setHistory([])
              setExternalFocusedHandCardId(null)
              setState(
                createDeckBoxGameState(
                  state.mode,
                  state.enabledMemoryIds,
                  Date.now() >>> 0,
                  config,
                  { dualRoleMode: state.dualRoleMode }
                )
              )
            }}
          >
            牌盒
          </button>
        </div>
      </header>

      {/* 2. 玩家唯一单面板总览（对标 PlayersOverview + PlayerInfo） */}
      <HudPanel
        state={state}
        viewingPlayer={viewingPlayer}
        viewingIndex={safeViewingIdx}
        currentKarma={viewingKarma}
        canActNow={canActNow}
        config={config}
        onSelectViewingPlayer={(idx) => setViewingIdx(idx)}
        onOpenCardViewer={() => setShowCardViewer(true)}
      />

      {/* 3. 核心双栏：左纯状态展示版图 + 右唯一 WaitingFor 行动决策中枢 */}
      <main className="wh-board-split">
        <div id="wh-board-zone" className="wh-left-col">
          <CentralBoard
            state={state}
            config={config}
            selectableNodeIds={selectableNodeIds}
            onSelectNode={(nodeId) =>
              commitState(
                resolvePendingPrompt(
                  state,
                  { kind: 'select_map_node', nodeId },
                  config
                )
              )
            }
          />

          <div className="wh-mt-8">
            <MilestonesAwardsBoard state={state} config={config} />
          </div>

          <div className="wh-mt-8">
            <AutonomyBoard
              state={state}
              activePlayer={activePlayer}
              config={config}
              selectablePanelIds={boardHighlightPanels.selectableIds}
              selectedPanelId={boardHighlightPanels.selectedId}
              onSelectPanel={boardHighlightPanels.onPick}
            />
          </div>
        </div>

        <div id="wh-actions-hub" className="wh-right-col">
          <WaitingForPanel
            state={state}
            config={config}
            privacyShield={privacyShield}
            canUndo={history.length > 0}
            externalFocusedHandCardId={externalFocusedHandCardId}
            onClearExternalFocus={clearFocusCallback}
            onBoardHighlightPanelsChange={handleBoardHighlightChange}
            onTogglePrivacy={handleTogglePrivacy}
            onUndo={handleUndo}
            onSubmitMorningDraft={(pid, pick) =>
              commitState(submitDraftPick(state, pid, pick, config))
            }
            onConfirmMorningBuy={(pid, bIds) =>
              commitState(confirmMorningBuy(state, pid, bIds, config))
            }
            onPlayHandCard={(cid, plan) =>
              commitState(playHandCard(state, activePlayer.id, cid, plan, config))
            }
            onActivateRole={(roleId) =>
              commitState(activateRoleAction(state, activePlayer.id, roleId, config))
            }
            onActivateBlue={(cid) =>
              commitState(activateBlueCard(state, activePlayer.id, cid, config))
            }
            onRedeemTokens={(cid) =>
              commitState(
                redeemCardTokens(state, activePlayer.id, cid, undefined, config)
              )
            }
            onVisitPanel={(panelId, payTrust) =>
              commitState(
                visitAutonomyPanel(state, activePlayer.id, panelId, payTrust, config)
              )
            }
            onBuildRelation={(panelId) =>
              commitState(
                buildAutonomyRelation(state, activePlayer.id, panelId, config)
              )
            }
            onAdvanceRouteByClue={() =>
              commitState(
                spendClueAdvanceRoute(state, activePlayer.id, undefined, config)
              )
            }
            onAdvanceChaosByHazard={() =>
              commitState(spendHazardAdvanceChaos(state, activePlayer.id, config))
            }
            onExecuteStandard={(key, opts) =>
              commitState(
                executeStandardAction(state, activePlayer.id, key, opts, config)
              )
            }
            onClaimMilestone={(msId) =>
              commitState(claimMilestone(state, activePlayer.id, msId, config))
            }
            onFundAward={(awId) =>
              commitState(fundAward(state, activePlayer.id, awId, config))
            }
            onPassDay={() =>
              commitState(passDayAction(state, activePlayer.id, config))
            }
            onResolvePrompt={(res) =>
              commitState(resolvePendingPrompt(state, res, config))
            }
          />

          <div className="wh-log-box">
            <div className="wh-log-hdr">行动记录</div>
            <div className="wh-log-list">
              {[...state.logs].reverse().slice(0, 22).map((line, i) => (
                <div key={i} className="wh-log-line">
                  {line}
                </div>
              ))}
            </div>
          </div>
        </div>
      </main>

      {/* 4. 底部手牌参考画廊（对标殖民火星 Cards In Hand：带折叠开关与排序，点击联动至 WaitingFor） */}
      <section id="wh-hand-zone" className="wh-hand-section">
        <div className="wh-gallery-hdr">
          <div className="wh-gallery-hdr-left">
            <span className="wh-section-title">{viewingPlayer.name} · 手牌</span>
            <button
              type="button"
              className={`wh-filter-pill wh-fp-hand ${showHandSection ? 'active' : ''}`}
              onClick={() => setShowHandSection((v) => !v)}
            >
              <span>{viewingPlayer.hand.length}</span>
              {!showHandSection && <span>展开</span>}
            </button>
          </div>

          {showHandSection && viewingPlayer.hand.length > 1 && (
            <div className="wh-sort-btns">
              <button
                type="button"
                className={`wh-btn wh-btn-xs ${handSort === 'default' ? 'wh-btn-blue' : 'wh-btn-outline'}`}
                onClick={() => setHandSort('default')}
              >
                默认
              </button>
              <button
                type="button"
                className={`wh-btn wh-btn-xs ${handSort === 'cost' ? 'wh-btn-blue' : 'wh-btn-outline'}`}
                onClick={() => setHandSort('cost')}
              >
                费用
              </button>
              <button
                type="button"
                className={`wh-btn wh-btn-xs ${handSort === 'type' ? 'wh-btn-blue' : 'wh-btn-outline'}`}
                onClick={() => setHandSort('type')}
              >
                类型
              </button>
            </div>
          )}
        </div>

        {showHandSection &&
          (state.mode === 'pvp' &&
          privacyShield &&
          safeViewingIdx !== state.activePlayerIndex ? (
            <div className="wh-hidden-hand-notice">
              手牌隐藏 · {viewingPlayer.hand.length}
            </div>
          ) : viewingPlayer.hand.length === 0 ? (
            <div className="wh-empty-zone-hint">无手牌</div>
          ) : (
            <div className="wh-cards-grid">
              {sortedViewingHand.map((cid) => {
                const card = CARD_MAP[cid]
                if (!card) return null
                const effCost = getEffectiveCardCost(viewingPlayer, card)
                const playable =
                  safeViewingIdx === state.activePlayerIndex &&
                  isCardPlayableByActive(cid)

                return (
                  <ProjectCardView
                    key={cid}
                    card={card}
                    effectiveCost={effCost}
                    disabled={
                      safeViewingIdx === state.activePlayerIndex && !playable
                    }
                    onClick={
                      playable ? () => handleClickGalleryHandCard(cid) : undefined
                    }
                  />
                )
              })}
            </div>
          ))}
      </section>

      {/* 5. 底部已打出卡牌折叠区（对标殖民火星 Played Cards：蓝/绿/红三色筛选开关） */}
      <section className="wh-hand-section">
        <div className="wh-gallery-hdr">
          <div className="wh-gallery-hdr-left">
            <span className="wh-section-title">
              {viewingPlayer.name} · 已出卡牌
            </span>
            <button
              type="button"
              className={`wh-filter-pill wh-fp-blue ${showActiveBlues ? 'active' : ''}`}
              onClick={() => setShowActiveBlues((v) => !v)}
            >
              <span>常驻行动牌 {viewingPlayer.inPlayBlues.length}</span>
            </button>
            <button
              type="button"
              className={`wh-filter-pill wh-fp-green ${showAutomatedGreens ? 'active' : ''}`}
              onClick={() => setShowAutomatedGreens((v) => !v)}
            >
              <span>即时行动牌 {viewingPlayer.inPlayGreens.length}</span>
            </button>
            <button
              type="button"
              className={`wh-filter-pill wh-fp-red ${showSettledReds ? 'active' : ''}`}
              onClick={() => setShowSettledReds((v) => !v)}
            >
              <span>事件牌 {viewingPlayer.settledEvents.length}</span>
            </button>
          </div>
        </div>

        {showActiveBlues && viewingPlayer.inPlayBlues.length > 0 && (
          <div className="wh-mt-8">
            <div className="wh-cards-grid">
              {viewingPlayer.inPlayBlues.map((cid) => {
                const card = CARD_MAP[cid]
                if (!card) return null
                const used = viewingPlayer.activatedBluesToday.includes(cid)
                return (
                  <ProjectCardView
                    key={cid}
                    card={card}
                    tokensOnCard={
                      card.hasItemTokens ? viewingPlayer.cardTokens[cid] ?? 0 : undefined
                    }
                    actionLabel={
                      card.blueAction ? (used ? '今日已激活' : '可激活') : undefined
                    }
                  />
                )
              })}
            </div>
          </div>
        )}

        {showAutomatedGreens && viewingPlayer.inPlayGreens.length > 0 && (
          <div className="wh-mt-8">
            <div className="wh-cards-grid wh-grid-compact">
              {viewingPlayer.inPlayGreens.map((cid) => {
                const card = CARD_MAP[cid]
                if (!card) return null
                return <ProjectCardView key={cid} card={card} compact={true} />
              })}
            </div>
          </div>
        )}

        {showSettledReds && viewingPlayer.settledEvents.length > 0 && (
          <div className="wh-mt-8">
            <div className="wh-cards-grid wh-grid-compact">
              {viewingPlayer.settledEvents.map((cid) => {
                const card = CARD_MAP[cid]
                if (!card) return null
                return <ProjectCardView key={cid} card={card} compact={true} />
              })}
            </div>
          </div>
        )}
      </section>

      {showCardViewer && (
        <CardZoneViewerModal
          state={state}
          viewingPlayer={viewingPlayer}
          onClose={() => setShowCardViewer(false)}
        />
      )}

      {showIconCodex && (
        <IconCodexModal onClose={() => setShowIconCodex(false)} />
      )}
    </div>
    </CardDisplayOptionsContext.Provider>
  )
}
