unit DLT.Doc1.ExceptionReraiseVar;

/// <summary>document resolves `raise E` through the enclosing `on E: T do` handler and drops unresolvable variable raises (run_doc_exception_reraise_var.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_exception_reraise_var.ps1 (17 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>document resolves `raise E` through the enclosing `on E: T do` handler and drops unresolvable variable raises (run_doc_exception_reraise_var.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1ExceptionReraiseVarTest = class
  strict private
    FWork: string;
    FText: string;
    FText2: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FStripRc: Integer;
    FMd5Orig: string;
    FMd5First: string;
    FMd5Second: string;
    FMd5Strip: string;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>document --apply exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>no exception cref="E" anywhere in the file.</summary>
    [Test] procedure NoCrefE;
    /// <summary>ReRaiseBase: `on E: Exception do ... raise E` -> cref="Exception".</summary>
    [Test] procedure ReRaiseBaseException;
    /// <summary>ReRaiseTyped: `on E: EConvertError do raise E` -> cref="EConvertError".</summary>
    [Test] procedure ReRaiseTypedConvertError;
    /// <summary>ReRaiseTwoHandlers: the SAME variable name bound twice resolves to BOTH types.</summary>
    [Test] procedure TwoHandlersBothTypes;
    /// <summary>...and to nothing else.</summary>
    [Test] procedure TwoHandlersNothingElse;
    /// <summary>CONTROL: PlainCtor keeps cref="EPlainThing" WITH its mined message.</summary>
    [Test] procedure PlainCtorMinedMessage;
    /// <summary>DottedCtor: `raise System.SysUtils.Exception.Create` -> cref="Exception", not "System".</summary>
    [Test] procedure DottedCtorCrefException;
    /// <summary>...and its message is still mined.</summary>
    [Test] procedure DottedCtorMessageMined;
    /// <summary>UnknownVar: `raise Err` (a local, no `on` binding) emits NO exception tag at all.</summary>
    [Test] procedure UnknownVarNoException;
    /// <summary>BareReRaise: a bare `raise;` emits NO exception tag.</summary>
    [Test] procedure BareReRaiseNoException;
    /// <summary>CONTROL: Quiet (raises nothing) gains no exception tag.</summary>
    [Test] procedure QuietGainsNothing;
    /// <summary>IDEMPOTENT: reindex + a second --apply is byte-identical.</summary>
    [Test] procedure SecondApplyByteIdentical;
    /// <summary>every emitted /// line is 7-bit ASCII.</summary>
    [Test] procedure DocLinesAscii;
    /// <summary>document --strip --apply exits 0.</summary>
    [Test] procedure StripExitsZero;
    /// <summary>INVERSE: strip(apply(original)) is byte-identical to the original.</summary>
    [Test] procedure StripInvertsApply;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  System.RegularExpressions;

const
  SOURCE =
    'unit reraise;' + #10 +
    'interface' + #10 +
    'uses' + #10 +
    '  System.SysUtils;' + #10 +
    'procedure ReRaiseBase;' + #10 +
    'procedure ReRaiseTyped;' + #10 +
    'procedure ReRaiseTwoHandlers;' + #10 +
    'procedure PlainCtor;' + #10 +
    'procedure DottedCtor;' + #10 +
    'procedure UnknownVar;' + #10 +
    'procedure BareReRaise;' + #10 +
    'procedure Quiet;' + #10 +
    'implementation' + #10 +
    'procedure ReRaiseBase;' + #10 +
    'begin' + #10 +
    '  try' + #10 +
    '    Beep;' + #10 +
    '  except' + #10 +
    '    on E: Exception do' + #10 +
    '    begin' + #10 +
    '      Sleep(1);' + #10 +
    '      raise E;' + #10 +
    '    end;' + #10 +
    '  end;' + #10 +
    'end;' + #10 +
    'procedure ReRaiseTyped;' + #10 +
    'begin' + #10 +
    '  try' + #10 +
    '    Beep;' + #10 +
    '  except' + #10 +
    '    on E: EConvertError do' + #10 +
    '      raise E;' + #10 +
    '  end;' + #10 +
    'end;' + #10 +
    'procedure ReRaiseTwoHandlers;' + #10 +
    'begin' + #10 +
    '  try' + #10 +
    '    Beep;' + #10 +
    '  except' + #10 +
    '    on E: EAbort do' + #10 +
    '      raise E;' + #10 +
    '    on E: EInOutError do' + #10 +
    '      raise E;' + #10 +
    '  end;' + #10 +
    'end;' + #10 +
    'procedure PlainCtor;' + #10 +
    'begin' + #10 +
    '  raise EPlainThing.Create(''plain message'');' + #10 +
    'end;' + #10 +
    'procedure DottedCtor;' + #10 +
    'begin' + #10 +
    '  raise System.SysUtils.Exception.Create(''dotted message'');' + #10 +
    'end;' + #10 +
    'procedure UnknownVar;' + #10 +
    'var' + #10 +
    '  Err: Exception;' + #10 +
    'begin' + #10 +
    '  Err := Exception.Create(''made elsewhere'');' + #10 +
    '  raise Err;' + #10 +
    'end;' + #10 +
    'procedure BareReRaise;' + #10 +
    'begin' + #10 +
    '  try' + #10 +
    '    Beep;' + #10 +
    '  except' + #10 +
    '    raise;' + #10 +
    '  end;' + #10 +
    'end;' + #10 +
    'procedure Quiet;' + #10 +
    'begin' + #10 +
    'end;' + #10 +
    'end.' + #10;

procedure TDLDoc1ExceptionReraiseVarTest.SetupFixture;
begin
  var Dir: string;
  FWork:= TD1.NewWork('reraise', Dir);
  var Pas: string:= Dir + '\reraise.pas';
  var Db: string:= FWork + '\r.sqlite';
  TD1.Put(Pas, SOURCE);
  FMd5Orig:= TD1.Md5(Pas);
  FIdxRc:= TD1.Idx(Dir, Db, FWork);
  FApplyRc:= TD1.Spawn(['document', '--unit', Pas, '--db', Db, '--apply'], FWork).ExitCode;
  FMd5First:= TD1.Md5(Pas);
  FText:= TD1.Get(Pas);
  TD1.Idx(Dir, Db, FWork);
  TD1.Spawn(['document', '--unit', Pas, '--db', Db, '--apply'], FWork);
  FMd5Second:= TD1.Md5(Pas);
  FText2:= TD1.Get(Pas);
  FStripRc:= TD1.Spawn(['document', '--unit', Pas, '--db', Db, '--strip', '--apply'], FWork).ExitCode;
  FMd5Strip:= TD1.Md5(Pas);
end;

procedure TDLDoc1ExceptionReraiseVarTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1ExceptionReraiseVarTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLDoc1ExceptionReraiseVarTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLDoc1ExceptionReraiseVarTest.NoCrefE;
begin
  Assert.IsFalse(TD1.M(FText, '<exception cref="E">'), FText);
end;

procedure TDLDoc1ExceptionReraiseVarTest.ReRaiseBaseException;
begin
  Assert.IsTrue(TD1.M(TD1.DocBlock(FText, 'ReRaiseBase'), '<exception cref="Exception">'), TD1.DocBlock(FText, 'ReRaiseBase'));
end;

procedure TDLDoc1ExceptionReraiseVarTest.ReRaiseTypedConvertError;
begin
  Assert.IsTrue(TD1.M(TD1.DocBlock(FText, 'ReRaiseTyped'), '<exception cref="EConvertError">'), TD1.DocBlock(FText, 'ReRaiseTyped'));
end;

procedure TDLDoc1ExceptionReraiseVarTest.TwoHandlersBothTypes;
begin
  var B: string:= TD1.DocBlock(FText, 'ReRaiseTwoHandlers');
  Assert.IsTrue(TD1.M(B, '<exception cref="EAbort">') and TD1.M(B, '<exception cref="EInOutError">'), B);
end;

procedure TDLDoc1ExceptionReraiseVarTest.TwoHandlersNothingElse;
begin
  var B: string:= TD1.DocBlock(FText, 'ReRaiseTwoHandlers');
  Assert.AreEqual(2, TRegEx.Matches(B, '<exception cref=', [roIgnoreCase]).Count, B);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1b: exactly two handler types in the fixture
end;

procedure TDLDoc1ExceptionReraiseVarTest.PlainCtorMinedMessage;
begin
  Assert.IsTrue(TD1.M(TD1.DocBlock(FText, 'PlainCtor'), '<exception cref="EPlainThing"><!-- drag-lint:auto exc -->plain message</exception>'), TD1.DocBlock(FText, 'PlainCtor'));
end;

procedure TDLDoc1ExceptionReraiseVarTest.DottedCtorCrefException;
begin
  var B: string:= TD1.DocBlock(FText, 'DottedCtor');
  Assert.IsTrue(TD1.M(B, '<exception cref="Exception">') and not TD1.M(B, '<exception cref="System">'), B);
end;

procedure TDLDoc1ExceptionReraiseVarTest.DottedCtorMessageMined;
begin
  Assert.IsTrue(TD1.M(TD1.DocBlock(FText, 'DottedCtor'), 'dotted message'), TD1.DocBlock(FText, 'DottedCtor'));
end;

procedure TDLDoc1ExceptionReraiseVarTest.UnknownVarNoException;
begin
  Assert.IsFalse(TD1.M(TD1.DocBlock(FText, 'UnknownVar'), '<exception'), TD1.DocBlock(FText, 'UnknownVar'));
end;

procedure TDLDoc1ExceptionReraiseVarTest.BareReRaiseNoException;
begin
  Assert.IsFalse(TD1.M(TD1.DocBlock(FText, 'BareReRaise'), '<exception'), TD1.DocBlock(FText, 'BareReRaise'));
end;

procedure TDLDoc1ExceptionReraiseVarTest.QuietGainsNothing;
begin
  Assert.IsFalse(TD1.M(TD1.DocBlock(FText, 'Quiet'), '<exception'), TD1.DocBlock(FText, 'Quiet'));
end;

procedure TDLDoc1ExceptionReraiseVarTest.SecondApplyByteIdentical;
begin
  Assert.AreEqual(FMd5First, FMd5Second, 'md5');
end;

procedure TDLDoc1ExceptionReraiseVarTest.DocLinesAscii;
begin
  var Bad: Integer:= 0;
  for var L: string in TD1.Lines(FText2) do
    if TD1.M(L, '^\s*///') then
      for var C: Char in L do
        if Ord(C) > 126 then Inc(Bad);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1b: 7-bit ASCII upper bound of the old runner check
  Assert.AreEqual(0, Bad, 'non-ASCII chars in /// lines');
end;

procedure TDLDoc1ExceptionReraiseVarTest.StripExitsZero;
begin
  Assert.AreEqual(0, FStripRc, 'strip exit');
end;

procedure TDLDoc1ExceptionReraiseVarTest.StripInvertsApply;
begin
  Assert.AreEqual(FMd5Orig, FMd5Strip, 'orig vs strip md5');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1ExceptionReraiseVarTest);

end.
