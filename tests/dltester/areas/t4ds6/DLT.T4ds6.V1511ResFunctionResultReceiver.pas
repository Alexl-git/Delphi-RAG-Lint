unit DLT.T4ds6.V1511ResFunctionResultReceiver;

/// <summary>Twin of run_v1511_RES_function_result_receiver.ps1: a member called on the result of a LIBRARY function binds refs.external_target whether the function is named with parens, without, or held in an inferred inline var; a parameter named like the function shadows it; with no library store nothing binds.</summary>
/// <remarks>All 8 checks (1:1; the runner's c2-c6 loop is five tests). Fixture tests\autotest\fixtures\v1511-RES (library index, project index with --library-db, no-library control index) built in a scratch folder. Spawned engine. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_RES_function_result_receiver.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V1511ResFunctionResultReceiverTest = class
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
    procedure T1V1511ResFunctionResultReceiverCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T4ds6.Common;

procedure TDLT4ds6V1511ResFunctionResultReceiverTest.SetupFixture;
const
  CWant = 'ResLib.TResStore.OpenKey';
  CUnit = 'uResUse.pas';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6resreceiver');
  try
    var Db: TT46Res:= TT46.BuildRes(Fx);
    var Refs: TTwinRows:= TT46.ResRefs(Fx, Db.Proj);
    var Bare: TTwinRows:= TT46.ResRefs(Fx, Db.NoLib);
    var Ctl: Integer:= TT46.ResOne(Refs, CUnit, 'OpenParam', 'call', 'OpenKey');
    FRec.Add('c1 control: AReg.OpenKey -> ResLib.TResStore.OpenKey', TT46.Tgt(Refs, Ctl, CWant), 'row ' + IntToStr(Ctl));
    var Sites: TArray<string>:= ['OpenInline', 'OpenInlineCall', 'OpenParens', 'OpenBare', 'OpenChain'];
    for var I: Integer:= 0 to High(Sites) do
    begin
      var R: Integer:= TT46.ResOne(Refs, CUnit, Sites[I], 'call', 'OpenKey');
      FRec.Add(Format('c%d %s: receiver -> ResLib.TResStore.OpenKey', [I + 2, Sites[I]]), TT46.Tgt(Refs, R, CWant), Format('row %d target ''%s''', [R, Refs.Cell(R, 'target')]));
    end;
    var Sh: TArray<Integer>:= TT46.ResSel(Refs, CUnit, 'OpenShadow', '*', '*', 'ResReg');
    var ShLib: Integer:= 0;
    for var R: Integer in Sh do
      if Refs.Cell(R, 'target').StartsWith('ResLib.', True) then
        Inc(ShLib);
    FRec.Add('c7 a parameter named ResReg is not typed through the library function', (Length(Sh) >= 1) and (ShLib = 0), Format('%d ref(s), %d library targets', [Length(Sh), ShLib]));
    var Leak: Integer:= 0;
    for var R: Integer in TT46.ResSel(Bare, CUnit, '*', '*', '*') do
      if Bare.Cell(R, 'target') <> '' then
        Inc(Leak);
    FRec.Add('c8 no library store: no external_target at all', Leak = 0, 'got ' + IntToStr(Leak));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6V1511ResFunctionResultReceiverTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V1511ResFunctionResultReceiverTest.T1V1511ResFunctionResultReceiverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V1511ResFunctionResultReceiverCheck', ['c1 control: AReg.OpenKey -> ResLib.TResStore.OpenKey',
    'c2 OpenInline: receiver -> ResLib.TResStore.OpenKey',
    'c3 OpenInlineCall: receiver -> ResLib.TResStore.OpenKey',
    'c4 OpenParens: receiver -> ResLib.TResStore.OpenKey',
    'c5 OpenBare: receiver -> ResLib.TResStore.OpenKey',
    'c6 OpenChain: receiver -> ResLib.TResStore.OpenKey',
    'c7 a parameter named ResReg is not typed through the library function',
    'c8 no library store: no external_target at all']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V1511ResFunctionResultReceiverTest);

end.
