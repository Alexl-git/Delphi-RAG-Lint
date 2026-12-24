unit DLT.V250puritylazy25.LazyBacking;

/// <summary>2.5 PURITYLAZY25: a method that creates the object held by its own field on first use --
/// `if FX = nil then FX:= TX.Create;` -- scored 's' (writes field FX), so a lookup such as
/// `function Find(K): Boolean; begin if FMap = nil then begin FMap:= TMap.Create; FMap.Fill; end;
/// Result:= FMap.Has(K); end;` fired side-effect-in-short-circuit at `if Ok and Find(K)` and
/// query-name-with-effect on its name. The purity stage now treats that creation (and the fill of the new
/// object inside the guarded block: a call on it, a write to its member, passing it to a routine that fills
/// it) as a memo of the object's own storage. Positive controls keep their effect: a global write in the
/// block (FindG, 'g'), a call on another object in the block (FindO), a counter outside the block (FindH), a
/// field set to an existing object instead of a new one (FindX), a field cleared after the hand-out (TakeJ)
/// and a `class var` singleton (Shared).</summary>
/// <remarks>Spawned in-process engine; index --deep over one fixture unit, the stored effect_summary read
/// back with sql, then lint-all --library-db none with side-effect-in-short-circuit and query-name-with-effect.
/// Line numbers come from the fixture text. Category v250puritylazy25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The lazy-creation purity exemption, with positive controls.</summary>
  [TestFixture]
  [Category('v250puritylazy25')]
  TDLTV250puritylazy25LazyBackingTest = class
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
    procedure V250puritylazy25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  CT_SRC =
    'unit LzFx;'#10#10'interface'#10#10'type'#10'  TBag = class'#10'  private'#10'    FN: Integer;'#10 +
    '  public'#10'    procedure Fill;'#10'    function Count: Integer;'#10'  end;'#10#10 +
    '  THost = class'#10'  private'#10'    FA: TBag;'#10'    FB: TBag;'#10'    FC: TBag;'#10 +
    '    FD: TBag;'#10'    FE: TBag;'#10'    FF: TBag;'#10'    FG: TBag;'#10'    FH: TBag;'#10 +
    '    FI: TBag;'#10'    FJ: TBag;'#10'    FOther: TBag;'#10'    FHits: Integer;'#10 +
    '    class var FShared: TBag;'#10'  public'#10'    function GetA: TBag;'#10 +
    '    function FindB(K: Integer): Boolean;'#10'    function FindC(K: Integer): Boolean;'#10 +
    '    function FindD(K: Integer): Boolean;'#10'    function FindE(K: Integer): Boolean;'#10 +
    '    function FindG(K: Integer): Boolean;'#10'    function FindO(K: Integer): Boolean;'#10 +
    '    function FindH(K: Integer): Boolean;'#10'    function FindX(K: Integer): Boolean;'#10 +
    '    function TakeJ(K: Integer): TBag;'#10'    class function Shared: TBag;'#10 +
    '    procedure Run(Ok: Boolean; K: Integer);'#10'  end;'#10#10'var'#10'  GMade: Integer;'#10#10 +
    'procedure FillBag(B: TBag);'#10#10'implementation'#10#10'procedure TBag.Fill;'#10'begin'#10 +
    '  FN:= 1;'#10'end;'#10#10'function TBag.Count: Integer;'#10'begin'#10'  Result:= FN;'#10'end;'#10 +
    #10'procedure FillBag(B: TBag);'#10'begin'#10'  B.FN:= 2;'#10'end;'#10#10 +
    'function THost.GetA: TBag;'#10'begin'#10'  if FA = nil then FA:= TBag.Create;'#10 +
    '  Result:= FA;'#10'end;'#10#10'function THost.FindB(K: Integer): Boolean;'#10'begin'#10 +
    '  if not Assigned(FB) then'#10'  begin'#10'    FB:= TBag.Create;'#10'    FB.Fill;'#10'  end;'#10 +
    '  Result:= FB.Count > K;'#10'end;'#10#10'function THost.FindC(K: Integer): Boolean;'#10'begin'#10 +
    '  if FC = nil then'#10'  begin'#10'    FC:= TBag.Create;'#10'    FillBag(FC);'#10'  end;'#10 +
    '  Result:= FC.Count > K;'#10'end;'#10#10'function THost.FindD(K: Integer): Boolean;'#10'begin'#10 +
    '  if Self.FD = nil then'#10'  begin'#10'    Self.FD:= TBag.Create;'#10'    FD.FN:= 3;'#10 +
    '  end;'#10'  Result:= FD.Count > K;'#10'end;'#10#10'function THost.FindE(K: Integer): Boolean;'#10 +
    'begin'#10'  if FE = nil then FE:= TBag.Create;'#10'  Result:= FE.Count > K;'#10'end;'#10#10 +
    'function THost.FindG(K: Integer): Boolean;'#10'begin'#10'  if FG = nil then'#10'  begin'#10 +
    '    FG:= TBag.Create;'#10'    GMade:= GMade + 1;'#10'  end;'#10'  Result:= FG.Count > K;'#10 +
    'end;'#10#10'function THost.FindO(K: Integer): Boolean;'#10'begin'#10'  if FH = nil then'#10 +
    '  begin'#10'    FH:= TBag.Create;'#10'    FOther.Fill;'#10'  end;'#10'  Result:= FH.Count > K;'#10 +
    'end;'#10#10'function THost.FindH(K: Integer): Boolean;'#10'begin'#10 +
    '  if FF = nil then FF:= TBag.Create;'#10'  FHits:= FHits + 1;'#10'  Result:= FF.Count > K;'#10 +
    'end;'#10#10'function THost.FindX(K: Integer): Boolean;'#10'begin'#10 +
    '  if FI = nil then FI:= FOther;'#10'  Result:= FI.Count > K;'#10'end;'#10#10 +
    'function THost.TakeJ(K: Integer): TBag;'#10'begin'#10'  if FJ = nil then FJ:= TBag.Create;'#10 +
    '  Result:= FJ;'#10'  FJ:= nil;'#10'end;'#10#10'class function THost.Shared: TBag;'#10'begin'#10 +
    '  if FShared = nil then FShared:= TBag.Create;'#10'  Result:= FShared;'#10'end;'#10#10 +
    'procedure THost.Run(Ok: Boolean; K: Integer);'#10'var'#10'  X: Integer;'#10'begin'#10'  X:= 0;'#10 +
    '  if Ok and FindB(K) then X:= 1;'#10'  if Ok and FindC(K) then X:= 2;'#10 +
    '  if Ok and FindD(K) then X:= 3;'#10'  if Ok and FindE(K) then X:= 4;'#10 +
    '  if Ok and FindG(K) then X:= 5;'#10'  if Ok and FindO(K) then X:= 6;'#10 +
    '  if Ok and FindH(K) then X:= 7;'#10'  if Ok and FindX(K) then X:= 8;'#10 +
    '  if Ok and (TakeJ(K) <> nil) then X:= 9;'#10'  if X > 0 then X:= 0;'#10'end;'#10#10'end.'#10;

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

/// <summary>Whether summary pSum satisfies pWant: '-s' no own-field write, '+s' an own-field write, '+g' a
/// global write, '+gs' either.</summary>
function SummaryMeets(const pSum, pWant: string): Boolean;
begin
  var S: string:= ',' + pSum + ',';
  var HasS: Boolean:= S.Contains(',s,');
  var HasG: Boolean:= S.Contains(',g,');
  if SameText(pWant, '-s') then Result:= not HasS
  else if SameText(pWant, '+s') then Result:= HasS
  else if SameText(pWant, '+g') then Result:= HasG
  else Result:= HasG or HasS;
end;

procedure TDLTV250puritylazy25LazyBackingTest.SetupFixture;
const
  CSesc = 'side-effect-in-short-circuit';
  CQne = 'query-name-with-effect';
  COutHead = 900; { characters of the tool output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250puritylazy25');
  try
    Fx.Put('src\LzFx.pas', CT_SRC);
    var Db: string:= Fx.P('lz.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Q: TC4Res:= Fx.Run(['sql', '--db', Db, '--query',
      'SELECT s.name || ''='' || COALESCE(f.effect_summary, '''') || '' '' || COALESCE(f.effect_witness, '''') AS row ' +
      'FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id ' +
      'WHERE s.kind IN (''function'', ''procedure'', ''method'', ''constructor'') ORDER BY s.name']);
    { id, routine, wanted summary (SummaryMeets) }
    var Sums: TArray<TArray<string>>:= [
      ['sum_getter_single_line_no_s', 'GetA', '-s'],
      ['sum_assigned_block_fill_call_no_s', 'FindB', '-s'],
      ['sum_fill_by_argument_no_s', 'FindC', '-s'],
      ['sum_self_spelling_member_fill_no_s', 'FindD', '-s'],
      ['sum_lookup_single_line_no_s', 'FindE', '-s'],
      ['sum_global_in_block_g', 'FindG', '+g'],
      ['sum_other_object_in_block_s', 'FindO', '+s'],
      ['sum_counter_outside_block_s', 'FindH', '+s'],
      ['sum_existing_object_s', 'FindX', '+s'],
      ['sum_cleared_after_handout_s', 'TakeJ', '+s'],
      ['sum_class_var_singleton_kept', 'Shared', '+gs']];
    for var C: TArray<string> in Sums do
    begin
      var S: string:= SummaryOf(Q.Out, C[1]);
      FRec.Add(C[0], (S <> '#') and SummaryMeets(S, C[2]), C[1] + ' effect_summary ''' + S + ''' wanted ' + C[2] +
        ' sql out ' + Copy(Q.Out, 1, COutHead));
    end;
    var Src: TArray<string>:= Fx.Text('src\LzFx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CSesc + ',' + CQne]);
    { id, rule, needle, expected 1/0, what }
    var Cases: TArray<TArray<string>>:= [
      ['sesc_assigned_block_silent', CSesc, 'Ok and FindB(K) then', '0', 'FindB (Assigned guard, FB.Fill)'],
      ['sesc_fill_by_argument_silent', CSesc, 'Ok and FindC(K) then', '0', 'FindC (FillBag(FC))'],
      ['sesc_self_spelling_silent', CSesc, 'Ok and FindD(K) then', '0', 'FindD (Self.FD, FD.FN:= 3)'],
      ['sesc_single_line_silent', CSesc, 'Ok and FindE(K) then', '0', 'FindE (if FE = nil then FE:= ..)'],
      ['sesc_global_in_block_fires', CSesc, 'Ok and FindG(K) then', '1', 'FindG (GMade:= in the block)'],
      ['sesc_other_object_fires', CSesc, 'Ok and FindO(K) then', '1', 'FindO (FOther.Fill in the block)'],
      ['sesc_counter_outside_fires', CSesc, 'Ok and FindH(K) then', '1', 'FindH (FHits:= outside the block)'],
      ['sesc_cleared_after_handout_fires', CSesc, 'Ok and (TakeJ(K) <> nil) then', '1', 'TakeJ (FJ:= nil after)'],
      ['qne_assigned_block_silent', CQne, 'function FindB(K', '0', 'FindB'],
      ['qne_fill_by_argument_silent', CQne, 'function FindC(K', '0', 'FindC'],
      ['qne_global_in_block_fires', CQne, 'function FindG(K', '1', 'FindG'],
      ['qne_other_object_fires', CQne, 'function FindO(K', '1', 'FindO'],
      ['qne_counter_outside_fires', CQne, 'function FindH(K', '1', 'FindH']];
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

procedure TDLTV250puritylazy25LazyBackingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250puritylazy25LazyBackingTest.V250puritylazy25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250puritylazy25Check', ['index', 'sum_getter_single_line_no_s',
    'sum_assigned_block_fill_call_no_s', 'sum_fill_by_argument_no_s', 'sum_self_spelling_member_fill_no_s',
    'sum_lookup_single_line_no_s', 'sum_global_in_block_g', 'sum_other_object_in_block_s',
    'sum_counter_outside_block_s', 'sum_existing_object_s', 'sum_cleared_after_handout_s',
    'sum_class_var_singleton_kept', 'sesc_assigned_block_silent', 'sesc_fill_by_argument_silent',
    'sesc_self_spelling_silent', 'sesc_single_line_silent', 'sesc_global_in_block_fires', 'sesc_other_object_fires',
    'sesc_counter_outside_fires', 'sesc_cleared_after_handout_fires', 'qne_assigned_block_silent',
    'qne_fill_by_argument_silent', 'qne_global_in_block_fires', 'qne_other_object_fires',
    'qne_counter_outside_fires']);
  TDUnitX.RegisterTestFixture(TDLTV250puritylazy25LazyBackingTest);

end.