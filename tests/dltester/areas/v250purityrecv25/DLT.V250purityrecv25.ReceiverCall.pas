unit DLT.V250purityrecv25.ReceiverCall;

/// <summary>2.5 PURITYRECV25: a paren-less PROJECT function or method call used as a receiver --
/// `Result:= GetBagH.Count > 0`, `Self.GetBagH.Count`, `GetBagH.Bump.Value` -- is a `read` ref carrying a call
/// edge. The purity scan followed a read only when it was a paren-less LIBRARY call, so the call was dropped and
/// the caller was stored effect_free = 1 while its callee writes a field or a global. Such a read is now followed
/// as the call it is. Positive controls: a call with arguments as receiver (`FindNode(K).Value`, followed before)
/// keeps 'g'; a pure receiver callee (`GetBagP.Count`, `GetBagP.Value + K`) stays effect-free and silent.</summary>
/// <remarks>Spawned in-process engine; index --deep over one fixture unit, the stored effect_summary /
/// effect_free read back with sql, then lint-all --library-db none with side-effect-in-short-circuit and
/// query-name-with-effect. Line numbers come from the fixture text. Category v250purityrecv25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Paren-less project calls used as receivers reach the caller's summary; controls stay.</summary>
  [TestFixture]
  [Category('v250purityrecv25')]
  TDLTV250purityrecv25ReceiverCallTest = class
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
    procedure V250purityrecv25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  CT_SRC =
    'unit RcFx;'#10#10'interface'#10#10'type'#10'  TBag = class'#10'  private'#10'    FN: Integer;'#10 +
    '  public'#10'    function Count: Integer;'#10'    function Value: Integer;'#10 +
    '    function Bump: TBag;'#10'  end;'#10#10'  THost = class'#10'  private'#10'    FBag: TBag;'#10 +
    '    FHits: Integer;'#10'  public'#10'    function GetBagH: TBag;'#10'    function GetBagP: TBag;'#10 +
    '    function FindNode(K: Integer): TBag;'#10'    function HasH: Boolean;'#10 +
    '    function HasP: Boolean;'#10'    function HasG: Boolean;'#10 +
    '    function ValN(K: Integer): Integer;'#10'    function ValP(K: Integer): Integer;'#10 +
    '    function SelfH: Boolean;'#10'    function ChainB: Integer;'#10'    function ChainH: Integer;'#10 +
    '    procedure Run(Ok: Boolean; K: Integer);'#10'  end;'#10#10'var'#10'  GMade: Integer;'#10#10 +
    'function GetBagG: TBag;'#10#10'implementation'#10#10'var'#10'  GBag: TBag;'#10#10 +
    'function TBag.Count: Integer;'#10'begin'#10'  Result:= FN;'#10'end;'#10#10 +
    'function TBag.Value: Integer;'#10'begin'#10'  Result:= FN + 1;'#10'end;'#10#10 +
    'function TBag.Bump: TBag;'#10'begin'#10'  FN:= FN + 1;'#10'  Result:= Self;'#10'end;'#10#10 +
    'function GetBagG: TBag;'#10'begin'#10'  GMade:= GMade + 1;'#10'  Result:= GBag;'#10'end;'#10#10 +
    'function THost.GetBagH: TBag;'#10'begin'#10'  FHits:= FHits + 1;'#10'  Result:= FBag;'#10'end;'#10#10 +
    'function THost.GetBagP: TBag;'#10'begin'#10'  Result:= FBag;'#10'end;'#10#10 +
    'function THost.FindNode(K: Integer): TBag;'#10'begin'#10'  GMade:= K;'#10'  Result:= FBag;'#10'end;'#10 +
    #10'function THost.HasH: Boolean;'#10'begin'#10'  Result:= GetBagH.Count > 0;'#10'end;'#10#10 +
    'function THost.HasP: Boolean;'#10'begin'#10'  Result:= GetBagP.Count > 0;'#10'end;'#10#10 +
    'function THost.HasG: Boolean;'#10'begin'#10'  Result:= GetBagG.Count > 0;'#10'end;'#10#10 +
    'function THost.ValN(K: Integer): Integer;'#10'begin'#10'  Result:= FindNode(K).Value;'#10'end;'#10#10 +
    'function THost.ValP(K: Integer): Integer;'#10'begin'#10'  Result:= GetBagP.Value + K;'#10'end;'#10#10 +
    'function THost.SelfH: Boolean;'#10'begin'#10'  Result:= Self.GetBagH.Count > 0;'#10'end;'#10#10 +
    'function THost.ChainB: Integer;'#10'begin'#10'  Result:= GetBagP.Bump.Count;'#10'end;'#10#10 +
    'function THost.ChainH: Integer;'#10'begin'#10'  Result:= GetBagH.Bump.Value;'#10'end;'#10#10 +
    'procedure THost.Run(Ok: Boolean; K: Integer);'#10'var'#10'  X: Integer;'#10'begin'#10'  X:= 0;'#10 +
    '  if Ok and HasH then X:= 1;'#10'  if Ok and HasP then X:= 2;'#10'  if Ok and HasG then X:= 3;'#10 +
    '  if Ok and (ValN(K) > 0) then X:= 4;'#10'  if Ok and (ValP(K) > 0) then X:= 5;'#10 +
    '  if Ok and SelfH then X:= 6;'#10'  if Ok and (ChainB > 0) then X:= 7;'#10 +
    '  if Ok and (ChainH > 0) then X:= 8;'#10'  if X > 0 then X:= 0;'#10'end;'#10#10'end.'#10;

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

/// <summary>The stored 'free|summary' of routine pName in the sql output pOut ('NAME=free|summary' rows); '#'
/// when the row is missing.</summary>
function SummaryOf(const pOut, pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(pOut, '(?m)^\s*' + pName + '=(\S*)');
  Result:= if M.Success then M.Groups[1].Value else '#';
end;

/// <summary>Whether 'free|summary' pSum satisfies pWant: '+s' an own-field write, '+g' a global write, '0'
/// proven effect-free (effect_free = 1, empty summary).</summary>
function SummaryMeets(const pSum, pWant: string): Boolean;
begin
  var Bar: Integer:= Pos('|', pSum);
  var S: string:= ',' + Copy(pSum, Bar + 1, MaxInt) + ',';
  if SameText(pWant, '+s') then Result:= S.Contains(',s,')
  else if SameText(pWant, '+g') then Result:= S.Contains(',g,')
  else Result:= SameText(pSum, '1|');
end;

procedure TDLTV250purityrecv25ReceiverCallTest.SetupFixture;
const
  CSesc = 'side-effect-in-short-circuit';
  CQne = 'query-name-with-effect';
  COutHead = 900; { characters of the tool output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250purityrecv25');
  try
    Fx.Put('src\RcFx.pas', CT_SRC);
    var Db: string:= Fx.P('rc.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Q: TC4Res:= Fx.Run(['sql', '--db', Db, '--query',
      'SELECT s.name || ''='' || COALESCE(f.effect_free, '''') || ''|'' || COALESCE(f.effect_summary, '''') || '' '' ' +
      '|| COALESCE(f.effect_witness, '''') AS row FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id ' +
      'WHERE s.kind IN (''function'', ''procedure'', ''method'') ORDER BY s.name']);
    { id, routine, wanted summary (SummaryMeets) }
    var Sums: TArray<TArray<string>>:= [
      ['sum_parenless_receiver_field_s', 'HasH', '+s'],
      ['sum_parenless_receiver_global_g', 'HasG', '+g'],
      ['sum_self_qualified_receiver_s', 'SelfH', '+s'],
      ['sum_chained_receiver_s', 'ChainH', '+s'],
      ['sum_args_receiver_g_control', 'ValN', '+g'],
      ['sum_pure_receiver_free', 'HasP', '0'],
      ['sum_pure_receiver_plus_arg_free', 'ValP', '0'],
      ['sum_callee_self_s_control', 'GetBagH', '+s']];
    for var C: TArray<string> in Sums do
    begin
      var S: string:= SummaryOf(Q.Out, C[1]);
      FRec.Add(C[0], (S <> '#') and SummaryMeets(S, C[2]), C[1] + ' free|summary ''' + S + ''' wanted ' + C[2] +
        ' sql out ' + Copy(Q.Out, 1, COutHead));
    end;
    var Src: TArray<string>:= Fx.Text('src\RcFx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CSesc + ',' + CQne]);
    { id, rule, needle, expected 1/0, what }
    var Cases: TArray<TArray<string>>:= [
      ['sesc_parenless_receiver_fires', CSesc, 'Ok and HasH then', '1', 'HasH (GetBagH.Count)'],
      ['sesc_parenless_global_fires', CSesc, 'Ok and HasG then', '1', 'HasG (GetBagG.Count)'],
      ['sesc_self_qualified_fires', CSesc, 'Ok and SelfH then', '1', 'SelfH (Self.GetBagH.Count)'],
      ['sesc_args_receiver_fires_control', CSesc, 'Ok and (ValN(K) > 0) then', '1', 'ValN (FindNode(K).Value)'],
      ['sesc_pure_receiver_silent', CSesc, 'Ok and HasP then', '0', 'HasP (GetBagP.Count)'],
      ['sesc_pure_receiver_arg_silent', CSesc, 'Ok and (ValP(K) > 0) then', '0', 'ValP (GetBagP.Value + K)'],
      ['qne_parenless_receiver_fires', CQne, 'function HasH: Boolean', '1', 'HasH'],
      ['qne_pure_receiver_silent', CQne, 'function HasP: Boolean', '0', 'HasP']];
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

procedure TDLTV250purityrecv25ReceiverCallTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250purityrecv25ReceiverCallTest.V250purityrecv25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250purityrecv25Check', ['index', 'sum_parenless_receiver_field_s',
    'sum_parenless_receiver_global_g', 'sum_self_qualified_receiver_s', 'sum_chained_receiver_s',
    'sum_args_receiver_g_control', 'sum_pure_receiver_free', 'sum_pure_receiver_plus_arg_free',
    'sum_callee_self_s_control', 'sesc_parenless_receiver_fires', 'sesc_parenless_global_fires',
    'sesc_self_qualified_fires', 'sesc_args_receiver_fires_control', 'sesc_pure_receiver_silent',
    'sesc_pure_receiver_arg_silent', 'qne_parenless_receiver_fires', 'qne_pure_receiver_silent']);
  TDUnitX.RegisterTestFixture(TDLTV250purityrecv25ReceiverCallTest);

end.