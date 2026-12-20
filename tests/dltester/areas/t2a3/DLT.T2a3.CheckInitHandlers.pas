unit DLT.T2a3.CheckInitHandlers;

/// <summary>check-init HANDLERS (lane HBEVORD, ruling HB5): the ordered-event-handler rules. API part: for nine handlers
/// the orderer's row over the fixture index (ordered flag, why, fired_by, create / run lines, relied text), the event and
/// handler-name constants; VERDICT part: four solver cases whose judged uses name relied-on-handler-order or
/// unordered-root, plus a positive control and a comparator control.</summary>
/// <remarks>Twin of tests\autotest\run_check_init_handlers.ps1 run with -RequireHook (and so of its wrapper
/// run_check_init_handlers_hook.ps1): 69 checks -> 69 tests. The runner's compiled HandlersHarness.dpr
/// (THbHandlerOrderer / HbIsUnorderedEvent / HbIsUnorderedHandlerName over a TChartsIndex) and SolveDriver.dpr are run
/// in-process; the "build harness" / "build driver" checks become "the harness / driver ran without raising".
/// The hook check of -RequireHook is the unit's uses clause (DRagLint.Query.HappensBefore.Handlers is linked by the
/// solver). Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2a3.Hb;

type
  /// <summary>run_check_init_handlers.ps1 -RequireHook twin.</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3CheckInitHandlersTest = class
  strict private
    FWork: string;
    FSuite: TDLHbSuite;
    FOpts: TDLHbOpts;
    FRaw: TArray<TArray<string>>;
    FHarnessErr: string;
    FDriverErr: string;
    FDriverText: TArray<string>;
    FDriverCode: TArray<Integer>;
    function RowOf(pCase: Integer): string;
    function WhyOf(pCase: Integer): string;
    function OrderedOf(pCase: Integer): Integer;
    function DprName(pCase: Integer): string;
    function TextLine(pCase: Integer; const pText: string): Integer;
  public
    /// <summary>Stages and indexes the fixtures, runs the harness for every API case and the driver for every verdict case.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the suite and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The harness logic (orderer over the index) ran without raising.</summary>
    [Test] procedure HarnessRan;
    /// <summary>The driver logic (CheckInit + HbAnswerJson) ran without raising.</summary>
    [Test] procedure DriverRan;
    /// <summary>One fixture was staged and indexed with exit 0.</summary>
    /// <param name="pFix">Fixture folder name.</param>
    [Test]
    [TestCase('handlers-order', 'handlers-order')]
    [TestCase('handlers-pump', 'handlers-pump')]
    [TestCase('handlers-cond', 'handlers-cond')]
    procedure FixtureIndexed(const pFix: string);
    /// <summary>API case: exactly one program row.</summary>
    /// <param name="pCase">Index into the API table.</param>
    [Test]
    [TestCase('btnGoClick', '0')]
    [TestCase('FormCreate', '1')]
    [TestCase('DoShowWork', '2')]
    [TestCase('btnCalledClick', '3')]
    [TestCase('btnLaterClick', '4')]
    [TestCase('CallTheHandler', '5')]
    [TestCase('btnPumpClick', '6')]
    [TestCase('btnBaseClick', '7')]
    [TestCase('btnCondClick', '8')]
    procedure ApiOneRow(pCase: Integer);
    /// <summary>API case: the ordered flag is the expected one.</summary>
    /// <param name="pCase">Index into the API table.</param>
    [Test]
    [TestCase('btnGoClick', '0')]
    [TestCase('FormCreate', '1')]
    [TestCase('DoShowWork', '2')]
    [TestCase('btnCalledClick', '3')]
    [TestCase('btnLaterClick', '4')]
    [TestCase('CallTheHandler', '5')]
    [TestCase('btnPumpClick', '6')]
    [TestCase('btnBaseClick', '7')]
    [TestCase('btnCondClick', '8')]
    procedure ApiOrdered(pCase: Integer);
    /// <summary>Ordered API case: the why text is empty.</summary>
    /// <param name="pCase">Index into the API table.</param>
    [Test]
    [TestCase('btnGoClick', '0')]
    [TestCase('btnBaseClick', '7')]
    procedure ApiWhyEmpty(pCase: Integer);
    /// <summary>Ordered API case: the fired_by binding is named.</summary>
    /// <param name="pCase">Index into the API table.</param>
    [Test]
    [TestCase('btnGoClick', '0')]
    [TestCase('btnBaseClick', '7')]
    procedure ApiFiredBy(pCase: Integer);
    /// <summary>Ordered API case: create and run lines are those of the program block.</summary>
    /// <param name="pCase">Index into the API table.</param>
    [Test]
    [TestCase('btnGoClick', '0')]
    [TestCase('btnBaseClick', '7')]
    procedure ApiCreateRun(pCase: Integer);
    /// <summary>Ordered API case: the relied text names handler, binding and heuristic.</summary>
    /// <param name="pCase">Index into the API table.</param>
    [Test]
    [TestCase('btnGoClick', '0')]
    [TestCase('btnBaseClick', '7')]
    procedure ApiRelied(pCase: Integer);
    /// <summary>Unordered API case: the why text carries the expected reason.</summary>
    /// <param name="pCase">Index into the API table.</param>
    [Test]
    [TestCase('FormCreate', '1')]
    [TestCase('DoShowWork', '2')]
    [TestCase('btnCalledClick', '3')]
    [TestCase('btnLaterClick', '4')]
    [TestCase('CallTheHandler', '5')]
    [TestCase('btnPumpClick', '6')]
    [TestCase('btnCondClick', '8')]
    procedure ApiWhyLike(pCase: Integer);
    /// <summary>Positive control: the API orders some handlers and refuses others.</summary>
    [Test] procedure ControlApiOrdersSomeRefusesOthers;
    /// <summary>Event-name constant: HbIsUnorderedEvent gives the expected flag.</summary>
    /// <param name="pName">Event name.</param>
    /// <param name="pWant">Expected unordered flag.</param>
    [Test]
    [TestCase('?', '?,1')]
    [TestCase('AfterOpen', 'AfterOpen,1')]
    [TestCase('BeforeConnect', 'BeforeConnect,1')]
    [TestCase('OnActivate', 'OnActivate,1')]
    [TestCase('OnAfterScroll', 'OnAfterScroll,1')]
    [TestCase('OnChange', 'OnChange,0')]
    [TestCase('OnClick', 'OnClick,0')]
    [TestCase('OnCreate', 'OnCreate,1')]
    [TestCase('OnDblClick', 'OnDblClick,0')]
    [TestCase('OnExecute', 'OnExecute,0')]
    [TestCase('onshow', 'onshow,1')]
    [TestCase('OnTimer', 'OnTimer,1')]
    procedure EventUnordered(const pName: string; pWant: Integer);
    /// <summary>Handler-name constant: HbIsUnorderedHandlerName gives the expected flag.</summary>
    /// <param name="pName">Handler name.</param>
    /// <param name="pWant">Expected unordered flag.</param>
    [Test]
    [TestCase('btnGoClick', 'btnGoClick,0')]
    [TestCase('DataModuleCreate', 'DataModuleCreate,1')]
    [TestCase('FormClose', 'FormClose,0')]
    [TestCase('FormCreate', 'FormCreate,1')]
    [TestCase('formshow', 'formshow,1')]
    procedure NameUnordered(const pName: string; pWant: Integer);
    /// <summary>Verdict case: verdict and every judged use match exactly.</summary>
    /// <param name="pCase">Index into the verdict table.</param>
    [Test]
    [TestCase('button handler after prefix write', '0')]
    [TestCase('prefix lacks the write', '1')]
    [TestCase('pump in prefix', '2')]
    [TestCase('conditional CreateForm', '3')]
    procedure VerdictExact(pCase: Integer);
    /// <summary>Verdict case: the driver's exit code is the expected one.</summary>
    /// <param name="pCase">Index into the verdict table.</param>
    [Test]
    [TestCase('button handler after prefix write', '0')]
    [TestCase('prefix lacks the write', '1')]
    [TestCase('pump in prefix', '2')]
    [TestCase('conditional CreateForm', '3')]
    procedure VerdictExit(pCase: Integer);
    /// <summary>Verdict case with a relied use: the answer's top-level reasons carry relied-on-handler-order.</summary>
    /// <param name="pCase">Index into the verdict table.</param>
    [Test]
    [TestCase('button handler after prefix write', '0')]
    [TestCase('prefix lacks the write', '1')]
    [TestCase('conditional CreateForm', '3')]
    procedure VerdictReasonsCarry(pCase: Integer);
    /// <summary>Positive control: some handler uses are SET, some MAY.</summary>
    [Test] procedure ControlSomeSetSomeMay;
    /// <summary>Comparator control: a flipped verdict is reported.</summary>
    [Test] procedure ControlComparatorReportsFlip;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.RegularExpressions,
  DRagLint.Charts.Index,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Query.HappensBefore.Handlers,
  DRagLint.Query.HappensBefore.Types,
  DLT.T2a3.HbDriver,
  DUnitX.Exceptions,
  DLT.Json,
  DLT.WorkDir;

const
  MIN_ORDERED = 2;  // positive control of the runner: the API orders at least this many handlers
  MIN_UNORDERED = 5;  // ... and refuses at least this many
  MIN_SET_USES = 2;  // verdict part: at least this many handler uses are SET
  MIN_MAY_USES = 6;  // ... and at least this many MAY

type
  TApiCase = record
    Fix: string;
    Handler: string;
    Ordered: Integer;
    Why: string;
    FiredBy: string;
    Create: string;
    Run: string;
  end;

function Api(const pFix, pHandler: string; pOrdered: Integer; const pWhy, pFiredBy, pCreate, pRun: string): TApiCase;
begin
  Result.Fix:= pFix;
  Result.Handler:= pHandler;
  Result.Ordered:= pOrdered;
  Result.Why:= pWhy;
  Result.FiredBy:= pFiredBy;
  Result.Create:= pCreate;
  Result.Run:= pRun;
end;

function ApiCases: TArray<TApiCase>;
begin
  Result:= [
    Api('handlers-order', 'hoMain.TMainForm.btnGoClick', 1, '', 'MainForm.btnGo.OnClick', 'Application.CreateForm(TMainForm', 'Application.Run;'),
    Api('handlers-order', 'hoMain.TMainForm.FormCreate', 0, '*OnCreate*', '', '', ''),
    Api('handlers-order', 'hoMain.TMainForm.DoShowWork', 0, '*OnShow*', '', '', ''),
    Api('handlers-order', 'hoMain.TMainForm.btnCalledClick', 0, '*referenced from code*', '', '', ''),
    Api('handlers-order', 'hoLater.TLaterForm.btnLaterClick', 0, '*TLaterForm is not created by an unconditional Application.CreateForm*', '', '', ''),
    Api('handlers-order', 'hoMain.CallTheHandler', 0, '*no DFM binding*', '', '', ''),
    Api('handlers-pump', 'hpMain.TPumpForm.btnPumpClick', 0, '*ProcessMessages*', '', '', ''),
    Api('handlers-cond', 'hcForms.TBaseForm.btnBaseClick', 1, '', 'BaseForm.btnBase.OnClick', 'Application.CreateForm(TBaseForm', 'Application.Run;'),
    Api('handlers-cond', 'hcCond.TCondForm.btnCondClick', 0, '*TCondForm is not created by an unconditional Application.CreateForm*', '', '', '')];
end;

function VerdictCases: TArray<TDLHbCase>;
begin
  Result:= [
    TDLHb.Mk('button handler after prefix write', 'handlers-order', 'hoData.GCfg', 'MAY-BE-UNSET', 1, [
      'hoMain.pas#USE-CLICK=SET|relied-on-handler-order|*hoMain.TMainForm.btnGoClick*MainForm.btnGo.OnClick*HandlersOrder*',
      'hoMain.pas#USE-CREATE=MAY-BE-UNSET|unordered-root|*OnCreate*',
      'hoMain.pas#USE-SHOW=MAY-BE-UNSET|unordered-root|*OnShow*',
      'hoMain.pas#USE-CALLED=MAY-BE-UNSET|unordered-root|*referenced from code*',
      'hoLater.pas#USE-LATER=MAY-BE-UNSET|unordered-root|*TLaterForm is not created*']),
    TDLHb.Mk('prefix lacks the write', 'handlers-order', 'hoData.GLate', 'MAY-BE-UNSET', 1, [
      'hoMain.pas#USE-CLICK-LATE=MAY-BE-UNSET|relied-on-handler-order|*hoMain.TMainForm.btnGoClick*prefix*does not write*']),
    TDLHb.Mk('pump in prefix', 'handlers-pump', 'hpData.GPump', 'MAY-BE-UNSET', 1, [
      'hpMain.pas#USE-PUMP=MAY-BE-UNSET|unordered-root|*ProcessMessages*']),
    TDLHb.Mk('conditional CreateForm', 'handlers-cond', 'hcData.GCond', 'MAY-BE-UNSET', 1, [
      'hcForms.pas#USE-BASE=SET|relied-on-handler-order|*hcForms.TBaseForm.btnBaseClick*',
      'hcCond.pas#USE-COND=MAY-BE-UNSET|unordered-root|*TCondForm is not created*'])];
end;

// HandlersHarness.dpr PrintOrders, in-process: one 'order ...' line per program of the index (+ 'relied=' when ordered).
function HarnessRows(const pDb, pHandler: string): TArray<string>;
begin
  Result:= nil;
  var Index:= TChartsIndex.Create(pDb);
  try
    var Orderer:= THbHandlerOrderer.Create(Index);
    try
      var H:= Index.Query('SELECT id FROM symbols WHERE qualified_name = ' + QuotedStr(pHandler) +
        ' COLLATE NOCASE ORDER BY id LIMIT 1');
      var P:= Index.Query('SELECT id FROM symbols WHERE kind IN (''program'', ''library'') ORDER BY id');
      try
        var Hid:= if H.Count > 0 then StrToInt64Def(H[0].S('id'), 0) else Int64(0);
        for var Row in P do
        begin
          var O:= Orderer.OrderOf(StrToInt64Def(Row.S('id'), 0), Hid);
          Result:= Result + [Format('order program=%s ordered=%d handler=%s class=%s fired_by=%s create=%d run=%d why=%s',
            [O.ProgramName, Ord(O.Ordered), O.Handler, O.FormClass, O.FiredBy, O.CreateSite.Line, O.RunSite.Line, O.WhyNot])];
          if O.Ordered then
            Result:= Result + ['relied=' + HbReliedText(O)];
        end;
      finally
        P.Free;
        H.Free;
      end;
    finally
      Orderer.Free;
    end;
  finally
    Index.Free;
    TAstParseCache.Clear;
  end;
end;

procedure TDLT2a3CheckInitHandlersTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a3-hbhandlers');
  FOpts:= Default(TDLHbOpts);
  FOpts.ReasonsExact:= True;
  FOpts.ThirdIsWhy:= True;
  FOpts.StrictMarker:= True;
  FSuite:= TDLHbSuite.Create(FWork, VerdictCases, FOpts);
  FHarnessErr:= '';
  try
    for var C: TApiCase in ApiCases do
      FRaw:= FRaw + [HarnessRows(FSuite.DbOf(C.Fix), C.Handler)];
  except  // dl:ok try-except-swallowed@efe1 -- REVIEWED 2026-12-18 TESTCONVX: not swallowed: the exception text is stored and the test that follows asserts it is empty
    on E: Exception do
      FHarnessErr:= E.ClassName + ': ' + E.Message;
  end;
  FDriverErr:= '';
  try
    for var C: TDLHbCase in FSuite.Cases do
    begin
      var Code: Integer;
      FDriverText:= FDriverText + [TDLHbInProc.Answer(FSuite.DbOf(C.Fix), C.Target, 0, Code)];
      FDriverCode:= FDriverCode + [Code];
    end;
  except  // dl:ok try-except-swallowed@293f -- REVIEWED 2026-12-18 TESTCONVX: not swallowed: the exception text is stored and the test that follows asserts it is empty
    on E: Exception do
      FDriverErr:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLT2a3CheckInitHandlersTest.TearDownFixture;
begin
  FSuite.Free;
  TDLWorkDir.Drop(FWork);
end;

function TDLT2a3CheckInitHandlersTest.RowOf(pCase: Integer): string;
begin
  if not InRange(pCase, 0, High(FRaw)) then
    raise ETestFailure.CreateFmt('no API result for case %d (the setup run produced none -- did the engine fail?)', [pCase]);
  Result:= '';
  var N: Integer:= 0;
  for var L: string in FRaw[pCase] do
    if L.StartsWith('order ') then
    begin
      Result:= L;
      Inc(N);
    end;
  if N <> 1 then
    Result:= '';
end;

function TDLT2a3CheckInitHandlersTest.WhyOf(pCase: Integer): string;
begin
  var M: TMatch:= TRegEx.Match(RowOf(pCase), ' why=(.*)$');
  Result:= (if M.Success then M.Groups[1].Value else '<none>');
end;

function TDLT2a3CheckInitHandlersTest.OrderedOf(pCase: Integer): Integer;
begin
  var M: TMatch:= TRegEx.Match(RowOf(pCase), ' ordered=(\d) ');
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

function TDLT2a3CheckInitHandlersTest.DprName(pCase: Integer): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(FSuite.FixDir(ApiCases[pCase].Fix), '*.dpr');
  Result:= TPath.GetFileName(Files[0]);
end;

function TDLT2a3CheckInitHandlersTest.TextLine(pCase: Integer; const pText: string): Integer;
begin
  // The one line of the fixture's program file holding the text (PowerShell TextLine: exactly one hit).
  var Lines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FSuite.FixDir(ApiCases[pCase].Fix), DprName(pCase)));
  Result:= 0;
  var Hits: Integer:= 0;
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains(pText) then
    begin
      Result:= I + 1;
      Inc(Hits);
    end;
  Assert.AreEqual<Integer>(1, Hits, 'text ' + pText + ' occurrences in ' + DprName(pCase));
end;

procedure TDLT2a3CheckInitHandlersTest.HarnessRan;
begin
  Assert.AreEqual('', FHarnessErr, 'the harness logic raised');
  Assert.AreEqual<Integer>(Length(ApiCases), Length(FRaw), 'harness cases answered');
end;

procedure TDLT2a3CheckInitHandlersTest.DriverRan;
begin
  Assert.AreEqual('', FDriverErr, 'the driver logic raised');
  Assert.AreEqual<Integer>(Length(FSuite.Cases), Length(FDriverText), 'driver cases answered');
end;

procedure TDLT2a3CheckInitHandlersTest.FixtureIndexed(const pFix: string);
begin
  var Staged: Boolean:= False;
  for var F: string in FSuite.Fixtures do
    Staged:= Staged or (F = pFix);
  Assert.IsTrue(Staged, 'fixture staged: ' + pFix);
  Assert.IsFalse(FSuite.IndexBad.Contains(pFix + '(exit'), 'index ' + pFix + ' (exit 0): ' + FSuite.IndexBad);
end;

procedure TDLT2a3CheckInitHandlersTest.ApiOneRow(pCase: Integer);
begin
  Assert.AreNotEqual('', RowOf(pCase), ApiCases[pCase].Handler + ': one program row');
end;

procedure TDLT2a3CheckInitHandlersTest.ApiOrdered(pCase: Integer);
begin
  Assert.AreEqual<Integer>(ApiCases[pCase].Ordered, OrderedOf(pCase), ApiCases[pCase].Handler + ': ordered; why=[' + WhyOf(pCase) + ']');
end;

procedure TDLT2a3CheckInitHandlersTest.ApiWhyEmpty(pCase: Integer);
begin
  Assert.AreEqual('', WhyOf(pCase), ApiCases[pCase].Handler + ': why empty');
end;

procedure TDLT2a3CheckInitHandlersTest.ApiFiredBy(pCase: Integer);
begin
  Assert.IsTrue(RowOf(pCase).Contains(' fired_by=' + ApiCases[pCase].FiredBy + ' '), ApiCases[pCase].Handler + ': fired_by ' + RowOf(pCase));
end;

procedure TDLT2a3CheckInitHandlersTest.ApiCreateRun(pCase: Integer);
begin
  var Cl: Integer:= TextLine(pCase, ApiCases[pCase].Create);
  var Rl: Integer:= TextLine(pCase, ApiCases[pCase].Run);
  Assert.IsTrue(RowOf(pCase).Contains(' create=' + Cl.ToString + ' run=' + Rl.ToString + ' '),
    ApiCases[pCase].Handler + ': create=' + Cl.ToString + ' run=' + Rl.ToString + ' ' + RowOf(pCase));
end;

procedure TDLT2a3CheckInitHandlersTest.ApiRelied(pCase: Integer);
begin
  if not InRange(pCase, 0, High(FRaw)) then
    raise ETestFailure.CreateFmt('no API result for case %d (the setup run produced none -- did the engine fail?)', [pCase]);
  var Rel: TArray<string>:= nil;
  for var L: string in FRaw[pCase] do
    if L.StartsWith('relied=') then
      Rel:= Rel + [L];
  Assert.AreEqual<Integer>(1, Length(Rel), ApiCases[pCase].Handler + ': one relied line');
  var Rl: Integer:= TextLine(pCase, ApiCases[pCase].Run);
  Assert.IsTrue(TDLHb.Like(Rel[0], '*' + ApiCases[pCase].Handler + '*' + ApiCases[pCase].FiredBy + '*Application.Run at ' +
    DprName(pCase) + ':' + Rl.ToString + '*name heuristic*'), ApiCases[pCase].Handler + ': relied text names handler, binding and heuristic ' + Rel[0]);
end;

procedure TDLT2a3CheckInitHandlersTest.ApiWhyLike(pCase: Integer);
begin
  Assert.IsTrue(TDLHb.Like(WhyOf(pCase), ApiCases[pCase].Why), ApiCases[pCase].Handler + ': why like ' + ApiCases[pCase].Why + ' why=[' + WhyOf(pCase) + ']');
end;

procedure TDLT2a3CheckInitHandlersTest.ControlApiOrdersSomeRefusesOthers;
begin
  var Ordered: Integer:= 0;
  var Unordered: Integer:= 0;
  for var I: Integer:= 0 to High(FRaw) do
    if OrderedOf(I) = Ord(True) then
      Inc(Ordered)
    else if OrderedOf(I) = Ord(False) then
      Inc(Unordered);
  Assert.IsTrue((Ordered >= MIN_ORDERED) and (Unordered >= MIN_UNORDERED), Format('ordered=%d unordered=%d', [Ordered, Unordered]));
end;

procedure TDLT2a3CheckInitHandlersTest.EventUnordered(const pName: string; pWant: Integer);
begin
  Assert.AreEqual<Integer>(pWant, Ord(HbIsUnorderedEvent(pName)), 'event ' + pName + ' unordered');
end;

procedure TDLT2a3CheckInitHandlersTest.NameUnordered(const pName: string; pWant: Integer);
begin
  Assert.AreEqual<Integer>(pWant, Ord(HbIsUnorderedHandlerName(pName)), 'name ' + pName + ' unordered');
end;

procedure TDLT2a3CheckInitHandlersTest.VerdictExact(pCase: Integer);
begin
  if not InRange(pCase, 0, High(FDriverText)) then
    raise ETestFailure.CreateFmt('no verdict result for case %d (the setup run produced none -- did the engine fail?)', [pCase]);
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(FDriverText[pCase]);
  try
    var Bad: TArray<string>:= TDLHb.Compare(FSuite.Cases[pCase], Json as TJSONObject, FSuite.FixDir(FSuite.Cases[pCase].Fix), FOpts);
    Assert.AreEqual('', string.Join(' ;; ', Bad), FSuite.Cases[pCase].Name + ': ' + FSuite.Cases[pCase].Target + ' exact');
  finally
    Json.Free;
  end;
end;

procedure TDLT2a3CheckInitHandlersTest.VerdictExit(pCase: Integer);
begin
  if not InRange(pCase, 0, High(FDriverCode)) then
    raise ETestFailure.CreateFmt('no verdict result for case %d (the setup run produced none -- did the engine fail?)', [pCase]);
  Assert.AreEqual<Integer>(FSuite.Cases[pCase].WantExit, FDriverCode[pCase], FSuite.Cases[pCase].Name + ': exit');
end;

procedure TDLT2a3CheckInitHandlersTest.VerdictReasonsCarry(pCase: Integer);
begin
  if not InRange(pCase, 0, High(FDriverText)) then
    raise ETestFailure.CreateFmt('no verdict result for case %d (the setup run produced none -- did the engine fail?)', [pCase]);
  var Json: TJSONValue:= TDLJson.RequireObject(FDriverText[pCase], 'check-init driver answer');
  try
    Assert.IsTrue(Length(TDLHb.Strings((Json as TJSONObject).GetValue('reasons'))) > 0, 'answer has reasons');
    Assert.IsTrue(string.Join(',', TDLHb.Strings((Json as TJSONObject).GetValue('reasons'))).Contains('relied-on-handler-order'),
      FSuite.Cases[pCase].Name + ': answer reasons carry relied-on-handler-order');
  finally
    Json.Free;
  end;
end;

procedure TDLT2a3CheckInitHandlersTest.ControlSomeSetSomeMay;
begin
  var SetSeen: Integer:= 0;
  var MaySeen: Integer:= 0;
  for var T: string in FDriverText do
  begin
    var Json: TJSONValue:= TDLJson.RequireObject(T, 'check-init driver answer');
    try
      var UseArr: TJSONValue:= (Json as TJSONObject).GetValue('uses');
      if UseArr is TJSONArray then
        for var U: TJSONValue in TJSONArray(UseArr) do
          if (U as TJSONObject).GetValue<string>('verdict', '') = 'SET' then
            Inc(SetSeen)
          else
            Inc(MaySeen);
    finally
      Json.Free;
    end;
  end;
  Assert.IsTrue((SetSeen >= MIN_SET_USES) and (MaySeen >= MIN_MAY_USES), Format('set=%d may=%d', [SetSeen, MaySeen]));
end;

procedure TDLT2a3CheckInitHandlersTest.ControlComparatorReportsFlip;
begin
  Assert.IsTrue((Length(FSuite.Cases) > 0) and (Length(FDriverText) > 0), 'no driver answer for case 0');
  var Flip: TDLHbCase:= FSuite.Cases[0];
  Flip.Verdict:= (if Flip.Verdict = 'SET' then 'MAY-BE-UNSET' else 'SET');
  var Json: TJSONValue:= TDLJson.RequireObject(FDriverText[0], 'check-init driver answer');
  try
    Assert.IsTrue(Length(TDLHb.Compare(Flip, Json as TJSONObject, FSuite.FixDir(Flip.Fix), FOpts)) >= 1, 'a flipped verdict was not reported');
  finally
    Json.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CheckInitHandlersTest);

end.
