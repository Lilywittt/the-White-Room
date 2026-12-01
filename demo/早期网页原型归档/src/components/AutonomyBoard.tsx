import React from 'react'
import { getPanelMaxSeats, getPlayerAutonomyLimit } from '../engine/gameEngine'
import { getAutonomyCursorBonus } from '../engine/payment'
import {
  AutonomyPanelDef,
  BalanceConfig,
  GameState,
  PlayerState
} from '../types/game'
import {
  ActionArrow,
  ATTR_LABELS,
  ProductionBox,
  RES_LABELS,
  ResourceIcon,
  TAG_LABELS,
  TagMedallion
} from './Icons'

const PANEL_THEME: Record<
  string,
  { accent: string, hdrBg: string, hdrText: string, seatBg: string }
> = {
  nurse: { accent: '#d39a1c', hdrBg: '#fdf6e6', hdrText: '#6f4806', seatBg: '#fbf0d6' },
  kishimoto: { accent: '#7c4fd0', hdrBg: '#f4f0fc', hdrText: '#43237f', seatBg: '#ebe4fa' },
  yangdai: { accent: '#1b8fa8', hdrBg: '#ebf6f8', hdrText: '#0e4f5e', seatBg: '#dcf0f4' },
  liulan: { accent: '#c8364f', hdrBg: '#fcf0f2', hdrText: '#7d1a2c', seatBg: '#f8e0e5' },
  teacher_ye: { accent: '#2f4b5e', hdrBg: '#eef2f5', hdrText: '#15202a', seatBg: '#e2e9ee' },
  sky_tree: { accent: '#2f8fd0', hdrBg: '#ecf5fc', hdrText: '#164a72', seatBg: '#dcecf8' },
  wooden_cabin: { accent: '#5d6b77', hdrBg: '#f2f4f6', hdrText: '#26323c', seatBg: '#e6eaee' }
}

const PANEL_EMBLEM: Record<string, React.ReactNode> = {
  nurse: <ResourceIcon type="stamina" size={20} />,
  kishimoto: <ResourceIcon type="psy" size={18} />,
  yangdai: <ResourceIcon type="trust" size={18} />,
  liulan: <ResourceIcon type="hazard" size={18} />,
  teacher_ye: <ResourceIcon type="authority" size={14} />,
  sky_tree: <TagMedallion tag="outside" size={19} showTitle={false} />,
  wooden_cabin: <TagMedallion tag="truth" size={19} showTitle={false} />
}

/**
 * 对标殖民火星 Colony.vue 的外围话事人与特殊地点状态面板：
 * 干净展示 7 格滑动收益轨道、常驻席位归属、白色游标与今日访问标记
 * 所有交谈、前往、打好关系与买地图的操作均统一收口至右侧 WaitingForPanel
 */
export const AutonomyBoard: React.FC<{
  state: GameState
  activePlayer: PlayerState
  config: BalanceConfig
  selectablePanelIds?: string[]
  selectedPanelId?: string | null
  onSelectPanel?: (panelId: string) => void
}> = ({
  state,
  activePlayer,
  config,
  selectablePanelIds = [],
  selectedPanelId = null,
  onSelectPanel
}) => {
  const dailyLimit = getPlayerAutonomyLimit(activePlayer, config)
  const remainingVisits = Math.max(0, dailyLimit - activePlayer.autonomyUsedToday)
  const cursorOffset = getAutonomyCursorBonus(activePlayer)
  const selectableSet = new Set(selectablePanelIds)

  const renderSeatIcon = (panel: AutonomyPanelDef) => {
    const rw = panel.relationReward
    if (rw.grantTag) {
      return <TagMedallion tag={rw.grantTag} size={14} showTitle={false} />
    }
    const attrs = rw.effect?.attributes
    if (attrs?.physique) {
      return <ProductionBox attr="physique" amount={attrs.physique} mini={true} iconSize={11} />
    }
    if (attrs?.compute) {
      return <ProductionBox attr="compute" amount={attrs.compute} mini={true} iconSize={11} />
    }
    if (attrs?.charm) {
      return <ProductionBox attr="charm" amount={attrs.charm} mini={true} iconSize={11} />
    }
    if (attrs?.scheme) {
      return <ProductionBox attr="scheme" amount={attrs.scheme} mini={true} iconSize={11} />
    }
    if (attrs?.freedom) {
      return <ProductionBox attr="freedom" amount={attrs.freedom} mini={true} iconSize={11} />
    }
    if (rw.effect?.advanceAuthority) {
      return <ResourceIcon type="authority" size={13} />
    }
    return null
  }

  const describeSeatGrantTip = (panel: AutonomyPanelDef): string => {
    const rw = panel.relationReward
    if (rw.grantTag) {
      return `获取常驻席位时立即获得 1 枚${TAG_LABELS[rw.grantTag]}常驻标志`
    }
    const attrs = rw.effect?.attributes
    if (attrs) {
      const k = (Object.keys(attrs) as (keyof typeof attrs)[]).find((x) => Boolean(attrs[x]))
      if (k && attrs[k]) {
        return `获取常驻席位时立即提升 ${attrs[k]} ${ATTR_LABELS[k]}属性`
      }
    }
    if (rw.effect?.advanceAuthority) {
      return `获取常驻席位时立即提升 ${rw.effect.advanceAuthority} 格权限`
    }
    return '可放置常驻席位标记'
  }

  const renderResidentHarvest = (panel: AutonomyPanelDef) => {
    const rb = panel.residentBonus
    if (rb.drawThenDiscard) {
      return (
        <span
          className="wh-auto-res-line"
          title="常驻加成：拥有本处常驻标记时，任何人访问此处你都能先摸 1 张牌再弃 1 张手牌"
        >
          <ResourceIcon type="seat" size={11} />
          <span>+1</span>
          <ResourceIcon type="card" size={13} />
          <span>-1</span>
          <ResourceIcon type="discard" size={13} />
        </span>
      )
    }
    if (rb.peekTopBuyOrDiscard) {
      return (
        <span
          className="wh-auto-res-line"
          title={`常驻加成：拥有本处常驻标记时，任何人访问此处你都能看牌堆顶 1 张，可花 ${config.cardBuyCost} 体力买留否则弃置`}
        >
          <ResourceIcon type="seat" size={11} />
          <span>1</span>
          <ResourceIcon type="card" size={13} />
          <ResourceIcon type="stamina" size={16} value={`-${config.cardBuyCost}`} />
        </span>
      )
    }
    if (rb.sanityGain) {
      return (
        <span
          className="wh-auto-res-line"
          title={`常驻加成：拥有本处常驻标记时，任何人访问此处你都能回复 ${rb.sanityGain} 理智`}
        >
          <ResourceIcon type="seat" size={11} />
          <span>+{rb.sanityGain}</span>
          <ResourceIcon type="sanity" size={13} />
        </span>
      )
    }
    if (rb.resourcesGain) {
      const entries = Object.entries(rb.resourcesGain)
      if (entries.length > 0) {
        const [rk, val] = entries[0]
        const rName = RES_LABELS[rk as keyof typeof RES_LABELS] ?? rk
        const tip = `常驻加成：拥有本处常驻标记时，任何人访问此处你都能获得 ${val} ${rName}`
        if (rk === 'stamina') {
          return (
            <span className="wh-auto-res-line" title={tip}>
              <ResourceIcon type="seat" size={11} />
              <ResourceIcon type="stamina" size={17} value={`+${val}`} />
            </span>
          )
        }
        return (
          <span className="wh-auto-res-line" title={tip}>
            <ResourceIcon type="seat" size={11} />
            <span>+{val}</span>
            <ResourceIcon type={rk as any} size={13} />
          </span>
        )
      }
    }
    return null
  }

  const renderVisitHarvest = (panel: AutonomyPanelDef, val: number) => {
    if (panel.trackRewardType === 'salvage') {
      return (
        <span
          className="wh-auto-main-line"
          title={`当前游标收获：访问此处可从弃牌堆随机翻 ${val} 张选 1 张免费拿回手牌`}
        >
          <ResourceIcon type="cursor" size={12} />
          <span>{val}</span>
          <ResourceIcon type="discard" size={13} />
          <ActionArrow size={12} />
          <span>+1</span>
          <ResourceIcon type="card" size={13} />
        </span>
      )
    }
    if (panel.trackRewardType === 'draw') {
      return (
        <span
          className="wh-auto-main-line"
          title={`当前游标收获：访问此处可摸 ${val} 张牌`}
        >
          <ResourceIcon type="cursor" size={12} />
          <span>+{val}</span>
          <ResourceIcon type="card" size={13} />
        </span>
      )
    }
    if (panel.trackRewardType === 'stamina') {
      return (
        <span
          className="wh-auto-main-line"
          title={`当前游标收获：访问此处可获得 ${val} 体力`}
        >
          <ResourceIcon type="cursor" size={12} />
          <ResourceIcon type="stamina" size={18} value={`+${val}`} />
        </span>
      )
    }
    const rName =
      RES_LABELS[panel.trackRewardType as keyof typeof RES_LABELS] ?? panel.trackRewardType
    return (
      <span
        className="wh-auto-main-line"
        title={`当前游标收获：访问此处可获得 ${val} ${rName}`}
      >
        <ResourceIcon type="cursor" size={12} />
        <span>+{val}</span>
        <ResourceIcon type={panel.trackRewardType as any} size={13} />
      </span>
    )
  }

  return (
    <div className="wh-autonomy-container">
      <div className="wh-autonomy-header">
        <span className="wh-section-title">外围话事人与特殊地点</span>
        <span className="wh-visit-counter-pill">
          <ResourceIcon type="opp" size={15} />
          <span>自主次数</span>
          <b>
            {remainingVisits} / {dailyLimit}
          </b>
        </span>
      </div>

      <div className="wh-autonomy-grid">
        {config.autonomyPanels.map((panel) => {
          const ps = state.autonomyPanels[panel.id]
          const theme = PANEL_THEME[panel.id] ?? PANEL_THEME.nurse
          const maxSeats = getPanelMaxSeats(panel, config)
          const visitedPlayer = ps.visitedTodayBy
            ? state.players.find((p) => p.id === ps.visitedTodayBy)
            : null
          const effectiveIdx = Math.min(6, ps.cursorIndex + cursorOffset)
          const currentTrackVal = panel.trackValues[effectiveIdx]
          const isSelectable = selectableSet.has(panel.id)
          const isSelected = selectedPanelId === panel.id

          return (
            <div
              key={panel.id}
              className={[
                'wh-autonomy-tile',
                isSelectable ? 'wh-autonomy-selectable' : '',
                isSelected ? 'wh-autonomy-selected' : ''
              ]
                .filter(Boolean)
                .join(' ')}
              style={{ ['--wh-panel-accent' as string]: theme.accent } as React.CSSProperties}
              onClick={
                isSelectable && onSelectPanel
                  ? () => onSelectPanel(panel.id)
                  : undefined
              }
            >
              <div
                className="wh-autonomy-tile-hdr"
                style={{ backgroundColor: theme.hdrBg, color: theme.hdrText }}
              >
                <span className="wh-auto-emblem">
                  {PANEL_EMBLEM[panel.id] ?? <ResourceIcon type="seat" size={14} />}
                </span>
                <span className="wh-auto-name">{panel.name}</span>
                <span className="wh-auto-cat-tag">
                  {panel.category === 'person' ? '话事人' : '特殊地点'}
                </span>
              </div>

              <div className="wh-autonomy-info-row">
                <div className="wh-autonomy-harvests">
                  {renderResidentHarvest(panel)}
                  {renderVisitHarvest(panel, currentTrackVal)}
                </div>

                {visitedPlayer && (
                  <div
                    className={`wh-visited-badge wh-vb-${visitedPlayer.color}`}
                    title={`${visitedPlayer.name} 今日已访问`}
                  >
                    已访问
                  </div>
                )}
              </div>

              <div className="wh-track-strip">
                {panel.trackValues.map((val, idx) => {
                  const isSeatSlot = idx < maxSeats
                  const seatOwnerId = ps.seats[idx]
                  const seatOwner = seatOwnerId
                    ? state.players.find((p) => p.id === seatOwnerId)
                    : null
                  const isCursor = ps.cursorIndex === idx

                  return (
                    <div key={idx} className="wh-track-col">
                      <div
                        className="wh-track-cell"
                        style={{
                          backgroundColor: isSeatSlot ? theme.seatBg : undefined
                        }}
                      >
                        {isSeatSlot && !seatOwner && (
                          <span
                            className="wh-seat-bg-icon"
                            title={describeSeatGrantTip(panel)}
                          >
                            {renderSeatIcon(panel)}
                          </span>
                        )}
                        {seatOwner && (
                          <span
                            className={`wh-seat-diamond wh-dm-${seatOwner.color}`}
                            title={seatOwner.name}
                          />
                        )}
                        {isCursor && <span className="wh-track-cursor" />}
                      </div>
                      <span
                        className={`wh-track-num ${effectiveIdx === idx ? 'wh-track-num-active' : ''}`}
                      >
                        {val}
                      </span>
                    </div>
                  )
                })}
              </div>
            </div>
          )
        })}
      </div>
    </div>
  )
}
