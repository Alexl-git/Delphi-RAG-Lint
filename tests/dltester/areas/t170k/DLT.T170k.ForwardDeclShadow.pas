unit DLT.T170k.ForwardDeclShadow;

/// <summary>Twin of run_forward_decl_shadow.ps1: a FORWARD-DECLARATION stub must never shadow the real declaration of the same class in a BY-NAME lookup (`query ancestors --name`). Fixture FwdShadow.pas (TShadowMid forward-declared then declared, TShadowOnly a lone stub, TShadowRoot / TShadowLeaf), TwinA / TwinB (two real TShadowTwin declarations). Preconditions: the DevExpress shape really is in the index (2 class rows, one stub, no type_ancestors on the stub, the stub would sort first under (qualified_name, id), a lone stub, two non-stub twins); CASE A the by-name ancestors list starts at the body (exit 0, lists TShadowRoot, text form not (none)); A2 the `--of` verb and the list agree; P1 the chain through the stub; P2 two real declarations; N1 a lone stub has no ancestors; N2 an unknown name exits 1.</summary>
/// <remarks>All 20 checks of the runner, one test case each (ids = the runner's Check names, in the runner's order). The runner's DlSqlite probes are `sql --json` here; `query ancestors` stdout and exit code are captured exactly as the runner does (stderr discarded). Spawned engine on a scratch folder deleted at the end of the fixture. Category t170k.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_forward_decl_shadow.ps1 twin.</summary>
  [TestFixture]
  [Category('t170k')]
  TDLT170kForwardDeclShadowTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ForwardDeclCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.TwinKit,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CFwdShadow =
    'unit FwdShadow;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'type'#10 +
    '  // The DevExpress shape: a block of forward declarations, then the bodies.'#10 +
    '  TShadowMid  = class;'#10 +
    '  // NEGATIVE CONTROL: a stub whose body is NOWHERE in the index (think: the'#10 +
    '  // body lives in an inactive {$IFDEF} branch). Must resolve to a class with'#10 +
    '  // no ancestors -- never to another class''s chain.'#10 +
    '  TShadowOnly = class;'#10 +
    ''#10 +
    '  TShadowRoot = class(TPersistent)'#10 +
    '  private'#10 +
    '    FRootMark: Integer;'#10 +
    '  published'#10 +
    '    property RootMark: Integer read FRootMark write FRootMark;'#10 +
    '  end;'#10 +
    ''#10 +
    '  // The real declaration. Same name, same qualified name, HIGHER id than the'#10 +
    '  // stub above -- so under any id-ordered pick the stub wins.'#10 +
    '  TShadowMid = class(TShadowRoot)'#10 +
    '  private'#10 +
    '    FMidMark: Integer;'#10 +
    '    FLink   : TShadowOnly;'#10 +
    '  published'#10 +
    '    property MidMark: Integer read FMidMark write FMidMark;'#10 +
    '  end;'#10 +
    ''#10 +
    '  // Inherits THROUGH the forward-declared class. Its own row is unambiguous, so'#10 +
    '  // this is the positive control for the chain itself.'#10 +
    '  TShadowLeaf = class(TShadowMid)'#10 +
    '  end;'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'end.'#10;
  CTwinA =
    'unit TwinA;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'uses'#10 +
    '  FwdShadow;'#10 +
    ''#10 +
    'type'#10 +
    '  TShadowTwin = class(TShadowRoot)'#10 +
    '  private'#10 +
    '    FTwinA: Integer;'#10 +
    '  published'#10 +
    '    property TwinA: Integer read FTwinA write FTwinA;'#10 +
    '  end;'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'end.'#10;
  CTwinB =
    'unit TwinB;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'uses'#10 +
    '  FwdShadow;'#10 +
    ''#10 +
    'type'#10 +
    '  TShadowTwin = class(TShadowRoot)'#10 +
    '  private'#10 +
    '    FTwinB: Integer;'#10 +
    '  published'#10 +
    '    property TwinB: Integer read FTwinB write FTwinB;'#10 +
    '  end;'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'end.'#10;
  CStubTerm = 'kind IN (''class'',''interface'') AND COALESCE(TRIM(heritage),'''')='''' AND end_line<=start_line';

type
  /// <summary>The runner's Ancestors result: exit code, names of the json `ancestors` array, the raw text.</summary>
  TAnc = record
    Code: Integer;
    Names: TArray<string>;
    Text: string;
  end;

/// <summary>The runner's Sql: every row's cells joined with '|', rows joined with LF, trimmed.</summary>
function SqlFirst(pFx: TC4Fx; const pDb, pQuery: string): string;
begin
  var R: TTwinRows:= TT3.Sql(pFx, pDb, pQuery);
  Result:= '';
  for var I: Integer:= 0 to R.Count - 1 do
    Result:= Result + (if I = 0 then '' else #10) + string.Join('|', R.Rows[I]);
  Result:= Result.Trim;
end;

/// <summary>The text from the first line that opens an object to the end (the runner's JsonFrom).</summary>
function JsonFrom(const pStdOut: string): string;
begin
  Result:= '';
  var Ls: TArray<string>:= pStdOut.Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].TrimLeft.StartsWith('{') then
      Exit(string.Join(#10, Ls, I, Length(Ls) - I));
end;

function Ancestors(pFx: TC4Fx; const pDb, pName: string): TAnc;
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['query', 'ancestors', '--name', pName, '--json', '--db', pDb]);
  Result.Code:= R.ExitCode;
  Result.Names:= nil;
  Result.Text:= R.StdOut;
  var Js: string:= JsonFrom(R.StdOut);
  if Js = '' then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Js);
  try
    if V <> nil then
    begin
      var A: TJSONValue:= V.FindValue('ancestors');
      if A is TJSONArray then
        for var E: TJSONValue in TJSONArray(A) do
          Result.Names:= Result.Names + [E.GetValue<string>('name', '')];
    end;
  finally
    V.Free;
  end;
end;

function AncestorsText(pFx: TC4Fx; const pDb, pName: string): TAnc;
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['query', 'ancestors', '--name', pName, '--db', pDb]);
  Result.Code:= R.ExitCode;
  Result.Names:= nil;
  Result.Text:= R.StdOut.Replace(#13#10, #10).TrimRight([#10]);
end;

/// <summary>The runner's Descends: True / False from is_descendant, nil-like False when there is no json.</summary>
function Descends(pFx: TC4Fx; const pDb, pName, pOf: string): Boolean;
begin
  Result:= False;
  var Js: string:= JsonFrom(TT3.Go(pFx, ['query', 'ancestors', '--name', pName, '--of', pOf, '--json', '--db', pDb]).StdOut);
  if Js = '' then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Js);
  try
    if V <> nil then
      Result:= SameText(V.GetValue<string>('is_descendant', ''), 'true');
  finally
    V.Free;
  end;
end;

function Has(const pNames: TArray<string>; const pName: string): Boolean;
begin
  Result:= MatchText(pName, pNames);
end;

function Joined(const pNames: TArray<string>): string;
begin
  Result:= string.Join(', ', pNames);
end;

procedure TDLT170kForwardDeclShadowTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1ForwardDeclCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t170k-fwdshadow');
  try
    Fx.Put('fixture\FwdShadow.pas', CFwdShadow);
    Fx.Put('fixture\TwinA.pas', CTwinA);
    Fx.Put('fixture\TwinB.pas', CTwinB);
    var Db: string:= Fx.P('shadow.sqlite');
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', Db]);
    FRec.Add('index exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode) + '; ' + Idx.Both);
    // preconditions
    var MidRows: string:= SqlFirst(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE name=''TShadowMid'' AND kind=''class''');
    FRec.Add('precondition: TShadowMid owns exactly 2 class rows', MidRows = '2', 'rows=' + MidRows);
    var MidStubs: string:= SqlFirst(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE name=''TShadowMid'' AND ' + CStubTerm);  // dl:ok sql-injection-concat@6e0c -- REVIEWED 2026-12-18 TESTCONVK: CStubTerm is a literal of this twin and the DB is a scratch fixture
    FRec.Add('precondition: exactly ONE of them is a stub by the engine''s own predicate', MidStubs = '1', 'stub rows=' + MidStubs);
    var StubTa: string:= SqlFirst(Fx, Db, 'SELECT COUNT(*) FROM type_ancestors ta JOIN symbols s ON s.id=ta.symbol_id WHERE s.name=''TShadowMid'' AND ' + CStubTerm);  // dl:ok sql-injection-concat@da6b -- REVIEWED 2026-12-18 TESTCONVK: CStubTerm is a literal of this twin and the DB is a scratch fixture
    FRec.Add('precondition: the stub owns NO type_ancestors rows (so a walk started there is empty)', StubTa = '0', 'rows=' + StubTa);
    var TieFirst: string:= SqlFirst(Fx, Db, 'SELECT CASE WHEN ' + CStubTerm + ' THEN ''STUB'' ELSE ''BODY'' END FROM symbols WHERE name=''TShadowMid'' ORDER BY qualified_name, id LIMIT 1');
    FRec.Add('de-vacuator: under (qualified_name, id) ALONE the STUB would be first', TieFirst = 'STUB', 'pre-fix-order first row=' + TieFirst);
    var OnlyRows: string:= SqlFirst(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE name=''TShadowOnly'' AND kind=''class''');
    FRec.Add('precondition: TShadowOnly owns exactly 1 row, and it is a stub',
      (OnlyRows = '1') and (SqlFirst(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE name=''TShadowOnly'' AND ' + CStubTerm) = '1'), 'rows=' + OnlyRows);  // dl:ok sql-injection-concat@2537 -- REVIEWED 2026-12-18 TESTCONVK: CStubTerm is a literal of this twin and the DB is a scratch fixture
    var TwinRows: string:= SqlFirst(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE name=''TShadowTwin'' AND kind=''class''');
    var TwinStubs: string:= SqlFirst(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE name=''TShadowTwin'' AND ' + CStubTerm);  // dl:ok sql-injection-concat@a4c5 -- REVIEWED 2026-12-18 TESTCONVK: CStubTerm is a literal of this twin and the DB is a scratch fixture
    FRec.Add('precondition: TShadowTwin owns 2 class rows and NEITHER is a stub (the TSizeConstraints shape)', (TwinRows = '2') and (TwinStubs = '0'), 'rows=' + TwinRows + ' stubs=' + TwinStubs);
    // CASE A
    var A: TAnc:= Ancestors(Fx, Db, 'TShadowMid');
    FRec.Add('CASE A: exit 0', A.Code = 0, 'exit=' + IntToStr(A.Code));
    FRec.Add('CASE A: query ancestors --name TShadowMid lists TShadowRoot', Has(A.Names, 'TShadowRoot'), 'got: [' + Joined(A.Names) + ']');
    var AText: TAnc:= AncestorsText(Fx, Db, 'TShadowMid');
    FRec.Add('CASE A: the text form is not (none)', not TRegEx.IsMatch(AText.Text, '\(none\)', [roIgnoreCase]), 'text=' + AText.Text.Replace(#10, ' | '));
    // CASE A2
    var Desc: Boolean:= Descends(Fx, Db, 'TShadowMid', 'TShadowRoot');
    FRec.Add('A2: TShadowMid --of TShadowRoot is True (unaffected pre-fix; iterates ALL candidates)', Desc, 'is_descendant=' + BoolToStr(Desc, True));
    FRec.Add('A2: ...and the list verb names the same ancestor (this is the half that was RED)', Desc and Has(A.Names, 'TShadowRoot'), 'list=[' + Joined(A.Names) + ']');
    // P1
    var P1: TAnc:= Ancestors(Fx, Db, 'TShadowLeaf');
    FRec.Add('P1: TShadowLeaf reaches TShadowMid', Has(P1.Names, 'TShadowMid'), 'got: [' + Joined(P1.Names) + ']');
    FRec.Add('P1: TShadowLeaf reaches TShadowRoot (index-time step 1b already drops stubs)', Has(P1.Names, 'TShadowRoot'), 'got: [' + Joined(P1.Names) + ']');
    // P2
    var P2: TAnc:= Ancestors(Fx, Db, 'TShadowTwin');
    FRec.Add('P2: exit 0', P2.Code = 0, 'exit=' + IntToStr(P2.Code));
    FRec.Add('P2: TShadowTwin lists TShadowRoot (duplicate REAL rows are not the defect)', Has(P2.Names, 'TShadowRoot'), 'got: [' + Joined(P2.Names) + ']');
    // N1
    var N1: TAnc:= AncestorsText(Fx, Db, 'TShadowOnly');
    FRec.Add('N1: exit 0 (the stub IS still a class-kind symbol; the name is found)', N1.Code = 0, 'exit=' + IntToStr(N1.Code) + ' text=' + N1.Text.Replace(#10, ' | '));
    FRec.Add('N1: (none) -- no ancestors invented from some other class', TRegEx.IsMatch(N1.Text, '\(none\)', [roIgnoreCase]), 'text=' + N1.Text.Replace(#10, ' | '));
    var N1J: TAnc:= Ancestors(Fx, Db, 'TShadowOnly');
    FRec.Add('N1: json ancestors list is empty', Length(N1J.Names) = 0, 'got: [' + Joined(N1J.Names) + ']');
    // N2
    var N2: TAnc:= AncestorsText(Fx, Db, 'TNoSuchShadowClass');
    FRec.Add('N2: an unknown name still exits 1 (type not found)', N2.Code = 1, 'exit=' + IntToStr(N2.Code));
  finally
    Fx.Free;
  end;
end;

procedure TDLT170kForwardDeclShadowTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170kForwardDeclShadowTest.T1ForwardDeclCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ForwardDeclCheck', ['index exits 0', 'precondition: TShadowMid owns exactly 2 class rows', 'precondition: exactly ONE of them is a stub by the engine''s own predicate',
    'precondition: the stub owns NO type_ancestors rows (so a walk started there is empty)', 'de-vacuator: under (qualified_name, id) ALONE the STUB would be first',
    'precondition: TShadowOnly owns exactly 1 row, and it is a stub', 'precondition: TShadowTwin owns 2 class rows and NEITHER is a stub (the TSizeConstraints shape)',
    'CASE A: exit 0', 'CASE A: query ancestors --name TShadowMid lists TShadowRoot', 'CASE A: the text form is not (none)',
    'A2: TShadowMid --of TShadowRoot is True (unaffected pre-fix; iterates ALL candidates)', 'A2: ...and the list verb names the same ancestor (this is the half that was RED)',
    'P1: TShadowLeaf reaches TShadowMid', 'P1: TShadowLeaf reaches TShadowRoot (index-time step 1b already drops stubs)', 'P2: exit 0',
    'P2: TShadowTwin lists TShadowRoot (duplicate REAL rows are not the defect)', 'N1: exit 0 (the stub IS still a class-kind symbol; the name is found)',
    'N1: (none) -- no ancestors invented from some other class', 'N1: json ancestors list is empty', 'N2: an unknown name still exits 1 (type not found)']);
  TDUnitX.RegisterTestFixture(TDLT170kForwardDeclShadowTest);

end.
