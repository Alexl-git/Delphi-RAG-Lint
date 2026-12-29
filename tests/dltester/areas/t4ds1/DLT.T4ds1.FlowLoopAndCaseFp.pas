unit DLT.T4ds1.FlowLoopAndCaseFp;

/// <summary>Twin of run_flow_loop_and_case_fp.ps1: flow false positives stay gone (loop counter / bound not write-only, a commented empty case branch not reported, definite assignment through a literal-bound loop) and the true positives survive (a genuinely write-only local, an uncommented empty case branch, a non-literal loop bound).</summary>
/// <remarks>All 8 checks (1:1). Two fixtures flow_loop_and_case_fp.1.txt / .2.txt; `lint <file>` stdout only (the runner discards stderr). Every engine call is a spawned engine (TT3.Go) in a scratch folder. Category t4ds1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_flow_loop_and_case_fp.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1')]
  TDLT4ds1FlowLoopAndCaseFpTest = class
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
    procedure T1FlowLoopAndCaseFpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4ds1.Common;

procedure TDLT4ds1FlowLoopAndCaseFpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1flowfp');
  try
    Fx.Put('flowfp.pas', TT4.Fix('flow\flow_loop_and_case_fp.1.txt'));
    var Out1: string:= TT3.Go(Fx, ['lint', Fx.P('flowfp.pas'), '--enable', 'empty-case-branch']).StdOut;
    FRec.Add('loop COUNTER is not write-only (the loop reads it every test)', not ContainsText(Out1, 'write-only-local: Local "counter"'));
    FRec.Add('loop BOUND is not write-only (the loop reads it)', not ContainsText(Out1, 'write-only-local: Local "bound"'));
    FRec.Add('a commented empty case branch is not reported', not TRegEx.IsMatch(Out1, '(?m)^.*:24:.*empty-case-branch'));
    FRec.Add('a genuinely write-only local is still reported', ContainsText(Out1, 'write-only-local: Local "deadone"'), 'else the fix just disabled the rule');
    FRec.Add('an UNcommented empty case branch is still reported', Out1.Contains('empty-case-branch'), 'else the fix just disabled the rule');
    Fx.Put('flowfp2.pas', TT4.Fix('flow\flow_loop_and_case_fp.2.txt'));
    var Out2: string:= TT3.Go(Fx, ['lint', Fx.P('flowfp2.pas'), '--rule', 'used-before-assignment']).StdOut;
    FRec.Add('indexed store in a literal-bound loop counts as assigned', not ContainsText(Out2, 'Local "arr"'));
    FRec.Add('plain store in a literal-bound loop counts as assigned', not ContainsText(Out2, 'Local "plain"'));
    FRec.Add('a NON-literal bound still warns (loop really can run zero times)', ContainsText(Out2, 'Local "maybe"'), 'else the fix over-reached and suppressed a real case');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds1FlowLoopAndCaseFpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1FlowLoopAndCaseFpTest.T1FlowLoopAndCaseFpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FlowLoopAndCaseFpCheck', ['loop COUNTER is not write-only (the loop reads it every test)', 'loop BOUND is not write-only (the loop reads it)',
    'a commented empty case branch is not reported', 'a genuinely write-only local is still reported', 'an UNcommented empty case branch is still reported',
    'indexed store in a literal-bound loop counts as assigned', 'plain store in a literal-bound loop counts as assigned',
    'a NON-literal bound still warns (loop really can run zero times)']);
  TDUnitX.RegisterTestFixture(TDLT4ds1FlowLoopAndCaseFpTest);

end.
