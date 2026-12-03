unit DLT.D2b2.DocApplyNeverDeletesCode;

/// <summary>document --apply may only touch /// lines; damage is refused and the file restored byte-for-byte (run_doc_apply_never_deletes_code.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_apply_never_deletes_code.ps1 (14 checks -> 14 tests). Category d2b2.
/// C1 ordinary apply works; P1/P2/N1 with DRAGLINT_DOC_SELFTEST_DAMAGE=1 the guard refuses, names the file and
/// restores the bytes; R the lone-CR reproducer documents successfully and loses no declaration.
/// The damage switch is set in this process only around the one spawned call.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The never-delete-code guard of document --apply.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocApplyNeverDeletesCodeTest = class
  strict private
    FWork: string;
    FC1Out: string;
    FC1Managed: Boolean;
    FC1CodeSame: Boolean;
    FP1Exit: Integer;
    FP1Out: string;
    FBytesSame: Boolean;
    FArmedDecls: Integer;
    FRCr: Integer;
    FRLf: Integer;
    FRDeclsBefore: Integer;
    FRDeclsAfter: Integer;
    FRExit: Integer;
    FROut: string;
    FRManaged: Boolean;
  public
    /// <summary>Runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>C1 the run reports edits applied.</summary>
    [Test] procedure C1ReportsEdits;
    /// <summary>C1 it really wrote managed blocks.</summary>
    [Test] procedure C1WroteManagedBlocks;
    /// <summary>C1 every non-/// line survived unchanged.</summary>
    [Test] procedure C1CodeUnchanged;
    /// <summary>P1 the run exits non-zero.</summary>
    [Test] procedure P1ExitsNonZero;
    /// <summary>P1 it refuses, naming the refusal.</summary>
    [Test] procedure P1Refuses;
    /// <summary>P2 the message names the file.</summary>
    [Test] procedure P2NamesFile;
    /// <summary>N1 the file is restored byte-for-byte.</summary>
    [Test] procedure N1BytesRestored;
    /// <summary>N1 control: the armed file really had the declarations.</summary>
    [Test] procedure N1ControlDeclarations;
    /// <summary>R control: the fixture really carries a lone CR.</summary>
    [Test] procedure RControlLoneCr;
    /// <summary>R control: the fixture has 3 packed declarations.</summary>
    [Test] procedure RControlThreeDecls;
    /// <summary>R no declaration is lost.</summary>
    [Test] procedure RNoDeclarationLost;
    /// <summary>R either refused cleanly, or applied without touching code.</summary>
    [Test] procedure REitherRefusedOrClean;
    /// <summary>R2 the lone-CR unit documents successfully.</summary>
    [Test] procedure R2DocumentsSuccessfully;
    /// <summary>R2 and it actually wrote managed blocks.</summary>
    [Test] procedure R2WroteManagedBlocks;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  DAMAGE_ENV = 'DRAGLINT_DOC_SELFTEST_DAMAGE';
  DECL_PATTERN = '^\s{4}(function|procedure)\s';

function CodeLines(const pPath: string): string;
begin
  Result:= '';
  for var L: string in TD1.Lines(TD1.Get(pPath)) do
    if not TRegEx.IsMatch(L, '^\s*///') then
      Result:= Result + L + #10;
end;

function DeclCount(const pPath: string): Integer;
begin
  Result:= 0;
  for var L: string in TD1.Lines(TD1.Get(pPath)) do
    if TRegEx.IsMatch(L, DECL_PATTERN, [roIgnoreCase]) then
      Inc(Result);
end;

function CountByte(const pBytes: TBytes; pValue: Byte): Integer;
begin
  Result:= 0;
  for var B: Byte in pBytes do
    if B = pValue then
      Inc(Result);
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.NewWork('d2b2neverdelete', Src);
  var Db: string:= FWork + '\g.sqlite';
  var UnitFile: string:= Src + '\uGuard.pas';
  TD1.Put(UnitFile, 'unit uGuard;'#10'interface'#10'type'#10'  TGuardBase = class'#10'  public'#10 +
    '    /// <summary>Names the backup job for a file.</summary>'#10'    /// <returns>The job name.</returns>'#10 +
    '    function BackupJobName(const AFile: string): string; virtual;'#10 +
    '    /// <summary>Finalises every pending backup.</summary>'#10'    /// <remarks>'#10 +
    '    /// Hand-written, closing tag directly above the declaration line.'#10'    /// </remarks>'#10 +
    '    procedure FinaliseBackups;'#10'    /// <summary>Copies one file to every destination.</summary>'#10 +
    '    /// <remarks>'#10'    /// Also hand-written, also closing directly above its declaration.'#10 +
    '    /// </remarks>'#10'    function BackupFile(const AFile: string; out AMess: string): Boolean; virtual;'#10 +
    '  end;'#10'implementation'#10'function TGuardBase.BackupJobName(const AFile: string): string;'#10'begin'#10 +
    '  Result := AFile;'#10'end;'#10'procedure TGuardBase.FinaliseBackups;'#10'begin'#10'end;'#10 +
    'function TGuardBase.BackupFile(const AFile: string; out AMess: string): Boolean;'#10'begin'#10 +
    '  AMess := '''';'#10'  Result := BackupJobName(AFile) <> '''';'#10'end;'#10'end.'#10);
  TD1.Spawn(['index', Src, '--db', Db], FWork);
  var BeforeCode: string:= CodeLines(UnitFile);
  FC1Out:= TD1.Spawn(['document', '--unit', UnitFile, '--apply', '--no-backup', '--db', Db], FWork).Both;
  FC1Managed:= TD1.M(TD1.Get(UnitFile), 'drag-lint:auto BEGIN');
  FC1CodeSame:= CodeLines(UnitFile) = BeforeCode;
  // P1: a FRESH, undocumented unit so the apply path is entered
  var Unit2: string:= Src + '\uGuard2.pas';
  TD1.Put(Unit2, 'unit uGuard2;'#10'interface'#10'type'#10'  TGuardTwo = class'#10'  public'#10 +
    '    function Alpha(const A: Integer): Integer; virtual;'#10'    /// <summary>Beta does a thing.</summary>'#10 +
    '    /// <remarks>'#10'    /// Hand-written, closing tag directly above the declaration.'#10 +
    '    /// </remarks>'#10'    procedure Beta;'#10'    function Gamma(const S: string): string;'#10'  end;'#10 +
    'implementation'#10'function TGuardTwo.Alpha(const A: Integer): Integer;'#10'begin'#10'  Result := A;'#10'end;'#10 +
    'procedure TGuardTwo.Beta;'#10'begin'#10'end;'#10'function TGuardTwo.Gamma(const S: string): string;'#10 +
    'begin'#10'  Result := S;'#10'end;'#10'end.'#10);
  TD1.Spawn(['index', Src, '--db', Db], FWork);
  FArmedDecls:= DeclCount(Unit2);
  var Armed: TBytes:= TFile.ReadAllBytes(Unit2);
  SetEnvironmentVariable(DAMAGE_ENV, '1');
  try
    var R := TD1.Spawn(['document', '--unit', Unit2, '--apply', '--no-backup', '--db', Db], FWork);
    FP1Exit:= R.ExitCode;
    FP1Out:= R.Both;
  finally
    SetEnvironmentVariable(DAMAGE_ENV, nil);
  end;
  FBytesSame:= SameBytes(Armed, TFile.ReadAllBytes(Unit2));
  // R: a lone CR (CR CR LF) above a doc block
  var SrcR: string:= FWork + '\srcR';
  ForceDirectories(SrcR);
  var UnitR: string:= SrcR + '\uLoneCR.pas';
  var Body: string:= 'unit uLoneCR;'#13#10'interface'#13#13#10'type'#13#10'  TLoneCR = class'#13#10'  public'#13#10 +
    '    function BackupJobName(const AFile: string): string; virtual;'#13#10 +
    '    /// <summary>Finalises every pending backup.</summary>'#13#10'    /// <remarks>'#13#10 +
    '    /// Hand-written block ending in a closing tag directly above the decl.'#13#10 +
    '    /// </remarks>'#13#10'    procedure FinaliseBackups;'#13#10 +
    '    function BackupFile(const AFile: string; out AMess: string): Boolean; virtual;'#13#10'  end;'#13#10 +
    'implementation'#13#10'function TLoneCR.BackupJobName(const AFile: string): string;'#13#10'begin'#13#10 +
    '  Result := AFile;'#13#10'end;'#13#10'procedure TLoneCR.FinaliseBackups;'#13#10'begin'#13#10'end;'#13#10 +
    'function TLoneCR.BackupFile(const AFile: string; out AMess: string): Boolean;'#13#10'begin'#13#10 +
    '  AMess := '''';'#13#10'  Result := BackupJobName(AFile) <> '''';'#13#10'end;'#13#10'end.'#13#10;
  TFile.WriteAllBytes(UnitR, TEncoding.ASCII.GetBytes(Body));
  var RBytes: TBytes:= TFile.ReadAllBytes(UnitR);
  FRCr:= CountByte(RBytes, 13);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: CR byte value
  FRLf:= CountByte(RBytes, 10);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: LF byte value
  FRDeclsBefore:= DeclCount(UnitR);
  var DbR: string:= FWork + '\r.sqlite';
  TD1.Spawn(['index', SrcR, '--db', DbR], FWork);
  var RR := TD1.Spawn(['document', '--unit', UnitR, '--apply', '--no-backup', '--db', DbR], FWork);
  FRExit:= RR.ExitCode;
  FROut:= RR.Both;
  FRDeclsAfter:= DeclCount(UnitR);
  FRManaged:= TD1.M(TD1.Get(UnitR), 'drag-lint:auto BEGIN');
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.C1ReportsEdits;
begin
  Assert.IsTrue(TD1.M(FC1Out, 'edit\(s\) applied'), FC1Out);
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.C1WroteManagedBlocks;
begin
  Assert.IsTrue(FC1Managed, 'no managed block means the run did nothing and C1 proves nothing');
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.C1CodeUnchanged;
begin
  Assert.IsTrue(FC1CodeSame, 'a legitimate doc write must not disturb code, comments or blank lines');
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.P1ExitsNonZero;
begin
  Assert.AreNotEqual(0, FP1Exit, 'a silent success is the defect being reported');
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.P1Refuses;
begin
  Assert.IsTrue(TD1.M(FP1Out, 'refus|would (delete|change)'), FP1Out);
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.P2NamesFile;
begin
  Assert.IsTrue(TD1.M(FP1Out, 'uGuard2\.pas'), FP1Out);
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.N1BytesRestored;
begin
  Assert.IsTrue(FBytesSame, 'an approximate repair is a second corruption');
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.N1ControlDeclarations;
begin
  Assert.AreEqual(3, FArmedDecls, 'if the fixture had no declarations, N1 would pass vacuously');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: declaration count of the fixture
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.RControlLoneCr;
begin
  Assert.IsTrue(FRCr > FRLf, 'without an unpaired CR this case tests nothing');
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.RControlThreeDecls;
begin
  Assert.AreEqual(3, FRDeclsBefore, 'the skew must have a declaration to land on');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: declaration count of the fixture
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.RNoDeclarationLost;
begin
  Assert.AreEqual(3, FRDeclsAfter, 'this is the reported defect reaching disk; exit=' + IntToStr(FRExit));  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: declaration count of the fixture
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.REitherRefusedOrClean;
begin
  Assert.IsTrue(((FRExit <> 0) and TD1.M(FROut, 'refus')) or ((FRExit = 0) and (FRDeclsAfter = 3)), FROut);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: declaration count of the fixture
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.R2DocumentsSuccessfully;
begin
  Assert.AreEqual(0, FRExit, 'non-zero means the damage guard had to catch a miscomputed range (scanner counts LF only)');
end;

procedure TDLD2b2DocApplyNeverDeletesCodeTest.R2WroteManagedBlocks;
begin
  Assert.IsTrue((FRExit = 0) and FRManaged, 'a clean exit that documented nothing would satisfy R2 vacuously');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocApplyNeverDeletesCodeTest);

end.
