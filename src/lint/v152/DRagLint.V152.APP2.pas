unit DRagLint.V152.APP2;

{ Wave v152 (1.52.0-alpha) lane APP2 -- ui-call across units (O01).
  Scaffold created EMPTY by lane FRAME; lane APP2 owns this unit, its
  DRagLint.V152.APP2.Support helpers and DRagLint.Fix.V152.APP2. Called only by
  DRagLint.V151.Dispatch (the ONE provider mechanism; v152 lanes reuse the
  DRagLint.V151.Api types). How-to: C:\TEMP\claude\lanes\v152\FRAME\HOWTO-RULE-LANE.md. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Checker entry points of v152 lane APP2; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// Findings for ids not declared in Catalog are a lane bug: --rule would never reach them.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV152APP2Rules = class
  public
    /// <summary>Declares every rule id this lane may emit: new ids (V151Rule) and host ids of in-place expansions (V151Host).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up (unit initialization of DRagLint.V151.Dispatch); must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Host, DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Host"/>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas (parse tree, index, library).</summary>
    /// <param name="ACtx">The file being linted; Store / LibStore may be nil.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the .pas unit's sibling form file.</summary>
    /// <param name="ACtx">The file being linted; ACtx.DfmPath is not empty when this is called.</param>
    /// <returns>Findings (FilePath may be the .dfm); nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the raw bytes of the .pas and of its sibling .dfm, before any decoding.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from (ACtx.Path or ACtx.DfmPath).</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check, lint-all only, run once after the per-file loop.</summary>
    /// <param name="ACtx">The project; Store is not nil.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.TV151ProjectCtx.Wants, DRagLint.V152.APP2.Support.TApp2CrossUnit.Run</para>
    /// <para>Returns: nil; TApp2CrossUnit.Run(ACtx.FilePaths, ACtx.ProjectPath, ACtx.ProgramHasConsole, ACtx.Store, Host, Reach)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.TV151ProjectCtx.Wants"/>
    /// <seealso cref="DRagLint.V152.APP2.Support.TApp2CrossUnit.Run"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V152.APP2.TV152APP2Rules.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.V152.APP2.Support
  ;

class procedure TV152APP2Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Host(APP2_RULE_UI_CALL));
  // 1.67 IB-D (INBOX-151 #1): OFF by default until a measurement says ON
  ADecls.Add(V151Rule(APP2_RULE_UI_REACH, 'bug-patterns', 'warning',
    'Dialog reachable from a console program or a Windows service through other units ' +
    '(index walk: interface / virtual dispatch, any depth, initialization sections)', False));
end;

class function TV152APP2Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@9953 -- REVIEWED 2026-11-17 v152 FRAME: fixed TV151 frame hook signature; the lane stub has no rule yet (the owning lane drops this marker once it reads the parameter)
begin
  Result:= nil;
end;

class function TV152APP2Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@83a7 -- REVIEWED 2026-11-17 v152 FRAME: fixed TV151 frame hook signature; the lane stub has no rule yet (the owning lane drops this marker once it reads the parameter)
begin
  Result:= nil;
end;

class function TV152APP2Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@3e22 -- REVIEWED 2026-11-17 v152 FRAME: fixed TV151 frame hook signature; the lane stub has no rule yet (the owning lane drops this marker once it reads the parameter)
begin
  Result:= nil;
end;

class function TV152APP2Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
var
  Host, Reach: Boolean;
  Whole: TV151ProjectCtx;
begin
  Result:= nil;
  Host:= ACtx.Wants(APP2_RULE_UI_CALL);
  Reach:= ACtx.Wants(APP2_RULE_UI_REACH);
  { 1.67 IB-D: the reach rule skips the host's sites whenever the host rule is on for the run (config,
    --enable / --disable), whatever --rule narrows THIS pass to -- a comma --rule calls once per id. The host
    findings computed for that are dropped by the dispatcher's --rule narrowing when this pass is reach-only. }
  Whole:= ACtx;
  Whole.NarrowRule:= '';
  if Reach and not Host then
    Host:= if Assigned(ACtx.KeptInFullRun) then ACtx.KeptInFullRun(APP2_RULE_UI_CALL) else Whole.Wants(APP2_RULE_UI_CALL);
  if Host or Reach then
    Result:= TApp2CrossUnit.Run(ACtx.FilePaths, ACtx.ProjectPath, ACtx.ProgramHasConsole, ACtx.Store, Host, Reach);
end;

end.
