unit DLT.T4fs12.ForwardDeclShadow;

/// <summary>Twin of run_forward_decl_shadow.ps1: a FORWARD-DECLARATION stub must never shadow the real declaration of the same class in a BY-NAME lookup (converter team report 2026-09-14). A fixture with the DevExpress shape (a stub block, then the bodies) is indexed; the preconditions and the de-vacuator are read back through `sql --json`, then `query ancestors --name` (list, text and --of forms) is asserted for case A (the defect), A2 (list and Boolean verb agree), P1 / P2 (positive controls: a chain through the stub, two real declarations), N1 (a lone stub resolves to no ancestors) and N2 (an unknown name exits 1).</summary>
/// <remarks>Twin of run_forward_decl_shadow.ps1. 20 checks as the runner, same order and conditions. The runner's read-only SQL row printer (DlSqlite.ps1) is replaced by the engine's `sql --json` (TT3.Sql, positional rows mapped onto the column names). Every engine call is a spawned engine on a scratch index. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_forward_decl_shadow.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12ForwardDeclShadowTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ForwardDeclShadowCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.TwinKit;

const
  IdIndex = 'index exits 0';
  IdMidRows = 'precondition: TShadowMid owns exactly 2 class rows';
  IdMidStubs = 'precondition: exactly ONE of them is a stub by the engine''s own predicate';
  IdStubTa = 'precondition: the stub owns NO type_ancestors rows (so a walk started there is empty)';
  IdTie = 'de-vacuator: under (qualified_name, id) ALONE the STUB would be first';
  IdOnly = 'precondition: TShadowOnly owns exactly 1 row, and it is a stub';
  IdTwin = 'precondition: TShadowTwin owns 2 class rows and NEITHER is a stub (the TSizeConstraints shape)';
  IdA0 = 'CASE A: exit 0';
  IdA1 = 'CASE A: query ancestors --name TShadowMid lists TShadowRoot';
  IdA2 = 'CASE A: the text form is not (none)';
  IdB1 = 'A2: TShadowMid --of TShadowRoot is True (unaffected pre-fix; iterates ALL candidates)';
  IdB2 = 'A2: ...and the list verb names the same ancestor (this is the half that was RED)';
  IdP11 = 'P1: TShadowLeaf reaches TShadowMid';
  IdP12 = 'P1: TShadowLeaf reaches TShadowRoot (index-time step 1b already drops stubs)';
  IdP21 = 'P2: exit 0';
  IdP22 = 'P2: TShadowTwin lists TShadowRoot (duplicate REAL rows are not the defect)';
  IdN11 = 'N1: exit 0 (the stub IS still a class-kind symbol; the name is found)';
  IdN12 = 'N1: (none) -- no ancestors invented from some other class';
  IdN13 = 'N1: json ancestors list is empty';
  IdN2 = 'N2: an unknown name still exits 1 (type not found)';
  StubTerm = 'kind IN (''class'',''interface'') AND COALESCE(TRIM(heritage),'''')='''' AND end_line<=start_line';
  Root = 'TShadowRoot';

type
  TAnc = record
    Code: Integer;
    Names: TArray<string>;
    Raw: string;
    function Has(const pName: string): Boolean;
  end;

function TAnc.Has(const pName: string): Boolean;
begin
  Result:= False;
  for var N: string in Names do
    if SameText(N, pName) then
      Exit(True);
end;

function FromFirstBrace(const pStdOut: string): string;
begin
  Result:= '';
  var Lines: TArray<string>:= pStdOut.Replace(#13, '').Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].TrimLeft.StartsWith('{') then
    begin
      Result:= string.Join(#10, Lines, I, Length(Lines) - I);
      Exit;
    end;
end;

function Ancestors(pFx: TC4Fx; const pDb, pName: string): TAnc;
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['query', 'ancestors', '--name', pName, '--json', '--db', pDb]);
  Result:= Default(TAnc);
  Result.Code:= R.ExitCode;
  Result.Raw:= string.Join(' | ', R.StdOut.Replace(#13, '').Split([#10]));
  var Json: string:= FromFirstBrace(R.StdOut);
  if Json = '' then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Json);
  try
    var Arr: TJSONValue:= (if J = nil then nil else J.FindValue('ancestors'));
    if Arr is TJSONArray then
      for var Item: TJSONValue in TJSONArray(Arr) do
        Result.Names:= Result.Names + [C4Str(Item, 'name')]
    else if Arr is TJSONObject then
      Result.Names:= [C4Str(Arr, 'name')]
    else if J <> nil then
      Result.Names:= [''];
  finally
    J.Free;
  end;
end;

function AncestorsText(pFx: TC4Fx; const pDb, pName: string; out pCode: Integer): string;
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['query', 'ancestors', '--name', pName, '--db', pDb]);
  pCode:= R.ExitCode;
  Result:= string.Join(#10, R.StdOut.Replace(#13, '').Split([#10]));
end;

{ The runners' Descends: -1 when the answer carries no JSON, else 0 / 1 for is_descendant. }
function Descends(pFx: TC4Fx; const pDb, pName, pOf: string): Integer;
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['query', 'ancestors', '--name', pName, '--of', pOf, '--json', '--db', pDb]);
  var Json: string:= FromFirstBrace(R.StdOut);
  Result:= -1;
  if Json = '' then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Json);
  try
    Result:= (if (J <> nil) and C4IsTrue(J, 'is_descendant') then 1 else 0);
  finally
    J.Free;
  end;
end;

function Q1(pFx: TC4Fx; const pDb, pQuery: string): string;
begin
  var Rows: TTwinRows:= TT3.Sql(pFx, pDb, pQuery);
  Result:= (if (Rows.Count = 0) or (Length(Rows.Rows[0]) = 0) then '' else Rows.Rows[0][0]);
end;

function Join(const pLines: array of string): string;
begin
  Result:= string.Join(#10, pLines);
end;

function FwdShadowText: string;
begin
  Result:= Join(['unit FwdShadow;', '', 'interface', '', 'type',
    '  // The DevExpress shape: a block of forward declarations, then the bodies.',
    '  TShadowMid  = class;',
    '  // NEGATIVE CONTROL: a stub whose body is NOWHERE in the index (think: the',
    '  // body lives in an inactive {$IFDEF} branch). Must resolve to a class with',
    '  // no ancestors -- never to another class''s chain.',
    '  TShadowOnly = class;', '',
    '  TShadowRoot = class(TPersistent)', '  private', '    FRootMark: Integer;', '  published',
    '    property RootMark: Integer read FRootMark write FRootMark;', '  end;', '',
    '  // The real declaration. Same name, same qualified name, HIGHER id than the',
    '  // stub above -- so under any id-ordered pick the stub wins.',
    '  TShadowMid = class(TShadowRoot)', '  private', '    FMidMark: Integer;', '    FLink   : TShadowOnly;', '  published',
    '    property MidMark: Integer read FMidMark write FMidMark;', '  end;', '',
    '  // Inherits THROUGH the forward-declared class. Its own row is unambiguous, so',
    '  // this is the positive control for the chain itself.',
    '  TShadowLeaf = class(TShadowMid)', '  end;', '', 'implementation', '', 'end.', '']);
end;

function TwinText(const pUnit, pField: string): string;
begin
  Result:= Join(['unit ' + pUnit + ';', '', 'interface', '', 'uses', '  FwdShadow;', '', 'type',
    '  TShadowTwin = class(TShadowRoot)', '  private', '    F' + pField + ': Integer;', '  published',
    '    property ' + pField + ': Integer read F' + pField + ' write F' + pField + ';', '  end;', '', 'implementation', '', 'end.', '']);
end;

procedure TDLT4fs12ForwardDeclShadowTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs12-fwddecl');
  try
    Fx.Put('fixture\FwdShadow.pas', FwdShadowText);
    Fx.Put('fixture\TwinA.pas', TwinText('TwinA', 'TwinA'));
    Fx.Put('fixture\TwinB.pas', TwinText('TwinB', 'TwinB'));
    var Db: string:= TT4fDb.Guard(Fx.P('shadow.sqlite'));
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', Db]);
    FRec.Add(IdIndex, Ix.ExitCode = 0, 'exit=' + Ix.ExitCode.ToString + '; ' + Ix.Both);

    // preconditions: the fixture really has the DevExpress shape
    var MidRows: string:= Q1(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE name=''TShadowMid'' AND kind=''class''');
    FRec.Add(IdMidRows, MidRows = '2', 'rows=' + MidRows);
    var MidStubs: string:= Q1(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE name=''TShadowMid'' AND ' + StubTerm);  // dl:ok sql-injection-concat@5127 -- REVIEWED 2026-12-09 DTEST4F: fixed test SQL text over a scratch fixture DB; no external input
    FRec.Add(IdMidStubs, MidStubs = '1', 'stub rows=' + MidStubs);
    var StubTa: string:= Q1(Fx, Db, 'SELECT COUNT(*) FROM type_ancestors ta JOIN symbols s ON s.id=ta.symbol_id WHERE s.name=''TShadowMid'' AND ' + StubTerm);  // dl:ok sql-injection-concat@4f08 -- REVIEWED 2026-12-09 DTEST4F: fixed test SQL text over a scratch fixture DB; no external input
    FRec.Add(IdStubTa, StubTa = '0', 'rows=' + StubTa);
    var TieFirst: string:= Q1(Fx, Db, 'SELECT CASE WHEN ' + StubTerm + ' THEN ''STUB'' ELSE ''BODY'' END FROM symbols WHERE name=''TShadowMid'' ORDER BY qualified_name, id LIMIT 1');
    FRec.Add(IdTie, TieFirst = 'STUB', 'pre-fix-order first row=' + TieFirst);
    var OnlyRows: string:= Q1(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE name=''TShadowOnly'' AND kind=''class''');
    FRec.Add(IdOnly, (OnlyRows = '1') and (Q1(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE name=''TShadowOnly'' AND ' + StubTerm) = '1'), 'rows=' + OnlyRows);  // dl:ok sql-injection-concat@053c -- REVIEWED 2026-12-09 DTEST4F: fixed test SQL text over a scratch fixture DB; no external input
    var TwinRows: string:= Q1(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE name=''TShadowTwin'' AND kind=''class''');
    var TwinStubs: string:= Q1(Fx, Db, 'SELECT COUNT(*) FROM symbols WHERE name=''TShadowTwin'' AND ' + StubTerm);  // dl:ok sql-injection-concat@6c53 -- REVIEWED 2026-12-09 DTEST4F: fixed test SQL text over a scratch fixture DB; no external input
    FRec.Add(IdTwin, (TwinRows = '2') and (TwinStubs = '0'), 'rows=' + TwinRows + ' stubs=' + TwinStubs);

    // CASE A: the defect
    var A: TAnc:= Ancestors(Fx, Db, 'TShadowMid');
    FRec.Add(IdA0, A.Code = 0, 'exit=' + A.Code.ToString);
    FRec.Add(IdA1, A.Has(Root), 'got: [' + string.Join(', ', A.Names) + ']');
    var ACode: Integer;
    var AText: string:= AncestorsText(Fx, Db, 'TShadowMid', ACode);
    FRec.Add(IdA2, not TRegEx.IsMatch(AText, '\(none\)', [roIgnoreCase]), 'text=' + AText.Replace(#10, ' | '));

    // CASE A2: the list verb and the Boolean verb agree
    var Desc: Integer:= Descends(Fx, Db, 'TShadowMid', Root);
    FRec.Add(IdB1, Desc = 1, 'is_descendant=' + Desc.ToString);
    FRec.Add(IdB2, (Desc = 1) and A.Has(Root), 'is_descendant=' + Desc.ToString + ' list=[' + string.Join(', ', A.Names) + ']');

    // P1: the chain THROUGH the forward-declared class
    var P1: TAnc:= Ancestors(Fx, Db, 'TShadowLeaf');
    FRec.Add(IdP11, P1.Has('TShadowMid'), 'got: [' + string.Join(', ', P1.Names) + ']');
    FRec.Add(IdP12, P1.Has(Root), 'got: [' + string.Join(', ', P1.Names) + ']');

    // P2: two REAL declarations, no stub
    var P2: TAnc:= Ancestors(Fx, Db, 'TShadowTwin');
    FRec.Add(IdP21, P2.Code = 0, 'exit=' + P2.Code.ToString);
    FRec.Add(IdP22, P2.Has(Root), 'got: [' + string.Join(', ', P2.Names) + ']');

    // N1: a lone stub resolves to NOTHING, not to garbage
    var N1Code: Integer;
    var N1Text: string:= AncestorsText(Fx, Db, 'TShadowOnly', N1Code);
    FRec.Add(IdN11, N1Code = 0, 'exit=' + N1Code.ToString + ' text=' + N1Text.Replace(#10, ' | '));
    FRec.Add(IdN12, TRegEx.IsMatch(N1Text, '\(none\)', [roIgnoreCase]), 'text=' + N1Text.Replace(#10, ' | '));
    var N1J: TAnc:= Ancestors(Fx, Db, 'TShadowOnly');
    FRec.Add(IdN13, Length(N1J.Names) = 0, 'got: [' + string.Join(', ', N1J.Names) + ']');

    // N2: not-found stays distinguishable
    var N2Code: Integer;
    AncestorsText(Fx, Db, 'TNoSuchShadowClass', N2Code);
    FRec.Add(IdN2, N2Code = 1, 'exit=' + N2Code.ToString);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs12ForwardDeclShadowTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12ForwardDeclShadowTest.T1ForwardDeclShadowCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ForwardDeclShadowCheck', [IdIndex, IdMidRows, IdMidStubs, IdStubTa, IdTie, IdOnly, IdTwin, IdA0, IdA1, IdA2, IdB1, IdB2,
    IdP11, IdP12, IdP21, IdP22, IdN11, IdN12, IdN13, IdN2]);
  TDUnitX.RegisterTestFixture(TDLT4fs12ForwardDeclShadowTest);

end.
