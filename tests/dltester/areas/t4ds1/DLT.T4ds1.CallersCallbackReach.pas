unit DLT.T4ds1.CallersCallbackReach;

/// <summary>Twin of run_find_callers_callback_reach.ps1: find-callers --resolved reports a routine reached as a callback, marked [callback], and still reports nothing for a genuinely dead routine (the control).</summary>
/// <remarks>All 9 checks (1:1). The fixture is tests\dltester\areas\t4ds1\fixtures\callbackreach\uCallbackReach.pas.txt. Every engine call is a spawned engine (TT3.Go) in a scratch folder. Category t4ds1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_find_callers_callback_reach.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1')]
  TDLT4ds1CallersCallbackReachTest = class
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
    procedure T1CallersCallbackReachCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds1.Common;

procedure TDLT4ds1CallersCallbackReachTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1cbreach');
  try
    Fx.Put('src\uCallbackReach.pas', TT4.Fix('callbackreach\uCallbackReach.pas.txt'));
    var Db: string:= Fx.P('cb.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Pred: TDLProcResult:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'A_Predicate', '--resolved', '--db', Db]);
    var Plain: TDLProcResult:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'B_Plain', '--resolved', '--db', Db]);
    var Orphan: TDLProcResult:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'D_Orphan', '--resolved', '--db', Db]);
    FRec.Add('A_Predicate has a resolved-path result', Pred.ExitCode = 0, 'rc=' + IntToStr(Pred.ExitCode));
    FRec.Add('it is marked [callback]', Pred.Both.Contains('[callback]'));
    FRec.Add('it names the enclosing routine', Pred.Both.Contains('C_Driver'));
    FRec.Add('it is NOT reported as a plain call', not TRegEx.IsMatch(Pred.Both, '\[certain\]|\[ambiguous\]'));
    FRec.Add('B_Plain has a resolved caller', Plain.ExitCode = 0, 'rc=' + IntToStr(Plain.ExitCode));
    FRec.Add('B_Plain names C_Driver', Plain.Both.Contains('C_Driver'));
    FRec.Add('B_Plain is NOT marked [callback]', not Plain.Both.Contains('[callback]'), 'out=' + Plain.Both.Trim);
    FRec.Add('D_Orphan reports 0 caller(s)', Orphan.Both.Contains('0 caller(s)'), 'out=' + Orphan.Both.Trim);
    FRec.Add('D_Orphan exits 1', Orphan.ExitCode = 1, 'rc=' + IntToStr(Orphan.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds1CallersCallbackReachTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1CallersCallbackReachTest.T1CallersCallbackReachCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CallersCallbackReachCheck', ['A_Predicate has a resolved-path result', 'it is marked [callback]', 'it names the enclosing routine',
    'it is NOT reported as a plain call', 'B_Plain has a resolved caller', 'B_Plain names C_Driver', 'B_Plain is NOT marked [callback]',
    'D_Orphan reports 0 caller(s)', 'D_Orphan exits 1']);
  TDUnitX.RegisterTestFixture(TDLT4ds1CallersCallbackReachTest);

end.
