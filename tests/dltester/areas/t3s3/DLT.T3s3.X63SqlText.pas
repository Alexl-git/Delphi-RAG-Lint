unit DLT.T3s3.X63SqlText;

/// <summary>Twin of run_v163_X63_sql_text.ps1. 1.63 EXT163-FACTS row X6-3 (CONTRACTS-163 C1): table member_string_writes, one row per assignment of a string-valued right side to a member path (`Q.SQL.Text := ...`), folded when every part is a literal or a constant of THIS file (complete = 1), else value '' and complete = 0; B2 routine-scoped constants, string_exprs of local / unit Format constants, and the 1.65 EXT165-PARSE scope cases (anonymous methods X6, class members hiding unit constants X7, nested / typed / forward / parameter shadows B2).</summary>
/// <remarks>Same 32 checks as the runner (table answers, 6 lines of uSqlText.pas, 4 scoped-const lines, the order hole, 2 Format checks, x65 parses clean, 17 x65-parse-scope lines -> 32 tests). Fixtures tests\fixtures\v163\x63-sql-text, v163\x63-sql-scope and v165\x65-parse-scope are copied into scratch folders and indexed by a SPAWNED engine; the rows come from `sql --json`. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_X63_sql_text.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3X63SqlTextTest = class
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
    procedure T1X63SqlTextCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s3.Common,
  DLT.TwinKit;

const
  WritesSql = 'SELECT w.line AS ln, w.target_text AS tt, w.name_text AS nm, w.value AS v, w.complete AS c FROM member_string_writes w JOIN files f ON f.id = w.file_id WHERE f.path LIKE ''%%%s'' ORDER BY w.line';

/// <summary>The runner's At: "target|name|complete|value" of the one write on a line, or "rows=N".</summary>
function AtLine(const pRows: TTwinRows; pLn: Integer): string;
begin
  Result:= TT3s3.At(pRows, ['ln', IntToStr(pLn)], ['tt', 'nm', 'c', 'v'], '|');
end;

/// <summary>"part_index:part_kind" of every string_exprs row of one line, comma joined (the runner's $loc / $uni).</summary>
function PartsOf(const pRows: TTwinRows; pLn: Integer): string;
begin
  Result:= '';
  for var K: Integer:= 0 to pRows.Count - 1 do
    if pRows.Cell(K, 'ln') = IntToStr(pLn) then
      Result:= Result + (if Result = '' then '' else ',') + pRows.Cell(K, 'pi') + ':' + pRows.Cell(K, 'pk');
end;

procedure TDLT3s3X63SqlTextTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3x63sqltext');
  try
    var I: TT3Idx:= TT3s3.Idx(Fx, 'tests\fixtures\v163\x63-sql-text', 'x63');
    var Ok: Boolean;
    var R: TTwinRows:= TT3s3.Q(Fx, I.Db, Format(WritesSql, ['uSqlText.pas']), Ok);
    FRec.Add('X6-3 member_string_writes answers', Ok, 'query failed = table missing (1.61)');
    FRec.Add('X6-3 line 22', AtLine(R, 22) = 'Q.SQL.Text|Text|1|SELECT * FROM ORDERS', 'got=' + AtLine(R, 22));  // dl:ok large-magic-number@2110, magic-literal@2110 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X6-3 line 23', AtLine(R, 23) = 'Q.SQL.Text|Text|1|SELECT ID, NAME FROM CUSTOMER', 'got=' + AtLine(R, 23));  // dl:ok large-magic-number@7af3, magic-literal@7af3 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X6-3 line 24', AtLine(R, 24) = 'Q.SQL.Text|Text|1|SELECT ID, NAME FROM CUSTOMER WHERE ID = 1', 'got=' + AtLine(R, 24));  // dl:ok magic-literal@a39e -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X6-3 line 25', AtLine(R, 25) = 'Q.SQL.Text|Text|0|', 'got=' + AtLine(R, 25));  // dl:ok large-magic-number@fa2d, magic-literal@fa2d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X6-3 line 26', AtLine(R, 26) = 'Q.SQL.Text|Text|0|', 'got=' + AtLine(R, 26));  // dl:ok large-magic-number@0317, magic-literal@0317 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X6-3 line 27', AtLine(R, 27) = 'Q.SQL.Text|Text|1|SELECT A FROM ITEMS WHERE A > 0', 'got=' + AtLine(R, 27));  // dl:ok large-magic-number@0297, magic-literal@0297 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    // REVFIX B2 (REV-163b blocker 2): constants are scoped per routine over unit level.
    var J: TT3Idx:= TT3s3.Idx(Fx, 'tests\fixtures\v163\x63-sql-scope', 'x63scope');
    R:= TT3s3.Q(Fx, J.Db, Format(WritesSql, ['uSqlScope.pas']));
    FRec.Add('B2 scoped const line 26', AtLine(R, 26) = 'Q.SQL.Text|Text|1|SELECT * FROM A_TABLE', 'got=' + AtLine(R, 26));  // dl:ok large-magic-number@6846, magic-literal@6846 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('B2 scoped const line 33', AtLine(R, 33) = 'Q.SQL.Text|Text|1|SELECT * FROM B_TABLE', 'got=' + AtLine(R, 33));  // dl:ok large-magic-number@00fb, magic-literal@00fb -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('B2 scoped const line 41', AtLine(R, 41) = 'Q.SQL.Text|Text|0|', 'got=' + AtLine(R, 41));  // dl:ok large-magic-number@3b8e, magic-literal@3b8e -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('B2 scoped const line 46', AtLine(R, 46) = 'Q.SQL.Text|Text|1|SELECT * FROM UNITLEVEL', 'got=' + AtLine(R, 46));  // dl:ok large-magic-number@79ac, magic-literal@79ac -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('B2 order: a non-foldable FIRST declaration still blocks a later fold (line 74)', AtLine(R, 74) = 'Q.SQL.Text|Text|0|', 'got=' + AtLine(R, 74));  // dl:ok large-magic-number@2579, magic-literal@2579 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var Se: TTwinRows:= TT3s3.Q(Fx, J.Db, 'SELECT line AS ln, part_index AS pi, part_kind AS pk FROM string_exprs WHERE line IN (83, 88) ORDER BY line, part_index');
    var Loc: string:= PartsOf(Se, 83);  // dl:ok large-magic-number@483d, magic-literal@483d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var Uni: string:= PartsOf(Se, 88);  // dl:ok large-magic-number@5c32, magic-literal@5c32 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('B2 fmt: the unit-level Format constant emits string_exprs (positive control, line 88)', Uni <> '', 'unit=[' + Uni + ']');
    FRec.Add('B2 fmt: a routine-local Format constant emits the same string_exprs parts (line 83)', (Loc <> '') and (Loc = Uni), 'local=[' + Loc + '] unit=[' + Uni + ']');
    // 1.65 EXT165-PARSE: anonymous methods are their own scope (X6), class members hide unit constants (X7), B2 fixtures.
    var K: TT3Idx:= TT3s3.Idx(Fx, 'tests\fixtures\v165\x65-parse-scope', 'x65scope');
    FRec.Add('x65 fixture parses clean', C4Rx(K.Summary, 'parse-errors=0'), K.Summary);
    R:= TT3s3.Q(Fx, K.Db, Format(WritesSql, ['uScope165.pas']));
    FRec.Add('X6 outer const not overwritten by the lambda const (line 44)', AtLine(R, 44) = 'Q.SQL.Text|Text|1|SELECT * FROM OUTER_T', 'got=' + AtLine(R, 44));  // dl:ok large-magic-number@333f, magic-literal@333f -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X6 lambda folds its own const (control) (line 49)', AtLine(R, 49) = 'Q.SQL.Text|Text|1|SELECT * FROM INNER_T', 'got=' + AtLine(R, 49));  // dl:ok large-magic-number@1871, magic-literal@1871 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X6 lambda var does not hide the unit const outside it (line 57)', AtLine(R, 57) = 'Q.SQL.Text|Text|1|SELECT * FROM UNIT_NAME', 'got=' + AtLine(R, 57));  // dl:ok large-magic-number@6f5d, magic-literal@6f5d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X6 lambda var hides the unit const inside it (line 63)', AtLine(R, 63) = 'Q.SQL.Text|Text|0|', 'got=' + AtLine(R, 63));  // dl:ok large-magic-number@b30a, magic-literal@b30a -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X6 lambda parameter hides the unit const (line 73)', AtLine(R, 73) = 'Q.SQL.Text|Text|0|', 'got=' + AtLine(R, 73));  // dl:ok large-magic-number@01fc, magic-literal@01fc -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X6 unit const outside the lambda (control) (line 75)', AtLine(R, 75) = 'Q.SQL.Text|Text|1|SELECT * FROM UNIT_NAME', 'got=' + AtLine(R, 75));  // dl:ok large-magic-number@40df, magic-literal@40df -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X7 class field hides the unit const (line 86)', AtLine(R, 86) = 'Q.SQL.Text|Text|0|', 'got=' + AtLine(R, 86));  // dl:ok large-magic-number@02b4, magic-literal@02b4 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X7 class method hides the unit const (line 91)', AtLine(R, 91) = 'Q.SQL.Text|Text|0|', 'got=' + AtLine(R, 91));  // dl:ok large-magic-number@8cee, magic-literal@8cee -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X7 class property hides the unit const (line 96)', AtLine(R, 96) = 'Q.SQL.Text|Text|0|', 'got=' + AtLine(R, 96));  // dl:ok large-magic-number@a6da, magic-literal@a6da -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X7 same-file ancestor field hides the unit const (line 101)', AtLine(R, 101) = 'Q.SQL.Text|Text|0|', 'got=' + AtLine(R, 101));  // dl:ok large-magic-number@c452, magic-literal@c452 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X7 free routine folds the unit const (control) (line 106)', AtLine(R, 106) = 'Q.SQL.Text|Text|1|SELECT * FROM UNIT_FIELD', 'got=' + AtLine(R, 106));  // dl:ok large-magic-number@8203, magic-literal@8203 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('B2 nested routine folds its own const (line 118)', AtLine(R, 118) = 'Q.SQL.Text|Text|1|SELECT * FROM NEST_INNER', 'got=' + AtLine(R, 118));  // dl:ok large-magic-number@a6e0, magic-literal@a6e0 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('B2 nested routine sees the outer routine const (line 123)', AtLine(R, 123) = 'Q.SQL.Text|Text|1|SELECT * FROM NEST_OUTER', 'got=' + AtLine(R, 123));  // dl:ok large-magic-number@3b31, magic-literal@3b31 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('B2 outer routine not overwritten by the nested const (line 127)', AtLine(R, 127) = 'Q.SQL.Text|Text|1|SELECT * FROM NEST_OUTER', 'got=' + AtLine(R, 127));  // dl:ok large-magic-number@fa2d, magic-literal@fa2d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('B2 typed const folds (line 134)', AtLine(R, 134) = 'Q.SQL.Text|Text|1|SELECT * FROM TYPED', 'got=' + AtLine(R, 134));  // dl:ok large-magic-number@d467, magic-literal@d467 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('B2 forward-declared routine folds its own const (line 148)', AtLine(R, 148) = 'Q.SQL.Text|Text|1|SELECT * FROM FWD', 'got=' + AtLine(R, 148));  // dl:ok large-magic-number@8cf5, magic-literal@8cf5 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('B2 parameter hides the unit const (line 153)', AtLine(R, 153) = 'Q.SQL.Text|Text|0|', 'got=' + AtLine(R, 153));  // dl:ok large-magic-number@308d, magic-literal@308d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3X63SqlTextTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3X63SqlTextTest.T1X63SqlTextCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1X63SqlTextCheck', ['X6-3 member_string_writes answers', 'X6-3 line 22', 'X6-3 line 23', 'X6-3 line 24', 'X6-3 line 25',
    'X6-3 line 26', 'X6-3 line 27', 'B2 scoped const line 26', 'B2 scoped const line 33', 'B2 scoped const line 41', 'B2 scoped const line 46',
    'B2 order: a non-foldable FIRST declaration still blocks a later fold (line 74)',
    'B2 fmt: the unit-level Format constant emits string_exprs (positive control, line 88)',
    'B2 fmt: a routine-local Format constant emits the same string_exprs parts (line 83)', 'x65 fixture parses clean',
    'X6 outer const not overwritten by the lambda const (line 44)', 'X6 lambda folds its own const (control) (line 49)',
    'X6 lambda var does not hide the unit const outside it (line 57)', 'X6 lambda var hides the unit const inside it (line 63)',
    'X6 lambda parameter hides the unit const (line 73)', 'X6 unit const outside the lambda (control) (line 75)',
    'X7 class field hides the unit const (line 86)', 'X7 class method hides the unit const (line 91)',
    'X7 class property hides the unit const (line 96)', 'X7 same-file ancestor field hides the unit const (line 101)',
    'X7 free routine folds the unit const (control) (line 106)', 'B2 nested routine folds its own const (line 118)',
    'B2 nested routine sees the outer routine const (line 123)', 'B2 outer routine not overwritten by the nested const (line 127)',
    'B2 typed const folds (line 134)', 'B2 forward-declared routine folds its own const (line 148)', 'B2 parameter hides the unit const (line 153)']);
  TDUnitX.RegisterTestFixture(TDLT3s3X63SqlTextTest);

end.