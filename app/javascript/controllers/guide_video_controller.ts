import { application } from "@controllers/application"
import { Controller } from "@hotwired/stimulus"

// Embedded guide videos sit in <details>. The player loads only when one is
// opened, so a page with a dozen videos makes no requests to YouTube until
// asked; closing it drops the player, which also stops the sound.
class GuideVideoController extends Controller<HTMLDetailsElement> {
  static targets = ["frame"]
  static values = { src: String }

  declare readonly frameTarget: HTMLIFrameElement
  declare readonly srcValue: string

  toggle() {
    if (this.element.open) {
      this.frameTarget.src = this.srcValue
    } else {
      this.frameTarget.removeAttribute("src")
    }
  }
}

application.register("guide-video", GuideVideoController)
