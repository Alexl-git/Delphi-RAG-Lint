unit DLT.T2a2.AutodocPureNotOnSideEffectingHandlers;

/// <summary>The generated doc block never calls a side-effecting routine pure: MutateRow (writes FRows[i].Skipped)
/// gets a Writes: line and no "Effect-free (proven)" / "Pure" paragraph; PureAdd (calls only a proven helper) does
/// get "Effect-free (proven)" and never the retired "Pure" label.</summary>
/// <remarks>Twin of tests\autotest\run_autodoc_pure_not_on_side_effecting_handlers.ps1 (8 checks -> 8 tests, same
/// expectations). The `document` verb runs in a SPAWNED engine (TFX.Document): the in-process verb keeps a symbol-id
/// cache across --db. Category t2a2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_autodoc_pure_not_on_side_effecting_handlers.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a2')]
  TT2a2AutodocPureNotOnSideEffectingHandlersTest = class
  strict private
    FWork: string;
    FIndexExit: Integer;
    FMutateExit: Integer;
    FPureExit: Integer;
    FMutateMsg: string;
    FPureMsg: string;
    FMutateBlock: string;
    FPureAddBlock: string;
    function BlockFor(const pText, pAnchor: string): string;
  public
    /// <summary>Writes the fixture, indexes it and documents MutateRow and PureAdd.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>ENGINE: index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>ENGINE: document MutateRow exits 0.</summary>
    [Test] procedure DocumentMutateRowExitsZero;
    /// <summary>ENGINE: document PureAdd exits 0.</summary>
    [Test] procedure DocumentPureAddExitsZero;
    /// <summary>THE PIN: MutateRow's Writes: line names FRows.</summary>
    [Test] procedure MutateRowWritesNamesFRows;
    /// <summary>THE PIN: MutateRow does NOT render the Effect-free (proven) paragraph.</summary>
    [Test] procedure MutateRowNoEffectFree;
    /// <summary>THE PIN: the retired Pure paragraph is not rendered for MutateRow.</summary>
    [Test] procedure MutateRowNoRetiredPure;
    /// <summary>CONTROL: PureAdd DOES render Effect-free (proven), so the gate is live.</summary>
    [Test] procedure PureAddRendersEffectFree;
    /// <summary>CONTROL: PureAdd does not render the retired Pure paragraph.</summary>
    [Test] procedure PureAddNoRetiredPure;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Process,
  DLT.WorkDir,
  DLT.FX,
  DLT.T2a2;

const
  EFFECT_FREE = '<para>Effect-free \(proven\)</para>';

function TT2a2AutodocPureNotOnSideEffectingHandlersTest.BlockFor(const pText, pAnchor: string): string;
begin
  var Lines: TArray<string>:= TT2.SplitLines(pText);
  var AnchorIdx: Integer:= -1;
  for var I: Integer:= 0 to High(Lines) do
    if TT2.Rx(Lines[I], TRegEx.Escape(pAnchor)) then
    begin
      AnchorIdx:= I;
      Break;
    end;
  if AnchorIdx < 0 then
    Exit('');
  var EndIdx: Integer:= -1;
  for var I: Integer:= AnchorIdx - 1 downto 0 do
  begin
    if TT2.Rx(Lines[I], 'drag-lint:auto END') then
    begin
      EndIdx:= I;
      Break;
    end;
    if TT2.Rx(Lines[I], '^\s*(procedure|function)\s+\S') then
      Break;
  end;
  if EndIdx < 0 then
    Exit(Lines[AnchorIdx]);
  var BeginIdx: Integer:= -1;
  for var I: Integer:= EndIdx - 1 downto 0 do
    if TT2.Rx(Lines[I], 'drag-lint:auto BEGIN') then
    begin
      BeginIdx:= I;
      Break;
    end;
  if BeginIdx < 0 then
    Exit(Lines[AnchorIdx]);
  Result:= '';
  for var I: Integer:= BeginIdx to EndIdx do
    Result:= Result + Lines[I] + #10;
  Result:= Result + Lines[AnchorIdx];
end;

procedure TT2a2AutodocPureNotOnSideEffectingHandlersTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a2purefix');
  var Pas: string:= TPath.Combine(FWork, 'uPureFix1.pas');
  TDLWorkDir.WriteAsciiCrlf(Pas, TT2.Join([
    'unit uPureFix1;',
    'interface',
    'type',
    '  TRowRec = record',
    '    Skipped: Boolean;',
    '  end;',
    '  TRows = TArray<TRowRec>;',
    '  TFixClass = class',
    '  private',
    '    FRows: TRows;',
    '    function Helper(A: Integer): Integer;',
    '  public',
    '    procedure MutateRow(AIndex: Integer);',
    '    function PureAdd(A, B: Integer): Integer;',
    '  end;',
    'implementation',
    'procedure TFixClass.MutateRow(AIndex: Integer);',
    'begin',
    '  FRows[AIndex].Skipped := True;',
    'end;',
    'function TFixClass.Helper(A: Integer): Integer;',
    'begin',
    '  Result := A;',
    'end;',
    'function TFixClass.PureAdd(A, B: Integer): Integer;',
    'begin',
    '  Result := Helper(A) + B;',
    'end;',
    'end.'
    ]));
  var Db: string:= TPath.Combine(FWork, 'fx.sqlite');
  FIndexExit:= TT2.IndexProc(FWork, Db, FWork).ExitCode;
  var R: TDLProcResult:= TFX.Document(['document', '--qname', 'uPureFix1.TFixClass.MutateRow', '--db', Db, '--apply', '--no-backup'], FWork);
  FMutateExit:= R.ExitCode;
  FMutateMsg:= R.Both;
  R:= TFX.Document(['document', '--qname', 'uPureFix1.TFixClass.PureAdd', '--db', Db, '--apply', '--no-backup'], FWork);
  FPureExit:= R.ExitCode;
  FPureMsg:= R.Both;
  var Text: string:= TFile.ReadAllText(Pas);
  FMutateBlock:= BlockFor(Text, 'procedure MutateRow');
  FPureAddBlock:= BlockFor(Text, 'function PureAdd');
end;

procedure TT2a2AutodocPureNotOnSideEffectingHandlersTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TT2a2AutodocPureNotOnSideEffectingHandlersTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TT2a2AutodocPureNotOnSideEffectingHandlersTest.DocumentMutateRowExitsZero;
begin
  Assert.AreEqual(0, FMutateExit, 'document MutateRow exit code: ' + FMutateMsg);
end;

procedure TT2a2AutodocPureNotOnSideEffectingHandlersTest.DocumentPureAddExitsZero;
begin
  Assert.AreEqual(0, FPureExit, 'document PureAdd exit code: ' + FPureMsg);
end;

procedure TT2a2AutodocPureNotOnSideEffectingHandlersTest.MutateRowWritesNamesFRows;
begin
  Assert.IsTrue(TT2.Rx(FMutateBlock, 'Writes:\s*FRows'), FMutateBlock);
end;

procedure TT2a2AutodocPureNotOnSideEffectingHandlersTest.MutateRowNoEffectFree;
begin
  Assert.IsFalse(TT2.Rx(FMutateBlock, EFFECT_FREE), FMutateBlock);
end;

procedure TT2a2AutodocPureNotOnSideEffectingHandlersTest.MutateRowNoRetiredPure;
begin
  Assert.IsFalse(TT2.Rx(FMutateBlock, '<para>Pure</para>'), FMutateBlock);
end;

procedure TT2a2AutodocPureNotOnSideEffectingHandlersTest.PureAddRendersEffectFree;
begin
  Assert.IsTrue(TT2.Rx(FPureAddBlock, EFFECT_FREE), FPureAddBlock);
end;

procedure TT2a2AutodocPureNotOnSideEffectingHandlersTest.PureAddNoRetiredPure;
begin
  Assert.IsFalse(TT2.Rx(FPureAddBlock, '<para>Pure</para>'), FPureAddBlock);
end;

initialization
  TDUnitX.RegisterTestFixture(TT2a2AutodocPureNotOnSideEffectingHandlersTest);

end.
