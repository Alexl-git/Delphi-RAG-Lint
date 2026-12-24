unit DLT.D2b3.ExceptionRtlCallee;

/// <summary>C9: a documented exception raised inside a library callee is not "never raised" when the library index holds the body (run_doc_exception_rtl_callee.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_exception_rtl_callee.ps1 (13 tests, same expectations). The library database is a fixture-built one passed as --library-db (not the platform library). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>doc-drift "never raises" findings: seven silent shapes, four control shapes that still report.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3ExceptionRtlCalleeTest = class
  strict private
    FWork: string;
    FWith: string;
    FNone: string;
  public
    /// <summary>Stages the fixture, indexes it and runs lint-all twice.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>0. sanity: the fixture produced the control findings at all.</summary>
    [Test] procedure SanityFindingsExist;
    /// <summary>R1Direct silent with the library.</summary>
    [Test] procedure R1DirectSilent;
    /// <summary>R2Delegate silent with the library.</summary>
    [Test] procedure R2DelegateSilent;
    /// <summary>R3Inherited silent with the library.</summary>
    [Test] procedure R3InheritedSilent;
    /// <summary>R4Abstract silent with the library.</summary>
    [Test] procedure R4AbstractSilent;
    /// <summary>R5Bare silent with the library.</summary>
    [Test] procedure R5BareSilent;
    /// <summary>R6Deep silent with the library.</summary>
    [Test] procedure R6DeepSilent;
    /// <summary>R7ClassCall silent with the library.</summary>
    [Test] procedure R7ClassCallSilent;
    /// <summary>CONTROL C1Quiet still reports.</summary>
    [Test] procedure C1QuietReports;
    /// <summary>CONTROL C2Other still reports.</summary>
    [Test] procedure C2OtherReports;
    /// <summary>CONTROL C3Own still reports.</summary>
    [Test] procedure C3OwnReports;
    /// <summary>CONTROL C4None still reports.</summary>
    [Test] procedure C4NoneReports;
    /// <summary>CONTROL C5 R1Direct is not reported with --library-db none (DOCDRIFTEXC25: cannot verify).</summary>
    [Test] procedure C5NoLibraryCannotVerify;
  end;

implementation

uses
  DLT.D2b3.Util,
  DLT.WorkDir;

const
  CFakeRtl = '''
unit FakeRtl;

interface

type
  ELibWrite = class(TObject)
  public
    constructor Create(const A: string);
  end;
  ELibOther = class(TObject)
  public
    constructor Create(const A: string);
  end;
  ELibDeep = class(TObject)
  public
    constructor Create(const A: string);
  end;
  ELibAbstract = class(TObject)
  public
    constructor Create(const A: string);
  end;
  ELibOpen = class(TObject)
  public
    constructor Create(const A: string);
  end;
  ELibFree = class(TObject)
  public
    constructor Create(const A: string);
  end;
  ELibInherited = class(TObject)
  public
    constructor Create(const A: string);
  end;

  TLibBase = class(TObject)
  public
    procedure WriteAbs(const A: string); virtual; abstract;
    procedure Inh(const A: string);
  end;

  TLibIni = class(TLibBase)
  public
    class function Open(const A: string): TLibIni;
    procedure WriteAbs(const A: string); override;
    procedure WriteIt(const A: string);
    procedure WriteOther(const A: string);
    procedure Deep(const A: string);
    procedure Quiet(const A: string);
  end;

procedure LibRaiser(const A: string);

implementation

constructor ELibWrite.Create(const A: string); begin end;
constructor ELibOther.Create(const A: string); begin end;
constructor ELibDeep.Create(const A: string); begin end;
constructor ELibAbstract.Create(const A: string); begin end;
constructor ELibOpen.Create(const A: string); begin end;
constructor ELibFree.Create(const A: string); begin end;
constructor ELibInherited.Create(const A: string); begin end;

procedure DeepHelper2(const A: string);
begin
  raise ELibDeep.Create(A);
end;

procedure DeepHelper1(const A: string);
begin
  DeepHelper2(A);
end;

procedure TLibBase.Inh(const A: string);
begin
  raise ELibInherited.Create(A);
end;

class function TLibIni.Open(const A: string): TLibIni;
begin
  raise ELibOpen.Create(A);
end;

procedure TLibIni.WriteAbs(const A: string);
begin
  raise ELibAbstract.Create(A);
end;

procedure TLibIni.WriteIt(const A: string);
begin
  raise ELibWrite.Create(A);
end;

procedure TLibIni.WriteOther(const A: string);
begin
  raise ELibOther.Create(A);
end;

procedure TLibIni.Deep(const A: string);
begin
  DeepHelper1(A);
end;

procedure TLibIni.Quiet(const A: string);
begin
end;

procedure LibRaiser(const A: string);
begin
  raise ELibFree.Create(A);
end;

end.
''';
  CApp = '''
unit App;

interface

uses FakeRtl;

type
  EProjOwn = class(TObject);

/// <summary>Direct.</summary>
/// <exception cref="ELibWrite">Member with a body.</exception>
procedure R1Direct;
/// <summary>Delegates.</summary>
/// <exception cref="ELibWrite">One project hop down.</exception>
procedure R2Delegate;
/// <summary>Inherited.</summary>
/// <exception cref="ELibInherited">Declared on the ancestor.</exception>
procedure R3Inherited;
/// <summary>Abstract.</summary>
/// <exception cref="ELibAbstract">An override raises it.</exception>
procedure R4Abstract(const B: TLibBase);
/// <summary>Bare.</summary>
/// <exception cref="ELibFree">Free routine.</exception>
procedure R5Bare;
/// <summary>Deep.</summary>
/// <exception cref="ELibDeep">Two hops inside the library.</exception>
procedure R6Deep;
/// <summary>Class receiver.</summary>
/// <exception cref="ELibOpen">Class function.</exception>
procedure R7ClassCall;
/// <summary>Quiet.</summary>
/// <exception cref="ELibWrite">Control, the member raises nothing.</exception>
procedure C1Quiet;
/// <summary>Other.</summary>
/// <exception cref="ELibWrite">Control, the member raises another class.</exception>
procedure C2Other;
/// <summary>Own.</summary>
/// <exception cref="EProjOwn">Control, a project class.</exception>
procedure C3Own;
/// <summary>None.</summary>
/// <exception cref="ELibWrite">Control, no call at all.</exception>
procedure C4None;

implementation

procedure R1Direct;
var
  Ini: TLibIni;
begin
  Ini.WriteIt('x');
end;

procedure R2Delegate;
begin
  R1Direct;
end;

procedure R3Inherited;
var
  Ini: TLibIni;
begin
  Ini.Inh('x');
end;

procedure R4Abstract(const B: TLibBase);
begin
  B.WriteAbs('x');
end;

procedure R5Bare;
begin
  LibRaiser('x');
end;

procedure R6Deep;
var
  Ini: TLibIni;
begin
  Ini.Deep('x');
end;

procedure R7ClassCall;
begin
  TLibIni.Open('x');
end;

procedure C1Quiet;
var
  Ini: TLibIni;
begin
  Ini.Quiet('x');
end;

procedure C2Other;
var
  Ini: TLibIni;
begin
  Ini.WriteOther('x');
end;

procedure C3Own;
var
  Ini: TLibIni;
begin
  Ini.WriteIt('x');
end;

procedure C4None;
begin
end;

end.
''';

procedure TDLD2b3ExceptionRtlCalleeTest.SetupFixture;
begin
  var LibDb, ProjDb: string;
  FWork:= TD2b3.StageLibProj('d2b3rtlcallee', ['FakeRtl.pas', CFakeRtl], ['App.pas', CApp], LibDb, ProjDb);
  FWith:= TD2b3.NeverRaisedIn(ProjDb, LibDb, FWork);
  FNone:= TD2b3.NeverRaisedIn(ProjDb, 'none', FWork);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.SanityFindingsExist;
begin
  Assert.AreNotEqual(',', FWith, 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.R1DirectSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'R1Direct'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.R2DelegateSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'R2Delegate'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.R3InheritedSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'R3Inherited'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.R4AbstractSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'R4Abstract'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.R5BareSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'R5Bare'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.R6DeepSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'R6Deep'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.R7ClassCallSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'R7ClassCall'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.C1QuietReports;
begin
  Assert.IsTrue(TD2b3.Has(FWith, 'C1Quiet'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.C2OtherReports;
begin
  Assert.IsTrue(TD2b3.Has(FWith, 'C2Other'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.C3OwnReports;
begin
  Assert.IsTrue(TD2b3.Has(FWith, 'C3Own'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.C4NoneReports;
begin
  Assert.IsTrue(TD2b3.Has(FWith, 'C4None'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeTest.C5NoLibraryCannotVerify;
begin
  Assert.IsFalse(TD2b3.Has(FNone, 'R1Direct'), 'reported: ' + FNone);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3ExceptionRtlCalleeTest);

end.
