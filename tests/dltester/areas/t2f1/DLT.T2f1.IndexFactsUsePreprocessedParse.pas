unit DLT.T2f1.IndexFactsUsePreprocessedParse;

/// <summary>During `index`, symbol_facts is computed from the SAME preprocessed parse the symbols come from: a routine whose
/// inactive first IFDEF branch holds three `if`s gets cyclomatic 1 (the taken branch), not 4.</summary>
/// <remarks>Twin of tests\autotest\run_index_facts_use_preprocessed_parse.ps1 (3 checks -> 3 tests, same expectations). The runner
/// reads the DB through python; the twin reads it with the engine's `sql` verb. Category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_facts_use_preprocessed_parse.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexFactsUsePreprocessedParseTest = class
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
    procedure F1FactsPpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T2f1.Common;

procedure TDLT2f1IndexFactsUsePreprocessedParseTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1factspp');
  try
    Fx.Put('src\uPP.pas', 'unit uPP;'#10'interface'#10'procedure Branchy(A, B, C: Boolean; var X: Integer);'#10'implementation'#10 +
      'procedure Branchy(A, B, C: Boolean; var X: Integer);'#10'begin'#10'{$IFDEF DRAGLINT_NEVER_DEFINED}'#10 +
      '  if A then X := 1;'#10'  if B then X := 2;'#10'  if C then X := 3;'#10'{$ELSE}'#10'  X := 0;'#10'{$ENDIF}'#10'end;'#10'end.'#10);
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Fx.P('pp.sqlite'), '--quiet']);
    FRec.Add('pre1', R.Code = 0, 'exit=' + IntToStr(R.Code));
    var Cyc: TArray<string>:= TT2f.Col0(Fx, Fx.P('pp.sqlite'),
      'select f.cyclomatic from symbol_facts f join symbols s on s.id = f.symbol_id ' +
      'where s.qualified_name = ''uPP.Branchy'' and ifnull(f.body_loc, 0) > 0');
    var Val: string:= (if Length(Cyc) > 0 then Cyc[0] else '');
    FRec.Add('pre2', Val <> '', 'cyclomatic=''' + Val + '''');
    FRec.Add('ASSERT', Val = '1', 'cyclomatic=' + Val + ' (the taken branch gives 1, the inactive first one 4)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexFactsUsePreprocessedParseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexFactsUsePreprocessedParseTest.F1FactsPpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1FactsPpCheck', ['pre1', 'pre2', 'ASSERT']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexFactsUsePreprocessedParseTest);

end.
