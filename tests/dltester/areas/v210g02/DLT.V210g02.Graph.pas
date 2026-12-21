unit DLT.V210g02.Graph;

/// <summary>`graph --communities`: the Louvain community of each unit on every node of json, html, graphify, graphml and
/// cypher, and a fill colour per community with a legend in dot; without the flag no output mentions a community.</summary>
/// <remarks>The project: two groups of five units (A1..A5, B1..B5) where every unit uses the later ones of its group, and
/// one bridge (A5 uses B1). Category v210g02.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The --communities flag of the graph verb.</summary>
  [TestFixture]
  [Category('v210g02')]
  TDLV210G02Test = class
  strict private
    FFx: TT4e7Fx;
    function Graph(const pFormat: string; const pExtra: array of string): string;
  public
    /// <summary>Writes the project and indexes it.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>graphify: every node has community 0 or 1; the A units share one, the B units the other.</summary>
    [Test] procedure GraphifyNodesCarryTheCommunity;
    /// <summary>json: a nodes array gives each unit its community; html embeds it.</summary>
    [Test] procedure JsonAndHtmlCarryTheCommunity;
    /// <summary>dot: two fill colours among the units and a legend row with the two communities.</summary>
    [Test] procedure DotColoursByCommunity;
    /// <summary>graphml fills the community key of each node; cypher sets n.community.</summary>
    [Test] procedure GraphmlAndCypherCarryTheCommunity;
    /// <summary>Without the flag no format mentions a community (positive control: with it they do).</summary>
    [Test] procedure WithoutTheFlagNothingChanges;
    /// <summary>mermaid has no place for it: exit code 2; the flag is in --help.</summary>
    [Test] procedure MermaidIsRefusedAndHelpListsIt;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.T2c4.Common;

const
  GROUP_SIZE = 5;
  NO_NODE = -9;
  LAST_COMMUNITY = 1;

procedure TDLV210G02Test.Setup;
begin
  FFx:= TT4e7Fx.Create('v210g02');
  var Listed: TArray<string>;
  for var Group in ['A', 'B'] do
    for var I:= 1 to GROUP_SIZE do
    begin
      var Deps: string:= '';
      var Calls: string:= '';
      for var J:= I + 1 to GROUP_SIZE do
      begin
        Deps:= Deps + (if Deps = '' then '' else ', ') + Group + IntToStr(J);
        Calls:= Calls + '  P' + Group + IntToStr(J) + ';'#10;
      end;
      if (Group = 'A') and (I = GROUP_SIZE) then
      begin
        Deps:= 'B1';
        Calls:= '  PB1;'#10;
      end;
      var Name: string:= Group + IntToStr(I);
      FFx.Put('src\' + Name + '.pas', 'unit ' + Name + ';'#10'interface'#10 + (if Deps = '' then '' else 'uses ' + Deps + ';'#10) +
        'procedure P' + Name + ';'#10'implementation'#10'procedure P' + Name + ';'#10'begin'#10 + Calls + 'end;'#10'end.'#10);
      Listed:= Listed + ['  ' + Name + ' in ''' + Name + '.pas'''];
    end;
  FFx.Put('src\App.dpr', 'program App;'#10'uses'#10 + string.Join(','#10, Listed) + ';'#10'begin'#10'end.'#10);
  var R: TC4Res:= FFx.IndexProj(FFx.P('src\App.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV210G02Test.TearDown;
begin
  FFx.Free;
end;

{ stdout of `graph --db <db> --format pFormat` plus pExtra; exit code 0 expected }
function TDLV210G02Test.Graph(const pFormat: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['graph', '--db', FFx.Db, '--format', pFormat];
  for var Extra in pExtra do Args:= Args + [Extra];
  FFx.OutOnly:= True;
  var R: TC4Res:= FFx.Run(Args);
  FFx.OutOnly:= False;
  Assert.AreEqual(0, R.Code, string.Join(' ', Args) + ': ' + R.Out);
  Result:= R.Out;
end;

{ the community of the node pNodeId in the "nodes" array of pJson (json: id; graphify: label); NO_NODE = no such node }
function CommunityOfNode(const pJson, pNodeId: string): Integer;
begin
  Result:= NO_NODE;
  var Doc:= TJSONObject.ParseJSONValue(pJson.Substring(pJson.IndexOf('{')));
  try
    Assert.IsNotNull(Doc, 'no JSON');
    for var Item in Doc.GetValue<TJSONArray>('nodes') do
    begin
      var Node:= Item as TJSONObject;
      var Id: string:= '';
      if (not Node.TryGetValue<string>('id', Id) or (Id <> pNodeId)) and
        (not Node.TryGetValue<string>('label', Id) or not SameText(Id, pNodeId)) then Continue;
      Assert.IsTrue(Node.TryGetValue<Integer>('community', Result), 'node ' + pNodeId + ' has no community: ' + Node.ToJSON);
    end;
  finally
    Doc.Free;
  end;
end;

procedure TDLV210G02Test.GraphifyNodesCarryTheCommunity;
begin
  var Json: string:= Graph('graphify', ['--level', 'unit', '--communities']);
  var Doc:= TJSONObject.ParseJSONValue(Json) as TJSONObject;
  try
    for var Item in Doc.GetValue<TJSONArray>('nodes') do
    begin
      var Community: Integer:= NO_NODE;
      Assert.IsTrue((Item as TJSONObject).TryGetValue<Integer>('community', Community), 'a node without community: ' + Item.ToJSON);
      { the project file is no unit of the graph: -1 = none }
      if (Item as TJSONObject).GetValue<string>('source_file').EndsWith('.dpr') then Assert.AreEqual(-1, Community, 'project file')
      else Assert.IsTrue((Community >= 0) and (Community <= LAST_COMMUNITY), 'community ' + IntToStr(Community) + ': ' + Item.ToJSON);
    end;
  finally
    Doc.Free;
  end;
  var A1: Integer:= CommunityOfNode(Json, 'A1');
  for var Name in ['A2', 'A3', 'A4', 'A5'] do Assert.AreEqual(A1, CommunityOfNode(Json, Name), Name);
  var B1: Integer:= CommunityOfNode(Json, 'B1');
  for var Name in ['B2', 'B3', 'B4', 'B5'] do Assert.AreEqual(B1, CommunityOfNode(Json, Name), Name);
  Assert.AreNotEqual(A1, B1, 'the two groups are two communities');
end;

procedure TDLV210G02Test.JsonAndHtmlCarryTheCommunity;
begin
  var Json: string:= Graph('json', ['--communities']);
  Assert.AreEqual(CommunityOfNode(Json, 'A1'), CommunityOfNode(Json, 'A5'), 'A1 and A5');
  Assert.AreNotEqual(CommunityOfNode(Json, 'A1'), CommunityOfNode(Json, 'B3'), 'A1 and B3');
  Assert.Contains(Graph('html', ['--communities']), '"community":', 'html');
end;

procedure TDLV210G02Test.DotColoursByCommunity;
begin
  var Dot: string:= Graph('dot', ['--communities']);
  Assert.Contains(Dot, 'community 0', 'legend entry 0');
  Assert.Contains(Dot, 'community 1', 'legend entry 1');
  var Plain: string:= Graph('dot', []);
  Assert.IsFalse(Plain.Contains('community'), 'control: no legend without the flag');
  var Colours: Integer:= 0;
  for var Colour in ['#8dd3c7', '#ffffb3'] do
    if Dot.Contains('fillcolor="' + Colour + '"') then Inc(Colours);
  Assert.AreEqual(2, Colours, 'two community fills in ' + Dot);
end;

procedure TDLV210G02Test.GraphmlAndCypherCarryTheCommunity;
begin
  var GraphMl: string:= Graph('graphml', ['--communities']);
  Assert.Contains(GraphMl, '<data key="community">0</data>');
  Assert.Contains(GraphMl, '<data key="community">1</data>');
  Assert.Contains(Graph('cypher', ['--level', 'unit', '--communities']), 'n.community = ');
end;

procedure TDLV210G02Test.WithoutTheFlagNothingChanges;
begin
  for var Format in ['graphify', 'json', 'html', 'dot', 'cypher'] do
    Assert.IsFalse(Graph(Format, []).Contains('ommunity'), Format + ' without the flag');
  Assert.IsFalse(Graph('graphml', []).Contains('<data key="community">'), 'graphml without the flag');
  Assert.Contains(Graph('json', ['--communities']), 'ommunity', 'control: with the flag json says it');
end;

procedure TDLV210G02Test.MermaidIsRefusedAndHelpListsIt;
begin
  Assert.AreEqual(2, FFx.Run(['graph', '--db', FFx.Db, '--format', 'mermaid', '--communities']).Code, 'mermaid');
  Assert.Contains(FFx.Run(['--help']).Out, '--communities');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210G02Test);

end.
