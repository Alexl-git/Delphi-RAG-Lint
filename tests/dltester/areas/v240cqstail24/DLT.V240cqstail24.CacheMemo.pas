unit DLT.V240cqstail24.CacheMemo;

/// <summary>2.4 CQSTAIL24: query-name-with-effect stops reporting a keyed CACHE memo -- a query whose only change is
/// an insert (Add / AddOrSetValue / TryAdd) into its own cache field, under a guard that probes the same field for
/// the same key (TryGetValue / ContainsKey, the insert on the key-absent side), with an insert that does not read the
/// cache and an answer read back from the cache (TryGetValue into Result, or Result / Exit reading the field). The
/// insert and probe calls on that field are not followed into the cache class. Positive controls stay reported: the
/// cache plus an unguarded write of another field, an insert under another key than the probe, an insert no probe
/// guards, the cache plus a Clear of it, an insert on the key-present side, and a probe whose out argument is a
/// field. A build-once fill is a memo too: inserts into a container created earlier under the same guard that tests it
/// (if FSet = nil then begin FSet:= ..Create; FSet.Add(..)); a fill after that guard (every call) is reported,
/// and so is a container mutator (Clear, Remove, ...) on a non-local even when its callee stores no effect (a library
/// Clear in a DB without the library).</summary>
/// <remarks>Spawned engine; index --deep, then lint-all --library-db none with the rule enabled. The cache class is
/// declared in the fixture, so its Add / TryGetValue carry stored effects (with no library attached a TDictionary
/// call is a binding gap and never fires). Line numbers are found in the fixture text, so a moved line cannot hide a
/// finding; the rule anchors at the declaration. Category v240cqstail24.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The keyed-cache exemption of query-name-with-effect, with positive controls.</summary>
  [TestFixture]
  [Category('v240cqstail24')]
  TDLTV240cqstail24CacheMemoTest = class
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
    procedure V240cqstail24Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  CT_SRC =
    'unit CtFx;'#10#10'interface'#10#10'type'#10 +
    '  TStrCache = class'#10'  private'#10 +
    '    FKeys: array of string;'#10'    FVals: array of Integer;'#10'    FCount: Integer;'#10 +
    '  public'#10 +
    '    function TryGetValue(const AKey: string; out AValue: Integer): Boolean;'#10 +
    '    function ContainsKey(const AKey: string): Boolean;'#10 +
    '    function Get(const AKey: string): Integer;'#10 +
    '    procedure Add(const AKey: string; AValue: Integer);'#10 +
    '    procedure Clear;'#10 +
    '  end;'#10#10 +
    '  TBag = class'#10'  private'#10'    FN: Integer;'#10'  public'#10 +
    '    procedure Clear;'#10'    function ContainsKey(const AKey: string): Boolean;'#10 +
    '    function Get(const AKey: string): Integer;'#10'    procedure Add(const AKey: string; AValue: Integer);'#10 +
    '  end;'#10#10 +
    '  TOwner = class'#10'  private'#10 +
    '    FCache: TStrCache;'#10'    FLog: TStrCache;'#10'    FSet: TStrCache;'#10'    FBag: TBag;'#10'    FLast: string;'#10'    FHit: Integer;'#10 +
    '    function Compute(const AKey: string): Integer;'#10 +
    '  public'#10 +
    '    function GetCached(const AKey: string): Integer;'#10 +
    '    function GetCachedIf(const AKey: string): Integer;'#10 +
    '    function GetCachedPlusField(const AKey: string): Integer;'#10 +
    '    function GetOtherKey(const AKey: string): Integer;'#10 +
    '    function GetUnguarded(const AKey: string): Integer;'#10 +
    '    function GetCleared(const AKey: string): Integer;'#10 +
    '    function GetWrongBranch(const AKey: string): Integer;'#10 +
    '    function GetProbeIntoField(const AKey: string): Integer;'#10 +
    '    function GetBuiltOnce(const AKey: string): Integer;'#10 +
    '    function GetFillEveryCall(const AKey: string): Integer;'#10 +
    '    function GetBagCleared(const AKey: string): Integer;'#10 +
    '  end;'#10#10'implementation'#10#10 +
    'function TStrCache.TryGetValue(const AKey: string; out AValue: Integer): Boolean;'#10'begin'#10 +
    '  AValue:= 0;'#10 +
    '  for var I:= 0 to FCount - 1 do'#10 +
    '    if FKeys[I] = AKey then'#10'    begin'#10'      AValue:= FVals[I];'#10'      Exit(True);'#10'    end;'#10 +
    '  Result:= False;'#10'end;'#10#10 +
    'function TStrCache.ContainsKey(const AKey: string): Boolean;'#10'var'#10'  V: Integer;'#10'begin'#10 +
    '  Result:= TryGetValue(AKey, V);'#10'end;'#10#10 +
    'function TStrCache.Get(const AKey: string): Integer;'#10'begin'#10 +
    '  TryGetValue(AKey, Result);'#10'end;'#10#10 +
    'procedure TStrCache.Add(const AKey: string; AValue: Integer);'#10'begin'#10 +
    '  SetLength(FKeys, FCount + 1);'#10'  SetLength(FVals, FCount + 1);'#10 +
    '  FKeys[FCount]:= AKey;'#10'  FVals[FCount]:= AValue;'#10'  FCount:= FCount + 1;'#10'end;'#10#10 +
    'procedure TStrCache.Clear;'#10'begin'#10'  FCount:= 0;'#10'end;'#10#10 +
    'procedure TBag.Clear;'#10'begin'#10'end;'#10#10 +
    'function TBag.ContainsKey(const AKey: string): Boolean;'#10'begin'#10'  Result:= AKey = '''';'#10'end;'#10#10 +
    'function TBag.Get(const AKey: string): Integer;'#10'begin'#10'  Result:= Length(AKey);'#10'end;'#10#10 +
    'procedure TBag.Add(const AKey: string; AValue: Integer);'#10'begin'#10'  FN:= AValue;'#10'end;'#10#10 +
    'function TOwner.Compute(const AKey: string): Integer;'#10'begin'#10 +
    '  Result:= Length(AKey);'#10'end;'#10#10 +
    'function TOwner.GetCached(const AKey: string): Integer;'#10'begin'#10 +
    '  if FCache.TryGetValue(AKey, Result) then Exit;'#10 +
    '  Result:= Compute(AKey);'#10'  FCache.Add(AKey, Result);'#10'end;'#10#10 +
    'function TOwner.GetCachedIf(const AKey: string): Integer;'#10'begin'#10 +
    '  if not FCache.ContainsKey(AKey) then'#10'    FCache.Add(AKey, Compute(AKey));'#10 +
    '  Result:= FCache.Get(AKey);'#10'end;'#10#10 +
    'function TOwner.GetCachedPlusField(const AKey: string): Integer;'#10'begin'#10 +
    '  if FCache.TryGetValue(AKey, Result) then Exit;'#10 +
    '  Result:= Compute(AKey);'#10'  FCache.Add(AKey, Result);'#10'  FLast:= AKey;'#10'end;'#10#10 +
    'function TOwner.GetOtherKey(const AKey: string): Integer;'#10'begin'#10 +
    '  if FCache.TryGetValue(AKey, Result) then Exit;'#10 +
    '  Result:= Compute(AKey);'#10'  FCache.Add(''x'' + AKey, Result);'#10'end;'#10#10 +
    'function TOwner.GetUnguarded(const AKey: string): Integer;'#10'begin'#10 +
    '  FLog.Add(AKey, 1);'#10'  Result:= Compute(AKey);'#10'end;'#10#10 +
    'function TOwner.GetCleared(const AKey: string): Integer;'#10'begin'#10 +
    '  if FCache.TryGetValue(AKey, Result) then Exit;'#10'  FCache.Clear;'#10 +
    '  Result:= Compute(AKey);'#10'  FCache.Add(AKey, Result);'#10'end;'#10#10 +
    'function TOwner.GetWrongBranch(const AKey: string): Integer;'#10'begin'#10 +
    '  if FCache.ContainsKey(AKey) then'#10'    FCache.Add(AKey, Compute(AKey));'#10 +
    '  Result:= FCache.Get(AKey);'#10'end;'#10#10 +
    'function TOwner.GetProbeIntoField(const AKey: string): Integer;'#10'begin'#10 +
    '  if FCache.TryGetValue(AKey, FHit) then Exit(FCache.Get(AKey));'#10 +
    '  Result:= Compute(AKey);'#10'  FCache.Add(AKey, Result);'#10'end;'#10#10 +
    'function TOwner.GetBuiltOnce(const AKey: string): Integer;'#10'begin'#10 +
    '  if FSet = nil then'#10'  begin'#10'    FSet:= TStrCache.Create;'#10'    FSet.Add(''a'', 1);'#10'  end;'#10 +
    '  Result:= FSet.Get(AKey);'#10'end;'#10#10 +
    'function TOwner.GetFillEveryCall(const AKey: string): Integer;'#10'begin'#10 +
    '  if FSet = nil then FSet:= TStrCache.Create;'#10'  FSet.Add(AKey, 1);'#10 +
    '  Result:= FSet.Get(AKey);'#10'end;'#10#10 +
    'function TOwner.GetBagCleared(const AKey: string): Integer;'#10'begin'#10'  FBag.Clear;'#10 +
    '  if not FBag.ContainsKey(AKey) then FBag.Add(AKey, 1);'#10'  Result:= FBag.Get(AKey);'#10'end;'#10#10'end.'#10;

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

procedure TDLTV240cqstail24CacheMemoTest.SetupFixture;
const
  CQnwe = 'query-name-with-effect';
  COutHead = 900; { characters of the lint output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240cqstail24');
  try
    Fx.Put('src\CtFx.pas', CT_SRC);
    var Db: string:= Fx.P('ct.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Src: TArray<string>:= Fx.Text('src\CtFx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CQnwe]);
    { id, declaration needle, expected 1/0, what }
    var Cases: TArray<TArray<string>>:= [
      ['cache_exit_probe_silent', '    function GetCached(', '0', 'GetCached (TryGetValue exit guard + Add, same key)'],
      ['cache_if_probe_silent', '    function GetCachedIf(', '0', 'GetCachedIf (if not ContainsKey then Add, same key)'],
      ['cache_plus_field_fires', '    function GetCachedPlusField(', '1', 'GetCachedPlusField (cache + FLast write)'],
      ['cache_other_key_fires', '    function GetOtherKey(', '1', 'GetOtherKey (probe AKey, insert ''x'' + AKey)'],
      ['cache_unguarded_fires', '    function GetUnguarded(', '1', 'GetUnguarded (FLog.Add, no probe)'],
      { turned round in 2.9: emptying the dictionary of answers on a miss changes no answer (IsMemoLookup); cache_bag_cleared_fires keeps the case that does }
      ['cache_cleared_silent', '    function GetCleared(', '0', 'GetCleared (cache + FCache.Clear on a miss)'],
      ['cache_wrong_branch_fires', '    function GetWrongBranch(', '1', 'GetWrongBranch (insert where the key is present)'],
      ['cache_probe_into_field_fires', '    function GetProbeIntoField(', '1', 'GetProbeIntoField (TryGetValue out FHit)'],
      ['cache_built_once_silent', '    function GetBuiltOnce(', '0', 'GetBuiltOnce (Create + fill under if FSet = nil)'],
      ['cache_fill_every_call_fires', '    function GetFillEveryCall(', '1', 'GetFillEveryCall (Add after the create guard)'],
      ['cache_bag_cleared_fires', '    function GetBagCleared(', '1', 'GetBagCleared (FBag.Clear whose callee stores no effect, as a library Clear)']];
    for var C: TArray<string> in Cases do
    begin
      var Hits: string:= HitLines(Lint.Out, CQnwe);
      var Ln: Integer:= LineOf(Src, C[1]);
      var Hit: Boolean:= Hits.Contains(',' + IntToStr(Ln) + ',');
      FRec.Add(C[0], (Ln > 0) and (Hit = (C[2] = '1')), C[3] + (if Hit then ' flagged' else ' not flagged') +
        ' (line ' + IntToStr(Ln) + '), hits ' + Hits + ' out ' + Copy(Lint.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240cqstail24CacheMemoTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240cqstail24CacheMemoTest.V240cqstail24Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V240cqstail24Check', ['index', 'cache_exit_probe_silent', 'cache_if_probe_silent',
    'cache_plus_field_fires', 'cache_other_key_fires', 'cache_unguarded_fires', 'cache_cleared_silent',
    'cache_wrong_branch_fires', 'cache_probe_into_field_fires', 'cache_built_once_silent', 'cache_fill_every_call_fires',
    'cache_bag_cleared_fires']);
  TDUnitX.RegisterTestFixture(TDLTV240cqstail24CacheMemoTest);

end.
