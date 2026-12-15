unit DRagLint.V163.SMELL;

{ Wave v163 (1.63.0-alpha) lane Q2RULES2 -- the three G-60 smell rules replace-temp-with-query,
  primitive-obsession and derived-variable (DRagLint.V163.SMELL.Support holds the checks).
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; v163 lanes reuse the
  DRagLint.V151.Api types). Every rule is OFF by default (owner ruling Q162-7); opt in with --rule,
  --enable or the config. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Checker entry points of v163 lane Q2RULES2; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV163SmellRules = class
  public
    /// <summary>Declares every rule id this lane may emit (all three OFF by default).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.CheckFile"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the smell rules this run enabled, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no smell rule is enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V163.SMELL.Support.TSmellChecks.Check, DRagLint.V163.SMELL.TV163SmellRules.CheckFile.Enabled, SameText, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; TSmellChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LWants)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V163.SMELL.Support.TSmellChecks.Check"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.CheckFile.Enabled"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.Catalog"/>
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
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.Catalog"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.CheckFile"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.CheckProject"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.Catalog"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.CheckFile"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.Catalog"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.CheckFile"/>
    /// <seealso cref="DRagLint.V163.SMELL.TV163SmellRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Diagnostics.ParseCache
  , DRagLint.V163.SMELL.Support  // dl:ok uses-global-census@a36e -- thresholds and node-kind names of the three G-60 rules travel with their support unit
  ;

const
  CATEGORY = 'refactoring';
  SEVERITY = 'hint';

class procedure TV163SmellRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_REPLACE_TEMP_WITH_QUERY, CATEGORY, SEVERITY, 'A local of a method written once, unconditionally, ' +
    'from a computation over fields / properties / constants only (no local, parameter, Result or call with arguments, ' +
    'nothing in it written in the routine) and then only read: replace the temp with a parameterless query method. OFF by default', False));
  ADecls.Add(V151Rule(RULE_PRIMITIVE_OBSESSION, CATEGORY, SEVERITY, 'A routine signature of four or more parameters, every ' +
    'one of a built-in simple type, three or more of the same type: the concept they carry wants its own record or class. ' +
    'Reported where the signature is declared, never on an override. OFF by default', False));
  ADecls.Add(V151Rule(RULE_DERIVED_VARIABLE, CATEGORY, SEVERITY, 'A field that the methods of its class assign at two or ' +
    'more places, always with the same expression over other fields of the class (a constructor or destructor zeroing it ' +
    'does not count): replace the derived variable with a query. OFF by default', False));
end;

class function TV163SmellRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  var LWants: TSmellWants;
  LWants.TempWithQuery:= Enabled(RULE_REPLACE_TEMP_WITH_QUERY);
  LWants.PrimitiveObsession:= Enabled(RULE_PRIMITIVE_OBSESSION);
  LWants.DerivedVariable:= Enabled(RULE_DERIVED_VARIABLE);
  if not (LWants.TempWithQuery or LWants.PrimitiveObsession or LWants.DerivedVariable) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result:= TSmellChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LWants);
end;

class function TV163SmellRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@c79d -- REVIEWED 2026-12-01 v163 Q2RULES2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV163SmellRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@557e -- REVIEWED 2026-12-01 v163 Q2RULES2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV163SmellRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@4c23 -- REVIEWED 2026-12-01 v163 Q2RULES2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
