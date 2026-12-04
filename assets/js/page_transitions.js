// On phones, page changes animate like a native app (app.css). Link and server
// navigations animate, as do controls that name their own transition. Browser
// back and forward swap instantly, as does every other diff.
let pending = null

// A control can name its transition where the routes can't tell, such as the
// week arrows (patches) and the Plan/Shop steps (events). Captured ahead of
// LiveView's click handler, which sends the click on.
let clicked = null

const pathOf = (href) => new URL(href, location.href).pathname.replace(/\/$/, "")

const isInside = (path, ancestor) => path.startsWith(`${ancestor}/`)

// The nav bar's sections ("" is the week).
const tabs = ["", "/meals", "/list-rules", "/settings"]

// As on iOS: switching section is like changing tabs, which swaps instantly;
// opening something pushes, and going up to a page above pops.
export function transitionBetween(from, to) {
  if (from === to) return null
  if (tabs.includes(from) && tabs.includes(to)) return null
  if (isInside(to, from)) return "push"
  if (isInside(from, to)) return "pop"
  if (tabs.includes(to)) return null
  return "push"
}

window.addEventListener("phx:page-loading-start", ({detail}) => {
  // location still holds the page being left.
  if (detail.kind === "redirect") {
    pending = clicked ?? transitionBetween(pathOf(location.href), pathOf(detail.to))
  } else if (detail.kind === "patch") {
    pending = clicked
  }
  clicked = null
})
window.addEventListener("phx:page-loading-stop", () => (pending = null))

// LiveView applies updates in the order they arrive. A view transition delays
// its update by a frame, so any update that arrives meanwhile waits behind it.
// Applied early, LiveView (1.2.x) stamps it with the old joinCount and discards
// it as belonging to the page being left. To check whether this is still
// needed, remove it and look for "discarded diff from previous join" with
// liveSocket.enableDebug() on.
let heldPatches = null

// A meal chosen in the picker flies from the sheet into its day's row. Set on
// the click; the diff that answers it is the next document patch.
let flight = null

document.addEventListener(
  "click",
  (event) => {
    const button = event.target.closest?.("[data-fly-to]")
    flight = button && {from: button.querySelector("[data-fly-title]"), to: button.dataset.flyTo}
    clicked = event.target.closest?.("[data-transition]")?.dataset.transition ?? null
  },
  true,
)

// LiveView swaps in the new page inside `start`, so the view transition
// captures the old page, runs `start` and animates to the result.
export function onDocumentPatch(start) {
  if (heldPatches) return heldPatches.push(start)

  // An event's reply (a step) is the next patch; a navigation took its click above.
  const kind = pending ?? clicked
  const meal = flight
  pending = null
  clicked = null
  flight = null

  // Only phone-sized screens animate, as a native app would. On wider screens a
  // page-wide slide crosses too much ground, and pages swap straight away as on
  // most web apps. Same breakpoint as Eden's photo morph (Tailwind's md).
  if (!document.startViewTransition || !matchMedia("(width < 48rem)").matches) return start()

  if (meal?.from?.isConnected && !matchMedia("(prefers-reduced-motion: reduce)").matches) {
    return flyMeal(start, meal)
  }

  // An open modal would be snapshotted mid-page, so its links swap instantly.
  if (!kind || document.querySelector(".modal-open")) return start()

  // After a navigation LiveView scrolls the new page to the top a frame after
  // the swap, by which time the transition has captured it: a scrolled page
  // would slide in at the old scroll, then jump. Patches and steps keep it.
  const navigated = kind === "push" || kind === "pop"
  transition(kind, start, () => navigated && window.scrollTo(0, 0))
}

// The sheet slides away in the live page (daisyUI's modal) while the meal's
// title, in its own snapshot, flies to the row. Only one element may carry a
// name at a time, so it moves from the sheet to the row once the patch is in.
function flyMeal(start, {from, to}) {
  let target = null
  from.style.viewTransitionName = "flying-meal"
  transition("fly", start, () => {
    from.style.viewTransitionName = ""
    // The picker stays in the page as it slides away; don't show the title twice.
    from.style.visibility = "hidden"
    target = visible(document.querySelector(`#pick-${to} [data-fly-title]`))
    if (target) target.style.viewTransitionName = "flying-meal"
  }).finished.finally(() => {
    from.style.visibility = ""
    if (target) target.style.viewTransitionName = ""
  })
}

// A row pushed below the fold or under the sticky bar (choosing tonight's dinner
// adds the Tonight card above it) would take the title out of sight, so it just
// fades. A closing daisyUI modal lets the point through.
function visible(el) {
  if (!el) return null
  const {left, top, width, height} = el.getBoundingClientRect()
  return el.contains(document.elementFromPoint(left + width / 2, top + height / 2)) ? el : null
}

function transition(kind, start, afterStart = () => {}) {
  const root = document.documentElement
  root.dataset.pageTransition = kind
  heldPatches = []
  const vt = document.startViewTransition(() => {
    try {
      start()
    } finally {
      const held = heldPatches
      heldPatches = null
      held.forEach((patch) => patch())
    }
    afterStart()
  })
  vt.finished.finally(() => delete root.dataset.pageTransition)
  return vt
}
