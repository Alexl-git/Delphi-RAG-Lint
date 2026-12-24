unit DLT.Ps2506.Perf3Libskip;

/// <summary>Twin of run_v162_perf3_libskip.ps1 (PERF3.1): the IDE plugin never lints a read-only library unit. Part H builds tests\autotest\fixtures\libskip\LibSkipHarness.dpr with the gated dcc64 and reads its 9 PASS / FAIL case lines and exit code; S1-S5 are the source anchors (the live runner's fire gate, IsAnalysableFile, the worker skip, TriggerDiagnosticsOnSave, the ProjectNotifier kick).</summary>
/// <remarks>Check for check with the runner (build, 9 cases, the 'all 9 cases' count, the exit code, 7 anchors = 19 tests). It supersedes the partial twin DLT.T3s1.Perf3Libskip (anchors only), which is removed. DL_PS2506_ROOT, when set, replaces the repository root for the harness folder and the plugin sources (a mutated mirror for the RED run); no engine is run. Category ps2506.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_perf3_libskip.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2506')]
  TDLPs2506Perf3LibskipTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds and runs the harness, reads the plugin sources and records every check once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2506Perf3LibskipCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4e7.Common;

const
  ID_BUILD = 'H   LibSkipHarness.dpr builds (Win64)';
  ID_ALL = 'H   all 9 cases ran and passed (got 9)';
  ID_EXIT = 'H   harness exit code 0';
  EXPECTED = 9;
  TAIL_LINES = 4;
  CASE_IDS: array[0..EXPECTED - 1] of string = (
    'file under the Studio root -> library',
    'root without trailing delimiter, other case -> library',
    'sibling folder sharing the root prefix -> not library',
    'project file, no roots, no owners -> not library',
    'project file under no root, project owner -> not library',
    'every owner a library index -> library',
    'a shared unit owned by a library AND a project index -> not library',
    'an empty root entry is ignored',
    'empty path -> not library');
  S_FIRE_FOUND = 'S1  fire gate found';
  S_FIRE_ASKS = 'S1  fire gate asks IsAnalysableFile(FilePath)';
  S_FIRE_BARE = 'S1b fire gate has no bare .pas extension test left';
  S_ISA = 'S2  IsAnalysableFile asks IsLibrarySourceFile';
  S_WORK = 'S3  worker skips a library-owned file before AggregateDiagnostics';
  S_TRIG = 'S4  TriggerDiagnosticsOnSave asks IsAnalysableFile(AFile) before the request';
  S_KICK = 'S5  file-opened kick asks IsAnalysableFile(FileName)';

{ The ids of the twin in the runner's order. }
function Ids: TArray<string>;
begin
  Result:= [ID_BUILD];
  for var C: string in CASE_IDS do
    Result:= Result + ['H   ' + C];
  Result:= Result + [ID_ALL, ID_EXIT, S_FIRE_FOUND, S_FIRE_ASKS, S_FIRE_BARE, S_ISA, S_WORK, S_TRIG, S_KICK];
end;

{ The source root: DL_PS2506_ROOT when set (a mutated mirror for the RED run), else the repository. }
function Root(const pRelative: string): string;
begin
  var Over: string:= GetEnvironmentVariable('DL_PS2506_ROOT');
  Result:= (if Over = '' then TDLPaths.Repo(pRelative) else TPath.Combine(Over, pRelative));
end;

{ A plugin source file as text. }
function Plug(const pName: string): string;
begin
  Result:= TFile.ReadAllText(Root('src\delphi-plugin\' + pName));
end;

{ Part H: build the harness, one test per PASS line, the count and the exit code. }
procedure RunHarness(pRec: TC4Rec);
begin
  var Fx: TT4e7Fx:= TT4e7Fx.Create('ps2506libskip');
  try
    var OutDir: string:= Fx.P('out');
    var B: TDLProcResult:= TT4e7.HarnessBuild(Root('tests\autotest\fixtures\libskip'), 'LibSkipHarness.dpr', '', OutDir);
    var Exe: string:= TPath.Combine(OutDir, 'LibSkipHarness.exe');
    var Built: Boolean:= TT4e7.BuildOk(B) and TFile.Exists(Exe);
    pRec.Add(ID_BUILD, Built, TT4e7.Tail(B.StdOut, TAIL_LINES));
    if not Built then
    begin
      for var C: string in CASE_IDS do
        pRec.Add('H   ' + C, False, 'not reached: the harness did not build');
      pRec.Add(ID_ALL, False, 'not reached: the harness did not build');
      pRec.Add(ID_EXIT, False, 'not reached: the harness did not build');
      Exit;
    end;
    var R: TDLProcResult:= TDLProcess.Run(Exe, [], OutDir);
    var Passed: TArray<string>:= [];
    for var L: string in TT4e7.Lines(R.Both) do
      if L.StartsWith('PASS ') then
        Passed:= Passed + [L.Substring(5)];
    for var C: string in CASE_IDS do
      pRec.Add('H   ' + C, TArray.IndexOf(Passed, C) >= 0, TT4e7.Tail(R.Both, TAIL_LINES));
    pRec.Add(ID_ALL, Length(Passed) = EXPECTED, 'got ' + IntToStr(Length(Passed)));
    pRec.Add(ID_EXIT, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2506Perf3LibskipTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RunHarness(FRec);
  var Live: string:= Plug('DragLint.Plugin.LiveDiagnostics.pas');
  var Ed: string:= Plug('DragLint.Plugin.Editor.pas');
  var Pn: string:= Plug('DragLint.Plugin.ProjectNotifier.pas');

  // S1: the text between the buffer read and the FIRE log line is the fire gate.
  var Fire: TMatch:= TRegEx.Match(Live, '(?s)BufText:= ActiveBufferText\(FilePath\);(.*?)runner: FIRE', [roIgnoreCase]);
  FRec.Add(S_FIRE_FOUND, Fire.Success);
  FRec.Add(S_FIRE_ASKS, Fire.Success and C4Rx(Fire.Groups[1].Value, 'IsAnalysableFile\(FilePath\)'));
  FRec.Add(S_FIRE_BARE, Fire.Success and not C4Rx(Fire.Groups[1].Value, 'SameText\(ExtractFileExt\(FilePath\), ''\.pas''\)'));

  var IsA: TMatch:= TRegEx.Match(Live, '(?s)\nfunction IsAnalysableFile\(const APath: string\): Boolean;\r?\n(?:var|begin)(.*?)\nend;', [roIgnoreCase]);
  FRec.Add(S_ISA, IsA.Success and C4Rx(IsA.Groups[1].Value, 'IsLibrarySourceFile\('));

  var Work: TMatch:= TRegEx.Match(Live, '(?s)(?:TThread\.CreateAnonymousThread|CreateOwnedAnonymousThread)\((.*?)AggregateDiagnostics\(Ctx\)', [roIgnoreCase]);
  FRec.Add(S_WORK, Work.Success and C4Rx(Work.Groups[1].Value, 'IsLibrarySourceFile\(') and C4Rx(Work.Groups[1].Value, 'runner: SKIP'));

  var Trig: TMatch:= TRegEx.Match(Ed, '(?s)\nfunction TriggerDiagnosticsOnSave\(const AFile: string\): Boolean;(.*?)GLspClient\.Notify', [roIgnoreCase]);
  FRec.Add(S_TRIG, Trig.Success and C4Rx(Trig.Groups[1].Value, 'IsAnalysableFile\(AFile\)'));

  var Kick: TMatch:= TRegEx.Match(Pn, '(?s)v0\.46: kick the live-diagnostics runner(.*?)NotifyEditDirty', [roIgnoreCase]);
  FRec.Add(S_KICK, Kick.Success and C4Rx(Kick.Groups[1].Value, 'IsAnalysableFile\(FileName\)'));
end;

procedure TDLPs2506Perf3LibskipTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2506Perf3LibskipTest.TPs2506Perf3LibskipCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2506Perf3LibskipCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLPs2506Perf3LibskipTest);

end.