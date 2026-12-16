import { application } from "@controllers/application"
import { Controller, type ActionEvent } from "@hotwired/stimulus"
import { TOAST_EVENT, type ToastDetail } from "@controllers/toast_controller"
import { andList, interpolate, locale, pluralize, type PluralForms } from "@utils/i18n"
import {
  DEFAULT_MULTIPLIER,
  type Multiplier,
  equation,
  formatMultiplier,
  formatNumber,
  isBlocked,
  isHigh,
  parseMultiplier,
  pointsFor,
} from "@utils/reward_multiplier"

interface Wording {
  cells: PluralForms
  students: PluralForms
  recipients: PluralForms
  cell_empty: string
  cell_marked: string
  cell_marked_multiplied: string
  cell_blocked: string
  locked: string
  everyone: string
  everyone_multiplied: string
  with_multiplier: string
  blocked: string
  rounded_up_note: string
  hint_default: string
  hint_active: string
  hint_rounding: string
  hint_rounding_blocked: string
  multiplier_reset: string
}

// The page reloads after an award; this is how the new page learns the multiplier was reset.
const RESET_KEY = "gh:grading:multiplier-reset"

// Every marked field carries a multiplier (docs/sheet-multipliers.md); an unmarked 1× field is the plain case.
class GradingController extends Controller<HTMLElement> {
  static targets = [
    "search", "row", "cell", "rowPending",
    "barEmpty", "barActive", "barCells", "barStudents", "barSum", "barMultiplied", "clear", "submit",
    "dialog", "reviewSum", "reviewStudents", "reviewRow", "reviewChip", "reviewRowSum",
    "reviewConfirmSum", "reviewConfirm",
    "multiplierButton", "hint", "columnButton",
  ]

  static values = {
    i18n: Object,
  }

  declare readonly searchTarget: HTMLInputElement
  declare readonly rowTargets: HTMLElement[]
  declare readonly cellTargets: HTMLElement[]
  declare readonly barEmptyTarget: HTMLElement
  declare readonly barActiveTarget: HTMLElement
  declare readonly barCellsTarget: HTMLElement
  declare readonly barStudentsTarget: HTMLElement
  declare readonly barSumTarget: HTMLElement
  declare readonly barMultipliedTarget: HTMLElement
  declare readonly hasBarMultipliedTarget: boolean
  declare readonly clearTarget: HTMLButtonElement
  declare readonly submitTarget: HTMLButtonElement
  declare readonly dialogTarget: HTMLDialogElement
  declare readonly reviewSumTarget: HTMLElement
  declare readonly reviewStudentsTarget: HTMLElement
  declare readonly reviewRowTargets: HTMLElement[]
  declare readonly reviewChipTargets: HTMLElement[]
  declare readonly reviewConfirmSumTarget: HTMLElement
  declare readonly reviewConfirmTarget: HTMLButtonElement
  declare readonly multiplierButtonTargets: HTMLButtonElement[]
  declare readonly hintTarget: HTMLElement
  declare readonly hasHintTarget: boolean
  declare readonly columnButtonTargets: HTMLButtonElement[]
  declare readonly i18nValue: Wording

  private active: Multiplier = DEFAULT_MULTIPLIER
  private notice: string | null = null

  connect() {
    this.clearTarget.hidden = false
    this.announceReset()
    this.refresh()
  }

  toggle(event: Event) {
    const box = event.target as HTMLInputElement
    const cell = box.closest<HTMLElement>("[data-grading-target='cell']")

    if (!cell) return

    this.notice = null

    if (box.checked) {
      if (isBlocked(rewardOf(cell), this.active)) {
        this.refuse(cell, false)
        return
      }

      this.mark(cell, true, this.active)
    } else if (multiplierOf(cell) === this.active) {
      this.mark(cell, false)
    } else if (isBlocked(rewardOf(cell), this.active)) {
      this.refuse(cell, true)
      return
    } else {
      this.mark(cell, true, this.active)
    }

    this.refresh()
  }

  toggleColumn(event: ActionEvent) {
    const column = Number(event.params.column)
    const reward = Number((event.currentTarget as HTMLElement).dataset.ghReward)
    const cells = this.visibleCells.filter((cell) => this.columnOf(cell) === column)

    if (isBlocked(reward, this.active)) {
      this.say(this.blockedReason(reward))
      return
    }

    this.notice = null

    const undo = cells.length > 0 && cells.every((cell) => boxIn(cell)?.checked && multiplierOf(cell) === this.active)

    cells.forEach((cell) => this.mark(cell, !undo, this.active))

    this.refresh()
  }

  clear() {
    this.cellTargets.forEach((cell) => {
      if (boxIn(cell)?.checked) this.mark(cell, false)
    })

    this.notice = null
    this.active = DEFAULT_MULTIPLIER
    this.refresh()
  }

  setMultiplier(event: ActionEvent) {
    const value = parseMultiplier(event.params.value)

    if (value !== null) this.select(value)
  }

  hotkey(event: KeyboardEvent) {
    if (event.defaultPrevented || event.repeat) return
    if (event.ctrlKey || event.metaKey || event.altKey) return
    if (!/^[0-9]$/.test(event.key)) return
    if (document.querySelector("dialog[open]")) return

    const target = event.target as Element | null

    if (target?.closest("input:not([type=checkbox]):not([type=radio]), textarea, select, [contenteditable]")) return

    this.select(parseMultiplier(event.key === "0" ? 0.5 : event.key) ?? DEFAULT_MULTIPLIER)
  }

  filter() {
    const query = fold(this.searchTarget.value.trim())

    this.rowTargets.forEach((row) => {
      row.hidden = !fold(row.dataset.ghName ?? "").includes(query)
    })

    this.refresh()
  }

  locked() {
    this.toast(this.i18nValue.locked, "fa-lock")
  }

  review(event: Event) {
    const marked = this.markedCells

    if (marked.length === 0) return

    event.preventDefault()
    this.paintReview(marked)
    this.dialogTarget.showModal()
  }

  closeReview() {
    this.dialogTarget.close()
  }

  closeOnBackdrop(event: MouseEvent) {
    if (event.target !== event.currentTarget) return

    this.dialogTarget.close()
  }

  submit(event: SubmitEvent) {
    this.syncFormFields(event.currentTarget as HTMLFormElement)
    this.rememberReset()
  }

  private select(value: Multiplier) {
    this.notice = null
    this.active = value
    this.refresh()
  }

  private say(message: string) {
    this.notice = message
    this.paintHint()
  }

  // A click that cannot be honoured: put the box back and say why, because touch has no tooltip.
  private refuse(cell: HTMLElement, wasMarked: boolean) {
    const box = boxIn(cell)

    if (box) box.checked = wasMarked

    this.paintCell(cell)
    this.say(this.blockedReason(rewardOf(cell)))
  }

  private mark(cell: HTMLElement, on: boolean, multiplier: Multiplier = DEFAULT_MULTIPLIER) {
    const box = boxIn(cell)

    if (!box) return

    box.checked = on

    if (on && multiplier !== DEFAULT_MULTIPLIER) {
      cell.dataset.gradingMultiplier = String(multiplier)
    } else {
      delete cell.dataset.gradingMultiplier
    }

    this.paintCell(cell)
  }

  private refresh() {
    this.cellTargets.forEach((cell) => this.paintCell(cell))
    this.paintRowTotals()
    this.paintBar()
    this.paintMultiplier()
  }

  private paintCell(cell: HTMLElement) {
    const box = boxIn(cell)

    if (!box) return

    const reward = rewardOf(cell)
    const own = multiplierOf(cell)
    const blocked = !box.checked && isBlocked(reward, this.active)
    const shown = box.checked ? own : this.active

    cell.classList.toggle("gh-grading-cell--blocked", blocked)

    if (blocked) {
      box.setAttribute("aria-disabled", "true")
    } else {
      box.removeAttribute("aria-disabled")
    }

    const badge = cell.querySelector<HTMLElement>(".gh-grading-cell-mult")

    if (badge) {
      badge.hidden = !box.checked || own === DEFAULT_MULTIPLIER
      badge.textContent = `×${formatNumber(own, locale())}`
    }

    const preview = cell.querySelector<HTMLElement>(".gh-grading-cell-preview")

    if (preview) {
      const showPreview = !box.checked && !blocked && this.active !== DEFAULT_MULTIPLIER

      preview.textContent = showPreview ? `+${pointsFor(reward, this.active)}` : ""
    }

    if (blocked) {
      cell.title = this.blockedReason(reward)
    } else if (shown !== DEFAULT_MULTIPLIER) {
      cell.title = this.equationTitle(reward, shown)
    } else {
      cell.removeAttribute("title")
    }

    this.relabel(box)
  }

  private paintRowTotals() {
    this.rowTargets.forEach((row) => {
      const pending = this.cellsIn(row)
        .filter((cell) => boxIn(cell)?.checked)
        .reduce((total, cell) => total + pointsOf(cell), 0)

      const slot = row.querySelector<HTMLElement>("[data-grading-target='rowPending']")

      if (!slot) return

      slot.hidden = pending === 0
      slot.textContent = `+${pending}`
    })
  }

  private paintBar() {
    const marked = this.markedCells
    const count = marked.length

    this.barEmptyTarget.hidden = count > 0
    this.barActiveTarget.hidden = count === 0
    this.submitTarget.disabled = count === 0

    if (count === 0) return

    const students = new Set(marked.map((cell) => this.studentOf(cell))).size
    const sum = marked.reduce((total, cell) => total + pointsOf(cell), 0)

    this.barCellsTarget.textContent = pluralize(this.i18nValue.cells, count)
    this.barStudentsTarget.textContent = pluralize(this.i18nValue.students, students)
    this.barSumTarget.textContent = `+${sum}`

    if (this.hasBarMultipliedTarget) {
      const multiplied = marked.filter((cell) => multiplierOf(cell) !== DEFAULT_MULTIPLIER).length

      this.barMultipliedTarget.hidden = multiplied === 0
      this.barMultipliedTarget.textContent = interpolate(this.i18nValue.with_multiplier, { count: multiplied })
    }
  }

  private paintMultiplier() {
    this.multiplierButtonTargets.forEach((button) => {
      const value = Number(button.dataset.ghMultiplier)

      button.setAttribute("aria-pressed", String(value === this.active))
      button.classList.toggle("gh-multiplier-btn--accent", value === this.active && value !== DEFAULT_MULTIPLIER)
    })

    this.columnButtonTargets.forEach((button) => {
      const reward = Number(button.dataset.ghReward)
      const blocked = isBlocked(reward, this.active)
      const label = button.querySelector<HTMLElement>("[data-grading-target='columnLabel']")

      button.dataset.ghTitle ??= button.title
      button.title = blocked ? this.blockedReason(reward) : button.dataset.ghTitle
      button.classList.toggle("gh-grading-column-select-all--blocked", blocked)

      if (blocked) {
        button.setAttribute("aria-disabled", "true")
      } else {
        button.removeAttribute("aria-disabled")
      }

      if (label) {
        label.textContent = this.active === DEFAULT_MULTIPLIER ?
          this.i18nValue.everyone :
          interpolate(this.i18nValue.everyone_multiplied, { multiplier: formatNumber(this.active, locale()) })
      }
    })

    this.paintHint()
  }

  private paintHint() {
    if (!this.hasHintTarget) return

    const wording = this.i18nValue
    const multiplier = formatMultiplier(this.active, locale())
    let text: string

    if (this.notice) {
      text = this.notice
    } else if (this.active === DEFAULT_MULTIPLIER) {
      text = interpolate(wording.hint_default, { multiplier, half: formatMultiplier(0.5, locale()) })
    } else {
      text = interpolate(wording.hint_active, { multiplier: formatNumber(this.active, locale()) })

      if (this.active < DEFAULT_MULTIPLIER) text += ` ${this.roundingNote()}`
    }

    this.hintTarget.textContent = text
    this.hintTarget.classList.toggle("gh-multiplier-hint--active", Boolean(this.notice) || this.active !== DEFAULT_MULTIPLIER)
  }

  // "Rounded up" and, when some columns cannot take the active multiplier, which ones.
  private roundingNote(): string {
    const rewards = [...new Set(this.columnButtonTargets.map((button) => Number(button.dataset.ghReward)))]
      .filter((reward) => isBlocked(reward, this.active))
      .sort((first, second) => first - second)
      .map((reward) => `+${reward}`)

    if (rewards.length === 0) return this.i18nValue.hint_rounding

    return interpolate(this.i18nValue.hint_rounding_blocked, { rewards: andList(rewards) })
  }

  private paintReview(marked: HTMLElement[]) {
    const byStudent = new Map<number, HTMLElement[]>()
    const marks = new Map<string, HTMLElement>()

    marked.forEach((cell) => {
      const student = this.studentOf(cell)

      byStudent.set(student, [...(byStudent.get(student) ?? []), cell])
      marks.set(`${student}:${this.columnOf(cell)}`, cell)
    })

    this.reviewChipTargets.forEach((chip) => {
      const cell = marks.get(`${chip.dataset.ghStudent}:${chip.dataset.ghColumn}`)

      chip.hidden = !cell

      if (cell) this.paintChip(chip, cell)
    })

    this.reviewRowTargets.forEach((row) => {
      const cells = byStudent.get(Number(row.dataset.ghStudent)) ?? []

      row.hidden = cells.length === 0

      const slot = row.querySelector<HTMLElement>("[data-grading-target='reviewRowSum']")
      if (slot) slot.textContent = `+${cells.reduce((total, cell) => total + pointsOf(cell), 0)}`
    })

    const sum = marked.reduce((total, cell) => total + pointsOf(cell), 0)
    const students = byStudent.size

    this.reviewSumTarget.textContent = String(sum)
    this.reviewStudentsTarget.textContent = pluralize(this.i18nValue.recipients, students)
    this.reviewConfirmSumTarget.textContent = String(sum)
  }

  private paintChip(chip: HTMLElement, cell: HTMLElement) {
    const multiplier = multiplierOf(cell)
    const multiplied = multiplier !== DEFAULT_MULTIPLIER
    const result = equation(rewardOf(cell), multiplier, locale())

    const expression = chip.querySelector<HTMLElement>(".gh-review-chip-eq")
    const points = chip.querySelector<HTMLElement>("b")
    const roundedUp = chip.querySelector<HTMLElement>(".gh-review-chip-up")
    const warning = chip.querySelector<HTMLElement>(".gh-review-chip-warn")

    if (expression) {
      expression.hidden = !multiplied
      expression.textContent = multiplied ? `${result.expression} →` : ""
    }

    if (points) points.textContent = result.result
    if (roundedUp) roundedUp.hidden = !(multiplied && result.roundedUp)
    if (warning) warning.hidden = !isHigh(multiplier)
  }

  private relabel(box: HTMLInputElement) {
    const cell = box.closest<HTMLElement>("[data-grading-target='cell']")
    const label = box.dataset.ghLabel ?? ""
    const wording = this.i18nValue
    let text: string

    if (box.checked) {
      const multiplier = cell ? multiplierOf(cell) : DEFAULT_MULTIPLIER

      text = multiplier === DEFAULT_MULTIPLIER ?
        interpolate(wording.cell_marked, { label }) :
        interpolate(wording.cell_marked_multiplied, { label, multiplier: formatMultiplier(multiplier, locale()) })
    } else if (cell && box.getAttribute("aria-disabled") === "true") {
      text = interpolate(wording.cell_blocked, { label, reason: this.blockedReason(rewardOf(cell)) })
    } else {
      text = interpolate(wording.cell_empty, { label })
    }

    box.setAttribute("aria-label", text)
  }

  private blockedReason(reward: number): string {
    return interpolate(this.i18nValue.blocked, {
      multiplier: formatMultiplier(this.active, locale()),
      reward,
      points: pointsFor(reward, DEFAULT_MULTIPLIER),
    })
  }

  private equationTitle(reward: number, multiplier: Multiplier): string {
    const result = equation(reward, multiplier, locale())
    const text = `${result.expression} → ${result.result}`

    return result.roundedUp ? `${text} (${this.i18nValue.rounded_up_note})` : text
  }

  private syncFormFields(form: HTMLFormElement) {
    form.querySelectorAll("input[data-gh-multiplier-field]").forEach((field) => field.remove())

    this.markedCells.forEach((cell) => {
      const multiplier = multiplierOf(cell)
      const box = boxIn(cell)

      if (multiplier === DEFAULT_MULTIPLIER || !box) return

      const field = document.createElement("input")

      field.type = "hidden"
      field.name = box.name.replace(/^completions/, "multipliers")
      field.value = String(multiplier)
      field.dataset.ghMultiplierField = ""
      form.append(field)
    })
  }

  private rememberReset() {
    if (this.active === DEFAULT_MULTIPLIER) return

    try {
      sessionStorage.setItem(RESET_KEY, "1")
    } catch {
      // Storage can be off (private mode); the multiplier still resets, only the toast is lost.
    }
  }

  private announceReset() {
    try {
      if (!sessionStorage.getItem(RESET_KEY)) return

      sessionStorage.removeItem(RESET_KEY)
    } catch {
      return
    }

    const message = interpolate(this.i18nValue.multiplier_reset, { multiplier: formatMultiplier(DEFAULT_MULTIPLIER, locale()) })

    setTimeout(() => this.toast(message, "fa-rotate-left"), 0)
  }

  private toast(message: string, icon: string) {
    const detail: ToastDetail = { message, icon }

    window.dispatchEvent(new CustomEvent(TOAST_EVENT, { detail }))
  }

  private get visibleCells(): HTMLElement[] {
    return this.cellTargets.filter((cell) => !(cell.closest("tr") as HTMLElement)?.hidden)
  }

  private get markedCells(): HTMLElement[] {
    return this.cellTargets.filter((cell) => boxIn(cell)?.checked)
  }

  private cellsIn(row: HTMLElement): HTMLElement[] {
    return Array.from(row.querySelectorAll<HTMLElement>("[data-grading-target='cell']"))
  }

  private columnOf(cell: HTMLElement): number {
    return Number(cell.dataset.gradingColumn)
  }

  private studentOf(cell: HTMLElement): number {
    return Number((cell.closest("tr") as HTMLElement)?.dataset.ghStudent)
  }
}

function boxIn(cell: HTMLElement): HTMLInputElement | null {
  return cell.querySelector<HTMLInputElement>("input[type=checkbox]")
}

function rewardOf(cell: HTMLElement): number {
  const parsed = Number.parseInt(cell.dataset.gradingReward ?? "", 10)

  return Number.isFinite(parsed) ? parsed : 0
}

// The multiplier a marked field was marked with; no attribute means 1×.
function multiplierOf(cell: HTMLElement): Multiplier {
  return parseMultiplier(cell.dataset.gradingMultiplier) ?? DEFAULT_MULTIPLIER
}

function pointsOf(cell: HTMLElement): number {
  return pointsFor(rewardOf(cell), multiplierOf(cell))
}

function fold(text: string): string {
  return text
    .toLowerCase()
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .replace(/ł/g, "l")
}

application.register("grading", GradingController)
