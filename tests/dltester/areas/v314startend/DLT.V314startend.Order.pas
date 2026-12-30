unit DLT.V314startend.Order;

/// <summary>2.14 STARTEND314: the order `run-order` reports is the order of the run. The program tests\fixtures\run-order\RunOrder.dpr
/// writes a line for every initialization, finalization, class constructor and destructor, exit procedure and released interface; the
/// test builds it with dcc32 and dcc64, with and without a conditional unit, runs it and compares line by line.</summary>
/// <remarks>Needs RAD Studio. Category v314startend.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The reported order against the log of the program.</summary>
  [TestFixture]
  [Category('v314startend')]
  TDLTV314startendOrderTest = class
  strict private
    FWork: string;
    function Reported(const pSide, pPlatform, pDefine: string): TArray<string>;
    function Logged(const pPlatform, pDefine: string): TArray<string>;
  public
    /// <summary>Copies the program into a work folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Start, main block and end together are the log, line by line: circular implementation uses, a unit behind a platform
    /// branch, one behind a define, a begin block in place of initialization, class constructors in the order of their bodies, exit
    /// procedures last one first, unit variables before class destructors.</summary>
    /// <param name="pPlatform">32 or 64.</param>
    /// <param name="pDefine">The define, or '-' for none.</param>
    [Test]
    [TestCase('win32', '32,-')]
    [TestCase('win64', '64,-')]
    [TestCase('win32_define', '32,RO_EXTRA')]
    [TestCase('win64_define', '64,RO_EXTRA')]
    procedure OrderIsThatOfTheRun(const pPlatform, pDefine: string);
    /// <summary>A class nothing refers to is listed as not certain; the program does not run its class constructor.</summary>
    [Test] procedure UnusedClassIsNotCertain;
    /// <summary>Usage errors exit 2, an unknown flag 3, a missing program 2.</summary>
    [Test] procedure UsageErrors;
  end;

implementation

uses
  System.SysUtils, System.StrUtils, System.IOUtils, System.JSON, System.Generics.Collections,
  DLT.Compiler, DLT.Engine, DLT.Paths, DLT.Process, DLT.WorkDir;

const
  FIXTURE = 'tests\fixtures\run-order';
  PROGRAM_NAME = 'RunOrder';
  BUILD_MS = 240_000;
  KINDS: array [0..6] of string = ('initialization', 'finalization', 'class-constructor', 'class-destructor', 'unit-variables', 'exit-procedure', 'main');
  LOGGED_AS: array [0..6] of string = ('init %0:s', 'final %0:s', 'classinit %0:s.%1:s', 'classfinal %0:s.%1:s', 'globals %0:s', 'exitproc %1:s', 'main begin'#10'main end');

function LinesOf(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13, '').Split([#10], TStringSplitOptions.ExcludeEmpty);
end;

procedure TDLTV314startendOrderTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('startend');
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do
    TFile.Copy(FileName, TPath.Combine(FWork, ExtractFileName(FileName)), True);
end;

procedure TDLTV314startendOrderTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ Builds and runs the program; its output is the truth. }
function TDLTV314startendOrderTest.Logged(const pPlatform, pDefine: string): TArray<string>;
var
  Folder, Batch: string;
begin
  Folder:= TPath.Combine(FWork, 'o' + pPlatform + pDefine.Replace('-', ''));
  TDirectory.CreateDirectory(Folder);
  Batch:= TPath.Combine(Folder, 'b.bat');
  TDLWorkDir.WriteAsciiCrlf(Batch, '@echo off'#13#10 + StudioCall + #13#10 + Format('cd /d "%s"'#13#10'dcc%s -B -Q -NSSystem;Winapi %s -E"%s" -N0"%s" %s.dpr',
    [FWork, pPlatform, if pDefine = '-' then '' else '-D' + pDefine, Folder, Folder, PROGRAM_NAME]) + #13#10);
  var Built: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Batch], FWork, BUILD_MS);
  var Exe: string:= TPath.Combine(Folder, PROGRAM_NAME + '.exe');
  Assert.IsTrue(TFile.Exists(Exe), 'not built: ' + Built.StdOut);
  Result:= LinesOf(TDLProcess.Run(Exe, [], Folder).StdOut);
end;

{ The steps of one side, written as the program logs them. }
function TDLTV314startendOrderTest.Reported(const pSide, pPlatform, pDefine: string): TArray<string>;
var
  Args: TArray<string>;
begin
  Args:= ['run-order', pSide, '--project', TPath.Combine(FWork, PROGRAM_NAME + '.dpr'), '--platform', 'win' + pPlatform, '--own', '--json'];
  if pDefine <> '-' then Args:= Args + ['--define', pDefine];
  var R: TDLRunResult:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsNotNull(Root, 'no JSON');
    Result:= nil;
    for var Step: TJSONValue in Root.GetValue<TJSONArray>('steps') do
    begin
      var Kind: string:= Step.GetValue<string>('kind');
      var Name: string:= Step.GetValue<string>('unit');
      var Subject: string:= Step.GetValue<string>('subject');
      var Known: Integer:= IndexText(Kind, KINDS);
      if (Known < 0) or not Step.GetValue<Boolean>('certain') then Continue;
      Result:= Result + LinesOf(Format(LOGGED_AS[Known], [Name, Subject]));
    end;
  finally
    Root.Free;
  end;
end;

procedure TDLTV314startendOrderTest.OrderIsThatOfTheRun(const pPlatform, pDefine: string);
begin
  var Truth: TArray<string>:= Logged(pPlatform, pDefine);
  Assert.IsTrue(Length(Truth) > 20, 'the program wrote too little');
  Assert.AreEqual(pDefine <> '-', TArray.IndexOf<string>(Truth, 'init RoExtra') >= 0, 'the conditional unit');
  var Answer: TArray<string>:= Reported('start', pPlatform, pDefine) + Reported('end', pPlatform, pDefine);
  Assert.AreEqual(string.Join(sLineBreak, Truth), string.Join(sLineBreak, Answer));
end;

procedure TDLTV314startendOrderTest.UnusedClassIsNotCertain;
begin
  var R: TDLRunResult:= TDLEngine.Run(['run-order', 'start', '--project', TPath.Combine(FWork, PROGRAM_NAME + '.dpr'), '--platform', 'win64', '--own'], FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  Assert.IsMatch('(?m)^ +\d+\? RoAlpha: class constructor TNeverUsed  .*RoAlpha\.pas\(\d+\)', R.StdOut);
  Assert.IsMatch('(?m)^ +\d+  RoAlpha: class constructor TKilo  .*RoAlpha\.pas\(\d+\)', R.StdOut);
end;

procedure TDLTV314startendOrderTest.UsageErrors;
var
  Project: string;
begin
  Project:= TPath.Combine(FWork, PROGRAM_NAME + '.dpr');
  Assert.AreEqual(2, TDLEngine.Run(['run-order', '--project', Project], FWork).ExitCode, 'no side');
  Assert.AreEqual(2, TDLEngine.Run(['run-order', 'end'], FWork).ExitCode, 'no project');
  Assert.AreEqual(2, TDLEngine.Run(['run-order', 'end', '--project', Project + 'x'], FWork).ExitCode, 'no such project');
  Assert.AreEqual(2, TDLEngine.Run(['run-order', 'end', '--project', Project, '--json', '--html'], FWork).ExitCode, 'two formats');
  Assert.AreEqual(2, TDLEngine.Run(['run-order', 'end', '--project', Project, '--html'], FWork).ExitCode, '--html without a file');
  Assert.AreEqual(3, TDLEngine.Run(['run-order', 'end', '--project', Project, '--bogus'], FWork).ExitCode, 'unknown flag');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314startendOrderTest);

end.
