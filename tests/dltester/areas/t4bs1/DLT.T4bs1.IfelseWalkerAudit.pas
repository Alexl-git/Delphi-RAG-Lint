unit DLT.T4bs1.IfelseWalkerAudit;

/// <summary>Twin of run_ifelse_walker_audit.ps1 (wave 149 EX1 item 1): since grammar v1.4.4 a statement-level `if C then X else Y` (and the dangling else) is a plain ifElse; this pins the behaviour per walker -- P parser (one call row per branch call), L Lattices (used-before-assignment in the then / else arm, a condition-defined var is not reported), S ScanItemArgs (an out arg in the else arm does not kill the store), D DataFlowFacts (the else-arm arg flow row), C SyntaxCount (if-expr counts the one real inline if).</summary>
/// <remarks>Same 11 checks as the runner (index, P, L x5, S x2, D, C). Fixture fixtures\uIfElseWalk.pas.txt is the runner's here-string verbatim (the asserted line / column numbers depend on it). Positive controls PlainRead / PlainOut / InlineIf keep the guard failing when the rules or the counter are off. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ifelse_walker_audit.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1IfelseWalkerAuditTest = class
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
    procedure T1IfelseWalkerAuditCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs1.Common;

/// <summary>Rows of a SELECT joined as the runner formats them (one text per row, separated by a blank).</summary>
/// <param name="pRows">The rows.</param>
/// <param name="pFmt">Format with one %s per column.</param>
/// <returns>The joined text.</returns>
function JoinRows(const pRows: TTwinRows; const pFmt: string): string;
begin
  Result:= '';
  for var R: TArray<string> in pRows.Rows do
  begin
    var Line: string:= Format(pFmt, [R[0], R[1], R[2], R[3]]);
    Result:= Result + (if Result = '' then '' else ' ') + Line;
  end;
end;

/// <summary>`totals.if-expr` of `syntax-count --json`, -1 when the output has none.</summary>
/// <param name="pText">The engine's stdout.</param>
/// <returns>The count.</returns>
function IfExprCount(const pText: string): Integer;
begin
  Result:= -1;
  var B: Integer:= pText.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
  try
    if J is TJSONObject then
    begin
      var T: TJSONValue:= TJSONObject(J).GetValue('totals');
      if T is TJSONObject then
      begin
        var V: TJSONValue:= TJSONObject(T).GetValue('if-expr');
        if V <> nil then
          Result:= StrToIntDef(V.Value, -1);
      end;
    end;
  finally
    J.Free;
  end;
end;

procedure TDLT4bs1IfelseWalkerAuditTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs1ifelse');
  try
    TT4.PutFix(Fx, 'uIfElseWalk.pas.txt', 'uIfElseWalk.pas');
    var Pas: string:= Fx.P('uIfElseWalk.pas');
    var Idx: Integer:= TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.Db]).ExitCode;
    FRec.Add('index', Idx = 0, 'exit=' + IntToStr(Idx));
    var Got: string:= JoinRows(TT3.Sql(Fx, Fx.Db,
      'select name_text, kind, start_line, start_col from refs where name_text in (''Foo'',''Bar'',''Baz'',''Qux'',''Sink'') order by start_line, start_col'),
      '%s:%s:%s:%s');
    var Want: string:= 'Foo:call:50:23 Bar:call:50:32 Baz:call:55:13 Qux:call:55:22 Foo:call:62:43 Foo:call:69:23 Foo:call:76:35 Foo:call:91:23 Foo:call:106:23 Sink:call:106:32';
    FRec.Add('P branch calls, one call row each', Got = Want, 'got=[' + Got + ']');
    var Rows: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Pas, '--db', Fx.Db, '--rule', 'used-before-assignment,dead-store-before-out-arg']);
    var Uba: TArray<Integer>:= TT3.LinesOf(Rows, 'used-before-assignment');
    var Dso: TArray<Integer>:= TT3.LinesOf(Rows, 'dead-store-before-out-arg');
    FRec.Add('L positive control PlainRead (83) fires', TT3.Has(Uba, 83), 'uba=[' + TT3.Show(Uba) + ']');  // dl:ok large-magic-number@ed12, magic-literal@ed12 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('L else-arm read (69) fires', TT3.Has(Uba, 69));  // dl:ok large-magic-number@74ac, magic-literal@74ac -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('L then-arm read (76) fires', TT3.Has(Uba, 76));  // dl:ok large-magic-number@b386, magic-literal@b386 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('L condition-defined V is not read-before-assign (62)', not TT3.Has(Uba, 62));  // dl:ok large-magic-number@53ce, magic-literal@53ce -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('L exactly 3 findings', Length(Uba) = 3);  // dl:ok magic-literal@bb6d -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('S positive control PlainOut (99) fires', TT3.Has(Dso, 99), 'dso=[' + TT3.Show(Dso) + ']');  // dl:ok large-magic-number@4e10, magic-literal@4e10 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('S else-arm out arg does not kill the store (89)', Length(Dso) = 1);
    var Flow: string:= JoinRows(TT3.Sql(Fx, Fx.Db, 'select dst_kind, dst_name, src_kind, src_name from data_flows where dst_line = 106'), '%s:%s<-%s:%s');
    FRec.Add('D else-arm arg flow row', Flow = 'arg:Sink<-param:S', 'got=[' + Flow + ']');
    var N: Integer:= IfExprCount(TT3.Go(Fx, ['syntax-count', '--in', Pas, '--feature', 'if-expr', '--json']).StdOut);
    FRec.Add('C if-expr counts the real inline if only', N = 1, 'if-expr=' + IntToStr(N));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs1IfelseWalkerAuditTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1IfelseWalkerAuditTest.T1IfelseWalkerAuditCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IfelseWalkerAuditCheck', ['index', 'P branch calls, one call row each', 'L positive control PlainRead (83) fires', 'L else-arm read (69) fires',
    'L then-arm read (76) fires', 'L condition-defined V is not read-before-assign (62)', 'L exactly 3 findings', 'S positive control PlainOut (99) fires',
    'S else-arm out arg does not kill the store (89)', 'D else-arm arg flow row', 'C if-expr counts the real inline if only']);
  TDUnitX.RegisterTestFixture(TDLT4bs1IfelseWalkerAuditTest);

end.
