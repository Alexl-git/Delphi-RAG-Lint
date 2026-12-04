unit DLT.T2a2.AutodocDocumentIsFixedPoint;

/// <summary>`document --apply` over a stale managed block drops non-inbound stale facts, never leaks an inbound
/// slice into a neighbour (Used in units / Called from), and a second pass is byte-identical to the first.</summary>
/// <remarks>Twin of tests\autotest\run_autodoc_document_is_fixed_point.ps1 (22 checks -> 22 tests, same
/// expectations; the two groups of 4 engine-exit checks are TestCase rows). `document` runs in a SPAWNED engine
/// (TFX.Document): the in-process verb keeps a symbol-id cache across --db. Category t2a2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_autodoc_document_is_fixed_point.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@de2c -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror
  [Category('t2a2')]
  TT2a2AutodocDocumentIsFixedPointTest = class
  strict private
    FWork: string;
    FIndexExit: Integer;
    FExit1: TArray<Integer>;
    FMsg: TArray<string>;
    FExit2: TArray<Integer>;
    FText1: string;
    FUsedLine1: string;
    FHookLines1: TArray<string>;
    FLeakCalled1: string;
    FHash1: string;
    FHash1b: string;
    FHash1c: string;
    FLeakCalled2: string;
    FHash2: string;
    FHash2b: string;
    FHash2c: string;
    function LineOf(const pText, pPattern: string): string;
    function Sha(const pPath: string): string;
    function DocumentAll(const pDb: string): TArray<Integer>;
  public
    /// <summary>Writes the three fixtures, indexes, runs document twice.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>ENGINE: index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>ENGINE: document pass 1 exits 0 for each of the four symbols.</summary>
    /// <param name="pIdx">Index of the symbol under test (the [TestCase] value).</param>
    [Test]
    [TestCase('IAnalysisFix1', '0')]
    [TestCase('Hook', '1')]
    [TestCase('OldHook', '2')]
    [TestCase('Target', '3')]
    procedure Pass1ExitsZero(pIdx: Integer);
    /// <summary>CONTROL: the stale non-inbound fact (Complexity: 999) was dropped.</summary>
    [Test] procedure StaleComplexityDropped;
    /// <summary>CONTROL: the Used in units: line is rendered.</summary>
    [Test] procedure UsedInUnitsRendered;
    /// <summary>THE PIN: no implementor class name TImplA on Used in units.</summary>
    [Test] procedure UsedInUnitsNoTImplA;
    /// <summary>THE PIN: no implementor class name TImplB on Used in units.</summary>
    [Test] procedure UsedInUnitsNoTImplB;
    /// <summary>CONTROL: both Called from: lines rendered in uGenFix2.</summary>
    [Test] procedure BothCalledFromRendered;
    /// <summary>THE PIN: Hook Called from: gained no Overridden-by name.</summary>
    [Test] procedure HookCalledFromNoOverriddenBy;
    /// <summary>THE PIN: OldHook Called from: gained no Deprecated-message token.</summary>
    [Test] procedure OldHookCalledFromNoDeprecatedToken;
    /// <summary>CONTROL: Target Called from: names the full caller after pass 1.</summary>
    [Test] procedure TargetCalledFromFullAfterPass1;
    /// <summary>ENGINE: document pass 2 exits 0 for each of the four symbols.</summary>
    /// <param name="pIdx">Index of the symbol under test (the [TestCase] value).</param>
    [Test]
    [TestCase('IAnalysisFix1', '0')]
    [TestCase('Hook', '1')]
    [TestCase('OldHook', '2')]
    [TestCase('Target', '3')]
    procedure Pass2ExitsZero(pIdx: Integer);
    /// <summary>THE PIN: Target Called from: still names the full caller after pass 2.</summary>
    [Test] procedure TargetCalledFromFullAfterPass2;
    /// <summary>THE PIN: Target Called from: carries no truncated entry (uLeak) after pass 2.</summary>
    [Test] procedure TargetCalledFromNotTruncated;
    /// <summary>FIXED POINT: uGenFix1 pass 2 is byte-identical to pass 1.</summary>
    [Test] procedure FixedPointGenFix1;
    /// <summary>FIXED POINT: uGenFix2 pass 2 is byte-identical to pass 1.</summary>
    [Test] procedure FixedPointGenFix2;
    /// <summary>FIXED POINT: uLeakPure pass 2 is byte-identical to pass 1.</summary>
    [Test] procedure FixedPointLeakPure;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  DLT.Process,
  DLT.WorkDir,
  DLT.FX,
  DLT.T2a2;

const
  CALLED_FULL = 'Called from: uLeakPure\.TRecursiveHelper\.Drive \(uLeakPure\.pas\)';

function TT2a2AutodocDocumentIsFixedPointTest.LineOf(const pText, pPattern: string): string;
begin
  Result:= '';
  for var L: string in TT2.SplitLines(pText) do
    if TT2.Rx(L, pPattern) then
      Exit(L);
end;

function TT2a2AutodocDocumentIsFixedPointTest.Sha(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath);
end;

function TT2a2AutodocDocumentIsFixedPointTest.DocumentAll(const pDb: string): TArray<Integer>;
const
  SYMBOLS: array[0..3] of string = ('uGenFix1.IAnalysisFix1', 'uGenFix2.TBaseFix2.Hook', 'uGenFix2.TBaseFix2.OldHook',
    'uLeakPure.TRecursiveHelper.Target');
begin
  Result:= nil;
  for var Q: string in SYMBOLS do
    begin
      var R: TDLProcResult:= TFX.Document(['document', '--qname', Q, '--db', pDb, '--apply', '--no-backup'], FWork);
      Result:= Result + [R.ExitCode];
      FMsg:= FMsg + [R.Both];
    end;
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a2docfixed');
  var File1: string:= TPath.Combine(FWork, 'uGenFix1.pas');
  var File2: string:= TPath.Combine(FWork, 'uGenFix2.pas');
  var File3: string:= TPath.Combine(FWork, 'uLeakPure.pas');
  TDLWorkDir.WriteAsciiCrlf(File1, TT2.Join([
    'unit uGenFix1;',
    'interface',
    'type',
    '  /// <summary>An analysis contract.</summary>',
    '  /// <remarks>',
    '  /// <!-- drag-lint:auto BEGIN -->',
    '  /// <para>Complexity: 999 (a deliberately stale non-inbound fact)</para>',
    '  /// <para>Used in units: BogusStaleUnit</para>',
    '  /// <para>Implemented by: TImplA, TImplB</para>',
    '  /// <!-- drag-lint:auto END -->',
    '  /// </remarks>',
    '  IAnalysisFix1<T> = interface',
    '    function Get: T;',
    '  end;',
    '  TImplA = class(TInterfacedObject, IAnalysisFix1<Integer>)',
    '    function Get: Integer;',
    '  end;',
    '  TImplB = class(TInterfacedObject, IAnalysisFix1<Integer>)',
    '    function Get: Integer;',
    '  end;',
    'implementation',
    'function TImplA.Get: Integer;',
    'begin',
    '  Result := 1;',
    'end;',
    'function TImplB.Get: Integer;',
    'begin',
    '  Result := 2;',
    'end;',
    'end.'
    ]));
  TDLWorkDir.WriteAsciiCrlf(File2, TT2.Join([
    'unit uGenFix2;',
    'interface',
    'type',
    '  TBaseFix2 = class',
    '    /// <summary>A virtual hook.</summary>',
    '    /// <remarks>',
    '    /// <!-- drag-lint:auto BEGIN -->',
    '    /// <para>Called from: uGenFix2.DriveFix2 (uGenFix2.pas)</para>',
    '    /// <para>Overridden by: P.TC1.Hook, P.TC2.Hook</para>',
    '    /// <!-- drag-lint:auto END -->',
    '    /// </remarks>',
    '    procedure Hook; virtual;',
    '    /// <summary>An old hook.</summary>',
    '    /// <remarks>',
    '    /// <!-- drag-lint:auto BEGIN -->',
    '    /// <para>Called from: uGenFix2.DriveFix2 (uGenFix2.pas)</para>',
    '    /// <para>Deprecated: use HookX, HookY</para>',
    '    /// <!-- drag-lint:auto END -->',
    '    /// </remarks>',
    '    procedure OldHook; deprecated ''use HookX, HookY'';',
    '  end;',
    'procedure DriveFix2;',
    'implementation',
    'procedure TBaseFix2.Hook;',
    'begin',
    'end;',
    'procedure TBaseFix2.OldHook;',
    'begin',
    'end;',
    'procedure DriveFix2;',
    'var',
    '  B: TBaseFix2;',
    'begin',
    '  B := TBaseFix2.Create;',
    '  try',
    '    B.Hook;',
    '    B.OldHook;',
    '  finally',
    '    B.Free;',
    '  end;',
    'end;',
    'end.'
    ]));
  TDLWorkDir.WriteAsciiCrlf(File3, TT2.Join([
    'unit uLeakPure;',
    'interface',
    'type',
    '  TRecursiveHelper = class',
    '    function Target(A: Integer): Integer;',
    '    function Drive(A: Integer): Integer;',
    '  end;',
    'implementation',
    'function TRecursiveHelper.Target(A: Integer): Integer;',
    'begin',
    '  Result := A + 1;',
    'end;',
    'function TRecursiveHelper.Drive(A: Integer): Integer;',
    'begin',
    '  Result := Target(A) * 2;',
    'end;',
    'end.'
    ]));
  var Db: string:= TPath.Combine(FWork, 'fx.sqlite');
  FIndexExit:= TT2.IndexProc(FWork, Db, FWork).ExitCode;
  FExit1:= DocumentAll(Db);
  FText1:= TFile.ReadAllText(File1);
  FHash1:= Sha(File1);
  FUsedLine1:= LineOf(FText1, 'Used in units:');
  var Text1b: string:= TFile.ReadAllText(File2);
  FHash1b:= Sha(File2);
  FHookLines1:= nil;
  for var L: string in TT2.SplitLines(Text1b) do
    if TT2.Rx(L, 'Called from:') then
      FHookLines1:= FHookLines1 + [L];
  var Text1c: string:= TFile.ReadAllText(File3);
  FHash1c:= Sha(File3);
  FLeakCalled1:= LineOf(Text1c, 'Called from:');
  FExit2:= DocumentAll(Db);
  FHash2:= Sha(File1);
  FHash2b:= Sha(File2);
  FHash2c:= Sha(File3);
  FLeakCalled2:= LineOf(TFile.ReadAllText(File3), 'Called from:');
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.Pass1ExitsZero(pIdx: Integer);
begin
  Assert.AreEqual(0, FExit1[pIdx], 'document pass 1 exit code, symbol ' + IntToStr(pIdx) + ': ' + FMsg[pIdx]);  // dl:ok index-possibly-out-of-range@7d53 -- REVIEWED 2026-12-03 DTEST2a: pIdx is a TestCase row 0..3 into a 4-element table; a miss fails the test
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.StaleComplexityDropped;
begin
  Assert.IsFalse(TT2.Rx(FText1, 'Complexity: 999'), 'Complexity: 999 present after pass 1?');
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.UsedInUnitsRendered;
begin
  Assert.AreNotEqual('', FUsedLine1, 'no Used in units: line in uGenFix1.pas after pass 1');
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.UsedInUnitsNoTImplA;
begin
  Assert.IsFalse(TT2.Rx(FUsedLine1, 'TImplA'), FUsedLine1);
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.UsedInUnitsNoTImplB;
begin
  Assert.IsFalse(TT2.Rx(FUsedLine1, 'TImplB'), FUsedLine1);
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.BothCalledFromRendered;
begin
  Assert.AreEqual(2, Integer(Length(FHookLines1)), 'Called from: lines');
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.HookCalledFromNoOverriddenBy;
begin
  var Line: string:= (if Length(FHookLines1) >= 1 then FHookLines1[0] else '');
  Assert.IsFalse(TT2.Rx(Line, 'P\.TC2\.Hook'), Line);
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.OldHookCalledFromNoDeprecatedToken;
begin
  var Line: string:= (if Length(FHookLines1) >= 2 then FHookLines1[1] else '');
  Assert.IsFalse(TT2.Rx(Line, '\bHookY\b'), Line);
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.TargetCalledFromFullAfterPass1;
begin
  Assert.IsTrue(TT2.Rx(FLeakCalled1, CALLED_FULL), FLeakCalled1);
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.Pass2ExitsZero(pIdx: Integer);
begin
  Assert.AreEqual(0, FExit2[pIdx], 'document pass 2 exit code, symbol ' + IntToStr(pIdx) + ': ' + FMsg[pIdx + 4]);  // dl:ok index-possibly-out-of-range@f508 -- REVIEWED 2026-12-03 DTEST2a: pIdx is a TestCase row 0..3 into a 4-element table; a miss fails the test
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.TargetCalledFromFullAfterPass2;
begin
  Assert.IsTrue(TT2.Rx(FLeakCalled2, CALLED_FULL), FLeakCalled2);
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.TargetCalledFromNotTruncated;
begin
  Assert.IsFalse(TT2.Rx(FLeakCalled2, '\buLeak\b'), FLeakCalled2);
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.FixedPointGenFix1;
begin
  Assert.AreEqual(FHash1, FHash2, 'pass1 vs pass2 hash');
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.FixedPointGenFix2;
begin
  Assert.AreEqual(FHash1b, FHash2b, 'pass1 vs pass2 hash');
end;

procedure TT2a2AutodocDocumentIsFixedPointTest.FixedPointLeakPure;
begin
  Assert.AreEqual(FHash1c, FHash2c, 'pass1 vs pass2 hash');
end;

initialization
  TDUnitX.RegisterTestFixture(TT2a2AutodocDocumentIsFixedPointTest);

end.
