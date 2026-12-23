unit DLT.V240purityg24.MemoCache;

/// <summary>2.4 PURITYG24: the purity stage scored TreeSitter.ListsOf 'g,?' because it fills a per-thread
/// last-tree memo (threadvars written only by ListsOf itself), and every TTSNode helper above it (NamedChild,
/// Parent, Child, Strip ...) inherited the 'g' -- 1288 of 1824 side-effect-in-short-circuit hits on DL itself.
/// A write to a routine-private memo cache is not a global effect: the variable is declared in the implementation
/// section of the routine's own unit, every reference to it in that file lies in this one routine, and the routine
/// reads it in a cache hit `... then Exit(&lt;expr reading a private memo variable&gt;)` on a line before its first
/// write. Positive controls stay 'g' and stay reported: a guarded global that another routine reads (shared), the
/// same memo shape on interface-section variables (other units can see them), and a private counter whose early
/// exit returns a literal instead of a cached value.</summary>
/// <remarks>Spawned engine; index --deep, the stored effect_summary read back with sql, then lint-all
/// --library-db none with side-effect-in-short-circuit. Line numbers come from the fixture text. Category
/// v240purityg24. The unbound call Foreign(K) gives every routine a '?' gap, as ListsOf has one, so the rule's own
/// memo-chain exemption (no '?' allowed) does not hide the purity verdict.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The memo-cache purity exemption, with positive controls.</summary>
  [TestFixture]
  [Category('v240purityg24')]
  TDLTV240purityg24MemoCacheTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, reads the summaries and runs the rule once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V240purityg24Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  CT_SRC =
    'unit PgFx;'#10#10'interface'#10#10'var'#10'  GPubKey: Integer;'#10'  GPubVal: Integer;'#10#10 +
    'function Lookup(K: Integer): Integer;'#10 +
    'function LookupPub(K: Integer): Integer;'#10 +
    'function Wrap(K: Integer): Boolean;'#10 +
    'function Bump(K: Integer): Boolean;'#10 +
    'function Peek: Integer;'#10 +
    'function Limit(K: Integer): Boolean;'#10 +
    'procedure Run(Ok: Boolean; K: Integer);'#10#10 +
    'implementation'#10#10 +
    'var'#10'  GShared: Integer;'#10'  GCounter: Integer;'#10#10 +
    'threadvar'#10'  TLastKey: Integer;'#10'  TLastVal: Integer;'#10#10 +
    'function Compute(K: Integer): Integer;'#10'begin'#10'  Result:= K * 2 + 1;'#10'end;'#10#10 +
    'function Lookup(K: Integer): Integer;'#10'begin'#10 +
    '  if (TLastKey = K) and (TLastVal <> 0) then Exit(TLastVal);'#10 +
    '  Foreign(K);'#10'  Result:= Compute(K);'#10'  TLastKey:= K;'#10'  TLastVal:= Result;'#10'end;'#10#10 +
    'function LookupPub(K: Integer): Integer;'#10'begin'#10 +
    '  if (GPubKey = K) and (GPubVal <> 0) then Exit(GPubVal);'#10 +
    '  Foreign(K);'#10'  Result:= Compute(K);'#10'  GPubKey:= K;'#10'  GPubVal:= Result;'#10'end;'#10#10 +
    'function Wrap(K: Integer): Boolean;'#10'begin'#10'  Result:= Lookup(K) > 0;'#10'end;'#10#10 +
    'function Bump(K: Integer): Boolean;'#10'begin'#10 +
    '  if GShared = K then Exit(GShared > 0);'#10 +
    '  Foreign(K);'#10'  GShared:= K;'#10'  Result:= True;'#10'end;'#10#10 +
    'function Peek: Integer;'#10'begin'#10'  Result:= GShared;'#10'end;'#10#10 +
    'function Limit(K: Integer): Boolean;'#10'begin'#10 +
    '  if GCounter > K then Exit(False);'#10 +
    '  Foreign(K);'#10'  GCounter:= GCounter + 1;'#10'  Result:= True;'#10'end;'#10#10 +
    'procedure Run(Ok: Boolean; K: Integer);'#10'var'#10'  X: Integer;'#10'begin'#10'  X:= 0;'#10 +
    '  if Ok and (Lookup(K) > 0) then X:= 1;'#10 +
    '  if Ok and Wrap(K) then X:= 2;'#10 +
    '  if Ok and (LookupPub(K) > 0) then X:= 3;'#10 +
    '  if Ok and Bump(K) then X:= 4;'#10 +
    '  if Ok and Limit(K) then X:= 5;'#10 +
    '  if X > 0 then X:= 0;'#10'end;'#10#10'end.'#10;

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

procedure TDLTV240purityg24MemoCacheTest.SetupFixture;
const
  CSesc = 'side-effect-in-short-circuit';
  COutHead = 900; { characters of the lint output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240purityg24');
  try
    Fx.Put('src\PgFx.pas', CT_SRC);
    var Db: string:= Fx.P('pg.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Q: TC4Res:= Fx.Run(['sql', '--db', Db, '--query',
      'SELECT s.name || ''='' || COALESCE(f.effect_summary, '''') AS row FROM symbol_facts f ' +
      'JOIN symbols s ON s.id = f.symbol_id WHERE s.kind = ''function'' ORDER BY s.name']);
    { id, routine, expected 'g' in its summary 1/0 }
    var Sums: TArray<TArray<string>>:= [
      ['sum_memo_threadvar_not_global', 'Lookup', '0'],
      ['sum_memo_chain_not_global', 'Wrap', '0'],
      ['sum_interface_memo_global', 'LookupPub', '1'],
      ['sum_shared_global_global', 'Bump', '1'],
      ['sum_private_counter_global', 'Limit', '1']];
    for var C: TArray<string> in Sums do
    begin
      var S: string:= SummaryOf(Q.Out, C[1]);
      var HasG: Boolean:= (',' + S + ',').Contains(',g,');
      FRec.Add(C[0], (S <> '#') and (HasG = (C[2] = '1')), C[1] + ' effect_summary ''' + S + ''' sql out ' +
        Copy(Q.Out, 1, COutHead));
    end;
    var Src: TArray<string>:= Fx.Text('src\PgFx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CSesc]);
    var Hits: string:= HitLines(Lint.Out, CSesc);
    { id, needle, expected 1/0, what }
    var Cases: TArray<TArray<string>>:= [
      ['sesc_memo_silent', '(Lookup(K) > 0) then', '0', 'Lookup (private threadvar memo)'],
      ['sesc_memo_chain_silent', 'Wrap(K) then', '0', 'Wrap -> Lookup'],
      ['sesc_interface_memo_fires', '(LookupPub(K) > 0) then', '1', 'LookupPub (interface-section memo)'],
      ['sesc_shared_global_fires', 'Bump(K) then', '1', 'Bump (GShared also read by Peek)'],
      ['sesc_private_counter_fires', 'Limit(K) then', '1', 'Limit (private counter, Exit(False))']];
    for var C: TArray<string> in Cases do
    begin
      var Ln: Integer:= LineOf(Src, C[1]);
      var Hit: Boolean:= Hits.Contains(',' + IntToStr(Ln) + ',');
      FRec.Add(C[0], (Ln > 0) and (Hit = (C[2] = '1')), C[3] + (if Hit then ' flagged' else ' not flagged') +
        ' (line ' + IntToStr(Ln) + '), hits ' + Hits + ' out ' + Copy(Lint.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240purityg24MemoCacheTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240purityg24MemoCacheTest.V240purityg24Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V240purityg24Check', ['index', 'sum_memo_threadvar_not_global', 'sum_memo_chain_not_global',
    'sum_interface_memo_global', 'sum_shared_global_global', 'sum_private_counter_global', 'sesc_memo_silent',
    'sesc_memo_chain_silent', 'sesc_interface_memo_fires', 'sesc_shared_global_fires', 'sesc_private_counter_fires']);
  TDUnitX.RegisterTestFixture(TDLTV240purityg24MemoCacheTest);

end.
