unit DLT.V270lock27.LockedReads;

/// <summary>2.7 LOCK27: what the engine does when another program holds a file it wants to read. A command over many files
/// skips the file, names it on stderr and in its --json document and does not exit 0; a command that needs the file, and
/// every command whose settings file is held, refuses with a named error and exit 2, never FATAL (3).</summary>
/// <remarks>The lock is taken by the test itself and released in a finally. Category v270lock27.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>One form project (UMain + .dfm, UTypes, Proj.dpr), one of its files held without sharing.</summary>
  [TestFixture]
  [Category('v270lock27')]
  TDLV270LockedReadsTest = class
  strict private
    FDir: string;
    FDb : string;
    function Src(const pName: string): string;
    function RunLocked(const pLocked: string; const pArgs: array of string): TDLRunResult;
    procedure CheckRefusedSettings(const pVerb: array of string);
  public
    /// <summary>Writes the project and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint with drag-lint-lint.json held: error[unreadable-settings], exit 2, no finding.</summary>
    [Test] procedure Settings_LintRefuses;
    /// <summary>lint-all, the same, with one JSON object on stderr under --json.</summary>
    [Test] procedure Settings_LintAllRefuses;
    /// <summary>The settings file is held for less than the retry time: the run answers with the user's settings.</summary>
    [Test] procedure Settings_ShortLockIsWaitedFor;
    /// <summary>Control: the settings really decide: unlocked, the rule they switch off is silent.</summary>
    [Test] procedure Settings_UnlockedControl;
    /// <summary>lint-all --json: the array holds the unreadable-files row without --notices-in-findings.</summary>
    [Test] procedure LintAll_JsonHoldsTheRow;
    /// <summary>lint-all --project with a unit, the .dpr held: the other unit is linted, never "NO source files".</summary>
    [Test] procedure LintAllProject_GoesOn;
    /// <summary>lint --fix --json: the plan array holds the row.</summary>
    [Test] procedure LintFix_JsonHoldsTheRow;
    /// <summary>A held .dfm / .dpr adds no finding that an unlocked run does not have.</summary>
    [Test] procedure Lock_AddsNoFalseFinding;
    /// <summary>todos --json over a folder: the other file's entry and the row; exit 2.</summary>
    [Test] procedure Todos_NamesTheFile;
    /// <summary>metrics --json (an object): member unreadable_files.</summary>
    [Test] procedure Metrics_ObjectHasMember;
    /// <summary>One-file verbs refuse: exit 2, error unreadable-file on stderr, nothing on stdout.</summary>
    [Test] procedure OneFileVerbs_Refuse;
    /// <summary>pp-profile with the .dproj held refuses: another compiler version would be a wrong answer.</summary>
    [Test] procedure PpProfile_Refuses;
    /// <summary>index with a member held ends with exit 2, not FATAL, and names the file.</summary>
    [Test] procedure Index_Refuses;
    /// <summary>Control: unlocked, the same verbs answer without any unreadable note.</summary>
    [Test] procedure Unlocked_Control;
    /// <summary>--json of butterfly and menu-tree is JSON; an error line goes to stderr under --json and stays on
    /// stdout without it.</summary>
    [Test] procedure Json_StdoutIsOnlyJson;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  DLT.WorkDir;

const
  RULE_ROW   = 'unreadable-files';
  RULE_OFF   = 'self-assignment';
  EXIT_NONE  = 2;
  NEEDS_NAME = 'safe-delete needs --name';
  HOLD_MS    = 600; { shorter than the 1 s the engine waits for a settings file }
  SETTINGS   = 'drag-lint-lint.json';
  TYPES_PAS =
    'unit UTypes;'#13#10'interface'#13#10'function AddUp(pA, pB: Integer): Integer;'#13#10'implementation'#13#10 +
    '// TODO: one entry in UTypes'#13#10'function AddUp(pA, pB: Integer): Integer;'#13#10'var X: Integer;'#13#10'begin'#13#10 +
    '  X := pA;'#13#10'  X := X;'#13#10'  Result := X + pB;'#13#10'end;'#13#10'end.'#13#10;
  MAIN_PAS =
    'unit UMain;'#13#10'interface'#13#10'uses Vcl.Forms, UTypes;'#13#10'type'#13#10'  TfrmMain = class(TForm)'#13#10 +
    '  public'#13#10'    procedure Go;'#13#10'  end;'#13#10'var'#13#10'  frmMain: TfrmMain;'#13#10'implementation'#13#10 +
    '{$R *.dfm}'#13#10'// TODO: one entry in UMain'#13#10'procedure TfrmMain.Go;'#13#10'var Y: Integer;'#13#10'begin'#13#10 +
    '  Y := AddUp(1, 2);'#13#10'  Y := Y;'#13#10'  Caption := IntToStr(Y);'#13#10'end;'#13#10'end.'#13#10;
  MAIN_DFM = 'object frmMain: TfrmMain'#13#10'  Caption = ''Main'''#13#10'end'#13#10;
  PROJ_DPR =
    'program Proj;'#13#10'uses'#13#10'  Vcl.Forms,'#13#10'  UMain in ''UMain.pas'' {frmMain},'#13#10'  UTypes in ''UTypes.pas'';'#13#10 +
    'begin'#13#10'  Application.CreateForm(TfrmMain, frmMain);'#13#10'end.'#13#10;
  PROJ_DPROJ =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'<PropertyGroup><ProjectVersion>18.8</ProjectVersion>' +
    '<MainSource>Proj.dpr</MainSource></PropertyGroup>'#13#10'<ItemGroup><DCCReference Include="UMain.pas"><Form>frmMain</Form></DCCReference>' +
    '<DCCReference Include="UTypes.pas"/></ItemGroup>'#13#10'</Project>'#13#10;
  SETTINGS_TEXT = '{"disabled": ["self-assignment"]}';

procedure TDLV270LockedReadsTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v270lock27');
  TDirectory.CreateDirectory(TPath.Combine(FDir, 'src'));
  TFile.WriteAllText(Src('UTypes.pas'), TYPES_PAS, TEncoding.ASCII);
  TFile.WriteAllText(Src('UMain.pas'), MAIN_PAS, TEncoding.ASCII);
  TFile.WriteAllText(Src('UMain.dfm'), MAIN_DFM, TEncoding.ASCII);
  TFile.WriteAllText(Src('Proj.dpr'), PROJ_DPR, TEncoding.ASCII);
  TFile.WriteAllText(Src('Proj.dproj'), PROJ_DPROJ, TEncoding.ASCII);
  TDirectory.CreateDirectory(TPath.Combine(FDir, '_D-RAG'));
  FDb:= TPath.Combine(FDir, '_D-RAG\Proj.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', '--project', Src('Proj.dproj'), '--db', FDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index: ' + R.StdErr);
end;

procedure TDLV270LockedReadsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV270LockedReadsTest.Src(const pName: string): string;
begin
  Result:= TPath.Combine(FDir, 'src\' + pName);
end;

function Joined(const pArgs: array of string): TArray<string>;
begin
  Result:= nil;
  for var LA: string in pArgs do Result:= Result + [LA];
end;

function TDLV270LockedReadsTest.RunLocked(const pLocked: string; const pArgs: array of string): TDLRunResult;
begin
  var LLock: TFileStream:= TFileStream.Create(Src(pLocked), fmOpenRead or fmShareExclusive);
  try
    Result:= TDLEngine.Run(Joined(pArgs), FDir);
  finally
    LLock.Free;
  end;
end;

{ Rows of rule pRule (all rules when '') in a JSON findings array, on a file whose name ends with pFile; -1 = no array. }
function Rows(const pJson, pRule, pFile: string): Integer;
begin
  var LDoc: TJSONValue:= TJSONObject.ParseJSONValue(pJson.Trim);
  try
    if LDoc is not TJSONArray then Exit(-1);
    Result:= 0;
    for var LV: TJSONValue in TJSONArray(LDoc) do
      if ((pRule = '') or SameText(LV.GetValue<string>('rule', ''), pRule)) and
        LV.GetValue<string>('file_path', LV.GetValue<string>('file', '')).EndsWith(pFile, True) then Inc(Result);
  finally
    LDoc.Free;
  end;
end;

function IsJson(const pText: string): Boolean;
begin
  var LDoc: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  Result:= LDoc <> nil;
  LDoc.Free;
end;

function Told(const R: TDLRunResult): string;
begin
  Result:= Format('exit %d'#13#10'STDERR %s'#13#10'STDOUT %s', [R.ExitCode, R.StdErr, R.StdOut]);
end;

procedure TDLV270LockedReadsTest.CheckRefusedSettings(const pVerb: array of string);
begin
  TFile.WriteAllText(Src(SETTINGS), SETTINGS_TEXT, TEncoding.ASCII);
  try
    var R: TDLRunResult:= RunLocked(SETTINGS, Joined(pVerb) + ['--config', Src(SETTINGS), '--json']);
    Assert.AreEqual(EXIT_NONE, R.ExitCode, Told(R));
    Assert.AreEqual('', R.StdOut.Trim, 'nothing was linted: ' + Told(R));
    Assert.IsTrue(IsJson(R.StdErr), 'one JSON object on stderr: ' + Told(R));
    Assert.Contains(R.StdErr, 'unreadable-settings', Told(R));
    Assert.Contains(R.StdErr, SETTINGS, Told(R));
  finally
    TFile.Delete(Src(SETTINGS));
  end;
end;

procedure TDLV270LockedReadsTest.Settings_LintRefuses;
begin
  CheckRefusedSettings(['lint', Src('UTypes.pas'), '--db', FDb]);
end;

procedure TDLV270LockedReadsTest.Settings_LintAllRefuses;
begin
  CheckRefusedSettings(['lint-all', '--db', FDb]);
end;

procedure TDLV270LockedReadsTest.Settings_ShortLockIsWaitedFor;
begin
  TFile.WriteAllText(Src(SETTINGS), SETTINGS_TEXT, TEncoding.ASCII);
  var LLock: TFileStream:= TFileStream.Create(Src(SETTINGS), fmOpenRead or fmShareExclusive);
  var LFree: TThread:= TThread.CreateAnonymousThread(procedure begin Sleep(HOLD_MS); LLock.Free; end);
  LFree.FreeOnTerminate:= False;
  try
    LFree.Start;
    var R: TDLRunResult:= TDLEngine.Run(['lint', Src('UTypes.pas'), '--db', FDb, '--config', Src(SETTINGS), '--json'], FDir);
    LFree.WaitFor;
    Assert.AreEqual(0, Rows(R.StdOut, RULE_OFF, 'UTypes.pas'), 'linted with the user''s settings: ' + Told(R));
  finally
    LFree.WaitFor;
    LFree.Free;
    TFile.Delete(Src(SETTINGS));
  end;
end;

procedure TDLV270LockedReadsTest.Settings_UnlockedControl;
begin
  var R: TDLRunResult:= TDLEngine.Run(['lint', Src('UTypes.pas'), '--db', FDb, '--json'], FDir);
  Assert.AreEqual(1, Rows(R.StdOut, RULE_OFF, 'UTypes.pas'), 'on by default: ' + Told(R));
  TFile.WriteAllText(Src(SETTINGS), SETTINGS_TEXT, TEncoding.ASCII);
  try
    R:= TDLEngine.Run(['lint', Src('UTypes.pas'), '--db', FDb, '--config', Src(SETTINGS), '--json'], FDir);
    Assert.AreEqual(0, Rows(R.StdOut, RULE_OFF, 'UTypes.pas'), 'off by the settings: ' + Told(R));
  finally
    TFile.Delete(Src(SETTINGS));
  end;
end;

procedure TDLV270LockedReadsTest.LintAll_JsonHoldsTheRow;
begin
  var R: TDLRunResult:= RunLocked('UTypes.pas', ['lint-all', '--db', FDb, '--json']);
  Assert.AreEqual(1, Rows(R.StdOut, RULE_ROW, 'UTypes.pas'), Told(R));
  Assert.AreEqual(1, Rows(R.StdOut, RULE_OFF, 'UMain.pas'), 'the other unit is linted: ' + Told(R));
end;

procedure TDLV270LockedReadsTest.LintAllProject_GoesOn;
begin
  for var LLocked: string in TArray<string>.Create('UTypes.pas', 'Proj.dpr') do
  begin
    var R: TDLRunResult:= RunLocked(LLocked, ['lint-all', '--project', Src('Proj.dproj'), '--db', FDb, '--json']);
    Assert.AreEqual(1, Rows(R.StdOut, RULE_ROW, LLocked), LLocked + ': ' + Told(R));
    Assert.AreEqual(1, Rows(R.StdOut, RULE_OFF, 'UMain.pas'), LLocked + ': ' + Told(R));
  end;
end;

procedure TDLV270LockedReadsTest.LintFix_JsonHoldsTheRow;
begin
  var R: TDLRunResult:= RunLocked('UTypes.pas', ['lint-all', '--fix', '--db', FDb, '--json']);
  Assert.AreEqual(1, Rows(R.StdOut, RULE_ROW, 'UTypes.pas'), Told(R));
  Assert.AreEqual(EXIT_NONE, R.ExitCode, Told(R));
end;

procedure TDLV270LockedReadsTest.Lock_AddsNoFalseFinding;
begin
  var LFree: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', FDb, '--json'], FDir);
  for var LLocked: string in TArray<string>.Create('UMain.dfm', 'Proj.dpr') do
  begin
    var R: TDLRunResult:= RunLocked(LLocked, ['lint-all', '--db', FDb, '--json']);
    for var LRule: string in TArray<string>.Create('global-form-variable', 'read-never-assigned') do
      Assert.AreEqual(Rows(LFree.StdOut, LRule, ''), Rows(R.StdOut, LRule, ''), LLocked + ' / ' + LRule + ': ' + Told(R));
    Assert.AreEqual(1, Rows(R.StdOut, RULE_ROW, LLocked), Told(R));
  end;
end;

procedure TDLV270LockedReadsTest.Todos_NamesTheFile;
begin
  var R: TDLRunResult:= RunLocked('UTypes.pas', ['todos', TPath.Combine(FDir, 'src'), '--json']);
  Assert.AreEqual(EXIT_NONE, R.ExitCode, Told(R));
  Assert.AreEqual(1, Rows(R.StdOut, RULE_ROW, 'UTypes.pas'), Told(R));
  Assert.Contains(R.StdOut, 'one entry in UMain', Told(R));
  Assert.Contains(R.StdErr, 'UTypes.pas', Told(R));
end;

procedure TDLV270LockedReadsTest.Metrics_ObjectHasMember;
begin
  var R: TDLRunResult:= RunLocked('UTypes.pas', ['metrics', '--db', FDb, '--halstead', '--json']);
  Assert.AreEqual(EXIT_NONE, R.ExitCode, Told(R));
  Assert.IsTrue(IsJson(R.StdOut), Told(R));
  Assert.Contains(R.StdOut, '"unreadable_files"', Told(R));
end;

procedure TDLV270LockedReadsTest.OneFileVerbs_Refuse;
begin
  for var LLine: string in TArray<string>.Create('move-member', 'uses-audit', 'shared-unit', 'rename') do
  begin
    var LArgs: TArray<string>:= nil;
    if LLine = 'uses-audit' then LArgs:= ['uses-audit', Src('UTypes.pas'), '--db', FDb, '--format', 'json']
    else if LLine = 'rename' then LArgs:= ['rename', '--qname', 'UTypes.AddUp', '--to', 'AddAll', '--db', FDb, '--json']
    else if LLine = 'shared-unit' then LArgs:= ['shared-unit', '--in', Src('UTypes.pas'), '--json']
    else LArgs:= ['move-member', '--name', 'UTypes.AddUp', '--to-unit', 'UMain', '--plan', '--db', FDb, '--json'];
    var R: TDLRunResult:= RunLocked('UTypes.pas', LArgs);
    Assert.AreEqual(EXIT_NONE, R.ExitCode, LArgs[0] + ': ' + Told(R));
    Assert.AreEqual('', R.StdOut.Trim, LArgs[0] + ': ' + Told(R));
    Assert.Contains(R.StdErr, 'unreadable-file', LArgs[0] + ': ' + Told(R));
    Assert.Contains(R.StdErr, 'UTypes.pas', LArgs[0] + ': ' + Told(R));
  end;
end;

procedure TDLV270LockedReadsTest.PpProfile_Refuses;
begin
  var R: TDLRunResult:= RunLocked('Proj.dproj', ['pp-profile', '--project', Src('Proj.dproj')]);
  Assert.AreEqual(EXIT_NONE, R.ExitCode, Told(R));
  Assert.Contains(R.StdErr, 'Proj.dproj', Told(R));
end;

procedure TDLV270LockedReadsTest.Index_Refuses;
begin
  var LDb: string:= TPath.Combine(FDir, '_D-RAG\Other.sqlite');
  var R: TDLRunResult:= RunLocked('UMain.pas', ['index', '--project', Src('Proj.dproj'), '--db', LDb]);
  Assert.AreEqual(EXIT_NONE, R.ExitCode, Told(R));
  Assert.Contains(R.StdErr, 'UMain.pas', Told(R));
end;

procedure TDLV270LockedReadsTest.Unlocked_Control;
begin
  var LRuns: TArray<TArray<string>>:= [
    ['lint-all', '--project', Src('Proj.dproj'), '--db', FDb, '--json'],
    ['todos', TPath.Combine(FDir, 'src'), '--json'],
    ['metrics', '--db', FDb, '--halstead', '--json'],
    ['shared-unit', '--in', Src('UTypes.pas'), '--json'],
    ['uses-audit', Src('UTypes.pas'), '--db', FDb, '--format', 'json'],
    ['pp-profile', '--project', Src('Proj.dproj')]];
  for var LArgs: TArray<string> in LRuns do
  begin
    var R: TDLRunResult:= TDLEngine.Run(LArgs, FDir);
    Assert.IsTrue(R.ExitCode < EXIT_NONE, LArgs[0] + ': ' + Told(R));
    Assert.DoesNotContain(R.StdOut + R.StdErr, 'unreadable', LArgs[0] + ': ' + Told(R));
    Assert.IsTrue(R.StdOut.Trim <> '', LArgs[0] + ': ' + Told(R));
  end;
end;

procedure TDLV270LockedReadsTest.Json_StdoutIsOnlyJson;
begin
  var R: TDLRunResult:= TDLEngine.Run(['butterfly', '--qname', 'UTypes.AddUp', '--db', FDb, '--json'], FDir);
  Assert.IsTrue(IsJson(R.StdOut), Told(R));
  R:= TDLEngine.Run(['menu-tree', '--db', FDb, '--project', Src('Proj.dproj'), '--json'], FDir);
  Assert.IsTrue(IsJson(R.StdOut), Told(R));
  R:= TDLEngine.Run(['safe-delete', '--db', FDb, '--json'], FDir);
  Assert.AreEqual('', R.StdOut.Trim, Told(R));
  Assert.Contains(R.StdErr, NEEDS_NAME, Told(R));
  R:= TDLEngine.Run(['safe-delete', '--db', FDb], FDir);
  Assert.Contains(R.StdOut, NEEDS_NAME, 'text output as before: ' + Told(R));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270LockedReadsTest);

end.