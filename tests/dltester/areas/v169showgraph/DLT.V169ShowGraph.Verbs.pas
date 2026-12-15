unit DLT.V169ShowGraph.Verbs;

/// <summary>1.69 SHOW-GRAPH: the graph-shaped verbs draw through the shared DOT writer -- butterfly and
/// reverse-calltree merge two call sites into one "x2" edge with Class.Method + unit labels, a legend and the
/// highlighted root; implementors colours by unit and highlights the target; graph labels reference counts "xN";
/// cycles --format dot draws each cycle as a ring with the interface edge (the one the fix moves) highlighted.</summary>
/// <remarks>One 4-unit fixture indexed once (in-process engine, --library-db none). Category v169showgraph.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Verb-level DOT tests.</summary>
  [TestFixture]
  [Category('v169showgraph')]
  TDLV169ShowGraphVerbsTest = class
  strict private
    FWork: string;
    FDb: string;
    function Dot(const pArgs: array of string): string;
  public
    /// <summary>Writes and indexes the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>butterfly: TCaller.Run calls Leaf from two sites -> ONE edge labelled x2.</summary>
    [Test] procedure ButterflyMergesTwoSites;
    /// <summary>butterfly: Class.Method + unit labels, the root highlighted, a legend of both units.</summary>
    [Test] procedure ButterflyLabelsColoursRoot;
    /// <summary>reverse-calltree --format dot: the same merge and labels.</summary>
    [Test] procedure ReverseCallTreeMergesAndLabels;
    /// <summary>implementors --format dot: target highlighted, implementor labelled with its unit.</summary>
    [Test] procedure ImplementorsDotUsesSharedWriter;
    /// <summary>graph --format dot: unit edges labelled with the reference count xN.</summary>
    [Test] procedure GraphDotLabelsCounts;
    /// <summary>cycles --format dot: a ring per cycle, the interface edge highlighted, the implementation edge not.</summary>
    [Test] procedure CyclesDotRingAndHighlight;
    /// <summary>butterfly --render: Graphviz lays the DOT out into a bundle (index.html with the SVG inline, graph.png)
    /// and stdout names it (BUNDLE line). Passes with a SKIP note when this machine has no Graphviz.</summary>
    [Test] procedure RenderWritesBundle;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Engine,
  DLT.DotExe,
  DLT.WorkDir;

const
  ROOT_Q = 'gbase.TWorker.Leaf';
  RUN_Q = 'gcaller.TCaller.Run';
  LIB_NONE = 'none';

function TDLV169ShowGraphVerbsTest.Dot(const pArgs: array of string): string;
var
  R: TDLRunResult;
begin
  R:= TDLEngine.Run(pArgs, FWork);
  Result:= R.StdOut;
  Assert.AreEqual(0, R.ExitCode, 'exit code; stderr: ' + R.StdErr + ' stdout: ' + R.StdOut);
end;

procedure TDLV169ShowGraphVerbsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v169-showgraph');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'gbase.pas'), '''
      unit gbase;

      interface

      type
        IThing = interface
          ['{0B6C1F55-1690-4C1E-9A55-0123456789AB}']
          procedure Go;
        end;

        TWorker = class
        public
          procedure Leaf;
        end;

      implementation

      procedure TWorker.Leaf;
      begin
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'gcaller.pas'), '''
      unit gcaller;

      interface

      uses
        gbase;

      type
        TCaller = class
        public
          procedure Run(W: TWorker);
        end;

        TThing = class(TInterfacedObject, IThing)
        public
          procedure Go;
        end;

      procedure Helper(W: TWorker);

      implementation

      procedure TCaller.Run(W: TWorker);
      begin
        W.Leaf;
        W.Leaf;
      end;

      procedure TThing.Go;
      begin
      end;

      procedure Helper(W: TWorker);
      begin
        W.Leaf;
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'cyca.pas'), '''
      unit cyca;

      interface

      uses
        cycb;

      type
        TA = class
          B: TB;
        end;

      implementation

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'cycb.pas'), '''
      unit cycb;

      interface

      type
        TB = class
        end;

      implementation

      uses
        cyca;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'cycc.pas'), '''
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
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'cycd.pas'), '''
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
  FDb:= TPath.Combine(FWork, 'g.sqlite');
  TDLEngine.Run(['index', Src, '--db', FDb, '--library-db', LIB_NONE, '--quiet'], FWork);
end;

procedure TDLV169ShowGraphVerbsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV169ShowGraphVerbsTest.ButterflyMergesTwoSites;
begin
  var S:= Dot(['butterfly', '--qname', ROOT_Q, '--depth', '2', '--format', 'dot', '--db', FDb]);
  var Edge:= '"' + RUN_Q + '" -> "' + ROOT_Q + '"';
  Assert.IsTrue(S.Contains(Edge + ' [label="x2", weight=2];'), S);
  Assert.AreEqual(S.IndexOf(Edge), S.LastIndexOf(Edge), 'one arrow only: ' + S);
  Assert.IsTrue(S.Contains('"gcaller.Helper" -> "' + ROOT_Q + '";'), 'single-site control: ' + S);
end;

procedure TDLV169ShowGraphVerbsTest.ButterflyLabelsColoursRoot;
begin
  var S:= Dot(['butterfly', '--qname', ROOT_Q, '--depth', '2', '--format', 'dot', '--db', FDb]);
  Assert.IsTrue(S.Contains('label="TWorker.Leaf\ngbase"'), S);
  Assert.IsTrue(S.Contains('label="TCaller.Run\ngcaller"'), S);
  Assert.IsTrue(S.Contains('"' + ROOT_Q + '" [label="TWorker.Leaf\ngbase", tooltip="' + ROOT_Q + '"'), S);
  Assert.IsTrue(S.Contains('color="#8b0000", penwidth=3'), 'root highlighted: ' + S);
  Assert.IsTrue(S.Contains('labelloc="b"'), 'legend at the bottom: ' + S);
end;

procedure TDLV169ShowGraphVerbsTest.ReverseCallTreeMergesAndLabels;
begin
  var S:= Dot(['reverse-calltree', '--qname', ROOT_Q, '--depth', '2', '--format', 'dot', '--db', FDb]);
  Assert.IsTrue(S.Contains('"' + RUN_Q + '" -> "' + ROOT_Q + '" [label="x2", weight=2];'), S);
  Assert.IsTrue(S.Contains('label="TCaller.Run\ngcaller"'), S);
  Assert.IsTrue(S.Contains('penwidth=3'), S);
end;

procedure TDLV169ShowGraphVerbsTest.ImplementorsDotUsesSharedWriter;
begin
  var S:= Dot(['implementors', '--target', 'IThing', '--format', 'dot', '--db', FDb]);
  Assert.IsTrue(S.Contains('shared report DOT writer'), S);
  Assert.IsTrue(S.Contains('penwidth=3'), 'target highlighted: ' + S);
  Assert.IsTrue(S.Contains('\ngcaller"'), 'implementor labelled with its unit: ' + S);
end;

procedure TDLV169ShowGraphVerbsTest.GraphDotLabelsCounts;
begin
  var S:= Dot(['graph', '--db', FDb, '--format', 'dot']);
  Assert.IsTrue(S.Contains('shared report DOT writer'), S);
  Assert.IsTrue(S.Contains('"gcaller" -> "gbase" [label="x'), S);
end;

procedure TDLV169ShowGraphVerbsTest.CyclesDotRingAndHighlight;
begin
  var S:= Dot(['cycles', '--db', FDb, '--format', 'dot']);
  Assert.IsTrue(S.Contains('subgraph cluster_ring_1 {'), S);
  { owner 2026-12-13 (Q1): ONLY the edge the fix plan breaks is red and labelled; the other cycle edges are plain }
  Assert.IsTrue(S.Contains('"cyca" -> "cycb" [label="fix breaks this", color="#d62728", penwidth=2.5, style=bold];'), S);
  Assert.IsTrue(S.Contains('"cycb" -> "cyca";'), 'unchosen edge plain, no label: ' + S);
  Assert.AreEqual<Integer>(2, Length(S.Split(['#d62728'])) - 1, 'exactly one red edge per ring (2 rings): ' + S);
  Assert.IsTrue(S.Contains('subgraph cluster_ring_2 {'), 'the implementation-only cycle is ring 2: ' + S);
  Assert.IsFalse(S.Contains('"gcaller"'), 'only cycle members are drawn: ' + S);
end;

procedure TDLV169ShowGraphVerbsTest.RenderWritesBundle;
begin
  var Dot:= DotExe;
  if Dot = '' then
  begin
    Assert.Pass('SKIP: ' + DotSkipReason);
    Exit;
  end;
  var Old:= GetEnvironmentVariable('DRAGLINT_DOT');
  SetEnvironmentVariable('DRAGLINT_DOT', PChar(Dot));
  try
    var Dir:= TPath.Combine(FWork, 'bundle');
    var R:= TDLEngine.Run(['butterfly', '--qname', ROOT_Q, '--depth', '2', '--render', Dir, '--db', FDb], FWork);
    Assert.AreEqual(0, R.ExitCode, R.Both);
    Assert.IsTrue(R.StdOut.Contains('BUNDLE ' + Dir), R.StdOut);
    var Html:= TFile.ReadAllText(TPath.Combine(Dir, 'index.html'));
    Assert.IsTrue(Html.Contains('<svg'), 'SVG inline: ' + Html);
    Assert.IsTrue(Html.Contains('TWorker.Leaf'), 'node label drawn: ' + Html);
    Assert.IsTrue(TFile.Exists(TPath.Combine(Dir, 'graph.png')), 'PNG fallback written');
  finally
    if Old = '' then SetEnvironmentVariable('DRAGLINT_DOT', nil)
    else SetEnvironmentVariable('DRAGLINT_DOT', PChar(Old));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ShowGraphVerbsTest);

end.
