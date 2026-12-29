# RP Reagent Agent

A World of Warcraft Retail reagent-management addon forked from [ReagentBankManager](https://www.curseforge.com/wow/addons/reagentbankmanager) by Lil_Shorty, under the MIT license. The baseline was the installed release with TOC version 2.2.11 and interface 120107.

## What's different

- Deposits, withdrawals and recipe withdrawals share one transaction queue.
- At most one transfer is in flight. The queue waits until source and destination inventory state confirms movement, then waits at least 500 ms before the next operation.
- Withdrawals prefer the reagent bag for eligible items, falling back to ordinary bags when needed. An explicitly rejected reagent-bag placement can use a normal bag only while the original item remains on the cursor.
- Locked or changed sources, unavailable banks, occupied cursors, no eligible destinations, other game errors, combat and five-second confirmation timeouts stop the queue; no automatic retries of unconfirmed moves.
- Progress and final counts reflect confirmed stacks and quantities. Cancelling stops future transfers, but a transfer already sent to the game may still complete.
- A charcoal and gold interface with antique-bronze selection accents, matching RP Emote Menu's settings style.
- Window fonts refresh automatically after display resolution or UI-scale changes, without changing the chosen addon scale.
- Persistent bank preferences use on/off switches; existing expansion, profession, trade-good and recipe selections retain checkboxes.
- **Exclude Soulbound and Warbound** (enabled by default, remembered per character) skips bound items during general deposit and withdrawal. Recipe-specific withdrawals are unaffected.

## Installation

Extract the installable ZIP from a GitHub Actions build or GitHub release into Retail Interface/AddOns. You can also run `python scripts/validate_release.py --package` locally. Disable the original ReagentBankManager addon before using the fork. The fork uses separate SavedVariables; existing settings and cached recipes are not automatically imported.

Open with `/rpra` or `/rpreagentagent`. Click Deposit Reagents or Withdraw Reagents as usual. Click Cancel during a transfer or use `/rpra cancel`. Use `/rpra interval 500-5000` to configure the minimum post-confirmation delay in milliseconds (default 500).

## Development

Enable the commit-count version hook once per clone: `git config --local core.hooksPath .githooks`. See [versioning and releases](docs/releasing.md) for details.

The installable addon source is in `RPReagentAgent/`. Game integration and application actions live in `core/`; presentation, shared widgets and theme tokens are in `ui/`; runtime textures are in `media/`. The application does not depend on WoW frame objects for its domain queries. See [architecture](docs/architecture.md). From the repository root, run:

    python -m unittest discover -s tests -p "test_*.py"
    lua tests/transfer_queue_test.lua
    lua tests/layers_test.lua

The regression suite uses mocked WoW APIs. It checks asynchronous confirmations, pacing, failures and timeouts, cancellation, bank access loss, locks, cursor safety, full destinations, withdrawals and recipe quantities. Live Warband Bank behavior must still be verified in game. The exact Blizzard server limits are not known.

Original copyright and MIT license attribution are retained in LICENSE.
