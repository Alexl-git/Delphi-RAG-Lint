unit DLT.T4cs3.NoManifestWarning;

/// <summary>Twin of run_no_manifest_warning.ps1: the 1.52.2 no-config warning: an engine copy with no drag-lint.json beside it, none in the APPDATA drag-lint folder, no DRAGLINT_MANIFEST and no .drag-lint.json above the working directory prints ONE stderr warning naming the exe-side path and the working directory the upward walk started from (A); --quiet prints none (B); a drag-lint.json beside the engine silences it (C).</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (ids = the runner Check names). Engine copy = only the .exe and .dll files, as the runner copies; the spawned child gets APPDATA = the scratch folder and no DRAGLINT_MANIFEST (process environment set around the calls and restored in a finally). Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_no_manifest_warning.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3NoManifestWarningTest = class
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
    procedure T1NoManifestWarningCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T4cs3.Common;

const
  ID_A1 = 'A1 warns once without any config';
  ID_A2 = 'A2 names the exe-side manifest path';
  ID_A3 = 'A3 names where the .drag-lint.json walk started';
  ID_B1 = 'B1 --quiet: no warning';
  ID_C1 = 'C1 control: a manifest beside the engine silences it';
  WARN_RE = 'no drag-lint\.json found';

/// <summary>Runs the engine copy with APPDATA and DRAGLINT_MANIFEST isolated; returns stderr.</summary>
function Invoke(const pEng, pCwd, pAppData: string; const pArgs: array of string): string;
begin
  var OldApp: string:= System.SysUtils.GetEnvironmentVariable('APPDATA');
  var OldMan: string:= System.SysUtils.GetEnvironmentVariable('DRAGLINT_MANIFEST');
  SetEnvironmentVariable('APPDATA', PChar(pAppData));
  SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
  try
    Result:= TDLProcess.Run(pEng, pArgs, pCwd).StdErr;
  finally
    SetEnvironmentVariable('APPDATA', PChar(OldApp));
    if OldMan <> '' then
      SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(OldMan));
  end;
end;


procedure TDLT4cs3NoManifestWarningTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3nomanifest');
  try
    var EngDir: string:= Fx.P('engine');
    var Cwd: string:= Fx.P('work');
    var AppData: string:= Fx.P('appdata');
    TDirectory.CreateDirectory(EngDir);
    TDirectory.CreateDirectory(Cwd);
    TDirectory.CreateDirectory(AppData);
    var SrcDir: string:= ExtractFileDir(TT4cs3.EngineExePath);
    for var F: string in TDirectory.GetFiles(SrcDir) do
      if MatchText(ExtractFileExt(F), ['.exe', '.dll']) then
        TFile.Copy(F, EngDir + '\' + ExtractFileName(F), True);
    var Eng: string:= EngDir + '\drag-lint.exe';
    var Err: string:= Invoke(Eng, Cwd, AppData, ['resolve-dbs', '--platform', 'win32']);
    FRec.Add(ID_A1, TRegEx.Matches(Err, WARN_RE).Count = 1, Err);
    FRec.Add(ID_A2, Err.Contains(EngDir + '\drag-lint.json'), Err);
    FRec.Add(ID_A3, Err.Contains(Cwd), Err);
    Err:= Invoke(Eng, Cwd, AppData, ['resolve-dbs', '--platform', 'win32', '--quiet']);
    FRec.Add(ID_B1, not TT4cs3.Rx(Err, WARN_RE), Err);
    TFile.WriteAllText(EngDir + '\drag-lint.json', '{ "indexes": { "sections": [] } }', TEncoding.ASCII);
    Err:= Invoke(Eng, Cwd, AppData, ['resolve-dbs', '--platform', 'win32']);
    FRec.Add(ID_C1, not TT4cs3.Rx(Err, WARN_RE), Err);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3NoManifestWarningTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3NoManifestWarningTest.T1NoManifestWarningCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NoManifestWarningCheck', [
    ID_A1,
    ID_A2,
    ID_A3,
    ID_B1,
    ID_C1]);
  TDUnitX.RegisterTestFixture(TDLT4cs3NoManifestWarningTest);

end.