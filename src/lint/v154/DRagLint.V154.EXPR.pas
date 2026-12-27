unit DRagLint.V154.EXPR;

{ Wave v154 (1.54.0-alpha) lane EXPR -- duplicate-logical-operand, contradictory-condition,
  warnings-off-not-restored, function-name-reads-itself, boolean-comparison-precedence,
  homoglyph-identifier (G-07 G-27 G-28 G-29 G-38).
  Scaffold created EMPTY by lane FRAME; lane EXPR owns this unit and DRagLint.V154.EXPR.Support.
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; v154 lanes reuse the
  DRagLint.V151.Api types). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Checker entry points of v154 lane EXPR; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// Findings for ids not declared in Catalog are a lane bug: --rule would never reach them.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV154EXPRRules = class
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
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.CheckFile"/>
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas (parse tree, index, library).</summary>
    /// <param name="ACtx">The file being linted; Store / LibStore may be nil.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V154.EXPR.Support.CheckBooleanPrecedence, DRagLint.V154.EXPR.Support.CheckFunctionNameReads, DRagLint.V154.EXPR.Support.CheckLogicalChains</para>
    /// <para>Returns: CheckLogicalChains(ACtx) + CheckBooleanPrecedence(ACtx) + CheckFunctionNameReads(ACtx)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V154.EXPR.Support.CheckBooleanPrecedence"/>
    /// <seealso cref="DRagLint.V154.EXPR.Support.CheckFunctionNameReads"/>
    /// <seealso cref="DRagLint.V154.EXPR.Support.CheckLogicalChains"/>
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.Catalog"/>
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.CheckDfm"/>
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
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.Catalog"/>
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.CheckFile"/>
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.CheckProject"/>
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.CheckRawBytes"/>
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
    /// <para>Calls: DRagLint.V151.Api.TV151FileCtx.Wants, DRagLint.V154.EXPR.Support.CheckHomoglyphs, DRagLint.V154.EXPR.Support.CheckWarningsRestored</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
    /// <seealso cref="DRagLint.V154.EXPR.Support.CheckHomoglyphs"/>
    /// <seealso cref="DRagLint.V154.EXPR.Support.CheckWarningsRestored"/>
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.Catalog"/>
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.CheckDfm"/>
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
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.Catalog"/>
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.CheckFile"/>
    /// <seealso cref="DRagLint.V154.EXPR.TV154EXPRRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.V154.EXPR.Decided
  , DRagLint.V154.EXPR.Support  // dl:ok uses-global-census@3e9a -- REVIEWED 2026-12-25 INT27: the Support unit of the lane holds the rule ids; the pair travels together
  ;

class procedure TV154EXPRRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_DUP_OPERAND, 'bug-patterns', 'warning', 'The same Boolean operand twice in one and / or chain'));
  ADecls.Add(V151Rule(RULE_CONTRADICTION, 'bug-patterns', 'warning', 'A condition that is always True or always False: comparisons that exclude each other, or a test decided earlier', False));
  ADecls.Add(V151Rule(RULE_WARNINGS_OFF, 'bug-patterns', 'hint', 'Warnings switched off and never switched back on in the file'));
  ADecls.Add(V151Rule(RULE_NAME_READS_ITSELF, 'bug-patterns', 'warning', 'A function that assigns its own name reads it back: this is a recursive call, not the result'));
  ADecls.Add(V151Rule(RULE_BOOL_PRECEDENCE, 'bug-patterns', 'warning', 'Boolean comparison whose and / or binds tighter than the comparison'));
  ADecls.Add(V151Rule(RULE_HOMOGLYPH, 'security', 'warning', 'Identifier that mixes Latin letters with look-alike Cyrillic or Greek letters'));
end;

class function TV154EXPRRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= CheckLogicalChains(ACtx);
  { a condition both checks judge is reported once }
  for var F: TLintFinding in CheckDecidedConditions(ACtx) do
  begin
    var Known: Boolean:= False;
    for var Old: TLintFinding in Result do
      Known:= Known or (SameText(Old.RuleId, F.RuleId) and (Old.StartLine = F.StartLine) and (Old.StartCol = F.StartCol));
    if not Known then Result:= Result + [F];
  end;
  Result:= Result + CheckBooleanPrecedence(ACtx) + CheckFunctionNameReads(ACtx);
end;

class function TV154EXPRRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@9646 -- REVIEWED 2026-11-24 v154 EXPR: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV154EXPRRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;
begin
  Result:= nil;
  if ACtx.Wants(RULE_WARNINGS_OFF) then Result:= CheckWarningsRestored(AFilePath, ABytes);
  if ACtx.Wants(RULE_HOMOGLYPH) then Result:= Result + CheckHomoglyphs(AFilePath, ABytes);
end;

class function TV154EXPRRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@36a0 -- REVIEWED 2026-11-24 v154 EXPR: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
