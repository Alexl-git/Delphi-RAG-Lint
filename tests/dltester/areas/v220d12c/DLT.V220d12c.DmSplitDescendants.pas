unit DLT.V220d12c.DmSplitDescendants;

/// <summary>`datamodule split --plan` refusal has-descendants (DRagLint.Refactor.DmSplit.DmSplitInputOf / DmSplitPlan,
/// white-box): a module whose class is the ancestor of another class in the index is refused, because a consumer of
/// a descendant instance (DmSub.qryB) is invisible to the plan.</summary>
/// <remarks>Fixture tests\fixtures\v220\DMSPLIT-DESC, indexed once. DmRoot is the base of DmSub: the plan is refused
/// with has-descendants:DmRoot, listing TDmSub (RED before the fix: the plan splits it in two parts). Positive
/// control: DmLone has the same components and consumers, no descendant: it plans in two parts, no refusal. DmSub
/// itself is refused as inherited-module, not as has-descendants. Category v220d12c.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DRagLint.Refactor.DmSplit;

type
  /// <summary>Descendant classes and the split plan.</summary>
  [TestFixture]
  [Category('v220d12c')]
  TDLV220d12cDmSplitDescendantsTest = class
  strict private
    FFx: TT4e7Fx;
    function InputOf(const pModule: string): TDmSplitInput;
  public
    /// <summary>Copies the fixture project and indexes it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the fixture copy.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>DmRoot: Descendants is TDmSub; the plan is refused has-descendants:DmRoot with no part.</summary>
    [Test] procedure ModuleWithDescendantIsRefused;
    /// <summary>Positive control, DmLone: no descendant; two parts, no refusal.</summary>
    [Test] procedure ModuleWithoutDescendantsStillPlans;
    /// <summary>DmSub: no descendants of its own; refused only as inherited-module.</summary>
    [Test] procedure LeafDescendantIsRefusedAsInherited;
  end;

implementation

uses
  System.SysUtils,
  DLT.T2c4.Common,
  DRagLint.Charts.Index,
  DRagLint.Charts.DataModule;

const
  FIXTURE = 'tests\fixtures\v220\DMSPLIT-DESC';
  TH_DEFAULT = 0.5;

procedure TDLV220d12cDmSplitDescendantsTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v220d12c');
  FFx.CopyFixture(FIXTURE);
  var R: TC4Res:= FFx.IndexProj(FFx.P('App.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV220d12cDmSplitDescendantsTest.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV220d12cDmSplitDescendantsTest.InputOf(const pModule: string): TDmSplitInput;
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

{ The refusal codes with their subjects, joined. }
function RefusalCodes(const pPlan: TDmSplitPlan): string;
begin
  Result:= '';
  for var R: TDmSplitRefusal in pPlan.Refusals do
    Result:= Result + (if Result = '' then '' else ',') + R.Code + ':' + R.Subject;
end;

procedure TDLV220d12cDmSplitDescendantsTest.ModuleWithDescendantIsRefused;
begin
  var Input: TDmSplitInput:= InputOf('DmRoot');
  Assert.AreEqual<string>('TDmSub', string.Join(',', Input.Descendants), 'the descendant classes');
  var Plan: TDmSplitPlan:= DmSplitPlan(Input, TH_DEFAULT);
  Assert.AreEqual<string>(DMSPLIT_REFUSE_DESCENDANTS + ':DmRoot', RefusalCodes(Plan), 'has-descendants');
  Assert.IsFalse(Plan.Ok, 'plan refused');
  Assert.AreEqual<Integer>(0, Length(Plan.Parts), 'no part');
  Assert.IsTrue(Plan.Refusals[0].Detail.Contains('TDmSub'), 'the message names the descendant: ' + Plan.ToText);
end;

procedure TDLV220d12cDmSplitDescendantsTest.ModuleWithoutDescendantsStillPlans;
begin
  var Input: TDmSplitInput:= InputOf('DmLone');
  Assert.AreEqual<Integer>(0, Length(Input.Descendants), 'no descendant');
  var Plan: TDmSplitPlan:= DmSplitPlan(Input, TH_DEFAULT);
  Assert.AreEqual<string>('', RefusalCodes(Plan), 'no refusal: ' + Plan.ToText);
  Assert.IsTrue(Plan.Ok, 'plan ok');
  Assert.AreEqual<Integer>(2, Length(Plan.Parts), 'qryA and qryB have different consumers');
end;

procedure TDLV220d12cDmSplitDescendantsTest.LeafDescendantIsRefusedAsInherited;
begin
  var Plan: TDmSplitPlan:= DmSplitPlan(InputOf('DmSub'), TH_DEFAULT);
  Assert.AreEqual<string>(DMSPLIT_REFUSE_INHERITED + ':DmSub', RefusalCodes(Plan), 'inherited only');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220d12cDmSplitDescendantsTest);

end.
