unit DLT.Ps2608a.PipemodLayout;

/// <summary>Twin of run_pipemod_layout_guard.ps1: the data modules (PIPEMOD) are built, staged and shipped in ONE layout (modules\dl-data-kind.exe PE32+ for firebird, csv, excel; modules\x86\dl-data-paradox.exe PE32), the test-only dl-data-fake.exe is never staged, and the 32-bit engine folders third_party\dll-win32 and third_party\dll hold no module and no 32-bit drag-lint*.exe. Section A runs the layout functions of build\PipeModLayout.ps1 on synthetic folders (controls that must fire on each known-bad layout and stay quiet on the good one), B reads the build / pack / installer wiring, C checks the real tree.</summary>
/// <remarks>All checks of the runner, one test case each (the ids are the runner's messages; the two ids that named the repo path in the runner omit it). The layout functions are the product script build\PipeModLayout.ps1, so section A spawns pwsh to run them (PWSH-ALLOW.tsv SUBJECT row). The runner's parameters map to environment variables: -Repo = DLTESTER_REPO, -EngineDir = DLTESTER_PIPEMOD_ENGINEDIR, -RequireModules = DLTESTER_PIPEMOD_REQUIRE_MODULES (any value); -Scratch is always a fresh folder. When the engine folder has no modules\ and none is required, the last check records a SKIP as the runner does (it prints [SKIP], counts nothing). Category ps2608a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_pipemod_layout_guard.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@1c7e -- REVIEWED 2026-12-23 PS26-08A: DUnitX fixture shape: the runner calls SetupFixture, TearDownFixture and the provider test by RTTI, the recorder holds the verdicts
  [Category('ps2608a')]
  TDLPs2608aPipemodLayoutTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PipemodLayoutCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Hash,
  DLT.T2c4.Common,
  DLT.Paths,
  DLT.Process;

const
  IDS: array[0..40] of string = (
    'build\PipeModLayout.ps1 exists',
    'PipeModLayout.ps1 defines Test-PipeModLayout, Test-PipeModForbiddenDirs, Copy-PipeModules, Get-PipeModShipped',
    'x64 / x86 sample images present',
    'negative control: the good layout has no problem',
    'positive control: a 32-bit image in modules\ fires',
    'positive control: a 64-bit image in modules\x86\ fires',
    'positive control: the test-only fake in modules\ fires',
    'positive control: the test-only fake in modules\x86\ fires',
    'positive control: -RequireAll names a missing shipped module',
    'positive control: -RequireAll names a missing excel module',
    'negative control: without -RequireAll a partial layout is not a problem',
    'positive control: an exe outside modules\ and modules\x86\ fires',
    'positive control: a module in third_party\dll-win32\ fires',
    'positive control: a 32-bit drag-lint.exe in third_party\dll\ fires',
    'positive control: a 32-bit drag-lint*.exe deeper in third_party\dll\ fires',
    'negative control: a BPL, a DLL and a 64-bit image do not fire',
    'Copy-PipeModules packs the 4 shipped modules byte-identical',
    'positive control: Copy-PipeModules refuses a layout with the fake',
    'positive control: the refused pack wrote nothing',
    'controls ran',
    'the shipped set is firebird Win64, csv Win64, excel Win64, paradox Win32',
    'build_pipemod_all.bat builds exactly the shipped set',
    'build_pipemod_all.bat never builds or stages the fake',
    'build_pipemod_all.bat stages through stage-pipemod.ps1',
    'stage-pipemod.ps1 copies through stage-engine.ps1 and refuses the 32-bit folders',
    'build_draglint_win64.bat calls build_pipemod_all.bat',
    'pack-lint-release.ps1 builds the modules',
    'pack-lint-release.ps1 packs them with Copy-PipeModules',
    'pack-lint-release.ps1 verifies them in the zip',
    'drag-lint.iss has one Source line for {#EngineDir}\modules\*',
    'drag-lint.iss: modules go to {app}\bin\modules, core, recursesubdirs',
    'drag-lint.iss: the fake is excluded',
    'Build-Installer.ps1 checks the module layout before ISCC',
    'dl-data-firebird.dproj targets Win64 only',
    'dl-data-csv.dproj targets Win64 only',
    'dl-data-excel.dproj targets Win64 only',
    'dl-data-paradox.dproj targets Win32 only',
    'positive control: the module-copy detector fires',
    'no build / installer / tools script copies a module into a 32-bit engine folder',
    'the real 32-bit engine folders hold no module and no 32-bit drag-lint*.exe',
    'the staged engine layout is complete and at the right bitness');
  SHIPPED_SET = 'firebird:Win64,csv:Win64,excel:Win64,paradox:Win32';
  SHIPPED_KINDS: array[0..3] of string = ('firebird', 'csv', 'excel', 'paradox');
  COPY_TO_32 = '^\s*(copy|xcopy|robocopy|Copy-Item)\b.*dl-data-.*(dll-win32|third_party.dll\\)';
  OPT_ICM = [roIgnoreCase, roMultiLine];

var
  GRepo: string;
  GLib: string;

/// <summary>The lines pRx matches nowhere / somewhere: case-insensitive, multiline (the runner's (?im)).</summary>
function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, OPT_ICM);
end;

/// <summary>File text, or '' when the file does not exist (the runner's Read-Text).</summary>
function ReadText(const pPath: string): string;
begin
  Result:= (if TFile.Exists(pPath) then TFile.ReadAllText(pPath) else '');
end;

/// <summary>Runs pCmd in pwsh with build\PipeModLayout.ps1 dot-sourced; returns the non-blank output lines.</summary>
function Ps(const pCmd: string): TArray<string>;
begin
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-NonInteractive', '-Command', '. ''' + GLib + '''; ' + pCmd], GRepo);
  Result:= nil;
  for var L: string in R.StdOut.Replace(#13#10, #10).Split([#10]) do
    if L.Trim <> '' then
      Result:= Result + [L];
end;

/// <summary>The problems of Test-PipeModLayout for pDir.</summary>
function LayoutProblems(const pDir: string; pRequireAll: Boolean): TArray<string>;
begin
  Result:= Ps('Test-PipeModLayout -EngineDir ''' + pDir + '''' + (if pRequireAll then ' -RequireAll' else ''));
end;

/// <summary>The problems of Test-PipeModForbiddenDirs for pRepo.</summary>
function ForbiddenProblems(const pRepo: string): TArray<string>;
begin
  Result:= Ps('Test-PipeModForbiddenDirs -Repo ''' + pRepo + '''');
end;

/// <summary>The problems joined as the runner prints them.</summary>
function Joined(const pLines: TArray<string>): string;
begin
  Result:= string.Join('; ', pLines);
end;

/// <summary>Builds a synthetic layout under pRoot\pName: each entry is rel|source.</summary>
function NewLayout(const pRoot, pName: string; const pFiles: TArray<string>): string;
begin
  Result:= TPath.Combine(pRoot, pName);
  for var E: string in pFiles do
  begin
    var Bar: Integer:= E.IndexOf('|');
    var Dst: string:= TPath.Combine(Result, E.Substring(0, Bar));
    TDirectory.CreateDirectory(ExtractFileDir(Dst));
    TFile.Copy(E.Substring(Bar + 1), Dst, True);
  end;
  TDirectory.CreateDirectory(Result);
end;

/// <summary>SHA-256 of a file as hex.</summary>
function Sha(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath, SHA256);
end;

procedure TDLPs2608aPipemodLayoutTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1PipemodLayoutCheck');
  GRepo:= TDLPaths.RepoRoot;
  var EngineDir: string:= GetEnvironmentVariable('DLTESTER_PIPEMOD_ENGINEDIR');
  if EngineDir = '' then
    EngineDir:= TPath.Combine(GRepo, 'third_party\dll-win64');
  var RequireModules: Boolean:= GetEnvironmentVariable('DLTESTER_PIPEMOD_REQUIRE_MODULES') <> '';
  GLib:= TPath.Combine(GRepo, 'build\PipeModLayout.ps1');
  var Fx: TC4Fx:= TC4Fx.Create('ps2608a-pm');
  try
    var Scratch: string:= Fx.P('layouts');
    FRec.Add(IDS[0], TFile.Exists(GLib));
    var HaveFns: Boolean:= False;
    if TFile.Exists(GLib) then
    begin
      var Cnt: TArray<string>:= Ps('@(''Test-PipeModLayout'', ''Test-PipeModForbiddenDirs'', ''Copy-PipeModules'', ''Get-PipeModShipped'') | ForEach-Object { if (Get-Command $_ -ErrorAction SilentlyContinue) { ''HAVE'' } }');
      HaveFns:= Length(Cnt) = 4;
    end;
    FRec.Add(IDS[1], HaveFns);
    // A: controls on synthetic layouts
    var X64: string:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\notepad.exe');
    var X86: string:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'SysWOW64\notepad.exe');
    var SamplesOk: Boolean:= TFile.Exists(X64) and TFile.Exists(X86);
    FRec.Add(IDS[2], SamplesOk, '(' + X64 + ', ' + X86 + ')');
    if HaveFns and SamplesOk then
    begin
      TDirectory.CreateDirectory(Scratch);
      var Good: TArray<string>:= ['modules\dl-data-firebird.exe|' + X64, 'modules\dl-data-csv.exe|' + X64, 'modules\dl-data-excel.exe|' + X64,  // dl:ok repeated-string-literal@a441 -- REVIEWED 2026-12-23 PS26-08A: engine argument names and fixture paths copied from the runner, one literal per call site as there
        'modules\x86\dl-data-paradox.exe|' + X86];
      var G: string:= NewLayout(Scratch, 'good', Good);
      var P: TArray<string>:= LayoutProblems(G, True);
      FRec.Add(IDS[3], Length(P) = 0, Joined(P));
      var B: string:= NewLayout(Scratch, 'x86-in-modules', ['modules\dl-data-firebird.exe|' + X86, 'modules\dl-data-csv.exe|' + X64,
        'modules\dl-data-excel.exe|' + X64, 'modules\x86\dl-data-paradox.exe|' + X86]);
      P:= LayoutProblems(B, True);
      FRec.Add(IDS[4], Rx(string.Join(' ', P), 'dl-data-firebird\.exe'), Joined(P));
      B:= NewLayout(Scratch, 'x64-in-x86', ['modules\dl-data-firebird.exe|' + X64, 'modules\dl-data-csv.exe|' + X64, 'modules\dl-data-excel.exe|' + X64,
        'modules\x86\dl-data-paradox.exe|' + X64]);
      P:= LayoutProblems(B, True);
      FRec.Add(IDS[5], Rx(string.Join(' ', P), 'dl-data-paradox\.exe'), Joined(P));
      B:= NewLayout(Scratch, 'fake-staged', Good + ['modules\dl-data-fake.exe|' + X64]);
      P:= LayoutProblems(B, True);
      FRec.Add(IDS[6], Rx(string.Join(' ', P), 'dl-data-fake\.exe'), Joined(P));
      B:= NewLayout(Scratch, 'fake-x86', Good + ['modules\x86\dl-data-fake.exe|' + X86]);
      P:= LayoutProblems(B, True);
      FRec.Add(IDS[7], Rx(string.Join(' ', P), 'dl-data-fake\.exe'), Joined(P));
      B:= NewLayout(Scratch, 'missing', ['modules\dl-data-firebird.exe|' + X64, 'modules\dl-data-csv.exe|' + X64]);
      P:= LayoutProblems(B, True);
      FRec.Add(IDS[8], Rx(string.Join(' ', P), 'dl-data-paradox\.exe'), Joined(P));
      B:= NewLayout(Scratch, 'no-excel', ['modules\dl-data-firebird.exe|' + X64, 'modules\dl-data-csv.exe|' + X64, 'modules\x86\dl-data-paradox.exe|' + X86]);
      P:= LayoutProblems(B, True);
      FRec.Add(IDS[9], Rx(string.Join(' ', P), 'dl-data-excel\.exe'), Joined(P));
      P:= LayoutProblems(B, False);
      FRec.Add(IDS[10], Length(P) = 0, Joined(P));
      B:= NewLayout(Scratch, 'deep', Good + ['modules\x86\old\dl-data-csv.exe|' + X86]);
      P:= LayoutProblems(B, True);
      FRec.Add(IDS[11], Rx(string.Join(' ', P), 'old'), Joined(P));
      var R: string:= NewLayout(Scratch, 'repo-bad', ['third_party\dll-win32\dl-data-csv.exe|' + X64, 'third_party\dll\drag-lint.exe|' + X86,
        'third_party\dll\sub\drag-lint-config.exe|' + X86]);  // exe-freshness: absent (layout fixture path inside a positive control, never a real exe)
      P:= ForbiddenProblems(R);
      FRec.Add(IDS[12], Rx(string.Join(' ', P), 'dll-win32\\dl-data-csv\.exe'), Joined(P));
      FRec.Add(IDS[13], Rx(string.Join(' ', P), 'dll\\drag-lint\.exe'), Joined(P));
      FRec.Add(IDS[14], Rx(string.Join(' ', P), 'drag-lint-config\.exe'), Joined(P));
      R:= NewLayout(Scratch, 'repo-good', ['third_party\dll-win32\dclDragLintWizard.bpl|' + X86, 'third_party\dll-win32\tree-sitter.dll|' + X86,
        'third_party\dll\drag-lint-x64.exe|' + X64]);
      P:= ForbiddenProblems(R);
      FRec.Add(IDS[15], Length(P) = 0, Joined(P));
      // Copy-PipeModules: the pack step
      var Stg: string:= TPath.Combine(Scratch, 'stage-good');
      var Out1: TArray<string>:= Ps('try { Copy-PipeModules -EngineDir ''' + G + ''' -Stage ''' + Stg + ''' | ForEach-Object { ''COPIED:'' + $_ } } catch { ''ERR:'' + $_.Exception.Message }');
      var Copied: TArray<string>:= nil;
      var Err: string:= '';
      for var L: string in Out1 do
        if StartsStr('COPIED:', L) then
          Copied:= Copied + [L.Substring(7)]
        else if StartsStr('ERR:', L) then
          Err:= L;
      var Same: Boolean:= Length(Copied) = 4;
      for var Rel: string in Copied do
        if (not TFile.Exists(TPath.Combine(Stg, Rel))) or (not SameText(Sha(TPath.Combine(G, Rel)), Sha(TPath.Combine(Stg, Rel)))) then
          Same:= False;
      FRec.Add(IDS[16], Same, 'copied=' + string.Join(',', Copied) + ' ' + Err);
      var StgFake: string:= TPath.Combine(Scratch, 'stage-fake');
      B:= NewLayout(Scratch, 'fake-pack', Good + ['modules\dl-data-fake.exe|' + X64]);
      Out1:= Ps('try { Copy-PipeModules -EngineDir ''' + B + ''' -Stage ''' + StgFake + ''' | Out-Null } catch { ''ERR:'' + $_.Exception.Message }');
      Err:= string.Join(' ', Out1);
      FRec.Add(IDS[17], Rx(Err, 'dl-data-fake'), Err);
      FRec.Add(IDS[18], not TDirectory.Exists(TPath.Combine(StgFake, 'modules')));
      FRec.Add(IDS[19], True);
    end
    else
      FRec.Add(IDS[19], False, '(library or sample images missing)');
    // B: wiring
    var Shipped: TArray<string>:= (if HaveFns then Ps('Get-PipeModShipped | ForEach-Object { $_.Kind + '':'' + $_.Platform }') else nil);
    FRec.Add(IDS[20], string.Join(',', Shipped) = SHIPPED_SET);
    var All: string:= ReadText(TPath.Combine(GRepo, 'build\build_pipemod_all.bat'));
    var Built: string:= '';
    for var M: TMatch in TRegEx.Matches(All, '^\s*call\s+"%PM_HERE%_build_pipemod_local\.bat"\s+(\w+)\s+(Win32|Win64)', OPT_ICM) do
      Built:= Built + (if Built = '' then '' else ',') + M.Groups[1].Value + ':' + M.Groups[2].Value;
    FRec.Add(IDS[21], Built = SHIPPED_SET, Built);
    FRec.Add(IDS[22], (All <> '') and (not Rx(All, '^\s*(call|pwsh|copy)\b.*fake')));
    FRec.Add(IDS[23], Rx(All, '^\s*pwsh\s.*stage-pipemod\.ps1'));
    var Stage: string:= ReadText(TPath.Combine(GRepo, 'build\stage-pipemod.ps1'));
    FRec.Add(IDS[24], Rx(Stage, 'stage-engine\.ps1') and Rx(Stage, 'dll-win32'));
    var W64: string:= ReadText(TPath.Combine(GRepo, 'build\build_draglint_win64.bat'));
    FRec.Add(IDS[25], Rx(W64, '^\s*call\s+"%HERE%build_pipemod_all\.bat"'));
    var Pack: string:= ReadText(TPath.Combine(GRepo, 'build\pack-lint-release.ps1'));
    FRec.Add(IDS[26], Rx(Pack, 'build_pipemod_all\.bat'));
    FRec.Add(IDS[27], Rx(Pack, '^\s*[^#\r\n]*Copy-PipeModules\s'));
    FRec.Add(IDS[28], Rx(Pack, 'Get-PipeModShipped'));
    var Iss: string:= ReadText(TPath.Combine(GRepo, 'installer\drag-lint.iss'));
    var IssLines: TArray<string>:= nil;
    for var L: string in Iss.Replace(#13#10, #10).Split([#10]) do
      if Rx(L, '^\s*Source:\s*"\{#EngineDir\}\\modules\\\*"') then
        IssLines:= IssLines + [L];
    FRec.Add(IDS[29], Length(IssLines) = 1);
    var IL: string:= (if Length(IssLines) > 0 then IssLines[0] else '');
    FRec.Add(IDS[30], Rx(IL, 'DestDir:\s*"\{app\}\\bin\\modules"') and Rx(IL, 'Components:\s*core') and Rx(IL, 'recursesubdirs'));
    FRec.Add(IDS[31], Rx(IL, 'Excludes:\s*"[^"]*dl-data-fake'));
    var BI: string:= ReadText(TPath.Combine(GRepo, 'installer\Build-Installer.ps1'));
    FRec.Add(IDS[32], Rx(BI, 'Test-PipeModLayout\s.*-RequireAll'));
    for var K: Integer:= 0 to 3 do
    begin
      var Dproj: string:= TPath.Combine(GRepo, 'src\tools\data-modules\' + SHIPPED_KINDS[K] + '\dl-data-' + SHIPPED_KINDS[K] + '.dproj');
      var Want: string:= (if K = 3 then '1' else '2');
      FRec.Add(IDS[33 + K], Rx(ReadText(Dproj), '<TargetedPlatforms>' + Want + '</TargetedPlatforms>'), Dproj);
    end;
    FRec.Add(IDS[37], TRegEx.IsMatch('copy /Y "x\dl-data-csv.exe" "%ROOT%\third_party\dll-win32\modules\"', COPY_TO_32, [roIgnoreCase]));
    var Hits: string:= '';
    var CopyRx: TRegEx:= TRegEx.Create(COPY_TO_32, [roIgnoreCase]);
    for var D: string in ['build', 'installer', 'tools'] do
      if TDirectory.Exists(TPath.Combine(GRepo, D)) then
        for var F: string in TDirectory.GetFiles(TPath.Combine(GRepo, D), '*', TSearchOption.soAllDirectories) do
        begin
          var Ext: string:= LowerCase(ExtractFileExt(F));
          if (Ext <> '.bat') and (Ext <> '.cmd') and (Ext <> '.ps1') then
            Continue;
          var N: Integer:= 0;
          for var L: string in TFile.ReadAllLines(F) do
          begin
            Inc(N);
            if CopyRx.IsMatch(L) then
              Hits:= Hits + (if Hits = '' then '' else ', ') + ExtractFileName(F) + ':' + N.ToString;
          end;
        end;
    FRec.Add(IDS[38], Hits = '', Hits);
    // C: the real tree
    if HaveFns then
    begin
      var P: TArray<string>:= ForbiddenProblems(GRepo);
      FRec.Add(IDS[39], Length(P) = 0, Joined(P));
      var Mods: string:= TPath.Combine(EngineDir, 'modules');
      if RequireModules or TDirectory.Exists(Mods) then
      begin
        P:= LayoutProblems(EngineDir, True);
        FRec.Add(IDS[40], Length(P) = 0, EngineDir + ' ' + Joined(P));
      end
      else
        FRec.Add(IDS[40], True, 'SKIP ' + Mods + ' does not exist (set DLTESTER_PIPEMOD_REQUIRE_MODULES to demand it)');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2608aPipemodLayoutTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2608aPipemodLayoutTest.T1PipemodLayoutCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PipemodLayoutCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLPs2608aPipemodLayoutTest);

end.
