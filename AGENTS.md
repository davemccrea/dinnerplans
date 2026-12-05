This is a web application written using the Phoenix web framework.

## Project guidelines

- Use `mix precommit` alias when you are done with all changes and fix any pending issues
- Commit directly to `main` when asked to commit; don't create a branch first
- Deploy only with `just deploy [patch|minor|major] [-y]`, run on the server (services-vm); it drafts the release notes, bumps the version, adds the notes to `CHANGELOG.md`, tags, pushes, rebuilds and publishes the GitHub release. Never deploy by pulling and rebuilding on the server by hand: every deploy needs a version bump and a changelog entry
- Use the already included and available `:req` (`Req`) library for HTTP requests, **avoid** `:httpoison`, `:tesla`, and `:httpc`. Req is included by default and is the preferred HTTP client for Phoenix apps

### Phoenix v1.8 guidelines

- **Always** begin your LiveView templates with `<Layouts.app flash={@flash} ...>` which wraps all inner content
- The `MyAppWeb.Layouts` module is aliased in the `my_app_web.ex` file, so you can use it without needing to alias it again
- Anytime you run into errors with no `current_scope` assign:
  - You failed to follow the Authenticated Routes guidelines, or you failed to pass `current_scope` to `<Layouts.app>`
  - **Always** fix the `current_scope` error by moving your routes to the proper `live_session` and ensure you pass `current_scope` as needed
- Phoenix v1.8 moved the `<.flash_group>` component to the `Layouts` module. You are **forbidden** from calling `<.flash_group>` outside of the `layouts.ex` module
- Out of the box, `core_components.ex` imports an `<.icon name="hero-x-mark" class="w-5 h-5"/>` component for hero icons. **Always** use the `<.icon>` component for icons, **never** use `Heroicons` modules or similar
- **Always** use the imported `<.input>` component for form inputs from `core_components.ex` when available. `<.input>` is imported and using it will save steps and prevent errors
- If you override the default input classes (`<.input class="myclass px-2 py-1 rounded-lg">)`) class with your own values, no default classes are inherited, so your
custom classes must fully style the input

### JS and CSS guidelines

- **Use daisyUI components and Tailwind CSS classes** to create polished, responsive, and visually stunning interfaces.
- Tailwindcss v4 **no longer needs a tailwind.config.js** and uses a new import syntax in `app.css`:

      @import "tailwindcss" source(none);
      @source "../css";
      @source "../js";
      @source "../../lib/my_app_web";

- **Always use and maintain this import syntax** in the app.css file for projects generated with `phx.new`
- **Never** use `@apply` when writing raw css
- **Use daisyUI** components (`btn`, `input`, `menu`, `list`, `modal`, `alert`, …) and its theme tokens (`base-*`, `primary`, `rounded-box`); add Tailwind utilities only for layout and small tweaks
- Change the look in the daisyUI theme in `app.css` (colours, radii), not with per-element overrides
- Out of the box **only the app.js and app.css bundles are supported**
  - You cannot reference an external vendor'd script `src` or link `href` in the layouts
  - You must import the vendor deps into app.js and app.css to use them
  - **Never write inline <script>custom js</script> tags within templates**

### UI/UX & design guidelines

- **Produce world-class UI designs** with a focus on usability, aesthetics, and modern design principles
- Implement **subtle micro-interactions** (e.g., button hover effects, and smooth transitions)
- Ensure **clean typography, spacing, and layout balance** for a refined, premium look
- Focus on **delightful details** like hover effects, loading states, and smooth page transitions

## Framework rules

Elixir, OTP, Phoenix, LiveView, HEEx, Ash and Igniter rules live in the `elixir-otp`, `phoenix-framework`, `ash-framework` and `igniter` skills under `.claude/skills/`, generated from the dependencies by usage_rules (configured in `mix.exs`). Load the matching skill before writing code in that area.

## Agent skills

- Issue tracker: Backlog.md tasks under `backlog/`, managed with the Backlog MCP server's `task_*`, `document_*` and `milestone_*` tools, and with the `backlog` CLI for what the server doesn't expose (`board`, `overview`, `decision`, `draft`, `config`, `doctor`, `demote`). Both write identical files; prefer the MCP because task descriptions are long markdown that a shell mangles. See `docs/agents/issue-tracker.md`. Ungrilled tasks stay `needs-triage`; never implement one until you've grilled the user on it (`grilling` skill).
- Grilling: whenever you grill the user (`grilling` skill), ask each question through the `AskUserQuestion` tool's interactive prompts, not as plain text.
- Triage: status strings and the `wontfix` label. See `docs/agents/triage-labels.md`.
- When a commit finishes or changes a Backlog task, update the task's status (and `quick` label) in the same commit.
