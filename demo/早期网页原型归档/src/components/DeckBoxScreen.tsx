import React, { useContext, useState } from 'react'
import { CARDS, MEMORY_CHAPTERS } from '../data/cards'
import { GameMode } from '../types/game'
import { CardDisplayOptionsContext, ProjectCardView } from './CardView'
import { ResourceIcon, TreeEmblem } from './Icons'

export const DeckBoxScreen: React.FC<{
  initialMode: GameMode
  initialDualRole: boolean
  initialMemories: string[]
  onOpenCodex?: () => void
  onStartGame: (
    mode: GameMode,
    enabledMemoryIds: string[],
    dualRoleMode: boolean
  ) => void
}> = ({ initialMode, initialDualRole, initialMemories, onOpenCodex, onStartGame }) => {
  const { showDescription, toggleDescription } = useContext(CardDisplayOptionsContext)
  const [mode, setMode] = useState<GameMode>(initialMode)
  const [dualRoleMode, setDualRoleMode] = useState<boolean>(initialDualRole)
  const [selectedMemories, setSelectedMemories] = useState<string[]>(initialMemories)
  const [showBasePack, setShowBasePack] = useState(false)

  const baseCards = CARDS.filter((c) => c.pack === 'base')
  const memoryCards = CARDS.filter((c) => c.pack === 'memory')
  const season1Chapters = MEMORY_CHAPTERS.filter((ch) => ch.group === 'season1')
  const expansionChapters = MEMORY_CHAPTERS.filter((ch) => ch.group === 'expansion')
  const season1Keys = new Set(season1Chapters.map((ch) => ch.key))
  const season1CardIds = memoryCards
    .filter((c) => c.storyEpisode && season1Keys.has(c.storyEpisode))
    .map((c) => c.id)

  const toggleMemory = (id: string) => {
    setSelectedMemories((prev) =>
      prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id]
    )
  }

  const toggleChapter = (chapterKey: string) => {
    const chCardIds = memoryCards
      .filter((c) => c.storyEpisode === chapterKey)
      .map((c) => c.id)
    const allIn = chCardIds.every((id) => selectedMemories.includes(id))
    if (allIn) {
      const dropSet = new Set(chCardIds)
      setSelectedMemories((prev) => prev.filter((id) => !dropSet.has(id)))
    } else {
      setSelectedMemories((prev) => Array.from(new Set([...prev, ...chCardIds])))
    }
  }

  return (
    <div className="wh-screen-shell">
      <div className="wh-deckbox-panel">
        <div className="wh-deckbox-top">
          <div className="wh-brand">
            <TreeEmblem size={24} />
            <div>
              <h1 className="wh-title">白屋</h1>
              <div className="wh-subtitle">硬核模式 · 牌盒</div>
            </div>
          </div>

          <div className="wh-deckbox-switches">
            <div className="wh-mode-switch">
              <button
                type="button"
                className={`wh-mode-btn ${mode === 'solo' ? 'active' : ''}`}
                onClick={() => setMode('solo')}
              >
                单人模式
              </button>
              <button
                type="button"
                className={`wh-mode-btn ${mode === 'pvp' ? 'active' : ''}`}
                onClick={() => setMode('pvp')}
              >
                双人对战
              </button>
            </div>

            <div className="wh-mode-switch">
              <button
                type="button"
                className={`wh-mode-btn ${!dualRoleMode ? 'active' : ''}`}
                onClick={() => setDualRoleMode(false)}
              >
                单角色
              </button>
              <button
                type="button"
                className={`wh-mode-btn ${dualRoleMode ? 'active' : ''}`}
                onClick={() => setDualRoleMode(true)}
              >
                双角色
              </button>
            </div>
          </div>

          <div className="wh-deckbox-switches">
            {onOpenCodex && (
              <button
                type="button"
                className="wh-btn wh-btn-sm wh-btn-outline"
                onClick={onOpenCodex}
              >
                图鉴
              </button>
            )}
            <button
              type="button"
              className="wh-btn wh-btn-primary wh-btn-lg"
              onClick={() => onStartGame(mode, selectedMemories, dualRoleMode)}
            >
              开始对局
            </button>
          </div>
        </div>

        <div className="wh-pack-bar">
          <div className="wh-pack-stats">
            <span className="wh-stat-pill">基础牌包 {baseCards.length}</span>
            <span className="wh-stat-pill wh-pill-mem">
              <ResourceIcon type="memory" size={15} />
              <span>
                记忆碎片 {selectedMemories.length} / {memoryCards.length}
              </span>
            </span>
            <span className="wh-stat-pill">
              总牌堆 {baseCards.length + selectedMemories.length}
            </span>
            <span className="wh-stat-pill">
              {mode === 'solo' ? '10 天时限 · 三轨全满越狱' : '双人同局 · 三轨全满结算'}
            </span>
          </div>

          <div className="wh-pack-actions">
            <button
              type="button"
              className="wh-btn wh-btn-xs wh-btn-outline"
              onClick={toggleDescription}
            >
              {showDescription ? '隐藏牌面说明' : '显示牌面说明'}
            </button>
            <button
              type="button"
              className="wh-btn wh-btn-xs wh-btn-outline"
              onClick={() => setSelectedMemories(season1CardIds)}
            >
              标准六幕
            </button>
            <button
              type="button"
              className="wh-btn wh-btn-xs wh-btn-outline"
              onClick={() => setSelectedMemories(memoryCards.map((c) => c.id))}
            >
              全选记忆
            </button>
            <button
              type="button"
              className="wh-btn wh-btn-xs wh-btn-outline"
              onClick={() => setSelectedMemories([])}
            >
              清空记忆
            </button>
            <button
              type="button"
              className="wh-btn wh-btn-xs wh-btn-outline"
              onClick={() => setShowBasePack((v) => !v)}
            >
              {showBasePack ? '收起基础牌包' : '预览基础牌包'}
            </button>
          </div>
        </div>

        <div className="wh-section-heading">第一卷 · 逃离圣心医院</div>
        {season1Chapters.map((ch) => {
          const chCards = memoryCards.filter((c) => c.storyEpisode === ch.key)
          if (chCards.length === 0) return null
          const pickedCount = chCards.filter((c) =>
            selectedMemories.includes(c.id)
          ).length
          const allSelected = pickedCount === chCards.length

          return (
            <div key={ch.key} className="wh-chapter-group">
              <div className="wh-chapter-hdr">
                <span className="wh-section-heading wh-no-margin">
                  {ch.title} · {pickedCount}/{chCards.length}
                </span>
                <button
                  type="button"
                  className="wh-btn wh-btn-xs wh-btn-outline"
                  onClick={() => toggleChapter(ch.key)}
                >
                  {allSelected ? '取消本章' : '勾选本章'}
                </button>
              </div>
              <div className="wh-cards-grid">
                {chCards.map((card) => (
                  <ProjectCardView
                    key={card.id}
                    card={card}
                    selected={selectedMemories.includes(card.id)}
                    onClick={() => toggleMemory(card.id)}
                  />
                ))}
              </div>
            </div>
          )
        })}

        <div className="wh-section-heading">外传与旧稿扩展</div>
        {expansionChapters.map((ch) => {
          const chCards = memoryCards.filter((c) => c.storyEpisode === ch.key)
          if (chCards.length === 0) return null
          const pickedCount = chCards.filter((c) =>
            selectedMemories.includes(c.id)
          ).length
          const allSelected = pickedCount === chCards.length

          return (
            <div key={ch.key} className="wh-chapter-group">
              <div className="wh-chapter-hdr">
                <span className="wh-section-heading wh-no-margin">
                  {ch.title} · {pickedCount}/{chCards.length}
                </span>
                <button
                  type="button"
                  className="wh-btn wh-btn-xs wh-btn-outline"
                  onClick={() => toggleChapter(ch.key)}
                >
                  {allSelected ? '取消本包' : '勾选本包'}
                </button>
              </div>
              <div className="wh-cards-grid">
                {chCards.map((card) => (
                  <ProjectCardView
                    key={card.id}
                    card={card}
                    selected={selectedMemories.includes(card.id)}
                    onClick={() => toggleMemory(card.id)}
                  />
                ))}
              </div>
            </div>
          )
        })}

        {showBasePack && (
          <>
            <div className="wh-section-heading">基础牌包</div>
            <div className="wh-cards-grid">
              {baseCards.map((card) => (
                <ProjectCardView key={card.id} card={card} />
              ))}
            </div>
          </>
        )}
      </div>
    </div>
  )
}
