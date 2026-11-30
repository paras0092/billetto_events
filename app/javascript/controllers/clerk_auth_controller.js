import { Controller } from "@hotwired/stimulus"

const RELOAD_FLAG = "clerk-auth:reloaded"

export default class extends Controller {
  static values = { signedIn: Boolean }
  static targets = [ "userButton" ]

  async connect() {
    const clerk = await this.waitForClerk()
    if (!clerk) return

    if (!clerk.loaded) {
      const ClerkUI = window.__internal_ClerkUICtor
      await clerk.load({ afterSignOutUrl: "/", ...(ClerkUI ? { ui: { ClerkUI } } : {}) })
    }

    if (!this.syncWithServer(clerk)) return
    if (this.hasUserButtonTarget) clerk.mountUserButton(this.userButtonTarget)
  }

  disconnect() {
    if (this.hasUserButtonTarget && window.Clerk?.loaded) {
      window.Clerk.unmountUserButton(this.userButtonTarget)
    }
  }

  signIn() {
    window.Clerk?.openSignIn({ forceRedirectUrl: window.location.href })
  }

  signUp() {
    window.Clerk?.openSignUp({ forceRedirectUrl: window.location.href })
  }

  syncWithServer(clerk) {
    if (Boolean(clerk.user) === this.signedInValue) {
      sessionStorage.removeItem(RELOAD_FLAG)
      return true
    }

    if (sessionStorage.getItem(RELOAD_FLAG)) {
      console.warn("Clerk and the server disagree about the session; not reloading again.")
      return true
    }

    sessionStorage.setItem(RELOAD_FLAG, "1")
    window.location.reload()
    return false
  }

  waitForClerk() {
    if (window.Clerk) return Promise.resolve(window.Clerk)

    const script = document.querySelector("script[data-clerk-publishable-key]")
    if (!script) return Promise.resolve(null)

    return new Promise((resolve) => {
      script.addEventListener("load", () => resolve(window.Clerk), { once: true })
      script.addEventListener("error", () => resolve(null), { once: true })
    })
  }
}