unit DLT.T4e1.V163RevmiscCyclefixSelf;

/// <summary>Twin of run_v163_REVMISC_cyclefix_self.ps1 (1.62 INT dogfood): `cycles --fix` on a project whose build OUTPUT is the drag-lint.exe running the check. The engine copied AS the demo's output exe must be refused dirty-baseline (F2039) AND the refusal must name the cause; the same dry run from the engine's own folder is the control.</summary>
/// <remarks>The runner's 7 Check lines -> 7 tests, 1:1: setup, C1 x2 (control, run first), S1 x3, S2. The engine builds the baseline itself (msbuild / dcc), and, as in the runner, the spawns are NOT put through the machine-wide dcc gate (a saturated machine would make the twin wait for the gate while the runner never does). Like the runner it passes as SKIPPED (every check recorded as passed with a SKIP detail) without rsvars.bat or without the Delphi 13 Win64 platform library. The project copy, the library copy and the index live in a scratch folder under the run root and are dropped with it. Category t4e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_REVMISC_cyclefix_self.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e1')]
  TDLT4e1V163RevmiscCyclefixSelfTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RevmiscCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4e.Dcc;

const
  ID_SETUP = 'setup: demo indexed';
  ID_C1_EXIT = 'C1 control: from the engine folder the dry run is exit 0 (the project builds)';
  ID_C1_HINT = 'C1 control: no self-output hint';
  ID_S1_REFUSED = 'S1 exit 1, refused dirty-baseline (F2039 on the running exe)';
  ID_S1_CAUSE = 'S1 the refusal names the cause: the output file is the drag-lint running this check';
  ID_S1_ADVICE = 'S1 ... and says what to do (run from a copy)';
  ID_S2 = 'S2 no source file written';
  HINT_RX = 'is the drag-lint running this check';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-18 TESTCONVCC: the platform library the runner copies (its -LibraryDb default); the twin SKIPs without it, as the runner does
  BUILD_TIMEOUT_S = '900';
  RUN_TIMEOUT_MS = 1_000_000;

/// <summary>The check ids in the runner's order.</summary>
/// <returns>The seven ids.</returns>
function Ids: TArray<string>;
begin
  Result:= [ID_SETUP, ID_C1_EXIT, ID_C1_HINT, ID_S1_REFUSED, ID_S1_CAUSE, ID_S1_ADVICE, ID_S2];
end;

/// <summary>SHA-256 of every .pas / .dpr / .dproj directly in pDir, by file name (the runner's Get-SrcHash).</summary>
/// <param name="pDir">The project copy.</param>
/// <returns>name=hash pairs joined with ';'.</returns>
function SrcHash(const pDir: string): string;
begin
  var Names: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir) do
    begin
      var Ext: string:= LowerCase(TPath.GetExtension(F));
      if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') then
        Names.Add(F);
    end;
    Names.Sort(TComparer<string>.Construct(
      function(const pL, pR: string): Integer
      begin
        Result:= CompareText(TPath.GetFileName(pL), TPath.GetFileName(pR));
      end));
    Result:= '';
    for var F: string in Names do
      Result:= Result + (if Result = '' then '' else ';') + TPath.GetFileName(F) + '=' + THashSHA2.GetHashStringFromFile(F);
  finally
    Names.Free;
  end;
end;


/// <param name="pEngine">The engine exe to run.</param>
/// <param name="pProj">The .dproj copy.</param>
/// <param name="pDb">The demo index.</param>
/// <param name="pLib">The library copy.</param>
/// <param name="pWork">Working folder.</param>
/// <param name="pOut">stdout and stderr, as 2&gt;&amp;1 | Out-String.</param>
/// <returns>The exit code.</returns>
function RunFix(const pEngine, pProj, pDb, pLib, pWork: string; out pOut: string): Integer;
begin
  var R: TDLProcResult:= TDLProcess.Run(pEngine, ['cycles', '--fix', '--project', pProj, '--db', pDb, '--unit', 'demogageport',
    '--platform', 'win64', '--library-db', pLib, '--build-timeout', BUILD_TIMEOUT_S, '--build-in-project'], pWork, RUN_TIMEOUT_MS);
  pOut:= R.Both;
  Result:= R.ExitCode;
end;

procedure TDLT4e1V163RevmiscCyclefixSelfTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if (not TT4eDcc.Available) or (not TFile.Exists(LIBRARY_DB)) then
  begin
    for var Id: string in Ids do
      FRec.Add(Id, True, 'SKIP: no rsvars.bat or no platform library');
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4e1revmisc');
  try
    var Eng: string:= TT3.Exe;
    var EngineDir: string:= TPath.GetDirectoryName(Eng);
    var Proj: string:= Fx.P('proj');
    TDirectory.CreateDirectory(Proj);
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('circular-demo')) do
    begin
      var Ext: string:= LowerCase(TPath.GetExtension(F));
      if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') then
        TFile.Copy(F, TPath.Combine(Proj, TPath.GetFileName(F)), True);
    end;
    var Dproj: string:= TPath.Combine(Proj, 'CircularDemo.dproj');
    var Lib: string:= Fx.P('library-copy.sqlite');
    TFile.Copy(LIBRARY_DB, Lib, True);
    var Db: string:= Fx.P('demo.sqlite');
    TDLProcess.Run(Eng, ['index', '--project', Dproj, '--db', Db], Fx.Work);
    FRec.Add(ID_SETUP, TFile.Exists(Db));
    var Before: string:= SrcHash(Proj);

    // --- C1 control first: from the engine's own folder the baseline builds ----
    var Txt: string;
    var Code: Integer:= RunFix(Eng, Dproj, Db, Lib, Fx.Work, Txt);
    FRec.Add(ID_C1_EXIT, Code = 0, 'exit ' + IntToStr(Code) + ': ' + Txt);
    FRec.Add(ID_C1_HINT, not ContainsText(Txt, HINT_RX), Txt);

    // --- S1: the engine IS the project's output exe ----
    var OutDir: string:= TPath.Combine(Proj, 'Win64\Debug');
    TDirectory.CreateDirectory(OutDir);
    for var F: string in TDirectory.GetFiles(EngineDir, '*.dll') do
      TFile.Copy(F, TPath.Combine(OutDir, TPath.GetFileName(F)), True);
    if TDirectory.Exists(TPath.Combine(EngineDir, 'rules')) then
      TDirectory.Copy(TPath.Combine(EngineDir, 'rules'), TPath.Combine(OutDir, 'rules'));
    var Self_: string:= TPath.Combine(OutDir, 'CircularDemo.exe');
    TFile.Copy(Eng, Self_, True);
    Code:= RunFix(Self_, Dproj, Db, Lib, Fx.Work, Txt);
    FRec.Add(ID_S1_REFUSED, (Code = 1) and ContainsText(Txt, 'dirty-baseline') and ContainsText(Txt, 'F2039'), 'exit ' + IntToStr(Code) + ': ' + Txt);
    FRec.Add(ID_S1_CAUSE, ContainsText(Txt, HINT_RX), Txt);
    FRec.Add(ID_S1_ADVICE, ContainsText(Txt, 'copy of the engine'), Txt);
    FRec.Add(ID_S2, SrcHash(Proj) = Before);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e1V163RevmiscCyclefixSelfTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e1V163RevmiscCyclefixSelfTest.T1RevmiscCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RevmiscCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e1V163RevmiscCyclefixSelfTest);

end.
