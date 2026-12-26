unit DRagLint.V290.NewaRules;

{ Provider of three rules of 2.9: two look at every call of a routine, one at the datasets of a form file. All of them start OFF. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless; class methods only.</remarks>
  TV290NewaRules = class
  public
    /// <summary>Declares the rule ids.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>dataset-active-in-form of one form file.</summary>
    /// <param name="ACtx">The unit being linted with its form file.</param>
    /// <returns>Findings when the rule is enabled; nil when none.</returns>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>The rules over all calls of a routine, once after the files.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>Findings of the wanted rules; nil when none.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Storage.SQLite
  , DRagLint.V290.NewaCalls
  , DRagLint.V290.NewaActiveData  // dl:unit DRagLint.V290.NewaActiveData accepted -- registers that unit's rule by its id
  , DRagLint.V290.NewaSameValue  // dl:unit DRagLint.V290.NewaSameValue accepted -- registers that unit's rule by its id
  , DRagLint.V290.NewaUnusedResult  // dl:unit DRagLint.V290.NewaUnusedResult accepted -- registers that unit's rule by its id
  ;

const
  CATEGORY_DEAD = 'dead-code';
  CATEGORY_REFACTORING = 'refactoring';
  CATEGORY_BUGS = 'bug-patterns';
  HINT = 'hint';

class procedure TV290NewaRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_UNUSED_RESULT, CATEGORY_DEAD, HINT, 'No call of a function uses its result: a failure goes unseen, or the function is a procedure; ' +
    'lint-all only', False));
  ADecls.Add(V151Rule(RULE_SAME_VALUE, CATEGORY_REFACTORING, HINT, 'Every call gives a parameter the same literal, or no call gives an optional parameter: ' +
    'the parameter is a choice nobody makes; lint-all only', False));
  ADecls.Add(V151Rule(RULE_ACTIVE_DATA, CATEGORY_BUGS, 'warning', 'A dataset is saved as open, or a connection as connected, in the form file: creating the form ' +
    'opens the database', False));
end;

class function TV290NewaRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= CheckActiveData(ACtx);
end;

class function TV290NewaRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LResults: Boolean:= ACtx.Wants(RULE_UNUSED_RESULT);
  var LValues: Boolean:= ACtx.Wants(RULE_SAME_VALUE);
  if not (LResults or LValues) or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then Exit;
  var LCalls: TKnownCalls:= TKnownCalls.Create(ACtx);
  try
    if LResults then Result:= CheckUnusedResults(LCalls, ACtx.Cfg);
    if LValues then Result:= Result + CheckSameValues(LCalls, ACtx.Cfg);
  finally
    LCalls.Free;
  end;
end;

end.