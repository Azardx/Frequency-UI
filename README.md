# Frequency UI

Luau interface library for Roblox scripts and hubs: **a single file** (`dist/FrequencyUI.lua`), no dependencies, an imperative API, `Carbon` and `Snow` themes, and a focus on low FPS overhead.

## What it is

Frequency UI is a Roblox UI library with a WindUI-style imperative API (window → tabs → sections → components) and a warm, minimal identity: near-black charcoal panel (`#141413`), warm cream accent (`#EDE0B4`), flat hairline-separated rows inside soft cards, pill controls, and a restrained sidebar with a small `Navigation` label, numbered channel pills, and a live four-bar spectrum on the active tab. Everything is built in code, with no Studio plugins, Rojo, or external libraries:

- **Window** draggable by its titlebar (mouse and touch), with viewport auto-fit, open/close animation, an optional floating button, and a toggle key (`RightShift` by default).
- **Sidebar** with built-in search (filters elements by title, description, tab, and section; clicking a result switches tabs, opens the section, scrolls to the element, and highlights it).
- **Sections** as collapsible cards with one or two columns.
- **Components:** Toggle, Slider, Dropdown (single and multi), Input, Keybind, ColorPicker, Button, ProgressBar, Paragraph, Divider, and Space.
- **Global overlays:** notifications (toasts), stacked modal dialogs with `Esc` support and keyboard focus (`Tab`/`Shift+Tab`, `Return`/`Space`, disabled buttons skipped, focus restored on close), and anchored popovers (Dropdown/ColorPicker).
- **Reactive flags and optional persistence:** `GetFlag`/`SetFlag`/`OnFlag`, named snapshots (`SaveConfig`/`LoadConfig`), and a per-window JSON file (`Folder`).
- **Robustness:** callbacks protected with `pcall` + `warn`, tolerance to corrupted JSON, and an idempotent `Destroy()` that disconnects everything.

The complete API reference is in [`docs/API.md`](docs/API.md) (in Portuguese).

## Visual

The default theme, **Carbon**, is a near-black warm charcoal panel (`#141413`, radius 16) with a thin hairline outline and a 48 px titlebar carrying the equalizer logo on a small warm badge, the title, a cream version pill, and a round close button. No corner brackets or sheen: flat warm surfaces, cream accent, and pill controls carry the identity.

```text
 ┌ overlays (toasts at the top right) ───────────────────────┐
 │                                              [ toast ]  │
 │                                                          │
 │   ┌── warm charcoal panel, radius 16 ───────────────────┐ │
 │   │ ▮▮▮  Title                           v1.0.0    ×  │ │
 │   ├────────────────┬──────────────────────────────────┤ │
 │   │ ⌕ Search…      │  Home                              │ │
 │   │ Navigation     │  Overview and quick actions        │ │
 │   │ ▸ Home     ▮▮▮ │  ┌────────────────────────────┐  │ │
 │   │   Utilities 02 │  │ Section                 ⌄  │  │ │
 │   │   Config    03 │  │ ────────────────────────── │  │ │
 │   │                │  │ Title            [control] │  │ │
 │   │                │  │ Description                │  │ │
 │   │                │  └────────────────────────────┘  │ │
 │   └────────────────┴──────────────────────────────────┘ │
 └──────────────────────────────────────────────────────────┘
```

- **Sidebar (208 px):** slightly lighter warm panel with a 1 px right divider, pill search field (`Search…`, 34 px), a small muted `Navigation` label, a 40 px tab list. Inactive tabs show a muted icon and label plus a faint `01`..`NN` channel pill on the right; the active tab is a warm cream-tinted glass row (transparency 0.84) with cream icon, white label and a four-bar `Accent` mini spectrum replacing the index.
- **Content area:** transparent background, per-tab scrolling, 16 px padding, page title and optional `Subtitle` (`tab:Section` content below). Each section is a card with radius 14, hairline border, header with title on the left and chevron on the right, a hairline divider, and body rows separated by hairlines (or a two-column grid for compact controls).
- **Control rows:** flat while resting, with a warm hover tint (`RowHoverTransparency`), title semibold on the left, muted description under it, a hairline separator at the bottom, and the control on the right. Height is 56 px with a description and 44 px without one; compact two-column rows are soft rounded chips.
- **Controls:** pill-shaped throughout — Toggle on a 40×22 track (cream when on, dark when off) with an animated knob; Slider with a thin track, cream fill, knob and numeric value pill; Dropdown in a 28 px pill button; Input and Keybind in 28 px pill fields; ColorPicker in a pill swatch opening the popover; Button in three variants (`Default` outlined pill, `Accent` solid cream pill with dark text, `Danger` error-outline pill), with radius 12 when it has a description; ProgressBar on a pill track.
- **Popovers:** float in `OverlayFrame`, above the body and inside the panel (following auto-fit scale), with a transparent scrim that closes on an outside click. Dropdown and ColorPicker reposition when scrolling the page or dragging the window.
- **Snow (light theme):** warm white paper `#F4F2ED` (0.04 transparency), dark ink text and strokes `#0B0C0E`, black translucent surfaces and controls, black ink accent `#1C1B18` and the same pill/hairline layout. Status colors: `Success` `#0A5E27`, `Warning` `#6B4A00`, `Error` `#A31B16`, `Info` `#0B4A91` (Carbon uses `#30D158`, `#FFD60A`, `#FF9E96`, `#6CB8FF`).
- **Accent:** any `Color3` in `Accent` recolors the titlebar badge/logo, active tab, toggles, sliders, progress, checks, focus ring, and accent buttons; text over the accent (`OnAccent`) is chosen automatically by contrast.

## Installation

The deliverable is the single file [`dist/FrequencyUI.lua`](dist/FrequencyUI.lua). In an executor with `loadstring` and `game:HttpGet`:

```lua
local DIST_URL = "https://raw.githubusercontent.com/Azardx/Frequency-UI/main/dist/FrequencyUI.lua"
local Frequency = loadstring(game:HttpGet(DIST_URL))()
```

> The URL above is the published raw path for `dist/FrequencyUI.lua` on the `main` branch of the [Azardx/Frequency-UI](https://github.com/Azardx/Frequency-UI) repository; replace it if you host your own fork.

The library picks the `ScreenGui` host in this order: `gethui()` (if available) → `CoreGui` → `PlayerGui` (fallback for environments without an executor). There are no dependencies or extra files.

## Minimal example

```lua
local DIST_URL = "https://raw.githubusercontent.com/Azardx/Frequency-UI/main/dist/FrequencyUI.lua"
local Frequency = loadstring(game:HttpGet(DIST_URL))()

local window = Frequency:CreateWindow({ Title = "My Hub", Theme = "Carbon" })
local tab = window:Tab({ Title = "Home", Icon = "house" })
local section = tab:Section({ Title = "Visuals", Opened = true })

section:Toggle({ Title = "ESP", Desc = "Highlights players", Flag = "esp",
    Callback = function(v) print("ESP:", v) end })
section:Slider({ Title = "Range", Min = 50, Max = 500, Default = 200, Step = 10,
    Suffix = "m", Flag = "range" })
section:Button({ Title = "Apply", Variant = "Accent",
    Callback = function()
        Frequency:Notify({ Title = "Done", Content = "Settings applied", Icon = "check", Type = "Success" })
    end })

window:Open()
```

The window starts **closed**: without the final `window:Open()`, open it with `RightShift` or the floating button in the bottom-left corner. The first tab created is selected automatically. Component `Callback`s only fire on user interaction and when the value changes; `Set`, `SetFlag`, and `LoadConfig` do not call `Callback`. `Frequency` accepts dot or colon syntax (`Frequency.CreateWindow(...)` is equivalent to `Frequency:CreateWindow(...)`).

To see all components together, use the demo: [`examples/DemoHub.luau`](examples/DemoHub.luau) (or the generated bundle in `build/DemoHub.luau`). It uses `Folder = "FrequencyDemo"`, so the *Save Profile* and *Load Profile* buttons actually work.

## Components

All components are created through the section builders (`section:Toggle{...}`, `section:Slider{...}`, …) and return a handle with `Instance` and `Destroy()`. Interactive components also have `Get()`, `Set(v)`, and `OnChanged(fn)` — they accept **dot or colon** syntax (`toggle.Set(true)` / `toggle:Set(true)`). Fields such as `Title`, `Desc`, and `Flag` are optional.

| Component | What it does | Main config | Handle |
| --- | --- | --- | --- |
| `Button` | Clickable row; `Default`, `Accent` (filled), and `Danger` variants | `Title`, `Desc?`, `Variant`, `Callback()` | `Instance`, `Destroy()` |
| `Toggle` | Boolean switch (the entire row is clickable) | `Title`, `Desc?`, `Default=false`, `Flag?`, `Callback(v)` | `Get()`, `Set(v)`, `OnChanged(fn)`, `Destroy()` |
| `Slider` | Draggable numeric value with step and suffix | `Title`, `Desc?`, `Min=0`, `Max=100`, `Default=Min`, `Step=1`, `Suffix=""`, `Flag?`, `Callback(v)` | `Get()`, `Set(v)`, `OnChanged(fn)`, `Destroy()` |
| `Dropdown` | Single or multi-selection in a popover; items are strings or `{Title, Desc?, Icon?, Value?}` | `Title`, `Desc?`, `Values`, `Default?`, `Multi=false`, `Flag?`, `Callback(v)` | `Get()`, `Set(v)`/`Select(v)`, `Refresh(values)`, `OnChanged(fn)`, `Destroy()` |
| `Input` | Single-line text field; confirms on focus loss (`FocusLost`) | `Title`, `Desc?`, `Default=""`, `Placeholder=""`, `Flag?`, `Callback(text)` | `Get()`, `Set(v)`, `OnChanged(fn)`, `Destroy()` |
| `Keybind` | Captures the next key (`Esc` cancels without closing open dialogs, `Backspace`/`Delete` clears it, and the cleared value persists) | `Title`, `Desc?`, `Default?`, `Flag?`, `Callback(name)` | `Get()`, `Set(v)`, `OnChanged(fn)`, `Destroy()` |
| `ColorPicker` | Swatch that opens a popover with an SV square, hue strip, and hex | `Title`, `Desc?`, `Default=Color3`, `Flag?`, `Callback(color)` | `Get()`, `Set(color)`, `OnChanged(fn)`, `Destroy()` |
| `ProgressBar` | Progress bar with an optional label | `Title?`, `Value=0`, `Max=100` | `Get()`, `Set(v)`, `SetMax(max)`, `Destroy()` |
| `Paragraph` | Auto-wrapping text | `Title?`, `Desc?` | `Instance`, `Destroy()` |
| `Divider` | 1 px horizontal line | — | `Instance`, `Destroy()` |
| `Space` | Vertical spacer | `Size=4` (px) | `Instance`, `Destroy()` |

Beyond the components, the library offers `Frequency:Notify{...}` (top-right toasts, up to 4 simultaneous, `Dismiss()`) and `Frequency:Dialog{...}` (modal with scrim, keyboard-focusable buttons, and `Esc` to close). Details for every field and method are in [`docs/API.md`](docs/API.md).

## Extended features (all opt-in)

None of these features adds work to a window that does not use them.

### Command palette
Pass `CommandPalette = "K"` (or `true`, or a key name) to `CreateWindow` to enable the `Ctrl+K` palette, or call `window:EnableCommandPalette("K")` later. The palette is built lazily on first open and searches commands, tabs, search entries, and saved configs.

```lua
window:RegisterCommand({
    Title = "Reload PvP profile",
    Desc = "Loads the saved config",
    Run = function() window:LoadConfig("pvp") end,
})
window:OpenCommandPalette()
window:ToggleCommandPalette()
window:CloseCommandPalette()
window:IsCommandPaletteOpen()
window:DisableCommandPalette()
```

### Context menu
```lua
local menu = window:CreateContextMenu({
    Items = {
        { Title = "Reset", Callback = function() window:SetFlag("esp", false) end },
        { Title = "Disabled action", Disabled = true },
    },
})
menu:Open(120, 120)
menu:Close()
menu:SetItems({ { Title = "New item" } })
menu:Destroy()

local bound = window:BindContextMenu(sectionButton.Instance, { Items = { { Title = "Bound" } } })
bound.Destroy()
```

### Undo/Redo and export/import
`Undo = 20` in `CreateWindow` (or `window:EnableUndo(limit)`) records flag changes up to 500 entries. User interaction callbacks are not re-fired by `Undo`/`Redo`; `LoadConfig` and `ImportConfig` clear the history.

```lua
window:EnableUndo(30)
window:Undo()
window:Redo()
window:CanUndo()
window:CanRedo()
window:DisableUndo()

local json = window:ExportConfig()   -- version 2 JSON with flags and named configs
window:ImportConfig(json)            -- validated; returns false on corrupt or unsupported data
```

### Resize, dock and bounds
`Resizable = true` adds a bottom-right drag handle. `SetBounds`/`GetBounds` use viewport pixels; `Dock` accepts `"Left"`, `"Right"`, `"Top"`, `"Bottom"`, `"Full"`, or `"Center"`. `RememberBounds = true` stores the bounds in the `_freq_bounds` flag and restores them on the next window creation.

```lua
window:SetBounds(80, 60, 640, 460)
local x, y, w, h = window:GetBounds()
window:Dock("Left")
window:SetResizable(false)
```

### Component additions (backward compatible)
- **Slider:** `Input = true` makes the value label an editable numeric field (comma or dot decimal).
- **Input:** `Validate(text)` (returns `ok, message?`), `Pattern` (Lua pattern anchored to the whole text), `MaxLength`, and `ErrorMessage`. Invalid text is not committed on focus loss, shows an inline error and returns to the last valid value; the handle exposes `Validate()`, `SetError(msg)`, `GetError()`, `Box`, and `ErrorLabel`.
- **Dropdown:** `Searchable = true` filters items by title/description and supports Up/Down/Enter/Escape while open; multi-dropdowns default to `Actions = true` (Select all/Clear buttons). Existing `Get`/`Set`/`Select`/`Refresh`/`OnChanged` are unchanged.
- **ColorPicker:** the hex field also accepts `#RGB`, `rgb(r,g,b)`, and `hsv(h,s,v)` (h in degrees, s/v in 0..1); displayed value remains hex.

### Motion presets
Pass `Motion = "Fast"` to `CreateWindow` or call `window:SetMotion(preset)`. Built-in presets: `Default`, `Fast`, `Slow`, `Instant`. `Motion.preset(name, { Scale, Duration, Disabled, EasingStyle, EasingDirection })` registers a custom preset.

### Notifications, locale and diagnostics
```lua
Frequency:Notify({ Title = "Saved", Content = "Profile applied", Duration = 4 })
Frequency:GetNotifications()          -- capped history (100 entries), returns copies
Frequency:RemoveNotification(id)
Frequency:ClearNotifications()

Frequency:RegisterLocale("pt-BR", { search = "Buscar..." })
Frequency:SetLocale("pt-BR")          -- affects elements created after the change
Frequency:SetLocale("en")
Frequency:SetStrict(true)             -- warns on unknown options for Slider/Input/Dropdown
Frequency:Stats()                     -- Windows, Open, Tabs, Components, Connections, Notifications
```

The notification history is capped at 100 entries; there is no notification-center panel. `Locale` covers strings used by the extended features and falls back to English, then to the supplied default; existing static labels are not retranslated. `Strict` currently validates options for `Slider`, `Input`, and `Dropdown`.

### Not implemented in this pass
Runtime Theme Editor, virtualized lists for large datasets, a visual UI Inspector, full cross-window docking/minimize/maximize, and RGB/HSV sliders in ColorPicker are not implemented. They require a re-render/theming system or a separate list component rather than a small opt-in addition.

## Themes and accent

```lua
local window = Frequency:CreateWindow({
    Theme = "Snow",                              -- "Carbon" (default) or "Snow"
    Accent = Color3.fromRGB(10, 132, 255),       -- optional; OnAccent is computed by contrast
})
```

- **`Carbon`** (default): `#141413` warm charcoal, warm translucent surfaces and controls, cream accent `#EDE0B4`, off-white text `#F5F3EE`.
- **`Snow`**: `#F4F2ED` warm paper, translucent black surfaces and controls, ink accent `#1C1B18`.
- Theme and accent are **fixed at window creation** (there is no runtime switching in v1). An unknown theme name emits `warn` and uses `Carbon`; an `Accent` that is not a `Color3` is ignored.
- `Frequency:Notify` and `Frequency:Dialog` use the theme and `LowPower` mode of the most recently created window (or `Carbon` if no window exists).
- Full tokens (colors, transparencies, radii, typography, animation timings) are in [`docs/API.md#temas-e-tokens`](docs/API.md#temas-e-tokens).

## Persistence: `Folder` and `SaveConfig`

By default (`Folder = nil`) the window **does not** persist anything: `SaveConfig`/`LoadConfig`/`DeleteConfig` return `false`, `ListConfigs()` returns `{}`, and no file is written. To enable it, pass a folder name:

```lua
-- continuation of the installation example (Frequency is already defined)
local window = Frequency:CreateWindow({ Title = "My Hub", Folder = "MeuHub" })
local tab = window:Tab({ Title = "Home", Icon = "house" })
local section = tab:Section({ Title = "Visuals" })

local toggle = section:Toggle({ Title = "ESP", Flag = "esp", Default = false })
local slider = section:Slider({ Title = "Range", Min = 50, Max = 500, Flag = "range", Default = 200 })

window:SetFlag("esp", true)         -- updates the Toggle without calling Callback
print(window:GetFlag("range"))      -- 200 (or value loaded from the file)
window:OnFlag("esp", function(v) print("esp =", v) end)

window:SaveConfig("pvp")            -- snapshot of all current flags
window:ListConfigs()                -- { "pvp" }
window:LoadConfig("pvp")            -- merges into the store; does not call Callback
window:DeleteConfig("pvp")
```

- **File:** `Frequency/<Folder>.json`, with `{"version": 2, "flags": {...}, "configs": {...}}` (version 1 files are migrated on read). `Color3` is stored as `{"__type": "Color3", "r": ..., "g": ..., "b": ...}`; a cleared flag (`nil`, e.g. a cleared Keybind) is stored as `{"__type": "Nil"}` and comes back as `nil` on load (it does not revert to `Default`). Snapshots and `GetFlags`/`SetFlags` deep-copy nested tables.
- **Loaded flags** act as the initial value for elements with a `Flag` (they take priority over `Default`). Elements without a `Flag` keep local state.
- **Writing:** flag changes are written with a 0.4 s debounce; `SaveConfig`/`DeleteConfig` write immediately; `window:Destroy()` flushes pending writes. Reading/writing uses the executor's `isfile`/`readfile`/`writefile` inside `pcall`; without those functions, snapshots work in memory only.
- **Tolerance:** entries with the wrong type or structure and `Color3` values outside `0..1` are ignored individually (the element uses `Default`). A malformed JSON file, including a number outside the representable range such as `1e999`, invalidates the **entire file**: all flags and configs revert to defaults and nothing from the file is used.
- **Serialization:** use only `boolean`, finite `number`, `string`, `Color3`, and tables of those values in flags; functions and Instances make writing fail silently.
- `LoadConfig` never calls `Callback`, but it updates visuals and fires `OnChanged`/`OnFlag` for flags that changed.

Full format and return rules are in [`docs/API.md#persistência-e-formato-do-arquivo`](docs/API.md#persistência-e-formato-do-arquivo).

## OpenButton

The floating button (a pill in the bottom-left corner with logo + title) is **enabled by default**. It is draggable across the screen (clamped to the edges), toggles the window when clicked without dragging, and is visible only while the window is closed.

```lua
Frequency:CreateWindow({ Title = "My Hub", OpenButton = true })                 -- default
Frequency:CreateWindow({ Title = "My Hub", OpenButton = false })                -- no floating button
Frequency:CreateWindow({ Title = "My Hub", OpenButton = { Title = "Menu", OnlyMobile = true } }) -- touch screens only
```

The handle is at `window.OpenButton` (`Instance`, `SetVisible(visible)`, `Destroy()` — colon-syntax methods); the window creates, shows/hides, and destroys it automatically. It is also possible to open/close with the toggle key — `RightShift` by default, configurable with `ToggleKey = Enum.KeyCode.X`, by key name (`ToggleKey = "X"`), or `false` to disable it, and adjustable later with `window:SetToggleKey(...)`. An unknown name emits `warn` and disables the key.

## LowPower

`LowPower = true` is a power-saving mode for weak devices. It **does not** remove features or change the layout: it only replaces animations with direct property assignments.

```lua
local window = Frequency:CreateWindow({ LowPower = true })
```

What changes:

- opening/closing the window without a scale tween (immediate show/hide);
- Toggle knob and Button hover without a tween;
- animated hovers removed from tabs, Dropdown items, and search results;
- `Notify` and `Dialog` appear without an entrance animation;
- search scrolls to the element without the highlight flash.

## Performance

- **Zero per-frame loops:** the code does not use `RenderStepped`, `Heartbeat`, or `Stepped`. All reactivity is event-driven (`Activated`, `InputBegan`, `FocusLost`, `GetPropertyChangedSignal`), and tweens are one-off: window and toast/dialog open/close (0.12 s and 0.18 s), Toggle knob (0.12 s), Button hover (0.12 s), and search flash (0.45 s).
- **No expensive effects:** it does not use `CanvasGroup`, `UIBlur`, particles, or `GuiObject.Draggable`; window and OpenButton dragging is manual.
- **Inactive tabs** only keep `Scroller.Visible = false` (they are never recreated); with the window closed, the `ScreenGui` remains, `Root` is invisible, and the overlay is closed.
- **On demand:** the Dropdown/ColorPicker popover is only built when opened; the Command Palette and Context Menu are created on first use; Overlay/drag/resize/input listeners are connected only while active; Dropdown keyboard/background listeners are temporary; search runs only on the text event and uses a pool of up to 40 rows; menus and lists use native scrolling. Notification history is capped at 100 entries and Undo history only exists when enabled.
- **Performance target:** with the full demo (100 elements, >= 90), open, maintain on average **≥ 95% of the FPS** measured with the UI closed, with no console errors. Enable `LowPower = true` to cut the remaining tweens.

## Building and testing

Prerequisites: **PowerShell 5+** and the Luau tools in `%LOCALAPPDATA%\Temp\opencode\luau-tools\` (`luau.exe` and `luau-compile.exe`). The bundler only resolves static (literal) `require("...")`.

```powershell
# Unit tests for the pure core (Signal, Util, JSON, Store, State, Config, Theme, Icons)
powershell -ExecutionPolicy Bypass -File tools\build.ps1 -Mode test
& "$env:LOCALAPPDATA\Temp\opencode\luau-tools\luau.exe" build\tests.luau

# Final bundle: generates dist\FrequencyUI.lua from src\Init.lua
powershell -ExecutionPolicy Bypass -File tools\build.ps1 -Mode dist

# Demo: embeds the dist into examples\DemoHub.luau and generates build\DemoHub.luau
powershell -ExecutionPolicy Bypass -File tools\build.ps1 -Mode demo

# Live smoke: embeds the dist into tests\live\Smoke.luau and generates build\Smoke.luau
powershell -ExecutionPolicy Bypass -File tools\build.ps1 -Mode smoke

# Syntax check (Luau)
& "$env:LOCALAPPDATA\Temp\opencode\luau-tools\luau-compile.exe" --binary build\DemoHub.luau
```

| Mode | Input | Output |
| --- | --- | --- |
| `test` | `tests/lib/{Shim,Test}.luau` + `tests/*.test.luau` | `build/tests.luau` (run with `luau.exe`; prints `N passed, 0 failed`) |
| `dist` | `src/Init.lua` and dependencies | `dist/FrequencyUI.lua` (committed) |
| `demo` | `examples/DemoHub.luau` + embedded dist | `build/DemoHub.luau` |
| `smoke` | `tests/live/Smoke.luau` + embedded dist | `build/Smoke.luau` |

`build/` is git-ignored; `dist/` is versioned. The pure core modules (`Signal`, `Util`, `JSON`, `Store`, `State`, `Config`, `Theme`, `Icons`) do not touch Roblox globals on load, so the unit tests run in plain Luau with the `Color3`/`typeof`/`warn` shim. Bundles generated by `-Mode demo` and `-Mode smoke` run in the Roblox client (executor).

The build applies a size gate to every generation of the `FrequencyUI` bundle (used in `dist`, `demo`, and `smoke`): if the result exceeds **200,000 bytes**, the script fails with a non-zero exit code and reports the generated size, the 200,000-byte limit, the excess, and the margin in bytes. The limit was raised from 180,000 with the user's approval after adding the opt-in feature set; the minifier now performs case-sensitive local identifier renaming in addition to the literal/operator aliases. The limit is fixed and has no bypass.

## Project structure

```text
tools/build.ps1                  bundler: -Mode dist|test|demo|smoke
src/Init.lua                     public entry point: Frequency, CreateWindow, Notify, Dialog, RegisterIcons, Destroy, Stats, Locale, Strict
src/Core/Signal.lua              pub/sub + Connection
src/Core/Util.lua                clamp, snap, deepEqual, copy, safeCall, formatNumber, keyName, contrast
src/Core/JSON.lua                JSON encode/decode in pure Luau
src/Core/Store.lua               reactive flag store
src/Core/State.lua               element state (bound to a flag or local)
src/Core/Config.lua              snapshots + JSON persistence with injected fs
src/Core/Theme.lua               Carbon/Snow tokens + accent
src/Core/Icons.lua               curated Lucide icon map + register/resolve
src/Core/New.lua                 instance builder
src/Core/Motion.lua              TweenService wrapper + presets (respects LowPower)
src/Core/Locale.lua              optional translation registry with English fallback
src/Core/Host.lua                ScreenGui host: gethui -> CoreGui -> PlayerGui
src/UI/Overlay.lua               window popovers (scrim, positioning, closing)
src/UI/Row.lua                   base row (title, description, control, hairline separator)
src/UI/Window.lua                ScreenGui, panel, titlebar pill, drag, fit, flags/config, lifecycle
src/UI/Sidebar.lua               search, Navigation label, tab list, and results
src/UI/Tab.lua                   tab page, button, Select, Section
src/UI/Section.lua               collapsible card, 1/2 columns, element builders, search
src/UI/Search.lua                search index, results, scroll, highlight
src/UI/OpenButton.lua            draggable floating pill that toggles the window
src/UI/CommandPalette.lua        lazy Ctrl+K command palette
src/UI/ContextMenu.lua           reusable context menu
src/Components/Init.lua          name -> component factory map
src/Components/*.lua             Button, Toggle, Slider, Dropdown, Input, Keybind, ColorPicker, ProgressBar, Paragraph, Divider, Space
src/Overlays/Layer.lua           global ScreenGui (toasts + dialogs) and Esc stack
src/Overlays/Notify.lua          toast stack
src/Overlays/Dialog.lua          modal card
tests/lib/Shim.luau              CLI shim: Color3, typeof, warn
tests/lib/Test.luau              micro test framework
tests/*.test.luau                core unit tests
tests/live/Smoke.luau            live integration smoke test
examples/DemoHub.luau            demo hub with every component
docs/API.md                      complete API reference (Portuguese)
docs/superpowers/                specification and implementation plan
dist/FrequencyUI.lua             generated single-file bundle (committed)
```

## Credits

- **Inspiration:** [WindUI](https://github.com/Footagesus/WindUI) for the imperative API, sidebar with search, and card sections; warm minimal visual language (charcoal panel, cream accent, pill controls, hairline rows) with the Frequency equalizer motif.
- **Icons:** [Lucide](https://lucide.dev) (ISC license); the embedded asset IDs come from the [Footagesus/Icons](https://github.com/Footagesus/Icons) package (MIT license).
- **Font:** Gotham SSm via `rbxasset://fonts/families/GothamSSm.json` (Roblox default font).

## License

MIT © 2026 Frequency UI contributors. See [`LICENSE`](LICENSE).

Full third-party license notices: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
