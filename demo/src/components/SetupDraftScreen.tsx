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
  { key: 'setup_draft_hand_1', label: '1. 手牌轮抽 I' },
  { key: 'setup_draft_hand_2', label: '2. 手牌轮抽 II' },
  { key: 'setup_draft_talent', label: '3. 天赋轮抽' },
  { key: 'setup_draft_role', label: '4. 角色轮抽' },
  { key: 'setup_select', label: '5. 开局选配与买牌' },
  { key: 'day_1_target', label: '6. 开始第 1 天' }
]

const DRAFT_GUIDE_TEXT: Record<string, { title: string, desc: string }> = {
  setup_draft_hand_1: {
    title: '手牌轮抽 I · 从当前牌包点选 1 张留下',
    desc: '请点击下方任意 1 张卡牌留入你的候选池，其余卡牌会传给对手。本步只是免费留候选牌，等轮抽全部结束后再统一决定花体力买哪几张。'
  },
  setup_draft_hand_2: {
    title: '手牌轮抽 II · 从当前牌包点选 1 张留下',
    desc: '请继续点击下方任意 1 张卡牌留入你的候选池，其余卡牌会传给对手。'
  },
  setup_draft_talent: {
    title: '天赋轮抽 · 从当前牌包点选 1 张天赋留下',
    desc: '请点击下方任意 1 张天赋卡留下，其余传给对手。轮抽结束后你将从留下的天赋中免费启用 2 张。'
  },
  setup_draft_role: {
    title: '角色轮抽 · 从当前牌包点选 1 名角色留下',
    desc: '请点击下方任意 1 名角色留下，其余传给对手。下一步将确定你的最终出场角色与起始手牌。'
  }
}

/**
 * 开局轮抽与选配页面：
 * 1. 顶部常驻个人面板实时预览（明确标注「开局准备」，绝不误标为第 1 天）
 * 2. 顶部阶段进度条清晰展示「开局选配 ➔ 开始第 1 天」所处位置
 * 3. 醒目的三步任务清单与实时买牌体力公式，让零经验玩家一眼明白当前要做什么
 */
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
          <p className="wh-handover-sub">请将屏幕交给当前实验体玩家后点击下方按钮继续开局准备</p>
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

  const renderStepRibbon = () => {
    if (state.mode === 'solo') {
      return (
        <div className="wh-setup-steps-bar" aria-label="开局阶段进度">
          <span className="wh-setup-step-chip active">1. 开局选配与买牌</span>
          <span className="wh-setup-step-arrow">➔</span>
          <span className="wh-setup-step-chip wh-step-upcoming">2. 正式开始第 1 天</span>
        </div>
      )
    }
    const curIdx = PVP_SETUP_STEPS.findIndex((s) => s.key === state.phase)
    return (
      <div className="wh-setup-steps-bar" aria-label="双人开局阶段进度">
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
                  isDone ? 'done' : '',
                  idx === PVP_SETUP_STEPS.length - 1 ? 'wh-step-upcoming' : ''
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
      <summary className="wh-setup-accordion-hdr">
        点击展开查看本局医院地图、里程碑奖项与外围话事人分布
      </summary>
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

  const scrollToSection = (id: string) => {
    const el = document.getElementById(id)
    el?.scrollIntoView({ behavior: 'smooth', block: 'start' })
  }

  // ==================== 双人逆向轮抽视图 ====================
  if (state.phase !== 'setup_select') {
    const draftMeta = DRAFT_GUIDE_TEXT[state.phase] ?? {
      title: '开局轮抽 · 点选 1 张留下',
      desc: '请从下方当前牌包中点选 1 张留下，其余传给对手。'
    }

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

        {renderStepRibbon()}

        <div className={`wh-setup-frame wh-setup-card-shell wh-wf-border-${player.color}`}>
          <div className="wh-wf-header wh-setup-dark-hdr">
            <div className="wh-wf-hdr-left">
              <span className={`wh-player-pill wh-pill-${player.color}`}>
                {player.name}
              </span>
              <h2 className="wh-wf-title">{draftMeta.title}</h2>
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
                  返回牌盒
                </button>
              )}
              {state.mode === 'pvp' && (
                <button
                  type="button"
                  className="wh-btn wh-btn-xs wh-btn-outline"
                  onClick={onTogglePrivacy}
                >
                  {privacyShield ? '已开遮罩' : '明牌测试'}
                </button>
              )}
              <button
                type="button"
                className="wh-btn wh-btn-primary"
                disabled={!draftChoice}
                onClick={() => draftChoice && onSubmitDraft(player.id, draftChoice)}
              >
                {draftChoice ? '确认留牌并传包' : '请先点选 1 张牌'}
              </button>
            </div>
          </div>

          <div className="wh-setup-guide-banner">{draftMeta.desc}</div>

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
                    已留候选起始手牌 · {player.draftedCards.length} 张
                  </div>
                  <div className="wh-cards-grid wh-grid-compact">
                    {player.draftedCards.map((cid) => (
                      <ProjectCardView key={cid} card={CARD_MAP[cid]} compact={true} />
                    ))}
                  </div>
                </div>
              )}

              <div className="wh-preview-split">
                <div>
                  <div className="wh-section-heading">
                    {player.draftedRoles.length > 0 ? '已留角色' : '本局发牌角色预览'}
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

                <div>
                  <div className="wh-section-heading">
                    {player.draftedTalents.length > 0 ? '已留天赋' : '本局发牌天赋预览'}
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
              </div>
            </div>
          </div>
        </div>

        {renderBoardAccordion()}
      </div>
    )
  }

  // ==================== 最终选配表单（选角色 ➔ 免费选天赋 ➔ 买起始手牌 ➔ 进入第 1 天） ====================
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
    ? check.reason ?? '请先完成必选步骤'
    : confirmZeroCards && boughtIds.length === 0
      ? '确认 0 手牌，开始第 1 天'
      : '确认完毕，开始第 1 天'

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

      {renderStepRibbon()}

      <div className={`wh-setup-frame wh-setup-card-shell wh-wf-border-${player.color}`}>
        {/* 顶部深石板指引栏：一眼看清当前处于「开局准备」以及顶部快捷确认入口 */}
        <div className="wh-wf-header wh-setup-dark-hdr">
          <div className="wh-wf-hdr-left">
            <span className={`wh-player-pill wh-pill-${player.color}`}>
              {player.name}
            </span>
            <h2 className="wh-wf-title">开局准备 · 请依次选定角色、天赋与起始手牌</h2>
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
                返回牌盒
              </button>
            )}
            {state.mode === 'pvp' && (
              <button
                type="button"
                className="wh-btn wh-btn-xs wh-btn-outline"
                onClick={onTogglePrivacy}
              >
                {privacyShield ? '已开遮罩' : '明牌测试'}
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

        {/* 三步任务实时状态条：零经验玩家一眼知道要干哪三件事、哪步还没选 */}
        <div className="wh-setup-checklist">
          <button
            type="button"
            className={`wh-setup-task-card ${roleDone ? 'is-done' : 'is-todo'}`}
            onClick={() => scrollToSection('setup-sec-role')}
          >
            <div className="wh-task-top">
              <span className="wh-task-badge">
                {roleDone ? '✓ 已选妥' : '第 1 步 · 必选'}
              </span>
              <strong className="wh-task-title">
                选择角色 · {roleIds.length}/{requiredRoles}
              </strong>
            </div>
            <p className="wh-task-desc">
              点选 {requiredRoles} 名角色，决定初始体力、初始理智与专属技能
            </p>
          </button>

          <button
            type="button"
            className={`wh-setup-task-card ${talentDone ? 'is-done' : 'is-todo'}`}
            onClick={() => scrollToSection('setup-sec-talent')}
          >
            <div className="wh-task-top">
              <span className="wh-task-badge">
                {talentDone ? '✓ 已选妥' : '第 2 步 · 必选'}
              </span>
              <strong className="wh-task-title">
                免费选天赋 · {talentIds.length}/{requiredTalents}
              </strong>
            </div>
            <p className="wh-task-desc">
              点选 {requiredTalents} 张开局天赋，完全免费不花体力
            </p>
          </button>

          <button
            type="button"
            className="wh-setup-task-card is-opt"
            onClick={() => scrollToSection('setup-sec-cards')}
          >
            <div className="wh-task-top">
              <span className="wh-task-badge">第 3 步 · 按需买留</span>
              <strong className="wh-task-title">
                买起始手牌 · 已选 {boughtIds.length} 张
              </strong>
            </div>
            <p className="wh-task-desc">
              每买留 1 张花 {config.cardBuyCost} 点体力，未选的进弃牌堆，剩余体力全部带入第 1 天
            </p>
          </button>
        </div>

        <div className="wh-setup-inner-body">
          <div id="setup-sec-role" className="wh-setup-sec-hdr">
            <div className="wh-setup-sec-title">
              <span>① 选择角色</span>
              <span className={`wh-sec-pill ${roleDone ? 'ok' : 'need'}`}>
                必选 {requiredRoles} 名 · 已选 {roleIds.length}/{requiredRoles}
              </span>
            </div>
            <span className="wh-setup-sec-hint">
              点击角色卡即可选中，最上方的个人面板会同步预览你的初始属性与体力
            </span>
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
              <span>② 免费选择天赋</span>
              <span className={`wh-sec-pill ${talentDone ? 'ok' : 'need'}`}>
                免费必选 {requiredTalents} 张 · 已选 {talentIds.length}/{requiredTalents}
              </span>
            </div>
            <span className="wh-setup-sec-hint">
              点击挑选 {requiredTalents} 张天赋卡，不消耗任何体力，直接计入开局面板
            </span>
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
              <span>③ 购买起始手牌</span>
              <span className="wh-sec-pill opt">
                可选任意张 · 每张花 {config.cardBuyCost} 点体力 · 已选 {boughtIds.length}/
                {player.draftedCards.length}
              </span>
            </div>
            <span className="wh-setup-sec-hint">
              点击勾选要留到手里的牌，牌面左上角数字是进入对局后打出它的费用，未勾选的牌将放入弃牌堆
            </span>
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

          {/* 底部吸底实时体力核算与总提交栏 */}
          <div className="wh-setup-summary-footer">
            <div className="wh-stamina-budget-bar">
              <span className="wh-budget-item">
                初始体力{' '}
                <ResourceIcon type="stamina" size={22} value={startSta} />
              </span>
              <span className="wh-budget-op">−</span>
              <span className="wh-budget-item">
                买牌花费{' '}
                <ResourceIcon type="stamina" size={22} value={buyCost} />
              </span>
              <span className="wh-budget-op">=</span>
              <span
                className={`wh-budget-item ${previewRemainingSta < 0 ? 'wh-text-danger' : 'wh-text-ok'}`}
              >
                带入第 1 天体力{' '}
                <ResourceIcon
                  type="stamina"
                  size={24}
                  value={previewRemainingSta}
                />
              </span>
            </div>

            <div className="wh-setup-submit-group">
              {!check.ok && check.reason ? (
                <span className="wh-warn-inline">{check.reason}</span>
              ) : (
                <span className="wh-ready-inline">
                  开局选配就绪，确认后正式开始第 1 天
                </span>
              )}
              <button
                type="button"
                className="wh-btn wh-btn-primary wh-btn-lg"
                disabled={!check.ok}
                onClick={handleSubmitInitial}
              >
                {confirmZeroCards && boughtIds.length === 0
                  ? '确认 0 手牌，开始第 1 天'
                  : '确认完毕，开始第 1 天'}
              </button>
            </div>
          </div>
        </div>
      </div>

      {renderBoardAccordion()}
    </div>
  )
}
