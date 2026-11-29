import React, { useEffect, useState } from 'react'
import './setup-guide.css'
import { CARD_MAP } from '../data/cards'
import { BalanceConfig, GameState } from '../types/game'
import { ProjectCardView } from './CardView'
import { ResourceIcon } from './Icons'

export const MorningScreen: React.FC<{
  state: GameState
  config: BalanceConfig
  privacyShield: boolean
  onTogglePrivacy: () => void
  onSubmitDraft: (playerId: string, pickedId: string) => void
  onConfirmBuy: (playerId: string, boughtIds: string[]) => void
}> = ({
  state,
  config,
  privacyShield,
  onTogglePrivacy,
  onSubmitDraft,
  onConfirmBuy
}) => {
  const player = state.players[state.activePlayerIndex]
  const [shieldReady, setShieldReady] = useState(state.mode === 'solo' || !privacyShield)
  const [draftPick, setDraftPick] = useState<string | null>(null)
  const [boughtIds, setBoughtIds] = useState<string[]>([])

  useEffect(() => {
    setDraftPick(null)
    setBoughtIds([])
    if (state.mode === 'pvp' && privacyShield) {
      setShieldReady(false)
    } else {
      setShieldReady(true)
    }
  }, [state.phase, state.activePlayerIndex, state.day, state.mode, privacyShield])

  if (!shieldReady && state.mode === 'pvp') {
    return (
      <div className="wh-screen-shell">
        <div className="wh-handover-card">
          <div className={`wh-player-pill wh-pill-${player.color}`}>{player.name}</div>
          <h2>第 {state.day} 天 · 晨间交接</h2>
          <button
            type="button"
            className="wh-btn wh-btn-primary wh-btn-lg"
            onClick={() => setShieldReady(true)}
          >
            准备就绪
          </button>
        </div>
      </div>
    )
  }

  if (state.phase === 'morning_draft') {
    return (
      <div className="wh-morning-overlay">
        <div className="wh-morning-card">
          <div className="wh-setup-topbar">
            <div className="wh-setup-step-group">
              <span className={`wh-player-pill wh-pill-${player.color}`}>
                {player.name}
              </span>
              <h2 className="wh-setup-heading">第 {state.day} 天 · 晨间轮抽</h2>
              <span className="wh-setup-sec-hint">
                请从当前牌包中点选 1 张留下作为今日候选牌，其余传给对手
              </span>
            </div>
            <div className="wh-setup-top-actions">
              <button
                type="button"
                className="wh-btn wh-btn-xs wh-btn-outline"
                onClick={onTogglePrivacy}
              >
                {privacyShield ? '已开遮罩' : '明牌测试'}
              </button>
              <button
                type="button"
                className="wh-btn wh-btn-primary"
                disabled={!draftPick}
                onClick={() => draftPick && onSubmitDraft(player.id, draftPick)}
              >
                确认留牌
              </button>
            </div>
          </div>

          <div className="wh-cards-grid">
            {player.draftPack.map((cid) => (
              <ProjectCardView
                key={cid}
                card={CARD_MAP[cid]}
                selected={draftPick === cid}
                onClick={() => setDraftPick(cid)}
              />
            ))}
          </div>
        </div>
      </div>
    )
  }

  const totalCost = boughtIds.length * config.cardBuyCost
  const remainingSta = player.resources.stamina - totalCost

  const toggleBuy = (cid: string) => {
    setBoughtIds((prev) =>
      prev.includes(cid) ? prev.filter((x) => x !== cid) : [...prev, cid]
    )
  }

  return (
    <div className="wh-morning-overlay">
      <div className="wh-morning-card">
        <div className="wh-setup-topbar">
          <div className="wh-setup-step-group">
            <span className={`wh-player-pill wh-pill-${player.color}`}>
              {player.name}
            </span>
            <h2 className="wh-setup-heading">第 {state.day} 天 · 晨间买牌</h2>
            <span className="wh-setup-sec-hint">
              每买留 1 张消耗 {config.cardBuyCost} 点体力，未勾选的牌放入弃牌堆
            </span>
          </div>

          <div className="wh-stamina-budget-bar">
            <span className="wh-budget-item">
              当前 <ResourceIcon type="stamina" size={14} />{' '}
              <b>{player.resources.stamina}</b>
            </span>
            <span className="wh-budget-item">
              花费 <b>-{totalCost}</b>
            </span>
            <span
              className={`wh-budget-item ${remainingSta < 0 ? 'wh-text-danger' : 'wh-text-ok'}`}
            >
              剩余 <b>{remainingSta}</b>
            </span>
            <button
              type="button"
              className="wh-btn wh-btn-primary"
              disabled={remainingSta < 0}
              onClick={() => onConfirmBuy(player.id, boughtIds)}
            >
              确认选择
            </button>
          </div>
        </div>

        <div className="wh-cards-grid">
          {player.morningCandidates.map((cid) => (
            <ProjectCardView
              key={cid}
              card={CARD_MAP[cid]}
              selected={boughtIds.includes(cid)}
              onClick={() => toggleBuy(cid)}
            />
          ))}
        </div>
      </div>
    </div>
  )
}
