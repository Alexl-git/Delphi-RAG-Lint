unit DLT.T4ds3.LintRuleCacheStoreRules;

/// <summary>Twin of run_lint_rule_cache_store_rules.ps1: the two whole-store project rules enum-ordinal-persisted and dfm-event-handler-missing are served from the `lint &lt;file&gt;` rule cache, not recomputed per call: the fixture fires with the cache off (C0), cache off / filling run / hit give identical findings (C1), the cache file holds both rules (C2), the second run is a rule-cache HIT under DRAGLINT_PROFILE (C3) and pinning every enum value then reindexing makes the finding disappear with no stale cache entry winning (C4).</summary>
/// <remarks>All 11 checks (1:1). Fixture tests\lint-project\enum-ordinal-persisted\uEnumPersist.pas of the tree, copied byte for byte. DRAGLINT_RULE_CACHE_DIR points at a scratch folder for every call; DRAGLINT_RULE_CACHE=0 / DRAGLINT_PROFILE=1 are set for single calls only (TT43.GoEnvs). Spawned engine. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_rule_cache_store_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3LintRuleCacheStoreRulesTest = class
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
    procedure T1LintRuleCacheStoreRulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4ds3.Common;

/// <summary>The findings of a `lint --json` answer as rule|line|col|message, sorted.</summary>
function RowsOf(const pStdout: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    var B: Integer:= pStdout.IndexOf('[');
    var J: TJSONValue:= (if B < 0 then nil else TJSONObject.ParseJSONValue(pStdout.Substring(B)));
    try
      if J is TJSONArray then
        for var V: TJSONValue in TJSONArray(J) do
          L.Add(Format('%s|%s|%s|%s', [C4Str(V, 'rule'), C4Str(V, 'start_line'), C4Str(V, 'start_col'), C4Str(V, 'message')]));
    finally
      J.Free;
    end;
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

/// <summary>How many rows start with a rule id.</summary>
function CountRule(const pRows: TArray<string>; const pRule: string): Integer;
begin
  Result:= 0;
  for var R: string in pRows do
    if R.StartsWith(pRule + '|') then
      Inc(Result);
end;

procedure TDLT4ds3LintRuleCacheStoreRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3rulecache');
  try
    var Src: string:= Fx.P('src');
    var Cache: string:= Fx.P('cache');
    TDirectory.CreateDirectory(Src);
    TDirectory.CreateDirectory(Cache);
    var Unit1: string:= TPath.Combine(Src, 'uEnumPersist.pas');
    TFile.Copy(TDLPaths.Repo('tests\lint-project\enum-ordinal-persisted\uEnumPersist.pas'), Unit1);
    var Db: string:= Fx.P('fx.sqlite');
    var CacheEnv: string:= 'DRAGLINT_RULE_CACHE_DIR=' + Cache;
    var Lint: TFunc<TArray<string>, TDLProcResult>:=
      function(pEnv: TArray<string>): TDLProcResult
      begin
        var E: TArray<string>:= [CacheEnv];
        E:= E + pEnv;
        Result:= TT43.GoEnvs(Fx, E, ['lint', Unit1, '--db', Db, '--json']);
      end;
    var Ix:= TT43.GoEnvs(Fx, [CacheEnv], ['index', Src, '--db', Db]);
    FRec.Add('index exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    for var F: string in TDirectory.GetFiles(Cache) do
      TFile.Delete(F);
    var Off: TArray<string>:= RowsOf(Lint(['DRAGLINT_RULE_CACHE=0']).StdOut);
    var Eop: Integer:= CountRule(Off, 'enum-ordinal-persisted');
    FRec.Add('C0  positive control: enum-ordinal-persisted fires with the cache off', Eop >= 1, 'rows=' + IntToStr(Length(Off)));
    FRec.Add('C0  cache off writes nothing', Length(TDirectory.GetFiles(Cache)) = 0);
    var Fill: TArray<string>:= RowsOf(Lint([]).StdOut);
    var HitErr: string:= Lint(['DRAGLINT_PROFILE=1']).StdErr;
    var Hit: TArray<string>:= RowsOf(Lint([]).StdOut);
    FRec.Add('C1  parity: cache off == filling run', string.Join(#10, Off) = string.Join(#10, Fill), Format('off=%d fill=%d', [Length(Off), Length(Fill)]));
    FRec.Add('C1  parity: cache off == hit', string.Join(#10, Off) = string.Join(#10, Hit), Format('off=%d hit=%d', [Length(Off), Length(Hit)]));
    var Cf: TArray<string>:= TDirectory.GetFiles(Cache, 'rules-*.json');
    var Held: string:= '';
    if Length(Cf) = 1 then
    begin
      var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Cf[0]));
      try
        var Rs: TJSONValue:= (if J = nil then nil else J.FindValue('rules'));
        if Rs is TJSONArray then
          for var V: TJSONValue in TJSONArray(Rs) do
            Held:= Held + ',' + V.Value + ',';
      finally
        J.Free;
      end;
    end;
    FRec.Add('C2  one cache file written', Length(Cf) = 1, 'files=' + IntToStr(Length(Cf)));
    FRec.Add('C2  the cache holds enum-ordinal-persisted', Held.Contains(',enum-ordinal-persisted,'), 'holds: ' + Held);
    FRec.Add('C2  the cache holds dfm-event-handler-missing', Held.Contains(',dfm-event-handler-missing,'), 'holds: ' + Held);
    FRec.Add('C3  second run is a rule-cache HIT', TT43.Rx(HitErr, 'rule-cache: hit'), HitErr);
    var Txt: string:= TFile.ReadAllText(Unit1);
    var Pinned: string:= Txt;
    for var M: TMatch in TRegEx.Matches(Txt, '\(([A-Za-z_]\w*(\s*,\s*[A-Za-z_]\w*)+)\)\s*;') do
    begin
      var Vals: TArray<string>:= TRegEx.Split(M.Groups[1].Value, '\s*,\s*');
      var NewText: string:= '';
      for var I: Integer:= 0 to High(Vals) do
        NewText:= NewText + (if I = 0 then '' else ', ') + Vals[I] + ' = ' + IntToStr(I);
      Pinned:= Pinned.Replace(M.Value, '(' + NewText + ');');
    end;
    TFile.WriteAllText(Unit1, Pinned, TEncoding.ASCII);
    TT43.GoEnvs(Fx, [CacheEnv], ['index', Src, '--db', Db]);
    var After: TArray<string>:= RowsOf(Lint([]).StdOut);
    var AfterOff: TArray<string>:= RowsOf(Lint(['DRAGLINT_RULE_CACHE=0']).StdOut);
    var Now0: Integer:= CountRule(AfterOff, 'enum-ordinal-persisted');
    FRec.Add('C4  pinned enums: enum-ordinal-persisted gone with the cache off (control)', Now0 < Eop, Format('before=%d after=%d', [Eop, Now0]));
    FRec.Add('C4  cached run == live run after the edit (no stale entry)', string.Join(#10, After) = string.Join(#10, AfterOff),
      Format('cached=%d live=%d', [Length(After), Length(AfterOff)]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3LintRuleCacheStoreRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3LintRuleCacheStoreRulesTest.T1LintRuleCacheStoreRulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintRuleCacheStoreRulesCheck', ['index exits 0', 'C0  positive control: enum-ordinal-persisted fires with the cache off', 'C0  cache off writes nothing',
    'C1  parity: cache off == filling run', 'C1  parity: cache off == hit', 'C2  one cache file written', 'C2  the cache holds enum-ordinal-persisted',
    'C2  the cache holds dfm-event-handler-missing', 'C3  second run is a rule-cache HIT', 'C4  pinned enums: enum-ordinal-persisted gone with the cache off (control)',
    'C4  cached run == live run after the edit (no stale entry)']);
  TDUnitX.RegisterTestFixture(TDLT4ds3LintRuleCacheStoreRulesTest);

end.
