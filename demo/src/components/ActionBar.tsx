import React from 'react'
import {
  getMilestoneMetricValue,
  getMilestoneTarget,
  getNextAwardFundCost,
  getValidNextMapNodes
} from '../engine/gameEngine'
import { getStandardActionCost } from '../engine/payment'
import {
  BalanceConfig,
  GameState,
  PlayerState,
  StandardActionKey
} from '../types/game'
import { ProductionBox, ResourceIcon, TagMedallion } from './Icons'

export const ActionBar: React.FC<{
  state: GameState
  activePlayer: PlayerState
  canActNow: boolean
  config: BalanceConfig
  onAdvanceRouteByClue: () => void
  onAdvanceChaosByHazard: () => void
  onExecuteStandard: (key: StandardActionKey) => void
  onClaimMilestone: (milestoneId: string) => void
  onFundAward: (awardId: string) => void
  onPassDay: () => void
}> = ({
  state,
  activePlayer,
  canActNow,
  config,
  onAdvanceRouteByClue,
  onAdvanceChaosByHazard,
  onExecuteStandard,
  onClaimMilestone,
  onFundAward,
  onPassDay
}) => {
  const isMad = activePlayer.sanity <= 0
  const sa = config.standardActions
  const validMapNodes = getValidNextMapNodes(state, activePlayer, config)

  const cuteCost = getStandardActionCost(activePlayer, 'act_cute', config)
  const medCost = getStandardActionCost(activePlayer, 'meditate', config)
  const coopCost = getStandardActionCost(activePlayer, 'cooperate_exp', config)
  const scoutCost = getStandardActionCost(activePlayer, 'scout_route', config)
  const sabCost = getStandardActionCost(activePlayer, 'sabotage', config)

  const canClueRoute =
    canActNow &&
    !isMad &&
    activePlayer.resources.clue >= config.advanceRouteClueCost &&
    validMapNodes.length > 0

  const canHazardChaos =
    canActNow &&
    !isMad &&
    activePlayer.resources.hazard >= config.advanceChaosHazardCost &&
    state.tracks.chaos < config.chaosMax

  const nextAwardCost = getNextAwardFundCost(state, config)
  const milestoneVp = config.milestones[0]?.vp ?? 4
  const awardVp = config.awards[0]?.firstPlaceVp ?? 4

  return (
    <div className="wh-action-zones">
      <div className="wh-turn-control-bar">
        <div className="wh-turn-status">
          <span className={`wh-player-pill wh-pill-${activePlayer.color}`}>
            {activePlayer.name}
          </span>
          <span className="wh-step-chip">
            动作 {activePlayer.actionsTakenThisTurn + 1} / 2
          </span>
          {isMad && <span className="wh-mad-badge">SAN 0 · 疯狂</span>}
        </div>

        <div className="wh-quick-track-btns">
          <button
            type="button"
            className="wh-btn wh-btn-sm wh-btn-emerald"
            disabled={!canClueRoute}
            onClick={onAdvanceRouteByClue}
          >
            -{config.advanceRouteClueCost}
            <ResourceIcon type="clue" size={13} /> ➔ 路线
          </button>

          <button
            type="button"
            className="wh-btn wh-btn-sm wh-btn-crimson"
            disabled={!canHazardChaos}
            onClick={onAdvanceChaosByHazard}
          >
            -{config.advanceChaosHazardCost}
            <ResourceIcon type="hazard" size={13} /> ➔ 混乱
          </button>

          <button
            type="button"
            className="wh-btn wh-btn-sm wh-btn-slate"
            disabled={!canActNow}
            onClick={onPassDay}
          >
            结束今日
          </button>
        </div>
      </div>

      <div className="wh-std-panel">
        <div className="wh-std-hdr">标准行动</div>
        <div className="wh-std-grid">
          <button
            type="button"
            className="wh-std-card"
            disabled={!canActNow || activePlayer.hand.length === 0}
            onClick={() => onExecuteStandard('discard_card')}
          >
            <span className="wh-std-name">舍弃</span>
            <span className="wh-std-formula">
              -1<ResourceIcon type="card" size={13} /> ➔ +{sa.discardCardStaminaGain}
              <ResourceIcon type="stamina" size={13} />
            </span>
          </button>

          <button
            type="button"
            className="wh-std-card"
            disabled={!canActNow || activePlayer.resources.stamina < cuteCost}
            onClick={() => onExecuteStandard('act_cute')}
          >
            <span className="wh-std-name">卖萌</span>
            <span className="wh-std-formula">
              <ResourceIcon type="stamina" size={18} value={`-${cuteCost}`} /> ➔{' '}
              <ProductionBox
                attr="freedom"
                amount={sa.actCuteFreedomGain}
                iconSize={13}
                mini={true}
              />
            </span>
          </button>

          <button
            type="button"
            className="wh-std-card"
            disabled={
              !canActNow ||
              activePlayer.resources.stamina < medCost ||
              activePlayer.sanity >= config.maxSanity
            }
            onClick={() => onExecuteStandard('meditate')}
          >
            <span className="wh-std-name">冥想</span>
            <span className="wh-std-formula">
              -{medCost}
              <ResourceIcon type="stamina" size={13} /> ➔ +{sa.meditateSanityGain}
              <ResourceIcon type="sanity" size={13} />
            </span>
          </button>

          <button
            type="button"
            className="wh-std-card"
            disabled={
              !canActNow ||
              activePlayer.resources.stamina < coopCost ||
              state.tracks.authority >= config.authorityMax
            }
            onClick={() => onExecuteStandard('cooperate_exp')}
          >
            <span className="wh-std-name">配合实验</span>
            <span className="wh-std-formula">
              -{coopCost}
              <ResourceIcon type="stamina" size={13} /> ➔ +1
              <ResourceIcon type="authority" size={13} />
            </span>
          </button>

          <button
            type="button"
            className="wh-std-card"
            disabled={
              !canActNow ||
              activePlayer.resources.stamina < scoutCost ||
              validMapNodes.length === 0
            }
            onClick={() => onExecuteStandard('scout_route')}
          >
            <span className="wh-std-name">侦查路线</span>
            <span className="wh-std-formula">
              -{scoutCost}
              <ResourceIcon type="stamina" size={13} /> ➔ +1
              <ResourceIcon type="route" size={13} />
            </span>
          </button>

          <button
            type="button"
            className="wh-std-card"
            disabled={
              !canActNow ||
              activePlayer.resources.stamina < sabCost ||
              state.tracks.chaos >= config.chaosMax
            }
            onClick={() => onExecuteStandard('sabotage')}
          >
            <span className="wh-std-name">蓄意破坏</span>
            <span className="wh-std-formula">
              -{sabCost}
              <ResourceIcon type="stamina" size={13} /> ➔ +1
              <ResourceIcon type="chaos" size={13} />
            </span>
          </button>
        </div>
      </div>

      <div className="wh-ma-row">
        <div className="wh-ma-box">
          <div className="wh-ma-hdr">
            <span>
              里程碑 {state.claimedMilestones.length}/{config.maxClaimedMilestones}
            </span>
            <span className="wh-ma-cost">
              -{config.milestoneClaimStaminaCost}
              <ResourceIcon type="stamina" size={12} /> ➔ {milestoneVp}
              <ResourceIcon type="karma" size={13} />
            </span>
          </div>
          <div className="wh-ma-list">
            {config.milestones.map((ms) => {
              const claimed = state.claimedMilestones.find(
                (c) => c.milestoneId === ms.id
              )
              const owner = claimed
                ? state.players.find((p) => p.id === claimed.playerId)
                : null
              const curVal = getMilestoneMetricValue(
                state,
                activePlayer,
                ms.metric,
                config
              )
              const target = getMilestoneTarget(state, ms)
              const dayMet = ms.minDay === undefined || state.day >= ms.minDay
              const canClaim =
                canActNow &&
                !isMad &&
                dayMet &&
                !claimed &&
                state.claimedMilestones.length < config.maxClaimedMilestones &&
                activePlayer.resources.stamina >= config.milestoneClaimStaminaCost &&
                curVal >= target

              return (
                <button
                  key={ms.id}
                  type="button"
                  className={`wh-ma-chip ${owner ? `wh-ma-owned-${owner.color}` : ''}`}
                  disabled={!canClaim}
                  onClick={() => onClaimMilestone(ms.id)}
                >
                  {ms.iconTag && <TagMedallion tag={ms.iconTag} size={15} />}
                  <span className="wh-ma-name">{ms.name}</span>
                  <b className="wh-ma-prog">
                    {owner ? owner.name : `${curVal}/${target}`}
                  </b>
                </button>
              )
            })}
          </div>
        </div>

        <div className="wh-ma-box">
          <div className="wh-ma-hdr">
            <span>
              奖项 {state.fundedAwards.length}/{config.maxFundedAwards}
            </span>
            <span className="wh-ma-cost">
              -{nextAwardCost}
              <ResourceIcon type="stamina" size={12} /> ➔ {awardVp}
              <ResourceIcon type="karma" size={13} />
            </span>
          </div>
          <div className="wh-ma-list">
            {config.awards.map((aw) => {
              const funded = state.fundedAwards.find((f) => f.awardId === aw.id)
              const funder = funded
                ? state.players.find((p) => p.id === funded.fundedByPlayerId)
                : null
              const myVal = getMilestoneMetricValue(
                state,
                activePlayer,
                aw.metric,
                config
              )
              const canFund =
                canActNow &&
                !isMad &&
                !funded &&
                state.fundedAwards.length < config.maxFundedAwards &&
                activePlayer.resources.stamina >= nextAwardCost

              return (
                <button
                  key={aw.id}
                  type="button"
                  className={`wh-ma-chip ${funder ? `wh-ma-owned-${funder.color}` : ''}`}
                  disabled={!canFund}
                  onClick={() => onFundAward(aw.id)}
                >
                  {aw.iconTag && <TagMedallion tag={aw.iconTag} size={15} />}
                  <span className="wh-ma-name">{aw.name}</span>
                  <b className="wh-ma-prog">
                    {funded
                      ? state.mode === 'solo'
                        ? `${myVal}/${aw.soloThreshold}`
                        : state.players
                            .map((p) =>
                              getMilestoneMetricValue(state, p, aw.metric, config)
                            )
                            .join(':')
                      : state.mode === 'solo'
                        ? `${myVal}/${aw.soloThreshold}`
                        : `${myVal}`}
                  </b>
                </button>
              )
            })}
          </div>
        </div>
      </div>
    </div>
  )
}
