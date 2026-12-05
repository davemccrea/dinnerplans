// On phones daisyUI's modal-bottom is a sheet; drag it down to close it, as a native sheet.
// Closing clicks its backdrop, so each sheet closes its own way. A drag that starts in content
// scrolled away from its top scrolls that content instead.
const phone = matchMedia("(width < 40rem)")
let drag = null

const scrolled = (el, box) => {
  for (; el && el !== box.parentElement; el = el.parentElement) if (el.scrollTop > 0) return true
  return false
}

document.addEventListener("touchstart", (e) => {
  const box = phone.matches && e.touches.length === 1 && e.target.closest?.(".modal-bottom.modal-open > .modal-box")
  drag = box ? {box, target: e.target, y0: e.touches[0].clientY, t0: e.timeStamp, dy: 0, active: false} : null
}, {passive: true})

document.addEventListener("touchmove", (e) => {
  if (!drag) return
  const dy = e.touches[0].clientY - drag.y0
  if (!drag.active) {
    if (dy <= 0 || scrolled(drag.target, drag.box)) return (drag = null)
    drag.active = true
    drag.box.style.transition = "none"
  }
  e.preventDefault()
  drag.dy = Math.max(0, dy)
  drag.box.style.translate = `0 ${drag.dy}px`
}, {passive: false})

const release = (e) => {
  if (!drag?.active) return (drag = null)
  const {box, dy, t0} = drag
  drag = null
  const flick = dy > 30 && dy / (e.timeStamp - t0) > 0.5 // px per ms
  // daisyUI's own translate transition takes it the rest of the way, down or back.
  box.style.transition = ""
  if (e.type === "touchend" && (flick || dy > box.offsetHeight / 3)) {
    box.style.translate = "0 100%"
    box.closest(".modal").querySelector(":scope > .modal-backdrop")?.click()
    // Closed, daisyUI holds it at 0 100% itself.
    setTimeout(() => (box.style.translate = ""), 400)
  } else {
    box.style.translate = ""
  }
}
document.addEventListener("touchend", release)
document.addEventListener("touchcancel", release)
