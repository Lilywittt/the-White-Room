export class SeededRng {
  private state: number

  constructor(seed: number) {
    this.state = seed >>> 0
    if (this.state === 0) {
      this.state = 0x6d2b79f5
    }
  }

  public getState(): number {
    return this.state
  }

  public nextFloat(): number {
    let t = (this.state += 0x6d2b79f5)
    t = Math.imul(t ^ (t >>> 15), t | 1)
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
    this.state = this.state >>> 0
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }

  public shuffle<T>(items: readonly T[]): T[] {
    const arr = [...items]
    for (let i = arr.length - 1; i > 0; i--) {
      const j = Math.floor(this.nextFloat() * (i + 1))
      const tmp = arr[i]
      arr[i] = arr[j]
      arr[j] = tmp
    }
    return arr
  }
}
