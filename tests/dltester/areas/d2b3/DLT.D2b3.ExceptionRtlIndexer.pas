unit DLT.D2b3.ExceptionRtlIndexer;

/// <summary>DOCDRIFTEXC25: a documented exception raised by a library property accessor reached through `X[I]` or `X.Items` is not "never raised" when the library index holds the body; without a library the cref cannot be verified and is not reported.</summary>
/// <remarks>The library database is a fixture-built one passed as --library-db. EListError through TList.Get is the real-world shape; the fixture mirrors it with its own classes. Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>doc-drift "never raises" findings: five silent shapes with the library, three controls that still report, two no-library shapes.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3ExceptionRtlIndexerTest = class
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
    /// <summary>I1 default property on a global, silent with the library.</summary>
    [Test] procedure I1IndexGlobalSilent;
    /// <summary>I2 default property on a parameter, silent with the library.</summary>
    [Test] procedure I2IndexParamSilent;
    /// <summary>I3 explicit .Items[I], silent with the library.</summary>
    [Test] procedure I3ItemsMemberSilent;
    /// <summary>I4 default property on a local, silent with the library.</summary>
    [Test] procedure I4IndexLocalSilent;
    /// <summary>I5 one project hop above an indexer, silent with the library.</summary>
    [Test] procedure I5DelegateSilent;
    /// <summary>CONTROL C1: the indexed property raises another class, still reports.</summary>
    [Test] procedure C1OtherClassReports;
    /// <summary>CONTROL C2: the indexed property raises nothing, still reports.</summary>
    [Test] procedure C2QuietIndexReports;
    /// <summary>CONTROL C3: nothing in the body reaches a library routine, still reports.</summary>
    [Test] procedure C3NoAccessReports;
    /// <summary>NO LIBRARY: I1 cannot be verified, so it is not reported.</summary>
    [Test] procedure N1NoLibrarySilent;
    /// <summary>NO LIBRARY: C3 reaches nothing unresolved, so it is still reported.</summary>
    [Test] procedure N2NoLibraryNoAccessReports;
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
  EFakeListError = class(TObject)
  public
    constructor Create(const A: string);
  end;
  EFakeOther = class(TObject)
  public
    constructor Create(const A: string);
  end;

  TFakeList = class(TObject)
  private
    function Get(I: Integer): Pointer;
  public
    property Items[I: Integer]: Pointer read Get; default;
  end;

  TOtherList = class(TObject)
  private
    function Get(I: Integer): Pointer;
  public
    property Items[I: Integer]: Pointer read Get; default;
  end;

  TQuietList = class(TObject)
  private
    function Get(I: Integer): Pointer;
  public
    property Items[I: Integer]: Pointer read Get; default;
  end;

implementation

constructor EFakeListError.Create(const A: string); begin end;
constructor EFakeOther.Create(const A: string); begin end;

function TFakeList.Get(I: Integer): Pointer;
begin
  raise EFakeListError.Create('x');
end;

function TOtherList.Get(I: Integer): Pointer;
begin
  raise EFakeOther.Create('x');
end;

function TQuietList.Get(I: Integer): Pointer;
begin
  Result:= nil;
end;

end.
''';
  CApp = '''
unit App;

interface

uses FakeRtl;

var
  GList: TFakeList;
  GOther: TOtherList;
  GQuiet: TQuietList;

/// <summary>Default property on a global.</summary>
/// <exception cref="EFakeListError">The accessor raises it.</exception>
procedure I1IndexGlobal;
/// <summary>Default property on a parameter.</summary>
/// <exception cref="EFakeListError">The accessor raises it.</exception>
procedure I2IndexParam(L: TFakeList);
/// <summary>Explicit Items.</summary>
/// <exception cref="EFakeListError">The accessor raises it.</exception>
procedure I3ItemsMember;
/// <summary>Default property on a local.</summary>
/// <exception cref="EFakeListError">The accessor raises it.</exception>
procedure I4IndexLocal;
/// <summary>Delegates.</summary>
/// <exception cref="EFakeListError">One project hop down.</exception>
procedure I5Delegate;
/// <summary>Other class.</summary>
/// <exception cref="EFakeListError">Control, the accessor raises EFakeOther.</exception>
procedure C1OtherClass;
/// <summary>Quiet.</summary>
/// <exception cref="EFakeListError">Control, the accessor raises nothing.</exception>
procedure C2QuietIndex;
/// <summary>No access.</summary>
/// <exception cref="EFakeListError">Control, nothing reaches the library.</exception>
procedure C3NoAccess;

implementation

procedure I1IndexGlobal;
begin
  if GList[0] = nil then Exit;
end;

procedure I2IndexParam(L: TFakeList);
begin
  if L[1] = nil then Exit;
end;

procedure I3ItemsMember;
begin
  if GList.Items[0] = nil then Exit;
end;

procedure I4IndexLocal;
var
  L: TFakeList;
begin
  if L[2] = nil then Exit;
end;

procedure I5Delegate;
begin
  I1IndexGlobal;
end;

procedure C1OtherClass;
begin
  if GOther[0] = nil then Exit;
end;

procedure C2QuietIndex;
begin
  if GQuiet[0] = nil then Exit;
end;

procedure C3NoAccess;
begin
  GList:= nil;
end;

end.
''';

procedure TDLD2b3ExceptionRtlIndexerTest.SetupFixture;
begin
  var LibDb, ProjDb: string;
  FWork:= TD2b3.StageLibProj('d2b3rtlindexer', ['FakeRtl.pas', CFakeRtl], ['App.pas', CApp], LibDb, ProjDb);
  FWith:= TD2b3.NeverRaisedIn(ProjDb, LibDb, FWork);
  FNone:= TD2b3.NeverRaisedIn(ProjDb, 'none', FWork);
end;

procedure TDLD2b3ExceptionRtlIndexerTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3ExceptionRtlIndexerTest.SanityFindingsExist;
begin
  Assert.AreNotEqual(',', FWith, 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlIndexerTest.I1IndexGlobalSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'I1IndexGlobal'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlIndexerTest.I2IndexParamSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'I2IndexParam'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlIndexerTest.I3ItemsMemberSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'I3ItemsMember'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlIndexerTest.I4IndexLocalSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'I4IndexLocal'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlIndexerTest.I5DelegateSilent;
begin
  Assert.IsFalse(TD2b3.Has(FWith, 'I5Delegate'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlIndexerTest.C1OtherClassReports;
begin
  Assert.IsTrue(TD2b3.Has(FWith, 'C1OtherClass'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlIndexerTest.C2QuietIndexReports;
begin
  Assert.IsTrue(TD2b3.Has(FWith, 'C2QuietIndex'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlIndexerTest.C3NoAccessReports;
begin
  Assert.IsTrue(TD2b3.Has(FWith, 'C3NoAccess'), 'reported: ' + FWith);
end;

procedure TDLD2b3ExceptionRtlIndexerTest.N1NoLibrarySilent;
begin
  Assert.IsFalse(TD2b3.Has(FNone, 'I1IndexGlobal'), 'reported: ' + FNone);
end;

procedure TDLD2b3ExceptionRtlIndexerTest.N2NoLibraryNoAccessReports;
begin
  Assert.IsTrue(TD2b3.Has(FNone, 'C3NoAccess'), 'reported: ' + FNone);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3ExceptionRtlIndexerTest);

end.
