unit DLT.T3s3.X62Concat;

/// <summary>Twin of run_v163_X62_concat.ps1. 1.63 EXT163-FACTS row X6-2 (CONTRACTS-163 C1): table string_exprs, one row per PART of a string concatenation with at least one literal operand, or of a Format(...) call with a literal format string; line 18 concat parts, line 23 Format parts, line 28 `A + B` (no literal) has no row.</summary>
/// <remarks>Same 4 checks as the runner (table answers, line 18 parts, line 23 parts, negative line 28 -> 4 tests). Fixture tests\fixtures\v163\x62-concat is copied into a scratch folder and indexed by a SPAWNED engine; the rows come from `sql --json`. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_X62_concat.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3X62ConcatTest = class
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
    procedure T1X62ConcatCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s3.Common,
  DLT.TwinKit;



procedure TDLT3s3X62ConcatTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3x62concat');
  try
    var I: TT3Idx:= TT3s3.Idx(Fx, 'tests\fixtures\v163\x62-concat', 'x62');
    var Ok: Boolean;
    var R: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT line AS ln, shape AS sh, part_index AS pi, part_kind AS pk, part_text AS pt, param_index AS px, fmt_arg_index AS fx FROM string_exprs ORDER BY line, part_index', Ok);
    FRec.Add('X6-2 string_exprs answers', Ok, 'query failed = table missing (1.61)');
    var L18: TTwinRows:= R;
    L18.Rows:= nil;
    var L23: TTwinRows:= L18;
    var N28: Integer:= 0;
    for var K: Integer:= 0 to R.Count - 1 do
      if R.Cell(K, 'ln') = '18' then
        L18.Rows:= L18.Rows + [R.Rows[K]]
      else if R.Cell(K, 'ln') = '23' then
        L23.Rows:= L23.Rows + [R.Rows[K]]
      else if R.Cell(K, 'ln') = '28' then
        Inc(N28);
    var Got18: string:= TT3s3.Cols(L18, ['sh', 'pk', 'pt', 'px'], ':', '|');
    FRec.Add('X6-2 line 18 concat parts in order', SameText(Got18, 'concat:lit:SELECT * FROM :-1|concat:param:ATable:0|concat:lit: WHERE :-1|concat:param:AWhere:1'), 'got=' + Got18);
    var Got23: string:= TT3s3.Cols(L23, ['sh', 'pk', 'pt', 'px', 'fx'], ':', '|');
    FRec.Add('X6-2 line 23 Format parts', SameText(Got23, 'format:lit:TABLE=%s;WHERE=%s:-1:-1|format:param:T:0:0|format:param:W:1:1'), 'got=' + Got23);
    FRec.Add('negative: line 28 A + B has no row', Ok and (N28 = 0), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3X62ConcatTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3X62ConcatTest.T1X62ConcatCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1X62ConcatCheck', ['X6-2 string_exprs answers', 'X6-2 line 18 concat parts in order', 'X6-2 line 23 Format parts',
    'negative: line 28 A + B has no row']);
  TDUnitX.RegisterTestFixture(TDLT3s3X62ConcatTest);

end.