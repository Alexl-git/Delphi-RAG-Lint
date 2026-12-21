unit DLT.V220d12b.DmSplitForeign;

/// <summary>`datamodule split --plan` input adapter (DRagLint.Refactor.DmSplit.DmSplitInputOf, white-box): a ref in
/// the module's unit whose name equals a component but which resolves to a field of ANOTHER class
/// (FrmOther.qryB) does not touch the module's component.</summary>
/// <remarks>Fixture tests\fixtures\v220\DMSPLIT-FOREIGN, indexed once. DmForeign.PokeOther names qryA and
/// FrmOther.qryB: one part, the plan is Ok (RED before the fix: cross-part-code). Positive control: DmOwn.PokeOther
/// names qryA and DmOwn.qryB (the module's own global): still cross-part-code. Found on a real module where
/// frmITrack.btnFinalSublot counted as the module's btnFinalSublot. Category v220d12b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DRagLint.Refactor.DmSplit;

type
  /// <summary>Foreign-receiver refs and the split plan.</summary>
  [TestFixture]
  [Category('v220d12b')]
  TDLV220d12bDmSplitForeignTest = class
  strict private
    FFx: TT4e7Fx;
    function InputOf(const pModule: string): TDmSplitInput;
  public
    /// <summary>Copies the fixture project and indexes it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the fixture copy.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>DmForeign: PokeOther touches qryA only (FrmOther.qryB is the form's); the plan has two parts, no
    /// refusal, and PokeOther moves with qryA.</summary>
    [Test] procedure ForeignReceiverIsNotATouch;
    /// <summary>Positive control, DmOwn: DmOwn.qryB is the module's own qryB; PokeOther is cross-part-code.</summary>
    [Test] procedure OwnGlobalReceiverStillTouches;
  end;

implementation

uses
  System.SysUtils,
  DLT.T2c4.Common,
  DRagLint.Charts.Index,
  DRagLint.Charts.DataModule;

const
  FIXTURE = 'tests\fixtures\v220\DMSPLIT-FOREIGN';
  TH_DEFAULT = 0.5;
  ROUTINE = 'PokeOther';

procedure TDLV220d12bDmSplitForeignTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v220d12b');
  FFx.CopyFixture(FIXTURE);
  var R: TC4Res:= FFx.IndexProj(FFx.P('App.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV220d12bDmSplitForeignTest.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV220d12bDmSplitForeignTest.InputOf(const pModule: string): TDmSplitInput;
begin
  var Index: TChartsIndex:= TChartsIndex.Create(FFx.Db);
  try
    var Model: TDataModuleModel:= TDataModuleModel.Create(Index);
    try
      var Report: TDataModuleReport:= Model.Find(pModule);
      Assert.IsNotNull(Report, 'the model finds ' + pModule);
      try
        Result:= DmSplitInputOf(Index, Report);
      finally
        Report.Free;
      end;
    finally
      Model.Free;
    end;
  finally
    Index.Free;
  end;
end;

{ The Touches of the named routine, joined. }
function TouchesOf(const pInput: TDmSplitInput; const pRoutine: string): string;
begin
  Result:= '<no routine>';
  for var R: TDmSplitRoutine in pInput.Routines do
    if SameText(R.Name, pRoutine) then Exit(string.Join(',', R.Touches));
end;

procedure TDLV220d12bDmSplitForeignTest.ForeignReceiverIsNotATouch;
begin
  var Input: TDmSplitInput:= InputOf('DmForeign');
  Assert.AreEqual<string>('qryA', TouchesOf(Input, ROUTINE), 'FrmOther.qryB is not DmForeign.qryB');
  var Plan: TDmSplitPlan:= DmSplitPlan(Input, TH_DEFAULT);
  Assert.AreEqual<Integer>(0, Length(Plan.Refusals), 'no refusal: ' + Plan.ToText);
  Assert.IsTrue(Plan.Ok, 'plan ok');
  Assert.AreEqual<Integer>(2, Length(Plan.Parts), 'two parts');
  var Home: Integer:= Plan.PartOf('qryA');
  Assert.IsTrue(Home > 0, 'qryA is in a part');
  Assert.AreEqual<string>(ROUTINE, string.Join(',', Plan.Parts[Home - 1].Routines), 'PokeOther moves with qryA');
end;

procedure TDLV220d12bDmSplitForeignTest.OwnGlobalReceiverStillTouches;
begin
  var Input: TDmSplitInput:= InputOf('DmOwn');
  Assert.AreEqual<string>('qryA,qryB', TouchesOf(Input, ROUTINE), 'DmOwn.qryB is the module''s qryB');
  var Plan: TDmSplitPlan:= DmSplitPlan(Input, TH_DEFAULT);
  Assert.AreEqual<Integer>(1, Length(Plan.Refusals), 'one refusal: ' + Plan.ToText);
  Assert.AreEqual<string>(DMSPLIT_REFUSE_CROSS_PART_CODE, Plan.Refusals[0].Code, 'code');
  Assert.AreEqual<string>(ROUTINE, Plan.Refusals[0].Subject, 'subject');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220d12bDmSplitForeignTest);

end.
