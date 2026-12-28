unit DRagLint.CLI.GraphInteractive;

{ drag-lint 2.1 -- `graph --format html --interactive [--node-limit N] [--community <id>] [--name <part of a path>]` (G10): reads the own units,
  their links and their communities from the model Project Explorer loads (the library left out, as `explorer`, `report`
  and `communities` do) and writes the page of DRagLint.Graph.InteractiveHtml. DoGraph hands over in one line. }

interface

uses
  DRagLint.CLI.Common;

/// <summary>graph --interactive: one self-contained HTML page of the project's own units, coloured by community, with a
/// search box, a side panel per unit (file, uses, used by) and zoom / pan.</summary>
/// <param name="AArgs">--db; --output (else stdout); --name &lt;substring&gt; of the path below the project folder or of the
/// unit name keeps the matching units and the units they link to; --community &lt;id&gt; keeps the members of one community (and
/// --name only filters them); --node-limit N (default 400): above it the page shows one
/// node per community and says so.</param>
/// <param name="AFormat">The --format DoGraph resolved; only html is accepted.</param>
/// <returns>0 when written; 2 on a usage error, a missing, stale or empty index, or communities still above the limit.</returns>
/// <remarks>Read-only. Same index and arguments, same bytes: nothing depends on the clock or on a random start.</remarks>
function WriteInteractiveGraph(const AArgs: TArgs; const AFormat: string): Integer;

implementation

uses
  System.SysUtils, System.Generics.Collections, DRagLint.Core.OutputEncoding,
  DRagLint.Explorer.Types, DRagLint.Explorer.Store, DRagLint.Graph.Community, DRagLint.Graph.InteractiveHtml,  // dl:ok uses-global-census@2f05 -- REVIEWED 2026-12-21 G10: the level names, the default limit and EXPLORER_NONE belong to the units that own the page and the model; nothing to move
  DRagLint.CLI.Communities;

const
  EXIT_OK = 0;
  EXIT_USAGE = 2;
  { key of a community pair: from * PAIR_BASE + to (ids are far below it) }
  PAIR_BASE = Int64(1) shl 32;
  { --community not given }
  ALL_COMMUNITIES = -1;
  { --community that is no number }
  NO_NUMBER = -2;
  BYTES_PER_KB = 1024;
  { edge kinds of a symbol detail: a class to its method, a call }
  EDGE_MEMBER = 0;
  EDGE_CALL = 1;

{ the usage error of the flags, '' when they are fine; ALimit = the node limit, ACommunity = --community (ALL_COMMUNITIES = none) }
function UsageFault(const AArgs: TArgs; const AFormat: string; out ALimit, ACommunity, ABudgetKb: Integer): string;
begin
  ABudgetKb:= if AArgs.GraphSymbolBudget = '' then INTERACTIVE_DEFAULT_SYMBOL_BUDGET_KB else StrToIntDef(AArgs.GraphSymbolBudget, NO_NUMBER);
  ALimit:= if AArgs.GraphNodeLimit = '' then INTERACTIVE_DEFAULT_NODE_LIMIT else StrToIntDef(AArgs.GraphNodeLimit, 0);
  ACommunity:= if AArgs.GraphCommunityScope = '' then ALL_COMMUNITIES else StrToIntDef(AArgs.GraphCommunityScope, NO_NUMBER);
  Result:= if not AArgs.GraphInteractive then '--community and --symbol-budget need --interactive; --node-limit needs it too, or --format dot'
    else if AFormat <> 'html' then '--interactive needs --format html'
    else if ALimit < 1 then '--node-limit takes a positive number (got "' + AArgs.GraphNodeLimit + '")'
    else if ABudgetKb < 0 then '--symbol-budget takes a size in KB, 0 or more (got "' + AArgs.GraphSymbolBudget + '")'
    else if ACommunity < ALL_COMMUNITIES then '--community takes a community id, 0 or more (got "' + AArgs.GraphCommunityScope + '")'
    else if (AArgs.GraphLevel <> '') or (AArgs.RootForm <> '') or AArgs.GraphMembers or AArgs.GraphReport or (AArgs.GraphDocs <> '') then
      '--interactive takes --name, --community, --node-limit, --symbol-budget and --output only (not --level, --root, --members, --with-report, --with-docs)'
    else '';
end;

{ the units in scope: all own units but the project file; --community keeps its members, --name the matches and (without
  --community) the units they link to. AMatched = the units the flags name themselves. }
function UnitsInScope(const AModel: TExplorerModel; const AFilter: string; ACommunity: Integer;
  ACommunityOf: TDictionary<string, Integer>; out AMatched: TArray<Boolean>): TArray<Boolean>;
begin
  SetLength(Result, Length(AModel.Units));
  SetLength(AMatched, Length(AModel.Units));
  var Needle: string:= AFilter.ToLowerInvariant;
  for var U:= 0 to High(AModel.Units) do
  begin
    var Community: Integer;
    if not ACommunityOf.TryGetValue(AModel.Units[U].Name.ToLowerInvariant, Community) then Community:= -1;
    var InCommunity: Boolean:= (ACommunity = ALL_COMMUNITIES) or (Community = ACommunity);
    var NameMatches: Boolean:= (Needle = '') or AModel.Units[U].RelPath.ToLowerInvariant.Contains(Needle) or
      AModel.Units[U].Name.ToLowerInvariant.Contains(Needle);
    AMatched[U]:= (U <> AModel.Facts.ProgramUnit) and InCommunity and NameMatches;
    Result[U]:= AMatched[U];
  end;
  if (Needle = '') or (ACommunity <> ALL_COMMUNITIES) then Exit;
  for var Link: TExplorerLink in AModel.Links do
    if (Link.FromUnit <> AModel.Facts.ProgramUnit) and (Link.ToUnit <> AModel.Facts.ProgramUnit) and
      (AMatched[Link.FromUnit] or AMatched[Link.ToUnit]) then
    begin
      Result[Link.FromUnit]:= True;
      Result[Link.ToUnit]:= True;
    end;
end;

{ the unit-level graph of the scope; ACommunityOf = lower-case unit name -> community }
function UnitGraph(const AModel: TExplorerModel; const AFilter: string; ACommunity: Integer; ACommunityOf: TDictionary<string, Integer>;
  const AResult: TCommunityResult): TInteractiveGraph;
begin
  Result:= Default(TInteractiveGraph);
  Result.Project:= AModel.Project;
  Result.Level:= INTERACTIVE_LEVEL_UNIT;
  var Matched: TArray<Boolean>;
  var Keep: TArray<Boolean>:= UnitsInScope(AModel, AFilter, ACommunity, ACommunityOf, Matched);
  var NodeOf: TArray<Integer>;
  SetLength(NodeOf, Length(AModel.Units));
  var Sizes: TDictionary<Integer, Integer>:= TDictionary<Integer, Integer>.Create;
  try
    for var U:= 0 to High(AModel.Units) do
    begin
      NodeOf[U]:= EXPLORER_NONE;
      if not Keep[U] then Continue;
      NodeOf[U]:= Length(Result.Nodes);
      var Node:= Default(TInteractiveNode);
      Node.Id:= AModel.Units[U].Name;
      Node.Path:= if AModel.Units[U].Path <> '' then AModel.Units[U].Path else AModel.Units[U].RelPath;
      if not ACommunityOf.TryGetValue(Node.Id.ToLowerInvariant, Node.Community) then Node.Community:= -1;
      Node.Members:= 1;
      Result.Nodes:= Result.Nodes + [Node];
      if Node.Community >= 0 then
      begin
        var Size: Integer;
        if not Sizes.TryGetValue(Node.Community, Size) then Size:= 0;
        Sizes.AddOrSetValue(Node.Community, Size + 1);
      end;
    end;
    for var Link: TExplorerLink in AModel.Links do
      if (NodeOf[Link.FromUnit] <> EXPLORER_NONE) and (NodeOf[Link.ToUnit] <> EXPLORER_NONE) and
        (Matched[Link.FromUnit] or Matched[Link.ToUnit]) then
      begin
        var Edge:= Default(TInteractiveEdge);
        Edge.FromNode:= NodeOf[Link.FromUnit];
        Edge.ToNode:= NodeOf[Link.ToUnit];
        Edge.Calls:= Link.Calls;
        Result.Edges:= Result.Edges + [Edge];
      end;
    for var C: TCommunity in AResult.Communities do
    begin
      var Size: Integer;
      if not Sizes.TryGetValue(C.Id, Size) then Continue;
      var Shown:= Default(TInteractiveCommunity);
      Shown.Id:= C.Id;
      Shown.Caption:= C.Caption;
      Shown.Size:= Size;
      Result.Communities:= Result.Communities + [Shown];
    end;
  finally
    Sizes.Free;
  end;
  Result.UnitCount:= Length(Result.Nodes);
  Result.LinkCount:= Length(Result.Edges);
end;

{ the same scope with one node per community (and one for the units in none); links summed per pair }
function CommunityGraph(const AUnits: TInteractiveGraph): TInteractiveGraph;
begin
  Result:= AUnits;
  Result.Level:= INTERACTIVE_LEVEL_COMMUNITY;
  Result.Nodes:= nil;
  Result.Edges:= nil;
  var NodeOf: TDictionary<Integer, Integer>:= TDictionary<Integer, Integer>.Create;
  var Pairs: TDictionary<Int64, Integer>:= TDictionary<Int64, Integer>.Create;
  try
    for var Shown: TInteractiveCommunity in AUnits.Communities do
    begin
      var Node:= Default(TInteractiveNode);
      Node.Id:= IntToStr(Shown.Id) + ': ' + Shown.Caption;
      Node.Community:= Shown.Id;
      Node.Members:= Shown.Size;
      NodeOf.Add(Shown.Id, Length(Result.Nodes));
      Result.Nodes:= Result.Nodes + [Node];
    end;
    var Loose: Integer:= 0;
    for var U: TInteractiveNode in AUnits.Nodes do
      if U.Community < 0 then Inc(Loose);
    if Loose > 0 then
    begin
      var Node:= Default(TInteractiveNode);
      Node.Id:= 'no community';
      Node.Community:= -1;
      Node.Members:= Loose;
      NodeOf.Add(-1, Length(Result.Nodes));
      Result.Nodes:= Result.Nodes + [Node];
    end;
    for var E: TInteractiveEdge in AUnits.Edges do
    begin
      var A: Integer:= NodeOf[AUnits.Nodes[E.FromNode].Community];
      var B: Integer:= NodeOf[AUnits.Nodes[E.ToNode].Community];
      if A = B then Continue;
      var Key: Int64:= A * PAIR_BASE + B;
      var Calls: Integer;
      if not Pairs.TryGetValue(Key, Calls) then Calls:= 0;
      Pairs.AddOrSetValue(Key, Calls + E.Calls);
    end;
    var Keys: TArray<Int64>:= Pairs.Keys.ToArray;
    TArray.Sort<Int64>(Keys);
    for var Key: Int64 in Keys do
    begin
      var Edge:= Default(TInteractiveEdge);
      Edge.FromNode:= Integer(Key div PAIR_BASE);
      Edge.ToNode:= Integer(Key mod PAIR_BASE);
      Edge.Calls:= Pairs[Key];
      Result.Edges:= Result.Edges + [Edge];
    end;
  finally
    Pairs.Free;
    NodeOf.Free;
  end;
end;

{ whether the result has a community with id AId }
function HasCommunity(const AResult: TCommunityResult; AId: Integer): Boolean;
begin
  Result:= False;
  for var C: TCommunity in AResult.Communities do
    if C.Id = AId then Exit(True);
end;

{ 'Class.Name' or 'Name' of routine ACode below its unit }
function SymbolName(const AModel: TExplorerModel; ACode: Integer): string;
begin
  var Code: TExplorerCode:= AModel.Code[ACode];
  Result:= if Code.ClassIndex = EXPLORER_NONE then Code.Name else AModel.Units[Code.UnitIndex].Classes[Code.ClassIndex].Name + '.' + Code.Name;
end;

{ a cross-unit end of a call: routine ACode, named 'Unit.Symbol', with the page node of its unit (-1 = not on the page) }
function CrossRef(const AModel: TExplorerModel; ACode: Integer; const ANodeOf: TArray<Integer>): TInteractiveRef;
begin
  Result.Node:= ANodeOf[AModel.Code[ACode].UnitIndex];
  Result.Name:= AModel.Units[AModel.Code[ACode].UnitIndex].Name + '.' + SymbolName(AModel, ACode);
end;

{ the symbols of unit AUnit as a graph: its classes (one disc each), then its routines; member and call edges inside it }
function UnitSymbols(const AModel: TExplorerModel; AUnit: Integer; const ACodeOf, ACallers: TArray<TArray<Integer>>;
  const ANodeOf: TArray<Integer>): TInteractiveGraph;
begin
  Result:= Default(TInteractiveGraph);
  Result.Level:= INTERACTIVE_LEVEL_UNIT;
  var Classes: TArray<TExplorerClass>:= AModel.Units[AUnit].Classes;
  for var K:= 0 to High(Classes) do
  begin
    var Node:= Default(TInteractiveNode);
    Node.Id:= Classes[K].Name;
    Node.Kind:= Classes[K].Kind;
    Node.Line:= Classes[K].Line;
    Node.Community:= K;
    Result.Nodes:= Result.Nodes + [Node];
    var Shown:= Default(TInteractiveCommunity);
    Shown.Id:= K;
    Shown.Caption:= Classes[K].Name;
    Result.Communities:= Result.Communities + [Shown];
  end;
  var SymbolOf: TDictionary<Integer, Integer>:= TDictionary<Integer, Integer>.Create;
  try
    for var C: Integer in ACodeOf[AUnit] do  // dl:ok index-possibly-out-of-range@82e9 -- REVIEWED 2026-12-21 G12: AUnit is a model unit index from AddSymbolDetails' UnitOf map and ACodeOf has one entry per model unit
    begin
      var Code: TExplorerCode:= AModel.Code[C];
      var Node:= Default(TInteractiveNode);
      Node.Id:= SymbolName(AModel, C);
      Node.Kind:= if Code.ClassIndex = EXPLORER_NONE then 'routine' else 'method';
      Node.Line:= Code.Line;
      Node.Community:= if Code.ClassIndex = EXPLORER_NONE then -1 else Code.ClassIndex;
      for var Target: Integer in Code.Calls do
        if AModel.Code[Target].UnitIndex <> AUnit then Node.CallsOut:= Node.CallsOut + [CrossRef(AModel, Target, ANodeOf)];
      for var Caller: Integer in ACallers[C] do
        if AModel.Code[Caller].UnitIndex <> AUnit then Node.CallsIn:= Node.CallsIn + [CrossRef(AModel, Caller, ANodeOf)];
      SymbolOf.Add(C, Length(Result.Nodes));
      if Code.ClassIndex <> EXPLORER_NONE then
      begin
        var Member:= Default(TInteractiveEdge);
        Member.FromNode:= Code.ClassIndex;
        Member.ToNode:= Length(Result.Nodes);
        Member.Calls:= EDGE_MEMBER;
        Result.Edges:= Result.Edges + [Member];
      end;
      Result.Nodes:= Result.Nodes + [Node];
    end;
    for var C: Integer in ACodeOf[AUnit] do
      for var Target: Integer in AModel.Code[C].Calls do
      begin
        var ToNode: Integer;
        if not SymbolOf.TryGetValue(Target, ToNode) then Continue;
        var Call:= Default(TInteractiveEdge);
        Call.FromNode:= SymbolOf[C];
        Call.ToNode:= ToNode;
        Call.Calls:= EDGE_CALL;
        Result.Edges:= Result.Edges + [Call];
      end;
  finally
    SymbolOf.Free;
  end;
end;

{ G12: the symbol detail of every unit node, in node order, as long as the details together stay within ABudget bytes; a
  detail that does not fit is left out (the later, smaller ones still go in) and the page and stderr say how many }
procedure AddSymbolDetails(const AModel: TExplorerModel; var AGraph: TInteractiveGraph; ABudget: Int64);
begin
  var CodeOf, Callers: TArray<TArray<Integer>>;
  SetLength(CodeOf, Length(AModel.Units));
  SetLength(Callers, Length(AModel.Code));
  for var C:= 0 to High(AModel.Code) do
  begin
    CodeOf[AModel.Code[C].UnitIndex]:= CodeOf[AModel.Code[C].UnitIndex] + [C];
    for var Target: Integer in AModel.Code[C].Calls do Callers[Target]:= Callers[Target] + [C];
  end;
  var NodeOf: TArray<Integer>;
  SetLength(NodeOf, Length(AModel.Units));
  var UnitOf: TArray<Integer>;
  SetLength(UnitOf, Length(AGraph.Nodes));
  var ByName: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var I:= 0 to High(AGraph.Nodes) do ByName.AddOrSetValue(AGraph.Nodes[I].Id.ToLowerInvariant, I);
    for var I:= 0 to High(UnitOf) do UnitOf[I]:= EXPLORER_NONE;
    for var U:= 0 to High(AModel.Units) do
    begin
      if (U = AModel.Facts.ProgramUnit) or not ByName.TryGetValue(AModel.Units[U].Name.ToLowerInvariant, NodeOf[U]) then NodeOf[U]:= -1
      else if UnitOf[NodeOf[U]] = EXPLORER_NONE then UnitOf[NodeOf[U]]:= U;
    end;
  finally
    ByName.Free;
  end;
  SetLength(AGraph.Details, Length(AGraph.Nodes));
  SetLength(AGraph.DetailSymbols, Length(AGraph.Nodes));
  var Used: Int64:= 0;
  var LeftOut: Integer:= 0;
  for var I:= 0 to High(AGraph.Nodes) do
  begin
    if UnitOf[I] = EXPLORER_NONE then Continue;
    var Sub: TInteractiveGraph:= UnitSymbols(AModel, UnitOf[I], CodeOf, Callers, NodeOf);
    var Json: string:= InteractiveDetailJson(AGraph.Nodes[I].Id, Sub);
    if Used + Length(Json) > ABudget then
    begin
      Inc(LeftOut);
      Continue;
    end;
    Used:= Used + Length(Json);
    AGraph.Details[I]:= Json;
    AGraph.DetailSymbols[I]:= Length(Sub.Nodes);
  end;
  if LeftOut = 0 then Exit;
  AGraph.DetailNotice:= Format('%d of %d units have no symbol detail: it did not fit in the symbol budget of %d KB. Raise ' +
    '--symbol-budget or scope the page with --community <id> or --name <part of a path>.',
    [LeftOut, Length(AGraph.Nodes), ABudget div BYTES_PER_KB]);
  Writeln(ErrOutput, 'NOTE: graph --interactive: ', AGraph.DetailNotice);
end;

function WriteInteractiveGraph(const AArgs: TArgs; const AFormat: string): Integer;
begin
  var Limit, Community, BudgetKb: Integer;
  var Fault: string:= UsageFault(AArgs, AFormat, Limit, Community, BudgetKb);
  if Fault <> '' then
  begin
    Writeln(ErrOutput, 'ERROR: graph ', Fault);
    Exit(EXIT_USAGE);
  end;
  var IsCurrent: Boolean;
  OpenReadOnlyStore(AArgs.DbPath, IsCurrent);
  if not IsCurrent then
  begin
    StaleDbRefusesRun(AArgs, 'graph', AArgs.DbPath);
    Exit(EXIT_USAGE);
  end;
  var Model: TExplorerModel;
  try
    Model:= LoadExplorerModel(AArgs.DbPath);
  except
    on E: EExplorer do
    begin
      Writeln(ErrOutput, 'ERROR: graph --interactive: ', E.Message);
      Exit(EXIT_USAGE);
    end;
  end;
  var Found: TCommunityResult:= ModelUnitCommunities(Model);
  if (Community <> ALL_COMMUNITIES) and not HasCommunity(Found, Community) then
  begin
    Writeln(ErrOutput, 'ERROR: graph --community ', Community, ': no such community (see drag-lint communities --db <db>)');
    Exit(EXIT_USAGE);
  end;
  var CommunityOf: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var Graph: TInteractiveGraph;
  try
    for var C: TCommunity in Found.Communities do
      for var Member: string in C.Members do
        CommunityOf.AddOrSetValue(Member.ToLowerInvariant, C.Id);
    Graph:= UnitGraph(Model, AArgs.Name, Community, CommunityOf, Found);
  finally
    CommunityOf.Free;
  end;
  if Graph.UnitCount > Limit then
  begin
    Graph:= CommunityGraph(Graph);
    if Length(Graph.Nodes) > Limit then
    begin
      Writeln(ErrOutput, Format('ERROR: graph --interactive: %d units in %d communities are too large for the node limit %d; ' +
        'scope the page with --community <id> or --name <part of a path>, or raise --node-limit', [Graph.UnitCount, Length(Graph.Communities), Limit]));
      Exit(EXIT_USAGE);
    end;
    Graph.Notice:= Format('%d units are above the node limit %d: each node is one of the %d communities. Scope the page with ' +
      '--community <id> (the panel of a community gives the command) or --name <part of a path>, or raise --node-limit.',
      [Graph.UnitCount, Limit, Length(Graph.Communities)]);
    Writeln(ErrOutput, 'NOTE: graph --interactive: ', Graph.Notice);
  end;
  Graph.DbPath:= AArgs.DbPath;
  LayoutInteractiveGraph(Graph);
  if (Graph.Level = INTERACTIVE_LEVEL_UNIT) and (BudgetKb > 0) then AddSymbolDetails(Model, Graph, Int64(BudgetKb) * BYTES_PER_KB);
  var Html: string:= InteractiveGraphHtml(Graph);
  Writeln(ErrOutput, Format('graph --interactive: %d units, %d links, %d communities, %s level, %d nodes, %d bytes',
    [Graph.UnitCount, Graph.LinkCount, Length(Graph.Communities), Graph.Level, Length(Graph.Nodes), Length(Html)]));
  if AArgs.Output = '' then WriteStdoutDocument(Html)
  else
  begin
    WriteOutputFile(AArgs.Output, Html);
    Writeln('Wrote ', AArgs.Output);
  end;
  Result:= EXIT_OK;
end;

end.
