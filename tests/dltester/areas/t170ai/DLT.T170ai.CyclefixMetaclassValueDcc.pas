unit DLT.T170ai.CyclefixMetaclassValueDcc;

/// <summary>Twin of run_cyclefix_metaclass_value_dcc.ps1 (lane 150 CY2 / CY1, spec 2026-11-09-cy-7b-metaclass-value): a class of the cycle
/// passed as a VALUE (System.Classes.RegisterClass(TMvJob)) across the edge mvapp -> mvjob is cut by the metaclass hand-over (the leaf
/// declares MvJobClass: TPersistentClass), `--fix --apply` applies it behind a real dcc gate, the applied copy builds and prints the
/// same, and the controls (no value use; the value passed in an initialization section) refuse or cut as the runner expects.</summary>
/// <remarks>Check for check with the runner (14 checks: m0.1 m0.2 m1 m2.1 m2.2 m3.1..m3.5 pc1a pc1b k1 k2). Every msbuild runs through
/// TT4e6.GatedBat, the gated `--fix --apply` through TT4eDcc.GatedRun, the other engine calls through the engine exe (TT4e6Fx.Run) in a
/// scratch copy of tests\fixtures\cyclefix\metaclassvalue. A SKIP of the runner (no rsvars.bat / no platform library DB) passes every
/// test with its SKIP text. Category t170ai.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_metaclass_value_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ai')]
  TDLT170aiCyclefixMetaclassValueDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T170aiCyclefixMetaclassValueDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e6.Common,
  DLT.T170ai.Common;

type
  /// <summary>New-Proj's result: a private patched copy of the fixture and its DB.</summary>
  TMvProj = record
    Root: string;
    Dproj: string;
    Db: string;
  end;

const
  FIXTURE = 'tests\fixtures\cyclefix\metaclassvalue';
  NAME = 'MetaclassValue';
  C_M01 = 'm0.1 the untouched fixture builds';
  C_M02 = 'm0.2 it prints [mv] TMvJob';
  C_M1 = 'm1 cycles finds mvjob <-> mvapp';
  C_M21 = 'm2.1 the plan cuts mvapp -> mvjob by metaclass hand-over';
  C_M22 = 'm2.2 the leaf declares MvJobClass: TPersistentClass and uses System.Classes';
  C_M31 = 'm3.1 --fix --apply: exit 0 (the dcc gate passed)';
  C_M32 = 'm3.2 MvApp passes MvJobClass and no longer uses MvJob';
  C_M33 = 'm3.3 the applied copy builds (independent msbuild)';
  C_M34 = 'm3.4 stdout byte-identical to the untouched build';
  C_M35 = 'm3.5 no cycle after a re-index';
  C_PC1A = 'pc1a it still compiles';
  C_PC1B = 'pc1b its stdout DIFFERS (the compare has teeth)';
  C_K1 = 'k1 without the value use the plan cuts an edge and names no MvApp.pas:20 refusal';
  C_K2 = 'k2 the value passed in MvApp''s initialization: refused init-order, no metaclass hand-over';
  DETAIL_MAX = 300;
  BUILD_TIMEOUT = '1800';

function Ids: TArray<string>;
begin
  Result:= [C_M01, C_M02, C_M1, C_M21, C_M22, C_M31, C_M32, C_M33, C_M34, C_M35, C_PC1A, C_PC1B, C_K1, C_K2];
end;

/// <summary>New-Proj: a private copy of the fixture, patched by pEditApp / pEditJob when given, indexed.</summary>
function NewProj(pFx: TT4e6Fx; var pN: Integer; const pAnchor, pTo: string): TMvProj;
begin
  Inc(pN);
  Result.Root:= pFx.P('p' + pN.ToString);
  TT170ai.CopyFixture(FIXTURE, Result.Root);
  if pAnchor <> '' then
    TT170ai.EditText(TPath.Combine(Result.Root, 'MvApp.pas'), pAnchor, pTo);
  Result.Dproj:= TPath.Combine(Result.Root, NAME + '.dproj');
  Result.Db:= Result.Root + '.sqlite';
  pFx.IndexProject(Result.Dproj, Result.Db);
end;

function Cli(pFx: TT4e6Fx; const pArgs: array of string): string;
begin
  pFx.OutOnly:= True;
  try
    Result:= pFx.Run(pArgs).Out;
  finally
    pFx.OutOnly:= False;
  end;
end;

procedure TDLT170aiCyclefixMetaclassValueDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT170ai.CanRun then
  begin
    FSkip:= 'SKIP: no rsvars.bat or no platform library DB';
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170aimetaclass');
  try
    try
      var N: Integer:= 0;
      var Errs: string;
      var Lib: string:= TT170ai.LibraryDb;
      var B: TMvProj:= NewProj(Fx, N, '', '');
      var Ok: Boolean:= TT170ai.Build(Fx, B.Root, B.Dproj, Errs);
      FRec.Add(C_M01, Ok, Errs);
      var Out0: string:= TT170ai.ProgramOut(B.Root, NAME);
      FRec.Add(C_M02, C4Rx(Out0, '\[mv\] TMvJob'), Out0);

      var P: TMvProj:= NewProj(Fx, N, '', '');
      var C: string:= Cli(Fx, ['cycles', '--db', P.Db]);
      FRec.Add(C_M1, C4Rx(C, '\[2 units\] (mvjob <-> mvapp|mvapp <-> mvjob)'), C);
      var Plan: string:= Cli(Fx, ['cycles', '--plan', '--db', P.Db, '--library-db', Lib]);
      FRec.Add(C_M21, C4Rx(Plan, 'Cut the edge `mvapp -> mvjob` by \*\*metaclass hand-over\*\*') and not C4Rx(Plan, 'refused: edge-still-used'), Plan);
      FRec.Add(C_M22, C4Rx(Plan, '(?m)^  MvJobClass: TPersistentClass;') and C4Rx(Plan, '(?s)unit MvJob\.Untangle;.*uses\s+System\.Classes;'), Plan);
      var F: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['cycles', '--fix', '--apply', '--no-backup', '--build-timeout',
        BUILD_TIMEOUT, '--project', P.Dproj, '--db', P.Db, '--library-db', Lib], Fx.Work);
      FRec.Add(C_M31, F.ExitCode = 0, 'exit=' + F.ExitCode.ToString + ' ' + Copy(F.StdOut, 1, DETAIL_MAX));
      var App: string:= TFile.ReadAllText(TPath.Combine(P.Root, 'MvApp.pas'), TEncoding.ASCII);
      FRec.Add(C_M32, C4Rx(App, 'RegisterClass\(MvJobClass\);') and not C4Rx(App, '(?m)\bMvJob;'), App);
      Ok:= TT170ai.Build(Fx, P.Root, P.Dproj, Errs);
      FRec.Add(C_M33, Ok, Errs);
      var Out1: string:= TT170ai.ProgramOut(P.Root, NAME);
      FRec.Add(C_M34, (Out0 <> AI_NO_EXE) and (Out1 = Out0), 'before=[' + Out0 + '] after=[' + Out1 + ']');
      Fx.Run(['index', '--project', P.Dproj, '--db', P.Db, '--library-db', Lib]);
      var C1: string:= Cli(Fx, ['cycles', '--db', P.Db]);
      FRec.Add(C_M35, C4Rx(C1, 'No circular unit dependencies found\.'), C1);

      TT170ai.EditText(TPath.Combine(P.Root, 'MvJob.pas'), '  MvJobClass := TMvJob;'#10, '');
      Ok:= TT170ai.Build(Fx, P.Root, P.Dproj, Errs);
      FRec.Add(C_PC1A, Ok, Errs);
      var OutC: string:= TT170ai.ProgramOut(P.Root, NAME);
      FRec.Add(C_PC1B, (OutC <> AI_NO_EXE) and (OutC <> Out0), 'after=[' + OutC + ']');

      var K: TMvProj:= NewProj(Fx, N, '  RegisterClass(TMvJob);'#10, '');
      var Kp: string:= Cli(Fx, ['cycles', '--plan', '--db', K.Db, '--library-db', Lib]);
      FRec.Add(C_K1, C4Rx(Kp, '\*\*cut by this plan\*\*') and not C4Rx(Kp, '`MvApp\.pas:20`'), Kp);
      var K2: TMvProj:= NewProj(Fx, N, #10'end.', #10'initialization'#10'  RegisterClass(TMvJob);'#10#10'end.');
      var Kp2: string:= Cli(Fx, ['cycles', '--plan', '--db', K2.Db, '--library-db', Lib]);
      FRec.Add(C_K2, C4Rx(Kp2, 'refused: init-order') and not C4Rx(Kp2, '\*\*metaclass hand-over\*\*'), Kp2);
    except
      on E: Exception do
        TT4e6.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170aiCyclefixMetaclassValueDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170aiCyclefixMetaclassValueDccTest.T170aiCyclefixMetaclassValueDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T170aiCyclefixMetaclassValueDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170aiCyclefixMetaclassValueDccTest);

end.
