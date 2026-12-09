unit DLT.T4e7.LintLineTooLong;

/// <summary>Twin of run_lint_line_too_long.ps1: the line-too-long rule (limit 1020, on by default) reports a 1021-character
/// code or comment line exactly once on its line, not a 1020-character one, still reports under --rule, and `rules --json`
/// lists it enabled by default.</summary>
/// <remarks>Classed FIXDCC, but the runner compiles nothing: the twin is compile-free. Generated fixtures in a TT4e7Fx scratch
/// folder; the engine on the process route, stdout only (the runner drops stderr), `lint &lt;file&gt; --json` exactly as the
/// runner calls it. 9 checks -> 9 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_line_too_long.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7LintLineTooLongTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7LintLineTooLongCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.T4e7.Common;

const
  C_SAN = 'SANITY fixture lengths 1021/1020';
  C_A1 = 'A: exactly one line-too-long finding';
  C_A2 = 'A: anchored on line 6';
  C_A3 = 'A: message quotes 1021 and the 1020 limit';
  C_B = 'B: no finding at the limit';
  C_C = 'C: 1021-char comment line reported';
  C_D = 'D: --rule line-too-long still reports';
  C_E1 = 'E: rules --json lists line-too-long';
  C_E2 = 'E: default_enabled = true';
  RULE = 'line-too-long';
  LONG = 1021;
  LIMIT = 1020;
  LONG_LINE = 6;
  COMMENT_FILL = 1016;

function Ids: TArray<string>;
begin
  Result:= [C_SAN, C_A1, C_A2, C_A3, C_B, C_C, C_D, C_E1, C_E2];
end;

function CodeLine(pLen: Integer): string;
begin
  Result:= '  C1 = ''' + StringOfChar('b', pLen - Length('  C1 = ''') - Length(''';')) + ''';';
end;

function NewUnit(pFx: TT4e7Fx; const pName, pLong: string): string;  // dl:ok parameter-type-too-wide@33ff -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  pFx.Put(pName + '.pas', 'unit ' + pName + ';'#13#10#13#10'interface'#13#10#13#10'const'#13#10 + pLong + #13#10#13#10 +
    'implementation'#13#10#13#10'end.'#13#10);
  Result:= pFx.P(pName + '.pas');
end;

/// <summary>Lint-Rows: the line-too-long rows of `lint &lt;path&gt; --json`.</summary>
function LintRows(pFx: TT4e7Fx; const pPath: string; const pExtra: array of string): TArray<TJSONObject>;
begin
  var A: TArray<string>:= ['lint', pPath, '--json'];
  for var X: string in pExtra do
    A:= A + [X];
  var R: TC4Res:= pFx.Run(A);
  Result:= nil;
  if R.J is TJSONArray then
  begin
    for var V: TJSONValue in TJSONArray(R.J) do
      if (V is TJSONObject) and (C4Str(V, 'rule') = RULE) then
        Result:= Result + [TJSONObject(V)];
  end
  else if (R.J is TJSONObject) and (C4Str(R.J, 'rule') = RULE) then
    Result:= [TJSONObject(R.J)];
end;

procedure TDLT4e7LintLineTooLongTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7ltl');
  try
    try
      Fx.OutOnly:= True;
      var L1021: string:= CodeLine(LONG);
      var L1020: string:= CodeLine(LIMIT);
      FRec.Add(C_SAN, (Length(L1021) = LONG) and (Length(L1020) = LIMIT));

      var Rows: TArray<TJSONObject>:= LintRows(Fx, NewUnit(Fx, 'LtlLong', L1021), []);
      FRec.Add(C_A1, Length(Rows) = 1, 'got ' + Length(Rows).ToString);
      FRec.Add(C_A2, (Length(Rows) = 1) and (C4Int(Rows[0], 'start_line') = LONG_LINE));
      FRec.Add(C_A3, (Length(Rows) = 1) and C4Rx(C4Str(Rows[0], 'message'), '1021') and C4Rx(C4Str(Rows[0], 'message'), '1020'));

      Rows:= LintRows(Fx, NewUnit(Fx, 'LtlEdge', L1020), []);
      FRec.Add(C_B, Length(Rows) = 0, 'got ' + Length(Rows).ToString);

      Rows:= LintRows(Fx, NewUnit(Fx, 'LtlComment', '  // ' + StringOfChar('c', COMMENT_FILL)), []);
      FRec.Add(C_C, (Length(Rows) = 1) and (C4Int(Rows[0], 'start_line') = LONG_LINE), 'got ' + Length(Rows).ToString);

      Rows:= LintRows(Fx, Fx.P('LtlLong.pas'), ['--rule', RULE]);
      FRec.Add(C_D, Length(Rows) = 1, 'got ' + Length(Rows).ToString);

      var Cat: TJSONObject:= nil;
      for var O: TJSONObject in C4Objs(Fx.Run(['rules', '--json']).J, 'rules') do
        if C4Str(O, 'id') = RULE then
          Cat:= O;
      FRec.Add(C_E1, Cat <> nil);
      FRec.Add(C_E2, (Cat <> nil) and C4IsTrue(Cat, 'default_enabled'));
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7LintLineTooLongTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7LintLineTooLongTest.TT4e7LintLineTooLongCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7LintLineTooLongCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7LintLineTooLongTest);

end.
