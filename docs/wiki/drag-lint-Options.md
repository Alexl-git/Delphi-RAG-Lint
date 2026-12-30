# drag-lint Options

The plugin's settings dialog for drag-lint: lets you browse and toggle the
lint rule catalog. Reach for it to see which rules exist, which are on by
default, and which have an auto-fix, and to change what is enabled.

## Running it from the CLI
The dialog itself is in-process (no CLI shell-out), but it loads its rule
catalog by running:
```
drag-lint rules --json
```
The equivalent standalone command, with the same catalog:
```
drag-lint rules [--json] [--category <name>] [--rules-dir <dir>]
```
As loaded by this dialog, the catalog has 897 rules, 168 of them fixable,
433 on by default, across 23 categories.

## Reaching it in the IDE
drag-lint > drag-lint Options...

The list of rules is at three places, and they are the same page:

* RAD Studio: Tools > Options > Third Party > drag-lint > **Lint rules** (2.11)
* RAD Studio: the tab **Lint Options** of the drag-lint panel
* [DL Console](dl-console): Settings > **Lint rules** (2.11)

## What it needs
Not documented as needing an index -- the feature map marks this row's
Index column "n/a" and its Mechanism "in-process". It needs the rule
catalog files that `rules --json` reads; it does not need a project
database.

## Example
Illustrative only: opening drag-lint > drag-lint Options... shows the
full 897-rule catalog, grouped by its 23 categories, with a toggle per
rule and a marker for which of the 168 fixable rules have an auto-fix.

## When the settings file cannot be read, or somebody else changes it (2.8)
This holds for every page that keeps values in a file: the Lint Options tab
(`drag-lint-lint.json`), Tools > Options > Linter (`drag-lint.json`), AI
description (`settings.json`), and the Settings tab of DL Console.

* **The file cannot be read.** A strip at the top of the page names the file
  and the reason: the program that holds it, or line and column of a typing
  error. The fields are switched off and nothing is written. Press **Try
  again** when the file is free or corrected.
* **Another program changed other parts of the file** while the page was open:
  Save keeps that change and writes only the values of the page.
* **Another program changed the same values:** Save asks. No writes nothing
  and keeps what you typed; Yes replaces them.
* **Another project became active:** Save writes nothing and says so. Press
  Reload to see the settings of the active project.
* **The name of another existing profile is typed into the profile box:** Save
  asks before it replaces that profile.

Save keeps every member of the file that the page does not show: saved naming
presets, comments, and in a profile for example `exclude_paths`, `disallowed`
and `params`.

A source file that the engine could not open during a run started by the plugin
is one line in the Messages window, not a finding. The same holds for
`drag-lint.json` and a workspace file: while they cannot be read, the plugin
writes the project into no other index and does not offer to register it.

## Inline markers and severity icons (on by default)
The editor shows a coloured marker in the gutter for each finding, and a
severity icon on each row of the Diagnostics panel. All four severities are on
by default: errors, warnings, hints and info. Info is the most common severity
(about half of all findings on a typical project), so a file can look busy.
That is intended: false positives are fixed in the rules rather than by
hiding a whole severity.

To turn markers off, open the Tools menu, Options, Third Party, drag-lint, Linter page,
group "Inline Markers":

* untick "Show info inline" to hide only info markers;
* untick "Show hints inline" or "Show warnings inline" or "Show errors inline"
  to hide that severity;
* untick "Enable inline markers (gutter + underline)" to hide all of them.

To silence one noisy rule instead of a whole severity, switch it off in
the page Lint rules (above) or review the line
with a `dl:ok` marker.

A value you saved earlier wins over the default. The default only applies to
an installation with no stored value, so if info markers are still missing on
a machine that ran an older plugin and ever pressed OK in the Options page,
tick "Show info inline" once. The stored value lives at
`HKCU\Software\drag-lint\DelphiPlugin\ShowInfoInline` (0 = off, 1 = on).
