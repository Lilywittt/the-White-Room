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

const TAG_NAMES: Record<CardTag, string> = {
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

const ATTR_NAMES: Record<AttributeKey, string> = {
  physique: '体质',
  compute: '算力',
  charm: '魅力',
  freedom: '自由',
  perception: '感知',
  scheme: '筹谋'
}

const RES_NAMES: Record<ResourceKey, string> = {
  stamina: '体力',
  psy: '异能',
  trust: '信任度',
  opp: '机会',
  clue: '线索',
  hazard: '隐患'
}

const PANEL_NAMES: Record<string, string> = {
  nurse: '护士',
  kishimoto: '岸本',
  yangdai: '杨代',
  liulan: '刘岚',
  teacher_ye: '叶老师',
  sky_tree: '天空之树',
  wooden_cabin: '荒废木屋'
}

const STD_ACT_NAMES: Record<StandardActionKey, string> = {
  discard_card: '舍弃手牌',
  act_cute: '卖萌',
  meditate: '冥想',
  cooperate_exp: '配合实验',
  scout_route: '侦查路线',
  sabotage: '蓄意破坏'
}

function joinWithDunhao(items: string[]): string {
  if (items.length === 0) return ''
  if (items.length === 1) return items[0]
  const last = items[items.length - 1]
  const sep = /^\d/.test(last) ? ' 与 ' : '与'
  return `${items.slice(0, -1).join('、')}${sep}${last}`
}

function joinOr(items: string[]): string {
  if (items.length === 0) return ''
  if (items.length === 1) return items[0]
  return `${items.slice(0, -1).join('、')}或${items[items.length - 1]}`
}

function formatRewardMap(
  rw?: Partial<Record<ResourceKey | 'sanity' | 'bond', number>>
): string {
  if (!rw) return ''
  const parts: string[] = []
  const order: (ResourceKey | 'sanity' | 'bond')[] = [
    'stamina',
    'psy',
    'trust',
    'opp',
    'clue',
    'hazard',
    'sanity',
    'bond'
  ]
  for (const k of order) {
    const v = rw[k]
    if (!v) continue
    if (k === 'sanity') {
      parts.push(`回复 ${v} 理智`)
    } else if (k === 'bond') {
      parts.push(`提升 ${v} 羁绊`)
    } else {
      parts.push(`得 ${v} ${RES_NAMES[k]}`)
    }
  }
  return parts.join('并')
}

export function describeSingleEffectText(
  ef: EffectSpec,
  opts: {
    tokenName?: string
    isAction?: boolean
    hasOtherCardSections?: boolean
    isRole?: boolean
  } = {}
): string {
  const tokLabel = opts.tokenName ? `${opts.tokenName}标记` : '专属标记'
  const costParts: string[] = []
  const gainParts: string[] = []

  // 1. 消耗与代价
  if (ef.sanitySpend) {
    costParts.push(`扣除 ${ef.sanitySpend} 理智`)
  }
  if (ef.bondLose) {
    costParts.push(
      opts.isAction
        ? `扣除 ${ef.bondLose} 羁绊`
        : `扣 ${ef.bondLose} 羁绊，为 0 照常生效`
    )
  }
  if (ef.resourcesSpend) {
    const spList: string[] = []
    for (const k of Object.keys(ef.resourcesSpend) as ResourceKey[]) {
      const v = ef.resourcesSpend[k]
      if (v) spList.push(`${v} ${RES_NAMES[k]}`)
    }
    if (spList.length > 0) {
      costParts.push(`消耗 ${joinWithDunhao(spList)}`)
    }
  }
  if (ef.spendSelfTokens) {
    costParts.push(`移去本牌 ${ef.spendSelfTokens} 枚${tokLabel}`)
  }

  // 2. 属性变化（明确写出“属性”二字，帮助新手一眼把深色框与单枚库存对应起来）
  if (ef.attributes) {
    const negAttrs: string[] = []
    const posAttrs: string[] = []
    for (const k of Object.keys(ef.attributes) as AttributeKey[]) {
      const v = ef.attributes[k]
      if (!v) continue
      if (v < 0) negAttrs.push(`降低 ${Math.abs(v)} ${ATTR_NAMES[k]}属性`)
      else posAttrs.push(`${v} ${ATTR_NAMES[k]}属性`)
    }
    if (negAttrs.length > 0) {
      costParts.push(negAttrs.join('，'))
    }
    if (posAttrs.length > 0) {
      gainParts.push(`提升 ${joinWithDunhao(posAttrs)}`)
    }
  }

  // 3. 权限推进若与点亮地图同现（如高仿制式配枪模型），先写升权限再写点亮地图
  const bothAuthAndMap = Boolean(ef.advanceAuthority && ef.lightMapNodes)
  if (bothAuthAndMap) {
    gainParts.push(`先提升 ${ef.advanceAuthority} 格权限`)
    gainParts.push(`再免费点亮 ${ef.lightMapNodes} 处相邻地图节点`)
  } else {
    if (ef.expValue) {
      gainParts.push(`提升 ${ef.expValue} 实验价值`)
    }
    if (ef.advanceAuthority) {
      gainParts.push(`提升 ${ef.advanceAuthority} 格权限`)
    }
    if (ef.advanceChaos) {
      gainParts.push(`推进 ${ef.advanceChaos} 格混乱`)
    }
    if (ef.lightMapNodes) {
      gainParts.push(`免费点亮 ${ef.lightMapNodes} 处相邻地图节点`)
    }
    if (ef.lightOuterMapNodes) {
      gainParts.push(`免费点亮 ${ef.lightOuterMapNodes} 处外环相邻节点`)
    }
  }

  if (bothAuthAndMap && ef.expValue) {
    gainParts.push(`提升 ${ef.expValue} 实验价值`)
  }

  // 4. 理智与羁绊增益
  if (ef.bondGain) {
    gainParts.push(`提升 ${ef.bondGain} 羁绊`)
  }
  if (ef.sanityGain) {
    gainParts.push(`回复 ${ef.sanityGain} 理智`)
  }

  // 5. 现成库存资源入账
  if (ef.resourcesGain) {
    const rgList: string[] = []
    for (const k of Object.keys(ef.resourcesGain) as ResourceKey[]) {
      const v = ef.resourcesGain[k]
      if (v) rgList.push(`${v} ${RES_NAMES[k]}`)
    }
    if (rgList.length > 0) {
      gainParts.push(`获得 ${joinWithDunhao(rgList)}`)
    }
  }

  // 6. 标记、摸牌、检视与特殊动作
  if (ef.addSelfTokens) {
    gainParts.push(`在本牌放 ${ef.addSelfTokens} 枚${tokLabel}`)
  }
  if (ef.addAnyItemTokens) {
    gainParts.push(`任选场上 1 张可放标记的物品牌放 ${ef.addAnyItemTokens} 枚标记`)
  }
  if (ef.extraAutonomyLimit) {
    gainParts.push(`每日自主行动次数上限 +${ef.extraAutonomyLimit}`)
  }
  if (ef.freeRelationCategory === 'person_except_ye') {
    gainParts.push('免费与除叶老师外的任一话事人打好关系')
  } else if (ef.freeRelationCategory === 'place') {
    gainParts.push('免费获取任一特殊地点常驻标记')
  }
  if (ef.drawCards) {
    gainParts.push(`摸 ${ef.drawCards} 张牌`)
  }
  if (ef.lookTopPickOne) {
    gainParts.push(`看牌堆顶 ${ef.lookTopPickOne} 张，免费拿 1 张进手其余弃置`)
  }
  if (ef.peekTopBuyCount || ef.peekTopBuyOrDiscard) {
    const cnt = ef.peekTopBuyCount ?? 1
    gainParts.push(
      cnt === 1
        ? '看牌堆顶 1 张，可花 3 体力买留否则弃置'
        : `看牌堆顶 ${cnt} 张，每张可花 3 体力买留未买弃置`
    )
  }
  if (ef.salvageFromDiscard) {
    gainParts.push(`从弃牌堆随机翻 ${ef.salvageFromDiscard} 张选 1 张免费拿回手牌`)
  }
  if (ef.scaledGain) {
    const sg = ef.scaledGain
    const unitName =
      sg.resource === 'sanity'
        ? '理智'
        : sg.resource === 'expValue'
          ? '实验价值'
          : RES_NAMES[sg.resource]
    if (sg.perTag) {
      gainParts.push(`每有 1 枚${TAG_NAMES[sg.perTag]}标志得 ${sg.amount} ${unitName}`)
    } else if (sg.perAllSpendResource) {
      gainParts.push(
        `耗尽全部${RES_NAMES[sg.perAllSpendResource]}，每点换 ${sg.amount} ${unitName}`
      )
    }
  }
  if (ef.burstResource) {
    const br = ef.burstResource
    const base = `消耗 ${br.min} 至 ${br.max} ${RES_NAMES[br.resource]}，每点换 ${br.staminaPerUnit} 体力`
    gainParts.push(
      br.bonusDrawAtLeast
        ? `${base}，满 ${br.bonusDrawAtLeast} 点额外摸 1 张牌`
        : base
    )
  }
  if (ef.chooseOne && ef.chooseOne.length > 0) {
    const optTexts = ef.chooseOne.map((o) =>
      describeSingleEffectText(o.effect, { tokenName: opts.tokenName })
        .replace(/^获得\s*/, '')
        .replace(/^回复\s*/, '回复 ')
    )
    gainParts.push(`任选获得 ${joinOr(optTexts)}`)
  }

  const all = [...costParts, ...gainParts]
  if (all.length === 0) return ''

  const body = all.join('，')
  if (opts.isAction) {
    return `每日行动：${body}`
  }
  if (opts.hasOtherCardSections) {
    return opts.isRole ? `初始：${body}` : `打出时：${body}`
  }
  return body
}

export function describePassiveText(
  passive: PassiveSpec,
  tokenName?: string,
  isRole = false
): string {
  const tokLabel = tokenName ? `${tokenName}标记` : '专属标记'
  const sentences: string[] = []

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

  const gainTrig = passive.onGainBonusTagTrigger
  const mergedWithPlayTrigger =
    Boolean(gainTrig) &&
    Boolean(
      passive.onPlayTagTriggers?.some(
        (trig) =>
          trig.tags.length === 1 &&
          trig.tags[0] === gainTrig!.tag &&
          !trig.addSelfTokens &&
          !trig.chooseOne &&
          isSameRewardRecord(trig.reward, gainTrig!.reward)
      )
    )

  if (passive.psyRateBonus) {
    sentences.push(`打异能牌时每点异能多抵 ${passive.psyRateBonus} 体力`)
  }
  if (passive.trustRateBonus) {
    sentences.push(`打信任牌时每点信任度多抵 ${passive.trustRateBonus} 体力`)
  }
  if (passive.globalCardDiscount) {
    sentences.push(`打所有牌少花 ${passive.globalCardDiscount} 体力`)
  }
  if (passive.tagDiscounts) {
    for (const t of Object.keys(passive.tagDiscounts) as CardTag[]) {
      const amt = passive.tagDiscounts[t]
      if (amt) sentences.push(`打${TAG_NAMES[t]}牌少花 ${amt} 体力`)
    }
  }
  if (passive.anyTagDiscounts) {
    for (const rule of passive.anyTagDiscounts) {
      const tNames = joinOr(rule.tags.map((t) => TAG_NAMES[t]))
      sentences.push(
        rule.tags.length > 1
          ? `打${tNames}牌少花 ${rule.amount} 体力，多标不叠加`
          : `打${tNames}牌少花 ${rule.amount} 体力`
      )
    }
  }
  if (passive.standardActionDiscounts) {
    const keys = Object.keys(passive.standardActionDiscounts) as StandardActionKey[]
    if (keys.length > 0) {
      const firstAmt = passive.standardActionDiscounts[keys[0]]
      const allSame = keys.every(
        (k) => passive.standardActionDiscounts![k] === firstAmt
      )
      if (allSame && firstAmt) {
        const names = joinWithDunhao(keys.map((k) => STD_ACT_NAMES[k]))
        sentences.push(`标准行动${names}少花 ${firstAmt} 体力`)
      } else {
        for (const k of keys) {
          const v = passive.standardActionDiscounts[k]
          if (v) sentences.push(`${STD_ACT_NAMES[k]}少花 ${v} 体力`)
        }
      }
    }
  }
  if (passive.buildRelationTrustDiscount) {
    sentences.push(`与话事人打好关系少花 ${passive.buildRelationTrustDiscount} 信任度`)
  }
  if (passive.onTrustTalkReward) {
    const rw = formatRewardMap(passive.onTrustTalkReward)
    if (rw) sentences.push(`花信任度与话事人交谈后${rw}`)
  }
  if (passive.autonomyCursorBonus) {
    sentences.push(
      `访问话事人或特殊地点时，轨道游标视作右移 ${passive.autonomyCursorBonus} 格结算`
    )
  }
  if (passive.extraAutonomyLimit) {
    sentences.push(`每日自主行动次数上限 +${passive.extraAutonomyLimit}`)
  }
  if (passive.onSanityLostGainStamina) {
    sentences.push(`每次行动因效果或越权扣理智时，得 ${passive.onSanityLostGainStamina} 体力`)
  }
  if (passive.onSchemeOrAdvanceChaosGainHazard) {
    sentences.push(
      `打出筹谋牌或推进混乱时，得 ${passive.onSchemeOrAdvanceChaosGainHazard} 隐患`
    )
  }
  if (gainTrig && !mergedWithPlayTrigger) {
    sentences.push(
      `获得常驻${TAG_NAMES[gainTrig.tag]}标志时${formatRewardMap(gainTrig.reward)}`
    )
  }
  if (passive.onLightMapNode) {
    const lm = passive.onLightMapNode
    sentences.push(
      lm.innerRingClueGain
        ? `点亮地图节点返 ${lm.staminaGain} 体力，中环或中枢另得 ${lm.innerRingClueGain} 线索`
        : `点亮地图节点返 ${lm.staminaGain} 体力`
    )
  }

  // 若同时具有访问面板加标记与出牌加标记（如 C36 阁楼尘封的日记），合并成一句自然汉语
  const visitTok = passive.addSelfTokenOnVisitPanels
  const singleTokPlayTrig =
    visitTok &&
    passive.onPlayTagTriggers &&
    passive.onPlayTagTriggers.length === 1 &&
    passive.onPlayTagTriggers[0].addSelfTokens === visitTok.amount &&
    !passive.onPlayTagTriggers[0].reward &&
    !passive.onPlayTagTriggers[0].chooseOne
      ? passive.onPlayTagTriggers[0]
      : null

  if (visitTok && singleTokPlayTrig) {
    const pNames = joinOr(visitTok.panelIds.map((id) => PANEL_NAMES[id] ?? id))
    const allPlaces = visitTok.panelIds.every(
      (id) => id === 'sky_tree' || id === 'wooden_cabin'
    )
    const visitVerb = allPlaces ? `前往${pNames}` : `访问${pNames}`
    const tNames = joinOr(singleTokPlayTrig.tags.map((t) => TAG_NAMES[t]))
    const otherWord = singleTokPlayTrig.includeSelf || isRole ? '' : '其他'
    sentences.push(
      `${visitVerb}或打出${otherWord}${tNames}牌时，本牌放 ${visitTok.amount} 枚${tokLabel}`
    )
  } else {
    if (visitTok) {
      const pNames = joinOr(visitTok.panelIds.map((id) => PANEL_NAMES[id] ?? id))
      const allPersons = visitTok.panelIds.every(
        (id) => id !== 'sky_tree' && id !== 'wooden_cabin'
      )
      const allPlaces = visitTok.panelIds.every(
        (id) => id === 'sky_tree' || id === 'wooden_cabin'
      )
      const visitClause = allPersons
        ? `与${pNames}交谈时`
        : allPlaces
          ? `前往${pNames}时`
          : `访问${pNames}时`
      sentences.push(`${visitClause}，本牌放 ${visitTok.amount} 枚${tokLabel}`)
    }
    if (passive.onPlayTagTriggers) {
      for (const trig of passive.onPlayTagTriggers) {
        const tNames = joinOr(trig.tags.map((t) => TAG_NAMES[t]))
        if (
          mergedWithPlayTrigger &&
          trig.tags.length === 1 &&
          trig.tags[0] === gainTrig!.tag
        ) {
          sentences.push(
            `打出${tNames}牌或获得常驻${tNames}标志时，${formatRewardMap(trig.reward)}`
          )
          continue
        }
        const prefix =
          trig.includeSelf || isRole
            ? `打出${tNames}牌时`
            : `打出其他${tNames}牌时`
        if (trig.reward) {
          sentences.push(`${prefix}，${formatRewardMap(trig.reward)}`)
        } else if (trig.addSelfTokens) {
          sentences.push(`${prefix}，本牌放 ${trig.addSelfTokens} 枚${tokLabel}`)
        } else if (trig.chooseOne && trig.chooseOne.length > 0) {
          const opts = trig.chooseOne.map((o) =>
            describeSingleEffectText(o.effect, { tokenName }).replace(/^获得\s*/, '得 ')
          )
          sentences.push(`${prefix}，任选${joinOr(opts)}`)
        }
      }
    }
  }

  if (passive.nightHighSanityBonus) {
    const nh = passive.nightHighSanityBonus
    sentences.push(
      `入夜若理智不低于 ${nh.minSanity}，得 ${nh.staminaGain} 体力并提升 ${nh.bondGain} 羁绊`
    )
  }

  if (passive.onPlayTagTrigger && passive.onPlayTagTrigger.tag && passive.onPlayTagTrigger.reward) {
    const tName = TAG_NAMES[passive.onPlayTagTrigger.tag]
    sentences.push(
      `打出其他${tName}牌时，${formatRewardMap(passive.onPlayTagTrigger.reward)}`
    )
  }

  if (sentences.length === 0) return ''
  return `被动：${sentences.join('，')}`
}

export function describeVpText(vp?: VpSpec, tokenName?: string): string {
  if (!vp) return ''
  const tokLabel = tokenName ? `${tokenName}标记` : '专属标记'
  const cap = vp.maxTotal ?? vp.maxVp
  const parts: string[] = []
  if (vp.fixed !== undefined && (vp.perBond || vp.perSelfToken || vp.perTag)) {
    parts.push(`基础 ${vp.fixed} 分`)
  }
  if (vp.perBond !== undefined) {
    parts.push(`每满 ${vp.perBond} 羁绊得 ${vp.multiplier ?? 1} 因果力`)
  }
  if (vp.perSelfToken !== undefined) {
    parts.push(`本牌每 ${vp.perSelfToken} 枚${tokLabel}得 ${vp.multiplier ?? 1} 因果力`)
  }
  if (vp.perTag !== undefined) {
    parts.push(
      `每 ${vp.perTag.per} 枚${TAG_NAMES[vp.perTag.tag]}标志得 ${vp.multiplier ?? 1} 因果力`
    )
  }
  if (parts.length === 0) return ''
  return cap !== undefined ? `${parts.join('，')}，最高 ${cap} 点` : parts.join('，')
}

export function describeRequirementText(req?: RequirementSpec): string {
  if (!req) return ''
  const parts: string[] = []
  if (req.minTruth !== undefined) parts.push(`需要至少 ${req.minTruth} 枚真相标志`)
  if (req.minTag !== undefined) {
    parts.push(`需要至少 ${req.minTag.count} 枚${TAG_NAMES[req.minTag.tag]}标志`)
  }
  if (req.minSanity !== undefined) parts.push(`需要当前理智不低于 ${req.minSanity}`)
  if (req.minChaos !== undefined) parts.push(`需要全局混乱达到 ${req.minChaos}`)
  if (req.maxChaos !== undefined) parts.push(`需要全局混乱不超过 ${req.maxChaos}`)
  if (req.minAuthority !== undefined) parts.push(`需要门禁权限达到 ${req.minAuthority}`)
  if (req.minRoute !== undefined) parts.push(`需要路线进度达到 ${req.minRoute}`)
  if (req.minBond !== undefined) parts.push(`需要当前羁绊不低于 ${req.minBond}`)
  if (req.minResource !== undefined) {
    parts.push(
      `需要手头至少有 ${req.minResource.count} ${RES_NAMES[req.minResource.resource]}`
    )
  }
  if (req.minPersonRelations !== undefined) {
    parts.push(`需要已与至少 ${req.minPersonRelations} 位话事人打好关系`)
  }
  if (req.familiarWithPanelOrMinTag !== undefined) {
    const f = req.familiarWithPanelOrMinTag
    parts.push(
      `需要拥有${PANEL_NAMES[f.panelId] ?? f.panelId}常驻标记，或至少 ${f.count} 枚${TAG_NAMES[f.tag]}标志`
    )
  }
  return parts.join('，')
}
