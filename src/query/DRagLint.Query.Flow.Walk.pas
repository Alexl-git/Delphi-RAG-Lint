unit DRagLint.Query.Flow.Walk;

{ 2.7 -- follows the links of `drag-lint flow` from one routine: breadth first, so that a routine is shown in full where it
  is reached by the fewest steps, and marked as repeated everywhere else. A link of low confidence is shown and not followed;
  a search for one target follows it only when no surer way exists. }

interface

uses
  System.Generics.Collections
  , DRagLint.Query.Flow.Types
  , DRagLint.Query.Flow
  ;

const
  /// <summary>Steps followed when the caller names no depth.</summary>
  FLOW_DEFAULT_DEPTH = 6;
  /// <summary>Steps followed in the search for a target when the caller names no depth.</summary>
  FLOW_DEFAULT_SEARCH_DEPTH = 20;
  /// <summary>Most links shown.</summary>
  FLOW_MAX_LINKS = 400;

type
  /// <summary>One link in the tree; the root has no link.</summary>
  TFlowStep = class
  strict private
    FLink: TFlowLink;
    FRoutine: TFlowRoutine;
    FParent: TFlowStep;
    FDepth: Integer;
    FChildren: TObjectList<TFlowStep>;
    FFirst: TFlowStep;
    FIsOpen: Boolean;
  public
    /// <summary>Creates a step.</summary>
    /// <param name="AParent">The step above; nil for the root.</param>
    /// <param name="ALink">The link that leads here.</param>
    /// <param name="ARoutine">The target; nil when it is not known. Owned by the graph.</param>
    constructor Create(AParent: TFlowStep; const ALink: TFlowLink; ARoutine: TFlowRoutine);
    destructor Destroy; override;
    property Link: TFlowLink read FLink;
    property Routine: TFlowRoutine read FRoutine;
    property Parent: TFlowStep read FParent;
    property Depth: Integer read FDepth;
    property Children: TObjectList<TFlowStep> read FChildren;
    /// <summary>The step where the same routine is shown in full; nil when this is the first one.</summary>
    property First: TFlowStep read FFirst write FFirst;
    /// <summary>The routine starts something, but the walk ended here: the depth or the number of links is used up, or the
    /// confidence is low.</summary>
    property IsOpen: Boolean read FIsOpen write FIsOpen;
  end;

  /// <summary>The tree of one question.</summary>
  /// <remarks>Not thread-safe. The graph must outlive it.</remarks>
  TFlowWalk = class
  strict private
    FGraph: TFlowGraph;
    FRoot: TFlowStep;
    FMaxDepth: Integer;
    FCount: Integer;
    FIsCut: Boolean;
    FFollowLow: Boolean;
    FLowest: TFlowConfidence;
    FLeftOut: Integer;
    FQueue: TQueue<TFlowStep>;
    FSeen: TDictionary<Int64, TFlowStep>;
    FIsBack: Boolean;
    function LinksOf(ARoutine: TFlowRoutine): TArray<TFlowLink>;
    function Expand(AStep: TFlowStep; const ATargets: TArray<Int64>): TFlowStep;
    procedure Start(AFromId: Int64; AMaxDepth: Integer; AFollowLow: Boolean);
  public
    /// <summary>Creates a walk.</summary>
    /// <param name="AGraph">The links of the project.</param>
    constructor Create(AGraph: TFlowGraph);
    destructor Destroy; override;
    /// <summary>Builds the tree under a routine.</summary>
    /// <param name="AFromId">Symbol id of the routine.</param>
    /// <param name="AMaxDepth">Steps to follow, at least 1.</param>
    procedure Run(AFromId: Int64; AMaxDepth: Integer);
    /// <summary>Builds the tree of what starts a routine: each step is the routine that starts the one above it.</summary>
    /// <param name="AToId">Symbol id of the routine.</param>
    /// <param name="AMaxDepth">Steps to follow, at least 1.</param>
    /// <remarks>Reads every routine of the project.</remarks>
    procedure RunBack(AToId: Int64; AMaxDepth: Integer);
    /// <summary>What starts a routine without a call in the project.</summary>
    /// <param name="ARoutine">A routine of the tree.</param>
    /// <returns>Component events and messages of Windows; nil after Run and Find.</returns>
    function OriginsOf(ARoutine: TFlowRoutine): TArray<TFlowOrigin>;
    /// <summary>Looks for the shortest way to a routine; links of low confidence are used only when there is no other.</summary>
    /// <param name="AFromId">Symbol id of the routine to start at.</param>
    /// <param name="ATargets">Symbol ids that end the search.</param>
    /// <param name="AMaxDepth">Most steps of the way.</param>
    /// <returns>The steps from the root to the target, the root first; empty when there is no way.</returns>
    function Find(AFromId: Int64; const ATargets: TArray<Int64>; AMaxDepth: Integer): TArray<TFlowStep>;
    /// <summary>Links met on the way whose target is not known.</summary>
    /// <returns>Their steps, in the order of the walk.</returns>
    function Unknown: TArray<TFlowStep>;
    property Root: TFlowStep read FRoot;
    /// <summary>The tree was built by RunBack.</summary>
    property IsBack: Boolean read FIsBack;
    property Graph: TFlowGraph read FGraph;
    /// <summary>The lowest confidence to list: fcLow (all), fcMedium or fcHigh. A target that is only known at run time is
    /// always listed.</summary>
    property Lowest: TFlowConfidence read FLowest write FLowest;
    /// <summary>How many links Lowest left out.</summary>
    property LeftOut: Integer read FLeftOut;
    /// <summary>More than FLOW_MAX_LINKS links: the rest is not shown.</summary>
    property IsCut: Boolean read FIsCut;
  end;

implementation

constructor TFlowStep.Create(AParent: TFlowStep; const ALink: TFlowLink; ARoutine: TFlowRoutine);
begin
  inherited Create;
  FParent:= AParent;
  FLink:= ALink;
  FRoutine:= ARoutine;
  FDepth:= if AParent = nil then 0 else AParent.Depth + 1;
  FChildren:= TObjectList<TFlowStep>.Create(True);
end;

destructor TFlowStep.Destroy;
begin
  FChildren.Free;
  inherited Destroy;
end;

constructor TFlowWalk.Create(AGraph: TFlowGraph);
begin
  inherited Create;
  FGraph:= AGraph;
  FLowest:= fcLow;
  FQueue:= TQueue<TFlowStep>.Create;
  FSeen:= TDictionary<Int64, TFlowStep>.Create;
end;

destructor TFlowWalk.Destroy;
begin
  FSeen.Free;
  FQueue.Free;
  FRoot.Free;
  inherited Destroy;
end;

function TFlowWalk.LinksOf(ARoutine: TFlowRoutine): TArray<TFlowLink>;
begin
  Result:= if FIsBack then FGraph.SourcesOf(ARoutine.Id) else ARoutine.Links;
end;

function TFlowWalk.OriginsOf(ARoutine: TFlowRoutine): TArray<TFlowOrigin>;
begin
  Result:= if FIsBack then FGraph.OriginsOf(ARoutine.Id) else nil;
end;

procedure TFlowWalk.Start(AFromId: Int64; AMaxDepth: Integer; AFollowLow: Boolean);
begin
  FQueue.Clear;
  FSeen.Clear;
  FRoot.Free;
  FCount:= 0;
  FLeftOut:= 0;
  FIsCut:= False;
  FMaxDepth:= AMaxDepth;
  FFollowLow:= AFollowLow;
  FRoot:= TFlowStep.Create(nil, Default(TFlowLink), FGraph.Routine(AFromId));
  FSeen.Add(AFromId, FRoot);
  FQueue.Enqueue(FRoot);
end;

{ Adds the links of one step. Returns the step that reaches a target. }
function TFlowWalk.Expand(AStep: TFlowStep; const ATargets: TArray<Int64>): TFlowStep;
var
  LFirst: TFlowStep;
begin
  Result:= nil;
  if AStep.Depth >= FMaxDepth then
  begin
    AStep.IsOpen:= LinksOf(AStep.Routine) <> nil;
    Exit;
  end;
  for var LLink: TFlowLink in LinksOf(AStep.Routine) do
  begin
    if (LLink.Confidence <> fcUnknown) and (LLink.Confidence > FLowest) or LLink.IsRest and (FLowest <> fcLow) then
    begin
      if not LLink.IsRest then Inc(FLeftOut);
      Continue;
    end;
    { a search is bounded by the routines it has seen, not by what a reader can take in }
    if (ATargets = nil) and (FCount = FLOW_MAX_LINKS) then
    begin
      FIsCut:= True;
      AStep.IsOpen:= True;
      Exit;
    end;
    Inc(FCount);
    var LStep: TFlowStep:= TFlowStep.Create(AStep, LLink, if LLink.TargetId = 0 then nil else FGraph.Routine(LLink.TargetId));
    AStep.Children.Add(LStep);
    if LLink.TargetId = 0 then Continue;
    var LFollows: Boolean:= FFollowLow or (LLink.Confidence <> fcLow);
    if LFollows and TArray.Contains<Int64>(ATargets, LLink.TargetId) then Exit(LStep);
    if FSeen.TryGetValue(LLink.TargetId, LFirst) then LStep.First:= LFirst
    else if not LFollows then LStep.IsOpen:= LinksOf(LStep.Routine) <> nil
    else
    begin
      FSeen.Add(LLink.TargetId, LStep);
      FQueue.Enqueue(LStep);
    end;
  end;
end;

procedure TFlowWalk.Run(AFromId: Int64; AMaxDepth: Integer);
begin
  FIsBack:= False;
  Start(AFromId, AMaxDepth, False);
  while FQueue.Count > 0 do Expand(FQueue.Dequeue, nil);
end;

procedure TFlowWalk.RunBack(AToId: Int64; AMaxDepth: Integer);
begin
  FIsBack:= True;
  Start(AToId, AMaxDepth, False);
  while FQueue.Count > 0 do Expand(FQueue.Dequeue, nil);
end;

function TFlowWalk.Find(AFromId: Int64; const ATargets: TArray<Int64>; AMaxDepth: Integer): TArray<TFlowStep>;
begin
  Result:= nil;
  FIsBack:= False;
  for var LFollowLow: Boolean:= False to True do
  begin
    Start(AFromId, AMaxDepth, LFollowLow);
    while FQueue.Count > 0 do
    begin
      var LStep: TFlowStep:= Expand(FQueue.Dequeue, ATargets);
      if LStep = nil then Continue;
      while LStep <> nil do
      begin
        Result:= [LStep] + Result;
        LStep:= LStep.Parent;
      end;
      Exit;
    end;
  end;
end;

function TFlowWalk.Unknown: TArray<TFlowStep>;
var
  LOut: TArray<TFlowStep>;

  procedure Collect(AStep: TFlowStep);
  begin
    for var LChild: TFlowStep in AStep.Children do
    begin
      if LChild.Routine = nil then LOut:= LOut + [LChild];
      Collect(LChild);
    end;
  end;

begin
  LOut:= nil;
  if FRoot <> nil then Collect(FRoot);
  Result:= LOut;
end;

end.
