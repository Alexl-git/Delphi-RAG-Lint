unit DLT.V230xres23i.NamedPtr;

/// <summary>2.3 lane XRES23I (XRES23E tail): an inline var initialised from a lone value or parenless function of a
/// NAMED pointer type (`var W := PtrValue; W^[1].F`, `PFoo = ^TFoo`) is typed as the pointer, not its pointee, so
/// `W^`, `W^[I]` and their members bind.</summary>
/// <remarks>Fixture tests\fixtures\v230xres23i (project only, directory index, no library). S* are RED on the base
/// (781f58599); C* are positive controls bound before and after (auto-dereference of a pointer-typed var, a cast,
/// a named-pointer subscript, an explicitly typed var, the anonymous-pointer K1 of XRES23E); N* negative controls
/// stay unbound (a pointee without the member, an untyped Pointer, a dereferenced array, an Integer field).
/// Category v230xres23i.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Inline vars typed from named-pointer values.</summary>
  [TestFixture]
  [Category('v230xres23i')]
  TDLV230xres23iNamedPtrTest = class
  strict private
    FWork: string;
    FDb: string;
    function Bound(pLine: Integer; const pName: string): string;
  public
    /// <summary>Indexes the fixture directory.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>S1 `var P1:= X23iPTbl; P1^[I].Bump` (X23iPTbl: PX23iTbl): the pointee array's element.</summary>
    [Test] procedure S1LoneNamedPointerValueSubscript;
    /// <summary>S2 `var P2:= X23iPRec; P2^.Bump`: an explicit dereference of the var.</summary>
    [Test] procedure S2LoneNamedPointerValueDeref;
    /// <summary>S3 `var P4:= X23iGetP; P4^.Bump`: a parenless function returning PX23iRec.</summary>
    [Test] procedure S3ParenlessFunctionNamedPointer;
    /// <summary>S4 `var P6:= X23iPTbl; P6^[2].Ac.Twice`: a field of the element, then the Integer helper.</summary>
    [Test] procedure S4ElementFieldThenHelper;
    /// <summary>C1 CONTROL `P3.Bump` / `P5.Bump` / `P7.Bump`: auto-dereference of a var typed PX23iRec (lone value,
    /// cast, call with parens).</summary>
    [Test] procedure C1AutoDerefStillBinds;
    /// <summary>C2 CONTROL `PX23iRec(X)^`, `X23iPTbl^[I]`, `PX23iRec(X)` then `^`, an explicitly typed var.</summary>
    [Test] procedure C2CastSubscriptTypedControls;
    /// <summary>K1 CONTROL (XRES23E) `var K1:= X23iAnon^[I]; K1.Bump` with an ANONYMOUS pointer type.</summary>
    [Test] procedure K1AnonymousPointerUnchanged;
    /// <summary>N1 NEGATIVE `PX23iOther(X)` then `N1^.Bump`: the pointee declares no Bump.</summary>
    [Test] procedure N1PointeeWithoutMember;
    /// <summary>N2 NEGATIVE `var N2:= X23iRaw; N2^.Bump`: an untyped Pointer types nothing.</summary>
    [Test] procedure N2UntypedPointer;
    /// <summary>N3 NEGATIVE `var N3:= X23iPTbl; N3^.Bump`: the pointee is an array, no member Bump.</summary>
    [Test] procedure N3DerefArrayHasNoMember;
    /// <summary>N4 NEGATIVE `var N4:= X23iPRec; N4^.Ac.Bump`: an Integer field has no Bump.</summary>
    [Test] procedure N4IntegerFieldHasNoMember;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  USE_UNIT = 'uX23iUse.pas';
  { fixture lines (tests\fixtures\v230xres23i\uX23iUse.pas) }
  LN_P1_USE = 18;
  LN_P2_USE = 20;
  LN_P3_USE = 22;
  LN_P4_USE = 24;
  LN_P5_USE = 26;
  LN_P6_USE = 28;
  LN_P7_USE = 30;
  LN_C1_USE = 32;
  LN_C2_USE = 34;
  LN_C3_USE = 36;
  LN_K1_USE = 38;
  LN_C4_USE = 40;
  LN_N1_USE = 42;
  LN_N2_USE = 44;
  LN_N3_USE = 46;
  LN_N4_USE = 48;
  BUMP = 'uX23iTypes.TX23iRec.Bump';

{ the symbol a call / member-access ref named pName on the line binds; a bound ref wins when the name has several
  refs on the line; '' when none binds }
function TDLV230xres23iNamedPtrTest.Bound(pLine: Integer; const pName: string): string;
begin
  var Q: string:=
    'SELECT MAX(COALESCE((SELECT qualified_name FROM symbols WHERE id=r.symbol_id), r.external_target, '''')) AS b ' +
    'FROM refs r JOIN files f ON f.id=r.file_id WHERE f.path LIKE ''%\' + USE_UNIT + ''' AND r.start_line=' +
    IntToStr(pLine) + ' AND r.name_text=''' + pName + ''' AND r.kind IN (''call'', ''member-access'')';
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork, Q);
  Result:= if R.RowCount = 1 then R.Cell(0, 'b') else '<' + IntToStr(R.RowCount) + ' rows>';
end;

procedure TDLV230xres23iNamedPtrTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230xres23i');
  FDb:= TPath.Combine(FWork, 'v230xres23i.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\v230xres23i'), FDb, FWork).ExitCode, 'index exit');
end;

procedure TDLV230xres23iNamedPtrTest.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

procedure TDLV230xres23iNamedPtrTest.S1LoneNamedPointerValueSubscript;
begin
  Assert.AreEqual(BUMP, Bound(LN_P1_USE, 'Bump'), 'P1^[I].Bump');
end;

procedure TDLV230xres23iNamedPtrTest.S2LoneNamedPointerValueDeref;
begin
  Assert.AreEqual(BUMP, Bound(LN_P2_USE, 'Bump'), 'P2^.Bump');
end;

procedure TDLV230xres23iNamedPtrTest.S3ParenlessFunctionNamedPointer;
begin
  Assert.AreEqual(BUMP, Bound(LN_P4_USE, 'Bump'), 'P4^.Bump');
end;

procedure TDLV230xres23iNamedPtrTest.S4ElementFieldThenHelper;
begin
  Assert.AreEqual('uX23iTypes.TX23iRec.Ac', Bound(LN_P6_USE, 'Ac'), 'P6^[2].Ac');
  Assert.AreEqual('uX23iTypes.TX23iIntHelper.Twice', Bound(LN_P6_USE, 'Twice'), 'P6^[2].Ac.Twice');
end;

procedure TDLV230xres23iNamedPtrTest.C1AutoDerefStillBinds;
begin
  Assert.AreEqual(BUMP, Bound(LN_P3_USE, 'Bump'), 'P3.Bump');
  Assert.AreEqual(BUMP, Bound(LN_P5_USE, 'Bump'), 'P5.Bump');
  Assert.AreEqual(BUMP, Bound(LN_P7_USE, 'Bump'), 'P7.Bump');
end;

procedure TDLV230xres23iNamedPtrTest.C2CastSubscriptTypedControls;
begin
  Assert.AreEqual(BUMP, Bound(LN_C1_USE, 'Bump'), 'C1.Bump');
  Assert.AreEqual(BUMP, Bound(LN_C2_USE, 'Bump'), 'C2.Bump');
  Assert.AreEqual(BUMP, Bound(LN_C3_USE, 'Bump'), 'C3^.Bump');
  Assert.AreEqual(BUMP, Bound(LN_C4_USE, 'Bump'), 'C4^[I].Bump');
end;

procedure TDLV230xres23iNamedPtrTest.K1AnonymousPointerUnchanged;
begin
  Assert.AreEqual(BUMP, Bound(LN_K1_USE, 'Bump'), 'K1.Bump');
end;

procedure TDLV230xres23iNamedPtrTest.N1PointeeWithoutMember;
begin
  Assert.AreEqual('', Bound(LN_N1_USE, 'Bump'), 'N1^.Bump');
end;

procedure TDLV230xres23iNamedPtrTest.N2UntypedPointer;
begin
  Assert.AreEqual('', Bound(LN_N2_USE, 'Bump'), 'N2^.Bump');
end;

procedure TDLV230xres23iNamedPtrTest.N3DerefArrayHasNoMember;
begin
  Assert.AreEqual('', Bound(LN_N3_USE, 'Bump'), 'N3^.Bump');
end;

procedure TDLV230xres23iNamedPtrTest.N4IntegerFieldHasNoMember;
begin
  Assert.AreEqual('', Bound(LN_N4_USE, 'Bump'), 'N4^.Ac.Bump');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230xres23iNamedPtrTest);

end.