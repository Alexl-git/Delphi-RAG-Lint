unit DLT.V315threadend.Depth;

/// <summary>2.15 THREADEND315: `run-order` follows calls as deep as --depth says and names what it did not follow; the MCP tool
/// run_order gives the same document.</summary>
/// <remarks>The program is written by the test and only read, never built. Category v315threadend.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Depth, recursion, what is left out, and the MCP tool.</summary>
  [TestFixture]
  [Category('v315threadend')]
  TDLTV315ThreadEndDepthTest = class
  strict private
    FWork: string;
    function Side(const pSide: string; const pMore: TArray<string>): string;
  public
    /// <summary>Writes the program.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the program.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Without --depth three calls are followed, each one indented below its caller; the fourth is named as not followed.</summary>
    [Test] procedure ThreeCallsDeep;
    /// <summary>--depth 1 stops at the first routine, --depth 4 reaches the last one, and the limits say so.</summary>
    [Test] procedure DepthIsAsAsked;
    /// <summary>A routine that calls itself is listed once.</summary>
    [Test] procedure RecursionEnds;
    /// <summary>A method that calls a method of its own class by its bare name is followed into that class.</summary>
    [Test] procedure MethodOfTheSameClass;
    /// <summary>A long routine is cut, and the text says how many actions are missing.</summary>
    [Test] procedure CutIsStated;
    /// <summary>A var parameter of a routine type is no unit variable, and the type behind it is not one either; a real one is released.</summary>
    [Test] procedure ParametersAreNoUnitVariables;
    /// <summary>A variable that is used three calls below a finalization, after its unit freed it, is a warning; with --depth 1 it is not seen.</summary>
    [Test] procedure MarksLookAsDeep;
    /// <summary>A thread whose Execute reaches a freed variable through another routine is a warning.</summary>
    [Test] procedure ThreadUsesFreedVariableDeeper;
    /// <summary>The JSON has the depth, the counts of what was not followed, and nested actions.</summary>
    [Test] procedure JsonCountsWhatIsNotFollowed;
    /// <summary>The page lists the deeper calls and the limits of the text form.</summary>
    [Test] procedure PageListsDeeperCalls;
    /// <summary>A depth that is no number from 1 to 10 exits 2.</summary>
    [Test] procedure WrongDepthIsRefused;
    /// <summary>The MCP tool run_order is listed and returns the document of the command line; a wrong side is refused.</summary>
    [Test] procedure McpToolGivesTheSameDocument;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.StrUtils,
  DLT.Engine, DLT.Paths, DLT.T4f.Common, DLT.WorkDir;

const
  NL = #13#10;
  APP = 'program Deep;' + NL + 'uses' + NL + '  uList in ''uList.pas'', uChain in ''uChain.pas'';' + NL + 'begin' + NL + 'end.' + NL;
  { the implementation uses closes a circle: uList is finalized before uChain }
  LIST = 'unit uList;' + NL + 'interface' + NL + 'type' + NL + '  TAsk = procedure(const pText: string; var pDone: Boolean) of object;' + NL +
    '  TShort = type string;' + NL + '  IThing = interface' + NL + '  end;' + NL + 'var GThing: IThing;' + NL + 'procedure Put(const pText: string);' + NL + 'implementation' + NL + 'uses System.Classes, uChain;' + NL +
    'var GList: TStringList;' + NL + 'procedure Put(const pText: string);' + NL + 'begin' + NL + '  GList.Add(pText);' + NL + 'end;' + NL +
    'initialization' + NL + '  GList:= TStringList.Create;' + NL + 'finalization' + NL + '  FreeAndNil(GList);' + NL + 'end.' + NL;
  CHAIN = 'unit uChain;' + NL + 'interface' + NL + 'uses System.Classes;' + NL + 'type' + NL + '  TWork = class' + NL + '    class procedure Start;' + NL +
    '    class procedure Inside;' + NL + '  end;' + NL + '  TDeepThread = class(TThread)' + NL + '  protected' + NL + '    procedure Execute; override;' + NL + '  end;' + NL +
    'implementation' + NL + 'uses uList;' + NL + 'var GDone: Integer;' + NL +
    'procedure Four;' + NL + 'begin' + NL + '  GDone:= 4;' + NL + 'end;' + NL +
    'procedure Three;' + NL + 'begin' + NL + '  Four;' + NL + '  Put(''late'');' + NL + 'end;' + NL +
    'procedure Two;' + NL + 'begin' + NL + '  Three;' + NL + 'end;' + NL +
    'procedure One;' + NL + 'begin' + NL + '  Two;' + NL + 'end;' + NL +
    'procedure Again;' + NL + 'begin' + NL + '  Again;' + NL + 'end;' + NL +
    'procedure LongOne;' + NL + 'begin' + NL + '  GDone:= 1;' + NL + '  GDone:= 2;' + NL + '  GDone:= 3;' + NL + '  GDone:= 4;' + NL + '  GDone:= 5;' + NL + '  GDone:= 6;' + NL +
    '  GDone:= 7;' + NL + '  GDone:= 8;' + NL + '  GDone:= 9;' + NL + '  GDone:= 10;' + NL + '  GDone:= 11;' + NL + '  GDone:= 12;' + NL + '  GDone:= 13;' + NL +
    '  GDone:= 14;' + NL + 'end;' + NL +
    'class procedure TWork.Inside;' + NL + 'begin' + NL + '  GDone:= 77;' + NL + 'end;' + NL +
    'class procedure TWork.Start;' + NL + 'begin' + NL + '  Inside;' + NL + 'end;' + NL +
    'procedure Report;' + NL + 'begin' + NL + '  Put(''thread'');' + NL + 'end;' + NL +
    'procedure TDeepThread.Execute;' + NL + 'begin' + NL + '  Report;' + NL + 'end;' + NL +
    'initialization' + NL + '  One;' + NL + '  Again;' + NL + '  LongOne;' + NL + '  TWork.Start;' + NL + '  TDeepThread.Create(False);' + NL +
    'finalization' + NL + '  Two;' + NL + 'end.' + NL;

procedure TDLTV315ThreadEndDepthTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('threadenddepth');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'Deep.dpr'), APP);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uList.pas'), LIST);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uChain.pas'), CHAIN);
end;

procedure TDLTV315ThreadEndDepthTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV315ThreadEndDepthTest.Side(const pSide: string; const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['run-order', pSide, '--project', TPath.Combine(FWork, 'Deep.dpr'), '--platform', 'win64'];
  var R: TDLRunResult:= TDLEngine.Run(Arguments + pMore, FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  Result:= R.StdOut;
end;

procedure TDLTV315ThreadEndDepthTest.ThreeCallsDeep;
begin
  var Text: string:= Side('start', []);
  Assert.IsMatch('(?m)^        calls One  .*\r?\n            calls Two  .*\r?\n                calls Three  .*\r?\n                    calls Four  .*  \[not followed: deeper than --depth\]\r?$', Text);
  Assert.Contains(Text, 'Calls are followed 3 deep (--depth 1 to 10).');
  Assert.IsMatch('Not followed, deeper than that: \d+ call\(s\) of \d+ routine\(s\): .*Four', Text);
end;

procedure TDLTV315ThreadEndDepthTest.DepthIsAsAsked;
begin
  var Flat: string:= Side('start', ['--depth', '1']);
  Assert.IsMatch('(?m)^            calls Two  .*  \[not followed: deeper than --depth\]', Flat);
  Assert.DoesNotContain(Flat, 'calls Three');
  Assert.Contains(Flat, 'Calls are followed 1 deep');
  var Deep: string:= Side('start', ['--depth', '4']);
  Assert.IsMatch('(?m)^                    calls Four  .*\r?\n                        sets GDone', Deep);
  Assert.Contains(Deep, 'Calls are followed 4 deep');
end;

procedure TDLTV315ThreadEndDepthTest.RecursionEnds;
begin
  Assert.IsMatch('(?m)^        calls Again  .*\r?\n            calls Again  .*  \[listed above\]\r?\n        calls LongOne', Side('start', ['--depth', '10']));
end;

procedure TDLTV315ThreadEndDepthTest.MethodOfTheSameClass;
begin
  Assert.IsMatch('(?m)^        calls TWork\.Start  .*\r?\n            calls Inside  .*\r?\n                sets GDone.*77', Side('start', []));
end;

procedure TDLTV315ThreadEndDepthTest.CutIsStated;
begin
  var Text: string:= Side('start', []);
  Assert.IsMatch('(?m)^            \.\. and 2 more action\(s\)', Text);
  Assert.IsMatch('Left out of long routines, and not followed: \d+ action\(s\)\.', Text);
end;

procedure TDLTV315ThreadEndDepthTest.ParametersAreNoUnitVariables;
begin
  Assert.IsMatch('uList: release of the unit variables GThing: IThing  ', Side('end', []));
end;

procedure TDLTV315ThreadEndDepthTest.MarksLookAsDeep;
const
  WARNED = '! warning \[used-after-finalization\] calls Two, which uses GList \(.*uList\.pas\(\d+\)\); the finalization of uList has freed it before';
begin
  Assert.IsMatch(WARNED, Side('end', []));
  Assert.DoesNotContain(Side('end', ['--depth', '1']), 'used-after-finalization]');
end;

procedure TDLTV315ThreadEndDepthTest.ThreadUsesFreedVariableDeeper;
begin
  Assert.IsMatch('! warning \[thread-not-waited-for\] thread TDeepThread is created.*its Execute uses GList', Side('end', []));
end;

procedure TDLTV315ThreadEndDepthTest.JsonCountsWhatIsNotFollowed;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Side('start', ['--json']));
  try
    Assert.IsNotNull(Doc, 'JSON');
    Assert.AreEqual(3, Doc.GetValue<Integer>('depth'), 'depth');
    Assert.IsTrue(Doc.GetValue<Integer>('not_followed.depth') > 0, 'below the depth');
    Assert.IsTrue(Doc.GetValue<Integer>('not_followed.listed-before') > 0, 'Again');
    Assert.IsTrue(Doc.GetValue<Integer>('not_followed.left-out') >= 2, 'LongOne');
    Assert.IsMatch('"target":"LongOne"[^\[]*"does":\[[^\]]*\],"left_out":2', Doc.ToJSON);
    Assert.Contains(Doc.GetValue<TJSONArray>('not_followed.below-depth').ToJSON, '"Four"');
    Assert.IsMatch('"target":"One".*"does":\[\{.*"target":"Two".*"does":\[\{.*"target":"Three".*"does":\[\{.*"target":"Four".*"not_followed":"depth"', Doc.ToJSON);
  finally
    Doc.Free;
  end;
end;

procedure TDLTV315ThreadEndDepthTest.PageListsDeeperCalls;
begin
  var Page: string:= TPath.Combine(FWork, 'deep.html');
  Side('start', ['--html', '--output', Page]);
  var Html: string:= TFile.ReadAllText(Page);
  Assert.Contains(Html, 'calls Three');
  Assert.Contains(Html, 'not followed: deeper than --depth');
  Assert.Contains(Html, 'and 2 more');
  Assert.Contains(Html, 'Calls are followed 3 deep');
end;

procedure TDLTV315ThreadEndDepthTest.WrongDepthIsRefused;
const
  WRONG: array[0..2] of string = ('0', '11', 'x');
begin
  for var Value: string in WRONG do
  begin
    var R: TDLRunResult:= TDLEngine.Run(['run-order', 'start', '--project', TPath.Combine(FWork, 'Deep.dpr'), '--depth', Value], FWork);
    Assert.AreEqual(2, R.ExitCode, Value);
    Assert.Contains(R.StdErr + R.StdOut, '--depth is a number from 1 to 10');
  end;
end;

procedure TDLTV315ThreadEndDepthTest.McpToolGivesTheSameDocument;

  function Called(pId: Integer; const pSide: string): string;
  begin
    Result:= Format('{"jsonrpc":"2.0","id":%d,"method":"tools/call","params":{"name":"run_order","arguments":{"side":"%s","project":"%s","platform":"win64","depth":2,"own":true}}}',
      [pId, pSide, TPath.Combine(FWork, 'Deep.dpr').Replace('\', '\\')]);
  end;

const
  ASK_LIST = 1;
  ASK_START = 2;
  ASK_WRONG = 3;
begin
  var Db: string:= TPath.Combine(FWork, 'm.sqlite');
  TDLEngine.Run(['index', FWork, '--db', Db], FWork);
  var Rpc: TT4fRpcResult:= TT4fRpc.McpSession(TDLPaths.EngineExe, FWork, Db,
    [Format('{"jsonrpc":"2.0","id":%d,"method":"tools/list","params":{}}', [ASK_LIST]), Called(ASK_START, 'start'), Called(ASK_WRONG, 'middle')], []);
  try
    Assert.Contains(Rpc.Proc.StdOut, '"name":"run_order"');
    var Reply: TJSONValue:= Rpc.ResultOf(ASK_START);
    Assert.IsNotNull(Reply, 'an answer');
    var Given: TJSONValue:= TJSONObject.ParseJSONValue(Reply.GetValue<string>('content[0].text'));
    var Wanted: TJSONValue:= TJSONObject.ParseJSONValue(Side('start', ['--depth', '2', '--own', '--json']));
    try
      Assert.IsNotNull(Given, 'a document');
      Assert.AreEqual(2, Given.GetValue<Integer>('depth'), 'the depth is passed on');
      Assert.Contains(Given.ToJSON, '"target":"LongOne"');
      Assert.AreEqual(Wanted.ToJSON, Given.ToJSON);
    finally
      Wanted.Free;
      Given.Free;
    end;
    Assert.IsNotNull(Rpc.ErrorOf(ASK_WRONG), 'side is start or end');
  finally
    Rpc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV315ThreadEndDepthTest);

end.