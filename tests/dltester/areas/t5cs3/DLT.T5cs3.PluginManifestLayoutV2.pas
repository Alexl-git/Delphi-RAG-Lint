unit DLT.T5cs3.PluginManifestLayoutV2;

/// <summary>Twin of tests\plugin\run_plugin_manifest_layout_v2.ps1: the IDE plugin finds drag-lint.json through the engine's resolver (ManifestPathsTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.ManifestPaths.pas), plus the runner's eight source anchors in DbResolver / OptionsFrames / the package.</summary>
/// <remarks>22 tests: the 13 checks of ManifestPathsTests.dpr (they replace the runner's one "over the real unit" check), the runner's positive control and its 8 source anchors. The program points APPDATA / LOCALAPPDATA / DRAGLINT_LAYOUT / DRAGLINT_MANIFEST at a scratch folder for the process; the twin saves and restores all five variables it touches. The positive control builds the same program by dcc64 over a pre-phase-3 stub unit (machine-wide dcc gate, TT4e6.GatedBat) and MUST fail. Category t5cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_plugin_manifest_layout_v2.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs3')]
  TDLT5cs3PluginManifestLayoutV2Test = class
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
    procedure T5cs3PluginManifestLayoutV2Check(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Temp,
  System.Math,
  DLT.Process,
  DLT.T4e6.Common,
  DragLint.Plugin.ManifestPaths;

const
  CHECKS = 22;
  ENV_NAMES: array[0..4] of string = ('APPDATA', 'LOCALAPPDATA', 'DRAGLINT_MANIFEST', 'DL_XP3_PROBE', 'DRAGLINT_LAYOUT');

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if AOk then '' else ' ' + ADetail), AOk);
end;

procedure SetEnv(const AName, AValue: string);
begin
  if AValue = '' then
    SetEnvironmentVariable(PChar(AName), nil)
  else
    SetEnvironmentVariable(PChar(AName), PChar(AValue));
end;

function Joined(const A: TArray<string>): string;
begin
  Result:= string.Join(' | ', A);
end;

/// <summary>ManifestPathsTests.dpr main block; the scratch root comes from DLT.Temp instead of %TEMP%.</summary>
procedure RunProgram(const pRoot: string);
begin
  var Root: string:= pRoot;
  var AppData: string:= TPath.Combine(Root, 'roam');
  var LocalAppData: string:= TPath.Combine(Root, 'local');
  var ExeDir: string:= TPath.Combine(Root, 'bin') + '\';
  var BplDir: string:= TPath.Combine(Root, 'bpl') + '\';
  var Roaming: string:= TPath.Combine(AppData, 'drag-lint\drag-lint.json');
  var Explicit: string:= TPath.Combine(Root, 'explicit\drag-lint.json');
  var C: TArray<string>;
  ForceDirectories(ExtractFilePath(Roaming));  // dl:ok ignored-must-use-result@a7a7 -- REVIEWED 2026-12-07 DTEST5C: test setup call ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; a failure shows as the failed check that follows
  ForceDirectories(LocalAppData);  // dl:ok ignored-must-use-result@7f08 -- REVIEWED 2026-12-07 DTEST5C: test setup call ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; a failure shows as the failed check that follows
  ForceDirectories(ExeDir);  // dl:ok ignored-must-use-result@3512 -- REVIEWED 2026-12-07 DTEST5C: test setup call ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; a failure shows as the failed check that follows
  ForceDirectories(BplDir);  // dl:ok ignored-must-use-result@5dd8 -- REVIEWED 2026-12-07 DTEST5C: test setup call ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; a failure shows as the failed check that follows
  SetEnv('APPDATA', AppData);
  SetEnv('LOCALAPPDATA', LocalAppData);
  SetEnv('DRAGLINT_MANIFEST', '');
  SetEnv('DL_XP3_PROBE', 'probe');
  { 1, 2: layout OFF }
  SetEnv('DRAGLINT_LAYOUT', 'v1');  { 2.1: v2 is the default, OFF is v1 }
  TFile.WriteAllText(Roaming, '{}');
  C:= PluginManifestCandidates(ExeDir + 'drag-lint.exe', BplDir);
  Check('1 OFF: engine dir then BPL dir', (Length(C) = 2) and SameText(C[0], ExeDir + 'drag-lint.json')
    and SameText(C[1], BplDir + 'drag-lint.json'), Joined(C));
  C:= PluginManifestCandidates('', BplDir);
  Check('2 OFF, no engine: BPL dir only', (Length(C) = 1) and SameText(C[0], BplDir + 'drag-lint.json'), Joined(C));
  { 3: v2 with the roaming file }
  SetEnv('DRAGLINT_LAYOUT', 'v2');
  C:= PluginManifestCandidates(ExeDir + 'drag-lint.exe', BplDir);
  Check('3a v2: the roaming file, once', (Length(C) = 1) and SameText(C[0], Roaming), Joined(C));
  Check('3b v2: RootDir is the roaming folder',
    SameText(ExcludeTrailingPathDelimiter(PluginManifestIn(BplDir).RootDir), ExtractFileDir(Roaming)),
    PluginManifestIn(BplDir).RootDir);
  { 4: v2, roaming file absent }
  TFile.Delete(Roaming);
  C:= PluginManifestCandidates(ExeDir + 'drag-lint.exe', BplDir);
  Check('4 v2, no roaming file: today''s two paths', (Length(C) = 2) and SameText(C[0], ExeDir + 'drag-lint.json')
    and SameText(C[1], BplDir + 'drag-lint.json'), Joined(C));
  { 5: explicit, layout OFF }
  SetEnv('DRAGLINT_LAYOUT', 'v1');  { 2.1: v2 is the default, OFF is v1 }
  SetEnv('DRAGLINT_MANIFEST', Explicit);
  C:= PluginManifestCandidates(ExeDir + 'drag-lint.exe', BplDir);
  Check('5 explicit honoured with the layout OFF', (Length(C) = 1) and SameText(C[0], Explicit), Joined(C));
  SetEnv('DRAGLINT_MANIFEST', '');
  { 6: outDir expansion }
  Check('6a OFF: %NAME% stays literal', PluginLibraryOutDir('%DL_XP3_PROBE%\lib', ExeDir + 'drag-lint.json') = '%DL_XP3_PROBE%\lib',
    PluginLibraryOutDir('%DL_XP3_PROBE%\lib', ExeDir + 'drag-lint.json'));
  SetEnv('DRAGLINT_LAYOUT', 'v2');
  Check('6b v2: %NAME% expanded', PluginLibraryOutDir('%DL_XP3_PROBE%\lib', ExeDir + 'drag-lint.json') = 'probe\lib',
    PluginLibraryOutDir('%DL_XP3_PROBE%\lib', ExeDir + 'drag-lint.json'));
  { 7: empty outDir }
  Check('7a v2, roaming manifest, no outDir: LOCALAPPDATA library',
    SameText(ExcludeTrailingPathDelimiter(PluginLibraryOutDir('', Roaming)), TPath.Combine(LocalAppData, 'drag-lint\library')),
    PluginLibraryOutDir('', Roaming));
  Check('7b v2, exe-side manifest, no outDir: none', PluginLibraryOutDir('', ExeDir + 'drag-lint.json') = '',
    PluginLibraryOutDir('', ExeDir + 'drag-lint.json'));
  SetEnv('DRAGLINT_LAYOUT', 'v1');  { 2.1: v2 is the default, OFF is v1 }
  Check('7c OFF, roaming path, no outDir: none', PluginLibraryOutDir('', Roaming) = '', PluginLibraryOutDir('', Roaming));
  { 8: write target }
  Check('8a OFF: write beside the engine', SameText(PluginManifestWriteTarget(ExeDir), ExeDir + 'drag-lint.json'),
    PluginManifestWriteTarget(ExeDir));
  SetEnv('DRAGLINT_LAYOUT', 'v2');
  Check('8b v2, no manifest anywhere: write the roaming file', SameText(PluginManifestWriteTarget(ExeDir), Roaming),
    PluginManifestWriteTarget(ExeDir));
end;

/// <summary>The runner's section 2: the same program built over a stub unit with the pre-phase-3 answers MUST fail.</summary>
procedure RunStubControl;
const
  STUB_BODY =
    'implementation'#13#10#13#10'uses'#13#10'  System.IOUtils;'#13#10#13#10
    + 'function PluginManifestIn(const ADir: string): TManifestLocation;'#13#10'begin'#13#10
    + '  Result:= Default(TManifestLocation);'#13#10
    + '  Result.Path   := TPath.Combine(ADir, ''drag-lint.json'');'#13#10
    + '  Result.RootDir:= ADir;'#13#10'  Result.Origin := moExeDir;'#13#10
    + '  Result.Exists := TFile.Exists(Result.Path);'#13#10'end;'#13#10#13#10
    + 'function PluginManifestCandidates(const AEngineExe, ABplDir: string): TArray<string>;'#13#10'begin'#13#10
    + '  Result:= nil;'#13#10
    + '  if AEngineExe <> '''' then Result:= Result + [TPath.Combine(ExtractFilePath(AEngineExe), ''drag-lint.json'')];'#13#10
    + '  Result:= Result + [ExtractFilePath(ABplDir) + ''drag-lint.json''];'#13#10'end;'#13#10#13#10
    + 'function PluginLibraryOutDir(const ARawOutDir, AManifestPath: string): string;'#13#10'begin'#13#10
    + '  Result:= ARawOutDir;'#13#10'end;'#13#10#13#10
    + 'function PluginManifestWriteTarget(const AEngineDir: string): string;'#13#10'begin'#13#10
    + '  Result:= AEngineDir + ''drag-lint.json'';'#13#10'end;'#13#10#13#10'end.'#13#10;
begin
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t5cs3manifest');
  try
    var Real: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.ManifestPaths.pas'), TEncoding.ASCII);
    var Impl: Integer:= Real.IndexOf(#13#10'implementation'#13#10);
    if Impl < 0 then
    begin
      Check('positive control: the stub (old behaviour) fails the test (no implementation section)', False);
      Exit;
    end;
    var StubDir: string:= Fx.P('stub');
    TDirectory.CreateDirectory(StubDir);
    TFile.WriteAllText(TPath.Combine(StubDir, 'DragLint.Plugin.ManifestPaths.pas'), Real.Substring(0, Impl) + #13#10#13#10 + STUB_BODY, TEncoding.ASCII);
    var OutDir: string:= Fx.P('out');
    var Dcu: string:= Fx.P('dcu');
    TDirectory.CreateDirectory(OutDir);
    TDirectory.CreateDirectory(Dcu);
    var UnitPath: string:= StubDir + ';' + TDLPaths.Repo('src\index') + ';' + TDLPaths.Repo('src\core');
    var B: TDLProcResult:= TT4e6.GatedBat(Fx.P('bat'), ['cd /d "' + TDLPaths.Repo('tests') + '"',
      'dcc64 -B -Q -E"' + OutDir + '" -N0"' + Dcu + '" -U"' + UnitPath + '" ManifestPathsTests.dpr', 'echo BUILD_EXITCODE=%ERRORLEVEL%']);
    if not B.Both.Contains('BUILD_EXITCODE=0') then
    begin
      Check('positive control: the stub (old behaviour) fails the test (stub build failed: ' + B.Both.Substring(Max(0, Length(B.Both) - 300)) + ')', False);  // dl:ok large-magic-number@08f7 -- test code: size/timeout literal used once in this check, a named constant adds nothing
      Exit;
    end;
    var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(OutDir, 'ManifestPathsTests.exe'), [], OutDir, 120000);  // dl:ok large-magic-number@a6f5 -- test code: size/timeout literal used once in this check, a named constant adds nothing
    Check('positive control: the stub (old behaviour) fails the test', R.ExitCode <> 0);
  finally
    Fx.Free;
  end;
end;

/// <summary>The runner's section 3: source anchors.</summary>
procedure RunAnchors;
begin
  var Db: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.DbResolver.pas'));
  var OptF: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.OptionsFrames.pas'));
  var Dpk: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\dclDragLintWizard.dpk'));
  Check('ManifestPathBesideEngine asks the resolver', C4Rx(Db, '(?s)function ManifestPathBesideEngine: string;\s+begin\s+Result:= PluginManifestIn\('));
  Check('TryLoadManifest parses against the resolver RootDir',
    C4Rx(Db, '(?s)function TryLoadManifest.{0,900}?PluginManifestIn\(.{0,600}?ReadManifestFile\(Located\.Path, Located\.RootDir, '));
  Check('ManifestLibraryDbFor probes PluginManifestCandidates', C4Rx(Db, '(?s)function ManifestLibraryDbFor.{0,2500}?Manifests:= PluginManifestCandidates\('));
  Check('ManifestLibraryDbFor reads outDir like the engine', C4Rx(Db, '(?s)function ManifestLibraryDbFor.{0,4000}?OutDir:= PluginLibraryOutDir\(OutDir, MPath\)'));
  Check('ManifestPathForWrite asks the write target',
    C4Rx(OptF, '(?s)function TDLLinterOptionsFrame\.ManifestPathForWrite.{0,2500}?Result:= PluginManifestWriteTarget\(ExeDir\)'));
  Check('no hand-built drag-lint.json path left in DbResolver', not C4Rx(Db, '\+\s*''drag-lint\.json''|,\s*''drag-lint\.json''\)'));
  Check('no hand-built drag-lint.json path left in OptionsFrames', not C4Rx(OptF, 'ExeDir \+ ''drag-lint\.json'''));
  Check('the package contains the unit', C4Rx(Dpk, 'DragLint\.Plugin\.ManifestPaths in ''DragLint\.Plugin\.ManifestPaths\.pas'''));
end;

procedure TDLT5cs3PluginManifestLayoutV2Test.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  var Saved: TArray<string>;
  SetLength(Saved, Length(ENV_NAMES));
  for var I: Integer:= 0 to High(ENV_NAMES) do
    Saved[I]:= GetEnvironmentVariable(ENV_NAMES[I]);
  GS3Rec:= FRec;
  try
    RunProgram(TDLTemp.NewTestDir('T5cs3PluginManifestLayoutV2', 'program'));
    for var I: Integer:= 0 to High(ENV_NAMES) do
      SetEnv(ENV_NAMES[I], Saved[I]);
    RunStubControl;
    RunAnchors;
  finally
    GS3Rec:= nil;
    for var I: Integer:= 0 to High(ENV_NAMES) do
      SetEnv(ENV_NAMES[I], Saved[I]);
  end;
end;

procedure TDLT5cs3PluginManifestLayoutV2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs3PluginManifestLayoutV2Test.T5cs3PluginManifestLayoutV2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs3PluginManifestLayoutV2Check', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs3PluginManifestLayoutV2Test);

end.
