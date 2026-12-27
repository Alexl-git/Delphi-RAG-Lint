unit DRagLint.CLI.OldPrograms;

/// <summary>What lint-all does for old programs (2.10 LEGACY300): the scope of a project that has only a .dpr, and the
/// advice line at the end of a report with very many findings.</summary>
/// <remarks>No state. The profile it recommends is LEGACY_PROFILE of rules\house-profiles.json; its "disabled" list is
/// what counts as a rule of style here, so the advice and the profile cannot differ. Not thread-safe (reads the command line).</remarks>

interface

uses
  System.Generics.Collections,
  DRagLint.CLI.Common,
  DRagLint.Lint.OwnFilter,
  DRagLint.Core.Model,
  DRagLint.Project.OwnRoots;

const
  /// <summary>The built-in profile for old programs.</summary>
  LEGACY_PROFILE = 'legacy';
  /// <summary>A report with more findings than this ends with the advice line.</summary>
  MANY_FINDINGS = 1000;

/// <summary>Adds the --own-root folders, and names the program of a project that has no .dproj to the ownership filter.</summary>
/// <param name="pArgs">The run (--own-root, --project).</param>
/// <param name="pProject">The project file of the run, '' when unknown.</param>
/// <param name="pOwn">The own roots; the --own-root folders are added, and the folder of a lone program.</param>
/// <param name="pSetup">Receives LoneProgram and the folders of the units it names with a path.</param>
/// <returns>'' or the message of a refusal: an --own-root folder does not exist.</returns>
function ScopeOldProgram(const pArgs: TArgs; const pProject: string; var pOwn: TOwnRoots; var pSetup: TOwnFilterSetup): string;

/// <summary>The line that says which files outside its folder count as the own ones of a project with only a .dpr, and how
/// many were left out.</summary>
/// <param name="pProgram">TOwnFilterSetup.LoneProgram.</param>
/// <param name="pOwn">The own roots of the run.</param>
/// <param name="pSkipped">The files that were left out as third-party.</param>
/// <param name="pNamed">IOwnFilter.KeptByName: a third-party unit the program names with a path is among them, so the line names the folders.</param>
/// <returns>Nil when the project has a .dproj, declares its ownRoots, or has no file outside its folder.</returns>
function LoneProgramNote(const pProgram: string; const pOwn: TOwnRoots; const pSkipped: TArray<string>;
  const pNamed: TArray<TPair<string, Integer>>): TArray<string>;

/// <summary>The advice at the end of a report with more than MANY_FINDINGS findings.</summary>
/// <param name="pArgs">The run; --no-tips, --quiet, --rule, --fix and a machine-readable format give no advice.</param>
/// <param name="pFindings">The findings of the report.</param>
/// <returns>One line: the biggest style rules, the same command with the legacy profile, and the way to see only new
/// findings; nil when there is nothing to advise.</returns>
/// <remarks>The profile part is absent when no style rule reported or the run named a profile; the baseline part when the run reads or writes a baseline.</remarks>
function ManyFindingsAdvice(const pArgs: TArgs; const pFindings: TArray<TLintFinding>): TArray<string>;

implementation

uses
  System.Generics.Defaults,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DRagLint.CLI.Support,
  DRagLint.Core.CmdArgs,
  DRagLint.Lint.Config,
  DRagLint.Refactor.Preview;

const
  BASELINE_FILE = 'lint-baseline.json';
  RULES_NAMED = 3;

{ pProject when it is an existing .dpr or .dpk with no .dproj of the same name beside it, else ''. }
function LoneProgramFile(const pProject: string): string;
begin
  Result:= if MatchText(ExtractFileExt(pProject), ['.dpr', '.dpk']) and TFile.Exists(pProject)
    and not TFile.Exists(ChangeFileExt(pProject, '.dproj')) then TPath.GetFullPath(pProject) else '';
end;

function ScopeOldProgram(const pArgs: TArgs; const pProject: string; var pOwn: TOwnRoots; var pSetup: TOwnFilterSetup): string;
begin
  for var Folder: string in pArgs.OwnRoots do
    if not TDirectory.Exists(Folder) then Exit(Format('lint-all: --own-root %s: this folder does not exist. Nothing was checked.', [Folder]));
  pOwn.AddRoots(pArgs.OwnRoots);
  pSetup.LoneProgram:= LoneProgramFile(pProject);
  pSetup.NamedFolders:= ProgramNamedFolders(pSetup.LoneProgram);
  if (pSetup.LoneProgram <> '') and not pOwn.Declared then pOwn.AddRoots([ExtractFilePath(pSetup.LoneProgram)]);
  Result:= '';
end;

function LoneProgramNote(const pProgram: string; const pOwn: TOwnRoots; const pSkipped: TArray<string>;
  const pNamed: TArray<TPair<string, Integer>>): TArray<string>;
begin
  Result:= nil;
  if (pProgram = '') or pOwn.Declared then Exit;
  var Outside: Integer:= 0;
  for var Path: string in pSkipped do
    if not pOwn.IsOurs(Path) then Inc(Outside);
  if (Outside = 0) and (pNamed = nil) then Exit;
  var Folders: TArray<string>:= nil;
  for var Named: TPair<string, Integer> in pNamed do
    Folders:= Folders + [Format('%s (%d)', [ExcludeTrailingPathDelimiter(ExtractRelativePath(ExtractFilePath(pProgram), Named.Key)), Named.Value])];
  var Line: string:= Format('lint-all: %s has no .dproj, so the files in its folder and below are yours', [ExtractFileName(pProgram)]);
  if Folders <> nil then
    Line:= Line + ', and those in the folders of the units it names with a path: ' + string.Join(', ', Folders) +
      '; "excludeRoots" in _D-RAG\drag-lint-project.json takes one out';
  Line:= Line + Format('. %d file(s) found over a search path only left out', [Outside]);
  if Outside > 0 then Line:= Line + ': --own-root <folder> adds a folder of yours, --lint-third-party reports every file';
  Result:= [Line + '.'];
end;

{ The rules of style: what the legacy profile switches off. Nil when the engine has no profiles file beside it. }
function StyleRules(const pArgs: TArgs): TArray<string>;
begin
  var Cfg: TLintConfig:= TLintConfig.Load('', '');
  Cfg.ApplyHouseProfile(HouseProfilesPath(pArgs), LEGACY_PROFILE);
  Result:= Cfg.ExplicitlyDisabledIds;
end;

{ The findings per style rule, the most frequent rule first. }
function CountStyle(const pStyle: TArray<string>; const pFindings: TArray<TLintFinding>): TArray<TPair<string, Integer>>;
begin
  var Counts: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
  try
    for var Id: string in pStyle do Counts.AddOrSetValue(Id, 0);
    for var F: TLintFinding in pFindings do
    begin
      var N: Integer;
      if Counts.TryGetValue(F.RuleId, N) then Counts.AddOrSetValue(F.RuleId, N + 1);
    end;
    Result:= nil;
    for var Pair: TPair<string, Integer> in Counts do
      if Pair.Value > 0 then Result:= Result + [Pair];
  finally
    Counts.Free;
  end;
  TArray.Sort<TPair<string, Integer>>(Result, TComparer<TPair<string, Integer>>.Construct(
    function(const pLeft, pRight: TPair<string, Integer>): Integer
    begin
      Result:= pRight.Value - pLeft.Value;
      if Result = 0 then Result:= CompareText(pLeft.Key, pRight.Key);
    end));
end;

{ This run's own command line, with pExtra at its end. }
function SameCommandWith(const pExtra: TArray<string>): string;
begin
  var Args: TArray<string>:= nil;
  for var I: Integer:= 1 to ParamCount do Args:= Args + [ParamStr(I)];
  Result:= PreviewApplyCmd(ExtractFileName(ParamStr(0)), Args + pExtra);
end;

function ManyFindingsAdvice(const pArgs: TArgs; const pFindings: TArray<TLintFinding>): TArray<string>;
begin
  Result:= nil;
  var Unwanted: Boolean:= pArgs.NoTips or pArgs.Quiet or pArgs.Fix or IsMachineReadableOutput(pArgs);
  if Unwanted or (Length(pFindings) <= MANY_FINDINGS) or (pArgs.Rule + pArgs.RuleList <> '') then Exit;
  var Parts: TArray<string>:= nil;
  var Style: TArray<TPair<string, Integer>>:= if pArgs.Profile = '' then CountStyle(StyleRules(pArgs), pFindings) else nil;
  if Style <> nil then
  begin
    var Total: Integer:= 0;
    var Named: TArray<string>:= nil;
    for var Pair: TPair<string, Integer> in Style do
    begin
      Inc(Total, Pair.Value);
      if Length(Named) < RULES_NAMED then Named:= Named + [Format('%s %d', [Pair.Key, Pair.Value])];
    end;
    Parts:= Parts + [Format('%d of %d findings are style (%s). Without them: %s', [Total, Length(pFindings), string.Join(', ', Named),
      SameCommandWith(['--profile', LEGACY_PROFILE])])];
  end;
  if pArgs.Baseline + pArgs.WriteBaseline = '' then
    Parts:= Parts + [Format('Only new findings from now on: run once with --write-baseline %s, then with --baseline %0:s', [BASELINE_FILE])];
  if Parts <> nil then Result:= ['lint-all: tip: ' + string.Join('. ', Parts) + '. (--no-tips: no such line)'];
end;

end.