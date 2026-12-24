unit DLT.V250puritymemo25.MemoSentinel;

/// <summary>2.5 PURITYMEMO25: a routine that fills a cache the first time it is asked -- a tri-state probe
/// `if FHasX < 0 then FHasX:= ..`, a sentinel constant `if FState = CUnknown then FState:= ..`, a tried flag
/// `if not FTried then begin FTried:= True; FReader:= TX.Create; end` or a unit-level lazy singleton
/// `if GReg = nil then GReg:= TX.Create` -- scored 's' / 'g', so `if Ok and HasA then` fired
/// side-effect-in-short-circuit at `if Ok and WA(X)` (WA a fetch-shaped caller of HasA) and query-name-with-effect on IsQA. The purity stage now treats a write
/// guarded by a sentinel test of the SAME variable, whose only job is to establish that variable's cached value,
/// as a memo. Positive controls keep their effect: another write in the guarded block (HasB, Reader2, GetReg2,
/// Mode2), a write outside the block (HasC, Bumps), a write guarded by a different variable (HasE), an
/// interface-section global (GetPub) and the PeekChar-shaped buffer refill (PeekOk -> FillChars).</summary>
/// <remarks>Spawned in-process engine; index --deep over one fixture unit, the stored effect_summary read back with
/// sql, then lint-all --library-db none with side-effect-in-short-circuit and query-name-with-effect. Line numbers
/// come from the fixture text. Category v250puritymemo25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The sentinel-memo purity exemption, with positive controls.</summary>
  [TestFixture]
  [Category('v250puritymemo25')]
  TDLTV250puritymemo25MemoSentinelTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, reads the summaries and runs both rules once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250puritymemo25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  { The fixture unit, one source line per element. }
  CT_SRC: array[0..337] of string = (
    'unit MmFx;',
    '',
    'interface',
    '',
    'type',
    '  TBag = class',
    '  private',
    '    FN: Integer;',
    '  public',
    '    procedure Fill;',
    '    function Count: Integer;',
    '  end;',
    '',
    '  THost = class',
    '  private',
    '    FHasA: Integer;',
    '    FHasB: Integer;',
    '    FHasC: Integer;',
    '    FHasE: Integer;',
    '    FState: Integer;',
    '    FTried: Boolean;',
    '    FReader: TBag;',
    '    FTried2: Boolean;',
    '    FReader2: TBag;',
    '    FOther: TBag;',
    '    FHits: Integer;',
    '    FChars: string;',
    '    FPos: Integer;',
    '  public',
    '    function HasA: Boolean;',
    '    function HasB: Boolean;',
    '    function HasC: Boolean;',
    '    function HasD: Boolean;',
    '    function HasE: Boolean;',
    '    function Reader: TBag;',
    '    function Reader2: TBag;',
    '    function FillChars: Boolean;',
    '    function PeekOk: Boolean;',
    '    function WA(var K: Integer): Boolean;',
    '    function WB(var K: Integer): Boolean;',
    '    function WC(var K: Integer): Boolean;',
    '    function WD(var K: Integer): Boolean;',
    '    function WE(var K: Integer): Boolean;',
    '    function WR(var K: Integer): Boolean;',
    '    function WR2(var K: Integer): Boolean;',
    '    function WP(var K: Integer): Boolean;',
    '    function IsQA: Boolean;',
    '    function IsQB: Boolean;',
    '    procedure Run(Ok: Boolean);',
    '  end;',
    '',
    'var',
    '  GPub: TBag;',
    '',
    'function GetReg: TBag;',
    'function GetReg2: TBag;',
    'function GetPub: TBag;',
    'function Mode: Integer;',
    'function Mode2: Integer;',
    'function Bumps: Integer;',
    'function WGetReg(var K: Integer): Boolean;',
    'function WGetReg2(var K: Integer): Boolean;',
    'function WGetPub(var K: Integer): Boolean;',
    'function WMode(var K: Integer): Boolean;',
    'function WMode2(var K: Integer): Boolean;',
    'function WBumps(var K: Integer): Boolean;',
    'function IsQReg: Boolean;',
    'function IsQReg2: Boolean;',
    '',
    'implementation',
    '',
    'const',
    '  CUnknown = -1;',
    '',
    'var',
    '  GReg: TBag;',
    '  GReg2: TBag;',
    '  GMode: Integer = -1;',
    '  GMode2: Integer = -1;',
    '  GCnt: Integer = -1;',
    '  GOther: Integer;',
    '',
    'function Probe: Boolean;',
    'begin',
    '  Result:= True;',
    'end;',
    '',
    'procedure TBag.Fill;',
    'begin',
    '  FN:= 1;',
    'end;',
    '',
    'function TBag.Count: Integer;',
    'begin',
    '  Result:= FN;',
    'end;',
    '',
    'function THost.HasA: Boolean;',
    'begin',
    '  if FHasA < 0 then FHasA:= if Probe then 1 else 0;',
    '  Result:= FHasA = 1;',
    'end;',
    '',
    'function THost.HasB: Boolean;',
    'begin',
    '  if FHasB < 0 then',
    '  begin',
    '    FHasB:= 1;',
    '    FHits:= FHits + 1;',
    '  end;',
    '  Result:= FHasB = 1;',
    'end;',
    '',
    'function THost.HasC: Boolean;',
    'begin',
    '  if FHasC < 0 then FHasC:= 1;',
    '  if FPos > 9 then FHasC:= 0;',
    '  Result:= FHasC = 1;',
    'end;',
    '',
    'function THost.HasD: Boolean;',
    'begin',
    '  if FState = CUnknown then FState:= if Probe then 1 else 0;',
    '  Result:= FState = 1;',
    'end;',
    '',
    'function THost.HasE: Boolean;',
    'begin',
    '  if FHasB < 0 then FHasE:= 1;',
    '  Result:= FHasE = 1;',
    'end;',
    '',
    'function THost.Reader: TBag;',
    'begin',
    '  if not FTried then',
    '  begin',
    '    FTried:= True;',
    '    if Probe then FReader:= TBag.Create;',
    '  end;',
    '  Result:= FReader;',
    'end;',
    '',
    'function THost.Reader2: TBag;',
    'begin',
    '  if not FTried2 then',
    '  begin',
    '    FTried2:= True;',
    '    FReader2:= TBag.Create;',
    '    FOther.Fill;',
    '  end;',
    '  Result:= FReader2;',
    'end;',
    '',
    'function THost.FillChars: Boolean;',
    'begin',
    '  FChars:= ''abc'';',
    '  FPos:= 1;',
    '  Result:= True;',
    'end;',
    '',
    'function THost.PeekOk: Boolean;',
    'begin',
    '  Result:= (FPos <= Length(FChars)) or FillChars;',
    'end;',
    '',
    'function THost.WA(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= HasA;',
    'end;',
    '',
    'function THost.WB(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= HasB;',
    'end;',
    '',
    'function THost.WC(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= HasC;',
    'end;',
    '',
    'function THost.WD(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= HasD;',
    'end;',
    '',
    'function THost.WE(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= HasE;',
    'end;',
    '',
    'function THost.WR(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= Reader <> nil;',
    'end;',
    '',
    'function THost.WR2(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= Reader2 <> nil;',
    'end;',
    '',
    'function THost.WP(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= PeekOk;',
    'end;',
    '',
    'function THost.IsQA: Boolean;',
    'begin',
    '  Result:= HasA and (FPos > 0);',
    'end;',
    '',
    'function THost.IsQB: Boolean;',
    'begin',
    '  Result:= HasB and (FPos > 0);',
    'end;',
    '',
    'function GetReg: TBag;',
    'begin',
    '  if GReg = nil then GReg:= TBag.Create;',
    '  Result:= GReg;',
    'end;',
    '',
    'function GetReg2: TBag;',
    'begin',
    '  if GReg2 = nil then',
    '  begin',
    '    GReg2:= TBag.Create;',
    '    GOther:= GOther + 1;',
    '  end;',
    '  Result:= GReg2;',
    'end;',
    '',
    'function GetPub: TBag;',
    'begin',
    '  if GPub = nil then GPub:= TBag.Create;',
    '  Result:= GPub;',
    'end;',
    '',
    'function Mode: Integer;',
    'begin',
    '  if GMode < 0 then',
    '  begin',
    '    if Probe then GMode:= 2',
    '    else GMode:= 0;',
    '  end;',
    '  Result:= GMode;',
    'end;',
    '',
    'function Mode2: Integer;',
    'begin',
    '  if GMode2 < 0 then GMode2:= 1;',
    '  GOther:= 0;',
    '  Result:= GMode2;',
    'end;',
    '',
    'function Bumps: Integer;',
    'begin',
    '  if GCnt < 0 then GCnt:= 0;',
    '  GCnt:= GCnt + 1;',
    '  Result:= GCnt;',
    'end;',
    '',
    'function WGetReg(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= GetReg <> nil;',
    'end;',
    '',
    'function WGetReg2(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= GetReg2 <> nil;',
    'end;',
    '',
    'function WGetPub(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= GetPub <> nil;',
    'end;',
    '',
    'function WMode(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= Mode > 0;',
    'end;',
    '',
    'function WMode2(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= Mode2 > 0;',
    'end;',
    '',
    'function WBumps(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= Bumps > 0;',
    'end;',
    '',
    'function IsQReg: Boolean;',
    'begin',
    '  Result:= GetReg <> nil;',
    'end;',
    '',
    'function IsQReg2: Boolean;',
    'begin',
    '  Result:= GetReg2 <> nil;',
    'end;',
    '',
    'procedure THost.Run(Ok: Boolean);',
    'var',
    '  X: Integer;',
    'begin',
    '  X:= 0;',
    '  if Ok and WA(X) then X:= 1;',
    '  if Ok and WB(X) then X:= 2;',
    '  if Ok and WC(X) then X:= 3;',
    '  if Ok and WD(X) then X:= 4;',
    '  if Ok and WE(X) then X:= 5;',
    '  if Ok and WR(X) then X:= 6;',
    '  if Ok and WR2(X) then X:= 7;',
    '  if Ok and WP(X) then X:= 8;',
    '  if Ok and WGetReg(X) then X:= 9;',
    '  if Ok and WGetReg2(X) then X:= 10;',
    '  if Ok and WGetPub(X) then X:= 11;',
    '  if Ok and WMode(X) then X:= 12;',
    '  if Ok and WMode2(X) then X:= 13;',
    '  if Ok and WBumps(X) then X:= 14;',
    '  if X > 0 then X:= 0;',
    'end;',
    '',
    'end.');

/// <summary>The fixture text, LF line ends.</summary>
function FixtureSource: string;
begin
  Result:= string.Join(#10, CT_SRC) + #10;
end;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

/// <summary>The finding lines of pRule in pOut, as ',n,m,' (a line number per finding).</summary>
function HitLines(const pOut, pRule: string): string;
begin
  var Rx: TRegEx:= TRegEx.Create('\((\d+),\d+\):|:(\d+):\d+\s+\[');
  var Sb: TStringBuilder:= TStringBuilder.Create(',');
  try
    for var L: string in pOut.Split([#10]) do
      if L.Contains(pRule) then
      begin
        var M: TMatch:= Rx.Match(L);
        if M.Success then
          for var G: Integer:= 1 to M.Groups.Count - 1 do
            Sb.Append(M.Groups[G].Value);
        Sb.Append(',');
      end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

/// <summary>The stored effect_summary of routine pName in the sql output pOut ('NAME=summary' rows); '#' when the
/// row is missing.</summary>
function SummaryOf(const pOut, pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(pOut, '(?m)^\s*' + pName + '=(\S*)');
  Result:= if M.Success then M.Groups[1].Value else '#';
end;

/// <summary>Whether summary pSum satisfies pWant: '-s' / '+s' no / an own-field write, '-g' / '+g' no / a global
/// write.</summary>
function SummaryMeets(const pSum, pWant: string): Boolean;
begin
  var S: string:= ',' + pSum + ',';
  var Flag: string:= ',' + Copy(pWant, 2, MaxInt) + ',';
  Result:= S.Contains(Flag) = pWant.StartsWith('+');  // dl:ok string-equality-comparison@86ed -- REVIEWED 2026-12-23 INT25: FALSE POSITIVE: both operands are Boolean, see FP-CANDIDATES
end;

procedure TDLTV250puritymemo25MemoSentinelTest.SetupFixture;
const
  CSesc = 'side-effect-in-short-circuit';
  CQne = 'query-name-with-effect';
  COutHead = 900; { characters of the tool output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250puritymemo25');
  try
    Fx.Put('src\MmFx.pas', FixtureSource);
    var Db: string:= Fx.P('mm.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Q: TC4Res:= Fx.Run(['sql', '--db', Db, '--query',
      'SELECT s.name || ''='' || COALESCE(f.effect_summary, '''') || '' '' || COALESCE(f.effect_witness, '''') AS row ' +
      'FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id ' +
      'WHERE s.kind IN (''function'', ''procedure'', ''method'', ''constructor'') ORDER BY s.name']);
    { id, routine, wanted summary (SummaryMeets) }
    var Sums: TArray<TArray<string>>:= [
      ['sum_wrapper_inherits_no_s', 'WA', '-s'],
      ['sum_tristate_probe_no_s', 'HasA', '-s'],
      ['sum_tristate_other_write_in_block_s', 'HasB', '+s'],
      ['sum_tristate_write_outside_block_s', 'HasC', '+s'],
      ['sum_sentinel_const_no_s', 'HasD', '-s'],
      ['sum_guard_of_other_var_s', 'HasE', '+s'],
      ['sum_tried_flag_reader_no_s', 'Reader', '-s'],
      ['sum_tried_flag_other_object_s', 'Reader2', '+s'],
      ['sum_buffer_refill_tp_s', 'PeekOk', '+s'],
      ['sum_global_singleton_no_g', 'GetReg', '-g'],
      ['sum_global_singleton_other_global_g', 'GetReg2', '+g'],
      ['sum_interface_global_g', 'GetPub', '+g'],
      ['sum_global_tristate_if_else_no_g', 'Mode', '-g'],
      ['sum_global_tristate_other_write_g', 'Mode2', '+g'],
      ['sum_global_counter_outside_g', 'Bumps', '+g']];
    for var C: TArray<string> in Sums do
    begin
      var S: string:= SummaryOf(Q.Out, C[1]);
      FRec.Add(C[0], (S <> '#') and SummaryMeets(S, C[2]), C[1] + ' effect_summary ''' + S + ''' wanted ' + C[2] +
        ' sql out ' + Copy(Q.Out, 1, COutHead));
    end;
    var Src: TArray<string>:= Fx.Text('src\MmFx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CSesc + ',' + CQne]);
    { id, rule, needle, expected 1/0, what }
    var Cases: TArray<TArray<string>>:= [
      ['sesc_tristate_probe_silent', CSesc, 'Ok and WA(X)', '0', 'WA: HasA (if FHasA < 0 then FHasA:= ..)'],
      ['sesc_tristate_other_write_fires', CSesc, 'Ok and WB(X)', '1', 'WB: HasB (FHits:= in the block)'],
      ['sesc_tristate_write_outside_fires', CSesc, 'Ok and WC(X)', '1', 'WC: HasC (FHasC:= 0 outside the block)'],
      ['sesc_sentinel_const_silent', CSesc, 'Ok and WD(X)', '0', 'WD: HasD (if FState = CUnknown then ..)'],
      ['sesc_guard_of_other_var_fires', CSesc, 'Ok and WE(X)', '1', 'WE: HasE (FHasE:= under the FHasB guard)'],
      ['sesc_tried_flag_silent', CSesc, 'Ok and WR(X)', '0', 'WR: Reader (FTried / FReader)'],
      ['sesc_tried_flag_other_object_fires', CSesc, 'Ok and WR2(X)', '1', 'WR2: Reader2 (FOther.Fill in the block)'],
      ['sesc_buffer_refill_tp_fires', CSesc, 'Ok and WP(X)', '1', 'WP: PeekOk (FillChars refills FChars / FPos)'],
      ['sesc_global_singleton_silent', CSesc, 'Ok and WGetReg(X)', '0', 'WGetReg: GetReg (if GReg = nil then ..)'],
      ['sesc_global_singleton_other_fires', CSesc, 'Ok and WGetReg2(X)', '1', 'WGetReg2: GetReg2 (GOther:= in the block)'],
      ['sesc_interface_global_fires', CSesc, 'Ok and WGetPub(X)', '1', 'WGetPub: GetPub (interface-section GPub)'],
      ['sesc_global_tristate_silent', CSesc, 'Ok and WMode(X)', '0', 'WMode: Mode (if GMode < 0 then .. else ..)'],
      ['sesc_global_tristate_other_fires', CSesc, 'Ok and WMode2(X)', '1', 'WMode2: Mode2 (GOther:= outside the block)'],
      ['sesc_global_counter_fires', CSesc, 'Ok and WBumps(X)', '1', 'WBumps: Bumps (GCnt:= GCnt + 1 outside)'],
      ['qne_tristate_probe_silent', CQne, 'function IsQA: Boolean', '0', 'IsQA: HasA'],
      ['qne_tristate_other_write_fires', CQne, 'function IsQB: Boolean', '1', 'IsQB: HasB'],
      ['qne_global_singleton_silent', CQne, 'function IsQReg: Boolean', '0', 'IsQReg: GetReg'],
      ['qne_global_singleton_other_fires', CQne, 'function IsQReg2: Boolean', '1', 'IsQReg2: GetReg2']];

    for var C: TArray<string> in Cases do
    begin
      var Hits: string:= HitLines(Lint.Out, C[1]);
      var Ln: Integer:= LineOf(Src, C[2]);
      var Hit: Boolean:= Hits.Contains(',' + IntToStr(Ln) + ',');
      var Want: Boolean:= SameText(C[3], '1');
      FRec.Add(C[0], (Ln > 0) and (Hit = Want), C[4] + (if Hit then ' flagged' else ' not flagged') +  // dl:ok string-equality-comparison@6fba -- REVIEWED 2026-12-23 INT25: FALSE POSITIVE: both operands are Boolean, see FP-CANDIDATES
        ' by ' + C[1] + ' (line ' + IntToStr(Ln) + '), hits ' + Hits + ' out ' + Copy(Lint.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250puritymemo25MemoSentinelTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250puritymemo25MemoSentinelTest.V250puritymemo25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250puritymemo25Check', ['index', 'sum_wrapper_inherits_no_s', 'sum_tristate_probe_no_s', 'sum_tristate_other_write_in_block_s',
    'sum_tristate_write_outside_block_s', 'sum_sentinel_const_no_s', 'sum_guard_of_other_var_s',
    'sum_tried_flag_reader_no_s', 'sum_tried_flag_other_object_s', 'sum_buffer_refill_tp_s',
    'sum_global_singleton_no_g', 'sum_global_singleton_other_global_g', 'sum_interface_global_g',
    'sum_global_tristate_if_else_no_g', 'sum_global_tristate_other_write_g', 'sum_global_counter_outside_g',
    'sesc_tristate_probe_silent', 'sesc_tristate_other_write_fires', 'sesc_tristate_write_outside_fires',
    'sesc_sentinel_const_silent', 'sesc_guard_of_other_var_fires', 'sesc_tried_flag_silent',
    'sesc_tried_flag_other_object_fires', 'sesc_buffer_refill_tp_fires', 'sesc_global_singleton_silent',
    'sesc_global_singleton_other_fires', 'sesc_interface_global_fires', 'sesc_global_tristate_silent',
    'sesc_global_tristate_other_fires', 'sesc_global_counter_fires', 'qne_tristate_probe_silent',
    'qne_tristate_other_write_fires', 'qne_global_singleton_silent', 'qne_global_singleton_other_fires']);
  TDUnitX.RegisterTestFixture(TDLTV250puritymemo25MemoSentinelTest);

end.
