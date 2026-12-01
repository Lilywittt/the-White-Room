import React, { useState } from 'react'
import { CARD_MAP, ROLE_MAP, TALENT_MAP } from '../data/cards'
import {
  calculateCardVp,
  calculateScores,
  getMilestoneMetricValue
} from '../engine/gameEngine'
import { BalanceConfig, DailySnapshot, GameState } from '../types/game'
import { AutonomyBoard } from './AutonomyBoard'
import { ProjectCardView } from './CardView'
import { CentralBoard } from './CentralBoard'
import { HudPanel } from './HudPanel'
import { ResourceIcon, TagMedallion, TreeEmblem } from './Icons'
import { MilestonesAwardsBoard } from './MilestonesAwardsBoard'

interface ChartSeries {
  key: string
  label: string
  color: string
  fillColor: string
  values: number[]
}

/**
 * 纯几何临床坐标折线图（图内仅含网格、折线、圆点与纯数字刻度，图例全部置于外部 HTML）
 */
const ClinicalLineChart: React.FC<{
  xTicks: (number | string)[]
  series: ChartSeries[]
  fixedMaxY?: number
}> = ({ xTicks, series, fixedMaxY }) => {
  const W = 480
  const H = 176
  const padL = 34
  const padR = 16
  const padT = 14
  const padB = 24
  const plotW = W - padL - padR
  const plotH = H - padT - padB

  const allVals = series.flatMap((s) => s.values)
  const rawMax = fixedMaxY ?? Math.max(20, ...allVals)
  const stepY = rawMax <= 50 ? 10 : rawMax <= 100 ? 25 : 30
  const maxY = fixedMaxY ?? Math.ceil(rawMax / stepY) * stepY
  const yTicks: number[] = []
  for (let v = 0; v <= maxY; v += stepY) {
    yTicks.push(v)
  }
  if (yTicks[yTicks.length - 1] !== maxY) {
    yTicks.push(maxY)
  }

  const n = Math.max(1, xTicks.length)
  const toX = (idx: number) =>
    n === 1 ? padL + plotW / 2 : padL + (idx / (n - 1)) * plotW
  const toY = (val: number) =>
    padT + plotH - (Math.max(0, Math.min(maxY, val)) / maxY) * plotH

  return (
    <div className="wh-eg-chart-wrap">
      <div className="wh-eg-chart-legend">
        {series.map((s) => {
          const lastVal = s.values[s.values.length - 1] ?? 0
          return (
            <span key={s.key} className="wh-eg-legend-item">
              <i style={{ backgroundColor: s.color }} />
              <span>{s.label}</span>
              <b>{Math.round(lastVal)}</b>
            </span>
          )
        })}
      </div>
      <svg
        viewBox={`0 0 ${W} ${H}`}
        className="wh-eg-chart-svg"
        aria-hidden="true"
      >
        {yTicks.map((yv) => {
          const y = toY(yv)
          return (
            <g key={`y-${yv}`}>
              <line
                x1={padL}
                y1={y}
                x2={W - padR}
                y2={y}
                stroke="#dce5ec"
                strokeWidth={yv === 0 ? 1.2 : 0.8}
                strokeDasharray={yv === 0 ? undefined : '3 3'}
              />
              <text
                x={padL - 6}
                y={y + 3.5}
                textAnchor="end"
                fontSize="9.5"
                fontWeight="700"
                fill="#647887"
                fontFamily="ui-monospace, SFMono-Regular, monospace"
              >
                {yv}
              </text>
            </g>
          )
        })}

        {xTicks.map((xv, idx) => {
          const x = toX(idx)
          return (
            <g key={`x-${idx}`}>
              <line
                x1={x}
                y1={padT}
                x2={x}
                y2={padT + plotH}
                stroke="#edf2f6"
                strokeWidth="0.75"
              />
              <text
                x={x}
                y={H - 6}
                textAnchor="middle"
                fontSize="9.5"
                fontWeight="700"
                fill="#526675"
                fontFamily="ui-monospace, SFMono-Regular, monospace"
              >
                {xv}
              </text>
            </g>
          )
        })}

        {series.map((s) => {
          if (s.values.length === 0) return null
          const pts = s.values.map((v, i) => `${toX(i).toFixed(1)},${toY(v).toFixed(1)}`)
          const areaPts = [
            `${toX(0).toFixed(1)},${(padT + plotH).toFixed(1)}`,
            ...pts,
            `${toX(s.values.length - 1).toFixed(1)},${(padT + plotH).toFixed(1)}`
          ].join(' ')

          return (
            <g key={s.key}>
              {series.length <= 2 && (
                <polygon points={areaPts} fill={s.fillColor} />
              )}
              <polyline
                points={pts.join(' ')}
                fill="none"
                stroke={s.color}
                strokeWidth="2.3"
                strokeLinecap="round"
                strokeLinejoin="round"
              />
              {s.values.map((v, i) => (
                <circle
                  key={`${s.key}-${i}`}
                  cx={toX(i)}
                  cy={toY(v)}
                  r="3.2"
                  fill="#ffffff"
                  stroke={s.color}
                  strokeWidth="2"
                />
              ))}
            </g>
          )
        })}
      </svg>
    </div>
  )
}

export const EndgameScreen: React.FC<{
  state: GameState
  config: BalanceConfig
  onBackToDeckBox: () => void
  onRematch: () => void
}> = ({ state, config, onBackToDeckBox, onRematch }) => {
  const [leftChartMode, setLeftChartMode] = useState<'karma' | 'vital'>('karma')
  const [inspectIdx, setInspectIdx] = useState<number>(0)
  const [reviewTab, setReviewTab] = useState<'board' | 'cards' | 'logs'>('board')

  const scores = calculateScores(state, config)
  const playerMap = new Map(state.players.map((p) => [p.id, p]))

  // 对标殖民火星 GameEnd.vue：先比总因果力，同分再比剩余体力
  const sortedScores = [...scores].sort((a, b) => {
    if (b.totalVp !== a.totalVp) return b.totalVp - a.totalVp
    const staA = playerMap.get(a.playerId)?.resources.stamina ?? 0
    const staB = playerMap.get(b.playerId)?.resources.stamina ?? 0
    return staB - staA
  })

  const getSoloRank = (vp: number) => {
    for (const r of config.soloRankThresholds) {
      if (vp >= r.minVp) return r.rank
    }
    return 'C'
  }

  const getNextRankGap = (vp: number): { nextRank: string, diff: number } | null => {
    const ordered = [...config.soloRankThresholds].sort((a, b) => a.minVp - b.minVp)
    for (const tier of ordered) {
      if (tier.minVp > vp) {
        return { nextRank: tier.rank, diff: tier.minVp - vp }
      }
    }
    return null
  }

  const topScore = sortedScores[0]
  const secondScore = sortedScores[1]
  const isPvpTie =
    state.mode === 'pvp' &&
    secondScore &&
    topScore.totalVp === secondScore.totalVp &&
    (playerMap.get(topScore.playerId)?.resources.stamina ?? 0) ===
      (playerMap.get(secondScore.playerId)?.resources.stamina ?? 0)

  const soloRank = getSoloRank(topScore.totalVp)
  const nextRankGap =
    state.mode === 'solo' && state.escapeSucceeded
      ? getNextRankGap(topScore.totalVp)
      : null

  // 构建图表时间序列（若旧存档无快照则回退为单点终局值）
  const fallbackSnap: DailySnapshot = {
    label: `D${state.day}`,
    day: state.day,
    tracks: { ...state.tracks },
    players: Object.fromEntries(
      state.players.map((p) => [
        p.id,
        {
          karma: scores.find((s) => s.playerId === p.id)?.totalVp ?? p.expValue,
          expValue: p.expValue,
          sanity: p.sanity,
          bond: p.bond,
          inPlayCount:
            p.inPlayGreens.length + p.inPlayBlues.length + p.settledEvents.length
        }
      ])
    )
  }

  const snaps =
    state.dailySnapshots && state.dailySnapshots.length > 0
      ? state.dailySnapshots
      : [fallbackSnap]

  const xTicks = snaps.map((s) => (s.label === '开局' ? 0 : s.day))

  const safeInspectIdx = Math.min(inspectIdx, state.players.length - 1)
  const inspectPlayer = state.players[safeInspectIdx]
  const inspectScore =
    scores.find((s) => s.playerId === inspectPlayer.id) ?? scores[0]
  const inspectStats = state.playerStats?.[inspectPlayer.id]

  const karmaSeries: ChartSeries[] = state.players.map((p) => ({
    key: `karma-${p.id}`,
    label: state.players.length > 1 ? p.name : '因果力',
    color: p.color === 'pink' ? '#c8447b' : '#1b6fb8',
    fillColor:
      p.color === 'pink' ? 'rgba(200, 68, 123, 0.10)' : 'rgba(27, 111, 184, 0.11)',
    values: snaps.map((sn) => sn.players[p.id]?.karma ?? p.expValue)
  }))

  const vitalSeries: ChartSeries[] = [
    {
      key: 'sanity',
      label: '理智',
      color: '#11948a',
      fillColor: 'rgba(17, 148, 138, 0.10)',
      values: snaps.map((sn) => sn.players[inspectPlayer.id]?.sanity ?? inspectPlayer.sanity)
    },
    {
      key: 'bond',
      label: '羁绊',
      color: '#d43f7d',
      fillColor: 'rgba(212, 63, 125, 0.08)',
      values: snaps.map((sn) => sn.players[inspectPlayer.id]?.bond ?? inspectPlayer.bond)
    }
  ]

  const trackPctSeries: ChartSeries[] = [
    {
      key: 'route',
      label: '路线 %',
      color: '#138a63',
      fillColor: 'transparent',
      values: snaps.map((sn) =>
        Math.min(100, Math.round((sn.tracks.route / config.routeMax) * 100))
      )
    },
    {
      key: 'authority',
      label: '权限 %',
      color: '#2168a6',
      fillColor: 'transparent',
      values: snaps.map((sn) =>
        Math.min(100, Math.round((sn.tracks.authority / config.authorityMax) * 100))
      )
    },
    {
      key: 'chaos',
      label: '混乱 %',
      color: '#c13a50',
      fillColor: 'transparent',
      values: snaps.map((sn) =>
        Math.min(100, Math.round((sn.tracks.chaos / config.chaosMax) * 100))
      )
    }
  ]

  // 逐项拆解当前检视玩家的因果力来源
  const ownedNodes = config.mapNodes.filter(
    (n) => !n.isStartAnchor && state.mapNodeOwners[n.id] === inspectPlayer.id
  )
  const outerCount = ownedNodes.filter((n) => n.ring === 1).length
  const midCount = ownedNodes.filter((n) => n.ring === 2).length
  const coreCount = ownedNodes.filter((n) => n.ring === 3).length
  const scoringNodes = ownedNodes
    .filter((n) => (n.vp ?? 0) !== 0)
    .sort((a, b) => (b.vp ?? 0) - (a.vp ?? 0))

  const allPlayedCardIds = [
    ...inspectPlayer.inPlayBlues,
    ...inspectPlayer.inPlayGreens,
    ...inspectPlayer.settledEvents
  ]
  const scoredCards = allPlayedCardIds
    .map((cid) => {
      const card = CARD_MAP[cid]
      if (!card) return null
      const pts = calculateCardVp(inspectPlayer, card)
      return { card, pts }
    })
    .filter((x): x is { card: NonNullable<typeof x>['card'], pts: number } =>
      Boolean(x && x.pts !== 0)
    )
    .sort((a, b) => b.pts - a.pts)

  const playerMilestones = state.claimedMilestones
    .filter((cm) => cm.playerId === inspectPlayer.id)
    .map((cm) => config.milestones.find((m) => m.id === cm.milestoneId))
    .filter(Boolean)

  const playerAwardResults: { name: string, pts: number, detail: string }[] = []
  for (const fa of state.fundedAwards) {
    const aDef = config.awards.find((a) => a.id === fa.awardId)
    if (!aDef) continue
    const myVal = getMilestoneMetricValue(state, inspectPlayer, aDef.metric, config)
    if (state.mode === 'solo') {
      if (myVal >= aDef.soloThreshold) {
        playerAwardResults.push({
          name: aDef.name,
          pts: aDef.firstPlaceVp,
          detail: `${myVal}/${aDef.soloThreshold}`
        })
      }
    } else {
      const vals = state.players.map((p) => ({
        id: p.id,
        val: getMilestoneMetricValue(state, p, aDef.metric, config)
      }))
      const maxVal = Math.max(...vals.map((v) => v.val))
      if (maxVal > 0) {
        const winners = vals.filter((v) => v.val === maxVal)
        if (winners.some((w) => w.id === inspectPlayer.id)) {
          playerAwardResults.push({
            name: aDef.name,
            pts:
              winners.length > 1
                ? Math.floor(aDef.firstPlaceVp / 2)
                : aDef.firstPlaceVp,
            detail: winners.length > 1 ? `并列 ${myVal}` : `头名 ${myVal}`
          })
        }
      }
    }
  }

  const playerMoments = (state.keyMoments ?? []).filter(
    (m) => m.playerId === inspectPlayer.id
  )
  const activeSeatsCount = Object.values(state.autonomyPanels).filter((ps) =>
    ps.seats.includes(inspectPlayer.id)
  ).length

  const missingTracks: string[] = []
  if (state.tracks.route < config.routeMax) {
    missingTracks.push(`路线差 ${config.routeMax - state.tracks.route}`)
  }
  if (state.tracks.authority < config.authorityMax) {
    missingTracks.push(`权限差 ${config.authorityMax - state.tracks.authority}`)
  }
  if (state.tracks.chaos < config.chaosMax) {
    missingTracks.push(`混乱差 ${config.chaosMax - state.tracks.chaos}`)
  }

  return (
    <div className="wh-tabletop-root wh-eg-root">
      {/* 1. 顶部深石板终局裁定总栏 */}
      <section className="wh-eg-hero">
        <div className="wh-eg-hero-left">
          <span className="wh-eg-emblem-ring">
            <TreeEmblem size={30} />
          </span>
          <div>
            <div className="wh-eg-title-row">
              <h1 className="wh-eg-title">
                {state.mode === 'pvp'
                  ? isPvpTie
                    ? '冲破白屋 · 双方平局'
                    : `冲破白屋 · ${topScore.playerName} 胜出`
                  : state.escapeSucceeded
                    ? '冲破白屋 · 越狱达成'
                    : '封锁合拢 · 越狱失败'}
              </h1>
              {state.mode === 'solo' && (
                <span
                  className={`wh-eg-rank-badge ${state.escapeSucceeded ? `wh-rank-${soloRank.toLowerCase()}` : 'wh-rank-fail'}`}
                >
                  {state.escapeSucceeded ? `评级 ${soloRank}` : '未通关'}
                </span>
              )}
              {nextRankGap && (
                <span className="wh-eg-next-tier">
                  距 {nextRankGap.nextRank} 级差 {nextRankGap.diff}
                </span>
              )}
            </div>

            <div className="wh-eg-meta-pills">
              <span className="wh-stat-pill wh-pill-day">第 {state.day} 天收官</span>
              <span className="wh-stat-pill">
                <ResourceIcon type="route" size={15} />
                <span>路线</span>
                <b>
                  {state.tracks.route}/{config.routeMax}
                </b>
              </span>
              <span className="wh-stat-pill">
                <ResourceIcon type="authority" size={15} />
                <span>权限</span>
                <b>
                  {state.tracks.authority}/{config.authorityMax}
                </b>
              </span>
              <span className="wh-stat-pill">
                <ResourceIcon type="chaos" size={15} />
                <span>混乱</span>
                <b>
                  {state.tracks.chaos}/{config.chaosMax}
                </b>
              </span>
              {!state.escapeSucceeded &&
                missingTracks.map((mt) => (
                  <span key={mt} className="wh-eg-deficit-pill">
                    {mt}
                  </span>
                ))}
            </div>
          </div>
        </div>

        <div className="wh-eg-hero-actions">
          <button
            type="button"
            className="wh-btn wh-btn-outline"
            onClick={onBackToDeckBox}
          >
            返回牌盒
          </button>
          <button
            type="button"
            className="wh-btn wh-btn-primary wh-btn-lg"
            onClick={onRematch}
          >
            再来一局
          </button>
        </div>
      </section>

      {/* 2. 总分与破局贡献总表（对标殖民火星 GameEnd.vue 计分总表 + 全局参数贡献表） */}
      <section className="wh-eg-card">
        <div className="wh-eg-table-scroll">
          <table className="wh-score-table wh-eg-score-table">
            <thead>
              <tr>
                <th>实验体与身份</th>
                <th>
                  <ResourceIcon type="expValue" size={14} /> 实验价值
                </th>
                <th>
                  <ResourceIcon type="route" size={14} /> 地图节点
                </th>
                <th>里程碑</th>
                <th>奖项</th>
                <th>卡牌得分</th>
                <th className="wh-eg-th-total">
                  <ResourceIcon type="karma" size={15} /> 总因果力
                </th>
                <th>
                  <ResourceIcon type="stamina" size={15} /> 剩余体力
                </th>
                <th>三轨推进贡献</th>
                <th>总行动</th>
              </tr>
            </thead>
            <tbody>
              {sortedScores.map((s, rankIdx) => {
                const p = playerMap.get(s.playerId)!
                const pRoles = p.roleIds
                  .map((rid) => ROLE_MAP[rid]?.name)
                  .filter(Boolean)
                const pTalents = p.talentIds
                  .map((tid) => TALENT_MAP[tid]?.name)
                  .filter(Boolean)
                const st = state.playerStats?.[p.id]
                const pNodes = Object.values(state.mapNodeOwners).filter(
                  (oid) => oid === p.id
                ).length

                return (
                  <tr
                    key={s.playerId}
                    className={`wh-eg-row-${p.color} ${rankIdx === 0 ? 'wh-eg-row-top' : ''}`}
                  >
                    <td className="wh-eg-identity-cell">
                      <div className="wh-eg-p-line">
                        <span className={`wh-player-pill wh-pill-${p.color}`}>
                          {s.playerName}
                        </span>
                        {pRoles.map((rn) => (
                          <strong key={rn} className="wh-eg-role-name">
                            {rn}
                          </strong>
                        ))}
                      </div>
                      {pTalents.length > 0 && (
                        <div className="wh-eg-talent-line">
                          {pTalents.map((tn) => (
                            <span key={tn} className="wh-eg-talent-chip">
                              {tn}
                            </span>
                          ))}
                        </div>
                      )}
                    </td>
                    <td>{s.expValueVp}</td>
                    <td>
                      <b>{s.mapNodesVp}</b>
                      <span className="wh-eg-sub-cnt">（{pNodes}处）</span>
                    </td>
                    <td>{s.milestonesVp}</td>
                    <td>{s.awardsVp}</td>
                    <td>{s.cardsVp}</td>
                    <td className="wh-total-vp-cell">{s.totalVp}</td>
                    <td>{p.resources.stamina}</td>
                    <td>
                      <div className="wh-eg-contrib-strip">
                        <span title="推进路线">
                          <ResourceIcon type="route" size={13} />
                          <b>{st?.routeSteps ?? pNodes}</b>
                        </span>
                        <span title="推进权限">
                          <ResourceIcon type="authority" size={13} />
                          <b>{st?.authoritySteps ?? 0}</b>
                        </span>
                        <span title="推进混乱">
                          <ResourceIcon type="chaos" size={13} />
                          <b>{st?.chaosSteps ?? 0}</b>
                        </span>
                      </div>
                    </td>
                    <td>{st?.actionsTaken ?? '--'}</td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        </div>
      </section>

      {/* 3. 逐日曲线复盘（对标殖民火星 VictoryPointChart + Global Parameter Chart） */}
      <section className="wh-eg-charts-grid">
        <div className="wh-eg-card">
          <div className="wh-eg-card-hdr">
            <span className="wh-section-title">逐日状态曲线</span>
            <div className="wh-eg-mini-tabs">
              <button
                type="button"
                className={`wh-eg-tab-btn ${leftChartMode === 'karma' ? 'active' : ''}`}
                onClick={() => setLeftChartMode('karma')}
              >
                因果力
              </button>
              <button
                type="button"
                className={`wh-eg-tab-btn ${leftChartMode === 'vital' ? 'active' : ''}`}
                onClick={() => setLeftChartMode('vital')}
              >
                理智与羁绊
              </button>
            </div>
          </div>
          {leftChartMode === 'karma' ? (
            <ClinicalLineChart xTicks={xTicks} series={karmaSeries} />
          ) : (
            <ClinicalLineChart xTicks={xTicks} series={vitalSeries} fixedMaxY={100} />
          )}
        </div>

        <div className="wh-eg-card">
          <div className="wh-eg-card-hdr">
            <span className="wh-section-title">三轨推进曲线（%）</span>
          </div>
          <ClinicalLineChart
            xTicks={xTicks}
            series={trackPctSeries}
            fixedMaxY={100}
          />
        </div>
      </section>

      {/* 双人切换检视器（单人自动隐藏） */}
      {state.players.length > 1 && (
        <div className="wh-eg-player-Bar">
          {state.players.map((p, idx) => (
            <button
              key={p.id}
              type="button"
              className={`wh-hud-p-btn ${safeInspectIdx === idx ? 'active' : ''} wh-pbtn-${p.color}`}
              onClick={() => setInspectIdx(idx)}
            >
              <span>{p.name} · 明细与牌阵</span>
            </button>
          ))}
        </div>
      )}

      {/* 4. 因果力逐项账单与本局经历时间轴 */}
      <section className="wh-eg-details-split">
        <div className="wh-eg-card">
          <div className="wh-eg-card-hdr">
            <span className="wh-section-title">因果力来源明细</span>
            <span className="wh-eg-sum-pill">
              <ResourceIcon type="karma" size={15} />
              <b>{inspectScore.totalVp}</b>
            </span>
          </div>

          <div className="wh-eg-breakdown-list">
            <div className="wh-eg-bd-row">
              <span className="wh-eg-bd-pts">+{inspectScore.expValueVp}</span>
              <ResourceIcon type="expValue" size={15} />
              <span className="wh-eg-bd-name">终局实验价值</span>
            </div>

            {scoringNodes.map((nd) => (
              <div key={nd.id} className="wh-eg-bd-row">
                <span className="wh-eg-bd-pts">+{nd.vp}</span>
                <ResourceIcon type="route" size={14} />
                <span className="wh-eg-bd-name">{nd.name}</span>
                <span className={`wh-node-ring-tag wh-nrt-${nd.ring}`}>
                  {nd.ring === 3 ? '中枢' : '中环'}
                </span>
              </div>
            ))}

            {outerCount > 0 && (
              <div className="wh-eg-bd-row wh-eg-bd-muted">
                <span className="wh-eg-bd-pts is-zero">0</span>
                <ResourceIcon type="route" size={14} />
                <span className="wh-eg-bd-name">外环探索节点 ×{outerCount}</span>
                <span className="wh-node-ring-tag wh-nrt-1">外环</span>
              </div>
            )}

            {playerMilestones.map(
              (ms) =>
                ms && (
                  <div key={ms.id} className="wh-eg-bd-row">
                    <span className="wh-eg-bd-pts">+{ms.vp}</span>
                    {ms.iconTag && <TagMedallion tag={ms.iconTag} size={15} />}
                    <span className="wh-eg-bd-name">里程碑 · {ms.name}</span>
                  </div>
                )
            )}

            {playerAwardResults.map((aw) => (
              <div key={aw.name} className="wh-eg-bd-row">
                <span className="wh-eg-bd-pts">+{aw.pts}</span>
                <ResourceIcon type="karma" size={14} />
                <span className="wh-eg-bd-name">奖项 · {aw.name}</span>
                <span className="wh-eg-bd-meta">{aw.detail}</span>
              </div>
            ))}

            {scoredCards.map(({ card, pts }) => {
              const tokCnt = inspectPlayer.cardTokens[card.id]
              return (
                <div key={card.id} className="wh-eg-bd-row">
                  <span
                    className={`wh-eg-bd-pts ${pts < 0 ? 'is-neg' : ''}`}
                  >
                    {pts > 0 ? `+${pts}` : pts}
                  </span>
                  <span className={`wh-mini-card wh-mc-${card.type} wh-eg-mc-dot`} />
                  <span className="wh-eg-bd-name">{card.name}</span>
                  {card.hasItemTokens && tokCnt !== undefined && (
                    <span className="wh-eg-bd-meta">
                      {card.tokenName ?? '标记'} {tokCnt}
                    </span>
                  )}
                </div>
              )
            })}
          </div>

          <div className="wh-eg-stat-chips">
            <span>常驻牌 {inspectPlayer.inPlayBlues.length}</span>
            <span>即时牌 {inspectPlayer.inPlayGreens.length}</span>
            <span>事件牌 {inspectPlayer.settledEvents.length}</span>
            <span>
              节点 {ownedNodes.length}（外{outerCount}/中{midCount}/枢{coreCount}）
            </span>
            <span>常驻关系 {activeSeatsCount}</span>
            <span>外围访问 {inspectStats?.autonomyVisits ?? 0}</span>
            <span>耗费体力 {inspectStats?.staminaSpent ?? 0}</span>
            <span>损耗理智 {inspectStats?.sanityLost ?? 0}</span>
          </div>
        </div>

        <div className="wh-eg-card">
          <div className="wh-eg-card-hdr">
            <span className="wh-section-title">本局破局经历</span>
          </div>

          {playerMoments.length > 0 ? (
            <div className="wh-eg-timeline">
              {playerMoments.map((m, idx) => (
                <div key={idx} className={`wh-eg-tl-item wh-tl-${m.kind}`}>
                  <span className="wh-eg-tl-day">D{m.day}</span>
                  <span className="wh-eg-tl-text">{m.text}</span>
                </div>
              ))}
            </div>
          ) : (
            <div className="wh-eg-timeline">
              {state.logs.slice(-10).map((ln, idx) => (
                <div key={idx} className="wh-eg-tl-item">
                  <span className="wh-eg-tl-text">{ln}</span>
                </div>
              ))}
            </div>
          )}
        </div>
      </section>

      {/* 5. 终局桌面现场复盘（版图 / 牌阵 / 完整行动记录） */}
      <section className="wh-eg-card">
        <div className="wh-eg-card-hdr">
          <div className="wh-eg-mini-tabs">
            <button
              type="button"
              className={`wh-eg-tab-btn ${reviewTab === 'board' ? 'active' : ''}`}
              onClick={() => setReviewTab('board')}
            >
              终局版图与面板
            </button>
            <button
              type="button"
              className={`wh-eg-tab-btn ${reviewTab === 'cards' ? 'active' : ''}`}
              onClick={() => setReviewTab('cards')}
            >
              已出卡牌 {allPlayedCardIds.length}
            </button>
            <button
              type="button"
              className={`wh-eg-tab-btn ${reviewTab === 'logs' ? 'active' : ''}`}
              onClick={() => setReviewTab('logs')}
            >
              完整记录 {state.logs.length}
            </button>
          </div>
        </div>

        {reviewTab === 'board' && (
          <div className="wh-mt-8">
            <HudPanel
              state={state}
              viewingPlayer={inspectPlayer}
              viewingIndex={safeInspectIdx}
              currentKarma={inspectScore.totalVp}
              canActNow={false}
              config={config}
              onSelectViewingPlayer={(idx) => setInspectIdx(idx)}
            />
            <div className="wh-board-split">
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
                  activePlayer={inspectPlayer}
                  config={config}
                />
              </div>
            </div>
          </div>
        )}

        {reviewTab === 'cards' && (
          <div className="wh-mt-8">
            {allPlayedCardIds.length === 0 ? (
              <div className="wh-empty-zone-hint">本局未打出卡牌</div>
            ) : (
              <div className="wh-cards-grid">
                {allPlayedCardIds.map((cid) => {
                  const c = CARD_MAP[cid]
                  if (!c) return null
                  return (
                    <ProjectCardView
                      key={cid}
                      card={c}
                      tokensOnCard={
                        c.hasItemTokens ? inspectPlayer.cardTokens[cid] ?? 0 : undefined
                      }
                    />
                  )
                })}
              </div>
            )}
          </div>
        )}

        {reviewTab === 'logs' && (
          <div className="wh-log-box wh-mt-8">
            <div className="wh-log-list wh-eg-full-log">
              {state.logs.map((line, i) => (
                <div key={i} className="wh-log-line">
                  {line}
                </div>
              ))}
            </div>
          </div>
        )}
      </section>
    </div>
  )
}
