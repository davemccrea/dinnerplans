// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html"
// Establish Phoenix Socket and LiveView configuration.
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import {hooks as colocatedHooks} from "phoenix-colocated/dinner_plans"
import topbar from "../vendor/topbar"
import {onDocumentPatch} from "./page_transitions"
import "./sheets"

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: {...colocatedHooks},
  dom: {onDocumentPatch},
  // Back from the background, iOS has dropped the socket; Phoenix reconnects at once, so give
  // it time before the "can't find the internet" toast, which a native app wouldn't show.
  disconnectedTimeout: 3000,
})

// iOS Safari applies :active (the press feedback in app.css) only once a touchstart listener exists.
document.addEventListener("touchstart", () => {}, {passive: true})

// As in native apps, tapping the tab you're on scrolls back to the top; at the top, it goes to
// the tab's first page. Ahead of LiveView's own link handler, on window.
document.addEventListener("click", (e) => {
  const tab = e.target.closest?.(".dock a[aria-current=page]")
  if (!tab || (scrollY === 0 && tab.href !== location.href)) return
  e.preventDefault()
  e.stopPropagation()
  scrollTo({top: 0, behavior: "smooth"})
})

// Show progress bar on live navigation and form submits
// In the theme's primary colour, read on each show so a theme switch is picked up.
const primary = () => getComputedStyle(document.documentElement).getPropertyValue("--color-primary")
// Only after 300ms, so quick loads never flash it; and not for the first connect, which happens
// behind an already-rendered page.
window.addEventListener("phx:page-loading-start", ({detail}) => {
  if (detail.kind === "initial") return
  topbar.config({barColors: {0: primary()}, shadowColor: "rgba(0, 0, 0, .3)", className: "topbar"})
  topbar.show(300)
  // The page being left dims after 200ms (app.css); the next page replaces it.
  if (detail.kind === "redirect") document.querySelector("main")?.classList.add("page-leaving")
})
window.addEventListener("phx:page-loading-stop", _info => {
  topbar.hide()
  document.querySelector("main")?.classList.remove("page-leaving")
})

// LiveView never overwrites a focused input, so the server asks for a form to be cleared.
window.addEventListener("phx:reset-form", ({detail}) => document.getElementById(detail.id)?.reset())

// An on-screen keyboard shrinks only the visual viewport, so bottom sheets (the meal picker,
// a custom ingredient's look) lift by --keyboard to stay above it.
const vv = window.visualViewport
vv?.addEventListener("resize", () => {
  if (vv.scale !== 1) return // a pinch-zoom, not a keyboard
  const keyboard = Math.max(0, window.innerHeight - vv.height - vv.offsetTop)
  document.documentElement.style.setProperty("--keyboard", `${keyboard}px`)
})

// LiveView marks a pressed button loading only in its own forms; mark it busy in plain posts
// (sign-in) too, so it shows the same spinner (app.css) and ignores a second press.
window.addEventListener("submit", ({target: form, submitter}) => {
  if (!form.hasAttribute("phx-submit")) submitter?.setAttribute("aria-busy", "true")
})
// Back restores the page as it was left, busy button and all.
window.addEventListener("pageshow", ({persisted}) => {
  if (persisted) document.querySelectorAll("[aria-busy]").forEach(el => el.removeAttribute("aria-busy"))
})

// Chrome offers to install the app at a moment of its choosing, often before any page hook
// mounts; keep the offer for the install hint (layouts.ex) instead of Chrome's own banner.
window.addEventListener("beforeinstallprompt", (e) => {
  e.preventDefault()
  window.installPrompt = e
  window.dispatchEvent(new Event("app:installable"))
})
window.addEventListener("appinstalled", () => localStorage.setItem("phx:install-hint", "done"))

// connect if there are any LiveViews on the page
liveSocket.connect()

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
if (process.env.NODE_ENV === "development") {
  window.addEventListener("phx:live_reload:attached", ({detail: reloader}) => {
    // Enable server log streaming to client.
    // Disable with reloader.disableServerLogs()
    reloader.enableServerLogs()

    // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
    //
    //   * click with "c" key pressed to open at caller location
    //   * click with "d" key pressed to open at function component definition location
    let keyDown
    window.addEventListener("keydown", e => keyDown = e.key)
    window.addEventListener("keyup", _e => keyDown = null)
    window.addEventListener("click", e => {
      if(keyDown === "c"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtCaller(e.target)
      } else if(keyDown === "d"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtDef(e.target)
      }
    }, true)

    window.liveReloader = reloader
  })
}

