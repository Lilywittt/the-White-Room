import fs from 'node:fs'
import path from 'node:path'
import React from 'react'
import { renderToStaticMarkup } from 'react-dom/server'
import {
  ActionArrow,
  ATTR_LABELS,
  ATTR_TO_RES,
  IconSymbolType,
  RES_LABELS,
  ResourceIcon,
  TAG_LABELS,
  TagMedallion,
  TreeEmblem
} from '../src/components/Icons'
import {
  describePassiveText,
  describeRequirementText,
  describeSingleEffectText,
  describeVpText
} from '../src/components/cardDescriptions'
import { BALANCE_CONFIG } from '../src/data/balanceConfig'
import { CARDS, MEMORY_CHAPTERS, ROLES, TALENTS } from '../src/data/cards'
import { CardTag } from '../src/types/game'

const DEMO_ROOT = path.resolve(__dirname, '..')
const GODOT_ROOT = path.resolve(DEMO_ROOT, '..', 'godot')
const DATA_DIR = path.join(GODOT_ROOT, 'data')
const ICONS_DIR = path.join(GODOT_ROOT, 'assets', 'icons')

fs.mkdirSync(DATA_DIR, { recursive: true })
fs.mkdirSync(ICONS_DIR, { recursive: true })

function ensureStandaloneSvg(markup: string): string {
  let out = markup
  if (!out.includes('xmlns=')) {
    out = out.replace('<svg ', '<svg xmlns="http://www.w3.org/2000/svg" ')
  }
  return `<?xml version="1.0" encoding="UTF-8"?>\n${out}\n`
}

const ICON_TYPES: IconSymbolType[] = [
  'stamina',
  'psy',
  'trust',
  'opp',
  'clue',
  'hazard',
  'sanity',
  'bond',
  'expValue',
  'authority',
  'chaos',
  'card',
  'discard',
  'karma',
  'route',
  'seat',
  'cursor',
  'itemToken',
  'memory',
  'firstPlayer'
]

for (const t of ICON_TYPES) {
  const svg = ensureStandaloneSvg(
    renderToStaticMarkup(<ResourceIcon type={t} size={64} showTitle={false} />)
  )
  fs.writeFileSync(path.join(ICONS_DIR, `res_${t}.svg`), svg, 'utf8')
}

// Blank octagonal stamina cost plates (pure shape, zero text inside SVG!)
const goldPlateSvg = `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="-12 -12 24 24">
  <polygon points="-5.6,-10.8 5.6,-10.8 10.8,-5.6 10.8,5.6 5.6,10.8 -5.6,10.8 -10.8,5.6 -10.8,-5.6" fill="#f59e0b" stroke="#1e293b" stroke-width="1.35" stroke-linejoin="round"/>
  <polygon points="-4.9,-9.3 4.9,-9.3 9.3,-4.9 9.3,4.9 4.9,9.3 -4.9,9.3 -9.3,4.9 -9.3,-4.9" fill="#fef3c7" stroke="#b45309" stroke-width="0.85" stroke-linejoin="round"/>
</svg>
`
const mintPlateSvg = `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="-12 -12 24 24">
  <polygon points="-5.6,-10.8 5.6,-10.8 10.8,-5.6 10.8,5.6 5.6,10.8 -5.6,10.8 -10.8,5.6 -10.8,-5.6" fill="#10b981" stroke="#064e3b" stroke-width="1.35" stroke-linejoin="round"/>
  <polygon points="-4.9,-9.3 4.9,-9.3 9.3,-4.9 9.3,4.9 4.9,9.3 -4.9,9.3 -9.3,4.9 -9.3,-4.9" fill="#d1fae5" stroke="#047857" stroke-width="0.85" stroke-linejoin="round"/>
</svg>
`
const mutedPlateSvg = `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="-12 -12 24 24">
  <polygon points="-5.6,-10.8 5.6,-10.8 10.8,-5.6 10.8,5.6 5.6,10.8 -5.6,10.8 -10.8,5.6 -10.8,-5.6" fill="#cbd5e1" stroke="#475569" stroke-width="1.2" stroke-linejoin="round"/>
  <polygon points="-4.9,-9.3 4.9,-9.3 9.3,-4.9 9.3,4.9 4.9,9.3 -4.9,9.3 -9.3,4.9 -9.3,-4.9" fill="#f1f5f9" stroke="#94a3b8" stroke-width="0.8" stroke-linejoin="round"/>
</svg>
`
fs.writeFileSync(path.join(ICONS_DIR, 'plate_stamina_gold.svg'), goldPlateSvg, 'utf8')
fs.writeFileSync(path.join(ICONS_DIR, 'plate_stamina_mint.svg'), mintPlateSvg, 'utf8')
fs.writeFileSync(path.join(ICONS_DIR, 'plate_stamina_muted.svg'), mutedPlateSvg, 'utf8')

const ALL_TAGS: (CardTag | 'none')[] = [
  'psy',
  'trust',
  'clue',
  'scheme',
  'freedom',
  'sanity',
  'truth',
  'bond',
  'outside',
  'place',
  'item',
  'event',
  'none'
]

for (const tag of ALL_TAGS) {
  const svg = ensureStandaloneSvg(
    renderToStaticMarkup(<TagMedallion tag={tag} size={64} showTitle={false} />)
  )
  fs.writeFileSync(path.join(ICONS_DIR, `tag_${tag}.svg`), svg, 'utf8')
}

fs.writeFileSync(
  path.join(ICONS_DIR, 'tree_emblem.svg'),
  ensureStandaloneSvg(renderToStaticMarkup(<TreeEmblem size={64} />)),
  'utf8'
)
fs.writeFileSync(
  path.join(ICONS_DIR, 'action_arrow.svg'),
  ensureStandaloneSvg(renderToStaticMarkup(<ActionArrow size={64} />)),
  'utf8'
)

const clean = (s: string | undefined): string =>
  (s ?? '').replace(/[；;]/g, '，').trim()

const enrichedCards = CARDS.map((c) => {
  const reqText = c.requirements ? clean(describeRequirementText(c.requirements)) : ''
  const immediateText = c.immediateEffect ? clean(describeSingleEffectText(c.immediateEffect)) : ''
  const blueActionText = c.blueAction ? clean(describeSingleEffectText(c.blueAction)) : ''
  const passiveText = c.passive ? clean(describePassiveText(c.passive)) : ''
  const vpText = c.vp ? clean(describeVpText(c.vp)) : ''
  const redeemText = c.tokenRedeem
    ? `集满 ${c.tokenRedeem.minTokens} 枚${c.tokenName ?? '标记'}可全部兑现，每枚换 ${c.tokenRedeem.staminaPerToken} 体力`
    : ''
  const choiceOptionTexts = c.immediateEffect?.chooseOne
    ? c.immediateEffect.chooseOne.map((opt) => ({
        id: opt.id,
        text: clean(describeSingleEffectText(opt.effect))
      }))
    : undefined
  return {
    ...c,
    memoryQuote: c.memoryQuote ? clean(c.memoryQuote) : undefined,
    uiText: {
      reqText,
      immediateText,
      blueActionText,
      passiveText,
      vpText,
      redeemText,
      choiceOptionTexts
    }
  }
})

const enrichedRoles = ROLES.map((r) => {
  const actionEff = r.roleAction ?? r.activeAction
  return {
    ...r,
    quote: r.quote ? clean(r.quote) : undefined,
    uiText: {
      passiveText: r.passive ? clean(describePassiveText(r.passive)) : '',
      actionText: actionEff ? clean(describeSingleEffectText(actionEff)) : ''
    }
  }
})

const enrichedTalents = TALENTS.map((t) => ({
  ...t,
  quote: t.quote ? clean(t.quote) : undefined,
  uiText: {
    effectText: clean(describeSingleEffectText(t.effect))
  }
}))

const payload = {
  version: '3.0-godot',
  labels: {
    tags: TAG_LABELS,
    attributes: ATTR_LABELS,
    resources: RES_LABELS,
    attrToRes: ATTR_TO_RES
  },
  balanceConfig: BALANCE_CONFIG,
  memoryChapters: MEMORY_CHAPTERS,
  roles: enrichedRoles,
  talents: enrichedTalents,
  cards: enrichedCards
}

const outJsonPath = path.join(DATA_DIR, 'game_data.json')
fs.writeFileSync(outJsonPath, JSON.stringify(payload, null, 2), 'utf8')

console.log(
  `Exported ${enrichedCards.length} cards, ${enrichedRoles.length} roles, ${enrichedTalents.length} talents, and ${fs.readdirSync(ICONS_DIR).length} SVGs to ${GODOT_ROOT}`
)
