unit DLT.T4ds2.IndexedReceiverMemberRefs;

/// <summary>Twin of run_indexed_receiver_member_refs.ps1 (B-13): a member reached through an INDEXED receiver (`S[i].IsWhiteSpace`, `A[i].Field`, `A[i].Fn`) must reach the reference index as a 'member-access' ref, and unused-unit-in-uses must then count a type-helper member called that way as a use of the helper's unit (the missing ref made the rule flag System.Character as a dead import; removing it fails E2671). Controls that pass on the pre-fix engine: the helper on a LOCAL Char variable, `A[I].IdxMethod;` and `A[I].IdxMethod();` stay exactly one call each, `R.IdxField` on a plain record keeps its member-access ref; a unit importing the helper unit and naming nothing IS flagged (a fix that silenced the rule wholesale fails).</summary>
/// <remarks>17 runner checks -> 17 tests, 1:1 (ids = the runner's Check names). Five fixture units in tests\dltester\areas\t4ds2\fixtures (idxrcv_*.txt; the line numbers the checks use are those of the fixtures), indexed into a scratch DB; refs are read with `sql --json` (positional rows mapped onto the aliases), unused-unit-in-uses with `lint-project --rule`. Every engine call is a SPAWNED engine. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_indexed_receiver_member_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2IndexedReceiverMemberRefsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1IndexedRefCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds2.Common;

const
  IDS: array[0..16] of string = (
    'index exits 0',
    'refs were read for the fixture (premise)',
    'local Char var C.IdxBlank has a member-access ref',
    'A[I].IdxMethod; is exactly one call',
    'A[I].IdxMethod(); is exactly one call',
    'R.IdxField keeps its member-access ref',
    'S[First].IdxBlank has ONE member-access ref',
    '... with receiver text S[First]',
    'S[First].IsWhiteSpace (the exact INBOX shape) has ONE member-access ref',
    'A[I].IdxField:= 1 has ONE member-access ref',
    'N:= A[0].IdxFn has ONE member-access ref',
    'A[I].IdxSub.IdxLeaf: IdxSub has ONE member-access ref',
    'A[I].IdxSub.IdxLeaf: IdxLeaf has ONE member-access ref',
    'CONTROL: uIdxDead (imports uIdxHelp, names nothing) IS flagged',
    'CONTROL: uIdxLocal (helper on a local Char) is NOT flagged',
    'uIdxIndexed (helper on S[First]) is NOT flagged',
    'uIdxLib: System.Character via S[First].IsWhiteSpace is NOT flagged');
  QUERY = 'select f.path AS p, r.name_text AS n, r.kind AS k, r.start_line AS l, coalesce(r.receiver_text, '''') AS rc from refs r join files f on f.id = r.file_id';

/// <summary>Whether ref row pIdx belongs to the unit and has the name, kind and line (the runner's Sel filter).</summary>
function RefMatches(const pRows: TTwinRows; pIdx: Integer; const pFile, pName, pKind: string; pLine: Integer): Boolean;
begin
  Result:= SameText(TPath.GetFileNameWithoutExtension(pRows.Cell(pIdx, 'p')), pFile) and (pRows.Cell(pIdx, 'n') = pName) and
    (pRows.Cell(pIdx, 'k') = pKind) and (pRows.Cell(pIdx, 'l') = IntToStr(pLine));
end;

/// <summary>How many refs of a unit match name, kind and line (the runner's Sel).</summary>
function SelCount(const pRows: TTwinRows; const pFile, pName, pKind: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to pRows.Count - 1 do
    if RefMatches(pRows, I, pFile, pName, pKind, pLine) then
      Inc(Result);
end;

/// <summary>The receiver text of the first matching ref ('' when none).</summary>
function ReceiverOf(const pRows: TTwinRows; const pFile, pName, pKind: string; pLine: Integer): string;  // dl:ok data-clump@2527 -- REVIEWED 2026-12-06 DTEST4D: the five parameters are the runner Sel($file,$name,$kind,$line) filter plus the refs table; kept as three small routines instead of a record that would add a type for one twin
begin
  Result:= '';
  for var I: Integer:= 0 to pRows.Count - 1 do
    if RefMatches(pRows, I, pFile, pName, pKind, pLine) then
      Exit(pRows.Cell(I, 'rc'));
end;
/// <summary>How many finding lines mention all the given texts (the runner's -match filters).</summary>
function HitCount(const pHits: TArray<string>; const pTexts: array of string): Integer;
begin
  Result:= 0;
  for var H: string in pHits do
  begin
    var All: Boolean:= True;
    for var T: string in pTexts do
      if not H.ToLower.Contains(T.ToLower) then
        All:= False;
    if All then
      Inc(Result);
  end;
end;

procedure TDLT4ds2IndexedReceiverMemberRefsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2idxrcv');
  try
    for var U: string in ['uIdxHelp', 'uIdxIndexed', 'uIdxLocal', 'uIdxDead', 'uIdxLib'] do
      TT4s2.PutFix(Fx, 'idxrcv_' + U + '.pas.txt', 'src\' + U + '.pas');
    var Db: string:= Fx.P('idxrcv.sqlite');
    var Idx: Integer:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]).ExitCode;
    FRec.Add(IDS[0], Idx = 0, 'exit=' + IntToStr(Idx));
    var Rows: TTwinRows:= TT3.Sql(Fx, Db, QUERY);
    FRec.Add(IDS[1], SelCount(Rows, 'uIdxLocal', 'IdxBlank', 'member-access', 15) + SelCount(Rows, 'uIdxIndexed', 'IdxBlank', 'member-access', 38) >= 1,  // dl:ok large-magic-number@5f2f -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      'rows=' + IntToStr(Rows.Count));
    // CONTROLS (pass on the pre-fix engine)
    FRec.Add(IDS[2], SelCount(Rows, 'uIdxLocal', 'IdxBlank', 'member-access', 15) = 1, '');
    FRec.Add(IDS[3], SelCount(Rows, 'uIdxIndexed', 'IdxMethod', 'call', 49) = 1, '');  // dl:ok large-magic-number@3352 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(IDS[4], SelCount(Rows, 'uIdxIndexed', 'IdxMethod', 'call', 50) = 1, '');
    FRec.Add(IDS[5], SelCount(Rows, 'uIdxIndexed', 'IdxField', 'member-access', 53) = 1, '');  // dl:ok large-magic-number@d695 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    // DEFECT -- member on an index-expression receiver
    var Ws: Integer:= SelCount(Rows, 'uIdxIndexed', 'IdxBlank', 'member-access', 38);  // dl:ok large-magic-number@e5fe -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(IDS[6], Ws = 1, 'n=' + IntToStr(Ws));
    var Rcv: string:= ReceiverOf(Rows, 'uIdxIndexed', 'IdxBlank', 'member-access', 38);  // dl:ok large-magic-number@af16 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(IDS[7], (Ws = 1) and (Rcv = 'S[First]'), 'rcv=''' + Rcv + '''');
    var Lib: Integer:= SelCount(Rows, 'uIdxLib', 'IsWhiteSpace', 'member-access', 16);
    FRec.Add(IDS[8], Lib = 1, 'n=' + IntToStr(Lib));
    FRec.Add(IDS[9], SelCount(Rows, 'uIdxIndexed', 'IdxField', 'member-access', 48) = 1, '');  // dl:ok large-magic-number@18c1 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(IDS[10], SelCount(Rows, 'uIdxIndexed', 'IdxFn', 'member-access', 51) = 1, '');  // dl:ok large-magic-number@5d98 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(IDS[11], SelCount(Rows, 'uIdxIndexed', 'IdxSub', 'member-access', 52) = 1, '');  // dl:ok large-magic-number@437e -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(IDS[12], SelCount(Rows, 'uIdxIndexed', 'IdxLeaf', 'member-access', 52) = 1, '');  // dl:ok large-magic-number@c1c6 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    // unused-unit-in-uses
    var Out1: string:= TT3.Go(Fx, ['lint-project', '--db', Db, '--rule', 'unused-unit-in-uses']).StdOut;
    var Hits: TArray<string>:= nil;
    for var L: string in Out1.Split([#10]) do
      if L.ToLower.Contains('unused-unit-in-uses') then
        Hits:= Hits + [L];
    FRec.Add(IDS[13], HitCount(Hits, ['uIdxDead', '''uIdxHelp''']) = 1, Out1);
    FRec.Add(IDS[14], HitCount(Hits, ['uIdxLocal']) = 0, Out1);
    FRec.Add(IDS[15], HitCount(Hits, ['uIdxIndexed']) = 0, Out1);
    FRec.Add(IDS[16], HitCount(Hits, ['uIdxLib']) = 0, Out1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds2IndexedReceiverMemberRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2IndexedReceiverMemberRefsTest.T1IndexedRefCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexedRefCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds2IndexedReceiverMemberRefsTest);

end.
