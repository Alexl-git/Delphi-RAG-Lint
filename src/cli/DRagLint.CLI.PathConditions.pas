unit DRagLint.CLI.PathConditions;

/// <summary>The conditions the calls of a call path run under, for `call-path` with and without `--run-time`, and the bare name of a routine.</summary>

interface

uses
  System.JSON
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>One call of a call path that runs only under a condition.</summary>
  TPathCondition = record
    /// <summary>The caller and the called routine, qualified.</summary>
    Caller, Callee: string;
    /// <summary>The place of the first call, Unit.pas:12.</summary>
    At: string;
    /// <summary>The condition, only when ..., or why it was not read.</summary>
    Only: string;
    /// <summary>The line of the text answer.</summary>
    /// <returns>`  CONDITIONAL A -> B @Unit.pas:12 -- only when ...`</returns>
    function Line: string;
  end;

/// <summary>The last part of a qualified name.</summary>
/// <param name="AQName">Unit.TClass.Method.</param>
/// <returns>Method.</returns>
function BareName(const AQName: string): string;

/// <summary>The conditions on a call path.</summary>
/// <param name="ADbPath">The index the path comes from.</param>
/// <param name="AStore">The same index, open.</param>
/// <param name="AIds">The routines of the path, from its start; a 0 between two of them says that no call leads from one to the next.</param>
/// <param name="ACallsOnly">True leaves out the places that only take the address of a routine, as the walk did.</param>
/// <returns>One entry per step that is called under a condition at every place; a step from an interface to its implementation has none.</returns>
function ConditionsOnPath(const ADbPath: string; const AStore: ISymbolStore; const AIds: TArray<Int64>; ACallsOnly: Boolean): TArray<TPathCondition>;

/// <summary>The conditions as JSON.</summary>
/// <param name="AConditions">The conditions of a path.</param>
/// <returns>One object per entry: from, to, at, only_when or condition_not_read. The caller owns it.</returns>
function PathConditionsJson(const AConditions: TArray<TPathCondition>): TJSONArray;

implementation

uses
  System.SysUtils
  , DRagLint.Core.Model
  , DRagLint.Charts.Index
  , DRagLint.Charts.CallCond
  ;

function TPathCondition.Line: string;
begin
  Result:= if Only.StartsWith(CONDITION_NOT_READ) then Format('  CONDITION NOT READ %s -> %s @%s -- %s', [Caller, Callee, At, Only.Substring(Length(CONDITION_NOT_READ))])
    else Format('  CONDITIONAL %s -> %s @%s -- %s', [Caller, Callee, At, Only]);
end;

function BareName(const AQName: string): string;
begin
  Result:= AQName.Substring(AQName.LastIndexOf('.') + 1);
end;

function ConditionsOnPath(const ADbPath: string; const AStore: ISymbolStore; const AIds: TArray<Int64>; ACallsOnly: Boolean): TArray<TPathCondition>;
begin
  Result:= [];
  var Index: TChartsIndex:= TChartsIndex.Create(ADbPath);
  var Conditions: TCallConditions:= TCallConditions.Create(Index);
  try
    for var K: Integer:= 1 to High(AIds) do
    begin
      if (AIds[K - 1] = 0) or (AIds[K] = 0) then Continue;
      var Refs: TArray<Int64>:= [];
      for var E: TCallEdge in CallEdgesOnly(AStore.GetCallEdgesFromSymbol(AIds[K - 1]), ACallsOnly) do
        if E.TargetSymbolId = AIds[K] then Refs:= Refs + [E.RefId];
      var Step: TPathCondition;
      Step.Caller:= AStore.GetSymbolById(AIds[K - 1]).QualifiedName;
      Step.Callee:= AStore.GetSymbolById(AIds[K]).QualifiedName;
      Step.Only:= Conditions.OnlyOfCalls(Refs, BareName(Step.Callee), Step.At);
      if Step.Only <> '' then Result:= Result + [Step];
    end;
  finally
    Conditions.Free;
    Index.Free;
  end;
end;

function PathConditionsJson(const AConditions: TArray<TPathCondition>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var C: TPathCondition in AConditions do
  begin
    var Step: TJSONObject:= TJSONObject.Create;
    Step.AddPair('from'     , C.Caller);
    Step.AddPair('to'       , C.Callee);
    Step.AddPair('at'       , C.At    );
    AddCondition(Step, C.Only);
    Result.AddElement(Step);
  end;
end;

end.
