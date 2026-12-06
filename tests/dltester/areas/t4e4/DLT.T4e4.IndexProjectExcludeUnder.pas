unit DLT.T4e4.IndexProjectExcludeUnder;

/// <summary>Twin of run_index_project_exclude_under.ps1 (owner ruling OQ4, v151 EXCL): `index --project X.dproj --exclude-under DIR` prunes library walks only; under --project a closure unit below DIR stays indexed and the run names it in a NOTE.</summary>
/// <remarks>7 runner checks -> 7 tests, 1:1. The runner's _manifest_common.ps1 prologue (copy the dlls beside the exe, FATAL when the exe is missing) is not a Check: the twin raises on a missing engine and never copies into the engine folder. Scratch is a TDLWorkDir folder; every DB is a scratch DB. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_project_exclude_under.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4IndexProjectExcludeUnderTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1IndexProjectExcludeUnderCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.T4e4.Common;

const
  KEYS: array[0..6] of string = (
  'E1',
  'E2',
  'E3',
  'E4',
  'E5',
  'E6',
  'E7');
  CHECKS: array[0..6] of string = (
  'POSITIVE CONTROL: without the flag both lib units are indexed',
  'OQ4: closure unit under the excluded root is STILL indexed',
  'OQ4: the run names the kept unit in a NOTE',
  'sibling prefix libx (not under lib\) is not counted as kept',
  'sibling prefix libx still indexed',
  'project file still indexed',
  '--rebuild with the flag still indexes LibU.pas');

function Files(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= TT4.Both(pFx, ['sql', '--db', pDb, '--query', 'select path from files']);
end;

/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4IndexProjectExcludeUnderTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4IndexProjectExcludeUnderTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4indexprojectexcludeunder');
  try
    Fx.Put('lib\LibU.pas', TT4.L(['unit LibU;', 'interface', 'procedure LibProc;', 'implementation', 'procedure LibProc; begin end;', 'end.']));
    Fx.Put('libx\LibX.pas', TT4.L(['unit LibX;', 'interface', 'procedure LibXProc;', 'implementation', 'procedure LibXProc; begin end;', 'end.']));
    Fx.Put('app\App.dpr', TT4.L(['program App;', 'uses LibU, LibX;', 'begin', ' LibProc;', ' LibXProc;', 'end.']));
    Fx.Put('app\App.dproj', '<?xml version="1.0" encoding="utf-8"?><Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>App.dpr</MainSource>' +
      '<DCC_UnitSearchPath>..\lib;..\libx;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup><ItemGroup><DelphiCompile Include="App.dpr"><MainSource>MainSource</MainSource></DelphiCompile></ItemGroup></Project>');
    var Proj: string:= Fx.P('app\App.dproj');
    var Plain: string:= Fx.P('plain.sqlite');
    TT4.Both(Fx, ['index', '--project', Proj, '--db', Plain]);
    var T: string:= Files(Fx, Plain);
    Chk('E1', C4Rx(T, 'LibU\.pas') and C4Rx(T, 'LibX\.pas'), T);
    var Ex: string:= Fx.P('ex.sqlite');
    var Run: string:= TT4.Both(Fx, ['index', '--project', Proj, '--db', Ex, '--exclude-under', Fx.P('lib')]);
    T:= Files(Fx, Ex);
    Chk('E2', C4Rx(T, 'LibU\.pas'), T);
    Chk('E3', C4Rx(Run, 'NOTE: --exclude-under[\s\S]*LibU\.pas'), Run);
    Chk('E4', C4Rx(Run, 'Kept 1 file\(s\) under an excluded root'), Run);
    Chk('E5', C4Rx(T, 'LibX\.pas'), T);
    Chk('E6', C4Rx(Files(Fx, Ex), 'App\.dpr'), 'App.dpr not in the files table');
    TT4.Both(Fx, ['index', '--project', Proj, '--db', Plain, '--rebuild', '--exclude-under', Fx.P('lib')]);
    Chk('E7', C4Rx(Files(Fx, Plain), 'LibU\.pas'), 'LibU.pas not in the files table after --rebuild');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4IndexProjectExcludeUnderTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4IndexProjectExcludeUnderTest.T1IndexProjectExcludeUnderCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1IndexProjectExcludeUnderCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4IndexProjectExcludeUnderTest);

end.