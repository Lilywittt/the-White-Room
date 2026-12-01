import { GameState, PendingPrompt } from '../types/game'

export interface UndoGuardOptions {
  privacyShield?: boolean
}

const HIDDEN_INFO_PROMPT_KINDS: ReadonlySet<PendingPrompt['kind']> = new Set([
  'salvage_discard',
  'peek_two_pick_one',
  'peek_top_buy',
  'peek_buy_cards',
  'peek_pick_one'
])

function isSameCardList(a: readonly string[], b: readonly string[]): boolean {
  if (a.length !== b.length) return false
  for (let i = 0; i < a.length; i++) {
    if (a[i] !== b[i]) return false
  }
  return true
}

function isStateUnchanged(prev: GameState, next: GameState): boolean {
  return (
    prev === next ||
    (prev.phase === next.phase &&
      prev.day === next.day &&
      prev.activePlayerIndex === next.activePlayerIndex &&
      prev.logs.length === next.logs.length &&
      prev.pendingPrompt === next.pendingPrompt)
  )
}

/**
 * 判定从锚点状态 anchorState 到执行结果 nextState 的日间动作是否满足安全撤回条件：
 * 1. 前后均处于同一天的日间行动阶段（未进入夜间/晨间轮抽/终局/开局配置）
 * 2. 随机数种子状态未推进（未发生弃牌堆重洗、未发生随机翻找公共弃牌堆）
 * 3. 抽牌堆未被摸取或偷看（张数与序列完全一致，且未弹出任何看顶牌/随机打捞弹窗）
 * 4. 双人开启同屏隐私遮罩时，未跨越操作权交接揭示另一方秘密手牌
 */
export function canSafelyUndoTransition(
  anchorState: GameState,
  nextState: GameState,
  options: UndoGuardOptions = {}
): boolean {
  if (anchorState.phase !== 'day_action' || nextState.phase !== 'day_action') {
    return false
  }
  if (anchorState.day !== nextState.day) {
    return false
  }
  if (anchorState.rngState !== nextState.rngState) {
    return false
  }
  if (!isSameCardList(anchorState.drawPile, nextState.drawPile)) {
    return false
  }
  if (
    nextState.pendingPrompt !== null &&
    HIDDEN_INFO_PROMPT_KINDS.has(nextState.pendingPrompt.kind)
  ) {
    return false
  }
  if (
    nextState.mode === 'pvp' &&
    options.privacyShield &&
    anchorState.activePlayerIndex !== nextState.activePlayerIndex
  ) {
    return false
  }
  return true
}

/**
 * 执行一次状态跃迁并按殖民火星式随机/抽牌锁维护撤回栈：
 * - 若当前处于无弹窗锚点（pendingPrompt === null），以 prevState 作为本步动作起点锚点
 * - 若当前正在结算确定性子步骤（如点选地图节点、选择标记目标、选择爆发数量），则复用栈顶锚点校验整个复合动作是否触碰抽牌堆或随机数：
 *   - 若仍未触碰抽牌堆与随机数，保持栈顶锚点不变，点一次「撤回」即可完整退回发起该动作之前的状态
 *   - 一旦子步骤触发摸牌（如点亮带抽牌奖励的地图节点）或推进随机数，立即清空整条撤回栈
 */
export function commitStateWithUndoGuard(
  prevState: GameState,
  prevHistory: GameState[],
  nextState: GameState,
  options: UndoGuardOptions = {},
  maxDepth: number = 24
): { state: GameState, history: GameState[] } {
  if (isStateUnchanged(prevState, nextState)) {
    return { state: nextState, history: prevHistory }
  }

  if (prevState.phase !== 'day_action' || nextState.phase !== 'day_action') {
    return { state: nextState, history: [] }
  }

  if (prevState.pendingPrompt === null) {
    if (canSafelyUndoTransition(prevState, nextState, options)) {
      return {
        state: nextState,
        history: [...prevHistory.slice(-(maxDepth - 1)), prevState]
      }
    }
    return { state: nextState, history: [] }
  }

  // 当前正在结算前序动作派生的交互子步骤
  if (prevHistory.length === 0) {
    return { state: nextState, history: [] }
  }

  const actionAnchor = prevHistory[prevHistory.length - 1]
  if (canSafelyUndoTransition(actionAnchor, nextState, options)) {
    return { state: nextState, history: prevHistory }
  }

  return { state: nextState, history: [] }
}
