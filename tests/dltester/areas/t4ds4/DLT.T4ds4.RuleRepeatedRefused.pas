unit DLT.T4ds4.RuleRepeatedRefused;

/// <summary>Twin of run_rule_repeated_refused.ps1: a second, different --rule is a usage error (exit 2, both ids named, nothing linted); one --rule reports its finding (positive control); the same id twice still runs.</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (ids = the runner's Check ids B1, A1..A3, C1). Every engine call is a spawned engine; output is stdout + stderr (2&gt;&amp;1). Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rule_repeated_refused.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4RuleRepeatedRefusedTest = class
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
    procedure T1RuleCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..4] of string = (
    'B1 unused-local reported',
    'A1 exit 2',
    'A2 names both ids',
    'A3 does not lint (no finding line)',
    'C1 not refused, finding reported');
  UNIT_TEXT = 'unit URep;'#10#10'interface'#10#10'procedure Help;'#10#10'implementation'#10#10'procedure Help;'#10'var'#10'  Idle: Integer;'#10'begin'#10'end;'#10#10'end.'#10;
  FINDING = 'URep\.pas:\d+:\d+\s+\[\w+\]\s+unused-local';

procedure TDLT4ds4RuleRepeatedRefusedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4repeated');
  try
    TT4s4.Put(Fx.P('URep.pas'), UNIT_TEXT);
    var B: TDLProcResult:= TT3.Go(Fx, ['lint', Fx.P('URep.pas'), '--rule', 'unused-local']);
    FRec.Add(IDS[0], TT4s4.Rx(B.Both, FINDING), 'exit=' + IntToStr(B.ExitCode));
    var A: TDLProcResult:= TT3.Go(Fx, ['lint', Fx.P('URep.pas'), '--rule', 'unused-local', '--rule', 'empty-except']);
    FRec.Add(IDS[1], A.ExitCode = 2, 'exit=' + IntToStr(A.ExitCode));
    FRec.Add(IDS[2], TT4s4.Rx(A.Both, 'unused-local') and TT4s4.Rx(A.Both, 'empty-except') and TT4s4.Rx(A.Both, '--rule'), '');
    FRec.Add(IDS[3], not TT4s4.Rx(A.Both, 'URep\.pas:\d+:\d+'), 'RED = the first --rule was silently dropped');
    var C: TDLProcResult:= TT3.Go(Fx, ['lint', Fx.P('URep.pas'), '--rule', 'unused-local', '--rule', 'unused-local']);
    FRec.Add(IDS[4], (C.ExitCode <> 2) and TT4s4.Rx(C.Both, FINDING), 'exit=' + IntToStr(C.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4RuleRepeatedRefusedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4RuleRepeatedRefusedTest.T1RuleCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RuleCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4RuleRepeatedRefusedTest);

end.
