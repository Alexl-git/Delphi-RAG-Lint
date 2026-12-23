# HANDOFF 2026-12-22 -- WEBSITE: Delphi back, waiting on intro-article screenshots

Closes HANDOFF-2026-12-22-website-radstudio-reinstall-components.md (all component work DONE; details in its UPDATE blocks).

## Status (2026-12-22 ~19:15)

- RAD Studio 13.2 (bds 37.0.61753): 32- and 64-bit IDEs start OK (owner). All components rebuilt/registered,
  Win32 + Win64 where possible (Orpheus, AsyncPro, Parser_LAST, OTL, Raize CS/DM/IX design pkgs). Not possible on
  Win64: BDE adapters, Rave (no 64-bit BDE), CodeSite IDE tools (closed Win32 DLL). IBX skipped (owner).
- MMX: GetIt 16.1.0.216 crashed (parser stack pop); site install 16.1.4.227 in C:\Program Files (x86)\Raabe Software\MMX\16,
  `MidexExpert` in Experts + Experts x64 repointed there -> no crash. Owner may uninstall the GetIt MMX.
- From ALEX9: ALEX_DESK1.dst (custom desktop) + HTRTEST.profile / Loader2025.profile copied to %APPDATA%\Embarcadero\BDS\37.0.
  Remote profiles HTRTEST (Win64) / Loader2025 (Win32), port 64211, were already in the registry.
- Editor font Iosevka Fixed SS09 Semibold 12. Owner re-enabled Defender; Synology Active Backup set up by owner.
- ENGINE told "Delphi back" (message file C:\TEMP\claude\lanes\v171\MSG-WEBSITE-to-ENGINE-2026-12-22-delphi-back.md;
  session "Delphi reinstall" = ENGINE controller). ENGINE: Win64 smoke build green, sqlite3.dll commit 1b1b81e96 (local),
  library re-parse running (logs E:\lanes-scratch\v240\GATE132\); v171 dirty diffs saved E:\lanes-scratch\archive\v171-dirty-patches;
  ~477 GB v171 delete WAITS for owner go to ENGINE.

## Resume point

1. Screenshots for the 3 intro articles (none has an image): WWW\articles\2026-12-21-drag-lint-in-5-minutes,
   ...-drag-lint-the-next-5-minutes, ...-refactoring-in-the-delphi-ide. ENGINE's helper took none (no desktop control,
   unsafe blind keys). Owner chooses: a computer-use session, or a free desktop driving only the IDE window.
   Drop target agreed: C:\TEMP\claude\shots\intro-2026-12\<slug>\ (PNG + one-line caption). WEBSITE then places them
   (ARTICLE-RULES.md), builds (build.ps1, tests), commits in WWW, publish only on owner go, then verify-live.ps1.
1a. SHOTS ARRIVING: drag-lint-in-5-minutes set READY -- 11 PNGs + captions.txt in
   C:\TEMP\claude\shots\intro-2026-12\2026-12-21-drag-lint-in-5-minutes. Missing: "Fix with drag-lint at cursor"
   (plugin said no finding on line 54/61) -- ask ENGINE for a demo line that has a fixable finding, or cut that step's
   image. next-5-minutes set READY -- 7 PNGs + captions.txt in ...\intro-2026-12\2026-12-21-drag-lint-the-next-5-minutes;
   its rename preview shows the no-library REFUSAL (library was re-indexing) -> ask ENGINE to retake it after the
   GATE132 re-parse. Not shot: Explorer/Graph, cycles --fix dry run, MCP, DL Console. refactoring set READY -- 8 PNGs + captions.txt in ...\intro-2026-12\2026-12-21-refactoring-in-the-delphi-ide:
   OK previews Safe Delete, Extract Interface, Extract Constant; refusals Safe Delete (used symbol -- a good shot) and
   Change Signature (library re-indexing -> retake). Missing: Rename/Move/Change Signature success, Extract Method
   (no editor selection), compile gate/Apply. ONE retake request to ENGINE after GATE132 re-parse: rename preview
   (next-5), Change Signature + Rename + Move success, Extract Method, a fixable line for "Fix at cursor" (5-min). Look at every PNG before placing (no private data).
1b. ENGINE delivered WEBSITE24B article draft (owner GO given, no second ask): E:\lanes-scratch\v240\WEBSITE24B\ARTICLE-DRAFT-2026-12-22-one-name-in-three-units\index.html,
   slug one-name-in-three-units; demo E:\lanes-scratch\v240\WEBSITE24B\demo (Main.Pick + FmtA/FmtB + TieSite; dcc32 13.2
   prints "1 TRUE", tie site E2251). Claim: 2.2.0 binds Main.Flag_ to Main.Pick (wrong), 2.3.0 FmtA.Pick [certain].
   No card.png. Review against ARTICLE-RULES.md (metadata, Micronite mention), re-verify the 2.2 vs 2.3 claim yourself,
   place under WWW\articles\2026-12-22-one-name-in-three-units, build + tests, commit, publish, verify-live.ps1.
2. Then 2.4/2.5/2.6 web sets when ENGINE says live (owner go given earlier).

## Owner steps outstanding

- DONE 19:20: AsyncPro ABZ5.01 pushed to Alexl-git/AsyncPro (64ef800 = Win64 fixes on top of the 2 OnError commits).
- DONE 2026-12-23: v171 cleanup already done by ENGINE (only keep-set notes left, ~0 GB); v162..v170c / v172 ~0 GB each; C: 1032 GB free.
- FIBPlus Gmail DRAFT: owner thinks it is discarded.
- DONE 2026-12-23: madorin/fibplus#135 answered (Dorin prefers the single
  LIBSUFFIX AUTO FIBCore/dclFIBCore, already upstream since ac2e35a/1bc6982) and
  CLOSED. [Registry clean-up DONE by owner 2026-12-23.] Plain FIBCore370/dclFIBCore370 built Release Win32+Win64 into Public
  Bpl / Bpl\Win64 and registered in Known Packages (+ x64). OWNER STEP (autonomy
  guard blocked reg delete): remove the old dclFIBCore_D37 values from
  `Known Packages` and `Known Packages x64`, and the `Disabled Packages x64` key
  this session created (unverified that the 64-bit IDE reads it). Win32 D37 is
  disabled via `Disabled Packages`. Local fibplus repo still has ca1b271 (_D37
  files), 1 ahead of upstream -- revert optional.

## Gotchas

- dcc32/dcc64 could not read sources under C:\Program Files (x86)\DevExpress (F1026/F2613 though the files exist);
  build from a scratch copy. Program Files dirs are not writable unelevated -> outputs to Public Documents Bpl/Dcp.
- A plain Win64 msbuild of AsyncProDR/DD overwrites the Win32 bpl in Bpl\ (dproj has no Win64 outputs/namespaces):
  pass DCC_BplOutput/DcpOutput=...\Win64 and DCC_Namespace (%%3B) -- see scratch ap64.bat pattern in the old handoff.
- The drag-lint-first hook blocks Select-String/grep on Delphi-tree paths until one drag-lint.exe call is made (5 min window).
- WWW has no git remote (local repo only, by design).
