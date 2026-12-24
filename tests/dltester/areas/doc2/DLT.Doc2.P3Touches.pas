unit DLT.Doc2.P3Touches;

/// <summary>Auto-Document phase 3: the Touches / Transaction facts and the "Effect-free (proven)" line.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_touches.ps1 (20 checks -> 20 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p3_touches.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2P3TouchesTest = class
  strict private
    FWork: string;
    FDb: string;
    FTarget: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FPre: TArray<string>;
    FMd5Cycle1: string;
    FMd5Cycle2: string;
    FBlkRead: string;
    FBlkTxn: string;
    FBlkAdd: string;
    FStoredRead: string;
    FStoredTxn: string;
    FStoredAdd: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>apply exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>de-vacuator: ReadConfig got a doc block.</summary>
    [Test] procedure ReadConfigGotBlock;
    /// <summary>de-vacuator: RunTxn got a doc block.</summary>
    [Test] procedure RunTxnGotBlock;
    /// <summary>de-vacuator: AddUp got a doc block.</summary>
    [Test] procedure AddUpGotBlock;
    /// <summary>1. ReadConfig renders "Touches: file system".</summary>
    [Test] procedure ReadConfigTouchesFileSystem;
    /// <summary>1. ReadConfig claims neither registry nor network.</summary>
    [Test] procedure ReadConfigNoRegistryNoNetwork;
    /// <summary>2. RunTxn renders "Transaction: starts, commits".</summary>
    [Test] procedure RunTxnTransaction;
    /// <summary>3. AddUp renders the Effect-free (proven) line.</summary>
    [Test] procedure AddUpEffectFree;
    /// <summary>3b. AddUp does NOT render the retired Pure line.</summary>
    [Test] procedure AddUpNoRetiredPure;
    /// <summary>3. AddUp has no Touches line.</summary>
    [Test] procedure AddUpNoTouches;
    /// <summary>3. AddUp has no Transaction line.</summary>
    [Test] procedure AddUpNoTransaction;
    /// <summary>4. ReadConfig is NOT effect-free (it touches the file system).</summary>
    [Test] procedure ReadConfigNotEffectFree;
    /// <summary>4. RunTxn is NOT effect-free (it drives a transaction).</summary>
    [Test] procedure RunTxnNotEffectFree;
    /// <summary>5. symbol_facts.touches for ReadConfig is exactly "file system|".</summary>
    [Test] procedure StoredReadConfig;
    /// <summary>5. symbol_facts.touches for RunTxn is exactly "|starts, commits".</summary>
    [Test] procedure StoredRunTxn;
    /// <summary>5. symbol_facts.touches for AddUp is empty or NULL.</summary>
    [Test] procedure StoredAddUpEmpty;
    /// <summary>6. A second apply after a reindex is byte-identical.</summary>
    [Test] procedure SecondApplyByteIdentical;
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
  DLT.FX,
  DLT.Doc2.Util,
  DLT.WorkDir,
  DLT.Json;

const
  TOUCHES_RE = '^Touches: (.*)$';

function Stored(const pDb, pWork, pColumn, pName: string): string;
begin
  var R: TDLSqlResult:= TFX.Sql(pDb, pWork, 'SELECT f.' + pColumn + ' AS v FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id WHERE s.name = ''' + pName + '''');
  Result:= if R.RowCount = 0 then '<norow>' else R.Cell(0, 'v').Trim;
end;

procedure TDLD2P3TouchesTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2touches', ['tests\autodoc\fixtures\docp3\touches.pas'], Src);
  FTarget:= TPath.Combine(Src, 'touches.pas');
  FDb:= TPath.Combine(FWork, 't.sqlite');
  FIdxRc:= TFX.Index(Src, FDb, FWork).ExitCode;
  FPre:= TFile.ReadAllLines(FTarget);
  FApplyRc:= TD2.Apply(FTarget, FDb, FWork).ExitCode;
  FMd5Cycle1:= TD2.Md5(FTarget);
  TFX.Index(Src, FDb, FWork);
  var Lines: TArray<string>:= TFile.ReadAllLines(FTarget);
  FBlkRead:= TD2.BlockAbove(Lines, '^function ReadConfig\(const APath: string\): string;');
  FBlkTxn:= TD2.BlockAbove(Lines, '^procedure RunTxn\(ATxn: TTxn\);');
  FBlkAdd:= TD2.BlockAbove(Lines, '^function AddUp\(A, B: Integer\): Integer;');
  FStoredRead:= Stored(FDb, FWork, 'touches', 'ReadConfig');
  FStoredTxn:= Stored(FDb, FWork, 'touches', 'RunTxn');
  FStoredAdd:= Stored(FDb, FWork, 'touches', 'AddUp');
  TD2.Apply(FTarget, FDb, FWork);
  FMd5Cycle2:= TD2.Md5(FTarget);
end;

procedure TDLD2P3TouchesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2P3TouchesTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLD2P3TouchesTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLD2P3TouchesTest.ReadConfigGotBlock;
begin
  Assert.AreNotEqual('', FBlkRead, 'no block');
end;

procedure TDLD2P3TouchesTest.RunTxnGotBlock;
begin
  Assert.AreNotEqual('', FBlkTxn, 'no block');
end;

procedure TDLD2P3TouchesTest.AddUpGotBlock;
begin
  Assert.AreNotEqual('', FBlkAdd, 'no block');
end;

procedure TDLD2P3TouchesTest.ReadConfigTouchesFileSystem;
begin
  Assert.AreEqual('file system', TD2.FactLine(FBlkRead, TOUCHES_RE), TD2.Flat(FBlkRead));
end;

procedure TDLD2P3TouchesTest.ReadConfigNoRegistryNoNetwork;
begin
  Assert.AreEqual('file system', TD2.FactLine(FBlkRead, TOUCHES_RE), 'control: the Touches line exists');
  Assert.IsFalse(TRegEx.IsMatch(TD2.FactLine(FBlkRead, TOUCHES_RE), 'registry|network'), TD2.FactLine(FBlkRead, TOUCHES_RE));
end;

procedure TDLD2P3TouchesTest.RunTxnTransaction;
begin
  Assert.AreEqual('starts, commits', TD2.FactLine(FBlkTxn, '^Transaction: (.*)$'), TD2.Flat(FBlkTxn));
end;

procedure TDLD2P3TouchesTest.AddUpEffectFree;
begin
  Assert.IsTrue(TD2.HasLine(FBlkAdd, 'Effect-free (proven)'), TD2.Flat(FBlkAdd));
end;

procedure TDLD2P3TouchesTest.AddUpNoRetiredPure;
begin
  Assert.IsTrue(TD2.HasLine(FBlkAdd, 'Effect-free (proven)'), 'control: the block carries its Effect-free line: ' + TD2.Flat(FBlkAdd));
  Assert.IsFalse(TD2.HasLine(FBlkAdd, 'Pure'), TD2.Flat(FBlkAdd));
end;

procedure TDLD2P3TouchesTest.AddUpNoTouches;
begin
  Assert.IsTrue(TD2.HasLine(FBlkAdd, 'Effect-free (proven)'), 'control: the block carries its Effect-free line: ' + TD2.Flat(FBlkAdd));
  Assert.AreEqual('', TD2.FactLine(FBlkAdd, TOUCHES_RE), TD2.Flat(FBlkAdd));
end;

procedure TDLD2P3TouchesTest.AddUpNoTransaction;
begin
  Assert.IsTrue(TD2.HasLine(FBlkAdd, 'Effect-free (proven)'), 'control: the block carries its Effect-free line: ' + TD2.Flat(FBlkAdd));
  Assert.AreEqual('', TD2.FactLine(FBlkAdd, '^Transaction: (.*)$'), TD2.Flat(FBlkAdd));
end;

procedure TDLD2P3TouchesTest.ReadConfigNotEffectFree;
begin
  Assert.AreEqual('starts, commits', TD2.FactLine(FBlkTxn, '^Transaction: (.*)$'), 'control: the Transaction fact is produced');
  Assert.IsFalse(TD2.HasLine(FBlkRead, 'Effect-free (proven)'), TD2.Flat(FBlkRead));
end;

procedure TDLD2P3TouchesTest.RunTxnNotEffectFree;
begin
  Assert.AreEqual('starts, commits', TD2.FactLine(FBlkTxn, '^Transaction: (.*)$'), 'control: the Transaction fact is produced');
  Assert.IsFalse(TD2.HasLine(FBlkTxn, 'Effect-free (proven)'), TD2.Flat(FBlkTxn));
end;

procedure TDLD2P3TouchesTest.StoredReadConfig;
begin
  Assert.AreEqual('file system|', FStoredRead, 'stored touches');
end;

procedure TDLD2P3TouchesTest.StoredRunTxn;
begin
  Assert.AreEqual('|starts, commits', FStoredTxn, 'stored touches');
end;

procedure TDLD2P3TouchesTest.StoredAddUpEmpty;
begin
  Assert.IsTrue((FStoredAdd = '') or (FStoredAdd = '<norow>'), FStoredAdd);
end;

procedure TDLD2P3TouchesTest.SecondApplyByteIdentical;
begin
  Assert.AreEqual(FMd5Cycle1, FMd5Cycle2, 'md5 changed');
end;

procedure TDLD2P3TouchesTest.EncodingAscii;
begin
  Assert.IsTrue(TD2.IsAscii(FTarget), 'non-ASCII byte');
end;

procedure TDLD2P3TouchesTest.EncodingCrlf;
begin
  Assert.IsTrue(TD2.IsCrlf(FTarget), 'bare LF');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2P3TouchesTest);

end.
