unit DLT.D2b3.ExceptionRtlCalleeScope;

/// <summary>C9 library-body raises: only units in the caller's uses answer a bare call; a virtual member reads descendants' overrides (run_doc_exception_rtl_callee_scope.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_exception_rtl_callee_scope.ps1 (7 tests, same expectations). The library database is a fixture-built one passed as --library-db (not the platform library). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>doc-drift "never raises" findings over a three-unit fake library.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3ExceptionRtlCalleeScopeTest = class
  strict private
    FWork: string;
    FWith: string;
    FNone: string;
  public
    /// <summary>Stages the fixture, indexes it and runs lint-all twice.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>0. sanity: the fixture produced findings at all.</summary>
    [Test] procedure SanityFindingsExist;
    /// <summary>S1Twin REPORTS (only an unused unit raises).</summary>
    [Test] procedure S1TwinReports;
    /// <summary>V1Virtual SILENT (an override raises).</summary>
    [Test] procedure V1VirtualSilent;
    /// <summary>CONTROL S2Twin silent (the used unit raises).</summary>
    [Test] procedure S2TwinSilent;
    /// <summary>CONTROL S3Twin silent (unit-scope short name).</summary>
    [Test] procedure S3TwinSilent;
    /// <summary>CONTROL V2Static still reports (static hide).</summary>
    [Test] procedure V2StaticReports;
    /// <summary>CONTROL C5 V1Virtual is not reported with --library-db none (DOCDRIFTEXC25: cannot verify).</summary>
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
  EScope = class(TObject)
  public
    constructor Create(const A: string);
  end;
  EVirt = class(TObject)
  public
    constructor Create(const A: string);
  end;
  EStat = class(TObject)
  public
    constructor Create(const A: string);
  end;

  TLibV = class(TObject)
  public
    procedure Go(const A: string); virtual;
    procedure Stat(const A: string);
  end;

  TLibV2 = class(TLibV)
  public
    procedure Go(const A: string); override;
    procedure Stat(const A: string);
  end;

procedure Twin(const A: string);

implementation

constructor EScope.Create(const A: string); begin end;
constructor EVirt.Create(const A: string); begin end;
constructor EStat.Create(const A: string); begin end;

procedure TLibV.Go(const A: string);
begin
end;

procedure TLibV.Stat(const A: string);
begin
end;

procedure TLibV2.Go(const A: string);
begin
  raise EVirt.Create(A);
end;

procedure TLibV2.Stat(const A: string);
begin
  raise EStat.Create(A);
end;

procedure Twin(const A: string);
begin
end;

end.
''';
  CFakeOther = '''
unit FakeOther;

interface

uses FakeRtl;

procedure Twin(const A: string);

implementation

procedure Twin(const A: string);
begin
  raise EScope.Create(A);
end;

end.
''';
  CFakeScoped = '''
unit Fake.Scoped;

interface

uses FakeRtl;

procedure Twin3(const A: string);

implementation

procedure Twin3(const A: string);
begin
  raise EScope.Create(A);
end;

end.
''';
  CApp = '''
unit App;

interface

uses FakeRtl;

/// <summary>Bare call, unused unit raises.</summary>
/// <exception cref="EScope">Only FakeOther.Twin raises it.</exception>
procedure S1Twin;
/// <summary>Virtual through the base.</summary>
/// <exception cref="EVirt">An override raises it.</exception>
procedure V1Virtual(const B: TLibV);
/// <summary>Static through the base.</summary>
/// <exception cref="EStat">Control: a hiding static member is no dispatch target.</exception>
procedure V2Static(const B: TLibV);

implementation

procedure S1Twin;
begin
  Twin('x');
end;

procedure V1Virtual(const B: TLibV);
begin
  B.Go('x');
end;

procedure V2Static(const B: TLibV);
begin
  B.Stat('x');
end;

end.
''';
  CApp2 = '''
unit App2;

interface

uses FakeRtl, FakeOther;

/// <summary>Bare call, used unit raises.</summary>
/// <exception cref="EScope">FakeOther.Twin raises it.</exception>
procedure S2Twin;

implementation

procedure S2Twin;
begin
  Twin('x');
end;

end.
''';
  CApp3 = '''
unit App3;

interface

uses FakeRtl, Scoped;

/// <summary>Bare call through a unit-scope short name.</summary>
/// <exception cref="EScope">Fake.Scoped.Twin3 raises it.</exception>
procedure S3Twin;

implementation

procedure S3Twin;
begin
  Twin3('x');
end;

end.
''';

procedure TDLD2b3ExceptionRtlCalleeScopeTest.SetupFixture;
begin
  var LibDb, ProjDb: string;
  FWork:= TD2b3.StageLibProj('d2b3rtlscope', ['FakeRtl.pas', CFakeRtl, 'FakeOther.pas', CFakeOther, 'Fake.Scoped.pas', CFakeScoped],
    ['App.pas', CApp, 'App2.pas', CApp2, 'App3.pas', CApp3], LibDb, ProjDb);
  FWith:= TD2b3.NeverRaisedIn(ProjDb, LibDb, FWork);
  FNone:= TD2b3.NeverRaisedIn(ProjDb, 'none', FWork);
end;

procedure TDLD2b3ExceptionRtlCalleeScopeTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3ExceptionRtlCalleeScopeTest.SanityFindingsExist;
begin
  Assert.AreNotEqual(',', FWith, 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeScopeTest.S1TwinReports;
begin
  Assert.IsTrue(TD2b3.Has(FWith, 'S1Twin'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeScopeTest.V1VirtualSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'V1Virtual'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeScopeTest.S2TwinSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'S2Twin'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeScopeTest.S3TwinSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'S3Twin'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeScopeTest.V2StaticReports;
begin
  Assert.IsTrue(TD2b3.Has(FWith, 'V2Static'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlCalleeScopeTest.C5NoLibraryCannotVerify;
begin
  Assert.IsFalse(TD2b3.Has(FNone, 'V1Virtual'), 'reported: ' + FNone);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3ExceptionRtlCalleeScopeTest);

end.
