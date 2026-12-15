unit DRagLint.V164.EnumCand;

{ Wave v164 (1.64.0-alpha) lane ENUMCAND -- the E5 lint rule used-as-enum: a variable, parameter, field,
  property or dataset field of ONE unit that the unit only compares with, tests with `in`, case's over or
  assigns a small closed set of code literals ('A' / 'R', 1 / 2 / 3): it wants a Delphi enum (and, for a
  column, D_BYTETAG). The scan is DRagLint.FieldRepo.EnumCand, shared with `repo enum-candidates` (E1),
  which adds the DFM value lists, the column type and the database values across a whole project.
  Called only by DRagLint.V151.Dispatch. Hint, OFF by default (a design suggestion, like the smells). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Checker entry points of v164 lane ENUMCAND; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV164EnumCandRules = class
  public
    /// <summary>Declares used-as-enum (hint, OFF by default).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: one finding per subject used as an enum.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings anchored on the subject at its first site; nil when the rule is off, the unit does not
    /// parse or nothing qualifies.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: Default, DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.FieldRepo.EnumCand.TEnumCandScan.IsEnumLike, DRagLint.FieldRepo.EnumCand.TEnumCandScan.ScanUnit, DRagLint.FieldRepo.EnumCand.TEnumCandScan.ValuesText, DRagLint.FieldRepo.EnumCand.TEnumSubject.ReadSites, DRagLint.Lint.Config.TLintConfig.IsEnabled, DRagLint.V151.Api.TV151FileCtx.Wants, Integer, System.StrUtils.IfThen, System.SysUtils.Format/2, System.SysUtils.SameText/2, TreeSitter.TTSTree.RootNode</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumCandScan.IsEnumLike"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumCandScan.ScanUnit"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumCandScan.ValuesText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.CheckProject"/>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none (the project view is `repo enum-candidates`).</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.EnumCand.TV164EnumCandRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.StrUtils
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.FieldRepo.EnumCand
  ;

const
  CATEGORY = 'refactoring';
  SEVERITY = 'hint';

class procedure TV164EnumCandRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_USED_AS_ENUM, CATEGORY, SEVERITY, 'A variable, parameter, field, property or dataset ' +
    'field that the unit only compares with, tests with `in`, case''s over or assigns a closed set of 2-10 code ' +
    'literals (short strings / characters, or byte-sized integers; an integer needs a case or three values): make ' +
    'it an enum (a column: D_BYTETAG). Any other compare, an ordering compare or a range taints it. Project view: ' +
    'repo enum-candidates. OFF by default', False));
end;

class function TV164EnumCandRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
var
  LFinding: TLintFinding;
begin
  Result:= nil;
  if not ((SameText(ACtx.NarrowRule, RULE_USED_AS_ENUM) or ACtx.Cfg.IsEnabled(RULE_USED_AS_ENUM)) and
    ACtx.Wants(RULE_USED_AS_ENUM)) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  for var LSubject: TEnumSubject in TEnumCandScan.ScanUnit(LParsed.Src, LParsed.Tree.RootNode) do
  begin
    if not TEnumCandScan.IsEnumLike(LSubject) then Continue;
    var LFirst: TEnumSite:= LSubject.Sites[0];
    LFinding:= Default(TLintFinding);
    LFinding.RuleId:= RULE_USED_AS_ENUM;
    LFinding.Severity:= SEVERITY;
    LFinding.FilePath:= ACtx.Path;
    LFinding.StartLine:= Integer(LFirst.StartPoint.row) + 1;
    LFinding.StartCol:= TAstParseCache.CharCol(ACtx.Path, LFirst.StartPoint);
    LFinding.EndLine:= Integer(LFirst.EndPoint.row) + 1;
    LFinding.EndCol:= TAstParseCache.CharCol(ACtx.Path, LFirst.EndPoint);
    LFinding.Message:= Format('%s is only used against the closed set %s (%d sites, %d compare / in / case): ' +
      'make it an enum%s', [LSubject.Shown, TEnumCandScan.ValuesText(LSubject.Values, LSubject.LitKind),
      Length(LSubject.Sites), LSubject.ReadSites,
      IfThen(LSubject.FieldName <> '', ' (column ' + LSubject.FieldName + ': D_BYTETAG; see repo enum-candidates)', '')]);
    Result:= Result + [LFinding];
  end;
end;

class function TV164EnumCandRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@78f9 -- REVIEWED 2026-12-02 v164 ENUMCAND: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV164EnumCandRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@005d -- REVIEWED 2026-12-02 v164 ENUMCAND: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV164EnumCandRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@eefa -- REVIEWED 2026-12-02 v164 ENUMCAND: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
