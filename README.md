# Frequency UI

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Luau](https://img.shields.io/badge/language-Luau-00A2FF)
![Version](https://img.shields.io/badge/version-1.0.0-informational)

A single-file Luau interface library for Roblox hubs and tools. Frequency UI provides an imperative API for windows, tabs, sections and controls, two built-in themes, optional flag persistence and event-driven updates. It has no dependencies at runtime.

![Frequency UI demo window on the Carbon theme](assets/preview.png)

*DemoHub running on the Carbon theme.*

## Contents

- [Overview](#overview)
- [Installation](#installation)
- [Quick start](#quick-start)
- [Core concepts](#core-concepts)
- [Components](#components)
- [Tabs, sections and sidebar](#tabs-sections-and-sidebar)
- [Notifications and dialogs](#notifications-and-dialogs)
- [Theming](#theming)
- [Configuration and persistence](#configuration-and-persistence)
- [Optional features](#optional-features)
- [API reference](#api-reference)
- [Performance](#performance)
- [Building and testing](#building-and-testing)
- [Project layout](#project-layout)
- [Limitations](#limitations)
- [Credits](#credits)
- [License](#license)

## Overview

The library is distributed as one Luau file (`dist/FrequencyUI.lua`) that builds its interface at runtime. No Rojo project, Studio plugin or external package is required.

- **Window structure:** sidebar search, draggable titlebar, resizable panels and collapsible card sections.
- **Components:** Button, Toggle, Slider, Dropdown, Input, Keybind, ColorPicker, ProgressBar, Paragraph, Divider and Space.
- **Control state:** controls can be bound to named flags through `Flag`, with programmatic updates and callbacks separated from user interaction.
- **Themes:** warm charcoal `Carbon` and light paper `Snow`, with an optional custom accent color.
- **Overlays:** toasts with history, modal dialogs, dropdown popovers and color-picker popovers.
- **Optional utilities:** command palette, context menus, undo/redo, window bounds and docking, motion presets, localization helpers, config import/export, strict option warnings and runtime statistics. Each one is opt-in and adds no work to windows that leave it disabled.

## Installation

### ModuleScript

Place `dist/FrequencyUI.lua` in a `ModuleScript` named `FrequencyUI` and require it:

```lua
local Frequency = require(script.Parent.FrequencyUI)
```

### Single-file script

```lua
local Frequency = loadstring(game:HttpGet("https://raw.githubusercontent.com/Azardx/Frequency-UI/main/dist/FrequencyUI.lua"))()
```

The URL downloads the build from `main`. Pin a specific commit or tag in your own source if you need reproducible downloads.

Frequency UI expects a Roblox Luau environment with standard services such as `TweenService`, `UserInputService`, and `CoreGui` or `PlayerGui`. Persistence helpers (`isfile`, `readfile`, `writefile`) are only used by windows created with a `Folder`.

## Quick start

```lua
local Frequency = require(script.Parent.FrequencyUI)

local window = Frequency:CreateWindow({
    Title = "Example Hub",
    Version = "1.0.0",
    Theme = "Carbon",
    ToggleKey = Enum.KeyCode.RightShift,
    OpenButton = true,
    Folder = "ExampleHub",
})

local home = window:Tab({
    Title = "Home",
    Subtitle = "General controls",
    Icon = "house",
})

local settings = home:Section({ Title = "Settings" })

settings:Toggle({
    Title = "Auto save",
    Desc = "Stores this flag in Frequency/ExampleHub.json",
    Default = false,
    Flag = "auto_save",
    Callback = function(enabled)
        print("auto_save", enabled)
    end,
})

settings:Slider({
    Title = "Volume",
    Min = 0,
    Max = 100,
    Step = 5,
    Default = 50,
    Suffix = "%",
    Flag = "volume",
    Callback = function(value)
        print("volume", value)
    end,
})

settings:Input({
    Title = "Display name",
    Placeholder = "Player",
    Default = "Player",
    MaxLength = 24,
    Pattern = "[%w_]+",
    Flag = "display_name",
})

local actions = window:Tab({ Title = "Actions", Icon = "zap" })
local buttons = actions:Section({ Title = "Actions" })

buttons:Button({
    Title = "Notify",
    Variant = "Accent",
    Callback = function()
        Frequency:Notify({
            Title = "Ready",
            Content = "The window is open.",
            Type = "Success",
        })
    end,
})

window:Open()
```

The window creates its interface immediately and stays closed until `window:Open()` is called. Toggle the window at any time with `RightShift` by default.

## Core concepts

### Handles

Builders return table handles. Keep a handle to update or destroy a single item; destroying a window, tab, section or overlay releases its children and connections.

```lua
local toggle = settings:Toggle({ Title = "Enabled", Flag = "enabled" })
toggle.Set(true)
toggle.Destroy()
```

### Flags and callbacks

Controls with a `Flag` read their initial value from the window store and write user edits back to it.

- User actions update the store and call the component's `Callback`.
- Programmatic calls such as `handle.Set`, `window:SetFlag`, `window:LoadConfig` and `window:ImportConfig` update the store and bound controls without calling the component's `Callback`.
- Writes that do not change the stored value emit neither callbacks nor store change events.

```lua
local window = Frequency:CreateWindow({ Title = "Flags" })
local tab = window:Tab({ Title = "Home" })
local section = tab:Section({ Title = "Example" })
local slider = section:Slider({ Title = "Speed", Min = 1, Max = 100, Flag = "speed" })

window:GetFlag("speed")
window:SetFlag("speed", 25) -- updates the slider without calling its Callback
slider.Set(50)

window:OnFlag("speed", function(value)
    print("speed is now", value)
end)
```

### Icons

`Icon` accepts a built-in name, an `rbxassetid://` ID or an `http(s)://` URL. Unknown names render no icon and do not raise an error. Built-in names include `house`, `settings`, `sliders-horizontal`, `shield`, `palette`, `keyboard`, `bell`, `search`, `x`, `check`, `play`, `pause`, `folder`, `terminal`, `save`, `trash-2`, `refresh-cw`, `eye`, `code`, `lock` and `wrench`.

Add or replace names with `Frequency:RegisterIcons({ my_icon = "rbxassetid://123" })`.

### Low power mode

Set `LowPower = true` when creating a window to skip animations and apply visual changes immediately. The resolved value is available on `window.LowPower`.

## Components

All component builders are methods on a `Section`. Common optional fields are `Title`, `Desc` and `Disabled`; controls that support disabling also expose `SetDisabled`.

| Builder | Main fields | Handle methods |
| --- | --- | --- |
| `Button` | `Title`, `Desc`, `Variant` (`"Default"`, `"Accent"`, `"Danger"`), `Disabled`, `Callback` | `GetDisabled`, `SetDisabled`, `Destroy` |
| `Toggle` | `Title`, `Desc`, `Default`, `Flag`, `Disabled`, `Callback(value)` | `Get`, `Set`, `OnChanged`, `GetDisabled`, `SetDisabled`, `Destroy` |
| `Slider` | `Title`, `Desc`, `Min`, `Max`, `Step`, `Default`, `Suffix`, `Input`, `Flag`, `Disabled`, `Callback(value)` | `Get`, `Set`, `OnChanged`, `GetDisabled`, `SetDisabled`, `Destroy` |
| `Dropdown` | `Title`, `Desc`, `Values`, `Multi`, `Default`, `Searchable`, `Actions`, `Flag`, `Disabled`, `Callback(value)` | `Get`, `Set`, `Select`, `Refresh`, `OnChanged`, `GetDisabled`, `SetDisabled`, `Destroy` |
| `Input` | `Title`, `Desc`, `Placeholder`, `Default`, `MaxLength`, `Pattern`, `Validate`, `ErrorMessage`, `Flag`, `Disabled`, `Callback(value)` | `Get`, `Set`, `Validate`, `GetError`, `SetError`, `OnChanged`, `GetDisabled`, `SetDisabled`, `Destroy` |
| `Keybind` | `Title`, `Desc`, `Default`, `Flag`, `Disabled`, `Callback(keyName)` | `Get`, `Set`, `OnChanged`, `GetDisabled`, `SetDisabled`, `Destroy` |
| `ColorPicker` | `Title`, `Desc`, `Default`, `Flag`, `Disabled`, `Callback(color)` | `Get`, `Set`, `OnChanged`, `GetDisabled`, `SetDisabled`, `Destroy` |
| `ProgressBar` | `Title`, `Value`, `Max` | `Get`, `Set`, `SetMax`, `Destroy` |
| `Paragraph` | `Title`, `Desc` | `Destroy` |
| `Divider` | none | `Destroy` |
| `Space` | `Size` (pixels) | `Destroy` |

### Dropdown

`Values` accepts a list of strings or item tables with `Title`, `Value`, `Desc` and `Icon`. String entries use the same string as label and value.

```lua
local preset = section:Dropdown({
    Title = "Preset",
    Desc = "Searchable single selection",
    Values = {
        { Title = "Low", Value = "low", Desc = "Lowest resource use" },
        { Title = "Balanced", Value = "balanced" },
        { Title = "High", Value = "high" },
    },
    Default = "balanced",
    Searchable = true,
    Flag = "preset",
    Callback = function(value)
        print("preset", value)
    end,
})

local tags = section:Dropdown({
    Title = "Tags",
    Values = { "alpha", "beta", "gamma" },
    Multi = true,
    Default = { "alpha" },
    Flag = "tags",
    Searchable = true,
})
```

- An invalid single default falls back to the first item. Multi defaults keep only existing values; a non-table default becomes `{}`.
- `Searchable = true` adds a filter field to the popover. Arrow keys move the highlight, `Enter` activates it and `Escape` closes the popover.
- Multi dropdowns show `Select all` (for the current filter) and `Clear` actions by default. Set `Actions = false` to hide them.
- `Refresh(newValues)` replaces the item list and normalizes the current selection.

### Input

```lua
local name = section:Input({
    Title = "Nickname",
    Placeholder = "3-16 characters",
    Default = "Player",
    MaxLength = 16,
    Pattern = "[%w_]+",
    Validate = function(value)
        if #value < 3 then
            return false, "Use at least 3 characters"
        end
        return true
    end,
    ErrorMessage = "Invalid nickname",
    Flag = "nickname",
})
```

- `MaxLength` truncates defaults, programmatic `Set` values and typed input.
- Validation runs on focus loss and through `handle.Validate()`. When both are present, `Validate` runs first, then `Pattern` (anchored automatically as `^...$`). `Validate` returns `true`, or `false, message`.
- An invalid value is not committed. The row grows to display the error message and the field stays highlighted until corrected.
- `Set` updates the field and clears the error when the stored value changes; it never calls `Callback`. `GetError()` returns the current message or `nil`; `SetError(message)` sets or clears the error state manually.

### Slider

`Input = true` replaces the value label with an editable numeric field. It accepts decimals (including a comma separator), snaps to `Min`/`Max`/`Step` and restores the last valid value on invalid input.

Keyboard control works with or without `Input`: Left/Down and Right/Up step once, PageDown/PageUp move ten steps, and Home/End jump to the bounds.

### ColorPicker

The text field accepts `#RRGGBB`, short `#RGB`, `rgb(r,g,b)` with channels from 0 to 255, and `hsv(h,s,v)` with hue from 0 to 360 and saturation/value from 0 to 1. Values are displayed as hex. `Set` accepts a `Color3`; other values are ignored.

### Keybind

Click a keybind to start capture. Press `Escape` to cancel, `Backspace` or `Delete` to clear the binding to `nil`, or another key to bind it by name. The temporary input listener is released after capture, cancel, destroy or window teardown.

## Tabs, sections and sidebar

```lua
local tab = window:Tab({
    Title = "Settings",
    Subtitle = "Optional page subtitle",
    Icon = "settings",
})

local section = tab:Section({
    Title = "General",
    Opened = true,
    Columns = 2,
})
```

- `Tab` accepts `Title`, an optional `Subtitle` and an optional `Icon`. The first tab is selected automatically. Use `tab:Select()`, `tab:Section(config)` and `tab:Destroy()`.
- `Section` accepts `Title`, `Opened` (default `true`) and `Columns` (`2` creates a two-column grid). Use `section:SetOpen(open)`, `section:IsOpen()` and `section:Destroy()`.
- Sections are collapsible cards. Single-column rows are flat with hairline separators; two-column rows render as compact chips.
- The sidebar search matches component titles, descriptions, tabs and sections. Selecting a result switches to its tab, opens the section, scrolls to the row and briefly highlights it.
- The page title and optional subtitle come from the `Tab` config.

### Open button

`OpenButton` controls the floating draggable button that reopens a closed window.

```lua
local window = Frequency:CreateWindow({
    Title = "Example",
    OpenButton = { Title = "Open", OnlyMobile = true },
})
window.OpenButton:SetVisible(true)
```

- `OpenButton = true` (the default) shows the button with the window title.
- `OpenButton = false` disables it.
- `OpenButton = { Title?, OnlyMobile? }` sets a custom label; `OnlyMobile = true` shows it only when `UserInputService.TouchEnabled` is true.
- When enabled, `window.OpenButton` exposes `Instance`, `Window`, `SetVisible(visible)` and `Destroy()`. When disabled it is `nil`.

## Notifications and dialogs

### Notifications

```lua
Frequency:Notify({
    Title = "Saved",
    Content = "Settings were saved.",
    Type = "Success", -- Default, Success, Warning, Error, Info
    Duration = 4,
    CanClose = true,
})
```

- Up to four toasts are visible at once; older ones are dismissed as new ones arrive.
- `Duration` defaults to 4 seconds. Zero, negative or infinite durations keep the toast open until it is closed.
- `Notify` returns `{ Instance, Dismiss }`.
- History keeps the latest 100 entries in memory as `{ Id, Title, Content, Type, Timestamp, Dismissed }`.
- `Frequency:GetNotifications()` returns a copy of the history. `RemoveNotification(id)` removes an entry and dismisses its active toast; `ClearNotifications()` clears the history and visible toasts.

### Dialogs

```lua
local dialog = Frequency:Dialog({
    Title = "Confirm",
    Content = "Apply the new settings?",
    Icon = "circle-alert",
    Dismissible = true,
    Buttons = {
        { Title = "Cancel", Variant = "Default", Callback = function() end },
        { Title = "Apply", Variant = "Accent", Callback = function() print("applied") end },
    },
})
```

- `Dismissible` defaults to `true`. Clicking the scrim or pressing `Escape` closes a dismissible dialog.
- Button variants are `"Default"`, `"Accent"` and `"Danger"`. A disabled button is skipped by keyboard focus. Clicking a button closes the dialog, then calls its `Callback`.
- `Tab` and `Shift+Tab` move focus. `Enter` or `Space` activates the focused button. Focus returns to the previous window control when the dialog closes.

## Theming

```lua
local window = Frequency:CreateWindow({
    Theme = "Snow",
    Accent = Color3.fromRGB(20, 120, 220),
})
```

| Color | Carbon (default) | Snow |
| --- | --- | --- |
| Window | `#141413` | `#F4F2ED` |
| Accent | `#EDE0B4` | `#1C1B18` |
| Text | `#F5F3EE` | `#0B0C0E` |
| Sidebar | `#201E1B` | `#EEECE6` |

- `Theme.list()` returns `{ "Carbon", "Snow" }`. An unknown theme name emits a warning and falls back to `Carbon`.
- `Accent` must be a `Color3`; other values are ignored. `OnAccent` is chosen automatically from contrast against the accent color.
- Theme and accent are fixed when the window is created. There is no runtime theme editor in this version.
- Layout, typography, motion and the complete token tables are documented in [`docs/API.md`](docs/API.md).

## Configuration and persistence

Persistence is enabled per window by passing a non-empty `Folder` string. The file is stored at `Frequency/<Folder>.json` using the available `isfile`, `readfile` and `writefile` functions. Without a `Folder`, `window.Config` is `nil`; snapshot methods return `false` (and `ListConfigs()` returns `{}`).

```lua
local window = Frequency:CreateWindow({
    Title = "Saved Hub",
    Folder = "MyHub",
})

window:SaveConfig("default")
if window:LoadConfig("default") then
    print("loaded")
end
print(window:ListConfigs())
window:DeleteConfig("default")
```

- Flag changes are persisted with a 0.4 second debounce. `SaveConfig` and `DeleteConfig` write immediately, and destroying the window flushes any pending write.
- Stored values support booleans, finite numbers, strings, tables and `Color3`. Circular tables are rejected on encode; malformed entries are dropped on decode.
- The storage format is version 2: `{ version = 2, flags = ..., configs = ... }`. Version 1 files are migrated on load. Newer or invalid versions are rejected.
- `window:SaveConfig(name)` stores a snapshot of all current flags. `LoadConfig(name)` applies it through the store without calling interaction callbacks and resets undo history when undo is enabled. `ListConfigs()` returns sorted names.
- `ExportConfig()` returns a JSON string containing current flags and saved configs, even without `Folder`. Saved configs are only included when persistence is enabled.
- `ImportConfig(text, options)` validates JSON and schema versions and returns `false` without changing state on failure. Flags in the payload overwrite matching store flags; flags omitted from the payload stay unchanged. Saved snapshots overwrite configs with the same name; other saved configs are kept.
- `options` may disable parts with `{ Flags = false }` or `{ Configs = false }`. Passing `false` as the second argument skips flags only. Applying imported flags resets undo history when undo is enabled. Programmatic imports never call interaction callbacks.

## Optional features

### Command palette

```lua
local window = Frequency:CreateWindow({
    Title = "Hub",
    CommandPalette = true, -- Ctrl+K; also accepts "K", a key name string, or { Key = "K" }
})

window:RegisterCommand({
    Title = "Reload UI",
    Desc = "Reopens the window",
    Icon = "refresh-cw",
    Run = function()
        window:Close()
        window:Open()
    end,
})

window:OpenCommandPalette()
```

- `Ctrl+K` (or the configured key) toggles a palette built lazily on first use. It searches registered commands, tabs, titled components/sections and saved configs.
- Arrow keys move the selection, `Enter` runs the item, `Escape` closes the palette and clicking outside also closes it.
- Use `EnableCommandPalette(key?)`, `DisableCommandPalette()`, `OpenCommandPalette()`, `CloseCommandPalette()`, `ToggleCommandPalette()` and `IsCommandPaletteOpen()` to control it. `RegisterCommand` returns a handle with `Remove()`.
- Commands belong to a window, not the global `Frequency` table. Results are capped at 40 entries.

### Context menus

```lua
local menu = window:CreateContextMenu({
    Items = {
        { Title = "Copy", Icon = "copy", Callback = function() print("copy") end },
        { Title = "Disabled item", Disabled = true },
        { Title = "Clear", Desc = "Removes saved data", Icon = "trash-2", Callback = function() end },
    },
})

window:BindContextMenu(someButtonInstance, {
    Items = {
        { Title = "Open settings", Callback = function() window:SelectTab(1) end },
    },
})

menu:Open() -- or menu:Open(x, y)
```

- Menus are built lazily inside the shared overlay layer. Binding listens for right-click (`MouseButton2`) on the given instance.
- Items support `Title`, `Desc`, `Icon`, `Disabled` and `Callback` (`OnClick` is accepted as an alias).
- Use Up/Down arrows and `Enter` for keyboard navigation. `Escape` or clicking the scrim closes the menu.
- `CreateContextMenu(config)` returns a handle with `Open(x?, y?)`, `Close()`, `IsOpen()`, `SetItems(config)`, `SetOpen(open)` and `Destroy()`.
- `BindContextMenu(instance, config)` returns `{ Menu, Open, Close, Destroy }`. The binding is cleaned up when the window is destroyed.

### Undo and redo

```lua
local window = Frequency:CreateWindow({
    Title = "Undo",
    Undo = true, -- or a numeric history limit
})
window:EnableUndo(100)
window:Undo()
window:Redo()
if window:CanUndo() then
    print("undo available")
end
```

- Undo history is off by default. `EnableUndo(limit)` clears history and clamps the limit to 1-500 entries (default 50). `DisableUndo()` clears and disables it.
- Successful store changes are recorded from both interaction and programmatic `Set`. No-op writes are not recorded; a first-time tombstone write (`Set(flag, nil)`) counts as a change.
- `Undo()` and `Redo()` replay store changes without calling component interaction callbacks. `LoadConfig` and `ImportConfig` clear history when undo is active.
- History records one entry per changed flag. There is no window-level `ClearHistory` method.

### Resize, docking and bounds

```lua
local window = Frequency:CreateWindow({
    Title = "Dockable",
    Resizable = true,
    RememberBounds = true,
})
window:Dock("Left")
local x, y, w, h = window:GetBounds()
window:SetBounds(x, y, 760, 520)
window:SetResizable(false)
```

- `Resizable = true` adds a bottom-right drag handle. Sizes are clamped to 320-4096 px wide and 220-4096 px tall. On drag release the window snaps to edges within 24 px, keeping an 8 px viewport margin.
- `Dock(zone)` accepts `"Left"`, `"Right"`, `"Top"`, `"Bottom"`, `"Full"` and `"Center"`.
- `GetBounds()` returns `x, y, width, height`, or `nil` when no camera or viewport is available. `SetBounds(x, y, width, height)` validates finite numbers, clamps sizes and stores bounds when `RememberBounds` is enabled.
- `RememberBounds = true` saves normalized bounds in the store under the internal flag `_freq_bounds`, including inside saved configs. Bounds are restored on the next window creation.
- Docking applies to a single window. Multi-window tiling, minimize/maximize buttons and layout groups are not implemented.

### Motion

```lua
local window = Frequency:CreateWindow({
    Title = "Motion",
    Motion = "Fast", -- Default, Fast, Slow, Instant
})
window:SetMotion("Slow")
window:SetMotion({
    Scale = 0.5,
    Duration = 1,
    Disabled = false,
    EasingStyle = Enum.EasingStyle.Quad,
    EasingDirection = Enum.EasingDirection.Out,
})
```

- Built-in presets are `Default`, `Fast`, `Slow` and `Instant`. Each scales duration and may disable motion.
- A table preset accepts `Scale`, `Duration`, `Disabled`, `EasingStyle` and `EasingDirection`. `Scale = 0`, `Disabled = true` or `LowPower = true` applies property changes immediately.
- The window motion object drives window open/close animations and Button/Toggle transitions. Other fixed-duration effects keep their own timing.

### Localization

```lua
Frequency:RegisterLocale("pt-BR", {
    select = "Selecionar…",
    selectedCount = "%d selecionados",
    search = "Buscar…",
    selectAll = "Selecionar tudo",
    clear = "Limpar",
    invalidValue = "Valor inválido",
})
Frequency:SetLocale("pt-BR")
print(Frequency:GetLocale())
```

- `RegisterLocale(code, strings)` adds or merges keys and returns `true`. `SetLocale(code)` switches languages and returns `false` for unknown codes. `GetLocale()` returns the active code.
- Lookup falls back from the active language to English, then to a supplied fallback string, then to the key name.
- Translation currently covers Dropdown labels/actions/search, Input validation defaults and Command Palette strings. Sidebar labels, static component labels, notifications and context menu text are not fully translated. Calling `SetLocale` affects strings rendered afterwards; existing components are not re-rendered.

### Strict mode and statistics

```lua
Frequency:SetStrict(true)
local stats = Frequency:Stats()
print(stats.Windows, stats.Open, stats.Tabs, stats.Components, stats.Connections, stats.Notifications)
```

- Strict mode is off by default. When enabled, unknown config keys emit `warn` for Slider, Input and Dropdown. Other component types do not check option names yet.
- `Stats()` reads current state on demand and returns counts for `Windows`, `Open`, `Tabs`, `Components`, `Connections` and `Notifications`.

## API reference

### `Frequency`

| Member | Description |
| --- | --- |
| `Frequency.Version` | Library version (`"1.0.0"`). |
| `CreateWindow(config)` | Creates and returns a window handle. |
| `Notify(config)` | Shows a toast; returns `{ Instance, Dismiss }`. |
| `Dialog(config)` | Opens a modal dialog; returns a handle with `Instance` and `Close()`. |
| `RegisterIcons(map)` | Adds or replaces icon names with asset IDs or URLs. |
| `SetStrict(enabled)` | Enables or disables unknown-option warnings. |
| `RegisterLocale(code, strings)` / `SetLocale(code)` / `GetLocale()` | Localization helpers. |
| `GetNotifications()` / `RemoveNotification(id)` / `ClearNotifications()` | Notification history management. |
| `Stats()` | Returns runtime counts. |
| `Destroy()` | Destroys all windows and the shared overlay layer. |
| `windows` | Array of live window handles. |

### Window configuration

| Field | Default | Notes |
| --- | --- | --- |
| `Title` | `"Frequency"` | Window title and default open-button label. |
| `Version` | `"v1.0.0"` | Rendered as a titlebar pill using `tostring`; cannot be hidden with `false`. |
| `Size` | `UDim2.fromOffset(760, 520)` | Base size, scaled down to fit the viewport. |
| `Theme` | `"Carbon"` | `"Carbon"` or `"Snow"`. |
| `Accent` | theme default | Optional `Color3`. |
| `Icon` | logo | Built-in icon name, asset ID or URL. |
| `LowPower` | `false` | Skips animations. |
| `ToggleKey` | `Enum.KeyCode.RightShift` | Key name, `KeyCode`, or `false` to disable. |
| `OpenButton` | `true` | `false`, `true`, or `{ Title?, OnlyMobile? }`. |
| `Folder` | `nil` | Non-empty string enables snapshot persistence. |
| `Motion` | `"Default"` | Motion preset name or table. |
| `Resizable` | `false` | Adds a resize drag handle. |
| `RememberBounds` | `false` | Persists bounds through the store flag `_freq_bounds`. |
| `Undo` | off | `true` or a numeric history limit enables undo history. |
| `CommandPalette` | off | `true`, a key name/KeyCode, or `{ Key = ... }` enables the palette. |

### Window handle

| Area | Members |
| --- | --- |
| Lifecycle | `Open()`, `Close()`, `Toggle()`, `IsOpen()`, `Destroy()`, `OnOpen(fn)`, `OnClose(fn)`, `OnDestroy(fn)` |
| Navigation | `Tab(config)`, `SelectTab(indexOrTab)` |
| Flags | `GetFlag(flag)`, `SetFlag(flag, value)`, `OnFlag(flag, fn)` |
| Configs | `SaveConfig(name)`, `LoadConfig(name)`, `ListConfigs()`, `DeleteConfig(name)`, `ExportConfig()`, `ImportConfig(text, options?)` |
| Undo | `EnableUndo(limit?)`, `DisableUndo()`, `Undo()`, `Redo()`, `CanUndo()`, `CanRedo()` |
| Geometry | `SetResizable(bool)`, `GetBounds()`, `SetBounds(x, y, w, h)`, `Dock(zone)` |
| Palette | `RegisterCommand(config)`, `EnableCommandPalette(key?)`, `DisableCommandPalette()`, `OpenCommandPalette()`, `CloseCommandPalette()`, `ToggleCommandPalette()`, `IsCommandPaletteOpen()` |
| Menus | `CreateContextMenu(config)`, `BindContextMenu(instance, config)` |
| Motion | `SetMotion(preset)` |
| Fields | `Instance`, `Root`, `Panel`, `Scale`, `Titlebar`, `Body`, `Theme`, `Store`, `Config`, `Motion`, `LowPower`, `ToggleKey`, `Tabs`, `SelectedTab`, `Sidebar`, `Overlay`, `ContentArea`, `OpenButton`, `Resizable`, `Commands` |

For full field lists, signal semantics and internal handle properties, see [`docs/API.md`](docs/API.md) (Portuguese) or the source in `src/`.

## Performance

Frequency UI has no per-frame loops. The source contains no `RenderStepped`, `Heartbeat` or `Stepped` connections; updates are driven by input events, property changes and tweens.

- Each window creates one global input listener and one camera listener, both tracked and disconnected by `Destroy()`. Search, hover and controls use local event connections. Drag, key capture and popover keyboard listeners exist only while active.
- Popovers, command palette UI, context menu UI, dialog UI and toasts are created on demand.
- Collapsed sections hide their body. Tabs keep their content frames and toggle visibility instead of rebuilding controls.
- Notification history is capped at 100 entries and visible toasts at 4. Undo history is capped at 500 entries per store when enabled.
- `LowPower = true` and `Instant` motion assign properties directly instead of creating tweens.
- The single-file bundle is currently 186,332 bytes. The build enforces a 200,000-byte size gate and uses a tokenizer-based minifier that shortens local identifiers and common aliases.

No FPS or memory benchmark is claimed here. Measure on your target devices if performance is critical.

## Building and testing

Requirements: Windows PowerShell 5.1+ and the Luau CLI (`luau`, `luau-compile`). The build script bundles `src/` and minifies the dist output. `build/` is git-ignored.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build.ps1 -Mode dist
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build.ps1 -Mode test
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build.ps1 -Mode smoke
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build.ps1 -Mode demo

luau build\tests.luau
```

- `dist` builds and size-checks `dist/FrequencyUI.lua`.
- `test` bundles the pure Luau unit tests into `build/tests.luau`.
- `smoke` and `demo` bundle `tests/live/Smoke.luau` and `examples/DemoHub.luau` with the compiled library embedded.
- Unit tests cover the pure modules (`Signal`, `Util`, `JSON`, `Store`, `State`, `Config`, `Theme`, `Icons`, `KeyCapture`, build output, `Motion` and `Locale` inside the feature tests).
- Live behavior such as window lifecycle, components, overlays and keyboard flows is exercised by `tests/live/Smoke.luau` in Roblox and visually by `examples/DemoHub.luau`. These scripts require a Roblox environment and are not run by `luau build\tests.luau`.
- Syntax-check generated files with `luau-compile --null -O0 build\tests.luau` (or `dist\FrequencyUI.lua`).

## Project layout

```text
src/
  Init.lua                  public entry point and Frequency methods
  Core/                     Signal, Util, JSON, Store, State, Config, Theme,
                            Motion, Locale, Icons, New, Host, KeyCapture
  UI/                       Window, Tab, Section, Row, Sidebar, Search, Overlay,
                            OpenButton, CommandPalette, ContextMenu
  Components/               Button, Toggle, Slider, Dropdown, Input, Keybind,
                            ColorPicker, ProgressBar, Paragraph, Divider, Space
  Overlays/                 Layer, Notify, Dialog
tools/build.ps1             bundler, minifier and size gate
examples/DemoHub.luau       interactive demo hub (not bundled into dist)
tests/                      pure Luau tests and tests/live/Smoke.luau
docs/API.md                 detailed API reference (Portuguese)
assets/preview.png          screenshot of the DemoHub on the Carbon theme
dist/FrequencyUI.lua        committed single-file build
```

## Limitations

- Theme and accent are fixed when the window is created; there is no runtime theme editor.
- Lists are not virtualized. Large collections should be split into sections or kept in custom UI; dropdowns filter and reposition rows without virtualizing.
- There is no visual UI inspector. Use `Frequency:Stats()`, `SetStrict(true)` and the exported handles for debugging.
- Docking is per window: zones and edge snapping only, without multi-window tiling, minimize/maximize buttons or layout groups.
- Notification history is API-only; no history panel is included.
- Localization is partial, covering Dropdown, Input validation defaults and Command Palette strings. Existing components are not re-rendered when the language changes.
- Strict option checks cover Slider, Input and Dropdown only.
- ColorPicker accepts RGB and HSV as text input only; there are no separate RGB/HSV slider views.
- The titlebar version pill is always rendered; `Version` cannot be hidden.
- There are no tagged releases or CI artifacts. `dist/FrequencyUI.lua` is committed directly.

## Credits

- Icon names and artwork follow the [Lucide](https://lucide.dev/) icon set. Licenses and asset notices are listed in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

## License

[MIT](LICENSE)
