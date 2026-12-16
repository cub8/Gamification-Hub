// The one place that knows how a reward multiplier turns into points. The grading table asks this module
// and nothing else; the server will need the same rules (docs/sheet-multipliers.md, section 3).
//
// points = ceil(reward × multiplier)
// A multiplier below 1× is *blocked* for a reward when it would pay the same as 1× does
// (today: 0.5× on a reward of +1). The rule is general, not "reward == 1", because the
// rewards can be changed per sheet.

export const MULTIPLIERS = [0.5, 1, 2, 3, 4, 5, 6, 7, 8, 9] as const

export type Multiplier = (typeof MULTIPLIERS)[number]

export const DEFAULT_MULTIPLIER: Multiplier = 1

// From this multiplier up the review screen asks the teacher to look twice.
export const HIGH_MULTIPLIER: Multiplier = 5

export function isMultiplier(value: number): value is Multiplier {
  return (MULTIPLIERS as readonly number[]).includes(value)
}

// "0.5" -> 0.5, "3" -> 3, anything outside the allowed list -> null.
export function parseMultiplier(raw: string | number | null | undefined): Multiplier | null {
  const value = typeof raw === "number" ? raw : Number.parseFloat(raw ?? "")

  return isMultiplier(value) ? value : null
}

// Exact for every allowed multiplier (0.5 is a power of two), so Math.ceil cannot be fooled by float noise.
export function exactPoints(reward: number, multiplier: number): number {
  return reward * multiplier
}

export function pointsFor(reward: number, multiplier: number): number {
  return Math.ceil(exactPoints(reward, multiplier))
}

export function isRoundedUp(reward: number, multiplier: number): boolean {
  return pointsFor(reward, multiplier) !== exactPoints(reward, multiplier)
}

export function isBlocked(reward: number, multiplier: number): boolean {
  return multiplier < 1 && pointsFor(reward, multiplier) === pointsFor(reward, DEFAULT_MULTIPLIER)
}

export function isHigh(multiplier: number): boolean {
  return multiplier >= HIGH_MULTIPLIER
}

// 0.5 -> "0,5" in Polish, "0.5" in English.
export function formatNumber(value: number, locale: string): string {
  return new Intl.NumberFormat(locale, { maximumFractionDigits: 1, useGrouping: false }).format(value)
}

// 0.5 -> "0,5×".
export function formatMultiplier(multiplier: number, locale: string): string {
  return `${formatNumber(multiplier, locale)}×`
}

export interface Equation {
  // "7 × 0,5 = 3,5"
  expression: string
  // "+4"
  result: string
  roundedUp: boolean
}

export function equation(reward: number, multiplier: number, locale: string): Equation {
  const sign = `${formatNumber(reward, locale)} × ${formatNumber(multiplier, locale)}`

  return {
    expression: `${sign} = ${formatNumber(exactPoints(reward, multiplier), locale)}`,
    result: `+${formatNumber(pointsFor(reward, multiplier), locale)}`,
    roundedUp: isRoundedUp(reward, multiplier),
  }
}
