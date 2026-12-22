unit DLT.V230memoex23.MemoChain;

/// <summary>2.3 MEMOEX23: side-effect-in-short-circuit exempts a callee whose every effect is a MEMO -- a write to
/// cache state the routine itself tests before it writes -- reached directly or through a chain of callees that are
/// proven pure or memos themselves (the NamedChild -> ListsOf lazy-cache shape). A memo that ALSO writes another
/// global, a chain that also writes a global, a memo whose cache-miss path calls an effectful routine, and a guarded
/// counter (the write reads its own target) all stay reported.</summary>
/// <remarks>Spawned engine; index --deep, then lint-all --library-db none. Line numbers are found in the fixture
/// text, so a moved line cannot hide a finding. The runs happen once, in the fixture set-up; category
/// v230memoex23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The memo-chain exemption of side-effect-in-short-circuit, with its positive controls.</summary>
  [TestFixture]
  [Category('v230memoex23')]
  TDLTV230memoex23MemoChainTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and runs the rule once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V230memoex23Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  MX_SRC =
    'unit MxFx;'#10#10'interface'#10#10 +
    'function ListsOf(AKey: Integer): Boolean;'#10 +
    'function NamedChild(AIdx: Integer): Boolean;'#10 +
    'function MemoPlusGlobal(AKey: Integer): Boolean;'#10 +
    'function ChainPlusGlobal(AIdx: Integer): Boolean;'#10 +
    'function MemoCallsEffect(AKey: Integer): Boolean;'#10 +
    'function GuardedCounter(AKey: Integer): Boolean;'#10 +
    'procedure Run(AIdx: Integer);'#10#10'implementation'#10#10 +
    'var'#10'  GLastKey: Integer;'#10'  GLastVal: Boolean;'#10'  GOther: Integer;'#10'  GCount: Integer;'#10 +
    '  GKey2: Integer;'#10'  GVal2: Boolean;'#10#10 +
    'function ListsOf(AKey: Integer): Boolean;'#10'begin'#10 +
    '  if GLastKey = AKey then Exit(GLastVal);'#10 +
    '  GLastVal:= AKey > 7;'#10'  GLastKey:= AKey;'#10'  Result:= GLastVal;'#10'end;'#10#10 +
    'function NamedChild(AIdx: Integer): Boolean;'#10'begin'#10 +
    '  Result:= ListsOf(AIdx);'#10'end;'#10#10 +
    'function MemoPlusGlobal(AKey: Integer): Boolean;'#10'begin'#10 +
    '  if GKey2 = AKey then Exit(GVal2);'#10 +
    '  GVal2:= AKey > 3;'#10'  GKey2:= AKey;'#10'  GOther:= AKey;'#10'  Result:= GVal2;'#10'end;'#10#10 +
    'function ChainPlusGlobal(AIdx: Integer): Boolean;'#10'begin'#10 +
    '  Result:= ListsOf(AIdx);'#10'  GOther:= AIdx;'#10'end;'#10#10 +
    'procedure Touch(AKey: Integer);'#10'begin'#10'  GOther:= AKey;'#10'end;'#10#10 +
    'function MemoCallsEffect(AKey: Integer): Boolean;'#10'begin'#10 +
    '  if GKey2 = AKey then Exit(GVal2);'#10 +
    '  Touch(AKey);'#10'  GVal2:= AKey > 5;'#10'  GKey2:= AKey;'#10'  Result:= GVal2;'#10'end;'#10#10 +
    'function GuardedCounter(AKey: Integer): Boolean;'#10'begin'#10 +
    '  if GCount < AKey then GCount:= GCount + 1;'#10'  Result:= GCount > 2;'#10'end;'#10#10 +
    'procedure Run(AIdx: Integer);'#10'begin'#10 +
    '  if (AIdx > 0) and NamedChild(AIdx) then Exit;'#10 +
    '  if (AIdx > 1) and ListsOf(AIdx) then Exit;'#10 +
    '  if (AIdx > 2) and MemoPlusGlobal(AIdx) then Exit;'#10 +
    '  if (AIdx > 3) and ChainPlusGlobal(AIdx) then Exit;'#10 +
    '  if (AIdx > 4) and MemoCallsEffect(AIdx) then Exit;'#10 +
    '  if (AIdx > 5) and GuardedCounter(AIdx) then Exit;'#10'end;'#10#10'end.'#10;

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

procedure TDLTV230memoex23MemoChainTest.SetupFixture;
const
  CRule = 'side-effect-in-short-circuit';
  COutHead = 600; { characters of the lint output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v230memoex23');
  try
    Fx.Put('src\MxFx.pas', MX_SRC);
    var Db: string:= Fx.P('mx.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Src: TArray<string>:= Fx.Text('src\MxFx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CRule]);
    var Hits: string:= HitLines(Lint.Out, CRule);
    var Cases: TArray<TArray<string>>:= [
      ['chain_namedchild_silent', 'and NamedChild(AIdx)', '0', 'NamedChild (only calls the ListsOf memo)'],
      ['memo_direct_silent', 'and ListsOf(AIdx)', '0', 'ListsOf (writes only the state its early exit tests)'],
      ['memo_plus_global_fires', 'and MemoPlusGlobal(AIdx)', '1', 'MemoPlusGlobal (memo + a GOther write)'],
      ['chain_plus_global_fires', 'and ChainPlusGlobal(AIdx)', '1', 'ChainPlusGlobal (calls the memo + writes GOther)'],
      ['memo_calls_effect_fires', 'and MemoCallsEffect(AIdx)', '1', 'MemoCallsEffect (memo whose miss path calls Touch)'],
      ['guarded_counter_fires', 'and GuardedCounter(AIdx)', '1', 'GuardedCounter (guarded write reads its own target)']];
    for var C: TArray<string> in Cases do
    begin
      var Ln: Integer:= LineOf(Src, C[1]);
      var Hit: Boolean:= Hits.Contains(',' + IntToStr(Ln) + ',');
      FRec.Add(C[0], Hit = (C[2] = '1'), C[3] + (if Hit then ' flagged' else ' not flagged') + ' (line ' +
        IntToStr(Ln) + '), hits ' + Hits + ' out ' + Copy(Lint.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV230memoex23MemoChainTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV230memoex23MemoChainTest.V230memoex23Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V230memoex23Check', ['index', 'chain_namedchild_silent', 'memo_direct_silent',
    'memo_plus_global_fires', 'chain_plus_global_fires', 'memo_calls_effect_fires', 'guarded_counter_fires']);
  TDUnitX.RegisterTestFixture(TDLTV230memoex23MemoChainTest);

end.
