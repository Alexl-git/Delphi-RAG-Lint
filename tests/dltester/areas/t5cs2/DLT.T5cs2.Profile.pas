unit DLT.T5cs2.Profile;

/// <summary>Twin of tests\preprocess\run_profile.ps1 (PP-Task-7 define-profile resolver): the staged engine verbs `pp-profile --dproj F [--platform P] [--config C]` (one lowercased, sorted define per line) and `project-facts --dproj F --platform P --config C --json` are spawned for the fixtures of tests\preprocess\fixtures (sample, platform_groups, replace_groups, custom_configs, a missing .dproj) and every Check of the runner is one test.</summary>
/// <remarks>Every runner Check is one test (id = the runner's check name, 1:1). The whole script runs ONCE in [SetupFixture] with spawned engines (stderr discarded as the runner's 2>$null does); the scratch folder is the fixture's TC4Fx work dir, so no drag-lint-lint.json is picked up (the runner's neutral cwd C:\TEMP). Category t5cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_profile.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs2')]
  TDLT5cs2ProfileTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure ProfileCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

var
  GRec: TC4Rec;
  GFx: TC4Fx;
  GFixDir: string;

procedure Check(const pName: string; pOk: Boolean);
begin
  GRec.Add(pName, pOk, 'FAIL  ' + pName);
end;

/// <summary>The runner's Profile: pp-profile stdout lines, trimmed, lowercased, empties dropped.</summary>
function Profile(const pDproj, pPlatform, pConfig: string): TArray<string>;
begin
  var A: TArray<string>:= ['pp-profile', '--dproj', pDproj];
  if pPlatform <> '' then
    A:= A + ['--platform', pPlatform];
  if pConfig <> '' then
    A:= A + ['--config', pConfig];
  var Lines: TStringList:= TStringList.Create;
  try
    Lines.Text:= TT3.Go(GFx, A).StdOut;
    var L: TArray<string>:= nil;
    for var S in Lines do
      if Trim(S) <> '' then
        L:= L + [LowerCase(Trim(S))];
    Result:= L;
  finally
    Lines.Free;
  end;
end;

function Has(const pSet: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var S in pSet do
    if S = pName then
      Exit(True);
end;

/// <summary>The runner's Facts: project-facts --json parsed from the first '{'.</summary>
function Facts(const pDproj, pPlatform, pConfig: string): TJSONObject;
begin
  var Raw: string:= TT3.Go(GFx, ['project-facts', '--dproj', pDproj, '--platform', pPlatform, '--config', pConfig, '--json']).StdOut;
  var P: Integer:= Pos('{', Raw);
  Result:= nil;
  if P > 0 then
    Result:= TJSONObject.ParseJSONValue(Copy(Raw, P, MaxInt)) as TJSONObject;  // nil when project-facts printed no JSON: the Fact* readers below read nil as empty, so each facts check fails
end;

function FactNames(pF: TJSONObject): TArray<string>;
begin
  Result:= nil;
  if pF = nil then
    Exit;
  var Defs: TJSONArray:= pF.GetValue('defines') as TJSONArray;
  if Defs <> nil then
    for var V in Defs do
      Result:= Result + [LowerCase((V as TJSONObject).GetValue<string>('name'))];
end;

function FactStr(pF: TJSONObject; const pKey: string): string;
begin
  Result:= '';
  if (pF <> nil) and (pF.GetValue(pKey) <> nil) then
    Result:= pF.GetValue(pKey).Value;
end;

/// <summary>Defines entries of project-facts whose name equals pName (case-sensitive, as -eq in the runner on these names).</summary>
function FactDefs(pF: TJSONObject; const pName: string): TArray<TJSONObject>;
begin
  Result:= nil;
  if pF = nil then
    Exit;
  var Defs: TJSONArray:= pF.GetValue('defines') as TJSONArray;
  if Defs <> nil then
    for var V in Defs do
      if (V as TJSONObject).GetValue<string>('name') = pName then
        Result:= Result + [V as TJSONObject];
end;

function SourcesHave(pO: TJSONObject; const pSrc: string): Boolean;
begin
  Result:= False;
  if pO = nil then
    Exit;
  var Arr: TJSONArray:= pO.GetValue('sources') as TJSONArray;
  if Arr <> nil then
    for var V in Arr do
      if V.Value = pSrc then
        Exit(True);
end;

procedure RunScript;
begin
  var Sample: string:= TPath.Combine(GFixDir, 'sample.dproj');
  var Missing: string:= TPath.Combine(GFixDir, 'no_such_file.dproj');
  // --- Win64 / Release ---
  var Rel64: TArray<string>:= Profile(Sample, 'Win64', 'Release');
  Check('Win64/Release CONTAINS win64 (platform builtin)', Has(Rel64, 'win64'));
  Check('Win64/Release CONTAINS mswindows (platform builtin)', Has(Rel64, 'mswindows'));
  Check('Win64/Release CONTAINS unicode (platform builtin)', Has(Rel64, 'unicode'));
  Check('Win64/Release CONTAINS ver370 (platform builtin)', Has(Rel64, 'ver370'));
  Check('Win64/Release CONTAINS release (Cfg_2 DCC_Define)', Has(Rel64, 'release'));
  Check('Win64/Release CONTAINS custom_base (Base DCC_Define)', Has(Rel64, 'custom_base'));
  Check('Win64/Release NOT debug (Cfg_1 not selected)', not Has(Rel64, 'debug'));
  // --- Win64 / Debug ---
  var Dbg64: TArray<string>:= Profile(Sample, 'Win64', 'Debug');
  Check('Win64/Debug CONTAINS debug (Cfg_1 DCC_Define)', Has(Dbg64, 'debug'));
  Check('Win64/Debug CONTAINS custom_base (Base DCC_Define)', Has(Dbg64, 'custom_base'));
  Check('Win64/Debug NOT release (Cfg_2 not selected)', not Has(Dbg64, 'release'));
  // --- Win32 / Release ---
  var Rel32: TArray<string>:= Profile(Sample, 'Win32', 'Release');
  Check('Win32/Release CONTAINS win32 (platform builtin)', Has(Rel32, 'win32'));
  Check('Win32/Release CONTAINS cpux86 (platform builtin)', Has(Rel32, 'cpux86'));
  Check('Win32/Release NOT win64 (wrong-platform builtin absent)', not Has(Rel32, 'win64'));
  Check('Win32/Release NOT cpu64bits (wrong-platform builtin absent)', not Has(Rel32, 'cpu64bits'));
  // --- PLATFORM PropertyGroups (Base_<P>, Cfg_N_<P>) ---
  var Plat: string:= TPath.Combine(GFixDir, 'platform_groups.dproj');
  var P64d: TArray<string>:= Profile(Plat, 'Win64', 'Debug');
  Check('plat Win64/Debug CONTAINS all_base (Base)', Has(P64d, 'all_base'));
  Check('plat Win64/Debug CONTAINS plat64_only (Base_Win64)', Has(P64d, 'plat64_only'));
  Check('plat Win64/Debug CONTAINS debug (Cfg_1)', Has(P64d, 'debug'));
  Check('plat Win64/Debug CONTAINS cfg1_w64 (Cfg_1_Win64)', Has(P64d, 'cfg1_w64'));
  Check('plat Win64/Debug NOT plat32_only (Base_Win32 is other platform)', not Has(P64d, 'plat32_only'));
  Check('plat Win64/Debug NOT cfg2_w32 (Cfg_2_Win32 not selected)', not Has(P64d, 'cfg2_w32'));
  var P32r: TArray<string>:= Profile(Plat, 'Win32', 'Release');
  Check('plat Win32/Release CONTAINS plat32_only (Base_Win32)', Has(P32r, 'plat32_only'));
  Check('plat Win32/Release CONTAINS cfg2_w32 (Cfg_2_Win32)', Has(P32r, 'cfg2_w32'));
  Check('plat Win32/Release NOT plat64_only (Base_Win64 is other platform)', not Has(P32r, 'plat64_only'));
  Check('plat Win32/Release NOT cfg1_w64 (Cfg_1_Win64 not selected)', not Has(P32r, 'cfg1_w64'));
  var P64r: TArray<string>:= Profile(Plat, 'Win64', 'Release');
  Check('plat Win64/Release NOT cfg1_w64 (Debug platform group not selected)', not Has(P64r, 'cfg1_w64'));
  Check('plat Win64/Release CONTAINS plat64_only (Base_Win64 is config-independent)', Has(P64r, 'plat64_only'));
  // --- REPLACE semantics (X5) ---
  var Repl: string:= TPath.Combine(GFixDir, 'replace_groups.dproj');
  var R64d: TArray<string>:= Profile(Repl, 'Win64', 'Debug');
  Check('repl Win64/Debug CONTAINS w64_only (Base_Win64 replaces)', Has(R64d, 'w64_only'));
  Check('repl Win64/Debug CONTAINS debug (Cfg_1 appends, token first)', Has(R64d, 'debug'));
  Check('repl Win64/Debug NOT base_a (replaced by Base_Win64)', not Has(R64d, 'base_a'));
  Check('repl Win64/Debug CONTAINS win64 (builtins survive a replace)', Has(R64d, 'win64'));
  var R32d: TArray<string>:= Profile(Repl, 'Win32', 'Debug');
  Check('repl Win32/Debug CONTAINS base_a (no replace on Win32)', Has(R32d, 'base_a'));
  Check('repl Win32/Debug CONTAINS debug', Has(R32d, 'debug'));
  var R32r: TArray<string>:= Profile(Repl, 'Win32', 'Release');
  Check('repl Win32/Release CONTAINS only_r32 (Cfg_2_Win32 replaces)', Has(R32r, 'only_r32'));
  Check('repl Win32/Release NOT release (replaced by Cfg_2_Win32)', not Has(R32r, 'release'));
  Check('repl Win32/Release NOT base_a (replaced by Cfg_2_Win32)', not Has(R32r, 'base_a'));
  var R64r: TArray<string>:= Profile(Repl, 'Win64', 'Release');
  Check('repl Win64/Release CONTAINS release (appends after replace)', Has(R64r, 'release'));
  Check('repl Win64/Release NOT base_a', not Has(R64r, 'base_a'));
  // --- CONFIG NAMES map through the .dproj (X5) ---
  var Cust: string:= TPath.Combine(GFixDir, 'custom_configs.dproj');
  var C64d: TArray<string>:= Profile(Cust, 'Win64', 'Debug');
  Check('cust Win64/Debug CONTAINS debug (Debug is Cfg_2 here)', Has(C64d, 'debug'));
  Check('cust Win64/Debug NOT release (Cfg_1 is Release here)', not Has(C64d, 'release'));
  Check('cust Win64/Debug NOT rel_w64', not Has(C64d, 'rel_w64'));
  var C64r: TArray<string>:= Profile(Cust, 'Win64', 'Release');
  Check('cust Win64/Release CONTAINS release + rel_w64', Has(C64r, 'release') and Has(C64r, 'rel_w64'));
  Check('cust Win64/Release NOT debug', not Has(C64r, 'debug'));
  var C64p: TArray<string>:= Profile(Cust, 'Win64', 'Profiling');
  Check('cust Win64/Profiling CONTAINS profiling + prof_w64 (Cfg_3, Cfg_3_Win64)', Has(C64p, 'profiling') and Has(C64p, 'prof_w64'));
  Check('cust Win64/Profiling CONTAINS release + rel_w64 (parent Cfg_1 chain)', Has(C64p, 'release') and Has(C64p, 'rel_w64'));
  Check('cust Win64/Profiling CONTAINS all_base', Has(C64p, 'all_base'));
  Check('cust Win64/Profiling NOT debug (not Cfg_2)', not Has(C64p, 'debug'));
  var C32p: TArray<string>:= Profile(Cust, 'Win32', 'Profiling');
  Check('cust Win32/Profiling NOT prof_w64 / rel_w64 (other platform)', not (Has(C32p, 'prof_w64') or Has(C32p, 'rel_w64')));
  var C64s: TArray<string>:= Profile(Cust, 'Win64', 'Staging');
  Check('cust Win64/Staging CONTAINS staging + all_base', Has(C64s, 'staging') and Has(C64s, 'all_base'));
  Check('cust Win64/Staging NOT release / debug (parent is Base)', not (Has(C64s, 'release') or Has(C64s, 'debug')));
  // --- project-facts reads the SAME effective set (X5 follow-up) ---
  var Fr: TJSONObject:= Facts(Repl, 'Win64', 'Debug');
  var Fr32: TJSONObject:= Facts(Repl, 'Win32', 'Release');
  var Fc: TJSONObject:= Facts(Cust, 'Win64', 'Debug');
  var Fp: TJSONObject:= Facts(Cust, 'Win64', 'Profiling');
  var Plat2: TJSONObject:= Facts(Plat, 'Win64', 'Debug');
  try
    Check('facts repl Win64/Debug NOT base_a (Base_Win64 replaces)', (Fr <> nil) and not Has(FactNames(Fr), 'base_a'));
    Check('facts repl Win64/Debug CONTAINS w64_only + debug', Has(FactNames(Fr), 'w64_only') and Has(FactNames(Fr), 'debug'));
    Check('facts repl Win32/Release NOT release / base_a (Cfg_2_Win32 replaces)', (Fr32 <> nil) and not (Has(FactNames(Fr32), 'release') or Has(FactNames(Fr32), 'base_a')));
    Check('facts cust Win64/Debug cfg = Cfg_2 (swapped alias)', FactStr(Fc, 'cfg') = 'Cfg_2');
    Check('facts cust Win64/Debug CONTAINS debug, NOT release', Has(FactNames(Fc), 'debug') and not Has(FactNames(Fc), 'release'));
    Check('facts cust Win64/Profiling cfg = Cfg_3, config = Profiling', (FactStr(Fp, 'cfg') = 'Cfg_3') and (FactStr(Fp, 'config') = 'Profiling'));
    Check('facts cust Win64/Profiling CONTAINS profiling + release (chain)', Has(FactNames(Fp), 'profiling') and Has(FactNames(Fp), 'release'));
    var Fpb: TArray<TJSONObject>:= FactDefs(Fp, 'ALL_BASE');
    Check('facts cust: ALL_BASE source is Base', (Length(Fpb) = 1) and SourcesHave(Fpb[0], 'Base'));
    var Both: TArray<TJSONObject>:= FactDefs(Plat2, 'win64');
    Check('facts platform_groups: builtin win64 still reported', (Length(Both) = 1) and SourcesHave(Both[0], 'builtin'));
  finally
    Fr.Free;
    Fr32.Free;
    Fc.Free;
    Fp.Free;
    Plat2.Free;
  end;
  // --- nonexistent .dproj -> Win64 builtins only, no crash ---
  var None: TArray<string>:= Profile(Missing, 'Win64', 'Release');
  Check('missing.dproj CONTAINS win64 (builtins still returned)', Has(None, 'win64'));
  Check('missing.dproj CONTAINS unicode (builtins still returned)', Has(None, 'unicode'));
  Check('missing.dproj NOT custom_base (no .dproj parsed)', not Has(None, 'custom_base'));
  Check('missing.dproj NOT release (no .dproj parsed)', not Has(None, 'release'));
end;

procedure TDLT5cs2ProfileTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GRec:= FRec;
  GFx:= TC4Fx.Create('t5cs2profile');
  GFixDir:= TDLPaths.Repo('tests\preprocess\fixtures');
  try
    RunScript;
  finally
    GFx.Free;
    GFx:= nil;
  end;
end;

procedure TDLT5cs2ProfileTest.TearDownFixture;
begin
  GRec:= nil;
  FRec.Free;
end;

procedure TDLT5cs2ProfileTest.ProfileCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('ProfileCheck', [
    'Win64/Release CONTAINS win64 (platform builtin)',
    'Win64/Release CONTAINS mswindows (platform builtin)',
    'Win64/Release CONTAINS unicode (platform builtin)',
    'Win64/Release CONTAINS ver370 (platform builtin)',
    'Win64/Release CONTAINS release (Cfg_2 DCC_Define)',
    'Win64/Release CONTAINS custom_base (Base DCC_Define)',
    'Win64/Release NOT debug (Cfg_1 not selected)',
    'Win64/Debug CONTAINS debug (Cfg_1 DCC_Define)',
    'Win64/Debug CONTAINS custom_base (Base DCC_Define)',
    'Win64/Debug NOT release (Cfg_2 not selected)',
    'Win32/Release CONTAINS win32 (platform builtin)',
    'Win32/Release CONTAINS cpux86 (platform builtin)',
    'Win32/Release NOT win64 (wrong-platform builtin absent)',
    'Win32/Release NOT cpu64bits (wrong-platform builtin absent)',
    'plat Win64/Debug CONTAINS all_base (Base)',
    'plat Win64/Debug CONTAINS plat64_only (Base_Win64)',
    'plat Win64/Debug CONTAINS debug (Cfg_1)',
    'plat Win64/Debug CONTAINS cfg1_w64 (Cfg_1_Win64)',
    'plat Win64/Debug NOT plat32_only (Base_Win32 is other platform)',
    'plat Win64/Debug NOT cfg2_w32 (Cfg_2_Win32 not selected)',
    'plat Win32/Release CONTAINS plat32_only (Base_Win32)',
    'plat Win32/Release CONTAINS cfg2_w32 (Cfg_2_Win32)',
    'plat Win32/Release NOT plat64_only (Base_Win64 is other platform)',
    'plat Win32/Release NOT cfg1_w64 (Cfg_1_Win64 not selected)',
    'plat Win64/Release NOT cfg1_w64 (Debug platform group not selected)',
    'plat Win64/Release CONTAINS plat64_only (Base_Win64 is config-independent)',
    'repl Win64/Debug CONTAINS w64_only (Base_Win64 replaces)',
    'repl Win64/Debug CONTAINS debug (Cfg_1 appends, token first)',
    'repl Win64/Debug NOT base_a (replaced by Base_Win64)',
    'repl Win64/Debug CONTAINS win64 (builtins survive a replace)',
    'repl Win32/Debug CONTAINS base_a (no replace on Win32)',
    'repl Win32/Debug CONTAINS debug',
    'repl Win32/Release CONTAINS only_r32 (Cfg_2_Win32 replaces)',
    'repl Win32/Release NOT release (replaced by Cfg_2_Win32)',
    'repl Win32/Release NOT base_a (replaced by Cfg_2_Win32)',
    'repl Win64/Release CONTAINS release (appends after replace)',
    'repl Win64/Release NOT base_a',
    'cust Win64/Debug CONTAINS debug (Debug is Cfg_2 here)',
    'cust Win64/Debug NOT release (Cfg_1 is Release here)',
    'cust Win64/Debug NOT rel_w64',
    'cust Win64/Release CONTAINS release + rel_w64',
    'cust Win64/Release NOT debug',
    'cust Win64/Profiling CONTAINS profiling + prof_w64 (Cfg_3, Cfg_3_Win64)',
    'cust Win64/Profiling CONTAINS release + rel_w64 (parent Cfg_1 chain)',
    'cust Win64/Profiling CONTAINS all_base',
    'cust Win64/Profiling NOT debug (not Cfg_2)',
    'cust Win32/Profiling NOT prof_w64 / rel_w64 (other platform)',
    'cust Win64/Staging CONTAINS staging + all_base',
    'cust Win64/Staging NOT release / debug (parent is Base)',
    'facts repl Win64/Debug NOT base_a (Base_Win64 replaces)',
    'facts repl Win64/Debug CONTAINS w64_only + debug',
    'facts repl Win32/Release NOT release / base_a (Cfg_2_Win32 replaces)',
    'facts cust Win64/Debug cfg = Cfg_2 (swapped alias)',
    'facts cust Win64/Debug CONTAINS debug, NOT release',
    'facts cust Win64/Profiling cfg = Cfg_3, config = Profiling',
    'facts cust Win64/Profiling CONTAINS profiling + release (chain)',
    'facts cust: ALL_BASE source is Base',
    'facts platform_groups: builtin win64 still reported',
    'missing.dproj CONTAINS win64 (builtins still returned)',
    'missing.dproj CONTAINS unicode (builtins still returned)',
    'missing.dproj NOT custom_base (no .dproj parsed)',
    'missing.dproj NOT release (no .dproj parsed)'
  ]);
  TDUnitX.RegisterTestFixture(TDLT5cs2ProfileTest);

end.
