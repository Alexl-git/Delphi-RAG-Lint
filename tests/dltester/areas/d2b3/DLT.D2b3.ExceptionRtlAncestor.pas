unit DLT.D2b3.ExceptionRtlAncestor;

/// <summary>A raise in a library body satisfies a cref naming an ancestor of the raised class (run_doc_exception_rtl_ancestor.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_exception_rtl_ancestor.ps1 (5 tests, same expectations). The library database is a fixture-built one passed as --library-db (not the platform library). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>doc-drift "never raises" findings with a fake library holding ESub below EBase.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3ExceptionRtlAncestorTest = class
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
    /// <summary>A1Anc is silent (the library body raises a descendant of the cref).</summary>
    [Test] procedure A1AncSilent;
    /// <summary>CONTROL A2Unrelated still reports.</summary>
    [Test] procedure A2UnrelatedReports;
    /// <summary>CONTROL A4Exact is silent (exact name).</summary>
    [Test] procedure A4ExactSilent;
    /// <summary>CONTROL A3 A1Anc is not reported with --library-db none (DOCDRIFTEXC25: cannot verify).</summary>
    [Test] procedure A3NoLibraryCannotVerify;
  end;

implementation

uses
  DLT.D2b3.Util,
  DLT.WorkDir;

const
  CLib = '''
unit FakeAnc;

interface

type
  EBase = class(TObject)
  public
    constructor Create(const A: string);
  end;
  ESub = class(EBase)
  end;
  EUnrelated = class(TObject)
  public
    constructor Create(const A: string);
  end;

  TLibA = class(TObject)
  public
    procedure Go(const A: string);
    procedure Other(const A: string);
  end;

implementation

constructor EBase.Create(const A: string); begin end;
constructor EUnrelated.Create(const A: string); begin end;

procedure TLibA.Go(const A: string);
begin
  raise ESub.Create(A);
end;

procedure TLibA.Other(const A: string);
begin
  raise EUnrelated.Create(A);
end;

end.
''';
  CApp = '''
unit App;

interface

uses FakeAnc;

/// <summary>Library body raises a descendant.</summary>
/// <exception cref="EBase">TLibA.Go raises ESub, a descendant.</exception>
procedure A1Anc(const B: TLibA);
/// <summary>Library body raises an unrelated class.</summary>
/// <exception cref="EBase">Control: EUnrelated is no EBase.</exception>
procedure A2Unrelated(const B: TLibA);
/// <summary>Exact match.</summary>
/// <exception cref="ESub">TLibA.Go raises exactly this.</exception>
procedure A4Exact(const B: TLibA);

implementation

procedure A1Anc(const B: TLibA);
begin
  B.Go('x');
end;

procedure A2Unrelated(const B: TLibA);
begin
  B.Other('x');
end;

procedure A4Exact(const B: TLibA);
begin
  B.Go('x');
end;

end.
''';

procedure TDLD2b3ExceptionRtlAncestorTest.SetupFixture;
begin
  var LibDb, ProjDb: string;
  FWork:= TD2b3.StageLibProj('d2b3rtlanc', ['FakeAnc.pas', CLib], ['App.pas', CApp], LibDb, ProjDb);
  FWith:= TD2b3.NeverRaisedIn(ProjDb, LibDb, FWork);
  FNone:= TD2b3.NeverRaisedIn(ProjDb, 'none', FWork);
end;

procedure TDLD2b3ExceptionRtlAncestorTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3ExceptionRtlAncestorTest.SanityFindingsExist;
begin
  Assert.AreNotEqual(',', FWith, 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlAncestorTest.A1AncSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'A1Anc'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlAncestorTest.A2UnrelatedReports;
begin
  Assert.IsTrue(TD2b3.Has(FWith, 'A2Unrelated'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlAncestorTest.A4ExactSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'A4Exact'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlAncestorTest.A3NoLibraryCannotVerify;
begin
  Assert.IsFalse(TD2b3.Has(FNone, 'A1Anc'), 'reported: ' + FNone);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3ExceptionRtlAncestorTest);

end.
