# QuickUI Cheat Sheet Order Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Match the approved, aligned, case-insensitive alphabetical category grid.

**Architecture:** Sort only the copied QuickUI category metadata, then assign fold keys in row-major order. Reuse the current three-row, fixed-width renderer and popup filter. Manually moving `COC` after `Claude` would match today's order but would not sort categories added later.

**Tech Stack:** Legacy Vimscript, Vim QuickUI, existing headless Vim tests.

**Spec:** The approved grid in chat, transcribed in the test data below.

## Global Constraints

- Keep the current category labels, shortcut contents, three-row layout and existing navigation, search, fold-all and close controls.
- Scope the new category order and indexing to QuickUI. Do not change WhichKey or real Vim mappings. No Git commit or push is requested for this change.

## Review Focus

- `COC` sorts between `Claude` and `Codex`, regardless of capitalization.
- At a terminal width of 180 columns, the category labels fit and each column starts at the same offset on successive rows. At narrower widths, preserve the existing clipping rules.
- Each displayed key toggles its corresponding section; the number keys start at `0`.
- Preserve search and popup controls when adding category keys by excluding keys the popup already uses.

### Task 1: Index and sort the QuickUI categories

**Files:** `vimrc` (`QuickuiInstallKeyMapMenus()`, `QuickuiBuildKeyMapCheatsheet()`, `QuickuiOpenKeyMapCheatsheet()`); `tests/test_vimrc_functions.vim` (`s:CheatsheetCategories()`). No new interfaces.

- [x] **Write the regression check.** Assert the rendered layout at `&columns = 180`, restoring the previous width after the test. Retain the test that unfolds and refolds every category and checks the expanded headers.

```text
[a]+ AsyncRun           [b]+ AutoVerilog        [c]+ Bookmarks          [d]+ Claude             [e]+ COC                [f]+ Codex              [i]+ General
[m]+ Git                [o]+ InterestingWords   [p]+ Markdown           [s]+ NERDCommenter      [t]+ NERDTree           [u]+ Pi Agent           [v]+ QuickUI
[w]+ Search             [y]+ TigerVNC           [0]+ Vimspector         [1]+ Vista              [2]+ VisualMulti        [3]+ WhichKey
```

- [x] **Verify red.** `vim -Nu NONE -n -i NONE -es -S tests/test_vimrc_functions.vim`, with stdout redirected to a regular file, failed the layout assertion against `3a658ed` as expected.
- [x] **Implement.** Sort the QuickUI deep copy by case-insensitive category label. Assign `abcdefimopstuvwy0123456789` when opening the cheat sheet; prompt users to use the displayed fold keys. The renderer and filter remain unchanged.
- [x] **Verify green.** The functions, shortcut-context, and Vimspector suites passed. `test_vimrc_configuration.vim` produced the same existing failures. `git diff --check` passed; no Vim mapping definitions changed.

## Execution notes

- Ruling: Keep Git in alphabetical order — the preview omitted it, but sorting must retain all categories — indices after General shift one cell from the preview.
- Ruling: Test at 180 terminal columns — the popup margins cause the longest label to clip at 158 — narrower rendering retains its existing behavior.
- Final review: Author self-review of the uncommitted diff; no independent reviewer was available.
