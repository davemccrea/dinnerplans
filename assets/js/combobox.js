// An add box's own suggestion menu (meal ingredients, regulars): the arrows move a
// highlight over its [data-suggestion] options, kept in hook.active (-1 for none).

export const options = (hook) => [...hook.el.querySelectorAll("[data-suggestion]")]

// Moves the highlight one option down or up, for ArrowDown or ArrowUp.
export function step(hook, box, key) {
  const last = options(hook).length - 1
  hook.active = Math.max(-1, Math.min(last, hook.active + (key === "ArrowDown" ? 1 : -1)))
  highlight(hook, box)
}

// Marks the highlighted option, and tells screen readers about it through the box.
export function highlight(hook, box) {
  const opts = options(hook)
  if (hook.active >= opts.length) hook.active = -1
  opts.forEach((o, i) => {
    o.classList.toggle("menu-active", i === hook.active)
    o.setAttribute("aria-selected", i === hook.active)
  })
  if (hook.active >= 0) box.setAttribute("aria-activedescendant", opts[hook.active].id)
  else box.removeAttribute("aria-activedescendant")
}
