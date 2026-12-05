unit DLT.D2b1.DfmObjectTypeIsSearchable;

/// <summary>The component TYPE token of a .dfm object line (TZzWidget in `object edFirst: TZzWidget`) is
/// findable with `query --text --source dfm`, every instance of a repeated type is found, and a type
/// that is not in the DFM returns nothing.</summary>
/// <remarks>Twin of tests\autotest\run_dfm_object_type_is_searchable.ps1 (6 checks -> 6 tests, same
/// expectations; fixtures are areas\d2b1\fixtures\uTypeForm.pas.txt and uTypeForm.dfm.txt). Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_dfm_object_type_is_searchable.ps1 twin.</summary>
  [TestFixture]
  [Category('d2b1')]
  TDLD2bDfmTypeSearchTest = class
  strict private
    FWork: string;
    FDb: string;
    function TextHits(const pNeedle: string): string;
    function DfmHitCount(const pText: string): Integer;
  public
    /// <summary>Indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>C1 a property VALUE is still findable.</summary>
    [Test] procedure C1PropertyValueFindable;
    /// <summary>A component type is findable at all.</summary>
    [Test] procedure TypeFindable;
    /// <summary>N2 the hit names the .dfm and a line number.</summary>
    [Test] procedure HitNamesDfmAndLine;
    /// <summary>Both instances of the repeated type are found (count is answerable).</summary>
    [Test] procedure BothInstancesFound;
    /// <summary>A second, singleton type is also findable.</summary>
    [Test] procedure SingletonTypeFindable;
    /// <summary>N1 a type NOT in the DFM returns nothing.</summary>
    [Test] procedure AbsentTypeNotFound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.D2b1.Common,
  DLT.Engine,
  DLT.FX,
  DLT.WorkDir;

function TDLD2bDfmTypeSearchTest.TextHits(const pNeedle: string): string;
begin
  Result:= TDLEngine.Run(['query', '--text', pNeedle, '--db', FDb, '--source', 'dfm'], FWork).Both;
end;

function TDLD2bDfmTypeSearchTest.DfmHitCount(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(pText, 'uTypeForm\.dfm:\d+').Count;
end;

procedure TDLD2bDfmTypeSearchTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD2b.Stage('dfmtypesearch', ['uTypeForm.pas.txt', 'uTypeForm.dfm.txt'], Src);
  FDb:= TPath.Combine(FWork, 't.sqlite');
  TFX.Index(Src, FDb, FWork);
end;

procedure TDLD2bDfmTypeSearchTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDfmTypeSearchTest.C1PropertyValueFindable;
begin
  var Out_: string:= TextHits('A caption value that dfm-prop already indexed');
  Assert.IsTrue(Out_.Contains('uTypeForm.dfm'), Out_.Trim);
end;

procedure TDLD2bDfmTypeSearchTest.TypeFindable;
begin
  var Out_: string:= TextHits('TZzWidget');
  Assert.IsTrue(Out_.Contains('uTypeForm.dfm'), '0 matches means the object line type token is unindexed: ' + Out_.Trim);
end;

procedure TDLD2bDfmTypeSearchTest.HitNamesDfmAndLine;
begin
  var Out_: string:= TextHits('TZzWidget');
  Assert.IsTrue(DfmHitCount(Out_) >= 1, Out_.Trim);
end;

procedure TDLD2bDfmTypeSearchTest.BothInstancesFound;
begin
  var Out_: string:= TextHits('TZzWidget');
  Assert.IsTrue(DfmHitCount(Out_) >= 2, Format('found %d hit(s); every instance is needed', [DfmHitCount(Out_)]));
end;

procedure TDLD2bDfmTypeSearchTest.SingletonTypeFindable;
begin
  var Out_: string:= TextHits('TQqGrid');
  Assert.IsTrue(Out_.Contains('uTypeForm.dfm'), Out_.Trim);
end;

procedure TDLD2bDfmTypeSearchTest.AbsentTypeNotFound;
begin
  var Out_: string:= TextHits('TNoSuchWidgetAnywhere');
  Assert.IsFalse(Out_.Contains('uTypeForm.dfm'), 'indexing every identifier would satisfy the positive checks: ' + Out_.Trim);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDfmTypeSearchTest);

end.
