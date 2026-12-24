unit DLT.V260lockenable26.LockedFile;

/// <summary>2.6 LOCKENABLE26 (INBOX lint-fatal-on-locked-member-file): lint / lint-all ended FATAL (exit 3) when an indexed
/// member file was held with FileShare.None. Now that file is skipped and named (stderr line, notice row
/// "unreadable-files"), the other files are linted, and the run never exits 0.</summary>
/// <remarks>The lock is taken by the test itself and released in a finally. Category v260lockenable26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>lint / lint-all over a two-unit project with one unit locked.</summary>
  [TestFixture]
  [Category('v260lockenable26')]
  TDLV260LockedFileTest = class
  strict private
    FDir: string;
    FDb : string;
    function Src(const pName: string): string;
    function RunLocked(const pArgs: array of string): TDLRunResult;
  public
    /// <summary>Writes two units with one self-assignment each and indexes the project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint-all --json: a JSON array with the other unit's finding, the locked file named on stderr.</summary>
    [Test] procedure T1_LintAllJsonSkipsAndNames;
    /// <summary>lint-all text: the summary line says one file was not read.</summary>
    [Test] procedure T2_LintAllTextSummarySaysNotRead;
    /// <summary>lint of the locked file itself: exit 2, named, stdout still one JSON array.</summary>
    [Test] procedure T3_LintLockedFileExits2;
    /// <summary>lint of the folder: JSON stays one array, the other unit is reported.</summary>
    [Test] procedure T4_LintFolderJsonSkips;
    /// <summary>A run that would be clean but skipped a file exits 2, not 0.</summary>
    [Test] procedure T5_NoFindingWithSkipIsNotClean;
    /// <summary>--notices-file carries the unreadable-files row.</summary>
    [Test] procedure T6_NoticesFileNamesIt;
    /// <summary>Every off-by-default rule on: still no FATAL.</summary>
    [Test] procedure T7_AllRulesSurvive;
    /// <summary>Control: unlocked, both units give their finding, exit 1, no unreadable line.</summary>
    [Test] procedure T8_UnlockedControl;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.WorkDir;

const
  RULE = 'self-assignment';
  UNIT_BODY = 'unit %0:s;'#13#10'interface'#13#10'procedure Touch%0:s;'#13#10'implementation'#13#10'procedure Touch%0:s;'#13#10 +
    'var X: Integer;'#13#10'begin'#13#10'  X := 1;'#13#10'  X := X;'#13#10'  Writeln(X);'#13#10'end;'#13#10'end.'#13#10;
  PROJ_DPR = 'program Proj;'#13#10'uses'#13#10'  InA in ''InA.pas'','#13#10'  InB in ''InB.pas'';'#13#10'begin'#13#10'  TouchInA;'#13#10'  TouchInB;'#13#10'end.'#13#10;
  LOCKED = 'InA';
  SKIP_A = 'SKIP [^\r\n]*InA\.pas';

procedure TDLV260LockedFileTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v260lockenable26');
  TDirectory.CreateDirectory(TPath.Combine(FDir, 'src'));
  for var LName: string in TArray<string>.Create('InA', 'InB') do
    TFile.WriteAllText(Src(LName), Format(UNIT_BODY, [LName]), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FDir, 'src\Proj.dpr'), PROJ_DPR, TEncoding.ASCII);
  TDirectory.CreateDirectory(TPath.Combine(FDir, '_D-RAG'));
  FDb:= TPath.Combine(FDir, '_D-RAG\Proj.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(FDir, 'src\Proj.dpr'), '--db', FDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index: ' + R.StdErr);
end;

procedure TDLV260LockedFileTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV260LockedFileTest.Src(const pName: string): string;
begin
  Result:= TPath.Combine(FDir, 'src\' + pName + '.pas');
end;

function TDLV260LockedFileTest.RunLocked(const pArgs: array of string): TDLRunResult;
begin
  var LArgs: TArray<string>;
  for var LA: string in pArgs do LArgs:= LArgs + [LA];
  var LLock: TFileStream:= TFileStream.Create(Src(LOCKED), fmOpenRead or fmShareExclusive);
  try
    Result:= TDLEngine.Run(LArgs, FDir);
  finally
    LLock.Free;
  end;
end;

{ Number of rows of pRule on file pUnit in a --json findings array; -1 when stdout is no JSON array. }
function Rows(const pJson, pRule, pUnit: string): Integer;
begin
  var LDoc: TJSONValue:= TJSONObject.ParseJSONValue(pJson.Trim);
  try
    if LDoc is not TJSONArray then Exit(-1);
    Result:= 0;
    for var LV: TJSONValue in TJSONArray(LDoc) do
      if SameText(LV.GetValue<string>('rule', ''), pRule) and LV.GetValue<string>('file_path', '').EndsWith(pUnit + '.pas', True) then Inc(Result);
  finally
    LDoc.Free;
  end;
end;

function Names(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure TDLV260LockedFileTest.T1_LintAllJsonSkipsAndNames;
begin
  var R: TDLRunResult:= RunLocked(['lint-all', '--db', FDb, '--json']);
  Assert.AreEqual(1, Rows(R.StdOut, RULE, 'InB'), 'InB finding; ' + R.StdErr + R.StdOut);
  Assert.AreEqual(1, R.ExitCode, 'findings exit');
  Assert.IsTrue(Names(R.StdErr, SKIP_A), 'locked file named: ' + R.StdErr);
end;

procedure TDLV260LockedFileTest.T2_LintAllTextSummarySaysNotRead;
begin
  var R: TDLRunResult:= RunLocked(['lint-all', '--db', FDb]);
  Assert.IsTrue(Names(R.StdOut, '1 file\(s\) not read'), R.StdOut + R.StdErr);
  Assert.IsTrue(Names(R.StdOut, 'InB\.pas:\d+:\d+'), R.StdOut);
end;

procedure TDLV260LockedFileTest.T3_LintLockedFileExits2;
begin
  var R: TDLRunResult:= RunLocked(['lint', Src(LOCKED), '--db', FDb, '--json']);
  Assert.AreEqual(2, R.ExitCode, R.StdErr);
  Assert.AreEqual(0, Rows(R.StdOut, RULE, LOCKED), 'a JSON array: ' + R.StdOut);
  Assert.IsTrue(Names(R.StdErr, SKIP_A), R.StdErr);
end;

procedure TDLV260LockedFileTest.T4_LintFolderJsonSkips;
begin
  var R: TDLRunResult:= RunLocked(['lint', TPath.Combine(FDir, 'src'), '--db', FDb, '--json']);
  Assert.AreEqual(1, Rows(R.StdOut, RULE, 'InB'), 'InB finding in a JSON array; ' + R.StdErr + R.StdOut);
  Assert.IsTrue(Names(R.StdErr, SKIP_A), R.StdErr);
end;

procedure TDLV260LockedFileTest.T5_NoFindingWithSkipIsNotClean;
begin
  var R: TDLRunResult:= RunLocked(['lint-all', '--db', FDb, '--rule', 'syntax-error', '--json']);
  Assert.AreEqual(2, R.ExitCode, R.StdErr + R.StdOut);
end;

procedure TDLV260LockedFileTest.T6_NoticesFileNamesIt;
begin
  var LNotices: string:= TPath.Combine(FDir, 'notices.json');
  var R: TDLRunResult:= RunLocked(['lint-all', '--db', FDb, '--json', '--notices-file', LNotices]);
  Assert.AreEqual(1, R.ExitCode, R.StdErr);
  var LText: string:= TFile.ReadAllText(LNotices);
  Assert.IsTrue(Names(LText, 'unreadable-files') and Names(LText, 'InA\.pas'), LText);
end;

procedure TDLV260LockedFileTest.T7_AllRulesSurvive;
begin
  var R: TDLRunResult:= RunLocked(['lint-all', '--db', FDb, '--json', '--enable',
    'multiple-statements-per-line,magic-literal,commented-out-code,doc-drift,missing-doc']);
  Assert.AreEqual(1, Rows(R.StdOut, RULE, 'InB'), R.StdErr + R.StdOut);
end;

procedure TDLV260LockedFileTest.T8_UnlockedControl;
begin
  var R: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', FDb, '--json'], FDir);
  Assert.AreEqual(1, Rows(R.StdOut, RULE, 'InA'), R.StdErr + R.StdOut);
  Assert.AreEqual(1, Rows(R.StdOut, RULE, 'InB'), R.StdOut);
  Assert.AreEqual(1, R.ExitCode, 'findings exit');
  Assert.IsFalse(Names(R.StdErr, 'unreadable-files'), R.StdErr);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260LockedFileTest);

end.
