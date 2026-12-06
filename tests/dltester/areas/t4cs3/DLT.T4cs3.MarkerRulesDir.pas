unit DLT.T4cs3.MarkerRulesDir;

/// <summary>Twin of run_marker_rules_dir.ps1: review-marker-malformed must read the rule ids from the --rules-dir catalogue when the linter runs with --rules-dir: a dl:ok naming a rule that only that catalogue holds (sql-injection-concat) is NOT malformed on an engine copy without a rules folder. Controls: C1 the rule fires with --rules-dir (marker absent), C2 a bogus id is still malformed, C3 without --rules-dir the copy knows no rule (the setup is a real test).</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner Check names). Private engine copy = the top-level FILES of the lane engine folder (no rules sub folder); the rules come from the lane engine rules folder via --rules-dir. Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_marker_rules_dir.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3MarkerRulesDirTest = class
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
    procedure T1MarkerRulesDirCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4cs3.Common;

const
  ID_C1 = 'C1 control: the rule fires with --rules-dir (marker absent)';
  ID_M1 = 'M1 a dl:ok for a --rules-dir rule is not malformed';
  ID_C2 = 'C2 control: a bogus id is still malformed';
  ID_C3 = 'C3 control: without --rules-dir the copy knows no rule (setup is real)';
  MALFORMED = 'review-marker-malformed';
  MARK_TAIL = ' // dl:ok x -- reviewed';

/// <summary>The fixture body of the runner with {0} as the marker rule id.</summary>
function Body(const pUnit, pRuleId: string): string;
begin
  Result:= 'unit ' + pUnit + ';'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'uses FireDAC.Comp.Client;'#13#10#13#10 +
    'procedure P(Q: TFDQuery; const N: string);'#13#10'begin'#13#10'  Q.SQL.Text:= ''select * from t where a = '' + N; // dl:ok ' + pRuleId + ' -- reviewed'#13#10'end;'#13#10#13#10'end.'#13#10;
end;

/// <summary>Number of output lines matching a pattern.</summary>
function Count(const pOut, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pOut, pPattern, [roIgnoreCase]).Count;
end;


procedure TDLT4cs3MarkerRulesDirTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3rulesdir');
  try
    var Src: string:= ExtractFileDir(TT4cs3.EngineExePath);
    var Rules: string:= Src + '\rules';
    var EngDir: string:= Fx.P('eng');
    TDirectory.CreateDirectory(EngDir);
    for var F: string in TDirectory.GetFiles(Src) do
      TFile.Copy(F, EngDir + '\' + ExtractFileName(F), True);
    var Eng: string:= EngDir + '\drag-lint.exe';
    var Good: string:= Fx.P('u1.pas');
    var Bogus: string:= Fx.P('u2.pas');
    var NoMark: string:= Fx.P('u4.pas');
    TFile.WriteAllText(Good, Body('U1', 'sql-injection-concat'), TEncoding.ASCII);
    TFile.WriteAllText(Bogus, Body('U2', 'bogus-rule-x'), TEncoding.ASCII);
    TFile.WriteAllText(NoMark, Body('U4', 'x').Replace(MARK_TAIL, ''), TEncoding.ASCII);
    var A: string:= TT4cs3.EngAt(Fx, Eng, ['lint', Good, '--rules-dir', Rules, '--enable', MALFORMED]).Both;
    var N: string:= TT4cs3.EngAt(Fx, Eng, ['lint', NoMark, '--rules-dir', Rules, '--enable', MALFORMED]).Both;
    FRec.Add(ID_C1, Count(N, '\[warning\] sql-injection-concat') = 1, N);
    FRec.Add(ID_M1, Count(A, MALFORMED) = 0, A);
    var B: string:= TT4cs3.EngAt(Fx, Eng, ['lint', Bogus, '--rules-dir', Rules, '--enable', MALFORMED]).Both;
    FRec.Add(ID_C2, Count(B, MALFORMED) = 1, B);
    var C: string:= TT4cs3.EngAt(Fx, Eng, ['lint', Good, '--enable', MALFORMED]).Both;
    FRec.Add(ID_C3, Count(C, MALFORMED) = 1, C);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3MarkerRulesDirTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3MarkerRulesDirTest.T1MarkerRulesDirCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MarkerRulesDirCheck', [
    ID_C1,
    ID_M1,
    ID_C2,
    ID_C3]);
  TDUnitX.RegisterTestFixture(TDLT4cs3MarkerRulesDirTest);

end.