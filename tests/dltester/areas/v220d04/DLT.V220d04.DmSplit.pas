unit DLT.V220d04.DmSplit;

/// <summary>`datamodule split --plan` engine (DRagLint.Refactor.DmSplit, white-box): the fixture project
/// tests\fixtures\v220\DMSPLIT indexed once, each module read through the DATAMOD-2 model, partitioned, and compared
/// with the golden plans in tests\fixtures\v220\DMSPLIT-golden plus structured checks.</summary>
/// <remarks>DmFat: a master / detail pair with a lookup (one atom), two order atoms sharing a consumer, a connection,
/// a transaction, an update object two atoms name, a log dataset only the module's code uses. DmShared: one handler
/// for two parts. DmCross: one routine naming two parts. DmChild: an inherited module. FrmCust: a form. Every refusal
/// has a positive control (the same input without the cause plans cleanly). Category v220d04.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DRagLint.Refactor.DmSplit;

type
  /// <summary>Partition and refusals of the split plan engine.</summary>
  [TestFixture]
  [Category('v220d04')]
  TDLV220d04DmSplitTest = class
  strict private
    FFx: TT4e7Fx;
    function InputOf(const pModule: string): TDmSplitInput;
    function PlanOf(const pModule: string; pThreshold: Double): TDmSplitPlan;
    procedure CheckGolden(const pPlan: TDmSplitPlan; const pName: string);
  public
    /// <summary>Copies the fixture project and indexes it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Jaccard of two sets: case-insensitive, duplicates ignored, empty sets 0.</summary>
    [Test] procedure JaccardOfSets;
    /// <summary>DmFat at 0.5: exactly 2 parts + core, each with the named components, handlers and routines.</summary>
    [Test] procedure FatSplitsInTwoPartsAndCore;
    /// <summary>The master / detail pair and its lookup stay in one part at every threshold; control: without the
    /// internal links the detail goes with the order part.</summary>
    [Test] procedure MasterDetailNeverSplits;
    /// <summary>Threshold 0.9 gives 3 parts (the order atoms no longer merge) and the handler that now reaches
    /// another part is refused.</summary>
    [Test] procedure HighThresholdGivesMoreParts;
    /// <summary>Threshold 0.0 merges everything: single-part; control: 0.5 has no refusal.</summary>
    [Test] procedure ZeroThresholdIsSinglePart;
    /// <summary>DmShared: shared-handler naming SharedAfterOpen; control: one event cleared plans cleanly.</summary>
    [Test] procedure SharedHandlerIsRefused;
    /// <summary>DmCross: cross-part-code naming RefreshBoth and its line; control: the routine naming one part plans
    /// cleanly.</summary>
    [Test] procedure CrossPartCodeIsRefused;
    /// <summary>DmChild: inherited-module; control: the same components as a base module plan cleanly.</summary>
    [Test] procedure InheritedModuleIsRefused;
    /// <summary>FrmCust: not-a-datamodule; control: DmFat is one.</summary>
    [Test] procedure FormIsNotADataModule;
    /// <summary>Two runs give the same bytes; the reversed component and routine order gives the same bytes.</summary>
    [Test] procedure PlanIsDeterministic;
    /// <summary>DmCalls: no unit names its datasets, the forms call FindP / FindQ through it -- the callers make the
    /// signatures (2 parts, each routine with its dataset); control: without the callers nothing is used outside the
    /// module (single-part).</summary>
    [Test] procedure RoutineCallersMakeTheSignature;
    /// <summary>Opt-in (DLTESTER_V220D04_DBS = ';'-separated COPIES of real project indexes): every data module of
    /// each index is planned at 0.5; every component lands exactly once (core or one part), no internal link crosses
    /// two parts, two runs and the reversed input give the same bytes. The plans and a summary go to
    /// DLTESTER_V220D04_OUT (default: the scratch folder). SKIP when the variable is unset.</summary>
    [Test] procedure RealIndexesKeepTheInvariants;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T2c4.Common,
  DRagLint.Charts.Index,
  System.Math,
  System.Diagnostics,
  System.Generics.Collections,
  DRagLint.Charts.DataModule;

const
  FIXTURE = 'tests\fixtures\v220\DMSPLIT';
  GOLDEN = 'tests\fixtures\v220\DMSPLIT-golden';
  TH_DEFAULT = 0.5;
  TH_HIGH = 0.9;
  TH_ZERO = 0.0;

procedure TDLV220d04DmSplitTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v220d04');
  FFx.CopyFixture(FIXTURE);
  var R: TC4Res:= FFx.IndexProj(FFx.P('App.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV220d04DmSplitTest.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV220d04DmSplitTest.InputOf(const pModule: string): TDmSplitInput;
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

function TDLV220d04DmSplitTest.PlanOf(const pModule: string; pThreshold: Double): TDmSplitPlan;
begin
  Result:= DmSplitPlan(InputOf(pModule), pThreshold);
end;

{ The plan's text equals the golden file; a missing or different golden fails with the actual text beside it. }
procedure TDLV220d04DmSplitTest.CheckGolden(const pPlan: TDmSplitPlan; const pName: string);
begin
  var Actual: string:= pPlan.ToText;
  var Path: string:= TPath.Combine(TDLPaths.Repo(GOLDEN), pName + '.txt');
  var Want: string:= '';
  if TFile.Exists(Path) then Want:= TFile.ReadAllText(Path, TEncoding.ASCII).Replace(#13#10, #10);
  if Want <> Actual then TFile.WriteAllText(FFx.P(pName + '.actual.txt'), Actual, TEncoding.ASCII);
  Assert.AreEqual<string>(Want, Actual, 'golden ' + pName + ' (actual text: ' + FFx.P(pName + '.actual.txt') + ')');
end;

{ pInput with its components and routines in reverse order. }
function Reversed(const pInput: TDmSplitInput): TDmSplitInput;
begin
  Result:= pInput;
  Result.Components:= nil;
  for var I: Integer:= High(pInput.Components) downto 0 do
    Result.Components:= Result.Components + [pInput.Components[I]];
  Result.Routines:= nil;
  for var I: Integer:= High(pInput.Routines) downto 0 do
    Result.Routines:= Result.Routines + [pInput.Routines[I]];
end;

function Joined(const pList: TArray<string>): string;
begin
  Result:= string.Join(',', pList);
end;

function RefusalCodes(const pPlan: TDmSplitPlan): string;
begin
  Result:= '';
  for var R: TDmSplitRefusal in pPlan.Refusals do
    Result:= Result + (if Result = '' then '' else ',') + R.Code + ':' + R.Subject;
end;

procedure TDLV220d04DmSplitTest.JaccardOfSets;
begin
  Assert.AreEqual(1 / 3, DmSplitJaccard(['A', 'B'], ['b', 'C']), 1E-9, '{A,B} vs {B,C}');
  Assert.AreEqual(1.0, DmSplitJaccard(['A', 'a', 'B'], ['B', 'A']), 1E-9, 'duplicates and case');
  Assert.AreEqual(0.0, DmSplitJaccard([], []), 1E-9, 'empty');
  Assert.AreEqual(0.0, DmSplitJaccard(['A'], ['B']), 1E-9, 'disjoint');
end;

procedure TDLV220d04DmSplitTest.FatSplitsInTwoPartsAndCore;
begin
  var Plan: TDmSplitPlan:= PlanOf('DmFat', TH_DEFAULT);
  Assert.AreEqual<string>('', RefusalCodes(Plan), 'no refusal');
  Assert.IsTrue(Plan.Ok, 'Ok');
  Assert.AreEqual(2, Integer(Length(Plan.Parts)), 'parts');
  Assert.AreEqual<string>('conMain,qryLog,trnMain,updShared', Joined(Plan.Core), 'core');
  Assert.AreEqual<string>('LogIt', Joined(Plan.CoreCode), 'core code');
  Assert.AreEqual<string>('DmFatPart1', Plan.Parts[0].Name, 'part 1 name');
  Assert.AreEqual<string>('dsCust,qryCountry,qryCust,qryCustCOUNTRY,qryCustNAME,qryCustOrders', Joined(Plan.Parts[0].Components),
    'part 1 components');
  Assert.AreEqual<string>('UFRMCUST,UFRMREPORT', Joined(Plan.Parts[0].Consumers), 'part 1 consumers');
  Assert.AreEqual<string>('qryCustBeforePost', Joined(Plan.Parts[0].Handlers), 'part 1 handlers');
  Assert.AreEqual<string>('OpenCustomer', Joined(Plan.Parts[0].Routines), 'part 1 routines');
  Assert.AreEqual<string>('dsOrder,qryOrder,qryOrderItems', Joined(Plan.Parts[1].Components), 'part 2 components');
  Assert.AreEqual<string>('UFRMORDER,UFRMREPORT', Joined(Plan.Parts[1].Consumers), 'part 2 consumers');
  Assert.AreEqual<string>('qryOrderAfterOpen', Joined(Plan.Parts[1].Handlers), 'part 2 handlers');
  Assert.AreEqual<string>('', Joined(Plan.Parts[1].Routines), 'part 2 routines');
  CheckGolden(Plan, 'DmFat-0.50');
end;

procedure TDLV220d04DmSplitTest.MasterDetailNeverSplits;
begin
  for var Th: Double in [TH_DEFAULT, TH_HIGH] do
  begin
    var Plan: TDmSplitPlan:= PlanOf('DmFat', Th);
    var Master: Integer:= Plan.PartOf('qryCust');
    Assert.IsTrue(Master > 0, 'qryCust moves');
    for var Name: string in ['dsCust', 'qryCustOrders', 'qryCountry', 'qryCustNAME', 'qryCustCOUNTRY'] do
      Assert.AreEqual(Master, Plan.PartOf(Name), Name + ' with its master at ' + FloatToStr(Th, TFormatSettings.Invariant));
  end;
  { control: the same module without its internal links -- the detail's own consumer (UFRMREPORT) pulls it away }
  var Input: TDmSplitInput:= InputOf('DmFat');
  for var I: Integer:= 0 to High(Input.Components) do
    Input.Components[I].Links:= nil;
  var Loose: TDmSplitPlan:= DmSplitPlan(Input, TH_DEFAULT);
  Assert.IsTrue(Loose.PartOf('qryCustOrders') > 0, 'control: the detail still moves');
  Assert.AreNotEqual(Loose.PartOf('qryCust'), Loose.PartOf('qryCustOrders'), 'control: without links the pair splits');
end;

procedure TDLV220d04DmSplitTest.HighThresholdGivesMoreParts;
begin
  var Plan: TDmSplitPlan:= PlanOf('DmFat', TH_HIGH);
  Assert.AreEqual(3, Integer(Length(Plan.Parts)), 'parts at 0.9');
  Assert.AreEqual<string>('dsOrder,qryOrder', Joined(Plan.Parts[1].Components), 'part 2 at 0.9');
  Assert.AreEqual<string>('qryOrderItems', Joined(Plan.Parts[2].Components), 'part 3 at 0.9');
  Assert.AreEqual<string>(DMSPLIT_REFUSE_CROSS_PART_CODE + ':qryOrderAfterOpen', RefusalCodes(Plan),
    'the handler of part 2 names part 3');
  Assert.IsFalse(Plan.Ok, 'refused');
  CheckGolden(Plan, 'DmFat-0.90');
end;

procedure TDLV220d04DmSplitTest.ZeroThresholdIsSinglePart;
begin
  var Plan: TDmSplitPlan:= PlanOf('DmFat', TH_ZERO);
  Assert.AreEqual<string>(DMSPLIT_REFUSE_SINGLE_PART + ':DmFat', RefusalCodes(Plan), 'single-part');
  Assert.AreEqual(1, Integer(Length(Plan.Parts)), 'one part');
  Assert.IsFalse(Plan.Ok, 'refused');
  CheckGolden(Plan, 'DmFat-0.00');
  Assert.AreEqual<string>('', RefusalCodes(PlanOf('DmFat', TH_DEFAULT)), 'control: 0.5 is not refused');
end;

procedure TDLV220d04DmSplitTest.SharedHandlerIsRefused;
begin
  var Plan: TDmSplitPlan:= PlanOf('DmShared', TH_DEFAULT);
  Assert.AreEqual<string>(DMSPLIT_REFUSE_SHARED_HANDLER + ':SharedAfterOpen', RefusalCodes(Plan), 'shared-handler');
  Assert.AreEqual(2, Integer(Length(Plan.Parts)), 'still two parts listed');
  CheckGolden(Plan, 'DmShared-0.50');
  var Input: TDmSplitInput:= InputOf('DmShared');
  for var I: Integer:= 0 to High(Input.Components) do
    if SameText(Input.Components[I].Name, 'qryB') then Input.Components[I].Handlers:= nil;
  var Control: TDmSplitPlan:= DmSplitPlan(Input, TH_DEFAULT);
  Assert.AreEqual<string>('', RefusalCodes(Control), 'control: one event cleared');
  Assert.IsTrue(Control.Ok, 'control Ok');
end;

procedure TDLV220d04DmSplitTest.CrossPartCodeIsRefused;
begin
  var Plan: TDmSplitPlan:= PlanOf('DmCross', TH_DEFAULT);
  Assert.AreEqual<string>(DMSPLIT_REFUSE_CROSS_PART_CODE + ':RefreshBoth', RefusalCodes(Plan), 'cross-part-code');
  Assert.AreEqual(26, Plan.Refusals[0].Line, 'the routine''s line in uDmCross.pas');
  CheckGolden(Plan, 'DmCross-0.50');
  var Input: TDmSplitInput:= InputOf('DmCross');
  for var I: Integer:= 0 to High(Input.Routines) do
    if SameText(Input.Routines[I].Name, 'RefreshBoth') then Input.Routines[I].Touches:= ['qryX'];
  var Control: TDmSplitPlan:= DmSplitPlan(Input, TH_DEFAULT);
  Assert.AreEqual<string>('', RefusalCodes(Control), 'control: the routine names one part');
  Assert.AreEqual(Control.PartOf('qryX'), 1, 'control: qryX is part 1');
  Assert.AreEqual<string>('RefreshBoth', Joined(Control.Parts[0].Routines), 'control: the routine moves with part 1');
end;

procedure TDLV220d04DmSplitTest.InheritedModuleIsRefused;
begin
  var Input: TDmSplitInput:= InputOf('DmChild');
  Assert.IsTrue(Input.IsDataModule, 'DmChild descends from TDataModule through TDmBase');
  var Plan: TDmSplitPlan:= DmSplitPlan(Input, TH_DEFAULT);
  Assert.AreEqual<string>(DMSPLIT_REFUSE_INHERITED + ':DmChild', RefusalCodes(Plan), 'inherited-module');
  CheckGolden(Plan, 'DmChild-0.50');
  Input.IsInherited:= False;
  var Control: TDmSplitPlan:= DmSplitPlan(Input, TH_DEFAULT);
  Assert.AreEqual<string>('', RefusalCodes(Control), 'control: as a base module');
  Assert.AreEqual(2, Integer(Length(Control.Parts)), 'control: qryChild and qryChild2 have different consumers');
  Assert.IsFalse(InputOf('DmBase').IsInherited, 'control: the base .dfm root is an object');
end;

procedure TDLV220d04DmSplitTest.FormIsNotADataModule;
begin
  var Plan: TDmSplitPlan:= PlanOf('FrmCust', TH_DEFAULT);
  Assert.AreEqual<string>(DMSPLIT_REFUSE_NOT_DATAMODULE + ':FrmCust', RefusalCodes(Plan), 'not-a-datamodule');
  Assert.AreEqual(0, Integer(Length(Plan.Parts)), 'no part');
  CheckGolden(Plan, 'FrmCust-0.50');
  Assert.IsTrue(InputOf('DmFat').IsDataModule, 'control: DmFat is a data module');
end;

procedure TDLV220d04DmSplitTest.PlanIsDeterministic;
begin
  var Input: TDmSplitInput:= InputOf('DmFat');
  var First: string:= DmSplitPlan(Input, TH_DEFAULT).ToText;
  Assert.AreNotEqual('', First, 'a plan has text');
  Assert.AreEqual<string>(First, DmSplitPlan(InputOf('DmFat'), TH_DEFAULT).ToText, 'second run, same bytes');
  Assert.AreEqual<string>(First, DmSplitPlan(Reversed(Input), TH_DEFAULT).ToText, 'reversed input order, same bytes');
end;

function CountOf(pMap: TDictionary<string, Integer>; const pKey: string): Integer;
begin
  if not pMap.TryGetValue(pKey, Result) then Result:= 0;
end;

procedure TDLV220d04DmSplitTest.RoutineCallersMakeTheSignature;
begin
  var Input: TDmSplitInput:= InputOf('DmCalls');
  var Plan: TDmSplitPlan:= DmSplitPlan(Input, TH_DEFAULT);
  Assert.AreEqual<string>('', RefusalCodes(Plan), 'no refusal');
  Assert.AreEqual(2, Integer(Length(Plan.Parts)), 'parts');
  Assert.AreEqual<string>('qryP', Joined(Plan.Parts[0].Components), 'part 1');
  Assert.AreEqual<string>('FindP', Joined(Plan.Parts[0].Routines), 'FindP moves with qryP');
  Assert.AreEqual<string>('UFRMCUST', Joined(Plan.Parts[0].Consumers), 'the caller of FindP');
  Assert.AreEqual<string>('FindQ', Joined(Plan.Parts[1].Routines), 'FindQ moves with qryQ');
  CheckGolden(Plan, 'DmCalls-0.50');
  for var I: Integer:= 0 to High(Input.Routines) do
    Input.Routines[I].Callers:= nil;
  Assert.AreEqual<string>(DMSPLIT_REFUSE_SINGLE_PART + ':DmCalls', RefusalCodes(DmSplitPlan(Input, TH_DEFAULT)),
    'control: without the callers');
end;

{ The invariants of one plan over its input; '' when they hold, else the first broken one. }
function Broken(const pInput: TDmSplitInput; const pPlan: TDmSplitPlan): string;
begin
  Result:= '';
  if not pInput.IsDataModule or pInput.IsInherited then Exit;
  var Seen: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var S: string in pPlan.Core do
      Seen.AddOrSetValue(UpperCase(S), CountOf(Seen, UpperCase(S)) + 1);
    for var P: TDmSplitPart in pPlan.Parts do
      for var S: string in P.Components do
        Seen.AddOrSetValue(UpperCase(S), CountOf(Seen, UpperCase(S)) + 1);
    for var C: TDmSplitComponent in pInput.Components do
      if CountOf(Seen, UpperCase(C.Name)) <> 1 then
        Exit(C.Name + ' placed ' + IntToStr(CountOf(Seen, UpperCase(C.Name))) + ' time(s)');
    if Seen.Count <> Length(pInput.Components) then Exit('the plan names a component the input does not hold');
  finally
    Seen.Free;
  end;
  for var C: TDmSplitComponent in pInput.Components do
    for var L: string in C.Links do
    begin
      var From: Integer:= pPlan.PartOf(C.Name);
      var To_: Integer:= pPlan.PartOf(L);
      if (From > 0) and (To_ > 0) and (From <> To_) then
        Exit('link ' + C.Name + ' -> ' + L + ' crosses part ' + IntToStr(From) + ' and part ' + IntToStr(To_));
    end;
end;

procedure TDLV220d04DmSplitTest.RealIndexesKeepTheInvariants;
begin
  var Dbs: string:= GetEnvironmentVariable('DLTESTER_V220D04_DBS');
  if Dbs = '' then
  begin
    Assert.Pass('SKIP: DLTESTER_V220D04_DBS unset (opt-in: copies of real project indexes)');
    Exit;
  end;
  var OutDir: string:= GetEnvironmentVariable('DLTESTER_V220D04_OUT');
  if OutDir = '' then OutDir:= FFx.P('real');
  TDirectory.CreateDirectory(OutDir);
  var Summary: string:= '';
  for var Db: string in Dbs.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    var Index: TChartsIndex:= TChartsIndex.Create(Db);
    try
      var Model: TDataModuleModel:= TDataModuleModel.Create(Index);
      try
        var Ids: TArray<Integer>:= Model.DfmFileIds(True);
        Model.Prime(Ids);
        var Modules, Oks, MaxParts: Integer;
        Modules:= 0;
        Oks:= 0;
        MaxParts:= 0;
        var Codes: string:= '';
        var MaxMs: Int64:= 0;
        var Plans: string:= '';
        for var Id: Integer in Ids do
        begin
          var Report: TDataModuleReport:= Model.Build(Id);
          if Report = nil then Continue;
          try
            var Input: TDmSplitInput:= DmSplitInputOf(Index, Report);
            var Watch: TStopwatch:= TStopwatch.StartNew;
            var Plan: TDmSplitPlan:= DmSplitPlan(Input, TH_DEFAULT);
            MaxMs:= Max(MaxMs, Watch.ElapsedMilliseconds);
            var Text: string:= Plan.ToText;
            Assert.AreEqual<string>('', Broken(Input, Plan), Db + ': ' + Input.Module);
            Assert.AreEqual<string>(Text, DmSplitPlan(Input, TH_DEFAULT).ToText, Db + ': ' + Input.Module + ' second run');
            Assert.AreEqual<string>(Text, DmSplitPlan(Reversed(Input), TH_DEFAULT).ToText, Db + ': ' + Input.Module + ' reversed');
            Inc(Modules);
            if Plan.Ok then Inc(Oks);
            MaxParts:= Max(MaxParts, Length(Plan.Parts));
            for var R: TDmSplitRefusal in Plan.Refusals do
              Codes:= Codes + ' ' + R.Code;
            Plans:= Plans + Text + #10;
          finally
            Report.Free;
          end;
        end;
        TFile.WriteAllText(TPath.Combine(OutDir, TPath.GetFileNameWithoutExtension(Db) + '.plans.txt'), Plans, TEncoding.ASCII);
        Summary:= Summary + Format('%s modules=%d ok=%d max_parts=%d max_plan_ms=%d refusals:%s'#10,
          [TPath.GetFileName(Db), Modules, Oks, MaxParts, MaxMs, Codes]);
      finally
        Model.Free;
      end;
    finally
      Index.Free;
    end;
  end;
  TFile.WriteAllText(TPath.Combine(OutDir, 'summary.txt'), Summary, TEncoding.ASCII);
  Assert.AreNotEqual('', Summary, 'at least one index read');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220d04DmSplitTest);

end.
