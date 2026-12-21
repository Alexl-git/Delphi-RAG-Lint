unit DLT.V210graphout.Graphify;

/// <summary>`graph --format graphify`: the links it draws, the node-link format, the same bytes for the same index, both
/// levels, --name, --members, --root and --with-report; and the provenance of the edges of `graph --format json|dot`.</summary>
/// <remarks>The small project holds a certain call made twice, an ambiguous call, a call nothing declares, a recursive call,
/// a method pointer, a form event, library ancestors, overloads, a forward class and a README. GraphDecoy declares a routine
/// of the same name as one GraphUse calls, and nothing uses GraphDecoy but the program. Category v210graphout.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The graphify export of the `graph` verb.</summary>
  [TestFixture]
  [Category('v210graphout')]
  TDLV210GraphifyTest = class
  strict private
    FFx: TT4e7Fx;
    function IndexTo(const pDb: string): string;
    function Export(const pExtra: array of string; const pFile: string = 'graph.json'): string;
    function Links(const pJson: string; const pRelations: string): string;
    function Ids(const pJson: string): string;
    procedure Refused(const pArgs: array of string; const pText: string);
  public
    /// <summary>Writes the small project and indexes it.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Calls, uses, ancestors and references with their confidence, weight and first line.</summary>
    [Test] procedure ResolvedFactsMakeTheLinks;
    /// <summary>Types, routines and enum values hang under their owner; a forward class and its body are one node.</summary>
    [Test] procedure SymbolsHangUnderTheirOwner;
    /// <summary>A routine that only shares its name with a called one gets no link.</summary>
    [Test] procedure ANameMatchMakesNoLink;
    /// <summary>Unit level holds files only, with the calls between them added up.</summary>
    [Test] procedure UnitLevelHoldsFilesOnly;
    /// <summary>Both levels, a filtered file and one with members follow the format description.</summary>
    [Test] procedure EveryFileFollowsTheFormat;
    /// <summary>Control: the format check reports a dangling end, a missing field, a wrong value and a double id.</summary>
    [Test] procedure TheFormatCheckCanFail;
    /// <summary>Two runs, and a run on an index built again, write the same bytes.</summary>
    [Test] procedure SameSourcesSameBytes;
    /// <summary>--name keeps the links that touch a matching node, with both their ends.</summary>
    [Test] procedure NameKeepsTheLinksOfTheMatch;
    /// <summary>--members adds fields and properties; without it there are none.</summary>
    [Test] procedure MembersAreAsked;
    /// <summary>Paths are relative to --root, or to the version-control root; a file outside keeps its path, with a warning.</summary>
    [Test] procedure PathsAreRelativeToTheRoot;
    /// <summary>--with-report writes GRAPH_REPORT.md beside the graph.</summary>
    [Test] procedure ReportLiesBesideTheGraph;
    /// <summary>The file is ASCII and its text survives.</summary>
    [Test] procedure TextIsEscaped;
    /// <summary>A wrong level, --with-report without a file, and graphify flags on another format end with exit code 2.</summary>
    [Test] procedure WrongUsageIsRefused;
    /// <summary>TAILS23A: a call of a compiler intrinsic is neither an unresolved call nor a library call in the report's no_link counts (an unresolved call beside it still counts: positive control).</summary>
    [Test] procedure IntrinsicCallsAreNotCounted;
    /// <summary>graph --format json and dot tell a backed edge from a name match.</summary>
    [Test] procedure OtherFormatsSayWhatBacksAnEdge;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  DLT.T2c4.Common;

const
  APP = 'program App;'#10'uses'#10'  GraphBase in ''GraphBase.pas'','#10'  GraphUse in ''GraphUse.pas'','#10 +
    '  GraphDecoy in ''GraphDecoy.pas'','#10'  GraphForm in ''GraphForm.pas'' {DemoForm};'#10'begin'#10'end.'#10;
  GRAPH_BASE = 'unit GraphBase;'#10'interface'#10'type'#10'  TColour = (coRed, coBlue);'#10'  TLater = class;'#10 +
    '  TBase = class(TInterfacedObject)'#10'    FNext: TLater;'#10'    procedure Work; virtual;'#10'  end;'#10 +
    '  TLater = class'#10'    procedure Wait;'#10'  end;'#10 +
    'procedure Put(A: Integer); overload;'#10'procedure Put(const A: string); overload;'#10'procedure Solo;'#10 +
    'implementation'#10'procedure TBase.Work;'#10'begin'#10'end;'#10'procedure TLater.Wait;'#10'begin'#10'end;'#10 +
    'procedure Put(A: Integer);'#10'begin'#10'end;'#10'procedure Put(const A: string);'#10'begin'#10'end;'#10 +
    'procedure Solo;'#10'begin'#10'end;'#10'end.'#10;
  GRAPH_USE = 'unit GraphUse;'#10'interface'#10'uses System.SysUtils, GraphBase;'#10'type'#10'  TDone = procedure of object;'#10 +
    '  TChild = class(TBase)'#10'  private'#10'    FOnDone: TDone;'#10'    procedure Finish;'#10'  public'#10 +
    '    procedure Run;'#10'  end;'#10'implementation'#10'procedure TChild.Finish;'#10'begin'#10'end;'#10 +
    'procedure TChild.Run;'#10'begin'#10'  FOnDone:= Finish;'#10'  Solo;'#10'  Solo;'#10'  Put(Mystery);'#10'  Missing;'#10 +
    '  Run;'#10'  FOnDone();'#10'end;'#10'end.'#10;
  GRAPH_DECOY = 'unit GraphDecoy;'#10'interface'#10'procedure Solo;'#10'implementation'#10'procedure Solo;'#10'begin'#10'end;'#10'end.'#10;
  GRAPH_FORM = 'unit GraphForm;'#10'interface'#10'uses Vcl.Forms, Vcl.StdCtrls;'#10'type'#10'  TDemoForm = class(TForm)'#10 +
    '    Go: TButton;'#10'    Idle: TButton;'#10'    procedure GoClick(Sender: TObject);'#10'  end;'#10'implementation'#10 +
    '{$R *.dfm}'#10'procedure TDemoForm.GoClick(Sender: TObject);'#10'begin'#10'end;'#10'end.'#10;
  GRAPH_DFM = 'object DemoForm: TDemoForm'#10'  Caption = ''Demo'''#10'  object Go: TButton'#10'    Caption = ''Go'''#10 +
    '    OnClick = GoClick'#10'  end'#10'  object Idle: TButton'#10'    Caption = ''Idle'''#10'  end'#10'end'#10;
  README = '# Demo'#10#10'Start at `TBase.Work`.'#10;
  REPORT_FILE = 'GRAPH_REPORT.md';
  LAST_ASCII = 127;

{ The rules of the format description that the document breaks, one per line; '' = none. }
function Broken(pGraph: TJSONValue): string;
var
  Faults: TStringList;

  procedure Need(pItem: TJSONValue; const pFields: array of string; const pWhere: string);
  begin
    for var Field: string in pFields do
      if not (pItem.FindValue(Field) is TJSONString) then Faults.Add(pWhere + ' has no ' + Field);
  end;

  procedure Allow(pItem: TJSONValue; const pField: string; const pValues: array of string; const pWhere: string);
  begin
    if not MatchStr(pItem.GetValue<string>(pField, ''), pValues) then Faults.Add(pWhere + ' has a wrong ' + pField);
  end;

  procedure Located(pItem: TJSONValue; const pWhere: string);
  begin
    var Place: string:= pItem.GetValue<string>('source_location', 'L1');
    if not (Place.StartsWith('L') and (StrToIntDef(Place.Substring(1), 0) > 0)) then Faults.Add(pWhere + ' has a wrong source_location');
  end;

begin
  Faults:= TStringList.Create;
  var Known: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Triples: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var Flag: string in ['directed', 'multigraph'] do
      if not (pGraph.FindValue(Flag) is TJSONBool) then Faults.Add('no ' + Flag);
    if pGraph.GetValue<Integer>('graph.schema_version', 0) <> 1 then Faults.Add('schema_version is not 1');
    if not (pGraph.FindValue('hyperedges') is TJSONArray) then Faults.Add('no hyperedges');
    for var Node: TJSONValue in pGraph.GetValue<TJSONArray>('nodes') do
    begin
      var Id: string:= Node.GetValue<string>('id', '');
      Need(Node, ['id', 'label', 'file_type', 'source_file'], 'node ' + Id);
      Allow(Node, 'file_type', ['code', 'document', 'paper', 'image', 'rationale', 'concept'], 'node ' + Id);
      Located(Node, 'node ' + Id);
      if Known.ContainsKey(Id) then Faults.Add('node ' + Id + ' is there twice');
      Known.AddOrSetValue(Id, True);
    end;
    for var Link: TJSONValue in pGraph.GetValue<TJSONArray>('links') do
    begin
      var Triple: string:= Link.GetValue<string>('source', '') + '>' + Link.GetValue<string>('target', '') + ' ' + Link.GetValue<string>('relation', '');
      Need(Link, ['source', 'target', 'relation', 'confidence', 'source_file', 'dl_confidence', 'dl_qname'], 'link ' + Triple);
      Allow(Link, 'confidence', ['EXTRACTED', 'INFERRED', 'AMBIGUOUS'], 'link ' + Triple);
      Located(Link, 'link ' + Triple);
      if not (Known.ContainsKey(Link.GetValue<string>('source', '')) and Known.ContainsKey(Link.GetValue<string>('target', ''))) then
        Faults.Add('link ' + Triple + ' has an end that is no node');
      if Triples.ContainsKey(Triple) then Faults.Add('link ' + Triple + ' is there twice');
      Triples.AddOrSetValue(Triple, True);
    end;
    Result:= Faults.Text.Trim;
  finally
    Triples.Free;
    Known.Free;
    Faults.Free;
  end;
end;

function BrokenText(const pJson: string): string;
begin
  var Graph: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Result:= if Graph = nil then 'no JSON' else Broken(Graph);
  finally
    Graph.Free;
  end;
end;

procedure TDLV210GraphifyTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210graphout');
  FFx.Put('src\App.dpr', APP);
  FFx.Put('src\GraphBase.pas', GRAPH_BASE);
  FFx.Put('src\GraphUse.pas', GRAPH_USE);
  FFx.Put('src\GraphDecoy.pas', GRAPH_DECOY);
  FFx.Put('src\GraphForm.pas', GRAPH_FORM);
  FFx.Put('src\GraphForm.dfm', GRAPH_DFM);
  FFx.Put('src\README.md', README);
  IndexTo(FFx.Db);
end;

procedure TDLV210GraphifyTest.TearDown;
begin
  FFx.Free;
end;

function TDLV210GraphifyTest.IndexTo(const pDb: string): string;
begin
  var R: TC4Res:= FFx.IndexProj(FFx.P('src\App.dpr'), pDb, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
  Result:= pDb;
end;

{ The text of the file the export wrote, paths relative to src. }
function TDLV210GraphifyTest.Export(const pExtra: array of string; const pFile: string): string;
begin
  var Args: TArray<string>:= ['graph', '--db', FFx.Db, '--format', 'graphify', '--root', FFx.P('src'), '--output', FFx.P(pFile)];
  for var Extra: string in pExtra do Args:= Args + [Extra];
  var R: TC4Res:= FFx.Run(Args);
  Assert.AreEqual(0, R.Code, 'graph exit code: ' + R.Out);
  Result:= FFx.Text(pFile);
end;

{ The links of the named relations in document order: source>target confidence xweight line, one per line. }
function TDLV210GraphifyTest.Links(const pJson, pRelations: string): string;
begin
  var Lines: TArray<string>;
  var Graph: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    for var Link: TJSONValue in Graph.GetValue<TJSONArray>('links') do
      if MatchStr(Link.GetValue<string>('relation'), pRelations.Split([' '])) then
        Lines:= Lines + [Format('%s>%s %s%s x%d %s', [Link.GetValue<string>('source'), Link.GetValue<string>('target'),
          Link.GetValue<string>('confidence'), (if Link.GetValue<string>('relation') = 'references' then ' ' + Link.GetValue<string>('context') else ''),
          Link.GetValue<Integer>('weight'), Link.GetValue<string>('source_location')])];
  finally
    Graph.Free;
  end;
  Result:= string.Join(#10, Lines);
end;

{ The node ids in document order, separated by blanks. }
function TDLV210GraphifyTest.Ids(const pJson: string): string;
begin
  Result:= '';
  var Graph: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    for var Node: TJSONValue in Graph.GetValue<TJSONArray>('nodes') do Result:= Result + Node.GetValue<string>('id') + ' ';
  finally
    Graph.Free;
  end;
end;

procedure TDLV210GraphifyTest.Refused(const pArgs: array of string; const pText: string);
begin
  var Args: TArray<string>:= ['graph', '--db', FFx.Db];
  for var Arg: string in pArgs do Args:= Args + [Arg];
  var R: TC4Res:= FFx.Run(Args);
  Assert.AreEqual(2, R.Code, string.Join(' ', Args) + ': ' + R.Out);
  Assert.Contains(R.Out, pText);
end;

procedure TDLV210GraphifyTest.ResolvedFactsMakeTheLinks;
begin
  var Json: string:= Export([]);
  Assert.AreEqual('graphuse_tchild_run>graphbase_put AMBIGUOUS x1 L22'#10'graphuse_tchild_run>graphbase_solo EXTRACTED x2 L20',
    string.Join(#10, Links(Json, 'calls').Split([#10], 2)), 'calls');
  Assert.AreEqual('app>graphbase EXTRACTED x1 L3'#10'app>graphdecoy EXTRACTED x1 L5'#10'app>graphform EXTRACTED x1 L6'#10 +
    'app>graphuse EXTRACTED x1 L4'#10'graphform>vcl_forms EXTRACTED x1 L3'#10'graphform>vcl_stdctrls EXTRACTED x1 L3'#10 +
    'graphuse>graphbase EXTRACTED x1 L3'#10'graphuse>system_sysutils EXTRACTED x1 L3', Links(Json, 'imports'), 'imports');
  Assert.AreEqual('graphbase_tbase>tinterfacedobject EXTRACTED x1 L6'#10'graphform_tdemoform>tform EXTRACTED x1 L5'#10 +
    'graphuse_tchild>graphbase_tbase EXTRACTED x1 L6', Links(Json, 'inherits'), 'inherits');
  Assert.AreEqual('graphform_dfm_demoform_go>graphform_tdemoform_goclick EXTRACTED event x1 L5'#10 +
    'graphuse_tchild_run>graphuse_tchild_finish INFERRED method-pointer x1 L25'#10 +
    'readme_md_l3>graphbase INFERRED name x1 L3', Links(Json, 'references'), 'references');
  Assert.Contains(Json, '"id":"tform","label":"TForm","file_type":"code","source_file":"","external":true,"pascal_external":true');
  Assert.Contains(Json, '"no_link":{"unresolved_calls":2,"library_calls":0,"unresolved_uses":0,"unresolved_ancestors":0}');
end;

procedure TDLV210GraphifyTest.SymbolsHangUnderTheirOwner;
begin
  var Json: string:= Export([]);
  Assert.AreEqual('graphbase_tbase>graphbase_tbase_work EXTRACTED x1 L8'#10'graphbase_tlater>graphbase_tlater_wait EXTRACTED x1 L11'#10 +
    'graphform_tdemoform>graphform_tdemoform_goclick EXTRACTED x1 L8'#10'graphuse_tchild>graphuse_tchild_finish EXTRACTED x1 L9'#10 +
    'graphuse_tchild>graphuse_tchild_run EXTRACTED x1 L11', Links(Json, 'method'), 'methods');
  Assert.AreEqual('graphbase_tcolour>graphbase_tcolour_coblue EXTRACTED x1 L4'#10'graphbase_tcolour>graphbase_tcolour_cored EXTRACTED x1 L4',
    Links(Json, 'case_of'), 'enum values');
  var Contains: string:= Links(Json, 'contains');
  Assert.Contains(Contains, 'graphbase>graphbase_put EXTRACTED x1 L13'#10'graphbase>graphbase_put_2 EXTRACTED x1 L14', 'overloads are two nodes');
  Assert.Contains(Contains, 'graphbase>graphbase_tlater EXTRACTED x1 L10', 'the class, not its forward line');
  Assert.DoesNotContain(Ids(Json), 'graphbase_tlater_2');
  Assert.DoesNotContain(Ids(Json), '_idle', 'a component without a handler is no node');
end;

procedure TDLV210GraphifyTest.ANameMatchMakesNoLink;
begin
  var All: string:= Links(Export([]), 'imports inherits contains method case_of calls references');
  Assert.Contains(All, 'graphuse_tchild_run>graphbase_solo', 'control: the routine that is called');
  Assert.DoesNotContain(All, 'graphuse_tchild_run>graphdecoy_solo');
  Assert.DoesNotContain(Links(Export(['--level', 'unit']), 'imports calls references'), 'graphuse>graphdecoy');
end;

procedure TDLV210GraphifyTest.UnitLevelHoldsFilesOnly;
begin
  var Json: string:= Export(['--level', 'unit']);
  Assert.AreEqual('app graphbase graphdecoy graphform graphform_dfm graphuse readme_md system_sysutils vcl_forms vcl_stdctrls ', Ids(Json));
  Assert.AreEqual('graphuse>graphbase EXTRACTED x3 L20', Links(Json, 'calls'));
  Assert.AreEqual('graphuse>graphbase EXTRACTED x1 L6', Links(Json, 'inherits'));
  Assert.AreEqual('graphform_dfm>graphform EXTRACTED event x1 L5'#10'readme_md>graphbase INFERRED name x1 L3', Links(Json, 'references'));
  Assert.AreEqual('', Links(Json, 'contains method case_of'));
end;

procedure TDLV210GraphifyTest.EveryFileFollowsTheFormat;
begin
  Assert.AreEqual('', BrokenText(Export([])), 'symbol level');
  Assert.AreEqual('', BrokenText(Export(['--level', 'unit'])), 'unit level');
  Assert.AreEqual('', BrokenText(Export(['--members'])), 'members');
  Assert.AreEqual('', BrokenText(Export(['--name', 'GraphUse'])), 'filtered');
end;

procedure TDLV210GraphifyTest.TheFormatCheckCanFail;
const
  START = '{"directed":false,"multigraph":false,"graph":{"schema_version":1},"nodes":[';
  NODE_A = '{"id":"a","label":"A","file_type":"code","source_file":"a.pas"}';
  LINK_HEAD = '{"relation":"calls","source_file":"a.pas","dl_confidence":"certain","dl_qname":"A","source":"a",';
  FINISH = '],"hyperedges":[]}';
begin
  Assert.AreEqual('link a>b calls has an end that is no node',
    BrokenText(START + NODE_A + '],"links":[' + LINK_HEAD + '"target":"b","confidence":"EXTRACTED"}' + FINISH));
  Assert.AreEqual('link a>a calls has a wrong confidence',
    BrokenText(START + NODE_A + '],"links":[' + LINK_HEAD + '"target":"a","confidence":"CERTAIN"}' + FINISH));
  Assert.AreEqual('node a is there twice', BrokenText(START + NODE_A + ',' + NODE_A + '],"links":[' + FINISH));
  Assert.AreEqual('node a has no source_file', BrokenText(START + '{"id":"a","label":"A","file_type":"code"}],"links":[' + FINISH));
end;

procedure TDLV210GraphifyTest.SameSourcesSameBytes;
begin
  var First: string:= Export([]);
  Assert.IsTrue(First = Export([], 'again.json'), 'the second run differs');
  { Other row ids: one unit is indexed again after an edit and its undoing, so its rows are the last of their tables. }
  var Stamp: TDateTime:= TFile.GetLastWriteTimeUtc(FFx.P('src\GraphBase.pas'));
  FFx.Put('src\GraphBase.pas', GRAPH_BASE.Replace('procedure Solo;', 'procedure Other; begin end; procedure Solo;'));
  IndexTo(FFx.Db);
  Assert.IsFalse(First = Export([], 'edited.json'), 'control: an edit shows');
  FFx.Put('src\GraphBase.pas', GRAPH_BASE);
  TFile.SetLastWriteTimeUtc(FFx.P('src\GraphBase.pas'), Stamp);
  IndexTo(FFx.Db);
  Assert.AreEqual(First, Export([], 'rows.json'), 'the row ids show');
  var Other: string:= FFx.P('second\' + ExtractFileName(FFx.Db));
  ForceDirectories(ExtractFilePath(Other));
  IndexTo(Other);
  var R: TC4Res:= FFx.Run(['graph', '--db', Other, '--format', 'graphify', '--root', FFx.P('src'), '--output', FFx.P('built.json')]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(First, FFx.Text('built.json'), 'an index built again differs');
end;

procedure TDLV210GraphifyTest.NameKeepsTheLinksOfTheMatch;
begin
  var Json: string:= Export(['--name', 'graphdecoy']);
  Assert.AreEqual('app graphdecoy graphdecoy_solo ', Ids(Json));
  Assert.AreEqual('app>graphdecoy EXTRACTED x1 L5'#10'graphdecoy>graphdecoy_solo EXTRACTED x1 L3', Links(Json, 'imports contains'));
  Assert.Contains(Json, '"filter":"graphdecoy"');
end;

procedure TDLV210GraphifyTest.MembersAreAsked;
begin
  Assert.DoesNotContain(Ids(Export([])), 'graphbase_tbase_fnext');
  Assert.Contains(Links(Export(['--members']), 'contains'), 'graphbase_tbase>graphbase_tbase_fnext EXTRACTED x1 L7');
end;

procedure TDLV210GraphifyTest.PathsAreRelativeToTheRoot;
begin
  Assert.Contains(Export(['--root', FFx.Work]), '"id":"src_graphbase","label":"GraphBase","file_type":"code","source_file":"src/GraphBase.pas"');
  ForceDirectories(FFx.P('.hg'));
  var R: TC4Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'graphify', '--output', FFx.P('default.json')]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(FFx.Text('default.json'), '"source_file":"src/GraphBase.pas"', 'the version-control root');
  Assert.DoesNotContain(R.Out, 'WARNING');
  R:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'graphify', '--root', FFx.P('elsewhere'), '--output', FFx.P('outside.json')]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'WARNING: 7 file(s) lie outside the root');
  Assert.Contains(FFx.Text('outside.json'), '"source_file":"' + FFx.P('src\GraphBase.pas').Replace('\', '/') + '"');
end;

procedure TDLV210GraphifyTest.ReportLiesBesideTheGraph;
begin
  ForceDirectories(FFx.P('plain'));
  ForceDirectories(FFx.P('out'));
  Export([], 'plain\graph.json');
  Assert.IsFalse(TFile.Exists(FFx.P('plain\' + REPORT_FILE)), 'control: no report unless asked');
  Export(['--with-report'], 'out\graph.json');
  var Text: string:= FFx.Text('out\' + REPORT_FILE);
  Assert.StartsWith('# Graph report', Text);
  Assert.Contains(Text, '`graph.json`');
  Assert.Contains(Text, 'god nodes:');
end;

procedure TDLV210GraphifyTest.TextIsEscaped;
begin
  TFile.WriteAllText(FFx.P('src\README.md'), '# Caf'#$E9' "x" \ <b>'#10, TEncoding.UTF8);
  IndexTo(FFx.Db);
  var Json: string:= Export([]);
  for var Value: Byte in TFile.ReadAllBytes(FFx.P('graph.json')) do
    if Value >= LAST_ASCII then Assert.Fail('a byte above ASCII');
  Assert.Contains(Json, '"label":"Caf\u00e9 \"x\" \\ <b>"');
  Assert.AreEqual('', BrokenText(Json));
end;

procedure TDLV210GraphifyTest.IntrinsicCallsAreNotCounted;
begin
  FFx.Put('intr\App2.dpr', 'program App2;'#10'uses'#10'  GraphIntr in ''GraphIntr.pas'';'#10'begin'#10'end.'#10);
  FFx.Put('intr\GraphIntr.pas', 'unit GraphIntr;'#10'interface'#10'procedure Fill;'#10'implementation'#10'procedure Fill;'#10 +
    'var'#10'  A: array of Integer;'#10'  N: Integer;'#10'begin'#10'  SetLength(A, 1);'#10'  Inc(N);'#10'  Missing;'#10'end;'#10'end.'#10);
  var Db: string:= FFx.P('intr.sqlite');
  var R: TC4Res:= FFx.IndexProj(FFx.P('intr\App2.dpr'), Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
  R:= FFx.Run(['graph', '--db', Db, '--format', 'graphify', '--root', FFx.P('intr'), '--output', FFx.P('intr.json')]);
  Assert.AreEqual(0, R.Code, 'graph exit code: ' + R.Out);
  Assert.Contains(FFx.Text('intr.json'), '"no_link":{"unresolved_calls":1,"library_calls":0,', 'only Missing is unresolved; SetLength and Inc are no link and no library call');
end;

procedure TDLV210GraphifyTest.WrongUsageIsRefused;
begin
  Refused(['--format', 'graphify', '--level', 'class'], '--level takes unit or symbol');
  Refused(['--format', 'graphify', '--with-report'], 'needs --output');
  Refused(['--format', 'json', '--level', 'unit'], 'need --format graphify');
  Refused(['--format', 'json', '--with-report'], 'need --format graphify');
  Refused(['--format', 'gexf'], 'dot|mermaid|json|html|graphml|graphify');
end;

procedure TDLV210GraphifyTest.OtherFormatsSayWhatBacksAnEdge;
begin
  var R: TC4Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'json']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, '{"from":"GraphUse","to":"GraphBase","weight":4,"provenance":"EXTRACTED","confidence":1.00}');
  Assert.Contains(R.Out, '{"from":"GraphUse","to":"GraphDecoy","weight":2,"provenance":"INFERRED","confidence":0.25}');
  Assert.Contains(R.Out, '{"from":"GraphForm","to":"GraphForm","weight":1,"provenance":"EXTRACTED","confidence":1.00}', 'a form event');
  R:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'dot']);
  Assert.Contains(R.Out, '"GraphUse" -> "GraphBase" [label="x4", weight=4];');
  Assert.Contains(R.Out, '"GraphUse" -> "GraphDecoy" [label="x2 inferred 0.25", weight=2, style=dashed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210GraphifyTest);

end.
