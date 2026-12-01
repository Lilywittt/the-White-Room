import React from 'react'
import './icons.css'
import {
  AttributeKey,
  CardTag,
  EffectSpec,
  PassiveSpec,
  RequirementSpec,
  ResourceKey,
  StandardActionKey,
  VpSpec
} from '../types/game'
import {
  describePassiveText,
  describeRequirementText,
  describeSingleEffectText,
  describeVpText
} from './cardDescriptions'

export const TAG_LABELS: Record<CardTag, string> = {
  psy: '异能',
  trust: '信任',
  clue: '线索',
  scheme: '筹谋',
  freedom: '自由',
  sanity: '理智',
  truth: '真相',
  bond: '羁绊',
  outside: '外界',
  place: '地点',
  item: '物品',
  event: '事件'
}

export const ATTR_LABELS: Record<AttributeKey, string> = {
  physique: '体质',
  compute: '算力',
  charm: '魅力',
  freedom: '自由',
  perception: '感知',
  scheme: '筹谋'
}

export const RES_LABELS: Record<ResourceKey, string> = {
  stamina: '体力',
  psy: '异能',
  trust: '信任度',
  opp: '机会',
  clue: '线索',
  hazard: '隐患'
}

export const ATTR_TO_RES: Record<AttributeKey, ResourceKey> = {
  physique: 'stamina',
  compute: 'psy',
  charm: 'trust',
  freedom: 'opp',
  perception: 'clue',
  scheme: 'hazard'
}

export type IconSymbolType =
  | ResourceKey
  | 'sanity'
  | 'bond'
  | 'expValue'
  | 'authority'
  | 'chaos'
  | 'card'
  | 'discard'
  | 'karma'
  | 'route'
  | 'seat'
  | 'cursor'
  | 'itemToken'
  | 'memory'
  | 'firstPlayer'

const ICON_TITLES: Record<IconSymbolType, string> = {
  stamina: '体力',
  psy: '异能',
  trust: '信任度',
  opp: '机会',
  clue: '线索',
  hazard: '隐患',
  sanity: '理智',
  bond: '羁绊',
  expValue: '实验价值',
  authority: '权限',
  chaos: '混乱',
  card: '手牌',
  discard: '弃牌堆',
  karma: '因果力',
  route: '路线',
  seat: '常驻标记',
  cursor: '轨道游标',
  itemToken: '专属标记',
  memory: '记忆',
  firstPlayer: '先手'
}

/* ==================== 一、纵向三态同源的圣心医院具象物象（Glyph） ==================== */

/** 上二门共享物象：隔墙心灵感应向两侧扩散的同心精神波纹 */
const GlyphPsyBrainwave: React.FC = () => (
  <g>
    <g
      fill="none"
      stroke="#2e1065"
      strokeOpacity="0.55"
      strokeWidth="3.4"
      strokeLinecap="round"
    >
      <path d="M-3.1,-3.1 A4.4,4.4 0 0,0 -3.1,3.1" />
      <path d="M3.1,-3.1 A4.4,4.4 0 0,1 3.1,3.1" />
      <path d="M-5.5,-5.3 A7.6,7.6 0 0,0 -5.5,5.3" />
      <path d="M5.5,-5.3 A7.6,7.6 0 0,1 5.5,5.3" />
    </g>
    <g fill="none" stroke="#ffffff" strokeWidth="1.9" strokeLinecap="round">
      <path d="M-3.1,-3.1 A4.4,4.4 0 0,0 -3.1,3.1" />
      <path d="M3.1,-3.1 A4.4,4.4 0 0,1 3.1,3.1" />
    </g>
    <g fill="none" stroke="#ede9fe" strokeWidth="1.6" strokeLinecap="round">
      <path d="M-5.5,-5.3 A7.6,7.6 0 0,0 -5.5,5.3" />
      <path d="M5.5,-5.3 A7.6,7.6 0 0,1 5.5,5.3" />
    </g>
    <circle r="2.5" fill="#2e1065" fillOpacity="0.55" />
    <circle r="1.9" fill="#ffffff" />
    <circle cx="-0.5" cy="-0.5" r="0.6" fill="#f5d0fe" />
  </g>
)

/** 上三门共享物象：解剖结构准确且极简醒目的双人握手剪影（宽袖口直连手腕 + 拇指回扣 + 斜向并拢手指，18px 下依然清晰） */
const GlyphTrustHandshake: React.FC = () => (
  <g>
    {/* 左右斜伸而入的宽平袖口（与手腕平滑衔接，不收缩成三角糖纸） */}
    <polygon
      points="-8.5,-0.9 -5.5,-4.9 -3.0,-3.0 -6.0,1.0"
      fill="#bae6fd"
      stroke="#083344"
      strokeWidth="1.25"
      strokeLinejoin="round"
    />
    <polygon
      points="8.5,-0.9 5.5,-4.9 3.0,-3.0 6.0,1.0"
      fill="#e0f2fe"
      stroke="#083344"
      strokeWidth="1.25"
      strokeLinejoin="round"
    />
    {/* 双掌相握完整纯白主轮廓 */}
    <path
      d="M-5.5,0.4 L-3.2,-2.7 C-2.0,-4.0 -0.6,-4.2 0.5,-3.6 C1.4,-4.2 2.4,-3.9 3.3,-2.7 L5.5,0.4 C6.0,1.1 5.7,2.0 4.8,2.5 L1.5,5.0 C0.5,5.7 -0.8,5.6 -1.8,4.9 L-5.1,2.2 C-5.8,1.6 -5.9,0.9 -5.5,0.4 Z"
      fill="#ffffff"
      stroke="#083344"
      strokeWidth="1.35"
      strokeLinejoin="round"
    />
    {/* 上方交叠拇指回扣并顺接食指斜向延伸（开放式连续折线，绝不画封闭圆岛） */}
    <path
      d="M0.5,-3.6 L-2.1,-1.5 C-2.9,-0.8 -2.8,0.3 -1.9,0.8 C-1.1,1.2 -0.1,0.9 0.7,0.1 L1.4,-0.5 L4.7,2.2"
      fill="none"
      stroke="#083344"
      strokeWidth="1.45"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
    {/* 右下并拢紧握的指缝斜线（间距充足，18px 下不粘连） */}
    <line
      x1="0.2"
      y1="1.3"
      x2="3.2"
      y2="3.7"
      stroke="#083344"
      strokeWidth="1.35"
      strokeLinecap="round"
    />
    <line
      x1="-1.2"
      y1="2.6"
      x2="1.4"
      y2="4.7"
      stroke="#083344"
      strokeWidth="1.35"
      strokeLinecap="round"
    />
  </g>
)

/** 下一门共享物象：推开后透出外面暖光的病房门 */
const GlyphFreedomDoorway: React.FC = () => (
  <g>
    {/* 门缝洒落在地面的暖光 */}
    <polygon points="-0.4,6.1 4.9,6.1 7.3,7.9 1.4,7.9" fill="#fde68a" fillOpacity="0.85" />
    {/* 门框与门外暖光 */}
    <rect
      x="-4.9"
      y="-6.8"
      width="9.8"
      height="12.9"
      rx="0.8"
      fill="#fef3c7"
      stroke="#1e1b4b"
      strokeWidth="1.35"
    />
    <rect x="-0.2" y="-5.8" width="4.2" height="10.9" fill="#fde68a" />
    {/* 向内推开的门扇 */}
    <polygon
      points="-4.9,-6.8 -0.4,-5.2 -0.4,4.6 -4.9,6.1"
      fill="#ffffff"
      stroke="#1e1b4b"
      strokeWidth="1.25"
      strokeLinejoin="round"
    />
    <polygon points="-3.9,-4.5 -1.4,-3.7 -1.4,-1.6 -3.9,-2.2" fill="#c7d2fe" />
    <circle cx="-1.5" cy="0.9" r="0.85" fill="#1e1b4b" />
  </g>
)

/** 下二门共享物象：精密光学调查放大镜 */
const GlyphClueMagnifier: React.FC = () => (
  <g>
    <line x1="1.6" y1="1.6" x2="6.3" y2="6.3" stroke="#022c22" strokeWidth="3.6" strokeLinecap="round" />
    <line x1="2.0" y1="2.0" x2="6.3" y2="6.3" stroke="#f8fafc" strokeWidth="2.1" strokeLinecap="round" />
    <circle cx="-1.6" cy="-1.6" r="4.6" fill="#ccfbf1" fillOpacity="0.5" stroke="#022c22" strokeWidth="3.0" />
    <circle cx="-1.6" cy="-1.6" r="4.6" fill="none" stroke="#ffffff" strokeWidth="1.75" />
    <path
      d="M-4.2,-2.2 A2.9,2.9 0 0,1 -2.0,-4.3"
      fill="none"
      stroke="#ffffff"
      strokeWidth="1.2"
      strokeLinecap="round"
    />
  </g>
)

/** 下三门共享物象：带暗中裂痕的高危警示三角牌 */
const GlyphSchemeHazard: React.FC = () => (
  <g>
    <path
      d="M0,-6.6 L6.7,5.0 C7.1,5.8 6.6,6.5 5.8,6.5 H-5.8 C-6.6,6.5 -7.1,5.8 -6.7,5.0 Z"
      fill="#ffffff"
      stroke="#4c0519"
      strokeWidth="1.3"
      strokeLinejoin="round"
    />
    <polyline
      points="3.5,-0.2 1.9,1.1 3.3,2.3 2.1,3.7"
      fill="none"
      stroke="#be123c"
      strokeWidth="1.0"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
    <line x1="-0.4" y1="-2.6" x2="-0.4" y2="1.6" stroke="#9f1239" strokeWidth="2.1" strokeLinecap="round" />
    <circle cx="-0.4" cy="4.0" r="1.15" fill="#9f1239" />
  </g>
)

/** 理智共享物象：侧面人头轮廓与颅内平静的螺旋 */
const GlyphSanityMind: React.FC = () => (
  <g>
    <path
      d="M-3.4,6.8 L-3.4,3.7 C-5.7,2.4 -6.6,-0.1 -6.1,-2.6 C-5.5,-5.7 -2.7,-7.2 0.4,-7.0 C3.7,-6.8 5.8,-4.5 5.8,-1.6 L7.0,0.9 L5.5,1.3 L5.7,3.1 C5.7,3.9 5.1,4.3 4.3,4.3 L2.8,4.3 L2.8,6.8 Z"
      fill="#ffffff"
      stroke="#042f2e"
      strokeWidth="1.2"
      strokeLinejoin="round"
    />
    <path
      d="M0.5,-1.5 A1.15,1.15 0 1,1 -0.7,-2.6 A2.5,2.5 0 1,1 -2.8,-0.5"
      fill="none"
      stroke="#0d9488"
      strokeWidth="1.55"
      strokeLinecap="round"
    />
  </g>
)

/** 羁绊共享物象：银白与暖金上下穿插紧扣的双生圆环 */
const GlyphBondRings: React.FC = () => (
  <g>
    <circle cx="-2.5" cy="0.4" r="4.0" fill="none" stroke="#500724" strokeWidth="3.1" />
    <circle cx="2.5" cy="0.4" r="4.0" fill="none" stroke="#500724" strokeWidth="3.1" />
    <circle cx="-2.5" cy="0.4" r="4.0" fill="none" stroke="#ffffff" strokeWidth="1.9" />
    <circle cx="2.5" cy="0.4" r="4.0" fill="none" stroke="#fde68a" strokeWidth="1.9" />
    <path d="M-0.4,-3.0 A4.0,4.0 0 0,1 1.5,0.4" fill="none" stroke="#500724" strokeWidth="3.1" strokeLinecap="round" />
    <path d="M-0.4,-3.0 A4.0,4.0 0 0,1 1.5,0.4" fill="none" stroke="#ffffff" strokeWidth="1.9" strokeLinecap="round" />
  </g>
)

/** 外界物象：地底之上都市天际线与久违的暖阳 */
const GlyphOutsideSkyline: React.FC = () => (
  <g>
    <circle cx="2.2" cy="-2.9" r="3.0" fill="#fde047" stroke="#713f12" strokeWidth="0.8" />
    <path
      d="M-6.2,5.0 V1.0 H-4.2 V-1.8 H-1.9 V1.7 H-0.2 V-0.5 H1.9 V2.2 H3.4 V-0.9 H4.3 V-4.4 H5.2 V-0.9 H6.2 V5.0 A8.0,8.0 0 0,1 -6.2,5.0 Z"
      fill="#ffffff"
      stroke="#0c4a6e"
      strokeWidth="0.95"
      strokeLinejoin="round"
    />
    <path d="M-3.5,0.1 V0.9 M-2.6,0.1 V0.9 M0.7,0.8 V1.6 M4.75,-2.4 V-1.6" stroke="#0284c7" strokeWidth="0.75" />
  </g>
)

/** 事件物象：打完立即结算入事件堆的纯白醒目向下粗箭头 */
const GlyphEventBolt: React.FC = () => (
  <g>
    <polygon
      points="-2.5,-6.2 2.5,-6.2 2.5,-0.3 5.8,-0.3 0,6.3 -5.8,-0.3 -2.5,-0.3"
      fill="#ffffff"
      stroke="#7c2d12"
      strokeWidth="1.2"
      strokeLinejoin="round"
    />
    <rect x="-1.5" y="-5.1" width="3.0" height="1.2" rx="0.4" fill="#ffedd5" />
  </g>
)

/** 路线物象：安全出口指示牌上奔向出口的人形 */
const GlyphRouteRunner: React.FC = () => (
  <g>
    <g fill="none" stroke="#064e3b" strokeOpacity="0.5" strokeWidth="3.4" strokeLinecap="round" strokeLinejoin="round">
      <polyline points="1.2,-2.6 -0.9,1.3" />
      <polyline points="-3.6,-1.0 -0.4,-2.8 2.4,-0.6 4.4,-1.6" />
      <polyline points="-0.9,1.3 2.2,3.0 1.6,6.0" />
      <polyline points="-0.9,1.3 -2.6,3.6 -5.4,3.6" />
    </g>
    <g fill="none" stroke="#ffffff" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round">
      <polyline points="1.2,-2.6 -0.9,1.3" />
      <polyline points="-3.6,-1.0 -0.4,-2.8 2.4,-0.6 4.4,-1.6" />
      <polyline points="-0.9,1.3 2.2,3.0 1.6,6.0" />
      <polyline points="-0.9,1.3 -2.6,3.6 -5.4,3.6" />
    </g>
    <circle cx="2.4" cy="-5.0" r="1.75" fill="#ffffff" stroke="#064e3b" strokeOpacity="0.5" strokeWidth="0.8" />
  </g>
)

/** 实验价值物象：圣心医院护士胸口银色倒垂双叉树徽记 */
const GlyphExpInvertedTree: React.FC = () => (
  <g>
    {/* 左右评级银金弧翼 */}
    <path
      d="M-7.6,5.0 C-10.2,2.5 -10.2,-2.6 -7.6,-5.1 M7.6,5.0 C10.2,2.5 10.2,-2.6 7.6,-5.1"
      fill="none"
      stroke="#fcd34d"
      strokeWidth="1.25"
      strokeLinecap="round"
    />
    {/* 树干暗底衬边提升极小尺寸锐度 */}
    <g
      fill="none"
      stroke="#091117"
      strokeWidth="3.0"
      strokeLinecap="round"
      strokeLinejoin="round"
    >
      <path d="M0,-5.8 V-1.3 M0,-1.3 L-3.7,2.2 M0,-1.3 L3.7,2.2" />
      <path d="M-3.7,2.2 L-5.6,5.7 M-3.7,2.2 L-1.7,5.7 M3.7,2.2 L1.7,5.7 M3.7,2.2 L5.6,5.7" />
    </g>
    {/* 银白倒垂双叉主干与一级分叉 */}
    <path
      d="M0,-5.8 V-1.3 M0,-1.3 L-3.7,2.2 M0,-1.3 L3.7,2.2"
      fill="none"
      stroke="#f8fafc"
      strokeWidth="1.95"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
    {/* 银灰二级倒垂末梢分叉 */}
    <path
      d="M-3.7,2.2 L-5.6,5.7 M-3.7,2.2 L-1.7,5.7 M3.7,2.2 L1.7,5.7 M3.7,2.2 L5.6,5.7"
      fill="none"
      stroke="#dbe4ec"
      strokeWidth="1.5"
      strokeLinecap="round"
    />
    {/* 顶部根源金银冠点 */}
    <circle cx="0" cy="-6.1" r="1.5" fill="#fde047" stroke="#091117" strokeWidth="0.75" />
  </g>
)

/**
 * 牌面插画窗口用的大尺寸标志物象（只画物象本身，不带圆章底座）
 */
export const TagGlyph: React.FC<{ tag: CardTag | 'none' }> = ({ tag }) => {
  switch (tag) {
    case 'psy':
      return <GlyphPsyBrainwave />
    case 'trust':
      return <GlyphTrustHandshake />
    case 'clue':
      return <GlyphClueMagnifier />
    case 'scheme':
      return <GlyphSchemeHazard />
    case 'freedom':
      return <GlyphFreedomDoorway />
    case 'sanity':
      return <GlyphSanityMind />
    case 'bond':
      return <GlyphBondRings />
    case 'outside':
      return <GlyphOutsideSkyline />
    case 'event':
      return <GlyphEventBolt />
    case 'truth':
      return <GlyphTruthEye />
    case 'place':
      return <GlyphPlaceWard />
    case 'item':
      return <GlyphItemCase />
    default:
      return <GlyphNone />
  }
}

/** 真相物象：带睫线的洞悉之眼 */
const GlyphTruthEye: React.FC = () => (
  <g>
    <path
      d="M0,-6.6 V-4.9 M-3.8,-5.4 L-2.9,-4.0 M3.8,-5.4 L2.9,-4.0"
      stroke="#334155"
      strokeWidth="1.15"
      strokeLinecap="round"
    />
    <path
      d="M-7.4,0.5 Q0,-5.5 7.4,0.5 Q0,6.5 -7.4,0.5 Z"
      fill="#ffffff"
      stroke="#0f172a"
      strokeWidth="1.55"
      strokeLinejoin="round"
    />
    <circle cx="0" cy="0.5" r="3.2" fill="#1d4ed8" />
    <circle cx="0" cy="0.5" r="1.45" fill="#0f172a" />
    <circle cx="-1.0" cy="-0.5" r="0.8" fill="#ffffff" />
  </g>
)

/** 地点物象：三角山墙拱门的院区建筑 */
const GlyphPlaceWard: React.FC = () => (
  <g>
    <path d="M0,-7.0 V-4.6 M-1.2,-5.8 H1.2" stroke="#e2e8f0" strokeWidth="1.2" strokeLinecap="round" />
    <polygon
      points="-6.7,5.4 -6.7,-0.2 0,-4.6 6.7,-0.2 6.7,5.4"
      fill="#f8fafc"
      stroke="#0f172a"
      strokeWidth="1.15"
      strokeLinejoin="round"
    />
    <line x1="-5.7" y1="0" x2="5.7" y2="0" stroke="#64748b" strokeWidth="0.85" />
    <path d="M-1.9,5.4 V2.1 A1.9,1.9 0 0,1 1.9,2.1 V5.4 Z" fill="#1e293b" />
    <rect x="-5.0" y="1.4" width="1.8" height="2.1" rx="0.3" fill="#334155" />
    <rect x="3.2" y="1.4" width="1.8" height="2.1" rx="0.3" fill="#334155" />
  </g>
)

/** 物品物象：双卡扣密封样本器械箱 */
const GlyphItemCase: React.FC = () => (
  <g>
    <path d="M-2.6,-3.9 V-5.9 H2.6 V-3.9" fill="none" stroke="#1e293b" strokeWidth="1.6" strokeLinejoin="round" />
    <rect x="-6.5" y="-3.9" width="13.0" height="9.2" rx="1.5" fill="#ffffff" stroke="#1e293b" strokeWidth="1.25" />
    <line x1="-6.2" y1="0.4" x2="6.2" y2="0.4" stroke="#94a3b8" strokeWidth="1.0" />
    <rect x="-4.0" y="-0.9" width="2.0" height="2.5" rx="0.4" fill="#fbbf24" stroke="#1e293b" strokeWidth="0.65" />
    <rect x="2.0" y="-0.9" width="2.0" height="2.5" rx="0.4" fill="#fbbf24" stroke="#1e293b" strokeWidth="0.65" />
  </g>
)

/** 无标志物象：空集斜杠圆环 */
const GlyphNone: React.FC = () => (
  <g>
    <circle r="4.3" fill="none" stroke="#64748b" strokeWidth="1.6" />
    <line x1="-3.2" y1="3.2" x2="3.2" y2="-3.2" stroke="#64748b" strokeWidth="1.6" strokeLinecap="round" />
  </g>
)

/* ==================== 二、《白屋》冷峻临床实验档案风容器底座 ==================== */

/**
 * 1. 五门现成库存容器：现代临床亚克力药匣圆角方章（纤细石板外框 + 冷瓷白内环 + 斜向玻璃清透反光）
 */
const ClinicalAcrylicSquareBase: React.FC<{
  bgTop: string
  bgBot: string
  innerTint: string
}> = ({ bgTop, bgBot, innerTint }) => (
  <g>
    {/* 深石板细外框 */}
    <rect x="-11" y="-11" width="22" height="22" rx="4.2" fill="#16212b" />
    {/* 药匣底色：下半深一档 */}
    <rect x="-10" y="-10" width="20" height="20" rx="3.4" fill={bgBot} />
    <rect x="-10" y="-10" width="20" height="14.6" rx="3.4" fill={bgTop} />
    <circle cx="0" cy="-0.6" r="7.0" fill={innerTint} fillOpacity="0.26" />
    {/* 冷银内倒角 */}
    <rect
      x="-9.4"
      y="-9.4"
      width="18.8"
      height="18.8"
      rx="2.9"
      fill="none"
      stroke="#ffffff"
      strokeOpacity="0.5"
      strokeWidth="0.8"
    />
    {/* 顶部亚克力反光 */}
    <path
      d="M-9.2,-6.4 C-9.2,-8.2 -8.2,-9.2 -6.4,-9.2 H6.4 C8.2,-9.2 9.2,-8.2 9.2,-6.4 V-3.6 Q0,-1.4 -9.2,-3.6 Z"
      fill="#ffffff"
      fillOpacity="0.16"
    />
    {/* 底部压暗 */}
    <path d="M-9.4,6.6 Q0,8.6 9.4,6.6 V7.0 Q9.4,9.4 7.0,9.4 H-7.0 Q-9.4,9.4 -9.4,7.0 Z" fill="#000000" fillOpacity="0.14" />
  </g>
)

/**
 * 2. 十二类常驻标志容器：冷瓷银环临床档案圆形徽章（克制清冷色调 + 纤细白瓷内圈）
 */
const ClinicalMedallionOrbBase: React.FC<{
  bgTop: string
  bgBot: string
  innerTint: string
  outerStroke?: string
  innerRing?: string
  glossOpacity?: number
}> = ({
  bgTop,
  bgBot,
  innerTint,
  outerStroke = '#1e293b',
  innerRing = '#ffffff',
  glossOpacity = 0.2
}) => (
  <g>
    {/* 深石板外沿与冷银斜面环 */}
    <circle r="11.1" fill={outerStroke} />
    <circle r="10.1" fill="#dbe3ea" />
    <circle r="9.3" fill={bgBot} />
    <circle cx="0" cy="-0.9" r="8.4" fill={bgTop} />
    <circle cx="-1.2" cy="-2.0" r="5.6" fill={innerTint} fillOpacity="0.32" />
    <circle
      r="8.6"
      fill="none"
      stroke={innerRing}
      strokeOpacity="0.45"
      strokeWidth="0.75"
    />
    <path
      d="M-7.9,-2.6 A8.3,8.3 0 0,1 7.9,-2.6 Q0,-0.4 -7.9,-2.6 Z"
      fill="#ffffff"
      fillOpacity={glossOpacity}
    />
  </g>
)

/**
 * 3. 通用行动力【体力】专属容器：圣心琥珀体征切角六边胶囊盾章（保留组件导出名向后兼容，彻底废除太空螺母卡槽）
 *    - 传入 value 时：在清透琥珀瓷芯正中央印深石板墨色数值
 *    - 未传 value 时：在正中央绘制临床心搏生命之心与纯白脉搏跳动线
 */
export const GoldOctagonStaminaPlate: React.FC<{
  value?: number | string
  discounted?: boolean
  muted?: boolean
}> = ({ value, discounted = false, muted = false }) => {
  const outerStroke = muted ? '#64748b' : discounted ? '#047857' : '#b45309'
  const baseFill = muted ? '#e2e8f0' : discounted ? '#6ee7b7' : '#fcd34d'
  const coreFill = muted ? '#f8fafc' : discounted ? '#d1fae5' : '#fef3c7'
  const textFill = muted ? '#475569' : discounted ? '#064e3b' : '#0f172a'

  const textStr = value !== undefined ? String(value) : ''
  const fontSize =
    textStr.length >= 3 ? '8.2' : textStr.length === 2 ? '10.0' : '11.4'

  return (
    <g>
      {/* 圣心临床体征切角六边盾章外轮廓（与方形药匣、圆形档案章一眼区分） */}
      <polygon
        points="-5.8,-10.8 5.8,-10.8 10.8,-4.2 10.8,4.2 5.8,10.8 -5.8,10.8 -10.8,4.2 -10.8,-4.2"
        fill={baseFill}
        stroke="#1e293b"
        strokeWidth="1.2"
        strokeLinejoin="round"
      />
      {/* 内层冷瓷亮边与琥珀浅芯 */}
      <polygon
        points="-4.9,-9.1 4.9,-9.1 9.1,-3.5 9.1,3.5 4.9,9.1 -4.9,9.1 -9.1,3.5 -9.1,-3.5"
        fill={coreFill}
        stroke={outerStroke}
        strokeOpacity="0.55"
        strokeWidth="0.8"
        strokeLinejoin="round"
      />
      {/* 顶部清透玻璃反光 */}
      <path
        d="M-8.6,-3.2 L-4.6,-8.6 H4.6 L8.6,-3.2 V-0.4 Q0,1.8 -8.6,-0.4 Z"
        fill="#ffffff"
        fillOpacity="0.48"
      />
      {value !== undefined ? (
        <text
          x="0"
          y="3.8"
          textAnchor="middle"
          fontSize={fontSize}
          fontWeight="900"
          fontFamily="ui-monospace, SFMono-Regular, 'Segoe UI', system-ui, sans-serif"
          fill={textFill}
        >
          {textStr}
        </text>
      ) : (
        <g>
          {/* 临床心搏生命之心与纯白心电脉搏线（直观代表体质与身体体力，告别电力闪电标） */}
          <path
            d="M0,5.9 C-1.8,4.3 -6.4,1.0 -6.4,-2.5 C-6.4,-5.0 -4.4,-6.5 -2.3,-6.5 C-0.9,-6.5 -0.2,-5.7 0,-4.6 C0.2,-5.7 0.9,-6.5 2.3,-6.5 C4.4,-6.5 6.4,-5.0 6.4,-2.5 C6.4,1.0 1.8,4.3 0,5.9 Z"
            fill="#e11d48"
            stroke="#0f172a"
            strokeWidth="1.05"
            strokeLinejoin="round"
          />
          <polyline
            points="-4.5,-0.4 -2.0,-0.4 -1.0,-2.8 0.5,2.1 1.7,-1.4 2.6,-0.4 4.5,-0.4"
            fill="none"
            stroke="#ffffff"
            strokeWidth="1.3"
            strokeLinecap="round"
            strokeLinejoin="round"
          />
        </g>
      )}
    </g>
  )
}

/**
 * 4. 圣心临床冷青蓝精密主动行动转换箭头（对标 .assets/white_house_card_types.svg）
 */
export const ActionArrow: React.FC<{ size?: number }> = ({ size = 16 }) => {
  const h = Math.max(10, Math.round(size * 0.72))
  return (
    <svg
      width={size}
      height={h}
      viewBox="-11 -7 22 14"
      className="wh-clinical-arrow-svg"
      aria-hidden="true"
    >
      <line
        x1="-9.2"
        y1="0"
        x2="5.4"
        y2="0"
        stroke="#0284c7"
        strokeWidth="2.5"
        strokeLinecap="round"
      />
      <polygon
        points="2.8,-4.8 9.8,0 2.8,4.8"
        fill="#0284c7"
        stroke="#0369a1"
        strokeWidth="0.6"
        strokeLinejoin="round"
      />
    </svg>
  )
}

/**
 * 5. 冷石板双点监测被动分隔符
 */
export const ColonSymbol: React.FC<{ size?: number }> = ({ size = 12 }) => (
  <svg
    width={Math.max(5, Math.round(size * 0.42))}
    height={size}
    viewBox="-3 -7 6 14"
    className="wh-clinical-colon-svg"
    aria-hidden="true"
  >
    <circle cx="0" cy="-3.2" r="1.45" fill="#334155" />
    <circle cx="0" cy="3.2" r="1.45" fill="#334155" />
  </svg>
)

/* ==================== 三、全项目统一圣心医院临床矢量图标主组件 ==================== */

export const ResourceIcon: React.FC<{
  type: IconSymbolType
  size?: number
  value?: number | string
  discounted?: boolean
  showTitle?: boolean
}> = ({ type, size = 18, value, discounted = false, showTitle = false }) => {
  const label = ICON_TITLES[type]
  const isWide =
    type === 'expValue' || type === 'authority' || type === 'firstPlayer'
  const width = isWide ? Math.round(size * 1.26) : size
  const viewBox = isWide ? '-15 -12 30 24' : '-12 -12 24 24'

  return (
    <svg
      width={width}
      height={size}
      viewBox={viewBox}
      className="wh-inline-icon"
      aria-label={label}
    >
      {showTitle && <title>{label}</title>}

      {/* 1. 通用行动力【体力】：圣心琥珀体征切角六边胶囊盾章 */}
      {type === 'stamina' && (
        <GoldOctagonStaminaPlate value={value} discounted={discounted} />
      )}

      {/* 2. 上二门库存【异能】：灵能幽紫临床亚克力方章 + 脑电监护脉冲波 */}
      {type === 'psy' && (
        <g>
          <ClinicalAcrylicSquareBase
            bgTop="#7c3aed"
            bgBot="#5b21b6"
            innerTint="#ddd6fe"
          />
          <GlyphPsyBrainwave />
        </g>
      )}

      {/* 3. 上三门库存【信任度】：临床青蓝亚克力方章 + 双袖相握双手 */}
      {type === 'trust' && (
        <g>
          <ClinicalAcrylicSquareBase
            bgTop="#0891b2"
            bgBot="#155e75"
            innerTint="#bae6fd"
          />
          <GlyphTrustHandshake />
        </g>
      )}

      {/* 4. 下一门库存【机会】：冷调深靛亚克力方章 + 推开透出晨光的纯白病房门 */}
      {type === 'opp' && (
        <g>
          <ClinicalAcrylicSquareBase
            bgTop="#4f46e5"
            bgBot="#312e81"
            innerTint="#c7d2fe"
          />
          <GlyphFreedomDoorway />
        </g>
      )}

      {/* 5. 下二门库存【线索】：临床翡绿亚克力方章 + 精密调查放大镜 */}
      {type === 'clue' && (
        <g>
          <ClinicalAcrylicSquareBase
            bgTop="#059669"
            bgBot="#065f46"
            innerTint="#a7f3d0"
          />
          <GlyphClueMagnifier />
        </g>
      )}

      {/* 6. 下三门库存【隐患】：警示绯红亚克力方章 + 高危裂痕三角感叹牌 */}
      {type === 'hazard' && (
        <g>
          <ClinicalAcrylicSquareBase
            bgTop="#e11d48"
            bgBot="#9f1239"
            innerTint="#fecdd3"
          />
          <GlyphSchemeHazard />
        </g>
      )}

      {/* 7. 【理智】：冷青碧心智护盾章 + 侧面人头与清醒螺旋脑波 */}
      {type === 'sanity' && (
        <g>
          <path
            d="M0,-10.9 L9.6,-7.1 V0.9 C9.6,6.4 5.0,9.6 0,11.0 C-5.0,9.6 -9.6,6.4 -9.6,0.9 V-7.1 Z"
            fill="#0d9488"
            stroke="#1e293b"
            strokeWidth="1.2"
            strokeLinejoin="round"
          />
          <path
            d="M0,-9.4 L8.2,-6.1 V0.7 C8.2,5.4 4.2,8.1 0,9.4 C-4.2,8.1 -8.2,5.4 -8.2,0.7 V-6.1 Z"
            fill="none"
            stroke="#ffffff"
            strokeOpacity="0.52"
            strokeWidth="0.85"
            strokeLinejoin="round"
          />
          <g transform="scale(0.82)">
            <GlyphSanityMind />
          </g>
        </g>
      )}

      {/* 8. 【羁绊】：烟粉绯红圆角章 + 银白暖金穿插紧扣双圆环 */}
      {type === 'bond' && (
        <g>
          <rect
            x="-10.4"
            y="-9.5"
            width="20.8"
            height="19.0"
            rx="5.4"
            fill="#db2777"
            stroke="#1e293b"
            strokeWidth="1.2"
          />
          <rect
            x="-8.9"
            y="-8.0"
            width="17.8"
            height="16.0"
            rx="4.2"
            fill="none"
            stroke="#ffffff"
            strokeOpacity="0.52"
            strokeWidth="0.85"
          />
          <GlyphBondRings />
        </g>
      )}

      {/* 9. 【实验价值】：院方金银镶边深石板临床评级胸章 + 银色倒垂双叉树徽记 */}
      {type === 'expValue' && (
        <g>
          <polygon
            points="-9.8,-10.9 9.8,-10.9 14.3,-4.2 14.3,3.8 9.4,10.9 -9.4,10.9 -14.3,3.8 -14.3,-4.2"
            fill="#101b22"
            strokeLinejoin="round"
          />
          <polygon
            points="-9.2,-9.9 9.2,-9.9 13.3,-3.8 13.3,3.4 8.8,9.9 -8.8,9.9 -13.3,3.4 -13.3,-3.8"
            fill="#d97706"
            strokeLinejoin="round"
          />
          <polygon
            points="-9.2,-9.9 9.2,-9.9 13.3,-3.8 13.3,0.4 -13.3,0.4 -13.3,-3.8"
            fill="#fbbf24"
            strokeLinejoin="round"
          />
          <polygon
            points="-8.1,-8.6 8.1,-8.6 11.9,-3.2 11.9,2.9 7.8,8.6 -7.8,8.6 -11.9,2.9 -11.9,-3.2"
            fill="#152834"
            stroke="#cbd5e1"
            strokeOpacity="0.65"
            strokeWidth="0.8"
            strokeLinejoin="round"
          />
          <path
            d="M-7.7,-8.1 H7.7 L11.2,-3.0 V-1.2 Q0,0.8 -11.2,-1.2 V-3.0 Z"
            fill="#ffffff"
            fillOpacity="0.1"
          />
          <GlyphExpInvertedTree />
        </g>
      )}

      {/* 10. 【因果力】：深邃曜石星辉双环圆章（呼应白屋总纲打破第四面墙的星辉因果，彻底废除火星棕球） */}
      {type === 'karma' &&
        (() => {
          const isNeg = value !== undefined && Number(value) < 0
          return (
            <g>
              <circle
                r="10.9"
                fill={isNeg ? '#881337' : '#0f172a'}
                stroke={isNeg ? '#4c0519' : '#334155'}
                strokeWidth="1.2"
              />
              <circle
                cx="0"
                cy="-0.5"
                r="9.3"
                fill={isNeg ? '#9f1239' : '#1e293b'}
              />
              <circle
                r="8.6"
                fill="none"
                stroke={isNeg ? '#fda4af' : '#cbd5e1'}
                strokeOpacity="0.75"
                strokeWidth="0.9"
              />
              {value !== undefined ? (
                <text
                  x="0"
                  y="3.8"
                  textAnchor="middle"
                  fontSize={String(value).length >= 3 ? '8.2' : '10.4'}
                  fontWeight="900"
                  fontFamily="ui-monospace, SFMono-Regular, 'Segoe UI', system-ui, sans-serif"
                  fill={isNeg ? '#ffe4e6' : '#fef08a'}
                >
                  {value}
                </text>
              ) : (
                <g>
                  <polygon
                    points="0,-5.0 1.2,-1.2 5.0,0 1.2,1.2 0,5.0 -1.2,1.2 -5.0,0 -1.2,-1.2"
                    fill="#94a3b8"
                    transform="rotate(45)"
                  />
                  <polygon
                    points="0,-6.6 1.7,-1.7 6.6,0 1.7,1.7 0,6.6 -1.7,1.7 -6.6,0 -1.7,-1.7"
                    fill="#fef08a"
                  />
                  <circle r="1.3" fill="#0f172a" />
                </g>
              )}
            </g>
          )
        })()}

      {/* 11. 全局【路线】：安全出口翡绿六边路标 + 奔向出口的人形 */}
      {type === 'route' && (
        <g>
          <polygon points="0,-11.4 10.0,-5.7 10.0,5.7 0,11.4 -10.0,5.7 -10.0,-5.7" fill="#16212b" strokeLinejoin="round" />
          <polygon points="0,-10.2 8.9,-5.1 8.9,5.1 0,10.2 -8.9,5.1 -8.9,-5.1" fill="#047857" />
          <polygon points="0,-10.2 8.9,-5.1 8.9,1.4 0,3.8 -8.9,1.4 -8.9,-5.1" fill="#059669" />
          <polygon
            points="0,-9.3 8.1,-4.6 8.1,4.6 0,9.3 -8.1,4.6 -8.1,-4.6"
            fill="none"
            stroke="#ffffff"
            strokeOpacity="0.45"
            strokeWidth="0.75"
            strokeLinejoin="round"
          />
          <GlyphRouteRunner />
        </g>
      )}

      {/* 12. 全局【权限】：深石板冷银医院门禁磁卡 + 冷青刷卡条与芯片锁孔 */}
      {type === 'authority' && (
        <g>
          <rect
            x="-13.8"
            y="-9.8"
            width="27.6"
            height="19.6"
            rx="2.8"
            fill="#0f172a"
            stroke="#334155"
            strokeWidth="1.2"
          />
          <rect
            x="-12.3"
            y="-8.3"
            width="24.6"
            height="16.6"
            rx="1.9"
            fill="#1e293b"
            stroke="#94a3b8"
            strokeWidth="0.9"
          />
          {/* 顶部冷青蓝电子感应磁条 */}
          <rect x="-11.7" y="-5.7" width="23.4" height="2.7" fill="#38bdf8" />
          {/* 左下银白芯片触点 */}
          <rect
            x="-9.4"
            y="-0.1"
            width="6.4"
            height="5.2"
            rx="0.9"
            fill="#e2e8f0"
            stroke="#475569"
            strokeWidth="0.7"
          />
          <line x1="-6.2" y1="-0.1" x2="-6.2" y2="5.1" stroke="#475569" strokeWidth="0.65" />
          <line x1="-9.4" y1="2.5" x2="-3.0" y2="2.5" stroke="#475569" strokeWidth="0.65" />
          {/* 右下门禁钥匙孔与感应波纹 */}
          <circle cx="4.9" cy="1.5" r="1.95" fill="#bae6fd" />
          <polygon points="3.9,2.6 5.9,2.6 6.4,5.5 3.4,5.5" fill="#bae6fd" />
          <path
            d="M8.2,-0.1 A3.4,3.4 0 0,1 8.2,4.6"
            fill="none"
            stroke="#7dd3fc"
            strokeWidth="1.1"
            strokeLinecap="round"
          />
        </g>
      )}

      {/* 13. 全局【混乱】：绯红八角走廊旋转警报灯（与三角裂痕【隐患】彻底区分） */}
      {type === 'chaos' && (
        <g>
          <polygon
            points="-4.5,-10.9 4.5,-10.9 10.9,-4.5 10.9,4.5 4.5,10.9 -4.5,10.9 -10.9,4.5 -10.9,-4.5"
            fill="#e11d48"
            stroke="#1e293b"
            strokeWidth="1.2"
            strokeLinejoin="round"
          />
          <polygon
            points="-3.9,-9.4 3.9,-9.4 9.4,-3.9 9.4,3.9 3.9,9.4 -3.9,9.4 -9.4,3.9 -9.4,-3.9"
            fill="none"
            stroke="#ffffff"
            strokeOpacity="0.5"
            strokeWidth="0.85"
            strokeLinejoin="round"
          />
          {/* 纯白透光警报灯罩与冷银底座 */}
          <path
            d="M-4.3,4.4 V-0.3 A4.3,4.3 0 0,1 4.3,-0.3 V4.4 Z"
            fill="#ffffff"
            stroke="#881337"
            strokeWidth="1.0"
          />
          <path
            d="M-2.1,4.0 V0.2 A2.1,2.1 0 0,1 0.2,-1.8"
            fill="none"
            stroke="#fb7185"
            strokeWidth="1.35"
            strokeLinecap="round"
          />
          <rect
            x="-6.0"
            y="4.2"
            width="12.0"
            height="2.6"
            rx="0.9"
            fill="#e2e8f0"
            stroke="#4c0519"
            strokeWidth="0.8"
          />
          <path
            d="M0,-8.2 V-5.8 M-6.3,-5.9 L-4.4,-4.2 M6.3,-5.9 L4.4,-4.2"
            fill="none"
            stroke="#ffe4e6"
            strokeWidth="1.7"
            strokeLinecap="round"
          />
        </g>
      )}

      {/* 14. 【手牌】：深石板蓝实验档案卡背 + 冰青菱星徽 */}
      {type === 'card' && (
        <g>
          <rect
            x="-7.4"
            y="-10.4"
            width="14.8"
            height="20.8"
            rx="2.2"
            fill="#1e293b"
            stroke="#0f172a"
            strokeWidth="1.2"
          />
          <rect
            x="-5.3"
            y="-8.3"
            width="10.6"
            height="16.6"
            rx="1.2"
            fill="#0f172a"
            stroke="#94a3b8"
            strokeWidth="0.85"
          />
          <polygon
            points="0,-4.2 1.4,-1.4 4.2,0 1.4,1.4 0,4.2 -1.4,1.4 -4.2,0 -1.4,-1.4"
            fill="#38bdf8"
          />
        </g>
      )}

      {/* 15. 【弃牌堆】：冷瓷灰虚线归档卡背 + 绯红退场斜叉 */}
      {type === 'discard' && (
        <g>
          <rect
            x="-7.4"
            y="-10.4"
            width="14.8"
            height="20.8"
            rx="2.2"
            fill="#f1f5f9"
            stroke="#475569"
            strokeWidth="1.2"
          />
          <rect
            x="-5.3"
            y="-8.3"
            width="10.6"
            height="16.6"
            rx="1.2"
            fill="none"
            stroke="#94a3b8"
            strokeWidth="0.95"
            strokeDasharray="2.2 1.6"
          />
          <path
            d="M-2.9,-2.9 L2.9,2.9 M2.9,-2.9 L-2.9,2.9"
            fill="none"
            stroke="#e11d48"
            strokeWidth="1.85"
            strokeLinecap="round"
          />
        </g>
      )}

      {/* 16. 【常驻标记】：四切面临床冰蓝菱形驻留棋子 */}
      {type === 'seat' && (
        <g>
          <polygon
            points="0,-9.8 9.8,0 0,9.8 -9.8,0"
            fill="#0284c7"
            stroke="#1e293b"
            strokeWidth="1.2"
            strokeLinejoin="round"
          />
          <polygon points="0,-8.4 0,0 -8.4,0" fill="#7dd3fc" />
          <polygon points="0,-8.4 8.4,0 0,0" fill="#0ea5e9" />
          <polygon points="0,0 0,8.4 -8.4,0" fill="#0284c7" />
          <polygon points="0,0 8.4,0 0,8.4" fill="#0369a1" />
        </g>
      )}

      {/* 17. 【轨道游标】：冷瓷白底深石板芯滑动方标 */}
      {type === 'cursor' && (
        <g>
          <rect
            x="-8.6"
            y="-8.6"
            width="17.2"
            height="17.2"
            rx="2.6"
            fill="#ffffff"
            stroke="#1e293b"
            strokeWidth="1.8"
          />
          <rect x="-3.4" y="-3.4" width="6.8" height="6.8" rx="1.1" fill="#0f172a" />
        </g>
      )}

      {/* 18. 【记忆】碎片徽标：微倾叠放的冷白病历相纸与星影残片 */}
      {type === 'memory' && (
        <g>
          <rect
            x="-7.4"
            y="-9.2"
            width="14.8"
            height="18.4"
            rx="1.8"
            transform="rotate(-8)"
            fill="#e2e8f0"
            stroke="#334155"
            strokeWidth="1.15"
          />
          <g transform="rotate(6)">
            <rect
              x="-7.2"
              y="-9.2"
              width="14.4"
              height="18.4"
              rx="1.8"
              fill="#ffffff"
              stroke="#1e293b"
              strokeWidth="1.2"
            />
            <rect
              x="-5.2"
              y="-7.2"
              width="10.4"
              height="10.8"
              rx="0.9"
              fill="#1e293b"
            />
            <path
              d="M-5.2,1.0 L-1.8,-1.6 L1.2,0.7 L3.2,-0.8 L5.2,1.0 V3.6 H-5.2 Z"
              fill="#0284c7"
            />
            <polygon
              points="0,-5.5 0.8,-3.6 2.7,-2.8 0.8,-2.0 0,-0.1 -0.8,-2.0 -2.7,-2.8 -0.8,-3.6"
              fill="#f8fafc"
            />
          </g>
        </g>
      )}

      {/* 19. 【先手】标记：深石板冷青边燕尾行动签 + 纯数字 1 */}
      {type === 'firstPlayer' && (
        <g>
          <polygon
            points="-13.4,-8.4 8.4,-8.4 13.6,0 8.4,8.4 -13.4,8.4 -10.4,0"
            fill="#0f172a"
            stroke="#38bdf8"
            strokeWidth="1.25"
            strokeLinejoin="round"
          />
          <text
            x="-0.8"
            y="4.1"
            textAnchor="middle"
            fontSize="11.8"
            fontWeight="900"
            fontFamily="ui-monospace, SFMono-Regular, 'Segoe UI', system-ui, sans-serif"
            fill="#f8fafc"
          >
            1
          </text>
        </g>
      )}

      {/* 20. 【专属标记】（叠放在常驻蓝牌上的方形样本/墨痕/记录计数块，严格区别于右上角圆形物品标志） */}
      {type === 'itemToken' && (
        <g>
          <rect
            x="-10.2"
            y="-10.2"
            width="20.4"
            height="20.4"
            rx="4.4"
            fill="#1e293b"
          />
          <rect
            x="-9.0"
            y="-9.0"
            width="18.0"
            height="18.0"
            rx="3.4"
            fill="#f59e0b"
          />
          <rect
            x="-7.1"
            y="-7.1"
            width="14.2"
            height="14.2"
            rx="2.3"
            fill="#fffbeb"
            stroke="#b45309"
            strokeWidth="0.9"
          />
          <polygon
            points="0,-5.0 5.0,0 0,5.0 -5.0,0"
            fill="#0d9488"
            stroke="#134e4a"
            strokeWidth="1.0"
            strokeLinejoin="round"
          />
          <polygon points="0,-3.2 3.2,0 0,0" fill="#5eead4" />
          <circle r="1.25" fill="#ffffff" />
        </g>
      )}
    </svg>
  )
}

/* ==================== 四、费用章、深石板临床监测属性槽与十二类圆形档案标志 ==================== */

/**
 * 牌面左上角打牌体力费用章：
 * - 默认渲染圣心琥珀体征切角盾章
 * - 当传入 baseCost 且实付费用降低时，同步展示冷灰缩略原价章 + 转换小箭头 + 医疗薄荷绿折后章
 */
export const StaminaCostBadge: React.FC<{
  cost: number
  baseCost?: number
  discounted?: boolean
  size?: 'sm' | 'md'
}> = ({ cost, baseCost, discounted = false, size = 'md' }) => {
  const px = size === 'sm' ? 24 : 29
  const showDual =
    baseCost !== undefined && baseCost !== cost && discounted
  const oldPx = size === 'sm' ? 16 : 19

  return (
    <span className="wh-octagon-cost-wrap" title={`体力 ${cost}`}>
      {showDual && (
        <span className="wh-cost-dual-origin">
          <svg
            width={oldPx}
            height={oldPx}
            viewBox="-12 -12 24 24"
            className="wh-inline-icon"
            aria-hidden="true"
          >
            <GoldOctagonStaminaPlate value={baseCost} muted={true} />
          </svg>
          <span className="wh-cost-arrow-mini">
            <svg width="7" height="9" viewBox="0 0 8 10" aria-hidden="true">
              <polygon points="1,1 7,5 1,9" fill="#059669" />
            </svg>
          </span>
        </span>
      )}
      <ResourceIcon
        type="stamina"
        size={px}
        value={cost}
        discounted={discounted}
      />
    </span>
  )
}

/**
 * 圣心医院深石板临床监护仪刻度槽（表达六门个人常驻属性，彻底废除火星土棕工地斜纹框）：
 * - 深石板蓝灰监测底（#0f172a -> #1e293b）+ 精密银灰边框 + 底部毫米心电刻度纹
 * - 内部直接镶嵌对应资源的图标与 +X/-X 数值，一眼区分「常驻属性」与「单枚无外框现存库存」
 */
export const ProductionBox: React.FC<{
  attr: AttributeKey
  amount: number
  showLabel?: boolean
  iconSize?: number
  mini?: boolean
}> = ({ attr, amount, showLabel = false, iconSize = 16, mini = false }) => {
  const res = ATTR_TO_RES[attr]
  const signVal = amount >= 0 ? `+${amount}` : `${amount}`
  const isNeg = amount < 0

  if (attr === 'physique') {
    return (
      <span
        className={
          mini
            ? 'wh-clinical-attr-box wh-clinical-attr-mini'
            : 'wh-clinical-attr-box'
        }
        title={`${ATTR_LABELS.physique} ${signVal}`}
      >
        {showLabel && (
          <span className="wh-clinical-attr-lbl">{ATTR_LABELS.physique}</span>
        )}
        <ResourceIcon
          type="stamina"
          size={mini ? Math.max(17, iconSize + 3) : Math.max(20, iconSize + 5)}
          value={signVal}
        />
      </span>
    )
  }

  return (
    <span
      className={
        mini
          ? 'wh-clinical-attr-box wh-clinical-attr-mini'
          : 'wh-clinical-attr-box'
      }
      title={`${ATTR_LABELS[attr]} ${signVal}`}
    >
      {showLabel && (
        <span className="wh-clinical-attr-lbl">{ATTR_LABELS[attr]}</span>
      )}
      <b
        className={`wh-clinical-attr-val ${isNeg ? 'wh-clinical-attr-val-neg' : ''}`}
      >
        {signVal}
      </b>
      <ResourceIcon type={res} size={iconSize} />
    </span>
  )
}

/**
 * 多项日常属性同槽聚合临床监测框（当单卡同时扣减与增加多项属性时，上排扣减、下排增加）
 */
export const ProductionBoxGroup: React.FC<{
  attributes: Partial<Record<AttributeKey, number>>
  iconSize?: number
  mini?: boolean
}> = ({ attributes, iconSize = 16, mini = false }) => {
  const entries = (Object.keys(attributes) as AttributeKey[])
    .map((k) => ({ attr: k, val: attributes[k] ?? 0 }))
    .filter((x) => x.val !== 0)

  if (entries.length === 0) return null
  if (entries.length === 1) {
    return (
      <ProductionBox
        attr={entries[0].attr}
        amount={entries[0].val}
        iconSize={iconSize}
        mini={mini}
      />
    )
  }

  const negItems = entries.filter((x) => x.val < 0)
  const posItems = entries.filter((x) => x.val > 0)
  const staSize = mini ? Math.max(17, iconSize + 3) : Math.max(20, iconSize + 5)

  const renderUnit = (attr: AttributeKey, val: number) => {
    const signVal = val >= 0 ? `+${val}` : `${val}`
    if (attr === 'physique') {
      return (
        <span
          key={attr}
          className="wh-clinical-attr-unit"
          title={`${ATTR_LABELS.physique} ${signVal}`}
        >
          <ResourceIcon type="stamina" size={staSize} value={signVal} />
        </span>
      )
    }
    return (
      <span
        key={attr}
        className="wh-clinical-attr-unit"
        title={`${ATTR_LABELS[attr]} ${signVal}`}
      >
        <b
          className={`wh-clinical-attr-val ${val < 0 ? 'wh-clinical-attr-val-neg' : ''}`}
        >
          {signVal}
        </b>
        <ResourceIcon type={ATTR_TO_RES[attr]} size={iconSize} />
      </span>
    )
  }

  return (
    <span
      className={`wh-clinical-attr-box wh-clinical-attr-group ${mini ? 'wh-clinical-attr-mini' : ''}`}
    >
      {negItems.length > 0 && (
        <span className="wh-clinical-attr-row">
          {negItems.map((it) => renderUnit(it.attr, it.val))}
        </span>
      )}
      {posItems.length > 0 && (
        <span className="wh-clinical-attr-row">
          {posItems.map((it) => renderUnit(it.attr, it.val))}
        </span>
      )}
    </span>
  )
}

const TAG_CLINICAL_PALETTE: Record<
  CardTag | 'none',
  {
    bgTop: string
    bgBot: string
    innerTint: string
    outerStroke?: string
    innerRing?: string
    gloss?: number
  }
> = {
  psy: { bgTop: '#7c3aed', bgBot: '#5b21b6', innerTint: '#ddd6fe' },
  trust: { bgTop: '#0891b2', bgBot: '#155e75', innerTint: '#bae6fd' },
  clue: { bgTop: '#059669', bgBot: '#065f46', innerTint: '#a7f3d0' },
  scheme: { bgTop: '#e11d48', bgBot: '#9f1239', innerTint: '#fecdd3' },
  freedom: { bgTop: '#4f46e5', bgBot: '#312e81', innerTint: '#c7d2fe' },
  sanity: { bgTop: '#0d9488', bgBot: '#115e59', innerTint: '#99f6e4' },
  // 真相：冷瓷纯白底 + 石板墨圈高反差档案章
  truth: {
    bgTop: '#ffffff',
    bgBot: '#f1f5f9',
    innerTint: '#ffffff',
    outerStroke: '#1e293b',
    innerRing: '#94a3b8',
    gloss: 0.45
  },
  bond: { bgTop: '#db2777', bgBot: '#9d174d', innerTint: '#fbcfe8' },
  outside: { bgTop: '#0284c7', bgBot: '#0369a1', innerTint: '#bae6fd' },
  // 地点：圣心医院冷石板建筑灰（彻底洗去泥土棕）
  place: { bgTop: '#475569', bgBot: '#334155', innerTint: '#cbd5e1' },
  // 物品：克制医疗琥珀金 + 纯白密封样本器械箱
  item: { bgTop: '#d97706', bgBot: '#b45309', innerTint: '#fde68a' },
  // 事件：克制信号橙红圆章 + 纯白向下瞬发脉冲箭头
  event: { bgTop: '#f97316', bgBot: '#c2410c', innerTint: '#fed7aa' },
  none: {
    bgTop: '#f1f5f9',
    bgBot: '#e2e8f0',
    innerTint: '#ffffff',
    outerStroke: '#64748b',
    innerRing: '#cbd5e1',
    gloss: 0.25
  }
}

/**
 * 12 类临床档案圆形标志章（冷瓷银环 + 克制高辨识底色 + 医院世界观具象实物剪影）
 */
export const TagMedallion: React.FC<{
  tag: CardTag | 'none'
  size?: number
  showTitle?: boolean
}> = ({ tag, size = 20, showTitle = true }) => {
  const pal = TAG_CLINICAL_PALETTE[tag]
  const titleText = tag === 'none' ? '无标' : TAG_LABELS[tag]

  return (
    <svg
      width={size}
      height={size}
      viewBox="-12 -12 24 24"
      className="wh-tag-medallion"
      aria-label={titleText}
    >
      {showTitle && <title>{titleText}</title>}
      <ClinicalMedallionOrbBase
        bgTop={pal.bgTop}
        bgBot={pal.bgBot}
        innerTint={pal.innerTint}
        outerStroke={pal.outerStroke}
        innerRing={pal.innerRing}
        glossOpacity={pal.gloss}
      />

      {/* 五门纵向完全同款物象 */}
      {tag === 'psy' && (
        <g transform="scale(0.86)">
          <GlyphPsyBrainwave />
        </g>
      )}
      {tag === 'trust' && (
        <g transform="scale(0.86)">
          <GlyphTrustHandshake />
        </g>
      )}
      {tag === 'clue' && (
        <g transform="scale(0.86)">
          <GlyphClueMagnifier />
        </g>
      )}
      {tag === 'scheme' && (
        <g transform="scale(0.85)">
          <GlyphSchemeHazard />
        </g>
      )}
      {tag === 'freedom' && (
        <g transform="scale(0.84)">
          <GlyphFreedomDoorway />
        </g>
      )}

      {/* 理智与羁绊纵向同款物象 */}
      {tag === 'sanity' && (
        <g transform="scale(0.8)">
          <GlyphSanityMind />
        </g>
      )}
      {tag === 'bond' && (
        <g transform="scale(0.86)">
          <GlyphBondRings />
        </g>
      )}

      {/* 真相、外界、地点、物品、事件与无标志：横向同款圆章 + 各自具象物象 */}
      {tag === 'truth' && <GlyphTruthEye />}
      {tag === 'outside' && <GlyphOutsideSkyline />}
      {tag === 'place' && <GlyphPlaceWard />}
      {tag === 'item' && <GlyphItemCase />}
      {tag === 'event' && <GlyphEventBolt />}
      {tag === 'none' && <GlyphNone />}
    </svg>
  )
}

export const TreeEmblem: React.FC<{ size?: number }> = ({ size = 16 }) => (
  <svg width={size} height={size} viewBox="-8 -8 16 16" aria-hidden="true" className="wh-tree-emblem">
    <circle r="7.5" fill="#f4f7f9" stroke="#16212b" strokeWidth="0.9" />
    <circle r="6.4" fill="none" stroke="#9fb0bd" strokeWidth="0.5" />
    <g fill="none" strokeLinecap="round" strokeLinejoin="round">
      <path d="M0,-4.4 V-1.0 L-3.0,2.0 M0,-1.0 L3.0,2.0" stroke="#16212b" strokeWidth="1.3" />
      <path d="M-3.0,2.0 L-4.3,4.4 M-3.0,2.0 L-1.7,4.4 M3.0,2.0 L1.7,4.4 M3.0,2.0 L4.3,4.4" stroke="#4d6070" strokeWidth="1.0" />
    </g>
    <circle cx="0" cy="-4.9" r="1.05" fill="#2bb7b0" stroke="#16212b" strokeWidth="0.5" />
  </svg>
)

/* ==================== 五、圣心临床准入条件签条与效果公式条 ==================== */

const STD_ACT_ICON: Partial<
  Record<StandardActionKey, 'route' | 'chaos' | 'authority' | 'sanity' | 'opp'>
> = {
  scout_route: 'route',
  sabotage: 'chaos',
  cooperate_exp: 'authority',
  meditate: 'sanity',
  act_cute: 'opp'
}

export const RequirementBadge: React.FC<{ req: RequirementSpec }> = ({ req }) => {
  return (
    <div className="wh-req-badges" title={describeRequirementText(req)}>
      {req.minTruth !== undefined && (
        <span className="wh-clinical-req-plaque wh-clinical-req-min">
          <b>{req.minTruth}</b>
          <TagMedallion tag="truth" size={15} />
        </span>
      )}
      {req.minTag !== undefined && (
        <span className="wh-clinical-req-plaque wh-clinical-req-min">
          <b>{req.minTag.count}</b>
          <TagMedallion tag={req.minTag.tag} size={15} />
        </span>
      )}
      {req.minSanity !== undefined && (
        <span className="wh-clinical-req-plaque wh-clinical-req-min">
          <ResourceIcon type="sanity" size={14} />
          <b>{req.minSanity}</b>
        </span>
      )}
      {req.minChaos !== undefined && (
        <span className="wh-clinical-req-plaque wh-clinical-req-min">
          <ResourceIcon type="chaos" size={14} />
          <b>{req.minChaos}</b>
        </span>
      )}
      {req.maxChaos !== undefined && (
        <span className="wh-clinical-req-plaque wh-clinical-req-max">
          <b>≤{req.maxChaos}</b>
          <ResourceIcon type="chaos" size={14} />
        </span>
      )}
      {req.minAuthority !== undefined && (
        <span className="wh-clinical-req-plaque wh-clinical-req-min">
          <ResourceIcon type="authority" size={14} />
          <b>{req.minAuthority}</b>
        </span>
      )}
      {req.minRoute !== undefined && (
        <span className="wh-clinical-req-plaque wh-clinical-req-min">
          <ResourceIcon type="route" size={14} />
          <b>{req.minRoute}</b>
        </span>
      )}
      {req.minBond !== undefined && (
        <span className="wh-clinical-req-plaque wh-clinical-req-min">
          <ResourceIcon type="bond" size={14} />
          <b>{req.minBond}</b>
        </span>
      )}
      {req.minResource !== undefined && (
        <span className="wh-clinical-req-plaque wh-clinical-req-min">
          <b>{req.minResource.count}</b>
          <ResourceIcon type={req.minResource.resource} size={14} />
        </span>
      )}
      {req.minPersonRelations !== undefined && (
        <span className="wh-clinical-req-plaque wh-clinical-req-min">
          <b>{req.minPersonRelations}</b>
          <ResourceIcon type="seat" size={13} />
        </span>
      )}
      {req.familiarWithPanelOrMinTag !== undefined && (
        <span className="wh-clinical-req-plaque wh-clinical-req-min">
          <ResourceIcon type="seat" size={13} />
          <span>/</span>
          <b>{req.familiarWithPanelOrMinTag.count}</b>
          <TagMedallion tag={req.familiarWithPanelOrMinTag.tag} size={14} />
        </span>
      )}
    </div>
  )
}

export const EffectIconsStrip: React.FC<{
  effect?: EffectSpec
  passive?: PassiveSpec
  blueAction?: EffectSpec
  vp?: VpSpec
  compact?: boolean
  showNativeNames?: boolean
  tokenName?: string
  showDescription?: boolean
  isRole?: boolean
}> = ({
  effect,
  passive,
  blueAction,
  vp,
  compact = false,
  showNativeNames = false,
  tokenName,
  showDescription,
  isRole = false
}) => {
  const iconSz = compact ? 14 : 16
  const staPlateSz = compact ? 18 : 21
  const arrowSz = compact ? 14 : 17
  const shouldShowDesc = showDescription ?? !compact

  const renderStaminaDelta = (delta: string | number, key: string, neg = false) => (
    <span key={key} className={`wh-fx-token ${neg ? 'wh-fx-neg' : 'wh-fx-pos'}`}>
      <ResourceIcon type="stamina" size={staPlateSz} value={delta} />
      {showNativeNames && <span>体力</span>}
    </span>
  )

  const collectCostTokens = (ef: EffectSpec, isActionCost = false): React.ReactNode[] => {
    const costs: React.ReactNode[] = []
    const cls = isActionCost ? 'wh-fx-token wh-fx-act-cost' : 'wh-fx-token wh-fx-neg'
    if (ef.sanitySpend) {
      costs.push(
        <span key="san-sp" className={cls}>
          <b>{isActionCost ? ef.sanitySpend : `-${ef.sanitySpend}`}</b>
          <ResourceIcon type="sanity" size={iconSz} />
          {showNativeNames && <span>理智</span>}
        </span>
      )
    }
    if (ef.resourcesSpend) {
      for (const k of Object.keys(ef.resourcesSpend) as ResourceKey[]) {
        const v = ef.resourcesSpend[k]
        if (v) {
          if (k === 'stamina') {
            costs.push(
              isActionCost ? (
                <span key="sp-stamina" className={cls}>
                  <ResourceIcon type="stamina" size={staPlateSz} value={v} />
                  {showNativeNames && <span>体力</span>}
                </span>
              ) : (
                renderStaminaDelta(`-${v}`, 'sp-stamina', true)
              )
            )
          } else {
            costs.push(
              <span key={`sp-${k}`} className={cls}>
                <b>{isActionCost ? v : `-${v}`}</b>
                <ResourceIcon type={k} size={iconSz} />
                {showNativeNames && <span>{RES_LABELS[k]}</span>}
              </span>
            )
          }
        }
      }
    }
    if (ef.spendSelfTokens) {
      costs.push(
        <span key="sp-tok" className={cls}>
          <b>{isActionCost ? ef.spendSelfTokens : `-${ef.spendSelfTokens}`}</b>
          <ResourceIcon type="itemToken" size={iconSz} />
        </span>
      )
    }
    if (ef.bondLose) {
      costs.push(
        <span key="bnd-ls" className={cls}>
          <b>{isActionCost ? ef.bondLose : `-${ef.bondLose}`}</b>
          <ResourceIcon type="bond" size={iconSz} />
          {showNativeNames && <span>羁绊</span>}
        </span>
      )
    }
    if (isActionCost && ef.burstResource) {
      const br = ef.burstResource
      costs.push(
        <span key="burst-cost" className={cls}>
          <b>
            {br.min}~{br.max}
          </b>
          <ResourceIcon type={br.resource} size={iconSz} />
        </span>
      )
    }
    return costs
  }

  const collectGainTokens = (ef: EffectSpec, isActionGain = false): React.ReactNode[] => {
    const items: React.ReactNode[] = []

    if (ef.attributes) {
      const attrKeys = (Object.keys(ef.attributes) as AttributeKey[]).filter(
        (k) => Boolean(ef.attributes![k])
      )
      if (attrKeys.length > 0) {
        if (!showNativeNames && attrKeys.length > 1) {
          items.push(
            <ProductionBoxGroup
              key="attr-group"
              attributes={ef.attributes}
              iconSize={iconSz}
              mini={compact}
            />
          )
        } else {
          for (const k of attrKeys) {
            const v = ef.attributes[k]
            if (v) {
              items.push(
                <ProductionBox
                  key={`at-${k}`}
                  attr={k}
                  amount={v}
                  showLabel={showNativeNames}
                  iconSize={iconSz}
                  mini={compact}
                />
              )
            }
          }
        }
      }
    }

    if (ef.expValue) {
      items.push(
        <span key="exp" className="wh-fx-token wh-fx-amber">
          <b>+{ef.expValue}</b>
          <ResourceIcon type="expValue" size={iconSz} />
          {showNativeNames && <span>实验价值</span>}
        </span>
      )
    }
    if (ef.sanityGain) {
      items.push(
        <span key="san-gn" className="wh-fx-token wh-fx-pos">
          <b>+{ef.sanityGain}</b>
          <ResourceIcon type="sanity" size={iconSz} />
          {showNativeNames && <span>理智</span>}
        </span>
      )
    }
    if (ef.bondGain) {
      items.push(
        <span key="bnd-gn" className="wh-fx-token wh-fx-pink">
          <b>+{ef.bondGain}</b>
          <ResourceIcon type="bond" size={iconSz} />
          {showNativeNames && <span>羁绊</span>}
        </span>
      )
    }
    if (ef.resourcesGain) {
      for (const k of Object.keys(ef.resourcesGain) as ResourceKey[]) {
        const v = ef.resourcesGain[k]
        if (v) {
          if (k === 'stamina') {
            items.push(renderStaminaDelta(`+${v}`, 'gn-stamina', false))
          } else {
            items.push(
              <span key={`gn-${k}`} className="wh-fx-token wh-fx-pos">
                <b>+{v}</b>
                <ResourceIcon type={k} size={iconSz} />
                {showNativeNames && <span>{RES_LABELS[k]}</span>}
              </span>
            )
          }
        }
      }
    }
    if (ef.scaledGain) {
      const sg = ef.scaledGain
      items.push(
        <span key="scaled" className="wh-fx-token wh-fx-pos">
          {sg.perAllSpendResource && (
            <>
              <ResourceIcon type={sg.perAllSpendResource} size={iconSz} />
              <ActionArrow size={arrowSz - 2} />
            </>
          )}
          {sg.perTag && (
            <>
              <TagMedallion tag={sg.perTag} size={iconSz} />
              <span>×</span>
            </>
          )}
          {sg.resource === 'stamina' ? (
            <ResourceIcon type="stamina" size={staPlateSz} value={`+${sg.amount}`} />
          ) : (
            <>
              <b>+{sg.amount}</b>
              {sg.resource === 'sanity' ? (
                <ResourceIcon type="sanity" size={iconSz} />
              ) : sg.resource === 'expValue' ? (
                <ResourceIcon type="expValue" size={iconSz} />
              ) : (
                <ResourceIcon type={sg.resource} size={iconSz} />
              )}
            </>
          )}
        </span>
      )
    }
    if (ef.drawCards) {
      items.push(
        <span key="draw" className="wh-fx-token wh-fx-pos">
          <b>+{ef.drawCards}</b>
          <ResourceIcon type="card" size={iconSz} />
          {showNativeNames && <span>手牌</span>}
        </span>
      )
    }
    if (ef.lookTopPickOne) {
      items.push(
        <span key="look-pick" className="wh-fx-token wh-fx-pos">
          <b>{ef.lookTopPickOne}</b>
          <ResourceIcon type="card" size={iconSz} />
          <ActionArrow size={arrowSz - 2} />
          <b>+1</b>
          <ResourceIcon type="card" size={iconSz} />
        </span>
      )
    }
    if (ef.peekTopBuyCount || ef.peekTopBuyOrDiscard) {
      const n = ef.peekTopBuyCount ?? 1
      items.push(
        <span key="peek-buy" className="wh-fx-token">
          <b>{n}</b>
          <ResourceIcon type="card" size={iconSz} />
          <span>·</span>
          <ResourceIcon type="stamina" size={staPlateSz} value="-3" />
        </span>
      )
    }
    if (ef.salvageFromDiscard) {
      items.push(
        <span key="salv" className="wh-fx-token wh-fx-pos">
          <b>{ef.salvageFromDiscard}</b>
          <ResourceIcon type="discard" size={iconSz} />
          <ActionArrow size={arrowSz - 2} />
          <b>+1</b>
          <ResourceIcon type="card" size={iconSz} />
        </span>
      )
    }
    if (ef.advanceAuthority) {
      items.push(
        <span key="auth" className="wh-fx-token wh-fx-amber">
          <b>+{ef.advanceAuthority}</b>
          <ResourceIcon type="authority" size={iconSz} />
          {showNativeNames && <span>权限</span>}
        </span>
      )
    }
    if (ef.advanceChaos) {
      items.push(
        <span key="chaos" className="wh-fx-token wh-fx-danger">
          <b>+{ef.advanceChaos}</b>
          <ResourceIcon type="chaos" size={iconSz} />
          {showNativeNames && <span>混乱</span>}
        </span>
      )
    }
    if (ef.lightMapNodes || ef.lightOuterMapNodes) {
      const cnt = (ef.lightMapNodes ?? 0) + (ef.lightOuterMapNodes ?? 0)
      items.push(
        <span key="route" className="wh-fx-token wh-fx-pos">
          <b>+{cnt}</b>
          <ResourceIcon type="route" size={iconSz} />
          {showNativeNames && <span>路线</span>}
        </span>
      )
    }
    if (ef.freeRelationCategory) {
      items.push(
        <span key="free-rel" className="wh-fx-token wh-fx-cyan">
          <b>+1</b>
          <ResourceIcon type="seat" size={iconSz} />
          {showNativeNames && (
            <span>
              {ef.freeRelationCategory === 'place' ? '特殊地点' : '话事人'}
            </span>
          )}
        </span>
      )
    }
    if (ef.addSelfTokens) {
      items.push(
        <span key="add-self-tok" className="wh-fx-token wh-fx-amber">
          <b>+{ef.addSelfTokens}</b>
          <ResourceIcon type="itemToken" size={iconSz} />
        </span>
      )
    }
    if (ef.addAnyItemTokens) {
      items.push(
        <span key="add-any-tok" className="wh-fx-token wh-fx-amber">
          <b>+{ef.addAnyItemTokens}</b>
          <ResourceIcon type="itemToken" size={iconSz} />
          <b>*</b>
        </span>
      )
    }
    if (ef.extraAutonomyLimit) {
      items.push(
        <span key="auto-lim" className="wh-fx-token wh-fx-pos">
          <b>+{ef.extraAutonomyLimit}</b>
          <ResourceIcon type="cursor" size={iconSz - 1} />
        </span>
      )
    }
    if (ef.burstResource) {
      const br = ef.burstResource
      items.push(
        isActionGain ? (
          <span key="burst" className="wh-fx-token wh-fx-pos">
            <span>×</span>
            <ResourceIcon type="stamina" size={staPlateSz} value={`+${br.staminaPerUnit}`} />
            {br.bonusDrawAtLeast && (
              <>
                <span>·</span>
                <b>{br.bonusDrawAtLeast}+:</b>
                <b>+1</b>
                <ResourceIcon type="card" size={iconSz} />
              </>
            )}
          </span>
        ) : (
          <span key="burst" className="wh-fx-token wh-fx-amber">
            <b>
              {br.min}~{br.max}
            </b>
            <ResourceIcon type={br.resource} size={iconSz} />
            <ActionArrow size={arrowSz - 2} />
            <span>×</span>
            <ResourceIcon type="stamina" size={staPlateSz} value={`+${br.staminaPerUnit}`} />
          </span>
        )
      )
    }
    if (ef.chooseOne && ef.chooseOne.length > 0) {
      items.push(
        <span key="choose" className="wh-fx-token">
          {ef.chooseOne.map((opt, idx) => (
            <React.Fragment key={opt.id}>
              {idx > 0 && <span>/</span>}
              {renderSingleEffect(opt.effect)}
            </React.Fragment>
          ))}
        </span>
      )
    }
    return items
  }

  const renderSingleEffect = (ef: EffectSpec): React.ReactNode[] => {
    return [...collectCostTokens(ef, false), ...collectGainTokens(ef, false)]
  }

  const renderBlueActionRow = (ba: EffectSpec) => {
    const costs = collectCostTokens(ba, true)
    const gains = collectGainTokens(ba, true)
    return (
      <div className="wh-fx-row wh-fx-action-row">
        {costs.length > 0 && <>{costs}</>}
        <ActionArrow size={arrowSz} />
        {gains}
      </div>
    )
  }

  const hasOtherSections = Boolean(passive || blueAction)
  const passiveDesc =
    shouldShowDesc && passive ? describePassiveText(passive, tokenName, isRole) : ''
  const effectDesc =
    shouldShowDesc && effect
      ? describeSingleEffectText(effect, {
          tokenName,
          isAction: false,
          hasOtherCardSections: hasOtherSections,
          isRole
        })
      : ''
  const blueDesc =
    shouldShowDesc && blueAction
      ? describeSingleEffectText(blueAction, { tokenName, isAction: true })
      : ''
  const vpDesc = shouldShowDesc && vp ? describeVpText(vp, tokenName) : ''
  const vpCap = vp ? (vp.maxTotal ?? vp.maxVp) : undefined

  return (
    <div className={compact ? 'wh-card-fx-inline' : 'wh-card-fx-box'}>
      {passive && (
        <div className={compact ? 'wh-fx-inline-tier' : 'wh-fx-tier wh-fx-tier-passive'}>
          <div className="wh-fx-row wh-fx-passive-row">
            {passive.psyRateBonus && (
              <span className="wh-fx-clause wh-fx-purple">
                <ResourceIcon type="psy" size={iconSz} />
                <ColonSymbol size={iconSz - 2} />
                <ResourceIcon
                  type="stamina"
                  size={staPlateSz}
                  value={`+${passive.psyRateBonus}`}
                />
              </span>
            )}
            {passive.trustRateBonus && (
              <span className="wh-fx-clause wh-fx-cyan">
                <ResourceIcon type="trust" size={iconSz} />
                <ColonSymbol size={iconSz - 2} />
                <ResourceIcon
                  type="stamina"
                  size={staPlateSz}
                  value={`+${passive.trustRateBonus}`}
                />
              </span>
            )}
            {passive.globalCardDiscount && (
              <span className="wh-fx-clause wh-fx-discount">
                <ResourceIcon type="card" size={iconSz} />
                <ColonSymbol size={iconSz - 2} />
                <ResourceIcon
                  type="stamina"
                  size={staPlateSz}
                  value={`-${passive.globalCardDiscount}`}
                  discounted={true}
                />
              </span>
            )}
            {passive.tagDiscounts &&
              (Object.keys(passive.tagDiscounts) as CardTag[]).map((t) => (
                <span key={t} className="wh-fx-clause wh-fx-discount">
                  <TagMedallion tag={t} size={iconSz} />
                  <ColonSymbol size={iconSz - 2} />
                  <ResourceIcon
                    type="stamina"
                    size={staPlateSz}
                    value={`-${passive.tagDiscounts![t]}`}
                    discounted={true}
                  />
                </span>
              ))}
            {passive.anyTagDiscounts &&
              passive.anyTagDiscounts.map((rule, idx) => (
                <span key={`any-td-${idx}`} className="wh-fx-clause wh-fx-discount">
                  {rule.tags.map((t, ti) => (
                    <React.Fragment key={t}>
                      {ti > 0 && <span>/</span>}
                      <TagMedallion tag={t} size={iconSz} />
                    </React.Fragment>
                  ))}
                  <ColonSymbol size={iconSz - 2} />
                  <ResourceIcon
                    type="stamina"
                    size={staPlateSz}
                    value={`-${rule.amount}`}
                    discounted={true}
                  />
                </span>
              ))}
            {passive.standardActionDiscounts &&
              (Object.keys(passive.standardActionDiscounts) as StandardActionKey[]).map(
                (ak) => {
                  const ic = STD_ACT_ICON[ak] ?? 'route'
                  return (
                    <span key={ak} className="wh-fx-clause wh-fx-discount">
                      <ResourceIcon type={ic} size={iconSz} />
                      <ColonSymbol size={iconSz - 2} />
                      <ResourceIcon
                        type="stamina"
                        size={staPlateSz}
                        value={`-${passive.standardActionDiscounts![ak]}`}
                        discounted={true}
                      />
                    </span>
                  )
                }
              )}
            {passive.buildRelationTrustDiscount && (
              <span className="wh-fx-clause wh-fx-discount">
                <ResourceIcon type="seat" size={iconSz} />
                <ColonSymbol size={iconSz - 2} />
                <b>-{passive.buildRelationTrustDiscount}</b>
                <ResourceIcon type="trust" size={iconSz} />
              </span>
            )}
            {passive.onTrustTalkReward && (
              <span className="wh-fx-clause wh-fx-pos">
                <ResourceIcon type="trust" size={iconSz} />
                <ColonSymbol size={iconSz - 2} />
                {(Object.keys(passive.onTrustTalkReward) as ResourceKey[]).map((rk) =>
                  rk === 'stamina' ? (
                    <ResourceIcon
                      key={rk}
                      type="stamina"
                      size={staPlateSz}
                      value={`+${passive.onTrustTalkReward![rk]}`}
                    />
                  ) : (
                    <span key={rk} className="wh-fx-inline">
                      <b>+{passive.onTrustTalkReward![rk]}</b>
                      <ResourceIcon type={rk} size={iconSz} />
                    </span>
                  )
                )}
              </span>
            )}
            {passive.autonomyCursorBonus && (
              <span className="wh-fx-clause wh-fx-cyan">
                <ResourceIcon type="cursor" size={iconSz} />
                <b>+{passive.autonomyCursorBonus}</b>
              </span>
            )}
            {passive.extraAutonomyLimit && (
              <span className="wh-fx-clause wh-fx-pos">
                <b>+{passive.extraAutonomyLimit}</b>
                <ResourceIcon type="cursor" size={iconSz - 1} />
              </span>
            )}
            {passive.onSanityLostGainStamina && (
              <span className="wh-fx-clause wh-fx-pos">
                <b>-</b>
                <ResourceIcon type="sanity" size={iconSz} />
                <ColonSymbol size={iconSz - 2} />
                <ResourceIcon
                  type="stamina"
                  size={staPlateSz}
                  value={`+${passive.onSanityLostGainStamina}`}
                />
              </span>
            )}
            {passive.onSchemeOrAdvanceChaosGainHazard && (
              <span className="wh-fx-clause wh-fx-danger">
                <TagMedallion tag="scheme" size={iconSz} />
                <span>/</span>
                <ResourceIcon type="chaos" size={iconSz} />
                <ColonSymbol size={iconSz - 2} />
                <b>+{passive.onSchemeOrAdvanceChaosGainHazard}</b>
                <ResourceIcon type="hazard" size={iconSz} />
              </span>
            )}
            {(() => {
              const gainTrig = passive.onGainBonusTagTrigger
              if (!gainTrig) return null
              const isSameRewardRecord = (
                a?: Partial<Record<string, number>>,
                b?: Partial<Record<string, number>>
              ) => {
                if (!a || !b) return false
                const ka = Object.keys(a).filter((k) => Boolean(a[k]))
                const kb = Object.keys(b).filter((k) => Boolean(b[k]))
                if (ka.length !== kb.length) return false
                return ka.every((k) => a[k] === b[k])
              }
              const playTrig = passive.onPlayTagTrigger
              const dupedByPlayTrigger =
                Boolean(
                  playTrig &&
                    playTrig.tag === gainTrig.tag &&
                    isSameRewardRecord(playTrig.reward, gainTrig.reward)
                ) ||
                Boolean(
                  passive.onPlayTagTriggers?.some(
                    (trig) =>
                      trig.tags.length === 1 &&
                      trig.tags[0] === gainTrig.tag &&
                      !trig.addSelfTokens &&
                      !trig.chooseOne &&
                      isSameRewardRecord(trig.reward, gainTrig.reward)
                  )
                )
              if (dupedByPlayTrigger) return null
              return (
                <span className="wh-fx-clause wh-fx-pos">
                  <b>+</b>
                  <TagMedallion tag={gainTrig.tag} size={iconSz} />
                  <ColonSymbol size={iconSz - 2} />
                  {(Object.keys(gainTrig.reward) as ResourceKey[]).map((rk) => (
                    <span key={rk} className="wh-fx-inline">
                      <b>+{gainTrig.reward[rk]}</b>
                      <ResourceIcon type={rk} size={iconSz} />
                    </span>
                  ))}
                </span>
              )
            })()}
            {passive.onLightMapNode && (
              <span className="wh-fx-clause wh-fx-pos">
                <ResourceIcon type="route" size={iconSz} />
                <ColonSymbol size={iconSz - 2} />
                <ResourceIcon
                  type="stamina"
                  size={staPlateSz}
                  value={`+${passive.onLightMapNode.staminaGain}`}
                />
                {passive.onLightMapNode.innerRingClueGain ? (
                  <>
                    <span>·</span>
                    <b>+{passive.onLightMapNode.innerRingClueGain}</b>
                    <ResourceIcon type="clue" size={iconSz} />
                  </>
                ) : null}
              </span>
            )}
            {passive.addSelfTokenOnVisitPanels && (
              <span className="wh-fx-clause wh-fx-amber">
                <ResourceIcon type="cursor" size={iconSz} />
                <ColonSymbol size={iconSz - 2} />
                <b>+{passive.addSelfTokenOnVisitPanels.amount}</b>
                <ResourceIcon type="itemToken" size={iconSz} />
              </span>
            )}
            {passive.nightHighSanityBonus && (
              <span className="wh-fx-clause wh-fx-pos">
                <b>≥{passive.nightHighSanityBonus.minSanity}</b>
                <ResourceIcon type="sanity" size={iconSz} />
                <ColonSymbol size={iconSz - 2} />
                <ResourceIcon
                  type="stamina"
                  size={staPlateSz}
                  value={`+${passive.nightHighSanityBonus.staminaGain}`}
                />
                <b>+{passive.nightHighSanityBonus.bondGain}</b>
                <ResourceIcon type="bond" size={iconSz} />
              </span>
            )}
            {passive.onPlayTagTrigger &&
              passive.onPlayTagTrigger.tag &&
              passive.onPlayTagTrigger.reward && (
                <span className="wh-fx-clause">
                  <TagMedallion tag={passive.onPlayTagTrigger.tag} size={iconSz} />
                  <ColonSymbol size={iconSz - 2} />
                  {(
                    Object.keys(passive.onPlayTagTrigger.reward) as (
                      | ResourceKey
                      | 'sanity'
                      | 'bond'
                    )[]
                  ).map((rk) =>
                    rk === 'stamina' ? (
                      <ResourceIcon
                        key={rk}
                        type="stamina"
                        size={staPlateSz}
                        value={`+${passive.onPlayTagTrigger!.reward![rk]}`}
                      />
                    ) : (
                      <span key={rk} className="wh-fx-inline">
                        <b>+{passive.onPlayTagTrigger!.reward![rk]}</b>
                        <ResourceIcon type={rk} size={iconSz} />
                      </span>
                    )
                  )}
                </span>
              )}
            {passive.onPlayTagTriggers &&
              passive.onPlayTagTriggers.map((trig, tidx) => (
                <span key={`pt-${tidx}`} className="wh-fx-clause">
                  {trig.tags.map((t, ti) => (
                    <React.Fragment key={t}>
                      {ti > 0 && <span>/</span>}
                      <TagMedallion tag={t} size={iconSz} />
                    </React.Fragment>
                  ))}
                  <ColonSymbol size={iconSz - 2} />
                  {trig.reward &&
                    (
                      Object.keys(trig.reward) as (ResourceKey | 'sanity' | 'bond')[]
                    ).map((rk) =>
                      rk === 'stamina' ? (
                        <ResourceIcon
                          key={rk}
                          type="stamina"
                          size={staPlateSz}
                          value={`+${trig.reward![rk]}`}
                        />
                      ) : (
                        <span key={rk} className="wh-fx-inline">
                          <b>+{trig.reward![rk]}</b>
                          <ResourceIcon type={rk} size={iconSz} />
                        </span>
                      )
                    )}
                  {trig.addSelfTokens && (
                    <span className="wh-fx-inline">
                      <b>+{trig.addSelfTokens}</b>
                      <ResourceIcon type="itemToken" size={iconSz} />
                    </span>
                  )}
                  {trig.chooseOne &&
                    trig.chooseOne.map((opt, oi) => (
                      <React.Fragment key={opt.id}>
                        {oi > 0 && <span>/</span>}
                        {renderSingleEffect(opt.effect)}
                      </React.Fragment>
                    ))}
                </span>
              ))}
          </div>
          {passiveDesc && <div className="wh-fx-desc">{passiveDesc}</div>}
        </div>
      )}

      {effect && (
        <div className={compact ? 'wh-fx-inline-tier' : 'wh-fx-tier'}>
          <div className="wh-fx-row">{renderSingleEffect(effect)}</div>
          {effectDesc && <div className="wh-fx-desc">{effectDesc}</div>}
        </div>
      )}

      {blueAction && (
        <div className={compact ? 'wh-fx-inline-tier' : 'wh-fx-tier wh-fx-tier-action'}>
          {renderBlueActionRow(blueAction)}
          {blueDesc && <div className="wh-fx-desc wh-fx-desc-action">{blueDesc}</div>}
        </div>
      )}

      {vp && (
        <div className={`wh-vp-corner ${vpDesc ? 'wh-vp-with-desc' : ''}`}>
          {vpDesc && <span className="wh-vp-desc">{vpDesc}</span>}
          <span className="wh-vp-plaques-wrap">
            {vp.fixed !== undefined && (
              <span
                className={`wh-clinical-vp-plaque ${vp.fixed < 0 ? 'wh-clinical-vp-plaque-neg' : ''}`}
              >
                <ResourceIcon type="karma" size={19} value={vp.fixed} />
              </span>
            )}
            {vp.perBond !== undefined && (
              <span className="wh-clinical-vp-plaque">
                <span>{vp.multiplier ?? 1}/</span>
                <b>{vp.perBond}</b>
                <ResourceIcon type="bond" size={14} />
                <ResourceIcon type="karma" size={16} />
                {vpCap !== undefined && <span className="wh-vp-cap">≤{vpCap}</span>}
              </span>
            )}
            {vp.perSelfToken !== undefined && (
              <span className="wh-clinical-vp-plaque">
                <span>{vp.multiplier ?? 1}/</span>
                <b>{vp.perSelfToken}</b>
                <ResourceIcon type="itemToken" size={14} />
                <ResourceIcon type="karma" size={16} />
                {vpCap !== undefined && <span className="wh-vp-cap">≤{vpCap}</span>}
              </span>
            )}
            {vp.perTag !== undefined && (
              <span className="wh-clinical-vp-plaque">
                <span>{vp.multiplier ?? 1}/</span>
                <b>{vp.perTag.per}</b>
                <TagMedallion tag={vp.perTag.tag} size={14} />
                <ResourceIcon type="karma" size={16} />
                {vpCap !== undefined && <span className="wh-vp-cap">≤{vpCap}</span>}
              </span>
            )}
          </span>
        </div>
      )}
    </div>
  )
}

/* ==================== 六、实机顶栏一键开启的「图标图鉴」对照弹窗 ==================== */

export const IconCodexModal: React.FC<{ onClose: () => void }> = ({ onClose }) => {
  const doorRows: {
    tag: CardTag | null
    res: ResourceKey
    attr: AttributeKey
  }[] = [
    { tag: null, res: 'stamina', attr: 'physique' },
    { tag: 'psy', res: 'psy', attr: 'compute' },
    { tag: 'trust', res: 'trust', attr: 'charm' },
    { tag: 'freedom', res: 'opp', attr: 'freedom' },
    { tag: 'clue', res: 'clue', attr: 'perception' },
    { tag: 'scheme', res: 'hazard', attr: 'scheme' }
  ]

  const extraTags: CardTag[] = [
    'sanity',
    'truth',
    'bond',
    'outside',
    'place',
    'item',
    'event'
  ]

  const globalAndStateItems: {
    type: IconSymbolType
    label: string
    val?: number
  }[] = [
    { type: 'expValue', label: '实验价值' },
    { type: 'sanity', label: '理智' },
    { type: 'bond', label: '羁绊' },
    { type: 'karma', label: '因果力', val: 5 },
    { type: 'route', label: '路线' },
    { type: 'authority', label: '权限' },
    { type: 'chaos', label: '混乱' },
    { type: 'itemToken', label: '专属标记' },
    { type: 'seat', label: '常驻标记' },
    { type: 'cursor', label: '轨道游标' },
    { type: 'memory', label: '记忆' },
    { type: 'card', label: '手牌' },
    { type: 'discard', label: '弃牌堆' },
    { type: 'firstPlayer', label: '先手' }
  ]

  return (
    <div className="wh-modal-backdrop" onClick={onClose}>
      <div
        className="wh-modal-card wh-codex-modal"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="wh-modal-hdr">
          <h3>图鉴</h3>
          <button type="button" className="wh-close-btn" onClick={onClose}>
            ✕
          </button>
        </div>

        <table className="wh-codex-table">
          <thead>
            <tr>
              <th>属性</th>
              <th>资源</th>
              <th>标志</th>
            </tr>
          </thead>
          <tbody>
            {doorRows.map((row) => (
              <tr key={row.attr}>
                <td>
                  <span className="wh-codex-cell-item">
                    <ProductionBox
                      attr={row.attr}
                      amount={1}
                      showLabel={true}
                      iconSize={20}
                    />
                  </span>
                </td>
                <td>
                  <span className="wh-codex-cell-item">
                    {row.res === 'stamina' ? (
                      <>
                        <ResourceIcon type="stamina" size={28} />
                        <ResourceIcon type="stamina" size={28} value={8} />
                      </>
                    ) : (
                      <ResourceIcon type={row.res} size={28} />
                    )}
                    <span>{RES_LABELS[row.res]}</span>
                  </span>
                </td>
                <td>
                  {row.tag ? (
                    <span className="wh-codex-cell-item">
                      <TagMedallion tag={row.tag} size={28} />
                      <span>{TAG_LABELS[row.tag]}</span>
                    </span>
                  ) : (
                    <span className="wh-codex-dash">--</span>
                  )}
                </td>
              </tr>
            ))}
          </tbody>
        </table>

        <div className="wh-section-heading">其余 7 类卡牌标志</div>
        <div className="wh-codex-strip">
          {extraTags.map((t) => (
            <span key={t} className="wh-codex-chip">
              <TagMedallion tag={t} size={28} />
              <b>{TAG_LABELS[t]}</b>
            </span>
          ))}
        </div>

        <div className="wh-section-heading">核心状态、全局进度条、记忆与牌堆</div>
        <div className="wh-codex-strip">
          {globalAndStateItems.map((it) => (
            <span key={it.type} className="wh-codex-chip">
              <ResourceIcon type={it.type} size={28} value={it.val} />
              <b>{it.label}</b>
            </span>
          ))}
        </div>
      </div>
    </div>
  )
}
