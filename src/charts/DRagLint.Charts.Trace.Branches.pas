unit DRagLint.Charts.Trace.Branches;

(* Which steps of a round trip are the main line and which are a side branch, and the two facets that say so in the text:
  ONLY (the condition a step runs under) and ASIDE (a branch that comes back). The walk gives every step its routine (Owner),
  the routine a CALLS step enters (CalleeId) and the conditions of its own routine (Only).

  The main line is what moves the data of the request: a data step (the caller names them) and every routine on the way to one.
  A call from a routine of the main line is a side branch when it runs under a condition that no data step of that routine
  shares; inside a routine that moves no data every conditional call is one. A step that is not certain to be a detour stays on
  the main line and only carries its condition. *)

interface

uses
  System.SysUtils
  , DRagLint.Charts.Trace.FormA  // dl:unit DRagLint.Charts.Trace.FormA accepted -- the facet names belong to the report format
  ;

/// <summary>True for a step that passes control and moves no data: CALLS, ROUTES, ATTACHES, OPENS, OMITS.</summary>
/// <param name="pItem">The step.</param>
/// <returns>False for a crossing and for a STOPS.</returns>
function IsControlStep(pItem: TTraceItem): Boolean;

/// <summary>Sets Branch on every step of a side branch.</summary>
/// <param name="pItems">The steps of one walk, in order.</param>
/// <param name="pIsData">True for a step that moves the data of the request.</param>
/// <remarks>Nothing is marked when no data step would stay on the main line.</remarks>
procedure FindSideBranches(const pItems: TArray<TTraceItem>; const pIsData: TFunc<TTraceItem, Boolean>);

/// <summary>Writes the ONLY and ASIDE facets of a finished trace. Call it once, when no step is added or moved any more.</summary>
/// <param name="pTrace">The trace.</param>
procedure WriteBranchMarks(pTrace: TTrace);

/// <summary>The marks of a trace as lines for the JSON answer.</summary>
/// <param name="pTrace">The trace, after WriteBranchMarks.</param>
/// <param name="pConditional">`<step>: only when ... @<file>:<line>` per conditional step.</param>
/// <param name="pSide">`<step> to <step>, comes back to <routine>` per side branch.</param>
/// <param name="pLeftOut">The text of every OMITS step with its note.</param>
procedure BranchLines(pTrace: TTrace; out pConditional, pSide, pLeftOut: TArray<string>);

implementation

uses
  System.StrUtils, System.Generics.Collections, DRagLint.Charts.Trace.Shim;

const
  CONTROL_VERBS: array[0..4] of string = ('CALLS', 'ROUTES', 'ATTACHES', 'OPENS', 'OMITS');
  KIND_CROSSES = 'crosses';
  KIND_STOPS = 'stops';
  KIND_COND = 'cond';
  KIND_FACET = 'facet';
  KW_WHEN = 'WHEN';
  VERB_OMITS = 'OMITS ';
  ONLY_WORD_MAX = 110;

function IsControlStep(pItem: TTraceItem): Boolean;
begin
  Result:= (pItem.Kind <> KIND_CROSSES) and (pItem.Kind <> KIND_STOPS) and MatchStr(pItem.Text.Split([' '])[0], CONTROL_VERBS);
end;

{ every condition of pInner also holds at pOuter }
function IsWithin(const pInner, pOuter: TArray<TTraceStepCond>): Boolean;
begin
  for var A in pInner do
  begin
    var Found:= False;
    for var B in pOuter do
      Found:= Found or (A.Key = B.Key);
    if not Found then
      Exit(False);
  end;
  Result:= True;
end;

type
  { the routines of one walk }
  TBranchFinder = class
  strict private
    FItems: TArray<TTraceItem>;
    FEntry: TDictionary<Integer, TTraceItem>;   { routine -> the CALLS step that entered it }
    FMain: TDictionary<Integer, Boolean>;       { routine on the way to a data step }
    FData: TDictionary<TTraceItem, Boolean>;
    procedure FindEntries;
    procedure FindMain;
    function IsMainStep(pItem: TTraceItem): Boolean;
    function SharesWithMain(pItem: TTraceItem): Boolean;
    function BranchOf(pItem: TTraceItem): TTraceItem;
  public
    constructor Create(const pItems: TArray<TTraceItem>; const pIsData: TFunc<TTraceItem, Boolean>);
    destructor Destroy; override;
    procedure Run;
  end;

constructor TBranchFinder.Create(const pItems: TArray<TTraceItem>; const pIsData: TFunc<TTraceItem, Boolean>);
begin
  inherited Create;
  FItems:= pItems;
  FEntry:= TDictionary<Integer, TTraceItem>.Create;
  FMain:= TDictionary<Integer, Boolean>.Create;
  FData:= TDictionary<TTraceItem, Boolean>.Create;
  for var I in FItems do
    if pIsData(I) then
      FData.Add(I, True);
end;

destructor TBranchFinder.Destroy;
begin
  FData.Free;
  FMain.Free;
  FEntry.Free;
  inherited Destroy;
end;

{ the walk enters a routine once; its steps follow the CALLS step that did }
procedure TBranchFinder.FindEntries;
begin
  for var K:= 0 to High(FItems) - 1 do
  begin
    var I:= FItems[K];
    if (I.CalleeId <> 0) and (FItems[K + 1].Owner = I.CalleeId) then
      FEntry.TryAdd(I.CalleeId, I);
  end;
end;

procedure TBranchFinder.FindMain;
begin
  for var D in FData.Keys do
  begin
    var Routine:= D.Owner;
    while not FMain.ContainsKey(Routine) do
    begin
      FMain.Add(Routine, True);
      var Entry: TTraceItem;
      if not FEntry.TryGetValue(Routine, Entry) then
        Break;
      Routine:= Entry.Owner;
    end;
  end;
end;

function TBranchFinder.IsMainStep(pItem: TTraceItem): Boolean;
begin
  var Entry: TTraceItem;
  Result:= FData.ContainsKey(pItem) or ((pItem.CalleeId <> 0) and FMain.ContainsKey(pItem.CalleeId) and FEntry.TryGetValue(pItem.CalleeId, Entry)
    and (Entry = pItem));
end;

function TBranchFinder.SharesWithMain(pItem: TTraceItem): Boolean;
begin
  Result:= False;
  for var I in FItems do
    if (I.Owner = pItem.Owner) and IsMainStep(I) and IsWithin(pItem.Only, I.Only) then
      Exit(True);
end;

function TBranchFinder.BranchOf(pItem: TTraceItem): TTraceItem;
begin
  Result:= nil;
  var Entry: TTraceItem;
  if FEntry.TryGetValue(pItem.Owner, Entry) and (Entry.Branch <> nil) then
    Exit(Entry.Branch);
  if IsMainStep(pItem) or (Length(pItem.Only) = 0) then
    Exit;
  if FMain.ContainsKey(pItem.Owner) and (not IsControlStep(pItem) or SharesWithMain(pItem)) then
    Exit;
  Result:= pItem;
end;

procedure TBranchFinder.Run;
begin
  if FData.Count = 0 then
    Exit;
  FindEntries;
  FindMain;
  var Last: TTraceItem:= nil;
  for var I in FItems do
  begin
    I.Branch:= BranchOf(I);
    { two calls of one branch, one after the other, are one detour }
    var Follows:= (I.Branch = I) and (Last <> nil) and (Last.Branch <> nil) and (Last.Branch.Owner = I.Owner);
    if Follows and IsWithin(I.Only, Last.Branch.Only) and IsWithin(Last.Branch.Only, I.Only) then
      I.Branch:= Last.Branch;
    Last:= I;
  end;
  { a branch of calls alone would not be drawn as a stage: its conditions say enough }
  var Moves:= TDictionary<TTraceItem, Boolean>.Create;
  try
    for var I in FItems do
      if (I.Branch <> nil) and not IsControlStep(I) then
        Moves.AddOrSetValue(I.Branch, True);
    for var I in FItems do
      if (I.Branch <> nil) and not Moves.ContainsKey(I.Branch) then
        I.Branch:= nil;
  finally
    Moves.Free;
  end;
end;

procedure FindSideBranches(const pItems: TArray<TTraceItem>; const pIsData: TFunc<TTraceItem, Boolean>);
begin
  var F:= TBranchFinder.Create(pItems, pIsData);
  try
    F.Run;
  finally
    F.Free;
  end;
end;

{ the WHEN line pLine of a step says one of the conditions of that step }
function Says(pLine: TTraceChild; const pCond: TTraceStepCond): Boolean;
begin
  Result:= (pLine.Kind = KIND_COND) and (pLine.Keyword = KW_WHEN) and (pLine.Condition = pCond.Text) and (pLine.Anchor = pCond.Anchor);
end;

{ the conditions of a step that no WHEN line of it says }
function Unsaid(pItem: TTraceItem): TArray<TTraceStepCond>;
begin
  Result:= [];
  for var O in pItem.Only do
  begin
    var Said:= False;
    for var C in pItem.Children do
      Said:= Said or Says(C, O);
    if not Said then
      Result:= Result + [O];
  end;
end;

function IsSaidBy(pItem: TTraceItem; pLine: TTraceChild): Boolean;
begin
  Result:= False;
  for var O in pItem.Only do
    Result:= Result or Says(pLine, O);
end;

function OnlyFacet(const pConds: TArray<TTraceStepCond>): TTraceChild;
begin
  var First:= pConds[0];
  var Others: TArray<string>:= [];
  for var K:= 1 to High(pConds) do
    Others:= Others + [pConds[K].Anchor];
  Result:= NewTraceFacet(FACET_ONLY, 'when ' + TraceWord(First.Text, ONLY_WORD_MAX), First.Anchor,
    if Length(Others) = 0 then '' else Format('and %d more, at %s', [Length(Others), string.Join(', ', Others)]));
end;

procedure WriteBranchMarks(pTrace: TTrace);
begin
  var Number:= 0;
  var Prev: TTraceItem:= nil;
  var PrevSaid:= 0;
  for var S in pTrace.Sections do
    for var K:= 0 to S.Items.Count - 1 do
    begin
      var I:= S.Items[K];
      Inc(Number);
      var Left:= Unsaid(I);
      if Length(Left) > 0 then
      begin
        var Same:= (Prev <> nil) and (Prev.Owner = I.Owner) and (Prev.Routine = I.Routine) and IsWithin(I.Only, Prev.Only) and IsWithin(Prev.Only, I.Only);
        if not Same then
          PrevSaid:= Number;
        I.Children.Insert(0, if Same then NewTraceFacet(FACET_ONLY, Format('when step %d runs', [PrevSaid]), I.Only[0].Anchor, 'the same condition')
          else OnlyFacet(Left));
        Prev:= I;
      end;
      if (I.Branch = nil) or ((K > 0) and (S.Items[K - 1].Branch = I.Branch)) then
        Continue;
      var Last:= K;
      while (Last + 1 < S.Items.Count) and (S.Items[Last + 1].Branch = I.Branch) do
        Inc(Last);
      I.Children.Insert(0, NewTraceFacet(FACET_ASIDE, if Last = K then Format('step %d', [Number]) else Format('steps %d to %d', [Number, Number + Last - K]), '',
        'side branch' + (if I.Branch.Routine <> '' then ', comes back to ' + I.Branch.Routine else '')));
    end;
end;

procedure BranchLines(pTrace: TTrace; out pConditional, pSide, pLeftOut: TArray<string>);
begin
  pConditional:= [];
  pSide:= [];
  pLeftOut:= [];
  var Number:= 0;
  for var S in pTrace.Sections do
    for var I in S.Items do
    begin
      Inc(Number);
      if I.Text.StartsWith(VERB_OMITS) then
        pLeftOut:= pLeftOut + [Format('%d: %s @%s, %s', [Number, I.Text, I.Anchor, I.Note])];
      for var C in I.Children do
        if (C.Kind = KIND_FACET) and (C.Head = FACET_ONLY) then
          pConditional:= pConditional + [Format('%d: only %s @%s%s', [Number, C.Text, C.Anchor, if C.Note <> '' then ', ' + C.Note else ''])]
        else if (C.Kind = KIND_FACET) and (C.Head = FACET_ASIDE) then
          pSide:= pSide + [C.Text + ', ' + C.Note]
        else if (C.Kind = KIND_COND) and IsSaidBy(I, C) then
          pConditional:= pConditional + [Format('%d: only when %s @%s', [Number, C.Condition, C.Anchor])];
    end;
end;

end.