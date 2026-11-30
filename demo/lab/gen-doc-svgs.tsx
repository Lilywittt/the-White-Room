/**
 * 由实机 Icons.tsx、CentralBoard.tsx 与 balanceConfig.ts 直接渲染生成
 * 《白屋总纲（系统策划）.md》全部 8 张标准矢量图例（.assets/white_house_*.svg）
 * 运行：npx vite-node lab/gen-doc-svgs.tsx
 */
import fs from 'node:fs'
import path from 'node:path'
import React from 'react'
import { renderToStaticMarkup } from 'react-dom/server'
import { CentralBoard } from '../src/components/CentralBoard'
import {
  ATTR_LABELS,
  ATTR_TO_RES,
  IconSymbolType,
  RES_LABELS,
  ResourceIcon,
  TAG_LABELS,
  TagMedallion,
  TreeEmblem
} from '../src/components/Icons'
import { BALANCE_CONFIG } from '../src/data/balanceConfig'
import { CARDS, ROLES, TALENTS } from '../src/data/cards'
import { AttributeKey, AutonomyPanelDef, CardDef, CardTag, GameState, ResourceKey } from '../src/types/game'

const DEMO_ROOT = path.resolve(__dirname, '..')
const ASSETS_DIR = path.resolve(DEMO_ROOT, '..', '.assets')
const FONT = "system-ui, -apple-system, 'Noto Sans SC', 'Microsoft YaHei UI', 'Microsoft YaHei', sans-serif"
const MONO = "ui-monospace, SFMono-Regular, 'Bahnschrift', 'Segoe UI', monospace"

/** 在 SVG 坐标 (cx, cy) 居中放置一枚实机 ResourceIcon */
const PlaceIcon: React.FC<{
  type: IconSymbolType
  size: number
  cx: number
  cy: number
  value?: number | string
  discounted?: boolean
}> = ({ type, size, cx, cy, value, discounted }) => {
  const isWide = type === 'expValue' || type === 'authority' || type === 'firstPlayer'
  const w = isWide ? Math.round(size * 1.26) : size
  return (
    <g transform={`translate(${(cx - w / 2).toFixed(1)}, ${(cy - size / 2).toFixed(1)})`}>
      <ResourceIcon type={type} size={size} value={value} discounted={discounted} />
    </g>
  )
}

/** 在 SVG 坐标 (cx, cy) 居中放置一枚实机 TagMedallion */
const PlaceTag: React.FC<{
  tag: CardTag | 'none'
  size: number
  cx: number
  cy: number
}> = ({ tag, size, cx, cy }) => (
  <g transform={`translate(${(cx - size / 2).toFixed(1)}, ${(cy - size / 2).toFixed(1)})`}>
    <TagMedallion tag={tag} size={size} showTitle={false} />
  </g>
)

/** 实机同款深石板临床监护仪刻度槽（纯 SVG 版，对应 ProductionBox） */
const SvgAttrBox: React.FC<{
  attr: AttributeKey
  amount: number
  cx: number
  cy: number
  compact?: boolean
}> = ({ attr, amount, cx, cy, compact = false }) => {
  const res = ATTR_TO_RES[attr]
  const sign = amount >= 0 ? `+${amount}` : `${amount}`
  const w = compact ? (attr === 'physique' ? 28 : 38) : attr === 'physique' ? 34 : 46
  const h = compact ? 22 : 26
  return (
    <g transform={`translate(${(cx - w / 2).toFixed(1)}, ${(cy - h / 2).toFixed(1)})`}>
      <rect
        width={w}
        height={h}
        rx="4"
        fill="#13202b"
        stroke="#64748b"
        strokeWidth="1.1"
      />
      <line x1="3" y1={h - 3.2} x2={w - 3} y2={h - 3.2} stroke="#38bdf8" strokeOpacity="0.35" strokeWidth="1" strokeDasharray="2 2" />
      {attr === 'physique' ? (
        <PlaceIcon type="stamina" size={compact ? 17 : 20} cx={w / 2} cy={h / 2 - 0.5} value={sign} />
      ) : (
        <>
          <text
            x={compact ? 10.5 : 13}
            y={h / 2 + 3.6}
            textAnchor="middle"
            fontSize={compact ? '9.5' : '10.8'}
            fontWeight="900"
            fontFamily={MONO}
            fill={amount < 0 ? '#fda4af' : '#f8fafc'}
          >
            {sign}
          </text>
          <PlaceIcon type={res} size={compact ? 13 : 16} cx={w - (compact ? 9.5 : 11.5)} cy={h / 2 - 0.3} />
        </>
      )}
    </g>
  )
}

/** 实机冷青蓝主动转换箭头（纯 SVG 居中） */
const SvgArrow: React.FC<{ cx: number, cy: number, scale?: number, muted?: boolean }> = ({
  cx,
  cy,
  scale = 1,
  muted = false
}) => {
  const col = muted ? '#647c8e' : '#0284c7'
  return (
    <g transform={`translate(${cx}, ${cy}) scale(${scale})`}>
      <line x1="-8.5" y1="0" x2="4.8" y2="0" stroke={col} strokeWidth="2.3" strokeLinecap="round" />
      <polygon points="2.5,-4.4 9.2,0 2.5,4.4" fill={col} />
    </g>
  )
}

/** 临床冷灰蓝坐标方格纸外框底板 */
const ClinicalBackdrop: React.FC<{ w: number, h: number, gridId: string }> = ({ w, h, gridId }) => (
  <>
    <defs>
      <linearGradient id={`${gridId}-bg`} x1="0" y1="0" x2="0" y2="1">
        <stop offset="0%" stopColor="#eef3f7" />
        <stop offset="100%" stopColor="#e1eaf0" />
      </linearGradient>
      <pattern id={gridId} width="24" height="24" patternUnits="userSpaceOnUse">
        <path d="M 24 0 L 0 0 0 24" fill="none" stroke="#9fb3c2" strokeOpacity="0.22" strokeWidth="0.8" />
      </pattern>
    </defs>
    <rect x="3" y="3" width={w - 6} height={h - 6} rx="10" fill={`url(#${gridId}-bg)`} stroke="#b8c7d4" strokeWidth="1.4" />
    <rect x="3" y="3" width={w - 6} height={h - 6} rx="10" fill={`url(#${gridId})`} />
  </>
)

/** 深石板监护仪标题栏 */
const SlateBar: React.FC<{
  x: number
  y: number
  w: number
  h?: number
  title: string
  badgeNum?: string
  accent?: string
}> = ({ x, y, w, h = 26, title, badgeNum, accent = '#138784' }) => (
  <g transform={`translate(${x}, ${y})`}>
    <rect width={w} height={h} rx="6" fill="#121e27" />
    <rect x="0" y="0" width="4.5" height={h} rx="2" fill={accent} />
    {badgeNum ? (
      <>
        <circle cx="19" cy={h / 2} r="8" fill={accent} />
        <text x="19" y={h / 2 + 3.6} textAnchor="middle" fontSize="9.8" fontWeight="900" fontFamily={MONO} fill="#ffffff">
          {badgeNum}
        </text>
        <text x="34" y={h / 2 + 4.2} fontSize="11.5" fontWeight="800" fill="#f1f5f9">
          {title}
        </text>
      </>
    ) : (
      <text x="14" y={h / 2 + 4.2} fontSize="11.5" fontWeight="800" fill="#f1f5f9">
        {title}
      </text>
    )}
  </g>
)

/** 三色牌面插画窗（严格对齐 CardView.tsx：绿牌体征格曲线 / 蓝牌深石板发光波形 / 红牌扩散警报环 + 居中主标志） */
const SvgCardArtWindow: React.FC<{
  type: CardDef['type']
  tag: CardTag | 'none'
  x: number
  y: number
  w: number
  h: number
  ribbon?: string
}> = ({ type, tag, x, y, w, h, ribbon }) => {
  const isBlue = type === 'blue'
  const isGreen = type === 'green'
  const bg = isBlue ? '#0f1d26' : isGreen ? '#edf8f4' : '#fdf1f3'
  const border = isBlue ? '#274556' : isGreen ? '#a7dcc9' : '#f3bcc6'
  return (
    <g transform={`translate(${x}, ${y})`}>
      <rect width={w} height={h} rx="5" fill={bg} stroke={border} strokeWidth="1.2" />
      {isGreen && (
        <g fill="none" strokeLinecap="round" strokeLinejoin="round">
          <line x1="0" y1={h * 0.33} x2={w} y2={h * 0.33} stroke="#1d8a6c" strokeOpacity="0.1" />
          <line x1="0" y1={h * 0.67} x2={w} y2={h * 0.67} stroke="#1d8a6c" strokeOpacity="0.1" />
          <path
            d={`M0,${h * 0.62} H${w * 0.2} L${w * 0.25},${h * 0.42} L${w * 0.29},${h * 0.74} L${w * 0.33},${h * 0.56} L${w * 0.37},${h * 0.62} H${w * 0.65} L${w * 0.7},${h * 0.4} L${w * 0.74},${h * 0.76} L${w * 0.78},${h * 0.55} L${w * 0.82},${h * 0.62} H${w}`}
            stroke="#1d8a6c"
            strokeOpacity="0.42"
            strokeWidth="1.4"
          />
          <circle cx={w / 2} cy={h / 2 + (ribbon ? 4 : 0)} r={Math.min(w, h) * 0.34} stroke="#1d8a6c" strokeOpacity="0.18" />
        </g>
      )}
      {isBlue && (
        <g fill="none" strokeLinecap="round" strokeLinejoin="round">
          <line x1="0" y1={h * 0.22} x2={w} y2={h * 0.22} stroke="#46d6c9" strokeOpacity="0.14" />
          <line x1="0" y1={h * 0.8} x2={w} y2={h * 0.8} stroke="#46d6c9" strokeOpacity="0.14" />
          <path
            d={`M0,${h * 0.55} H${w * 0.16} L${w * 0.21},${h * 0.28} L${w * 0.25},${h * 0.76} L${w * 0.29},${h * 0.44} L${w * 0.33},${h * 0.55} H${w * 0.67} L${w * 0.72},${h * 0.28} L${w * 0.76},${h * 0.76} L${w * 0.8},${h * 0.44} L${w * 0.84},${h * 0.55} H${w}`}
            stroke="#46d6c9"
            strokeOpacity="0.65"
            strokeWidth="1.5"
          />
          <circle cx={w / 2} cy={h / 2 + (ribbon ? 4 : 0)} r={Math.min(w, h) * 0.35} stroke="#46d6c9" strokeOpacity="0.22" />
        </g>
      )}
      {type === 'red' && (
        <g fill="none">
          <circle cx={w / 2} cy={h / 2 + (ribbon ? 4 : 0)} r={Math.min(w, h) * 0.31} stroke="#c13a50" strokeOpacity="0.34" strokeWidth="1.2" />
          <circle cx={w / 2} cy={h / 2 + (ribbon ? 4 : 0)} r={Math.min(w, h) * 0.4} stroke="#c13a50" strokeOpacity="0.24" strokeDasharray="3 3" />
          <line x1={w * 0.16} y1={h / 2 + (ribbon ? 4 : 0)} x2={w * 0.3} y2={h / 2 + (ribbon ? 4 : 0)} stroke="#c13a50" strokeOpacity="0.35" strokeWidth="1.2" />
          <line x1={w * 0.7} y1={h / 2 + (ribbon ? 4 : 0)} x2={w * 0.84} y2={h / 2 + (ribbon ? 4 : 0)} stroke="#c13a50" strokeOpacity="0.35" strokeWidth="1.2" />
        </g>
      )}
      {ribbon && (
        <g>
          <rect
            x={w / 2 - 34}
            y="4"
            width="68"
            height="14"
            rx="7"
            fill={isBlue ? '#193242' : '#ffffff'}
            fillOpacity={isBlue ? 0.92 : 0.88}
            stroke={border}
            strokeWidth="0.9"
          />
          <text
            x={w / 2}
            y="13.8"
            textAnchor="middle"
            fontSize="8.8"
            fontWeight="800"
            fill={isBlue ? '#7ee8df' : isGreen ? '#0f6a50' : '#a1253b'}
          >
            {ribbon}
          </text>
        </g>
      )}
      <PlaceTag tag={tag} size={h >= 64 ? 36 : 22} cx={w / 2} cy={h / 2 + (ribbon ? 5 : 0)} />
    </g>
  )
}

function writeSvg(filename: string, node: React.ReactElement) {
  let markup = renderToStaticMarkup(node)
  if (!markup.includes('xmlns=')) {
    markup = markup.replace('<svg ', '<svg xmlns="http://www.w3.org/2000/svg" ')
  }
  fs.writeFileSync(path.join(ASSETS_DIR, filename), markup + '\n', 'utf-8')
  console.log('Generated:', filename, `(${(markup.length / 1024).toFixed(1)} KB)`)
}

/* ==================== 1. white_house_board.svg（直接由实机 CentralBoard 渲染） ==================== */
function buildBoardSvg() {
  const st = {
    tracks: { route: 2, authority: 2, chaos: 3 },
    mapNodeOwners: { o_nw: 'p1', o_se: 'p2' },
    claimedChaosSteps: [],
    players: []
  } as unknown as GameState
  const html = renderToStaticMarkup(
    <CentralBoard
      state={st}
      config={BALANCE_CONFIG}
      selectableNodeIds={[]}
      onSelectNode={() => {}}
    />
  )
  // 提取内部 <svg ...>...</svg> 并补上临床浅瓷边框背景与标准宽高
  const m = html.match(/<svg[\s\S]*<\/svg>/)
  if (!m) throw new Error('Failed to extract CentralBoard SVG')
  let inner = m[0]
    .replace(/class="[^"]*"/g, '')
    .replace(/style="[^"]*"/g, '')
    .replace(
      '<svg viewBox="0 0 620 388"',
      `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 620 388" width="620" height="388" font-family="${FONT}"`
    )
  // 在首个 <defs> 前加干净冷瓷圆角底板
  inner = inner.replace(
    '<defs>',
    '<rect x="3" y="3" width="614" height="382" rx="12" fill="#f3f7fa" stroke="#c2cfd8" stroke-width="1.5"/><defs>'
  )
  fs.writeFileSync(path.join(ASSETS_DIR, 'white_house_board.svg'), inner + '\n', 'utf-8')
  console.log('Generated: white_house_board.svg', `(${(inner.length / 1024).toFixed(1)} KB)`)
}

/* ==================== 2. white_house_hud.svg（实机个人面板与零值降噪标志栏） ==================== */
function buildHudSvg() {
  const doors: { attr: AttributeKey, res: ResourceKey, prod: number, stock: number, rate?: string }[] = [
    { attr: 'physique', res: 'stamina', prod: 2, stock: 24 },
    { attr: 'compute', res: 'psy', prod: 1, stock: 3, rate: '1:2' },
    { attr: 'charm', res: 'trust', prod: 1, stock: 2, rate: '1:3' },
    { attr: 'freedom', res: 'opp', prod: 1, stock: 1 },
    { attr: 'perception', res: 'clue', prod: 2, stock: 3 },
    { attr: 'scheme', res: 'hazard', prod: 1, stock: 2 }
  ]
  const allTags: { tag: CardTag, count: number }[] = [
    { tag: 'psy', count: 2 },
    { tag: 'trust', count: 1 },
    { tag: 'clue', count: 2 },
    { tag: 'scheme', count: 0 },
    { tag: 'freedom', count: 1 },
    { tag: 'sanity', count: 0 },
    { tag: 'truth', count: 2 },
    { tag: 'bond', count: 1 },
    { tag: 'outside', count: 0 },
    { tag: 'place', count: 1 },
    { tag: 'item', count: 1 },
    { tag: 'event', count: 2 }
  ]

  const svg = (
    <svg viewBox="0 0 888 164" width="888" height="164" fontFamily={FONT}>
      <ClinicalBackdrop w={888} h={164} gridId="hud-grid" />

      {/* 顶部角色与天赋页签 */}
      <g transform="translate(14, 8)">
        <rect width="128" height="22" rx="5" fill="#121e27" />
        <g transform="translate(9, 3)">
          <TreeEmblem size={16} />
        </g>
        <text x="31" y="15" fontSize="10.2" fontWeight="800" fill="#f8fafc">51号 · 单小林</text>

        <rect x="134" y="2" width="82" height="20" rx="5" fill="#ffffff" stroke="#c5d2dc" strokeWidth="1.1" />
        <PlaceTag tag="psy" size={13} cx={146} cy={12} />
        <text x="181" y="15.2" textAnchor="middle" fontSize="9.5" fontWeight="700" fill="#334155">隔墙倾听</text>

        <rect x="222" y="2" width="82" height="20" rx="5" fill="#ffffff" stroke="#c5d2dc" strokeWidth="1.1" />
        <PlaceTag tag="clue" size={13} cx={234} cy={12} />
        <text x="269" y="15.2" textAnchor="middle" fontSize="9.5" fontWeight="700" fill="#334155">走廊默记</text>
      </g>

      {/* 主面板外框 */}
      <rect x="10" y="28" width="868" height="128" rx="8" fill="#ffffff" stroke="#bccad6" strokeWidth="1.4" />

      {/* 左侧深石板回合与先手锚点块 */}
      <g transform="translate(18, 36)">
        <rect width="66" height="74" rx="6" fill="#121e27" />
        <text x="33" y="19" textAnchor="middle" fontSize="10" fontWeight="800" fontFamily={MONO} fill="#94a3b8">DAY 3</text>
        <line x1="10" y1="26" x2="56" y2="26" stroke="#283b4a" />
        <PlaceIcon type="firstPlayer" size={18} cx={33} cy={43} />
        <text x="33" y="64" textAnchor="middle" fontSize="9.5" fontWeight="700" fill="#e2e8f0">先手</text>
      </g>

      {/* 核心状态 1：实验价值 */}
      <g transform="translate(90, 36)">
        <rect width="66" height="74" rx="6" fill="#f8fafc" stroke="#cbd5e1" strokeWidth="1.2" />
        <text x="33" y="15" textAnchor="middle" fontSize="9.5" fontWeight="800" fill="#334155">实验价值</text>
        <PlaceIcon type="expValue" size={22} cx={33} cy={36} />
        <text x="33" y="64" textAnchor="middle" fontSize="13.5" fontWeight="900" fontFamily={MONO} fill="#0f172a">23</text>
      </g>

      {/* 核心状态 2：理智 */}
      <g transform="translate(162, 36)">
        <rect width="68" height="74" rx="6" fill="#f4fbfa" stroke="#99dfd5" strokeWidth="1.2" />
        <PlaceIcon type="sanity" size={15} cx={18} cy={12} />
        <text x="41" y="15.5" textAnchor="middle" fontSize="9.5" fontWeight="800" fill="#0f766e">理智</text>
        <text x="34" y="42" textAnchor="middle" fontSize="12" fontWeight="900" fontFamily={MONO} fill="#0f172a">70/100</text>
        <g transform="translate(9, 54)">
          {[0, 1, 2, 3, 4].map((k) => (
            <rect key={k} x={k * 10.2} y="0" width="8.6" height="5.5" rx="1.2" fill={k < 4 ? '#0d9488' : '#cceee9'} />
          ))}
        </g>
      </g>

      {/* 核心状态 3：羁绊 */}
      <g transform="translate(236, 36)">
        <rect width="68" height="74" rx="6" fill="#fdf6f9" stroke="#f1bfd4" strokeWidth="1.2" />
        <PlaceIcon type="bond" size={14} cx={18} cy={12} />
        <text x="41" y="15.5" textAnchor="middle" fontSize="9.5" fontWeight="800" fill="#9d174d">羁绊</text>
        <text x="34" y="42" textAnchor="middle" fontSize="12" fontWeight="900" fontFamily={MONO} fill="#0f172a">40/100</text>
        <g transform="translate(9, 54)">
          {[0, 1, 2, 3, 4].map((k) => (
            <rect key={k} x={k * 10.2} y="0" width="8.6" height="5.5" rx="1.2" fill={k < 2 ? '#db2777' : '#f7d6e4'} />
          ))}
        </g>
      </g>

      <line x1="311" y1="36" x2="311" y2="110" stroke="#d5dfe7" strokeDasharray="3 2" />

      {/* 六门：人物属性刻度槽 -> 现成资源库存 */}
      {doors.map((d, idx) => {
        const x = 318 + idx * 75
        return (
          <g key={d.attr} transform={`translate(${x}, 36)`}>
            <rect width="70" height="74" rx="6" fill="#f8fbfd" stroke="#d4e0e9" strokeWidth="1.1" />
            <text x="14" y="14" fontSize="8.8" fontWeight="700" fill="#64748b">{ATTR_LABELS[d.attr]}</text>
            {d.rate && (
              <g transform="translate(41, 4)">
                <rect width="24" height="12" rx="3" fill="#e8eff5" />
                <text x="12" y="9.2" textAnchor="middle" fontSize="8" fontWeight="800" fontFamily={MONO} fill="#334155">{d.rate}</text>
              </g>
            )}
            <SvgAttrBox attr={d.attr} amount={d.prod} cx={35} cy={31} compact={true} />
            <line x1="8" y1="46" x2="62" y2="46" stroke="#e4ecf2" />
            <PlaceIcon type={d.res} size={17} cx={18} cy={59.5} />
            <text x="32" y="57" fontSize="8" fontWeight="700" fill="#64748b">{RES_LABELS[d.res]}</text>
            <text x="58" y="66" textAnchor="end" fontSize="12" fontWeight="900" fontFamily={MONO} fill="#0f172a">{d.stock}</text>
          </g>
        )
      })}

      {/* 右侧手牌与弃牌堆计数 */}
      <g transform="translate(772, 36)">
        <rect width="96" height="74" rx="6" fill="#f4f8fb" stroke="#cbd8e3" strokeWidth="1.2" />
        <PlaceIcon type="card" size={18} cx={22} cy={22} />
        <text x="38" y="25.5" fontSize="9.5" fontWeight="700" fill="#1e293b">手牌</text>
        <text x="84" y="26" textAnchor="end" fontSize="12" fontWeight="900" fontFamily={MONO} fill="#0f172a">5</text>
        <line x1="10" y1="38" x2="86" y2="38" stroke="#dde6ee" />
        <PlaceIcon type="discard" size={18} cx={22} cy={55} />
        <text x="38" y="58.5" fontSize="9.5" fontWeight="700" fill="#64748b">弃牌堆</text>
        <text x="84" y="59" textAnchor="end" fontSize="12" fontWeight="900" fontFamily={MONO} fill="#475569">8</text>
      </g>

      {/* 底部 12 类常驻标志栏（严格实行零值降噪：0 为半透明弱化，>=1 全彩高亮） */}
      <line x1="18" y1="117" x2="868" y2="117" stroke="#e2eaf0" />
      {allTags.map((item, idx) => {
        const tx = 18 + idx * 71
        const active = item.count > 0
        return (
          <g key={item.tag} transform={`translate(${tx}, 122)`} opacity={active ? 1 : 0.36}>
            <rect
              width="66"
              height="26"
              rx="13"
              fill={active ? '#f3f7fa' : '#f8fafc'}
              stroke={active ? '#b8c8d6' : '#e2e8f0'}
              strokeWidth="1"
            />
            <PlaceTag tag={item.tag} size={19} cx={13.5} cy={13} />
            <text x="27" y="16.5" fontSize="9.2" fontWeight="700" fill="#334155">{TAG_LABELS[item.tag]}</text>
            <text x="58" y="16.8" textAnchor="end" fontSize="10.5" fontWeight="900" fontFamily={MONO} fill={active ? '#0f172a' : '#94a3b8'}>
              {item.count}
            </text>
          </g>
        )
      })}
    </svg>
  )
  writeSvg('white_house_hud.svg', svg)
}

/* ==================== 3. white_house_autonomy.svg（严格对齐实机 7 块话事人与特殊地点面板） ==================== */
function buildAutonomySvg() {
  const themeMap: Record<string, { border: string, hdr: string, text: string, seat: string }> = {
    nurse: { border: '#dfc17a', hdr: '#fdf6e6', text: '#6f4806', seat: '#fbf0d6' },
    kishimoto: { border: '#bfa8eb', hdr: '#f4f0fc', text: '#43237f', seat: '#ebe4fa' },
    yangdai: { border: '#8ccad8', hdr: '#ebf6f8', text: '#0e4f5e', seat: '#dcf0f4' },
    liulan: { border: '#e39aa8', hdr: '#fcf0f2', text: '#7d1a2c', seat: '#f8e0e5' },
    teacher_ye: { border: '#9fb2c1', hdr: '#eef2f5', text: '#15202a', seat: '#e2e9ee' },
    sky_tree: { border: '#93c2e6', hdr: '#ecf5fc', text: '#164a72', seat: '#dcecf8' },
    wooden_cabin: { border: '#aebac4', hdr: '#f2f4f6', text: '#26323c', seat: '#e6eaee' }
  }

  const renderTileEmblem = (p: AutonomyPanelDef, cx: number, cy: number) => {
    if (p.id === 'nurse') return <PlaceIcon type="stamina" size={18} cx={cx} cy={cy} />
    if (p.id === 'kishimoto') return <PlaceIcon type="psy" size={16} cx={cx} cy={cy} />
    if (p.id === 'yangdai') return <PlaceIcon type="trust" size={16} cx={cx} cy={cy} />
    if (p.id === 'liulan') return <PlaceIcon type="hazard" size={16} cx={cx} cy={cy} />
    if (p.id === 'teacher_ye') return <PlaceIcon type="authority" size={14} cx={cx} cy={cy} />
    if (p.id === 'sky_tree') return <PlaceTag tag="outside" size={17} cx={cx} cy={cy} />
    return <PlaceTag tag="truth" size={17} cx={cx} cy={cy} />
  }

  const renderRewardIcon = (p: AutonomyPanelDef, cx: number, cy: number) => {
    if (p.trackRewardType === 'stamina') return <PlaceIcon type="stamina" size={17} cx={cx} cy={cy} />
    if (p.trackRewardType === 'psy') return <PlaceIcon type="psy" size={16} cx={cx} cy={cy} />
    if (p.trackRewardType === 'trust') return <PlaceIcon type="trust" size={16} cx={cx} cy={cy} />
    if (p.trackRewardType === 'hazard') return <PlaceIcon type="hazard" size={16} cx={cx} cy={cy} />
    if (p.trackRewardType === 'draw') return <PlaceIcon type="card" size={16} cx={cx} cy={cy} />
    if (p.trackRewardType === 'sanity') return <PlaceIcon type="sanity" size={16} cx={cx} cy={cy} />
    return <PlaceIcon type="discard" size={16} cx={cx} cy={cy} />
  }

  const renderSeatBonus = (p: AutonomyPanelDef, cx: number, cy: number) => {
    const attrs = p.relationReward.effect?.attributes
    if (attrs?.physique) return <PlaceIcon type="stamina" size={16} cx={cx} cy={cy} value={`+${attrs.physique}`} />
    if (attrs?.compute) return <SvgAttrBox attr="compute" amount={attrs.compute} cx={cx} cy={cy} compact={true} />
    if (attrs?.charm) return <SvgAttrBox attr="charm" amount={attrs.charm} cx={cx} cy={cy} compact={true} />
    if (attrs?.scheme) return <SvgAttrBox attr="scheme" amount={attrs.scheme} cx={cx} cy={cy} compact={true} />
    if (attrs?.freedom) return <SvgAttrBox attr="freedom" amount={attrs.freedom} cx={cx} cy={cy} compact={true} />
    if (p.relationReward.effect?.advanceAuthority) return <PlaceIcon type="authority" size={14} cx={cx} cy={cy} />
    if (p.relationReward.grantTag) return <PlaceTag tag={p.relationReward.grantTag} size={16} cx={cx} cy={cy} />
    return null
  }

  const cursorDemoIdx: Record<string, number> = {
    nurse: 3,
    kishimoto: 2,
    yangdai: 4,
    liulan: 2,
    teacher_ye: 3,
    sky_tree: 2,
    wooden_cabin: 3
  }
  const hasSeatDemo = new Set(['nurse', 'kishimoto', 'sky_tree'])

  const panels = BALANCE_CONFIG.autonomyPanels
  const svg = (
    <svg viewBox="0 0 888 314" width="888" height="314" fontFamily={FONT}>
      <ClinicalBackdrop w={888} h={314} gridId="auto-grid" />
      <SlateBar x={14} y={12} w={860} h={28} title="外围面板 · 话事人与特殊地点" />
      <g transform="translate(756, 17)">
        <rect width="108" height="18" rx="9" fill="#1e3140" stroke="#3b5568" />
        <PlaceIcon type="opp" size={13} cx={14} cy={9} />
        <text x="60" y="12.5" textAnchor="middle" fontSize="9.5" fontWeight="800" fontFamily={MONO} fill="#e2e8f0">1 / 1</text>
      </g>

      {panels.map((p, idx) => {
        const col = idx % 4
        const row = Math.floor(idx / 4)
        const tx = 14 + col * 218
        const ty = 48 + row * 130
        const th = themeMap[p.id]
        const curIdx = cursorDemoIdx[p.id] ?? 1
        return (
          <g key={p.id} transform={`translate(${tx}, ${ty})`}>
            <rect width="206" height="120" rx="8" fill="#ffffff" stroke={th.border} strokeWidth="1.5" />
            <rect x="1" y="1" width="204" height="25" rx="7" fill={th.hdr} />
            {renderTileEmblem(p, 16, 13.5)}
            <text x="30" y="17.5" fontSize="11.5" fontWeight="800" fill={th.text}>{p.name}</text>
            <rect x="144" y="5" width="52" height="16" rx="4" fill="#ffffff" fillOpacity="0.86" stroke={th.border} strokeWidth="0.8" />
            <text x="170" y="16" textAnchor="middle" fontSize="8.6" fontWeight="700" fill={th.text}>
              {p.category === 'person' ? '话事人' : '特殊地点'}
            </text>

            {/* 左上角入驻奖励与右上角单次交谈/前往公式 */}
            <g transform="translate(12, 33)">
              <PlaceIcon type="seat" size={13} cx={7} cy={11} />
              <SvgArrow cx={22} cy={11} scale={0.68} muted={true} />
              {renderSeatBonus(p, 52, 11)}
            </g>
            <g transform="translate(124, 33)">
              <text x="20" y="15" textAnchor="end" fontSize="10.5" fontWeight="900" fontFamily={MONO} fill="#0f172a">
                +{p.trackValues[curIdx]}
              </text>
              {renderRewardIcon(p, 34, 11)}
            </g>

            {/* 7 格滑动收益轨道（前 maxSeats 格为常驻席位底色，当前格放置白色深芯游标） */}
            <g transform="translate(12, 66)">
              {p.trackValues.map((val, sIdx) => {
                const isSeat = sIdx < p.maxSeats
                const isCur = sIdx === curIdx
                return (
                  <g key={sIdx} transform={`translate(${sIdx * 26}, 0)`}>
                    <rect
                      width="26"
                      height="25"
                      fill={isSeat ? th.seat : '#f8fafc'}
                      stroke={isCur ? '#0f172a' : '#cbd5e1'}
                      strokeWidth={isCur ? '1.5' : '1'}
                    />
                    {isSeat && sIdx === 0 && hasSeatDemo.has(p.id) && (
                      <PlaceIcon type="seat" size={16} cx={13} cy={12.5} />
                    )}
                    {isCur && <PlaceIcon type="cursor" size={16} cx={13} cy={12.5} />}
                    <text
                      x="13"
                      y="40"
                      textAnchor="middle"
                      fontSize="10.5"
                      fontWeight={isCur ? '900' : '700'}
                      fontFamily={MONO}
                      fill={isCur ? th.text : '#475569'}
                    >
                      {val}
                    </text>
                  </g>
                )
              })}
            </g>
          </g>
        )
      })}
    </svg>
  )
  writeSvg('white_house_autonomy.svg', svg)
}

/* ==================== 4. white_house_card_types.svg（实机三色卡牌与插画窗波形对比） ==================== */
function buildCardTypesSvg() {
  const svg = (
    <svg viewBox="0 0 888 242" width="888" height="242" fontFamily={FONT}>
      <ClinicalBackdrop w={888} h={242} gridId="ct-grid" />

      {/* 1. 即时绿牌 */}
      <g transform="translate(106, 16)">
        <rect width="184" height="210" rx="10" fill="#ffffff" stroke="#1d8a6c" strokeWidth="2" />
        <rect x="1.5" y="1.5" width="181" height="36" rx="8.5" fill="#e6f6f0" />
        <PlaceIcon type="stamina" size={28} cx={22} cy={19.5} value={11} />
        <PlaceTag tag="clue" size={21} cx={142} cy={19.5} />
        <PlaceTag tag="place" size={21} cx={166} cy={19.5} />
        <text x="14" y="54" fontSize="11.5" fontWeight="800" fill="#0f172a">摸清送餐走廊</text>
        <SvgCardArtWindow type="green" tag="clue" x={12} y={62} w={160} h={76} ribbon="即时行动牌" />
        <rect x="12" y="147" width="160" height="50" rx="6" fill="#f6fafc" stroke="#dce6ee" />
        <SvgAttrBox attr="perception" amount={1} cx={54} cy={172} />
        <text x="108" y="176" textAnchor="end" fontSize="11.5" fontWeight="900" fontFamily={MONO} fill="#065f46">+2</text>
        <PlaceIcon type="clue" size={18} cx={123} cy={172} />
        <PlaceIcon type="karma" size={22} cx={154} cy={172} value={1} />
      </g>

      {/* 2. 常驻蓝牌（深石板监护仪黑底 + 发光青色持续波形） */}
      <g transform="translate(352, 16)">
        <rect width="184" height="210" rx="10" fill="#ffffff" stroke="#2563eb" strokeWidth="2" />
        <rect x="1.5" y="1.5" width="181" height="36" rx="8.5" fill="#e6effc" />
        <PlaceIcon type="stamina" size={28} cx={22} cy={19.5} value={14} />
        <g transform="translate(42, 9)">
          <rect width="34" height="21" rx="4.5" fill="#ffffff" stroke="#64748b" strokeWidth="1.1" />
          <text x="10" y="14.5" textAnchor="middle" fontSize="9.5" fontWeight="900" fontFamily={MONO} fill="#0f172a">3</text>
          <PlaceTag tag="truth" size={14} cx={24} cy={10.5} />
        </g>
        <PlaceTag tag="psy" size={21} cx={142} cy={19.5} />
        <PlaceTag tag="truth" size={21} cx={166} cy={19.5} />
        <text x="14" y="54" fontSize="11.5" fontWeight="800" fill="#0f172a">夜里隔墙倾听</text>
        <SvgCardArtWindow type="blue" tag="psy" x={12} y={62} w={160} h={76} ribbon="常驻行动牌" />
        <rect x="12" y="147" width="160" height="50" rx="6" fill="#f6fafc" stroke="#dce6ee" />
        <PlaceIcon type="psy" size={18} cx={38} cy={172} />
        <SvgArrow cx={66} cy={172} />
        <PlaceIcon type="stamina" size={21} cx={98} cy={172} value="+2" />
        <PlaceIcon type="karma" size={22} cx={154} cy={172} value={2} />
      </g>

      {/* 3. 事件红牌（浅绯红扩散警报环 + 橙红向下箭头事件章） */}
      <g transform="translate(598, 16)">
        <rect width="184" height="210" rx="10" fill="#ffffff" stroke="#c8364f" strokeWidth="2" />
        <rect x="1.5" y="1.5" width="181" height="36" rx="8.5" fill="#fbe8ec" />
        <PlaceIcon type="stamina" size={28} cx={22} cy={19.5} value={12} />
        <PlaceTag tag="scheme" size={21} cx={142} cy={19.5} />
        <PlaceTag tag="event" size={21} cx={166} cy={19.5} />
        <text x="14" y="54" fontSize="11.5" fontWeight="800" fill="#0f172a">拉下走廊电闸</text>
        <SvgCardArtWindow type="red" tag="event" x={12} y={62} w={160} h={76} ribbon="事件牌" />
        <rect x="12" y="147" width="160" height="50" rx="6" fill="#f6fafc" stroke="#dce6ee" />
        <text x="36" y="176" textAnchor="end" fontSize="11.5" fontWeight="900" fontFamily={MONO} fill="#9f1239">+2</text>
        <PlaceIcon type="hazard" size={18} cx={51} cy={172} />
        <PlaceIcon type="chaos" size={19} cx={92} cy={172} />
        <text x="112" y="176" fontSize="10.8" fontWeight="900" fontFamily={MONO} fill="#9f1239">+1</text>
        <PlaceIcon type="karma" size={22} cx={154} cy={172} value={1} />
      </g>
    </svg>
  )
  writeSvg('white_house_card_types.svg', svg)
}

/* ==================== 5. white_house_card_tags.svg（实机横纵向图标矩阵：六门同源 + 其余七类标志） ==================== */
function buildCardTagsSvg() {
  const upperDoors: { attr: AttributeKey, res: ResourceKey, tag: CardTag | null, rate?: string }[] = [
    { attr: 'physique', res: 'stamina', tag: null },
    { attr: 'compute', res: 'psy', tag: 'psy', rate: '1 : 2' },
    { attr: 'charm', res: 'trust', tag: 'trust', rate: '1 : 3' }
  ]
  const lowerDoors: { attr: AttributeKey, res: ResourceKey, tag: CardTag }[] = [
    { attr: 'freedom', res: 'opp', tag: 'freedom' },
    { attr: 'perception', res: 'clue', tag: 'clue' },
    { attr: 'scheme', res: 'hazard', tag: 'scheme' }
  ]
  const restTags: CardTag[] = ['sanity', 'truth', 'bond', 'outside', 'place', 'item', 'event']

  const svg = (
    <svg viewBox="0 0 888 302" width="888" height="302" fontFamily={FONT}>
      <ClinicalBackdrop w={888} h={302} gridId="tags-grid" />

      {/* 左上：上三门（属性 -> 库存 -> 标志） */}
      <g transform="translate(14, 14)">
        <rect width="424" height="156" rx="8" fill="#ffffff" stroke="#c2cfd8" strokeWidth="1.4" />
        <SlateBar x={0} y={0} w={424} h={26} title="上三门 · 体质 / 算力 / 魅力" badgeNum="1" />
        {upperDoors.map((d, idx) => {
          const tx = 14 + idx * 134
          return (
            <g key={d.attr} transform={`translate(${tx}, 35)`}>
              <rect width="126" height="110" rx="6" fill="#f7fafc" stroke="#d8e3ec" />
              <PlaceTag tag={d.tag ?? 'none'} size={24} cx={28} cy={22} />
              <text x="48" y="25.5" fontSize="10.2" fontWeight="800" fill="#1e293b">
                {d.tag ? TAG_LABELS[d.tag] : '无标'}
              </text>
              <line x1="10" y1="41" x2="116" y2="41" stroke="#e2eaf0" />
              <SvgAttrBox attr={d.attr} amount={1} cx={36} cy={61} compact={true} />
              <SvgArrow cx={68} cy={61} scale={0.72} muted={true} />
              <PlaceIcon type={d.res} size={20} cx={97} cy={61} />
              <text x="36" y="96" textAnchor="middle" fontSize="9.2" fontWeight="700" fill="#64748b">{ATTR_LABELS[d.attr]}</text>
              <text x="97" y="96" textAnchor="middle" fontSize="9.2" fontWeight="800" fill="#0f172a">{RES_LABELS[d.res]}</text>
            </g>
          )
        })}
      </g>

      {/* 右上：下三门（属性 -> 库存 -> 标志） */}
      <g transform="translate(450, 14)">
        <rect width="424" height="156" rx="8" fill="#ffffff" stroke="#c2cfd8" strokeWidth="1.4" />
        <SlateBar x={0} y={0} w={424} h={26} title="下三门 · 自由 / 感知 / 筹谋" badgeNum="2" />
        {lowerDoors.map((d, idx) => {
          const tx = 14 + idx * 134
          return (
            <g key={d.attr} transform={`translate(${tx}, 35)`}>
              <rect width="126" height="110" rx="6" fill="#f7fafc" stroke="#d8e3ec" />
              <PlaceTag tag={d.tag} size={24} cx={28} cy={22} />
              <text x="48" y="25.5" fontSize="10.2" fontWeight="800" fill="#1e293b">{TAG_LABELS[d.tag]}</text>
              <line x1="10" y1="41" x2="116" y2="41" stroke="#e2eaf0" />
              <SvgAttrBox attr={d.attr} amount={1} cx={36} cy={61} compact={true} />
              <SvgArrow cx={68} cy={61} scale={0.72} muted={true} />
              <PlaceIcon type={d.res} size={20} cx={97} cy={61} />
              <text x="36" y="96" textAnchor="middle" fontSize="9.2" fontWeight="700" fill="#64748b">{ATTR_LABELS[d.attr]}</text>
              <text x="97" y="96" textAnchor="middle" fontSize="9.2" fontWeight="800" fill="#0f172a">{RES_LABELS[d.res]}</text>
            </g>
          )
        })}
      </g>

      {/* 下排：其余 7 类卡牌标志（理智 / 真相 / 羁绊 / 外界 / 地点 / 物品 / 事件） */}
      <g transform="translate(14, 182)">
        <rect width="860" height="106" rx="8" fill="#ffffff" stroke="#c2cfd8" strokeWidth="1.4" />
        <SlateBar x={0} y={0} w={860} h={26} title="状态、叙事与类型标志" badgeNum="3" />
        {restTags.map((t, idx) => {
          const tx = 14 + idx * 120
          return (
            <g key={t} transform={`translate(${tx}, 35)`}>
              <rect width="112" height="60" rx="6" fill="#f7fafc" stroke="#d8e3ec" />
              <PlaceTag tag={t} size={28} cx={30} cy={30} />
              <text x="54" y="34" fontSize="11" fontWeight="800" fill="#0f172a">{TAG_LABELS[t]}</text>
            </g>
          )
        })}
      </g>
    </svg>
  )
  writeSvg('white_house_card_tags.svg', svg)
}

/* ==================== 6. white_house_setup.svg（实机开局选配界面） ==================== */
function buildSetupSvg() {
  const roles = ROLES.slice(0, 4)
  const talents = [TALENTS[0], TALENTS[8] ?? TALENTS[1], TALENTS[2], TALENTS[3]].filter(Boolean)
  const samplePreview: { cost: number, type: CardDef['type'], tag: CardTag }[] = [
    { cost: 7, type: 'green', tag: 'clue' },
    { cost: 11, type: 'green', tag: 'place' },
    { cost: 9, type: 'blue', tag: 'psy' },
    { cost: 8, type: 'green', tag: 'trust' },
    { cost: 13, type: 'blue', tag: 'truth' },
    { cost: 6, type: 'green', tag: 'bond' },
    { cost: 10, type: 'green', tag: 'item' },
    { cost: 12, type: 'red', tag: 'event' }
  ]

  const svg = (
    <svg viewBox="0 0 888 318" width="888" height="318" fontFamily={FONT}>
      <ClinicalBackdrop w={888} h={318} gridId="setup-grid" />

      {/* Row 1: 选择角色 */}
      <SlateBar x={14} y={10} w={860} h={24} title="选择角色" badgeNum="1" />
      {roles.map((r, idx) => {
        const sel = idx === 0
        const tx = 14 + idx * 218
        return (
          <g key={r.id} transform={`translate(${tx}, 40)`}>
            <rect
              width="206"
              height="68"
              rx="7"
              fill={sel ? '#eef7f6' : '#ffffff'}
              stroke={sel ? '#138784' : '#c5d2dc'}
              strokeWidth={sel ? '2' : '1.3'}
            />
            <rect x="1.5" y="1.5" width="203" height="21" rx="5.5" fill={sel ? '#121e27' : '#243542'} />
            <g transform="translate(8, 4.5)">
              <TreeEmblem size={14} />
            </g>
            <text x="27" y="15.5" fontSize="9.8" fontWeight="800" fill="#f8fafc">{r.name}</text>
            {r.tags?.[0] && <PlaceTag tag={r.tags[0]} size={15} cx={192} cy={12} />}

            <PlaceIcon type="stamina" size={22} cx={24} cy={45} value={r.startingStamina} />
            <PlaceIcon type="sanity" size={16} cx={58} cy={45} />
            <text x="77" y="49" fontSize="10" fontWeight="800" fontFamily={MONO} fill="#0f766e">{r.startingSanity}</text>
            <PlaceIcon type="bond" size={15} cx={116} cy={45} />
            <text x="134" y="49" fontSize="10" fontWeight="800" fontFamily={MONO} fill="#9d174d">{BALANCE_CONFIG.initialBond}</text>
            {sel && (
              <g transform="translate(188, 45)">
                <circle r="8" fill="#138784" />
                <polyline points="-3.4,0.2 -0.8,2.8 3.8,-2.6" fill="none" stroke="#ffffff" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" />
              </g>
            )}
          </g>
        )
      })}

      {/* Row 2: 选择 2 张天赋 */}
      <SlateBar x={14} y={116} w={860} h={24} title="选择天赋" badgeNum="2" />
      {talents.map((t, idx) => {
        const sel = idx === 0 || idx === 2
        const tx = 14 + idx * 218
        const eff = (t as unknown as { effect?: { attributes?: Partial<Record<AttributeKey, number>>, resourcesGain?: Partial<Record<ResourceKey, number>> }, immediateEffect?: { attributes?: Partial<Record<AttributeKey, number>>, resourcesGain?: Partial<Record<ResourceKey, number>> } }).effect ?? (t as unknown as { immediateEffect?: { attributes?: Partial<Record<AttributeKey, number>>, resourcesGain?: Partial<Record<ResourceKey, number>> } }).immediateEffect ?? {}
        const attrKeys = Object.keys(eff.attributes ?? {}) as AttributeKey[]
        const firstAttr = attrKeys[0] ?? 'compute'
        const firstAmt = eff.attributes?.[firstAttr] ?? 1
        const resKeys = Object.keys(eff.resourcesGain ?? {}) as ResourceKey[]
        const firstRes = resKeys[0] ?? 'psy'
        const firstResVal = eff.resourcesGain?.[firstRes] ?? 3
        return (
          <g key={t.id} transform={`translate(${tx}, 146)`}>
            <rect
              width="206"
              height="56"
              rx="7"
              fill={sel ? '#eef7f6' : '#ffffff'}
              stroke={sel ? '#138784' : '#c5d2dc'}
              strokeWidth={sel ? '2' : '1.3'}
            />
            <rect x="1.5" y="1.5" width="203" height="19" rx="5.5" fill="#f1f5f9" />
            <text x="10" y="14.5" fontSize="9.5" fontWeight="800" fill="#1e293b">{t.name}</text>
            {t.tags[0] && <PlaceTag tag={t.tags[0]} size={14} cx={192} cy={11} />}
            <SvgAttrBox attr={firstAttr} amount={firstAmt} cx={38} cy={38} compact={true} />
            <text x="96" y="42" textAnchor="end" fontSize="10.2" fontWeight="900" fontFamily={MONO} fill="#0f172a">+{firstResVal}</text>
            <PlaceIcon type={firstRes} size={16} cx={110} cy={38} />
            {sel && (
              <g transform="translate(188, 38)">
                <circle r="8" fill="#138784" />
                <polyline points="-3.4,0.2 -0.8,2.8 3.8,-2.6" fill="none" stroke="#ffffff" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" />
              </g>
            )}
          </g>
        )
      })}

      {/* Row 3: 选购起始手牌 + 确认按钮 */}
      <SlateBar x={14} y={210} w={860} h={24} title="选择起始手牌" badgeNum="3" />
      {samplePreview.map((c, idx) => {
        const sel = idx === 0 || idx === 2 || idx === 5
        const tx = 14 + idx * 92
        return (
          <g key={idx} transform={`translate(${tx}, 240)`}>
            <rect
              width="84"
              height="66"
              rx="6"
              fill="#ffffff"
              stroke={sel ? '#138784' : '#c5d2dc'}
              strokeWidth={sel ? '2' : '1.2'}
            />
            <PlaceIcon type="stamina" size={20} cx={14} cy={13} value={c.cost} />
            <PlaceTag tag={c.tag} size={15} cx={71} cy={13} />
            <SvgCardArtWindow type={c.type} tag={c.tag} x={6} y={25} w={72} h={34} />
          </g>
        )
      })}

      {/* 右下确认选择按钮（手术服冷青绿 #138784） */}
      <g transform="translate(752, 240)">
        <rect width="122" height="66" rx="7" fill="#ffffff" stroke="#c5d2dc" strokeWidth="1.2" />
        <PlaceIcon type="stamina" size={20} cx={32} cy={20} value={-9} />
        <PlaceIcon type="card" size={18} cx={74} cy={20} />
        <text x="92" y="24" fontSize="10.5" fontWeight="900" fontFamily={MONO} fill="#0f172a">×3</text>
        <rect x="10" y="37" width="102" height="22" rx="5" fill="#138784" />
        <text x="61" y="51.5" textAnchor="middle" fontSize="10" fontWeight="800" fill="#ffffff">确认选择</text>
      </g>
    </svg>
  )
  writeSvg('white_house_setup.svg', svg)
}

/* ==================== 7. white_house_day_flow.svg（单日晨间/日间/夜间三阶段流程） ==================== */
function buildDayFlowSvg() {
  const svg = (
    <svg viewBox="0 0 888 220" width="888" height="220" fontFamily={FONT}>
      <ClinicalBackdrop w={888} h={220} gridId="flow-grid" />

      {/* DAY 1 首日直入日间标记 */}
      <g transform="translate(300, 7)">
        <rect width="58" height="17" rx="8.5" fill="#138784" />
        <text x="29" y="11.8" textAnchor="middle" fontSize="9.2" fontWeight="900" fontFamily={MONO} fill="#ffffff">DAY 1</text>
        <line x1="29" y1="17" x2="29" y2="27" stroke="#138784" strokeWidth="1.8" />
        <polygon points="25.5,24 29,29 32.5,24" fill="#138784" />
      </g>

      {/* 阶段 1：晨间 */}
      <g transform="translate(14, 32)">
        <rect width="242" height="156" rx="8" fill="#ffffff" stroke="#c2cfd8" strokeWidth="1.4" />
        <SlateBar x={0} y={0} w={242} h={27} title="晨间" badgeNum="1" accent="#d39a1c" />

        <g transform="translate(12, 36)">
          <rect width="218" height="42" rx="6" fill="#f7fafc" stroke="#dce6ee" />
          <rect x="10" y="10" width="58" height="22" rx="5" fill="#121e27" />
          <text x="39" y="24.5" textAnchor="middle" fontSize="9.5" fontWeight="800" fontFamily={MONO} fill="#f8fafc">DAY +1</text>
          <SvgArrow cx={88} cy={21} scale={0.75} muted={true} />
          <PlaceIcon type="firstPlayer" size={20} cx={128} cy={21} />
          <text x="176" y="24.5" textAnchor="middle" fontSize="10" fontWeight="800" fill="#1e293b">先手轮替</text>
        </g>

        <g transform="translate(12, 86)">
          <rect width="218" height="58" rx="6" fill="#f7fafc" stroke="#dce6ee" />
          <PlaceIcon type="card" size={22} cx={24} cy={29} />
          <text x="41" y="33" fontSize="10.5" fontWeight="900" fontFamily={MONO} fill="#0f172a">×4</text>
          <PlaceIcon type="stamina" size={22} cx={84} cy={29} value={`-${BALANCE_CONFIG.cardBuyCost}`} />
          <SvgArrow cx={114} cy={29} scale={0.75} />
          <g transform="translate(132, 7)">
            <rect width="76" height="20" rx="4" fill="#eef6fb" stroke="#9ec2dc" />
            <PlaceIcon type="card" size={14} cx={14} cy={10} />
            <text x="47" y="13.5" textAnchor="middle" fontSize="9" fontWeight="800" fill="#164a72">手牌</text>
          </g>
          <g transform="translate(132, 31)">
            <rect width="76" height="20" rx="4" fill="#f4f6f8" stroke="#cbd5e1" />
            <PlaceIcon type="discard" size={14} cx={14} cy={10} />
            <text x="47" y="13.5" textAnchor="middle" fontSize="9" fontWeight="700" fill="#475569">弃牌堆</text>
          </g>
        </g>
      </g>

      <SvgArrow cx={271} cy={110} scale={1.05} />

      {/* 阶段 2：日间 */}
      <g transform="translate(286, 32)">
        <rect width="292" height="156" rx="8" fill="#ffffff" stroke="#c2cfd8" strokeWidth="1.4" />
        <SlateBar x={0} y={0} w={292} h={27} title="日间" badgeNum="2" accent="#138784" />

        <g transform="translate(12, 36)">
          <rect width="268" height="108" rx="6" fill="#f7fafc" stroke="#dce6ee" />

          <g transform="translate(16, 13)">
            <rect width="74" height="23" rx="5" fill="#e9f6f5" stroke="#138784" strokeWidth="1.3" />
            <text x="37" y="15.2" textAnchor="middle" fontSize="9.8" fontWeight="800" fill="#0e6b6c">动作 1</text>
            <SvgArrow cx={92} cy={11.5} scale={0.72} muted={true} />
            <rect x="108" y="0" width="74" height="23" rx="5" fill="#e9f6f5" stroke="#138784" strokeWidth="1.3" />
            <text x="145" y="15.2" textAnchor="middle" fontSize="9.8" fontWeight="800" fill="#0e6b6c">动作 2</text>
            <SvgArrow cx={200} cy={11.5} scale={0.72} muted={true} />
            <PlaceIcon type="firstPlayer" size={18} cx={232} cy={11.5} />
          </g>

          <g transform="translate(16, 43)">
            <rect width="74" height="23" rx="5" fill="#e9f6f5" stroke="#138784" strokeWidth="1.3" />
            <text x="37" y="15.2" textAnchor="middle" fontSize="9.8" fontWeight="800" fill="#0e6b6c">动作 1</text>
            <SvgArrow cx={92} cy={11.5} scale={0.72} muted={true} />
            <rect x="108" y="0" width="90" height="23" rx="5" fill="#243542" />
            <text x="153" y="15.2" textAnchor="middle" fontSize="9.5" fontWeight="800" fill="#f8fafc">结束今日</text>
          </g>

          <g transform="translate(16, 73)">
            <rect width="90" height="23" rx="5" fill="#243542" />
            <text x="45" y="15.2" textAnchor="middle" fontSize="9.5" fontWeight="800" fill="#f8fafc">结束今日</text>
          </g>
        </g>
      </g>

      <SvgArrow cx={593} cy={110} scale={1.05} />

      {/* 阶段 3：夜间 */}
      <g transform="translate(608, 32)">
        <rect width="266" height="156" rx="8" fill="#ffffff" stroke="#c2cfd8" strokeWidth="1.4" />
        <SlateBar x={0} y={0} w={266} h={27} title="夜间" badgeNum="3" accent="#38bdf8" />

        {/* 越狱三进度满格 -> 因果力终局 */}
        <g transform="translate(12, 34)">
          <rect width="242" height="26" rx="5" fill="#fdf8ec" stroke="#e4c578" strokeWidth="1.2" />
          <PlaceIcon type="route" size={17} cx={22} cy={13} />
          <PlaceIcon type="authority" size={14} cx={52} cy={13} />
          <PlaceIcon type="chaos" size={17} cx={82} cy={13} />
          <SvgArrow cx={116} cy={13} scale={0.75} />
          <PlaceIcon type="karma" size={19} cx={152} cy={13} />
          <text x="196" y="16.8" textAnchor="middle" fontSize="10" fontWeight="800" fill="#6f4806">终局结算</text>
        </g>

        {/* 夜间步骤 1：剩余机会 -> 理智 */}
        <g transform="translate(12, 65)">
          <rect width="242" height="25" rx="5" fill="#f7fafc" stroke="#dce6ee" />
          <circle cx="15" cy="12.5" r="7.5" fill="#1e293b" />
          <text x="15" y="15.8" textAnchor="middle" fontSize="8.5" fontWeight="800" fontFamily={MONO} fill="#ffffff">1</text>
          <PlaceIcon type="opp" size={17} cx={48} cy={12.5} />
          <text x="76" y="16" textAnchor="middle" fontSize="9.5" fontWeight="700" fill="#312e81">机会</text>
          <SvgArrow cx={112} cy={12.5} scale={0.75} />
          <PlaceIcon type="sanity" size={17} cx={146} cy={12.5} />
          <text x="174" y="16" textAnchor="middle" fontSize="9.5" fontWeight="700" fill="#0f766e">理智</text>
        </g>

        {/* 夜间步骤 2：实验价值与六门属性产出六类资源 */}
        <g transform="translate(12, 95)">
          <rect width="242" height="25" rx="5" fill="#f7fafc" stroke="#dce6ee" />
          <circle cx="15" cy="12.5" r="7.5" fill="#1e293b" />
          <text x="15" y="15.8" textAnchor="middle" fontSize="8.5" fontWeight="800" fontFamily={MONO} fill="#ffffff">2</text>
          <PlaceIcon type="expValue" size={15} cx={44} cy={12.5} />
          <SvgArrow cx={73} cy={12.5} scale={0.7} />
          <PlaceIcon type="stamina" size={16} cx={99} cy={12.5} />
          <PlaceIcon type="psy" size={15} cx={123} cy={12.5} />
          <PlaceIcon type="trust" size={15} cx={147} cy={12.5} />
          <PlaceIcon type="opp" size={15} cx={171} cy={12.5} />
          <PlaceIcon type="clue" size={15} cx={195} cy={12.5} />
          <PlaceIcon type="hazard" size={15} cx={219} cy={12.5} />
        </g>

        {/* 夜间步骤 3：游标右移、重置常驻蓝牌 */}
        <g transform="translate(12, 125)">
          <rect width="242" height="25" rx="5" fill="#f7fafc" stroke="#dce6ee" />
          <circle cx="15" cy="12.5" r="7.5" fill="#1e293b" />
          <text x="15" y="15.8" textAnchor="middle" fontSize="8.5" fontWeight="800" fontFamily={MONO} fill="#ffffff">3</text>
          <PlaceIcon type="cursor" size={15} cx={45} cy={12.5} />
          <SvgArrow cx={68} cy={12.5} scale={0.68} muted={true} />
          <text x="95" y="16" textAnchor="middle" fontSize="9.2" fontWeight="800" fontFamily={MONO} fill="#334155">+1</text>
          <line x1="120" y1="5" x2="120" y2="20" stroke="#dce6ee" />
          <PlaceIcon type="card" size={16} cx={148} cy={12.5} />
          <text x="188" y="16" textAnchor="middle" fontSize="9.2" fontWeight="700" fill="#1e293b">常驻重置</text>
        </g>
      </g>

      {/* 底部跨日循环虚线 */}
      <path
        d="M 741 188 L 741 205 Q 741 209 737 209 L 139 209 Q 135 209 135 205 L 135 191"
        fill="none"
        stroke="#526b7d"
        strokeWidth="1.6"
        strokeDasharray="5 3.5"
      />
      <polygon points="131.5,195 135,188.5 138.5,195" fill="#526b7d" />
    </svg>
  )
  writeSvg('white_house_day_flow.svg', svg)
}

/* ==================== 8. white_house_day_actions.svg（6 类日间行动 + 6 项公共标准行动） ==================== */
function buildDayActionsSvg() {
  const sa = BALANCE_CONFIG.standardActions
  const stdItems: {
    name: string
    renderLeft: () => React.ReactNode
    renderRight: () => React.ReactNode
  }[] = [
    {
      name: '舍弃',
      renderLeft: () => (
        <>
          <PlaceIcon type="card" size={20} cx={25} cy={51} />
          <text x="41" y="55" fontSize="9.8" fontWeight="900" fontFamily={MONO} fill="#475569">-1</text>
        </>
      ),
      renderRight: () => <PlaceIcon type="stamina" size={22} cx={99} cy={51} value={`+${sa.discardCardStaminaGain}`} />
    },
    {
      name: '卖萌',
      renderLeft: () => <PlaceIcon type="stamina" size={23} cx={31} cy={51} value={`-${sa.actCuteStaminaCost}`} />,
      renderRight: () => <SvgAttrBox attr="freedom" amount={sa.actCuteFreedomGain} cx={97} cy={51} compact={true} />
    },
    {
      name: '冥想',
      renderLeft: () => <PlaceIcon type="stamina" size={23} cx={31} cy={51} value={`-${sa.meditateStaminaCost}`} />,
      renderRight: () => (
        <>
          <text x="92" y="55" textAnchor="end" fontSize="10.2" fontWeight="900" fontFamily={MONO} fill="#0f766e">+{sa.meditateSanityGain}</text>
          <PlaceIcon type="sanity" size={18} cx={105} cy={51} />
        </>
      )
    },
    {
      name: '配合实验',
      renderLeft: () => <PlaceIcon type="stamina" size={23} cx={31} cy={51} value={`-${sa.cooperateStaminaCost}`} />,
      renderRight: () => (
        <>
          <PlaceIcon type="authority" size={16} cx={89} cy={51} />
          <text x="111" y="55" textAnchor="middle" fontSize="10" fontWeight="900" fontFamily={MONO} fill="#184778">+1</text>
        </>
      )
    },
    {
      name: '侦查路线',
      renderLeft: () => <PlaceIcon type="stamina" size={23} cx={31} cy={51} value={`-${sa.scoutRouteStaminaCost}`} />,
      renderRight: () => (
        <>
          <PlaceIcon type="route" size={19} cx={89} cy={51} />
          <text x="111" y="55" textAnchor="middle" fontSize="10" fontWeight="900" fontFamily={MONO} fill="#065f46">+1</text>
        </>
      )
    },
    {
      name: '蓄意破坏',
      renderLeft: () => <PlaceIcon type="stamina" size={23} cx={31} cy={51} value={`-${sa.sabotageStaminaCost}`} />,
      renderRight: () => (
        <>
          <PlaceIcon type="chaos" size={19} cx={89} cy={51} />
          <text x="111" y="55" textAnchor="middle" fontSize="10" fontWeight="900" fontFamily={MONO} fill="#9f1239">+1</text>
        </>
      )
    }
  ]

  const svg = (
    <svg viewBox="0 0 888 288" width="888" height="288" fontFamily={FONT}>
      <ClinicalBackdrop w={888} h={288} gridId="act-grid" />

      {/* 上排：日间行动 */}
      <g transform="translate(14, 12)">
        <rect width="860" height="126" rx="8" fill="#ffffff" stroke="#c2cfd8" strokeWidth="1.4" />
        <SlateBar x={0} y={0} w={860} h={26} title="日间行动" accent="#138784" />

        {/* 1. 打出手牌 */}
        <g transform="translate(13, 34)">
          <rect width="132" height="82" rx="6" fill="#f7fafc" stroke="#d5e0ea" />
          <rect x="1" y="1" width="130" height="21" rx="5" fill="#edf2f7" />
          <text x="66" y="15" textAnchor="middle" fontSize="10" fontWeight="800" fill="#0f172a">打出手牌</text>
          <PlaceIcon type="stamina" size={20} cx={27} cy={42} />
          <PlaceIcon type="psy" size={14} cx={19} cy={63} />
          <PlaceIcon type="trust" size={14} cx={35} cy={63} />
          <SvgArrow cx={62} cy={52} scale={0.78} />
          <rect x="82" y="37" width="14" height="22" rx="2" fill="#edf8f4" stroke="#1d8a6c" strokeWidth="1.2" />
          <rect x="92" y="34" width="14" height="22" rx="2" fill="#0f1d26" stroke="#2563eb" strokeWidth="1.2" />
          <rect x="102" y="38" width="14" height="22" rx="2" fill="#fdf1f3" stroke="#c8364f" strokeWidth="1.2" />
        </g>

        {/* 2. 常驻牌行动 */}
        <g transform="translate(155, 34)">
          <rect width="132" height="82" rx="6" fill="#f7fafc" stroke="#d5e0ea" />
          <rect x="1" y="1" width="130" height="21" rx="5" fill="#edf2f7" />
          <text x="66" y="15" textAnchor="middle" fontSize="10" fontWeight="800" fill="#0f172a">常驻牌行动</text>
          <rect x="20" y="35" width="26" height="32" rx="3.5" fill="#0f1d26" stroke="#2563eb" strokeWidth="1.4" />
          <path d="M23,51 H28 L31,45 L34,57 L37,49 L43,51" fill="none" stroke="#46d6c9" strokeWidth="1.3" />
          <SvgArrow cx={65} cy={51} scale={0.78} />
          <PlaceIcon type="stamina" size={22} cx={100} cy={51} value="+2" />
        </g>

        {/* 3. 交谈 / 前往 */}
        <g transform="translate(297, 34)">
          <rect width="132" height="82" rx="6" fill="#f7fafc" stroke="#d5e0ea" />
          <rect x="1" y="1" width="130" height="21" rx="5" fill="#edf2f7" />
          <text x="66" y="15" textAnchor="middle" fontSize="10" fontWeight="800" fill="#0f172a">交谈 / 前往</text>
          <PlaceIcon type="opp" size={18} cx={25} cy={43} />
          <PlaceIcon type="trust" size={16} cx={25} cy={63} />
          <SvgArrow cx={58} cy={52} scale={0.78} />
          <rect x="78" y="39" width="38" height="25" rx="4" fill="#ffffff" stroke="#94a3b8" strokeWidth="1.2" />
          <PlaceIcon type="cursor" size={17} cx={97} cy={51.5} />
        </g>

        {/* 4. 打好关系 / 熟悉环境 */}
        <g transform="translate(439, 34)">
          <rect width="132" height="82" rx="6" fill="#f7fafc" stroke="#d5e0ea" />
          <rect x="1" y="1" width="130" height="21" rx="5" fill="#edf2f7" />
          <text x="66" y="15" textAnchor="middle" fontSize="9.4" fontWeight="800" fill="#0f172a">打好关系 / 熟悉环境</text>
          <PlaceIcon type="trust" size={17} cx={28} cy={42} />
          <PlaceIcon type="clue" size={17} cx={28} cy={62} />
          <SvgArrow cx={61} cy={52} scale={0.78} />
          <rect x="80" y="39" width="36" height="25" rx="4" fill="#fbf0d6" stroke="#cbd5e1" strokeWidth="1.2" />
          <PlaceIcon type="seat" size={18} cx={98} cy={51.5} />
        </g>

        {/* 5. 推进路线 / 混乱 */}
        <g transform="translate(581, 34)">
          <rect width="132" height="82" rx="6" fill="#f7fafc" stroke="#d5e0ea" />
          <rect x="1" y="1" width="130" height="21" rx="5" fill="#edf2f7" />
          <text x="66" y="15" textAnchor="middle" fontSize="10" fontWeight="800" fill="#0f172a">推进路线 / 混乱</text>
          <text x="20" y="44" fontSize="9.5" fontWeight="900" fontFamily={MONO} fill="#065f46">-{BALANCE_CONFIG.advanceRouteClueCost}</text>
          <PlaceIcon type="clue" size={16} cx={41} cy={40} />
          <SvgArrow cx={68} cy={40} scale={0.68} />
          <PlaceIcon type="route" size={18} cx={100} cy={40} />

          <text x="20" y="68" fontSize="9.5" fontWeight="900" fontFamily={MONO} fill="#9f1239">-{BALANCE_CONFIG.advanceChaosHazardCost}</text>
          <PlaceIcon type="hazard" size={16} cx={41} cy={64} />
          <SvgArrow cx={68} cy={64} scale={0.68} />
          <PlaceIcon type="chaos" size={18} cx={100} cy={64} />
        </g>

        {/* 6. 里程碑 / 奖项 */}
        <g transform="translate(723, 34)">
          <rect width="124" height="82" rx="6" fill="#f7fafc" stroke="#d5e0ea" />
          <rect x="1" y="1" width="122" height="21" rx="5" fill="#edf2f7" />
          <text x="62" y="15" textAnchor="middle" fontSize="10" fontWeight="800" fill="#0f172a">里程碑 / 奖项</text>
          <PlaceIcon type="stamina" size={22} cx={28} cy={51} value={`-${BALANCE_CONFIG.milestoneClaimStaminaCost}`} />
          <SvgArrow cx={60} cy={51} scale={0.78} />
          <PlaceIcon type="karma" size={23} cx={95} cy={51} value={4} />
        </g>
      </g>

      {/* 下排：6 项公共标准行动（数值直连 balanceConfig.ts） */}
      <g transform="translate(14, 150)">
        <rect width="860" height="126" rx="8" fill="#ffffff" stroke="#c2cfd8" strokeWidth="1.4" />
        <SlateBar x={0} y={0} w={860} h={26} title="标准行动" accent="#d39a1c" />
        {stdItems.map((it, idx) => {
          const w = idx === 5 ? 124 : 132
          const tx = 13 + idx * 142
          return (
            <g key={it.name} transform={`translate(${tx}, 34)`}>
              <rect width={w} height="82" rx="6" fill="#f7fafc" stroke="#d5e0ea" />
              <rect x="1" y="1" width={w - 2} height="21" rx="5" fill="#edf2f7" />
              <text x={w / 2} y="15" textAnchor="middle" fontSize="10.2" fontWeight="800" fill="#0f172a">{it.name}</text>
              {it.renderLeft()}
              <SvgArrow cx={61} cy={51} scale={0.75} />
              {it.renderRight()}
            </g>
          )
        })}
      </g>
    </svg>
  )
  writeSvg('white_house_day_actions.svg', svg)
}

buildBoardSvg()
buildHudSvg()
buildAutonomySvg()
buildCardTypesSvg()
buildCardTagsSvg()
buildSetupSvg()
buildDayFlowSvg()
buildDayActionsSvg()
