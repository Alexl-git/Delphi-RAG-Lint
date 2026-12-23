unit DLT.V240MigrateNote24.NoteOnce;

/// <summary>2.4 lane MIGRATENOTE24: a v2 engine that still reads an exe-side drag-lint.json prints
/// the "manifest migrate --apply" note once per manifest per machine (a marker under
/// %LOCALAPPDATA%\drag-lint), not on every command. A different pending manifest still prints it
/// once (positive control); `manifest where --json` keeps reporting migrationPending.</summary>
/// <remarks>Category v240migratenote24. Private engine copies, fake APPDATA and LOCALAPPDATA;
/// DRAGLINT_MANIFEST and DRAGLINT_MIGRATE_NOTED cleared for each child (so every child is a
/// fresh process tree, like a new shell).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>Migrate note shown once, not per run.</summary>
  [TestFixture]
  [Category('v240migratenote24')]
  TDLV240MigrateNoteOnceTest = class
  strict private
    FRun1: TDLProcResult;
    FRun2: TDLProcResult;
    FRun3: TDLProcResult;
    FOtherRun: TDLProcResult;
    FWhere: string;
  public
    /// <summary>Runs every child once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Control: the first run of a pending manifest prints the note.</summary>
    [Test] procedure FirstRunPrintsNote;
    /// <summary>The second and third runs (new process trees) stay quiet.</summary>
    [Test] procedure LaterRunsAreQuiet;
    /// <summary>Control: another pending manifest on the same machine prints once.</summary>
    [Test] procedure OtherManifestStillPrints;
    /// <summary>The migration stays pending (the note is silenced, the state is not).</summary>
    [Test] procedure StillReportedPending;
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
  SRC_UNIT = 'unit Only;' + #13#10 + 'interface' + #13#10 + 'implementation' + #13#10 + 'end.' + #13#10;
  MANIFEST_TEXT = '{ "settings": { "maxJobs": 1 }, "indexes": { "sections": [ { "name": "FromExe", "include": ["src"] } ] } }';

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
    if Value = '' then begin SetEnvironmentVariable(PChar(Name), nil); end
    else begin SetEnvironmentVariable(PChar(Name), PChar(Value)); end;
  end;
  try
    Result:= TDLProcess.Run(pExe, pArgs, pCwd, CHILD_TIMEOUT_MS);
  finally
    for var I: Integer:= 0 to High(pEnv) do
    begin
      var Name: string:= pEnv[I].Substring(0, pEnv[I].IndexOf('='));
      if Saved[I] = '' then begin SetEnvironmentVariable(PChar(Name), nil); end
      else begin SetEnvironmentVariable(PChar(Name), PChar(Saved[I])); end;
    end;
  end;
end;

procedure TDLV240MigrateNoteOnceTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v240migratenote24');
  try
    var Cwd: string:= Fx.P('work');
    TDirectory.CreateDirectory(Cwd);
    var Local: string:= Fx.P('local');
    TDirectory.CreateDirectory(Local);
    var Roam: string:= Fx.P('roam');
    TDirectory.CreateDirectory(Roam);
    var Env: TArray<string>:= ['APPDATA=' + Roam, 'LOCALAPPDATA=' + Local, 'DRAGLINT_MANIFEST=',
      'DRAGLINT_MIGRATE_NOTED=', 'DRAGLINT_NO_USER_DEFAULTS=1', 'DRAGLINT_LAYOUT='];
    var Args: TArray<string>:= ['index', '--all', '--dry-run', '--json'];

    var EngA: string:= TT4.PrivateEngine(Fx, 'engA');
    Fx.Put('engA\src\Only.pas', SRC_UNIT);
    Fx.Put('engA\drag-lint.json', MANIFEST_TEXT);
    FRun1:= RunWithEnv(EngA, Cwd, Env, Args);
    FRun2:= RunWithEnv(EngA, Cwd, Env, Args);
    FRun3:= RunWithEnv(EngA, Cwd, Env, ['query', '--help']);
    FWhere:= RunWithEnv(EngA, Cwd, Env, ['manifest', 'where', '--json']).StdOut;

    var EngB: string:= TT4.PrivateEngine(Fx, 'engB');
    Fx.Put('engB\src\Only.pas', SRC_UNIT);
    Fx.Put('engB\drag-lint.json', MANIFEST_TEXT);
    FOtherRun:= RunWithEnv(EngB, Cwd, Env, Args);
  finally
    Fx.Free;
  end;
end;

procedure TDLV240MigrateNoteOnceTest.FirstRunPrintsNote;
begin
  Assert.IsTrue(FRun1.StdOut.Contains('FromExe'), FRun1.StdOut);
  Assert.IsTrue(FRun1.StdErr.Contains(NOTE_TEXT), 'stderr: ' + FRun1.StdErr);
end;

procedure TDLV240MigrateNoteOnceTest.LaterRunsAreQuiet;
begin
  Assert.IsTrue(FRun2.StdOut.Contains('FromExe'), FRun2.StdOut);
  Assert.IsFalse(FRun2.StdErr.Contains(NOTE_TEXT), 'run 2 stderr: ' + FRun2.StdErr);
  Assert.IsFalse(FRun3.StdErr.Contains(NOTE_TEXT), 'run 3 stderr: ' + FRun3.StdErr);
end;

procedure TDLV240MigrateNoteOnceTest.OtherManifestStillPrints;
begin
  Assert.IsTrue(FOtherRun.StdErr.Contains(NOTE_TEXT), 'stderr: ' + FOtherRun.StdErr);
end;

procedure TDLV240MigrateNoteOnceTest.StillReportedPending;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FWhere);
  try
    Assert.IsNotNull(V, FWhere);
    var F: TJSONValue:= V.FindValue('migrationPending');
    Assert.IsTrue(Assigned(F) and SameText(F.Value, 'true'), FWhere);
  finally
    V.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240MigrateNoteOnceTest);

end.