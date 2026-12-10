unit DLT.T5cs2.EnumHelperTests;

/// <summary>Twin of tests\refactor\run_enum_helper.ps1 (unit-test half, EnumHelperTests.dpr) : the runner compiles the console test program and runs it; this twin links the same engine units into DLTester1 and ports every Check of the program as one DUnitX test (83 tests, 1:1 with the runner's PASS/FAIL lines).</summary>
/// <remarks> The whole script runs ONCE in [SetupFixture]; each Check is recorded (TC4Rec) and one test case per check id asserts it. A duplicate check name gets the suffix ' #n' (n = occurrence). An exception that escapes a script step is counted and fails the extra test 'no exception escaped the script' (the runner prints EXCEPTION and exits 1). Scratch folders come from DLT.Temp. Category t5cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>tests\refactor\run_enum_helper.ps1 (unit-test half, EnumHelperTests.dpr) twin.</summary>
  [TestFixture]
  [Category('t5cs2')]
  TDLT5cs2EnumHelperTestsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner's program.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure EnumHelperTestsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Temp,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  DRagLint.Refactor.TextEdit,
  DRagLint.Refactor.EnumHelper;

var
  GRec: TC4Rec;
  GSeen: TArray<string>;
  GExc: Integer;
  GTmp: string;

/// <summary>The runner's Check: records the outcome under its name (duplicates get ' #n').</summary>
procedure Check(const AName: string; ACond: Boolean);
var
  Id: string;
  N, K: Integer;
begin
  N:= 1;
  for K:= 0 to High(GSeen) do
    if GSeen[K] = AName then Inc(N);
  SetLength(GSeen, Length(GSeen) + 1);
  GSeen[High(GSeen)]:= AName;
  Id:= AName;
  if N > 1 then Id:= AName + ' #' + IntToStr(N);
  GRec.Add(Id, ACond, 'FAIL  ' + AName);
end;





function ArrEq(const A: TArray<string>; const B: array of string): Boolean;
var
  I: Integer;
begin
  Result:= Length(A) = Length(B);
  if not Result then Exit;
  for I:= 0 to High(B) do
    if A[I] <> B[I] then Exit(False);
end;

{ Step 1-4: simple.pas -- TColor with no helper, no descriptions array. }
procedure TestSimpleResolve(const ADbPath: string);
var
  Store: ISymbolStore;
  R    : TEnumHelperResolve;
begin
  Store:= TSQLiteSymbolStore.Create(ADbPath);
  Store.Migrate;
  R:= TEnumHelperRefactoring.Resolve(Store, 'TColor');
  Check('simple: Found = True'          , R.Found);
  Check('simple: EnumName = TColor'     , R.EnumName = 'TColor');
  Check('simple: Members in order'      , ArrEq(R.Members, ['clRed', 'clGreen', 'clBlue']));
  Check('simple: HasHelper = False'     , not R.HasHelper);
  Check('simple: HelperSameUnit = False', not R.HelperSameUnit);
  Check('simple: HelperUnitPath = ''''' , R.HelperUnitPath = '');
  Check('simple: DescArrayName = ''''''', R.DescArrayName = '');
  Check('simple: EnumFileId > 0'        , R.EnumFileId > 0);
  Check('simple: EnumFilePath non-empty', R.EnumFilePath <> '');
  Check('simple: EnumEndLine > 0'       , R.EnumEndLine > 0);
end;

{ Step 5a: already_has_helper.pas -- TStatus + TStatusHelper in the SAME unit,
  plus a TStatusDescriptions const array in that same unit. }
procedure TestAlreadyHasHelper(const ADbPath: string);
var
  Store: ISymbolStore;
  R    : TEnumHelperResolve;
begin
  Store:= TSQLiteSymbolStore.Create(ADbPath);
  Store.Migrate;
  R:= TEnumHelperRefactoring.Resolve(Store, 'TStatus');
  Check('already-has-helper: Found = True'        , R.Found);
  Check('already-has-helper: HasHelper = True'     , R.HasHelper);
  Check('already-has-helper: HelperSameUnit = True', R.HelperSameUnit);
  Check('already-has-helper: DescArrayName'        , R.DescArrayName = 'TStatusDescriptions');
end;

{ Task 6b: explicit_ordinals.pas -- TSpec=(sp_Undefined=0, sp_Double=1,
  sp_Upper=2). Every member has an explicit ordinal (even though they happen
  to be sequential-from-0 in VALUE) -- Delphi's automatic-RTTI rule keys off
  the SOURCE using an explicit `= N` at all, not whether the resulting values
  are sequential, so HasExplicitOrdinal must be True here. }
procedure TestResolveExplicitOrdinal(const ADbPath: string);
var
  Store: ISymbolStore;
  R    : TEnumHelperResolve;
begin
  Store:= TSQLiteSymbolStore.Create(ADbPath);
  Store.Migrate;
  R:= TEnumHelperRefactoring.Resolve(Store, 'TSpec');
  Check('explicit-ordinal: Found = True'             , R.Found);
  Check('explicit-ordinal: EnumStartLine > 0'         , R.EnumStartLine > 0);
  Check('explicit-ordinal: HasExplicitOrdinal = True' , R.HasExplicitOrdinal);
end;

{ Task 6b review fix: MultiLineOrdinals.pas -- TStage=(stInit=1, stMid=5,
  stEnd=9) declared across MULTIPLE source lines (one member per line), with
  the explicit ordinals on lines AFTER the enum's own `type`/`TStage = (`
  line. This is the real-world MSCTYPES.PAS shape ReadDeclSpan exists for
  (Task 6b's doc comment says so explicitly) -- but neither explicit_ordinals
  .pas nor NegativeOrdinal.pas actually wraps across lines, so this is the
  first fixture that would catch a single-line-only span read: if
  ReadDeclSpan regressed to reading only EnumStartLine, this assertion would
  flip to False (stMid=5/stEnd=9's '=' signs live on lines the single-line
  read would never see) while stInit=1 (line 5, adjacent to the '(' on line
  4) might still accidentally be visible depending on exactly how "single
  line" was mis-implemented -- so this is a genuine multi-line witness, not
  redundant with the existing single-line fixtures. }
procedure TestResolveMultiLineOrdinal(const ADbPath: string);
var
  Store: ISymbolStore;
  R    : TEnumHelperResolve;
begin
  Store:= TSQLiteSymbolStore.Create(ADbPath);
  Store.Migrate;
  R:= TEnumHelperRefactoring.Resolve(Store, 'TStage');
  Check('multiline-ordinal: Found = True'            , R.Found);
  Check('multiline-ordinal: EnumStartLine > 0'        , R.EnumStartLine > 0);
  Check('multiline-ordinal: EnumEndLine > EnumStartLine (spans multiple lines)',
    R.EnumEndLine > R.EnumStartLine);
  Check('multiline-ordinal: HasExplicitOrdinal = True', R.HasExplicitOrdinal);
end;

{ simple.pas's TColor = (clRed, clGreen, clBlue) has NO explicit ordinals at
  all -- HasExplicitOrdinal must be False, so Build keeps using RTTI under
  the default (no behaviour change for the common case). }
procedure TestResolveSequentialNoExplicitOrdinal(const ADbPath: string);
var
  Store: ISymbolStore;
  R    : TEnumHelperResolve;
begin
  Store:= TSQLiteSymbolStore.Create(ADbPath);
  Store.Migrate;
  R:= TEnumHelperRefactoring.Resolve(Store, 'TColor');
  Check('sequential: HasExplicitOrdinal = False', not R.HasExplicitOrdinal);
end;

{ Step 5b: two-file case -- TMode declared in Mode.pas, TModeHelper declared
  in a SEPARATE unit ModeHelperUnit.pas. }
procedure TestSeparateUnitHelper(const ADbPath: string);
var
  Store: ISymbolStore;
  R    : TEnumHelperResolve;
begin
  Store:= TSQLiteSymbolStore.Create(ADbPath);
  Store.Migrate;
  R:= TEnumHelperRefactoring.Resolve(Store, 'TMode');
  Check('separate-unit: Found = True'         , R.Found);
  Check('separate-unit: HasHelper = True'      , R.HasHelper);
  Check('separate-unit: HelperSameUnit = False', not R.HelperSameUnit);
  Check('separate-unit: HelperUnitPath set'    , (R.HelperUnitPath <> '') and (Pos('ModeHelperUnit', R.HelperUnitPath) > 0));  // dl:ok pos-for-contains@0bed -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
end;

{ ---------------------------------------------------------------------------
  Task 3: GENERATE stage -- pure string-building, no store/index needed.
  Resolve records are constructed by hand (Members/EnumName/DescArrayName are
  the only fields GENERATE reads). --------------------------------------- }

function MakeColorResolve: TEnumHelperResolve;
begin
  Result:= Default(TEnumHelperResolve);
  Result.Found    := True;
  Result.EnumName := 'TColor';
  Result.Members  := ['clRed', 'clGreen', 'clBlue'];
  Result.DescArrayName:= '';
end;

const
  ALL_METHODS: TEnumHelperMethods =
    [ehmToByte, ehmFromByte, ehmToInteger, ehmFromInteger, ehmToString, ehmFromString];

{ Step 1-4: full method set, RTTI ToString/FromString. }
procedure TestGenerateAllRtti;
var
  R  : TEnumHelperResolve;
  Gen: TEnumHelperGen;
begin
  R:= MakeColorResolve;
  Gen:= TEnumHelperRefactoring.Generate(R, ALL_METHODS, tsmRtti);

  Check('gen-all-rtti: decl has helper header',
    Pos('TColorHelper = record helper for TColor', Gen.DeclText) > 0);  // dl:ok pos-for-contains@443c -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-all-rtti: decl has ToByte sig',
    Pos('function ToByte: Byte;', Gen.DeclText) > 0);  // dl:ok pos-for-contains@0ad9 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-all-rtti: decl has FromByte sig',
    Pos('class function FromByte(const AValue: Byte): TColor; static;', Gen.DeclText) > 0);  // dl:ok pos-for-contains@4a59 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-all-rtti: decl has end',
    Pos('end;', Gen.DeclText) > 0);  // dl:ok pos-for-contains@de7a -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1

  Check('gen-all-rtti: header comment',
    Pos('{ TColorHelper }', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@ed53 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-all-rtti: ToByte body Ord(Self)',
    Pos('Result := Ord(Self);', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@e7fc -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-all-rtti: FromByte case header',
    Pos('case AValue of', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@da63 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-all-rtti: FromByte arm clRed',
    Pos('Ord(clRed): Result := clRed;', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@1c4a -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-all-rtti: FromByte arm clGreen',
    Pos('Ord(clGreen): Result := clGreen;', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@8dd3 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-all-rtti: FromByte arm clBlue',
    Pos('Ord(clBlue): Result := clBlue;', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@d9da -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-all-rtti: FromByte else first member',
    Pos('else' + sLineBreak + '    Result := clRed;', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@98aa -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-all-rtti: RTTI ToString body',
    Pos('Result := GetEnumName(TypeInfo(TColor), Ord(Self));', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@af10 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-all-rtti: RTTI FromString body',
    Pos('Result := TColor(GetEnumValue(TypeInfo(TColor), AValue));', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@6baa -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-all-rtti: NeedsTypInfo = True', Gen.NeedsTypInfo);
end;

{ Step 5a: subset -- only ToByte + FromByte requested. }
procedure TestGenerateSubset;
var
  R  : TEnumHelperResolve;
  Gen: TEnumHelperGen;
begin
  R:= MakeColorResolve;
  Gen:= TEnumHelperRefactoring.Generate(R, [ehmToByte, ehmFromByte], tsmRtti);

  Check('gen-subset: has ToByte sig'  , Pos('function ToByte: Byte;', Gen.DeclText) > 0);  // dl:ok pos-for-contains@7067 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-subset: has FromByte sig', Pos('class function FromByte', Gen.DeclText) > 0);  // dl:ok pos-for-contains@a131 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-subset: no ToInteger sig', Pos('ToInteger', Gen.DeclText) = 0);  // dl:ok pos-for-contains@b501 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-subset: no ToString sig' , Pos('function ToString', Gen.DeclText) = 0);  // dl:ok pos-for-contains@ecab -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-subset: no FromString sig', Pos('FromString', Gen.DeclText) = 0);  // dl:ok pos-for-contains@940f -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-subset: bodies no ToString', Pos('function TColorHelper.ToString', Gen.BodiesText) = 0);  // dl:ok pos-for-contains@917c -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-subset: NeedsTypInfo = False (no ToString/FromString requested)', not Gen.NeedsTypInfo);
end;

{ Step 5b: tsmCase -- ToString uses a member-literal `case Self of` (Self is
  the enum, an ordinal type -- valid); FromString uses an if/else-if chain
  over string comparisons (AValue is a string -- Object Pascal `case`
  requires an ordinal selector, so a case statement here would not compile;
  caught by the Task 6 negative_ordinal round-trip-build acceptance gate,
  which actually dcc64-compiles this path). No RTTI either way. }
procedure TestGenerateCaseToString;
var
  R  : TEnumHelperResolve;
  Gen: TEnumHelperGen;
begin
  R:= MakeColorResolve;
  Gen:= TEnumHelperRefactoring.Generate(R, [ehmToString, ehmFromString], tsmCase);

  Check('gen-case: ToString has case header', Pos('case Self of', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@3772 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-case: ToString arm clRed literal',
    Pos('clRed: Result := ''clRed'';', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@4b31 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-case: ToString arm clBlue literal',
    Pos('clBlue: Result := ''clBlue'';', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@3a07 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-case: FromString if-chain arm clRed literal',
    Pos('if AValue = ''clRed'' then Result := clRed', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@0b89 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-case: FromString has no case-on-string (would not compile)',
    Pos('case AValue of', Gen.BodiesText) = 0);  // dl:ok pos-for-contains@2b58 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-case: no RTTI GetEnumName', Pos('GetEnumName', Gen.BodiesText) = 0);  // dl:ok pos-for-contains@abf7 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-case: no RTTI GetEnumValue', Pos('GetEnumValue', Gen.BodiesText) = 0);  // dl:ok pos-for-contains@dbca -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-case: NeedsTypInfo = False', not Gen.NeedsTypInfo);
end;

{ Step 5c: descriptions -- DescArrayName<>'' auto-includes ToDescription, even
  though it is not one of the 6 AMethods flags. }
procedure TestGenerateDescriptions;
var
  R  : TEnumHelperResolve;
  Gen: TEnumHelperGen;
begin
  R:= MakeColorResolve;
  R.DescArrayName:= 'TColorDescriptions';
  Gen:= TEnumHelperRefactoring.Generate(R, [ehmToByte], tsmRtti);

  Check('gen-desc: decl has ToDescription sig',
    Pos('function ToDescription: string;', Gen.DeclText) > 0);  // dl:ok pos-for-contains@7296 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-desc: body uses the array',
    Pos('Result := TColorDescriptions[Self];', Gen.BodiesText) > 0);  // dl:ok pos-for-contains@df72 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
end;

{ No descriptions array -> ToDescription omitted entirely. }
procedure TestGenerateNoDescriptions;
var
  R  : TEnumHelperResolve;
  Gen: TEnumHelperGen;
begin
  R:= MakeColorResolve;
  Gen:= TEnumHelperRefactoring.Generate(R, [ehmToByte], tsmRtti);

  Check('gen-nodesc: no ToDescription sig' , Pos('ToDescription', Gen.DeclText) = 0);  // dl:ok pos-for-contains@4544 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('gen-nodesc: no ToDescription body', Pos('ToDescription', Gen.BodiesText) = 0);  // dl:ok pos-for-contains@2625 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
end;

{ ---------------------------------------------------------------------------
  Task 4: PLACE stage + top-level Build -- decl+bodies text edits, empty-impl
  population, uses-clause edit for System.TypInfo, refuse rules. --------- }

const
  ALL6: TEnumHelperMethods =
    [ehmToByte, ehmFromByte, ehmToInteger, ehmFromInteger, ehmToString, ehmFromString];

{ Step 1-4: simple.pas -- Build should place a decl edit right after the enum
  decl line and a bodies edit at/after 'implementation', plus a uses edit
  adding System.TypInfo (NeedsTypInfo=True via tsmRtti, absent from uses). }
procedure TestBuildSimple(const ADbPath: string);
var
  Store: ISymbolStore;
  Res  : TEnumHelperResult;
  E    : TTextEdit;
  SawDecl, SawBodies, SawUses: Boolean;
  DeclLine, BodiesLine: Integer;
begin
  Store:= TSQLiteSymbolStore.Create(ADbPath);
  Store.Migrate;
  Res:= TEnumHelperRefactoring.Build(Store, 'TColor', ALL6, tsmRtti);

  Check('build-simple: Action = ehaBuilt', Res.Action = ehaBuilt);
  Check('build-simple: EnumName = TColor', Res.EnumName = 'TColor');
  Check('build-simple: at least 2 edits', Length(Res.Edits) >= 2);

  SawDecl:= False;
  SawBodies:= False;
  SawUses:= False;
  DeclLine:= -1;
  BodiesLine:= -1;
  for E in Res.Edits do
  begin
    if (Pos('record helper for TColor', E.Text) > 0) then  // dl:ok pos-for-contains@7ba7 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
    begin
      SawDecl:= True;
      DeclLine:= E.Line;
    end;
    if (Pos('TColorHelper.ToByte', E.Text) > 0) then  // dl:ok pos-for-contains@638e -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
    begin
      SawBodies:= True;
      BodiesLine:= E.Line;
    end;
    if (Pos('System.TypInfo', E.Text) > 0) or (SameText(Trim(E.Text.Replace(#13#10,'')), 'uses System.TypInfo;')) then  // dl:ok pos-for-contains@1ae4 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
      SawUses:= True;
  end;
  Check('build-simple: has decl edit'  , SawDecl);
  Check('build-simple: has bodies edit', SawBodies);
  Check('build-simple: has uses edit (NeedsTypInfo + absent)', SawUses);
  { simple.pas: enum on line 4 ('  TColor = (clRed, clGreen, clBlue);'),
    'implementation' on line 5 (see fixtures\enumhelper\simple.pas). }
  Check('build-simple: decl edit anchored at enum decl line', DeclLine = 4);  // dl:ok magic-literal@25fd -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  Check('build-simple: bodies edit at/after implementation line', BodiesLine >= 5);  // dl:ok magic-literal@3521 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
end;

{ Task 6b: Build's auto-fallback -- explicit_ordinals.pas's TSpec, called
  with the DEFAULT tsmRtti (exactly what create-enum-helper does when the
  caller passes no --tostring flag), must emit CASE-mode ToString/FromString
  (no GetEnumName/GetEnumValue) and NOT add a System.TypInfo uses edit (no
  RTTI needed once the fallback fires). Before this fallback existed, this
  same call emitted GetEnumName/GetEnumValue -- which fails to compile
  (E2134 "Type has no type info") for this enum shape; the round-trip gate
  in run_enum_helper.ps1 proves the compile side, this proves the generated
  text. }
procedure TestBuildFallbackExplicitOrdinal(const ADbPath: string);
var
  Store: ISymbolStore;
  Res  : TEnumHelperResult;
  E    : TTextEdit;
  AllText: string;
  SawUsesTypInfo: Boolean;
begin
  Store:= TSQLiteSymbolStore.Create(ADbPath);
  Store.Migrate;
  Res:= TEnumHelperRefactoring.Build(Store, 'TSpec', ALL6, tsmRtti);

  Check('build-fallback: Action = ehaBuilt', Res.Action = ehaBuilt);
  AllText:= '';
  SawUsesTypInfo:= False;
  for E in Res.Edits do
  begin
    AllText:= AllText + E.Text;  // dl:ok concat-in-loop@0efb -- REVIEWED 2026-12-07 DTEST5C-LINT: test-only accumulation over a handful of edits; no performance claim
    if (Pos('System.TypInfo', E.Text) > 0) or (SameText(Trim(E.Text.Replace(#13#10,'')), 'uses System.TypInfo;')) then  // dl:ok pos-for-contains@1ae4 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
      SawUsesTypInfo:= True;
  end;
  Check('build-fallback: emits case-mode ToString (case Self of)', Pos('case Self of', AllText) > 0);  // dl:ok pos-for-contains@f82b -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('build-fallback: emits case-mode FromString if-chain', Pos('if AValue = ''sp_Undefined'' then Result := sp_Undefined', AllText) > 0);  // dl:ok pos-for-contains@b838 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('build-fallback: no RTTI GetEnumName', Pos('GetEnumName', AllText) = 0);  // dl:ok pos-for-contains@3269 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('build-fallback: no RTTI GetEnumValue', Pos('GetEnumValue', AllText) = 0);  // dl:ok pos-for-contains@8c3a -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('build-fallback: no System.TypInfo uses edit (NeedsTypInfo=False after fallback)', not SawUsesTypInfo);
end;

{ Step 5: interface-only-unit fixture -- empty implementation section must be
  POPULATED (bodies land there), not refused. }
procedure TestBuildInterfaceOnly(const ADbPath: string);
var
  Store: ISymbolStore;
  Res  : TEnumHelperResult;
  E    : TTextEdit;
  SawBodies: Boolean;
begin
  Store:= TSQLiteSymbolStore.Create(ADbPath);
  Store.Migrate;
  Res:= TEnumHelperRefactoring.Build(Store, 'TSignal', ALL6, tsmRtti);

  Check('build-ifaceonly: Action = ehaBuilt', Res.Action = ehaBuilt);
  SawBodies:= False;
  for E in Res.Edits do
    if Pos('TSignalHelper.ToByte', E.Text) > 0 then SawBodies:= True;  // dl:ok pos-for-contains@5525 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('build-ifaceonly: bodies land in the (empty) implementation section', SawBodies);
end;

{ Step 5: already_has_helper.pas -- Build must refuse (ehaExists), no edits,
  message names the unit. }
procedure TestBuildRefuseExists(const ADbPath: string);
var
  Store: ISymbolStore;
  Res  : TEnumHelperResult;
begin
  Store:= TSQLiteSymbolStore.Create(ADbPath);
  Store.Migrate;
  Res:= TEnumHelperRefactoring.Build(Store, 'TStatus', ALL6, tsmRtti);

  Check('build-exists: Action = ehaExists', Res.Action = ehaExists);
  Check('build-exists: no edits', Length(Res.Edits) = 0);
  Check('build-exists: message non-empty', Res.Message <> '');
end;

{ Step 5: no-implementation-keyword fragment -- Build must refuse
  (ehaNoImplSection), no edits. This fixture is NOT indexed via the real
  parser tree (a malformed fragment may not parse); Build's refuse path must
  trigger purely from the source-scan finding no 'implementation' keyword,
  ahead of any Generate call, so it is exercised directly against the plain
  text file rather than requiring a resolved enum. We still need a resolvable
  enum to reach PLACE, so this fixture keeps a valid enum decl and only omits
  'implementation'. }
procedure TestBuildRefuseNoImpl(const ADbPath: string);
var
  Store: ISymbolStore;
  Res  : TEnumHelperResult;
begin
  Store:= TSQLiteSymbolStore.Create(ADbPath);
  Store.Migrate;
  Res:= TEnumHelperRefactoring.Build(Store, 'TFlag', ALL6, tsmRtti);

  Check('build-noimpl: Action = ehaNoImplSection', Res.Action = ehaNoImplSection);
  Check('build-noimpl: no edits', Length(Res.Edits) = 0);
  Check('build-noimpl: message non-empty', Res.Message <> '');
end;

{ Build on an unresolvable qname -> ehaNotFound. }
procedure TestBuildRefuseNotFound(const ADbPath: string);
var
  Store: ISymbolStore;
  Res  : TEnumHelperResult;
begin
  Store:= TSQLiteSymbolStore.Create(ADbPath);
  Store.Migrate;
  Res:= TEnumHelperRefactoring.Build(Store, 'TDoesNotExist', ALL6, tsmRtti);

  Check('build-notfound: Action = ehaNotFound', Res.Action = ehaNotFound);
  Check('build-notfound: no edits', Length(Res.Edits) = 0);
end;

var
  ArgDbSimple, ArgDbAlready, ArgDbSeparate: string;
  ArgDbIfaceOnly, ArgDbNoImpl: string;
  ArgDbOrdinalsUnit: string;
  ArgDbMultiLineUnit: string;

/// <summary>The runner's argument N -> the scratch DB the engine indexed for it.</summary>
function DBP(pN: Integer): string;
const
  NAMES: array[1..7] of string = ('simple.sqlite', 'already.sqlite', 'separate.sqlite', 'interface_only.sqlite',
    'no_impl.sqlite', 'explicit_ordinals_unit.sqlite', 'multiline_ordinals_unit.sqlite');
begin
  Result:= TPath.Combine(GTmp, NAMES[pN]);  // dl:ok index-possibly-out-of-range@b4d8 -- REVIEWED 2026-12-07 DTEST5C-LINT: pN is a caller-guaranteed index into the fixed NAMES table of this test helper
end;

procedure RunScript;
begin
  var EhDir: string:= TDLPaths.Repo('tests\refactor\fixtures\enumhelper');
  var EhSep: string:= TPath.Combine(GTmp, 'separate_src');
  ForceDirectories(EhSep);  // dl:ok ignored-must-use-result@a220 -- REVIEWED 2026-12-07 DTEST5C-LINT: best-effort temp-dir create; the write that follows fails loudly if the directory is missing
  TFile.Copy(TPath.Combine(EhDir, 'Mode.pas'), TPath.Combine(EhSep, 'Mode.pas'));
  TFile.Copy(TPath.Combine(EhDir, 'ModeHelperUnit.pas'), TPath.Combine(EhSep, 'ModeHelperUnit.pas'));
  TDLProcess.Run(TT3.Exe, ['index', TPath.Combine(EhDir, 'simple.pas'), '--db', TPath.Combine(GTmp, 'simple.sqlite')], GTmp, 180000);  // dl:ok large-magic-number@51ed, magic-literal@51ed -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  TDLProcess.Run(TT3.Exe, ['index', TPath.Combine(EhDir, 'already_has_helper.pas'), '--db', TPath.Combine(GTmp, 'already.sqlite')], GTmp, 180000);  // dl:ok large-magic-number@3b62, magic-literal@3b62 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  TDLProcess.Run(TT3.Exe, ['index', EhSep, '--db', TPath.Combine(GTmp, 'separate.sqlite')], GTmp, 180000);  // dl:ok large-magic-number@6242, magic-literal@6242 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  TDLProcess.Run(TT3.Exe, ['index', TPath.Combine(EhDir, 'interface_only.pas'), '--db', TPath.Combine(GTmp, 'interface_only.sqlite')], GTmp, 180000);  // dl:ok large-magic-number@a7d4, magic-literal@a7d4 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  TDLProcess.Run(TT3.Exe, ['index', TPath.Combine(EhDir, 'no_impl_fragment.pas'), '--db', TPath.Combine(GTmp, 'no_impl.sqlite')], GTmp, 180000);  // dl:ok large-magic-number@ee26, magic-literal@ee26 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  TDLProcess.Run(TT3.Exe, ['index', TPath.Combine(EhDir, 'explicit_ordinals.pas'), '--db', TPath.Combine(GTmp, 'explicit_ordinals_unit.sqlite')], GTmp, 180000);  // dl:ok large-magic-number@888c, magic-literal@888c -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  TDLProcess.Run(TT3.Exe, ['index', TPath.Combine(EhDir, 'MultiLineOrdinals.pas'), '--db', TPath.Combine(GTmp, 'multiline_ordinals_unit.sqlite')], GTmp, 180000);  // dl:ok large-magic-number@f14c, magic-literal@f14c -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  try
    
    ArgDbSimple   := DBP(1);
    ArgDbAlready  := DBP(2);
    ArgDbSeparate := DBP(3);  // dl:ok magic-literal@f99d -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    ArgDbIfaceOnly:= DBP(4);  // dl:ok magic-literal@0de1 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    ArgDbNoImpl   := DBP(5);  // dl:ok magic-literal@6a88 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    ArgDbOrdinalsUnit:= DBP(6);  // dl:ok magic-literal@eafe -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    ArgDbMultiLineUnit:= DBP(7);  // dl:ok magic-literal@8e2c -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test

    TestSimpleResolve      (ArgDbSimple  );
    TestAlreadyHasHelper    (ArgDbAlready );
    TestSeparateUnitHelper  (ArgDbSeparate);
    TestResolveExplicitOrdinal          (ArgDbOrdinalsUnit);
    TestResolveMultiLineOrdinal         (ArgDbMultiLineUnit);
    TestResolveSequentialNoExplicitOrdinal(ArgDbSimple    );

    TestGenerateAllRtti;
    TestGenerateSubset;
    TestGenerateCaseToString;
    TestGenerateDescriptions;
    TestGenerateNoDescriptions;

    TestBuildSimple        (ArgDbSimple   );
    TestBuildFallbackExplicitOrdinal(ArgDbOrdinalsUnit);
    TestBuildInterfaceOnly (ArgDbIfaceOnly);
    TestBuildRefuseExists  (ArgDbAlready  );
    TestBuildRefuseNoImpl  (ArgDbNoImpl   );
    TestBuildRefuseNotFound(ArgDbSimple   );
  except
    on E: Exception do
    begin
      Writeln('EXCEPTION ', E.ClassName, ': ', E.Message);
      Inc(GExc);
    end;
  end;
end;

procedure TDLT5cs2EnumHelperTestsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GRec:= FRec;
  GSeen:= nil;
  GExc:= 0;
  GTmp:= TDLTemp.NewTestDir('TDLT5cs2EnumHelperTestsTest', 'script');
  RunScript;
  FRec.Add('no exception escaped the script', GExc = 0, 'exceptions: ' + IntToStr(GExc));
end;

procedure TDLT5cs2EnumHelperTestsTest.TearDownFixture;
begin
  GRec:= nil;
  FRec.Free;
end;

procedure TDLT5cs2EnumHelperTestsTest.EnumHelperTestsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('EnumHelperTestsCheck', [
    'simple: Found = True',
    'simple: EnumName = TColor',
    'simple: Members in order',
    'simple: HasHelper = False',
    'simple: HelperSameUnit = False',
    'simple: HelperUnitPath = ''''',
    'simple: DescArrayName = ''''''',
    'simple: EnumFileId > 0',
    'simple: EnumFilePath non-empty',
    'simple: EnumEndLine > 0',
    'already-has-helper: Found = True',
    'already-has-helper: HasHelper = True',
    'already-has-helper: HelperSameUnit = True',
    'already-has-helper: DescArrayName',
    'explicit-ordinal: Found = True',
    'explicit-ordinal: EnumStartLine > 0',
    'explicit-ordinal: HasExplicitOrdinal = True',
    'multiline-ordinal: Found = True',
    'multiline-ordinal: EnumStartLine > 0',
    'multiline-ordinal: EnumEndLine > EnumStartLine (spans multiple lines)',
    'multiline-ordinal: HasExplicitOrdinal = True',
    'sequential: HasExplicitOrdinal = False',
    'separate-unit: Found = True',
    'separate-unit: HasHelper = True',
    'separate-unit: HelperSameUnit = False',
    'separate-unit: HelperUnitPath set',
    'gen-all-rtti: decl has helper header',
    'gen-all-rtti: decl has ToByte sig',
    'gen-all-rtti: decl has FromByte sig',
    'gen-all-rtti: decl has end',
    'gen-all-rtti: header comment',
    'gen-all-rtti: ToByte body Ord(Self)',
    'gen-all-rtti: FromByte case header',
    'gen-all-rtti: FromByte arm clRed',
    'gen-all-rtti: FromByte arm clGreen',
    'gen-all-rtti: FromByte arm clBlue',
    'gen-all-rtti: FromByte else first member',
    'gen-all-rtti: RTTI ToString body',
    'gen-all-rtti: RTTI FromString body',
    'gen-all-rtti: NeedsTypInfo = True',
    'gen-subset: has ToByte sig',
    'gen-subset: has FromByte sig',
    'gen-subset: no ToInteger sig',
    'gen-subset: no ToString sig',
    'gen-subset: no FromString sig',
    'gen-subset: bodies no ToString',
    'gen-subset: NeedsTypInfo = False (no ToString/FromString requested)',
    'gen-case: ToString has case header',
    'gen-case: ToString arm clRed literal',
    'gen-case: ToString arm clBlue literal',
    'gen-case: FromString if-chain arm clRed literal',
    'gen-case: FromString has no case-on-string (would not compile)',
    'gen-case: no RTTI GetEnumName',
    'gen-case: no RTTI GetEnumValue',
    'gen-case: NeedsTypInfo = False',
    'gen-desc: decl has ToDescription sig',
    'gen-desc: body uses the array',
    'gen-nodesc: no ToDescription sig',
    'gen-nodesc: no ToDescription body',
    'build-simple: Action = ehaBuilt',
    'build-simple: EnumName = TColor',
    'build-simple: at least 2 edits',
    'build-simple: has decl edit',
    'build-simple: has bodies edit',
    'build-simple: has uses edit (NeedsTypInfo + absent)',
    'build-simple: decl edit anchored at enum decl line',
    'build-simple: bodies edit at/after implementation line',
    'build-fallback: Action = ehaBuilt',
    'build-fallback: emits case-mode ToString (case Self of)',
    'build-fallback: emits case-mode FromString if-chain',
    'build-fallback: no RTTI GetEnumName',
    'build-fallback: no RTTI GetEnumValue',
    'build-fallback: no System.TypInfo uses edit (NeedsTypInfo=False after fallback)',
    'build-ifaceonly: Action = ehaBuilt',
    'build-ifaceonly: bodies land in the (empty) implementation section',
    'build-exists: Action = ehaExists',
    'build-exists: no edits',
    'build-exists: message non-empty',
    'build-noimpl: Action = ehaNoImplSection',
    'build-noimpl: no edits',
    'build-noimpl: message non-empty',
    'build-notfound: Action = ehaNotFound',
    'build-notfound: no edits',
    'no exception escaped the script'
  ]);
  TDUnitX.RegisterTestFixture(TDLT5cs2EnumHelperTestsTest);

end.
