unit DLT.T4ds7.Read168AddressReaders;

/// <summary>Twin of run_v168_READ168_address_readers.ps1: the 1.68 readers of call_edges.edge_kind = address (an address take is not a call): find-callees marks [address] / edge address, callgraph / call-path / reverse-calltree / butterfly walk address edges unless --calls-only, find-callers --resolved renders them [callback] with edge address, find-deadcode counts them as reach, metrics fan-out / fan-in skip them; positive controls keep real calls unchanged.</summary>
/// <remarks>All 26 checks (1:1). The runner O0-O2 arm needs -OldExe (a 1.65 engine) and is not run by the runner either. Fixture tests\fixtures\v168\gh24addr indexed into a scratch DB; stdout only (the runner discards stderr); JSON read with System.JSON. Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_READ168_address_readers.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7Read168AddressReadersTest = class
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
    procedure T1Read168AddressReadersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Process,
  DLT.T3s1.Common,
  System.Generics.Collections,
  System.RegularExpressions;

type
  /// <summary>One verb run: stdout only (LF line ends, as the runner joins the lines) and the exit code.</summary>
  TVerbOut = record
    Out: string;
    Rc: Integer;
  end;

  /// <summary>One run: the fixture DB and the parsed JSON documents (freed at the end).</summary>
  TReadRun = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FDb: string;
    FDocs: TObjectList<TJSONValue>;
    function Run(const pArgs: array of string): TVerbOut;
    function Json(const pText: string): TJSONValue;
    function Fan(pMetrics: TJSONValue; const pName, pField: string): Integer;
  public
    /// <summary>Creates the run.</summary>
    /// <param name="pRec">The recorder.</param>
    constructor Create(pRec: TC4Rec);
    /// <summary>Frees the parsed documents.</summary>
    destructor Destroy; override;
    /// <summary>Runs the whole script.</summary>
    /// <param name="pFx">The scratch folder.</param>
    procedure Go(pFx: TC4Fx);
  end;

constructor TReadRun.Create(pRec: TC4Rec);
begin
  inherited Create;
  FRec:= pRec;
  FDocs:= TObjectList<TJSONValue>.Create(True);
end;

destructor TReadRun.Destroy;
begin
  FDocs.Free;
  inherited;
end;

function TReadRun.Run(const pArgs: array of string): TVerbOut;
begin
  var A: TArray<string>:= nil;
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--db', FDb];
  var R: TDLProcResult:= TT3.Go(FFx, A);
  Result.Out:= R.StdOut.Replace(#13#10, #10).TrimRight([#10]);
  Result.Rc:= R.ExitCode;
end;

function TReadRun.Json(const pText: string): TJSONValue;
begin
  var B: Integer:= pText.IndexOfAny(['[', '{']);
  Result:= (if B < 0 then nil else TJSONObject.ParseJSONValue(pText.Substring(B)));
  if Result <> nil then
    FDocs.Add(Result);
end;

function JStr(pObj: TJSONValue; const pKey: string): string;
begin
  var V: TJSONValue:= (if pObj = nil then nil else pObj.FindValue(pKey));
  Result:= (if (V = nil) or (V is TJSONNull) then '' else V.Value);
end;

function JHas(pObj: TJSONValue; const pKey: string): Boolean;
begin
  var V: TJSONValue:= (if pObj = nil then nil else pObj.FindValue(pKey));
  Result:= (V <> nil) and (V is not TJSONNull);
end;

/// <summary>Elements of a JSON array that are objects with the given key/value pairs (alternating); an empty value means the key is absent or null.</summary>
function Pick(pArr: TJSONValue; const pPairs: array of string): TArray<TJSONValue>;
begin
  Result:= nil;
  if pArr is TJSONArray then
    for var E: TJSONValue in TJSONArray(pArr) do
    begin
      var Ok: Boolean:= True;
      var K: Integer:= 0;
      while K < High(pPairs) do
      begin
        if JStr(E, pPairs[K]) <> pPairs[K + 1] then
          Ok:= False;
        Inc(K, 2);
      end;
      if Ok then
        Result:= Result + [E];
    end;
end;

function M(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRx, [roIgnoreCase]);
end;

function LinesMatching(const pText, pRx: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Split([#10]) do
    if M(L, pRx) then
      Result:= Result + [L];
end;

function TReadRun.Fan(pMetrics: TJSONValue; const pName, pField: string): Integer;  // dl:ok method-could-be-static@f786 -- REVIEWED 2026-12-06 DTEST4D: helper kept beside the run state like the runner function it mirrors
begin
  Result:= -1;
  var Rs: TArray<TJSONValue>:= Pick(pMetrics.FindValue('routines'), ['name', pName]);
  if Length(Rs) = 1 then
    Result:= StrToIntDef(JStr(Rs[0], pField), -1);
end;

procedure TReadRun.Go(pFx: TC4Fx);
begin
  FFx:= pFx;
  pFx.CopyFixture('tests\fixtures\v168\gh24addr', 'fx');
  FDb:= pFx.P('fx.sqlite');
  var Ix: string:= TT3.Go(pFx, ['index', pFx.P('fx'), '--db', FDb]).Both;
  FRec.Add('index built', TFile.Exists(FDb), Ix);
  // R1-R3 find-callees
  var Fc: TVerbOut:= Run(['find-callees', '--qname', 'Ev.TOwner.Run']);
  var LineH: TArray<string>:= LinesMatching(Fc.Out, 'Ev\.TOwner\.HandlePage');
  var LineE: TArray<string>:= LinesMatching(Fc.Out, 'Ev\.TOwner\.Execute|Ev\.TRunner\.Execute');
  FRec.Add('R1 find-callees text marks the address target [address]', (Length(LineH) = 1) and M(LineH[0], '\[address\]'), Fc.Out);
  FRec.Add('P1 find-callees text: the real call Execute is listed, unmarked', (Length(LineE) = 1) and not M(LineE[0], '\[address\]'), Fc.Out);
  var FjText: string:= Run(['find-callees', '--qname', 'Ev.TOwner.Run', '--json']).Out;
  var Fj: TJSONValue:= Json(FjText);
  var JH: TArray<TJSONValue>:= Pick(Fj, ['target_qname', 'Ev.TOwner.HandlePage']);
  var JE: TArray<TJSONValue>:= Pick(Fj, ['target_qname', 'Ev.TRunner.Execute']);
  FRec.Add('R2 find-callees --json: "edge":"address" on the address target', (Length(JH) = 1) and (JStr(JH[0], 'edge') = 'address'), FjText);
  var LastKey: string:= '';
  if (Length(JH) = 1) and (JH[0] is TJSONObject) and (TJSONObject(JH[0]).Count > 0) then
    LastKey:= TJSONObject(JH[0]).Pairs[TJSONObject(JH[0]).Count - 1].JsonString.Value;
  FRec.Add('P2 find-callees --json: no "edge" key on a call; "resolution" stays the LAST key', (Length(JE) = 1) and not JHas(JE[0], 'edge') and (LastKey = 'resolution'), FjText);
  var Fco: TVerbOut:= Run(['find-callees', '--qname', 'Ev.TOwner.Run', '--calls-only']);
  FRec.Add('R3 find-callees --calls-only leaves the address target out, keeps Execute', not M(Fco.Out, 'HandlePage') and M(Fco.Out, 'TRunner\.Execute'), Fco.Out);
  // R4-R5 call-path
  var Cp: TVerbOut:= Run(['call-path', '--from', 'Ev.TOwner.Run', '--to', 'Ev.TOwner.HandlePage']);
  FRec.Add('R4 call-path walks an address edge by default (Run -> HandlePage found)', (Cp.Rc = 0) and M(Cp.Out, 'Ev\.TOwner\.Run -> Ev\.TOwner\.HandlePage'), Format('rc=%d %s', [Cp.Rc, Cp.Out]));
  var Cpo: TVerbOut:= Run(['call-path', '--from', 'Ev.TOwner.Run', '--to', 'Ev.TOwner.HandlePage', '--calls-only']);
  FRec.Add('R5b call-path --calls-only: no path through an address edge (exit 1)', Cpo.Rc = 1, Format('rc=%d %s', [Cpo.Rc, Cpo.Out]));
  var Cpc: TVerbOut:= Run(['call-path', '--from', 'Ev.TOwner.Run', '--to', 'Ev.TRunner.Execute', '--calls-only']);
  FRec.Add('P3 call-path --calls-only still finds a real call (Run -> Execute)', Cpc.Rc = 0, Format('rc=%d %s', [Cpc.Rc, Cpc.Out]));
  // R6 callgraph
  var Cg: TVerbOut:= Run(['callgraph', '--qname', 'Ev.TOwner.Run', '--direction', 'callees', '--depth', '2']);
  FRec.Add('R6a callgraph callees walks the address edge (HandlePage, then Save under it)', M(Cg.Out, 'HandlePage') and M(Cg.Out, 'TOwner\.Save'), Cg.Out);
  var Cgo: TVerbOut:= Run(['callgraph', '--qname', 'Ev.TOwner.Run', '--direction', 'callees', '--depth', '2', '--calls-only']);
  FRec.Add('R6b callgraph --calls-only: no HandlePage subtree, Execute kept', not M(Cgo.Out, 'HandlePage') and M(Cgo.Out, 'TRunner\.Execute'), Cgo.Out);
  var Cgr: TVerbOut:= Run(['callgraph', '--qname', 'Ev.TOwner.HandlePage', '--direction', 'callers', '--depth', '1', '--calls-only']);
  FRec.Add('R6c callgraph callers --calls-only: Run / Run2 are not callers of HandlePage (root printed, exit 0)', (Cgr.Rc = 0) and M(Cgr.Out, 'TOwner\.HandlePage') and not M(Cgr.Out, 'TOwner\.Run'), Format('rc=%d %s', [Cgr.Rc, Cgr.Out]));
  // R7-R8 reverse-calltree / butterfly
  var Rt: TVerbOut:= Run(['reverse-calltree', '--qname', 'Ev.TOwner.HandlePage', '--depth', '1']);
  FRec.Add('R7a reverse-calltree walks the address edge (Run and Run2 above HandlePage)', M(Rt.Out, 'TOwner\.Run\b') and M(Rt.Out, 'TOwner\.Run2'), Rt.Out);
  var Rto: TVerbOut:= Run(['reverse-calltree', '--qname', 'Ev.TOwner.HandlePage', '--depth', '1', '--calls-only']);
  FRec.Add('R7b reverse-calltree --calls-only: neither Run nor Run2 (root printed, exit 0)', (Rto.Rc = 0) and M(Rto.Out, 'TOwner\.HandlePage') and not M(Rto.Out, 'TOwner\.Run'), Format('rc=%d %s', [Rto.Rc, Rto.Out]));
  var Bf: TVerbOut:= Run(['butterfly', '--qname', 'Ev.TOwner.HandlePage', '--format', 'text', '--depth', '1']);
  FRec.Add('R8a butterfly walks the address edge (Run in the callers wing, Save in the callees wing)', M(Bf.Out, 'TOwner\.Run') and M(Bf.Out, 'TOwner\.Save'), Bf.Out);
  var Bfo: TVerbOut:= Run(['butterfly', '--qname', 'Ev.TOwner.HandlePage', '--format', 'text', '--depth', '1', '--calls-only']);
  FRec.Add('R8b butterfly --calls-only: no Run in the callers wing, Save kept', not M(Bfo.Out, 'TOwner\.Run') and M(Bfo.Out, 'TOwner\.Save'), Bfo.Out);
  // R9-R11 find-callers --resolved
  var Fr: TVerbOut:= Run(['query', 'find-callers', '--name', 'HandlePage', '--resolved']);
  var FrLines: TArray<string>:= LinesMatching(Fr.Out, 'TOwner\.Run');
  var NCb: Integer:= 0;
  for var L: string in FrLines do
    if M(L, '\[callback\]') then
      Inc(NCb);
  FRec.Add('R9 find-callers --resolved: both address sites are [callback] rows (the 1.65 shape), none [certain]', (Length(FrLines) = 2) and (NCb = 2) and not M(Fr.Out, '\[certain\]'), Fr.Out);
  var FrjText: string:= Run(['query', 'find-callers', '--name', 'HandlePage', '--resolved', '--json']).Out;
  var Frj: TJSONValue:= Json(FrjText);
  var FrjA: TArray<TJSONValue>:= Pick(Frj, ['confidence', 'callback', 'edge', 'address', 'resolution', 'name-only']);
  FRec.Add('R10 find-callers --resolved --json: confidence callback, "edge":"address", resolution name-only on both rows', (Length(FrjA) = 2) and (Frj is TJSONArray) and (TJSONArray(Frj).Count = 2), FrjText);
  var TkText: string:= Run(['query', 'find-callers', '--name', 'Tick', '--resolved', '--json']).Out;
  FRec.Add('R11 find-callers --resolved: the member-access address site pO.Tick is a [callback] row with "edge":"address"', Length(Pick(Json(TkText), ['caller_qname', 'EvMa.TMaOwner.Wire', 'confidence', 'callback', 'edge', 'address'])) = 1, TkText);
  var SvText: string:= Run(['query', 'find-callers', '--name', 'Save', '--resolved', '--json']).Out;
  FRec.Add('P4 find-callers --resolved: a real call (HandlePage -> Save) stays certain, no "edge" key', Length(Pick(Json(SvText), ['caller_qname', 'Ev.TOwner.HandlePage', 'confidence', 'certain', 'edge', ''])) = 1, SvText);
  // R12 find-deadcode
  var Dc: TVerbOut:= Run(['find-deadcode']);
  FRec.Add('R12 find-deadcode: an address-taken routine is reached (HandlePage, Tick, Helper not dead)', not M(Dc.Out, 'Ev\.TOwner\.HandlePage\s+\[') and not M(Dc.Out, 'EvMa\.TMaOwner\.Tick\s+\[') and not M(Dc.Out, 'EvMa\.Helper\s+\['), Dc.Out);
  FRec.Add('P5 find-deadcode: a routine nobody references stays dead (Ev.TOwner.Run4)', M(Dc.Out, 'Ev\.TOwner\.Run4\s+\['), Dc.Out);
  // C1-C3 a "calls" reader: metrics fan-out / fan-in
  var Mj: TJSONValue:= Json(Run(['metrics', '--level', 'routine', '--json']).Out);
  FRec.Add('C1 metrics fan_out of Ev.TOwner.Run counts Execute only (an address take is not a call)', Fan(Mj, 'Ev.TOwner.Run', 'fan_out') = 1, 'fan_out=' + IntToStr(Fan(Mj, 'Ev.TOwner.Run', 'fan_out')));
  FRec.Add('C2 metrics fan_out of Ev.TOwner.Run2 counts Attach only', Fan(Mj, 'Ev.TOwner.Run2', 'fan_out') = 1, 'fan_out=' + IntToStr(Fan(Mj, 'Ev.TOwner.Run2', 'fan_out')));
  FRec.Add('C3 metrics fan_in of Ev.TOwner.HandlePage is 0 (nobody calls it)', Fan(Mj, 'Ev.TOwner.HandlePage', 'fan_in') = 0, 'fan_in=' + IntToStr(Fan(Mj, 'Ev.TOwner.HandlePage', 'fan_in')));
  FRec.Add('P6 metrics fan_out of Ev.TOwner.Run4 keeps the paren-less call GetValue', Fan(Mj, 'Ev.TOwner.Run4', 'fan_out') = 1, 'fan_out=' + IntToStr(Fan(Mj, 'Ev.TOwner.Run4', 'fan_out')));
end;

procedure TDLT4ds7Read168AddressReadersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7read168');
  var Run: TReadRun:= TReadRun.Create(FRec);
  try
    Run.Go(Fx);
  finally
    Run.Free;
    Fx.Free;
  end;
end;


procedure TDLT4ds7Read168AddressReadersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7Read168AddressReadersTest.T1Read168AddressReadersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Read168AddressReadersCheck', [
    'index built',
    'R1 find-callees text marks the address target [address]',
    'P1 find-callees text: the real call Execute is listed, unmarked',
    'R2 find-callees --json: "edge":"address" on the address target',
    'P2 find-callees --json: no "edge" key on a call; "resolution" stays the LAST key',
    'R3 find-callees --calls-only leaves the address target out, keeps Execute',
    'R4 call-path walks an address edge by default (Run -> HandlePage found)',
    'R5b call-path --calls-only: no path through an address edge (exit 1)',
    'P3 call-path --calls-only still finds a real call (Run -> Execute)',
    'R6a callgraph callees walks the address edge (HandlePage, then Save under it)',
    'R6b callgraph --calls-only: no HandlePage subtree, Execute kept',
    'R6c callgraph callers --calls-only: Run / Run2 are not callers of HandlePage (root printed, exit 0)',
    'R7a reverse-calltree walks the address edge (Run and Run2 above HandlePage)',
    'R7b reverse-calltree --calls-only: neither Run nor Run2 (root printed, exit 0)',
    'R8a butterfly walks the address edge (Run in the callers wing, Save in the callees wing)',
    'R8b butterfly --calls-only: no Run in the callers wing, Save kept',
    'R9 find-callers --resolved: both address sites are [callback] rows (the 1.65 shape), none [certain]',
    'R10 find-callers --resolved --json: confidence callback, "edge":"address", resolution name-only on both rows',
    'R11 find-callers --resolved: the member-access address site pO.Tick is a [callback] row with "edge":"address"',
    'P4 find-callers --resolved: a real call (HandlePage -> Save) stays certain, no "edge" key',
    'R12 find-deadcode: an address-taken routine is reached (HandlePage, Tick, Helper not dead)',
    'P5 find-deadcode: a routine nobody references stays dead (Ev.TOwner.Run4)',
    'C1 metrics fan_out of Ev.TOwner.Run counts Execute only (an address take is not a call)',
    'C2 metrics fan_out of Ev.TOwner.Run2 counts Attach only',
    'C3 metrics fan_in of Ev.TOwner.HandlePage is 0 (nobody calls it)',
    'P6 metrics fan_out of Ev.TOwner.Run4 keeps the paren-less call GetValue']);
  TDUnitX.RegisterTestFixture(TDLT4ds7Read168AddressReadersTest);

end.