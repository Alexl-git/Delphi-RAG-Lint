unit DLT.V315reporest.Base;

/// <summary>What the v315reporest fixtures share: a copy of tests\fixtures\fieldrepo\rest315 with a repository that knows the
/// table PARTS, and the engine run over it.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>Base class of the fixtures; not registered itself.</summary>
  TDLV315RestBase = class
  strict protected
    FDir: string;
    FRepo: string;
    function RunRepo(const pArgs: array of string): TDLRunResult;
    function Scalar(const pSql: string): string;
    procedure Exec(const pSql: string);
  public
    /// <summary>A copy of the forms and a repository with the table.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
  end;

implementation

uses
  System.IOUtils,
  System.Variants,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.Paths,
  DLT.WorkDir;

procedure TDLV315RestBase.Setup;
var
  VR: TDLRunResult;
begin
  FDir := TDLWorkDir.New('v315reporest');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\rest315'), FDir);
  FRepo := TPath.Combine(FDir, 'r.sqlite');
  VR := RunRepo(['init']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VR := RunRepo(['seed-fb', '--ddl', 'parts.sql', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
end;

procedure TDLV315RestBase.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV315RestBase.RunRepo(const pArgs: array of string): TDLRunResult;
var
  VArgs: TArray<string>;
  VArg: string;
begin
  VArgs := ['repo'];
  for VArg in pArgs do
    VArgs := VArgs + [VArg];
  Result := TDLEngine.Run(VArgs + ['--repo', FRepo], FDir);
end;

function TDLV315RestBase.Scalar(const pSql: string): string;
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(FRepo, True);
  try
    Result := VarToStr(VConn.ExecSQLScalar(pSql));
  finally
    VConn.Free;
  end;
end;

procedure TDLV315RestBase.Exec(const pSql: string);
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(FRepo, False);
  try
    VConn.ExecSQL(pSql);
  finally
    VConn.Free;
  end;
end;

end.
