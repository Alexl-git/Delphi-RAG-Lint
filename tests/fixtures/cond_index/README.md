# cond_index -- conditional-define-aware indexing fixture (1.67, SPEC-COND-INDEX)

Written by lane COND-EXT, read by every COND-* runner.

| file | what |
|---|---|
| `lib\LibUnit.pas` | `{$IFDEF PROJ_X}` method; `{$I libcfg.inc}`; `{$IFDEF MSWINDOWS}`; `{$IF Defined(PROJ_Z) and (CompilerVersion >= 37)}`; self `{$DEFINE LOCAL}` / `{$IFDEF LOCAL}`; `{$UNDEF PROJ_Q}` before `{$IFDEF PROJ_Q}`; `{$IFDEF PROJ_W}{$I libextra.inc}` (an include no fixture project activates) and, inside it, `{$IF Declared(TLibMarker)}` (a `Declared()` argument is no define: never stored) |
| `lib\libcfg.inc` | tests `PROJ_Y`, defines `LIB_HAS_Y` |
| `lib\libextra.inc` | tests `EXTRA_SYM`, defines `LIB_EXTRA` (reached only through an inactive `{$I}`) |
| `lib\LibPlain.pas` | no user conditional (one `{$IFDEF MSWINDOWS}`) |
| `lib\LibUser.pas` | uses LibUnit, no conditional |
| `ProjA.dproj` / `.dpr` | Win32 Debug, defines `PROJ_X;PROJ_Q` |
| `ProjB.dproj` / `.dpr` | Win32 Debug, no extra define |
| `ProjC.dproj` / `.dpr` | Win32 Debug, defines `PROJ_Y` |

The projects use the lib units through `DCC_UnitSearchPath=lib` (no in-path).

Expected conditional set of LibUnit (symbol = roles; 1 tested, 2 defined, 4 undefined, 8 seen only via an include),
the same under every profile: proj_x=1, proj_y=9, lib_has_y=3, mswindows=1, proj_z=1, compilerversion=1, local=3,
proj_q=5, proj_w=1, extra_sym=9, lib_extra=10. `tlibmarker` is absent (a `Declared()` argument).
