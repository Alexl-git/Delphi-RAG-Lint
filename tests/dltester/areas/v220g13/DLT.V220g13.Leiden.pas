unit DLT.V220g13.Leiden;

/// <summary>Communities, part 2: the Leiden refinement and the stability score of DRagLint.Graph.Community, white-box on
/// the pure unit and through `drag-lint communities --algorithm ... --stability`.</summary>
/// <remarks>The bridge graph: 15 nodes, every link weight 2, found by a search over bridge-shaped graphs. Louvain puts
/// nodes 1, 2, 4 and 8 in one group although its only links inside are 1-8 and 2-4 (node 6 of another group joins the two
/// pairs): a disconnected community, the defect the Leiden method removes. The verb tests write the same graph as 15
/// units U00..U14 where Ui uses Uj for every link i-j with i &lt; j (weight 2 = one uses entry). Category v220g13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>Leiden and stability on the pure unit.</summary>
  [TestFixture]
  [Category('v220g13')]
  TDLV220g13UnitTest = class
  public
    /// <summary>Louvain yields one disconnected community on the bridge graph (positive control); Leiden yields none.</summary>
    [Test] procedure LeidenSplitsTheDisconnectedCommunity;
    /// <summary>Leiden numbers the same groups whatever order the caller lists the nodes and links in.</summary>
    [Test] procedure LeidenIgnoresTheInputOrder;
    /// <summary>Two dense groups joined by one link: Leiden and Louvain agree, and every community is fully stable.</summary>
    [Test] procedure CleanGroupsAreStable;
    /// <summary>The algorithm names are read case-blind; an unknown name is refused.</summary>
    [Test] procedure AlgorithmNames;
  end;

  /// <summary>The communities verb with --algorithm and --stability.</summary>
  [TestFixture]
  [Category('v220g13')]
  TDLV220g13VerbTest = class
  strict private
    FFx: TT4e7Fx;
    procedure WriteBridge(const pFolder: string; pReversed: Boolean);
    procedure IndexTo(const pFolder, pDb: string);
    function Run(const pDb: string; const pExtra: array of string): string;
  public
    /// <summary>Writes the bridge project and indexes it.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>--stability reports 1 disconnected community for Louvain and 0 for Leiden.</summary>
    [Test] procedure LeidenHasNoDisconnectedCommunity;
    /// <summary>Without the new flags the output is the 2.1 output: no algorithm, no quality fields, same bytes as
    /// --algorithm louvain.</summary>
    [Test] procedure DefaultIsUnchanged;
    /// <summary>Leiden with --stability: two runs and a reversed insert order give the same bytes.</summary>
    [Test] procedure LeidenSameBytesAnyInsertOrder;
    /// <summary>The text names the algorithm, the quality line and a stability per community.</summary>
    [Test] procedure TextShowsQuality;
    /// <summary>An unknown algorithm is a usage error.</summary>
    [Test] procedure WrongAlgorithmIsRefused;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.T2c4.Common,
  DRagLint.Graph.Community;

const
  BRIDGE_NODES = 15;
  LINK_WEIGHT = 2;
  { the links of the bridge graph, as pairs i, j with i < j }
  BRIDGE_LINKS: array[0..79] of Integer = (
    0, 3, 0, 5, 0, 6, 0, 7, 0, 9, 0, 10, 0, 11, 0, 12, 0, 13, 0, 14,
    1, 6, 1, 8, 2, 4, 2, 6, 3, 7, 3, 10, 3, 11, 3, 12, 3, 14, 5, 6,
    5, 10, 5, 11, 5, 12, 5, 13, 5, 14, 6, 9, 6, 10, 6, 11, 6, 12, 6, 13,
    6, 14, 7, 10, 7, 12, 7, 13, 9, 11, 9, 14, 10, 12, 10, 13, 11, 13, 13, 14);
  GROUP_SIZE = 5;
  MODULARITY_SLACK = 0.001;   { Leiden may not lose more modularity than rounding }
  FULLY_STABLE = 1.0;
  TOLERANCE = 0.0001;

function BridgeGraph: TCommunityGraph;
begin
  Result:= Default(TCommunityGraph);
  SetLength(Result.Next, BRIDGE_NODES);
  SetLength(Result.Loops, BRIDGE_NODES);
  var Sums: TArray<TDictionary<Integer, Int64>>;
  SetLength(Sums, BRIDGE_NODES);
  try
    for var V:= 0 to BRIDGE_NODES - 1 do
      Sums[V]:= TDictionary<Integer, Int64>.Create;
    var I:= 0;
    while I < Length(BRIDGE_LINKS) do
    begin
      Sums[BRIDGE_LINKS[I]].Add(BRIDGE_LINKS[I + 1], LINK_WEIGHT);
      Sums[BRIDGE_LINKS[I + 1]].Add(BRIDGE_LINKS[I], LINK_WEIGHT);
      Inc(I, 2);
    end;
    for var V:= 0 to BRIDGE_NODES - 1 do
      Result.Next[V]:= SortedCommunityNeighbours(Sums[V]);
  finally
    for var S in Sums do
      S.Free;
  end;
end;

function GroupText(const pGroup: TArray<Integer>): string;
begin
  var Sb:= TStringBuilder.Create;
  try
    for var G in pGroup do
      Sb.Append(G).Append(' ');
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ ---- TDLV220g13UnitTest }

procedure TDLV220g13UnitTest.LeidenSplitsTheDisconnectedCommunity;
begin
  var Graph:= BridgeGraph;
  var Count: Integer;
  var Louvain:= LouvainCommunities(Graph, Count);
  Assert.AreEqual(1, DisconnectedCommunities(Graph, Louvain), 'control: Louvain splits nothing: ' + GroupText(Louvain));
  var Leiden:= LeidenCommunities(Graph, Count);
  Assert.AreEqual(0, DisconnectedCommunities(Graph, Leiden), 'Leiden left a disconnected community: ' + GroupText(Leiden));
  Assert.AreEqual(BRIDGE_NODES, Integer(Length(Leiden)));
  for var G in Leiden do
    Assert.IsTrue((G >= 0) and (G < Count), 'group out of range: ' + GroupText(Leiden));
  Assert.IsTrue(CommunityModularity(Graph, Leiden) >= CommunityModularity(Graph, Louvain) - MODULARITY_SLACK,
    Format('Leiden modularity %.4f below Louvain %.4f', [CommunityModularity(Graph, Leiden),
    CommunityModularity(Graph, Louvain)], TFormatSettings.Invariant));
end;

procedure TDLV220g13UnitTest.LeidenIgnoresTheInputOrder;
begin
  { the bridge graph as FindCommunities input, listed backwards }
  var Nodes: TArray<TCommunityNode>;
  SetLength(Nodes, BRIDGE_NODES);
  for var V:= 0 to BRIDGE_NODES - 1 do
  begin
    Nodes[BRIDGE_NODES - 1 - V].Key:= Format('U%.2d.pas', [V]);
    Nodes[BRIDGE_NODES - 1 - V].Name:= Format('U%.2d', [V]);
    Nodes[BRIDGE_NODES - 1 - V].UnitName:= Nodes[BRIDGE_NODES - 1 - V].Name;
    Nodes[BRIDGE_NODES - 1 - V].Folder:= '.';
  end;
  var Backward, Forward: TArray<TCommunityEdge>;
  var I:= Length(BRIDGE_LINKS) - 2;
  while I >= 0 do
  begin
    var E:= Default(TCommunityEdge);
    E.FromNode:= BRIDGE_NODES - 1 - BRIDGE_LINKS[I];
    E.ToNode:= BRIDGE_NODES - 1 - BRIDGE_LINKS[I + 1];
    E.Weight:= LINK_WEIGHT;
    Backward:= Backward + [E];
    Dec(I, 2);
  end;
  var A:= CommunitiesToJson(FindCommunities(Nodes, Backward, COMMUNITY_LEVEL_UNIT, COMMUNITY_RESOLUTION_ONE, False,
    caLeiden, True), 0);
  { the same graph in input order }
  var Ordered: TArray<TCommunityNode>;
  for var V:= BRIDGE_NODES - 1 downto 0 do
    Ordered:= Ordered + [Nodes[V]];
  I:= 0;
  while I < Length(BRIDGE_LINKS) do
  begin
    var E:= Default(TCommunityEdge);
    E.FromNode:= BRIDGE_LINKS[I];
    E.ToNode:= BRIDGE_LINKS[I + 1];
    E.Weight:= LINK_WEIGHT;
    Forward:= Forward + [E];
    Inc(I, 2);
  end;
  var B:= CommunitiesToJson(FindCommunities(Ordered, Forward, COMMUNITY_LEVEL_UNIT, COMMUNITY_RESOLUTION_ONE, False,
    caLeiden, True), 0);
  Assert.AreEqual(A, B);
  Assert.Contains(A, '"algorithm":"leiden"');
  Assert.Contains(A, '"disconnected":0');
end;

procedure TDLV220g13UnitTest.CleanGroupsAreStable;
begin
  { two cliques of five, one link between them }
  var Nodes: TArray<TCommunityNode>;
  var Edges: TArray<TCommunityEdge>;
  for var V:= 0 to GROUP_SIZE + GROUP_SIZE - 1 do
  begin
    var N:= Default(TCommunityNode);
    N.Key:= Format('N%.2d', [V]);
    N.Name:= N.Key;
    N.UnitName:= N.Key;
    N.Folder:= '.';
    Nodes:= Nodes + [N];
  end;
  for var Base in [0, GROUP_SIZE] do
    for var I:= Base to Base + GROUP_SIZE - 1 do
      for var J:= I + 1 to Base + GROUP_SIZE - 1 do
      begin
        var E:= Default(TCommunityEdge);
        E.FromNode:= I;
        E.ToNode:= J;
        E.Weight:= LINK_WEIGHT;
        Edges:= Edges + [E];
      end;
  var Bridge:= Default(TCommunityEdge);
  Bridge.FromNode:= GROUP_SIZE - 1;
  Bridge.ToNode:= GROUP_SIZE;
  Bridge.Weight:= LINK_WEIGHT;
  Edges:= Edges + [Bridge];
  var Leiden:= FindCommunities(Nodes, Edges, COMMUNITY_LEVEL_UNIT, COMMUNITY_RESOLUTION_ONE, False, caLeiden, True);
  var Louvain:= FindCommunities(Nodes, Edges, COMMUNITY_LEVEL_UNIT, COMMUNITY_RESOLUTION_ONE, False, caLouvain, True);
  Assert.AreEqual(2, Integer(Length(Leiden.Communities)));
  var A:= CommunitiesToJsonArray(Louvain, 0, 0);
  var B:= CommunitiesToJsonArray(Leiden, 0, 0);
  try
    Assert.AreEqual(A.ToJSON, B.ToJSON);
  finally
    B.Free;
    A.Free;
  end;
  for var C in Leiden.Communities do
    Assert.AreEqual(FULLY_STABLE, C.Stability, TOLERANCE, 'community ' + C.Caption);
  Assert.AreEqual(FULLY_STABLE, Leiden.Stability, TOLERANCE);
  Assert.AreEqual(4, Integer(Length(Leiden.StabilityResolutions)), 'four resolution steps');
  Assert.AreEqual(COMMUNITY_STABILITY_STEPS[0], Leiden.StabilityResolutions[0], 'resolution 1.0 x the first step');
  Assert.AreEqual(COMMUNITY_STABILITY_STEPS[High(COMMUNITY_STABILITY_STEPS)], Leiden.StabilityResolutions[High(Leiden.StabilityResolutions)],
    'resolution 1.0 x the last step');
end;

procedure TDLV220g13UnitTest.AlgorithmNames;
begin
  var A: TCommunityAlgorithm;
  Assert.IsTrue(TryCommunityAlgorithm('Leiden', A));
  Assert.AreEqual(Ord(caLeiden), Ord(A));
  Assert.IsTrue(TryCommunityAlgorithm('louvain', A));
  Assert.AreEqual(Ord(caLouvain), Ord(A));
  Assert.IsFalse(TryCommunityAlgorithm('infomap', A));
end;

{ ---- TDLV220g13VerbTest }

procedure TDLV220g13VerbTest.WriteBridge(const pFolder: string; pReversed: Boolean);
begin
  var Deps: TArray<TArray<string>>;
  SetLength(Deps, BRIDGE_NODES);
  var I:= 0;
  while I < Length(BRIDGE_LINKS) do
  begin
    Deps[BRIDGE_LINKS[I]]:= Deps[BRIDGE_LINKS[I]] + [Format('U%.2d', [BRIDGE_LINKS[I + 1]])];
    Inc(I, 2);
  end;
  var Listed: TArray<string>;
  for var K:= 0 to BRIDGE_NODES - 1 do
  begin
    var V:= if pReversed then BRIDGE_NODES - 1 - K else K;
    var Name:= Format('U%.2d', [V]);
    var UsesLine:= if Deps[V] = nil then '' else 'uses ' + string.Join(', ', Deps[V]) + ';'#10;
    FFx.Put(pFolder + '\' + Name + '.pas', 'unit ' + Name + ';'#10'interface'#10 + UsesLine + 'implementation'#10'end.'#10);
    Listed:= Listed + ['  ' + Name + ' in ''' + Name + '.pas'''];
  end;
  FFx.Put(pFolder + '\App.dpr', 'program App;'#10'uses'#10 + string.Join(','#10, Listed) + ';'#10'begin'#10'end.'#10);
end;

procedure TDLV220g13VerbTest.IndexTo(const pFolder, pDb: string);
begin
  Assert.IsTrue(ForceDirectories(ExtractFilePath(pDb)), 'cannot create ' + ExtractFilePath(pDb));
  var R: TC4Res:= FFx.IndexProj(FFx.P(pFolder + '\App.dpr'), pDb, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV220g13VerbTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v220g13');
  WriteBridge('src', False);
  IndexTo('src', FFx.Db);
end;

procedure TDLV220g13VerbTest.TearDown;
begin
  FFx.Free;
end;

{ stdout of `communities --db pDb` plus pExtra; exit 0 expected }
function TDLV220g13VerbTest.Run(const pDb: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['communities', '--db', pDb];
  for var Extra in pExtra do
    Args:= Args + [Extra];
  FFx.OutOnly:= True;
  var R: TC4Res:= FFx.Run(Args);
  FFx.OutOnly:= False;
  Assert.AreEqual(0, R.Code, string.Join(' ', Args) + ': ' + R.Out);
  Result:= R.Out;
end;

procedure TDLV220g13VerbTest.LeidenHasNoDisconnectedCommunity;
begin
  var Louvain:= Run(FFx.Db, ['--json', '--algorithm', 'louvain', '--stability']);
  Assert.Contains(Louvain, '"disconnected":1', 'control: Louvain keeps the disconnected group');
  var Leiden:= Run(FFx.Db, ['--json', '--algorithm', 'leiden', '--stability']);
  Assert.Contains(Leiden, '"algorithm":"leiden"');
  Assert.Contains(Leiden, '"disconnected":0');
  Assert.Contains(Leiden, '"stability_resolutions":["0.75","0.9","1.1","1.25"]');
  Assert.Contains(Leiden, '"modularity":');
end;

procedure TDLV220g13VerbTest.DefaultIsUnchanged;
begin
  var Plain:= Run(FFx.Db, ['--json']);
  Assert.AreEqual(Plain, Run(FFx.Db, ['--json', '--algorithm', 'louvain']));
  Assert.DoesNotContain(Plain, '"algorithm"');
  Assert.DoesNotContain(Plain, 'stability');
  Assert.DoesNotContain(Plain, 'modularity');
  var Text:= Run(FFx.Db, []);
  Assert.AreEqual(Text, Run(FFx.Db, ['--algorithm', 'louvain']));
  Assert.DoesNotContain(Text, 'quality:');
end;

procedure TDLV220g13VerbTest.LeidenSameBytesAnyInsertOrder;
begin
  var First:= Run(FFx.Db, ['--json', '--algorithm', 'leiden', '--stability']);
  Assert.AreEqual(First, Run(FFx.Db, ['--json', '--algorithm', 'leiden', '--stability']), 'a second run differs');
  WriteBridge('reversed', True);
  var Other:= FFx.P('reversed\db\other.sqlite');
  IndexTo('reversed', Other);
  Assert.AreEqual(First, Run(Other, ['--json', '--algorithm', 'leiden', '--stability']), 'another insert order differs');
  { control: the order of the files did reach the index }
  FFx.OutOnly:= True;
  var Mine:= FFx.Run(['sql', '--db', FFx.Db, '--query', 'SELECT id FROM files WHERE path LIKE ''%U00.pas''']).Out;
  var Theirs:= FFx.Run(['sql', '--db', Other, '--query', 'SELECT id FROM files WHERE path LIKE ''%U00.pas''']).Out;
  FFx.OutOnly:= False;
  Assert.AreNotEqual(Mine, Theirs, 'control: the file ids are the same, the order did not change anything');
end;

procedure TDLV220g13VerbTest.TextShowsQuality;
begin
  var Text:= Run(FFx.Db, ['--algorithm', 'leiden', '--stability']);
  Assert.Contains(Text, 'algorithm leiden');
  Assert.Contains(Text, 'quality: modularity ');
  Assert.Contains(Text, '0 disconnected');
  Assert.Contains(Text, 'across resolutions 0.75, 0.9, 1.1, 1.25');
  Assert.Contains(Text, '  stability ');
end;

procedure TDLV220g13VerbTest.WrongAlgorithmIsRefused;
begin
  var R: TC4Res:= FFx.Run(['communities', '--db', FFx.Db, '--algorithm', 'infomap']);
  Assert.AreEqual(2, R.Code, R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220g13UnitTest);
  TDUnitX.RegisterTestFixture(TDLV220g13VerbTest);

end.
