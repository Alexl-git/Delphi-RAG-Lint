unit DLT.T4ds7.FrameGuard;

/// <summary>Twin of run_v156_frame_guard.ps1: the 1.56 scaffold frame holds (every stub unit exists, is named right and sits in drag-lint.dpr + .dproj and the plugin dpk / dproj, the eight rule lanes are dispatch rows with all five hooks, CLI.Repo and --concept are wired) and a deliberately broken scratch copy makes each of seven breaks visible (positive controls).</summary>
/// <remarks>All 9 checks (1:1). The guard is ported to Delphi (no PowerShell child, no engine): it reads the repo sources named by the runner; the broken copies are written under the scratch folder. Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_frame_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7FrameGuardTest = class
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
    procedure T1FrameGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Paths,
  System.RegularExpressions;

var
  GSrcUnits: TArray<string>;
  GCliUnits: TArray<string>;
  GRuleLanes: TArray<string>;

procedure InitLists;
begin
  GRuleLanes:= ['FACTA', 'MEMA', 'MEMB', 'OOA1', 'OOA2', 'OOB1', 'OOB2', 'THR'];
  GSrcUnits:= nil;
  for var L: string in GRuleLanes + ['TAINTEXC'] do
    GSrcUnits:= GSrcUnits + ['lint\v156\DRagLint.V156.' + L + '.pas', 'lint\v156\DRagLint.V156.' + L + '.Support.pas'];
  for var N: string in ['DataFlowExc', 'FieldLineage', 'IndirectCalls', 'RepoCopy'] do
    GSrcUnits:= GSrcUnits + ['index\DRagLint.Index.' + N + '.pas'];
  for var N: string in ['LockSites', 'ConceptRepo'] do
    GSrcUnits:= GSrcUnits + ['query\DRagLint.Query.' + N + '.pas'];
  for var N: string in ['GridCopy', 'FieldUsage', 'DfmReadInherit', 'WikiGen', 'ZipBackup', 'SqlBackup'] do
    GSrcUnits:= GSrcUnits + ['sql\DRagLint.FieldRepo.' + N + '.pas'];
  GCliUnits:= ['RepoWiki', 'RepoGridCopy', 'MigrateReports'];
end;

function SrcOf(const pRoot, pRel: string): string;
begin
  Result:= TFile.ReadAllText(pRoot + '\' + pRel, TEncoding.ANSI);
end;

/// <summary>Port of Get-FrameProblems: the problems found under a root (empty = the frame holds).</summary>
function FrameProblems(const pRoot: string): TArray<string>;
begin
  Result:= nil;
  var Dpr: string:= SrcOf(pRoot, 'src\cli\drag-lint.dpr');
  var Dproj: string:= SrcOf(pRoot, 'src\cli\drag-lint.dproj');
  for var U: string in GSrcUnits do
  begin
    var F: string:= pRoot + '\src\' + U;
    var Name: string:= TPath.GetFileNameWithoutExtension(U);
    if not TFile.Exists(F) then
      Result:= Result + ['file:' + U]
    else if not TRegEx.IsMatch(TFile.ReadAllText(F, TEncoding.ANSI), '(?m)^unit\s+' + TRegEx.Escape(Name) + '\s*;') then
      Result:= Result + ['unit-name:' + U];
    if not Dpr.Contains('''..\' + U + '''') then
      Result:= Result + ['dpr:' + U];
    if not Dproj.Contains('Include="..\' + U + '"') then
      Result:= Result + ['dproj:' + U];
  end;
  for var C: string in GCliUnits do
  begin
    var F: string:= 'DRagLint.CLI.' + C + '.pas';
    if not TFile.Exists(pRoot + '\src\cli\' + F) then
      Result:= Result + ['file:' + F];
    if not Dpr.Contains('''' + F + '''') then
      Result:= Result + ['dpr:' + F];
    if not Dproj.Contains('Include="' + F + '"') then
      Result:= Result + ['dproj:' + F];
  end;
  var Dlg: string:= 'DragLint.Plugin.Cmd.GridCopy.pas';
  if not TFile.Exists(pRoot + '\src\delphi-plugin\' + Dlg) then
    Result:= Result + ['file:' + Dlg];
  if not SrcOf(pRoot, 'src\delphi-plugin\dclDragLintWizard.dpk').Contains('''' + Dlg + '''') then
    Result:= Result + ['dpk:' + Dlg];
  if not SrcOf(pRoot, 'src\delphi-plugin\dclDragLintWizard.dproj').Contains('Include="' + Dlg + '"') then
    Result:= Result + ['plugin-dproj:' + Dlg];
  var Disp: string:= SrcOf(pRoot, 'src\lint\v151\DRagLint.V151.Dispatch.pas');
  for var L: string in GRuleLanes do
  begin
    var C: string:= 'TV156' + L + 'Rules';
    var Hooks: string:= C + '.Catalog, ' + C + '.CheckFile, ' + C + '.CheckDfm, ' + C + '.CheckRawBytes, ' + C + '.CheckProject)';
    if not (Disp.Contains('Lane(''' + L + ''',') and Disp.Contains(Hooks) and TRegEx.IsMatch(Disp, 'DRagLint\.V156\.' + L + '\b')) then
      Result:= Result + ['dispatch-row:' + L];
  end;
  var CliRepo: string:= SrcOf(pRoot, 'src\cli\DRagLint.CLI.Repo.pas');
  var Pairs: TArray<TArray<string>>:= [['IsRepoWikiSub(pSub)', 'RunRepoWikiVerb('], ['IsRepoGridCopySub(pSub)', 'RunRepoGridCopyVerb(']];
  for var X: TArray<string> in Pairs do
  begin
    var Hits: Integer:= 0;
    for var Ln: string in TRegEx.Split(CliRepo, '\r?\n') do
      if Ln.Contains(X[0]) and Ln.Contains(X[1]) then
        Inc(Hits);
    if Hits <> 1 then
      Result:= Result + [Format('cli-repo-dispatch:%s x%d', [X[0], Hits])];
  end;
  if not CliRepo.Contains('+ REPO_WIKI_SUBS + REPO_GRIDCOPY_SUBS') then
    Result:= Result + ['cli-repo-subs-message'];
  var Cli: string:= SrcOf(pRoot, 'src\cli\DRagLint.CLI.QueryVerbs.pas');
  if not Cli.Contains('TryRunConceptRepoQuery(RepoQuery, RepoExit)') then
    Result:= Result + ['cli-concept-call'];
  if not Cli.Contains('DRagLint.Query.ConceptRepo') then
    Result:= Result + ['cli-concept-uses'];
end;

procedure FreshCopy(const pWork: string);
begin
  if TDirectory.Exists(pWork) then
    TDirectory.Delete(pWork, True);
  var Rels: TArray<string>:= ['src\cli\drag-lint.dpr', 'src\cli\drag-lint.dproj', 'src\cli\DRagLint.CLI.QueryVerbs.pas', 'src\cli\DRagLint.CLI.Repo.pas',
    'src\lint\v151\DRagLint.V151.Dispatch.pas', 'src\delphi-plugin\dclDragLintWizard.dpk', 'src\delphi-plugin\dclDragLintWizard.dproj',
    'src\delphi-plugin\DragLint.Plugin.Cmd.GridCopy.pas'];
  for var C: string in GCliUnits do
    Rels:= Rels + ['src\cli\DRagLint.CLI.' + C + '.pas'];
  for var U: string in GSrcUnits do
    Rels:= Rels + ['src\' + U];
  for var R: string in Rels do
  begin
    var S: string:= TDLPaths.Repo(R);
    if not TFile.Exists(S) then
      Continue;
    TDirectory.CreateDirectory(ExtractFilePath(pWork + '\' + R));
    TFile.Copy(S, pWork + '\' + R, True);
  end;
end;

procedure EditCopy(const pWork, pRel: string; pFn: TFunc<string, string>);
begin
  var F: string:= pWork + '\' + pRel;
  var T: string:= TFile.ReadAllText(F, TEncoding.ANSI);
  var N: string:= pFn(T);
  if N = T then
    raise Exception.Create('positive control: the edit of ' + pRel + ' changed nothing');  // dl:ok raise-bare-exception@14c4 -- REVIEWED 2026-12-06 DTEST4D: runner FATAL: a marker or fixture is missing, the whole twin run is invalid
  TFile.WriteAllText(F, N, TEncoding.ASCII);
end;

function DropLines(const pText, pRegex: string): string;
begin
  var Keep: TArray<string>:= nil;
  for var Ln: string in TRegEx.Split(pText, '\r?\n') do
    if not TRegEx.IsMatch(Ln, pRegex) then
      Keep:= Keep + [Ln];
  Result:= string.Join(#13#10, Keep);
end;

procedure TDLT4ds7FrameGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  InitLists;
  var Real: TArray<string>:= FrameProblems(TDLPaths.RepoRoot);
  FRec.Add(Format('the v156 frame holds: %d engine units in dpr + dproj, 8 dispatch rows, CLI.Repo + --concept wiring', [Length(GSrcUnits) + Length(GCliUnits)]), Length(Real) = 0, string.Join(', ', Real));
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7framegd');
  try
    var Work: string:= Fx.P('frame');
    FreshCopy(Work);
    FRec.Add('control: the unbroken copy passes', Length(FrameProblems(Work)) = 0);
    var Names: TArray<string>:= ['one dproj entry removed', 'one dpr entry removed', 'one dispatch row removed', 'one stub file deleted', 'one stub renamed inside', 'CLI.Repo dispatch line gone', '--concept call removed'];
    for var K: Integer:= 0 to High(Names) do
    begin
      FreshCopy(Work);
      case K of
        0: EditCopy(Work, 'src\cli\drag-lint.dproj', function(T: string): string begin Result:= DropLines(T, 'DRagLint\.Query\.LockSites\.pas'); end);  // dl:ok case-magic-numbers@2cfb -- REVIEWED 2026-12-06 DTEST4D: case label is the index of the runner break table, copied 1:1
        1: EditCopy(Work, 'src\cli\drag-lint.dpr', function(T: string): string begin Result:= DropLines(T, 'DRagLint\.CLI\.RepoWiki'); end);  // dl:ok case-magic-numbers@a708 -- REVIEWED 2026-12-06 DTEST4D: case label is the index of the runner break table, copied 1:1
        2: EditCopy(Work, 'src\lint\v151\DRagLint.V151.Dispatch.pas', function(T: string): string begin Result:= DropLines(T, 'Lane\(''OOB2'','); end);  // dl:ok case-magic-numbers@3dea -- REVIEWED 2026-12-06 DTEST4D: case label is the index of the runner break table, copied 1:1
        3: TFile.Delete(Work + '\src\sql\DRagLint.FieldRepo.ZipBackup.pas');  // dl:ok case-magic-numbers@1b6d -- REVIEWED 2026-12-06 DTEST4D: case label is the index of the runner break table, copied 1:1
        4: EditCopy(Work, 'src\index\DRagLint.Index.RepoCopy.pas', function(T: string): string begin Result:= TRegEx.Replace(T, '(?m)^unit\s+DRagLint\.Index\.RepoCopy', 'unit DRagLint.Index.RepoCopyX'); end);  // dl:ok case-magic-numbers@7b0a -- REVIEWED 2026-12-06 DTEST4D: case label is the index of the runner break table, copied 1:1
        5: EditCopy(Work, 'src\cli\DRagLint.CLI.Repo.pas', function(T: string): string begin Result:= DropLines(T, 'IsRepoGridCopySub\(pSub\) then Exit'); end);  // dl:ok case-magic-numbers@de2c -- REVIEWED 2026-12-06 DTEST4D: case label is the index of the runner break table, copied 1:1
        6: EditCopy(Work, 'src\cli\DRagLint.CLI.QueryVerbs.pas', function(T: string): string begin Result:= T.Replace('TryRunConceptRepoQuery(RepoQuery, RepoExit)', 'False'); end);  // dl:ok case-magic-numbers@4d02 -- REVIEWED 2026-12-06 DTEST4D: case label is the index of the runner break table, copied 1:1
      end;
      var Pr: TArray<string>:= FrameProblems(Work);
      FRec.Add('control: ''' + Names[K] + ''' makes the guard FAIL', Length(Pr) >= 1, string.Join(', ', Pr));
    end;
  finally
    Fx.Free;
  end;
end;


procedure TDLT4ds7FrameGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7FrameGuardTest.T1FrameGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FrameGuardCheck', [
    'control: the unbroken copy passes',
    'the v156 frame holds: 33 engine units in dpr + dproj, 8 dispatch rows, CLI.Repo + --concept wiring',
    'control: ''one dproj entry removed'' makes the guard FAIL',
    'control: ''one dpr entry removed'' makes the guard FAIL',
    'control: ''one dispatch row removed'' makes the guard FAIL',
    'control: ''one stub file deleted'' makes the guard FAIL',
    'control: ''one stub renamed inside'' makes the guard FAIL',
    'control: ''CLI.Repo dispatch line gone'' makes the guard FAIL',
    'control: ''--concept call removed'' makes the guard FAIL']);
  TDUnitX.RegisterTestFixture(TDLT4ds7FrameGuardTest);

end.