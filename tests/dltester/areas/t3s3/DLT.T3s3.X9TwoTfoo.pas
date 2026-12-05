unit DLT.T3s3.X9TwoTfoo;

/// <summary>Twin of run_v163_X9_two_tfoo.ps1. 1.63 EXT163-RES row X9 (REV-161 note): NarrowByExactArgTypes compares argument and parameter types by SYMBOL, not by text, when two units declare the same type name (uA9.TFoo, uB9.TFoo); DoIt(F) and DoIt(G) pick their own overload, DoIt(nil) stays ambiguous, a cast argument picks the TBar overload.</summary>
/// <remarks>Same 5 checks as the runner (positive control uE9:29, X9 uD9:18 and uD9:26, negative uD9:31, X3-cast uE9:34 -> 5 tests). Fixture tests\fixtures\v163\x9-two-tfoo is copied into a scratch folder and indexed by a SPAWNED engine; the call edges come from `sql --json`. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_X9_two_tfoo.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3X9TwoTfooTest = class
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
    procedure T1X9TwoTfooCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s3.Common,
  System.StrUtils,
  DLT.TwinKit;

/// <summary>The runner's At: "confidence signature" of the one call edge of a unit line, or "rows=N".</summary>
function AtLine(const pRows: TTwinRows; const pUnit: string; pLn: Integer): string;
begin
  var Hit: TArray<Integer>:= nil;
  for var K: Integer:= 0 to pRows.Count - 1 do
    if EndsText('\' + pUnit, pRows.Cell(K, 'p')) and (pRows.Cell(K, 'ln') = IntToStr(pLn)) then
      Hit:= Hit + [K];
  if Length(Hit) <> 1 then
    Exit('rows=' + IntToStr(Length(Hit)));
  Result:= pRows.Cell(Hit[0], 'c') + ' ' + pRows.Cell(Hit[0], 'sig');
end;

procedure TDLT3s3X9TwoTfooTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3x9twotfoo');
  try
    var I: TT3Idx:= TT3s3.Idx(Fx, 'tests\fixtures\v163\x9-two-tfoo', 'x9');
    var R: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT f.path AS p, r.start_line AS ln, ce.confidence AS c, s.signature AS sig FROM refs r JOIN call_edges ce ON ce.ref_id = r.id ' +
      'JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = ce.target_symbol_id WHERE r.name_text IN (''DoIt'', ''DoOne'')');
    FRec.Add('positive control uE9:29 DoOne(B) certain', AtLine(R, 'uE9.pas', 29) = 'certain (const X: TBar)', AtLine(R, 'uE9.pas', 29));  // dl:ok large-magic-number@e150 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X9 uD9:18 DoIt(uB9.TFoo var) -> uB9 overload', AtLine(R, 'uD9.pas', 18) = 'certain (const X: uB9.TFoo; const Tag: Integer = 0)', AtLine(R, 'uD9.pas', 18));  // dl:ok large-magic-number@a05e -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X9 uD9:26 DoIt(uA9.TFoo var) -> uA9 overload', AtLine(R, 'uD9.pas', 26) = 'certain (const X: uA9.TFoo)', AtLine(R, 'uD9.pas', 26));  // dl:ok large-magic-number@ca87 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('negative uD9:31 DoIt(nil) stays ambiguous', StartsText('ambiguous', AtLine(R, 'uD9.pas', 31)), AtLine(R, 'uD9.pas', 31));  // dl:ok large-magic-number@588f -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('X3-cast uE9:34 DoOne(TBar(P)) -> TBar overload', AtLine(R, 'uE9.pas', 34) = 'certain (const X: TBar)', AtLine(R, 'uE9.pas', 34));  // dl:ok large-magic-number@c68a -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3X9TwoTfooTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3X9TwoTfooTest.T1X9TwoTfooCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1X9TwoTfooCheck', ['positive control uE9:29 DoOne(B) certain', 'X9 uD9:18 DoIt(uB9.TFoo var) -> uB9 overload',
    'X9 uD9:26 DoIt(uA9.TFoo var) -> uA9 overload', 'negative uD9:31 DoIt(nil) stays ambiguous', 'X3-cast uE9:34 DoOne(TBar(P)) -> TBar overload']);
  TDUnitX.RegisterTestFixture(TDLT3s3X9TwoTfooTest);

end.