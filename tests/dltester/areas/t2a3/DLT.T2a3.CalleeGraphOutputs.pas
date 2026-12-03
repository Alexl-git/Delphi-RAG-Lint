unit DLT.T2a3.CalleeGraphOutputs;

/// <summary>Graph output of the callee direction says what the code does (root to callee, never the reverse),
/// `callgraph --format` is not silently ignored, and the docs say find-callees is per call SITE.</summary>
/// <remarks>Twin of tests\autotest\run_callee_graph_outputs.ps1 (11 checks -> 11 tests, same expectations;
/// Gitea drag-lint#14, #16, #9). The doc checks read --help (in-process), README.md and docs\AI-USAGE.md of the repo.
/// Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_callee_graph_outputs.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3CalleeGraphOutputsTest = class
  strict private
    FWork: string;
    FIndexCode: Integer;
    FDot: string;
    FMm: string;
    FCallersDot: string;
    FCgDotCode: Integer;
    FCgDot: string;
    FCgJsonCode: Integer;
    FCgJson: string;
    FDefCode: Integer;
    FDefault: string;
    FTextCode: Integer;
    FText: string;
    FFindCallees: string;
  public
    /// <summary>Indexes the fixture project and runs every verb call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>seed: the index exits 0.</summary>
    [Test] procedure SeedIndexExitsZero;
    /// <summary>1: callees dot draws Drive to StepA and never the reverse (#14).</summary>
    [Test] procedure CalleesDotOrientation;
    /// <summary>2: callees mermaid draws Drive to StepB and never the reverse (#14).</summary>
    [Test] procedure CalleesMermaidOrientation;
    /// <summary>3: CONTROL: callers dot keeps caller to callee.</summary>
    [Test] procedure CallersDotKeepsOrientation;
    /// <summary>4: callgraph --format dot exits 2 and names reverse-calltree (#16).</summary>
    [Test] procedure CallgraphDotRefused;
    /// <summary>5: callgraph --format json prints JSON naming the root (#16).</summary>
    [Test] procedure CallgraphJsonPrintsJson;
    /// <summary>6: CONTROL: callgraph default and --format text print the same tree.</summary>
    [Test] procedure CallgraphDefaultEqualsText;
    /// <summary>7: CONTROL: find-callees lists both callees.</summary>
    [Test] procedure FindCalleesListsBoth;
    /// <summary>8: --help says find-callees is per call SITE and names callgraph --depth 1 (#9).</summary>
    [Test] procedure HelpSaysPerCallSite;
    /// <summary>9: README find-callees row says per call site and names callgraph.</summary>
    [Test] procedure ReadmeSaysPerCallSite;
    /// <summary>10: AI-USAGE find-callees row says per call SITE and names callgraph.</summary>
    [Test] procedure AiUsageSaysPerCallSite;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.T2a3.Util,
  DLT.WorkDir;

const
  ROOT_Q = 'UG.TRoot.Drive';

procedure TDLT2a3CalleeGraphOutputsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a3-calleegraph');
  var Dir: string:= TPath.Combine(FWork, 'p');
  TT2a3.Put(TPath.Combine(Dir, 'Graph.dpr'), ['program Graph;', '', 'uses', '  UG in ''UG.pas'';', '', 'begin', 'end.']);
  TT2a3.Put(TPath.Combine(Dir, 'UG.pas'), ['unit UG;', '', 'interface', '', 'type', '  TRoot = class', '  public',
    '    procedure Drive;', '    procedure StepA;', '    procedure StepB;', '  end;', '', 'implementation', '',
    'procedure TRoot.Drive;', 'begin', '  StepA;', '  StepB;', 'end;', '', 'procedure TRoot.StepA;', 'begin', 'end;', '',
    'procedure TRoot.StepB;', 'begin', 'end;', '', 'end.']);
  var Db: string:= TPath.Combine(FWork, 'g.sqlite');
  var C: Integer;
  TT2a3.Verb(['index', '--project', TPath.Combine(Dir, 'Graph.dpr'), '--db', Db], FWork, FIndexCode);
  FDot:= TT2a3.Verb(['reverse-calltree', '--qname', ROOT_Q, '--direction', 'callees', '--format', 'dot', '--db', Db], FWork, C);
  FMm:= TT2a3.Verb(['reverse-calltree', '--qname', ROOT_Q, '--direction', 'callees', '--format', 'mermaid', '--db', Db], FWork, C);
  FCallersDot:= TT2a3.Verb(['reverse-calltree', '--qname', 'UG.TRoot.StepA', '--direction', 'callers', '--format', 'dot',
    '--db', Db], FWork, C);
  FCgDot:= TT2a3.Both(['callgraph', '--qname', ROOT_Q, '--direction', 'callees', '--format', 'dot', '--db', Db], FWork, FCgDotCode);
  FCgJson:= TT2a3.Verb(['callgraph', '--qname', ROOT_Q, '--direction', 'callees', '--format', 'json', '--db', Db], FWork, FCgJsonCode);
  FDefault:= TT2a3.Verb(['callgraph', '--qname', ROOT_Q, '--direction', 'callees', '--db', Db], FWork, FDefCode);
  FText:= TT2a3.Verb(['callgraph', '--qname', ROOT_Q, '--direction', 'callees', '--format', 'text', '--db', Db], FWork, FTextCode);
  FFindCallees:= TT2a3.Verb(['find-callees', '--qname', ROOT_Q, '--db', Db], FWork, C);
end;

procedure TDLT2a3CalleeGraphOutputsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3CalleeGraphOutputsTest.SeedIndexExitsZero;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit');
end;

procedure TDLT2a3CalleeGraphOutputsTest.CalleesDotOrientation;
begin
  Assert.IsTrue(TT2a3.Rx(FDot, '"UG\.TRoot\.Drive" -> "UG\.TRoot\.StepA"') and not TT2a3.Rx(FDot, '"UG\.TRoot\.StepA" -> "UG\.TRoot\.Drive"'),
    'dot=' + FDot);
end;

procedure TDLT2a3CalleeGraphOutputsTest.CalleesMermaidOrientation;
begin
  Assert.IsTrue(TT2a3.Rx(FMm, '^\s*\S*Drive\S*\s+-->\s+\S*StepB\S*\s*$', [roMultiLine])
    and not TT2a3.Rx(FMm, '^\s*\S*StepB\S*\s+-->\s+\S*Drive\S*\s*$', [roMultiLine]), 'mermaid=' + FMm);
end;

procedure TDLT2a3CalleeGraphOutputsTest.CallersDotKeepsOrientation;
begin
  Assert.IsTrue(TT2a3.Rx(FCallersDot, '"UG\.TRoot\.Drive" -> "UG\.TRoot\.StepA"'), 'dot=' + FCallersDot);
end;

procedure TDLT2a3CalleeGraphOutputsTest.CallgraphDotRefused;
begin
  Assert.IsTrue((FCgDotCode = 2) and TT2a3.Rx(FCgDot, 'reverse-calltree'), Format('exit=%d out=%s', [FCgDotCode, FCgDot.Trim]));
end;

procedure TDLT2a3CalleeGraphOutputsTest.CallgraphJsonPrintsJson;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FCgJson);
  try
    Assert.IsTrue((FCgJsonCode = 0) and (V is TJSONObject) and ((V as TJSONObject).GetValue<string>('qname', '') = ROOT_Q),
      'exit=' + FCgJsonCode.ToString);
  finally
    V.Free;
  end;
end;

procedure TDLT2a3CalleeGraphOutputsTest.CallgraphDefaultEqualsText;
begin
  Assert.IsTrue((FDefCode = 0) and (FTextCode = 0) and (FDefault = FText) and TT2a3.Rx(FDefault, 'StepA'), 'default vs text tree');
end;

procedure TDLT2a3CalleeGraphOutputsTest.FindCalleesListsBoth;
begin
  Assert.IsTrue(TT2a3.Rx(FFindCallees, 'StepA') and TT2a3.Rx(FFindCallees, 'StepB'), 'out=' + FFindCallees);
end;

procedure TDLT2a3CalleeGraphOutputsTest.HelpSaysPerCallSite;
begin
  var C: Integer;
  var Help: string:= TT2a3.Verb(['--help'], FWork, C);
  var Hit: string:= '';
  var N: Integer:= 0;
  for var L: string in Help.Split([#10]) do
    if TT2a3.Rx(L, '^\s*drag-lint find-callees ') then
    begin
      Inc(N);
      Hit:= L;
    end;
  Assert.IsTrue((N = 1) and TT2a3.Rx(Hit, 'call SITE') and TT2a3.Rx(Hit, 'callgraph .*--depth 1'), 'line=' + Hit);
end;

procedure TDLT2a3CalleeGraphOutputsTest.ReadmeSaysPerCallSite;
begin
  var Txt: string:= TFile.ReadAllText(TDLPaths.Repo('README.md'));
  Assert.IsTrue(TT2a3.Rx(Txt, '^\| \[`find-callees`\].*call site.*callgraph --qname <X> --direction callees --depth 1', [roMultiLine]),
    'README find-callees row');
end;

procedure TDLT2a3CalleeGraphOutputsTest.AiUsageSaysPerCallSite;
begin
  var Txt: string:= TFile.ReadAllText(TDLPaths.Repo('docs\AI-USAGE.md'));
  Assert.IsTrue(TT2a3.Rx(Txt, '^\| `find-callees --qname U\.T\.M[^`]*` \|.*call SITE.*callgraph --qname U\.T\.M --direction callees --depth 1',
    [roMultiLine]), 'AI-USAGE find-callees row');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CalleeGraphOutputsTest);

end.
