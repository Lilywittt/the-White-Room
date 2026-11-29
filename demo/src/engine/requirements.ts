import {
  AttributeKey,
  BalanceConfig,
  CardDef,
  GameState,
  PlayerState
} from '../types/game'
import { canAffordCard, countPlayerInPlayTags } from './payment'

export function checkCardRequirements(
  state: GameState,
  player: PlayerState,
  card: CardDef,
  config: BalanceConfig
): { ok: boolean, reason?: string } {
  const req = card.requirements
  const inPlayTags = countPlayerInPlayTags(player)

  if (req) {
    if (req.minTruth !== undefined && inPlayTags.truth < req.minTruth) {
      return { ok: false, reason: `需要至少 ${req.minTruth} 个真相标志` }
    }
    if (req.minTag !== undefined && inPlayTags[req.minTag.tag] < req.minTag.count) {
      return { ok: false, reason: '标志数量未满足条件' }
    }
    if (req.minSanity !== undefined && player.sanity < req.minSanity) {
      return { ok: false, reason: `需要理智不低于 ${req.minSanity}` }
    }
    if (req.minChaos !== undefined && state.tracks.chaos < req.minChaos) {
      return { ok: false, reason: `需要全局混乱达到 ${req.minChaos}` }
    }
    if (req.maxChaos !== undefined && state.tracks.chaos > req.maxChaos) {
      return { ok: false, reason: `需要全局混乱不超过 ${req.maxChaos}` }
    }
    if (req.minAuthority !== undefined && state.tracks.authority < req.minAuthority) {
      return { ok: false, reason: `需要全局权限达到 ${req.minAuthority}` }
    }
    if (req.minRoute !== undefined && state.tracks.route < req.minRoute) {
      return { ok: false, reason: `需要全局路线达到 ${req.minRoute}` }
    }
    if (req.minBond !== undefined && player.bond < req.minBond) {
      return { ok: false, reason: `需要羁绊不低于 ${req.minBond}` }
    }
    if (
      req.minResource !== undefined &&
      player.resources[req.minResource.resource] < req.minResource.count
    ) {
      return { ok: false, reason: '对应即时资源数量未达门槛' }
    }
    if (req.minPersonRelations !== undefined) {
      const personSeats = config.autonomyPanels.filter(
        (p) =>
          p.category === 'person' &&
          state.autonomyPanels[p.id]?.seats.includes(player.id)
      ).length
      if (personSeats < req.minPersonRelations) {
        return { ok: false, reason: '需要先与话事人建立关系' }
      }
    }
    if (req.familiarWithPanelOrMinTag !== undefined) {
      const { panelId, tag, count } = req.familiarWithPanelOrMinTag
      const hasFamiliar = Boolean(
        state.autonomyPanels[panelId]?.seats.includes(player.id)
      )
      if (!hasFamiliar && inPlayTags[tag] < count) {
        return { ok: false, reason: '需要熟悉指定地点或满足标志数量' }
      }
    }
  }

  // 校验属性扣减下限：仅【体质】允许降为负数（不低于 minPhysique），其余五门不可低于 0
  const attrChanges = card.immediateEffect?.attributes
  if (attrChanges) {
    for (const key of Object.keys(attrChanges) as AttributeKey[]) {
      const delta = attrChanges[key] ?? 0
      const nextVal = player.attributes[key] + delta
      const minAllowed = key === 'physique' ? config.minPhysique : 0
      if (nextVal < minAllowed) {
        return { ok: false, reason: '对应人物属性不足以扣减' }
      }
    }
  }

  return { ok: true }
}

export function canPlayCard(
  state: GameState,
  player: PlayerState,
  card: CardDef,
  config: BalanceConfig,
  hasValidMapNodeIfRequired: boolean
): { ok: boolean, reason?: string } {
  if (player.sanity <= 0) {
    return { ok: false, reason: '理智归零处于疯狂状态，仅可执行标准行动' }
  }

  const reqResult = checkCardRequirements(state, player, card, config)
  if (!reqResult.ok) {
    return reqResult
  }

  if (!canAffordCard(player, card, config)) {
    return { ok: false, reason: '可用体力、抵扣资源或理智不足' }
  }

  const needsMapNode =
    (card.immediateEffect?.lightMapNodes ?? 0) > 0 ||
    (card.immediateEffect?.lightOuterMapNodes ?? 0) > 0
  if (needsMapNode && !hasValidMapNodeIfRequired) {
    return { ok: false, reason: '当前没有可负担精神代价点亮的地图节点' }
  }

  return { ok: true }
}
