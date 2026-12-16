import { type Page } from "@playwright/test"
import { expect, test } from "@e2e/support/on-rails"
import { MULTIPLIERS } from "@utils/reward_multiplier"

const ROUND = "Poprawne rozwiązanie zadania" // +3
const BIG = "Zgłoszenie się do zadania" // +7
const ONE = "Obecność" // +1, 0.5x is blocked here

test.use({ viewport: { width: 1440, height: 1100 } })

const cell = (page: Page, student: string, category: string) => page.getByRole("cell", { name: new RegExp(`^${student}, ${category}: `) })
const box = (page: Page, student: string, category: string) => cell(page, student, category).getByRole("checkbox")
const field = (page: Page, student: string, category: string) => cell(page, student, category).locator("label")
const column = (page: Page, category: string) => page.getByRole("columnheader", { name: new RegExp(`^${category}`) })
const everyone = (page: Page, category: string) => column(page, category).getByRole("button", { name: /^Wszyscy/ })
const multiplier = (page: Page, name: string) => page.getByRole("group", { name: "Mnożnik nowych zaznaczeń" }).getByRole("button", { name, exact: true })
const hint = (page: Page) => page.locator(".gh-multiplier-hint")
const bar = (page: Page) => page.locator(".gh-action-bar-text > span:not([hidden])")
const rowTotal = (page: Page, student: string) => page.getByRole("row").filter({ hasText: student }).locator(".gh-grading-td-total")
const review = (page: Page) => page.getByRole("button", { name: "Przejrzyj i przyznaj" })

async function mark(page: Page, student: string, category: string) {
  await box(page, student, category).click({ force: true })
}

test.beforeEach(async({ page, rails, scenario, signIn }) => {
  await signIn(scenario.teacher)
  await page.goto(`/story_groups/${scenario.group.id}/activity_groups`)
  await page.getByRole("region", { name: "Zajęcia", exact: true }).getByRole("link", { name: "Utwórz arkusz" }).click()
  await page.getByRole("dialog").getByRole("button", { name: "Utwórz arkusz" }).click()
  await expect(page.getByText("Utworzono: Zajęcia 1.")).toBeVisible()
  await rails.command("set_category_reward", { description: ROUND, reward: 3 })
  await rails.command("set_category_reward", { description: BIG, reward: 7 })
  await page.getByRole("main").getByRole("listitem").filter({ hasText: "Zajęcia 1" })
    .getByRole("link", { name: "Oceń" })
    .click()
  await expect(page.getByRole("heading", { name: "Zajęcia 1", level: 1 })).toBeVisible()
})

test.describe("the multiplier bar", () => {
  test("offers 0,5× to 9×, with 1× active and a neutral hint", async({ page }) => {
    const labels = MULTIPLIERS.map((value) => `${String(value).replace(".", ",")}×`)

    await expect(page.getByRole("group", { name: "Mnożnik nowych zaznaczeń" }).getByRole("button")).toHaveText(labels)
    await expect(multiplier(page, "1×")).toHaveAttribute("aria-pressed", "true")
    await expect(page.locator(".gh-multiplier-btn[aria-pressed=true]")).toHaveCount(1)
    await expect(hint(page)).toHaveText("Mnożnik 1×. Klawisze 1–9 ustawiają mnożnik, 0 ustawia 0,5×.")
    await expect(hint(page)).not.toHaveClass(/gh-multiplier-hint--active/)
    await expect(everyone(page, ONE)).toHaveText("Wszyscy")
  })

  test("1× works exactly as before", async({ page }) => {
    await mark(page, "Jan Nowak", ONE)

    await expect(bar(page)).toContainText("Zaznaczone teraz: 1 pole u 1 studenta, razem +1")
    await expect(page.locator(".gh-action-bar-multiplied")).toBeHidden()
    await expect(rowTotal(page, "Jan Nowak")).toContainText("+1")
    await expect(cell(page, "Jan Nowak", ONE).locator(".gh-grading-cell-mult")).toBeHidden()
    await expect(box(page, "Jan Nowak", ONE)).toHaveAccessibleName("Jan Nowak, Obecność: zaznaczone")
  })

  test("a changed multiplier highlights itself and explains what it covers", async({ page }) => {
    await multiplier(page, "3×").click()

    await expect(multiplier(page, "3×")).toHaveAttribute("aria-pressed", "true")
    await expect(multiplier(page, "1×")).toHaveAttribute("aria-pressed", "false")
    await expect(multiplier(page, "3×")).toHaveClass(/gh-multiplier-btn--accent/)
    await expect(hint(page)).toHaveText(
      "Aktywne ×3: dotyczy nowych zaznaczeń i przycisków „Wszyscy”. Pola już zaznaczone zostają bez zmian.",
    )
    await expect(hint(page)).toHaveClass(/gh-multiplier-hint--active/)
    await expect(everyone(page, ONE)).toHaveText("Wszyscy ×3")
  })

  test("0,5× adds the rounding rule and names the locked rewards", async({ page }) => {
    await multiplier(page, "0,5×").click()

    await expect(hint(page)).toContainText("Aktywne ×0,5:")
    await expect(hint(page)).toContainText("Wynik jest zaokrąglany w górę, a pola z nagrodą +1 są zablokowane.")
  })
})

test.describe("marking with a multiplier", () => {
  test("a new mark takes the active multiplier into the sums and the badge", async({ page }) => {
    await multiplier(page, "3×").click()
    await mark(page, "Jan Nowak", BIG)

    await expect(cell(page, "Jan Nowak", BIG).locator(".gh-grading-cell-mult")).toHaveText("×3")
    await expect(box(page, "Jan Nowak", BIG)).toHaveAccessibleName("Jan Nowak, Zgłoszenie się do zadania: zaznaczone, mnożnik 3×")
    await expect(rowTotal(page, "Jan Nowak")).toContainText("+21")
    await expect(bar(page)).toContainText(/Zaznaczone teraz: 1 pole\s+u 1 studenta, razem\s+\+21[\s\S]*· 1 z mnożnikiem/)
  })

  test("changing the multiplier leaves marked fields alone", async({ page }) => {
    await multiplier(page, "3×").click()
    await mark(page, "Jan Nowak", BIG)
    await multiplier(page, "2×").click()

    await expect(cell(page, "Jan Nowak", BIG).locator(".gh-grading-cell-mult")).toHaveText("×3")
    await expect(rowTotal(page, "Jan Nowak")).toContainText("+21")
  })

  test("clicking a marked field with the same multiplier unmarks it, another one swaps", async({ page }) => {
    await multiplier(page, "3×").click()
    await mark(page, "Jan Nowak", BIG)
    await mark(page, "Jan Nowak", BIG)

    await expect(box(page, "Jan Nowak", BIG)).not.toBeChecked()
    await expect(bar(page)).toContainText("Nic nie jest zaznaczone.")

    await mark(page, "Jan Nowak", BIG)
    await multiplier(page, "2×").click()
    await mark(page, "Jan Nowak", BIG)

    await expect(box(page, "Jan Nowak", BIG)).toBeChecked()
    await expect(cell(page, "Jan Nowak", BIG).locator(".gh-grading-cell-mult")).toHaveText("×2")
    await expect(rowTotal(page, "Jan Nowak")).toContainText("+14")

    await multiplier(page, "1×").click()
    await mark(page, "Jan Nowak", BIG)

    await expect(box(page, "Jan Nowak", BIG)).toBeChecked()
    await expect(cell(page, "Jan Nowak", BIG).locator(".gh-grading-cell-mult")).toBeHidden()
    await expect(rowTotal(page, "Jan Nowak")).toContainText("+7")
  })

  test("0,5× rounds up", async({ page }) => {
    await multiplier(page, "0,5×").click()
    await mark(page, "Jan Nowak", ROUND)

    await expect(cell(page, "Jan Nowak", ROUND).locator(".gh-grading-cell-mult")).toHaveText("×0,5")
    await expect(rowTotal(page, "Jan Nowak")).toContainText("+2")
    await expect(field(page, "Jan Nowak", ROUND)).toHaveAttribute("title", "3 × 0,5 = 1,5 → +2 (zaokrąglenie w górę)")
  })

  test("an empty field previews its result and its equation on hover", async({ page }) => {
    await multiplier(page, "0,5×").click()
    await expect(field(page, "Jan Nowak", BIG)).toHaveAttribute("title", "7 × 0,5 = 3,5 → +4 (zaokrąglenie w górę)")

    await field(page, "Jan Nowak", BIG).hover()
    await expect(cell(page, "Jan Nowak", BIG).locator(".gh-grading-cell-preview")).toBeVisible()
    await expect(cell(page, "Jan Nowak", BIG).locator(".gh-grading-cell-preview")).toHaveText("+4")

    await multiplier(page, "1×").click()
    await expect(field(page, "Jan Nowak", BIG)).not.toHaveAttribute("title")
    await expect(cell(page, "Jan Nowak", BIG).locator(".gh-grading-cell-preview")).toBeHidden()
  })
})

test.describe("locked combinations", () => {
  test.beforeEach(async({ page }) => {
    await multiplier(page, "0,5×").click()
  })

  test("0,5× locks the +1 column and leaves the others", async({ page }) => {
    const reason = "Mnożnik 0,5× nic nie zmienia przy nagrodzie +1, wynik nadal wynosi +1."

    await expect(box(page, "Jan Nowak", ONE)).toHaveAttribute("aria-disabled", "true")
    await expect(box(page, "Jan Nowak", ONE)).toHaveAccessibleName(`Jan Nowak, Obecność: puste, niedostępne. ${reason}`)
    await expect(field(page, "Jan Nowak", ONE)).toHaveAttribute("title", reason)
    await expect(field(page, "Jan Nowak", ONE)).toHaveClass(/gh-grading-cell--blocked/)
    await expect(everyone(page, ONE)).toHaveAttribute("aria-disabled", "true")
    await expect(everyone(page, ONE)).toHaveAttribute("title", reason)
    await expect(box(page, "Jan Nowak", ROUND)).not.toHaveAttribute("aria-disabled", "true")
    await expect(everyone(page, ROUND)).not.toHaveAttribute("aria-disabled", "true")
    await expect(multiplier(page, "0,5×")).toBeEnabled()
  })

  test("clicking a locked field changes nothing and says why in the hint", async({ page }) => {
    await mark(page, "Jan Nowak", ONE)

    await expect(box(page, "Jan Nowak", ONE)).not.toBeChecked()
    await expect(bar(page)).toContainText("Nic nie jest zaznaczone.")
    await expect(hint(page)).toHaveText("Mnożnik 0,5× nic nie zmienia przy nagrodzie +1, wynik nadal wynosi +1.")

    await multiplier(page, "2×").click()
    await expect(box(page, "Jan Nowak", ONE)).not.toHaveAttribute("aria-disabled", "true")
    await expect(hint(page)).toContainText("Aktywne ×2")
  })

  test("a locked 'Wszyscy' marks nothing and says why", async({ page }) => {
    // aria-disabled, so Playwright would wait forever for it to become enabled; a teacher can still click it.
    await everyone(page, ONE).click({ force: true })

    await expect(bar(page)).toContainText("Nic nie jest zaznaczone.")
    await expect(hint(page)).toContainText("nic nie zmienia przy nagrodzie +1")
  })

  test("a field marked at 1× cannot be swapped to a locked multiplier", async({ page }) => {
    await multiplier(page, "1×").click()
    await mark(page, "Jan Nowak", ONE)
    await multiplier(page, "0,5×").click()
    await mark(page, "Jan Nowak", ONE)

    await expect(box(page, "Jan Nowak", ONE)).toBeChecked()
    await expect(rowTotal(page, "Jan Nowak")).toContainText("+1")
    await expect(hint(page)).toContainText("nic nie zmienia")
  })
})

test.describe("the 'Wszyscy' button", () => {
  test("marks every free field with the active multiplier, and a second click unmarks them", async({ page }) => {
    await multiplier(page, "3×").click()
    await everyone(page, BIG).click()

    await expect(bar(page)).toContainText(/Zaznaczone teraz: 3 pola\s+u 3 studentów, razem\s+\+63[\s\S]*· 3 z mnożnikiem/)
    await expect(page.locator(".gh-grading-cell-mult:visible")).toHaveCount(3)

    await everyone(page, BIG).click()
    await expect(bar(page)).toContainText("Nic nie jest zaznaczone.")
  })

  test("sets a mixed column to the active multiplier instead of unmarking it", async({ page }) => {
    await multiplier(page, "2×").click()
    await mark(page, "Jan Nowak", BIG)
    await multiplier(page, "3×").click()
    await everyone(page, BIG).click()

    await expect(bar(page)).toContainText("3 pola u 3 studentów, razem +63")
    await expect(cell(page, "Jan Nowak", BIG).locator(".gh-grading-cell-mult")).toHaveText("×3")
  })

  test("leaves the other columns and filtered-out students alone", async({ page }) => {
    await page.getByRole("searchbox", { name: "Szukaj studenta" }).fill("Ola")
    await multiplier(page, "2×").click()
    await everyone(page, BIG).click()

    await expect(bar(page)).toContainText("1 pole u 1 studenta, razem +14")

    await page.getByRole("searchbox", { name: "Szukaj studenta" }).fill("")
    await expect(box(page, "Jan Nowak", BIG)).not.toBeChecked()
    await expect(box(page, "Ola Zielińska", BIG)).toBeChecked()
  })
})

test.describe("keyboard", () => {
  test("digits set the multiplier and 0 sets 0,5×", async({ page }) => {
    await page.keyboard.press("4")
    await expect(multiplier(page, "4×")).toHaveAttribute("aria-pressed", "true")

    await page.keyboard.press("0")
    await expect(multiplier(page, "0,5×")).toHaveAttribute("aria-pressed", "true")

    await page.keyboard.press("9")
    await expect(multiplier(page, "9×")).toHaveAttribute("aria-pressed", "true")
  })

  test("digits typed in the student search do not touch the multiplier", async({ page }) => {
    await page.getByRole("searchbox", { name: "Szukaj studenta" }).click()
    await page.keyboard.type("7")

    await expect(multiplier(page, "1×")).toHaveAttribute("aria-pressed", "true")
  })

  test("digits are left alone with a modifier and while a dialog is open", async({ page }) => {
    await page.keyboard.press("Control+5")
    await expect(multiplier(page, "1×")).toHaveAttribute("aria-pressed", "true")

    await mark(page, "Jan Nowak", ONE)
    await review(page).click()
    await page.keyboard.press("6")
    await page.getByRole("dialog").getByRole("button", { name: "Wróć do edycji" }).click()

    await expect(multiplier(page, "1×")).toHaveAttribute("aria-pressed", "true")
  })

  test("the multiplier buttons have a visible focus ring and can be pressed with the keyboard", async({ page }) => {
    await multiplier(page, "1×").focus()
    await page.keyboard.press("Tab")
    await expect(multiplier(page, "2×")).toBeFocused()
    await expect(multiplier(page, "2×")).toHaveCSS("outline-style", "solid")

    await page.keyboard.press("Enter")
    await expect(multiplier(page, "2×")).toHaveAttribute("aria-pressed", "true")
  })
})

test.describe("reset", () => {
  test("'Wyczyść zaznaczenia' brings the multiplier back to 1×", async({ page }) => {
    await multiplier(page, "3×").click()
    await mark(page, "Jan Nowak", BIG)
    await page.getByRole("button", { name: "Wyczyść zaznaczenia" }).click()

    await expect(multiplier(page, "1×")).toHaveAttribute("aria-pressed", "true")
    await expect(bar(page)).toContainText("Nic nie jest zaznaczone.")
    await expect(cell(page, "Jan Nowak", BIG).locator(".gh-grading-cell-mult")).toBeHidden()
  })
})

test.describe("the review", () => {
  test("lists every item with its equation, flags rounding and high multipliers", async({ page }) => {
    await multiplier(page, "0,5×").click()
    await mark(page, "Jan Nowak", ROUND)
    await multiplier(page, "5×").click()
    await mark(page, "Ola Zielińska", BIG)
    await multiplier(page, "1×").click()
    await mark(page, "Piotr Wiśniewski", ONE)
    await review(page).click()

    const dialog = page.getByRole("dialog", { name: /Przyznajesz 38 Złote monety/ })
    const jan = dialog.getByRole("listitem").filter({ hasText: "Jan Nowak" })
    const ola = dialog.getByRole("listitem").filter({ hasText: "Ola Zielińska" })
    const piotr = dialog.getByRole("listitem").filter({ hasText: "Piotr Wiśniewski" })

    await expect(jan).toContainText("3 × 0,5 = 1,5 → +2")
    await expect(jan).toContainText("w górę")
    await expect(jan.getByRole("img", { name: "Wysoki mnożnik, sprawdź jeszcze raz" })).toBeHidden()
    await expect(ola).toContainText("7 × 5 = 35 → +35")
    await expect(ola).not.toContainText("w górę", { useInnerText: true })
    await expect(ola.getByRole("img", { name: "Wysoki mnożnik, sprawdź jeszcze raz" })).toBeVisible()
    await expect(ola.getByRole("img", { name: "Wysoki mnożnik, sprawdź jeszcze raz" }))
      .toHaveAttribute("title", "Wysoki mnożnik, sprawdź jeszcze raz")
    await expect(piotr).not.toContainText("×", { useInnerText: true })
    await expect(dialog.getByRole("alert").first()).toContainText("Po zatwierdzeniu nie da się tego cofnąć.")
  })

  test("awards a 3× field and shows it locked with ×3 and the paid total", async({ page }) => {
    await multiplier(page, "3×").click()
    await mark(page, "Jan Nowak", BIG)
    await review(page).click()

    const dialog = page.getByRole("dialog", { name: /Przyznajesz 21/ })

    await expect(dialog.getByText("Serwer nie zapisuje jeszcze mnożników")).toBeHidden()
    await dialog.getByRole("button", { name: /^Przyznaj 21/ }).click()

    await expect(page.getByText("Przyznano 21 Złote monety 1 studentowi.")).toBeVisible()
    await expect(page.getByText("1 pole z mnożnikiem.")).toBeVisible()
    await expect(page.getByRole("cell", { name: new RegExp(`^Jan Nowak, ${BIG}: przyznane, mnożnik 3×`) })).toBeVisible()
    await expect(cell(page, "Jan Nowak", BIG).locator(".gh-grading-cell-mult")).toHaveText("×3")
    await expect(rowTotal(page, "Jan Nowak")).toContainText("21")
  })

  test("sends multipliers only for fields other than 1×, then announces the reset", async({ page }) => {
    const bodies: string[] = []
    page.on("request", (request) => {
      if (request.method() === "POST" || request.method() === "PATCH") bodies.push(request.postData() ?? "")
    })

    await mark(page, "Jan Nowak", ONE)
    await multiplier(page, "3×").click()
    await mark(page, "Jan Nowak", BIG)
    await review(page).click()
    await page.getByRole("dialog").getByRole("button", { name: /^Przyznaj 22/ }).click()

    await expect(page.getByText("Przyznano 22 Złote monety 1 studentowi.")).toBeVisible()
    await expect(page.getByText("Mnożnik wrócił do 1×.")).toBeVisible()
    await expect(multiplier(page, "1×")).toHaveAttribute("aria-pressed", "true")

    const sent = decodeURIComponent(bodies.join("\n"))
    expect(sent.match(/multipliers\[/g)).toHaveLength(1)
    expect(sent).toMatch(/multipliers\[\d+\]\[\d+\]=3/)
  })

  test("awards a half multiplier rounded up", async({ page }) => {
    await multiplier(page, "0,5×").click()
    await mark(page, "Jan Nowak", ROUND)
    await review(page).click()
    await page.getByRole("dialog").getByRole("button", { name: /^Przyznaj 2/ }).click()

    await expect(page.getByText("Przyznano 2 Złote monety 1 studentowi.")).toBeVisible()
    await expect(rowTotal(page, "Jan Nowak")).toContainText("2")
  })
})

test.describe("what is already awarded", () => {
  test("stays locked and unchanged under any multiplier", async({ page }) => {
    await mark(page, "Jan Nowak", ONE)
    await review(page).click()
    await page.getByRole("dialog").getByRole("button", { name: /^Przyznaj 1/ }).click()
    await expect(page.getByText("Przyznano 1 Złote monety 1 studentowi.")).toBeVisible()

    await multiplier(page, "3×").click()
    const awarded = cell(page, "Jan Nowak", ONE).getByRole("img", { name: "Jan Nowak, Obecność: przyznane" })

    await expect(awarded).toBeVisible()
    await expect(awarded.locator(".gh-grading-cell-mult")).toHaveCount(0)
    await expect(everyone(page, ONE)).toHaveText("Wszyscy ×3")
    await everyone(page, ONE).click()

    await expect(bar(page)).toContainText("2 pola u 2 studentów, razem +6")
  })
})

test.describe("narrow screens", () => {
  test("the bar wraps instead of breaking the layout", async({ page }) => {
    await page.setViewportSize({ width: 760, height: 900 })

    const buttons = page.getByRole("group", { name: "Mnożnik nowych zaznaczeń" })
    const panel = page.locator(".gh-multiplier-bar")

    await expect(buttons).toBeVisible()
    const [panelBox, groupBox] = [await panel.boundingBox(), await buttons.boundingBox()]

    expect(groupBox!.x + groupBox!.width).toBeLessThanOrEqual(panelBox!.x + panelBox!.width + 1)
    await expect(page.locator("body")).toHaveJSProperty("scrollWidth", 760)
  })
})
