unit DLT.Doc2.P3Mutates;

/// <summary>Auto-Document phase 3: the "Mutates:" fact lists var/out parameters a routine really writes, never value parameters.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_mutates.ps1 (17 checks -> 17 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p3_mutates.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2P3MutatesTest = class
  strict private
    FWork: string;
    FDb: string;
    FTarget: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FPre: TArray<string>;
    FMd5Cycle1: string;
    FMd5Cycle2: string;
    FBlkFill: string;
    FBlkPure: string;
    FAllMut: string;
    FStoredFill: string;
    FStoredPure: string;
    FMutAfter2: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>PRECONDITION: FillBoth declares one var, one out and one value parameter (interface and implementation).</summary>
    [Test] procedure PreconditionSignature;
    /// <summary>PRECONDITION: the body carries BOTH the SetLength form and a real indexed write.</summary>
    [Test] procedure PreconditionBody;
    /// <summary>apply exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>de-vacuator: FillBoth got a doc block at all.</summary>
    [Test] procedure FillBothGotBlock;
    /// <summary>de-vacuator: PureAdd got a doc block at all (so a missing Mutates line is a real absence).</summary>
    [Test] procedure PureAddGotBlock;
    /// <summary>1. FillBoth renders a Mutates line.</summary>
    [Test] procedure FillBothRendersMutates;
    /// <summary>1. Mutates names the OUT parameter as "AReason (out)".</summary>
    [Test] procedure OutParamNamed;
    /// <summary>1. Mutates names the VAR parameter as "AList (var)".</summary>
    [Test] procedure VarParamNamed;
    /// <summary>2. PureAdd has NO Mutates line.</summary>
    [Test] procedure PureAddNoMutates;
    /// <summary>3. The value parameter AConst appears in NO Mutates line.</summary>
    [Test] procedure ValueParamNeverListed;
    /// <summary>4. symbol_facts.mutates_params is non-empty for FillBoth.</summary>
    [Test] procedure StoredFillNonEmpty;
    /// <summary>4. symbol_facts.mutates_params is empty or NULL for PureAdd.</summary>
    [Test] procedure StoredPureEmpty;
    /// <summary>5. A second apply after a reindex is byte-identical.</summary>
    [Test] procedure SecondApplyByteIdentical;
    /// <summary>5. The Mutates line survived the second apply.</summary>
    [Test] procedure MutatesSurvivesSecondApply;
    /// <summary>ENCODING: the applied file is strict 7-bit ASCII.</summary>
    [Test] procedure EncodingAscii;
    /// <summary>ENCODING: the applied file has no bare LF (CRLF throughout).</summary>
    [Test] procedure EncodingCrlf;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.Doc2.Util,
  DLT.WorkDir,
  DLT.Json;

const
  MUTATES_RE = '^\s*Mutates:\s*(.*)$';

function Stored(const pDb, pWork, pColumn, pName: string): string;
begin
  var R: TDLSqlResult:= TFX.Sql(pDb, pWork, 'SELECT f.' + pColumn + ' AS v FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id WHERE s.name = ''' + pName + '''');
  if R.RowCount = 0 then
    Result:= '<norow>'
  else
    Result:= R.Cell(0, 'v').Trim;
end;

function BlockOf(const pDb, pWork, pTarget, pName: string): string;
begin
  Result:= TD2.BlockAtLine(TFile.ReadAllLines(pTarget), TD2.DeclLine(pDb, pName, pWork));
end;

function CountLines(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TRegEx.IsMatch(L, pPattern) then
      Inc(Result);
end;

procedure TDLD2P3MutatesTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2mutates', ['tests\autodoc\fixtures\docp3\mutates.pas'], Src);
  FTarget:= TPath.Combine(Src, 'mutates.pas');
  FDb:= TPath.Combine(FWork, 'm.sqlite');
  FIdxRc:= TFX.Index(Src, FDb, FWork).ExitCode;
  FPre:= TFile.ReadAllLines(FTarget);
  FApplyRc:= TD2.Apply(FTarget, FDb, FWork).ExitCode;
  FMd5Cycle1:= TD2.Md5(FTarget);
  TFX.Index(Src, FDb, FWork);
  FBlkFill:= BlockOf(FDb, FWork, FTarget, 'FillBoth');
  FBlkPure:= BlockOf(FDb, FWork, FTarget, 'PureAdd');
  FAllMut:= '';
  for var N: string in ['FillBoth', 'PureAdd', 'Driver'] do
    FAllMut:= FAllMut + ' ' + TD2.FactLine(BlockOf(FDb, FWork, FTarget, N), MUTATES_RE);
  FStoredFill:= Stored(FDb, FWork, 'mutates_params', 'FillBoth');
  FStoredPure:= Stored(FDb, FWork, 'mutates_params', 'PureAdd');
  TD2.Apply(FTarget, FDb, FWork);
  FMd5Cycle2:= TD2.Md5(FTarget);
  FMutAfter2:= TD2.FactLine(BlockOf(FDb, FWork, FTarget, 'FillBoth'), MUTATES_RE);
end;

procedure TDLD2P3MutatesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2P3MutatesTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLD2P3MutatesTest.PreconditionSignature;
begin
  Assert.AreEqual(2, CountLines(FPre, 'procedure FillBoth\(var AList: TArray<Integer>; out AReason: string; AConst: Integer\)'), 'signature lines');
end;

procedure TDLD2P3MutatesTest.PreconditionBody;
begin
  Assert.IsTrue((CountLines(FPre, 'SetLength\(AList, AConst\);') = 1) and (CountLines(FPre, 'AList\[0\] := AConst;') = 1), 'body lines');
end;

procedure TDLD2P3MutatesTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLD2P3MutatesTest.FillBothGotBlock;
begin
  Assert.AreNotEqual('', FBlkFill, 'no block above FillBoth');
end;

procedure TDLD2P3MutatesTest.PureAddGotBlock;
begin
  Assert.AreNotEqual('', FBlkPure, 'no block above PureAdd');
end;

procedure TDLD2P3MutatesTest.FillBothRendersMutates;
begin
  Assert.AreNotEqual('', TD2.FactLine(FBlkFill, MUTATES_RE), TD2.Flat(FBlkFill));
end;

procedure TDLD2P3MutatesTest.OutParamNamed;
begin
  Assert.IsTrue(TRegEx.IsMatch(TD2.FactLine(FBlkFill, MUTATES_RE), 'AReason \(out\)'), TD2.FactLine(FBlkFill, MUTATES_RE));
end;

procedure TDLD2P3MutatesTest.VarParamNamed;
begin
  Assert.IsTrue(TRegEx.IsMatch(TD2.FactLine(FBlkFill, MUTATES_RE), 'AList \(var\)'), TD2.FactLine(FBlkFill, MUTATES_RE));
end;

procedure TDLD2P3MutatesTest.PureAddNoMutates;
begin
  Assert.AreEqual('', TD2.FactLine(FBlkPure, MUTATES_RE), TD2.Flat(FBlkPure));
end;

procedure TDLD2P3MutatesTest.ValueParamNeverListed;
begin
  Assert.IsFalse(TRegEx.IsMatch(FAllMut, '\bAConst\b'), FAllMut);
end;

procedure TDLD2P3MutatesTest.StoredFillNonEmpty;
begin
  Assert.IsTrue((FStoredFill <> '') and (FStoredFill <> '<norow>'), FStoredFill);
end;

procedure TDLD2P3MutatesTest.StoredPureEmpty;
begin
  Assert.IsTrue((FStoredPure = '') or (FStoredPure = '<norow>'), FStoredPure);
end;

procedure TDLD2P3MutatesTest.SecondApplyByteIdentical;
begin
  Assert.AreEqual(FMd5Cycle1, FMd5Cycle2, 'md5 changed');
end;

procedure TDLD2P3MutatesTest.MutatesSurvivesSecondApply;
begin
  Assert.AreNotEqual('', FMutAfter2, 'Mutates line lost');
end;

procedure TDLD2P3MutatesTest.EncodingAscii;
begin
  Assert.IsTrue(TD2.IsAscii(FTarget), 'non-ASCII byte');
end;

procedure TDLD2P3MutatesTest.EncodingCrlf;
begin
  Assert.IsTrue(TD2.IsCrlf(FTarget), 'bare LF');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2P3MutatesTest);

end.
