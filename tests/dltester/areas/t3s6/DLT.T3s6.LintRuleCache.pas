unit DLT.T3s6.LintRuleCache;

/// <summary>Twin of run_lint_rule_cache.ps1: the whole-graph rule cache for `lint &lt;file&gt; --db` (spec 2026-10-14-whole-graph-rule-cache, AC1-AC16). circular-uses, enum-helper-separate-units and duplicate-global-decl read only the indexes, so a single-file lint serves them from a cache keyed on the index files' size + last-write time (project AND library) and the engine; the cache must never answer differently from a live run.</summary>
/// <remarks>Cases: C0 controls (the fixture triggers each cached rule), C1 parity (cache off = filling run = cached hit, per unit), C2 miss then hit, C3 index --project warms the cache and the broken cycle is gone, C4 a one-file index does not warm (miss, the cycle is back), C5 the warm line, C6 a library change misses, C7 a corrupt cache file is a miss and is rewritten, C8 DRAGLINT_RULE_CACHE=0 writes nothing, C9 a dl:ok repeated-type-switch marker is accounted and the cache never holds that rule, C10 a --rule run never writes a partial entry, C11 a partial entry is topped up (other rules carried), C12 a run needing none of the cached rules writes nothing, C13 the cache lives outside the indexes (both index files byte-identical).
/// One test per runner Check (the runner's "C1 unit -- cached findings == cache-off findings (N)" ids carry the finding count in the id; the twin keeps the unit name and puts the count in the failure detail). The cache directory is DRAGLINT_RULE_CACHE_DIR inside the scratch folder; DRAGLINT_PROFILE=1 is set around ONE spawned lint call, DRAGLINT_RULE_CACHE=0 around the C8 loop; all three variables are cleared in a finally. The library index is a tiny fixture index passed with --library-db (no run touches a real one). The rule definitions come from the repository's rules folder (--rules-dir). Every engine call is a SPAWNED engine: the cache state is a fresh-process fact. Category t3s6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_rule_cache.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s6')]
  TDLT3s6LintRuleCacheTest = class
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
    procedure T1RuleCacheCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.DateUtils,
  System.Diagnostics,
  System.Hash,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

type
  /// <summary>One finding of a lint --json run with every column the runner compares.</summary>
  TRcRow = record
    /// <summary>Rule id.</summary>
    Rule: string;
    /// <summary>Severity.</summary>
    Sev: string;
    /// <summary>File path as printed.</summary>
    FilePath: string;
    /// <summary>Message.</summary>
    Msg: string;
    /// <summary>Start line.</summary>
    Line: Integer;
    /// <summary>Start column.</summary>
    Col: Integer;
  end;

  /// <summary>One single-file lint run: findings and the DRAGLINT_PROFILE stderr text.</summary>
  TRcRun = record
    /// <summary>The findings (stdout).</summary>
    Rows: TArray<TRcRow>;
    /// <summary>The stderr text, holding the "rule-cache:" profile lines.</summary>
    Prof: string;
  end;

  /// <summary>The scratch project of the runner and its helpers (LintOne, CacheFiles, Clear-Cache, CacheState, Tuples).</summary>
  TRc = class
  strict private
    FFx: TC4Fx;
    FProj: string;
    FDb: string;
    FLib: string;
    FRules: string;
    FCache: string;
  public
    /// <summary>Makes the helper over a scratch fixture.</summary>
    /// <param name="pFx">Scratch folder.</param>
    /// <param name="pProj">Project folder.</param>
    /// <param name="pDb">Project index.</param>
    /// <param name="pLib">Library index.</param>
    /// <param name="pRules">Rules folder.</param>
    /// <param name="pCache">Cache folder.</param>
    constructor Create(pFx: TC4Fx; const pProj, pDb, pLib, pRules, pCache: string);
    /// <summary>One finding of a lint --json answer.</summary>
    /// <param name="pV">The JSON object of the finding.</param>
    /// <returns>The finding with every column the runner compares.</returns>
    class function RowOf(pV: TJSONValue): TRcRow;
    /// <summary>Parses the rows of a lint --json answer.</summary>
    /// <param name="pText">stdout text.</param>
    /// <returns>The findings.</returns>
    class function RowsOf(const pText: string): TArray<TRcRow>;
    /// <summary>Single-file lint with DRAGLINT_PROFILE=1.</summary>
    /// <param name="pLeaf">Unit file name in the project folder.</param>
    /// <param name="pExtra">Extra arguments.</param>
    /// <returns>Findings and profile text.</returns>
    function LintOne(const pLeaf: string; const pExtra: array of string): TRcRun;
    /// <summary>The rules-*.json files of the cache folder.</summary>
    /// <returns>Full paths.</returns>
    function CacheFiles: TArray<string>;
    /// <summary>Deletes the cache files, retrying until the folder is empty (up to 60 s).</summary>
    procedure ClearCache;
    /// <summary>All cache file texts concatenated.</summary>
    /// <returns>The text.</returns>
    function CacheText: string;
    /// <summary>The cache state named by the profile text.</summary>
    /// <param name="pProf">Profile text.</param>
    /// <returns>hit, miss, skipped or (none).</returns>
    class function CacheState(const pProf: string): string;
    /// <summary>The sorted "rule|severity|file|line|col|message" tuples of findings.</summary>
    /// <param name="pRows">The findings.</param>
    /// <returns>The sorted tuples.</returns>
    class function Tuples(const pRows: TArray<TRcRow>): TArray<string>;
    /// <summary>Whether two tuple lists are equal.</summary>
    /// <param name="pA">First.</param>
    /// <param name="pB">Second.</param>
    /// <returns>True when equal.</returns>
    class function SameTuples(const pA, pB: TArray<string>): Boolean;
    /// <summary>Number of findings of a rule.</summary>
    /// <param name="pRows">The findings.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The count.</returns>
    class function CountRule(const pRows: TArray<TRcRow>; const pRule: string): Integer;
    /// <summary>The runner's -match on profile lines "rule-cache".</summary>
    /// <param name="pProf">Profile text.</param>
    /// <returns>The matching lines joined with " / ".</returns>
    class function CacheLines(const pProf: string): string;
  end;

constructor TRc.Create(pFx: TC4Fx; const pProj, pDb, pLib, pRules, pCache: string);
begin
  inherited Create;
  FFx:= pFx;
  FProj:= pProj;
  FDb:= pDb;
  FLib:= pLib;
  FRules:= pRules;
  FCache:= pCache;
end;

class function TRc.RowOf(pV: TJSONValue): TRcRow;
begin
  Result.Rule:= C4Str(pV, 'rule');
  Result.Sev:= C4Str(pV, 'severity');
  Result.FilePath:= C4Str(pV, 'file_path');
  Result.Msg:= C4Str(pV, 'message');
  Result.Line:= C4Int(pV, 'start_line');
  Result.Col:= C4Int(pV, 'start_col');
end;

class function TRc.RowsOf(const pText: string): TArray<TRcRow>;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
  try
    var Arr: TJSONArray:= (if J is TJSONArray then TJSONArray(J) else nil);
    var N: Integer:= (if Arr = nil then 0 else Arr.Count);
    SetLength(Result, N);
    for var I: Integer:= 0 to N - 1 do
      Result[I]:= RowOf(Arr.Items[I]);
  finally
    J.Free;
  end;
end;

function TRc.LintOne(const pLeaf: string; const pExtra: array of string): TRcRun;
begin
  var A: TArray<string>:= ['lint', TPath.Combine(FProj, pLeaf), '--db', FDb, '--library-db', FLib, '--rules-dir', FRules, '--json'];
  for var S: string in pExtra do
    A:= A + [S];
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  try
    var R: TDLProcResult:= TT3.Go(FFx, A);
    Result.Rows:= RowsOf(R.StdOut);
    Result.Prof:= R.StdErr;
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
end;

function TRc.CacheFiles: TArray<string>;
begin
  Result:= nil;
  if TDirectory.Exists(FCache) then
    Result:= TDirectory.GetFiles(FCache, 'rules-*.json');
end;

procedure TRc.ClearCache;
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  while (Length(CacheFiles) > 0) and (Sw.Elapsed.TotalSeconds < 60) do  // dl:ok magic-literal@c95f -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  begin
    for var F: string in CacheFiles do
      Winapi.Windows.DeleteFile(PChar(F));
    if Length(CacheFiles) > 0 then
      Sleep(100);  // dl:ok magic-literal@f48a -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  end;
end;

function TRc.CacheText: string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    for var F: string in CacheFiles do
      Sb.Append(TFile.ReadAllText(F));
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

class function TRc.CacheState(const pProf: string): string;
begin
  var M: TMatch:= TRegEx.Match(pProf, 'rule-cache: (hit|miss|skipped)', [roIgnoreCase]);
  Result:= (if M.Success then M.Groups[1].Value else '(none)');
end;

class function TRc.Tuples(const pRows: TArray<TRcRow>): TArray<string>;
begin
  Result:= nil;
  for var R: TRcRow in pRows do
    Result:= Result + [R.Rule + '|' + R.Sev + '|' + TPath.GetFileName(R.FilePath.Replace('/', '\')) + '|' + IntToStr(R.Line) + '|' + IntToStr(R.Col) + '|' + R.Msg];
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareStr(pA, pB);
    end));
end;

class function TRc.SameTuples(const pA, pB: TArray<string>): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and (string.Join(#1, pA) = string.Join(#1, pB));
end;

class function TRc.CountRule(const pRows: TArray<TRcRow>; const pRule: string): Integer;
begin
  Result:= 0;
  for var R: TRcRow in pRows do
    if R.Rule = pRule then
      Inc(Result);
end;

class function TRc.CacheLines(const pProf: string): string;
begin
  Result:= '';
  for var L: string in pProf.Replace(#13#10, #10).Split([#10]) do
    if L.Contains('rule-cache') then
      Result:= Result + (if Result = '' then '' else ' / ') + L;
end;

const
  CycBCycle = 'unit uCycB;'#10#10'interface'#10#10'uses'#10'  uCycA;'#10#10'function FromB: Integer;'#10#10'implementation'#10#10'function FromB: Integer;'#10'begin'#10'  Result:= FromA;'#10'end;'#10#10'end.'#10;
  CycBNoCycle = 'unit uCycB;'#10#10'interface'#10#10'function FromB: Integer;'#10#10'implementation'#10#10'function FromB: Integer;'#10'begin'#10'  Result:= 2;'#10'end;'#10#10'end.'#10;
  RtsSrc = 'unit uRts;'#10#10'interface'#10#10'uses'#10'  uEnum;'#10#10'function R1(pK: TFruit): Integer;'#10'function R2(pK: TFruit): Integer;'#10'function R3(pK: TFruit): Integer;'#10#10 +
    'implementation'#10#10'function R1(pK: TFruit): Integer;'#10'begin'#10'  Result:= 0;'#10'  case pK of'#10'    fApple: Result:= 1;'#10'    fPear : Result:= 2;'#10'  end;'#10'end;'#10#10 +
    'function R2(pK: TFruit): Integer;'#10'begin'#10'  Result:= 0;'#10'  case pK of'#10'    fApple: Result:= 3;'#10'    fPear : Result:= 4;'#10'  end;'#10'end;'#10#10 +
    'function R3(pK: TFruit): Integer;'#10'begin'#10'  Result:= 0;'#10'  case pK of'#10'    fApple: Result:= 5;'#10'    fPear : Result:= 6;'#10'  end;'#10'end;'#10#10'end.'#10;

/// <summary>Hex SHA-256 of a file (the runner's Get-FileHash).</summary>
function FileHash(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath);
end;

procedure TDLT3s6LintRuleCacheTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s6rulecache');
  try
    var Proj: string:= Fx.P('proj');
    var LibDir: string:= Fx.P('lib');
    var Cache: string:= Fx.P('cache');
    TDirectory.CreateDirectory(Proj);
    TDirectory.CreateDirectory(LibDir);
    TDirectory.CreateDirectory(Cache);
    var OldCacheDir: string:= GetEnvironmentVariable('DRAGLINT_RULE_CACHE_DIR');
    SetEnvironmentVariable('DRAGLINT_RULE_CACHE_DIR', PChar(Cache));
    SetEnvironmentVariable('DRAGLINT_RULE_CACHE', nil);
    try
      // circular-uses: interface-level cycle uCycA <-> uCycB.
      Fx.Put('proj\uCycA.pas', 'unit uCycA;'#10#10'interface'#10#10'uses'#10'  uCycB;'#10#10'function FromA: Integer;'#10#10'implementation'#10#10'function FromA: Integer;'#10'begin'#10'  Result:= 1;'#10'end;'#10#10'end.'#10);
      Fx.Put('proj\uCycB.pas', CycBCycle);
      // duplicate-global-decl: the same interface global in two units.
      for var U: string in ['uG1', 'uG2'] do
        Fx.Put('proj\' + U + '.pas', 'unit ' + U + ';'#10#10'interface'#10#10'var'#10'  GShared: Integer;'#10#10'implementation'#10#10'end.'#10);
      // enum-helper-separate-units: TFruit in uEnum, its helper in uHelp.
      Fx.Put('proj\uEnum.pas', 'unit uEnum;'#10#10'interface'#10#10'type'#10'  TFruit = (fApple, fPear);'#10#10'implementation'#10#10'end.'#10);
      Fx.Put('proj\uHelp.pas', 'unit uHelp;'#10#10'interface'#10#10'uses'#10'  uEnum;'#10#10'type'#10'  TFruitHelper = record helper for TFruit'#10'    function Name: string;'#10'  end;'#10#10 +
        'implementation'#10#10'function TFruitHelper.Name: string;'#10'begin'#10'  Result:= ''fruit'';'#10'end;'#10#10'end.'#10);
      // repeated-type-switch: the same selector in three distinct routines (ships OFF).
      Fx.Put('proj\uRts.pas', RtsSrc);
      Fx.Put('proj\Proj.dpr', 'program Proj;'#10#10'uses'#10'  uCycA, uCycB, uG1, uG2, uEnum, uHelp, uRts;'#10#10'begin'#10'end.'#10);
      // a tiny LIBRARY index, passed explicitly so no run touches the machine's real one.
      Fx.Put('lib\uLibOnly.pas', 'unit uLibOnly;'#10#10'interface'#10#10'function LibFn: Integer;'#10#10'implementation'#10#10'function LibFn: Integer;'#10'begin'#10'  Result:= 7;'#10'end;'#10#10'end.'#10);
      var Lib: string:= Fx.P('lib.sqlite');
      var IdxL: TDLProcResult:= TT3.Go(Fx, ['index', LibDir, '--db', Lib]);
      FRec.Add('SANITY: library fixture indexed', IdxL.ExitCode = 0, IdxL.Both);

      var Db: string:= Fx.P('proj.sqlite');
      var Dpr: string:= TPath.Combine(Proj, 'Proj.dpr');
      var Rules: string:= TDLPaths.Repo('rules');
      // --rule-cache-warm wait: these checks need the warm FINISHED when index returns
      var IdxP: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--library-db', Lib, '--rule-cache-warm', 'wait']);
      FRec.Add('SANITY: project fixture indexed (index --project)', (IdxP.ExitCode = 0) and not TRegEx.IsMatch(IdxP.Both, '\b[1-9]\d* errors\b'), IdxP.Both);

      var Units: TArray<string>:= ['uCycA.pas', 'uCycB.pas', 'uG1.pas', 'uG2.pas', 'uEnum.pas', 'uHelp.pas', 'uRts.pas'];
      var Cached: TArray<string>:= ['circular-uses', 'enum-helper-separate-units', 'duplicate-global-decl'];
      var Rc: TRc:= TRc.Create(Fx, Proj, Db, Lib, Rules, Cache);
      try
        // C0 controls
        var AllRows: TArray<TRcRow>:= TRc.RowsOf(TT3.Go(Fx, ['lint-all', '--db', Db, '--library-db', Lib, '--rules-dir', Rules, '--json']).StdOut);
        FRec.Add('C0  CONTROL: lint-all reports circular-uses', TRc.CountRule(AllRows, Cached[0]) > 0, 'fixture must trigger it or the parity checks prove nothing');
        FRec.Add('C0  CONTROL: lint-all reports enum-helper-separate-units', TRc.CountRule(AllRows, Cached[1]) > 0, 'fixture must trigger it or the parity checks prove nothing');
        FRec.Add('C0  CONTROL: lint-all reports duplicate-global-decl', TRc.CountRule(AllRows, Cached[2]) > 0, 'fixture must trigger it or the parity checks prove nothing');
        var RtsRows: TArray<TRcRow>:= TRc.RowsOf(TT3.Go(Fx, ['lint-all', '--db', Db, '--library-db', Lib, '--rules-dir', Rules, '--rule', 'repeated-type-switch', '--json']).StdOut);
        FRec.Add('C0  CONTROL: --rule repeated-type-switch reports it (3 distinct routines)', TRc.CountRule(RtsRows, 'repeated-type-switch') > 0);

        // C8 + C1(off): cache disabled; the index --project above may already have WARMED an entry, so start from an empty cache dir
        Rc.ClearCache;
        SetEnvironmentVariable('DRAGLINT_RULE_CACHE', '0');
        var Off: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
        try
          try
            for var U: string in Units do
              Off.Add(U, TRc.Tuples(Rc.LintOne(U, []).Rows));
          finally
            SetEnvironmentVariable('DRAGLINT_RULE_CACHE', nil);
          end;
          FRec.Add('C8  DRAGLINT_RULE_CACHE=0 writes nothing', Length(Rc.CacheFiles) = 0, 'found ' + IntToStr(Length(Rc.CacheFiles)));

          // C1/C2: fill, then hit
          var First: TRcRun:= Rc.LintOne('uCycA.pas', []);
          FRec.Add('C2  first run on an empty cache is a MISS', TRc.CacheState(First.Prof) = 'miss', 'state: ' + TRc.CacheState(First.Prof));
          FRec.Add('C2  ...and writes the cache', Length(Rc.CacheFiles) = 1, 'files: ' + IntToStr(Length(Rc.CacheFiles)));
          var Second: TRcRun:= Rc.LintOne('uCycA.pas', []);
          FRec.Add('C2  the next run is a HIT', TRc.CacheState(Second.Prof) = 'hit', 'state: ' + TRc.CacheState(Second.Prof));

          // C13: the cache lives OUTSIDE the user's indexes
          Rc.ClearCache;
          var DbHash0: string:= FileHash(Db);
          var LibHash0: string:= FileHash(Lib);
          FRec.Add('C13 SANITY: both index files hash', (DbHash0 <> '') and (LibHash0 <> ''), 'db=' + DbHash0 + ' lib=' + LibHash0);
          var C13a: TRcRun:= Rc.LintOne('uCycA.pas', []);
          var C13b: TRcRun:= Rc.LintOne('uCycA.pas', []);
          FRec.Add('C13 CONTROL: the two runs were a cache MISS then a HIT', (TRc.CacheState(C13a.Prof) = 'miss') and (TRc.CacheState(C13b.Prof) = 'hit'), 'states: ' + TRc.CacheState(C13a.Prof) + ' / ' + TRc.CacheState(C13b.Prof));
          FRec.Add('C13 single-file lint leaves the --db byte-identical', FileHash(Db) = DbHash0);
          FRec.Add('C13 ...and the --library-db byte-identical', FileHash(Lib) = LibHash0);
          var Beside: Integer:= 0;
          for var F: string in Rc.CacheFiles do
            if SameText(ExtractFileDir(F), ExtractFileDir(Db)) then
              Inc(Beside);
          FRec.Add('C13 ...and its cache file is NOT beside the --db', (Beside = 0) and (Length(Rc.CacheFiles) = 1), 'files: ' + IntToStr(Length(Rc.CacheFiles)));
          var Fill: TArray<string>:= TRc.Tuples(First.Rows);
          var Hit: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
          try
            Hit.Add('uCycA.pas', TRc.Tuples(Second.Rows));
            for var U: string in Units do
              if U <> 'uCycA.pas' then
                Hit.Add(U, TRc.Tuples(Rc.LintOne(U, []).Rows));
            //REG: C1  uCycA.pas -- cached findings == cache-off findings
            //REG: C1  uCycB.pas -- cached findings == cache-off findings
            //REG: C1  uG1.pas -- cached findings == cache-off findings
            //REG: C1  uG2.pas -- cached findings == cache-off findings
            //REG: C1  uEnum.pas -- cached findings == cache-off findings
            //REG: C1  uHelp.pas -- cached findings == cache-off findings
            //REG: C1  uRts.pas -- cached findings == cache-off findings
            for var U: string in Units do
              FRec.Add('C1  ' + U + ' -- cached findings == cache-off findings', TRc.SameTuples(Off[U], Hit[U]), 'cache-off ' + IntToStr(Length(Off[U])) + ' findings, cached ' + IntToStr(Length(Hit[U])));
          finally
            Hit.Free;
          end;
          FRec.Add('C1  uCycA.pas -- cache-FILLING run == cache-off', TRc.SameTuples(Off['uCycA.pas'], Fill));
          var Circ: Integer:= 0;
          for var T: string in Off['uCycA.pas'] do
            if T.StartsWith('circular-uses|', True) then
              Inc(Circ);
          FRec.Add('C1  CONTROL: uCycA really carries a circular-uses finding', Circ > 0);

          // C9 / AC16
          FRec.Add('C9  the cache never holds a repeated-type-switch row (AC16)', not TRegEx.IsMatch(Rc.CacheText, 'repeated-type-switch', [roIgnoreCase]));

          // C10: --rule never writes a partial entry; reads a full one
          var R10: TRcRun:= Rc.LintOne('uCycA.pas', ['--rule', 'circular-uses']);
          FRec.Add('C10 --rule circular-uses on a full entry is a HIT', TRc.CacheState(R10.Prof) = 'hit', 'state: ' + TRc.CacheState(R10.Prof));
          Rc.ClearCache;
          var R10b: TRcRun:= Rc.LintOne('uCycA.pas', ['--rule', 'circular-uses']);
          FRec.Add('C10 --rule on a cold cache answers correctly', TRc.CountRule(R10b.Rows, 'circular-uses') > 0);
          FRec.Add('C10 ...and does NOT write a partial entry', Length(Rc.CacheFiles) = 0, 'files: ' + IntToStr(Length(Rc.CacheFiles)));

          // C7: corrupt cache file
          Rc.LintOne('uCycA.pas', []);
          var Cf: string:= (if Length(Rc.CacheFiles) > 0 then Rc.CacheFiles[0] else TPath.Combine(Cache, 'rules-missing.json'));
          TFile.WriteAllText(Cf, '{"format":1,"key":{"engine":', TEncoding.ASCII);
          var C7: TRcRun:= Rc.LintOne('uCycA.pas', []);
          FRec.Add('C7  a truncated cache file is a MISS, not an error', TRc.CacheState(C7.Prof) = 'miss', 'state: ' + TRc.CacheState(C7.Prof));
          FRec.Add('C7  ...with correct findings', TRc.SameTuples(Off['uCycA.pas'], TRc.Tuples(C7.Rows)));
          var C7b: TRcRun:= Rc.LintOne('uCycA.pas', []);
          FRec.Add('C7  ...and the file is rewritten (next run hits)', TRc.CacheState(C7b.Prof) = 'hit', 'state: ' + TRc.CacheState(C7b.Prof));

          // C6: library change invalidates
          TFile.SetLastWriteTime(Lib, IncSecond(TFile.GetLastWriteTime(Lib), 5));  // dl:ok magic-literal@55c8 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
          var C6: TRcRun:= Rc.LintOne('uG1.pas', []);
          FRec.Add('C6  the library index changing makes the next run a MISS', TRc.CacheState(C6.Prof) = 'miss', 'state: ' + TRc.CacheState(C6.Prof));

          // C11: a partial entry is TOPPED UP, its other rules carried
          Rc.ClearCache;
          var P11: TRcRun:= Rc.LintOne('uCycA.pas', ['--disable', 'enum-helper-separate-units,duplicate-global-decl']);
          var TxtA: string:= Rc.CacheText;
          FRec.Add('C11 step 1: the entry holds circular-uses only', TRegEx.IsMatch(TxtA, '"circular-uses"') and not TRegEx.IsMatch(TxtA, '"enum-helper-separate-units"') and not TRegEx.IsMatch(TxtA, '"duplicate-global-decl"'), 'state: ' + TRc.CacheState(P11.Prof));
          var Q11: TRcRun:= Rc.LintOne('uCycA.pas', ['--disable', 'circular-uses']);
          FRec.Add('C11 step 2: a run needing {enum, dup} is a MISS (lacks)', TRegEx.IsMatch(Q11.Prof, 'rule-cache: miss \(lacks '), TRc.CacheLines(Q11.Prof));
          var TxtB: string:= Rc.CacheText;
          FRec.Add('C11 ...and writes an entry that STILL holds circular-uses (carried) plus the two it computed', TRegEx.IsMatch(TxtB, '"circular-uses"') and TRegEx.IsMatch(TxtB, '"enum-helper-separate-units"') and TRegEx.IsMatch(TxtB, '"duplicate-global-decl"'));
          var H11: TRcRun:= Rc.LintOne('uCycA.pas', []);
          FRec.Add('C11 step 3: a default run is now a HIT', TRc.CacheState(H11.Prof) = 'hit', 'state: ' + TRc.CacheState(H11.Prof));
          FRec.Add('C11 ...with correct findings', TRc.SameTuples(Off['uCycA.pas'], TRc.Tuples(H11.Rows)));

          // C12: a run that needs none of the cached rules writes nothing
          Rc.ClearCache;
          var P12: TRcRun:= Rc.LintOne('uCycA.pas', ['--disable', 'circular-uses,enum-helper-separate-units,duplicate-global-decl,enum-ordinal-persisted,dfm-event-handler-missing']);
          FRec.Add('C12 a run needing none of the cached rules writes no (empty) entry', Length(Rc.CacheFiles) = 0, 'files: ' + IntToStr(Length(Rc.CacheFiles)) + '; ' + TRc.CacheLines(P12.Prof));

          // C3/C5: edit + index --project -> warmed HIT, and the NEW answer
          Fx.Put('proj\uCycB.pas', CycBNoCycle);
          var Idx3: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--library-db', Lib, '--rule-cache-warm', 'wait']);
          FRec.Add('SANITY: reindex after breaking the cycle', Idx3.ExitCode = 0, Idx3.Both);
          FRec.Add('C5  index --project reports that it WARMED the cache', TRegEx.IsMatch(Idx3.Both, 'rule-cache: warmed \d+ finding'), TRc.CacheLines(Idx3.Both));
          var C3: TRcRun:= Rc.LintOne('uCycA.pas', []);
          FRec.Add('C3  the lint after index --project is a HIT (the indexer warmed the cache)', TRc.CacheState(C3.Prof) = 'hit', 'state: ' + TRc.CacheState(C3.Prof) + '; index said: ' + TRc.CacheLines(Idx3.Both));
          FRec.Add('C3  ...and the broken cycle is GONE (no stale answer)', TRc.CountRule(C3.Rows, 'circular-uses') = 0);

          // C4: a writer that does not warm (one-file index)
          Fx.Put('proj\uCycB.pas', CycBCycle);
          var Idx4: TDLProcResult:= TT3.Go(Fx, ['index', TPath.Combine(Proj, 'uCycB.pas'), '--db', Db, '--library-db', Lib]);
          FRec.Add('SANITY: one-file reindex restoring the cycle', Idx4.ExitCode = 0, Idx4.Both);
          var C4: TRcRun:= Rc.LintOne('uCycA.pas', []);
          FRec.Add('C4  after a one-file index the next run is a MISS', TRc.CacheState(C4.Prof) = 'miss', 'state: ' + TRc.CacheState(C4.Prof));
          FRec.Add('C4  ...and the cycle is BACK', TRc.CountRule(C4.Rows, 'circular-uses') > 0);

          // C9: a marker on the OFF, never-cached rule is still accounted
          var RtsLine: Integer:= 0;
          for var R: TRcRow in RtsRows do
            if (RtsLine = 0) and (R.Rule = 'repeated-type-switch') and R.FilePath.EndsWith('uRts.pas', True) then
              RtsLine:= R.Line;
          var Src: TArray<string>:= RtsSrc.Replace(#10, #13#10).Split([#13#10]);
          Src[RtsLine - 1]:= Src[RtsLine - 1] + '  // dl:ok repeated-type-switch -- fixture';
          Fx.Put('proj\uRts.pas', string.Join(#10, Src));
          var Probe: TRcRun:= Rc.LintOne('uRts.pas', ['--enable', 'repeated-type-switch']);  { a mark of a rule that is off is not judged (2.12) }
          var Msgs: string:= '';
          for var R: TRcRow in Probe.Rows do
            if R.Rule.StartsWith('review-marker-') then
              Msgs:= Msgs + (if Msgs = '' then '' else ' ') + R.Msg;
          var HashM: TMatch:= TRegEx.Match(Msgs, 'repeated-type-switch@([0-9a-f]{4})');
          var Hash: string:= (if HashM.Success then HashM.Groups[1].Value else '');
          FRec.Add('SANITY: the engine proposes a hash for the rts marker', Hash <> '', Msgs);
          Src[RtsLine - 1]:= Src[RtsLine - 1].Replace('dl:ok repeated-type-switch --', 'dl:ok repeated-type-switch@' + Hash + ' --');
          Fx.Put('proj\uRts.pas', string.Join(#10, Src));
          var C9: TRcRun:= Rc.LintOne('uRts.pas', []);
          var Mk: string:= '';
          for var R: TRcRow in C9.Rows do
            if (R.Rule = 'review-marker-unused') or (R.Rule = 'review-marker-stale') then
              Mk:= Mk + (if Mk = '' then '' else ' ; ') + R.Rule + ':' + IntToStr(R.Line) + ' ' + R.Msg;
          FRec.Add('C9  dl:ok repeated-type-switch@hash is NOT reported unused/stale', Mk = '', Mk);
          FRec.Add('C9  ...and the cache still holds no repeated-type-switch row', not TRegEx.IsMatch(Rc.CacheText, 'repeated-type-switch', [roIgnoreCase]));
        finally
          Off.Free;
        end;
      finally
        Rc.Free;
      end;
    finally
      SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
      SetEnvironmentVariable('DRAGLINT_RULE_CACHE', nil);
      SetEnvironmentVariable('DRAGLINT_RULE_CACHE_DIR', if OldCacheDir = '' then nil else PChar(OldCacheDir));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s6LintRuleCacheTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s6LintRuleCacheTest.T1RuleCacheCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1RuleCacheCheck', [
    'SANITY: library fixture indexed', 'SANITY: project fixture indexed (index --project)', 'C0  CONTROL: lint-all reports circular-uses',
    'C0  CONTROL: lint-all reports enum-helper-separate-units', 'C0  CONTROL: lint-all reports duplicate-global-decl',
    'C0  CONTROL: --rule repeated-type-switch reports it (3 distinct routines)', 'C8  DRAGLINT_RULE_CACHE=0 writes nothing',
    'C2  first run on an empty cache is a MISS', 'C2  ...and writes the cache', 'C2  the next run is a HIT', 'C13 SANITY: both index files hash',
    'C13 CONTROL: the two runs were a cache MISS then a HIT', 'C13 single-file lint leaves the --db byte-identical',
    'C13 ...and the --library-db byte-identical', 'C13 ...and its cache file is NOT beside the --db', 'C1  uCycA.pas -- cache-FILLING run == cache-off',
    'C1  CONTROL: uCycA really carries a circular-uses finding', 'C9  the cache never holds a repeated-type-switch row (AC16)',
    'C10 --rule circular-uses on a full entry is a HIT', 'C10 --rule on a cold cache answers correctly', 'C10 ...and does NOT write a partial entry',
    'C7  a truncated cache file is a MISS, not an error', 'C7  ...with correct findings', 'C7  ...and the file is rewritten (next run hits)',
    'C6  the library index changing makes the next run a MISS', 'C11 step 1: the entry holds circular-uses only',
    'C11 step 2: a run needing {enum, dup} is a MISS (lacks)', 'C11 ...and writes an entry that STILL holds circular-uses (carried) plus the two it computed',
    'C11 step 3: a default run is now a HIT', 'C11 ...with correct findings', 'C12 a run needing none of the cached rules writes no (empty) entry',
    'SANITY: reindex after breaking the cycle', 'C5  index --project reports that it WARMED the cache',
    'C3  the lint after index --project is a HIT (the indexer warmed the cache)', 'C3  ...and the broken cycle is GONE (no stale answer)',
    'SANITY: one-file reindex restoring the cycle', 'C4  after a one-file index the next run is a MISS', 'C4  ...and the cycle is BACK',
    'SANITY: the engine proposes a hash for the rts marker', 'C9  dl:ok repeated-type-switch@hash is NOT reported unused/stale',
    'C9  ...and the cache still holds no repeated-type-switch row', 'C1  uCycA.pas -- cached findings == cache-off findings',
    'C1  uCycB.pas -- cached findings == cache-off findings', 'C1  uG1.pas -- cached findings == cache-off findings',
    'C1  uG2.pas -- cached findings == cache-off findings', 'C1  uEnum.pas -- cached findings == cache-off findings',
    'C1  uHelp.pas -- cached findings == cache-off findings', 'C1  uRts.pas -- cached findings == cache-off findings']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s6LintRuleCacheTest);

end.
