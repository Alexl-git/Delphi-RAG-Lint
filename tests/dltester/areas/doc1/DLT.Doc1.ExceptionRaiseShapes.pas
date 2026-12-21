unit DLT.Doc1.ExceptionRaiseShapes;

/// <summary>document derives exception crefs from raise shapes -- Self/field raises emit nothing, a factory raise emits the factory's declared result class, casts and `on E:` keep the type (run_doc_exception_raise_shapes.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_exception_raise_shapes.ps1 (15 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>document derives exception crefs from raise shapes -- Self/field raises emit nothing, a factory raise emits the factory's declared result class, casts and `on E:` keep the type (run_doc_exception_raise_shapes.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1ExceptionRaiseShapesTest = class
  strict private
    FWork: string;
    FText: string;
    FText2: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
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
    /// <summary>1. `raise Self.FErr` does not emit cref="Self".</summary>
    [Test] procedure NoCrefSelf;
    /// <summary>2. BoomSelf: `raise Self.FErr` emits NO exception tag at all.</summary>
    [Test] procedure BoomSelfNoException;
    /// <summary>3. BoomField: `raise GHolder.FErr` emits NO exception tag (not cref="GHolder").</summary>
    [Test] procedure BoomFieldNoException;
    /// <summary>4. BoomFactory: `raise MakeError(42)` emits cref="Exception", the declared result of MakeError (2.1 TAILS21A;
    /// it emitted no tag before), never cref="MakeError".</summary>
    [Test] procedure BoomFactoryResultClass;
    /// <summary>...and cref="MakeError" appears nowhere in the file.</summary>
    [Test] procedure NoCrefMakeErrorAnywhere;
    /// <summary>5. CONTROL: `raise Exception(AcquireExceptionObject)` (name unknown to this index) KEEPS cref="Exception".</summary>
    [Test] procedure CastUnknownKeepsException;
    /// <summary>6. CONTROL: `raise EMine(AcquireExceptionObject)` (a TYPE this index knows) KEEPS cref="EMine".</summary>
    [Test] procedure CastKnownKeepsEMine;
    /// <summary>7. BoomWrappedHandler: `on E:` wrapped onto the next line -> cref="Exception".</summary>
    [Test] procedure WrappedHandlerCrefException;
    /// <summary>...and never cref="E".</summary>
    [Test] procedure WrappedHandlerNeverCrefE;
    /// <summary>8. CONTROL: PlainCtor keeps cref="EPlainThing" WITH its mined message.</summary>
    [Test] procedure PlainCtorMinedMessage;
    /// <summary>9. IDEMPOTENT: reindex + a second --apply is byte-identical.</summary>
    [Test] procedure SecondApplyByteIdentical;
    /// <summary>10. every emitted /// line is 7-bit ASCII.</summary>
    [Test] procedure DocLinesAscii;
    /// <summary>11. INVERSE: strip(apply(original)) is byte-identical to the original.</summary>
    [Test] procedure StripInvertsApply;
  end;

implementation

uses
  DLT.Doc1.Util,
  DLT.WorkDir;

const
  SOURCE =
    'unit raiseshapes;' + #10 +
    'interface' + #10 +
    'uses' + #10 +
    '  System.SysUtils;' + #10 +
    'type' + #10 +
    '  EMine = class(Exception)' + #10 +
    '  end;' + #10 +
    '  THolder = class' + #10 +
    '  private' + #10 +
    '    FErr: Exception;' + #10 +
    '  public' + #10 +
    '    procedure BoomSelf;' + #10 +
    '  end;' + #10 +
    'procedure BoomField;' + #10 +
    'procedure BoomFactory;' + #10 +
    'procedure BoomCastUnknown;' + #10 +
    'procedure BoomCastKnown;' + #10 +
    'procedure BoomWrappedHandler;' + #10 +
    'procedure PlainCtor;' + #10 +
    'implementation' + #10 +
    'var' + #10 +
    '  GHolder: THolder;' + #10 +
    'function MakeError(ACode: Integer): Exception;' + #10 +
    'begin' + #10 +
    '  Result := Exception.Create(''made '' + IntToStr(ACode));' + #10 +
    'end;' + #10 +
    'procedure THolder.BoomSelf;' + #10 +
    'begin' + #10 +
    '  raise Self.FErr;' + #10 +
    'end;' + #10 +
    'procedure BoomField;' + #10 +
    'begin' + #10 +
    '  raise GHolder.FErr;' + #10 +
    'end;' + #10 +
    'procedure BoomFactory;' + #10 +
    'begin' + #10 +
    '  raise MakeError(42);' + #10 +
    'end;' + #10 +
    'procedure BoomCastUnknown;' + #10 +
    'begin' + #10 +
    '  raise Exception(AcquireExceptionObject);' + #10 +
    'end;' + #10 +
    'procedure BoomCastKnown;' + #10 +
    'begin' + #10 +
    '  raise EMine(AcquireExceptionObject);' + #10 +
    'end;' + #10 +
    'procedure BoomWrappedHandler;' + #10 +
    'begin' + #10 +
    '  try' + #10 +
    '    Beep;' + #10 +
    '  except' + #10 +
    '    on E:' + #10 +
    '      Exception do' + #10 +
    '      raise E;' + #10 +
    '  end;' + #10 +
    'end;' + #10 +
    'procedure PlainCtor;' + #10 +
    'begin' + #10 +
    '  raise EPlainThing.Create(''plain message'');' + #10 +
    'end;' + #10 +
    'end.' + #10;

procedure TDLDoc1ExceptionRaiseShapesTest.SetupFixture;
begin
  var Dir: string;
  FWork:= TD1.NewWork('raiseshapes', Dir);
  var Pas: string:= Dir + '\raiseshapes.pas';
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
  TD1.Spawn(['document', '--unit', Pas, '--db', Db, '--strip', '--apply'], FWork);
  FMd5Strip:= TD1.Md5(Pas);
end;

procedure TDLDoc1ExceptionRaiseShapesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1ExceptionRaiseShapesTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLDoc1ExceptionRaiseShapesTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLDoc1ExceptionRaiseShapesTest.NoCrefSelf;
begin
  Assert.IsFalse(TD1.M(FText, '<exception cref="Self">'), '(file-wide) cref="Self" is present');
end;

procedure TDLDoc1ExceptionRaiseShapesTest.BoomSelfNoException;
begin
  Assert.IsFalse(TD1.M(TD1.DocBlock(FText, 'BoomSelf'), '<exception'), TD1.DocBlock(FText, 'BoomSelf'));
end;

procedure TDLDoc1ExceptionRaiseShapesTest.BoomFieldNoException;
begin
  Assert.IsFalse(TD1.M(TD1.DocBlock(FText, 'BoomField'), '<exception'), TD1.DocBlock(FText, 'BoomField'));
end;

procedure TDLDoc1ExceptionRaiseShapesTest.BoomFactoryResultClass;
begin
  Assert.IsTrue(TD1.M(TD1.DocBlock(FText, 'BoomFactory'), '<exception cref="Exception">'), TD1.DocBlock(FText, 'BoomFactory'));
  Assert.IsFalse(TD1.M(TD1.DocBlock(FText, 'BoomFactory'), 'cref="MakeError"'), TD1.DocBlock(FText, 'BoomFactory'));
end;

procedure TDLDoc1ExceptionRaiseShapesTest.NoCrefMakeErrorAnywhere;
begin
  Assert.IsFalse(TD1.M(FText, '<exception cref="MakeError">'), '(file-wide) cref="MakeError" is present');
end;

procedure TDLDoc1ExceptionRaiseShapesTest.CastUnknownKeepsException;
begin
  Assert.IsTrue(TD1.M(TD1.DocBlock(FText, 'BoomCastUnknown'), '<exception cref="Exception">'), TD1.DocBlock(FText, 'BoomCastUnknown'));
end;

procedure TDLDoc1ExceptionRaiseShapesTest.CastKnownKeepsEMine;
begin
  Assert.IsTrue(TD1.M(TD1.DocBlock(FText, 'BoomCastKnown'), '<exception cref="EMine">'), TD1.DocBlock(FText, 'BoomCastKnown'));
end;

procedure TDLDoc1ExceptionRaiseShapesTest.WrappedHandlerCrefException;
begin
  Assert.IsTrue(TD1.M(TD1.DocBlock(FText, 'BoomWrappedHandler'), '<exception cref="Exception">'), TD1.DocBlock(FText, 'BoomWrappedHandler'));
end;

procedure TDLDoc1ExceptionRaiseShapesTest.WrappedHandlerNeverCrefE;
begin
  Assert.IsFalse(TD1.M(TD1.DocBlock(FText, 'BoomWrappedHandler'), '<exception cref="E">'), TD1.DocBlock(FText, 'BoomWrappedHandler'));
end;

procedure TDLDoc1ExceptionRaiseShapesTest.PlainCtorMinedMessage;
begin
  Assert.IsTrue(TD1.M(TD1.DocBlock(FText, 'PlainCtor'), '<exception cref="EPlainThing"><!-- drag-lint:auto exc -->plain message</exception>'), TD1.DocBlock(FText, 'PlainCtor'));
end;

procedure TDLDoc1ExceptionRaiseShapesTest.SecondApplyByteIdentical;
begin
  Assert.AreEqual(FMd5First, FMd5Second, 'md5');
end;

procedure TDLDoc1ExceptionRaiseShapesTest.DocLinesAscii;
begin
  var Bad: Integer:= 0;
  for var L: string in TD1.Lines(FText2) do
    if TD1.M(L, '^\s*///') then
      for var C: Char in L do
        if C > '~' then Inc(Bad);
  Assert.AreEqual(0, Bad, 'non-ASCII chars in /// lines');
end;

procedure TDLDoc1ExceptionRaiseShapesTest.StripInvertsApply;
begin
  Assert.AreEqual(FMd5Orig, FMd5Strip, 'orig vs strip md5');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1ExceptionRaiseShapesTest);

end.
