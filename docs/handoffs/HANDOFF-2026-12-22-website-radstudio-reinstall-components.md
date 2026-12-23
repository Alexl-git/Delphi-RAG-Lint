# HANDOFF 2026-12-22 -- WEBSITE: RAD Studio 13.2 reinstall, components half restored

Resumes HANDOFF-2026-12-22-website-23-publish-lsp-article-reinstall.md (step 3). Web work (2.3 set, LSP article) was already DONE.

## Status (2026-12-22 ~17:00)

- RAD Studio 12 + 13 uninstalled; leftover folders, BDS 37.0/23.0 keys and the 14 licence slips deleted
  (slips backed up: E:\BDS-licence-backup-2026-12-22). Plain 13.2 installed (bds 37.0.61753), REGISTERED OK, no licence prompt.
- Defender: owner added exclusions (Install\RS132, Embarcadero folders); real-time was off during install -- turn it and Tamper Protection back ON if still off.
- Settings restored (IDE closed) from E:\BDS37-catalog-2026-12-22\restore\bds37-settings-restore-NOFONT-NOLIB.reg
  (old editor font/size and Library keys stripped) + bds37-library-merge-Win32-Win64.reg (current paths first, old ones appended:
  Win32 search 44->100, Win64 43->96). Fresh-install backup: restore\fresh-13.2-HKCU-before-restore.reg.
- Installed by owner: DevExpress (newer than 2026.1.6), Raize CodeSite/Inspex/DropMaster (OneDrive ...\Delphi Components\...\*_DX13),
  GExperts, EurekaLog, GetIt (Konopka, Abbrevia, DOSCommand, OTL, BigNumbers, GitHub Trending), Spring4D (reset to upstream c0715690;
  old commit on branch backup/d13-local-2026-10-30), FIBPlus D37 (see below), BDE (copied from ALEX9 staging, dclbde370 registered).
- git/hg paths: C:\Program Files\Git\cmd\git.exe, C:\Program Files\TortoiseHg\hg.exe.
- FIBPlus: C:\Projects\fibplus branch d37-packages, commit ca1b271 (FIBCore_D37, dclFIBCore_D37, FIB_D37.groupproj; built+installed Win32/Win64).
  Sent upstream as issue https://github.com/madorin/fibplus/issues/135 (zip + patch). A Gmail DRAFT with the same patch exists -- DISCARD it, do not send.
- Rave 11: isolated D37 folder C:\Program Files (x86)\Nevrona\Rave11\Source\SystemWin\D37 (RaveVCL, dclRave, RaveAll_D37.groupproj,
  paths fixed + search path ..;..\..\Win). Test compile Win32 Release OK (exit 0, 2x W1000 GetPrinter deprecated) into D37\_test (delete later).
  Rave needs BDE (RpConBDE, RpDBTabl, RpCEdFrm use DBTables). Win32 only (no 64-bit BDE).

## UPDATE 2026-12-22 ~16:50 -- steps 1-5 and 7 DONE (registry, IDE closed)

- cxBDEAdaptersRS37: DX shipped source only; built from scratch copy (dcc32 could not read files under
  Program Files\DevExpress; Library\RS37 not writable unelevated) -> bpl in Public Bpl, dcp/bpi/dcu in Public Dcp; Known Packages.
- Rave RaveVCL + dclRave Win32 Release built (exit 0) -> Public Bpl/Dcp; dclRave registered; D37\_test deleted.
- Orpheus DR/DBDR/DD/DBDD, AsyncPro DR/DD, Parser_LAST Win32 Release built (all exit 0); DD packages + Parser_LAST registered.
- OTL runtime+designtime Win64 built (Bpl\Win64), designtime in Known Packages x64.
- YADFOT (Win32+x64), dclDragLintWizard (Win32+x64), DocInsight experts (x86+x64, AppData\Local\Programs\DevJet path) registered.
- Editor font set: Iosevka Fixed SS09 Semibold 12.
- pkgdiff remaining missing = all intentional (IBX adapters, TableTools, Interfaces, HTR/ComponentLibrary, VectorSkinGreen,
  FmxLinux) or stale (TulipErrorInline not on disk before; old DclFIBPlus names replaced by dclFIBCore_D37).
  x64 count 187 vs 268 = Embarcadero packages the 64-bit IDE registers on first start.
- 18:35: both IDEs start OK; MMX 16.1.4 (Raabe Software\MMX\16, MidexExpert repointed) fixed the parser crash.
  Win64 design pkgs added: Orpheus DD/DBDD, AsyncProDD (DR/DD built with explicit Win64 outputs -- dproj has none,
  a plain Win64 build OVERWRITES the Win32 bpl in Bpl\), Parser_LAST, Raize CodeSite/DBTools/DropMaster/Inspex _Design
  (dcc64 from scratch copies, Lib\RX13\Win64; Win64 runtime bpls copied to Bpl\Win64). GExperts64 was already there.
  CodeSite IDE tools: Win32-only closed DLL. ALEX_DESK1.dst + HTRTEST/Loader2025 .profile copied from ALEX9.
  AsyncPro ABZ5.01 +64ef800 (Win64 fixes) committed, PUSH blocked by autonomy guard -> owner runs it.
- NEXT (old): owner starts 32-bit IDE (check no package-load errors), then 64-bit IDE once (step 8); then step 9.

## Resume point -- next actions, in order

1. Component > Install Packages: tick DevExpress cxBDEAdaptersRS37.
2. Rave: open D37\RaveAll_D37.groupproj, build RaveVCL Win32, install dclRave.
3. Rebuild: Orpheus (C:\Projects\Orpheus\packages\11AndAbove\Delphi: OrpheusDR, OrpheusDBDR -> install OrpheusDD, OrpheusDBDD);
   AsyncPro (C:\Projects\AsyncPro\ABZ_OnError\packages\Delphi: AsyncProDR -> install AsyncProDD); Parser_LAST (C:\Projects\TbcParser\Distribute\Parser_LAST.dpk);
   OTL designtime for the 64-bit IDE. Fallback: old bpl/dcp in E:\BDS37-catalog-2026-12-22\files\Public-Documents-Studio-37.0\{Bpl,Dcp}.
4. Install existing bpls: YADFOT (C:\Projects\YADF\Win32|Win64\Debug\EXE\YADFOT.bpl), dclDragLintWizard (third_party\dll-win32|dll-win64),
   HTRComponents/ComponentLibrary (C:\Projects\M2022\Component\Win32\Debug\...) only if wanted (were disabled). TableTools + Interfaces: DROPPED (owner).
5. DocInsight expert C:\Users\alexanderl\DocInsightLoader.dll (Experts + Experts x64) -- re-register. FmxLinux only if Linux needed.
6. IBX (dclib370/ibmonitor370): owner skips for now.
7. Editor font: owner chose Iosevka Fixed SS09 12 Semibold -- not saved yet; set in Tools > Options > Editor > Display.
8. Start the 64-bit IDE once (registers its own Embarcadero packages), install design packages there too.
9. Tell ENGINE "Delphi back" (it owns RTL check, library refresh, smoke build). Then WEBSITE: 2.4/2.5/2.6 web sets (owner go) when ENGINE says live.

Missing-package diff vs the catalog: C:\TEMP\claude\s\187210082667\scratchpad\pkgdiff.ps1 (rerun it; output missing.csv).

## Later (owner: not now)

- FIBPlus lint review with drag-lint as a service to the maintainer (~1 h): index FIBCore_D37.dproj, lint-all bug/security/resource rules, send only verified findings.

## Gotchas

- Git Bash eats backslashes in `git -C C:\...`; use /c/... or no -C.
- msbuild /p values with ';' need %3B (%%3B inside .bat).
- dataSnap dclmcn370 must stay disabled ("VCL framework is already registered").
- GitHub Trending plugin lists repos CREATED in the period (sorted by stars); DL (created 2026-05-27) shows only in Yearly (#92).
