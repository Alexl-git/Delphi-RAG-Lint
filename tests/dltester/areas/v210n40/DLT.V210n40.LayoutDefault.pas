unit DLT.V210n40.LayoutDefault;

/// <summary>2.1 lane N40: installed layout v2 is the engine default. With DRAGLINT_LAYOUT unset the
/// %APPDATA%\drag-lint\drag-lint.json answers before the exe-side file; DRAGLINT_LAYOUT=v1 (and any
/// value but v2) keeps the flat v1 layout. A v2 engine that still reads an exe-side drag-lint.json
/// (no roaming file yet) says once per process, on stderr, to run `drag-lint manifest migrate
/// --apply`, and `manifest where --json` reports "migrationPending": true. It never moves, renames
/// or creates a manifest by itself.</summary>
/// <remarks>New test (no PowerShell runner). Category v210n40. Every run uses a private engine copy
/// in a scratch folder, a fake APPDATA and LOCALAPPDATA; DRAGLINT_MANIFEST and
/// DRAGLINT_MIGRATE_NOTED are cleared for the child. Each "no note" check has a positive control
/// (the same engine without the opt-out DOES print it). Environment variables are set in THIS
/// process around one child run and restored at once.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>Layout v2 default, the v1 opt-out and the migrate note.</summary>
  [TestFixture]
  [Category('v210n40')]
  TDLV210n40LayoutDefaultTest = class
  strict private
    FWhereDefault: string;
    FWhereV1: string;
    FWhereV3: string;
    FWherePending: string;
    FWherePendingV1: string;
    FNoteRun: TDLProcResult;
    FNoteRunV1: TDLProcResult;
    FNoteRunIso: TDLProcResult;
    FExeBefore: string;
    FExeAfter: string;
    FRoamingAfter: Boolean;
  public
    /// <summary>Builds the scratch engines and runs every child once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>DRAGLINT_LAYOUT unset: layout v2, the roaming manifest answers (origin appdata).</summary>
    [Test] procedure UnsetIsV2AndRoamingWins;
    /// <summary>DRAGLINT_LAYOUT=v1: layout v1, the exe-side manifest answers, the roaming one is ignored.</summary>
    [Test] procedure V1KeepsExeSide;
    /// <summary>An unknown value (v3) is not v2: the flat layout answers.</summary>
    [Test] procedure UnknownValueIsNotV2;
    /// <summary>Default v2, exe-side manifest, no roaming file: stderr names `manifest migrate --apply`.</summary>
    [Test] procedure ExeSideManifestGetsMigrateNote;
    /// <summary>... and nothing was moved: no roaming file, the exe-side file byte-identical.</summary>
    [Test] procedure NoteMovesNothing;
    /// <summary>DRAGLINT_LAYOUT=v1 on the same engine: no migrate note.</summary>
    [Test] procedure V1HasNoNote;
    /// <summary>An "isolated": true engine copy: no migrate note (it never reads %APPDATA%).</summary>
    [Test] procedure IsolatedHasNoNote;
    /// <summary>`manifest where --json`: migrationPending true under the default, false under v1.</summary>
    [Test] procedure WhereReportsPending;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.T2c4.Common,
  DLT.T4e4.Common;

const
  NOTE_TEXT = 'manifest migrate --apply';
  CHILD_TIMEOUT_MS = 120000;
  SECTIONS_EXE = '"indexes": { "sections": [ { "name": "FromExe", "include": ["src"] } ] }';
  SECTIONS_ROAM = '"indexes": { "sections": [ { "name": "FromAppData", "include": ["src"] } ] }';

{ Runs pExe in pCwd with the given NAME=VALUE pairs set for this one child, then restores them. }
function RunWithEnv(const pExe, pCwd: string; const pEnv: array of string; const pArgs: array of string): TDLProcResult;
var
  Saved: TArray<string>;
begin
  SetLength(Saved, Length(pEnv));
  for var I: Integer:= 0 to High(pEnv) do
  begin
    var Name: string:= pEnv[I].Substring(0, pEnv[I].IndexOf('='));
    Saved[I]:= GetEnvironmentVariable(Name);
    var Value: string:= pEnv[I].Substring(Name.Length + 1);
    if Value = '' then SetEnvironmentVariable(PChar(Name), nil)
    else SetEnvironmentVariable(PChar(Name), PChar(Value));
  end;
  try
    Result:= TDLProcess.Run(pExe, pArgs, pCwd, CHILD_TIMEOUT_MS);
  finally
    for var I: Integer:= 0 to High(pEnv) do
    begin
      var Name: string:= pEnv[I].Substring(0, pEnv[I].IndexOf('='));
      if Saved[I] = '' then SetEnvironmentVariable(PChar(Name), nil)
      else SetEnvironmentVariable(PChar(Name), PChar(Saved[I]));
    end;
  end;
end;

{ A string member of a JSON object path ('a' or 'a.b'), '' when absent or not JSON. }
function JsonText(const pJson, pPath: string): string;
begin
  Result:= '';
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if V <> nil then
    begin
      var Found: TJSONValue:= V.FindValue(pPath);
      if Found <> nil then Result:= Found.Value;
    end;
  finally
    V.Free;
  end;
end;

procedure TDLV210n40LayoutDefaultTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v210n40');
  try
    var Cwd: string:= Fx.P('work');
    TDirectory.CreateDirectory(Cwd);
    var Local: string:= Fx.P('local');
    TDirectory.CreateDirectory(Local);

    { engine A: exe-side manifest AND a roaming one }
    var EngA: string:= TT4.PrivateEngine(Fx, 'engA');
    Fx.Put('engA\src\Only.pas', 'unit Only;' + #13#10 + 'interface' + #13#10 + 'implementation' + #13#10 + 'end.' + #13#10);
    Fx.Put('engA\drag-lint.json', '{ "settings": { "maxJobs": 1 }, ' + SECTIONS_EXE + ' }');
    Fx.Put('roamA\drag-lint\drag-lint.json', '{ "settings": { "maxJobs": 1 }, ' + SECTIONS_ROAM + ' }');
    var EnvA: TArray<string>:= ['APPDATA=' + Fx.P('roamA'), 'LOCALAPPDATA=' + Local, 'DRAGLINT_MANIFEST=',
      'DRAGLINT_MIGRATE_NOTED=', 'DRAGLINT_NO_USER_DEFAULTS=1'];
    FWhereDefault:= RunWithEnv(EngA, Cwd, EnvA + ['DRAGLINT_LAYOUT='], ['manifest', 'where', '--json']).StdOut;
    FWhereV1     := RunWithEnv(EngA, Cwd, EnvA + ['DRAGLINT_LAYOUT=v1'], ['manifest', 'where', '--json']).StdOut;
    FWhereV3     := RunWithEnv(EngA, Cwd, EnvA + ['DRAGLINT_LAYOUT=v3'], ['manifest', 'where', '--json']).StdOut;

    { engine B: exe-side manifest, an empty roaming folder (an upgrade not migrated yet) }
    var EngB: string:= TT4.PrivateEngine(Fx, 'engB');
    Fx.Put('engB\src\Only.pas', 'unit Only;' + #13#10 + 'interface' + #13#10 + 'implementation' + #13#10 + 'end.' + #13#10);
    Fx.Put('engB\drag-lint.json', '{ "settings": { "maxJobs": 1 }, ' + SECTIONS_EXE + ' }');
    var RoamB: string:= Fx.P('roamB');
    TDirectory.CreateDirectory(RoamB);
    var ExeB: string:= TPath.Combine(ExtractFileDir(EngB), 'drag-lint.json');
    FExeBefore:= TFile.ReadAllText(ExeB);
    var EnvB: TArray<string>:= ['APPDATA=' + RoamB, 'LOCALAPPDATA=' + Local, 'DRAGLINT_MANIFEST=',
      'DRAGLINT_MIGRATE_NOTED=', 'DRAGLINT_NO_USER_DEFAULTS=1'];
    FNoteRun  := RunWithEnv(EngB, Cwd, EnvB + ['DRAGLINT_LAYOUT='], ['index', '--all', '--dry-run', '--json']);
    FNoteRunV1:= RunWithEnv(EngB, Cwd, EnvB + ['DRAGLINT_LAYOUT=v1'], ['index', '--all', '--dry-run', '--json']);
    FWherePending  := RunWithEnv(EngB, Cwd, EnvB + ['DRAGLINT_LAYOUT='], ['manifest', 'where', '--json']).StdOut;
    FWherePendingV1:= RunWithEnv(EngB, Cwd, EnvB + ['DRAGLINT_LAYOUT=v1'], ['manifest', 'where', '--json']).StdOut;
    FExeAfter:= if TFile.Exists(ExeB) then TFile.ReadAllText(ExeB) else '<absent>';
    FRoamingAfter:= TFile.Exists(TPath.Combine(RoamB, 'drag-lint\drag-lint.json'));

    { engine C: isolated exe-side manifest, empty roaming folder }
    var EngC: string:= TT4.PrivateEngine(Fx, 'engC');
    Fx.Put('engC\src\Only.pas', 'unit Only;' + #13#10 + 'interface' + #13#10 + 'implementation' + #13#10 + 'end.' + #13#10);
    Fx.Put('engC\drag-lint.json', '{ "isolated": true, "settings": { "maxJobs": 1 }, ' + SECTIONS_EXE + ' }');
    FNoteRunIso:= RunWithEnv(EngC, Cwd, EnvB + ['DRAGLINT_LAYOUT='], ['index', '--all', '--dry-run', '--json']);
  finally
    Fx.Free;
  end;
end;

procedure TDLV210n40LayoutDefaultTest.UnsetIsV2AndRoamingWins;
begin
  Assert.AreEqual('v2', JsonText(FWhereDefault, 'layout'), FWhereDefault);
  Assert.AreEqual('appdata', JsonText(FWhereDefault, 'manifest.origin'), FWhereDefault);
end;

procedure TDLV210n40LayoutDefaultTest.V1KeepsExeSide;
begin
  Assert.AreEqual('v1', JsonText(FWhereV1, 'layout'), FWhereV1);
  Assert.AreEqual('exe-dir', JsonText(FWhereV1, 'manifest.origin'), FWhereV1);
end;

procedure TDLV210n40LayoutDefaultTest.UnknownValueIsNotV2;
begin
  Assert.AreEqual('v1', JsonText(FWhereV3, 'layout'), FWhereV3);
  Assert.AreEqual('exe-dir', JsonText(FWhereV3, 'manifest.origin'), FWhereV3);
end;

procedure TDLV210n40LayoutDefaultTest.ExeSideManifestGetsMigrateNote;
begin
  Assert.IsTrue(FNoteRun.StdOut.Contains('FromExe'), 'the exe-side manifest still answers: ' + FNoteRun.StdOut);
  Assert.IsTrue(FNoteRun.StdErr.Contains(NOTE_TEXT), 'stderr: ' + FNoteRun.StdErr);
end;

procedure TDLV210n40LayoutDefaultTest.NoteMovesNothing;
begin
  Assert.IsFalse(FRoamingAfter, 'a roaming drag-lint.json was created');
  Assert.AreEqual(FExeBefore, FExeAfter, 'the exe-side drag-lint.json changed');
end;

procedure TDLV210n40LayoutDefaultTest.V1HasNoNote;
begin
  Assert.IsTrue(FNoteRunV1.StdOut.Contains('FromExe'), FNoteRunV1.StdOut);
  Assert.IsFalse(FNoteRunV1.StdErr.Contains(NOTE_TEXT), 'stderr: ' + FNoteRunV1.StdErr);
end;

procedure TDLV210n40LayoutDefaultTest.IsolatedHasNoNote;
begin
  Assert.IsTrue(FNoteRunIso.StdOut.Contains('FromExe'), FNoteRunIso.StdOut);
  Assert.IsFalse(FNoteRunIso.StdErr.Contains(NOTE_TEXT), 'stderr: ' + FNoteRunIso.StdErr);
end;

procedure TDLV210n40LayoutDefaultTest.WhereReportsPending;
begin
  Assert.AreEqual('true', JsonText(FWherePending, 'migrationPending'), FWherePending);
  Assert.AreEqual('false', JsonText(FWherePendingV1, 'migrationPending'), FWherePendingV1);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210n40LayoutDefaultTest);

end.
