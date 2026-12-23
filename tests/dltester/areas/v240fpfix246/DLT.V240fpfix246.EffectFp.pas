unit DLT.V240fpfix246.EffectFp;

/// <summary>2.4 FPFIX24-6: two false-positive shapes of the effect rules.
/// P1 side-effect-in-short-circuit: a Boolean callee whose only PROVEN effect is writing a var / out parameter, with a
/// `?` gap beside it (the parse chain `if Ok and ScanNum(P, N)`), is deliberate and not reported. Positive controls
/// stay reported: the same callee that also writes an own field, the same that also writes a global, and a callee that
/// writes a var parameter but returns a non-Boolean.
/// P2 property-getter-with-effect: a getter that only calls lazy-init routines (every write under an if that tests
/// nil / Assigned) and assigns nothing but Result is not reported, directly or through another such getter. Positive
/// controls stay reported: a getter that also writes a second field, one that also writes a global, and one that calls
/// an unguarded effectful routine.</summary>
/// <remarks>Spawned engine; index --deep, then lint-all --library-db none with both rules enabled. The unbound call
/// Foreign(..) gives the callees their `?` gap. Line numbers are found in the fixture text, so a moved line cannot hide
/// a finding; the short-circuit rule anchors at the call line, the getter rule at the property declaration. Category
/// v240fpfix246.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The two exemptions of the FPFIX24-6 slot, with positive controls.</summary>
  [TestFixture]
  [Category('v240fpfix246')]
  TDLTV240fpfix246EffectFpTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and runs both rules once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V240fpfix246Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  CT_SRC =
    'unit FpFx;'#10#10'interface'#10#10'var'#10'  GCount: Integer;'#10#10'type'#10 +
    '  TScan = class'#10'  private'#10'    FLog: Integer;'#10'    FOther: Integer;'#10 +
    '  public'#10 +
    '    function ScanNum(var P: Integer; out N: Integer): Boolean;'#10 +
    '    function ScanLog(var P: Integer): Boolean;'#10 +
    '    function ScanGlobal(var P: Integer): Boolean;'#10 +
    '    function NextTok(var P: Integer): Integer;'#10 +
    '    procedure Run(Ok: Boolean; var P: Integer);'#10 +
    '  end;'#10#10 +
    '  TLazy = class'#10'  private'#10'    FBox: TObject;'#10'    FOther: Integer;'#10'    FCount: Integer;'#10 +
    '    procedure Ensure;'#10'    procedure Touch;'#10 +
    '    function GetBox: TObject;'#10'    function GetDeep: Integer;'#10 +
    '    function GetBadField: Integer;'#10'    function GetBadGlobal: Integer;'#10'    function GetBadCall: Integer;'#10 +
    '  public'#10 +
    '    property Box: TObject read GetBox;'#10'    property Deep: Integer read GetDeep;'#10 +
    '    property BadField: Integer read GetBadField;'#10'    property BadGlobal: Integer read GetBadGlobal;'#10 +
    '    property BadCall: Integer read GetBadCall;'#10 +
    '  end;'#10#10'implementation'#10#10 +
    'function TScan.ScanNum(var P: Integer; out N: Integer): Boolean;'#10'begin'#10 +
    '  N:= Foreign(P);'#10'  P:= P + 1;'#10'  Result:= True;'#10'end;'#10#10 +
    'function TScan.ScanLog(var P: Integer): Boolean;'#10'begin'#10 +
    '  Foreign(P);'#10'  P:= P + 1;'#10'  FLog:= FLog + 1;'#10'  Result:= True;'#10'end;'#10#10 +
    'function TScan.ScanGlobal(var P: Integer): Boolean;'#10'begin'#10 +
    '  Foreign(P);'#10'  P:= P + 1;'#10'  GCount:= GCount + 1;'#10'  Result:= True;'#10'end;'#10#10 +
    'function TScan.NextTok(var P: Integer): Integer;'#10'begin'#10 +
    '  Foreign(P);'#10'  P:= P + 1;'#10'  Result:= P;'#10'end;'#10#10 +
    'procedure TScan.Run(Ok: Boolean; var P: Integer);'#10'var'#10'  N: Integer;'#10'begin'#10 +
    '  if Ok and ScanNum(P, N) then FOther:= N;'#10 +
    '  if Ok and ScanLog(P) then FOther:= 1;'#10 +
    '  if Ok and ScanGlobal(P) then FOther:= 2;'#10 +
    '  if Ok and (NextTok(P) > 0) then FOther:= 3;'#10'end;'#10#10 +
    'procedure TLazy.Ensure;'#10'begin'#10 +
    '  if not Assigned(FBox) then'#10'  begin'#10'    FBox:= TObject.Create;'#10'    FCount:= 0;'#10'  end;'#10'end;'#10#10 +
    'procedure TLazy.Touch;'#10'begin'#10'  FOther:= FOther + 1;'#10'end;'#10#10 +
    'function TLazy.GetBox: TObject;'#10'begin'#10'  Ensure;'#10'  Result:= FBox;'#10'end;'#10#10 +
    'function TLazy.GetDeep: Integer;'#10'begin'#10 +
    '  Result:= Integer(GetBox());'#10'end;'#10#10 +
    'function TLazy.GetBadField: Integer;'#10'begin'#10'  Ensure;'#10'  FOther:= FOther + 1;'#10 +
    '  Result:= FOther;'#10'end;'#10#10 +
    'function TLazy.GetBadGlobal: Integer;'#10'begin'#10'  Ensure;'#10'  GCount:= GCount + 1;'#10 +
    '  Result:= 0;'#10'end;'#10#10 +
    'function TLazy.GetBadCall: Integer;'#10'begin'#10'  Touch;'#10'  Result:= FOther;'#10'end;'#10#10'end.'#10;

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

procedure TDLTV240fpfix246EffectFpTest.SetupFixture;
const
  CSesc = 'side-effect-in-short-circuit';
  CPgwe = 'property-getter-with-effect';
  COutHead = 900; { characters of the lint output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240fpfix246');
  try
    Fx.Put('src\FpFx.pas', CT_SRC);
    var Db: string:= Fx.P('fp.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Src: TArray<string>:= Fx.Text('src\FpFx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CSesc + ',' + CPgwe]);
    var SescHits: string:= HitLines(Lint.Out, CSesc);
    var PgweHits: string:= HitLines(Lint.Out, CPgwe);
    { id, rule hits, needle, expected 1/0, what }
    var Cases: TArray<TArray<string>>:= [
      ['p1_parse_chain_silent', 'S', 'ScanNum(P, N) then', '0', 'ScanNum (Boolean, writes var P / out N only, plus a gap)'],
      ['p1_param_plus_field_fires', 'S', 'ScanLog(P) then', '1', 'ScanLog (var P + own field FLog)'],
      ['p1_param_plus_global_fires', 'S', 'ScanGlobal(P) then', '1', 'ScanGlobal (var P + global GCount)'],
      ['p1_non_boolean_fires', 'S', 'NextTok(P) > 0', '1', 'NextTok (var P, Integer result)'],
      ['p2_lazy_getter_silent', 'P', '    property Box:', '0', 'Box -> GetBox -> Ensure (lazy create)'],
      ['p2_lazy_chain_getter_silent', 'P', '    property Deep:', '0', 'Deep -> GetDeep -> GetBox -> Ensure'],
      ['p2_second_field_fires', 'P', '    property BadField:', '1', 'BadField (Ensure + FOther write)'],
      ['p2_global_fires', 'P', '    property BadGlobal:', '1', 'BadGlobal (Ensure + GCount write)'],
      ['p2_unguarded_callee_fires', 'P', '    property BadCall:', '1', 'BadCall (Touch writes FOther unguarded)']];
    for var C: TArray<string> in Cases do
    begin
      var Hits: string:= if C[1] = 'S' then SescHits else PgweHits;
      var Ln: Integer:= LineOf(Src, C[2]);
      var Hit: Boolean:= Hits.Contains(',' + IntToStr(Ln) + ',');
      FRec.Add(C[0], (Ln > 0) and (Hit = (C[3] = '1')), C[4] + (if Hit then ' flagged' else ' not flagged') +
        ' (line ' + IntToStr(Ln) + '), hits ' + Hits + ' out ' + Copy(Lint.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240fpfix246EffectFpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240fpfix246EffectFpTest.V240fpfix246Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V240fpfix246Check', ['index', 'p1_parse_chain_silent', 'p1_param_plus_field_fires',
    'p1_param_plus_global_fires', 'p1_non_boolean_fires', 'p2_lazy_getter_silent', 'p2_lazy_chain_getter_silent',
    'p2_second_field_fires', 'p2_global_fires', 'p2_unguarded_callee_fires']);
  TDUnitX.RegisterTestFixture(TDLTV240fpfix246EffectFpTest);

end.
