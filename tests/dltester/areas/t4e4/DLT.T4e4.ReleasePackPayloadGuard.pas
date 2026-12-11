unit DLT.T4e4.ReleasePackPayloadGuard;

/// <summary>Twin of run_release_pack_payload_guard.ps1: everything build\pack-lint-release.ps1 claims to ship must EXIST in the repo, the component converter (and the offline help list, and the setup's [Files] entries in installer\drag-lint.iss) must still be in the payload, and featuregen (a developer tool) must not be. A STATIC read of the pack script, the installer script and the repo tree; nothing is built, staged or packed.</summary>
/// <remarks>One test per runner Check; the ids follow the runner's PASS lines. The per-path checks of check 1 and the per-file checks of convrules\vendor are built from the pack script text and the vendor folder at registration time (TDLPaths.Repo), so a new `Join-Path $repo "..."` line or a new vendor file is a new test id the day it appears. The twin never runs build_draglint_win64.bat, pack-lint-release.ps1 or stage-engine.ps1: it only reads them. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_release_pack_payload_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4ReleasePackPayloadGuardTest = class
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
    procedure T1ReleasePackPayloadGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  System.Classes;


type
  /// <summary>One required substring of the pack script (check 2).</summary>
  TNeed = record
    What: string;
    Needle: string;
  end;

  /// <summary>One [Files] line of the installer script (check 5).</summary>
  TIssLine = record
    What: string;
    Rx: string;
  end;

const
  PACK_REL = 'build\pack-lint-release.ps1';
  ISS_REL = 'installer\drag-lint.iss';
  NEEDS: array[0..6] of TNeed = (
    (What: 'the editor exe is copied'; Needle: 'ConvRulesEditor.exe") $stg'),
    (What: 'the editor is built by the pack'; Needle: '_build_convrules_editor_local.bat'),
    (What: 'the editor build is gated'; Needle: 'BUILD_EXITCODE=0'),
    (What: 'the editor manual is copied'; Needle: 'convrules-editor-manual.md'),
    (What: 'the DSL reference is copied'; Needle: 'convrules-dsl.md'),
    (What: 'the starter rule books are copied'; Needle: 'convrules\sample.rules'),
    (What: 'casts.castlib is copied'; Needle: 'casts.castlib'));
  SETUP: array[0..6] of TIssLine = (
    (What: 'casts.castlib beside the engine'; Rx: '^Source: "\{#CastLib\}";\s+DestDir: "\{app\}\\bin";\s+Components: core;'),
    (What: 'sample.rules'; Rx: '^Source: "\{#Books\}\\sample\.rules";\s+DestDir: "\{app\}\\bin\\convrules";'),
    (What: 'BDE-to-FireDAC.rules'; Rx: '^Source: "\{#Books\}\\BDE-to-FireDAC\.rules";\s+DestDir: "\{app\}\\bin\\convrules";'),
    (What: 'vendor\FireDAC_Migrate_BDE.rules'; Rx: '^Source: "\{#Books\}\\vendor\\FireDAC_Migrate_BDE\.rules";\s+DestDir: "\{app\}\\bin\\convrules\\vendor";'),
    (What: 'vendor\FireDAC_Rename_Units.rules'; Rx: '^Source: "\{#Books\}\\vendor\\FireDAC_Rename_Units\.rules";\s+DestDir: "\{app\}\\bin\\convrules\\vendor";'),
    (What: 'vendor\README.md'; Rx: '^Source: "\{#Books\}\\vendor\\README\.md";\s+DestDir: "\{app\}\\bin\\convrules\\vendor";'),
    (What: 'help\dl\index.json beside the engine'; Rx: '^Source: "\{#HelpIndex\}";\s+DestDir: "\{app\}\\bin\\help\\dl";\s+DestName: "index\.json"'));
  BOOK_COUNT = 5;
  ID_NOT_SHIPPED = 'convrules-catalog.index is NOT shipped';
  ID_NO_EXE = 'build\pack-lint-release.ps1 does not name featuregen.exe';
  ID_NO_COPY = 'build\pack-lint-release.ps1 does not copy src\tools\featuregen';
  ID_GATE = 'the pack script runs the gate, which is where featuregen is called';
  ID_HELP_SRC = 'WWW\help\dl\index.json is copied';
  ID_HELP_DST = '... into <stage>\help\dl\index.json';
  ID_KEEP = 'every book has KeepEditedBook (upgrade keeps an edited copy)';
  ID_RELEASE = 'every book has a ReleaseBook (uninstall keeps an edited copy)';
  ID_UNINSTALL = 'uninstall calls ReleaseBooks before the files go';
  ID_CONTROL = 'control: without its line the castlib check fails';

/// <summary>The runner's literal `Join-Path $repo "..."` paths of the pack script that check 1 looks at, sorted and unique, with the run-time ones (a $ in them, or an .exe) dropped, and the WWW\ ones when the local WWW repo is absent (the runner skips them, named).</summary>
function PackPaths: TArray<string>;
begin
  Result:= nil;
  var Names: TStringList:= TStringList.Create;
  try
    Names.Sorted:= True;
    Names.Duplicates:= dupIgnore;
    Names.CaseSensitive:= False;
    for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(TDLPaths.Repo(PACK_REL)), 'Join-Path\s+\$repo\s+"([^"]+)"') do
      Names.Add(M.Groups[1].Value);
    for var P: string in Names do
      if not ContainsStr(P, '$') and not P.EndsWith('.exe', True)
        and not (P.StartsWith('WWW\', True) and not TDirectory.Exists(TDLPaths.Repo('WWW'))) then
        Result:= Result + [P];
  finally
    Names.Free;
  end;
end;

function PathId(const pPath: string): string;
begin
  Result:= pPath + (if ContainsStr(pPath, '*') or ContainsStr(pPath, '?') then ' matches at least one file' else ' exists');
end;

function VendorFiles: TArray<string>;
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('convrules\vendor')) do
    Result:= Result + [ExtractFileName(F)];
end;

function VendorId(const pName: string): string;
begin
  Result:= 'setup names convrules\vendor\' + pName;
end;

function SetupId(const pWhat: string): string;
begin
  Result:= 'setup ships ' + pWhat;
end;

function IssHits(const pLines: TArray<string>; const pRx: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TRegEx.IsMatch(L, pRx, [roIgnoreCase]) then
      Inc(Result);
end;

procedure TDLT4e4ReleasePackPayloadGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4releasepackpayloadguard');
  try
    var Text: string:= TFile.ReadAllText(TDLPaths.Repo(PACK_REL));
    // check 1 -- every literal source the pack copies exists
    for var P: string in PackPaths do
    begin
      var Full: string:= TDLPaths.Repo(P);
      if ContainsStr(P, '*') or ContainsStr(P, '?') then
        FRec.Add(PathId(P), (TDirectory.Exists(ExtractFileDir(Full))) and (Length(TDirectory.GetFiles(ExtractFileDir(Full), ExtractFileName(Full))) > 0), 'wildcard matched nothing')
      else
        FRec.Add(PathId(P), TFile.Exists(Full) or TDirectory.Exists(Full), 'no such file in the repo');
    end;
    // check 2 -- the component converter is still in the payload
    for var N: TNeed in NEEDS do
      FRec.Add(N.What, ContainsStr(Text, N.Needle), 'build\pack-lint-release.ps1 no longer contains: ' + N.Needle);
    // The catalog index stores ABSOLUTE paths into the build machine's checkout, so shipping it is a DECISION.
    FRec.Add(ID_NOT_SHIPPED, not ContainsStr(Text, 'convrules-catalog.index")'), 'the catalog index carries absolute build-machine paths and must not be packed');
    // check 3 -- featuregen (a developer tool) is NOT in the payload
    FRec.Add(ID_NO_EXE, not C4Rx(Text, 'featuregen\.exe'), 'the pack script mentions featuregen.exe -- the tool must not be packed');
    FRec.Add(ID_NO_COPY, not C4Rx(Text, 'src\\tools\\featuregen'), 'the pack script reaches into src\tools\featuregen');
    FRec.Add(ID_GATE, ContainsStr(Text, 'featuregen-gate.ps1'), 'the pack script no longer gates on the generated pages');
    // check 4 -- the offline feature list ships beside the engine
    FRec.Add(ID_HELP_SRC, ContainsStr(Text, 'Join-Path $repo "WWW\help\dl\index.json"'), 'the help line would show "(feature list not installed)" in every release');
    FRec.Add(ID_HELP_DST, ContainsStr(Text, 'Join-Path $stg "help\dl\index.json"'), 'the plugin looks for <engine dir>\help\dl\index.json');
    // check 5 -- the setup carries what the zips carry beside the engine
    var Iss: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(ISS_REL));
    for var S: TIssLine in SETUP do
      FRec.Add(SetupId(S.What), IssHits(Iss, S.Rx) = 1, 'no [Files] line matches ' + S.Rx);
    for var V: string in VendorFiles do
      FRec.Add(VendorId(V), IssHits(Iss, '^Source: "\{#Books\}\\vendor\\' + TRegEx.Escape(V) + '"') = 1, 'the zips ship it, the setup does not');
    var Books: TArray<string>:= nil;
    for var L: string in Iss do
      if TRegEx.IsMatch(L, '^Source: "\{#(CastLib|Books)', [roIgnoreCase]) and not TRegEx.IsMatch(L, 'README\.md', [roIgnoreCase]) then
        Books:= Books + [L];
    var NoKeep: Integer:= 0;
    for var B: string in Books do
      if not TRegEx.IsMatch(B, 'BeforeInstall: KeepEditedBook\(', [roIgnoreCase]) then
        Inc(NoKeep);
    FRec.Add(ID_KEEP, (NoKeep = 0) and (Length(Books) = BOOK_COUNT), 'books=' + IntToStr(Length(Books)));
    var Released: Integer:= IssHits(Iss, '^\s+ReleaseBook\(');
    FRec.Add(ID_RELEASE, Released = Length(Books), 'ReleaseBook calls=' + IntToStr(Released));
    FRec.Add(ID_UNINSTALL, IssHits(Iss, 'CurUninstallStep = usUninstall then ReleaseBooks') = 1, 'not called');
    // positive control: the same check fails on a copy without the line
    var Cut: TArray<string>:= nil;
    for var L: string in Iss do
      if not TRegEx.IsMatch(L, SETUP[0].Rx, [roIgnoreCase]) then
        Cut:= Cut + [L];
    FRec.Add(ID_CONTROL, (IssHits(Cut, SETUP[0].Rx) = 0) and (Length(Cut) = Length(Iss) - 1), 'the check cannot fail');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4ReleasePackPayloadGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4ReleasePackPayloadGuardTest.T1ReleasePackPayloadGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var P: string in PackPaths do
    Result:= Result + [PathId(P)];
  for var N: TNeed in NEEDS do
    Result:= Result + [N.What];
  Result:= Result + [ID_NOT_SHIPPED, ID_NO_EXE, ID_NO_COPY, ID_GATE, ID_HELP_SRC, ID_HELP_DST];
  for var S: TIssLine in SETUP do
    Result:= Result + [SetupId(S.What)];
  for var V: string in VendorFiles do
    Result:= Result + [VendorId(V)];
  Result:= Result + [ID_KEEP, ID_RELEASE, ID_UNINSTALL, ID_CONTROL];
end;

initialization
  TC4Registry.Add('T1ReleasePackPayloadGuardCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4ReleasePackPayloadGuardTest);

end.