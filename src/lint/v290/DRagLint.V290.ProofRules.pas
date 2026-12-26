unit DRagLint.V290.ProofRules;

{ Provider of the six rules of 2.9 that were proved on real code before they were written (row 45, 44, 40 and 42 of the backlog).
  Three read one unit, three follow the calls of the project. All of them start OFF. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless; class methods only.</remarks>
  TV290ProofRules = class
  public
    /// <summary>Declares the rule ids.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>The three rules that read one .pas.</summary>
    /// <param name="ACtx">The file being linted; the stores may be nil.</param>
    /// <returns>Findings of the enabled rules; nil when none or when the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>The three rules that follow calls, once after the files.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>Findings of the wanted rules; nil when none.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Storage.SQLite
  , DRagLint.V210.BugShape.Support
  , DRagLint.V270.CallPaths
  , DRagLint.V290.ProofShapes  // dl:unit DRagLint.V290.ProofShapes accepted -- registers that unit's rules by their ids
  , DRagLint.V290.ProofDataset  // dl:unit DRagLint.V290.ProofDataset accepted -- registers that unit's rules by their ids
  , DRagLint.V290.ProofCallback  // dl:unit DRagLint.V290.ProofCallback accepted -- registers that unit's rules by their ids
  , DRagLint.V290.ProofCtorOrder  // dl:unit DRagLint.V290.ProofCtorOrder accepted -- registers that unit's rules by their ids
  ;

const
  CATEGORY_BUGS      = 'bug-patterns';
  CATEGORY_REFACTOR  = 'refactoring';
  CATEGORY_STRUCTURE = 'structure';
  SEV_HINT    = 'hint';
  SEV_WARNING = 'warning';

class procedure TV290ProofRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_NO_RESULT_TYPE, CATEGORY_STRUCTURE, SEV_HINT, 'The head of a function body leaves the result type out: it stands in the declaration only', False));
  ADecls.Add(V151Rule(RULE_EMPTY_AT_START, CATEGORY_REFACTOR, SEV_HINT, 'A local string gets '''' as the first action of its routine: it is empty already', False));
  ADecls.Add(V151Rule(RULE_NESTED_ONLY, CATEGORY_REFACTOR, SEV_HINT, 'Local variable of a routine that only one of its nested routines uses: declare it there'));  { ON since 2.9: 25 of 25 read are right }
  ADecls.Add(V151Rule(RULE_DATASET_LOOP, CATEGORY_BUGS, SEV_HINT, 'A loop walks a dataset that a grid or edit control of the same form shows, without DisableControls: ' +
    'every record is drawn; lint-all only', False));
  ADecls.Add(V151Rule(RULE_NATIVE_CALLBACK, CATEGORY_BUGS, SEV_WARNING, 'An exception leaves a stdcall or cdecl routine that Windows or another library calls; lint-all only', False));
  ADecls.Add(V151Rule(RULE_FIELD_SET_LATER, CATEGORY_BUGS, SEV_WARNING, 'A base constructor calls an override that reads a field its own constructor sets later, behind inherited; ' +
    'lint-all only', False));
end;

class function TV290ProofRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Wanted(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  var LResultType: Boolean:= Wanted(RULE_NO_RESULT_TYPE);
  var LEmpty: Boolean:= Wanted(RULE_EMPTY_AT_START);
  var LNested: Boolean:= Wanted(RULE_NESTED_ONLY);
  if not (LResultType or LEmpty or LNested) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LUnit: TBugShapeUnit:= TBugShapeUnit.Create(ACtx, LParsed.Src, LParsed.Tree.RootNode);
  try
    if LResultType then Result:= CheckNoResultType(LUnit);
    if LEmpty then Result:= Result + CheckEmptyAtStart(LUnit);
    if LNested then Result:= Result + CheckNestedOnly(LUnit);
    for var I: Integer:= 0 to High(Result) do Result[I].Severity:= SEV_HINT;
  finally
    LUnit.Free;
  end;
end;

class function TV290ProofRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LDatasets: Boolean:= ACtx.Wants(RULE_DATASET_LOOP);
  var LCallbacks: Boolean:= ACtx.Wants(RULE_NATIVE_CALLBACK);
  var LFields: Boolean:= ACtx.Wants(RULE_FIELD_SET_LATER);
  if not (LDatasets or LCallbacks or LFields) or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then Exit;
  var LPaths: TCallPaths:= TCallPaths.Create(ACtx);
  try
    if LDatasets then Result:= DatasetLoopsOnScreen(LPaths);
    if LCallbacks then Result:= Result + CallbacksThatRaise(LPaths);
    if LFields then Result:= Result + OverridesThatReadTooEarly(LPaths);
  finally
    LPaths.Free;
  end;
end;

end.
