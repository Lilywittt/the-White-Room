import React, { useContext } from 'react'
import { CardDef, RoleDef, TalentDef } from '../types/game'
import {
  EffectIconsStrip,
  RequirementBadge,
  ResourceIcon,
  StaminaCostBadge,
  TAG_LABELS,
  TagMedallion,
  TreeEmblem
} from './Icons'

export const CardDisplayOptionsContext = React.createContext<{
  showDescription: boolean
  toggleDescription: () => void
}>({
  showDescription: true,
  toggleDescription: () => {}
})

/**
 * 牌面插画窗口的底纹：绿牌为病历坐标纸上的体征曲线，蓝牌为监护仪屏幕上的持续波形，红牌为向外扩散的警报环
 */
const CardArtMotif: React.FC<{ type: CardDef['type'] }> = ({ type }) => (
  <svg
    className="wh-card-art-motif"
    viewBox="0 0 160 62"
    preserveAspectRatio="none"
    aria-hidden="true"
  >
    {type === 'green' && (
      <g fill="none" strokeLinecap="round" strokeLinejoin="round">
        <path
          d="M0,40 H34 L40,40 L44,30 L48,46 L52,36 L56,40 H104 L110,40 L114,28 L118,48 L122,36 L126,40 H160"
          stroke="#1d8a6c"
          strokeOpacity="0.35"
          strokeWidth="1.4"
        />
        <circle cx="80" cy="31" r="25" stroke="#1d8a6c" strokeOpacity="0.16" strokeWidth="1" />
      </g>
    )}
    {type === 'blue' && (
      <g fill="none" strokeLinecap="round" strokeLinejoin="round">
        <path
          d="M0,34 H22 L28,34 L32,20 L37,46 L42,28 L46,34 H114 L120,34 L124,20 L129,46 L134,28 L138,34 H160"
          stroke="#46d6c9"
          strokeOpacity="0.55"
          strokeWidth="1.5"
        />
        <path d="M0,52 H160" stroke="#46d6c9" strokeOpacity="0.14" strokeWidth="1" />
        <path d="M0,10 H160" stroke="#46d6c9" strokeOpacity="0.1" strokeWidth="1" />
        <circle cx="80" cy="31" r="26" stroke="#46d6c9" strokeOpacity="0.18" strokeWidth="1" />
      </g>
    )}
    {type === 'red' && (
      <g fill="none">
        <circle cx="80" cy="31" r="24" stroke="#c13a50" strokeOpacity="0.32" strokeWidth="1.2" />
        <circle
          cx="80"
          cy="31"
          r="29"
          stroke="#c13a50"
          strokeOpacity="0.22"
          strokeWidth="1"
          strokeDasharray="3 3"
        />
        <path
          d="M30,31 H46 M114,31 H130 M80,0 V4 M80,58 V62"
          stroke="#c13a50"
          strokeOpacity="0.35"
          strokeWidth="1.2"
          strokeLinecap="round"
        />
      </g>
    )}
  </svg>
)

const TYPE_RIBBON: Record<CardDef['type'], string> = {
  green: '即时行动牌',
  blue: '常驻行动牌',
  red: '事件牌'
}

const EPISODE_BADGE_LABELS: Record<string, string> = {
  'Episode-01': '第一幕',
  'Episode-02': '第二幕',
  'Episode-03': '第三幕',
  'Episode-04': '第四幕',
  'Episode-05': '第五幕',
  'Episode-06': '第六幕',
  'S2-穹窿': '穹窿',
  'OLD-忘川': '忘川',
  'EX-番外': '番外',
  'DRAFT-旧稿': '旧稿'
}

export const ProjectCardView: React.FC<{
  card: CardDef
  effectiveCost?: number
  selected?: boolean
  disabled?: boolean
  tokensOnCard?: number
  blueActAvailable?: boolean
  blueUsedToday?: boolean
  redeemAvailable?: boolean
  compact?: boolean
  showMemoryQuote?: boolean
  actionLabel?: string
  onClick?: () => void
  onActivateBlue?: () => void
  onRedeemTokens?: () => void
}> = ({
  card,
  effectiveCost,
  selected = false,
  disabled = false,
  tokensOnCard,
  blueActAvailable = false,
  blueUsedToday = false,
  redeemAvailable = false,
  compact = false,
  actionLabel,
  onClick,
  onActivateBlue,
  onRedeemTokens
}) => {
  const { showDescription } = useContext(CardDisplayOptionsContext)
  const shownCost = effectiveCost !== undefined ? effectiveCost : card.cost
  const isDiscounted = shownCost < card.cost
  const artTag = card.tags.find((t) => t !== 'event') ?? card.tags[0]

  return (
    <div
      className={[
        'wh-card',
        `wh-card-${card.type}`,
        compact ? 'wh-card-compact' : '',
        selected ? 'wh-card-selected' : '',
        disabled ? 'wh-card-disabled' : '',
        onClick ? 'wh-card-clickable' : ''
      ]
        .filter(Boolean)
        .join(' ')}
      onClick={disabled ? undefined : onClick}
      title={compact ? card.memoryQuote : undefined}
    >
      <div className="wh-card-header">
        <div className="wh-card-header-left">
          <StaminaCostBadge
            cost={shownCost}
            baseCost={card.cost}
            discounted={isDiscounted}
            size={compact ? 'sm' : 'md'}
          />
          {card.requirements && <RequirementBadge req={card.requirements} />}
        </div>
        <div className="wh-card-tags">
          {card.tags.map((t, i) => (
            <TagMedallion key={`${t}-${i}`} tag={t} size={20} />
          ))}
        </div>
      </div>

      <div className="wh-card-title-row">
        <span className="wh-card-name">{card.name}</span>
        {compact && <span className="wh-card-type-label">{TYPE_RIBBON[card.type]}</span>}
      </div>

      {!compact && (
        <div className={`wh-card-art wh-art-${card.type}`}>
          <CardArtMotif type={card.type} />
          <span className="wh-card-type-label wh-card-type-ribbon">{TYPE_RIBBON[card.type]}</span>
          <span className="wh-card-art-emblem">
            {artTag ? (
              <TagMedallion tag={artTag} size={40} showTitle={false} />
            ) : (
              <TreeEmblem size={38} />
            )}
          </span>
          {card.pack === 'memory' && (
            <span className="wh-memory-badge">
              <ResourceIcon type="memory" size={13} />
              <span>
                {(card.storyEpisode && EPISODE_BADGE_LABELS[card.storyEpisode]) ??
                  card.storyEpisode ??
                  '记忆'}
              </span>
            </span>
          )}
          {tokensOnCard !== undefined && (
            <span className="wh-item-token-counter">
              <ResourceIcon type="itemToken" size={15} />
              {card.tokenName && <span>{card.tokenName}</span>}
              <b>{tokensOnCard}</b>
            </span>
          )}
          {card.memoryQuote && (
            <div className="wh-card-quote-hover" aria-hidden="true">
              <span className="wh-card-quote-text">{card.memoryQuote}</span>
            </div>
          )}
        </div>
      )}

      <EffectIconsStrip
        effect={card.immediateEffect}
        passive={card.passive}
        blueAction={card.blueAction}
        vp={card.vp}
        compact={compact}
        tokenName={card.tokenName}
        showDescription={!compact && showDescription}
      />

      {((onActivateBlue && card.blueAction) || (onRedeemTokens && card.tokenRedeem)) && (
        <div className="wh-card-footer-btn-row">
          {onRedeemTokens && card.tokenRedeem && (
            <button
              type="button"
              className="wh-btn wh-btn-sm wh-btn-outline"
              disabled={!redeemAvailable}
              onClick={(e) => {
                e.stopPropagation()
                onRedeemTokens()
              }}
            >
              兑现
            </button>
          )}
          {onActivateBlue && card.blueAction && (
            <button
              type="button"
              className="wh-btn wh-btn-sm wh-btn-blue"
              disabled={!blueActAvailable || blueUsedToday}
              onClick={(e) => {
                e.stopPropagation()
                onActivateBlue()
              }}
            >
              {blueUsedToday ? '已用' : '激活'}
            </button>
          )}
        </div>
      )}

      {actionLabel && !disabled && (
        <div className="wh-card-action-chip">{actionLabel}</div>
      )}

      {selected && <span className="wh-selected-check">✓</span>}
    </div>
  )
}

/**
 * 角色卡：展示「[图标] 原生属性/资源名 + 数值」清晰标签，一眼对上顶部个人面板
 */
export const RoleCardView: React.FC<{
  role: RoleDef
  selected?: boolean
  onClick?: () => void
}> = ({ role, selected = false, onClick }) => {
  const { showDescription } = useContext(CardDisplayOptionsContext)
  const hasStartingEffect =
    Boolean(role.startingAttributes && Object.keys(role.startingAttributes).length > 0) ||
    Boolean(role.startingResources && Object.keys(role.startingResources).length > 0)

  return (
    <div
      className={[
        'wh-role-card',
        selected ? 'wh-role-selected' : '',
        onClick ? 'wh-card-clickable' : ''
      ]
        .filter(Boolean)
        .join(' ')}
      onClick={onClick}
    >
      {role.quote && (
        <div className="wh-role-quote-popover" aria-hidden="true">
          {role.quote}
        </div>
      )}
      <div className="wh-role-top">
        <span className="wh-role-name">{role.name}</span>
        <div className="wh-role-tags">
          {role.tags.map((t, i) => (
            <span key={`${t}-${i}`} className="wh-card-tag-labeled">
              <TagMedallion tag={t} size={17} />
              <span>{TAG_LABELS[t]}</span>
            </span>
          ))}
        </div>
      </div>

      <div className="wh-role-stats">
        <span className="wh-native-stat-chip wh-nsc-sta">
          <ResourceIcon type="stamina" size={19} />
          <span>体力</span>
          <b>{role.startingStamina}</b>
        </span>
        <span className="wh-native-stat-chip wh-nsc-san">
          <ResourceIcon type="sanity" size={17} />
          <span>理智</span>
          <b>{role.startingSanity}</b>
        </span>
      </div>

      <EffectIconsStrip
        effect={
          hasStartingEffect
            ? {
                attributes: role.startingAttributes,
                resourcesGain: role.startingResources
              }
            : undefined
        }
        passive={role.passive}
        blueAction={role.activeAction}
        showNativeNames={!showDescription}
        showDescription={showDescription}
        isRole={true}
      />

      {selected && <span className="wh-selected-check wh-check-blue">✓</span>}
    </div>
  )
}

/**
 * 天赋卡：上方统一图标语法，下方默认附带平实中文说明，原著台词悬停浮现
 */
export const TalentCardView: React.FC<{
  talent: TalentDef
  selected?: boolean
  onClick?: () => void
}> = ({ talent, selected = false, onClick }) => {
  const { showDescription } = useContext(CardDisplayOptionsContext)
  return (
    <div
      className={[
        'wh-talent-card',
        selected ? 'wh-talent-selected' : '',
        onClick ? 'wh-card-clickable' : ''
      ]
        .filter(Boolean)
        .join(' ')}
      onClick={onClick}
    >
      {talent.quote && (
        <div className="wh-role-quote-popover" aria-hidden="true">
          {talent.quote}
        </div>
      )}
      <div className="wh-talent-top">
        <span className="wh-talent-name">{talent.name}</span>
        <div className="wh-role-tags">
          {talent.tags.map((t, i) => (
            <span key={`${t}-${i}`} className="wh-card-tag-labeled wh-ctl-dark">
              <TagMedallion tag={t} size={17} />
              <span>{TAG_LABELS[t]}</span>
            </span>
          ))}
        </div>
      </div>

      <EffectIconsStrip
        effect={talent.effect}
        showNativeNames={!showDescription}
        showDescription={showDescription}
      />

      {selected && <span className="wh-selected-check wh-check-pink">✓</span>}
    </div>
  )
}
