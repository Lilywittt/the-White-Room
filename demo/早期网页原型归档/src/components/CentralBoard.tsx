import React from 'react'
import { getMapNodeSanityCost } from '../engine/gameEngine'
import { BalanceConfig, GameState, MapNodeDef } from '../types/game'
import { IconSymbolType, ResourceIcon } from './Icons'

/** 在地图 SVG 内部以节点为中心嵌入一枚标准资源图标 */
const MapIcon: React.FC<{
  type: IconSymbolType
  size: number
  dx?: number
  dy?: number
  value?: number | string
}> = ({ type, size, dx = 0, dy = 0, value }) => {
  const isWide = type === 'expValue' || type === 'authority' || type === 'firstPlayer'
  const w = isWide ? Math.round(size * 1.26) : size
  return (
    <g transform={`translate(${dx - w / 2}, ${dy - size / 2})`}>
      <ResourceIcon type={type} size={size} value={value} />
    </g>
  )
}

const RING_COLOR: Record<number, string> = {
  1: '#647c8e',
  2: '#2b72b8',
  3: '#c43652'
}

export const CentralBoard: React.FC<{
  state: GameState
  config: BalanceConfig
  selectableNodeIds: string[]
  onSelectNode: (nodeId: string) => void
}> = ({ state, config, selectableNodeIds, onSelectNode }) => {
  const selectableSet = new Set(selectableNodeIds)

  // 生成唯一无向连线对
  const edges: [MapNodeDef, MapNodeDef][] = []
  const seenEdge = new Set<string>()
  const nodeById = new Map(config.mapNodes.map((n) => [n.id, n]))

  for (const node of config.mapNodes) {
    for (const nbId of node.neighbors) {
      const nb = nodeById.get(nbId)
      if (!nb) continue
      const key = [node.id, nb.id].sort().join('--')
      if (!seenEdge.has(key)) {
        seenEdge.add(key)
        edges.push([node, nb])
      }
    }
  }

  const authRatio = Math.min(1, state.tracks.authority / config.authorityMax)
  const chaosRatio = Math.min(1, state.tracks.chaos / config.chaosMax)
  const arcTotalLen = (184 * Math.PI) / 2

  // 弧形轨道刻度：沿圆心 (310,202) 半径 184 的左右两段圆弧均匀分布
  const arcTicks = (side: 'left' | 'right', steps: number) => {
    const startAng = (Math.atan2(332 - 202, 180 - 310) * 180) / Math.PI
    const endAng = (Math.atan2(72 - 202, 180 - 310) * 180) / Math.PI
    const ticks: { x1: number, y1: number, x2: number, y2: number }[] = []
    for (let i = 1; i < steps; i++) {
      const t = i / steps
      let a: number
      if (side === 'left') {
        a = startAng + (endAng + 360 - startAng) * t
      } else {
        const rs = 180 - startAng
        const re = 180 - endAng
        a = rs - (rs - re + 360) * t
      }
      const rad = (a * Math.PI) / 180
      const r1 = 177
      const r2 = 191
      ticks.push({
        x1: 310 + r1 * Math.cos(rad),
        y1: 202 + r1 * Math.sin(rad),
        x2: 310 + r2 * Math.cos(rad),
        y2: 202 + r2 * Math.sin(rad)
      })
    }
    return ticks
  }

  const renderNodeIcons = (node: MapNodeDef) => {
    const rw = node.reward
    if (!rw) return null
    if (rw.drawCards === 2) {
      return (
        <g>
          <MapIcon type="card" size={13} dx={-4.6} />
          <MapIcon type="card" size={13} dx={4.6} />
        </g>
      )
    }
    if (rw.drawCards === 1 && rw.resourcesGain?.stamina) {
      return (
        <g>
          <MapIcon type="card" size={12} dx={-5} />
          <MapIcon type="stamina" size={13} dx={5} />
        </g>
      )
    }
    if (rw.drawCards === 1) {
      return <MapIcon type="card" size={15} />
    }
    if (rw.sanityGain && rw.resourcesGain?.clue) {
      return (
        <g>
          <MapIcon type="sanity" size={12} dx={-5.2} />
          <MapIcon type="clue" size={12} dx={5.2} />
        </g>
      )
    }
    if (rw.resourcesGain?.psy && rw.resourcesGain?.trust) {
      return (
        <g>
          <MapIcon type="psy" size={12} dx={-5.2} />
          <MapIcon type="trust" size={12} dx={5.2} />
        </g>
      )
    }
    if (rw.resourcesGain?.psy) return <MapIcon type="psy" size={15} />
    if (rw.resourcesGain?.trust) return <MapIcon type="trust" size={15} />
    if (rw.resourcesGain?.stamina) return <MapIcon type="stamina" size={16} />
    return null
  }

  const routeFull = state.tracks.route >= config.routeMax
  const authFull = state.tracks.authority >= config.authorityMax
  const chaosFull = state.tracks.chaos >= config.chaosMax

  return (
    <div
      className="wh-central-board-card"
      style={{
        background:
          'radial-gradient(circle at 50% 52%, rgba(255, 255, 255, 0.9) 0%, rgba(255, 255, 255, 0) 70%), linear-gradient(180deg, #f8fbfd 0%, #eef3f7 100%)',
        borderColor: '#c2cfd8',
        boxShadow: '0 1px 0 rgba(255, 255, 255, 0.94) inset, var(--wh-shadow-2)'
      }}
    >
      <svg
        viewBox="0 0 620 388"
        className="wh-central-svg"
        aria-label="中央三环地图与全局三进度条"
      >
        <defs>
          <radialGradient id="wh-cb-disc" cx="50%" cy="48%" r="55%">
            <stop offset="0%" stopColor="#f2f7fb" />
            <stop offset="70%" stopColor="#e6eff6" />
            <stop offset="100%" stopColor="#dce7f0" />
          </radialGradient>
          <radialGradient id="wh-cb-node" cx="38%" cy="30%" r="76%">
            <stop offset="0%" stopColor="#ffffff" />
            <stop offset="100%" stopColor="#eef3f7" />
          </radialGradient>
          <radialGradient id="wh-cb-core" cx="50%" cy="50%" r="50%">
            <stop offset="0%" stopColor="#c43652" stopOpacity="0.16" />
            <stop offset="100%" stopColor="#c43652" stopOpacity="0.06" />
          </radialGradient>
          <radialGradient id="wh-cb-mid" cx="50%" cy="50%" r="50%">
            <stop offset="55%" stopColor="#2b72b8" stopOpacity="0.05" />
            <stop offset="100%" stopColor="#2b72b8" stopOpacity="0.13" />
          </radialGradient>
          <filter id="wh-cb-node-sh" x="-25%" y="-25%" width="150%" height="150%">
            <feDropShadow dx="0" dy="1.5" stdDeviation="1.6" floodColor="#0f2130" floodOpacity="0.13" />
          </filter>
        </defs>

        {/* 中央浅冰灰蓝建筑平面图纸底盘与精密测绘刻度环 */}
        <circle cx="310" cy="202" r="168" fill="url(#wh-cb-disc)" stroke="#9fb4c6" strokeWidth="1.6" />
        <circle
          cx="310"
          cy="202"
          r="160"
          fill="none"
          stroke="#6a879c"
          strokeOpacity="0.3"
          strokeWidth="5"
          strokeDasharray="1 7.4"
        />
        <line
          x1="146"
          y1="202"
          x2="474"
          y2="202"
          stroke="#8ba2b3"
          strokeOpacity="0.26"
          strokeWidth="1"
          strokeDasharray="3 5"
        />
        <line
          x1="310"
          y1="38"
          x2="310"
          y2="366"
          stroke="#8ba2b3"
          strokeOpacity="0.26"
          strokeWidth="1"
          strokeDasharray="3 5"
        />

        {/* 顶部【路线】进度标 */}
        <g transform="translate(310, 20)">
          <rect
            x="-66"
            y="-13"
            width="132"
            height="26"
            rx="13"
            fill={routeFull ? '#dff3eb' : '#ffffff'}
            stroke="#1d8a6c"
            strokeWidth="1.5"
          />
          <MapIcon type="route" size={18} dx={-46} />
          <text x="10" y="4.5" textAnchor="middle" fontSize="12" fontWeight="800" fill="#125843">
            路线 {state.tracks.route} / {config.routeMax}
          </text>
        </g>

        {/* 左侧【权限】弧形进度轨 */}
        <path
          d="M 180 332 A 184 184 0 0 1 180 72"
          fill="none"
          stroke="#d3dfe8"
          strokeWidth="12"
          strokeLinecap="round"
        />
        {authRatio > 0 && (
          <path
            d="M 180 332 A 184 184 0 0 1 180 72"
            fill="none"
            stroke="#2b72b8"
            strokeWidth="12"
            strokeLinecap="round"
            strokeDasharray={`${authRatio * arcTotalLen} ${arcTotalLen}`}
            style={{ filter: 'drop-shadow(0 1px 3px rgba(43,114,184,0.32))' }}
          />
        )}
        {arcTicks('left', config.authorityMax).map((t, i) => (
          <line key={`at-${i}`} {...t} stroke="#f6f9fc" strokeWidth="1.8" />
        ))}
        {[
          { at: [131, 245], req: config.midRingAuthorityReq, color: '#2b72b8', textColor: '#1b5590' },
          { at: [136, 142], req: config.coreRingAuthorityReq, color: '#c43652', textColor: '#9c213b' }
        ].map((lk) => {
          const open = state.tracks.authority >= lk.req
          return (
            <g key={lk.req} transform={`translate(${lk.at[0]}, ${lk.at[1]})`}>
              <circle
                r="11.5"
                fill={open ? '#e5f5ee' : '#ffffff'}
                stroke={open ? '#1d8a6c' : lk.color}
                strokeWidth="1.6"
              />
              <MapIcon type="authority" size={12} />
              <text
                x="-19"
                y="4"
                textAnchor="end"
                fontSize="10.5"
                fontWeight="800"
                fill={open ? '#14684d' : lk.textColor}
              >
                {lk.req}
              </text>
            </g>
          )
        })}
        <g transform="translate(166, 356)">
          <rect
            x="-48"
            y="-12"
            width="96"
            height="24"
            rx="12"
            fill={authFull ? '#e2eefb' : '#ffffff'}
            stroke="#2b72b8"
            strokeWidth="1.5"
          />
          <MapIcon type="authority" size={13} dx={-30} />
          <text x="8" y="4.2" textAnchor="middle" fontSize="11.5" fontWeight="800" fill="#184778">
            权限 {state.tracks.authority}/{config.authorityMax}
          </text>
        </g>

        {/* 右侧【混乱】弧形进度轨 */}
        <path
          d="M 440 332 A 184 184 0 0 0 440 72"
          fill="none"
          stroke="#d3dfe8"
          strokeWidth="12"
          strokeLinecap="round"
        />
        {chaosRatio > 0 && (
          <path
            d="M 440 332 A 184 184 0 0 0 440 72"
            fill="none"
            stroke="#c43652"
            strokeWidth="12"
            strokeLinecap="round"
            strokeDasharray={`${chaosRatio * arcTotalLen} ${arcTotalLen}`}
            style={{ filter: 'drop-shadow(0 1px 3px rgba(196,54,82,0.32))' }}
          />
        )}
        {arcTicks('right', config.chaosMax).map((t, i) => (
          <line key={`ct-${i}`} {...t} stroke="#f6f9fc" strokeWidth="1.8" />
        ))}
        {config.chaosTrackBonuses.map((bonus, idx) => {
          const coords: [number, number][] = [
            [489, 245],
            [489, 159],
            [456, 90]
          ]
          const [cx, cy] = coords[idx] ?? [456, 90]
          const iconType: IconSymbolType = bonus.reward.advanceAuthority
            ? 'authority'
            : bonus.reward.resourcesGain?.clue
              ? 'clue'
              : 'stamina'
          const claimed = state.claimedChaosSteps.includes(bonus.step)
          return (
            <g key={bonus.step} transform={`translate(${cx}, ${cy})`} opacity={claimed ? 0.38 : 1}>
              <circle r="11" fill="#ffffff" stroke="#c43652" strokeWidth="1.5" />
              <MapIcon type={iconType} size={iconType === 'authority' ? 11 : 13} />
              <text x="18" y="4" fontSize="10.5" fontWeight="800" fill="#9c213b">
                {bonus.step}
              </text>
            </g>
          )
        })}
        <g transform="translate(454, 356)">
          <rect
            x="-48"
            y="-12"
            width="96"
            height="24"
            rx="12"
            fill={chaosFull ? '#fbe3e8' : '#ffffff'}
            stroke="#c43652"
            strokeWidth="1.5"
          />
          <MapIcon type="chaos" size={14} dx={-30} />
          <text x="8" y="4.2" textAnchor="middle" fontSize="11.5" fontWeight="800" fill="#8f1e35">
            混乱 {state.tracks.chaos}/{config.chaosMax}
          </text>
        </g>

        {/* 同心三环医院建筑分区 */}
        <circle
          cx="310"
          cy="202"
          r="142"
          fill="none"
          stroke="#7b93a5"
          strokeOpacity="0.62"
          strokeWidth="1.3"
          strokeDasharray="5 4"
        />
        <circle
          cx="310"
          cy="202"
          r="88"
          fill="url(#wh-cb-mid)"
          stroke="#2b72b8"
          strokeOpacity="0.72"
          strokeWidth="1.5"
          strokeDasharray="6 4"
        />
        <circle
          cx="310"
          cy="202"
          r="40"
          fill="url(#wh-cb-core)"
          stroke="#c43652"
          strokeOpacity="0.84"
          strokeWidth="1.6"
          strokeDasharray="3.5 3"
        />

        {/* 中环与中枢区域锁指示 */}
        {state.tracks.authority < config.midRingAuthorityReq && (
          <g transform="translate(353, 125)">
            <circle r="9.5" fill="#ffffff" stroke="#2b72b8" strokeWidth="1.3" />
            <MapIcon type="authority" size={10} />
          </g>
        )}
        {state.tracks.authority < config.coreRingAuthorityReq && (
          <g transform="translate(350, 202)">
            <circle r="9.5" fill="#ffffff" stroke="#c43652" strokeWidth="1.3" />
            <MapIcon type="authority" size={10} />
          </g>
        )}

        {/* 拓扑走廊连线（衬底白边 + 高对比建筑通道线） */}
        {edges.map(([a, b]) => {
          const sameRing = a.ring === b.ring && a.ring !== 3
          const lit =
            Boolean(state.mapNodeOwners[a.id] || a.isStartAnchor) &&
            Boolean(state.mapNodeOwners[b.id] || b.isStartAnchor)
          return (
            <g key={`${a.id}-${b.id}`}>
              <line
                x1={a.x}
                y1={a.y}
                x2={b.x}
                y2={b.y}
                stroke="#f6f9fc"
                strokeOpacity="0.88"
                strokeWidth={sameRing ? 3.8 : 4.4}
                strokeLinecap="round"
              />
              <line
                x1={a.x}
                y1={a.y}
                x2={b.x}
                y2={b.y}
                stroke={lit ? '#138784' : sameRing ? '#6d8597' : '#4b687d'}
                strokeOpacity={lit ? 0.96 : sameRing ? 0.74 : 0.88}
                strokeWidth={lit ? 2.9 : sameRing ? 1.9 : 2.35}
                strokeLinecap="round"
              />
            </g>
          )
        })}

        {/* 三环区域名 */}
        <text x="264" y="76" fontSize="10.5" fontWeight="800" fill="#4c6375" letterSpacing="2">
          外环
        </text>
        <text x="270" y="138" fontSize="10.5" fontWeight="800" fill="#1f5a96" letterSpacing="2">
          中环
        </text>
        <text
          x="286"
          y="205"
          textAnchor="middle"
          fontSize="9.5"
          fontWeight="900"
          fill="#9c213b"
          letterSpacing="1"
        >
          中枢
        </text>

        {/* 节点 */}
        {config.mapNodes.map((node) => {
          if (node.isStartAnchor) {
            const isBlue = node.isStartAnchor === 'p1'
            const c = isBlue ? '#2f6fb2' : '#bd4479'
            return (
              <g key={node.id} transform={`translate(${node.x}, ${node.y})`}>
                <title>{node.name}</title>
                <circle r="19" fill={c} fillOpacity="0.14" />
                <circle
                  r="15"
                  fill="#ffffff"
                  stroke={c}
                  strokeWidth="2.5"
                  filter="url(#wh-cb-node-sh)"
                />
                <circle r="6.2" fill={c} />
                <circle r="2.2" fill="#ffffff" />
              </g>
            )
          }

          const ownerId = state.mapNodeOwners[node.id]
          const owner = state.players.find((p) => p.id === ownerId)
          const isSelectable = selectableSet.has(node.id)
          const sanPenalty = getMapNodeSanityCost(state, node, config)
          const radius = node.ring === 3 ? 18 : node.ring === 2 ? 16.5 : 15.5

          const ownerColor =
            owner?.color === 'blue' ? '#2f6fb2' : owner?.color === 'pink' ? '#bd4479' : null
          const baseStroke = ownerColor ?? RING_COLOR[node.ring] ?? '#647c8e'

          return (
            <g
              key={node.id}
              transform={`translate(${node.x}, ${node.y})`}
              className={isSelectable ? 'wh-map-node-selectable' : 'wh-map-node'}
              onClick={isSelectable ? () => onSelectNode(node.id) : undefined}
            >
              <title>{node.name}</title>
              {isSelectable && (
                <circle
                  className="wh-node-halo"
                  r={radius + 6}
                  fill="#138784"
                  fillOpacity="0.14"
                  stroke="#138784"
                  strokeWidth="2"
                  strokeDasharray="4 3"
                />
              )}
              {ownerColor && <circle r={radius + 4} fill={ownerColor} fillOpacity="0.2" />}
              <circle
                className="wh-node-disc"
                r={radius}
                fill="url(#wh-cb-node)"
                stroke={isSelectable ? '#138784' : baseStroke}
                strokeWidth={owner ? 3 : 2.2}
                filter="url(#wh-cb-node-sh)"
              />
              {ownerColor && (
                <circle r={radius - 3.2} fill="none" stroke={ownerColor} strokeOpacity="0.45" strokeWidth="1" />
              )}
              {renderNodeIcons(node)}

              {/* 终局因果力角标 */}
              {(node.vp ?? 0) > 0 && (
                <g transform={`translate(${radius * 0.74}, ${-radius * 0.74})`}>
                  <circle r="7.2" fill="#101b22" stroke="#ffd98a" strokeWidth="1.1" />
                  <text
                    x="0"
                    y="3"
                    textAnchor="middle"
                    fontSize="8.5"
                    fontWeight="800"
                    fill="#ffe08a"
                  >
                    {node.vp}
                  </text>
                </g>
              )}

              {/* 越权扣理智角标 */}
              {!owner && sanPenalty > 0 && (
                <g transform={`translate(0, ${radius + 8.5})`}>
                  <rect
                    x="-17"
                    y="-7"
                    width="34"
                    height="14"
                    rx="7"
                    fill="#eef8f7"
                    stroke="#5cb8b2"
                    strokeWidth="1.1"
                  />
                  <MapIcon type="sanity" size={10} dx={-9} />
                  <text
                    x="4"
                    y="3.2"
                    textAnchor="middle"
                    fontSize="8.5"
                    fontWeight="800"
                    fill="#0d5c59"
                  >
                    -{sanPenalty}
                  </text>
                </g>
              )}
            </g>
          )
        })}
      </svg>
    </div>
  )
}
