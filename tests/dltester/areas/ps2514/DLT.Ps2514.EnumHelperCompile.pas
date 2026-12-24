unit DLT.Ps2514.EnumHelperCompile;

/// <summary>Twin of the dcc64 half of tests\refactor\run_enum_helper.ps1 that the 1.69 twin DLT.T5cs2.EnumHelperCli left in the runner: the seven `applied result compiles (dcc64)` checks and the four RoundTrip*.dpr compile + run checks (15 in all), so the runner can be retired.</summary>
/// <remarks>Same flows as the runner, same engine calls (`index`, `create-enum-helper --apply --no-compile-gate --no-backup`, `--tostring case` for the negative-ordinal enum), same fixtures (tests\refactor\fixtures\enumhelper, copied to a scratch folder), same compile verdict (dcc64 -B -NU, output must not match `\bError\b|E2\d{3}|F2\d{3}|Fatal`) and the same asserter exit code 0. Every compile goes through the machine-wide dcc gate (TT4e7.GatedBat). The engine is TDLPaths.EngineExe, spawned. The check ids are the runner's Assert names. Category ps2514.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_enum_helper.ps1 compile-half twin.</summary>
  [TestFixture]
  [Category('ps2514')]
  TDLPs2514EnumHelperCompileTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Applies the helper to every fixture, compiles and runs the results, and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per compile check of the runner.</summary>
    /// <param name="pId">Assert name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2514EnumHelperCompileCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e7.Common,
  DLT.Ps2514.Common;

const
  FIXTURES = 'tests\refactor\fixtures\enumhelper';
  ERR_RX = '\bError\b|E2\d{3}|F2\d{3}|Fatal';
  RUN_MS = 60000;
  ID_APPLY = 'create-enum-helper apply result compiles (dcc64)';
  ID_NEG = 'case3 negative_ordinal: applied result (--tostring case) compiles (dcc64)';
  ID_PLACE = 'case9 placement: applied result compiles (dcc64)';
  ID_G8_UNIT = 'case8 gate: applied simple.pas compiles standalone (dcc64)';
  ID_G8_DPR = 'case8 gate: RoundTripSimple.dpr compiles';
  ID_G8_RUN = 'case8 gate: round-trip asserter exits 0 (ALL asserts passed)';
  ID_HU_UNIT = 'has_impl_uses gate: applied unit compiles standalone (dcc64)';
  ID_HU_DPR = 'has_impl_uses gate: RoundTripImplUses.dpr compiles (no E2029)';
  ID_HU_RUN = 'has_impl_uses gate: round-trip asserter exits 0 (ALL asserts passed)';
  ID_OD_UNIT = 'ordinals-default gate: applied result compiles (dcc64)';
  ID_OD_DPR = 'ordinals-default gate: RoundTripOrdinalsDefault.dpr compiles';
  ID_OD_RUN = 'ordinals-default gate: round-trip asserter exits 0 (ALL asserts passed)';
  ID_ML_UNIT = 'multiline-default gate: applied result compiles (dcc64)';
  ID_ML_DPR = 'multiline-default gate: RoundTripMultiLine.dpr compiles';
  ID_ML_RUN = 'multiline-default gate: round-trip asserter exits 0 (ALL asserts passed)';

/// <summary>The runner's Test-Compiles / build-error scan: dcc64 -B -NU on one file in its own folder.</summary>
/// <param name="pDir">Folder holding the file (and receiving _dcu and the exe).</param>
/// <param name="pFile">File name (.pas or .dpr).</param>
/// <param name="pOut">The compiler output.</param>
/// <returns>True when the output has no error lines.</returns>
function Compiles(const pDir, pFile: string; out pOut: string): Boolean;
begin
  TDirectory.CreateDirectory(TPath.Combine(pDir, '_dcu'));
  pOut:= TT4e7.GatedBat(pDir, 'c_' + TPath.GetFileNameWithoutExtension(pFile) + '.bat',
    ['cd /d "' + pDir + '"', 'dcc64 -B -NU"' + pDir + '\_dcu" "' + pFile + '"']).StdOut;
  Result:= not TRegEx.IsMatch(pOut, ERR_RX, [roIgnoreCase]);
end;

/// <summary>Copies a fixture, indexes it, applies the helper for pQName and returns the applied unit path.</summary>
/// <param name="pFx">Fixture folder.</param>
/// <param name="pSub">Sub folder name (one per case).</param>
/// <param name="pSrcName">Fixture file name in the repo.</param>
/// <param name="pDestName">Name of the copy (dcc64 needs file name = unit name).</param>
/// <param name="pQName">Enum to wrap.</param>
/// <param name="pExtra">Extra create-enum-helper flags.</param>
/// <returns>Path of the applied .pas.</returns>
function ApplyCase(pFx: TC4Fx; const pSub, pSrcName, pDestName, pQName: string; const pExtra: array of string): string;
begin
  var Dir: string:= pFx.P(pSub);
  TDirectory.CreateDirectory(Dir);
  Result:= TPath.Combine(Dir, pDestName);
  TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), pSrcName), Result);
  var Db: string:= pFx.P(pSub + '.sqlite');
  Eng(pFx, ['index', Result, '--db', Db]);
  var Args: TArray<string>:= ['create-enum-helper', '--qname', pQName, '--db', Db, '--apply', '--no-compile-gate', '--no-backup'];
  for var X: string in pExtra do
    Args:= Args + [X];
  Eng(pFx, Args);
end;

/// <summary>The runner's gate trio for one RoundTrip program: compile it, then run the exe and require exit 0.</summary>
/// <param name="pRec">Recorder.</param>
/// <param name="pDir">Folder of the applied unit.</param>
/// <param name="pDpr">RoundTrip program name.</param>
/// <param name="pIdDpr">Check id of the compile.</param>
/// <param name="pIdRun">Check id of the run.</param>
procedure RoundTrip(pRec: TC4Rec; const pDir, pDpr, pIdDpr, pIdRun: string);
begin
  TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), pDpr), TPath.Combine(pDir, pDpr));
  var Out_: string;
  pRec.Add(pIdDpr, Compiles(pDir, pDpr, Out_), Out_);
  var Exe: string:= TPath.Combine(pDir, TPath.ChangeExtension(pDpr, '.exe'));
  if TFile.Exists(Exe) then
  begin
    var R: TDLProcResult:= TDLProcess.Run(Exe, [], pDir, RUN_MS);
    pRec.Add(pIdRun, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both.Trim);
  end
  else
    pRec.Add(pIdRun, False, TPath.GetFileName(Exe) + ' was not produced');
end;

procedure TDLPs2514EnumHelperCompileTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('ps2514enum');
  try
    var Out_: string;
    var PSimple: string:= ApplyCase(Fx, 'apply_simple', 'simple.pas', 'simple.pas', 'TColor', []);
    FRec.Add(ID_APPLY, Compiles(ExtractFilePath(PSimple), 'simple.pas', Out_), Out_);
    var PNeg: string:= ApplyCase(Fx, 'negative_ordinal_src', 'NegativeOrdinal.pas', 'NegativeOrdinal.pas', 'TTEST', ['--tostring', 'case']);
    FRec.Add(ID_NEG, Compiles(ExtractFilePath(PNeg), 'NegativeOrdinal.pas', Out_), Out_);
    var PPlace: string:= ApplyCase(Fx, 'placement_interface_only_src', 'interface_only.pas', 'InterfaceOnly.pas', 'TSignal', []);
    FRec.Add(ID_PLACE, Compiles(ExtractFilePath(PPlace), 'InterfaceOnly.pas', Out_), Out_);
    var PGate: string:= ApplyCase(Fx, 'gate_simple', 'simple.pas', 'simple.pas', 'TColor', []);
    FRec.Add(ID_G8_UNIT, Compiles(ExtractFilePath(PGate), 'simple.pas', Out_), Out_);
    RoundTrip(FRec, ExtractFilePath(PGate), 'RoundTripSimple.dpr', ID_G8_DPR, ID_G8_RUN);
    var PImpl: string:= ApplyCase(Fx, 'gate_has_impl_uses', 'HasImplUses.pas', 'HasImplUses.pas', 'TShade', []);
    FRec.Add(ID_HU_UNIT, Compiles(ExtractFilePath(PImpl), 'HasImplUses.pas', Out_), Out_);
    RoundTrip(FRec, ExtractFilePath(PImpl), 'RoundTripImplUses.dpr', ID_HU_DPR, ID_HU_RUN);
    var POrd: string:= ApplyCase(Fx, 'gate_ordinals_default', 'explicit_ordinals.pas', 'ExplicitOrdinals.pas', 'TSpec', []);
    FRec.Add(ID_OD_UNIT, Compiles(ExtractFilePath(POrd), 'ExplicitOrdinals.pas', Out_), Out_);
    RoundTrip(FRec, ExtractFilePath(POrd), 'RoundTripOrdinalsDefault.dpr', ID_OD_DPR, ID_OD_RUN);
    var PMl: string:= ApplyCase(Fx, 'gate_multiline_default', 'MultiLineOrdinals.pas', 'MultiLineOrdinals.pas', 'TStage', []);
    FRec.Add(ID_ML_UNIT, Compiles(ExtractFilePath(PMl), 'MultiLineOrdinals.pas', Out_), Out_);
    RoundTrip(FRec, ExtractFilePath(PMl), 'RoundTripMultiLine.dpr', ID_ML_DPR, ID_ML_RUN);
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2514EnumHelperCompileTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2514EnumHelperCompileTest.TPs2514EnumHelperCompileCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2514EnumHelperCompileCheck', [ID_APPLY, ID_NEG, ID_PLACE, ID_G8_UNIT, ID_G8_DPR, ID_G8_RUN, ID_HU_UNIT, ID_HU_DPR, ID_HU_RUN,
    ID_OD_UNIT, ID_OD_DPR, ID_OD_RUN, ID_ML_UNIT, ID_ML_DPR, ID_ML_RUN]);
  TDUnitX.RegisterTestFixture(TDLPs2514EnumHelperCompileTest);

end.
