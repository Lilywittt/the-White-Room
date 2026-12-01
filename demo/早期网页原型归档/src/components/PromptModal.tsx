import React, { useEffect, useState } from 'react'
import { BALANCE_CONFIG } from '../data/balanceConfig'
import { CARD_MAP, TALENT_MAP } from '../data/cards'
import { PromptResponse } from '../engine/gameEngine'
import {
  buildDefaultPaymentPlan,
  getEffectiveCardCost,
  getMaxSpendableForCard,
  getPlayerRoles,
  getPsyConversionRate,
  getTrustConversionRate,
  validatePaymentPlan
} from '../engine/payment'
import {
  BalanceConfig,
  CardDef,
  GameState,
  PaymentPlan,
  PendingPrompt,
  PlayerState
} from '../types/game'
import { ProjectCardView, RoleCardView, TalentCardView } from './CardView'
import { EffectIconsStrip, ResourceIcon } from './Icons'

export const PaymentModal: React.FC<{
  player: PlayerState
  card: CardDef
  config: BalanceConfig
  onConfirm: (plan: PaymentPlan) => void
  onCancel: () => void
}> = ({ player, card, config, onConfirm, onCancel }) => {
  const effectiveCost = getEffectiveCardCost(player, card)
  const { maxStamina, maxPsy, maxTrust } = getMaxSpendableForCard(player, card)
  const psyRate = getPsyConversionRate(player, config)
  const trustRate = getTrustConversionRate(player, config)

  const [plan, setPlan] = useState<PaymentPlan>(() =>
    buildDefaultPaymentPlan(player, card, config)
  )

  const adjustSub = (field: 'psy' | 'trust', delta: number) => {
    setPlan((prev) => {
      const nextPsy =
        field === 'psy' ? Math.max(0, Math.min(maxPsy, prev.psy + delta)) : prev.psy
      const nextTrust =
        field === 'trust'
          ? Math.max(0, Math.min(maxTrust, prev.trust + delta))
          : prev.trust
      const subValue = nextPsy * psyRate + nextTrust * trustRate
      const neededStamina = Math.min(maxStamina, Math.max(0, effectiveCost - subValue))
      return {
        stamina: neededStamina,
        psy: nextPsy,
        trust: nextTrust
      }
    })
  }

  const check = validatePaymentPlan(player, card, plan, config)

  return (
    <div className="wh-modal-backdrop">
      <div className="wh-modal-card wh-payment-modal">
        <div className="wh-modal-hdr">
          <h3>打出手牌 · {card.name}</h3>
          <button type="button" className="wh-close-btn" onClick={onCancel}>
            ✕
          </button>
        </div>

        <div className="wh-pay-summary">
          <span>
            费用 <ResourceIcon type="stamina" size={14} /> <b>{effectiveCost}</b>
          </span>
        </div>

        {card.tags.includes('psy') && maxPsy > 0 && (
          <div className="wh-pay-slider-row">
            <span>
              <ResourceIcon type="psy" size={14} /> 异能{' '}
              <span className="wh-rate-badge">{psyRate}</span>
            </span>
            <div className="wh-stepper">
              <button
                type="button"
                className="wh-btn wh-btn-xs"
                onClick={() => adjustSub('psy', -1)}
              >
                -
              </button>
              <b>
                {plan.psy} / {maxPsy}
              </b>
              <button
                type="button"
                className="wh-btn wh-btn-xs"
                onClick={() => adjustSub('psy', 1)}
              >
                +
              </button>
            </div>
          </div>
        )}

        {card.tags.includes('trust') && maxTrust > 0 && (
          <div className="wh-pay-slider-row">
            <span>
              <ResourceIcon type="trust" size={14} /> 信任度{' '}
              <span className="wh-rate-badge">{trustRate}</span>
            </span>
            <div className="wh-stepper">
              <button
                type="button"
                className="wh-btn wh-btn-xs"
                onClick={() => adjustSub('trust', -1)}
              >
                -
              </button>
              <b>
                {plan.trust} / {maxTrust}
              </b>
              <button
                type="button"
                className="wh-btn wh-btn-xs"
                onClick={() => adjustSub('trust', 1)}
              >
                +
              </button>
            </div>
          </div>
        )}

        <div className="wh-pay-slider-row">
          <span>
            <ResourceIcon type="stamina" size={14} /> 实付体力
          </span>
          <b>
            {plan.stamina} / {maxStamina}
          </b>
        </div>

        <div className="wh-modal-footer">
          <button type="button" className="wh-btn wh-btn-outline" onClick={onCancel}>
            取消
          </button>
          <button
            type="button"
            className="wh-btn wh-btn-primary"
            disabled={!check.ok}
            onClick={() => onConfirm(plan)}
          >
            确认打出
          </button>
        </div>
      </div>
    </div>
  )
}

export const PromptModal: React.FC<{
  state: GameState
  prompt: PendingPrompt
  config?: BalanceConfig
  onResolve: (res: PromptResponse) => void
}> = ({ state, prompt, config = BALANCE_CONFIG, onResolve }) => {
  const [selectedIds, setSelectedIds] = useState<string[]>([])
  const [burstAmount, setBurstAmount] = useState<number>(3)

  useEffect(() => {
    setSelectedIds([])
    if (prompt.kind === 'choose_burst_amount') {
      setBurstAmount(prompt.max)
    }
  }, [prompt])

  if (prompt.kind === 'select_map_node') {
    return null
  }

  const player = state.players.find((p) => p.id === prompt.playerId)
  if (!player) return null

  if (prompt.kind === 'discard_hand') {
    const toggle = (cid: string) => {
      setSelectedIds((prev) => {
        if (prev.includes(cid)) return prev.filter((x) => x !== cid)
        if (prev.length >= prompt.count) return [...prev.slice(1), cid]
        return [...prev, cid]
      })
    }

    return (
      <div className="wh-modal-backdrop">
        <div className="wh-modal-card">
          <div className="wh-modal-hdr">
            <h3>
              {player.name} · 弃牌 {prompt.count}
            </h3>
          </div>
          <div className="wh-cards-grid">
            {player.hand.map((cid) => (
              <ProjectCardView
                key={cid}
                card={CARD_MAP[cid]}
                selected={selectedIds.includes(cid)}
                onClick={() => toggle(cid)}
              />
            ))}
          </div>
          <div className="wh-modal-footer">
            <button
              type="button"
              className="wh-btn wh-btn-primary"
              disabled={selectedIds.length !== prompt.count}
              onClick={() =>
                onResolve({ kind: 'discard_hand', cardIds: selectedIds })
              }
            >
              确认弃置
            </button>
          </div>
        </div>
      </div>
    )
  }

  if (prompt.kind === 'salvage_discard') {
    return (
      <div className="wh-modal-backdrop">
        <div className="wh-modal-card">
          <div className="wh-modal-hdr">
            <h3>
              {player.name} · {prompt.sourceLabel}
            </h3>
          </div>
          <div className="wh-cards-grid">
            {prompt.candidateCardIds.map((cid) => (
              <ProjectCardView
                key={cid}
                card={CARD_MAP[cid]}
                onClick={() => onResolve({ kind: 'salvage_discard', cardId: cid })}
                actionLabel="选入"
              />
            ))}
          </div>
        </div>
      </div>
    )
  }

  if (prompt.kind === 'peek_pick_one') {
    return (
      <div className="wh-modal-backdrop">
        <div className="wh-modal-card">
          <div className="wh-modal-hdr">
            <h3>
              {player.name} · {prompt.sourceLabel}
            </h3>
          </div>
          <div className="wh-cards-grid">
            {prompt.candidateCardIds.map((cid) => (
              <ProjectCardView
                key={cid}
                card={CARD_MAP[cid]}
                onClick={() => onResolve({ kind: 'peek_pick_one', cardId: cid })}
                actionLabel="选入"
              />
            ))}
          </div>
        </div>
      </div>
    )
  }

  if (prompt.kind === 'peek_buy_cards') {
    const toggleBuy = (cid: string) => {
      setSelectedIds((prev) =>
        prev.includes(cid) ? prev.filter((x) => x !== cid) : [...prev, cid]
      )
    }
    const cost = selectedIds.length * prompt.buyCost
    const remaining = player.resources.stamina - cost

    return (
      <div className="wh-modal-backdrop">
        <div className="wh-modal-card">
          <div className="wh-modal-hdr">
            <h3>
              {player.name} · {prompt.sourceLabel}
            </h3>
            <span className={remaining < 0 ? 'wh-text-danger' : 'wh-text-ok'}>
              <ResourceIcon type="stamina" size={13} /> <b>{remaining}</b>
            </span>
          </div>
          <div className="wh-cards-grid">
            {prompt.cardIds.map((cid) => (
              <ProjectCardView
                key={cid}
                card={CARD_MAP[cid]}
                selected={selectedIds.includes(cid)}
                onClick={() => toggleBuy(cid)}
              />
            ))}
          </div>
          <div className="wh-modal-footer">
            <button
              type="button"
              className="wh-btn wh-btn-primary"
              disabled={remaining < 0}
              onClick={() =>
                onResolve({ kind: 'peek_buy_cards', boughtCardIds: selectedIds })
              }
            >
              确认选择 -{cost}
              <ResourceIcon type="stamina" size={13} />
            </button>
          </div>
        </div>
      </div>
    )
  }

  if (prompt.kind === 'peek_top_buy') {
    const topCard = CARD_MAP[prompt.cardId]
    const canAfford = player.resources.stamina >= prompt.buyCost

    return (
      <div className="wh-modal-backdrop">
        <div className="wh-modal-card wh-payment-modal">
          <div className="wh-modal-hdr">
            <h3>
              {player.name} · {prompt.sourceLabel}
            </h3>
          </div>
          <div className="wh-center-card-wrap">
            <ProjectCardView card={topCard} />
          </div>
          <div className="wh-modal-footer">
            <button
              type="button"
              className="wh-btn wh-btn-outline"
              onClick={() => onResolve({ kind: 'peek_top_buy', buy: false })}
            >
              弃置
            </button>
            <button
              type="button"
              className="wh-btn wh-btn-primary"
              disabled={!canAfford}
              onClick={() => onResolve({ kind: 'peek_top_buy', buy: true })}
            >
              购买 -{prompt.buyCost}
              <ResourceIcon type="stamina" size={13} />
            </button>
          </div>
        </div>
      </div>
    )
  }

  if (prompt.kind === 'select_item_card') {
    return (
      <div className="wh-modal-backdrop">
        <div className="wh-modal-card">
          <div className="wh-modal-hdr">
            <h3>
              {player.name} · {prompt.sourceLabel}
            </h3>
          </div>
          <div className="wh-cards-grid">
            {prompt.validCardIds.map((cid) => (
              <ProjectCardView
                key={cid}
                card={CARD_MAP[cid]}
                tokensOnCard={player.cardTokens[cid] ?? 0}
                onClick={() => onResolve({ kind: 'select_item_card', cardId: cid })}
                actionLabel="放置"
              />
            ))}
          </div>
        </div>
      </div>
    )
  }

  if (prompt.kind === 'select_autonomy_panel') {
    return (
      <div className="wh-modal-backdrop">
        <div className="wh-modal-card wh-payment-modal">
          <div className="wh-modal-hdr">
            <h3>
              {player.name} · {prompt.sourceLabel}
            </h3>
          </div>
          <div className="wh-panel-pick-grid">
            {prompt.validPanelIds.map((pid) => {
              const pDef = config.autonomyPanels.find((p) => p.id === pid)
              if (!pDef) return null
              return (
                <button
                  key={pid}
                  type="button"
                  className="wh-btn wh-btn-lg wh-panel-pick-btn"
                  onClick={() =>
                    onResolve({ kind: 'select_autonomy_panel', panelId: pid })
                  }
                >
                  <span>{pDef.name}</span>
                </button>
              )
            })}
          </div>
        </div>
      </div>
    )
  }

  if (prompt.kind === 'choose_effect') {
    return (
      <div className="wh-modal-backdrop">
        <div className="wh-modal-card wh-payment-modal">
          <div className="wh-modal-hdr">
            <h3>
              {player.name} · {prompt.sourceLabel}
            </h3>
          </div>
          <div className="wh-choice-grid">
            {prompt.options.map((opt) => (
              <button
                key={opt.id}
                type="button"
                className="wh-btn wh-btn-lg wh-choice-btn"
                onClick={() =>
                  onResolve({ kind: 'choose_effect', optionId: opt.id })
                }
              >
                <EffectIconsStrip effect={opt.effect} compact={true} />
              </button>
            ))}
          </div>
        </div>
      </div>
    )
  }

  if (prompt.kind === 'choose_burst_amount') {
    const safeAmt = Math.min(prompt.max, Math.max(prompt.min, burstAmount))
    const staGain = safeAmt * prompt.staminaPerUnit
    const bonusDraw =
      prompt.bonusDrawAtLeast !== undefined && safeAmt >= prompt.bonusDrawAtLeast

    return (
      <div className="wh-modal-backdrop">
        <div className="wh-modal-card wh-payment-modal">
          <div className="wh-modal-hdr">
            <h3>
              {player.name} · {prompt.sourceLabel}
            </h3>
          </div>
          <div className="wh-pay-slider-row">
            <span>
              <ResourceIcon type={prompt.resource} size={14} /> 消耗
            </span>
            <div className="wh-stepper">
              <button
                type="button"
                className="wh-btn wh-btn-xs"
                onClick={() => setBurstAmount((v) => Math.max(prompt.min, v - 1))}
              >
                -
              </button>
              <b>
                {safeAmt} / {prompt.max}
              </b>
              <button
                type="button"
                className="wh-btn wh-btn-xs"
                onClick={() => setBurstAmount((v) => Math.min(prompt.max, v + 1))}
              >
                +
              </button>
            </div>
          </div>
          <div className="wh-pay-slider-row">
            <span>收获</span>
            <b>
              +{staGain}
              <ResourceIcon type="stamina" size={14} />
              {bonusDraw && (
                <>
                  {' '}
                  +1<ResourceIcon type="card" size={14} />
                </>
              )}
            </b>
          </div>
          <div className="wh-modal-footer">
            <button
              type="button"
              className="wh-btn wh-btn-primary"
              onClick={() =>
                onResolve({ kind: 'choose_burst_amount', amount: safeAmt })
              }
            >
              确认引爆
            </button>
          </div>
        </div>
      </div>
    )
  }

  return null
}

export const CardZoneViewerModal: React.FC<{
  state: GameState
  viewingPlayer: PlayerState
  onClose: () => void
}> = ({ state, viewingPlayer, onClose }) => {
  const roles = getPlayerRoles(viewingPlayer)

  return (
    <div className="wh-modal-backdrop" onClick={onClose}>
      <div className="wh-modal-card wh-zone-modal" onClick={(e) => e.stopPropagation()}>
        <div className="wh-modal-hdr">
          <h3>{viewingPlayer.name} · 看牌</h3>
          <div className="wh-deck-pills">
            <span className="wh-stat-pill">抽牌堆 {state.drawPile.length}</span>
            <span className="wh-stat-pill">弃牌堆 {state.discardPile.length}</span>
            <button type="button" className="wh-close-btn" onClick={onClose}>
              ✕
            </button>
          </div>
        </div>

        <div className="wh-section-heading">角色与天赋</div>
        <div className="wh-role-row">
          {roles.map((r) => (
            <RoleCardView key={r.id} role={r} />
          ))}
          {viewingPlayer.talentIds.map((tid) =>
            TALENT_MAP[tid] ? <TalentCardView key={tid} talent={TALENT_MAP[tid]} /> : null
          )}
        </div>

        <div className="wh-section-heading">
          常驻行动牌 {viewingPlayer.inPlayBlues.length}
        </div>
        <div className="wh-cards-grid">
          {viewingPlayer.inPlayBlues.map((cid) => (
            <ProjectCardView
              key={cid}
              card={CARD_MAP[cid]}
              tokensOnCard={
                CARD_MAP[cid]?.hasItemTokens
                  ? viewingPlayer.cardTokens[cid] ?? 0
                  : undefined
              }
            />
          ))}
        </div>

        <div className="wh-section-heading">
          即时行动牌 {viewingPlayer.inPlayGreens.length}
        </div>
        <div className="wh-cards-grid">
          {viewingPlayer.inPlayGreens.map((cid) => (
            <ProjectCardView key={cid} card={CARD_MAP[cid]} compact={true} />
          ))}
        </div>

        <div className="wh-section-heading">
          已翻面事件区 {viewingPlayer.settledEvents.length}
        </div>
        <div className="wh-cards-grid">
          {viewingPlayer.settledEvents.map((cid) => (
            <ProjectCardView key={cid} card={CARD_MAP[cid]} compact={true} />
          ))}
        </div>
      </div>
    </div>
  )
}
