# Addon architecture

The TOC explicitly orders modules; these directories are part of the installed
addon and must retain their case and relative paths.

- **core/Core.lua** — WoW APIs, scanning and cache management, transfer planning,
  event and slash-command handling.
- **core/TransferQueue.lua** — one-in-flight, confirmation-based transfer engine.
- **core/Controller.lua** — application actions, recipe and tracker queries,
  minimap saved position, and view notification interface. It creates no WoW
  UI frames. Views pass plain values and records.
- **ui/Theme.lua** — the original color palette, shared textures, font sizes
  and named text-color markup. This is the starting point for redesigning
  presentation without editing transfer logic.
- **ui/Typography.lua** — deferred, coalesced glyph refresh on resolution and UI-scale changes.
- **ui/Widgets.lua** — reusable tab, dropdown and button widgets. Callbacks are
  provided by the view; widget factories do not read saved application data.
- **ui/Minimap.lua** — minimap button, dragging, tooltip, and restoration of its
  account-wide location through the controller.
- **ui/GUI.lua** — main and settings windows, layout, rendering and UI event
  adapters. The view attaches its existing public callbacks to the controller.

The controller connects the data layer to presentation via NotifyView. Core does
not refer to named GUI frames or RPReagentAgentGUI. Existing transfer progress
notifications are forwarded to the attached view. No saved-variable names or
transfer semantics change in this refactor.

The GUI still owns local control state and some saved-variable bindings, and its
large tab layouts have not yet been split into individual view files. Further
decomposition should be done in small, tested increments.

Tests: run the Python release suite, Lua transfer suite, and Lua layer suite from
the repository root. The layer suite uses mock frames and checks load order,
queries, appearance tokens, view callbacks, and rendering entry points. Actual
WoW rendering and server interaction still require in-game testing.
