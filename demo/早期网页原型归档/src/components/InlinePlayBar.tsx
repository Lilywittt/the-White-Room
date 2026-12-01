import React, { useEffect, useState } from 'react'
import {
  buildDefaultPaymentPlan,
  getEffectiveCardCost,
  getMaxSpendableForCard,
  getPsyConversionRate,
  getTrustConversionRate,
  validatePaymentPlan
} from '../engine/payment'
import {
  BalanceConfig,
  CardDef,
  PaymentPlan,
  PlayerState,
  ResourceKey
} from '../types/game'
import { RES_LABELS, ResourceIcon, TagMedallion } from './Icons'

/**
 * 殖民火星 SelectProjectCardToPlay + PaymentForm 风格的手牌上方内联打出确认与混合支付栏：
 * - 单击可打出的手牌仅选中上浮并展开此操作栏，绝不盲打误触
 * - 纯体力牌与【异能】/【信任】库存抵扣牌共用同一套轻快确认流
 */
export const InlinePlayBar: React.FC<{
  player: PlayerState
  card: CardDef
  config: BalanceConfig
  onConfirmPlay: (plan: PaymentPlan) => void
  onCancel: () => void
}> = ({ player, card, config, onConfirmPlay, onCancel }) => {
  const effectiveCost = getEffectiveCardCost(player, card)
  const { maxStamina, maxPsy, maxTrust } = getMaxSpendableForCard(player, card)
  const psyRate = getPsyConversionRate(player, config)
  const trustRate = getTrustConversionRate(player, config)

  const canUsePsy = card.tags.includes('psy') && maxPsy > 0
  const canUseTrust = card.tags.includes('trust') && maxTrust > 0

  const [plan, setPlan] = useState<PaymentPlan>(() =>
    buildDefaultPaymentPlan(player, card, config)
  )

  useEffect(() => {
    setPlan(buildDefaultPaymentPlan(player, card, config))
  }, [card.id, effectiveCost, maxStamina, maxPsy, maxTrust, psyRate, trustRate])

  const recomputeWithSubs = (nextPsy: number, nextTrust: number): PaymentPlan => {
    const clampedPsy = Math.max(0, Math.min(maxPsy, nextPsy))
    const clampedTrust = Math.max(0, Math.min(maxTrust, nextTrust))
    const subValue = clampedPsy * psyRate + clampedTrust * trustRate
    const neededStamina = Math.min(maxStamina, Math.max(0, effectiveCost - subValue))
    return {
      stamina: neededStamina,
      psy: clampedPsy,
      trust: clampedTrust
    }
  }

  const adjustSub = (field: 'psy' | 'trust', delta: number) => {
    setPlan((prev) =>
      field === 'psy'
        ? recomputeWithSubs(prev.psy + delta, prev.trust)
        : recomputeWithSubs(prev.psy, prev.trust + delta)
    )
  }

  const setMaxSub = (field: 'psy' | 'trust') => {
    setPlan((prev) => {
      if (field === 'psy') {
        const otherCover = prev.trust * trustRate
        const rem = Math.max(0, effectiveCost - otherCover)
        const target = Math.min(maxPsy, Math.ceil(rem / psyRate))
        return recomputeWithSubs(target, prev.trust)
      }
      const otherCover = prev.psy * psyRate
      const rem = Math.max(0, effectiveCost - otherCover)
      const target = Math.min(maxTrust, Math.ceil(rem / trustRate))
      return recomputeWithSubs(prev.psy, target)
    })
  }

  const check = validatePaymentPlan(player, card, plan, config)
  const extraSanity = card.immediateEffect?.sanitySpend ?? 0
  const extraBond = card.immediateEffect?.bondLose ?? 0
  const extraResSpend = card.immediateEffect?.resourcesSpend

  return (
    <div className={`wh-inline-play-bar wh-ipb-${card.type}`}>
      <div className="wh-ipb-card-info">
        <span className={`wh-ipb-badge wh-ipb-badge-${card.type}`}>
          {card.name}
        </span>
        {card.tags.map((t, i) => (
          <TagMedallion key={`${t}-${i}`} tag={t} size={17} />
        ))}
        <span className="wh-ipb-cost-chip">
          <ResourceIcon
            type="stamina"
            size={23}
            value={effectiveCost}
            discounted={effectiveCost < card.cost}
          />
        </span>
        {extraSanity > 0 && (
          <span className="wh-fx-token wh-fx-neg">
            <ResourceIcon type="sanity" size={16} />
            <b>-{extraSanity}</b>
          </span>
        )}
        {extraBond > 0 && (
          <span className="wh-fx-token wh-fx-neg">
            <ResourceIcon type="bond" size={16} />
            <b>-{extraBond}</b>
          </span>
        )}
        {extraResSpend &&
          (Object.keys(extraResSpend) as ResourceKey[]).map((rk) => {
            const v = extraResSpend[rk]
            if (!v) return null
            return (
              <span key={rk} className="wh-fx-token wh-fx-neg">
                <ResourceIcon type={rk} size={16} />
                <span>{RES_LABELS[rk]}</span>
                <b>-{v}</b>
              </span>
            )
          })}
      </div>

      <div className="wh-ipb-payments">
        {canUsePsy && (
          <div className="wh-ipb-unit">
            <div className="wh-icon-with-rate">
              <ResourceIcon type="psy" size={19} />
              <span className="wh-rate-badge">{psyRate}</span>
            </div>
            <span className="wh-ipb-unit-lbl">异能</span>
            <button
              type="button"
              className="wh-btn wh-btn-xs"
              disabled={plan.psy <= 0}
              onClick={() => adjustSub('psy', -1)}
            >
              -
            </button>
            <b className="wh-ipb-count">
              {plan.psy}/{maxPsy}
            </b>
            <button
              type="button"
              className="wh-btn wh-btn-xs"
              disabled={plan.psy >= maxPsy}
              onClick={() => adjustSub('psy', 1)}
            >
              +
            </button>
            <button
              type="button"
              className="wh-btn wh-btn-xs wh-btn-outline"
              onClick={() => setMaxSub('psy')}
            >
              最大
            </button>
          </div>
        )}

        {canUseTrust && (
          <div className="wh-ipb-unit">
            <div className="wh-icon-with-rate">
              <ResourceIcon type="trust" size={19} />
              <span className="wh-rate-badge">{trustRate}</span>
            </div>
            <span className="wh-ipb-unit-lbl">信任度</span>
            <button
              type="button"
              className="wh-btn wh-btn-xs"
              disabled={plan.trust <= 0}
              onClick={() => adjustSub('trust', -1)}
            >
              -
            </button>
            <b className="wh-ipb-count">
              {plan.trust}/{maxTrust}
            </b>
            <button
              type="button"
              className="wh-btn wh-btn-xs"
              disabled={plan.trust >= maxTrust}
              onClick={() => adjustSub('trust', 1)}
            >
              +
            </button>
            <button
              type="button"
              className="wh-btn wh-btn-xs wh-btn-outline"
              onClick={() => setMaxSub('trust')}
            >
              最大
            </button>
          </div>
        )}

        <div className="wh-ipb-stamina-final">
          {plan.psy > 0 && (
            <span className="wh-fx-token wh-fx-purple">
              <b>-{plan.psy}</b>
              <ResourceIcon type="psy" size={16} />
            </span>
          )}
          {plan.trust > 0 && (
            <span className="wh-fx-token wh-fx-cyan">
              <b>-{plan.trust}</b>
              <ResourceIcon type="trust" size={16} />
            </span>
          )}
          <ResourceIcon
            type="stamina"
            size={25}
            value={plan.stamina > 0 ? `-${plan.stamina}` : 0}
          />
        </div>
      </div>

      <div className="wh-ipb-actions">
        <button
          type="button"
          className="wh-btn wh-btn-primary"
          disabled={!check.ok}
          onClick={() => onConfirmPlay(plan)}
        >
          打出
        </button>
        <button type="button" className="wh-btn wh-btn-outline" onClick={onCancel}>
          取消
        </button>
      </div>
    </div>
  )
}
