import React, { useContext, useEffect, useState } from 'react'
import './setup-guide.css'
import { CARD_MAP, ROLE_MAP, TALENT_MAP } from '../data/cards'
import {
  buildSetupPreviewPlayer,
  getSetupPreviewStamina,
  validateSetupSelection
} from '../engine/gameEngine'
import { BalanceConfig, GameState } from '../types/game'
import { AutonomyBoard } from './AutonomyBoard'
import {
  CardDisplayOptionsContext,
  ProjectCardView,
  RoleCardView,
  TalentCardView
} from './CardView'
import { CentralBoard } from './CentralBoard'
import { HudPanel } from './HudPanel'
import { ResourceIcon } from './Icons'
import { MilestonesAwardsBoard } from './MilestonesAwardsBoard'

const PVP_SETUP_STEPS: { key: string, label: string }[] = [
  { key: 'setup_draft_hand_1', label: '手牌轮抽 I' },
  { key: 'setup_draft_hand_2', label: '手牌轮抽 II' },
  { key: 'setup_draft_talent', label: '天赋轮抽' },
  { key: 'setup_draft_role', label: '角色轮抽' },
  { key: 'setup_select', label: '开局配置' }
]

const DRAFT_TITLES: Record<string, string> = {
  setup_draft_hand_1: '手牌轮抽 I',
  setup_draft_hand_2: '手牌轮抽 II',
  setup_draft_talent: '天赋轮抽',
  setup_draft_role: '角色轮抽'
}

export const SetupDraftScreen: React.FC<{
  state: GameState
  config: BalanceConfig
  privacyShield: boolean
  onTogglePrivacy: () => void
  onOpenCodex: () => void
  onBackToDeckBox?: () => void
  onSubmitDraft: (playerId: string, pickedId: string) => void
  onConfirmSetup: (
    playerId: string,
    roleIds: string[],
    talentIds: string[],
    boughtCardIds: string[]
  ) => void
}> = ({
  state,
  config,
  privacyShield,
  onTogglePrivacy,
  onOpenCodex,
  onBackToDeckBox,
  onSubmitDraft,
  onConfirmSetup
}) => {
  const { showDescription, toggleDescription } = useContext(CardDisplayOptionsContext)
  const player = state.players[state.activePlayerIndex]
  const [shieldReady, setShieldReady] = useState(
    state.mode === 'solo' || !privacyShield
  )
  const [draftChoice, setDraftChoice] = useState<string | null>(null)
  const [confirmZeroCards, setConfirmZeroCards] = useState<boolean>(false)

  const initialRoles =
    player.setupSelection.roleIds.length > 0
      ? player.setupSelection.roleIds
      : player.setupSelection.roleId
        ? [player.setupSelection.roleId]
        : []

  const [roleIds, setRoleIds] = useState<string[]>(initialRoles)
  const [talentIds, setTalentIds] = useState<string[]>(
    player.setupSelection.talentIds
  )
  const [boughtIds, setBoughtIds] = useState<string[]>(
    player.setupSelection.boughtCardIds
  )

  useEffect(() => {
    setDraftChoice(null)
    setConfirmZeroCards(false)
    const nextRoles =
      player.setupSelection.roleIds.length > 0
        ? player.setupSelection.roleIds
        : player.setupSelection.roleId
          ? [player.setupSelection.roleId]
          : []
    setRoleIds(nextRoles)
    setTalentIds(player.setupSelection.talentIds)
    setBoughtIds(player.setupSelection.boughtCardIds)
    if (state.mode === 'pvp' && privacyShield) {
      setShieldReady(false)
    } else {
      setShieldReady(true)
    }
  }, [state.phase, state.activePlayerIndex, player.id, state.mode, privacyShield])

  if (!shieldReady && state.mode === 'pvp') {
    return (
      <div className="wh-screen-shell">
        <div className="wh-handover-card">
          <div className={`wh-player-pill wh-pill-${player.color}`}>
            {player.name}
          </div>
          <h2>交接操作权</h2>
          <button
            type="button"
            className="wh-btn wh-btn-primary wh-btn-lg"
            onClick={() => setShieldReady(true)}
          >
            准备就绪
          </button>
          <button
            type="button"
            className="wh-btn wh-btn-xs wh-btn-outline"
            onClick={onTogglePrivacy}
          >
            关闭遮罩
          </button>
        </div>
      </div>
    )
  }

  const activePreviewRoles = state.phase === 'setup_select' ? roleIds : []
  const activePreviewTalents = state.phase === 'setup_select' ? talentIds : []
  const activePreviewBought = state.phase === 'setup_select' ? boughtIds : []

  const previewPlayer = buildSetupPreviewPlayer(
    player,
    state.mode,
    state.dualRoleMode,
    activePreviewRoles,
    activePreviewTalents,
    activePreviewBought,
    config
  )

  const renderPvpStepRibbon = () => {
    if (state.mode !== 'pvp') return null
    const curIdx = PVP_SETUP_STEPS.findIndex((s) => s.key === state.phase)
    return (
      <div className="wh-setup-steps-bar" aria-label="双人轮抽阶段">
        {PVP_SETUP_STEPS.map((st, idx) => {
          const isDone = curIdx > idx
          const isActive = curIdx === idx
          return (
            <React.Fragment key={st.key}>
              {idx > 0 && <span className="wh-setup-step-arrow">➔</span>}
              <span
                className={[
                  'wh-setup-step-chip',
                  isActive ? 'active' : '',
                  isDone ? 'done' : ''
                ]
                  .filter(Boolean)
                  .join(' ')}
              >
                {isDone ? `✓ ${st.label}` : st.label}
              </span>
            </React.Fragment>
          )
        })}
      </div>
    )
  }

  const renderBoardAccordion = () => (
    <details id="setup-board-preview" className="wh-setup-board-accordion">
      <summary className="wh-setup-accordion-hdr">版图与话事人</summary>
      <div className="wh-board-split wh-mt-8">
        <div className="wh-left-col">
          <CentralBoard
            state={state}
            config={config}
            selectableNodeIds={[]}
            onSelectNode={() => {}}
          />
          <div className="wh-mt-8">
            <MilestonesAwardsBoard state={state} config={config} />
          </div>
        </div>
        <div className="wh-right-col">
          <AutonomyBoard
            state={state}
            activePlayer={previewPlayer}
            config={config}
          />
        </div>
      </div>
    </details>
  )

  // ==================== 双人逆向轮抽视图 ====================
  if (state.phase !== 'setup_select') {
    const draftTitle = DRAFT_TITLES[state.phase] ?? '开局轮抽'

    return (
      <div className="wh-screen-shell">
        <HudPanel
          state={state}
          viewingPlayer={previewPlayer}
          viewingIndex={state.activePlayerIndex}
          currentKarma={previewPlayer.expValue}
          canActNow={false}
          config={config}
          isSetupPreview={true}
          hidePlayerSwitcher={true}
        />

        {renderPvpStepRibbon()}

        <div className={`wh-setup-frame wh-setup-card-shell wh-wf-border-${player.color}`}>
          <div className="wh-wf-header wh-setup-dark-hdr">
            <div className="wh-wf-hdr-left">
              <span className={`wh-player-pill wh-pill-${player.color}`}>
                {player.name}
              </span>
              <h2 className="wh-wf-title">{draftTitle}</h2>
            </div>

            <div className="wh-wf-hdr-right">
              <button
                type="button"
                className="wh-btn wh-btn-xs wh-btn-outline"
                onClick={toggleDescription}
              >
                {showDescription ? '隐藏说明' : '显示说明'}
              </button>
              <button
                type="button"
                className="wh-btn wh-btn-xs wh-btn-outline"
                onClick={onOpenCodex}
              >
                图鉴
              </button>
              {onBackToDeckBox && (
                <button
                  type="button"
                  className="wh-btn wh-btn-xs wh-btn-outline"
                  onClick={onBackToDeckBox}
                >
                  牌盒
                </button>
              )}
              {state.mode === 'pvp' && (
                <button
                  type="button"
                  className="wh-btn wh-btn-xs wh-btn-outline"
                  onClick={onTogglePrivacy}
                >
                  {privacyShield ? '遮罩：开' : '遮罩：关'}
                </button>
              )}
              <button
                type="button"
                className="wh-btn wh-btn-primary"
                disabled={!draftChoice}
                onClick={() => draftChoice && onSubmitDraft(player.id, draftChoice)}
              >
                {draftChoice ? '确认留牌' : '点选 1 张'}
              </button>
            </div>
          </div>

          <div className="wh-setup-inner-body">
            <div className="wh-draft-pack-row">
              {(state.phase === 'setup_draft_hand_1' ||
                state.phase === 'setup_draft_hand_2') &&
                player.draftPack.map((cid) => {
                  const c = CARD_MAP[cid]
                  if (!c) return null
                  return (
                    <ProjectCardView
                      key={cid}
                      card={c}
                      selected={draftChoice === cid}
                      onClick={() => setDraftChoice(cid)}
                    />
                  )
                })}

              {state.phase === 'setup_draft_talent' &&
                player.draftPack.map((tid) => {
                  const t = TALENT_MAP[tid]
                  if (!t) return null
                  return (
                    <TalentCardView
                      key={tid}
                      talent={t}
                      selected={draftChoice === tid}
                      onClick={() => setDraftChoice(tid)}
                    />
                  )
                })}

              {state.phase === 'setup_draft_role' &&
                player.draftPack.map((rid) => {
                  const r = ROLE_MAP[rid]
                  if (!r) return null
                  return (
                    <RoleCardView
                      key={rid}
                      role={r}
                      selected={draftChoice === rid}
                      onClick={() => setDraftChoice(rid)}
                    />
                  )
                })}
            </div>

            <div className="wh-draft-preview-section">
              {player.draftedCards.length > 0 && (
                <div className="wh-preview-block">
                  <div className="wh-section-heading">
                    已留手牌 · {player.draftedCards.length}
                  </div>
                  <div className="wh-cards-grid wh-grid-compact">
                    {player.draftedCards.map((cid) => (
                      <ProjectCardView key={cid} card={CARD_MAP[cid]} compact={true} />
                    ))}
                  </div>
                </div>
              )}

              <div className="wh-preview-split">
                {(state.phase !== 'setup_draft_role' ||
                  player.draftedRoles.length > 0) && (
                  <div>
                    <div className="wh-section-heading">
                      {player.draftedRoles.length > 0 ? '已留角色' : '发牌角色'}
                    </div>
                    <div className="wh-role-row">
                      {(player.draftedRoles.length > 0
                        ? player.draftedRoles
                        : player.initialDealtRoles
                      ).map((rid) => (
                        <RoleCardView key={rid} role={ROLE_MAP[rid]} />
                      ))}
                    </div>
                  </div>
                )}

                {(state.phase !== 'setup_draft_talent' ||
                  player.draftedTalents.length > 0) && (
                  <div>
                    <div className="wh-section-heading">
                      {player.draftedTalents.length > 0 ? '已留天赋' : '发牌天赋'}
                    </div>
                    <div className="wh-role-row">
                      {(player.draftedTalents.length > 0
                        ? player.draftedTalents
                        : player.initialDealtTalents
                      ).map((tid) => (
                        <TalentCardView key={tid} talent={TALENT_MAP[tid]} />
                      ))}
                    </div>
                  </div>
                )}
              </div>
            </div>
          </div>
        </div>

        {renderBoardAccordion()}
      </div>
    )
  }

  // ==================== 极简清爽的开局配置视图（对标殖民火星 SelectInitialCards.vue） ====================
  const requiredRoles = Math.min(
    state.dualRoleMode ? 2 : 1,
    player.draftedRoles.length
  )
  const requiredTalents = Math.min(
    config.setupPickTalentsCount,
    player.draftedTalents.length
  )

  const roleDone = roleIds.length === requiredRoles
  const talentDone = talentIds.length === requiredTalents

  const toggleRole = (rid: string) => {
    setConfirmZeroCards(false)
    if (requiredRoles <= 1) {
      setRoleIds([rid])
      return
    }
    setRoleIds((prev) => {
      if (prev.includes(rid)) return prev.filter((x) => x !== rid)
      if (prev.length >= requiredRoles) return [...prev.slice(1), rid]
      return [...prev, rid]
    })
  }

  const toggleTalent = (tid: string) => {
    setConfirmZeroCards(false)
    setTalentIds((prev) => {
      if (prev.includes(tid)) return prev.filter((x) => x !== tid)
      if (prev.length >= requiredTalents) {
        return [...prev.slice(1), tid]
      }
      return [...prev, tid]
    })
  }

  const toggleBuyCard = (cid: string) => {
    setConfirmZeroCards(false)
    setBoughtIds((prev) =>
      prev.includes(cid) ? prev.filter((x) => x !== cid) : [...prev, cid]
    )
  }

  const startSta = getSetupPreviewStamina(
    roleIds,
    talentIds,
    state.dualRoleMode,
    config
  )
  const buyCost = boughtIds.length * config.cardBuyCost
  const previewRemainingSta = startSta - buyCost
  const check = validateSetupSelection(
    player,
    roleIds,
    talentIds,
    boughtIds,
    config,
    state.dualRoleMode
  )

  const handleSubmitInitial = () => {
    if (!check.ok) return
    if (boughtIds.length === 0 && !confirmZeroCards) {
      setConfirmZeroCards(true)
      return
    }
    onConfirmSetup(player.id, roleIds, talentIds, boughtIds)
  }

  const confirmBtnText = !check.ok
    ? check.reason ?? '请完成选择'
    : confirmZeroCards && boughtIds.length === 0
      ? '确认 0 手牌开局'
      : '开始对局'

  return (
    <div className="wh-screen-shell">
      <HudPanel
        state={state}
        viewingPlayer={previewPlayer}
        viewingIndex={state.activePlayerIndex}
        currentKarma={previewPlayer.expValue}
        canActNow={false}
        config={config}
        isSetupPreview={true}
        hidePlayerSwitcher={true}
      />

      {renderPvpStepRibbon()}

      <div className={`wh-setup-frame wh-setup-card-shell wh-wf-border-${player.color}`}>
        <div className="wh-wf-header wh-setup-dark-hdr">
          <div className="wh-wf-hdr-left">
            <span className={`wh-player-pill wh-pill-${player.color}`}>
              {player.name}
            </span>
            <h2 className="wh-wf-title">开局配置</h2>
          </div>

          <div className="wh-wf-hdr-right">
            <span
              className={`wh-setup-hdr-sta ${previewRemainingSta < 0 ? 'is-neg' : ''}`}
            >
              剩余 <ResourceIcon type="stamina" size={19} value={previewRemainingSta} />
            </span>
            <button
              type="button"
              className="wh-btn wh-btn-xs wh-btn-outline"
              onClick={toggleDescription}
            >
              {showDescription ? '隐藏说明' : '显示说明'}
            </button>
            <button
              type="button"
              className="wh-btn wh-btn-xs wh-btn-outline"
              onClick={onOpenCodex}
            >
              图鉴
            </button>
            {onBackToDeckBox && (
              <button
                type="button"
                className="wh-btn wh-btn-xs wh-btn-outline"
                onClick={onBackToDeckBox}
              >
                牌盒
              </button>
            )}
            {state.mode === 'pvp' && (
              <button
                type="button"
                className="wh-btn wh-btn-xs wh-btn-outline"
                onClick={onTogglePrivacy}
              >
                {privacyShield ? '遮罩：开' : '遮罩：关'}
              </button>
            )}
            <button
              type="button"
              className="wh-btn wh-btn-primary"
              disabled={!check.ok}
              onClick={handleSubmitInitial}
            >
              {confirmBtnText}
            </button>
          </div>
        </div>

        <div className="wh-setup-inner-body">
          <div id="setup-sec-role" className="wh-setup-sec-hdr">
            <div className="wh-setup-sec-title">
              <span>角色</span>
              <span className={`wh-sec-pill ${roleDone ? 'ok' : 'need'}`}>
                {roleIds.length} / {requiredRoles}
              </span>
            </div>
          </div>
          <div className="wh-role-row">
            {player.draftedRoles.map((rid) => (
              <RoleCardView
                key={rid}
                role={ROLE_MAP[rid]}
                selected={roleIds.includes(rid)}
                onClick={() => toggleRole(rid)}
              />
            ))}
          </div>

          <div id="setup-sec-talent" className="wh-setup-sec-hdr">
            <div className="wh-setup-sec-title">
              <span>天赋</span>
              <span className={`wh-sec-pill ${talentDone ? 'ok' : 'need'}`}>
                {talentIds.length} / {requiredTalents}
              </span>
            </div>
          </div>
          <div className="wh-role-row">
            {player.draftedTalents.map((tid) => (
              <TalentCardView
                key={tid}
                talent={TALENT_MAP[tid]}
                selected={talentIds.includes(tid)}
                onClick={() => toggleTalent(tid)}
              />
            ))}
          </div>

          <div id="setup-sec-cards" className="wh-setup-sec-hdr">
            <div className="wh-setup-sec-title">
              <span>起始手牌</span>
              <span className="wh-sec-pill opt">
                {boughtIds.length} / {player.draftedCards.length}
              </span>
              <span className="wh-sec-cost-chip">
                <ResourceIcon
                  type="stamina"
                  size={18}
                  value={`-${config.cardBuyCost}`}
                />
                <span>/ 张</span>
              </span>
            </div>
          </div>
          <div className="wh-cards-grid">
            {player.draftedCards.map((cid) => (
              <ProjectCardView
                key={cid}
                card={CARD_MAP[cid]}
                selected={boughtIds.includes(cid)}
                onClick={() => toggleBuyCard(cid)}
              />
            ))}
          </div>

          <div className="wh-setup-summary-footer">
            <div className="wh-stamina-budget-bar">
              <span className="wh-budget-item">
                起始 <ResourceIcon type="stamina" size={22} value={startSta} />
              </span>
              <span className="wh-budget-op">−</span>
              <span className="wh-budget-item">
                买牌 <ResourceIcon type="stamina" size={22} value={buyCost} />
              </span>
              <span className="wh-budget-op">=</span>
              <span
                className={`wh-budget-item ${previewRemainingSta < 0 ? 'wh-text-danger' : 'wh-text-ok'}`}
              >
                剩余{' '}
                <ResourceIcon
                  type="stamina"
                  size={24}
                  value={previewRemainingSta}
                />
              </span>
            </div>

            <div className="wh-setup-submit-group">
              {!check.ok && check.reason && (
                <span className="wh-warn-inline">{check.reason}</span>
              )}
              <button
                type="button"
                className="wh-btn wh-btn-primary wh-btn-lg"
                disabled={!check.ok}
                onClick={handleSubmitInitial}
              >
                {confirmBtnText}
              </button>
            </div>
          </div>
        </div>
      </div>

      {renderBoardAccordion()}
    </div>
  )
}
