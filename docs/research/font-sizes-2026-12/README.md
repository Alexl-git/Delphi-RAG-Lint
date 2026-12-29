# Sizes of the letters of common fonts, measured 28 December 2026

`sizes.tsv` holds 87 fonts: the height of `x` and `H` in pixels for each font height from 6 to 32 pixels. The rules `font-too-small-to-read`,
`font-size-not-in-font` and `font-not-made-for-size` and the report `font-report` take a font from it that is not on the PC. Bitmap fonts always
come from it, because their files hold other sizes at other screen settings. `make-unit.ps1` turns it into `DRagLint.Report.FontSizeTable.pas`.

## How it was measured

`measure.ps1` draws each letter with GDI into a black and white bitmap, without smoothing, and counts the rows with ink. The heights of `x` and `H` are the same
with grey smoothing and with ClearType; that was compared for Tahoma, Segoe UI, Calibri, Courier New, Arial, Times New Roman and Consolas. The font height is the negative
`Font.Height` of Delphi, so 11 pixels are 8 points at 96 dpi, 13 at 120, 16 at 144 and 21 at 192.

Stroke and sample width are measured at a large size and given in thousandths of the font height. PC: Windows 11, build 26300.
Not on that PC, so loaded from their open font files for the measurement only: Arimo, Caladea, Carlito, Cousine, Lato, Open Sans, Roboto, Tinos
(repository google/fonts). No font file is in this repository. Not measured: Meiryo UI and other fonts of optional Windows features.

No measured font gives a range of sizes in its OS/2 table, although OpenType has fields for it. So which sizes a font is made for is read from its name and its strokes.

## The limit

The small letters of Tahoma at 8 points are 6 pixels high at 96 dpi. That is the limit; lower is reported.

* Microsoft, "Fonts" in the Windows user experience guidelines: "use the 8 point MS Shell Dlg 2 pseudo font, which maps to Tahoma"; "For Segoe UI, use a 9 point font size or larger".
  <https://learn.microsoft.com/windows/win32/uxguide/vis-fonts>
* Microsoft, "Typography in Windows": at least 12 pixels for regular and 14 for semibold text. <https://learn.microsoft.com/windows/apps/design/style/typography>
* Legge and Bigelow, "Does print size matter for reading?", Journal of Vision 11(5):8, 2011: fluent reading begins at letters of about 0.2 degrees. <https://doi.org/10.1167/11.5.8>

6 pixels at 96 dpi are 1.6 mm, which is 0.2 degrees at 45 cm. All three sizes Microsoft names have small letters of 6 pixels.

| 96 dpi, height of x | 7 pt | 8 pt | 9 pt | 10 pt | 11 pt |
|---|---|---|---|---|---|
| Tahoma | 5 | 6 | 7 | 7 | 8 |
| Segoe UI | 5 | 6 | 6 | 7 | 8 |
| Calibri | 4 | 5 | 6 | 6 | 7 |
| Courier New | 4 | 5 | 6 | 6 | 6 |
| Consolas | 4 | 6 | 6 | 6 | 7 |
| Times New Roman | 5 | 5 | 6 | 6 | 7 |

A pixel at 96 dpi is a coarse measure: 8 point Calibri and 7 point Tahoma are both 5. That is what the user sees.