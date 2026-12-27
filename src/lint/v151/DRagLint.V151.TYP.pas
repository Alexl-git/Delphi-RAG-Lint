unit DRagLint.V151.TYP;

{ Wave v151 lane TYP -- typing and ownership rules (unrelated casts, Self as interface in constructors, nil-safe destructors, field free without nil).
  Scaffold created EMPTY by lane FRAME; lane TYP owns this unit, its
  DRagLint.V151.TYP.Support helpers and DRagLint.Fix.V151.TYP. Called only by
  DRagLint.V151.Dispatch. How-to: C:\TEMP\claude\lanes\v151\FRAME\HOWTO-RULE-LANE.md. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Checker entry points of v151 lane TYP; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// Findings for ids not declared in Catalog are a lane bug: --rule would never reach them.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV151TYPRules = class
  public
    /// <summary>Declares every rule id this lane may emit: new ids (V151Rule) and host ids of in-place expansions (V151Host).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up (unit initialization of DRagLint.V151.Dispatch); must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckFile"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas (parse tree, index, library).</summary>
    /// <param name="ACtx">The file being linted; Store / LibStore may be nil.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.TYP.Support.TypCheckFile</para>
    /// <para>Returns: TypCheckFile(ACtx)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.TYP.Support.TypCheckFile"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.Catalog"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckProject"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.Catalog"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckFile"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckProject"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.Catalog"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckFile"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check, lint-all only, run once after the per-file loop.</summary>
    /// <param name="ACtx">The project; Store is not nil.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.Catalog"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckFile"/>
    /// <seealso cref="DRagLint.V151.TYP.TV151TYPRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.V151.TYP.Support  // dl:ok uses-global-census@8c9f -- REVIEWED 2026-11-14 v151 INT: a frame lane unit reads only the rule-id consts of its own Support unit; the census is the intended shape
  ;

class procedure TV151TYPRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_UNRELATED_CAST, 'bug-patterns', 'warning', 'Hard cast between two classes neither of which descends from the other', False));
  ADecls.Add(V151Rule(RULE_SELF_INTF_CTOR, 'bug-patterns', 'warning', 'Self handed out as an interface while construction can still free the object'));
  ADecls.Add(V151Rule(RULE_DTOR_NIL_SAFE, 'resource-lifetime', 'warning', 'Destructor dereferences a field that a raising constructor may have left nil'));
  ADecls.Add(V151Rule(RULE_FREE_WITHOUT_NIL, 'resource-lifetime', 'warning', 'Field freed outside the destructor keeps its dangling reference', False));
  ADecls.Add(V151Rule(RULE_OWNERSHIP_UNCLEAR, 'resource-lifetime', 'hint', 'Field created by the class, never freed by it and handed out -- ownership unclear', False));
end;

class function TV151TYPRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= TypCheckFile(ACtx);
end;

class function TV151TYPRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@a8da -- REVIEWED 2026-11-13 v151 TYP: dispatcher signature; lane TYP has no form, raw-byte or project-wide check
begin
  Result:= nil;
end;

class function TV151TYPRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@075e -- REVIEWED 2026-11-13 v151 TYP: dispatcher signature; lane TYP has no form, raw-byte or project-wide check
begin
  Result:= nil;
end;

class function TV151TYPRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@9248 -- REVIEWED 2026-11-13 v151 TYP: dispatcher signature; lane TYP has no form, raw-byte or project-wide check
begin
  Result:= nil;
end;

end.
