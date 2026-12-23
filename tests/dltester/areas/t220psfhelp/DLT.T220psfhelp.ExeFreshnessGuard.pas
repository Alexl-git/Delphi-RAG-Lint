unit DLT.T220psfhelp.ExeFreshnessGuard;

/// <summary>Twin of run_exe_freshness.ps1 (register E8, T3k): every exe a PowerShell runner resolves must exist and be no older than the newest source file of the CLI.</summary>
/// <remarks>Runner checks -> tests, 1:1 (26 ids; the runner prints the two canonical-exe freshness lines twice, the twin ANDs both into one id, and
/// one extra id covers a resolved target outside the two canonical exes). Pure Delphi: the scan of tests\run_*.ps1 for quoted ...\drag-lint.exe
/// literals (block and line comments stripped, '# exe-freshness: absent' exemption, RunnerDefaultExe call = the tree's dll-win64 exe), the
/// resolution against the runner dir / repo root / main-checkout remap (W1), the .dproj search-path union (K5), and the mtime comparison are ported
/// from the runner. 2.3 PSFHELP5 ruling (controller): the coverage floor (95 % since 2.3 INT23B, two controls) counts runners retired into a DLTester twin (a parity row
/// autotest__run_X whose file is gone) in numerator and denominator, so retiring a runner no longer lowers it. The twin judges the repo it runs in
/// (DLTESTER_REPO): a stale exe there is the failure the guard exists for. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_exe_freshness.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpExeFreshnessGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole guard once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure ExeFreshnessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.Types,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths;

type
  TExeSite = record
    Line: Integer;
    Literal: string;
    Absent: Boolean;
  end;

const
  EXE_NAME = 'drag-lint.exe';
  RDE_CALL = '["'']\$PSScriptRoot[\\/]lib[\\/]RunnerDefaultExe\.ps1["'']';
  RDE_TARGET = '$PSScriptRoot\..\..\third_party\dll-win64\' + EXE_NAME;
  REL_DBG = 'src\cli\Win64\Debug\' + EXE_NAME;
  REL_DEP = 'third_party\dll-win64\' + EXE_NAME;
  ID_DPROJ = 'CLI .dproj present';
  ID_K5 = 'search-path parse reads EVERY build configuration, not just the first (K5)';
  ID_DIRS = 'source dirs read from the .dproj search path';
  ID_NEWEST = 'newest source file located';
  ID_RDE = 'a RunnerDefaultExe.ps1 call is an exe site naming this tree''s dll-win64 exe (1.66 TAILS166)';
  ID_RDEC = 'CONTROL: a RunnerDefaultExe.ps1 call inside a comment is not a site';
  ID_K11A = 'a # inside a STRING LITERAL does not hide a following exe literal (K11)';
  ID_K11B = 'a # that really does start a comment still hides the rest of the line (K11)';
  ID_K11C = 'code before a trailing comment counts, the comment after it does not (K11)';
  ID_ABS = 'a line marked "# exe-freshness: absent" yields an EXEMPT literal (B-33 #6)';
  ID_ABSS = 'the marker inside a STRING does not exempt (positive control, B-33 #6)';
  ID_ABSN = 'the marker exempts its own line only, not the next one (positive control, B-33 #6)';
  ID_W1A = 'a rooted literal in the MAIN checkout resolves to THIS checkout''s copy from a worktree (W1)';
  ID_W1B = 'CONTROL: a sibling directory sharing the main root as a PREFIX is not remapped (W1)';
  ID_W1C = 'CONTROL: in the main checkout itself (no main root) a rooted literal is unchanged (W1)';
  ID_RUNNERS = 'runners enumerated';
  ID_FOREIGN = 'run from a worktree, no resolved target lies in the MAIN checkout (W1)';
  ID_ATLEAST1 = 'runners resolve at least one exe target';
  ID_K10 = 'the battery starts every runner with the REPO ROOT as CWD (what makes a bare relative exe literal resolve here) (K10)';
  FLOOR_PCT = 95;
  ID_FLOOR = 'at least 95% of runners contribute a RESOLVED exe site (coverage floor; runners retired into a DLTester twin count as covered)';
  ID_FLOORB = 'CONTROL: the floor is 95% -- 94 covered of 100 fails it, 95 of 100 meets it (2.3 INT23B)';
  ID_FLOORT = 'CONTROL: the live counts WITHOUT the twinned runners fall below the floor (the twins carry the coverage, 2.3 INT23B)';
  ID_FLOORD = 'CONTROL: dropping 5% of the covered runners from the live counts fails the 95% floor (and would still pass a 70% floor)';
  ID_RESOLVE = 'every extracted exe literal resolves to a concrete path';
  ID_DBG_OLD = REL_DBG + ' is not older than the newest source file';
  ID_DEP_OLD = REL_DEP + ' is not older than the newest source file';
  ID_DBG_EX = REL_DBG + ' exists (canonical build output)';
  ID_DEP_EX = REL_DEP + ' exists (canonical build output)';
  ID_OTHER = 'no other resolved exe target is missing or stale';

function CheckIds: TArray<string>;
begin
  Result:= [ID_DPROJ, ID_K5, ID_DIRS, ID_NEWEST, ID_RDE, ID_RDEC, ID_K11A, ID_K11B, ID_K11C, ID_ABS, ID_ABSS, ID_ABSN, ID_W1A, ID_W1B, ID_W1C,
    ID_RUNNERS, ID_FOREIGN, ID_ATLEAST1, ID_K10, ID_FLOOR, ID_FLOORB, ID_FLOORT, ID_FLOORD, ID_RESOLVE, ID_DBG_OLD, ID_DEP_OLD, ID_DBG_EX, ID_DEP_EX, ID_OTHER];
end;

/// <summary>True when pCovered of pTotal runners reach the coverage floor (FLOOR_PCT percent, integer arithmetic).</summary>
/// <param name="pCovered">Runners with a resolved exe site plus runners retired into a twin.</param>
/// <param name="pTotal">Live runners plus runners retired into a twin.</param>
/// <returns>pCovered * 100 >= pTotal * FLOOR_PCT; False for pTotal = 0.</returns>
function FloorMet(pCovered, pTotal: Integer): Boolean;
begin
  Result:= (pTotal > 0) and (pCovered * 100 >= pTotal * FLOOR_PCT);
end;

function StripLineComment(const pCode: string): string;
begin
  var InS: Boolean:= False;
  var InD: Boolean:= False;
  for var I: Integer:= 1 to Length(pCode) do
  begin
    var C: Char:= pCode[I];
    if (C = '''') and not InD then InS:= not InS
    else if (C = '"') and not InS then InD:= not InD
    else if (C = '#') and not InS and not InD then Exit(Copy(pCode, 1, I - 1));
  end;
  Result:= pCode;
end;

function ExeLiterals(const pLines: TArray<string>): TArray<TExeSite>;
begin
  var L: TList<TExeSite>:= TList<TExeSite>.Create;
  try
    var InBlock: Boolean:= False;
    var N: Integer:= 0;
    for var Line: string in pLines do
    begin
      Inc(N);
      var Code: string:= Line;
      if InBlock then
      begin
        var E: Integer:= Pos('#>', Code);
        if E = 0 then Continue;
        Code:= Copy(Code, E + 2, MaxInt);
        InBlock:= False;
      end;
      var S: Integer:= Pos('<#', Code);
      if S > 0 then
      begin
        var Rest: string:= Copy(Code, S, MaxInt);
        var E: Integer:= Pos('#>', Rest);
        if E = 0 then
        begin
          Code:= Copy(Code, 1, S - 1);
          InBlock:= True;
        end
        else Code:= Copy(Code, 1, S - 1) + Copy(Rest, E + 2, MaxInt);
      end;
      var Full: string:= Code;
      Code:= StripLineComment(Code);
      if Trim(Code) = '' then Continue;
      var Absent: Boolean:= TRegEx.IsMatch(Copy(Full, Length(Code) + 1, MaxInt), '#.*\bexe-freshness:\s*absent\b');  // dl:ok regex-created-in-loop@ae92 -- test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
      for var M: TMatch in TRegEx.Matches(Code, '["'']([^"'']*[\\/]drag-lint\.exe)["'']', [roIgnoreCase]) do  // dl:ok regex-created-in-loop@e4aa -- test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
      begin
        var Site: TExeSite;
        Site.Line:= N;
        Site.Literal:= M.Groups[1].Value;
        Site.Absent:= Absent;
        L.Add(Site);
      end;
      if TRegEx.IsMatch(Code, RDE_CALL) then  // dl:ok regex-created-in-loop@1ffd -- test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
      begin
        var Site: TExeSite;
        Site.Line:= N;
        Site.Literal:= RDE_TARGET;
        Site.Absent:= Absent;
        L.Add(Site);
      end;
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function DprojEntries(const pText: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(pText, '<DCC_UnitSearchPath>(.*?)</DCC_UnitSearchPath>', [roSingleLine]) do
      for var P: string in M.Groups[1].Value.Split([';']) do
      begin
        var T: string:= Trim(P);
        if (T <> '') and not L.Contains(T) then L.Add(T);
      end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function ToThisCheckout(const pFull, pBase, pMain: string): string;
begin
  Result:= if (pMain <> '') and pFull.StartsWith(pMain + '\', True) then
    TPath.GetFullPath(TPath.Combine(pBase, Copy(pFull, Length(pMain) + 2, MaxInt)))
  else pFull;
end;

/// <summary>Main checkout root when pRepo is a linked worktree (.git is a file naming ...\.git\worktrees\X), else ''.</summary>
function MainRootOf(const pRepo: string): string;
begin
  Result:= '';
  var G: string:= TPath.Combine(pRepo, '.git');
  if not TFile.Exists(G) then Exit;
  var T: string:= Trim(TFile.ReadAllText(G));
  if not T.StartsWith('gitdir:') then Exit;
  var GitDir: string:= Trim(Copy(T, 8, MaxInt)).Replace('/', '\');       // main\.git\worktrees\NAME
  var Cand: string:= ExtractFileDir(ExtractFileDir(ExtractFileDir(GitDir)));  // main
  if not SameText(ExcludeTrailingPathDelimiter(Cand), ExcludeTrailingPathDelimiter(pRepo)) then Result:= ExcludeTrailingPathDelimiter(Cand);
end;

function IsOlder(const pExe: string; const pNewest: TDateTime): Boolean;
begin
  Result:= TFile.GetLastWriteTime(pExe) < pNewest;
end;

procedure TDLT220psfhelpExeFreshnessGuardTest.SetupFixture;  // dl:ok cyclomatic-complexity@405d -- flat sequence of independent assertions, no nesting; splitting would only scatter one check
begin
  FRec:= TC4Rec.Create;
  var Repo: string:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(TDLPaths.RepoRoot));
  var Dproj: string:= TPath.Combine(Repo, 'src\cli\drag-lint.dproj');
  FRec.Add(ID_DPROJ, TFile.Exists(Dproj), Dproj);

  var K5: TArray<string>:= DprojEntries('<Project><PropertyGroup Condition="Debug"><DCC_UnitSearchPath>..\alpha;..\shared</DCC_UnitSearchPath></PropertyGroup>'
    + '<PropertyGroup Condition="Release"><DCC_UnitSearchPath>..\shared;..\only_in_release</DCC_UnitSearchPath></PropertyGroup></Project>');
  FRec.Add(ID_K5, (Length(K5) = 3) and string.Join('|', K5).Contains('..\only_in_release'), string.Join(' ', K5));

  var SrcDirs: TList<string>:= TList<string>.Create;
  try
    var Blocks: Integer:= 0;
    if TFile.Exists(Dproj) then
    begin
      var CliDir: string:= ExtractFileDir(Dproj);
      SrcDirs.Add(CliDir);
      var Text: string:= TFile.ReadAllText(Dproj);
      Blocks:= TRegEx.Matches(Text, '<DCC_UnitSearchPath>').Count;
      for var T: string in DprojEntries(Text) do
      begin
        if T.StartsWith('$(') then Continue;
        var Full: string:= TPath.GetFullPath(TPath.Combine(CliDir, T));
        if TDirectory.Exists(Full) and not SrcDirs.Contains(Full) then SrcDirs.Add(Full);
      end;
    end;
    FRec.Add(ID_DIRS, SrcDirs.Count > 1, Format('%d dirs, from %d block(s)', [SrcDirs.Count, Blocks]));

    var HasNewest: Boolean:= False;
    var Newest: TDateTime:= 0;
    var NewestFile: string:= '';
    for var D: string in SrcDirs do
      for var F: string in TDirectory.GetFiles(D, '*', TSearchOption.soAllDirectories) do
      begin
        var Ext: string:= LowerCase(ExtractFileExt(F));
        if not ((Ext = '.pas') or (Ext = '.inc') or (Ext = '.dpr') or (Ext = '.dproj')) then Continue;
        var Tm: TDateTime:= TFile.GetLastWriteTime(F);
        if not HasNewest or (Tm > Newest) then
        begin
          HasNewest:= True;
          Newest:= Tm;
          NewestFile:= F;
        end;
      end;
    FRec.Add(ID_NEWEST, HasNewest, NewestFile);

    // K11 / RunnerDefaultExe / B-33 probes
    var Rde: TArray<TExeSite>:= ExeLiterals(['if (-not $Exe) { $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1" }']);
    FRec.Add(ID_RDE, (Length(Rde) = 1) and (Rde[0].Literal = RDE_TARGET));
    FRec.Add(ID_RDEC, Length(ExeLiterals(['$X = 1   # $Exe = & "$PSScriptRoot\lib\RunnerDefaultExe.ps1"'])) = 0);
    var Keep: TArray<TExeSite>:= ExeLiterals(['$Tag = "rc#1"; $Exe = "..\..\third_party\dll-win64\' + EXE_NAME + '"']);
    FRec.Add(ID_K11A, (Length(Keep) = 1) and (Keep[0].Literal = '..\..\third_party\dll-win64\' + EXE_NAME));
    FRec.Add(ID_K11B, Length(ExeLiterals(['$X = 1   # see ..\..\src\cli\Win32\Debug\' + EXE_NAME])) = 0);
    var Half: TArray<TExeSite>:= ExeLiterals(['$Exe = "..\..\a\' + EXE_NAME + '"  # not "..\..\b\' + EXE_NAME + '"']);
    FRec.Add(ID_K11C, (Length(Half) = 1) and (Half[0].Literal = '..\..\a\' + EXE_NAME));
    var Abs: TArray<TExeSite>:= ExeLiterals(['$c = "..\..\x\' + EXE_NAME + '"   # exe-freshness: absent']);
    FRec.Add(ID_ABS, (Length(Abs) = 1) and Abs[0].Absent);
    var AbsS: TArray<TExeSite>:= ExeLiterals(['$c = "..\..\x\' + EXE_NAME + '"; $m = "# exe-freshness: absent"']);
    FRec.Add(ID_ABSS, (Length(AbsS) = 1) and not AbsS[0].Absent);
    var AbsN: TArray<TExeSite>:= ExeLiterals(['# exe-freshness: absent', '$c = "..\..\x\' + EXE_NAME + '"']);
    FRec.Add(ID_ABSN, (Length(AbsN) = 1) and not AbsN[0].Absent);

    // W1
    var W1Hit: string:= ToThisCheckout('C:\MainRepo\third_party\dll-win64\' + EXE_NAME, 'C:\Lane\wt', 'C:\MainRepo');  // dl:ok hardcoded-absolute-path@2b01 -- synthetic path literal fed to a pure path-classification routine, never touches the file system
    var W1Peer: string:= ToThisCheckout('C:\MainRepo2\third_party\dll-win64\' + EXE_NAME, 'C:\Lane\wt', 'C:\MainRepo');  // dl:ok hardcoded-absolute-path@fdd2 -- synthetic path literal fed to a pure path-classification routine, never touches the file system
    var W1Main: string:= ToThisCheckout('C:\MainRepo\third_party\dll-win64\' + EXE_NAME, 'C:\MainRepo', '');  // dl:ok hardcoded-absolute-path@4ccd -- synthetic path literal fed to a pure path-classification routine, never touches the file system
    FRec.Add(ID_W1A, W1Hit = 'C:\Lane\wt\third_party\dll-win64\' + EXE_NAME, W1Hit);  // dl:ok hardcoded-absolute-path@7d54 -- synthetic path literal fed to a pure path-classification routine, never touches the file system
    FRec.Add(ID_W1B, W1Peer = 'C:\MainRepo2\third_party\dll-win64\' + EXE_NAME, W1Peer);  // dl:ok hardcoded-absolute-path@05ee -- synthetic path literal fed to a pure path-classification routine, never touches the file system
    FRec.Add(ID_W1C, W1Main = 'C:\MainRepo\third_party\dll-win64\' + EXE_NAME, W1Main);  // dl:ok hardcoded-absolute-path@d669 -- synthetic path literal fed to a pure path-classification routine, never touches the file system

    var MainRoot: string:= MainRootOf(Repo);
    var Runners: TArray<string>:= TDirectory.GetFiles(TPath.Combine(Repo, 'tests'), 'run_*.ps1', TSearchOption.soAllDirectories);
    FRec.Add(ID_RUNNERS, Length(Runners) > 0, Format('%d run_*.ps1', [Length(Runners)]));

    var Targets: TDictionary<string, string>:= TDictionary<string, string>.Create;
    var Unresolved: Integer:= 0;
    var SiteCount: Integer:= 0;
    var WithResolved: Integer:= 0;
    var BareRel: Integer:= 0;
    var Live: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var R: string in Runners do
      begin
        Live.AddOrSetValue(LowerCase(TPath.GetFileNameWithoutExtension(R)), True);
        var Dir: string:= ExtractFileDir(R);
        var AnyResolved: Boolean:= False;
        for var Site: TExeSite in ExeLiterals(TFile.ReadAllLines(R)) do
        begin
          Inc(SiteCount);
          if Site.Absent then Continue;
          var S: string:= Site.Literal;
          var Base: string;
          var Full: string:= '';
          var Done: Boolean:= False;
          if S.StartsWith('$PSScriptRoot') then
          begin
            S:= Copy(S, Length('$PSScriptRoot') + 1, MaxInt).TrimLeft(['\', '/']);
            Base:= Dir;
          end
          else if S.StartsWith('..') then Base:= Dir
          else if TPath.IsPathRooted(S) then
          begin
            Full:= ToThisCheckout(TPath.GetFullPath(S), Repo, MainRoot);
            Done:= True;
            Base:= '';
          end
          else
          begin
            Base:= Repo;
            Inc(BareRel);
          end;
          if not Done then
          begin
            if S.Contains('$') then
            begin
              Inc(Unresolved);
              Continue;
            end;
            Full:= TPath.GetFullPath(TPath.Combine(Base, S));
          end;
          AnyResolved:= True;
          Targets.AddOrSetValue(LowerCase(Full), Full);
        end;
        if AnyResolved then Inc(WithResolved);
      end;

      var Foreign: Integer:= 0;
      if MainRoot <> '' then
        for var P: string in Targets.Values do
          if P.StartsWith(MainRoot + '\', True) then Inc(Foreign);
      FRec.Add(ID_FOREIGN, Foreign = 0, Format('%d foreign (main %s)', [Foreign, MainRoot]));
      FRec.Add(ID_ATLEAST1, Targets.Count > 0, Format('%d targets from %d sites', [Targets.Count, SiteCount]));
      var Battery: string:= TPath.Combine(Repo, 'tests\run_battery.ps1');
      var BatText: string:= (if TFile.Exists(Battery) then TFile.ReadAllText(Battery) else '');
      FRec.Add(ID_K10, TRegEx.IsMatch(BatText, 'Start-Process.*?-WorkingDirectory\s+\$repoRoot', [roSingleLine]), Format('%d bare-relative site(s)', [BareRel]));

      // coverage floor: runners retired into a twin (a parity row whose runner file is gone) count in numerator and denominator
      var Twinned: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
      try
        var AreasDir: string:= TPath.Combine(Repo, 'tests\dltester\areas');
        if TDirectory.Exists(AreasDir) then
          for var PF: string in TDirectory.GetFiles(AreasDir, 'PARITY.tsv', TSearchOption.soAllDirectories) do
            for var PL: string in TFile.ReadAllLines(PF) do
            begin
              var M: TMatch:= TRegEx.Match(PL, '^autotest__(run_[A-Za-z0-9_]+)\t');  // dl:ok regex-created-in-loop@6fed -- test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
              if M.Success and not Live.ContainsKey(LowerCase(M.Groups[1].Value)) then Twinned.AddOrSetValue(LowerCase(M.Groups[1].Value), True);
            end;
        var Num: Integer:= WithResolved + Twinned.Count;
        var Den: Integer:= Length(Runners) + Twinned.Count;
        FRec.Add(ID_FLOOR, FloorMet(Num, Den), Format('%d of %d = %d of %d PS runners + %d twinned; floor %d%%', [Num, Den, WithResolved, Length(Runners), Twinned.Count, FLOOR_PCT]));
        FRec.Add(ID_FLOORB, (not FloorMet(94, 100)) and FloorMet(95, 100), Format('94/100 met=%s, 95/100 met=%s', [BoolToStr(FloorMet(94, 100), True), BoolToStr(FloorMet(95, 100), True)]));
        var Dropped: Integer:= Num - (Den + 19) div 20;  // positive control: 5 % of the population no longer covered
        FRec.Add(ID_FLOORD, (not FloorMet(Dropped, Den)) and (Dropped * 100 >= Den * 70), Format('%d of %d after dropping 5%%: floor %d%% met=%s', [Dropped, Den, FLOOR_PCT, BoolToStr(FloorMet(Dropped, Den), True)]));
        FRec.Add(ID_FLOORT, (Twinned.Count > 0) and not FloorMet(WithResolved, Length(Runners)), Format('%d of %d PS runners alone, %d twinned dropped', [WithResolved, Length(Runners), Twinned.Count]));
      finally
        Twinned.Free;
      end;
      FRec.Add(ID_RESOLVE, Unresolved = 0, Format('%d unresolved of %d', [Unresolved, SiteCount]));

      // Check 1 (every resolved target) and Check 2 (the two canonical outputs)
      var OldDbg: Boolean:= True;
      var OldDep: Boolean:= True;
      var OtherBad: string:= '';
      for var Full: string in Targets.Values do
      begin
        var Rel: string:= (if Full.StartsWith(Repo, True) then Copy(Full, Length(Repo) + 2, MaxInt) else Full);
        var Ok: Boolean:= TFile.Exists(Full) and (not HasNewest or not IsOlder(Full, Newest));
        if SameText(Rel, REL_DBG) then OldDbg:= OldDbg and Ok
        else if SameText(Rel, REL_DEP) then OldDep:= OldDep and Ok
        else if not Ok then OtherBad:= OtherBad + ' ' + Rel;  // dl:ok concat-in-loop@e9d6 -- test code: loop bounded by a handful of fixture lines/files, quadratic cost irrelevant
      end;
      FRec.Add(ID_OTHER, OtherBad = '', OtherBad);
      var DbgP: string:= TPath.Combine(Repo, REL_DBG);
      var DepP: string:= TPath.Combine(Repo, REL_DEP);
      FRec.Add(ID_DBG_EX, TFile.Exists(DbgP), 'run build\build_draglint_win64.bat');
      FRec.Add(ID_DEP_EX, TFile.Exists(DepP), 'run build\build_draglint_win64.bat');
      var DbgFresh: Boolean:= TFile.Exists(DbgP) and (not HasNewest or not IsOlder(DbgP, Newest));
      var DepFresh: Boolean:= TFile.Exists(DepP) and (not HasNewest or not IsOlder(DepP, Newest));
      FRec.Add(ID_DBG_OLD, OldDbg and DbgFresh, 'newer source: ' + NewestFile + ' -- rebuild (build\build_draglint_win64.bat)');
      FRec.Add(ID_DEP_OLD, OldDep and DepFresh, 'newer source: ' + NewestFile + ' -- rebuild (build\build_draglint_win64.bat)');
    finally
      Live.Free;
      Targets.Free;
    end;
  finally
    SrcDirs.Free;
  end;
end;

procedure TDLT220psfhelpExeFreshnessGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psfhelpExeFreshnessGuardTest.ExeFreshnessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('ExeFreshnessCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpExeFreshnessGuardTest);

end.
