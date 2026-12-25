unit DLT.V240rawbytesav24.RuleByRule;

/// <summary>A lint rule that raises costs only its own findings (2.7): before, the whole group of rules lost its findings for that unit.</summary>
/// <remarks>3 tests of TV151Dispatch.RuleByRule, in process. Category v240rawbytesav24.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces;

type
  /// <summary>One raising rule among three.</summary>
  [TestFixture]
  [Category('v240rawbytesav24')]
  TDLTV240RuleByRuleTest = class
  strict private
    FFailed: string;
    function RunRules(const pRaising: string): string;
  public
    /// <summary>The rules before and after the raising one keep their findings; only it is named, with its exception.</summary>
    [Test] procedure RaisingRuleCostsOnlyItsOwn;
    /// <summary>Control: when no rule raises, all findings are there and none is named.</summary>
    [Test] procedure WithoutAFaultAllRun;
    /// <summary>A group that answers for every rule at once gives each finding once.</summary>
    [Test] procedure FindingsOfOtherRulesAreLeftOut;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.V151.Dispatch;

const
  RULES: TArray<string> = ['rule-a', 'rule-b', 'rule-c'];

function TDLTV240RuleByRuleTest.RunRules(const pRaising: string): string;
begin
  FFailed:= '';
  Result:= '';
  for var Finding in TV151Dispatch.RuleByRule(RULES,
    function(pId: string): TArray<TLintFinding>
    begin
      if pId = pRaising then raise EArgumentException.Create('planted');
      SetLength(Result, Length(RULES)); { a group that does not ask which rule is wanted }
      for var I:= 0 to High(RULES) do
      begin
        Result[I]:= Default(TLintFinding);
        Result[I].RuleId:= RULES[I];
      end;
    end,
    procedure(pId: string; pFault: Exception)
    begin
      FFailed:= FFailed + pId + '=' + pFault.ClassName + ';';
    end) do
    Result:= Result + Finding.RuleId + ';';
end;

procedure TDLTV240RuleByRuleTest.RaisingRuleCostsOnlyItsOwn;
begin
  Assert.AreEqual('rule-a;rule-c;', RunRules('rule-b'));
  Assert.AreEqual('rule-b=EArgumentException;', FFailed);
end;

procedure TDLTV240RuleByRuleTest.WithoutAFaultAllRun;
begin
  Assert.AreEqual('rule-a;rule-b;rule-c;', RunRules(''));
  Assert.AreEqual('', FFailed);
end;

procedure TDLTV240RuleByRuleTest.FindingsOfOtherRulesAreLeftOut;
begin
  Assert.AreEqual('rule-b;rule-c;', RunRules('rule-a'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV240RuleByRuleTest);

end.
