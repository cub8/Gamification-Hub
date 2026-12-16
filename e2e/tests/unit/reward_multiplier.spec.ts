import { readFileSync } from "node:fs"
import { expect, test } from "@playwright/test"
import {
  DEFAULT_MULTIPLIER,
  MULTIPLIERS,
  equation,
  formatMultiplier,
  isBlocked,
  isHigh,
  isRoundedUp,
  parseMultiplier,
  pointsFor,
} from "@utils/reward_multiplier"

const cases: Array<[reward: number, multiplier: number, points: number, blocked: boolean]> = [
  [1, 0.5, 1, true],
  [3, 0.5, 2, false],
  [7, 0.5, 4, false],
  [2, 0.5, 1, false],
  [5, 0.5, 3, false],
  [7, 9, 63, false],
  [1, 9, 9, false],
]

type SharedCase = { reward: number; multiplier: string; points: number; blocked: boolean }
const shared: SharedCase[] = JSON.parse(
  readFileSync("test/fixtures/files/reward_multiplier_cases.json", "utf8"),
)

test.describe("cases shared with the server", () => {
  for (const { reward, multiplier, points, blocked } of shared) {
    test(`reward ${reward} at ${multiplier}x pays ${points}`, () => {
      expect(pointsFor(reward, Number(multiplier))).toBe(points)
      expect(isBlocked(reward, Number(multiplier))).toBe(blocked)
    })
  }
})

test.describe("pointsFor and isBlocked", () => {
  for (const [reward, multiplier, points, blocked] of cases) {
    test(`reward ${reward} at ${multiplier}x pays ${points}${blocked ? " and is blocked" : ""}`, () => {
      expect(pointsFor(reward, multiplier)).toBe(points)
      expect(isBlocked(reward, multiplier)).toBe(blocked)
    })
  }

  test("1x always pays the reward and is never blocked", () => {
    for (const reward of [1, 2, 3, 7, 50, 1000]) {
      expect(pointsFor(reward, 1)).toBe(reward)
      expect(isBlocked(reward, 1)).toBe(false)
    }
  })

  test("a multiplier above 1x is never blocked", () => {
    for (const multiplier of MULTIPLIERS.filter((value) => value > 1)) {
      expect(isBlocked(1, multiplier)).toBe(false)
    }
  })

  test("0.5x is blocked exactly for the rewards it does not change (general rule, not only +1)", () => {
    const blocked = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10].filter((reward) => isBlocked(reward, 0.5))

    expect(blocked).toEqual([1])
  })

  test("rounds up only when the product has a fraction", () => {
    expect(isRoundedUp(3, 0.5)).toBe(true)
    expect(isRoundedUp(2, 0.5)).toBe(false)
    expect(isRoundedUp(3, 3)).toBe(false)
  })

  test("never rounds below one point for a positive reward", () => {
    for (const multiplier of MULTIPLIERS) {
      expect(pointsFor(1, multiplier)).toBeGreaterThanOrEqual(1)
    }
  })

  test("rounds each field on its own, not the sum", () => {
    // Two fields of +3 at 0.5x: 2 + 2, not ceil(3).
    expect(pointsFor(3, 0.5) + pointsFor(3, 0.5)).toBe(4)
  })
})

test.describe("allowed list", () => {
  test("holds exactly the multipliers the client asked for, 1x is the default", () => {
    expect([...MULTIPLIERS]).toEqual([0.5, 1, 2, 3, 4, 5, 6, 7, 8, 9])
    expect(DEFAULT_MULTIPLIER).toBe(1)
  })

  test("parseMultiplier accepts only the allowed values", () => {
    expect(parseMultiplier("0.5")).toBe(0.5)
    expect(parseMultiplier("3")).toBe(3)
    expect(parseMultiplier(9)).toBe(9)
    expect(parseMultiplier("10")).toBeNull()
    expect(parseMultiplier("1.5")).toBeNull()
    expect(parseMultiplier("0")).toBeNull()
    expect(parseMultiplier("")).toBeNull()
    expect(parseMultiplier(undefined)).toBeNull()
  })

  test("5x and up count as high", () => {
    expect(MULTIPLIERS.filter(isHigh)).toEqual([5, 6, 7, 8, 9])
  })
})

test.describe("formatting", () => {
  test("uses the Polish comma and the multiplication sign", () => {
    expect(formatMultiplier(0.5, "pl")).toBe("0,5×")
    expect(formatMultiplier(3, "pl")).toBe("3×")
  })

  test("uses the English point in English", () => {
    expect(formatMultiplier(0.5, "en")).toBe("0.5×")
  })

  test("writes the equation with the rounded result", () => {
    expect(equation(7, 0.5, "pl")).toEqual({ expression: "7 × 0,5 = 3,5", result: "+4", roundedUp: true })
    expect(equation(3, 0.5, "pl")).toEqual({ expression: "3 × 0,5 = 1,5", result: "+2", roundedUp: true })
    expect(equation(7, 9, "pl")).toEqual({ expression: "7 × 9 = 63", result: "+63", roundedUp: false })
  })
})
