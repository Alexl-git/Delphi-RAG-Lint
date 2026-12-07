unit DLT.T4ds6.V152Hbhover;

/// <summary>Twin of run_v152_HBHOVER.ps1: hover over a unit variable shows which routines set it (set_by, equal to `check-init --json` writers), never-set / budget-exceeded (routine count and wall-clock cap) / UNKNOWN-CALLEE states, no set_by on a routine, the md Set by line, and plain output unchanged.</summary>
/// <remarks>All 23 checks (1:1). Fixtures tests\fixtures\happens-before\solve-callchain and solve-unknown plus a generated 120-routine chain (C5), each indexed into a scratch DB. The DRAGLINT_HOVER_SETBY_* variables are set for one spawned call at a time. Spawned engine, stdout only. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_HBHOVER.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V152HbhoverTest = class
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
    procedure T1V152HbhoverCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4ds3.Common,
  DLT.T4ds6.Common;

/// <summary>`hover --qname Q --db D --format F` with optional one-call environment, stdout only.</summary>
function HoverText(pFx: TC4Fx; const pQn, pDb, pFmt: string; const pEnv: array of string): string;
begin
  Result:= (if Length(pEnv) = 0 then TT3.Go(pFx, ['hover', '--qname', pQn, '--db', pDb, '--format', pFmt]).StdOut
    else TT43.GoEnvs(pFx, pEnv, ['hover', '--qname', pQn, '--db', pDb, '--format', pFmt]).StdOut);
end;

/// <summary>The set_by member of a hover document; nil when absent.</summary>
function SetBy(pDoc: TJSONValue): TJSONValue;
begin
  Result:= (if pDoc = nil then nil else pDoc.FindValue('set_by'));
end;

/// <summary>Compact JSON text of a writers member; [] for nil or null or empty (the runner's WritersText).</summary>
function WritersText(pV: TJSONValue): string;
begin
  Result:= (if (pV = nil) or (pV is TJSONNull) or ((pV is TJSONArray) and (TJSONArray(pV).Count = 0)) then '[]' else pV.ToString);
end;

/// <summary>Writes the generated 120-routine call chain ending in a read of scData.GData (the runner's C5 fixture).</summary>
procedure PutBigChain(pFx: TC4Fx);
const
  CLast = 119;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  try
    B.Append('unit scBig;'#13#10#13#10'interface'#13#10#13#10'procedure RunBig;'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10'  scData;'#13#10#13#10);
    for var I: Integer:= CLast downto 0 do
    begin
      B.Append('procedure P' + IntToStr(I) + ';'#13#10'begin'#13#10);
      if I < CLast then
        B.Append('  P' + IntToStr(I + 1) + ';'#13#10)
      else
        B.Append('  if GData > 0 then Writeln(''x'');'#13#10);
      B.Append('end;'#13#10#13#10);
    end;
    B.Append('procedure RunBig;'#13#10'begin'#13#10'  P0;'#13#10'end;'#13#10#13#10'end.'#13#10);
    pFx.Put('big\scBig.pas', B.ToString);
  finally
    B.Free;
  end;
  pFx.Put('big\Big.dpr', 'program Big;'#13#10#13#10'uses'#13#10'  scData in ''scData.pas'','#13#10'  scBig in ''scBig.pas'';'#13#10#13#10'begin'#13#10'  SetData;'#13#10'  RunBig;'#13#10'end.'#13#10);
end;

procedure TDLT4ds6V152HbhoverTest.SetupFixture;
const
  CFix = 'tests\fixtures\happens-before\';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6hbhover');
  try
    Fx.CopyFixture(CFix + 'solve-callchain', 'solve-callchain');
    Fx.CopyFixture(CFix + 'solve-unknown', 'solve-unknown');
    var Cc: string:= Fx.P('cc.sqlite');
    var Su: string:= Fx.P('su.sqlite');
    TT46.IxMust(Fx, Fx.P('solve-callchain'), Cc);
    TT46.IxMust(Fx, Fx.P('solve-unknown'), Su);
    var H: TJSONValue:= TT46.Parse(HoverText(Fx, 'scData.GData', Cc, 'json', []));
    var Ci: TJSONValue:= TT46.Parse(TT3.Go(Fx, ['check-init', 'scData.GData', '--db', Cc, '--json']).StdOut);
    FRec.Add('A0 control: check-init lists >= 1 writer of scData.GData', (Ci <> nil) and (TT46.Cnt(Ci.FindValue('writers')) >= 1), 'writers');
    FRec.Add('A1 hover json has set_by', SetBy(H) <> nil, 'set_by absent');
    FRec.Add('A2 set_by.writers == check-init writers', (SetBy(H) <> nil) and (WritersText(SetBy(H).FindValue('writers')) = WritersText(Ci.FindValue('writers'))), 'writers differ');
    FRec.Add('A3 set_by.verdict == check-init verdict', (SetBy(H) <> nil) and (C4Str(SetBy(H), 'verdict') = C4Str(Ci, 'verdict')), 'verdict differs');
    FRec.Add('A4 set_by.state = listed', (SetBy(H) <> nil) and (C4Str(SetBy(H), 'state') = 'listed'), 'state');
    var Hb: TJSONValue:= TT46.Parse(HoverText(Fx, 'suData.GExempt', Su, 'json', []));
    var Cib: TJSONValue:= TT46.Parse(TT3.Go(Fx, ['check-init', 'suData.GExempt', '--db', Su, '--json']).StdOut);
    FRec.Add('B0 control: check-init lists 0 writers of suData.GExempt', (Cib <> nil) and (TT46.Cnt(Cib.FindValue('writers')) = 0), 'writers');
    FRec.Add('B1 never-set state', (SetBy(Hb) <> nil) and (C4Str(SetBy(Hb), 'state') = 'never-set'), 'state');
    FRec.Add('B2 never-set writers = []', (SetBy(Hb) <> nil) and (TT46.Cnt(SetBy(Hb).FindValue('writers')) = 0), 'writers');
    FRec.Add('B3 never-set verdict NEVER-SET', (SetBy(Hb) <> nil) and (C4Str(SetBy(Hb), 'verdict') = 'NEVER-SET'), 'verdict');
    FRec.Add('B4 md says never set', C4Rx(HoverText(Fx, 'suData.GExempt', Su, 'md', []), 'Set by: never set'), 'md');
    var Hc: TJSONValue:= TT46.Parse(HoverText(Fx, 'scData.GData', Cc, 'json', ['DRAGLINT_HOVER_SETBY_MAX_ROUTINES=1']));
    var Mdc: string:= HoverText(Fx, 'scData.GData', Cc, 'md', ['DRAGLINT_HOVER_SETBY_MAX_ROUTINES=1']);
    FRec.Add('C1 budget-exceeded state', (SetBy(Hc) <> nil) and (C4Str(SetBy(Hc), 'state') = 'budget-exceeded'), 'state');
    FRec.Add('C2 md says budget exceeded', C4Rx(Mdc, 'budget exceeded'), Mdc);
    FRec.Add('C3 writers still equal check-init', (SetBy(Hc) <> nil) and (WritersText(SetBy(Hc).FindValue('writers')) = WritersText(Ci.FindValue('writers'))), 'writers differ');
    FRec.Add('C4 control: no override is not budget-exceeded', (SetBy(H) <> nil) and (C4Str(SetBy(H), 'state') <> 'budget-exceeded'), 'state');
    PutBigChain(Fx);
    TFile.Copy(Fx.P('solve-callchain\scData.pas'), Fx.P('big\scData.pas'), True);
    var Big: string:= Fx.P('big.sqlite');
    TT46.IxMust(Fx, Fx.P('big'), Big);
    var Hbig: TJSONValue:= TT46.Parse(HoverText(Fx, 'scData.GData', Big, 'json', []));
    var Hs: TJSONValue:= TT46.Parse(HoverText(Fx, 'scData.GData', Big, 'json', ['DRAGLINT_HOVER_SETBY_MAX_SECONDS=0.000001']));
    FRec.Add('C5 max-seconds cap: budget-exceeded', (SetBy(Hs) <> nil) and (C4Str(SetBy(Hs), 'state') = 'budget-exceeded'), 'state');
    FRec.Add('C5 max-seconds cap: budget.timed_out', (SetBy(Hs) <> nil) and C4IsTrue(SetBy(Hs), 'budget.timed_out'), 'timed_out');
    FRec.Add('C5 control: no override is not timed out', (SetBy(Hbig) <> nil) and not C4IsTrue(SetBy(Hbig), 'budget.timed_out') and (C4Str(SetBy(Hbig), 'state') <> 'budget-exceeded'), 'state');
    var Hd: TJSONValue:= TT46.Parse(HoverText(Fx, 'suData.GUnk', Su, 'json', []));
    FRec.Add('D1 json verdict UNKNOWN-CALLEE', (SetBy(Hd) <> nil) and (C4Str(SetBy(Hd), 'verdict') = 'UNKNOWN-CALLEE'), 'verdict');
    FRec.Add('D2 md names UNKNOWN-CALLEE', C4Rx(HoverText(Fx, 'suData.GUnk', Su, 'md', []), 'Init: UNKNOWN-CALLEE'), 'md');
    var He: TJSONValue:= TT46.Parse(HoverText(Fx, 'scWork.Level1', Cc, 'json', []));
    FRec.Add('E1 routine hover parsed', He <> nil, 'no document');
    FRec.Add('E2 routine has no set_by key', (He <> nil) and (SetBy(He) = nil), 'set_by present');
    var Mda: string:= HoverText(Fx, 'scData.GData', Cc, 'md', []);
    var First: string:= '<none>';
    var W: TArray<TJSONObject>:= C4Objs(Ci, 'writers');
    if Length(W) >= 1 then
      First:= C4Str(W[0], 'routine');
    FRec.Add('F1 md has a Set by: line naming the first writer', C4Rx(Mda, 'Set by: ' + TRegEx.Escape(First)), First);
    var Pl: string:= HoverText(Fx, 'scData.GData', Cc, 'plain', []);
    FRec.Add('G1 plain has no Set by', (Pl <> '') and not C4Rx(Pl, 'Set by'), Pl);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6V152HbhoverTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V152HbhoverTest.T1V152HbhoverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152HbhoverCheck', ['A0 control: check-init lists >= 1 writer of scData.GData',
    'A1 hover json has set_by',
    'A2 set_by.writers == check-init writers',
    'A3 set_by.verdict == check-init verdict',
    'A4 set_by.state = listed',
    'B0 control: check-init lists 0 writers of suData.GExempt',
    'B1 never-set state',
    'B2 never-set writers = []',
    'B3 never-set verdict NEVER-SET',
    'B4 md says never set',
    'C1 budget-exceeded state',
    'C2 md says budget exceeded',
    'C3 writers still equal check-init',
    'C4 control: no override is not budget-exceeded',
    'C5 max-seconds cap: budget-exceeded',
    'C5 max-seconds cap: budget.timed_out',
    'C5 control: no override is not timed out',
    'D1 json verdict UNKNOWN-CALLEE',
    'D2 md names UNKNOWN-CALLEE',
    'E1 routine hover parsed',
    'E2 routine has no set_by key',
    'F1 md has a Set by: line naming the first writer',
    'G1 plain has no Set by']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V152HbhoverTest);

end.
