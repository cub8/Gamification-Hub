import { application } from "@controllers/application"
import { Controller } from "@hotwired/stimulus"

class MaterialFormController extends Controller<HTMLElement> {
  static targets = ["input", "error", "message", "submit"]
  static values = { max: Number, message: String }

  declare readonly inputTarget: HTMLInputElement
  declare readonly errorTarget: HTMLElement
  declare readonly messageTarget: HTMLElement
  declare readonly submitTarget: HTMLButtonElement
  declare readonly maxValue: number
  declare readonly messageValue: string

  check() {
    const file = this.inputTarget.files?.[0]
    const tooBig = Boolean(file) && file!.size > this.maxValue

    this.messageTarget.textContent = tooBig ? this.messageValue : ""
    this.errorTarget.hidden = !tooBig
    this.submitTarget.disabled = tooBig
  }
}

application.register("material-form", MaterialFormController)
