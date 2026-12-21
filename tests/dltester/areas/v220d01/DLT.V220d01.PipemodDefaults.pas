unit DLT.V220d01.PipemodDefaults;

/// <summary>2.2 row D01: the data-module defaults of SPEC Q1-Q4 are stated in the help and pinned by tests.</summary>
/// <remarks>Q1: no `data` verb names an existing database (a file) or a non-empty folder as a write target; the help says
/// that `data import` (later) writes only into a NEW or job-owned target. Q3: `data modules` names every known kind with
/// its status from a table (paradox stays experimental). Q4: the BDE-missing refusal is pinned by T03 of the Paradox
/// fixture set (tests\pipemod\fixtures\paradox\PdxTests.dpr); here the test only checks that it is still there. Q2
/// (--via-modules stays opt-in) is a statement in the wiki and the registry entry, not a behaviour to test. The runs happen
/// once, in the fixture set-up; category v220d01.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Help lines, the status table of `data modules` and the refusal of an existing target.</summary>
  [TestFixture]
  [Category('v220d01')]
  TDLV220D01PipemodDefaultsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the verbs once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>H1 the help names `data import` as later and only into a NEW or job-owned target; M1 paradox is
    /// experimental in the status table; M2 csv is experimental; M3 positive control: fake is test-only (the table is
    /// not a constant "experimental"); X1 export to an existing file is refused E_TARGET_NOT_NEW with exit 2; X2 that
    /// file is byte-identical afterwards; X3 an existing non-empty folder is refused the same way; X4 positive control:
    /// a NEW folder is not refused for being an existing target; Q4 the BDE-missing test of the Paradox set exists.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure PipemodDefaultsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths;

const
  HELP_IMPORT = 'import (later) only into a NEW or job-owned target';
  REFUSAL = 'E_TARGET_NOT_NEW';
  PDX_TESTS = 'tests\pipemod\fixtures\paradox\PdxTests.dpr';
  PDX_T03 = 'T03 BDE missing (probe key absent) = E_DRIVER_MISSING';

function StatusOf(const pJson, pKind: string): string;
begin
  Result:= '';
  var P: Integer:= Pos('"kind":"' + pKind + '","status":"', pJson);
  if P > 0 then
  begin
    P:= P + Length('"kind":"' + pKind + '","status":"');
    Result:= Copy(pJson, P, Pos('"', Copy(pJson, P, MaxInt)) - 1);
  end;
end;

procedure TDLV220D01PipemodDefaultsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v220d01');
  try
    var Help: string:= Fx.Run(['--help']).Out;
    FRec.Add('H1', Help.Contains(HELP_IMPORT), 'help lacks: ' + HELP_IMPORT);
    var Mods: string:= Fx.Run(['data', 'modules', '--json']).Out;
    FRec.Add('M1', StatusOf(Mods, 'paradox').StartsWith('experimental'), Mods);
    FRec.Add('M2', StatusOf(Mods, 'csv').StartsWith('experimental'), Mods);
    FRec.Add('M3', StatusOf(Mods, 'fake') = 'test-only', Mods);
    var Target: string:= Fx.P('existing.fdb');
    Fx.Put('existing.fdb', 'not a real database');
    var Before: TBytes:= TFile.ReadAllBytes(Target);
    var X1: TC4Res:= Fx.Run(['data', 'export', '--kind', 'csv', '--conn-env', 'DL_V220D01_NONE', '--output', Target]);
    FRec.Add('X1', (X1.Code = 2) and X1.Out.Contains(REFUSAL), IntToStr(X1.Code) + ' ' + X1.Out);
    var After: TBytes:= TFile.ReadAllBytes(Target);
    FRec.Add('X2', (Length(Before) = Length(After)) and CompareMem(Before, After, Length(Before)), 'bytes changed');
    var Folder: string:= Fx.P('occupied');
    Fx.Put('occupied\a.fdb', 'x');
    var X3: TC4Res:= Fx.Run(['data', 'export', '--kind', 'csv', '--conn-env', 'DL_V220D01_NONE', '--output', Folder]);
    FRec.Add('X3', (X3.Code = 2) and X3.Out.Contains(REFUSAL), IntToStr(X3.Code) + ' ' + X3.Out);
    var X4: TC4Res:= Fx.Run(['data', 'export', '--kind', 'csv', '--conn-env', 'DL_V220D01_NONE', '--output', Fx.P('fresh')]);
    FRec.Add('X4', not X4.Out.Contains(REFUSAL) and not TDirectory.Exists(Fx.P('fresh')), IntToStr(X4.Code) + ' ' + X4.Out);
    var Pdx: string:= (if TFile.Exists(TDLPaths.Repo(PDX_TESTS)) then TFile.ReadAllText(TDLPaths.Repo(PDX_TESTS)) else '');
    FRec.Add('Q4', Pdx.Contains(PDX_T03), PDX_TESTS + ' lacks: ' + PDX_T03);
  finally
    Fx.Free;
  end;
end;

procedure TDLV220D01PipemodDefaultsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV220D01PipemodDefaultsTest.PipemodDefaultsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('PipemodDefaultsCheck', ['H1', 'M1', 'M2', 'M3', 'X1', 'X2', 'X3', 'X4', 'Q4']);
  TDUnitX.RegisterTestFixture(TDLV220D01PipemodDefaultsTest);

end.
