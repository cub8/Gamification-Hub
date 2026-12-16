import { expect, test } from "@e2e/support/on-rails"

test("a teacher adds a file to the group, a student downloads it, the teacher removes it", async({ page, scenario, signIn }) => {
  const { group, student, teacher } = scenario
  await signIn(teacher)
  await page.goto(`/story_groups/${group.id}`)

  const panel = page.getByRole("region", { name: "Materiały" })
  await expect(panel.getByText("Nie ma tu jeszcze żadnych plików")).toBeVisible()

  await panel.getByRole("link", { name: "Dodaj plik" }).click()
  const dialog = page.getByRole("dialog")
  await dialog.locator("input[type=file]").setInputFiles("e2e/fixtures/instrukcja.pdf")
  await dialog.getByRole("button", { name: "Dodaj plik" }).click()

  await expect(page.getByText("Dodano plik „instrukcja.pdf”.")).toBeVisible()
  await expect(panel.locator(".gh-material-link")).toHaveText(["instrukcja.pdf"])

  await signIn(student)
  await page.goto(`/story_groups/${group.id}`)
  await expect(panel.getByRole("link", { name: "Dodaj plik" })).toHaveCount(0)

  const download = page.waitForEvent("download")
  await panel.locator(".gh-material-link").click()
  expect((await download).suggestedFilename()).toBe("instrukcja.pdf")

  await signIn(teacher)
  await page.goto(`/story_groups/${group.id}`)
  await panel.getByRole("link", { name: /Usuń plik/ }).click()
  await page.getByRole("dialog").getByRole("button", { name: "Usuń plik" }).click()

  await expect(page.getByText("Usunięto plik „instrukcja.pdf”.")).toBeVisible()
  await expect(panel.locator(".gh-material-link")).toHaveCount(0)
})

test("the group page shows the three newest files and the materials page all of them", async({ page, scenario, signIn }) => {
  const { group, teacher } = scenario
  await signIn(teacher)
  await page.goto(`/story_groups/${group.id}`)

  for (const name of ["a.txt", "b.txt", "c.txt", "d.txt"]) {
    await page.getByRole("region", { name: "Materiały" }).getByRole("link", { name: "Dodaj plik" }).click()
    const dialog = page.getByRole("dialog")
    await dialog.locator("input[type=file]").setInputFiles({ name, mimeType: "text/plain", buffer: Buffer.from("tekst") })
    await dialog.getByRole("button", { name: "Dodaj plik" }).click()
    await expect(page.getByText(`Dodano plik „${name}”.`)).toBeVisible()
  }

  const panel = page.getByRole("region", { name: "Materiały" })
  await expect(panel.locator(".gh-material-link")).toHaveText(["d.txt", "c.txt", "b.txt"])

  await panel.getByRole("link", { name: "Wszystkie materiały (4)" }).click()
  await expect(page.getByRole("heading", { name: "Materiały", level: 1 })).toBeVisible()
  await expect(page.locator(".gh-material-link")).toHaveText(["d.txt", "c.txt", "b.txt", "a.txt"])
})

test("a student sees no materials panel until a file is added", async({ page, scenario, signIn }) => {
  await signIn(scenario.student)
  await page.goto(`/story_groups/${scenario.group.id}`)

  await expect(page.getByRole("region", { name: "Materiały" })).toHaveCount(0)
})

test("a file over the size limit is refused before it is sent", async({ page, scenario, signIn }) => {
  await signIn(scenario.teacher)
  await page.goto(`/story_groups/${scenario.group.id}`)

  await page.getByRole("link", { name: "Dodaj plik" }).click()
  const dialog = page.getByRole("dialog")
  await dialog.locator("input[type=file]").setInputFiles({
    name: "duzy.pdf",
    mimeType: "application/pdf",
    buffer: Buffer.alloc(21 * 1024 * 1024),
  })

  await expect(dialog.getByRole("alert")).toContainText("Plik jest za duży")
  await expect(dialog.getByRole("button", { name: "Dodaj plik" })).toBeDisabled()
})
