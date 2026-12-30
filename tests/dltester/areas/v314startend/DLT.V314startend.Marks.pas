unit DLT.V314startend.Marks;

/// <summary>2.14 STARTEND314: what `run-order` marks and how it writes a program with a message loop: the main block before and after
/// Application.Run, exit procedures, a variable used after its unit was finalized, a thread nobody waits for, a hook that stays.</summary>
/// <remarks>The program is written by the test and only read, never built. Each mark has a sister unit that must stay silent. Category
/// v314startend.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Marks, the parts of the main block, the pages.</summary>
  [TestFixture]
  [Category('v314startend')]
  TDLTV314startendMarksTest = class
  strict private
    FWork: string;
    FStart: string;
    FEnd: string;
    function Marks(const pKind: string): Integer;
  public
    /// <summary>Writes the program and reads both sides once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the program.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>What stands before Application.Run belongs to the start, what stands behind it to the end.</summary>
    [Test] procedure MainBlockIsSplit;
    /// <summary>The exit procedure of the VCL is registered in Application.Run, so it runs before one the main block registered earlier.</summary>
    [Test] procedure ExitProceduresLastOneFirst;
    /// <summary>A finalization that calls into a unit which was finalized before is marked with both places; the same call behind
    /// Assigned is not.</summary>
    [Test] procedure UsedAfterFinalization;
    /// <summary>A thread that is created and never freed or waited for is marked; one that its unit frees is not.</summary>
    [Test] procedure ThreadNobodyWaitsFor;
    /// <summary>A windows hook without its counterpart is marked; one that is removed is not.</summary>
    [Test] procedure HookThatStays;
    /// <summary>A call is followed one level: what the called routine does is listed below it, with its own file(line).</summary>
    [Test] procedure OneLevelDeep;
    /// <summary>A unit without source keeps its place and says that its content is not known.</summary>
    [Test] procedure UnitWithoutSource;
    /// <summary>--html writes two pages that link to each other; every place in them is a draglint:// link, nothing is fetched.</summary>
    [Test] procedure TwoLinkedPages;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions,
  DLT.Engine, DLT.WorkDir;

const
  NL = #13#10;
  APP = 'program App;' + NL + 'uses' + NL + '  Vcl.Forms, Sealed, uCache in ''uCache.pas'', uSafe in ''uSafe.pas'', uLoose in ''uLoose.pas'', uTidy in ''uTidy.pas'';' + NL +
    'procedure EarlyExit;' + NL + 'begin' + NL + 'end;' + NL + 'begin' + NL + '  AddExitProc(EarlyExit);' + NL + '  Application.Initialize;' + NL +
    '  Application.Run;' + NL + '  CloseCache;' + NL + 'end.' + NL;
  CACHE = 'unit uCache;' + NL + 'interface' + NL + 'procedure Store(const pText: string);' + NL + 'procedure CloseCache;' + NL + 'implementation' + NL +
    'uses uUser, uSafe, System.Classes;' + NL + 'var' + NL + '  GCache: TStringList;' + NL + 'procedure Store(const pText: string);' + NL + 'begin' + NL + '  GCache.Add(pText);' + NL +
    'end;' + NL + 'procedure CloseCache;' + NL + 'begin' + NL + '  GCache.Clear;' + NL + 'end;' + NL + 'initialization' + NL + '  GCache:= TStringList.Create;' + NL +
    'finalization' + NL + '  FreeAndNil(GCache);' + NL + 'end.' + NL;
  USER = 'unit uUser;' + NL + 'interface' + NL + 'implementation' + NL + 'uses uCache;' + NL + 'initialization' + NL + 'finalization' + NL + '  Store(''bye'');' + NL + 'end.' + NL;
  SAFE = 'unit uSafe;' + NL + 'interface' + NL + 'var GSafe: TObject;' + NL + 'implementation' + NL + 'uses uOther;' + NL + 'initialization' + NL + '  GSafe:= TObject.Create;' + NL +
    'finalization' + NL + '  FreeAndNil(GSafe);' + NL + 'end.' + NL;
  OTHER = 'unit uOther;' + NL + 'interface' + NL + 'implementation' + NL + 'uses uSafe;' + NL + 'finalization' + NL + '  if Assigned(GSafe) then GSafe.ToString;' + NL + 'end.' + NL;
  LOOSE = 'unit uLoose;' + NL + 'interface' + NL + 'uses System.Classes, Winapi.Windows;' + NL + 'type' + NL + '  TLoose = class(TThread)' + NL + '  protected' + NL + '    procedure Execute; override;' + NL +
    '  end;' + NL + 'implementation' + NL + 'procedure TLoose.Execute;' + NL + 'begin' + NL + 'end;' + NL + 'initialization' + NL + '  TLoose.Create(False);' + NL +
    '  SetWindowsHookEx(WH_KEYBOARD, nil, 0, 0);' + NL + 'finalization' + NL + 'end.' + NL;
  TIDY = 'unit uTidy;' + NL + 'interface' + NL + 'uses System.Classes, Winapi.Windows;' + NL + 'type' + NL + '  TTidy = class(TThread)' + NL + '  protected' + NL + '    procedure Execute; override;' + NL +
    '  end;' + NL + 'implementation' + NL + 'var GThread: TTidy; GHook: HHOOK;' + NL + 'procedure TTidy.Execute;' + NL + 'begin' + NL + 'end;' + NL + 'initialization' + NL + '  GThread:= TTidy.Create(False);' + NL +
    '  GHook:= SetWindowsHookEx(WH_KEYBOARD, nil, 0, 0);' + NL + 'finalization' + NL + '  UnhookWindowsHookEx(GHook);' + NL + '  GThread.Free;' + NL + 'end.' + NL;

procedure TDLTV314startendMarksTest.SetupFixture;

  function Side(const pSide: string): string;
  begin
    var R: TDLRunResult:= TDLEngine.Run(['run-order', pSide, '--project', TPath.Combine(FWork, 'App.dpr'), '--platform', 'win64'], FWork);
    Assert.AreEqual(0, R.ExitCode, R.StdErr);
    Result:= R.StdOut;
  end;

begin
  FWork:= TDLWorkDir.New('startendmarks');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'App.dpr'), APP);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uCache.pas'), CACHE);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uUser.pas'), USER);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uSafe.pas'), SAFE);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uOther.pas'), OTHER);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uLoose.pas'), LOOSE);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uTidy.pas'), TIDY);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'Sealed.dcu'), 'no source beside it');
  FStart:= Side('start');
  FEnd:= Side('end');
end;

procedure TDLTV314startendMarksTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV314startendMarksTest.Marks(const pKind: string): Integer;
begin
  Result:= TRegEx.Matches(FEnd, '(?m)^      ! \[' + pKind + '\]').Count;
end;

procedure TDLTV314startendMarksTest.MainBlockIsSplit;
begin
  Assert.IsMatch('(?s)App: main block up to Application\.Run  .*App\.dpr\(7\).*calls Application\.Initialize.*Application\.Run  .*App\.dpr\(10\)', FStart);
  Assert.IsFalse(FStart.Contains('calls CloseCache'), 'behind Run');
  Assert.IsMatch('(?s)App: main block after Application\.Run  .*calls CloseCache.*_Halt0', FEnd);
  Assert.IsFalse(FEnd.Contains('calls Application.Initialize'), 'before Run');
end;

procedure TDLTV314startendMarksTest.ExitProceduresLastOneFirst;
begin
  Assert.IsMatch('(?s)Vcl\.Forms: exit procedure DoneApplication.*App: exit procedure EarlyExit.*FinalizeUnits', FEnd);
end;

procedure TDLTV314startendMarksTest.UsedAfterFinalization;
begin
  Assert.IsMatch('(?m)! \[used-after-finalization\] calls Store, which uses GCache \(.*uCache\.pas\(11\)\); the finalization of uCache has freed it before \(line 20\)  .*uUser\.pas\(7\)', FEnd);
  Assert.AreEqual(1, Marks('used-after-finalization'), 'uOther asks Assigned first');
end;

procedure TDLTV314startendMarksTest.ThreadNobodyWaitsFor;
begin
  Assert.IsMatch('! \[thread-not-waited-for\] thread TLoose is created.*uLoose\.pas\(14\)', FEnd);
  Assert.AreEqual(1, Marks('thread-not-waited-for'), 'uTidy frees its thread');
end;

procedure TDLTV314startendMarksTest.HookThatStays;
begin
  Assert.IsMatch('! \[hook-not-removed\] SetWindowsHookEx is set here.*uLoose\.pas\(15\)', FEnd);
  Assert.AreEqual(1, Marks('hook-not-removed'), 'uTidy removes its hook');
end;

procedure TDLTV314startendMarksTest.OneLevelDeep;
begin
  Assert.IsMatch('(?m)^        calls Store\(''bye''\)  .*uUser\.pas\(7\)\r?\n            calls GCache\.Add\(pText\)  .*uCache\.pas\(11\)', FEnd);
end;

procedure TDLTV314startendMarksTest.UnitWithoutSource;
begin
  Assert.IsMatch('(?m)^ +\d+\? Sealed: finalization, if it has one\r?\n +no source: order known, content not known', FEnd);
end;

procedure TDLTV314startendMarksTest.TwoLinkedPages;
var
  Page: string;
begin
  Page:= TPath.Combine(FWork, 'run.html');
  var R: TDLRunResult:= TDLEngine.Run(['run-order', 'end', '--project', TPath.Combine(FWork, 'App.dpr'), '--platform', 'win64', '--html', '--output', Page], FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  var EndPage: string:= TFile.ReadAllText(Page);
  var StartPage: string:= TFile.ReadAllText(TPath.Combine(FWork, 'run-start.html'));
  Assert.IsTrue(EndPage.Contains('<title>Program end - App</title>'), 'title of the end');
  Assert.IsTrue(StartPage.Contains('<title>Program start - App</title>'), 'title of the start');
  Assert.IsTrue(EndPage.Contains('id="other" href="run-start.html">Program start</a>'), 'link to the start');
  Assert.IsTrue(StartPage.Contains('id="other" href="run.html">Program end</a>'), 'link to the end');
  Assert.IsMatch('<a class="src" href="draglint://open\?file=[^"]*uCache\.pas&amp;line=19" title="[^"]*">uCache: finalization</a>', EndPage);
  for var Part: string in ['id="graph"', 'id="chart"', 'id="text"'] do Assert.IsTrue(EndPage.Contains(Part), Part);
  Assert.AreEqual(1, TRegEx.Matches(EndPage, 'href="(?!draglint://)').Count, 'only the other page is no source link');
  Assert.AreEqual(0, TRegEx.Matches(EndPage, 'src="|url\(h').Count, 'fetches nothing');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314startendMarksTest);

end.
