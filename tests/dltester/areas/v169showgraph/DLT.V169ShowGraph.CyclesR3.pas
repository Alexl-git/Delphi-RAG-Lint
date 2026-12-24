unit DLT.V169ShowGraph.CyclesR3;

/// <summary>1.69.1 SHOWGRAPH-R3: `cycles --format dot` marks "fix breaks this" on exactly the edges the default
/// `cycles --plan` / `--fix` removes -- recipe R3's edges for a group R3 breaks, the planner's edge for any other
/// group -- and on the planner's edges everywhere under --no-hub-surface.</summary>
/// <remarks>Fixture: the Shop demo (tests\cyclefix\shop, a star around AppMain that R3 takes by default) indexed
/// together with a two-unit implementation-only cycle R3 does not plan (the control group). Category
/// v169showgraph.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Which edges the circular-uses picture marks, per recipe.</summary>
  [TestFixture]
  [Category('v169showgraph')]
  TDLV169CyclesR3Test = class
  strict private
    FWork: string;
    FSrc: string;
    FDb: string;
    function Marked(const pExtra: array of string): string;
  public
    /// <summary>Copies the Shop demo beside the control cycle and indexes the folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Default: the three edges into appmain, plus the planner's one edge of the control group.</summary>
    [Test] procedure DefaultMarksEveryR3Edge;
    /// <summary>--no-hub-surface: the planner's one edge per group.</summary>
    [Test] procedure NoHubSurfaceMarksThePlannersEdges;
    /// <summary>The marked edges are the chosen edges of the fix objects `--causes --format json` offers, by default
    /// and under --no-hub-surface.</summary>
    [Test]
    [TestCase('default', '')]
    [TestCase('planner', '--no-hub-surface')]
    procedure MarksAgreeWithTheFixObject(const pSwitch: string);
    /// <summary>`--plan --apply` on a copy removes exactly the marked Shop edges: no spoke uses AppMain any more.</summary>
    [Test] procedure PlanApplyRemovesTheMarkedEdges;
    /// <summary>A --library-db that names no file is refused as `--plan` refuses it (exit 2, no picture).</summary>
    [Test] procedure MissingLibraryIsRefused;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  LIB_FLAG  = '--library-db';
  LIB_NONE  = 'none';
  R3_EDGES  = 'orders->appmain reports->appmain stock->appmain';
  CTRL_EDGE = 'cycd->cycc';
  EXIT_USAGE= 2;

{ The marked edges of the picture, sorted and lower case, "a->b a->c". }
function TDLV169CyclesR3Test.Marked(const pExtra: array of string): string;
var
  Args: TArray<string>;
begin
  Args:= ['cycles', '--db', FDb, '--format', 'dot', LIB_FLAG, LIB_NONE];
  for var X in pExtra do Args:= Args + [X];
  var R:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.IsTrue(R.StdOut.Contains('subgraph cluster_ring_2 {'), 'two groups drawn: ' + R.StdOut);
  var L:= TStringList.Create;
  try
    L.Sorted:= True;
    for var M in TRegEx.Matches(R.StdOut, '"([^"]+)" -> "([^"]+)" \[label="fix breaks this"') do
      L.Add(LowerCase(M.Groups[1].Value + '->' + M.Groups[2].Value));
    Result:= string.Join(' ', L.ToStringArray);
  finally
    L.Free;
  end;
end;

procedure TDLV169CyclesR3Test.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v169-cycles-r3');
  FSrc:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(FSrc);
  for var F in TDirectory.GetFiles(TDLPaths.Repo('tests\cyclefix\shop'), '*.pas') do TDLWorkDir.CopyInto(F, FSrc);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FSrc, 'cycc.pas'), '''
      unit cycc;

      interface

      procedure RunC;

      implementation

      uses
        cycd;

      procedure RunC;
      begin
        DoD;
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FSrc, 'cycd.pas'), '''
      unit cycd;

      interface

      procedure DoD;
      procedure Helper;

      implementation

      uses
        cycc;

      procedure DoD;
      begin
      end;

      procedure Helper;
      begin
        RunC;
      end;

      end.
      ''');
  FDb:= TPath.Combine(FWork, 'shop.sqlite');
  var R:= TDLEngine.Run(['index', FSrc, '--db', FDb, LIB_FLAG, LIB_NONE, '--quiet'], FWork);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

procedure TDLV169CyclesR3Test.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV169CyclesR3Test.DefaultMarksEveryR3Edge;
begin
  var S:= Marked([]);
  Assert.IsTrue(S.EndsWith(R3_EDGES), S);
  Assert.AreEqual(CTRL_EDGE + ' ' + R3_EDGES, S, 'the control group keeps the planner''s edge');
end;

procedure TDLV169CyclesR3Test.NoHubSurfaceMarksThePlannersEdges;
begin
  Assert.AreEqual(CTRL_EDGE + ' stock->appmain', Marked(['--no-hub-surface']));
end;

procedure TDLV169CyclesR3Test.MarksAgreeWithTheFixObject(const pSwitch: string);
var
  Extra: TArray<string>;
  Args : TArray<string>;
  Edges: TJSONArray;
begin
  Extra:= nil;
  if pSwitch <> '' then Extra:= Extra + [pSwitch];
  Args:= ['cycles', '--db', FDb, '--causes', '--format', 'json', LIB_FLAG, LIB_NONE];
  Args:= Args + Extra;
  var R:= TDLEngine.Run(Args, FWork);
  var Doc:= TJSONObject.ParseJSONValue(R.StdOut);
  var L:= TStringList.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, R.Both);
    L.Sorted:= True;
    for var G in TJSONArray(Doc) do
    begin
      Assert.IsTrue(G.TryGetValue<TJSONArray>('fix.edges', Edges), G.ToJSON);
      for var E in Edges do
        if E.GetValue<Boolean>('chosen', False) then
          L.Add(LowerCase(E.GetValue<string>('from') + '->' + E.GetValue<string>('to')));
    end;
    Assert.IsTrue(L.Count > 1, 'one chosen edge per group at least: ' + R.StdOut);
    Assert.AreEqual(string.Join(' ', L.ToStringArray), Marked(Extra), 'the picture');
  finally
    L.Free;
    Doc.Free;
  end;
end;

procedure TDLV169CyclesR3Test.PlanApplyRemovesTheMarkedEdges;
const
  USES_HUB = '(?is)\buses\b[^;]*\bAppMain\b(?!\.)[^;]*;';
  SPOKES: array of string = ['Orders.pas', 'Reports.pas', 'Stock.pas'];
begin
  var Dir:= TPath.Combine(FWork, 'apply');
  TDirectory.CreateDirectory(Dir);
  for var F in TDirectory.GetFiles(FSrc, '*.pas') do TDLWorkDir.CopyInto(F, Dir);
  for var S in SPOKES do
    Assert.IsTrue(TRegEx.IsMatch(TFile.ReadAllText(TPath.Combine(Dir, S)), USES_HUB), 'before, control: ' + S);
  var Db:= TPath.Combine(FWork, 'apply.sqlite');
  TDLEngine.Run(['index', Dir, '--db', Db, LIB_FLAG, LIB_NONE, '--quiet'], FWork);
  var R:= TDLEngine.Run(['cycles', '--plan', '--apply', '--no-backup', '--db', Db, LIB_FLAG, LIB_NONE], FWork);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  for var S in SPOKES do
    Assert.IsFalse(TRegEx.IsMatch(TFile.ReadAllText(TPath.Combine(Dir, S)), USES_HUB), 'after: ' + S + ' ' + R.StdOut);
end;

procedure TDLV169CyclesR3Test.MissingLibraryIsRefused;
begin
  var Lib:= TPath.Combine(FWork, 'no-such-library.sqlite');
  var R:= TDLEngine.Run(['cycles', '--db', FDb, '--format', 'dot', LIB_FLAG, Lib], FWork);
  Assert.AreEqual(EXIT_USAGE, R.ExitCode, R.Both);
  Assert.IsTrue(R.StdErr.Contains(Lib), R.StdErr);
  Assert.IsFalse(R.StdOut.Contains('digraph'), R.StdOut);
  R:= TDLEngine.Run(['cycles', '--db', FDb, '--format', 'dot'], FWork);
  Assert.IsTrue(R.StdOut.Contains('digraph'), 'control: without the bad library the dot graph is printed: ' + R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169CyclesR3Test);

end.
