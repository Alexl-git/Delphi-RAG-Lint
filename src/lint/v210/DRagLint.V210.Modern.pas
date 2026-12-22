unit DRagLint.V210.Modern;

{ Provider of the 2.1 simplification and platform-call rules: the catalog rows, the one per-file entry point and the lookup
  the fixer uses. The checks live in one unit per rule. No extraction change: everything is read from the parse tree and from
  facts the index already has. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  , DRagLint.V210.Modern.Support // dl:unit DRagLint.V210.Modern.Support accepted -- the shared category / severity consts of this rule family are declared once there
  ;

type
  /// <summary>Provider entry points of the simplification and platform-call rules; called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Fix.V210.Modern.FixRule (DRagLint.Fix.V210.Modern.pas), DRagLint.Fix.V210.Modern.RegisterAll (DRagLint.Fix.V210.Modern.pas), DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.Fix.V210.Modern, DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210ModernRules = class
  public
    /// <summary>Declares the rule ids.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas.</summary>
    /// <param name="ACtx">The file being linted; the stores may be nil.</param>
    /// <returns>Findings of the enabled rules; nil when none or when the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; there is none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
    /// <summary>Runs one rule over one unit, whatever the configuration says.</summary>
    /// <param name="ACtx">The file; only Path, Store, FileId and LibStore are read.</param>
    /// <param name="ARule">Rule id.</param>
    /// <returns>The hits with their replacements; nil for an unknown id or a unit that does not parse.</returns>
    class function HitsOf(const ACtx: TV151FileCtx; const ARule: string): TArray<TModernHit>; static;
    /// <summary>The rules whose hits can carry a replacement.</summary>
    /// <returns>Rule ids.</returns>
    class function FixableRules: TArray<string>; static;
  end;

implementation

uses
  System.SysUtils
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V210.BugShape.Support
  , DRagLint.V210.PlusOneCompare // dl:unit DRagLint.V210.PlusOneCompare accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.ManualMinMax // dl:unit DRagLint.V210.ManualMinMax accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.LoopCounter // dl:unit DRagLint.V210.LoopCounter accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.RtlLoop // dl:unit DRagLint.V210.RtlLoop accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.ExceptionFormat // dl:unit DRagLint.V210.ExceptionFormat accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.DefaultArgument // dl:unit DRagLint.V210.DefaultArgument accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.ExecMemory // dl:unit DRagLint.V210.ExecMemory accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.ComString // dl:unit DRagLint.V210.ComString accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.RootCertificate // dl:unit DRagLint.V210.RootCertificate accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V210.UnusedTypeParam // dl:unit DRagLint.V210.UnusedTypeParam accepted -- rule ids are declared beside their checks; this unit registers those rules
  ;

type
  TModernRule = record
    Id      : string;
    Category: string;
    Severity: string;
    Check   : TModernCheck;
    Title   : string;
    Enabled : Boolean;
    HasFix  : Boolean;
  end;

var
  GRules: TArray<TModernRule>;

{ A simplification: OFF by default. }
procedure AddSimpler(const AId: string; const ACheck: TModernCheck; const ATitle: string; AHasFix: Boolean = True);
var
  LRule: TModernRule;
begin
  LRule.Id:= AId;
  LRule.Check:= ACheck;
  LRule.Title:= ATitle;
  LRule.Category:= MODERN_CATEGORY;
  LRule.Severity:= MODERN_SEVERITY;
  LRule.Enabled:= False;
  LRule.HasFix:= AHasFix;
  GRules:= GRules + [LRule];
end;

{ A platform-call or declaration rule: no fix. }
procedure AddPlatform(const AId: string; const ACheck: TModernCheck; const ATitle, ACategory: string; AEnabled: Boolean);
begin
  AddSimpler(AId, ACheck, ATitle, False);
  GRules[High(GRules)].Category:= ACategory;
  GRules[High(GRules)].Severity:= PLATFORM_SEVERITY;
  GRules[High(GRules)].Enabled:= AEnabled;
end;

{ The rule table, built on first use. }
function Rules: TArray<TModernRule>;
begin
  if GRules = nil then
  begin
    AddSimpler(RULE_COMPARISON_PLUS_ONE, CheckPlusOneCompare, 'X >= Y + 1 on whole numbers is X > Y');
    AddSimpler(RULE_MANUAL_MIN_MAX, CheckManualMinMax, 'An if that picks the smaller or larger number, or clamps one: Min, Max, EnsureRange');
    GRules[High(GRules)].Enabled:= True;  // ON since 2.3: RULEON23 sample 20/20 TP on ORM3
    AddSimpler(RULE_HAND_KEPT_COUNTER, CheckLoopCounter, 'A counter raised by one on every pass of a for loop repeats the loop variable', False);
    AddSimpler(RULE_HAND_WRITTEN_RTL_LOOP, CheckRtlLoop, 'A loop that copies, clears, searches or repeats one element at a time where the RTL has one call');
    AddSimpler(RULE_EXCEPTION_CREATE_FORMAT, CheckExceptionFormat, 'E.Create(Format(..)) is E.CreateFmt(..)');
    AddSimpler(RULE_ARGUMENT_EQUALS_DEFAULT, CheckDefaultArgument, 'The last arguments of a call repeat the default values of their parameters');
    AddPlatform(RULE_WRITABLE_EXECUTABLE, CheckExecMemory, 'Memory requested writable and executable at the same time', 'security', True);
    AddPlatform(RULE_COM_STRING_OWNERSHIP, CheckComString, 'SysFreeString on a Delphi string, or SysAllocString copied into one', 'resource-lifetime', False);
    AddPlatform(RULE_ROOT_CERTIFICATE, CheckRootCertificate, 'A certificate is added to the trusted root store', 'security', False);
    AddPlatform(RULE_UNUSED_TYPE_PARAMETER, CheckUnusedTypeParam, 'A generic type parameter that nothing uses', 'dead-code', True);
  end;
  Result:= GRules;
end;

class procedure TV210ModernRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  for var LRule: TModernRule in Rules do ADecls.Add(V151Rule(LRule.Id, LRule.Category, LRule.Severity, LRule.Title, LRule.Enabled));
end;

class function TV210ModernRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LUnit: TBugShapeUnit:= nil;
  try
    for var LRule: TModernRule in Rules do
    begin
      if not ((SameText(ACtx.NarrowRule, LRule.Id) or ACtx.Cfg.IsEnabled(LRule.Id)) and ACtx.Wants(LRule.Id)) then Continue;
      if LUnit = nil then LUnit:= TBugShapeUnit.Create(ACtx, LParsed.Src, LParsed.Tree.RootNode);
      for var LHit: TModernHit in LRule.Check(LUnit) do Result:= Result + [LHit.Finding];
    end;
  finally
    LUnit.Free;
  end;
end;

class function TV210ModernRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@f1b1 -- REVIEWED 2026-12-20 v210 RULEMOD: fixed TV151 frame hook signature; no project-wide check here
begin
  Result:= nil;
end;

class function TV210ModernRules.HitsOf(const ACtx: TV151FileCtx; const ARule: string): TArray<TModernHit>;
begin
  Result:= nil;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LUnit: TBugShapeUnit:= TBugShapeUnit.Create(ACtx, LParsed.Src, LParsed.Tree.RootNode);
  try
    for var LRule: TModernRule in Rules do
      if SameText(LRule.Id, ARule) then Exit(LRule.Check(LUnit));
  finally
    LUnit.Free;
  end;
end;

class function TV210ModernRules.FixableRules: TArray<string>;
begin
  Result:= nil;
  for var LRule: TModernRule in Rules do
    if LRule.HasFix then Result:= Result + [LRule.Id];
end;

end.
