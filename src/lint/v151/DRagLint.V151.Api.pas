unit DRagLint.V151.Api;

{ Wave v151 (1.51.0-alpha) registration scaffold, lane FRAME: the types every
  v151 rule-lane unit is written against. The lane units, the dispatcher
  (DRagLint.V151.Dispatch) and the CLI hooks all speak these records, so a rule
  lane never edits a shared unit. How-to for lanes:
  C:\TEMP\claude\lanes\v151\FRAME\HOWTO-RULE-LANE.md. }

interface

uses
  System.SysUtils  { TFunc: TV151FileCtx.Keep }
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Config
  , DRagLint.Lint.RuleCatalog
  , DRagLint.Lint.SharedScope  { TSiblingStoreResolver / TSiblingProjectLister (1.52 BK-XPROJ) }
  ;

type
  /// <summary>What a v151 catalog declaration announces.</summary>
  /// <remarks>
  /// vdkNewRule adds a catalog row (`rules --json` counts it).
  /// vdkHostExpansion adds NO row: it says "this lane also emits findings under
  /// the existing rule HostId", so `--rule HostId` still reaches the lane.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.Api.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV151DeclKind = (vdkNewRule, vdkHostExpansion);

  /// <summary>Answers whether the linted file's program is a console program.</summary>
  /// <returns>True = console program; False = GUI program, library, package, or not decidable.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.APP.Support.pas), DRagLint.CLI.DoLintAll (DRagLint.CLI.pas), DRagLint.CLI.ProgramConsoleProbe (DRagLint.CLI.pas), DRagLint.V151.APP.Support.TAppChecks.UiCallInConsoleOrService (DRagLint.V151.APP.Support.pas), DRagLint.V151.APP.Support.TAppChecks.WritelnInGuiApp (DRagLint.V151.APP.Support.pas) (+3 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TProgramConsoleProbe = reference to function: Boolean;
  /// <summary>Answers whether this run reports a rule (catalog default, --enable/--disable, --rule): the CLI's RuleKeptByRun.</summary>
  /// <param name="ARuleId"><!-- drag-lint:auto type -->const string</param>
  /// <returns><!-- drag-lint:auto type -->Boolean</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.Api.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRuleKeptProbe = reference to function(const ARuleId: string): Boolean;

  /// <summary>One rule id a v151 lane unit may emit.</summary>
  /// <remarks>
  /// Build it with <see cref="V151Rule"/> or <see cref="V151Host"/>,
  /// never by hand. Enabled = False makes the rule OFF by default on every
  /// surface (catalog, `lint`, `lint-all`, LSP completion): the catalog's
  /// BUILTIN_RULES_OFF_BY_DEFAULT folds every provider row declared OFF.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.V151.Api.pas) ?, [drag-lint]declaration (DRagLint.V151.APP.pas) ?, [drag-lint]declaration (DRagLint.V151.CMP.pas) ?, [drag-lint]declaration (DRagLint.V151.DFMA.pas) ?, [drag-lint]declaration (DRagLint.V151.DFMB.pas) ?, [drag-lint]declaration (DRagLint.V151.Dispatch.pas) ?, [drag-lint]declaration (DRagLint.V151.DS.pas) ?, [drag-lint]declaration (DRagLint.V151.EXC.pas) ?, [drag-lint]declaration (DRagLint.V151.MEM.pas) ?, [drag-lint]declaration (DRagLint.V151.OO.pas) ?, [drag-lint]declaration (DRagLint.V151.RTLCOLL.pas) ?, [drag-lint]declaration (DRagLint.V151.RTLSTR.pas) ?, [drag-lint]declaration (DRagLint.V151.STY.pas) ?, [drag-lint]declaration (DRagLint.V151.THRA.pas) ?, [drag-lint]declaration (DRagLint.V151.THRB.pas) ?, [drag-lint]declaration (DRagLint.V151.TXT.pas) ?, [drag-lint]declaration (DRagLint.V151.TYP.pas) ?, [drag-lint]declaration (DRagLint.V152.APP2.pas) ?, [drag-lint]declaration (DRagLint.V152.ATLA.pas) ?,
  /// [drag-lint]declaration (DRagLint.V152.ATLB.pas) ?, [drag-lint]declaration (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]declaration (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]declaration (DRagLint.V152.FPS.pas) ?, [drag-lint]declaration (DRagLint.V152.PROJ2.pas) ?, [drag-lint]declaration (DRagLint.V152.PTW.pas) ?, [drag-lint]declaration (DRagLint.V152.RTTI5.pas) ?, [drag-lint]declaration (DRagLint.V152.UNCONN.pas) ?, [drag-lint]declaration (DRagLint.V152.XCONST.pas) ?, [drag-lint]declaration (DRagLint.V154.DFM.pas) ?, [drag-lint]declaration (DRagLint.V154.EXPR.pas) ?, [drag-lint]declaration (DRagLint.V154.FLOW.pas) ?, [drag-lint]declaration (DRagLint.V154.SCHEMA.pas) ?, [drag-lint]declaration (DRagLint.V154.SQL.pas) ?, [drag-lint]declaration (DRagLint.V156.DFMR.pas) ?, [drag-lint]declaration (DRagLint.V156.FACTA.pas) ?, [drag-lint]declaration (DRagLint.V156.G32.pas) ?, [drag-lint]declaration (DRagLint.V156.MEMA.pas) ?, [drag-lint]declaration (DRagLint.V156.MEMB.pas) ?,
  /// [drag-lint]declaration (DRagLint.V156.OOA1.pas) ?, [drag-lint]declaration (DRagLint.V156.OOA2.pas) ?, [drag-lint]declaration (DRagLint.V156.OOB1.pas) ?, [drag-lint]declaration (DRagLint.V156.OOB2.pas) ?, [drag-lint]declaration (DRagLint.V156.THR.pas) ?, [drag-lint]declaration (DRagLint.V163.SMELL.pas) ?, [drag-lint]declaration (DRagLint.V164.DI.Project.pas) ?, [drag-lint]declaration (DRagLint.V164.EnumCand.pas) ?, [drag-lint]declaration (DRagLint.V164.NOUI.pas) ?, [drag-lint]declaration (DRagLint.V164.REPO.Dfm.pas) ?, [drag-lint]declaration (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]declaration (DRagLint.V164.Sonar.pas) ?, [drag-lint]declaration (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]declaration (DRagLint.V165.EnumRules.pas) ?, [drag-lint]declaration (DRagLint.V165.RCA.pas) ?, [drag-lint]declaration (DRagLint.V165.RCB.pas) ?, [drag-lint]declaration (DRagLint.V165.RCC.pas) ?, [drag-lint]declaration (DRagLint.V165.RCD.pas) ?,
  /// [drag-lint]declaration (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]declaration (DRagLint.V165.REPO.Ext2.pas) ?, [drag-lint]declaration (DRagLint.V165.Sonar2.pas) ?, [drag-lint]declaration (DRagLint.V166.R4.pas) ?, [drag-lint]declaration (DRagLint.V166.RCE1.pas) ?, [drag-lint]declaration (DRagLint.V166.RCE2.pas) ?, [drag-lint]declaration (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]declaration (DRagLint.V167.DataModule.pas) ?, [drag-lint]declaration (DRagLint.V167.RCF1.pas) ?, [drag-lint]declaration (DRagLint.V167.RCF2.pas) ?, [drag-lint]declaration (DRagLint.V167.RCF3.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG1.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG2.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG3.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG4.pas) ?, [drag-lint]declaration (DRagLint.V168.SCA.pas) ?, [drag-lint]declaration (DRagLint.V169.AliasRules.pas) ?, [drag-lint]declaration (DRagLint.V169.ConstStr.pas) ?,
  /// [drag-lint]declaration (DRagLint.V169.RcH1.pas) ?, [drag-lint]declaration (DRagLint.V169.RcH2.pas) ?, [drag-lint]declaration (DRagLint.V169.Sonar4.pas) ?, [drag-lint]declaration (DRagLint.V171.RuleRes.pas) ?, [drag-lint]declaration (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]declaration (DRagLint.V200.SqlRules.pas) ?, [drag-lint]declaration (DRagLint.V210.BugShapes.pas) ?, [drag-lint]declaration (DRagLint.V210.DataShapes.pas) ?, [drag-lint]declaration (DRagLint.V210.DroppedFresh.pas) ?, [drag-lint]declaration (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]declaration (DRagLint.V210.HResult.pas) ?, [drag-lint]declaration (DRagLint.V210.LastError.pas) ?, [drag-lint]declaration (DRagLint.V210.LockRules.pas) ?, [drag-lint]declaration (DRagLint.V210.Modern.pas) ?, [drag-lint]declaration (DRagLint.V210.NotImplemented.pas) ?, [drag-lint]declaration (DRagLint.V210.NumRules.pas) ?, [drag-lint]declaration (DRagLint.V210.RegexInLoop.pas) ?,
  /// [drag-lint]declaration (DRagLint.V210.RootDelete.pas) ?, [drag-lint]declaration (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]declaration (DRagLint.V210.ThreadRules.pas) ?, [drag-lint]declaration (V164.DI.Ast.pas) ?, [drag-lint]DRagLint.CLI.LaneRulesOff (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.V151.Api.V151Host (DRagLint.V151.Api.pas), [drag-lint]DRagLint.V151.Api.V151Rule (DRagLint.V151.Api.pas), [drag-lint]DRagLint.V151.APP.TV151APPRules.Catalog (DRagLint.V151.APP.pas) ?, [drag-lint]DRagLint.V151.CMP.TV151CMPRules.Catalog (DRagLint.V151.CMP.pas) ?, [drag-lint]DRagLint.V151.DFMA.TV151DFMARules.Catalog (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMB.TV151DFMBRules.Catalog (DRagLint.V151.DFMB.pas) ?, [drag-lint]DRagLint.V151.Dispatch.BuildDecls (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.TV151Dispatch.CatalogRows (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.TV151Dispatch.Decls (DRagLint.V151.Dispatch.pas) ?,
  /// [drag-lint]DRagLint.V151.DS.TV151DSRules.Catalog (DRagLint.V151.DS.pas) ?, [drag-lint]DRagLint.V151.EXC.TV151EXCRules.Catalog (DRagLint.V151.EXC.pas) ?, [drag-lint]DRagLint.V151.MEM.TV151MEMRules.Catalog (DRagLint.V151.MEM.pas) ?, [drag-lint]DRagLint.V151.OO.TV151OORules.Catalog (DRagLint.V151.OO.pas) ?, [drag-lint]DRagLint.V151.RTLCOLL.TV151RTLCOLLRules.Catalog (DRagLint.V151.RTLCOLL.pas) ?, [drag-lint]DRagLint.V151.RTLSTR.TV151RTLSTRRules.Catalog (DRagLint.V151.RTLSTR.pas) ?, [drag-lint]DRagLint.V151.STY.TV151STYRules.Catalog (DRagLint.V151.STY.pas) ?, [drag-lint]DRagLint.V151.THRA.TV151THRARules.Catalog (DRagLint.V151.THRA.pas) ?, [drag-lint]DRagLint.V151.THRB.TV151THRBRules.Catalog (DRagLint.V151.THRB.pas) ?, [drag-lint]DRagLint.V151.TXT.TV151TXTRules.Catalog (DRagLint.V151.TXT.pas) ?, [drag-lint]DRagLint.V151.TYP.TV151TYPRules.Catalog (DRagLint.V151.TYP.pas) ?, [drag-lint]DRagLint.V152.APP2.TV152APP2Rules.Catalog (DRagLint.V152.APP2.pas) ?,
  /// [drag-lint]DRagLint.V152.ATLA.TV152ATLARules.Catalog (DRagLint.V152.ATLA.pas) ?, [drag-lint]DRagLint.V152.ATLB.TV152ATLBRules.Catalog (DRagLint.V152.ATLB.pas) ?, [drag-lint]DRagLint.V152.DEFAULTS.TV152DEFAULTSRules.Catalog (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]DRagLint.V152.DOCPOL.TV152DOCPOLRules.Catalog (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]DRagLint.V152.FPS.TV152FPSRules.Catalog (DRagLint.V152.FPS.pas) ?, [drag-lint]DRagLint.V152.PROJ2.TV152PROJ2Rules.Catalog (DRagLint.V152.PROJ2.pas) ?, [drag-lint]DRagLint.V152.PTW.TV152PTWRules.Catalog (DRagLint.V152.PTW.pas) ?, [drag-lint]DRagLint.V152.RTTI5.TV152RTTI5Rules.Catalog (DRagLint.V152.RTTI5.pas) ?, [drag-lint]DRagLint.V152.UNCONN.TV152UNCONNRules.Catalog (DRagLint.V152.UNCONN.pas) ?, [drag-lint]DRagLint.V152.XCONST.TV152XCONSTRules.Catalog (DRagLint.V152.XCONST.pas) ?, [drag-lint]DRagLint.V154.DFM.TV154DFMRules.Catalog (DRagLint.V154.DFM.pas) ?,
  /// [drag-lint]DRagLint.V154.EXPR.TV154EXPRRules.Catalog (DRagLint.V154.EXPR.pas) ?, [drag-lint]DRagLint.V154.FLOW.TV154FLOWRules.Catalog (DRagLint.V154.FLOW.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.TV154SCHEMARules.Catalog (DRagLint.V154.SCHEMA.pas) ?, [drag-lint]DRagLint.V154.SQL.TV154SQLRules.Catalog (DRagLint.V154.SQL.pas) ?, [drag-lint]DRagLint.V156.DFMR.TV156DFMRRules.Catalog (DRagLint.V156.DFMR.pas) ?, [drag-lint]DRagLint.V156.FACTA.TV156FACTARules.Catalog (DRagLint.V156.FACTA.pas) ?, [drag-lint]DRagLint.V156.G32.TV156G32Rules.Catalog (DRagLint.V156.G32.pas) ?, [drag-lint]DRagLint.V156.MEMA.TV156MEMARules.Catalog (DRagLint.V156.MEMA.pas) ?, [drag-lint]DRagLint.V156.MEMB.TV156MEMBRules.Catalog (DRagLint.V156.MEMB.pas) ?, [drag-lint]DRagLint.V156.OOA1.TV156OOA1Rules.Catalog (DRagLint.V156.OOA1.pas) ?, [drag-lint]DRagLint.V156.OOA2.TV156OOA2Rules.Catalog (DRagLint.V156.OOA2.pas) ?, [drag-lint]DRagLint.V156.OOB1.TV156OOB1Rules.Catalog (DRagLint.V156.OOB1.pas) ?,
  /// [drag-lint]DRagLint.V156.OOB2.TV156OOB2Rules.Catalog (DRagLint.V156.OOB2.pas) ?, [drag-lint]DRagLint.V156.THR.TV156THRRules.Catalog (DRagLint.V156.THR.pas) ?, [drag-lint]DRagLint.V163.SMELL.TV163SmellRules.Catalog (DRagLint.V163.SMELL.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TV164DIProjectRules.Catalog (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.EnumCand.TV164EnumCandRules.Catalog (DRagLint.V164.EnumCand.pas) ?, [drag-lint]DRagLint.V164.NOUI.TV164NoUiRules.Catalog (DRagLint.V164.NOUI.pas) ?, [drag-lint]DRagLint.V164.REPO.Dfm.TV164REPODfmRules.Catalog (DRagLint.V164.REPO.Dfm.pas) ?, [drag-lint]DRagLint.V164.REPO.Dfm.TV164REPODfmRules.CheckProject (DRagLint.V164.REPO.Dfm.pas) ?, [drag-lint]DRagLint.V164.REPO.Lookup.RuleRuns (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.Catalog (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]DRagLint.V164.Sonar.TV164SonarRules.Catalog (DRagLint.V164.Sonar.pas) ?,
  /// [drag-lint]DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.Catalog (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]DRagLint.V165.EnumRules.TV165EnumRules.Catalog (DRagLint.V165.EnumRules.pas) ?, [drag-lint]DRagLint.V165.RCA.TV165RCARules.Catalog (DRagLint.V165.RCA.pas) ?, [drag-lint]DRagLint.V165.RCB.TV165RCBRules.Catalog (DRagLint.V165.RCB.pas) ?, [drag-lint]DRagLint.V165.RCC.TV165RCCRules.Catalog (DRagLint.V165.RCC.pas) ?, [drag-lint]DRagLint.V165.RCD.TV165RCDRules.Catalog (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext.TV165RepoExtRules.Catalog (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.Catalog (DRagLint.V165.REPO.Ext2.pas) ?, [drag-lint]DRagLint.V165.Sonar2.TV165Sonar2Rules.Catalog (DRagLint.V165.Sonar2.pas) ?, [drag-lint]DRagLint.V166.R4.TV166R4Rules.Catalog (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.RCE1.TV166RCE1Rules.Catalog (DRagLint.V166.RCE1.pas) ?,
  /// [drag-lint]DRagLint.V166.RCE2.TV166RCE2Rules.Catalog (DRagLint.V166.RCE2.pas) ?, [drag-lint]DRagLint.V166.VariantPunning.TV166VariantPunningRules.Catalog (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]DRagLint.V167.DataModule.TV167DataModuleRules.Catalog (DRagLint.V167.DataModule.pas) ?, [drag-lint]DRagLint.V167.DataModule.TV167DataModuleRules.CheckProject (DRagLint.V167.DataModule.pas) ?, [drag-lint]DRagLint.V167.RCF1.TV167RCF1Rules.Catalog (DRagLint.V167.RCF1.pas) ?, [drag-lint]DRagLint.V167.RCF2.TV167RCF2Rules.Catalog (DRagLint.V167.RCF2.pas) ?, [drag-lint]DRagLint.V167.RCF3.TV167RCF3Rules.Catalog (DRagLint.V167.RCF3.pas) ?, [drag-lint]DRagLint.V167.RCG1.TV167RCG1Rules.Catalog (DRagLint.V167.RCG1.pas) ?, [drag-lint]DRagLint.V167.RCG2.TV167RCG2Rules.Catalog (DRagLint.V167.RCG2.pas) ?, [drag-lint]DRagLint.V167.RCG3.TV167RCG3Rules.Catalog (DRagLint.V167.RCG3.pas) ?, [drag-lint]DRagLint.V167.RCG4.TV167RCG4Rules.Catalog (DRagLint.V167.RCG4.pas) ?,
  /// [drag-lint]DRagLint.V168.SCA.TV168SCARules.Catalog (DRagLint.V168.SCA.pas) ?, [drag-lint]DRagLint.V169.AliasRules.TV169AliasRules.Catalog (DRagLint.V169.AliasRules.pas) ?, [drag-lint]DRagLint.V169.ConstStr.TV169ConstStrRules.Catalog (DRagLint.V169.ConstStr.pas) ?, [drag-lint]DRagLint.V169.RcH1.TV169RcH1Rules.Catalog (DRagLint.V169.RcH1.pas) ?, [drag-lint]DRagLint.V169.RcH2.TV169RcH2Rules.Catalog (DRagLint.V169.RcH2.pas) ?, [drag-lint]DRagLint.V169.Sonar4.TV169Sonar4Rules.Catalog (DRagLint.V169.Sonar4.pas) ?, [drag-lint]DRagLint.V171.RuleRes.TV171RuleResRules.Catalog (DRagLint.V171.RuleRes.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TV200RuleSec2Rules.Catalog (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.SqlRules.TV200SqlRules.Catalog (DRagLint.V200.SqlRules.pas) ?, [drag-lint]DRagLint.V210.BugShapes.TV210BugShapeRules.Catalog (DRagLint.V210.BugShapes.pas) ?, [drag-lint]DRagLint.V210.DataShapes.TV210DataShapeRules.Catalog (DRagLint.V210.DataShapes.pas) ?,
  /// [drag-lint]DRagLint.V210.DroppedFresh.TV210DroppedFresh.Catalog (DRagLint.V210.DroppedFresh.pas) ?, [drag-lint]DRagLint.V210.EvalOrder.TV210EvalOrder.Catalog (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]DRagLint.V210.HResult.TV210HResult.Catalog (DRagLint.V210.HResult.pas) ?, [drag-lint]DRagLint.V210.LastError.TV210LastError.Catalog (DRagLint.V210.LastError.pas) ?, [drag-lint]DRagLint.V210.LockRules.TV210LockRules.Catalog (DRagLint.V210.LockRules.pas) ?, [drag-lint]DRagLint.V210.Modern.TV210ModernRules.Catalog (DRagLint.V210.Modern.pas) ?, [drag-lint]DRagLint.V210.NotImplemented.TV210NotImplemented.Catalog (DRagLint.V210.NotImplemented.pas) ?, [drag-lint]DRagLint.V210.NumRules.TV210NumRules.Catalog (DRagLint.V210.NumRules.pas) ?, [drag-lint]DRagLint.V210.RegexInLoop.TV210RegexInLoop.Catalog (DRagLint.V210.RegexInLoop.pas) ?, [drag-lint]DRagLint.V210.RootDelete.TV210RootDelete.Catalog (DRagLint.V210.RootDelete.pas) ?,
  /// [drag-lint]DRagLint.V210.SchemaRules.TV210SchemaRules.Catalog (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]DRagLint.V210.ThreadRules.TV210ThreadRules.Catalog (DRagLint.V210.ThreadRules.pas) ?, [drag-lint]V164.DI.Ast.TV164DiAstRules.Catalog (V164.DI.Ast.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI, [drag-lint]DRagLint.V151.Api, [drag-lint]DRagLint.V151.APP, [drag-lint]DRagLint.V151.CMP, [drag-lint]DRagLint.V151.DFMA, [drag-lint]DRagLint.V151.DFMB, [drag-lint]DRagLint.V151.Dispatch, [drag-lint]DRagLint.V151.DS, [drag-lint]DRagLint.V151.EXC, [drag-lint]DRagLint.V151.MEM, [drag-lint]DRagLint.V151.OO, [drag-lint]DRagLint.V151.RTLCOLL, [drag-lint]DRagLint.V151.RTLSTR, [drag-lint]DRagLint.V151.STY, [drag-lint]DRagLint.V151.THRA, [drag-lint]DRagLint.V151.THRB, [drag-lint]DRagLint.V151.TXT, [drag-lint]DRagLint.V151.TYP, [drag-lint]DRagLint.V152.APP2, [drag-lint]DRagLint.V152.ATLA, [drag-lint]DRagLint.V152.ATLB, [drag-lint]DRagLint.V152.DEFAULTS, [drag-lint]DRagLint.V152.DOCPOL, [drag-lint]DRagLint.V152.FPS, [drag-lint]DRagLint.V152.PROJ2, [drag-lint]DRagLint.V152.PTW, [drag-lint]DRagLint.V152.RTTI5, [drag-lint]DRagLint.V152.UNCONN, [drag-lint]DRagLint.V152.XCONST, [drag-lint]DRagLint.V154.DFM, [drag-lint]DRagLint.V154.EXPR,
  /// [drag-lint]DRagLint.V154.FLOW, [drag-lint]DRagLint.V154.SCHEMA, [drag-lint]DRagLint.V154.SQL, [drag-lint]DRagLint.V156.DFMR, [drag-lint]DRagLint.V156.FACTA, [drag-lint]DRagLint.V156.G32, [drag-lint]DRagLint.V156.MEMA, [drag-lint]DRagLint.V156.MEMB, [drag-lint]DRagLint.V156.OOA1, [drag-lint]DRagLint.V156.OOA2, [drag-lint]DRagLint.V156.OOB1, [drag-lint]DRagLint.V156.OOB2, [drag-lint]DRagLint.V156.THR, [drag-lint]DRagLint.V163.SMELL, [drag-lint]DRagLint.V164.DI.Project, [drag-lint]DRagLint.V164.EnumCand, [drag-lint]DRagLint.V164.NOUI, [drag-lint]DRagLint.V164.REPO.Dfm, [drag-lint]DRagLint.V164.REPO.Lookup, [drag-lint]DRagLint.V164.Sonar, [drag-lint]DRagLint.V165.DivZeroFlow, [drag-lint]DRagLint.V165.EnumRules, [drag-lint]DRagLint.V165.RCA, [drag-lint]DRagLint.V165.RCB, [drag-lint]DRagLint.V165.RCC, [drag-lint]DRagLint.V165.RCD, [drag-lint]DRagLint.V165.REPO.Ext, [drag-lint]DRagLint.V165.REPO.Ext2, [drag-lint]DRagLint.V165.Sonar2, [drag-lint]DRagLint.V166.R4,
  /// [drag-lint]DRagLint.V166.RCE1, [drag-lint]DRagLint.V166.RCE2, [drag-lint]DRagLint.V166.VariantPunning, [drag-lint]DRagLint.V167.DataModule, [drag-lint]DRagLint.V167.RCF1, [drag-lint]DRagLint.V167.RCF2, [drag-lint]DRagLint.V167.RCF3, [drag-lint]DRagLint.V167.RCG1, [drag-lint]DRagLint.V167.RCG2, [drag-lint]DRagLint.V167.RCG3, [drag-lint]DRagLint.V167.RCG4, [drag-lint]DRagLint.V168.SCA, [drag-lint]DRagLint.V169.AliasRules, [drag-lint]DRagLint.V169.ConstStr, [drag-lint]DRagLint.V169.RcH1, [drag-lint]DRagLint.V169.RcH2, [drag-lint]DRagLint.V169.Sonar4, [drag-lint]DRagLint.V171.RuleRes, [drag-lint]DRagLint.V200.RuleSec2, [drag-lint]DRagLint.V200.SqlRules, [drag-lint]DRagLint.V210.BugShapes, [drag-lint]DRagLint.V210.DataShapes, [drag-lint]DRagLint.V210.DroppedFresh, [drag-lint]DRagLint.V210.EvalOrder, [drag-lint]DRagLint.V210.HResult, [drag-lint]DRagLint.V210.LastError, [drag-lint]DRagLint.V210.LockRules, [drag-lint]DRagLint.V210.Modern, [drag-lint]DRagLint.V210.NotImplemented,
  /// [drag-lint]DRagLint.V210.NumRules, [drag-lint]DRagLint.V210.RegexInLoop, [drag-lint]DRagLint.V210.RootDelete, [drag-lint]DRagLint.V210.SchemaRules, [drag-lint]DRagLint.V210.ThreadRules, [drag-lint]V164.DI.Ast</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV151RuleDecl = record
    Kind    : TV151DeclKind;
    Id      : string;
    Category: string;   // one of the existing categories (`rules --json`)
    Severity: string;   // 'hint' | 'info' | 'warning' | 'error'
    Title   : string;
    Enabled : Boolean;  // default state; False = OFF by default
    Params  : TArray<TRuleParam>;
  end;

  /// <summary>Everything a per-file v151 check gets about the file being linted.</summary>
  /// <remarks>
  /// Built by the CLI hook in DoLint and in the per-file loop of
  /// DoLintAll; read-only for the lanes. Store / LibStore may be nil (`lint`
  /// with no index, or a stale library) and FileId is 0 then: a store-backed
  /// check must degrade to "no finding", never raise.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.V151.Api.pas) ?, [drag-lint]declaration (DRagLint.V151.APP.pas) ?, [drag-lint]declaration (DRagLint.V151.CMP.pas) ?, [drag-lint]declaration (DRagLint.V151.DFMA.pas) ?, [drag-lint]declaration (DRagLint.V151.DFMB.pas) ?, [drag-lint]declaration (DRagLint.V151.Dispatch.pas) ?, [drag-lint]declaration (DRagLint.V151.DS.pas) ?, [drag-lint]declaration (DRagLint.V151.EXC.pas) ?, [drag-lint]declaration (DRagLint.V151.MEM.pas) ?, [drag-lint]declaration (DRagLint.V151.OO.pas) ?, [drag-lint]declaration (DRagLint.V151.RTLCOLL.pas) ?, [drag-lint]declaration (DRagLint.V151.RTLSTR.pas) ?, [drag-lint]declaration (DRagLint.V151.STY.pas) ?, [drag-lint]declaration (DRagLint.V151.THRA.pas) ?, [drag-lint]declaration (DRagLint.V151.THRB.pas) ?, [drag-lint]declaration (DRagLint.V151.TXT.pas) ?, [drag-lint]declaration (DRagLint.V151.TYP.pas) ?, [drag-lint]declaration (DRagLint.V151.TYP.Support.pas) ?, [drag-lint]declaration (DRagLint.V152.APP2.pas) ?,
  /// [drag-lint]declaration (DRagLint.V152.ATLA.pas) ?, [drag-lint]declaration (DRagLint.V152.ATLB.pas) ?, [drag-lint]declaration (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]declaration (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]declaration (DRagLint.V152.FPS.pas) ?, [drag-lint]declaration (DRagLint.V152.PROJ2.pas) ?, [drag-lint]declaration (DRagLint.V152.PTW.pas) ?, [drag-lint]declaration (DRagLint.V152.RTTI5.pas) ?, [drag-lint]declaration (DRagLint.V152.UNCONN.pas) ?, [drag-lint]declaration (DRagLint.V152.XCONST.pas) ?, [drag-lint]declaration (DRagLint.V154.DFM.pas) ?, [drag-lint]declaration (DRagLint.V154.EXPR.pas) ?, [drag-lint]declaration (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]declaration (DRagLint.V154.FLOW.pas) ?, [drag-lint]declaration (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]declaration (DRagLint.V154.SCHEMA.pas) ?, [drag-lint]declaration (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]declaration (DRagLint.V154.SQL.pas) ?,
  /// [drag-lint]declaration (DRagLint.V154.SQL.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.DFMR.pas) ?, [drag-lint]declaration (DRagLint.V156.FACTA.pas) ?, [drag-lint]declaration (DRagLint.V156.FACTA.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.G32.pas) ?, [drag-lint]declaration (DRagLint.V156.MEMA.pas) ?, [drag-lint]declaration (DRagLint.V156.MEMB.pas) ?, [drag-lint]declaration (DRagLint.V156.MEMB.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.OOA1.pas) ?, [drag-lint]declaration (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.OOA2.pas) ?, [drag-lint]declaration (DRagLint.V156.OOA2.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.OOB1.pas) ?, [drag-lint]declaration (DRagLint.V156.OOB2.pas) ?, [drag-lint]declaration (DRagLint.V156.OOB2.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.THR.pas) ?, [drag-lint]declaration (DRagLint.V163.SMELL.pas) ?, [drag-lint]declaration (DRagLint.V164.DI.Project.pas) ?,
  /// [drag-lint]declaration (DRagLint.V164.EnumCand.pas) ?, [drag-lint]declaration (DRagLint.V164.NOUI.pas) ?, [drag-lint]declaration (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]declaration (DRagLint.V164.Sonar.pas) ?, [drag-lint]declaration (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]declaration (DRagLint.V165.EnumRules.pas) ?, [drag-lint]declaration (DRagLint.V165.RCA.pas) ?, [drag-lint]declaration (DRagLint.V165.RCB.pas) ?, [drag-lint]declaration (DRagLint.V165.RCC.pas) ?, [drag-lint]declaration (DRagLint.V165.RCD.pas) ?, [drag-lint]declaration (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]declaration (DRagLint.V165.REPO.Ext2.pas) ?, [drag-lint]declaration (DRagLint.V165.Sonar2.pas) ?, [drag-lint]declaration (DRagLint.V166.R4.pas) ?, [drag-lint]declaration (DRagLint.V166.RCE1.pas) ?, [drag-lint]declaration (DRagLint.V166.RCE2.pas) ?, [drag-lint]declaration (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]declaration (DRagLint.V167.RCF1.pas) ?,
  /// [drag-lint]declaration (DRagLint.V167.RCF2.pas) ?, [drag-lint]declaration (DRagLint.V167.RCF3.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG1.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG2.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG3.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG4.pas) ?, [drag-lint]declaration (DRagLint.V168.SCA.pas) ?, [drag-lint]declaration (DRagLint.V169.AliasRules.pas) ?, [drag-lint]declaration (DRagLint.V169.ConstStr.pas) ?, [drag-lint]declaration (DRagLint.V169.RcH1.pas) ?, [drag-lint]declaration (DRagLint.V169.RcH2.pas) ?, [drag-lint]declaration (DRagLint.V171.LocalTime.pas) ?, [drag-lint]declaration (DRagLint.V171.RuleRes.pas) ?, [drag-lint]declaration (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]declaration (DRagLint.V200.SqlRules.pas) ?, [drag-lint]declaration (DRagLint.V210.Ast.pas) ?, [drag-lint]declaration (DRagLint.V210.BugShape.Support.pas) ?, [drag-lint]declaration (DRagLint.V210.BugShapes.pas) ?,
  /// [drag-lint]declaration (DRagLint.V210.DataShapes.pas) ?, [drag-lint]declaration (DRagLint.V210.DroppedFresh.pas) ?, [drag-lint]declaration (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]declaration (DRagLint.V210.HResult.pas) ?, [drag-lint]declaration (DRagLint.V210.LastError.pas) ?, [drag-lint]declaration (DRagLint.V210.LockRules.pas) ?, [drag-lint]declaration (DRagLint.V210.Modern.pas) ?, [drag-lint]declaration (DRagLint.V210.NotImplemented.pas) ?, [drag-lint]declaration (DRagLint.V210.NumRules.pas) ?, [drag-lint]declaration (DRagLint.V210.RegexInLoop.pas) ?, [drag-lint]declaration (DRagLint.V210.RootDelete.pas) ?, [drag-lint]declaration (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]declaration (DRagLint.V210.ThreadCode.pas) ?, [drag-lint]declaration (DRagLint.V210.ThreadRules.pas) ?, [drag-lint]declaration (V164.DI.Ast.pas) ?, [drag-lint]DRagLint.CLI.DoLint (DRagLint.CLI.pas), [drag-lint]DRagLint.CLI.DoLintAll (DRagLint.CLI.pas),
  /// [drag-lint]DRagLint.Fix.V210.Modern.FixRule (DRagLint.Fix.V210.Modern.pas), [drag-lint]DRagLint.V151.Api.TV151FileCtx.Make (DRagLint.V151.Api.pas), [drag-lint]DRagLint.V151.APP.TV151APPRules.CheckDfm (DRagLint.V151.APP.pas) ?, [drag-lint]DRagLint.V151.APP.TV151APPRules.CheckFile (DRagLint.V151.APP.pas) ?, [drag-lint]DRagLint.V151.APP.TV151APPRules.CheckRawBytes (DRagLint.V151.APP.pas) ?, [drag-lint]DRagLint.V151.CMP.TCmpRun.Create (DRagLint.V151.CMP.pas) ?, [drag-lint]DRagLint.V151.CMP.TV151CMPRules.CheckDfm (DRagLint.V151.CMP.pas) ?, [drag-lint]DRagLint.V151.CMP.TV151CMPRules.CheckFile (DRagLint.V151.CMP.pas) ?, [drag-lint]DRagLint.V151.CMP.TV151CMPRules.CheckRawBytes (DRagLint.V151.CMP.pas) ?, [drag-lint]DRagLint.V151.DFMA.AncestorHandlers (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckAccessBeforeCreate (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckAutocreateAndManual (DRagLint.V151.DFMA.pas) ?,
  /// [drag-lint]DRagLint.V151.DFMA.CheckDfmReferenceUnits (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckFieldsWithoutObject (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckFieldTypes (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckForeignFormAccess (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckHandlerWithoutInherited (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckObjectsWithoutField (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckResourceMissing (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckSelfFree (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.ForeignForms (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.ForeignFormsOf (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.IsFormClass (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.TV151DFMARules.CheckDfm (DRagLint.V151.DFMA.pas) ?,
  /// [drag-lint]DRagLint.V151.DFMA.TV151DFMARules.CheckFile (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.TV151DFMARules.CheckRawBytes (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.UnitOfModule (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMB.TV151DFMBRules.CheckDfm (DRagLint.V151.DFMB.pas) ?, [drag-lint]DRagLint.V151.DFMB.TV151DFMBRules.CheckFile (DRagLint.V151.DFMB.pas) ?, [drag-lint]DRagLint.V151.DFMB.TV151DFMBRules.CheckRawBytes (DRagLint.V151.DFMB.pas) ?, [drag-lint]DRagLint.V151.Dispatch.CloseBudget (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.NoBytesCheck (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.NoFileCheck (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.TV151Dispatch.CheckDfm (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.TV151Dispatch.CheckFile (DRagLint.V151.Dispatch.pas) ?,
  /// [drag-lint]DRagLint.V151.Dispatch.TV151Dispatch.CheckRawBytes (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.DS.TV151DSRules.CheckDfm (DRagLint.V151.DS.pas) ?, [drag-lint]DRagLint.V151.DS.TV151DSRules.CheckFile (DRagLint.V151.DS.pas) ?, [drag-lint]DRagLint.V151.DS.TV151DSRules.CheckRawBytes (DRagLint.V151.DS.pas) ?, [drag-lint]DRagLint.V151.EXC.TV151EXCRules.CheckDfm (DRagLint.V151.EXC.pas) ?, [drag-lint]DRagLint.V151.EXC.TV151EXCRules.CheckFile (DRagLint.V151.EXC.pas) ?, [drag-lint]DRagLint.V151.EXC.TV151EXCRules.CheckRawBytes (DRagLint.V151.EXC.pas) ?, [drag-lint]DRagLint.V151.MEM.TV151MEMRules.CheckDfm (DRagLint.V151.MEM.pas) ?, [drag-lint]DRagLint.V151.MEM.TV151MEMRules.CheckFile (DRagLint.V151.MEM.pas) ?, [drag-lint]DRagLint.V151.MEM.TV151MEMRules.CheckRawBytes (DRagLint.V151.MEM.pas) ?, [drag-lint]DRagLint.V151.OO.TV151OORules.CheckDfm (DRagLint.V151.OO.pas) ?, [drag-lint]DRagLint.V151.OO.TV151OORules.CheckFile (DRagLint.V151.OO.pas) ?,
  /// [drag-lint]DRagLint.V151.OO.TV151OORules.CheckRawBytes (DRagLint.V151.OO.pas) ?, [drag-lint]DRagLint.V151.RTLCOLL.AddHits (DRagLint.V151.RTLCOLL.pas) ?, [drag-lint]DRagLint.V151.RTLCOLL.TV151RTLCOLLRules.CheckDfm (DRagLint.V151.RTLCOLL.pas) ?, [drag-lint]DRagLint.V151.RTLCOLL.TV151RTLCOLLRules.CheckFile (DRagLint.V151.RTLCOLL.pas) ?, [drag-lint]DRagLint.V151.RTLCOLL.TV151RTLCOLLRules.CheckRawBytes (DRagLint.V151.RTLCOLL.pas) ?, [drag-lint]DRagLint.V151.RTLSTR.TV151RTLSTRRules.CheckDfm (DRagLint.V151.RTLSTR.pas) ?, [drag-lint]DRagLint.V151.RTLSTR.TV151RTLSTRRules.CheckFile (DRagLint.V151.RTLSTR.pas) ?, [drag-lint]DRagLint.V151.RTLSTR.TV151RTLSTRRules.CheckRawBytes (DRagLint.V151.RTLSTR.pas) ?, [drag-lint]DRagLint.V151.STY.TV151STYRules.CheckDfm (DRagLint.V151.STY.pas) ?, [drag-lint]DRagLint.V151.STY.TV151STYRules.CheckFile (DRagLint.V151.STY.pas) ?, [drag-lint]DRagLint.V151.STY.TV151STYRules.CheckRawBytes (DRagLint.V151.STY.pas) ?,
  /// [drag-lint]DRagLint.V151.THRA.TV151THRARules.CheckDfm (DRagLint.V151.THRA.pas) ?, [drag-lint]DRagLint.V151.THRA.TV151THRARules.CheckFile (DRagLint.V151.THRA.pas) ?, [drag-lint]DRagLint.V151.THRA.TV151THRARules.CheckRawBytes (DRagLint.V151.THRA.pas) ?, [drag-lint]DRagLint.V151.THRB.TThrbRun.Create (DRagLint.V151.THRB.pas) ?, [drag-lint]DRagLint.V151.THRB.TV151THRBRules.CheckDfm (DRagLint.V151.THRB.pas) ?, [drag-lint]DRagLint.V151.THRB.TV151THRBRules.CheckFile (DRagLint.V151.THRB.pas) ?, [drag-lint]DRagLint.V151.THRB.TV151THRBRules.CheckRawBytes (DRagLint.V151.THRB.pas) ?, [drag-lint]DRagLint.V151.TXT.TV151TXTRules.CheckDfm (DRagLint.V151.TXT.pas) ?, [drag-lint]DRagLint.V151.TXT.TV151TXTRules.CheckFile (DRagLint.V151.TXT.pas) ?, [drag-lint]DRagLint.V151.TXT.TV151TXTRules.CheckRawBytes (DRagLint.V151.TXT.pas) ?, [drag-lint]DRagLint.V151.TYP.Support.TTypScan.Create (DRagLint.V151.TYP.Support.pas) ?, [drag-lint]DRagLint.V151.TYP.Support.TypCheckFile (DRagLint.V151.TYP.Support.pas) ?,
  /// [drag-lint]DRagLint.V151.TYP.TV151TYPRules.CheckDfm (DRagLint.V151.TYP.pas) ?, [drag-lint]DRagLint.V151.TYP.TV151TYPRules.CheckFile (DRagLint.V151.TYP.pas) ?, [drag-lint]DRagLint.V151.TYP.TV151TYPRules.CheckRawBytes (DRagLint.V151.TYP.pas) ?, [drag-lint]DRagLint.V152.APP2.TV152APP2Rules.CheckDfm (DRagLint.V152.APP2.pas) ?, [drag-lint]DRagLint.V152.APP2.TV152APP2Rules.CheckFile (DRagLint.V152.APP2.pas) ?, [drag-lint]DRagLint.V152.APP2.TV152APP2Rules.CheckRawBytes (DRagLint.V152.APP2.pas) ?, [drag-lint]DRagLint.V152.ATLA.TV152ATLARules.CheckDfm (DRagLint.V152.ATLA.pas) ?, [drag-lint]DRagLint.V152.ATLA.TV152ATLARules.CheckFile (DRagLint.V152.ATLA.pas) ?, [drag-lint]DRagLint.V152.ATLA.TV152ATLARules.CheckRawBytes (DRagLint.V152.ATLA.pas) ?, [drag-lint]DRagLint.V152.ATLB.TV152ATLBRules.CheckDfm (DRagLint.V152.ATLB.pas) ?, [drag-lint]DRagLint.V152.ATLB.TV152ATLBRules.CheckFile (DRagLint.V152.ATLB.pas) ?,
  /// [drag-lint]DRagLint.V152.ATLB.TV152ATLBRules.CheckRawBytes (DRagLint.V152.ATLB.pas) ?, [drag-lint]DRagLint.V152.DEFAULTS.TV152DEFAULTSRules.CheckDfm (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]DRagLint.V152.DEFAULTS.TV152DEFAULTSRules.CheckFile (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]DRagLint.V152.DEFAULTS.TV152DEFAULTSRules.CheckRawBytes (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]DRagLint.V152.DOCPOL.TV152DOCPOLRules.CheckDfm (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]DRagLint.V152.DOCPOL.TV152DOCPOLRules.CheckFile (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]DRagLint.V152.DOCPOL.TV152DOCPOLRules.CheckRawBytes (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]DRagLint.V152.FPS.TV152FPSRules.CheckDfm (DRagLint.V152.FPS.pas) ?, [drag-lint]DRagLint.V152.FPS.TV152FPSRules.CheckFile (DRagLint.V152.FPS.pas) ?, [drag-lint]DRagLint.V152.FPS.TV152FPSRules.CheckRawBytes (DRagLint.V152.FPS.pas) ?, [drag-lint]DRagLint.V152.PROJ2.TV152PROJ2Rules.CheckDfm (DRagLint.V152.PROJ2.pas) ?,
  /// [drag-lint]DRagLint.V152.PROJ2.TV152PROJ2Rules.CheckFile (DRagLint.V152.PROJ2.pas) ?, [drag-lint]DRagLint.V152.PROJ2.TV152PROJ2Rules.CheckRawBytes (DRagLint.V152.PROJ2.pas) ?, [drag-lint]DRagLint.V152.PTW.TV152PTWRules.CheckDfm (DRagLint.V152.PTW.pas) ?, [drag-lint]DRagLint.V152.PTW.TV152PTWRules.CheckFile (DRagLint.V152.PTW.pas) ?, [drag-lint]DRagLint.V152.PTW.TV152PTWRules.CheckRawBytes (DRagLint.V152.PTW.pas) ?, [drag-lint]DRagLint.V152.RTTI5.TV152RTTI5Rules.CheckDfm (DRagLint.V152.RTTI5.pas) ?, [drag-lint]DRagLint.V152.RTTI5.TV152RTTI5Rules.CheckFile (DRagLint.V152.RTTI5.pas) ?, [drag-lint]DRagLint.V152.RTTI5.TV152RTTI5Rules.CheckRawBytes (DRagLint.V152.RTTI5.pas) ?, [drag-lint]DRagLint.V152.UNCONN.CheckHanging (DRagLint.V152.UNCONN.pas) ?, [drag-lint]DRagLint.V152.UNCONN.CheckUnconnected (DRagLint.V152.UNCONN.pas) ?, [drag-lint]DRagLint.V152.UNCONN.TV152UNCONNRules.CheckDfm (DRagLint.V152.UNCONN.pas) ?,
  /// [drag-lint]DRagLint.V152.UNCONN.TV152UNCONNRules.CheckFile (DRagLint.V152.UNCONN.pas) ?, [drag-lint]DRagLint.V152.UNCONN.TV152UNCONNRules.CheckRawBytes (DRagLint.V152.UNCONN.pas) ?, [drag-lint]DRagLint.V152.UNCONN.UsedInIndex (DRagLint.V152.UNCONN.pas) ?, [drag-lint]DRagLint.V152.XCONST.TV152XCONSTRules.CheckDfm (DRagLint.V152.XCONST.pas) ?, [drag-lint]DRagLint.V152.XCONST.TV152XCONSTRules.CheckFile (DRagLint.V152.XCONST.pas) ?, [drag-lint]DRagLint.V152.XCONST.TV152XCONSTRules.CheckRawBytes (DRagLint.V152.XCONST.pas) ?, [drag-lint]DRagLint.V154.DFM.TV154DFMRules.CheckDfm (DRagLint.V154.DFM.pas) ?, [drag-lint]DRagLint.V154.DFM.TV154DFMRules.CheckFile (DRagLint.V154.DFM.pas) ?, [drag-lint]DRagLint.V154.DFM.TV154DFMRules.CheckRawBytes (DRagLint.V154.DFM.pas) ?, [drag-lint]DRagLint.V154.EXPR.Support.CheckBooleanPrecedence (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]DRagLint.V154.EXPR.Support.CheckContradictions (DRagLint.V154.EXPR.Support.pas) ?,
  /// [drag-lint]DRagLint.V154.EXPR.Support.CheckDuplicates (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]DRagLint.V154.EXPR.Support.CheckFunctionNameReads (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]DRagLint.V154.EXPR.Support.CheckLogicalChains (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]DRagLint.V154.EXPR.TV154EXPRRules.CheckDfm (DRagLint.V154.EXPR.pas) ?, [drag-lint]DRagLint.V154.EXPR.TV154EXPRRules.CheckFile (DRagLint.V154.EXPR.pas) ?, [drag-lint]DRagLint.V154.EXPR.TV154EXPRRules.CheckRawBytes (DRagLint.V154.EXPR.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.Create (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.TV154FLOWRules.CheckDfm (DRagLint.V154.FLOW.pas) ?, [drag-lint]DRagLint.V154.FLOW.TV154FLOWRules.CheckFile (DRagLint.V154.FLOW.pas) ?, [drag-lint]DRagLint.V154.FLOW.TV154FLOWRules.CheckRawBytes (DRagLint.V154.FLOW.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckFieldUse (DRagLint.V154.SCHEMA.Support.pas) ?,
  /// [drag-lint]DRagLint.V154.SCHEMA.Support.CheckForm (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckFormField (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckSiteName (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckSites (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckSiteType (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckUnit (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckUse (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.DatasetKeyOf (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.FactsOf (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.IsMadeField (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.StatedInUnit (DRagLint.V154.SCHEMA.Support.pas) ?,
  /// [drag-lint]DRagLint.V154.SCHEMA.Support.UsesOf (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckDfm (DRagLint.V154.SCHEMA.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckFile (DRagLint.V154.SCHEMA.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckRawBytes (DRagLint.V154.SCHEMA.pas) ?, [drag-lint]DRagLint.V154.SQL.Support.CallsInLoop (DRagLint.V154.SQL.Support.pas) ?, [drag-lint]DRagLint.V154.SQL.Support.CheckParamByNameInLoop (DRagLint.V154.SQL.Support.pas) ?, [drag-lint]DRagLint.V154.SQL.Support.CheckQueryInLoop (DRagLint.V154.SQL.Support.pas) ?, [drag-lint]DRagLint.V154.SQL.Support.CheckSqlParams (DRagLint.V154.SQL.Support.pas) ?, [drag-lint]DRagLint.V154.SQL.Support.LoadEdges (DRagLint.V154.SQL.Support.pas) ?, [drag-lint]DRagLint.V154.SQL.Support.NewFinding (DRagLint.V154.SQL.Support.pas) ?, [drag-lint]DRagLint.V154.SQL.TV154SQLRules.CheckDfm (DRagLint.V154.SQL.pas) ?,
  /// [drag-lint]DRagLint.V154.SQL.TV154SQLRules.CheckFile (DRagLint.V154.SQL.pas) ?, [drag-lint]DRagLint.V154.SQL.TV154SQLRules.CheckRawBytes (DRagLint.V154.SQL.pas) ?, [drag-lint]DRagLint.V156.DFMR.AddFinding (DRagLint.V156.DFMR.pas) ?, [drag-lint]DRagLint.V156.DFMR.TV156DFMRRules.CheckDfm (DRagLint.V156.DFMR.pas) ?, [drag-lint]DRagLint.V156.DFMR.TV156DFMRRules.CheckFile (DRagLint.V156.DFMR.pas) ?, [drag-lint]DRagLint.V156.DFMR.TV156DFMRRules.CheckRawBytes (DRagLint.V156.DFMR.pas) ?, [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnRun.Create (DRagLint.V156.FACTA.Support.pas) ?, [drag-lint]DRagLint.V156.FACTA.TV156FACTARules.CheckDfm (DRagLint.V156.FACTA.pas) ?, [drag-lint]DRagLint.V156.FACTA.TV156FACTARules.CheckFile (DRagLint.V156.FACTA.pas) ?, [drag-lint]DRagLint.V156.FACTA.TV156FACTARules.CheckRawBytes (DRagLint.V156.FACTA.pas) ?, [drag-lint]DRagLint.V156.G32.TV156G32Rules.CheckDfm (DRagLint.V156.G32.pas) ?,
  /// [drag-lint]DRagLint.V156.G32.TV156G32Rules.CheckFile (DRagLint.V156.G32.pas) ?, [drag-lint]DRagLint.V156.G32.TV156G32Rules.CheckRawBytes (DRagLint.V156.G32.pas) ?, [drag-lint]DRagLint.V156.MEMA.TV156MEMARules.CheckDfm (DRagLint.V156.MEMA.pas) ?, [drag-lint]DRagLint.V156.MEMA.TV156MEMARules.CheckFile (DRagLint.V156.MEMA.pas) ?, [drag-lint]DRagLint.V156.MEMA.TV156MEMARules.CheckRawBytes (DRagLint.V156.MEMA.pas) ?, [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.Create (DRagLint.V156.MEMB.Support.pas) ?, [drag-lint]DRagLint.V156.MEMB.TV156MEMBRules.CheckDfm (DRagLint.V156.MEMB.pas) ?, [drag-lint]DRagLint.V156.MEMB.TV156MEMBRules.CheckFile (DRagLint.V156.MEMB.pas) ?, [drag-lint]DRagLint.V156.MEMB.TV156MEMBRules.CheckRawBytes (DRagLint.V156.MEMB.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.CheckAssignmentNarrows (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.Create (DRagLint.V156.OOA1.Support.pas) ?,
  /// [drag-lint]DRagLint.V156.OOA1.TV156OOA1Rules.CheckDfm (DRagLint.V156.OOA1.pas) ?, [drag-lint]DRagLint.V156.OOA1.TV156OOA1Rules.CheckFile (DRagLint.V156.OOA1.pas) ?, [drag-lint]DRagLint.V156.OOA1.TV156OOA1Rules.CheckRawBytes (DRagLint.V156.OOA1.pas) ?, [drag-lint]DRagLint.V156.OOA2.Support.CheckAbstractNotOverridden (DRagLint.V156.OOA2.Support.pas) ?, [drag-lint]DRagLint.V156.OOA2.Support.CheckHandlerNeverRaised (DRagLint.V156.OOA2.Support.pas) ?, [drag-lint]DRagLint.V156.OOA2.Support.NewFinding (DRagLint.V156.OOA2.Support.pas) ?, [drag-lint]DRagLint.V156.OOA2.TV156OOA2Rules.CheckDfm (DRagLint.V156.OOA2.pas) ?, [drag-lint]DRagLint.V156.OOA2.TV156OOA2Rules.CheckFile (DRagLint.V156.OOA2.pas) ?, [drag-lint]DRagLint.V156.OOA2.TV156OOA2Rules.CheckRawBytes (DRagLint.V156.OOA2.pas) ?, [drag-lint]DRagLint.V156.OOB1.TV156OOB1Rules.CheckDfm (DRagLint.V156.OOB1.pas) ?, [drag-lint]DRagLint.V156.OOB1.TV156OOB1Rules.CheckFile (DRagLint.V156.OOB1.pas) ?,
  /// [drag-lint]DRagLint.V156.OOB1.TV156OOB1Rules.CheckRawBytes (DRagLint.V156.OOB1.pas) ?, [drag-lint]DRagLint.V156.OOB2.Support.TOob2Dunitx.Check (DRagLint.V156.OOB2.Support.pas) ?, [drag-lint]DRagLint.V156.OOB2.Support.TOob2Variant.Check (DRagLint.V156.OOB2.Support.pas) ?, [drag-lint]DRagLint.V156.OOB2.Support.TOob2VariantRun.Create (DRagLint.V156.OOB2.Support.pas) ?, [drag-lint]DRagLint.V156.OOB2.TV156OOB2Rules.CheckDfm (DRagLint.V156.OOB2.pas) ?, [drag-lint]DRagLint.V156.OOB2.TV156OOB2Rules.CheckFile (DRagLint.V156.OOB2.pas) ?, [drag-lint]DRagLint.V156.OOB2.TV156OOB2Rules.CheckRawBytes (DRagLint.V156.OOB2.pas) ?, [drag-lint]DRagLint.V156.THR.TV156THRRules.CheckDfm (DRagLint.V156.THR.pas) ?, [drag-lint]DRagLint.V156.THR.TV156THRRules.CheckFile (DRagLint.V156.THR.pas) ?, [drag-lint]DRagLint.V156.THR.TV156THRRules.CheckRawBytes (DRagLint.V156.THR.pas) ?, [drag-lint]DRagLint.V163.SMELL.TV163SmellRules.CheckDfm (DRagLint.V163.SMELL.pas) ?,
  /// [drag-lint]DRagLint.V163.SMELL.TV163SmellRules.CheckFile (DRagLint.V163.SMELL.pas) ?, [drag-lint]DRagLint.V163.SMELL.TV163SmellRules.CheckRawBytes (DRagLint.V163.SMELL.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TV164DIProjectRules.CheckDfm (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TV164DIProjectRules.CheckFile (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TV164DIProjectRules.CheckRawBytes (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.EnumCand.TV164EnumCandRules.CheckDfm (DRagLint.V164.EnumCand.pas) ?, [drag-lint]DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile (DRagLint.V164.EnumCand.pas) ?, [drag-lint]DRagLint.V164.EnumCand.TV164EnumCandRules.CheckRawBytes (DRagLint.V164.EnumCand.pas) ?, [drag-lint]DRagLint.V164.NOUI.TV164NoUiRules.CheckDfm (DRagLint.V164.NOUI.pas) ?, [drag-lint]DRagLint.V164.NOUI.TV164NoUiRules.CheckFile (DRagLint.V164.NOUI.pas) ?,
  /// [drag-lint]DRagLint.V164.NOUI.TV164NoUiRules.CheckRawBytes (DRagLint.V164.NOUI.pas) ?, [drag-lint]DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckDfm (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckFile (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckRawBytes (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]DRagLint.V164.Sonar.TV164SonarRules.CheckDfm (DRagLint.V164.Sonar.pas) ?, [drag-lint]DRagLint.V164.Sonar.TV164SonarRules.CheckFile (DRagLint.V164.Sonar.pas) ?, [drag-lint]DRagLint.V164.Sonar.TV164SonarRules.CheckRawBytes (DRagLint.V164.Sonar.pas) ?, [drag-lint]DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckDfm (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckFile (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckRawBytes (DRagLint.V165.DivZeroFlow.pas) ?,
  /// [drag-lint]DRagLint.V165.EnumRules.RuleOn (DRagLint.V165.EnumRules.pas) ?, [drag-lint]DRagLint.V165.EnumRules.TV165EnumRules.CheckDfm (DRagLint.V165.EnumRules.pas) ?, [drag-lint]DRagLint.V165.EnumRules.TV165EnumRules.CheckFile (DRagLint.V165.EnumRules.pas) ?, [drag-lint]DRagLint.V165.EnumRules.TV165EnumRules.CheckRawBytes (DRagLint.V165.EnumRules.pas) ?, [drag-lint]DRagLint.V165.RCA.TV165RCARules.CheckDfm (DRagLint.V165.RCA.pas) ?, [drag-lint]DRagLint.V165.RCA.TV165RCARules.CheckFile (DRagLint.V165.RCA.pas) ?, [drag-lint]DRagLint.V165.RCA.TV165RCARules.CheckRawBytes (DRagLint.V165.RCA.pas) ?, [drag-lint]DRagLint.V165.RCB.TV165RCBRules.CheckDfm (DRagLint.V165.RCB.pas) ?, [drag-lint]DRagLint.V165.RCB.TV165RCBRules.CheckFile (DRagLint.V165.RCB.pas) ?, [drag-lint]DRagLint.V165.RCB.TV165RCBRules.CheckRawBytes (DRagLint.V165.RCB.pas) ?, [drag-lint]DRagLint.V165.RCC.TV165RCCRules.CheckDfm (DRagLint.V165.RCC.pas) ?,
  /// [drag-lint]DRagLint.V165.RCC.TV165RCCRules.CheckFile (DRagLint.V165.RCC.pas) ?, [drag-lint]DRagLint.V165.RCC.TV165RCCRules.CheckRawBytes (DRagLint.V165.RCC.pas) ?, [drag-lint]DRagLint.V165.RCD.CreateHandlers (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.RCD.TV165RCDRules.CheckDfm (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.RCD.TV165RCDRules.CheckFile (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.RCD.TV165RCDRules.CheckRawBytes (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckDfm (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckFile (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckRawBytes (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckDfm (DRagLint.V165.REPO.Ext2.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckFile (DRagLint.V165.REPO.Ext2.pas) ?,
  /// [drag-lint]DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckRawBytes (DRagLint.V165.REPO.Ext2.pas) ?, [drag-lint]DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckDfm (DRagLint.V165.Sonar2.pas) ?, [drag-lint]DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckFile (DRagLint.V165.Sonar2.pas) ?, [drag-lint]DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckRawBytes (DRagLint.V165.Sonar2.pas) ?, [drag-lint]DRagLint.V166.R4.TV166R4Rules.CheckDfm (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.R4.TV166R4Rules.CheckFile (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.R4.TV166R4Rules.CheckRawBytes (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.RCE1.TV166RCE1Rules.CheckDfm (DRagLint.V166.RCE1.pas) ?, [drag-lint]DRagLint.V166.RCE1.TV166RCE1Rules.CheckFile (DRagLint.V166.RCE1.pas) ?, [drag-lint]DRagLint.V166.RCE1.TV166RCE1Rules.CheckRawBytes (DRagLint.V166.RCE1.pas) ?, [drag-lint]DRagLint.V166.RCE2.TV166RCE2Rules.CheckDfm (DRagLint.V166.RCE2.pas) ?,
  /// [drag-lint]DRagLint.V166.RCE2.TV166RCE2Rules.CheckFile (DRagLint.V166.RCE2.pas) ?, [drag-lint]DRagLint.V166.RCE2.TV166RCE2Rules.CheckRawBytes (DRagLint.V166.RCE2.pas) ?, [drag-lint]DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckDfm (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckFile (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckRawBytes (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]DRagLint.V166.VariantPunning.TVrpRun.Create (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]DRagLint.V167.RCF1.TV167RCF1Rules.CheckDfm (DRagLint.V167.RCF1.pas) ?, [drag-lint]DRagLint.V167.RCF1.TV167RCF1Rules.CheckFile (DRagLint.V167.RCF1.pas) ?, [drag-lint]DRagLint.V167.RCF1.TV167RCF1Rules.CheckRawBytes (DRagLint.V167.RCF1.pas) ?, [drag-lint]DRagLint.V167.RCF2.Enabled (DRagLint.V167.RCF2.pas) ?,
  /// [drag-lint]DRagLint.V167.RCF2.TV167RCF2Rules.CheckDfm (DRagLint.V167.RCF2.pas) ?, [drag-lint]DRagLint.V167.RCF2.TV167RCF2Rules.CheckFile (DRagLint.V167.RCF2.pas) ?, [drag-lint]DRagLint.V167.RCF2.TV167RCF2Rules.CheckRawBytes (DRagLint.V167.RCF2.pas) ?, [drag-lint]DRagLint.V167.RCF3.TV167RCF3Rules.CheckDfm (DRagLint.V167.RCF3.pas) ?, [drag-lint]DRagLint.V167.RCF3.TV167RCF3Rules.CheckFile (DRagLint.V167.RCF3.pas) ?, [drag-lint]DRagLint.V167.RCF3.TV167RCF3Rules.CheckRawBytes (DRagLint.V167.RCF3.pas) ?, [drag-lint]DRagLint.V167.RCG1.TV167RCG1Rules.CheckDfm (DRagLint.V167.RCG1.pas) ?, [drag-lint]DRagLint.V167.RCG1.TV167RCG1Rules.CheckFile (DRagLint.V167.RCG1.pas) ?, [drag-lint]DRagLint.V167.RCG1.TV167RCG1Rules.CheckRawBytes (DRagLint.V167.RCG1.pas) ?, [drag-lint]DRagLint.V167.RCG2.TV167RCG2Rules.CheckDfm (DRagLint.V167.RCG2.pas) ?, [drag-lint]DRagLint.V167.RCG2.TV167RCG2Rules.CheckFile (DRagLint.V167.RCG2.pas) ?,
  /// [drag-lint]DRagLint.V167.RCG2.TV167RCG2Rules.CheckRawBytes (DRagLint.V167.RCG2.pas) ?, [drag-lint]DRagLint.V167.RCG3.TV167RCG3Rules.CheckDfm (DRagLint.V167.RCG3.pas) ?, [drag-lint]DRagLint.V167.RCG3.TV167RCG3Rules.CheckFile (DRagLint.V167.RCG3.pas) ?, [drag-lint]DRagLint.V167.RCG3.TV167RCG3Rules.CheckRawBytes (DRagLint.V167.RCG3.pas) ?, [drag-lint]DRagLint.V167.RCG4.CheckRootInput (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.FileWants (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.TDefaultPropRun.Create (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.TGuardRun.Create (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.TV167RCG4Rules.CheckDfm (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.TV167RCG4Rules.CheckFile (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.TV167RCG4Rules.CheckRawBytes (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V168.SCA.RuleOn (DRagLint.V168.SCA.pas) ?,
  /// [drag-lint]DRagLint.V168.SCA.TV168SCARules.CheckDfm (DRagLint.V168.SCA.pas) ?, [drag-lint]DRagLint.V168.SCA.TV168SCARules.CheckFile (DRagLint.V168.SCA.pas) ?, [drag-lint]DRagLint.V168.SCA.TV168SCARules.CheckRawBytes (DRagLint.V168.SCA.pas) ?, [drag-lint]DRagLint.V169.AliasRules.TAliasRun.Create (DRagLint.V169.AliasRules.pas) ?, [drag-lint]DRagLint.V169.AliasRules.TV169AliasRules.CheckFile (DRagLint.V169.AliasRules.pas) ?, [drag-lint]DRagLint.V169.ConstStr.TV169ConstStrRules.CheckDfm (DRagLint.V169.ConstStr.pas) ?, [drag-lint]DRagLint.V169.ConstStr.TV169ConstStrRules.CheckFile (DRagLint.V169.ConstStr.pas) ?, [drag-lint]DRagLint.V169.ConstStr.TV169ConstStrRules.CheckRawBytes (DRagLint.V169.ConstStr.pas) ?, [drag-lint]DRagLint.V169.RcH1.TV169RcH1Rules.CheckDfm (DRagLint.V169.RcH1.pas) ?, [drag-lint]DRagLint.V169.RcH1.TV169RcH1Rules.CheckFile (DRagLint.V169.RcH1.pas) ?, [drag-lint]DRagLint.V169.RcH1.TV169RcH1Rules.CheckRawBytes (DRagLint.V169.RcH1.pas) ?,
  /// [drag-lint]DRagLint.V169.RcH2.TRcH2Checks.ThreadGlobals (DRagLint.V169.RcH2.pas) ?, [drag-lint]DRagLint.V169.RcH2.TV169RcH2Rules.CheckDfm (DRagLint.V169.RcH2.pas) ?, [drag-lint]DRagLint.V169.RcH2.TV169RcH2Rules.CheckFile (DRagLint.V169.RcH2.pas) ?, [drag-lint]DRagLint.V169.RcH2.TV169RcH2Rules.CheckRawBytes (DRagLint.V169.RcH2.pas) ?, [drag-lint]DRagLint.V171.LocalTime.TLocalTimeCheck.Check (DRagLint.V171.LocalTime.pas) ?, [drag-lint]DRagLint.V171.LocalTime.TLocalTimeScan.Create (DRagLint.V171.LocalTime.pas) ?, [drag-lint]DRagLint.V171.RuleRes.TResScan.Create (DRagLint.V171.RuleRes.pas) ?, [drag-lint]DRagLint.V171.RuleRes.TV171RuleResRules.CheckFile (DRagLint.V171.RuleRes.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2AllocRun.Create (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2SizeChecks.AllocSize (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TV200RuleSec2Rules.CheckFile (DRagLint.V200.RuleSec2.pas) ?,
  /// [drag-lint]DRagLint.V200.SqlRules.TV200SqlRules.CheckDfm (DRagLint.V200.SqlRules.pas) ?, [drag-lint]DRagLint.V200.SqlRules.TV200SqlRules.CheckFile (DRagLint.V200.SqlRules.pas) ?, [drag-lint]DRagLint.V210.Ast.TV210Unit.Create (DRagLint.V210.Ast.pas) ?, [drag-lint]DRagLint.V210.Ast.V210Run (DRagLint.V210.Ast.pas) ?, [drag-lint]DRagLint.V210.BugShape.Support.TBugShapeUnit.Create (DRagLint.V210.BugShape.Support.pas) ?, [drag-lint]DRagLint.V210.BugShapes.TV210BugShapeRules.CheckFile (DRagLint.V210.BugShapes.pas) ?, [drag-lint]DRagLint.V210.DataShapes.TV210DataShapeRules.CheckFile (DRagLint.V210.DataShapes.pas) ?, [drag-lint]DRagLint.V210.DroppedFresh.TV210DroppedFresh.CheckFile (DRagLint.V210.DroppedFresh.pas) ?, [drag-lint]DRagLint.V210.EvalOrder.TV210EvalOrder.CheckFile (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]DRagLint.V210.HResult.TV210HResult.CheckFile (DRagLint.V210.HResult.pas) ?, [drag-lint]DRagLint.V210.LastError.TV210LastError.CheckFile (DRagLint.V210.LastError.pas) ?,
  /// [drag-lint]DRagLint.V210.LockRules.TLockScan.Create (DRagLint.V210.LockRules.pas) ?, [drag-lint]DRagLint.V210.LockRules.TV210LockRules.CheckFile (DRagLint.V210.LockRules.pas) ?, [drag-lint]DRagLint.V210.Modern.TV210ModernRules.CheckFile (DRagLint.V210.Modern.pas) ?, [drag-lint]DRagLint.V210.Modern.TV210ModernRules.HitsOf (DRagLint.V210.Modern.pas) ?, [drag-lint]DRagLint.V210.NotImplemented.TV210NotImplemented.CheckFile (DRagLint.V210.NotImplemented.pas) ?, [drag-lint]DRagLint.V210.NumRules.TNumScan.Create (DRagLint.V210.NumRules.pas) ?, [drag-lint]DRagLint.V210.NumRules.TV210NumRules.CheckFile (DRagLint.V210.NumRules.pas) ?, [drag-lint]DRagLint.V210.RegexInLoop.TV210RegexInLoop.CheckFile (DRagLint.V210.RegexInLoop.pas) ?, [drag-lint]DRagLint.V210.RootDelete.TV210RootDelete.CheckFile (DRagLint.V210.RootDelete.pas) ?, [drag-lint]DRagLint.V210.SchemaRules.TV210SchemaRules.CheckDfm (DRagLint.V210.SchemaRules.pas) ?,
  /// [drag-lint]DRagLint.V210.SchemaRules.TV210SchemaRules.CheckFile (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]DRagLint.V210.ThreadCode.TThreadCode.Create (DRagLint.V210.ThreadCode.pas) ?, [drag-lint]DRagLint.V210.ThreadRules.TThreadChecks.Create (DRagLint.V210.ThreadRules.pas) ?, [drag-lint]DRagLint.V210.ThreadRules.TV210ThreadRules.CheckFile (DRagLint.V210.ThreadRules.pas) ?, [drag-lint]V164.DI.Ast.TV164DiAstRules.CheckDfm (V164.DI.Ast.pas) ?, [drag-lint]V164.DI.Ast.TV164DiAstRules.CheckFile (V164.DI.Ast.pas) ?, [drag-lint]V164.DI.Ast.TV164DiAstRules.CheckRawBytes (V164.DI.Ast.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI, [drag-lint]DRagLint.Fix.V210.Modern, [drag-lint]DRagLint.V151.Api, [drag-lint]DRagLint.V151.APP, [drag-lint]DRagLint.V151.CMP, [drag-lint]DRagLint.V151.DFMA, [drag-lint]DRagLint.V151.DFMB, [drag-lint]DRagLint.V151.Dispatch, [drag-lint]DRagLint.V151.DS, [drag-lint]DRagLint.V151.EXC, [drag-lint]DRagLint.V151.MEM, [drag-lint]DRagLint.V151.OO, [drag-lint]DRagLint.V151.RTLCOLL, [drag-lint]DRagLint.V151.RTLSTR, [drag-lint]DRagLint.V151.STY, [drag-lint]DRagLint.V151.THRA, [drag-lint]DRagLint.V151.THRB, [drag-lint]DRagLint.V151.TXT, [drag-lint]DRagLint.V151.TYP, [drag-lint]DRagLint.V151.TYP.Support, [drag-lint]DRagLint.V152.APP2, [drag-lint]DRagLint.V152.ATLA, [drag-lint]DRagLint.V152.ATLB, [drag-lint]DRagLint.V152.DEFAULTS, [drag-lint]DRagLint.V152.DOCPOL, [drag-lint]DRagLint.V152.FPS, [drag-lint]DRagLint.V152.PROJ2, [drag-lint]DRagLint.V152.PTW, [drag-lint]DRagLint.V152.RTTI5, [drag-lint]DRagLint.V152.UNCONN,
  /// [drag-lint]DRagLint.V152.XCONST, [drag-lint]DRagLint.V154.DFM, [drag-lint]DRagLint.V154.EXPR, [drag-lint]DRagLint.V154.EXPR.Support, [drag-lint]DRagLint.V154.FLOW, [drag-lint]DRagLint.V154.FLOW.Support, [drag-lint]DRagLint.V154.SCHEMA, [drag-lint]DRagLint.V154.SCHEMA.Support, [drag-lint]DRagLint.V154.SQL, [drag-lint]DRagLint.V154.SQL.Support, [drag-lint]DRagLint.V156.DFMR, [drag-lint]DRagLint.V156.FACTA, [drag-lint]DRagLint.V156.FACTA.Support, [drag-lint]DRagLint.V156.G32, [drag-lint]DRagLint.V156.MEMA, [drag-lint]DRagLint.V156.MEMB, [drag-lint]DRagLint.V156.MEMB.Support, [drag-lint]DRagLint.V156.OOA1, [drag-lint]DRagLint.V156.OOA1.Support, [drag-lint]DRagLint.V156.OOA2, [drag-lint]DRagLint.V156.OOA2.Support, [drag-lint]DRagLint.V156.OOB1, [drag-lint]DRagLint.V156.OOB2, [drag-lint]DRagLint.V156.OOB2.Support, [drag-lint]DRagLint.V156.THR, [drag-lint]DRagLint.V163.SMELL, [drag-lint]DRagLint.V164.DI.Project, [drag-lint]DRagLint.V164.EnumCand, [drag-lint]DRagLint.V164.NOUI,
  /// [drag-lint]DRagLint.V164.REPO.Lookup, [drag-lint]DRagLint.V164.Sonar, [drag-lint]DRagLint.V165.DivZeroFlow, [drag-lint]DRagLint.V165.EnumRules, [drag-lint]DRagLint.V165.RCA, [drag-lint]DRagLint.V165.RCB, [drag-lint]DRagLint.V165.RCC, [drag-lint]DRagLint.V165.RCD, [drag-lint]DRagLint.V165.REPO.Ext, [drag-lint]DRagLint.V165.REPO.Ext2, [drag-lint]DRagLint.V165.Sonar2, [drag-lint]DRagLint.V166.R4, [drag-lint]DRagLint.V166.RCE1, [drag-lint]DRagLint.V166.RCE2, [drag-lint]DRagLint.V166.VariantPunning, [drag-lint]DRagLint.V167.RCF1, [drag-lint]DRagLint.V167.RCF2, [drag-lint]DRagLint.V167.RCF3, [drag-lint]DRagLint.V167.RCG1, [drag-lint]DRagLint.V167.RCG2, [drag-lint]DRagLint.V167.RCG3, [drag-lint]DRagLint.V167.RCG4, [drag-lint]DRagLint.V168.SCA, [drag-lint]DRagLint.V169.AliasRules, [drag-lint]DRagLint.V169.ConstStr, [drag-lint]DRagLint.V169.RcH1, [drag-lint]DRagLint.V169.RcH2, [drag-lint]DRagLint.V171.LocalTime, [drag-lint]DRagLint.V171.RuleRes, [drag-lint]DRagLint.V200.RuleSec2,
  /// [drag-lint]DRagLint.V200.SqlRules, [drag-lint]DRagLint.V210.Ast, [drag-lint]DRagLint.V210.BugShape.Support, [drag-lint]DRagLint.V210.BugShapes, [drag-lint]DRagLint.V210.DataShapes, [drag-lint]DRagLint.V210.DroppedFresh, [drag-lint]DRagLint.V210.EvalOrder, [drag-lint]DRagLint.V210.HResult, [drag-lint]DRagLint.V210.LastError, [drag-lint]DRagLint.V210.LockRules, [drag-lint]DRagLint.V210.Modern, [drag-lint]DRagLint.V210.NotImplemented, [drag-lint]DRagLint.V210.NumRules, [drag-lint]DRagLint.V210.RegexInLoop, [drag-lint]DRagLint.V210.RootDelete, [drag-lint]DRagLint.V210.SchemaRules, [drag-lint]DRagLint.V210.ThreadCode, [drag-lint]DRagLint.V210.ThreadRules, [drag-lint]V164.DI.Ast</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV151FileCtx = record
    Path      : string;         // the .pas being linted, as the verb resolved it
    DfmPath   : string;         // sibling .dfm when it exists, else ''
    Cfg       : TLintConfig;
    Store     : ISymbolStore;   // project index, or nil
    FileId    : Int64;          // Path's id in Store, or 0
    LibStore  : ISymbolStore;   // platform library index, or nil
    NarrowRule: string;         // --rule of this run, '' = every rule
    /// <summary>Answers whether the program the file belongs to has a console; nil when the program is unknown.</summary>
    /// <remarks>1.54.1 CONSOLE: set by the verb after Make (a loose file leaves it nil). The first call reads the
    /// program source and its .dproj, later calls of the same run answer from memory.</remarks>
    ProgramHasConsole: TProgramConsoleProbe;
    /// <summary>The run's final report filter (--disable, the config, a --profile, default-off, a dl:ok marker); nil = no filter.</summary>
    /// <remarks>2.4 PROFILECERT24: set by the verb after Make. Wants answers False for an id it drops, so a lane never
    /// computes a rule whose findings the filter would remove (cost only; the findings are the same).</remarks>
    Keep: TFunc<string, Boolean>;
    /// <summary>The rule --fix-rule names, or '' (2.9).</summary>
    /// <remarks>Set by the lint of one file after Make. A lane that leaves a line to another rule still reports it when the fix of its
    /// own rule is asked for.</remarks>
    FixAsked: string;
    /// <summary>True when the run was narrowed by --rule, to one rule or to a list (2.9). NarrowRule holds only a single one.</summary>
    Narrowed: Boolean;
    /// <summary>True when this run reports ARuleId (no --rule, or --rule ARuleId).</summary>
    /// <param name="ARuleId">A rule id the lane is about to compute.</param>
    /// <returns>False when --rule names another rule, when Keep is set and drops ARuleId, or when ARuleId already
    /// overran the per-rule time budget on this file (DRagLint.Core.LintBudget, 1.52 D9).</returns>
    /// <remarks>
    /// Also marks the start of ARuleId's time slice for that budget: call it right
    /// before computing the rule.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.APP.TV151APPRules.CheckFile (DRagLint.V151.APP.pas), DRagLint.V151.CMP.TCmpRun.CheckPaintRoutines (DRagLint.V151.CMP.pas), DRagLint.V151.CMP.TCmpRun.Run (DRagLint.V151.CMP.pas), DRagLint.V151.DFMA.TV151DFMARules.CheckDfm (DRagLint.V151.DFMA.pas), DRagLint.V151.DFMA.TV151DFMARules.CheckFile (DRagLint.V151.DFMA.pas) (+82 more)</para>
    /// <para>Calls: DRagLint.Core.LintBudget.RuleBudgetEnter, System.SysUtils.SameText/2</para>
    /// <para>Returns: ((NarrowRule = '') or SameText(NarrowRule, ARuleId)) and RuleBudgetEnter(ARuleId)</para>
    /// <para>Reads: NarrowRule</para>
    /// <seealso cref="DRagLint.Core.LintBudget.RuleBudgetEnter"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Make"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Wants(const ARuleId: string): Boolean;
    /// <summary>Builds the context; finds the sibling .dfm itself.</summary>
    /// <param name="APath">The .pas file.</param>
    /// <param name="ACfg">The run's lint configuration.</param>
    /// <param name="AStore">Project index or nil.</param>
    /// <param name="AFileId">APath's file id in AStore, or 0.</param>
    /// <param name="ALibStore">Library index or nil.</param>
    /// <param name="ANarrowRule">The run's --rule, '' for all.</param>
    /// <returns>The filled context.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoLint (DRagLint.CLI.pas), DRagLint.CLI.DoLintAll (DRagLint.CLI.pas)</para>
    /// <para>Calls: Default</para>
    /// <para>Returns: Default(TV151FileCtx)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Make(const APath: string; const ACfg: TLintConfig; const AStore: ISymbolStore;
      AFileId: Int64; const ALibStore: ISymbolStore; const ANarrowRule: string): TV151FileCtx; static;
  end;

  /// <summary>Everything a project-wide v151 check gets (lint-all only).</summary>
  /// <remarks>
  /// Store is never nil here (lint-all requires an index); LibStore
  /// may be nil. FilePaths = every .pas lint-all walked; ProjectPath = the
  /// --project argument or ''.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.V151.Api.pas) ?, [drag-lint]declaration (DRagLint.V151.APP.pas) ?, [drag-lint]declaration (DRagLint.V151.CMP.pas) ?, [drag-lint]declaration (DRagLint.V151.DFMA.pas) ?, [drag-lint]declaration (DRagLint.V151.DFMB.pas) ?, [drag-lint]declaration (DRagLint.V151.Dispatch.pas) ?, [drag-lint]declaration (DRagLint.V151.DS.pas) ?, [drag-lint]declaration (DRagLint.V151.EXC.pas) ?, [drag-lint]declaration (DRagLint.V151.MEM.pas) ?, [drag-lint]declaration (DRagLint.V151.OO.pas) ?, [drag-lint]declaration (DRagLint.V151.RTLCOLL.pas) ?, [drag-lint]declaration (DRagLint.V151.RTLSTR.pas) ?, [drag-lint]declaration (DRagLint.V151.STY.pas) ?, [drag-lint]declaration (DRagLint.V151.THRA.pas) ?, [drag-lint]declaration (DRagLint.V151.THRB.pas) ?, [drag-lint]declaration (DRagLint.V151.TXT.pas) ?, [drag-lint]declaration (DRagLint.V151.TYP.pas) ?, [drag-lint]declaration (DRagLint.V152.APP2.pas) ?, [drag-lint]declaration (DRagLint.V152.ATLA.pas) ?,
  /// [drag-lint]declaration (DRagLint.V152.ATLB.pas) ?, [drag-lint]declaration (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]declaration (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]declaration (DRagLint.V152.FPS.pas) ?, [drag-lint]declaration (DRagLint.V152.PROJ2.pas) ?, [drag-lint]declaration (DRagLint.V152.PTW.pas) ?, [drag-lint]declaration (DRagLint.V152.RTTI5.pas) ?, [drag-lint]declaration (DRagLint.V152.UNCONN.pas) ?, [drag-lint]declaration (DRagLint.V152.XCONST.pas) ?, [drag-lint]declaration (DRagLint.V154.DFM.pas) ?, [drag-lint]declaration (DRagLint.V154.EXPR.pas) ?, [drag-lint]declaration (DRagLint.V154.FLOW.pas) ?, [drag-lint]declaration (DRagLint.V154.SCHEMA.pas) ?, [drag-lint]declaration (DRagLint.V154.SQL.pas) ?, [drag-lint]declaration (DRagLint.V156.DFMR.pas) ?, [drag-lint]declaration (DRagLint.V156.FACTA.pas) ?, [drag-lint]declaration (DRagLint.V156.G32.pas) ?, [drag-lint]declaration (DRagLint.V156.MEMA.pas) ?, [drag-lint]declaration (DRagLint.V156.MEMB.pas) ?,
  /// [drag-lint]declaration (DRagLint.V156.OOA1.pas) ?, [drag-lint]declaration (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.OOA2.pas) ?, [drag-lint]declaration (DRagLint.V156.OOB1.pas) ?, [drag-lint]declaration (DRagLint.V156.OOB2.pas) ?, [drag-lint]declaration (DRagLint.V156.THR.pas) ?, [drag-lint]declaration (DRagLint.V163.SMELL.pas) ?, [drag-lint]declaration (DRagLint.V164.DI.Project.pas) ?, [drag-lint]declaration (DRagLint.V164.EnumCand.pas) ?, [drag-lint]declaration (DRagLint.V164.NOUI.pas) ?, [drag-lint]declaration (DRagLint.V164.REPO.Dfm.pas) ?, [drag-lint]declaration (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]declaration (DRagLint.V164.Sonar.pas) ?, [drag-lint]declaration (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]declaration (DRagLint.V165.EnumRules.pas) ?, [drag-lint]declaration (DRagLint.V165.RCA.pas) ?, [drag-lint]declaration (DRagLint.V165.RCB.pas) ?, [drag-lint]declaration (DRagLint.V165.RCC.pas) ?,
  /// [drag-lint]declaration (DRagLint.V165.RCD.pas) ?, [drag-lint]declaration (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]declaration (DRagLint.V165.REPO.Ext2.pas) ?, [drag-lint]declaration (DRagLint.V165.Sonar2.pas) ?, [drag-lint]declaration (DRagLint.V166.R4.pas) ?, [drag-lint]declaration (DRagLint.V166.RCE1.pas) ?, [drag-lint]declaration (DRagLint.V166.RCE2.pas) ?, [drag-lint]declaration (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]declaration (DRagLint.V167.DataModule.pas) ?, [drag-lint]declaration (DRagLint.V167.RCF1.pas) ?, [drag-lint]declaration (DRagLint.V167.RCF2.pas) ?, [drag-lint]declaration (DRagLint.V167.RCF3.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG1.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG2.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG3.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG4.pas) ?, [drag-lint]declaration (DRagLint.V168.SCA.pas) ?, [drag-lint]declaration (DRagLint.V169.AliasRules.pas) ?,
  /// [drag-lint]declaration (DRagLint.V169.ConstStr.pas) ?, [drag-lint]declaration (DRagLint.V169.RcH1.pas) ?, [drag-lint]declaration (DRagLint.V169.RcH2.pas) ?, [drag-lint]declaration (DRagLint.V169.Sonar4.pas) ?, [drag-lint]declaration (DRagLint.V171.RuleRes.pas) ?, [drag-lint]declaration (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]declaration (DRagLint.V200.SqlRules.pas) ?, [drag-lint]declaration (DRagLint.V210.BugShapes.pas) ?, [drag-lint]declaration (DRagLint.V210.DataShapes.pas) ?, [drag-lint]declaration (DRagLint.V210.Modern.pas) ?, [drag-lint]declaration (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]declaration (V164.DI.Ast.pas) ?, [drag-lint]DRagLint.CLI.DoLintAll (DRagLint.CLI.pas), [drag-lint]DRagLint.V151.Api.TV151ProjectCtx.Make (DRagLint.V151.Api.pas), [drag-lint]DRagLint.V151.APP.TV151APPRules.CheckProject (DRagLint.V151.APP.pas) ?, [drag-lint]DRagLint.V151.CMP.TV151CMPRules.CheckProject (DRagLint.V151.CMP.pas) ?,
  /// [drag-lint]DRagLint.V151.DFMA.TV151DFMARules.CheckProject (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMB.TV151DFMBRules.CheckProject (DRagLint.V151.DFMB.pas) ?, [drag-lint]DRagLint.V151.Dispatch.NoProjectCheck (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.TV151Dispatch.CheckProject (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.DS.TV151DSRules.CheckProject (DRagLint.V151.DS.pas) ?, [drag-lint]DRagLint.V151.EXC.TV151EXCRules.CheckProject (DRagLint.V151.EXC.pas) ?, [drag-lint]DRagLint.V151.MEM.TV151MEMRules.CheckProject (DRagLint.V151.MEM.pas) ?, [drag-lint]DRagLint.V151.OO.TV151OORules.CheckProject (DRagLint.V151.OO.pas) ?, [drag-lint]DRagLint.V151.RTLCOLL.TV151RTLCOLLRules.CheckProject (DRagLint.V151.RTLCOLL.pas) ?, [drag-lint]DRagLint.V151.RTLSTR.TV151RTLSTRRules.CheckProject (DRagLint.V151.RTLSTR.pas) ?, [drag-lint]DRagLint.V151.STY.TV151STYRules.CheckProject (DRagLint.V151.STY.pas) ?,
  /// [drag-lint]DRagLint.V151.THRA.TV151THRARules.CheckProject (DRagLint.V151.THRA.pas) ?, [drag-lint]DRagLint.V151.THRB.TV151THRBRules.CheckProject (DRagLint.V151.THRB.pas) ?, [drag-lint]DRagLint.V151.TXT.TV151TXTRules.CheckProject (DRagLint.V151.TXT.pas) ?, [drag-lint]DRagLint.V151.TYP.TV151TYPRules.CheckProject (DRagLint.V151.TYP.pas) ?, [drag-lint]DRagLint.V152.APP2.TV152APP2Rules.CheckProject (DRagLint.V152.APP2.pas) ?, [drag-lint]DRagLint.V152.ATLA.TV152ATLARules.CheckProject (DRagLint.V152.ATLA.pas) ?, [drag-lint]DRagLint.V152.ATLB.TV152ATLBRules.CheckProject (DRagLint.V152.ATLB.pas) ?, [drag-lint]DRagLint.V152.DEFAULTS.TV152DEFAULTSRules.CheckProject (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]DRagLint.V152.DOCPOL.TV152DOCPOLRules.CheckProject (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]DRagLint.V152.FPS.TV152FPSRules.CheckProject (DRagLint.V152.FPS.pas) ?, [drag-lint]DRagLint.V152.PROJ2.TV152PROJ2Rules.CheckProject (DRagLint.V152.PROJ2.pas) ?,
  /// [drag-lint]DRagLint.V152.PTW.TV152PTWRules.CheckProject (DRagLint.V152.PTW.pas) ?, [drag-lint]DRagLint.V152.RTTI5.TV152RTTI5Rules.CheckProject (DRagLint.V152.RTTI5.pas) ?, [drag-lint]DRagLint.V152.UNCONN.TV152UNCONNRules.CheckProject (DRagLint.V152.UNCONN.pas) ?, [drag-lint]DRagLint.V152.XCONST.TV152XCONSTRules.CheckProject (DRagLint.V152.XCONST.pas) ?, [drag-lint]DRagLint.V154.DFM.TV154DFMRules.CheckProject (DRagLint.V154.DFM.pas) ?, [drag-lint]DRagLint.V154.EXPR.TV154EXPRRules.CheckProject (DRagLint.V154.EXPR.pas) ?, [drag-lint]DRagLint.V154.FLOW.TV154FLOWRules.CheckProject (DRagLint.V154.FLOW.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckProject (DRagLint.V154.SCHEMA.pas) ?, [drag-lint]DRagLint.V154.SQL.TV154SQLRules.CheckProject (DRagLint.V154.SQL.pas) ?, [drag-lint]DRagLint.V156.DFMR.TV156DFMRRules.CheckProject (DRagLint.V156.DFMR.pas) ?, [drag-lint]DRagLint.V156.FACTA.TV156FACTARules.CheckProject (DRagLint.V156.FACTA.pas) ?,
  /// [drag-lint]DRagLint.V156.G32.TV156G32Rules.CheckProject (DRagLint.V156.G32.pas) ?, [drag-lint]DRagLint.V156.MEMA.TV156MEMARules.CheckProject (DRagLint.V156.MEMA.pas) ?, [drag-lint]DRagLint.V156.MEMB.TV156MEMBRules.CheckProject (DRagLint.V156.MEMB.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.CheckAmbiguousUnitReference (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.TV156OOA1Rules.CheckProject (DRagLint.V156.OOA1.pas) ?, [drag-lint]DRagLint.V156.OOA2.TV156OOA2Rules.CheckProject (DRagLint.V156.OOA2.pas) ?, [drag-lint]DRagLint.V156.OOB1.TV156OOB1Rules.CheckProject (DRagLint.V156.OOB1.pas) ?, [drag-lint]DRagLint.V156.OOB2.TV156OOB2Rules.CheckProject (DRagLint.V156.OOB2.pas) ?, [drag-lint]DRagLint.V156.THR.TV156THRRules.CheckProject (DRagLint.V156.THR.pas) ?, [drag-lint]DRagLint.V163.SMELL.TV163SmellRules.CheckProject (DRagLint.V163.SMELL.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TV164DIProjectRules.CheckProject (DRagLint.V164.DI.Project.pas) ?,
  /// [drag-lint]DRagLint.V164.EnumCand.TV164EnumCandRules.CheckProject (DRagLint.V164.EnumCand.pas) ?, [drag-lint]DRagLint.V164.NOUI.TV164NoUiRules.CheckProject (DRagLint.V164.NOUI.pas) ?, [drag-lint]DRagLint.V164.REPO.Dfm.TV164REPODfmRules.CheckProject (DRagLint.V164.REPO.Dfm.pas) ?, [drag-lint]DRagLint.V164.REPO.Lookup.RuleRuns (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckProject (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]DRagLint.V164.Sonar.TV164SonarRules.CheckProject (DRagLint.V164.Sonar.pas) ?, [drag-lint]DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckProject (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]DRagLint.V165.EnumRules.TV165EnumRules.CheckProject (DRagLint.V165.EnumRules.pas) ?, [drag-lint]DRagLint.V165.RCA.TV165RCARules.CheckProject (DRagLint.V165.RCA.pas) ?, [drag-lint]DRagLint.V165.RCB.TV165RCBRules.CheckProject (DRagLint.V165.RCB.pas) ?,
  /// [drag-lint]DRagLint.V165.RCC.TV165RCCRules.CheckProject (DRagLint.V165.RCC.pas) ?, [drag-lint]DRagLint.V165.RCD.TV165RCDRules.CheckProject (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckProject (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckProject (DRagLint.V165.REPO.Ext2.pas) ?, [drag-lint]DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckProject (DRagLint.V165.Sonar2.pas) ?, [drag-lint]DRagLint.V166.R4.TV166R4Rules.CheckProject (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.RCE1.TV166RCE1Rules.CheckProject (DRagLint.V166.RCE1.pas) ?, [drag-lint]DRagLint.V166.RCE2.TV166RCE2Rules.CheckProject (DRagLint.V166.RCE2.pas) ?, [drag-lint]DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckProject (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]DRagLint.V167.DataModule.TV167DataModuleRules.CheckProject (DRagLint.V167.DataModule.pas) ?,
  /// [drag-lint]DRagLint.V167.RCF1.TV167RCF1Rules.CheckProject (DRagLint.V167.RCF1.pas) ?, [drag-lint]DRagLint.V167.RCF2.TV167RCF2Rules.CheckProject (DRagLint.V167.RCF2.pas) ?, [drag-lint]DRagLint.V167.RCF3.TV167RCF3Rules.CheckProject (DRagLint.V167.RCF3.pas) ?, [drag-lint]DRagLint.V167.RCG1.TV167RCG1Rules.CheckProject (DRagLint.V167.RCG1.pas) ?, [drag-lint]DRagLint.V167.RCG2.TV167RCG2Rules.CheckProject (DRagLint.V167.RCG2.pas) ?, [drag-lint]DRagLint.V167.RCG3.TV167RCG3Rules.CheckProject (DRagLint.V167.RCG3.pas) ?, [drag-lint]DRagLint.V167.RCG4.TUnusedRun.Create (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.TV167RCG4Rules.CheckProject (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V168.SCA.TV168SCARules.CheckProject (DRagLint.V168.SCA.pas) ?, [drag-lint]DRagLint.V169.AliasRules.TV169AliasRules.CheckProject (DRagLint.V169.AliasRules.pas) ?, [drag-lint]DRagLint.V169.ConstStr.TV169ConstStrRules.CheckProject (DRagLint.V169.ConstStr.pas) ?,
  /// [drag-lint]DRagLint.V169.RcH1.TV169RcH1Rules.CheckProject (DRagLint.V169.RcH1.pas) ?, [drag-lint]DRagLint.V169.RcH2.TV169RcH2Rules.CheckProject (DRagLint.V169.RcH2.pas) ?, [drag-lint]DRagLint.V169.Sonar4.TV169Sonar4Rules.CheckProject (DRagLint.V169.Sonar4.pas) ?, [drag-lint]DRagLint.V171.RuleRes.TV171RuleResRules.CheckProject (DRagLint.V171.RuleRes.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TV200RuleSec2Rules.CheckProject (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.SqlRules.TV200SqlRules.CheckProject (DRagLint.V200.SqlRules.pas) ?, [drag-lint]DRagLint.V200.SqlRules.TV200SqlRules.SqlFilesOf (DRagLint.V200.SqlRules.pas) ?, [drag-lint]DRagLint.V210.BugShapes.TV210BugShapeRules.CheckProject (DRagLint.V210.BugShapes.pas) ?, [drag-lint]DRagLint.V210.DataShapes.TV210DataShapeRules.CheckProject (DRagLint.V210.DataShapes.pas) ?, [drag-lint]DRagLint.V210.Modern.TV210ModernRules.CheckProject (DRagLint.V210.Modern.pas) ?,
  /// [drag-lint]DRagLint.V210.SchemaRules.TV210SchemaRules.CheckProject (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]V164.DI.Ast.TV164DiAstRules.CheckProject (V164.DI.Ast.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI, [drag-lint]DRagLint.V151.Api, [drag-lint]DRagLint.V151.APP, [drag-lint]DRagLint.V151.CMP, [drag-lint]DRagLint.V151.DFMA, [drag-lint]DRagLint.V151.DFMB, [drag-lint]DRagLint.V151.Dispatch, [drag-lint]DRagLint.V151.DS, [drag-lint]DRagLint.V151.EXC, [drag-lint]DRagLint.V151.MEM, [drag-lint]DRagLint.V151.OO, [drag-lint]DRagLint.V151.RTLCOLL, [drag-lint]DRagLint.V151.RTLSTR, [drag-lint]DRagLint.V151.STY, [drag-lint]DRagLint.V151.THRA, [drag-lint]DRagLint.V151.THRB, [drag-lint]DRagLint.V151.TXT, [drag-lint]DRagLint.V151.TYP, [drag-lint]DRagLint.V152.APP2, [drag-lint]DRagLint.V152.ATLA, [drag-lint]DRagLint.V152.ATLB, [drag-lint]DRagLint.V152.DEFAULTS, [drag-lint]DRagLint.V152.DOCPOL, [drag-lint]DRagLint.V152.FPS, [drag-lint]DRagLint.V152.PROJ2, [drag-lint]DRagLint.V152.PTW, [drag-lint]DRagLint.V152.RTTI5, [drag-lint]DRagLint.V152.UNCONN, [drag-lint]DRagLint.V152.XCONST, [drag-lint]DRagLint.V154.DFM, [drag-lint]DRagLint.V154.EXPR,
  /// [drag-lint]DRagLint.V154.FLOW, [drag-lint]DRagLint.V154.SCHEMA, [drag-lint]DRagLint.V154.SQL, [drag-lint]DRagLint.V156.DFMR, [drag-lint]DRagLint.V156.FACTA, [drag-lint]DRagLint.V156.G32, [drag-lint]DRagLint.V156.MEMA, [drag-lint]DRagLint.V156.MEMB, [drag-lint]DRagLint.V156.OOA1, [drag-lint]DRagLint.V156.OOA1.Support, [drag-lint]DRagLint.V156.OOA2, [drag-lint]DRagLint.V156.OOB1, [drag-lint]DRagLint.V156.OOB2, [drag-lint]DRagLint.V156.THR, [drag-lint]DRagLint.V163.SMELL, [drag-lint]DRagLint.V164.DI.Project, [drag-lint]DRagLint.V164.EnumCand, [drag-lint]DRagLint.V164.NOUI, [drag-lint]DRagLint.V164.REPO.Dfm, [drag-lint]DRagLint.V164.REPO.Lookup, [drag-lint]DRagLint.V164.Sonar, [drag-lint]DRagLint.V165.DivZeroFlow, [drag-lint]DRagLint.V165.EnumRules, [drag-lint]DRagLint.V165.RCA, [drag-lint]DRagLint.V165.RCB, [drag-lint]DRagLint.V165.RCC, [drag-lint]DRagLint.V165.RCD, [drag-lint]DRagLint.V165.REPO.Ext, [drag-lint]DRagLint.V165.REPO.Ext2, [drag-lint]DRagLint.V165.Sonar2,
  /// [drag-lint]DRagLint.V166.R4, [drag-lint]DRagLint.V166.RCE1, [drag-lint]DRagLint.V166.RCE2, [drag-lint]DRagLint.V166.VariantPunning, [drag-lint]DRagLint.V167.DataModule, [drag-lint]DRagLint.V167.RCF1, [drag-lint]DRagLint.V167.RCF2, [drag-lint]DRagLint.V167.RCF3, [drag-lint]DRagLint.V167.RCG1, [drag-lint]DRagLint.V167.RCG2, [drag-lint]DRagLint.V167.RCG3, [drag-lint]DRagLint.V167.RCG4, [drag-lint]DRagLint.V168.SCA, [drag-lint]DRagLint.V169.AliasRules, [drag-lint]DRagLint.V169.ConstStr, [drag-lint]DRagLint.V169.RcH1, [drag-lint]DRagLint.V169.RcH2, [drag-lint]DRagLint.V169.Sonar4, [drag-lint]DRagLint.V171.RuleRes, [drag-lint]DRagLint.V200.RuleSec2, [drag-lint]DRagLint.V200.SqlRules, [drag-lint]DRagLint.V210.BugShapes, [drag-lint]DRagLint.V210.DataShapes, [drag-lint]DRagLint.V210.Modern, [drag-lint]DRagLint.V210.SchemaRules, [drag-lint]V164.DI.Ast</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV151ProjectCtx = record
    Store      : ISymbolStore;
    LibStore   : ISymbolStore;
    Cfg        : TLintConfig;
    NarrowRule : string;
    FilePaths  : TArray<string>;
    ProjectPath: string;
    /// <summary>Opens a sibling project's index by name (SHARED-UNIT-SCOPE); nil when the caller has none.</summary>
    /// <remarks>1.52 BK-XPROJ: set by lint-all after Make, so a project-wide rule can judge a unit other projects also compile (TSharedScope). Make leaves it nil.</remarks>
    SiblingStore: TSiblingStoreResolver;
    /// <summary>Lists the sibling project names the run can ask; nil when the caller has none.</summary>
    /// <remarks>1.52 BK-XPROJ: set together with SiblingStore. Make leaves it nil.</remarks>
    SiblingNames: TSiblingProjectLister;
    /// <summary>Answers whether the run's program has a console; nil when the program is unknown.</summary>
    /// <remarks>1.54.1 INT: set by lint-all after Make (the same probe writeln-in-gui-app gets); nil = each
    /// program's own .dpr text decides. Read by the cross-unit ui-call-in-console-or-service pass.</remarks>
    ProgramHasConsole: TProgramConsoleProbe;
    /// <summary>1.52.2 Q5: the library / third-party folders of the run's project (registry library
    /// paths plus the manifest Library "include" folders); nil when the caller has none.</summary>
    /// <remarks>Set by lint-all after Make; unit-not-in-dpr drops closure units under them. Make leaves it nil.</remarks>
    LibraryRoots: TArray<string>;
    /// <summary>Whether the run reports a rule at all, with the rule's catalog default; nil = judge by Cfg alone.</summary>
    /// <remarks>FIX165 item 4: set by lint-all after Make from RuleKeptByRun. Make leaves it nil, so a ctx built without the CLI still honours Cfg (--disable / --enable) but treats every rule as default-on.</remarks>
    RuleKept: TRuleKeptProbe;
    /// <summary>1.69 SONAR-4 (G-71): the counterpart project's index, opened read-only from lint-all --counterpart-db;
    /// nil when the run names none.</summary>
    /// <remarks>Set by lint-all after Make; owned (kept alive) by lint-all for the whole run. Make leaves it nil.
    /// Read by sent-not-handled only.</remarks>
    CounterpartStore: ISymbolStore;
    /// <summary>The run's filter without its --rule (2.9): would a full run report the rule? nil when the host sets none.</summary>
    /// <remarks>For a rule that leaves out what another rule reports: it must leave that out in a narrowed run too.</remarks>
    KeptInFullRun: TFunc<string, Boolean>;
    /// <summary>True when this run reports ARuleId.</summary>
    /// <param name="ARuleId">A rule id the lane is about to compute.</param>
    /// <returns>False when --rule names another rule, or when the run does not report ARuleId: --disable / config disabled it, or it is OFF by default and not enabled (FIX165 item 4; RuleKept, else Cfg alone).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.OO.TV151OORules.CheckProject (DRagLint.V151.OO.pas), DRagLint.V151.RTLCOLL.TV151RTLCOLLRules.CheckProject (DRagLint.V151.RTLCOLL.pas), DRagLint.V152.APP2.TV152APP2Rules.CheckProject (DRagLint.V152.APP2.pas), DRagLint.V152.ATLA.TV152ATLARules.CheckProject (DRagLint.V152.ATLA.pas), DRagLint.V152.ATLB.TV152ATLBRules.CheckProject (DRagLint.V152.ATLB.pas) (+17 more)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.ShouldKeep, RuleKept, System.SysUtils.SameText/2</para>
    /// <para>Returns: (NarrowRule = '') or SameText(NarrowRule, ARuleId); if Assigned(RuleKept) then RuleKept(ARuleId)</para>
    /// <para>Reads: NarrowRule, RuleKept, Cfg</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ShouldKeep"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.V151.Api.TV151ProjectCtx.Make"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Wants(const ARuleId: string): Boolean;
    /// <summary>Builds the context.</summary>
    /// <param name="AStore">Project index (not nil).</param>
    /// <param name="ALibStore">Library index or nil.</param>
    /// <param name="ACfg">The run's lint configuration.</param>
    /// <param name="ANarrowRule">The run's --rule, '' for all.</param>
    /// <param name="AFilePaths">Files lint-all walked.</param>
    /// <param name="AProjectPath">--project or ''.</param>
    /// <returns>The filled context.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoLintAll (DRagLint.CLI.pas)</para>
    /// <para>Calls: Default</para>
    /// <para>Returns: Default(TV151ProjectCtx)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.TV151ProjectCtx.Wants"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Make(const AStore, ALibStore: ISymbolStore; const ACfg: TLintConfig;
      const ANarrowRule: string; const AFilePaths: TArray<string>; const AProjectPath: string): TV151ProjectCtx; static;
  end;

/// <summary>Declares a NEW rule id (adds one catalog row).</summary>
/// <param name="AId">Rule id, lowercase-with-dashes, unique across the catalog.</param>
/// <param name="ACategory">An existing category.</param>
/// <param name="ASeverity">'hint' | 'info' | 'warning' | 'error'.</param>
/// <param name="ATitle">One-line catalog title.</param>
/// <param name="AEnabled">False = OFF by default.</param>
/// <param name="AParams">Optional configurable parameters (MkParam rows).</param>
/// <returns>The declaration to Add to the lane's Catalog list.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.APP.TV151APPRules.Catalog (DRagLint.V151.APP.pas), DRagLint.V151.CMP.TV151CMPRules.Catalog (DRagLint.V151.CMP.pas), DRagLint.V151.DFMA.TV151DFMARules.Catalog (DRagLint.V151.DFMA.pas), DRagLint.V151.DFMB.TV151DFMBRules.Catalog (DRagLint.V151.DFMB.pas), DRagLint.V151.DS.TV151DSRules.Catalog (DRagLint.V151.DS.pas) (+84 more)</para>
/// <para>Calls: Default</para>
/// <para>Returns: Default(TV151RuleDecl)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function V151Rule(const AId, ACategory, ASeverity, ATitle: string; AEnabled: Boolean = True;
  const AParams: TArray<TRuleParam> = nil): TV151RuleDecl;

/// <summary>Declares that the lane emits under an EXISTING rule id (in-place expansion).</summary>
/// <param name="AHostId">The existing rule id; it gets no new catalog row.</param>
/// <returns>The declaration to Add to the lane's Catalog list.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.CMP.TV151CMPRules.Catalog (DRagLint.V151.CMP.pas), DRagLint.V151.DFMA.TV151DFMARules.Catalog (DRagLint.V151.DFMA.pas), DRagLint.V151.DS.TV151DSRules.Catalog (DRagLint.V151.DS.pas), DRagLint.V151.MEM.TV151MEMRules.Catalog (DRagLint.V151.MEM.pas), DRagLint.V151.RTLCOLL.TV151RTLCOLLRules.Catalog (DRagLint.V151.RTLCOLL.pas) (+9 more)</para>
/// <para>Calls: Default</para>
/// <para>Returns: Default(TV151RuleDecl)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function V151Host(const AHostId: string): TV151RuleDecl;

/// <summary>Keeps only the findings ANarrowRule asks for.</summary>
/// <param name="AFindings">Findings of one check.</param>
/// <param name="ANarrowRule">--rule of the run, '' keeps all.</param>
/// <returns>AFindings filtered by rule id (case-insensitive).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.Dispatch.TV151Dispatch.CheckDfm (DRagLint.V151.Dispatch.pas), DRagLint.V151.Dispatch.TV151Dispatch.CheckFile (DRagLint.V151.Dispatch.pas), DRagLint.V151.Dispatch.TV151Dispatch.CheckProject (DRagLint.V151.Dispatch.pas), DRagLint.V151.Dispatch.TV151Dispatch.CheckRawBytes (DRagLint.V151.Dispatch.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function V151Narrow(const AFindings: TArray<TLintFinding>; const ANarrowRule: string): TArray<TLintFinding>;

/// <summary>1.68 LINTPERF3: opens a lint run scope (lint-all): until V151EndRun a lane may keep a store answer
/// it computed for one file and reuse it for the next file of the same run, because the index does not
/// change during the run.</summary>
/// <remarks>
/// Every call starts a NEW generation, so a lane memo from an earlier run (or a scope a caller
/// failed to close) is never read again. Not thread-safe: one lint-all per process at a time.
/// <para>Called from: DRagLint.CLI.RunCommand (lint-all)</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunLintAll (DRagLint.CLI.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure V151BeginRun;

/// <summary>1.68 LINTPERF3: closes the scope V151BeginRun opened; V151RunGeneration answers 0 again.</summary>
procedure V151EndRun;

/// <summary>1.68 LINTPERF3: the generation of the open lint run scope; 0 when none is open.</summary>
/// <returns>A positive number that changes with every V151BeginRun, or 0: a lane memoises across files only
/// while it is positive and drops its memo whenever it changes (and when the store does).</returns>
function V151RunGeneration: Integer;

/// <summary>Counts the rules of a lane that was not called because the run drops all of them (2.9 LINTSPEED29).</summary>
/// <param name="ACount">How many rules the lane would have asked for.</param>
/// <remarks>Read back by V151KeepDropped.</remarks>
procedure V151NoteDropped(ACount: Integer);

/// <summary>2.4 PROFILECERT24: how many rule requests TV151FileCtx.Wants refused because the run's report filter
/// (a --profile, --disable, the config, default-off) drops the id -- work the lanes did not do.</summary>
/// <returns>The count since process start; 0 when no context carried a filter or every id was kept.</returns>
function V151KeepDropped: Integer;

implementation

uses
  System.IOUtils
  , DRagLint.Core.LintBudget
  ;

var
  GKeepDropped: Integer;  { 2.4 PROFILECERT24: Wants calls answered False by TV151FileCtx.Keep }
  GRunGen : Integer;  { 1.68 LINTPERF3: generation of the last V151BeginRun }
  GRunOpen: Boolean;  { a scope is open }

procedure V151BeginRun;
begin
  Inc(GRunGen);
  GRunOpen:= True;
end;

procedure V151EndRun;
begin
  GRunOpen:= False;
end;

function V151RunGeneration: Integer;
begin
  Result:= if GRunOpen then GRunGen else 0;
end;
function V151Rule(const AId, ACategory, ASeverity, ATitle: string; AEnabled: Boolean;
  const AParams: TArray<TRuleParam>): TV151RuleDecl;
begin
  Result:= Default(TV151RuleDecl);
  Result.Kind    := vdkNewRule;
  Result.Id      := AId;
  Result.Category:= ACategory;
  Result.Severity:= ASeverity;
  Result.Title   := ATitle;
  Result.Enabled := AEnabled;
  Result.Params  := AParams;
end;

function V151Host(const AHostId: string): TV151RuleDecl;
begin
  Result:= Default(TV151RuleDecl);
  Result.Kind   := vdkHostExpansion;
  Result.Id     := AHostId;
  Result.Enabled:= True;
end;

function V151Narrow(const AFindings: TArray<TLintFinding>; const ANarrowRule: string): TArray<TLintFinding>;
begin
  if ANarrowRule = '' then Exit(AFindings);
  Result:= nil;
  for var F: TLintFinding in AFindings do
    if SameText(F.RuleId, ANarrowRule) then Result:= Result + [F];
end;

{ TV151FileCtx }

function TV151FileCtx.Wants(const ARuleId: string): Boolean;
begin
  { 1.52 BUDGET: report the rule to the per-file budget; False once it overran on this file }
  Result:= (NarrowRule = '') or SameText(NarrowRule, ARuleId);
  if Result and Assigned(Keep) and not Keep(ARuleId) then { 2.4 PROFILECERT24: the run's filter drops this id }
  begin
    Inc(GKeepDropped);
    Exit(False);
  end;
  Result:= Result and RuleBudgetEnter(ARuleId);
end;

procedure V151NoteDropped(ACount: Integer);
begin
  Inc(GKeepDropped, ACount);
end;

function V151KeepDropped: Integer;
begin
  Result:= GKeepDropped;
end;

class function TV151FileCtx.Make(const APath: string; const ACfg: TLintConfig; const AStore: ISymbolStore;
  AFileId: Int64; const ALibStore: ISymbolStore; const ANarrowRule: string): TV151FileCtx;
begin
  Result:= Default(TV151FileCtx);
  Result.Path      := APath;
  Result.Cfg       := ACfg;
  Result.Store     := AStore;
  Result.FileId    := if AStore <> nil then AFileId else 0;
  Result.LibStore  := ALibStore;
  Result.NarrowRule:= ANarrowRule;
  var Dfm: string:= TPath.ChangeExtension(APath, '.dfm');
  Result.DfmPath   := if TFile.Exists(Dfm) then Dfm else '';
end;

{ TV151ProjectCtx }

function TV151ProjectCtx.Wants(const ARuleId: string): Boolean;
begin
  Result:= (NarrowRule = '') or SameText(NarrowRule, ARuleId);
  if Result then
    Result:= if Assigned(RuleKept) then RuleKept(ARuleId) else Cfg.ShouldKeep(ARuleId, False);
end;

class function TV151ProjectCtx.Make(const AStore, ALibStore: ISymbolStore; const ACfg: TLintConfig;
  const ANarrowRule: string; const AFilePaths: TArray<string>; const AProjectPath: string): TV151ProjectCtx;
begin
  Result:= Default(TV151ProjectCtx);
  Result.Store      := AStore;
  Result.LibStore   := ALibStore;
  Result.Cfg        := ACfg;
  Result.NarrowRule := ANarrowRule;
  Result.FilePaths  := AFilePaths;
  Result.ProjectPath:= AProjectPath;
end;

end.
