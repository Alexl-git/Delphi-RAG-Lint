unit DLT.T4fs12.LibrarySiblingPlatformGuard;

/// <summary>Twin of run_library_sibling_platform_guard.ps1 (Option A2, PLAN-proptree-tcomponent-members): the registry library paths overlap, so `index --all --dry-run` must print, per library section, a sibling-platform-prune line that is exactly (registered platforms - the section's own platform) and a roots line that reconciles (total = walked + nested-collapsed). CASE A prune is exactly the other registered platforms, CASE P the section's OWN platform is never pruned, CASE M the rule is symmetric between the first two library platforms, CASE N the roots line reconciles for every library / folderTree section and at least one root collapses where the registry really has a literal nested pair.</summary>
/// <remarks>Twin of run_library_sibling_platform_guard.ps1, check for check. Expectations come from HKCU\Software\Embarcadero\BDS\37.0\Library read independently of the engine, as in the runner; the engine is the hermetic private copy and gets the checked-in third_party\dll-win64\drag-lint.json by --config (read only). The runner's loops over library sections are twin tests that AND their iterations (a pattern label of multiplicity n); the two SKIP arms (mirror with fewer than two library platforms, overlap control without a readable Search Path or without a literal nested pair) record the arm taken. No real DB is opened. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_library_sibling_platform_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12LibrarySiblingPlatformGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SiblingPlatformCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  System.Win.Registry,
  Winapi.Windows,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4fs12.H2Common;

type
  TSection = class
    Name: string;
    Mode: string;
    Plat: string;
    HasSib: Boolean;
    Sib: TArray<string>;
    HasRoots: Boolean;
    RootsTotal: Integer;
    RootsWalked: Integer;
    RootsCollapsed: Integer;
  end;

  /// <summary>One pattern label of a runner loop: the AND of its iterations; the first failing detail is kept.</summary>
  TLoopAnd = record
    All: Boolean;
    First: string;
    /// <summary>A fresh accumulator (all iterations passed so far).</summary>
    class function Start: TLoopAnd; static;
    /// <summary>Marks one iteration failed.</summary>
    /// <param name="pDetail">What was observed.</param>
    procedure Fail(const pDetail: string);
  end;
const
  LabRegistry = 'registry lists platforms (independent expectation source)';
  LabLibs = 'dry run emits at least one library section';
  LabPresent = '[*] sibling-platform-prune line is present';
  LabExact = '[*] prunes exactly the OTHER registered platforms';
  LabOwn = '[*] does NOT prune its OWN platform';
  LabMirror = '[*] prunes ''*''';
  LabMirrorBoth = 'mirror needs both prune lines';
  LabSkipMirror = 'mirror';
  LabRootsLine = '[*] roots line is present';
  LabRootsSum = '[*] roots reconcile: total = walked + collapsed';
  LabCollapse = '[*] collapses at least one root (registry shows * literal overlap(s))';
  LabSkipOverlap = 'overlap positive control';
  LibKey = 'Software\Embarcadero\BDS\37.0\Library';
  SectionRx = '^\s{4}\[(.+)\]\s+mode=(\w+)';
  SibRx = '^\s+sibling-platform-prune:\s+(\d+)\s+\[(.*)\]\s*$';
  RootsRx = '^\s+roots:\s+(\d+) total, (\d+) walked, (\d+) nested-collapsed';
  MinPlatforms = 2;

class function TLoopAnd.Start: TLoopAnd;
begin
  Result.All:= True;
  Result.First:= '';
end;

procedure TLoopAnd.Fail(const pDetail: string);
begin
  if All then
    First:= pDetail;
  All:= False;
end;
function SortedCi(const pItems: TArray<string>): string;
begin
  var Arr: TArray<string>:= Copy(pItems, 0, Length(pItems));
  TArray.Sort<string>(Arr, TIStringComparer.Ordinal);
  Result:= string.Join('|', Arr);
end;

function ContainsCi(const pItems: TArray<string>; const pValue: string): Boolean;
begin
  Result:= False;
  for var S: string in pItems do
    if SameText(S, pValue) then
      Exit(True);
end;

function OthersOf(const pRegistered: TArray<string>; const pOwn: string): TArray<string>;
begin
  Result:= nil;
  for var P: string in pRegistered do
    if not SameText(P, pOwn) then
      Result:= Result + [P];
end;

function ParseSections(const pText: string): TObjectList<TSection>;
begin
  Result:= TObjectList<TSection>.Create(True);
  var Cur: TSection:= nil;
  for var Line: string in TH12.Lines(pText) do
  begin
    var M: TMatch:= TRegEx.Match(Line, SectionRx, [roIgnoreCase]);
    if M.Success then
    begin
      Cur:= TSection.Create;
      Result.Add(Cur);
      Cur.Name:= M.Groups[1].Value;
      Cur.Mode:= M.Groups[2].Value;
      var P: TMatch:= TRegEx.Match(Cur.Name, '\[([^\]]+)\]$', [roIgnoreCase]);
      Cur.Plat:= (if P.Success then P.Groups[1].Value else '');
      Continue;
    end;
    if Cur = nil then
      Continue;
    M:= TRegEx.Match(Line, SibRx, [roIgnoreCase]);
    if M.Success then
    begin
      Cur.HasSib:= True;
      Cur.Sib:= nil;
      for var S: string in TRegEx.Split(M.Groups[2].Value, ',\s*') do
        if S <> '' then
          Cur.Sib:= Cur.Sib + [S];
      Continue;
    end;
    M:= TRegEx.Match(Line, RootsRx, [roIgnoreCase]);
    if M.Success then
    begin
      Cur.HasRoots:= True;
      Cur.RootsTotal:= StrToInt(M.Groups[1].Value);
      Cur.RootsWalked:= StrToInt(M.Groups[2].Value);
      Cur.RootsCollapsed:= StrToInt(M.Groups[3].Value);
    end;
  end;
end;

/// <summary>Registered platforms = the sub keys of HKCU\Software\Embarcadero\BDS\37.0\Library, read independently of the engine.</summary>
/// <exception cref="EInOutError">Raised when the key is absent (the runner's FATAL, exit 2).</exception>
function RegisteredPlatforms: TArray<string>;
begin
  var Reg: TRegistry:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if not Reg.OpenKeyReadOnly(LibKey) then
      raise EInOutError.Create('FATAL: no registry Library key: HKCU\' + LibKey);
    var Names: TStringList:= TStringList.Create;
    try
      Reg.GetKeyNames(Names);
      Result:= Names.ToStringArray;
    finally
      Names.Free;
    end;
  finally
    Reg.Free;
  end;
end;

/// <summary>The "Search Path" value of one platform's registry key ('' when the key or the value is absent).</summary>
function SearchPathOf(const pPlatform: string): string;
begin
  Result:= '';
  var Reg: TRegistry:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly(LibKey + '\' + pPlatform) and Reg.ValueExists('Search Path') then
      Result:= Reg.ReadString('Search Path');
  finally
    Reg.Free;
  end;
end;

/// <summary>How many literal roots of a Search Path sit inside another literal root (the runner's overlap count; $(VAR) roots are not resolvable and are left out).</summary>
function CountOverlaps(const pSearchPath: string): Integer;
begin
  var Roots: TArray<string>:= nil;
  for var R: string in pSearchPath.Split([';']) do
    if TRegEx.IsMatch(R, '\S', [roIgnoreCase]) and not TRegEx.IsMatch(R, '^\$\(', [roIgnoreCase]) then
      Roots:= Roots + [R.Trim.TrimRight(['\']).ToLower];
  Result:= 0;
  for var R: string in Roots do
    for var O: string in Roots do
      if (R <> O) and R.StartsWith(O + '\') then
      begin
        Inc(Result);
        Break;
      end;
end;

/// <summary>Records the sibling-platform CASE A / P loop: one pattern label per check, the AND of all library sections.</summary>
procedure CheckPruneLoop(pRec: TC4Rec; pLibs: TList<TSection>; const pRegistered: TArray<string>);
begin
  var Present: TLoopAnd:= TLoopAnd.Start;
  var Exact: TLoopAnd:= TLoopAnd.Start;
  var Own: TLoopAnd:= TLoopAnd.Start;
  for var S: TSection in pLibs do
  begin
    if not S.HasSib then
    begin
      Present.Fail('[' + S.Plat + '] sibling-platform-prune line ABSENT');
      Continue;
    end;
    var Expected: string:= SortedCi(OthersOf(pRegistered, S.Plat));
    var Actual: string:= SortedCi(S.Sib);
    if not SameText(Actual, Expected) then
      Exact.Fail('[' + S.Plat + '] expected ' + Expected + ' got ' + Actual);
    if ContainsCi(S.Sib, S.Plat) then
      Own.Fail('[' + S.Plat + '] own=' + S.Plat);
  end;
  pRec.Add(LabPresent, Present.All, Present.First);
  pRec.Add(LabExact, Exact.All, Exact.First);
  pRec.Add(LabOwn, Own.All, Own.First);
end;

/// <summary>Records CASE M (mirror) or its SKIP arm.</summary>
procedure CheckMirror(pRec: TC4Rec; pLibs: TList<TSection>);
begin
  if pLibs.Count < MinPlatforms then
  begin
    pRec.Add(LabSkipMirror, True, 'SKIP: the plan emits only ' + IntToStr(pLibs.Count) + ' library platform on this machine');
    pRec.Add(LabMirror, True, 'arm not taken');
    pRec.Add(LabMirrorBoth, True, 'arm not taken');
    Exit;
  end;
  var A: TSection:= pLibs[0];
  var B: TSection:= pLibs[1];
  pRec.Add(LabSkipMirror, True, 'arm not taken');
  if A.HasSib and B.HasSib then
  begin
    pRec.Add(LabMirror, ContainsCi(A.Sib, B.Plat) and ContainsCi(B.Sib, A.Plat),
      '[' + A.Plat + '] got: ' + string.Join(', ', A.Sib) + ' | [' + B.Plat + '] got: ' + string.Join(', ', B.Sib));
    pRec.Add(LabMirrorBoth, True, 'arm not taken');
  end
  else
  begin
    pRec.Add(LabMirrorBoth, False, 'one or both ABSENT');
    pRec.Add(LabMirror, True, 'arm not taken');
  end;
end;

/// <summary>Records CASE N: the roots line reconciles for every library / folderTree section.</summary>
procedure CheckRootsLoop(pRec: TC4Rec; pSections: TObjectList<TSection>);
begin
  var Line: TLoopAnd:= TLoopAnd.Start;
  var Sum: TLoopAnd:= TLoopAnd.Start;
  for var S: TSection in pSections do
  begin
    if not (SameText(S.Mode, 'library') or SameText(S.Mode, 'folderTree')) then
      Continue;
    if not S.HasRoots then
    begin
      Line.Fail('[' + S.Name + '] roots line ABSENT');
      Continue;
    end;
    if S.RootsTotal <> S.RootsWalked + S.RootsCollapsed then
      Sum.Fail('[' + S.Name + '] ' + IntToStr(S.RootsTotal) + ' vs ' + IntToStr(S.RootsWalked) + '+' + IntToStr(S.RootsCollapsed));
  end;
  pRec.Add(LabRootsLine, Line.All, Line.First);
  pRec.Add(LabRootsSum, Sum.All, Sum.First);
end;

/// <summary>Records the independent overlap positive control (collapse fires where the registry has a literal nested pair) or its SKIP arms.</summary>
procedure CheckOverlap(pRec: TC4Rec; pFirst: TSection);
begin
  var Sp: string:= SearchPathOf(pFirst.Plat);
  if Sp.Trim = '' then
  begin
    pRec.Add(LabCollapse, True, 'arm not taken');
    pRec.Add(LabSkipOverlap, True, 'SKIP: no Search Path readable for ' + pFirst.Plat);
    Exit;
  end;
  var Overlaps: Integer:= CountOverlaps(Sp);
  if Overlaps = 0 then
  begin
    pRec.Add(LabCollapse, True, 'arm not taken');
    pRec.Add(LabSkipOverlap, True, 'SKIP: no literal nested pair in the Search Path');
    Exit;
  end;
  pRec.Add(LabCollapse, pFirst.RootsCollapsed >= 1,
    '[' + pFirst.Plat + '] registry shows ' + IntToStr(Overlaps) + ' literal overlap(s) collapsed=' + IntToStr(pFirst.RootsCollapsed));
  pRec.Add(LabSkipOverlap, True, 'arm not taken');
end;

procedure TDLT4fs12LibrarySiblingPlatformGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Registered: TArray<string>:= RegisteredPlatforms;
  FRec.Add(LabRegistry, Length(Registered) >= MinPlatforms, IntToStr(Length(Registered)) + ': ' + string.Join(', ', Registered));
  var Config: string:= TDLPaths.Repo('third_party\dll-win64\drag-lint.json');
  if not TFile.Exists(Config) then
    raise EFileNotFoundException.Create('FATAL: manifest not found: ' + Config);
  var Sections: TObjectList<TSection>:= ParseSections(TH12.Out(TT3.HermeticExe, ['index', '--all', '--config', Config, '--dry-run'], ''));
  try
    var Libs: TList<TSection>:= TList<TSection>.Create;
    try
      for var S: TSection in Sections do
        if SameText(S.Mode, 'library') then
          Libs.Add(S);
      FRec.Add(LabLibs, Libs.Count >= 1, IntToStr(Libs.Count) + ' library section(s)');
      if Libs.Count = 0 then
        Exit;
      CheckPruneLoop(FRec, Libs, Registered);
      CheckMirror(FRec, Libs);
      CheckRootsLoop(FRec, Sections);
      CheckOverlap(FRec, Libs[0]);
    finally
      Libs.Free;
    end;
  finally
    Sections.Free;
  end;
end;
procedure TDLT4fs12LibrarySiblingPlatformGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12LibrarySiblingPlatformGuardTest.T1SiblingPlatformCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SiblingPlatformCheck', [LabRegistry, LabLibs, LabPresent, LabExact, LabOwn, LabSkipMirror, LabMirror, LabMirrorBoth,
    LabRootsLine, LabRootsSum, LabCollapse, LabSkipOverlap]);
  TDUnitX.RegisterTestFixture(TDLT4fs12LibrarySiblingPlatformGuardTest);

end.
