unit DRagLint.Query.CallPath;

/// <summary>The shortest call path between two routines (1.69 CLI168-B, GRAPHIFY-5): one breadth-first walk
/// shared by `drag-lint call-path` and the MCP `shortest_path` tool, so both answer the same path.</summary>
/// <remarks>Read-only on the store. Not thread-safe per store (ISymbolStore is single-threaded).</remarks>

interface

uses
  DRagLint.Core.Interfaces;

const
  /// <summary>The hop cap a caller gets when it asks for none (call-path without --max-depth).</summary>
  CALL_PATH_DEFAULT_DEPTH = 20;

/// <summary>Resolves a path endpoint to symbol ids: an exact (bare) name first, else a qualified name.</summary>
/// <param name="AStore">The open store; must not be nil.</param>
/// <param name="AName">A bare name ('StepA') or a qualified name ('unit.TClass.Method').</param>
/// <returns>Every matching symbol id, de-duplicated (an overload yields several); empty when nothing matches.</returns>
function ResolveCallPathEndpoint(const AStore: ISymbolStore; const AName: string): TArray<Int64>;

/// <summary>The shortest call path from any of AFromIds to any of AToIds, breadth-first over call edges plus
/// the interface-method -> implementing-method dispatch links (one hop each).</summary>
/// <param name="AStore">The open store; must not be nil.</param>
/// <param name="AFromIds">The source ids (every id the source name resolves to).</param>
/// <param name="AToIds">The target ids.</param>
/// <param name="AMaxDepth">Hop cap; 0 or less means CALL_PATH_DEFAULT_DEPTH.</param>
/// <param name="ACallsOnly">True walks call edges only (drops address-of edges, as call-path --calls-only).</param>
/// <returns>The symbol ids of the path, source first and target last (a source that is itself a target is a
/// one-element path); an empty array when no path exists within the cap.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem</exception>
/// <remarks>
/// Ties are broken by edge order as the store returns it, so the answer is deterministic per DB.
/// A cycle is walked once (visited set).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.DoCallPath (DRagLint.CLI.CallGraph.pas), DRagLint.MCP.Server.ShortestPathText (DRagLint.MCP.Server.pas), DRagLint.Query.Flow.Route.FindFlowRoute (DRagLint.Query.Flow.Route.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindDispatchLinks, DRagLint.Core.Interfaces.ISymbolStore.GetCallEdgesFromSymbol, DRagLint.Core.Model.CallEdgesOnly, DRagLint.Query.CallPath.FindShortestCallPath.Visit, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.TryGetValue (+7 more)</para>
/// <para>Returns: nil; PathIds.ToArray</para>
/// <para>Complexity: 14 (cyclomatic, outer body), 82 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindDispatchLinks"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetCallEdgesFromSymbol"/>
/// <seealso cref="DRagLint.Core.Model.CallEdgesOnly"/>
/// <seealso cref="DRagLint.Query.CallPath.FindShortestCallPath.Visit"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindShortestCallPath(const AStore: ISymbolStore; const AFromIds, AToIds: TArray<Int64>;
  AMaxDepth: Integer; ACallsOnly: Boolean): TArray<Int64>;

implementation

uses
  System.Generics.Collections,
  DRagLint.Core.Model;

function ResolveCallPathEndpoint(const AStore: ISymbolStore; const AName: string): TArray<Int64>;
var
  Syms: TArray<TSymbol>;
  L   : TList<Int64>;
begin
  L:= TList<Int64>.Create;
  try
    Syms:= AStore.FindSymbolsByExactName(AName);
    if Length(Syms) = 0 then Syms:= AStore.FindSymbolsByQualifiedName(AName);
    for var S: TSymbol in Syms do
      if not L.Contains(S.Id) then L.Add(S.Id);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function FindShortestCallPath(const AStore: ISymbolStore; const AFromIds, AToIds: TArray<Int64>;
  AMaxDepth: Integer; ACallsOnly: Boolean): TArray<Int64>;
var
  ToSet   : TDictionary<Int64, Boolean>;
  Parent  : TDictionary<Int64, Int64>;
  Depths  : TDictionary<Int64, Integer>;
  Frontier: TQueue<Int64>;
  PathIds : TList<Int64>;
  Cap     : Integer;
  Hit     : Int64;
  Found   : Boolean;

  { Visits ANext from ACur at depth ADepth; True when ANext is a target. }
  function Visit(ACur, ANext: Int64; ADepth: Integer): Boolean;
  begin
    Result:= False;
    if (ANext <= 0) or Depths.ContainsKey(ANext) then Exit;
    Parent.Add(ANext, ACur);
    Depths.Add(ANext, ADepth);
    if ToSet.ContainsKey(ANext) then
    begin
      Hit:= ANext;
      Exit(True);
    end;
    Frontier.Enqueue(ANext);
  end;

begin
  Result:= nil;
  Cap:= if AMaxDepth <= 0 then CALL_PATH_DEFAULT_DEPTH else AMaxDepth;
  ToSet   := TDictionary<Int64, Boolean>.Create;
  Parent  := TDictionary<Int64, Int64>.Create;
  Depths  := TDictionary<Int64, Integer>.Create;
  Frontier:= TQueue<Int64>.Create;
  PathIds := TList<Int64>.Create;
  try
    for var T: Int64 in AToIds do ToSet.AddOrSetValue(T, True);
    Found:= False;
    Hit:= 0;
    for var F: Int64 in AFromIds do
      if not Depths.ContainsKey(F) then
      begin
        Depths.Add(F, 0);
        Frontier.Enqueue(F);
        if (not Found) and ToSet.ContainsKey(F) then
        begin
          Found:= True;
          Hit:= F;
        end;
      end;
    while (not Found) and (Frontier.Count > 0) do
    begin
      var Cur: Int64:= Frontier.Dequeue;
      var D: Integer:= Depths[Cur];
      if D >= Cap then Continue;
      for var E: TCallEdge in CallEdgesOnly(AStore.GetCallEdgesFromSymbol(Cur), ACallsOnly) do
      begin
        Found:= Visit(Cur, E.TargetSymbolId, D + 1);
        if Found then Break;
      end;
      if not Found then
        for var DL in AStore.FindDispatchLinks(Cur, False) do
          if DL.Kind = 'implements' then
          begin
            Found:= Visit(Cur, DL.OtherId, D + 1);
            if Found then Break;
          end;
    end;
    if not Found then Exit;
    var Walk: Int64:= Hit;
    repeat
      PathIds.Add(Walk);
    until not Parent.TryGetValue(Walk, Walk);
    PathIds.Reverse;
    Result:= PathIds.ToArray;
  finally
    PathIds.Free;
    Frontier.Free;
    Depths.Free;
    Parent.Free;
    ToSet.Free;
  end;
end;

end.
