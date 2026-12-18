unit DLT.T170n.V152Renfact;

/// <summary>Twin of run_v152_RENFACT.ps1 (drag-lint 1.52, lane RENFACT, E-RENAME-RESIDUE extractor half): a default property is reached WITHOUT its name
/// (`Bag[0]` reads TBag.Items), so the parser emits one 'index-access' ref per subscript and the resolver binds it, with a member_accesses row, when the
/// subscript reaches a DEFAULT array property. Cases: f0 the refs are written; d1-d12 bound sites; c1-c7 controls that stay unbound; u1/u2 usages of
/// TBag.Items (reads 11, writes 1); f1 find-callers of the setter; r1 the rename plan edits exactly the three sites that spell the name.</summary>
/// <remarks>All 24 checks of the runner, one test case each (the ids are the runner's messages, with the dynamic values the passing run prints). Fixture
/// tests\autotest\fixtures\v152-RENFACT copied into a scratch folder and indexed with `--library-db none`; no real DB is touched. Spawned engine. Category
/// t170n.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_RENFACT.ps1 twin.</summary>
  [TestFixture]
  [Category('t170n')]
  TDLT170nV152RenfactTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V152RenfactCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  CItems = 'RfTypes.TBag.Items';

/// <summary>1-based line of the first fixture line holding a literal; 0 when absent (the runner throws).</summary>
function LineOf(pFx: TC4Fx; const pFile, pLiteral: string): Integer;
begin
  Result:= 0;
  var Ls: TArray<string>:= pFx.Text('code\' + pFile).Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Contains(pLiteral) then
      Exit(I + 1);
end;

/// <summary>The index-access refs on the line holding a literal, left to right: 'qname/mode' per ref, '-' = unbound.</summary>
function SubscriptsAt(pFx: TC4Fx; const pDb, pFile, pLiteral: string): string;
begin
  var Line: Integer:= LineOf(pFx, pFile, pLiteral);
  var Q: string:= 'SELECT COALESCE(s.qualified_name, ''-''), COALESCE(ma.mode, '''') FROM refs r JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN member_accesses ma ON ma.ref_id = r.id ' +
    'WHERE r.kind = ''index-access'' AND r.start_line = ' + IntToStr(Line) + ' AND f.path LIKE ''%' + pFile + ''' ORDER BY r.start_col';
  var R: TTwinRows:= TT3.Sql(pFx, pDb, Q);
  var Parts: TArray<string>:= nil;
  for var Row: TArray<string> in R.Rows do
    Parts:= Parts + [if Row[0] = '-' then '-' else Row[0] + '/' + Row[1]];
  Result:= string.Join(' ', Parts);
end;

procedure TDLT170nV152RenfactTest.SetupFixture;
type
  TCase = record
    Name, FileName, Lit, Want: string;
  end;
  function C(const pName, pFile, pLit, pWant: string): TCase;
  begin
    Result.Name:= pName;
    Result.FileName:= pFile;
    Result.Lit:= pLit;
    Result.Want:= pWant;
  end;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170nrenfact');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v152-RENFACT', 'code');
    var Db: string:= Fx.P('rf.sqlite');
    TT3.Go(Fx, ['index', Fx.P('code'), '--db', Db, '--library-db', 'none']);
    var Cnt: string:= '';
    var Rs: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT COUNT(*) FROM refs WHERE kind = ''index-access'' AND name_text = ''[]''');
    if Length(Rs.Rows) > 0 then
      Cnt:= Rs.Rows[0][0];
    FRec.Add('f0 index-access refs are written (got ' + Cnt + ')', StrToIntDef(Cnt, -1) >= 20, 'count=' + Cnt);  // dl:ok magic-literal@8d02 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
    var Bound: TArray<TCase>:= [
      C('d1 default read', 'RfUse.pas', '''default '', Bag[0]', CItems + '/read'),
      C('d2 default write', 'RfUse.pas', 'Bag[0]:= TItem.Create(6)', CItems + '/write'),
      C('d3 inherited default', 'RfUse.pas', '''inherited '', Child[0]', CItems + '/read'),
      C('d4 property then default', 'RfUse.pas', 'Shelf.Bag[0].Kind', CItems + '/read'),
      C('d5 own index then default', 'RfUse.pas', 'Shelf.Bags[0][0].Kind', '- ' + CItems + '/read'),
      C('d6 two-index default', 'RfUse.pas', 'N:= Grid[1, 2]', 'RfTypes.TGrid.Cells/read'),
      C('d7 nested defaults', 'RfUse.pas', 'Rack[0][0].Kind', 'RfTypes.TRack.Bags/read ' + CItems + '/read'),
      C('d8 interface default', 'RfUse.pas', 'Row[3]', 'RfTypes.IRow.Values/read'),
      C('d9 Self default', 'RfTypes.pas', 'Result:= Self[0].Kind', CItems + '/read'),
      C('d10 field default', 'RfTypes.pas', 'Result:= FBag[pIndex]', CItems + '/read'),
      C('d11 default as an argument', 'RfUse.pas', 'List.Add(Bag[0])', CItems + '/read'),
      C('d12 array target, default rhs', 'RfUse.pas', 'Arr[0]:= Bag[0]', '- ' + CItems + '/read')];
    var Ctl: TArray<TCase>:= [
      C('c1 named indexed property', 'RfUse.pas', 'Bag.Items[0].Kind', '-'),
      C('c2 own index only', 'RfUse.pas', 'Shelf.Bags[0].FirstKind', '-'),
      C('c3 non-default indexed', 'RfUse.pas', 'Shelf.Slots[0].Kind', '-'),
      C('c4 array and string', 'RfUse.pas', '''array '', Arr[0].Kind', '- -'),
      C('c5 library list heritage', 'RfUse.pas', 'List[0].Kind', '-'),
      C('c6 own property by name', 'RfTypes.pas', 'Result:= Items[0].Kind', '-'),
      C('c7 library field', 'RfTypes.pas', 'Result:= FList[pIndex]', '-')];
    for var K: TCase in Bound + Ctl do
    begin
      var Got: string:= SubscriptsAt(Fx, Db, K.FileName, K.Lit);
      FRec.Add(K.Name + ': ' + K.Lit + ' -> ' + K.Want, Got = K.Want, 'got ''' + Got + '''');
    end;
    var U: string:= TT3.Go(Fx, ['usages', '--name', CItems, '--db', Db]).Both;
    var Fc: string:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'SetItem', '--db', Db, '--resolved']).Both;
    var Rp: string:= TT3.Go(Fx, ['rename', '--kind', 'symbol', '--name', CItems, '--to', 'Elems', '--db', Db, '--library-db', 'none', '--plan']).Both;
    var Reads: Integer:= -1;
    var Writes: Integer:= -1;
    var M: TMatch:= TRegEx.Match(U, 'reads:\s*(\d+)');
    if M.Success then
      Reads:= StrToInt(M.Groups[1].Value);
    M:= TRegEx.Match(U, 'writes:\s*(\d+)');
    if M.Success then
      Writes:= StrToInt(M.Groups[1].Value);
    FRec.Add('u1 usages ' + CItems + ' reads 11 (got ' + IntToStr(Reads) + ')', Reads = 11, U);  // dl:ok magic-literal@cf92 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
    FRec.Add('u2 usages ' + CItems + ' writes 1 (got ' + IntToStr(Writes) + ')', Writes = 1, U);
    FRec.Add('f1 find-callers SetItem names RunAll (the implicit write)', TRegEx.IsMatch(Fc, 'RfUse\.RunAll'), Fc);
    var Edits: Integer:= TRegEx.Matches(Rp, '(?m)^\s+L\d+:C\d+\s+Items -> Elems').Count;
    FRec.Add('r1 rename plan edits exactly the 3 named sites (got ' + IntToStr(Edits) + ')', (Edits = 3) and not TRegEx.IsMatch(Rp, '\[\]'), Rp);  // dl:ok magic-literal@8869 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
  finally
    Fx.Free;
  end;
end;

procedure TDLT170nV152RenfactTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170nV152RenfactTest.T1V152RenfactCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152RenfactCheck', [
    'f0 index-access refs are written (got 25)',
    'd1 default read: ''default '', Bag[0] -> RfTypes.TBag.Items/read',
    'd2 default write: Bag[0]:= TItem.Create(6) -> RfTypes.TBag.Items/write',
    'd3 inherited default: ''inherited '', Child[0] -> RfTypes.TBag.Items/read',
    'd4 property then default: Shelf.Bag[0].Kind -> RfTypes.TBag.Items/read',
    'd5 own index then default: Shelf.Bags[0][0].Kind -> - RfTypes.TBag.Items/read',
    'd6 two-index default: N:= Grid[1, 2] -> RfTypes.TGrid.Cells/read',
    'd7 nested defaults: Rack[0][0].Kind -> RfTypes.TRack.Bags/read RfTypes.TBag.Items/read',
    'd8 interface default: Row[3] -> RfTypes.IRow.Values/read',
    'd9 Self default: Result:= Self[0].Kind -> RfTypes.TBag.Items/read',
    'd10 field default: Result:= FBag[pIndex] -> RfTypes.TBag.Items/read',
    'd11 default as an argument: List.Add(Bag[0]) -> RfTypes.TBag.Items/read',
    'd12 array target, default rhs: Arr[0]:= Bag[0] -> - RfTypes.TBag.Items/read',
    'c1 named indexed property: Bag.Items[0].Kind -> -',
    'c2 own index only: Shelf.Bags[0].FirstKind -> -',
    'c3 non-default indexed: Shelf.Slots[0].Kind -> -',
    'c4 array and string: ''array '', Arr[0].Kind -> - -',
    'c5 library list heritage: List[0].Kind -> -',
    'c6 own property by name: Result:= Items[0].Kind -> -',
    'c7 library field: Result:= FList[pIndex] -> -',
    'u1 usages RfTypes.TBag.Items reads 11 (got 11)',
    'u2 usages RfTypes.TBag.Items writes 1 (got 1)',
    'f1 find-callers SetItem names RunAll (the implicit write)',
    'r1 rename plan edits exactly the 3 named sites (got 3)']);
  TDUnitX.RegisterTestFixture(TDLT170nV152RenfactTest);

end.
