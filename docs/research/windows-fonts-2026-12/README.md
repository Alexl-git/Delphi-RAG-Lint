# Fonts of Windows and Office, read 2026-12-25

`fonts.tsv` says for each font family name where it comes from. The font rules (`docs\wiki\font-rules.md`) and the column "comes from"
of `font-report` use it. Every row was read from a page of Microsoft or, for a few style names, observed on a Windows 11 PC; the
column `source` says which. What no page says is `unknown`. Nothing was filled in from memory.

This is a list of facts for a lint rule. It is not legal advice.

## Columns

| Column | Values |
|---|---|
| name | the family name as an application uses it; a style that GDI shows as a family of its own (`Segoe UI Semibold`) has its own row |
| origin | `windows-10` in every Windows 10 and 11; `windows-11` in the base list of Windows 11 only; `optional` in an optional feature; `office` listed for Office or its cloud fonts only; `microsoft` in Microsoft's font library, but in none of these lists; `system` names Windows itself resolves (`MS Shell Dlg`, bitmap fonts), and `Default`, the default font of the VCL |
| first_windows | the first of the two lists that has it: 10 or 11 |
| optional_feature | the name of the feature |
| office | `yes` in an Office product, `cloud` downloaded by Office on demand |
| licence | `OFL` where a page of Microsoft says so, else unknown |
| vendor | the owner or maker named on the page of the font |
| files | file names, separated by `;` |
| source, read | page and date |

## Pages

| Page | Its own date |
|---|---|
| https://learn.microsoft.com/en-us/typography/fonts/windows_10_font_list | 2024-03-18, describes version 2004 |
| https://learn.microsoft.com/en-us/typography/fonts/windows_11_font_list | 2022-06-16 |
| https://learn.microsoft.com/en-us/typography/fonts/font-faq | 2024-11-19 |
| https://support.microsoft.com/en-us/office/fonts/cloud-fonts-in-office | 2025-03-12 |
| https://learn.microsoft.com/en-us/typography/font-list/ and 339 pages of single fonts | each its own |
| https://learn.microsoft.com/en-us/windows/win32/intl/using-ms-shell-dlg-and-ms-shell-dlg-2 | |

## What the font FAQ says

* **Naming a font.** "Any application installed on your Windows computer has access to these fonts". A form that names Segoe UI
  distributes nothing.
* **Shipping a font file.** "you may not redistribute the Windows fonts. You may not copy them to other computers or servers". Rights
  beyond that come from the owner of the font; for many of them the page names Monotype.
* **Embedding.** The embedding permissions "relate to embedding fonts in documents only, not embedding fonts in games, apps and devices".
  A PDF may hold a font when the program that writes it follows the embedding flags of the font.
* **Fonts of other products**, Office too: "review the license agreements that accompany those applications".

## Not known

* What the server editions of Windows, and Office 2019 or 2021 without Microsoft 365, install. No page lists it.
* Which build of Windows 10 brought a font that was added during its life. Such a font counts as Windows 10.
* The maker of about 190 names.

## Changing the table

1. Edit `fonts.tsv` with source and date.
2. Run `make-unit.ps1` in this folder. It writes `src\report\DRagLint.Report.FontList.pas`.
3. Run `tests\battery.bat run --include v280fontlic28`. A test compares the table with the unit.
