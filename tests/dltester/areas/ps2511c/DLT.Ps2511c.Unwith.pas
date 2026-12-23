unit DLT.Ps2511c.Unwith;

/// <summary>Twin of run_unwith.ps1 (lane 144 unwith): `unwith` removes a with block only when it can prove every binding. (a) usage errors exit 2; (b) every refusal of tests\fixtures\refactor\unwith\UwRefused.pas is the kind its comment names, with a detail, and --plan writes nothing; (c) the candidates of UwCases.pas and the binding table of the silent-rebind case; (d) positive control --library-db none; (e) the silent rebind the build cannot see (seam DRAGLINT_UNWITH_TEST_SKIP_PREFIX=Count); (f) the compile gate (compile-error, dirty-baseline); (g) a real --apply whose program prints exactly what the untouched program printed; (h) the second pass after a reindex; (i) stale-file; (j) no scratch folder of this run is left in C:\TEMP; (k) positive control for that scope.</summary>
/// <remarks>Check for check with the runner, in its order. The 22 refusal sites of (b) are a STATIC label list (SiteLines / SiteKinds),
/// so the test ids never move with the fixture; one extra check, LabBStatic, parses the fixture the way the runner does and fails when the
/// fixture no longer states exactly those 22 sites, so a fixture edit fails loudly instead of drifting. The platform library is ONE scratch
/// copy (TT4fDb.ScratchCopy) of DLTESTER_PS2511C_LIBDB, else of the runner's -LibraryDb default; a missing library or a missing RAD Studio
/// is the runner's SKIP (Assert.Pass). Every msbuild and every --apply (the engine's compile gate) holds a TT4eDcc slot. UW_HIDDEN is unset
/// for the index and 'hidden' for builds and the engine, as in the runner. Category ps2511c.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unwith.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2511c')]
  TDLPs2511cUnwithTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner, plus the static-site-list check.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Ps2511cUnwithCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4e.Dcc,
  DLT.WorkDir,
  DLT.T4fs12.H2Common;

const
  LibrarySource = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@0f09 -- REVIEWED 2026-12-23 PS25-11C: the runner's own -LibraryDb default; only copied (TT4fDb.ScratchCopy), never given to an engine
  LibraryEnv = 'DLTESTER_PS2511C_LIBDB';
  ScratchRoot = 'C:\TEMP';  // dl:ok hardcoded-absolute-path@15bc -- REVIEWED 2026-12-23 PS25-11C: the engine's DRAGLINT_TEST_SCRATCH_PID seam names its folders under C:\TEMP (CompileGate.FreshScratchName); dl-hyg:ok the engine seam's fixed root (CompileGate), not a scratch folder the test picks
  SkipVar = 'DRAGLINT_UNWITH_TEST_SKIP_PREFIX';
  HiddenVar = 'UW_HIDDEN';
  ScratchPidVar = 'DRAGLINT_TEST_SCRATCH_PID';
  Refused = 'UwRefused.pas';
  Cases = 'UwCases.pas';
  ExitUsage = 2;
  StaticSites = 22;
  MinStated = 20;
  MinKinds = 17;
  MinCandidates = 11;
  MinProof = 30;
  MinClassSites = 3;
  AsciiMax = 127;
  ApplyTimeoutMs = 1_800_000;

  SiteLines: array[0..StaticSites - 1] of Integer = (34, 41, 48, 59, 69, 76, 83, 90, 100, 111, 129, 142, 160, 170, 185, 192, 204, 213,
    221, 234, 241, 248);
  SiteKinds: array[0..StaticSites - 1] of string = ('target-property-getter', 'target-indexer', 'target-call', 'target-call',
    'target-constructor', 'multiple-targets', 'target-cast', 'cast-after-side-effect', 'null-type', 'null-type', 'unresolved-ancestor',
    'target-used-bare', 'target-used-bare', 'target-field-reassigned', 'target-field-reassigned', 'conditional-in-body',
    'closure-conditional', 'anonymous-method', 'inline-decl', 'invisible-member', 'nested-type-member', 'inner-with-first');

  LabBase = 'baseline program runs';
  LabA1 = '(a) neither --plan nor --apply -> exit 2';
  LabA2 = '(a) --apply without --project -> exit 2';
  LabA3 = '(a) --line without --in -> exit 2';
  LabBSchema = '(b) schema unwith/1';
  LabBNoCand = '(b) no candidate in UwRefused';
  LabBStatic = '(b) the fixture still states exactly the 22 refusal sites of the static label list';
  LabBStated = '(b) the fixture states at least 20 refusals (the parse of its comments did not go vacuous)';
  LabBKinds = '(b) at least 17 distinct kinds';
  LabBNoWrite = '(b) --plan writes nothing';
  LabCCand = '(c) candidates: all but the outer of the nested pair';
  LabCOne = '(c) the one refusal is inner-with-first';
  LabCCount = '(c) Count prefixed, member of the ANCESTOR, not the local';
  LabCValue = '(c) Value prefixed, member, not the local';
  LabCTag = '(c) Tag prefixed (a property of the ancestor)';
  LabCWriteln = '(c) Writeln stays bare';
  LabCFree = '(c) TObject.Free through the library is prefixed';
  LabCHelper = '(c) a helper''s member is prefixed';
  LabCVariant = '(c) a variant-part field is prefixed';
  LabDClass = '(d) --library-db none: class targets refuse unresolved-ancestor';
  LabDRecord = '(d) --library-db none: a record target stays a candidate';
  LabEExit = '(e) under-prefixed: exit 1';
  LabERebind = '(e) refusal rebind-after (the build passed: the proof caught it)';
  LabENames = '(e) names the member -> the local';
  LabERestored = '(e) restored byte-identically';
  LabEControl = '(e) control: the under-prefixed text builds and prints another number';
  LabFCompile = '(f) a rewrite that does not compile: compile-error, exit 1';
  LabFRolled = '(f) rolled back byte-identically';
  LabFDirty = '(f) a project that does not build: dirty-baseline, nothing written';
  LabGApplied = '(g) applied, exit 0';
  LabGNoCopy = '(g) no copy of the DB outlives the run';
  LabGProof = '(g) the after-proof compared refs';
  LabGAscii = '(g) 7-bit ASCII';
  LabGCrlf = '(g) CRLF only';
  LabGOneWith = '(g) one with left: the outer of the nested pair';
  LabGPrefix = '(g) a silent-rebind name carries its prefix';
  LabGAsCast = '(g) as-cast prefix has its parentheses';
  LabGThen = '(g) the then-branch kept its begin..end';
  LabGUnwrap = '(g) a block in a statement list is unwrapped';
  LabGOutput = '(g) the program prints exactly what it printed';
  LabHApplied = '(h) the outer with applies after a reindex';
  LabHNoWith = '(h) no with left';
  LabHOuter = '(h) outer prefix on the name the inner left bare';
  LabHOutput = '(h) the program still prints exactly what it printed';
  LabIStale = '(i) a file edited after the index refuses stale-file';
  LabJNoLeft = '(j) no log folder is left in C:\TEMP by this run';
  LabKScope = '(k) the scope sees both forms of this run''s folder and not a foreign run''s';

type
  /// <summary>The run: engine, scratch library, work folder and the scratch-folder token of this run.</summary>
  TRun = record
    Exe: string;
    Lib: string;
    Work: string;
    Token: string;
  end;

  /// <summary>One --apply: exit code and the parsed JSON (owned by the caller).</summary>
  TApply = record
    Code: Integer;
    J: TJSONValue;
  end;

/// <summary>The label of static refusal site pIndex.</summary>
function SiteLabel(pIndex: Integer): string;
begin
  Result:= Format('(b) line %d refuses %s', [SiteLines[pIndex], SiteKinds[pIndex]]);
end;

/// <summary>Every label in the runner's order (the static site list in its place).</summary>
function AllLabels: TArray<string>;
begin
  Result:= [LabBase, LabA1, LabA2, LabA3, LabBSchema, LabBNoCand, LabBStatic];
  for var I: Integer:= 0 to StaticSites - 1 do
    Result:= Result + [SiteLabel(I)];
  Result:= Result + [LabBStated, LabBKinds, LabBNoWrite, LabCCand, LabCOne, LabCCount, LabCValue, LabCTag, LabCWriteln, LabCFree,
    LabCHelper, LabCVariant, LabDClass, LabDRecord, LabEExit, LabERebind, LabENames, LabERestored, LabEControl, LabFCompile,
    LabFRolled, LabFDirty, LabGApplied, LabGNoCopy, LabGProof, LabGAscii, LabGCrlf, LabGOneWith, LabGPrefix, LabGAsCast, LabGThen,
    LabGUnwrap, LabGOutput, LabHApplied, LabHNoWith, LabHOuter, LabHOutput, LabIStale, LabJNoLeft, LabKScope];
end;

/// <summary>The refusal sites the fixture states, parsed as the runner parses them: a `{ kind` comment, then the next with.</summary>
/// <returns>'line=kind' per site, in file order.</returns>
function StatedSites(const pFile: string): TArray<string>;
begin
  Result:= [];
  var Pending: string:= '';
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  var Rx: TRegEx:= TRegEx.Create('^\{ ([a-z-]+)[ :]', [roIgnoreCase]);
  for var I: Integer:= 0 to High(Lines) do
  begin
    var M: TMatch:= Rx.Match(Lines[I]);
    if M.Success then
      Pending:= M.Groups[1].Value
    else if (Pending <> '') and TH12.Match(Lines[I], '^\s*with\b') then
    begin
      Result:= Result + [(I + 1).ToString + '=' + Pending];
      Pending:= '';
    end;
  end;
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and CompareMem(pA, pB, Length(pA));
end;

function Bytes(const pDir, pFile: string): TBytes;
begin
  Result:= TFile.ReadAllBytes(TPath.Combine(pDir, pFile));
end;

/// <summary>A JSON value at a dotted path as text ('' when absent or null).</summary>
function S(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if (V <> nil) and (V is not TJSONNull) then
    Result:= V.Value;
end;

/// <summary>A JSON number at a dotted path (0 when absent).</summary>
function N(pJ: TJSONValue; const pPath: string): Int64;
begin
  Result:= StrToInt64Def(S(pJ, pPath), 0);
end;

/// <summary>A JSON array at a dotted path as its elements (empty when absent).</summary>
function Arr(pJ: TJSONValue; const pPath: string): TArray<TJSONValue>;
begin
  Result:= [];
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [E];
end;

/// <summary>The plan's sites at line pLine.</summary>
function SitesAt(pPlan: TJSONValue; pLine: Integer): TArray<TJSONValue>;
begin
  Result:= [];
  for var E: TJSONValue in Arr(pPlan, 'sites') do
    if N(E, 'line') = pLine then
      Result:= Result + [E];
end;

/// <summary>The runners' New-Copy: a fresh copy of the fixture (not indexed).</summary>
function NewCopy(const pRun: TRun; const pName: string): string;
begin
  Result:= TPath.Combine(pRun.Work, pName);
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\refactor\unwith'), Result);
end;

/// <summary>The runners' Invoke-Index: UW_HIDDEN unset for the index (THiddenBase stays an unresolved ancestor), 'hidden' after.</summary>
/// <exception cref="EInOutError">The index failed (the runner throws).</exception>
procedure InvokeIndex(const pRun: TRun; const pDir: string);
begin
  SetEnvironmentVariable(HiddenVar, nil);
  var R: TDLProcResult;
  try
    R:= TDLProcess.Run(pRun.Exe, ['index', '--project', TPath.Combine(pDir, 'UwDemo.dproj'), '--db', TT4fDb.Guard(TPath.Combine(pDir, 'uw.sqlite'))], pRun.Work);
  finally
    SetEnvironmentVariable(HiddenVar, 'hidden');
  end;
  if R.ExitCode <> 0 then
    raise EInOutError.Create('index failed in ' + pDir + ': ' + R.Both);
end;

/// <summary>The runners' Invoke-Plan: `unwith --plan --json`, stdout only, parsed. The caller owns the result.</summary>
function InvokePlan(const pRun: TRun; const pDir, pFile, pLib: string): TJSONValue;
begin
  Result:= TH12.JsonOf(TH12.Out(pRun.Exe, ['unwith', '--db', TT4fDb.Guard(TPath.Combine(pDir, 'uw.sqlite')), '--in', TPath.Combine(pDir, pFile),
    '--plan', '--json', '--library-db', pLib], pRun.Work));
end;

/// <summary>The runners' Invoke-Apply: `unwith --apply --project --json` under a compiler slot (the engine's gate builds twice).</summary>
function InvokeApply(const pRun: TRun; const pDir, pFile: string; pLine: Integer): TApply;
begin
  var Args: TArray<string>:= ['unwith', '--db', TT4fDb.Guard(TPath.Combine(pDir, 'uw.sqlite')), '--library-db', pRun.Lib, '--in', TPath.Combine(pDir, pFile)];
  if pLine > 0 then
    Args:= Args + ['--line', pLine.ToString];
  Args:= Args + ['--apply', '--project', TPath.Combine(pDir, 'UwDemo.dproj'), '--json'];
  var R: TDLProcResult:= TT4eDcc.GatedRun(pRun.Exe, Args, pRun.Work, ApplyTimeoutMs);
  Result.Code:= R.ExitCode;
  Result.J:= TH12.JsonOf(R.StdOut);
end;

/// <summary>The runners' Build-And-Run: msbuild Debug Win64 with UW_HIDDEN=hidden, then the program's stdout.</summary>
/// <exception cref="EInOutError">The fixture did not build (the runner throws).</exception>
function BuildAndRun(const pDir: string): string;
begin
  SetEnvironmentVariable(HiddenVar, 'hidden');
  var Exe: string:= TPath.Combine(pDir, 'Win64\Debug\UwDemo.exe');
  var B: TDLProcResult:= TT4eDcc.MsBuild(TPath.Combine(pDir, 'UwDemo.dproj'), 'Debug', 'Win64');
  if not TFile.Exists(Exe) then
    raise EInOutError.Create('the fixture did not build in ' + pDir + ': ' + B.Both);
  Result:= TDLProcess.Run(Exe, [], pDir).StdOut;
end;

/// <summary>The runners' Get-RunScratch: this run's engine scratch folders under C:\TEMP.</summary>
function RunScratch(const pRun: TRun): TArray<string>;
begin
  Result:= TDirectory.GetDirectories(ScratchRoot, 'draglint_cyclefix_' + pRun.Token + '*_unwith');
end;

/// <summary>The first binding named pName of a site, nil when none.</summary>
function Binding(pSite: TJSONValue; const pName: string): TJSONValue;
begin
  Result:= nil;
  for var B: TJSONValue in Arr(pSite, 'bindings') do
    if S(B, 'name') = pName then
      Exit(B);
end;

/// <summary>Whether any binding of any site is named pName and prefixed (the runners' `.prefixed -contains $true`).</summary>
function AnyPrefixed(pPlan: TJSONValue; const pName: string): Boolean;
begin
  for var Site: TJSONValue in Arr(pPlan, 'sites') do
    for var B: TJSONValue in Arr(Site, 'bindings') do
      if (S(B, 'name') = pName) and (S(B, 'prefixed') = 'true') then
        Exit(True);
  Result:= False;
end;

function BindingText(pB: TJSONValue): string;
begin
  Result:= if pB = nil then '(none)' else pB.ToJSON;
end;

procedure CheckUsage(pRec: TC4Rec; const pRun: TRun; const pDir: string);
begin
  var Db: string:= TT4fDb.Guard(TPath.Combine(pDir, 'uw.sqlite'));
  var R: TDLProcResult:= TDLProcess.Run(pRun.Exe, ['unwith', '--db', Db], pRun.Work);
  pRec.Add(LabA1, R.ExitCode = ExitUsage, 'exit ' + R.ExitCode.ToString);
  R:= TDLProcess.Run(pRun.Exe, ['unwith', '--db', Db, '--apply'], pRun.Work);
  pRec.Add(LabA2, R.ExitCode = ExitUsage, 'exit ' + R.ExitCode.ToString);
  R:= TDLProcess.Run(pRun.Exe, ['unwith', '--db', Db, '--plan', '--line', '3'], pRun.Work);
  pRec.Add(LabA3, R.ExitCode = ExitUsage, 'exit ' + R.ExitCode.ToString);
end;

procedure CheckRefusals(pRec: TC4Rec; const pRun: TRun; const pDir: string);
begin
  var Before: TBytes:= Bytes(pDir, Refused);
  var Plan: TJSONValue:= InvokePlan(pRun, pDir, Refused, pRun.Lib);
  try
    pRec.Add(LabBSchema, S(Plan, 'schema') = 'unwith/1', S(Plan, 'schema'));
    var Cand: string:= '';
    for var Site: TJSONValue in Arr(Plan, 'sites') do
      if S(Site, 'refusal') = '' then
        Cand:= Cand + S(Site, 'line') + ': ' + S(Site, 'target') + '; ';
    pRec.Add(LabBNoCand, (Plan <> nil) and (N(Plan, 'candidates') = 0), Cand);
    // the static list against the fixture: a fixture edit fails here, loudly, instead of moving the test ids
    var Want: TArray<string>:= [];
    for var I: Integer:= 0 to StaticSites - 1 do
      Want:= Want + [SiteLines[I].ToString + '=' + SiteKinds[I]];
    var Stated: TArray<string>:= StatedSites(TPath.Combine(pDir, Refused));
    pRec.Add(LabBStatic, string.Join(',', Stated) = string.Join(',', Want), Length(Stated).ToString + ' stated: ' + string.Join(',', Stated));
    for var I: Integer:= 0 to StaticSites - 1 do
    begin
      var At: TArray<TJSONValue>:= SitesAt(Plan, SiteLines[I]);
      var Got: TJSONValue:= if Length(At) > 0 then At[0] else nil;
      pRec.Add(SiteLabel(I), (Got <> nil) and (S(Got, 'refusal') = SiteKinds[I]) and (S(Got, 'detail') <> ''),
        'got ''' + S(Got, 'refusal') + ''': ' + S(Got, 'detail'));
    end;
    pRec.Add(LabBStated, Length(Stated) >= MinStated, Length(Stated).ToString);
    var Kinds: TArray<string>:= [];
    for var Site: TJSONValue in Arr(Plan, 'sites') do
    begin
      var K: string:= S(Site, 'refusal');
      var Seen: Boolean:= False;
      for var X: string in Kinds do
        Seen:= Seen or SameText(X, K);
      if not Seen then
        Kinds:= Kinds + [K];
    end;
    pRec.Add(LabBKinds, Length(Kinds) >= MinKinds, string.Join(',', Kinds));
    pRec.Add(LabBNoWrite, SameBytes(Bytes(pDir, Refused), Before), '');
  finally
    Plan.Free;
  end;
end;

/// <summary>(c) and (d) on the plan copy.</summary>
/// <returns>The 1-based line of the silent-rebind Writeln (the runners' $RebindLine).</returns>
function CheckCandidates(pRec: TC4Rec; const pRun: TRun; const pDir: string): Integer;
begin
  var Plan: TJSONValue:= InvokePlan(pRun, pDir, Cases, pRun.Lib);
  try
    pRec.Add(LabCCand, (N(Plan, 'candidates') >= MinCandidates) and (N(Plan, 'refused') = 1),
      'cand ' + S(Plan, 'candidates') + ' ref ' + S(Plan, 'refused'));
    var One: Boolean:= False;
    for var Site: TJSONValue in Arr(Plan, 'sites') do
      if S(Site, 'refusal') = 'inner-with-first' then
        One:= True;
    pRec.Add(LabCOne, One, '');
    Result:= 0;
    var Src: TArray<string>:= TFile.ReadAllLines(TPath.Combine(pDir, Cases));
    for var I: Integer:= 0 to High(Src) do
      if TH12.Match(Src[I], 'silent-rebind ''') then
        Result:= I + 1;
    var At: TArray<TJSONValue>:= SitesAt(Plan, Result - 1);
    var Site: TJSONValue:= if Length(At) > 0 then At[0] else nil;
    var BCount: TJSONValue:= Binding(Site, 'Count');
    var BValue: TJSONValue:= Binding(Site, 'Value');
    var BTag: TJSONValue:= Binding(Site, 'Tag');
    pRec.Add(LabCCount, (S(BCount, 'prefixed') = 'true') and S(BCount, 'before').StartsWith('UwTypes.TBase.Count', True), BindingText(BCount));
    pRec.Add(LabCValue, (S(BValue, 'prefixed') = 'true') and S(BValue, 'before').StartsWith('UwTypes.TMid.Value', True), BindingText(BValue));
    pRec.Add(LabCTag, (S(BTag, 'prefixed') = 'true') and S(BTag, 'before').StartsWith('UwTypes.TBase.Tag', True), BindingText(BTag));
    pRec.Add(LabCWriteln, S(Binding(Site, 'Writeln'), 'prefixed') <> 'true', '');
    pRec.Add(LabCFree, AnyPrefixed(Plan, 'Free'), '');
    pRec.Add(LabCHelper, AnyPrefixed(Plan, 'HelperOnly'), '');
    pRec.Add(LabCVariant, AnyPrefixed(Plan, 'AsInt'), '');
  finally
    Plan.Free;
  end;

  // (d) positive control: no library, no closure, no candidate on a class
  Plan:= InvokePlan(pRun, pDir, Cases, 'none');
  try
    var ClassCount: Integer:= 0;
    var Wrong: Integer:= 0;
    var Detail: string:= '';
    var RecordOk: Boolean:= False;
    for var Site: TJSONValue in Arr(Plan, 'sites') do
    begin
      var T: string:= S(Site, 'target');
      if SameText(T, 'pMid') or SameText(T, 'Mid') or SameText(T, 'H') then
      begin
        Inc(ClassCount);
        if S(Site, 'refusal') <> 'unresolved-ancestor' then
          Inc(Wrong);
        Detail:= Detail + T + '=' + S(Site, 'refusal') + ';';
      end;
      if SameText(T, 'FPt') and (S(Site, 'refusal') = '') then
        RecordOk:= True;
    end;
    pRec.Add(LabDClass, (ClassCount >= MinClassSites) and (Wrong = 0), Detail);
    pRec.Add(LabDRecord, RecordOk, '');
  finally
    Plan.Free;
  end;
end;

procedure CheckSilentRebind(pRec: TC4Rec; const pRun: TRun; pRebindLine: Integer);
begin
  var D: string:= NewCopy(pRun, 'seam');
  InvokeIndex(pRun, D);
  var Before: TBytes:= Bytes(D, Cases);
  var Res: TApply;
  SetEnvironmentVariable(SkipVar, 'Count');
  try
    Res:= InvokeApply(pRun, D, Cases, pRebindLine - 1);
  finally
    SetEnvironmentVariable(SkipVar, nil);
  end;
  try
    pRec.Add(LabEExit, Res.Code = 1, 'exit ' + Res.Code.ToString);
    pRec.Add(LabERebind, S(Res.J, 'apply.refusal') = 'rebind-after', S(Res.J, 'apply.refusal') + ': ' + S(Res.J, 'apply.detail'));
    var Hit: Boolean:= False;
    var Shown: string:= '';
    for var E: TJSONValue in Arr(Res.J, 'apply.rebinds') do
    begin
      if TH12.Match(E.Value, 'Count: UwTypes\.TBase\.Count.* -> UwCases\.CaseSilentRebind\.Count') then
        Hit:= True;
      Shown:= Shown + E.Value + ' || ';  // dl:ok concat-in-loop@7b91 -- REVIEWED 2026-12-23 PS25-11C: a handful of short pieces (at most a few dozen); string.Join would only move the loop
    end;
    pRec.Add(LabENames, Hit, Shown);
  finally
    Res.J.Free;
  end;
  pRec.Add(LabERestored, SameBytes(Bytes(D, Cases), Before), '');
  // rebind-after is reached only when the gate's after build PASSED: the under-prefixed text compiles, and would print 1000 + 4.
  var P: string:= TPath.Combine(D, Cases);
  TFile.WriteAllText(P, TFile.ReadAllText(P).Replace('with M do'#13#10'      Writeln(''silent-rebind '', Count + Value, '' tag '', Tag);',
    'Writeln(''silent-rebind '', Count + M.Value, '' tag '', M.Tag);'), TEncoding.ASCII);
  pRec.Add(LabEControl, TH12.Match(BuildAndRun(D), 'silent-rebind 1004 tag 0'), 'expected 1004');
end;

procedure CheckGate(pRec: TC4Rec; const pRun: TRun);
begin
  var D: string:= NewCopy(pRun, 'gate');
  InvokeIndex(pRun, D);
  var Before: TBytes:= Bytes(D, Cases);
  // The same seam on the whole file: elsewhere a bare Count has no local to fall back on (E2003).
  var Res: TApply;
  SetEnvironmentVariable(SkipVar, 'Count');
  try
    Res:= InvokeApply(pRun, D, Cases, 0);
  finally
    SetEnvironmentVariable(SkipVar, nil);
  end;
  try
    pRec.Add(LabFCompile, (Res.Code = 1) and (S(Res.J, 'apply.refusal') = 'compile-error'),
      'exit ' + Res.Code.ToString + ' ' + S(Res.J, 'apply.refusal') + ': ' + S(Res.J, 'apply.detail'));
  finally
    Res.J.Free;
  end;
  pRec.Add(LabFRolled, SameBytes(Bytes(D, Cases), Before), '');
  D:= NewCopy(pRun, 'dirty');
  InvokeIndex(pRun, D);
  Before:= Bytes(D, Cases);
  var P: string:= TPath.Combine(D, Refused);
  TFile.WriteAllText(P, TFile.ReadAllText(P).Replace('unit UwRefused;', 'unit UwRefusedX;'), TEncoding.ASCII);
  Res:= InvokeApply(pRun, D, Cases, 0);
  try
    pRec.Add(LabFDirty, (S(Res.J, 'apply.refusal') = 'dirty-baseline') and SameBytes(Bytes(D, Cases), Before), S(Res.J, 'apply.refusal'));
  finally
    Res.J.Free;
  end;
end;

procedure CheckApply(pRec: TC4Rec; const pRun: TRun; const pGolden: string);
begin
  var D: string:= NewCopy(pRun, 'apply');
  InvokeIndex(pRun, D);
  var Res: TApply:= InvokeApply(pRun, D, Cases, 0);
  try
    pRec.Add(LabGApplied, (Res.Code = 0) and (S(Res.J, 'apply.applied') = 'true'),
      'exit ' + Res.Code.ToString + ' ' + S(Res.J, 'apply.refusal') + ': ' + S(Res.J, 'apply.detail'));
    var Copies: Integer:= 0;
    for var Dir: string in RunScratch(pRun) do
      Inc(Copies, Length(TDirectory.GetFiles(Dir, 'after-proof.sqlite*')));
    pRec.Add(LabGNoCopy, Copies = 0, Copies.ToString);
    pRec.Add(LabGProof, N(Res.J, 'apply.proof_points') > MinProof, S(Res.J, 'apply.proof_points'));
  finally
    Res.J.Free;
  end;
  var Raw: TBytes:= Bytes(D, Cases);
  var High8: Integer:= 0;
  for var B: Byte in Raw do
    if B > AsciiMax then
      Inc(High8);
  pRec.Add(LabGAscii, High8 = 0, '');
  var Txt: string:= TEncoding.ASCII.GetString(Raw);
  pRec.Add(LabGCrlf, not Txt.Replace(#13#10, '').Contains(#10), '');
  var Left: Integer:= TH12.Cnt(Txt, '(?m)^\s*with\s');
  pRec.Add(LabGOneWith, Left = 1, Left.ToString);
  pRec.Add(LabGPrefix, TH12.Match(Txt, 'M\.Count \+ M\.Value'), 'not found');
  pRec.Add(LabGAsCast, TH12.Match(Txt, '\(pO as TMid\)\.Value:= 5'), 'not found');
  pRec.Add(LabGThen, TH12.Match(Txt, '(?s)if pFlag then\s+begin\s+S\.AsInt:= 70000'), 'not found');
  pRec.Add(LabGUnwrap, TH12.Match(Txt, 'FPt\.X:= 1;\r\n  FPt\.Y:= FPt\.X \+ 1;'), 'not found');
  var Out: string:= BuildAndRun(D);
  pRec.Add(LabGOutput, Out = pGolden, '--- golden'#10 + pGolden + '--- now'#10 + Out);

  // (h) second pass
  TDLProcess.Run(pRun.Exe, ['index', '--project', TPath.Combine(D, 'UwDemo.dproj'), '--db', TT4fDb.Guard(TPath.Combine(D, 'uw.sqlite'))], pRun.Work);
  Res:= InvokeApply(pRun, D, Cases, 0);
  try
    pRec.Add(LabHApplied, (Res.Code = 0) and (S(Res.J, 'apply.applied') = 'true'),
      'exit ' + Res.Code.ToString + ' ' + S(Res.J, 'apply.refusal') + ': ' + S(Res.J, 'apply.detail'));
  finally
    Res.J.Free;
  end;
  Txt:= TFile.ReadAllText(TPath.Combine(D, Cases));
  pRec.Add(LabHNoWith, TH12.Cnt(Txt, '(?m)^\s*with\s') = 0, '');
  pRec.Add(LabHOuter, TH12.Match(Txt, 'B\.Count:= B\.Value \+ A\.X'), 'not found');
  Out:= BuildAndRun(D);
  pRec.Add(LabHOutput, Out = pGolden, '--- golden'#10 + pGolden + '--- now'#10 + Out);

  // (i) stale
  TFile.AppendAllText(TPath.Combine(D, Refused), #13#10'{ edited after the index }'#13#10, TEncoding.ASCII);
  var Plan: TJSONValue:= InvokePlan(pRun, D, Refused, pRun.Lib);
  try
    var Sites: TArray<TJSONValue>:= Arr(Plan, 'sites');
    var Other: Integer:= 0;
    for var Site: TJSONValue in Sites do
      if S(Site, 'refusal') <> 'stale-file' then
        Inc(Other);
    pRec.Add(LabIStale, (Other = 0) and (Length(Sites) > 0), S(Plan, 'refused'));
  finally
    Plan.Free;
  end;
end;

procedure CheckScope(pRec: TC4Rec; const pRun: TRun);
begin
  // (j) int2 1.44.1: a failed apply (rebind-after, gate refusal, nothing-to-apply) names no log, so it leaves no folder.
  var LeftDirs: TArray<string>:= RunScratch(pRun);
  pRec.Add(LabJNoLeft, Length(LeftDirs) = 0, string.Join(' ', LeftDirs));
  // (k) positive control for the (g)/(j) scope: a planted folder of THIS run is seen (plain and GUID-suffixed forms); a foreign run's is not.
  var Own1: string:= TPath.Combine(ScratchRoot, 'draglint_cyclefix_' + pRun.Token + '_unwith');
  var Own2: string:= TPath.Combine(ScratchRoot, 'draglint_cyclefix_' + pRun.Token + '_0badf00d_unwith');
  var Alien: string:= TPath.Combine(ScratchRoot, 'draglint_cyclefix_' + pRun.Token.Replace('x', '9x') + '_unwith');
  try
    for var P: string in [Own1, Own2, Alien] do
      TDirectory.CreateDirectory(P);
    var Seen: TArray<string>:= RunScratch(pRun);
    var Has1: Boolean:= False;
    var Has2: Boolean:= False;
    var HasAlien: Boolean:= False;
    for var P: string in Seen do
    begin
      Has1:= Has1 or SameText(ExcludeTrailingPathDelimiter(P), Own1);
      Has2:= Has2 or SameText(ExcludeTrailingPathDelimiter(P), Own2);
      HasAlien:= HasAlien or SameText(ExcludeTrailingPathDelimiter(P), Alien);
    end;
    pRec.Add(LabKScope, (Length(Seen) = 2) and Has1 and Has2 and not HasAlien, string.Join(' ', Seen));
  finally
    for var P: string in [Own1, Own2, Alien] do
      if TDirectory.Exists(P) then
        TDirectory.Delete(P, True);
  end;
end;

procedure RunChecks(pRec: TC4Rec; const pRun: TRun);
begin
  SetEnvironmentVariable(HiddenVar, 'hidden');
  // the untouched program's output: what every rewrite must reproduce
  var Golden: string:= BuildAndRun(NewCopy(pRun, 'base'));
  pRec.Add(LabBase, TH12.Match(Golden, 'silent-rebind 7 tag 0') and TH12.Match(Golden, 'locals 1000 2000'), Golden);
  var D: string:= NewCopy(pRun, 'plan');
  InvokeIndex(pRun, D);
  CheckUsage(pRec, pRun, D);
  CheckRefusals(pRec, pRun, D);
  var RebindLine: Integer:= CheckCandidates(pRec, pRun, D);
  CheckSilentRebind(pRec, pRun, RebindLine);
  CheckGate(pRec, pRun);
  CheckApply(pRec, pRun, Golden);
  CheckScope(pRec, pRun);
end;

procedure TDLPs2511cUnwithTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Source: string:= GetEnvironmentVariable(LibraryEnv);
  if Source = '' then
    Source:= LibrarySource;
  var Root: string:= TDLWorkDir.New('ps2511c-unwith');
  try
    TDirectory.CreateDirectory(TPath.Combine(Root, 'lib'));
    var Run: TRun;
    Run.Lib:= TT4fDb.ScratchCopy(Source, TPath.Combine(Root, 'lib'));
    if Run.Lib = '' then
    begin
      FSkip:= 'SKIP: no platform library (' + Source + ')';
      Exit;
    end;
    Run.Work:= TPath.Combine(Root, 'work');
    TDirectory.CreateDirectory(Run.Work);
    Run.Exe:= TH12.NewEngine(TT3.Exe, TPath.Combine(Root, 'eng'), '');
    // the trailing 'x' keeps uw12x from matching uw123x, so a concurrent run cannot fail (g)/(j)
    Run.Token:= 'uw' + GetCurrentProcessId.ToString + 'x';
    SetEnvironmentVariable(ScratchPidVar, PChar(Run.Token));
    TT4eDcc.BeginTwinBudget;
    try
      RunChecks(FRec, Run);
    finally
      TT4eDcc.EndTwinBudget;
      SetEnvironmentVariable(ScratchPidVar, nil);
      SetEnvironmentVariable(SkipVar, nil);
      SetEnvironmentVariable(HiddenVar, nil);
    end;
  finally
    TDLWorkDir.Drop(Root);
  end;
end;

procedure TDLPs2511cUnwithTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2511cUnwithTest.T1Ps2511cUnwithCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Ps2511cUnwithCheck', AllLabels);
  TDUnitX.RegisterTestFixture(TDLPs2511cUnwithTest);

end.
