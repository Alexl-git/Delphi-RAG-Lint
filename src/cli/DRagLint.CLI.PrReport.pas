unit DRagLint.CLI.PrReport;

{ `pr-report`: the comment text of a pull request, from one lint-all run.

  Like team-export, the verb IS a lint-all run: DRagLint.CLI.DoPrReport starts it and FinalizeAndOutput hands the findings
  over here instead of printing them. This unit adds the lines the change touched (the version control tool, against --base),
  the optional bundle of the base revision (--previous), and writes the text (DRagLint.Site.PrReport).
  drag-lint does NOT post: the build step posts the file with the platform's own command line or token, and the hidden
  marker line of the text lets it replace its earlier comment. }

interface

uses
  DRagLint.CLI.TeamExport;

type
  /// <summary>The flags only pr-report has.</summary>
  TPrReportOptions = record
    /// <summary>--base: the revision the change is measured against; not empty.</summary>
    Base: string;
    /// <summary>--previous: the bundle (team-export zip) of the base revision; '' = none, no fixed findings are told.</summary>
    Previous: string;
    /// <summary>--format: markdown or github; '' = markdown.</summary>
    Format: string;
    /// <summary>--fail-on: the lowest severity of a new finding that fails the status; '' = never.</summary>
    FailOn: string;
    /// <summary>--min-new-coverage: the least percentage (0 to 100) of the changed lines that ran, read from the sidecar of import-coverage; '' = not checked.</summary>
    MinCoverage: string;
    /// <summary>--output: the comment file.</summary>
    Output: string;
  end;

/// <summary>Writes the comment of a finished lint-all run.</summary>
/// <param name="pRun">The run lint-all hands over; Open and Accepted are its findings.</param>
/// <param name="pOptions">The verb's flags.</param>
/// <returns>0 = written, status pass; 1 = written, status fail (a new finding reaches --fail-on, or the coverage of the changed lines is under --min-new-coverage); 2 = nothing written: bad
/// flag, no working copy, unknown base, an unreadable --previous bundle, no imported coverage with line data for --min-new-coverage, or an output that cannot be written.</returns>
/// <remarks>The result line goes to stdout, errors to stderr. Reads the sources, the repository and the bundle; writes the one
/// file.</remarks>
function WritePrReport(const pRun: TTeamExportRun; const pOptions: TPrReportOptions): Integer;

implementation

uses
  DRagLint.Core.DirWalk,
  System.SysUtils, System.Classes, System.IOUtils, System.StrUtils,
  DRagLint.Report.TeamBundle,
  DRagLint.Site.PrReport, // dl:unit DRagLint.Site.PrReport accepted
  DRagLint.Query.Vcs, DRagLint.CLI.Coverage,
  DRagLint.CLI.EdgeMode; // dl:unit DRagLint.CLI.EdgeMode accepted -- EDGE_MODE_DL is the edge mode a pre-2.2 bundle means; it travels with the guard that compares modes

const
  VERB_NAME = 'pr-report';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_ERROR = 2;
  { 2.9 W3-6: these are about a routine or a group of units as a whole and stand on a line of its head, which the change that
    caused them often leaves as it is }
  WHOLE_RULES: array[0..3] of string = ('circular-uses', 'interface-reference-cycle', 'cyclomatic-complexity', 'cognitive-complexity');

function Fail(const pText: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ' + VERB_NAME + ': ' + pText);
  Result:= EXIT_ERROR;
end;

{ One flag per finding of Open + Accepted: the finding's lines overlap a line the change touched. A file the version control
  tool does not track yet counts as changed (the tool says WholeFile). With a bundle of the base revision a finding of
  WHOLE_RULES counts wherever it stands: that bundle, not the line, tells whether it is new. }
function ChangedFlags(const pRun: TTeamExportRun; const pBase: string; pHasPrevious: Boolean; out pChanged: IVcsChangedLines; out pFlags: TArray<Boolean>;
  out pWhy: string): Boolean;
begin
  pFlags:= nil;
  var Copy: TVcsWorkingCopy;
  Result:= FindWorkingCopy(pRun.Root, Copy, pWhy) and ChangedLinesSince(Copy, pBase, pChanged, pWhy);
  if not Result then
    Exit;
  var All:= pRun.Open + pRun.Accepted;
  SetLength(pFlags, Length(All));
  for var I:= 0 to High(All) do
    pFlags[I]:= pChanged.IsChanged(All[I].FilePath, All[I].StartLine, All[I].EndLine) or (pHasPrevious and MatchText(All[I].RuleId, WHOLE_RULES));
end;

{ A percentage from 0 to 100. }
function TryParseLimit(const pText: string; out pValue: Double): Boolean;
begin
  Result:= TryStrToFloat(pText, pValue, TFormatSettings.Invariant) and (pValue >= 0) and (pValue <= PR_PERCENT);
end;

{ The lines of the changed files that the imported report counts, and how many of them ran. A report file is matched to a changed
  file by base name (the report writes a base name or its own path). False: pWhy says why the answer cannot be given. }
function MeasureNewCoverage(const pRun: TTeamExportRun; const pChanged: IVcsChangedLines; var pCoverage: TPrCoverage; out pWhy: string): Boolean;
begin
  pWhy:= '';
  var Data: TCoverageData;
  if not LoadCoverageSidecar(pRun.DbPath, Data) then
    pWhy:= 'no coverage imported for this index: run drag-lint import-coverage --in <report.xml> --db <db> first'
  else if Length(Data.Files) = 0 then
    pWhy:= 'no line data: write the report with -xml -xmllines (DelphiCodeCoverage), or use a Cobertura report with line rows, and import it again';
  if pWhy <> '' then
    Exit(False);
  var Paths: TArray<string>:= nil;
  for var C in pChanged.Files do
    Paths:= Paths + [C.Path];
  var Stale:= StaleCoverageFiles(Data, Paths);
  if Length(Stale) > 0 then
  begin
    pWhy:= 'coverage older than the source: ' + string.Join(', ', Stale) + '; run the tests and import-coverage again';
    Exit(False);
  end;
  for var F in Data.Files do
    for var C in pChanged.Files do
      if SameText(ExtractFileName(C.Path), ExtractFileName(F.FileName.Replace('/', '\'))) then
        for var R in F.Ranges do
          for var Line:= R.First to R.Last do
            if pChanged.IsChanged(C.Path, Line, Line) then
            begin
              Inc(pCoverage.Counted);
              if R.Covered then
                Inc(pCoverage.Covered);
            end;
  Result:= True;
end;

{ The coverage of the changed lines when --min-new-coverage is given; '' = fine (or not asked), else the reason to refuse. }
function GatherCoverage(const pRun: TTeamExportRun; const pOptions: TPrReportOptions; const pChanged: IVcsChangedLines;
  var pCoverage: TPrCoverage): string;
begin
  Result:= '';
  pCoverage.Checked:= pOptions.MinCoverage <> '';
  if not pCoverage.Checked then
    Exit;
  if not TryParseLimit(pOptions.MinCoverage, pCoverage.Min) then
    Result:= 'needs a percentage from 0 to 100, not ' + pOptions.MinCoverage
  else if not MeasureNewCoverage(pRun, pChanged, pCoverage, Result) then
    Exit;
end;

function ProjectName(const pRun: TTeamExportRun): string;
begin
  Result:= pRun.Name;
  if Result = '' then
    Result:= TPath.GetFileNameWithoutExtension(if pRun.ProjectFile <> '' then pRun.ProjectFile else pRun.DbPath);
end;

{ The comment file, UTF-8 without a BOM, its folder made when it is missing. False: pWhy says why not. }
function WriteComment(const pFile, pText: string; out pWhy: string): Boolean;
begin
  pWhy:= '';
  try
    var Folder:= ExtractFilePath(ExpandFileName(pFile));
    if Folder <> '' then
      CreateFolderIfMissing(Folder);
    TFile.WriteAllText(pFile, pText, TUTF8Encoding.Create(False));
  except
    on E: EInOutError do
      pWhy:= E.Message;
    on E: EStreamError do
      pWhy:= E.Message;
  end;
  Result:= pWhy = '';
end;

function WritePrReport(const pRun: TTeamExportRun; const pOptions: TPrReportOptions): Integer;
begin
  var Report:= Default(TPrReport);
  if not TryParsePrFormat(if pOptions.Format = '' then 'markdown' else pOptions.Format, Report.Format) then
    Exit(Fail('--format is markdown, github or gitlab, not ' + pOptions.Format));
  var Previous: TArray<TTeamFinding>:= nil;
  if pOptions.Previous <> '' then
  begin
    var Bundle: TTeamBundle;
    var Why: string;
    if not LoadTeamBundle(pOptions.Previous, False, Bundle, Why) then
      Exit(Fail('--previous ' + pOptions.Previous + ': ' + Why));
    { 2.2 LSPLINT guard 3: "fixed" and "new" are counted like with like only -- a bundle of another edge mode is refused. }
    var Recorded: string:= if Bundle.EdgeMode = '' then EDGE_MODE_DL else Bundle.EdgeMode;
    var RunMode: string:= if pRun.EdgeMode = '' then EDGE_MODE_DL else pRun.EdgeMode;
    if not SameText(Recorded, RunMode) then
      Exit(Fail(Format('--previous %s was made with edges %s, this run reads edges %s: a comparison across edge modes is ' +
        'refused (findings would differ by the DelphiLSP facts, not by the code); make both with --dl-only, or both where ' +
        'the same facts exist', [pOptions.Previous, Recorded, RunMode])));
    Previous:= Bundle.Findings;
    Report.HasPrevious:= True;
  end;
  var Changed: IVcsChangedLines;
  var Flags: TArray<Boolean>;
  var Reason: string;
  if not ChangedFlags(pRun, pOptions.Base, Report.HasPrevious, Changed, Flags, Reason) then
    Exit(Fail('--base ' + pOptions.Base + ': ' + Reason));
  Reason:= GatherCoverage(pRun, pOptions, Changed, Report.Coverage);
  if Reason <> '' then
    Exit(Fail('--min-new-coverage: ' + Reason));
  Report.Project:= ProjectName(pRun);
  Report.Base:= pOptions.Base;
  Report.FailOn:= pOptions.FailOn;
  Report.Selection:= SelectPrFindings(BundleFindings(pRun), Flags, Report.HasPrevious, Previous);
  if not WriteComment(pOptions.Output, BuildPrComment(Report), Reason) then
    Exit(Fail('cannot write ' + pOptions.Output + ': ' + Reason));
  Result:= if PrFails(Report.Selection.New, Report.FailOn) or PrCoverageFails(Report.Coverage) then EXIT_FAIL else EXIT_OK;
  Writeln(Format('%s: %d new and %d fixed finding(s), status %s -> %s', [VERB_NAME, Length(Report.Selection.New),
    Length(Report.Selection.Fixed), if Result = EXIT_OK then 'pass' else 'fail', ExpandFileName(pOptions.Output)]));
end;

end.
