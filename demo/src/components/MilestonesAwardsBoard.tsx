import React, { useState } from 'react'
import {
  getMilestoneMetricValue,
  getMilestoneTarget
} from '../engine/gameEngine'
import { BalanceConfig, GameState } from '../types/game'
import { ResourceIcon, TagMedallion } from './Icons'

/**
 * 对标殖民火星 Milestones.vue 与 Awards.vue 的纯状态总览版图：
 * 只负责清晰展示已宣告归属、剩余费用槽位与双方实时进度，绝不堆砌零散操作按钮
 */
export const MilestonesAwardsBoard: React.FC<{
  state: GameState
  config: BalanceConfig
  defaultExpanded?: boolean
}> = ({ state, config, defaultExpanded = true }) => {
  const [showMilestones, setShowMilestones] = useState(defaultExpanded)
  const [showAwards, setShowAwards] = useState(defaultExpanded)

  const remainingMsSlots = Math.max(
    0,
    config.maxClaimedMilestones - state.claimedMilestones.length
  )
  const remainingAwardPrices = config.awardFundStaminaCosts.slice(
    state.fundedAwards.length,
    config.maxFundedAwards
  )

  const msVp = config.milestones[0]?.vp ?? 4
  const awVp = config.awards[0]?.firstPlaceVp ?? 4

  return (
    <div className="wh-ma-overview-card">
      {/* 里程碑横栏 */}
      <div className="wh-ma-block">
        <div
          className="wh-ma-title-bar"
          onClick={() => setShowMilestones((v) => !v)}
        >
          <span className="wh-ma-heading">
            <span className="wh-ma-caret">{showMilestones ? '▾' : '▸'}</span>
            里程碑 {state.claimedMilestones.length}/{config.maxClaimedMilestones}
          </span>

          <div className="wh-ma-slots-strip">
            {state.claimedMilestones.map((cm) => {
              const mDef = config.milestones.find((m) => m.id === cm.milestoneId)
              const owner = state.players.find((p) => p.id === cm.playerId)
              return (
                <span
                  key={cm.milestoneId}
                  className={`wh-ma-paid-pill wh-ma-owned-${owner?.color ?? 'blue'}`}
                >
                  <span>{mDef?.name ?? cm.milestoneId}</span>
                  <b>{owner?.name}</b>
                </span>
              )
            })}
            {Array.from({ length: remainingMsSlots }).map((_, idx) => (
              <span key={`ms-slot-${idx}`} className="wh-ma-price-slot">
                <ResourceIcon
                  type="stamina"
                  size={18}
                  value={config.milestoneClaimStaminaCost}
                />
              </span>
            ))}
            <span className="wh-ma-vp-hint">
              <ResourceIcon type="karma" size={18} value={msVp} />
            </span>
          </div>
        </div>

        {showMilestones && (
          <div className="wh-ma-detail-grid">
            {config.milestones.map((ms) => {
              const claimed = state.claimedMilestones.find(
                (c) => c.milestoneId === ms.id
              )
              const owner = claimed
                ? state.players.find((p) => p.id === claimed.playerId)
                : null
              const target = getMilestoneTarget(state, ms)

              return (
                <div
                  key={ms.id}
                  className={`wh-ma-item-tile ${owner ? `wh-ma-owned-${owner.color}` : ''}`}
                >
                  <div className="wh-ma-item-top">
                    {ms.iconTag && <TagMedallion tag={ms.iconTag} size={15} />}
                    <span className="wh-ma-item-name">{ms.name}</span>
                    {ms.minDay && <span className="wh-ma-day-tag">D{ms.minDay}+</span>}
                  </div>
                  <div className="wh-ma-item-scores">
                    {owner ? (
                      <b className="wh-ma-claimed-owner">{owner.name} 已宣告</b>
                    ) : (
                      state.players.map((p) => {
                        const val = getMilestoneMetricValue(state, p, ms.metric, config)
                        const met = val >= target
                        return (
                          <span
                            key={p.id}
                            className={`wh-ma-p-score wh-ps-${p.color} ${met ? 'wh-ps-met' : ''}`}
                          >
                            {state.players.length > 1 ? `${p.name} ` : ''}
                            <b>
                              {val}/{target}
                            </b>
                          </span>
                        )
                      })
                    )}
                  </div>
                  {!owner && (() => {
                    const best = Math.max(
                      ...state.players.map((p) =>
                        getMilestoneMetricValue(state, p, ms.metric, config)
                      )
                    )
                    const pct = target > 0 ? Math.min(100, (best / target) * 100) : 0
                    return (
                      <span className={`wh-ma-meter ${best >= target ? 'wh-ma-meter-met' : ''}`}>
                        <i style={{ width: `${pct}%` }} />
                      </span>
                    )
                  })()}
                </div>
              )
            })}
          </div>
        )}
      </div>

      {/* 奖项横栏 */}
      <div className="wh-ma-block wh-ma-block-awards">
        <div
          className="wh-ma-title-bar"
          onClick={() => setShowAwards((v) => !v)}
        >
          <span className="wh-ma-heading">
            <span className="wh-ma-caret">{showAwards ? '▾' : '▸'}</span>
            奖项 {state.fundedAwards.length}/{config.maxFundedAwards}
          </span>

          <div className="wh-ma-slots-strip">
            {state.fundedAwards.map((fa) => {
              const aDef = config.awards.find((a) => a.id === fa.awardId)
              const funder = state.players.find(
                (p) => p.id === fa.fundedByPlayerId
              )
              return (
                <span
                  key={fa.awardId}
                  className={`wh-ma-paid-pill wh-ma-owned-${funder?.color ?? 'blue'}`}
                >
                  <span>{aDef?.name ?? fa.awardId}</span>
                  <b>{funder?.name}</b>
                </span>
              )
            })}
            {remainingAwardPrices.map((price, idx) => (
              <span key={`aw-slot-${idx}`} className="wh-ma-price-slot">
                <ResourceIcon type="stamina" size={18} value={price} />
              </span>
            ))}
            <span className="wh-ma-vp-hint">
              <ResourceIcon type="karma" size={18} value={awVp} />
            </span>
          </div>
        </div>

        {showAwards && (
          <div className="wh-ma-detail-grid">
            {config.awards.map((aw) => {
              const funded = state.fundedAwards.find((f) => f.awardId === aw.id)
              const funder = funded
                ? state.players.find((p) => p.id === funded.fundedByPlayerId)
                : null

              return (
                <div
                  key={aw.id}
                  className={`wh-ma-item-tile ${funder ? `wh-ma-owned-${funder.color}` : ''}`}
                >
                  <div className="wh-ma-item-top">
                    {aw.iconTag && <TagMedallion tag={aw.iconTag} size={15} />}
                    <span className="wh-ma-item-name">{aw.name}</span>
                  </div>
                  <div className="wh-ma-item-scores">
                    {state.mode === 'solo' ? (
                      <span className="wh-ma-p-score wh-ps-blue">
                        <b>
                          {getMilestoneMetricValue(
                            state,
                            state.players[0],
                            aw.metric,
                            config
                          )}
                          /{aw.soloThreshold}
                        </b>
                      </span>
                    ) : (
                      state.players.map((p) => (
                        <span
                          key={p.id}
                          className={`wh-ma-p-score wh-ps-${p.color}`}
                        >
                          {p.name}{' '}
                          <b>
                            {getMilestoneMetricValue(state, p, aw.metric, config)}
                          </b>
                        </span>
                      ))
                    )}
                  </div>
                  {state.mode === 'solo' && aw.soloThreshold > 0 && (() => {
                    const v = getMilestoneMetricValue(state, state.players[0], aw.metric, config)
                    const pct = Math.min(100, (v / aw.soloThreshold) * 100)
                    return (
                      <span className={`wh-ma-meter ${v >= aw.soloThreshold ? 'wh-ma-meter-met' : ''}`}>
                        <i style={{ width: `${pct}%` }} />
                      </span>
                    )
                  })()}
                </div>
              )
            })}
          </div>
        )}
      </div>
    </div>
  )
}
