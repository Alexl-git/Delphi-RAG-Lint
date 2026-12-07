unit DLT.T4ds5.ThirdpartyHeadGuard;

/// <summary>Twin of run_thirdparty_head_guard.ps1: build\check-thirdparty-head.ps1 over a scratch git repo with a tracked third_party\dll-win64\x.dll: clean -> exit 0, a drifted BPL is ignored, a drifted DLL -> exit 1 naming the file and both sizes (positive control), DRAGLINT_ALLOW_DLL_DRIFT=1 -> exit 0 with WARNING, a deleted DLL -> exit 1, a non-work-tree root -> exit 2.</summary>
/// <remarks>7 runner checks -> 7 tests, 1:1 (ids = the runner Check names). Spawns pwsh and git (no engine). The scratch repo is under the TC4Fx work folder, so the "not a work tree" root is a plain scratch folder instead of the runner's TEMP root. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_thirdparty_head_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5ThirdpartyHeadGuardTest = class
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
    procedure T1GuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T4ds5.Common;

const
  IDS: array[0..6] of string = (
    'clean tree exits 0',
    'drifted BPL is ignored',
    'POSITIVE CONTROL: drifted DLL exits 1',
    'drift names the file and both sizes',
    'override exits 0 with WARNING',
    'deleted DLL exits 1',
    'not a work tree exits 2');
  ENV_DRIFT = 'DRAGLINT_ALLOW_DLL_DRIFT';
  EXIT_OK = 0;
  EXIT_DRIFT = 1;
  EXIT_NOT_TREE = 2;
  DLL_BASE: array[0..3] of Byte = (1, 2, 3, 4);
  BPL_BASE: array[0..0] of Byte = (1);
  BPL_DRIFT: array[0..1] of Byte = (9, 9);
  DLL_DRIFT: array[0..2] of Byte = (9, 9, 9);

function ToBytes(const pItems: array of Byte): TBytes;
begin
  SetLength(Result, Length(pItems));
  for var I: Integer:= 0 to High(pItems) do
    Result[I]:= pItems[I];
end;

function RunGuard(const pScript, pRoot: string; out pOut: string): Integer;
begin
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', pScript, '-Root', pRoot]);
  pOut:= R.Both;
  Result:= R.ExitCode;
end;

procedure Git(const pRoot: string; const pArgs: array of string);
begin
  TDLProcess.Run('git.exe', pArgs, pRoot);
end;

procedure TDLT4ds5ThirdpartyHeadGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5headguard');
  SetEnvironmentVariable(ENV_DRIFT, nil);
  try
    var Script: string:= TDLPaths.Repo('build\check-thirdparty-head.ps1');
    var Root: string:= Fx.P('repo');
    var Dll: string:= TPath.Combine(Root, 'third_party\dll-win64\x.dll');
    var Bpl: string:= TPath.Combine(Root, 'third_party\dll-win64\p.bpl');
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Dll));
    Git(Root, ['init', '-q']);
    Git(Root, ['config', 'user.email', 't@t']);
    Git(Root, ['config', 'user.name', 't']);
    TFile.WriteAllBytes(Dll, ToBytes(DLL_BASE));
    TFile.WriteAllBytes(Bpl, ToBytes(BPL_BASE));
    Git(Root, ['add', '-A']);
    Git(Root, ['commit', '-qm', 'base']);
    var Out1: string;
    var C: Integer:= RunGuard(Script, Root, Out1);
    FRec.Add(IDS[0], C = EXIT_OK, Out1);
    TFile.WriteAllBytes(Bpl, ToBytes(BPL_DRIFT));
    C:= RunGuard(Script, Root, Out1);
    FRec.Add(IDS[1], C = EXIT_OK, Out1);
    TFile.WriteAllBytes(Dll, ToBytes(DLL_DRIFT));
    C:= RunGuard(Script, Root, Out1);
    FRec.Add(IDS[2], C = EXIT_DRIFT, Out1);
    FRec.Add(IDS[3], TT5.Rx(Out1, 'dll-win64/x\.dll\s+working=3 B\s+HEAD=4 B'), Out1);
    SetEnvironmentVariable(ENV_DRIFT, '1');
    C:= RunGuard(Script, Root, Out1);
    FRec.Add(IDS[4], (C = EXIT_OK) and TT5.Rx(Out1, 'WARNING'), Out1);
    SetEnvironmentVariable(ENV_DRIFT, nil);
    TFile.Delete(Dll);
    C:= RunGuard(Script, Root, Out1);
    FRec.Add(IDS[5], C = EXIT_DRIFT, Out1);
    var Plain: string:= Fx.P('plain');
    TDirectory.CreateDirectory(Plain);
    C:= RunGuard(Script, Plain, Out1);
    FRec.Add(IDS[6], C = EXIT_NOT_TREE, Out1);
  finally
    SetEnvironmentVariable(ENV_DRIFT, nil);
    Fx.Free;
  end;
end;

procedure TDLT4ds5ThirdpartyHeadGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5ThirdpartyHeadGuardTest.T1GuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1GuardCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5ThirdpartyHeadGuardTest);

end.
