unit DRagLint.CLI.TeamExport;

{ `team-export`: the result of one lint-all run as a bundle (DRagLint.Report.TeamBundle) in a store folder.

  The verb IS a lint-all run: DRagLint.CLI.DoTeamExport starts it and FinalizeAndOutput hands the findings over here
  instead of printing them, so the bundle holds exactly what lint-all reports, with the project's own configuration.
  This unit adds what a bundle needs beside the findings: the revision and its commit time, the digests that tell whether
  two runs can be compared, the metrics line and the coverage totals. }

interface

uses
  DRagLint.Core.Model, DRagLint.Lint.Config, DRagLint.Report.TeamBundle;  // dl:ok uses-global-census@c6f6 -- re-stamped 2026-12-20 INT21

type
  /// <summary>The flags only team-export has.</summary>
  TTeamExportOptions = record
    /// <summary>--revision: a revision of the project's repository, or any text with CommitTime; '' = the checked out one.</summary>
    Revision: string;
    /// <summary>--branch: kept in the bundle as given; '' = none.</summary>
    Branch: string;
    /// <summary>--commit-time (ISO 8601); '' = asked of the version control tool.</summary>
    CommitTime: string;
    /// <summary>--author: the commit author goes into the bundle.</summary>
    Author: Boolean;
    /// <summary>--no-messages: the messages stay out of the bundle.</summary>
    NoMessages: Boolean;
  end;

  /// <summary>What a finished lint-all run hands to the export.</summary>
  TTeamExportRun = record
    /// <summary>The verb's own flags.</summary>
    Options: TTeamExportOptions;
    /// <summary>The store folder (--output).</summary>
    Store: string;
    /// <summary>The project name (--name); '' = the project file's, else the index's.</summary>
    Name: string;
    /// <summary>The project file; '' when the run knows none.</summary>
    ProjectFile: string;
    /// <summary>The index.</summary>
    DbPath: string;
    /// <summary>The fingerprint root (TBaseline.RootFor).</summary>
    Root: string;
    /// <summary>The findings lint-all reports.</summary>
    Open: TArray<TLintFinding>;
    /// <summary>The findings a dl:ok marker or an ignore directive accepts.</summary>
    Accepted: TArray<TLintFinding>;
    /// <summary>The configuration of the run.</summary>
    Config: TLintConfig;
    /// <summary>The ids of the rules that were on.</summary>
    Rules: TArray<string>;
    /// <summary>The --rules-dir folder; '' = the rules beside the engine.</summary>
    RulesDir: string;
    /// <summary>The oldest compiler the run targeted.</summary>
    TargetCompiler: Integer;
    /// <summary>False when rules that need a library index did not run.</summary>
    HasLibrary: Boolean;
    /// <summary>2.2 LSPLINT: the run's edge mode (dl or dl+lsp, DRagLint.CLI.EdgeMode), recorded in the bundle.</summary>
    EdgeMode: string;
    /// <summary>2.2 LSPLINT: the run's facts coverage in percent, recorded with EdgeMode.</summary>
    FactsCoverage: Integer;
  end;

/// <summary>Writes the bundle of a finished run and says where.</summary>
/// <param name="pRun">The run.</param>
/// <returns>0 = written; 1 = the store, the index or the version control tool failed; 2 = the revision has no commit
/// time (no repository, or one that does not know it) and --commit-time is missing or is no date.</returns>
/// <remarks>
/// The path goes to stdout, notes and errors to stderr. Reads the sources, the index, the coverage file beside
/// it and the repository; writes the one bundle file.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.DoTeamExport (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: Default, DRagLint.CLI.Metrics.MetricsSnapshotLine, DRagLint.CLI.TeamExport.BundleCoverage, DRagLint.CLI.TeamExport.BundleFindings, DRagLint.CLI.TeamExport.ConfigDigest, DRagLint.CLI.TeamExport.Fail, DRagLint.CLI.TeamExport.ProjectName, DRagLint.CLI.TeamExport.ResolveBundleRevision, DRagLint.CLI.TeamExport.RuleSetDigest, DRagLint.Query.Metrics.DefaultMetricsOptions (+7 more)</para>
/// <para>Returns: ResolveBundleRevision(pRun, Revision); Fail(E.Message, EXIT_FAILURE)</para>
/// <para>Catches: EMetricsError (swallowed); ETeamBundle (swallowed)</para>
/// <seealso cref="DRagLint.CLI.Metrics.MetricsSnapshotLine"/>
/// <seealso cref="DRagLint.CLI.TeamExport.BundleCoverage"/>
/// <seealso cref="DRagLint.CLI.TeamExport.BundleFindings"/>
/// <seealso cref="DRagLint.CLI.TeamExport.ConfigDigest"/>
/// <seealso cref="DRagLint.CLI.TeamExport.Fail"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExportTeamBundle(const pRun: TTeamExportRun): Integer;

/// <summary>The findings of a run as a bundle holds them.</summary>
/// <param name="pRun">The run.</param>
/// <returns>One entry per pRun.Open finding, then one per pRun.Accepted finding, with portable fingerprints (pr-report relies on that order).</returns>
function BundleFindings(const pRun: TTeamExportRun): TArray<TTeamFinding>;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils, System.Classes, System.IOUtils, System.JSON, System.Hash, System.DateUtils, System.Types,
  System.Generics.Collections,
  DRagLint.Lint.Baseline, DRagLint.Lint.ReviewMarker, DRagLint.Query.Vcs, DRagLint.Query.Metrics,
  DRagLint.CLI.Metrics, DRagLint.CLI.Coverage;

const
  VERB_NAME = 'team-export';
  EXIT_OK = 0;
  EXIT_FAILURE = 1;
  EXIT_USAGE = 2;
  DIGEST_CHARS = 16;
  TIME_FORMAT = 'yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"';
  RULE_FILES = '*.scm';

type
  { the revision a bundle is for }
  TTeamRevision = record
    Id: string;
    TimeUtc: TDateTime;
    Author: string;
    LocalChanges: Boolean;
  end;

procedure Note(const pText: string);
begin
  Writeln(ErrOutput, VERB_NAME + ': ' + pText);
end;

function Fail(const pText: string; pExit: Integer): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ' + VERB_NAME + ': ' + pText);
  Result:= pExit;
end;

function Digest(const pText: string): string;
begin
  Result:= THashSHA2.GetHashString(pText).Substring(0, DIGEST_CHARS);
end;

function SortedText(const pItems: TArray<string>): string;
begin
  var Sorted:= Copy(pItems);
  TArray.Sort<string>(Sorted);
  Result:= string.Join(#10, Sorted);
end;

{ A JSON text without its layout; any other text without its carriage returns. }
function Canonical(const pText: string): string;
begin
  var Value:= TJSONObject.ParseJSONValue(pText);
  try
    Result:= if Value = nil then pText.Replace(#13, '') else Value.ToJSON;
  finally
    Value.Free;
  end;
end;

{ The rules that ran, and the text of the external ones: a changed query finds other things under the same id. }
function RuleSetDigest(const pRun: TTeamExportRun): string;
begin
  var Parts:= SortedText(pRun.Rules);
  if (pRun.RulesDir <> '') and TDirectory.Exists(pRun.RulesDir) then
  begin
    var Files:= TDirectory.GetFiles(pRun.RulesDir, RULE_FILES);
    TArray.Sort<string>(Files);
    for var FileName in Files do
      Parts:= Parts + #10 + LowerCase(ExtractFileName(FileName)) + #10 + TSourceFile.ReadAllText(FileName).Replace(#13, '');
  end;
  Result:= Digest(Parts);
end;

{ The configuration as the run used it: the file's text, the profile and what the command line and the project settings
  changed. No path goes in, so two checkouts agree. }
function ConfigDigest(const pRun: TTeamExportRun): string;
begin
  var Parts: TArray<string>:= [Canonical(pRun.Config.LoadedText), pRun.Config.LoadedProfile,
    SortedText(pRun.Config.EnabledIds), SortedText(pRun.Config.DisabledIds), SortedText(pRun.Config.TaintJson),
    pRun.TargetCompiler.ToString];
  Result:= Digest(string.Join(#1, Parts));
end;

{ Asks the repository of the project for the revision. False: pWhy says why there is no answer. }
function AskRepository(const pRun: TTeamExportRun; out pRevision: TTeamRevision; out pWhy: string): Boolean;
begin
  pRevision:= Default(TTeamRevision);
  var Copy: TVcsWorkingCopy;
  if not FindWorkingCopy(pRun.Root, Copy, pWhy) then
    Exit(False);
  var Asked:= pRun.Options.Revision;
  if Asked = '' then
    Asked:= if Copy.Kind = vkGit then 'HEAD' else '.';
  var TimeUnix: Int64;
  if not ResolveRevision(Copy, Asked, pRevision.Id, pWhy) or
     not ReadRevisionStamp(Copy, pRevision.Id, TimeUnix, pRevision.Author, pWhy) then
    Exit(False);
  pRevision.TimeUtc:= UnixToDateTime(TimeUnix);
  var Changed: IVcsChangedLines;
  if not ChangedLinesSince(Copy, pRevision.Id, Changed, pWhy) then
    Exit(False);
  { a file the tool does not track may be anything (a build result); only changes of tracked files are told }
  for var Item in Changed.Files do
    pRevision.LocalChanges:= pRevision.LocalChanges or not Item.WholeFile;
  Result:= True;
end;

{ The revision of the bundle; EXIT_OK, or the exit code after the error was printed. }
function ResolveBundleRevision(const pRun: TTeamExportRun; out pRevision: TTeamRevision): Integer;
begin
  var Why: string;
  var Known:= AskRepository(pRun, pRevision, Why);
  if not Known then
  begin
    if pRun.Options.Revision = '' then
      Exit(Fail('no revision: ' + Why + '. Give --revision and --commit-time', EXIT_USAGE));
    pRevision:= Default(TTeamRevision);
    pRevision.Id:= pRun.Options.Revision;
  end;
  if pRun.Options.CommitTime <> '' then
  begin
    if not TryISO8601ToDate(pRun.Options.CommitTime, pRevision.TimeUtc, True) then
      Exit(Fail('--commit-time is no ISO 8601 time: ' + pRun.Options.CommitTime, EXIT_USAGE));
  end
  else if not Known then
    Exit(Fail(Format('no commit time for revision %s: %s. Give --commit-time', [pRevision.Id, Why]), EXIT_USAGE));
  if pRevision.LocalChanges then
    Note(Format('the working copy differs from revision %s; the bundle holds the working copy and says so', [pRevision.Id]));
  Result:= EXIT_OK;
end;

{ The line texts the fingerprints are made of. An accepted finding gets its line without its own marker, so accepting an
  open finding keeps its fingerprint. }
function FingerprintTexts(const pRun: TTeamExportRun): TArray<string>;
begin
  Result:= TBaseline.LineTextsOf(pRun.Open + pRun.Accepted);
  for var I:= 0 to High(pRun.Accepted) do
  begin
    var At:= Length(pRun.Open) + I;
    Result[At]:= Trim(TReviewMarkers.RemoveFrom(Result[At], pRun.Accepted[I].RuleId));
  end;
end;

function BundleFindings(const pRun: TTeamExportRun): TArray<TTeamFinding>;
begin
  var All:= pRun.Open + pRun.Accepted;
  var Prints:= TBaseline.PortableWith(All, FingerprintTexts(pRun), pRun.Root);
  SetLength(Result, Length(All));
  for var I:= 0 to High(All) do
  begin
    Result[I].Rule:= All[I].RuleId;
    Result[I].Severity:= LowerCase(All[I].Severity);
    Result[I].Path:= TeamPath(All[I].FilePath, pRun.Root);
    Result[I].Line:= All[I].StartLine;
    Result[I].Message:= if pRun.Options.NoMessages then '' else TeamText(All[I].Message, pRun.Root);
    Result[I].Fingerprint:= Prints[I];
    Result[I].Accepted:= I > High(pRun.Open);
  end;
end;

{ The totals of the coverage file beside the index. A file older than the index belongs to an earlier state of the code:
  it is left out, and said so. }
function BundleCoverage(const pDbPath: string; pIndexedAtUnix: Int64): TTeamCoverage;
begin
  Result:= Default(TTeamCoverage);
  var Data: TCoverageData;
  if not LoadCoverageSidecar(pDbPath, Data) then
    Exit;
  var WrittenAt: TDateTime;
  if FileAge(CoverageSidecarPath(pDbPath), WrittenAt) and
     (DateTimeToUnix(WrittenAt, False) < pIndexedAtUnix) then
  begin
    Note('the imported coverage is older than the index and is left out; run import-coverage after the tests of this revision');
    Exit;
  end;
  for var Routine in Data.Routines do
  begin
    Inc(Result.LinesCovered, Routine.Covered);
    Inc(Result.LinesTotal, Routine.Total);
    Inc(Result.Routines);
    if Routine.Covered > 0 then
      Inc(Result.RoutinesCovered);
  end;
  Result.HasData:= Result.LinesTotal > 0;
end;

function ProjectName(const pRun: TTeamExportRun): string;
begin
  Result:= pRun.Name;
  if Result = '' then
    Result:= TPath.GetFileNameWithoutExtension(if pRun.ProjectFile <> '' then pRun.ProjectFile else pRun.DbPath);
end;

function ExportTeamBundle(const pRun: TTeamExportRun): Integer;
begin
  var Revision: TTeamRevision;
  Result:= ResolveBundleRevision(pRun, Revision);
  if Result <> EXIT_OK then
    Exit;
  var Bundle:= Default(TTeamBundle);
  Bundle.Project:= ProjectName(pRun);
  Bundle.Revision:= Revision.Id;
  Bundle.Branch:= pRun.Options.Branch;
  Bundle.CommitTime:= FormatDateTime(TIME_FORMAT, Revision.TimeUtc, TFormatSettings.Invariant);
  if pRun.Options.Author then
    Bundle.Author:= Revision.Author;
  Bundle.LocalChanges:= Revision.LocalChanges;
  Bundle.EngineVersion:= DRAGLINT_VERSION;
  Bundle.RuleSet:= RuleSetDigest(pRun);
  Bundle.RuleCount:= Length(pRun.Rules);
  Bundle.ConfigDigest:= ConfigDigest(pRun);
  Bundle.HasLibrary:= pRun.HasLibrary;
  Bundle.EdgeMode:= pRun.EdgeMode; { 2.2 LSPLINT }
  Bundle.FactsCoverage:= pRun.FactsCoverage;
  Bundle.Findings:= BundleFindings(pRun);
  var Root:= pRun.Root;
  try
    var Metrics:= LoadMetrics(pRun.DbPath, DefaultMetricsOptions);
    Bundle.MetricsLine:= MetricsSnapshotLine(Metrics, Bundle.CommitTime,
      function(pPath: string): string
      begin
        Result:= TeamPath(pPath, Root);
      end);
    Bundle.Coverage:= BundleCoverage(pRun.DbPath, Metrics.IndexedAtUnix);
    var Written:= SaveTeamBundle(pRun.Store, Bundle);
    Writeln(Format('%s: %d open and %d accepted finding(s) of %s at %s -> %s', [VERB_NAME, Length(pRun.Open),
      Length(pRun.Accepted), Bundle.Project, Bundle.Revision, Written]));
  except
    on E: EMetricsError do
      Result:= Fail(E.Message, EXIT_FAILURE);
    on E: ETeamBundle do
      Result:= Fail(E.Message, EXIT_FAILURE);
  end;
end;

end.
