unit DRagLint.Query.Flow.Route;

{ 2.8 -- the run-time links of `flow` for the path tools: call-path --run-time, shortest_path and get_neighbors with
  run_time. Without that option those tools do not come here. }

interface

uses
  System.JSON
  , DRagLint.Core.Interfaces
  , DRagLint.Query.Flow.Types  // dl:unit DRagLint.Query.Flow.Types accepted -- the cell kinds of the answer are declared with its records
  ;

type
  /// <summary>The way from one routine to another.</summary>
  TFlowRoute = record
    /// <summary>Qualified names, the start first; empty when there is no way.</summary>
    Names: TArray<string>;
    /// <summary>The symbol ids of Names, with a 0 before each routine that a run-time link starts: no call leads there.</summary>
    CallIds: TArray<Int64>;
    /// <summary>The links between them: Links[0] leads from Names[0] to Names[1].</summary>
    Links: TArray<TFlowLink>;
    /// <summary>The links as JSON.</summary>
    /// <returns>One object per link: kind, confidence, runs, and via and line when known. The caller owns it.</returns>
    function LinksJson: TJSONArray;
  end;

/// <summary>The shortest way over calls, address edges and run-time links.</summary>
/// <param name="AStore">The project index.</param>
/// <param name="AFromIds">Symbol ids to start at.</param>
/// <param name="AToIds">Symbol ids to reach.</param>
/// <param name="ADepth">Most steps.</param>
/// <returns>The way of call-path when no shorter one uses a run-time link. No names when there is none.</returns>
/// <remarks>Reads the index and the sources.</remarks>
function FindFlowRoute(const AStore: ISymbolStore; const AFromIds, AToIds: TArray<Int64>; ADepth: Integer): TFlowRoute;

/// <summary>The routines a routine starts over run-time links.</summary>
/// <param name="AStore">The project index.</param>
/// <param name="AFromIds">Symbol ids to start at.</param>
/// <param name="AHops">Steps to follow; calls count as steps.</param>
/// <returns>One object per link: qname, hop, from, and the fields of LinksJson; a target only known at run time has no
/// qname. Only what the routine starts, not what starts it. The caller owns it.</returns>
function FlowNeighborsJson(const AStore: ISymbolStore; const AFromIds: TArray<Int64>; AHops: Integer): TJSONArray;

implementation

uses
  System.Generics.Collections
  , DRagLint.Query.CallPath
  , DRagLint.Query.Flow
  , DRagLint.Query.Flow.Walk
  ;

const
  ALL_EDGES = False;     // FindShortestCallPath: address edges too

function LinkObject(const ALink: TFlowLink): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('kind', FLOW_KIND_NAMES[ALink.Kind]);
  Result.AddPair('confidence', FLOW_CONFIDENCE_NAMES[ALink.Confidence]);
  Result.AddPair('runs', FLOW_TIME_NAMES[ALink.Time]);
  if ALink.Via <> '' then Result.AddPair('via', ALink.Via);
  if ALink.Line > 0 then Result.AddPair('line', TJSONNumber.Create(ALink.Line));
  if ALink.Note <> '' then Result.AddPair('note', ALink.Note);
end;

function TFlowRoute.LinksJson: TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var LLink: TFlowLink in Links do Result.AddElement(LinkObject(LLink));
end;

function FindFlowRoute(const AStore: ISymbolStore; const AFromIds, AToIds: TArray<Int64>; ADepth: Integer): TFlowRoute;
begin
  Result:= Default(TFlowRoute);
  for var LId: Int64 in FindShortestCallPath(AStore, AFromIds, AToIds, ADepth, ALL_EDGES) do
  begin
    if Result.Names <> nil then Result.Links:= Result.Links + [TFlowLink.Make(fkCall, fcHigh)];
    Result.Names:= Result.Names + [AStore.GetSymbolById(LId).QualifiedName];
    Result.CallIds:= Result.CallIds + [LId];
  end;
  var LGraph: TFlowGraph:= TFlowGraph.Create(AStore);
  var LWalk: TFlowWalk:= TFlowWalk.Create(LGraph);
  try
    for var LFrom: Int64 in AFromIds do
    begin
      var LSteps: TArray<TFlowStep>:= LWalk.Find(LFrom, AToIds, ADepth);
      if (LSteps = nil) or (Result.Names <> nil) and (Length(LSteps) >= Length(Result.Names)) then Continue;
      Result:= Default(TFlowRoute);
      for var LStep: TFlowStep in LSteps do
      begin
        Result.Names:= Result.Names + [LStep.Routine.Name];
        if (LStep.Parent <> nil) and (LStep.Link.Kind <> fkCall) then Result.CallIds:= Result.CallIds + [0];
        Result.CallIds:= Result.CallIds + [LStep.Routine.Id];
        if LStep.Parent <> nil then Result.Links:= Result.Links + [LStep.Link];
      end;
    end;
  finally
    LWalk.Free;
    LGraph.Free;
  end;
end;

procedure AddNeighbors(AArray: TJSONArray; AStep: TFlowStep);
begin
  for var LChild: TFlowStep in AStep.Children do
  begin
    if LChild.Link.Kind <> fkCall then
    begin
      var LItem: TJSONObject:= LinkObject(LChild.Link);
      if LChild.Routine <> nil then LItem.AddPair('qname', LChild.Routine.Name);
      LItem.AddPair('hop', TJSONNumber.Create(LChild.Depth));
      LItem.AddPair('from', AStep.Routine.Name);
      AArray.AddElement(LItem);
    end;
    AddNeighbors(AArray, LChild);
  end;
end;

function FlowNeighborsJson(const AStore: ISymbolStore; const AFromIds: TArray<Int64>; AHops: Integer): TJSONArray;
begin
  Result:= TJSONArray.Create;
  var LGraph: TFlowGraph:= TFlowGraph.Create(AStore);
  var LWalk: TFlowWalk:= TFlowWalk.Create(LGraph);
  try
    for var LId: Int64 in AFromIds do
    begin
      LWalk.Run(LId, AHops);
      AddNeighbors(Result, LWalk.Root);
    end;
  finally
    LWalk.Free;
    LGraph.Free;
  end;
end;

end.
