unit DLT.T5cs3.ProcrunEmptyExe;

/// <summary>Twin of tests\plugin\run_procrun_empty_exe.ps1: an empty engine exe is refused by the plugin's process runner (ProcRunEmptyExeTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.ProcRun.pas), plus the runner's source anchors of the spawn sites that do not pass through it.</summary>
/// <remarks>20 tests: the 10 checks of ProcRunEmptyExeTests.dpr and the runner's 10 PASS/FAIL lines (6 site anchors, the anchor positive control, EnsureLspClient, its body-found guard, the reviewed CreateProcess list). GEngineMissingHook is a ProcRun global: the twin clears it when the program is done. Category t5cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_procrun_empty_exe.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs3')]
  TDLT5cs3ProcrunEmptyExeTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the program and the source anchors once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs3ProcrunEmptyExeCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Paths,
  DragLint.Plugin.ProcRun;

const
  CHECKS = 20;
  ENGINE_TEXT = 'drag-lint.exe not found -- check drag-lint Options.';
  RUN_MS = 10000;
  LSP_BODY_MIN = 2000;
  { 2.2 AIDESC4: AiDescribeIde writes the API key to the engine's stdin (ai-credential), a pipe ProcRun does not offer; reviewed (dl:ok at the site) }
  KNOWN_SPAWNS = 'AiDescribeIde=1 ChartHost=1 Cmd.FieldRepo=1 ConvertLaunch=1 Editor=2 GraphWindow=1 LspClient=1 ProcRun=1 ProjectNotifier=2';

var
  GHookCalls: Integer = 0;

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if AOk then '' else ' ' + ADetail), AOk);
end;

/// <summary>ProcRunEmptyExeTests.dpr main block.</summary>
procedure RunProgram;
begin
  var Output: string;
  var Code: Integer:= RunCaptureStdout('"" lint "x.pas"', Output, RUN_MS);
  Check('1a empty exe: exit -1', Code = -1, IntToStr(Code));
  Check('1b empty exe: the shared message is the output', Output = ENGINE_TEXT, Output);
  Code:= RunCaptureStdout('   "" lint "x.pas"', Output, RUN_MS);
  Check('2 leading blanks: same refusal', (Code = -1) and (Output = ENGINE_TEXT), Output);
  Code:= RunCaptureStdout('cmd.exe /c echo hello', Output, RUN_MS);
  Check('3 positive control: a real command runs', (Code = 0) and (Pos('hello', Output) > 0), Output);  // dl:ok pos-for-contains@db7c -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Code:= RunCaptureStdout('cmd.exe /c echo "" tail', Output, RUN_MS);
  Check('4 positive control: a later doubled quote is not refused', (Code = 0) and (Pos('tail', Output) > 0), Output);  // dl:ok pos-for-contains@0325 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  GHookCalls:= 0;
  GEngineMissingHook:=
    procedure
    begin
      Inc(GHookCalls);
    end;
  RunCaptureStdout('"" lint "x.pas"', Output, RUN_MS);
  Check('5a the hook is told about a refusal', GHookCalls = 1, IntToStr(GHookCalls));
  RunCaptureStdout('cmd.exe /c echo hello', Output, RUN_MS);
  Check('5b positive control: a real command does not tell it', GHookCalls = 1, IntToStr(GHookCalls));
  GEngineMissingHook:=
    procedure
    begin
      raise EInvalidOpException.Create('hook failed');
    end;
  Code:= RunCaptureStdout('"" lint "x.pas"', Output, RUN_MS);
  Check('5c a raising hook does not fail the refusal', (Code = -1) and (Output = ENGINE_TEXT), Output);
  Check('5d a raising hook is dropped', not Assigned(GEngineMissingHook));
  Check('6 IsEmptyExeCommand', IsEmptyExeCommand('"" x') and IsEmptyExeCommand(' ""') and not IsEmptyExeCommand('"a.exe" ""') and not IsEmptyExeCommand(''));
end;

/// <summary>The runner's anchors after the program run.</summary>
procedure RunAnchors;
const
  SITES: array[0..5, 0..2] of string = (
    ('DragLint.Plugin.Editor.pas', 'FullCompileSweep', '(?s)ExePath:= DLExe64;\s+if not DLEngineFound\(ExePath\) then Exit;\s+(?:TThread\.CreateAnonymousThread|CreateOwnedAnonymousThread)\(\s+procedure\s+var\s+CmdLine\s*:\s*string\s*;\s+CmdLineW'),
    ('DragLint.Plugin.Editor.pas', 'ghost lint', '(?s)ExePath:= DLExe64;\s+if not DLEngineFound\(ExePath\) then Exit;\s+\{ Spawn detached: drag-lint lint'),
    ('DragLint.Plugin.Editor.pas', 'YADF project bat', '(?s)if not DLEngineFound\(DLExe64\) then Exit;\s+Bat:= ''@echo off''#13#10;\s+for i:= 0 to High\(Units\)'),
    ('DragLint.Plugin.Editor.pas', 'auto-document bat', '(?s)if not DLEngineFound\(DLExe64\) then Exit;\s+Bat:=\s+''@echo off''#13#10 \+\s+Format\(''"%s" index'),
    ('DragLint.Plugin.ProjectNotifier.pas', 'SpawnIndexer (its one caller)', '(?s)if ExePath = '''' then Exit;.{0,1500}?SpawnIndexer\(ExePath, FileName, DbPath\)'),
    ('DragLint.Plugin.StructureCache.pas', 'outline spawn (via the runner, which refuses it)', 'RunCaptureStdout\(ACmdLine, AOutput, OUTLINE_STALL_MS\)'));
begin
  var SrcDir: string:= TDLPaths.Repo('src\delphi-plugin');
  for var I: Integer:= Low(SITES) to High(SITES) do
    Check('source anchor: ' + SITES[I, 1] + ' refuses an empty exe', C4Rx(TFile.ReadAllText(TPath.Combine(SrcDir, SITES[I, 0])), SITES[I, 2]));
  var Synth: string:= 'ExePath:= DLExe64;'#13#10'  { Spawn detached: drag-lint lint';
  Check('positive control: anchor rejects a site with no refusal', not C4Rx(Synth, SITES[1, 2]));
  var Ed: string:= TFile.ReadAllText(TPath.Combine(SrcDir, 'DragLint.Plugin.Editor.pas'));
  var Lsp: string:= '';
  for var M: TMatch in TRegEx.Matches(Ed, '(?s)\nfunction EnsureLspClient: TDragLintLspClient;.*?\nend;') do
    Lsp:= M.Value; // the last header is the implementation; the first is the declaration
  Check('source anchor: EnsureLspClient refuses an empty exe, no bare-name fallback',
    C4Rx(Lsp, '(?s)ExePath:= EngineExeOrEmpty;.{0,1200}?ReportEngineMissing;.{0,300}?Exit\(nil\);') and not C4Rx(Lsp, 'ExePath:= ''drag-lint\.exe'';'));
  Check('EnsureLspClient body found (the anchor would pass vacuously)', Length(Lsp) >= LSP_BODY_MIN, IntToStr(Length(Lsp)));
  var Files: TArray<string>:= TDirectory.GetFiles(SrcDir, 'DragLint.Plugin.*.pas');
  TArray.Sort<string>(Files, TIStringComparer.Ordinal);
  var Seen: string:= '';
  for var F: string in Files do
  begin
    var N: Integer:= TRegEx.Matches(TFile.ReadAllText(F), '(?m)^(?!\s*(///|\{)).*\bCreateProcess(W|OwnHandles)?\(').Count;  // dl:ok regex-created-in-loop@3f2b -- REVIEWED 2026-12-25 INT27: a few dozen files in a test
    if N > 0 then
      Seen:= Seen + ' ' + TRegEx.Replace(TPath.GetFileNameWithoutExtension(F), '^DragLint\.Plugin\.', '') + '=' + IntToStr(N);
  end;
  Seen:= Seen.Trim;
  Check('the direct CreateProcess sites are the reviewed list', Seen = KNOWN_SPAWNS, Seen);
end;

procedure TDLT5cs3ProcrunEmptyExeTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    try
      RunProgram;
    finally
      GEngineMissingHook:= nil;
    end;
    RunAnchors;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs3ProcrunEmptyExeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs3ProcrunEmptyExeTest.T5cs3ProcrunEmptyExeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs3ProcrunEmptyExeCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs3ProcrunEmptyExeTest);

end.
