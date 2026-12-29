# RP Reagent Agent

**RP Reagent Agent** helps Retail World of Warcraft players organize crafting reagents, plan recipes, and find materials across characters.

## Features

- Deposit and withdraw reagents from the personal bank or Warband Bank using expansion, profession and trade-good filters.
- Plan crafting quantities and check or withdraw the required materials for selected recipes.
- Search cached reagent inventories across characters.
- Confirmation-based transfers with configurable pacing, progress and cancellation.
- Reagent-bag priority with ordinary-bag fallback.
- Charcoal and gold interface with antique-bronze selection accents, collapsible filters and persistent preferences.

## Installation

Download an installable ZIP from [GitHub Releases](https://github.com/bblackmoor/RPReagentAgent/releases) when available, or use a successful GitHub Actions build. Extract the inner addon folder to:

```text
World of Warcraft/_retail_/Interface/AddOns/RPReagentAgent/
```

Alternatively, copy the inner RPReagentAgent folder from the source repository. Enable the addon at character selection. The TOC declares Retail interface 120107. Disable the original ReagentBankManager addon; its saved settings and recipe cache are not automatically imported.

## Using RP Reagent Agent

Type `/rpra` or click the minimap button to open the manager. Right-click the minimap button for settings.

- **Transfers:** Open the appropriate bank, choose filters and deposit or withdraw matching reagents.
- **Recipes:** Open a profession window to cache recipes, then select recipes and crafting quantities to check or withdraw materials.
- **Inventory:** Search recorded reagent quantities across characters and refresh the current character with Scan.

See the [user guide](docs/README.md) for detailed instructions and limitations.

## Commands

| Command | Action |
| --- | --- |
| `/rpra` | Toggle the manager |
| `/rpra help` | Display command help |
| `/rpra check` | Check reagents for selected recipes |
| `/rpra selected` | List saved selected recipe IDs |
| `/rpra clear` | Clear saved recipe selections |
| `/rpra cancel` | Stop future queued transfers |
| `/rpra interval 500-5000` | Set minimum post-confirmation delay in milliseconds (default 500) |

The long alias `/rpreagentagent` supports the same commands.

## Development

See [architecture](docs/architecture.md), [versioning and releases](docs/releasing.md), and the [changelog](CHANGELOG.md). Live client verification is still required; mocked tests cannot establish Blizzard server limits or guarantee bank behavior.

---

**AI disclaimer:** AI-assisted tools were used to generate and modify code and documentation. The project maintainer is responsible for reviewing, testing and approving the resulting work.

RP Reagent Agent is a fork of [ReagentBankManager](https://www.curseforge.com/wow/addons/reagentbankmanager) by Lil_Shorty, based on the installed upstream release with TOC version 2.2.11.

Copyright (c) 2026 Lil_Shorty (original work) and bblackmoor (modifications).

Licensed under the [MIT License](LICENSE).

Source: [bblackmoor/RPReagentAgent](https://github.com/bblackmoor/RPReagentAgent)
