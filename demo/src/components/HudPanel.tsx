import React from 'react'
import './setup-guide.css'
import { CARD_MAP, TALENT_MAP } from '../data/cards'
import { canActivateRoleAction } from '../engine/gameEngine'
import {
  countPlayerInPlayTags,
  countTaglessInPlayCards,
  getPlayerRoles,
  getPsyConversionRate,
  getTrustConversionRate
} from '../engine/payment'
import {
  AttributeKey,
  BalanceConfig,
  CardTag,
  GameState,
  PlayerState,
  ResourceKey
} from '../types/game'
import { describePassiveText, describeSingleEffectText } from './cardDescriptions'
import {
  EffectIconsStrip,
  ProductionBox,
  RES_LABELS,
  ResourceIcon,
  TAG_LABELS,
  TagMedallion,
  TreeEmblem
} from './Icons'

const GROUP_1: CardTag[] = ['psy', 'trust']
const GROUP_2: CardTag[] = ['clue', 'scheme', 'freedom']
const GROUP_3: CardTag[] = ['sanity', 'truth', 'bond']
const GROUP_4: CardTag[] = ['outside', 'place', 'item']

const SIX_DOORS: {
  attr: AttributeKey
  res: ResourceKey
  hasRateBadge?: 'psy' | 'trust'
}[] = [
  { attr: 'physique', res: 'stamina' },
  { attr: 'compute', res: 'psy', hasRateBadge: 'psy' },
  { attr: 'charm', res: 'trust', hasRateBadge: 'trust' },
  { attr: 'freedom', res: 'opp' },
  { attr: 'perception', res: 'clue' },
  { attr: 'scheme', res: 'hazard' }
]

export const HudPanel: React.FC<{
  state: GameState
  viewingPlayer: PlayerState
  viewingIndex: number
  currentKarma: number
  canActNow: boolean
  config: BalanceConfig
  isSetupPreview?: boolean
  hidePlayerSwitcher?: boolean
  onSelectViewingPlayer?: (idx: number) => void
  onActivateRole?: (roleId: string) => void
  onOpenCardViewer?: () => void
}> = ({
  state,
  viewingPlayer,
  viewingIndex,
  currentKarma,
  canActNow,
  config,
  isSetupPreview = false,
  hidePlayerSwitcher = false,
  onSelectViewingPlayer,
  onActivateRole,
  onOpenCardViewer
}) => {
  const viewingRoles = getPlayerRoles(viewingPlayer)
  const inPlayTags = countPlayerInPlayTags(viewingPlayer)
  const taglessCount = countTaglessInPlayCards(viewingPlayer)
  const psyRate = getPsyConversionRate(viewingPlayer, config)
  const trustRate = getTrustConversionRate(viewingPlayer, config)

  const isFirstPlayer = state.firstPlayerIndex === viewingIndex
  const hasSelectedRole = viewingRoles.length > 0
  const isMad = !isSetupPreview && viewingPlayer.sanity <= 0

  let globalDiscount = 0
  const tagDiscountMap: Partial<Record<CardTag, number>> = {}
  const activePassives = [
    ...viewingRoles.map((r) => r.passive),
    ...viewingPlayer.inPlayBlues.map((cid) => CARD_MAP[cid]?.passive)
  ]
  for (const p of activePassives) {
    if (!p) continue
    if (p.globalCardDiscount) globalDiscount += p.globalCardDiscount
    if (p.tagDiscounts) {
      for (const t of Object.keys(p.tagDiscounts) as CardTag[]) {
        const amt = p.tagDiscounts[t]
        if (amt) tagDiscountMap[t] = (tagDiscountMap[t] ?? 0) + amt
      }
    }
    if (p.anyTagDiscounts) {
      for (const rule of p.anyTagDiscounts) {
        for (const t of rule.tags) {
          tagDiscountMap[t] = (tagDiscountMap[t] ?? 0) + rule.amount
        }
      }
    }
  }

  const readyBlueActionsCount = isSetupPreview
    ? 0
    : viewingPlayer.inPlayBlues.filter((cid) => {
        const c = CARD_MAP[cid]
        return Boolean(c?.blueAction) && !viewingPlayer.activatedBluesToday.includes(cid)
      }).length

  const renderTagCounter = (t: CardTag) => {
    const disc = tagDiscountMap[t] ?? 0
    const count = inPlayTags[t]
    return (
      <span
        key={t}
        className={`wh-tag-counter ${count || disc ? '' : 'wh-tag-zero'}`}
        title={
          disc > 0
            ? `${TAG_LABELS[t]}标志 ${count} 枚，打${TAG_LABELS[t]}牌少花 ${disc} 体力`
            : `${TAG_LABELS[t]}标志 ${count} 枚`
        }
      >
        <TagMedallion tag={t} size={20} showTitle={false} />
        <span className="wh-tag-native-name">{TAG_LABELS[t]}</span>
        <b>{count}</b>
        {disc > 0 && <span className="wh-tag-discount-pill">-{disc}</span>}
      </span>
    )
  }

  const renderFiveSegments = (
    val: number,
    max: number,
    activeColor: string,
    bgColor: string
  ) => {
    const lit = Math.ceil((Math.max(0, val) / max) * 5)
    return (
      <div className="wh-seg-bar">
        {[0, 1, 2, 3, 4].map((i) => (
          <span
            key={i}
            className="wh-seg-cell"
            style={{ backgroundColor: i < lit ? activeColor : bgColor }}
          />
        ))}
      </div>
    )
  }

  const placeholderRoleSlots = state.dualRoleMode ? ['角色 I', '角色 II'] : ['角色']
  const talentSlotCount = Math.max(config.setupPickTalentsCount, viewingPlayer.talentIds.length)

  return (
    <div className="wh-hud-wrapper">
      {/* 严格对齐 .assets/white_house_hud.svg：所有角色与天赋均在顶部唯一页签栏展示，面板内部绝不再嵌套第二块角色条 */}
      <div className="wh-hud-tabs">
        {state.players.length > 1 && !hidePlayerSwitcher && onSelectViewingPlayer && (
          <div className="wh-hud-player-switch">
            {state.players.map((p, idx) => {
              const active = idx === viewingIndex
              return (
                <button
                  key={p.id}
                  type="button"
                  className={`wh-hud-p-btn ${active ? 'active' : ''} wh-pbtn-${p.color}`}
                  onClick={() => onSelectViewingPlayer(idx)}
                >
                  <span>{p.name}</span>
                  {state.activePlayerIndex === idx && state.phase === 'day_action' && (
                    <span className="wh-turn-dot" />
                  )}
                </button>
              )
            })}
          </div>
        )}

        {hasSelectedRole
          ? viewingRoles.map((role) => {
              const usedToday = viewingPlayer.activatedRolesToday.includes(role.id)
              const canUse =
                !isSetupPreview &&
                canActNow &&
                canActivateRoleAction(state, viewingPlayer, role.id)
              const roleRules = [
                role.passive ? describePassiveText(role.passive, undefined, true) : '',
                role.activeAction
                  ? describeSingleEffectText(role.activeAction, { isAction: true })
                  : ''
              ]
                .filter(Boolean)
                .join(' / ')
              const roleTip = [role.name, roleRules, role.quote].filter(Boolean).join('\n')
              return (
                <div
                  key={role.id}
                  className={`wh-hud-role-tab active wh-tab-${viewingPlayer.color}`}
                  title={roleTip}
                >
                  <TreeEmblem size={14} />
                  <span className="wh-hud-role-name">{role.name}</span>
                  {role.tags.map((t, i) => (
                    <TagMedallion key={`${t}-${i}`} tag={t} size={16} />
                  ))}
                  {(role.passive || role.activeAction) && (
                    <EffectIconsStrip
                      passive={role.passive}
                      blueAction={role.activeAction}
                      compact={true}
                    />
                  )}
                  {!isSetupPreview && role.activeAction && onActivateRole && (
                    <button
                      type="button"
                      className="wh-btn wh-btn-xs wh-btn-blue wh-role-act-btn"
                      disabled={!canUse || usedToday}
                      onClick={() => onActivateRole(role.id)}
                    >
                      {usedToday ? '已用' : '发动'}
                    </button>
                  )}
                </div>
              )
            })
          : placeholderRoleSlots.map((slotLbl) => (
              <div
                key={slotLbl}
                className={`wh-hud-role-tab active wh-hud-role-empty wh-tab-${viewingPlayer.color}`}
              >
                <TreeEmblem size={14} />
                <span>{slotLbl}</span>
              </div>
            ))}

        {Array.from({ length: talentSlotCount }).map((_, idx) => {
          const tid = viewingPlayer.talentIds[idx]
          const t = tid ? TALENT_MAP[tid] : undefined
          const tTip = t
            ? [t.name, describeSingleEffectText(t.effect), t.quote]
                .filter(Boolean)
                .join('\n')
            : undefined
          return (
            <div
              key={tid ?? `empty-talent-${idx}`}
              className={`wh-hud-talent-tab ${t ? '' : 'wh-hud-talent-empty'}`}
              title={tTip}
            >
              <span>{t ? t.name : `天赋 ${idx === 0 ? 'I' : 'II'}`}</span>
              {t?.tags.map((tg, ti) => (
                <TagMedallion key={`${tg}-${ti}`} tag={tg} size={14} />
              ))}
            </div>
          )
        })}

        {isSetupPreview && (
          <span className="wh-hud-preview-hint">
            开局面板实时预览 · 随下方选择自动计算
          </span>
        )}
      </div>

      {/* 唯一一块干净的个人状态与资源面板 */}
      <div className="wh-hud-panel">
        <div className="wh-hud-row1">
          <div className="wh-hud-tile wh-tile-day">
            <div className="wh-tile-hdr">
              {isSetupPreview ? '开局准备' : `第 ${state.day} 天`}
            </div>
            <div className="wh-day-status">
              {isFirstPlayer ? (
                <ResourceIcon type="firstPlayer" size={15} />
              ) : (
                <span className="wh-first-dot wh-dot-second" />
              )}
              <span>{isFirstPlayer ? '先手' : '后手'}</span>
            </div>
          </div>

          <div className="wh-hud-tile wh-tile-exp">
            <div className="wh-tile-hdr wh-hdr-exp">
              <ResourceIcon type="expValue" size={14} />
              <span>实验价值</span>
            </div>
            <div className="wh-tile-big-num">{viewingPlayer.expValue}</div>
          </div>

          <div className={`wh-hud-tile wh-tile-san ${isMad ? 'wh-tile-mad' : ''}`}>
            <div className="wh-tile-hdr wh-hdr-teal">
              <ResourceIcon type="sanity" size={14} />
              <span>理智</span>
            </div>
            <div className="wh-tile-mid-num">
              {isSetupPreview && !hasSelectedRole ? '--' : viewingPlayer.sanity}/
              {config.maxSanity}
            </div>
            {renderFiveSegments(
              isSetupPreview && !hasSelectedRole ? 0 : viewingPlayer.sanity,
              config.maxSanity,
              '#14b8a6',
              '#99f6e4'
            )}
          </div>

          <div className="wh-hud-tile wh-tile-bond">
            <div className="wh-tile-hdr wh-hdr-pink">
              <ResourceIcon type="bond" size={14} />
              <span>羁绊</span>
            </div>
            <div className="wh-tile-mid-num">
              {viewingPlayer.bond}/{config.maxBond}
            </div>
            {renderFiveSegments(
              viewingPlayer.bond,
              config.maxBond,
              '#ec4899',
              '#fbcfe8'
            )}
          </div>

          {[SIX_DOORS.slice(0, 3), SIX_DOORS.slice(3)].map((group, gi) => (
            <div key={gi} className="wh-door-group">
              {group.map((door) => {
                const attrVal = viewingPlayer.attributes[door.attr]
                const stockVal = viewingPlayer.resources[door.res]
                const rate =
                  door.hasRateBadge === 'psy'
                    ? psyRate
                    : door.hasRateBadge === 'trust'
                       ? trustRate
                       : null

                return (
                  <div key={door.attr} className="wh-hud-tile wh-tile-door">
                    <div className="wh-door-prod-hdr">
                      <ProductionBox
                        attr={door.attr}
                        amount={attrVal}
                        showLabel={true}
                        iconSize={13}
                        mini={true}
                      />
                    </div>
                    <div className="wh-door-stock-row">
                      <div className="wh-icon-with-rate">
                        <ResourceIcon type={door.res} size={22} />
                        {rate !== null && (
                          <span className="wh-rate-octagon">
                            <ResourceIcon type="stamina" size={15} value={rate} />
                          </span>
                        )}
                      </div>
                      <span
                        className={`wh-door-stock ${stockVal < 0 ? 'wh-text-danger' : ''}`}
                      >
                        {stockVal}
                      </span>
                    </div>
                    <div className="wh-door-label">{RES_LABELS[door.res]}</div>
                  </div>
                )
              })}
            </div>
          ))}

          <div className="wh-hud-summary">
            <div className="wh-sum-row">
              <div className="wh-sum-box">
                <ResourceIcon type="karma" size={18} />
                <div>
                  <div className="wh-sum-lbl">因果力</div>
                  <div className="wh-sum-val">{currentKarma}</div>
                </div>
              </div>
              <div
                className="wh-sum-box"
                title={
                  globalDiscount > 0
                    ? `当前手牌 ${viewingPlayer.hand.length} 张，打所有牌少花 ${globalDiscount} 体力`
                    : undefined
                }
              >
                <ResourceIcon type="card" size={17} />
                <div>
                  <div className="wh-sum-lbl">手牌</div>
                  <div className="wh-sum-val">
                    {viewingPlayer.hand.length}
                    {globalDiscount > 0 && (
                      <span className="wh-tag-discount-pill wh-ml-3">
                        -{globalDiscount}
                      </span>
                    )}
                  </div>
                </div>
              </div>
            </div>
            <div className="wh-sum-row">
              <div className="wh-sum-played">
                <span
                  className="wh-mini-card wh-mc-green"
                  title={`已打出即时行动绿牌 ${viewingPlayer.inPlayGreens.length} 张`}
                >
                  {viewingPlayer.inPlayGreens.length}
                </span>
                <span
                  className="wh-mini-card wh-mc-blue"
                  title={
                    readyBlueActionsCount > 0
                      ? `在场常驻蓝牌 ${viewingPlayer.inPlayBlues.length} 张，其中 ${readyBlueActionsCount} 张今日可激活主动行动`
                      : `在场常驻蓝牌 ${viewingPlayer.inPlayBlues.length} 张`
                  }
                >
                  {viewingPlayer.inPlayBlues.length}
                  {readyBlueActionsCount > 0 && <i className="wh-blue-ready-dot" />}
                </span>
                <span
                  className="wh-mini-card wh-mc-red"
                  title={`已结算事件红牌 ${viewingPlayer.settledEvents.length} 张`}
                >
                  {viewingPlayer.settledEvents.length}
                </span>
              </div>
              {onOpenCardViewer && (
                <button
                  type="button"
                  className="wh-look-cards-btn"
                  onClick={onOpenCardViewer}
                >
                  看牌
                </button>
              )}
            </div>
          </div>
        </div>

        {/* 底部 12 类标志栏：圆章 + 极简两字原生名 + 数量 */}
        <div className="wh-hud-tagbar">
          <span className="wh-tagbar-title">标志</span>
          <span className="wh-tagbar-sep" />

          <div className="wh-tag-group">
            {GROUP_1.map((t) => renderTagCounter(t))}
          </div>
          <span className="wh-tag-dot" />

          <div className="wh-tag-group">
            {GROUP_2.map((t) => renderTagCounter(t))}
          </div>
          <span className="wh-tag-dot" />

          <div className="wh-tag-group">
            {GROUP_3.map((t) => renderTagCounter(t))}
          </div>
          <span className="wh-tag-dot" />

          <div className="wh-tag-group">
            {GROUP_4.map((t) => renderTagCounter(t))}
          </div>

          <span className="wh-tagbar-hard-sep" />

          <div className="wh-tag-group">
            <span
              className={`wh-tag-counter wh-event-counter ${viewingPlayer.settledEvents.length ? '' : 'wh-tag-zero'}`}
            >
              <TagMedallion tag="event" size={20} />
              <span className="wh-tag-native-name">事件</span>
              <b>{viewingPlayer.settledEvents.length}</b>
            </span>
            <span
              className={`wh-tag-counter wh-none-counter ${taglessCount ? '' : 'wh-tag-zero'}`}
            >
              <TagMedallion tag="none" size={20} />
              <span className="wh-tag-native-name">无标</span>
              <b>{taglessCount}</b>
            </span>
          </div>
        </div>
      </div>
    </div>
  )
}
