import { CARD_MAP, ROLE_MAP, TALENT_MAP } from '../data/cards'
import {
  AutonomyPanelDef,
  BalanceConfig,
  CardDef,
  CardTag,
  PassiveSpec,
  PaymentPlan,
  PlayerState,
  ResourceKey,
  RoleDef,
  StandardActionKey
} from '../types/game'

export const ALL_CARD_TAGS: CardTag[] = [
  'psy',
  'trust',
  'clue',
  'scheme',
  'freedom',
  'sanity',
  'truth',
  'bond',
  'outside',
  'place',
  'item',
  'event'
]

export function getPlayerRoles(player: PlayerState): RoleDef[] {
  const ids =
    player.roleIds && player.roleIds.length > 0
      ? player.roleIds
      : player.roleId
        ? [player.roleId]
        : []
  return ids.map((id) => ROLE_MAP[id]).filter((r): r is RoleDef => Boolean(r))
}

export function getPlayerPassiveEntries(
  player: PlayerState
): { passive: PassiveSpec, sourceCardId?: string }[] {
  const entries: { passive: PassiveSpec, sourceCardId?: string }[] = []
  for (const r of getPlayerRoles(player)) {
    if (r.passive) {
      entries.push({ passive: r.passive })
    }
  }
  for (const cid of player.inPlayBlues) {
    const p = CARD_MAP[cid]?.passive
    if (p) {
      entries.push({ passive: p, sourceCardId: cid })
    }
  }
  return entries
}

export function countPlayerInPlayTags(player: PlayerState): Record<CardTag, number> {
  const counts: Record<CardTag, number> = {
    psy: 0,
    trust: 0,
    clue: 0,
    scheme: 0,
    freedom: 0,
    sanity: 0,
    truth: 0,
    bond: 0,
    outside: 0,
    place: 0,
    item: 0,
    event: 0
  }

  for (const role of getPlayerRoles(player)) {
    for (const tag of role.tags) {
      counts[tag] += 1
    }
  }

  for (const tid of player.talentIds) {
    const talent = TALENT_MAP[tid]
    if (talent) {
      for (const tag of talent.tags) {
        counts[tag] += 1
      }
    }
  }

  for (const cid of player.inPlayGreens) {
    const card = CARD_MAP[cid]
    if (card) {
      for (const tag of card.tags) {
        counts[tag] += 1
      }
    }
  }

  for (const cid of player.inPlayBlues) {
    const card = CARD_MAP[cid]
    if (card) {
      for (const tag of card.tags) {
        counts[tag] += 1
      }
    }
  }

  for (const tag of player.bonusTags) {
    counts[tag] += 1
  }

  // 注意：settledEvents（已打出的红牌事件）绝不计入在场常驻标志数
  return counts
}

export function countTaglessInPlayCards(player: PlayerState): number {
  let total = 0
  for (const cid of [...player.inPlayGreens, ...player.inPlayBlues]) {
    const card = CARD_MAP[cid]
    if (card && card.tags.length === 0) {
      total += 1
    }
  }
  return total
}

export function getPsyConversionRate(player: PlayerState, config: BalanceConfig): number {
  let bonus = 0
  for (const { passive } of getPlayerPassiveEntries(player)) {
    if (passive.psyRateBonus) {
      bonus += passive.psyRateBonus
    }
  }
  return config.basePsyRate + bonus
}

export function getTrustConversionRate(player: PlayerState, config: BalanceConfig): number {
  let bonus = 0
  for (const { passive } of getPlayerPassiveEntries(player)) {
    if (passive.trustRateBonus) {
      bonus += passive.trustRateBonus
    }
  }
  return config.baseTrustRate + bonus
}

export function getEffectiveCardCost(player: PlayerState, card: CardDef): number {
  let discount = 0
  for (const { passive } of getPlayerPassiveEntries(player)) {
    if (passive.globalCardDiscount) {
      discount += passive.globalCardDiscount
    }
    if (passive.tagDiscounts) {
      for (const tag of card.tags) {
        const td = passive.tagDiscounts[tag]
        if (td) discount += td
      }
    }
    if (passive.anyTagDiscounts) {
      for (const rule of passive.anyTagDiscounts) {
        if (card.tags.some((t) => rule.tags.includes(t))) {
          discount += rule.amount
        }
      }
    }
  }

  return Math.max(0, card.cost - discount)
}

export function getStandardActionCost(
  player: PlayerState,
  actionKey: StandardActionKey,
  config: BalanceConfig
): number {
  const sa = config.standardActions
  let base = 0
  if (actionKey === 'act_cute') base = sa.actCuteStaminaCost
  else if (actionKey === 'meditate') base = sa.meditateStaminaCost
  else if (actionKey === 'cooperate_exp') base = sa.cooperateStaminaCost
  else if (actionKey === 'scout_route') base = sa.scoutRouteStaminaCost
  else if (actionKey === 'sabotage') base = sa.sabotageStaminaCost

  let discount = 0
  for (const { passive } of getPlayerPassiveEntries(player)) {
    const d = passive.standardActionDiscounts?.[actionKey]
    if (d) discount += d
  }
  return Math.max(0, base - discount)
}

export function getBuildRelationTrustCost(
  player: PlayerState,
  config: BalanceConfig,
  panelDef?: AutonomyPanelDef
): number {
  const base = panelDef?.relationCost ?? config.buildRelationTrustCost
  let discount = 0
  for (const { passive } of getPlayerPassiveEntries(player)) {
    if (passive.buildRelationTrustDiscount) {
      discount += passive.buildRelationTrustDiscount
    }
  }
  return Math.max(0, base - discount)
}

export function getTalkTrustCost(
  player: PlayerState,
  config: BalanceConfig
): number {
  void player
  // 熟识后改用信任度交谈硬性固定消耗 3 点信任度，不可减免至低于 3 点
  return config.talkTrustCost
}

export function getAutonomyCursorBonus(player: PlayerState): number {
  let bonus = 0
  for (const { passive } of getPlayerPassiveEntries(player)) {
    if (passive.autonomyCursorBonus) {
      bonus += passive.autonomyCursorBonus
    }
  }
  return bonus
}

export function getReservedResources(card: CardDef): Record<ResourceKey, number> {
  const reserve: Record<ResourceKey, number> = {
    stamina: 0,
    psy: 0,
    trust: 0,
    opp: 0,
    clue: 0,
    hazard: 0
  }
  const spend = card.immediateEffect?.resourcesSpend
  if (spend) {
    for (const key of Object.keys(spend) as ResourceKey[]) {
      reserve[key] += spend[key] ?? 0
    }
  }
  return reserve
}

export function getMaxSpendableForCard(
  player: PlayerState,
  card: CardDef
): {
  canMeetReserve: boolean
  maxStamina: number
  maxPsy: number
  maxTrust: number
} {
  const reserve = getReservedResources(card)
  for (const key of Object.keys(reserve) as ResourceKey[]) {
    if (player.resources[key] < reserve[key]) {
      return { canMeetReserve: false, maxStamina: 0, maxPsy: 0, maxTrust: 0 }
    }
  }

  const canUsePsy = card.tags.includes('psy')
  const canUseTrust = card.tags.includes('trust')

  return {
    canMeetReserve: true,
    maxStamina: player.resources.stamina - reserve.stamina,
    maxPsy: canUsePsy ? player.resources.psy - reserve.psy : 0,
    maxTrust: canUseTrust ? player.resources.trust - reserve.trust : 0
  }
}

export function canAffordCard(
  player: PlayerState,
  card: CardDef,
  config: BalanceConfig
): boolean {
  const sanitySpend = card.immediateEffect?.sanitySpend ?? 0
  if (player.sanity < sanitySpend) {
    return false
  }

  const { canMeetReserve, maxStamina, maxPsy, maxTrust } = getMaxSpendableForCard(
    player,
    card
  )
  if (!canMeetReserve) {
    return false
  }

  const effectiveCost = getEffectiveCardCost(player, card)
  const psyRate = getPsyConversionRate(player, config)
  const trustRate = getTrustConversionRate(player, config)

  const totalPurchasingPower =
    maxStamina + maxPsy * psyRate + maxTrust * trustRate
  return totalPurchasingPower >= effectiveCost
}

export function buildDefaultPaymentPlan(
  player: PlayerState,
  card: CardDef,
  config: BalanceConfig
): PaymentPlan {
  const effectiveCost = getEffectiveCardCost(player, card)
  const { maxStamina, maxPsy, maxTrust } = getMaxSpendableForCard(player, card)
  const psyRate = getPsyConversionRate(player, config)
  const trustRate = getTrustConversionRate(player, config)

  if (effectiveCost === 0) {
    return { stamina: 0, psy: 0, trust: 0 }
  }

  // 默认优先用异能抵扣，其次保留信任度，不足再用信任度，剩余用体力补齐
  let remaining = effectiveCost
  const psyUsed = Math.min(maxPsy, Math.floor(remaining / psyRate))
  remaining -= psyUsed * psyRate

  let trustUsed = 0
  if (remaining > maxStamina && maxTrust > 0) {
    const deficit = remaining - maxStamina
    trustUsed = Math.min(maxTrust, Math.ceil(deficit / trustRate))
    remaining = Math.max(0, remaining - trustUsed * trustRate)
  }

  let finalPsy = psyUsed
  if (remaining > maxStamina && finalPsy < maxPsy) {
    const deficit = remaining - maxStamina
    const extraPsy = Math.min(maxPsy - finalPsy, Math.ceil(deficit / psyRate))
    finalPsy += extraPsy
    remaining = Math.max(0, remaining - extraPsy * psyRate)
  }

  const staminaUsed = Math.min(maxStamina, remaining)
  return {
    stamina: staminaUsed,
    psy: finalPsy,
    trust: trustUsed
  }
}

export function validatePaymentPlan(
  player: PlayerState,
  card: CardDef,
  plan: PaymentPlan,
  config: BalanceConfig
): { ok: boolean, reason?: string } {
  if (plan.stamina < 0 || plan.psy < 0 || plan.trust < 0) {
    return { ok: false, reason: '支付数量不能为负数' }
  }
  if (!Number.isInteger(plan.stamina) || !Number.isInteger(plan.psy) || !Number.isInteger(plan.trust)) {
    return { ok: false, reason: '支付数量必须为整数' }
  }

  const { canMeetReserve, maxStamina, maxPsy, maxTrust } = getMaxSpendableForCard(
    player,
    card
  )
  if (!canMeetReserve) {
    return { ok: false, reason: '卡牌效果所需消耗的资源不足' }
  }
  if (plan.psy > 0 && !card.tags.includes('psy')) {
    return { ok: false, reason: '该卡牌不带异能标志，不可用异能抵扣' }
  }
  if (plan.trust > 0 && !card.tags.includes('trust')) {
    return { ok: false, reason: '该卡牌不带信任标志，不可用信任度抵扣' }
  }
  if (plan.stamina > maxStamina || plan.psy > maxPsy || plan.trust > maxTrust) {
    return { ok: false, reason: '所选支付资源超出可用库存上限' }
  }

  const effectiveCost = getEffectiveCardCost(player, card)
  const psyRate = getPsyConversionRate(player, config)
  const trustRate = getTrustConversionRate(player, config)
  const covered = plan.stamina + plan.psy * psyRate + plan.trust * trustRate

  if (covered < effectiveCost) {
    return { ok: false, reason: '支付总额不足以抵扣卡牌费用' }
  }

  return { ok: true }
}
