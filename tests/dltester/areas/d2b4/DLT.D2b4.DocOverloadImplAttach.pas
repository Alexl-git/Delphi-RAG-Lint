unit DLT.D2b4.DocOverloadImplAttach;

/// <summary>Each overload's implementation span and mined returns attach to its OWN body (run_doc_overload_impl_attach.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_overload_impl_attach.ps1 (14 checks -> 14 tests). Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Bug B (ADP1): SetRoutineImplRange pairs overload decl and body by signature (twin of run_doc_overload_impl_attach.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocOverloadImplAttachTest = class
  strict private
    FFx: TD4Fx;
    FIdxExit: Integer;
    FDocExit: Integer;
    FIntSpan: TArray<string>;
    FStrSpan: TArray<string>;
    FIntBlock: string;
    FStrBlock: string;
  public
    /// <summary>Indexes, reads the spans, applies document.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>Combine(A, B: Integer) row found.</summary>
    [Test] procedure IntRowFound;
    /// <summary>Combine(const S: string) row found.</summary>
    [Test] procedure StrRowFound;
    /// <summary>Combine(A, B: Integer) impl_start_line == 14.</summary>
    [Test] procedure IntStart;
    /// <summary>Combine(A, B: Integer) impl_end_line == 17.</summary>
    [Test] procedure IntEnd;
    /// <summary>Combine(const S: string) impl_start_line == 19.</summary>
    [Test] procedure StrStart;
    /// <summary>Combine(const S: string) impl_end_line == 22.</summary>
    [Test] procedure StrEnd;
    /// <summary>document --unit exit 0.</summary>
    [Test] procedure DocumentExitsZero;
    /// <summary>Combine(A, B: Integer) has a managed block.</summary>
    [Test] procedure IntHasBlock;
    /// <summary>Combine(const S: string) has a managed block.</summary>
    [Test] procedure StrHasBlock;
    /// <summary>(A, B) returns mentions 'A + B'.</summary>
    [Test] procedure IntMinesOwnBody;
    /// <summary>(A, B) returns does NOT mention Length(S).</summary>
    [Test] procedure IntNotOtherBody;
    /// <summary>(S) returns mentions Length(S).</summary>
    [Test] procedure StrMinesOwnBody;
    /// <summary>(S) returns does NOT mention 'A + B'.</summary>
    [Test] procedure StrNotOtherBody;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

const
  SIG_INT = '(A, B: Integer): Integer';
  SIG_STR = '(const S: string): Integer';

procedure TDLD2b4DocOverloadImplAttachTest.SetupFixture;
begin
  FFx:= TD4.Stage('ovimpl', 'uOverloadImplAttach', [
    'unit uOverloadImplAttach;', '', 'interface', '', 'type', '  TCalc = class', '  public',
    '    function Combine(A, B: Integer): Integer; overload;', '    function Combine(const S: string): Integer; overload;',
    '  end;', '', 'implementation', '', 'function TCalc.Combine(A, B: Integer): Integer;', 'begin',
    '  Result := A + B;', 'end;', '', 'function TCalc.Combine(const S: string): Integer;', 'begin',
    '  Result := Length(S);', 'end;', '', 'end.']);
  FIdxExit:= TD4.Reindex(FFx);
  var Q: string:= 'SELECT signature, impl_start_line AS s, impl_end_line AS e FROM symbols ' +
    'WHERE qualified_name=''uOverloadImplAttach.TCalc.Combine''';
  var Res:= TFX.Sql(FFx.Db, FFx.Work, Q);
  for var I: Integer:= 0 to Res.RowCount - 1 do
  begin
    var Span: TArray<string>:= [Res.Cell(I, 's'), Res.Cell(I, 'e')];
    if Res.Cell(I, 'signature') = SIG_INT then FIntSpan:= Span
    else if Res.Cell(I, 'signature') = SIG_STR then FStrSpan:= Span;
  end;
  TD4.Doc(FFx, ['--unit', FFx.Pas, '--apply', '--no-backup'], FDocExit);
  var Text: string:= TD1.Get(FFx.Pas);
  FIntBlock:= TD4.Block(Text, '^\s*function Combine\(A, B: Integer\): Integer; overload;\s*$');
  FStrBlock:= TD4.Block(Text, '^\s*function Combine\(const S: string\): Integer; overload;\s*$');
end;

procedure TDLD2b4DocOverloadImplAttachTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FFx.Work);
end;

procedure TDLD2b4DocOverloadImplAttachTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxExit, 'index exit');
end;

procedure TDLD2b4DocOverloadImplAttachTest.IntRowFound;
begin
  Assert.AreEqual(2, Integer(Length(FIntSpan)), 'Combine(A, B: Integer) row not found');
end;

procedure TDLD2b4DocOverloadImplAttachTest.StrRowFound;
begin
  Assert.AreEqual(2, Integer(Length(FStrSpan)), 'Combine(const S: string) row not found');
end;

procedure TDLD2b4DocOverloadImplAttachTest.IntStart;
begin
  Assert.IsTrue(Length(FIntSpan) = 2, 'row missing');
  Assert.AreEqual('14', FIntSpan[0], 'impl_start_line (ITS OWN body, not Combine(S)''s)');
end;

procedure TDLD2b4DocOverloadImplAttachTest.IntEnd;
begin
  Assert.IsTrue(Length(FIntSpan) = 2, 'row missing');
  Assert.AreEqual('17', FIntSpan[1], 'impl_end_line');
end;

procedure TDLD2b4DocOverloadImplAttachTest.StrStart;
begin
  Assert.IsTrue(Length(FStrSpan) = 2, 'row missing');
  Assert.AreEqual('19', FStrSpan[0], 'impl_start_line (ITS OWN body, not Combine(A,B)''s)');
end;

procedure TDLD2b4DocOverloadImplAttachTest.StrEnd;
begin
  Assert.IsTrue(Length(FStrSpan) = 2, 'row missing');
  Assert.AreEqual('22', FStrSpan[1], 'impl_end_line');
end;

procedure TDLD2b4DocOverloadImplAttachTest.DocumentExitsZero;
begin
  Assert.AreEqual(0, FDocExit, 'document exit');
end;

procedure TDLD2b4DocOverloadImplAttachTest.IntHasBlock;
begin
  Assert.IsTrue(FIntBlock.Contains('<!-- drag-lint:auto BEGIN -->'), FIntBlock);
end;

procedure TDLD2b4DocOverloadImplAttachTest.StrHasBlock;
begin
  Assert.IsTrue(FStrBlock.Contains('<!-- drag-lint:auto BEGIN -->'), FStrBlock);
end;

procedure TDLD2b4DocOverloadImplAttachTest.IntMinesOwnBody;
begin
  Assert.IsTrue(TD1.M(FIntBlock, 'Observed:.*A \+ B'), FIntBlock);
end;

procedure TDLD2b4DocOverloadImplAttachTest.IntNotOtherBody;
begin
  Assert.IsFalse(TD1.M(FIntBlock, 'Length\(S\)'), FIntBlock);
end;

procedure TDLD2b4DocOverloadImplAttachTest.StrMinesOwnBody;
begin
  Assert.IsTrue(TD1.M(FStrBlock, 'Observed:.*Length\(S\)'), FStrBlock);
end;

procedure TDLD2b4DocOverloadImplAttachTest.StrNotOtherBody;
begin
  Assert.IsFalse(TD1.M(FStrBlock, 'A \+ B'), FStrBlock);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocOverloadImplAttachTest);

end.
