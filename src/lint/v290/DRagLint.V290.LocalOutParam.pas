unit DRagLint.V290.LocalOutParam;

{ var-param-could-be-out: the same question as the list var-params of `code-list`, asked for one unit and as a rule. The control flow
  answer is DRagLint.Analysis.OutParams; the signature must be free to change; and out must change nothing for the caller. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a var parameter whose value on entry nobody reads.</summary>
  RULE_VAR_COULD_BE_OUT = 'var-param-could-be-out';

/// <summary>Finds var parameters that every path writes before it reads them.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per parameter, on its declaration in the routine that has the body. Silent without an index, for a routine whose
/// signature somebody else dictates (virtual, message, interface, event, a routine passed as a value), and for a type that out clears before
/// the call (string, interface, dynamic array, a record that holds one) or that the index does not know.</returns>
/// <remarks>out clears such a type even when the same variable is also passed as another parameter: `Trim2(S, S)` would lose its text. So
/// these types are left out and not only named.</remarks>
function CheckVarCouldBeOut(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , DRagLint.Analysis.OutParams
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Report.CodeLists
  , DRagLint.Report.OutEffect
  , DRagLint.Storage.SQLite
  ;

const
  MSG_OUT = 'var parameter %0:s of %1:s is always written before it is read: out %0:s says that no value goes in. Change it in the declaration too';

function CheckVarCouldBeOut(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  if (AUnit.Ctx.Store = nil) or (AUnit.Ctx.FileId = 0) or (AUnit.Ctx.Store is not TSQLiteSymbolStore) then Exit;
  var LStore: TSQLiteSymbolStore:= AUnit.Ctx.Store as TSQLiteSymbolStore;
  var LParsed: TParsedFile:= TAstParseCache.Get(AUnit.Ctx.Path);
  for var LParam: TOutParam in OutParamCandidates(LParsed.Tree.RootNode, LParsed.Src) do
  begin
    var LRoutine: TSymbol:= LStore.FindEnclosingRoutineByImpl(AUnit.Ctx.FileId, LParam.RoutineLine);
    if (LRoutine.Id = 0) or SignatureIsFixed(LStore, LRoutine.Id) or (OutNote(LStore, LParam.TypeText, AUnit.Ctx.FileId) <> '') then Continue;
    var LFinding: TLintFinding:= Default(TLintFinding);
    LFinding.RuleId:= RULE_VAR_COULD_BE_OUT;
    LFinding.FileId:= AUnit.Ctx.FileId;
    LFinding.FilePath:= AUnit.Ctx.Path;
    LFinding.StartLine:= LParam.Line;
    LFinding.EndLine:= LParam.Line;
    LFinding.StartCol:= 1;
    LFinding.EndCol:= 1;
    LFinding.SymbolName:= LParam.Name;
    LFinding.Message:= Format(MSG_OUT, [LParam.Name, LRoutine.Name]);
    Result:= Result + [LFinding];
  end;
end;

end.
