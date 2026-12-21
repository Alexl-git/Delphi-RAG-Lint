unit DLT.T3s3.X3ExprArgs;

/// <summary>Twin of run_v163_X3_expr_args.ps1. 1.63 EXT163-RES row X3 (G-79 residual, Q163-5 = A): the overload pick of a call whose argument is an EXPRESSION with a knowable type (TWriter.WriteB overloads Byte / Integer / string): `W.WriteB(fX.ToByte)` and `W.WriteB(S.Trim)` are certain; since 2.1 EXPRTYPE `W.WriteB(a + b)` (a, b: Integer) is certain on the Integer overload too, as the compiler picks it (until 2.1 it stayed ambiguous).</summary>
/// <remarks>Same 5 checks as the runner (positive controls 58 and 61, X3 57 and 59, EXPRTYPE 60 -> 5 tests). Fixture tests\fixtures\v163\x3-expr-args is copied into a scratch folder and indexed by a SPAWNED engine; the call edges come from `sql --json`. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_X3_expr_args.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3X3ExprArgsTest = class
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
    procedure T1X3ExprArgsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s3.Common,
  System.StrUtils,
  DLT.TwinKit;

/// <summary>The runner's At: "confidence signature" of the one WriteB call edge on a line, or "rows=N".</summary>
function AtLine(const pRows: TTwinRows; pLn: Integer): string;
begin
  Result:= TT3s3.At(pRows, ['ln', IntToStr(pLn)], ['c', 'sig']);
end;

procedure TDLT3s3X3ExprArgsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3x3exprargs');
  try
    var I: TT3Idx:= TT3s3.Idx(Fx, 'tests\fixtures\v163\x3-expr-args', 'x3');
    var R: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT r.start_line AS ln, ce.confidence AS c, s.signature AS sig FROM refs r JOIN call_edges ce ON ce.ref_id = r.id ' +
      'LEFT JOIN symbols s ON s.id = ce.target_symbol_id WHERE r.name_text = ''WriteB'' AND r.start_line BETWEEN 57 AND 61 ORDER BY r.start_line');
    FRec.Add('positive control 58 WriteB(GetB) -> Byte certain', AtLine(R, 58) = 'certain (const A: Byte)', AtLine(R, 58));  // dl:ok large-magic-number@47ea, magic-literal@47ea -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('positive control 61 WriteB(bVar) -> Byte certain', AtLine(R, 61) = 'certain (const A: Byte)', AtLine(R, 61));  // dl:ok large-magic-number@028d, magic-literal@028d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X3 57 WriteB(fX.ToByte) -> Byte certain', AtLine(R, 57) = 'certain (const A: Byte)', AtLine(R, 57));  // dl:ok large-magic-number@6eb5, magic-literal@6eb5 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X3 59 WriteB(S.Trim) -> string certain', AtLine(R, 59) = 'certain (const A: string)', AtLine(R, 59));  // dl:ok large-magic-number@e643, magic-literal@e643 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('EXPRTYPE 60 WriteB(a + b) -> Integer certain', AtLine(R, 60) = 'certain (const A: Integer)', AtLine(R, 60));  // dl:ok magic-literal@b5fb -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3X3ExprArgsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3X3ExprArgsTest.T1X3ExprArgsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1X3ExprArgsCheck', ['positive control 58 WriteB(GetB) -> Byte certain', 'positive control 61 WriteB(bVar) -> Byte certain',
    'X3 57 WriteB(fX.ToByte) -> Byte certain', 'X3 59 WriteB(S.Trim) -> string certain', 'EXPRTYPE 60 WriteB(a + b) -> Integer certain']);
  TDUnitX.RegisterTestFixture(TDLT3s3X3ExprArgsTest);

end.