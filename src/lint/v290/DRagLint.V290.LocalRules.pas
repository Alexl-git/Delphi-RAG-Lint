unit DRagLint.V290.LocalRules;

{ Provider of the 2.9 rules that answer from one unit and what that unit can see: the catalog rows and the two entry points.
  Each check lives in a unit of its own; TBugShapeUnit parses the file once for all of them. All of them start OFF. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless; class methods only.</remarks>
  TV290LocalRules = class
  public
    /// <summary>Declares the rule ids.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas.</summary>
    /// <param name="ACtx">The file being linted; the stores may be nil.</param>
    /// <returns>Findings of the enabled rules; nil when none or when the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>The rule that needs every unit of the project.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Findings of interface-name-used-only-here.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V210.BugShape.Support
  , DRagLint.V290.LocalShapes
  , DRagLint.V290.LocalWarnOff
  , DRagLint.V290.LocalOutParam
  , DRagLint.V290.LocalHides
  , DRagLint.V290.LocalOwnUnit
  ;

const
  CATEGORY_BUGS      = 'bug-patterns';
  CATEGORY_OTHER     = 'other';
  CATEGORY_REFACTOR  = 'refactoring';
  CATEGORY_STRUCTURE = 'structure';
  CATEGORY_PROJECT   = 'project-wide';
  SEV_HINT    = 'hint';
  SEV_WARNING = 'warning';

type
  TUnitCheck = function(AUnit: TBugShapeUnit): TArray<TLintFinding>;

  TLocalRule = record
    Id, Category, Severity, Title: string;
    Check: TUnitCheck;
  end;

function Rule(const AId, ACategory, ASeverity, ATitle: string; const ACheck: TUnitCheck): TLocalRule;
begin
  Result.Id:= AId;
  Result.Category:= ACategory;
  Result.Severity:= ASeverity;
  Result.Title:= ATitle;
  Result.Check:= ACheck;
end;

{ The rules that read one file. }
function FileRules: TArray<TLocalRule>;
begin
  Result:= [
    Rule(RULE_MIXED_AND_OR, CATEGORY_BUGS, SEV_HINT, 'and and or in one condition without brackets around the and: A or B and C means A or (B and C)', CheckMixedAndOr),
    Rule(RULE_CALL_TWICE, CATEGORY_BUGS, SEV_WARNING, 'The same call with the same arguments stands twice in a row', CheckCallTwice),
    Rule(RULE_GOTO_INTO_LOOP, CATEGORY_BUGS, SEV_WARNING, 'goto jumps into a loop from outside: the loop starts with a counter or a condition that was never set', CheckGotoIntoLoop),
    Rule(RULE_INLINE_TOO_LATE, CATEGORY_OTHER, SEV_HINT, 'Body of an inline routine stands below a call of it in the same unit: that call is not expanded, and the compiler does not say so', CheckInlineTooLate),
    Rule(RULE_WARN_LEFT_OFF, CATEGORY_OTHER, SEV_HINT, 'One compiler message switched off ({$WARN X OFF}) between two routines or inside one and not switched back on: it stays off for the rest of the unit', CheckWarnLeftOff),
    Rule(RULE_VAR_COULD_BE_OUT, CATEGORY_REFACTOR, SEV_HINT, 'var parameter that the routine always writes before it reads it: out says so to the caller', CheckVarCouldBeOut),
    Rule(RULE_HIDES_UNIT_NAME, CATEGORY_STRUCTURE, SEV_HINT, 'Local variable or parameter hides a variable, a constant or a function without parameters of the unit or of a used unit', CheckHidesUnitName)];
end;

class procedure TV290LocalRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  for var LRule: TLocalRule in FileRules do
    ADecls.Add(V151Rule(LRule.Id, LRule.Category, LRule.Severity, LRule.Title, False));
  ADecls.Add(V151Rule(RULE_USED_ONLY_HERE, CATEGORY_PROJECT, SEV_HINT, 'Routine or constant of the interface section that only the implementation of its own unit uses. ' +
    'Needs every program that compiles the unit in the index; silent for packages and libraries', False));
end;

class function TV290LocalRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LUnit: TBugShapeUnit:= nil;
  try
    for var LRule: TLocalRule in FileRules do
    begin
      if not ((SameText(ACtx.NarrowRule, LRule.Id) or ACtx.Cfg.IsEnabled(LRule.Id)) and ACtx.Wants(LRule.Id)) then Continue;
      if LUnit = nil then
      begin
        var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
        if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
        LUnit:= TBugShapeUnit.Create(ACtx, LParsed.Src, LParsed.Tree.RootNode);
      end;
      var LFound: TArray<TLintFinding>:= LRule.Check(LUnit);
      for var I: Integer:= 0 to High(LFound) do LFound[I].Severity:= LRule.Severity;
      Result:= Result + LFound;
    end;
  finally
    LUnit.Free;
  end;
end;

class function TV290LocalRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= if ACtx.Wants(RULE_USED_ONLY_HERE) then CheckUsedOnlyHere(ACtx) else nil;
end;

end.
