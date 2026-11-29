import React from 'react'
import { calculateScores } from '../engine/gameEngine'
import { BalanceConfig, GameState } from '../types/game'
import { ResourceIcon, TreeEmblem } from './Icons'

export const EndgameScreen: React.FC<{
  state: GameState
  config: BalanceConfig
  onBackToDeckBox: () => void
  onRematch: () => void
}> = ({ state, config, onBackToDeckBox, onRematch }) => {
  const scores = calculateScores(state, config)
  const sorted = [...scores].sort((a, b) => b.totalVp - a.totalVp)

  const getSoloRank = (vp: number) => {
    for (const r of config.soloRankThresholds) {
      if (vp >= r.minVp) return r.rank
    }
    return 'C'
  }

  return (
    <div className="wh-screen-shell">
      <div className="wh-endgame-card">
        <div className="wh-endgame-banner">
          <TreeEmblem size={28} />
          <div>
            <h2>
              {state.escapeSucceeded
                ? '冲破白屋 · 越狱达成'
                : '封锁合拢 · 越狱失败'}
            </h2>
            <div className="wh-endgame-sub">
              DAY {state.day} · 路线 {state.tracks.route}/{config.routeMax} · 权限{' '}
              {state.tracks.authority}/{config.authorityMax} · 混乱{' '}
              {state.tracks.chaos}/{config.chaosMax}
            </div>
          </div>

          {state.mode === 'solo' && (
            <div className="wh-rank-stamp">
              {state.escapeSucceeded ? `评级 ${getSoloRank(sorted[0].totalVp)}` : '未通关'}
            </div>
          )}

          {state.mode === 'pvp' && sorted.length === 2 && (
            <div className="wh-rank-stamp">
              {sorted[0].totalVp === sorted[1].totalVp
                ? '平局'
                : `${sorted[0].playerName} 获胜`}
            </div>
          )}
        </div>

        <table className="wh-score-table">
          <thead>
            <tr>
              <th>实验体</th>
              <th>实验价值</th>
              <th>地图节点</th>
              <th>已出卡牌</th>
              <th>里程碑与奖项</th>
              <th>
                <ResourceIcon type="karma" size={16} /> 总因果力
              </th>
            </tr>
          </thead>
          <tbody>
            {sorted.map((s) => (
              <tr key={s.playerId}>
                <td>
                  <b>{s.playerName}</b>
                </td>
                <td>{s.expValueVp}</td>
                <td>{s.mapNodesVp}</td>
                <td>{s.cardsVp}</td>
                <td>{s.milestonesVp + s.awardsVp}</td>
                <td className="wh-total-vp-cell">{s.totalVp}</td>
              </tr>
            ))}
          </tbody>
        </table>

        <div className="wh-endgame-actions">
          <button
            type="button"
            className="wh-btn wh-btn-outline wh-btn-lg"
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
      </div>
    </div>
  )
}
