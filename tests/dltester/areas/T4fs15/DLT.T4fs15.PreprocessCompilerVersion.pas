unit DLT.T4fs15.PreprocessCompilerVersion;

/// <summary>Twin of run_preprocess_compiler_version.ps1: the index preprocesses for the Delphi the environment names ($BDS root, or --target-compiler), so {$IFDEF VER330} / {$IF CompilerVersion >= 30} select the branch of THAT compiler, and the indexer fingerprint carries cv=33 only for a non-default version.</summary>
/// <remarks>Twin of run_preprocess_compiler_version.ps1, 15 checks 1:1 (the three "index exits 0" checks carry the suffix #1..#3 in the check id). Spawned private engine, scratch fixture DB under the DLT run root; BDS is set around each spawn and restored. The fingerprint is read with the engine sql verb on the scratch DB. No real DB. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_preprocess_compiler_version.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15PreprocessCompilerVersionTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S15PreprocessCvCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4ds1.Common;

const
  IdIdx1 = 'index exits 0#1';
  IdThen1 = 'ASSERT: {$IF CompilerVersion >= 30} takes the THEN branch (ModernApi)';
  IdElse1 = 'ASSERT: ... and not the ELSE branch (AncientApi absent)';
  IdRio = 'ASSERT: VER330 is defined for a 10.3 root (RioOnly)';
  IdNoFlo = 'ASSERT: VER370 is NOT defined for a 10.3 root (FlorenceOnly absent)';
  IdIdx2 = 'index exits 0#2';
  IdCv37 = 'ASSERT: CompilerVersion is 37 -> ModernApi';
  IdVer370 = 'ASSERT: VER370, not VER330, for a 13 root';
  IdIdx3 = 'index exits 0#3';
  IdTcRio = 'ASSERT: --target-compiler 10.3 defines VER330 on a 13 box (RioOnly)';
  IdTcNoFlo = 'ASSERT: ... and not VER370 (FlorenceOnly absent)';
  IdTcCv33 = 'ASSERT: CompilerVersion 33 >= 30 -> ModernApi';
  IdFp10 = 'ASSERT: a 10.3 index is stamped cv=33';
  IdFp13 = 'CONTROL: a Delphi 13 index keeps the stamp it always had (no cv= limb)';
  IdFpTc = 'ASSERT: a --target-compiler 10.3 index is stamped cv=33';
  UnitText = 'unit uCv;'#10#10'interface'#10#10'{$IF CompilerVersion >= 30}'#10'procedure ModernApi;'#10'{$ELSE}'#10'procedure AncientApi;'#10'{$IFEND}'#10 +
    '{$IFDEF VER330}'#10'procedure RioOnly;'#10'{$ENDIF}'#10'{$IFDEF VER370}'#10'procedure FlorenceOnly;'#10'{$ENDIF}'#10#10'implementation'#10#10'end.'#10;
  FakeRio = 'C:\FakeEmbarcadero\Studio\20.0';  // dl:ok hardcoded-absolute-path@1a07 -- REVIEWED 2026-12-09 DTEST4F: a deliberately non-existent BDS root handed to the engine as $BDS (the runner's fake root); nothing opens it
  FakeFlorence = 'C:\FakeEmbarcadero\Studio\37.0';  // dl:ok hardcoded-absolute-path@7df2 -- REVIEWED 2026-12-09 DTEST4F: a deliberately non-existent BDS root handed to the engine as $BDS (the runner's fake root); nothing opens it
  CvLimb = ';cv=33$';

type
  TIndexed = record
    Code: Integer;
    ModernApi: Boolean;
    AncientApi: Boolean;
    RioOnly: Boolean;
    FlorenceOnly: Boolean;
    Db: string;
  end;

function IndexWith(pFx: TC4Fx; const pBds, pName: string; const pExtra: TArray<string>): TIndexed;
begin
  Winapi.Windows.SetEnvironmentVariable('BDS', PChar(pBds));
  Result.Db:= TT4fDb.Guard(pFx.P(pName + '.sqlite'));
  var Args: TArray<string>:= ['index', pFx.P('src'), '--db', Result.Db, '--quiet'] + pExtra;
  Result.Code:= TT3.Go(pFx, Args).ExitCode;
  var Has: TArray<Boolean>:= nil;
  for var N: string in ['ModernApi', 'AncientApi', 'RioOnly', 'FlorenceOnly'] do
    Has:= Has + [TT3.Go(pFx, ['query', '--name', N, '--db', Result.Db, '--exact']).ExitCode = 0];
  Result.ModernApi:= Has[0];
  Result.AncientApi:= Has[1];
  Result.RioOnly:= Has[2];
  Result.FlorenceOnly:= Has[3];
end;

function Fingerprint(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= TT4.One(pFx, pDb, 'select value from schema_meta where key=''indexer_fingerprint''').Trim;
end;

procedure TDLT4fs15PreprocessCompilerVersionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-cv');
  var SavedBds: string:= GetEnvironmentVariable('BDS');
  try
    Fx.Put('src\uCv.pas', UnitText);
    var Rio: TIndexed:= IndexWith(Fx, FakeRio, 'rio', []);
    FRec.Add(IdIdx1, Rio.Code = 0, 'exit=' + IntToStr(Rio.Code));
    FRec.Add(IdThen1, Rio.ModernApi);
    FRec.Add(IdElse1, not Rio.AncientApi);
    FRec.Add(IdRio, Rio.RioOnly);
    FRec.Add(IdNoFlo, not Rio.FlorenceOnly);

    var Flo: TIndexed:= IndexWith(Fx, FakeFlorence, 'florence', []);
    FRec.Add(IdIdx2, Flo.Code = 0, 'exit=' + IntToStr(Flo.Code));
    FRec.Add(IdCv37, Flo.ModernApi and not Flo.AncientApi);
    FRec.Add(IdVer370, Flo.FlorenceOnly and not Flo.RioOnly);

    // x139: the explicit target beats the installed Delphi
    var Tc: TIndexed:= IndexWith(Fx, FakeFlorence, 'target103', ['--target-compiler', '10.3']);
    FRec.Add(IdIdx3, Tc.Code = 0, 'exit=' + IntToStr(Tc.Code));
    FRec.Add(IdTcRio, Tc.RioOnly);
    FRec.Add(IdTcNoFlo, not Tc.FlorenceOnly);
    FRec.Add(IdTcCv33, Tc.ModernApi and not Tc.AncientApi);

    var FpRio: string:= Fingerprint(Fx, Rio.Db);
    var FpFlo: string:= Fingerprint(Fx, Flo.Db);
    FRec.Add(IdFp10, TRegEx.IsMatch(FpRio, CvLimb), FpRio);
    FRec.Add(IdFp13, not TRegEx.IsMatch(FpFlo, 'cv='), FpFlo);
    var FpTc: string:= Fingerprint(Fx, Tc.Db);
    FRec.Add(IdFpTc, TRegEx.IsMatch(FpTc, CvLimb), FpTc);
  finally
    if SavedBds = '' then Winapi.Windows.SetEnvironmentVariable('BDS', nil)
    else Winapi.Windows.SetEnvironmentVariable('BDS', PChar(SavedBds));
    Fx.Free;
  end;
end;

procedure TDLT4fs15PreprocessCompilerVersionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15PreprocessCompilerVersionTest.T1S15PreprocessCvCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15PreprocessCvCheck', [IdIdx1, IdThen1, IdElse1, IdRio, IdNoFlo, IdIdx2, IdCv37, IdVer370, IdIdx3, IdTcRio, IdTcNoFlo, IdTcCv33, IdFp10, IdFp13, IdFpTc]);
  TDUnitX.RegisterTestFixture(TDLT4fs15PreprocessCompilerVersionTest);

end.
