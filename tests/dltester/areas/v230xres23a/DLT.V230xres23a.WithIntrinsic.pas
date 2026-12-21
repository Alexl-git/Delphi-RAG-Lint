unit DLT.V230xres23a.WithIntrinsic;

/// <summary>2.3 lane XRES23A (rows X7 and X5): a `with` whose target is a SUBSCRIPT -- an array element, a
/// default indexed property element, a member path then a subscript -- types its target, so the bare names in
/// its body bind to the element's members, and a name the element does not declare falls through to the outer
/// scope; an intrinsic call as a receiver head (`SizeOf`, `Trunc`, `Round`, `Chr`, `Default(T)`, `Concat` and
/// `Length` of a string) gives the type its result has.</summary>
/// <remarks>Fixture tests\fixtures\v230xres23a (project only, directory index, no library). W* / I* are RED on
/// resolver 2.2.0; C* are positive controls (bound before and after); N* negative controls (a name nothing
/// declares, and a function no index declares, stay unbound). Category v230xres23a.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Subscript with-targets and intrinsic receiver heads.</summary>
  [TestFixture]
  [Category('v230xres23a')]
  TDLV230xres23aWithIntrinsicTest = class
  strict private
    FWork: string;
    FDb: string;
    function Bound(pLine: Integer; const pName: string; const pKind: string = ''): string;
  public
    /// <summary>Indexes the fixture directory.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>W1 `with Ps[I] do Touch`: a dynamic-array element types the target.</summary>
    [Test] procedure W1ArrayElement;
    /// <summary>W2 `with L[1] do Touch`: the default indexed property's type types the target.</summary>
    [Test] procedure W2DefaultPropertyElement;
    /// <summary>W3 `with H.Recs[2] do Bump`: a member path, then a static-array element of a record.</summary>
    [Test] procedure W3MemberPathElement;
    /// <summary>W4 `with H.Arr[I] do Code:= Name.Len`: a field write and a function read on the element.</summary>
    [Test] procedure W4ReadWriteAndChain;
    /// <summary>W5 `with Rs[1], Ps[0] do`: both entities typed; the second is read in the scope of the first.</summary>
    [Test] procedure W5TwoSubscriptEntities;
    /// <summary>W6 `with Ps[I] do X23Free`: a name the element does not declare binds in the outer scope.</summary>
    [Test] procedure W6NonMemberFallsThrough;
    /// <summary>I1 `Length(S).Twice` / `SizeOf(S).Twice`: Integer results.</summary>
    [Test] procedure I1IntegerResults;
    /// <summary>I2 `Trunc(D).Halve` / `Round(D).Halve`: Int64 results.</summary>
    [Test] procedure I2Int64Results;
    /// <summary>I3 `Chr(65).IsX`: a Char result.</summary>
    [Test] procedure I3CharResult;
    /// <summary>I4 `Default(TX23Rec).Val`: the type argument.</summary>
    [Test] procedure I4DefaultOfType;
    /// <summary>I5 `Concat(S, S).Len`: a string result.</summary>
    [Test] procedure I5ConcatOfStrings;
    /// <summary>C1 CONTROL `with H do Clear`: a plain-name target binds before and after.</summary>
    [Test] procedure C1NameTargetControl;
    /// <summary>N1 NEGATIVE `with Ps[I] do Missing`: nothing declares it -- stays unbound.</summary>
    [Test] procedure N1UndeclaredStaysUnbound;
    /// <summary>N2 NEGATIVE `Pos('a', S).Twice`: no index declares Pos -- stays unbound.</summary>
    [Test] procedure N2UnknownFunctionStaysUnbound;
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
  USE_UNIT = 'uX23Use.pas';
  { fixture lines (tests\fixtures\v230xres23a\uX23Use.pas) }
  LN_ARRAY = 18;
  LN_DEFPROP = 19;
  LN_MEMBER_PATH = 20;
  LN_READ_WRITE = 21;
  LN_TWO_ENT = 22;
  LN_TWO_BUMP = 24;
  LN_TWO_TOUCH = 25;
  LN_FALL_THROUGH = 27;
  LN_NAME_CONTROL = 28;
  LN_MISSING = 29;
  LN_LENGTH = 36;
  LN_SIZEOF = 37;
  LN_TRUNC = 38;
  LN_ROUND = 39;
  LN_CHR = 40;
  LN_DEFAULT = 41;
  LN_CONCAT = 42;
  LN_POS = 43;

{ the symbol a ref named pName on the line binds (any ref kind but type uses, or only pKind); a bound ref wins
  when the name has several refs on the line; '' when none binds }
function TDLV230xres23aWithIntrinsicTest.Bound(pLine: Integer; const pName, pKind: string): string;
begin
  var Q: string:=
    'SELECT MAX(COALESCE((SELECT qualified_name FROM symbols WHERE id=r.symbol_id), r.external_target, '''')) AS b ' +
    'FROM refs r JOIN files f ON f.id=r.file_id WHERE f.path LIKE ''%\' + USE_UNIT + ''' AND r.start_line=' +
    IntToStr(pLine) + ' AND r.name_text=''' + pName + ''' AND r.kind NOT IN (''type_use'', ''type-ref'')';
  if pKind <> '' then
    Q:= Q + ' AND r.kind=''' + pKind + '''';
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork, Q);
  Result:= if R.RowCount = 1 then R.Cell(0, 'b') else '<' + IntToStr(R.RowCount) + ' rows>';
end;

procedure TDLV230xres23aWithIntrinsicTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230xres23a');
  FDb:= TPath.Combine(FWork, 'v230xres23a.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\v230xres23a'), FDb, FWork).ExitCode, 'index exit');
end;

procedure TDLV230xres23aWithIntrinsicTest.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

procedure TDLV230xres23aWithIntrinsicTest.W1ArrayElement;
begin
  Assert.AreEqual('uX23Types.TX23Item.Touch', Bound(LN_ARRAY, 'Touch'), 'with Ps[I] do Touch');
end;

procedure TDLV230xres23aWithIntrinsicTest.W2DefaultPropertyElement;
begin
  Assert.AreEqual('uX23Types.TX23Item.Touch', Bound(LN_DEFPROP, 'Touch'), 'with L[1] do Touch');
end;

procedure TDLV230xres23aWithIntrinsicTest.W3MemberPathElement;
begin
  Assert.AreEqual('uX23Types.TX23Rec.Bump', Bound(LN_MEMBER_PATH, 'Bump'), 'with H.Recs[2] do Bump');
end;

procedure TDLV230xres23aWithIntrinsicTest.W4ReadWriteAndChain;
begin
  Assert.AreEqual('uX23Types.TX23Item.Code', Bound(LN_READ_WRITE, 'Code'), 'Code:=');
  Assert.AreEqual('uX23Types.TX23Item.Name', Bound(LN_READ_WRITE, 'Name'), 'Name');
  { Name.Len (a with member's string result, then a PROJECT helper) is not asserted: it stays unbound under a
    plain-name target too (with It do Name.Len), a separate gap from the subscript target. }
end;

procedure TDLV230xres23aWithIntrinsicTest.W5TwoSubscriptEntities;
begin
  Assert.AreEqual('uX23Use.X23With.Ps', Bound(LN_TWO_ENT, 'Ps'), 'Ps read in the scope of Rs[1]');
  Assert.AreEqual('uX23Types.TX23Rec.Bump', Bound(LN_TWO_BUMP, 'Bump'), 'Bump');
  Assert.AreEqual('uX23Types.TX23Item.Touch', Bound(LN_TWO_TOUCH, 'Touch'), 'Touch');
end;

procedure TDLV230xres23aWithIntrinsicTest.W6NonMemberFallsThrough;
begin
  Assert.AreEqual('uX23Types.X23Free', Bound(LN_FALL_THROUGH, 'X23Free'), 'X23Free');
end;

procedure TDLV230xres23aWithIntrinsicTest.I1IntegerResults;
begin
  Assert.AreEqual('uX23Types.TX23IntHelper.Twice', Bound(LN_LENGTH, 'Twice'), 'Length(S).Twice');
  Assert.AreEqual('uX23Types.TX23IntHelper.Twice', Bound(LN_SIZEOF, 'Twice'), 'SizeOf(S).Twice');
end;

procedure TDLV230xres23aWithIntrinsicTest.I2Int64Results;
begin
  Assert.AreEqual('uX23Types.TX23Int64Helper.Halve', Bound(LN_TRUNC, 'Halve'), 'Trunc(D).Halve');
  Assert.AreEqual('uX23Types.TX23Int64Helper.Halve', Bound(LN_ROUND, 'Halve'), 'Round(D).Halve');
end;

procedure TDLV230xres23aWithIntrinsicTest.I3CharResult;
begin
  { UpCase(C).IsX on the same line stays unbound (UpCase is a library function; no library here): MAX picks Chr's }
  Assert.AreEqual('uX23Types.TX23CharHelper.IsX', Bound(LN_CHR, 'IsX'), 'Chr(65).IsX');
end;

procedure TDLV230xres23aWithIntrinsicTest.I4DefaultOfType;
begin
  Assert.AreEqual('uX23Types.TX23Rec.Val', Bound(LN_DEFAULT, 'Val'), 'Default(TX23Rec).Val');
end;

procedure TDLV230xres23aWithIntrinsicTest.I5ConcatOfStrings;
begin
  Assert.AreEqual('uX23Types.TX23StrHelper.Len', Bound(LN_CONCAT, 'Len'), 'Concat(S, S).Len');
end;

procedure TDLV230xres23aWithIntrinsicTest.C1NameTargetControl;
begin
  Assert.AreEqual('uX23Types.TX23Holder.Clear', Bound(LN_NAME_CONTROL, 'Clear'), 'with H do Clear');
end;

procedure TDLV230xres23aWithIntrinsicTest.N1UndeclaredStaysUnbound;
begin
  Assert.AreEqual('', Bound(LN_MISSING, 'Missing'), 'Missing');
end;

procedure TDLV230xres23aWithIntrinsicTest.N2UnknownFunctionStaysUnbound;
begin
  Assert.AreEqual('', Bound(LN_POS, 'Twice'), 'Pos(..).Twice');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230xres23aWithIntrinsicTest);

end.