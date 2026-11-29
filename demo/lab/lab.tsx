import React from 'react'
import ReactDOM from 'react-dom/client'
import '../src/styles.css'
import {
  ProductionBox,
  ResourceIcon,
  StaminaCostBadge,
  TagMedallion,
  TreeEmblem,
  IconSymbolType
} from '../src/components/Icons'
import { CardTag, AttributeKey } from '../src/types/game'

const RES: IconSymbolType[] = [
  'stamina', 'psy', 'trust', 'opp', 'clue', 'hazard', 'sanity', 'bond', 'expValue',
  'karma', 'route', 'authority', 'chaos', 'card', 'discard', 'seat', 'cursor', 'memory', 'firstPlayer'
]
const TAGS: (CardTag | 'none')[] = [
  'psy', 'trust', 'clue', 'scheme', 'freedom', 'sanity', 'truth', 'bond', 'outside', 'place', 'item', 'event', 'none'
]
const ATTRS: AttributeKey[] = ['physique', 'compute', 'charm', 'freedom', 'perception', 'scheme']
const SIZES = [14, 18, 24, 32, 64]

const Row: React.FC<{ children: React.ReactNode }> = ({ children }) => (
  <div style={{ display: 'flex', alignItems: 'center', gap: 14, padding: '6px 10px', borderBottom: '1px solid #dde3e8' }}>{children}</div>
)

const Lab = () => (
  <div style={{ padding: 16, background: 'var(--wh-bg, #e9eef2)' }}>
    {['light', 'dark'].map((mode) => (
      <div key={mode} style={{ background: mode === 'dark' ? '#101a22' : '#fbfcfd', padding: 10, marginBottom: 12, borderRadius: 8 }}>
        {RES.map((r) => (
          <Row key={r}>
            <span style={{ width: 90, fontSize: 12, color: mode === 'dark' ? '#cfe' : '#123' }}>{r}</span>
            {SIZES.map((s) => <ResourceIcon key={s} type={r} size={s} />)}
            {(r === 'stamina' || r === 'karma') && <ResourceIcon type={r} size={32} value={12} />}
          </Row>
        ))}
        {TAGS.map((t) => (
          <Row key={t}>
            <span style={{ width: 90, fontSize: 12, color: mode === 'dark' ? '#cfe' : '#123' }}>tag {t}</span>
            {SIZES.map((s) => <TagMedallion key={s} tag={t} size={s} />)}
          </Row>
        ))}
        <Row>
          {ATTRS.map((a) => <ProductionBox key={a} attr={a} amount={1} showLabel={true} iconSize={16} />)}
        </Row>
        <Row>
          {ATTRS.map((a) => <ProductionBox key={a} attr={a} amount={-2} mini={true} iconSize={12} />)}
          <StaminaCostBadge cost={8} baseCost={10} discounted={true} />
          <StaminaCostBadge cost={15} />
          <TreeEmblem size={32} />
        </Row>
      </div>
    ))}
  </div>
)

ReactDOM.createRoot(document.getElementById('root')!).render(<Lab />)
