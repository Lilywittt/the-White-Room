/**
 * 由实机 Icons.tsx 与 CardView.tsx 直接渲染生成《白屋图标体系独立设计图鉴》静态页
 * 运行：npx vite-node lab/gen-codex.tsx
 */
import fs from 'node:fs'
import path from 'node:path'
import React from 'react'
import { renderToStaticMarkup } from 'react-dom/server'
import { ProjectCardView, RoleCardView, TalentCardView } from '../src/components/CardView'
import {
  ActionArrow,
  ColonSymbol,
  IconSymbolType,
  ProductionBox,
  ProductionBoxGroup,
  RequirementBadge,
  ResourceIcon,
  StaminaCostBadge,
  TagMedallion,
  TreeEmblem
} from '../src/components/Icons'
import { CARDS, ROLES, TALENTS } from '../src/data/cards'
import { AttributeKey, CardTag, ResourceKey } from '../src/types/game'

const ROOT = path.resolve(__dirname, '..')
const OUT = path.resolve(ROOT, '..', '数值与单卡设计', '03_白屋图标体系独立设计图鉴.html')
const OUT_SPEC = path.resolve(ROOT, '..', '美术资产与规范', '02_白屋图标体系独立设计图鉴.html')

const css =
  fs.readFileSync(path.join(ROOT, 'src', 'styles.css'), 'utf-8') +
  '\n' +
  fs.readFileSync(path.join(ROOT, 'src', 'components', 'icons.css'), 'utf-8')

const SIZES = [64, 28, 18]

interface DoorRow {
  title: string
  sub: string
  attr: AttributeKey
  res: ResourceKey
  tag: CardTag | null
  motif: string
}

const DOORS: DoorRow[] = [
  { title: '体质 ➔ 体力', sub: '全场通用的基础费用', attr: 'physique', res: 'stamina', tag: null, motif: '琥珀色切角八边形 · 心形与心电线' },
  { title: '算力 ➔ 异能', sub: '默认 1 点异能抵 2 点体力', attr: 'compute', res: 'psy', tag: 'psy', motif: '紫色 · 向两侧扩散的精神波纹' },
  { title: '魅力 ➔ 信任度', sub: '默认 1 点信任度抵 3 点体力', attr: 'charm', res: 'trust', tag: 'trust', motif: '青色 · 双人交握剪影' },
  { title: '自由 ➔ 机会', sub: '外围自主行动的花费', attr: 'freedom', res: 'opp', tag: 'freedom', motif: '靛蓝 · 透出暖光的病房门' },
  { title: '感知 ➔ 线索', sub: '点亮地图节点推进路线', attr: 'perception', res: 'clue', tag: 'clue', motif: '翡绿 · 放大镜' },
  { title: '筹谋 ➔ 隐患', sub: '引发事故推进混乱', attr: 'scheme', res: 'hazard', tag: 'scheme', motif: '绯红 · 带裂痕的警示三角牌' }
]

interface IconNote {
  key: string
  name: string
  render: (size: number) => React.ReactNode
  object: string
  why: string
}

const resIcon = (t: IconSymbolType, value?: number) => (s: number) => (
  <ResourceIcon type={t} size={s} value={value} />
)
const tagIcon = (t: CardTag | 'none') => (s: number) => <TagMedallion tag={t} size={s} />

const RESOURCE_NOTES: IconNote[] = [
  {
    key: 'stamina',
    name: '体力',
    render: resIcon('stamina'),
    object: '琥珀色切角八边形，中间是一颗红色心形和一道白色心电线。',
    why: '体力是所有牌通用的基础费用，所以它独占切角八边形外框，不和任何资源共用。带数字时数字直接印在八边形中央，牌面左上角的费用、减费前的原价和实付体力都用这一枚。'
  },
  {
    key: 'psy',
    name: '异能',
    render: resIcon('psy'),
    object: '紫色圆角方块，中间一个白点向左右两侧扩散出两层波纹。',
    why: '原作里兄妹隔着白墙用心灵交流，院方又围绕脑波做异能实验。向外扩散的波纹在 18px 下仍然一眼可辨，也不会和体力的心电线混淆。'
  },
  {
    key: 'trust',
    name: '信任度',
    render: resIcon('trust'),
    object: '青色圆角方块，中间一对斜伸交握的纯白手掌剪影，以干净粗实的深青负空间折线勾勒紧握轮廓。',
    why: '信任度来自魅力，用于抵扣带信任标志的牌以及同话事人打好关系、交谈周旋。双人交握最契合互信直觉，用干净利落的几何块面代替繁琐细碎的手指线后，在 18px 下依然一眼看清不糊。'
  },
  {
    key: 'opp',
    name: '机会',
    render: resIcon('opp'),
    object: '靛蓝圆角方块，中间一扇向内推开的病房门，门外和地面透出暖黄色的光。',
    why: '机会代表在看守缝隙里挣到的活动余地。暖光与冷色病房形成对比，门框加粗后在小尺寸下也能读出“开着的门”。'
  },
  {
    key: 'clue',
    name: '线索',
    render: resIcon('clue'),
    object: '翡绿圆角方块，中间一把白边放大镜。',
    why: '放大镜是最通用的调查符号，零学习成本。'
  },
  {
    key: 'hazard',
    name: '隐患',
    render: resIcon('hazard'),
    object: '绯红圆角方块，中间一块白色警示三角牌，右侧有一道暗中划开的裂痕。',
    why: '隐患是平时暗中埋下的后手，攒够了就能引发事故。裂痕让它区别于普通的警告标志。'
  },
  {
    key: 'sanity',
    name: '理智',
    render: resIcon('sanity'),
    object: '青绿色盾形，中间一张侧脸剪影，颅内是一道平静的螺旋。',
    why: '盾形外框只给理智使用，表示实验体的精神防线。理智归零时角色陷入疯狂状态，面板里的理智读数块也会随之闪烁红色警示。'
  },
  {
    key: 'bond',
    name: '羁绊',
    render: resIcon('bond'),
    object: '粉色圆角方块，中间一银一金两枚扣在一起的圆环。',
    why: '两枚圆环代表兄妹两人，银色与暖金穿插相扣，表达彼此依靠的关系。'
  }
]

const STATE_NOTES: IconNote[] = [
  {
    key: 'expValue',
    name: '实验价值',
    render: resIcon('expValue'),
    object: '金银镶边的深石板八角临床评级胸章，正中央是一棵银白色的倒垂双叉树，两侧环绕金色评级弧翼。',
    why: '结合原作首幕护士胸口的银色倒垂双叉树徽记设定，实验价值正是院方给实验体打出的官方核心评级，既是每晚基础体力补给基数也是终局因果力基础底分。'
  },
  {
    key: 'karma',
    name: '因果力',
    render: (s) => <ResourceIcon type="karma" size={s} />,
    object: '深色圆章，中间一颗金色四芒星。带数字时数字为金色，负分时底色变成暗红。',
    why: '因果力是终局总分，呼应原作里汇聚思念与羁绊、最终打破第四面墙的主线。深色底让它在浅色牌面上始终最醒目。'
  },
  {
    key: 'route',
    name: '路线',
    render: resIcon('route'),
    object: '绿色六边形，中间一个奔向出口的白色人形。',
    why: '取自医院走廊里的安全出口指示牌，路线就是逃生通道。六边形外框专属于三根全局进度条中的路线。'
  },
  {
    key: 'authority',
    name: '权限',
    render: resIcon('authority'),
    object: '深色门禁卡，上方一条感应磁条，左下是芯片，右下是锁孔。',
    why: '权限决定能否进入中环与中枢，用刷卡开门的门禁卡最直观。'
  },
  {
    key: 'chaos',
    name: '混乱',
    render: resIcon('chaos'),
    object: '红色八边形，中间一盏正在旋转的警报灯。',
    why: '八边形与警报灯组合，和隐患的三角警示牌明显区分，表示事故已经在院内爆发。'
  },
  {
    key: 'card',
    name: '手牌',
    render: resIcon('card'),
    object: '深色卡背，中间一颗冰蓝色四芒星。',
    why: '所有涉及摸牌与手牌数量的地方都用这枚卡背。'
  },
  {
    key: 'discard',
    name: '弃牌堆',
    render: resIcon('discard'),
    object: '浅灰虚线卡背，中间一个红叉。',
    why: '虚线表示已经离场，与深色手牌卡背一深一浅。'
  },
  {
    key: 'itemToken',
    name: '专属标记',
    render: resIcon('itemToken'),
    object: '深石板细框与琥珀金镶边的圆角方形样本片，冷瓷底中央嵌一枚青绿切面菱晶。',
    why: '专用于叠放在常驻蓝牌上的样本、墨痕、刻度、记录等专属计数标记，采用圆角方形与右上角圆形物品标志彻底分开，避免把攒标记误读为获得物品标志。'
  },
  {
    key: 'seat',
    name: '常驻标记',
    render: resIcon('seat'),
    object: '四个切面的蓝色菱形棋子。',
    why: '打好关系或熟悉环境后放到外围面板上的个人标记。'
  },
  {
    key: 'cursor',
    name: '轨道游标',
    render: resIcon('cursor'),
    object: '白底方块，中间一个深色实心芯。',
    why: '外围面板收益轨道上的游标，形状与常驻标记完全不同，避免混淆。'
  },
  {
    key: 'memory',
    name: '记忆',
    render: resIcon('memory'),
    object: '两张微微错开叠放的相片，上面一张印着夜空与星光。',
    why: '记忆碎片来自剧情模式，相片的形象直接说明“这是一段被保存下来的瞬间”。'
  },
  {
    key: 'firstPlayer',
    name: '先手',
    render: resIcon('firstPlayer'),
    object: '深色燕尾行动签，中间是数字 1。',
    why: '双人对战时标示谁在白天先行动。'
  }
]

const TAG_NOTES: IconNote[] = [
  { key: 'sanity', name: '理智', render: tagIcon('sanity'), object: '青绿圆章，侧脸剪影与螺旋。', why: '与理智资源同一图形同一色相，看到标志就能对上面板。' },
  { key: 'truth', name: '真相', render: tagIcon('truth'), object: '白色圆章，中间一只带睫线的深蓝眼睛。', why: '真相是累积在场的标志，白底让它在一排彩色标志中格外显眼，便于数清数量。' },
  { key: 'bond', name: '羁绊', render: tagIcon('bond'), object: '粉色圆章，银金双环。', why: '与羁绊资源同一图形。' },
  { key: 'outside', name: '外界', render: tagIcon('outside'), object: '天蓝圆章，地底之上的都市天际线与一轮暖阳。', why: '外界专门承接白屋之外都市的线索，天际线里那根最高的塔就是天空之树。' },
  { key: 'place', name: '地点', render: tagIcon('place'), object: '石板灰圆章，三角山墙与拱门的院区建筑。', why: '地点牌多与地图节点和日常产出有关，建筑剪影直接表达场所。' },
  { key: 'item', name: '物品', render: tagIcon('item'), object: '琥珀圆章，带双卡扣与提手的样本箱。', why: '物品牌常在牌面上叠放标记，箱子暗示“可以往里放东西”。' },
  { key: 'event', name: '事件', render: tagIcon('event'), object: '信号橙红圆章，中间一枚醒目的纯白向下粗箭头。', why: '事件牌打出后当场结算并立即翻面归入事件堆，不会留在场面上，向下粗箭头一眼传达打完即落定离场的规则直觉。' },
  { key: 'none', name: '无标', render: tagIcon('none'), object: '浅灰圆章，空集斜杠。', why: '个人面板标志栏里统计没有任何标志的已打出卡牌。' }
]

const sizeStrip = (render: (s: number) => React.ReactNode) => (
  <div className="cx-size-strip">
    {SIZES.map((s) => (
      <div key={s} className="cx-size-cell">
        <div className="cx-size-icon">{render(s)}</div>
        <span>{s}px</span>
      </div>
    ))}
  </div>
)

const NoteCard: React.FC<{ n: IconNote, extra?: React.ReactNode }> = ({ n, extra }) => (
  <article className="cx-note">
    <header>
      <span className="cx-note-name">{n.name}</span>
    </header>
    {sizeStrip(n.render)}
    {extra && <div className="cx-note-extra">{extra}</div>}
    <p>
      <b>画了什么</b>
      {n.object}
    </p>
    <p>
      <b>为什么这样画</b>
      {n.why}
    </p>
  </article>
)

const pickedIds = new Set<string>()
const pick = (pred: (c: (typeof CARDS)[number]) => boolean) => {
  const c = CARDS.find((x) => !pickedIds.has(x.id) && pred(x))
  if (c) pickedIds.add(c.id)
  return c
}
const sampleCards = [
  pick((c) => c.type === 'green' && !!c.requirements && c.pack === 'base'),
  pick((c) => c.type === 'blue' && !!c.passive && !!c.blueAction),
  pick((c) => c.type === 'blue' && !!c.passive && !c.blueAction),
  pick((c) => c.type === 'red' && !!c.vp),
  pick((c) => c.type === 'green' && c.pack === 'memory')
].filter(Boolean) as (typeof CARDS)[number][]

const roleSample = ROLES.find((r) => r.passive || r.activeAction) ?? ROLES[0]
const talentSample = TALENTS.find((t) => t.effect?.attributes) ?? TALENTS[0]

const Page = () => (
  <div className="cx-page">
    <header className="cx-hero">
      <div className="cx-hero-brand">
        <TreeEmblem size={44} />
        <div>
          <h1>《白屋 · 逃离圣心医院》图标体系图鉴</h1>
          <p>
            本页全部图形由实机前端的图标组件直接渲染生成，与游戏内看到的完全一致。横向看外框形状就能分辨它是费用、库存、人物属性还是卡牌标志，纵向看颜色与中心图形就能认出它属于哪一门。整体采用冷瓷白纸面、深石板监护仪与手术台冷银灰的配色，不使用任何重工业土棕或金属锈色。
          </p>
        </div>
      </div>
      <div className="cx-hero-badges">
        <ResourceIcon type="stamina" size={40} value={12} />
        <ResourceIcon type="psy" size={40} />
        <TagMedallion tag="truth" size={40} />
        <ProductionBox attr="perception" amount={1} showLabel={true} iconSize={18} />
        <ResourceIcon type="karma" size={40} value={5} />
        <button type="button" className="cx-stage-btn" data-stage-toggle="1">
          切换深浅衬底
        </button>
      </div>
    </header>

    <section className="cx-section">
      <h2>一、横向看外框，纵向看颜色与图形</h2>
      <p className="cx-desc">
        同一门资源在“人物属性、资源库存、卡牌标志”三个位置上共用同一个中心图形与同一种颜色。外框形状则只表达机制性质，四种外框互不重复。
      </p>
      <div className="cx-pillars">
        <div className="cx-pillar">
          <div className="cx-pillar-icons">
            <ResourceIcon type="stamina" size={34} />
            <ResourceIcon type="stamina" size={34} value={8} />
          </div>
          <h3>切角八边形 · 体力</h3>
          <p>专属于通用费用体力。牌面左上角的打牌费用、买牌费用和面板上的体力都用它。</p>
        </div>
        <div className="cx-pillar">
          <div className="cx-pillar-icons">
            <ResourceIcon type="psy" size={34} />
            <ResourceIcon type="clue" size={34} />
          </div>
          <h3>圆角方块 · 资源库存</h3>
          <p>手头随时可以花掉的五门库存。单独摆放、不带外框的方块永远表示当场入账或扣除的库存。</p>
        </div>
        <div className="cx-pillar">
          <div className="cx-pillar-icons">
            <ProductionBox attr="compute" amount={1} iconSize={18} />
            <ProductionBox attr="physique" amount={-1} iconSize={18} />
          </div>
          <h3>深色刻度框 · 人物属性</h3>
          <p>每晚自动产出的人物属性。装在深色监护仪刻度框里的数值，一律表示属性的升降而不是库存。</p>
        </div>
        <div className="cx-pillar">
          <div className="cx-pillar-icons">
            <TagMedallion tag="psy" size={34} />
            <TagMedallion tag="truth" size={34} />
          </div>
          <h3>圆形徽章 · 卡牌标志</h3>
          <p>卡牌右上角与面板底部标志栏里的十二类标志。外圈有一道冷银色斜面环。</p>
        </div>
      </div>

      <table className="cx-matrix">
        <thead>
          <tr>
            <th>人物属性 ➔ 资源</th>
            <th>人物属性</th>
            <th>资源库存</th>
            <th>卡牌标志</th>
            <th>颜色与图形</th>
          </tr>
        </thead>
        <tbody>
          {DOORS.map((d) => (
            <tr key={d.attr}>
              <td>
                <div className="cx-dim">{d.title}</div>
                <div className="cx-dim-sub">{d.sub}</div>
              </td>
              <td>
                <ProductionBox attr={d.attr} amount={1} showLabel={true} iconSize={18} />
              </td>
              <td>
                <span className="cx-inline">
                  <ResourceIcon type={d.res} size={30} />
                  {d.res === 'stamina' && <ResourceIcon type="stamina" size={30} value={8} />}
                </span>
              </td>
              <td>{d.tag ? <TagMedallion tag={d.tag} size={30} /> : <span className="cx-dash">—</span>}</td>
              <td className="cx-motif">{d.motif}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </section>

    <section className="cx-section">
      <h2>二、牌面上的符号语法与双层阅读结构</h2>
      <p className="cx-desc">对齐《殖民火星》默认牌面做法，图标本身严格保持纯图形与纯数字，每个效果层上方排布精炼图标公式，正下方配套一行平实中文规则说明。玩家可通过顶栏按钮随时隐藏或显示文字说明。</p>
      <div className="cx-syntax-grid">
        <div className="cx-syntax">
          <div className="cx-stage">
            <StaminaCostBadge cost={6} baseCost={8} discounted={true} />
            <span className="wh-fx-clause wh-fx-discount">
              <TagMedallion tag="item" size={16} />
              <ColonSymbol size={14} />
              <ResourceIcon type="stamina" size={21} value="-2" discounted={true} />
            </span>
          </div>
          <h3>费用与薄荷绿减费</h3>
          <p>左上角琥珀八边形是打牌体力费用。减费被动统一使用薄荷绿优惠盾章，与红色扣除体力一眼区分。</p>
        </div>
        <div className="cx-syntax">
          <div className="cx-stage">
            <RequirementBadge req={{ minTruth: 3 }} />
            <RequirementBadge req={{ minSanity: 60 }} />
            <RequirementBadge req={{ maxChaos: 4 }} />
          </div>
          <h3>打出条件</h3>
          <p>左侧带蓝色竖条的签条表示至少需要，左侧带红色竖条并写有 ≤ 的签条表示不能超过，悬停可看完整条件。</p>
        </div>
        <div className="cx-syntax">
          <div className="cx-stage">
            <ProductionBoxGroup attributes={{ physique: -1, compute: 2 }} iconSize={16} />
            <span className="wh-fx-token wh-fx-pos">
              <b>+3</b>
              <ResourceIcon type="clue" size={16} />
            </span>
          </div>
          <h3>属性升降与库存入账</h3>
          <p>深色刻度框里的是人物属性的升降，多项时上排扣减、下排增加。框外单独摆放的方块是当场入账的库存。</p>
        </div>
        <div className="cx-syntax">
          <div className="cx-stage cx-stage-col">
            <span className="wh-fx-clause wh-fx-purple">
              <ResourceIcon type="psy" size={16} />
              <ColonSymbol size={14} />
              <ResourceIcon type="stamina" size={21} value="+1" />
            </span>
            <span className="wh-fx-action-row" style={{ margin: 0 }}>
              <span className="wh-fx-token wh-fx-act-cost">
                <b>1</b>
                <ResourceIcon type="opp" size={16} />
              </span>
              <ActionArrow size={17} />
              <span className="wh-fx-token wh-fx-pos">
                <b>+1</b>
                <ResourceIcon type="itemToken" size={16} />
              </span>
            </span>
          </div>
          <h3>常驻被动与每日行动</h3>
          <p>双点冒号连接触发条件与被动效果。青色箭头连接每日限一次的主动行动，箭头左侧正数代表支付代价，右侧代表收获。</p>
        </div>
        <div className="cx-syntax">
          <div className="cx-stage">
            <span className="wh-clinical-vp-plaque">
              <ResourceIcon type="karma" size={19} value={3} />
            </span>
            <span className="wh-clinical-vp-plaque">
              <span>1/</span>
              <b>2</b>
              <ResourceIcon type="itemToken" size={14} />
              <ResourceIcon type="karma" size={16} />
              <span className="wh-vp-cap">≤6</span>
            </span>
          </div>
          <h3>终局因果力与上限</h3>
          <p>右下角深色胶囊展示终局因果力。按比例计分的卡牌直接在胶囊内标明每几枚换 1 分以及封顶上限。</p>
        </div>
      </div>
    </section>

    <section className="cx-section">
      <h2>三、三色卡牌与角色、天赋卡</h2>
      <p className="cx-desc">
        绿牌是即时行动牌，蓝牌是常驻行动牌，红牌是事件牌。所有卡牌默认采用上方图标加下方平实中文说明的双层牌面，原著记忆台词绝不常驻印上牌面，仅在鼠标悬停卡牌时于插画窗平滑浮现。
      </p>
      <div className="cx-card-row">
        {sampleCards.map((c) => (
          <div key={c.id} className="cx-card-cell">
            <ProjectCardView card={c} tokensOnCard={c.hasItemTokens ? 2 : undefined} />
          </div>
        ))}
      </div>
      <div className="cx-card-row cx-card-row-sm">
        <div className="cx-card-cell cx-card-cell-wide">
          <RoleCardView role={roleSample} />
        </div>
        <div className="cx-card-cell cx-card-cell-wide">
          <TalentCardView talent={talentSample} />
        </div>
      </div>
    </section>

    <section className="cx-section">
      <h2>四、通用费用与五门资源（逐枚三档尺寸）</h2>
      <p className="cx-desc">每枚图标同时展示 64px 大图、28px 面板尺寸与 18px 牌面尺寸，确保在最小的牌面上也不会糊成一团。</p>
      <div className="cx-note-grid">
        {RESOURCE_NOTES.map((n) => {
          const door = DOORS.find((d) => d.res === n.key)
          return (
            <NoteCard
              key={n.key}
              n={n}
              extra={
                door ? (
                  <span className="cx-inline">
                    <ProductionBox attr={door.attr} amount={1} showLabel={true} iconSize={15} />
                    {door.tag && <TagMedallion tag={door.tag} size={24} />}
                    {n.key === 'stamina' && <ResourceIcon type="stamina" size={26} value={8} />}
                  </span>
                ) : n.key === 'sanity' || n.key === 'bond' ? (
                  <TagMedallion tag={n.key} size={24} />
                ) : undefined
              }
            />
          )
        })}
      </div>
    </section>

    <section className="cx-section">
      <h2>五、其余卡牌标志</h2>
      <div className="cx-note-grid">
        {TAG_NOTES.map((n) => (
          <NoteCard key={n.key} n={n} />
        ))}
      </div>
    </section>

    <section className="cx-section">
      <h2>六、核心状态、全局进度条与牌堆</h2>
      <div className="cx-note-grid">
        {STATE_NOTES.map((n) => (
          <NoteCard
            key={n.key}
            n={n}
            extra={n.key === 'karma' ? (
              <span className="cx-inline">
                <ResourceIcon type="karma" size={26} value={5} />
                <ResourceIcon type="karma" size={26} value={-2} />
              </span>
            ) : undefined}
          />
        ))}
      </div>
    </section>

    <footer className="cx-footer">
      <TreeEmblem size={18} />
      <span>白屋 · 圣心医院</span>
    </footer>
  </div>
)

const pageCss = `
body { margin: 0; }
.cx-page { max-width: 1240px; margin: 0 auto; padding: 28px 22px 48px; color: var(--wh-ink); }
.cx-hero { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 18px; padding: 22px 26px; border-radius: 18px; color: var(--wh-mon-text);
  background: repeating-linear-gradient(90deg, rgba(255,255,255,0.025) 0 1px, transparent 1px 7px), linear-gradient(180deg, var(--wh-slate-700) 0%, var(--wh-slate-900) 100%);
  border: 1px solid #0a1217; box-shadow: var(--wh-shadow-3); }
.cx-hero-brand { display: flex; gap: 16px; align-items: flex-start; flex: 1 1 560px; }
.cx-hero h1 { margin: 0 0 8px; font-size: 22px; letter-spacing: 2px; color: #f4fafb; }
.cx-hero p { margin: 0; font-size: 13px; line-height: 1.8; color: #b7cad2; max-width: 760px; }
.cx-hero-badges { display: flex; align-items: center; gap: 12px; flex-wrap: wrap; padding: 12px 14px; border-radius: 14px; background: rgba(255,255,255,0.04); border: 1px solid #2b414e; }
.cx-stage-btn { margin-left: 4px; border: 1px solid #3a5564; background: rgba(255,255,255,0.06); color: #d4e3e9; border-radius: 8px; padding: 6px 12px; font-weight: 700; cursor: pointer; font-family: inherit; }
.cx-section { margin-top: 20px; padding: 20px 22px 24px; background: var(--wh-paper); border: 1px solid var(--wh-line); border-radius: 16px; box-shadow: var(--wh-shadow-2); }
.cx-section h2 { display: flex; align-items: center; gap: 10px; margin: 0 0 8px; font-size: 17px; letter-spacing: 1px; }
.cx-section h2::before { content: ''; width: 4px; height: 18px; border-radius: 2px; background: linear-gradient(180deg, var(--wh-teal), #5cc6bf); }
.cx-desc { margin: 0 0 16px; font-size: 13px; line-height: 1.8; color: var(--wh-ink-2); }
.cx-pillars { display: grid; grid-template-columns: repeat(auto-fill, minmax(250px, 1fr)); gap: 12px; margin-bottom: 18px; }
.cx-pillar { background: #fff; border: 1px solid var(--wh-line); border-radius: 12px; padding: 14px; box-shadow: var(--wh-shadow-1); }
.cx-pillar-icons { display: flex; align-items: center; gap: 10px; min-height: 40px; }
.cx-pillar h3 { margin: 10px 0 6px; font-size: 14px; }
.cx-pillar p { margin: 0; font-size: 12.5px; line-height: 1.7; color: var(--wh-ink-2); }
.cx-matrix { width: 100%; border-collapse: separate; border-spacing: 0; border: 1px solid var(--wh-line); border-radius: 12px; overflow: hidden; background: #fff; }
.cx-matrix th { background: var(--wh-slate-800); color: #cfe0e7; font-size: 12.5px; letter-spacing: 1px; padding: 10px 12px; font-weight: 700; }
.cx-matrix td { padding: 10px 12px; border-bottom: 1px solid var(--wh-line); text-align: center; font-size: 13px; }
.cx-matrix tr:last-child td { border-bottom: none; }
.cx-matrix td:first-child { text-align: left; }
.cx-dim { font-weight: 800; }
.cx-dim-sub { font-size: 11.5px; color: var(--wh-ink-3); margin-top: 2px; }
.cx-motif { font-weight: 700; color: var(--wh-ink-2); }
.cx-dash { color: var(--wh-ink-4); }
.cx-inline { display: inline-flex; align-items: center; gap: 8px; }
.cx-syntax-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(220px, 1fr)); gap: 12px; }
.cx-syntax { background: #fff; border: 1px solid var(--wh-line); border-radius: 12px; padding: 14px; box-shadow: var(--wh-shadow-1); }
.cx-stage { display: flex; align-items: center; justify-content: center; flex-wrap: wrap; gap: 8px; min-height: 64px; border-radius: 10px; background: var(--wh-paper-2); border: 1px solid var(--wh-line); padding: 10px; }
.cx-stage-col { flex-direction: column; }
.cx-syntax h3 { margin: 12px 0 6px; font-size: 14px; }
.cx-syntax p { margin: 0; font-size: 12.5px; line-height: 1.7; color: var(--wh-ink-2); }
.cx-card-row { display: grid; grid-template-columns: repeat(auto-fill, minmax(200px, 1fr)); gap: 16px; align-items: start; }
.cx-card-row-sm { margin-top: 16px; grid-template-columns: repeat(auto-fill, minmax(280px, 340px)); }
.cx-note-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); gap: 12px; }
.cx-note { background: #fff; border: 1px solid var(--wh-line); border-radius: 12px; padding: 14px; box-shadow: var(--wh-shadow-1); }
.cx-note header { display: flex; align-items: center; justify-content: space-between; margin-bottom: 10px; }
.cx-note-name { font-size: 15px; font-weight: 900; letter-spacing: 1px; }
.cx-size-strip { display: flex; align-items: flex-end; gap: 12px; padding: 12px; border-radius: 10px; background: var(--wh-paper-2); border: 1px solid var(--wh-line); transition: background 0.2s ease; }
.cx-size-cell { display: flex; flex-direction: column; align-items: center; gap: 6px; }
.cx-size-icon { min-height: 64px; display: flex; align-items: center; }
.cx-size-cell span { font-size: 10.5px; color: var(--wh-ink-3); font-family: var(--wh-mono); }
.cx-note-extra { margin-top: 10px; }
.cx-note p { margin: 10px 0 0; font-size: 12.5px; line-height: 1.75; color: var(--wh-ink-2); }
.cx-note p b { display: block; font-size: 11.5px; color: var(--wh-teal-2); letter-spacing: 1px; margin-bottom: 2px; }
.cx-footer { margin-top: 26px; display: flex; align-items: center; justify-content: center; gap: 8px; color: var(--wh-ink-3); font-size: 12px; letter-spacing: 3px; }
body.cx-dark .cx-size-strip, body.cx-dark .cx-stage { background: var(--wh-slate-900); border-color: #0a1217; }
body.cx-dark .cx-size-cell span { color: var(--wh-mon-dim); }
`

const html = `<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>《白屋 · 逃离圣心医院》图标体系图鉴</title>
<style>
${css}
${pageCss}
</style>
</head>
<body>
${renderToStaticMarkup(<Page />)}
<script>
document.querySelectorAll('[data-stage-toggle]').forEach(function (b) {
  b.addEventListener('click', function () { document.body.classList.toggle('cx-dark') })
})
</script>
</body>
</html>
`

fs.writeFileSync(OUT, html, 'utf-8')
fs.writeFileSync(OUT_SPEC, html, 'utf-8')
console.log('written', OUT, 'and', OUT_SPEC, html.length)
