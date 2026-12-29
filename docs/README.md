# RP Reagent Agent user guide

[Project README](../README.md) · [Architecture](architecture.md) · [Versioning and releases](releasing.md)

## Transfers

1. Open your personal bank or Warband Bank.
2. Open the manager with /rpra and select Transfers.
3. Choose the bank type and profession (All Professions includes every profession).
4. Expand the expansion and trade-good sections and select the categories to include. Use Select All or Clear All to change a whole group.
5. Review the preferences and click Deposit Reagents or Withdraw Reagents.
6. Wait for the transfer summary before starting another operation.

Auto-open with Bank opens the manager when the bank opens. Exclude Soulbound and Warbound is enabled by default and remembered per character; it applies to general transfers, not recipe-specific withdrawals.

## Recipes

Open each character's profession window to populate its recipe cache. In Recipes, choose a character, profession and expansion. Search and filter by recipe or collection status, or show selected recipes only. Select recipes and enter the desired number of crafts (blank means one).

Check Reagents reports material availability for the selected recipes. Withdraw Reagents requires bank access. Enable Withdraw exact amounts only to limit withdrawals to the requested crafting quantities; otherwise available matching reagents may be withdrawn in bulk. Recipe selection and quantities can persist between sessions.

Cached recipes for another character are not a live view of that character's profession. Open the profession on that character again to refresh the cache.

## Inventory

Use Scan to record the current character's reagents. Automatic scans also occur on login and relevant inventory or bank events. Search by reagent name and expand character and storage sections to inspect recorded quantities. Last scanned timestamps indicate freshness. Open the bank when refreshing bank holdings.

Clear Current and Clear All remove recorded inventory data, not actual items. Cached holdings on offline characters can be stale; this is not a live account-wide inventory service.

## Settings

Right-click the minimap button to open settings. Alt-drag the minimap button to reposition it. The UI Scale setting adjusts the manager from 50% to 150%; Reset to Default restores the default scale. Fonts refresh after resolution or UI-scale changes.

## Transfer safety and troubleshooting

All transfer actions share one queue. Only one transfer is in flight at a time; source and destination changes must confirm movement before the next transfer. The default minimum delay after confirmation is 500 ms. Use /rpra interval followed by a value between 500 and 5000 to adjust pacing.

The queue stops on locked or changed sources, unavailable banks, occupied cursors, no eligible destination, combat, game errors or a five-second confirmation timeout. It does not automatically retry unconfirmed moves. Withdrawals prefer the reagent bag, with ordinary-bag fallback when appropriate. An explicitly rejected reagent-bag placement can fall back only while the original item remains on the cursor.

Cancel stops future transfers; an already submitted move may still complete. Inspect your bags and bank before restarting a stopped transfer. Progress counts confirmed movement rather than attempted moves.

If recipes are missing, reopen the relevant profession. If inventory counts are stale, log in to the relevant character and scan again with its bank open. If transfers repeatedly stop, inspect the reported error, clear the cursor safely, check available bag space and consider increasing the interval.

## Saved data

- RPReagentAgentDB: per-character settings and recipe selections.
- RPReagentAgentTrackerDB: account-wide inventory and recipe caches and shared preferences.

Back up SavedVariables before resetting them. The fork uses separate names from ReagentBankManager.

## Developer checks

From the repository root, enable the version hook with `git config --local core.hooksPath .githooks`, then run:

```sh
python -m unittest discover -s tests -p "test_*.py"
lua tests/transfer_queue_test.lua
lua tests/layers_test.lua
python scripts/validate_release.py --package
```

The suites cover release metadata, mocked transfer confirmations and failure paths, and presentation-layer integration. Live acceptance checks should include personal and Warband Bank deposits and withdrawals, incompatible reagent-bag fallback, cancellation, bank closure, full bags, recipe quantities, cross-character inventory refresh and resolution changes. Record the client build and results; automated tests do not replace these checks.

See [architecture](architecture.md) for module responsibilities and [releasing](releasing.md) for packaging and publishing.
