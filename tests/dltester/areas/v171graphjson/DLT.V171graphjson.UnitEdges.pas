unit DLT.V171graphjson.UnitEdges;

/// <summary>The unit edges of `graph --format json`: their weights, order and --name filter, the dotted names of its text nodes, and the time both take on an index
/// with many symbols and many references.</summary>
/// <remarks>Up to 1.70 the edge query compared every symbol with every reference, so a 760-file index never finished. The
/// weights are checked against that definition of an edge, run through the `sql` verb on a small index. Category v171graphjson.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>Unit edges of the `graph` verb.</summary>
  [TestFixture]
  [Category('v171graphjson')]
  TDLV171GraphUnitEdgesTest = class
  strict private
    FFx: TT4e7Fx;
    procedure IndexSmall;
    function Edges(const pExtra: array of string): string;
    function DefinedEdges(const pFilter: string): string;
    procedure PutManyDecl(pCount: Integer);
    procedure WriteGraphInTime;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A name declared twice in a unit, or written in another case, counts each reference once.</summary>
    [Test] procedure WeightCountsEachReferenceOnce;
    /// <summary>--name keeps the edges that start or end at a matching unit and drops the others.</summary>
    [Test] procedure NameFilterKeepsBothDirections;
    /// <summary>2000 routines and 40000 calls (80 million pairs): the document is written within the time limit.</summary>
    [Test] procedure ManySymbolsAndReferencesFinish;
    /// <summary>A dotted name in a README links to the one unit whose qualified names end in it: a method, a routine, a dotted
    /// unit by its full name or its tail; a name two units declare and an unknown name link nothing.</summary>
    [Test] procedure DottedNamesLinkToTheirUnit;
    /// <summary>A README with 20000 dotted names beside 20000 routines: the document is written within the time limit.</summary>
    [Test] procedure ManyDottedNamesFinish;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.T2c4.Common;

const
  ROUTINES = 2000;
  CALLS = 40000;
  CALLS_PER_ROUTINE = 400;
  DOC_ROUTINES = 20000;
  DOC_NAMES = 20000;
  { The fixed queries take about a second; the old ones took 30 and more. }
  LIMIT_MS = 15000;
  { An edge by definition: the distinct references of f1 whose name a drawable symbol of f2 declares. }
  EDGE_DEFINITION = 'SELECT f1.path, f2.path, COUNT(DISTINCT r.id) AS weight FROM refs r JOIN files f1 ON r.file_id = f1.id ' +
    'JOIN symbols s ON LOWER(s.name) = LOWER(r.name_text) JOIN files f2 ON s.file_id = f2.id WHERE f1.id <> f2.id AND s.kind IN ' +
    '(''class'', ''interface'', ''record'', ''method'', ''procedure'', ''function'', ''constructor'', ''destructor'', ''enum'', ''unit'') ' +
    '%s GROUP BY f1.id, f2.id ORDER BY weight DESC, f1.id, f2.id';

  UNIT_A = 'unit EdgeA;'#10'interface'#10'type'#10 +
    '  TOne = class'#10'    procedure Work;'#10'  end;'#10'  TTwo = class'#10'    procedure Work;'#10'  end;'#10 +
    'procedure Solo;'#10'implementation'#10 +
    'procedure TOne.Work;'#10'begin'#10'end;'#10'procedure TTwo.Work;'#10'begin'#10'end;'#10 +
    'procedure Solo;'#10'begin'#10'end;'#10'end.'#10;
  UNIT_B = 'unit EdgeB;'#10'interface'#10'procedure RunB;'#10'implementation'#10'uses EdgeA;'#10 +
    'procedure RunB;'#10'var'#10'  One: TOne;'#10'begin'#10'  One.Work;'#10'  One.WORK;'#10'  one.work;'#10'  SOLO;'#10'end;'#10'end.'#10;
  UNIT_C = 'unit EdgeC;'#10'interface'#10'implementation'#10'uses EdgeB;'#10 +
    'procedure RunC;'#10'begin'#10'  RunB;'#10'end;'#10'end.'#10;

procedure TDLV171GraphUnitEdgesTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v171graphjson');
  FFx.OutOnly:= True;
end;

procedure TDLV171GraphUnitEdgesTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLV171GraphUnitEdgesTest.IndexSmall;
begin
  FFx.Put('src\EdgeA.pas', UNIT_A);
  FFx.Put('src\EdgeB.pas', UNIT_B);
  FFx.Put('src\EdgeC.pas', UNIT_C);
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src'), '--db', FFx.Db]).Code, 'index of the small fixture');
end;

{ The edges of the graph document, in document order: from>to=weight, separated by blanks. }
function TDLV171GraphUnitEdgesTest.Edges(const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['graph', '--db', FFx.Db, '--format', 'json'];
  for var Extra: string in pExtra do
    Args:= Args + [Extra];
  var R: TC4Res:= FFx.Run(Args);
  Assert.AreEqual(0, R.Code, 'graph exit code: ' + R.Out);
  Assert.IsNotNull(R.J, 'graph printed no JSON: ' + R.Out);
  Result:= '';
  for var Edge: TJSONValue in R.J.GetValue<TJSONArray>('edges') do
    Result:= Result + Edge.GetValue<string>('from') + '>' + Edge.GetValue<string>('to') + '=' + Edge.GetValue<string>('weight') + ' ';
end;

{ The same text from EDGE_DEFINITION; pFilter is an extra AND condition or ''. }
function TDLV171GraphUnitEdgesTest.DefinedEdges(const pFilter: string): string;
begin
  var R: TC4Res:= FFx.Run(['sql', '--query', Format(EDGE_DEFINITION, [pFilter]), '--db', FFx.Db, '--json']);
  Assert.IsNotNull(R.J, 'sql printed no JSON: ' + R.Out);
  Result:= '';
  for var Row: TJSONValue in R.J.GetValue<TJSONArray>('rows') do
  begin
    var Cells: TJSONArray:= Row as TJSONArray;
    Result:= Result + TPath.GetFileNameWithoutExtension(Cells[0].Value) + '>' + TPath.GetFileNameWithoutExtension(Cells[1].Value) +
      '=' + Cells[2].Value + ' ';
  end;
end;

procedure TDLV171GraphUnitEdgesTest.WeightCountsEachReferenceOnce;
begin
  IndexSmall;
  var Got: string:= Edges([]);
  Assert.AreEqual(DefinedEdges(''), Got, 'edges differ from their definition');
  Assert.Contains(Got, 'EdgeB>EdgeA=');
  Assert.Contains(Got, 'EdgeC>EdgeB=');
  { The fixture does hold the double declaration: without DISTINCT the weight would be larger. }
  var Raw: TC4Res:= FFx.Run(['sql', '--query', 'SELECT COUNT(*) FROM symbols WHERE LOWER(name) = ''work'' AND kind IN (''method'', ''procedure'')',
    '--db', FFx.Db, '--json']);
  Assert.IsTrue(Raw.J.GetValue<Integer>('rows[0][0]') > 1, 'the fixture has no name declared twice: ' + Raw.Out);
end;

procedure TDLV171GraphUnitEdgesTest.NameFilterKeepsBothDirections;
begin
  IndexSmall;
  var OnlyC: string:= Edges(['--name', 'EdgeC']);
  Assert.AreEqual(DefinedEdges('AND (f1.path LIKE ''%EdgeC%'' OR f2.path LIKE ''%EdgeC%'')'), OnlyC, 'filtered edges differ from their definition');
  Assert.Contains(OnlyC, 'EdgeC>EdgeB=');
  Assert.DoesNotContain(OnlyC, 'EdgeB>EdgeA=');
  Assert.Contains(Edges(['--name', 'EdgeB']), 'EdgeC>EdgeB=', 'an edge that ends at the named unit');
end;

{ src\ManyDecl.pas with pCount empty routines. }
procedure TDLV171GraphUnitEdgesTest.PutManyDecl(pCount: Integer);
begin
  var Decl: TStringBuilder:= TStringBuilder.Create;
  var Body: TStringBuilder:= TStringBuilder.Create;
  try
    for var i: Integer:= 0 to pCount - 1 do
    begin
      Decl.AppendFormat('procedure Routine%d;'#10, [i]);
      Body.AppendFormat('procedure Routine%d;'#10'begin'#10'end;'#10, [i]);
    end;
    FFx.Put('src\ManyDecl.pas', 'unit ManyDecl;'#10'interface'#10 + Decl.ToString + 'implementation'#10 + Body.ToString + 'end.'#10);
  finally
    Body.Free;
    Decl.Free;
  end;
end;

{ graph --format json into graph.json; fails when it still runs after LIMIT_MS. }
procedure TDLV171GraphUnitEdgesTest.WriteGraphInTime;
begin
  var Graph: TT4e7Bg:= TT4e7Bg.Create(TDLPaths.EngineExe, ['graph', '--db', FFx.Db, '--format', 'json', '--output', FFx.P('graph.json')],
    FFx.Work, FFx.P('graph.out'));
  try
    Assert.IsTrue(Graph.WaitFor(LIMIT_MS), Format('graph still runs after %d ms', [LIMIT_MS]));
    Assert.AreEqual(0, Graph.ExitCode, 'graph exit code');
  finally
    Graph.Free;
  end;
end;

procedure TDLV171GraphUnitEdgesTest.ManySymbolsAndReferencesFinish;
begin
  PutManyDecl(ROUTINES);
  var Body: TStringBuilder:= TStringBuilder.Create;
  try
    for var i: Integer:= 0 to CALLS - 1 do
    begin
      if i mod CALLS_PER_ROUTINE = 0 then
        Body.AppendFormat('%sprocedure Caller%d;'#10'begin'#10, [(if i = 0 then '' else 'end;'#10), i]);
      Body.AppendFormat('  Routine%d;'#10, [i mod ROUTINES]);
    end;
    FFx.Put('src\ManyCalls.pas', 'unit ManyCalls;'#10'interface'#10'implementation'#10'uses ManyDecl;'#10 + Body.ToString + 'end;'#10'end.'#10);
  finally
    Body.Free;
  end;
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src'), '--db', FFx.Db]).Code, 'index of the large fixture');
  WriteGraphInTime;
  Assert.Contains(FFx.Text('graph.json'), Format('{"from":"ManyCalls","to":"ManyDecl","weight":%d,', [CALLS]),
    'every call is counted');
end;

procedure TDLV171GraphUnitEdgesTest.DottedNamesLinkToTheirUnit;
begin
  FFx.Put('src\EdgeA.pas', UNIT_A);
  FFx.Put('src\EdgeB.pas', UNIT_B);
  FFx.Put('src\Outer.Inner.Deep.pas', 'unit Outer.Inner.Deep;'#10'interface'#10'type'#10'  TThree = class'#10'    procedure Work;'#10 +
    '  end;'#10'implementation'#10'procedure TThree.Work;'#10'begin'#10'end;'#10'end.'#10);
  FFx.Put('src\Other.Twin.pas', 'unit Other.Twin;'#10'interface'#10'implementation'#10'end.'#10);
  FFx.Put('src\More.Twin.pas', 'unit More.Twin;'#10'interface'#10'implementation'#10'end.'#10);
  FFx.Put('src\Dots.dpr', 'program Dots;'#10'uses'#10'  EdgeA in ''EdgeA.pas'','#10'  EdgeB in ''EdgeB.pas'','#10 +
    '  Outer.Inner.Deep in ''Outer.Inner.Deep.pas'','#10'  Other.Twin in ''Other.Twin.pas'','#10 +
    '  More.Twin in ''More.Twin.pas'';'#10'begin'#10'end.'#10);
  FFx.Put('src\README.md', '# Names'#10#10'`tone.work` `EdgeB.RunB` `Outer.Inner.Deep` `Inner.Deep` `Deep.TThree.Work` `Twin.Nothing` `X.Other.Twin` `Other.Twin`'#10);
  Assert.AreEqual(0, FFx.IndexProj(FFx.P('src\Dots.dpr'), FFx.Db, ['--library-db', 'none']).Code, 'index of the dotted fixture');
  var R: TC4Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'json']);
  Assert.IsNotNull(R.J, 'graph printed no JSON: ' + R.Out);
  var Got: string:= '';
  for var Edge: TJSONValue in R.J.GetValue<TJSONArray>('text_edges') do
    Got:= Got + Edge.GetValue<string>('name') + '>' + Edge.GetValue<string>('to') + ' ';
  Assert.AreEqual('tone.work>EdgeA EdgeB.RunB>EdgeB Outer.Inner.Deep>Outer.Inner.Deep Inner.Deep>Outer.Inner.Deep ' +
    'Deep.TThree.Work>Outer.Inner.Deep Other.Twin>Other.Twin ', Got);
end;

procedure TDLV171GraphUnitEdgesTest.ManyDottedNamesFinish;
begin
  PutManyDecl(DOC_ROUTINES);
  FFx.Put('src\Docs.dpr', 'program Docs;'#10'uses'#10'  ManyDecl in ''ManyDecl.pas'';'#10'begin'#10'end.'#10);
  var Doc: TStringBuilder:= TStringBuilder.Create;
  try
    Doc.Append('# Routines'#10#10);
    for var i: Integer:= 0 to DOC_NAMES - 1 do
      Doc.AppendFormat('`ManyDecl.Routine%d`'#10#10, [i]);
    FFx.Put('src\README.md', Doc.ToString);
  finally
    Doc.Free;
  end;
  Assert.AreEqual(0, FFx.IndexProj(FFx.P('src\Docs.dpr'), FFx.Db, ['--library-db', 'none']).Code, 'index of the README fixture');
  WriteGraphInTime;
  Assert.Contains(FFx.Text('graph.json'), Format('"to":"ManyDecl","name":"ManyDecl.Routine%d"', [DOC_NAMES - 1]), 'the last name is linked');
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV171GraphUnitEdgesTest);

end.
