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
    /// <summary>--output: the comment file.</summary>
    Output: string;
  end;

/// <summary>Writes the comment of a finished lint-all run.</summary>
/// <param name="pRun">The run lint-all hands over; Open and Accepted are its findings.</param>
/// <param name="pOptions">The verb's flags.</param>
/// <returns>0 = written, status pass; 1 = written, status fail (a new finding reaches --fail-on); 2 = nothing written: bad
/// flag, no working copy, unknown base, an unreadable --previous bundle, or an output that cannot be written.</returns>
/// <remarks>The result line goes to stdout, errors to stderr. Reads the sources, the repository and the bundle; writes the one
/// file.</remarks>
function WritePrReport(const pRun: TTeamExportRun; const pOptions: TPrReportOptions): Integer;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils,
  DRagLint.Report.TeamBundle, DRagLint.Site.PrReport, DRagLint.Query.Vcs,
  DRagLint.CLI.EdgeMode; // dl:unit DRagLint.CLI.EdgeMode accepted -- EDGE_MODE_DL is the edge mode a pre-2.2 bundle means; it travels with the guard that compares modes

const
  VERB_NAME = 'pr-report';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_ERROR = 2;

function Fail(const pText: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ' + VERB_NAME + ': ' + pText);
  Result:= EXIT_ERROR;
end;

{ One flag per finding of Open + Accepted: the finding's lines overlap a line the change touched. A file the version control
  tool does not track yet counts as changed (the tool says WholeFile). }
function ChangedFlags(const pRun: TTeamExportRun; const pBase: string; out pFlags: TArray<Boolean>; out pWhy: string): Boolean;
begin
  pFlags:= nil;
  var Copy: TVcsWorkingCopy;
  var Changed: IVcsChangedLines;
  Result:= FindWorkingCopy(pRun.Root, Copy, pWhy) and ChangedLinesSince(Copy, pBase, Changed, pWhy);
  if not Result then
    Exit;
  var All:= pRun.Open + pRun.Accepted;
  SetLength(pFlags, Length(All));
  for var I:= 0 to High(All) do
    pFlags[I]:= Changed.IsChanged(All[I].FilePath, All[I].StartLine, All[I].EndLine);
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
      TDirectory.CreateDirectory(Folder);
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
    Exit(Fail('--format is markdown or github, not ' + pOptions.Format));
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
  var Flags: TArray<Boolean>;
  var Reason: string;
  if not ChangedFlags(pRun, pOptions.Base, Flags, Reason) then
    Exit(Fail('--base ' + pOptions.Base + ': ' + Reason));
  Report.Project:= ProjectName(pRun);
  Report.Base:= pOptions.Base;
  Report.FailOn:= pOptions.FailOn;
  Report.Selection:= SelectPrFindings(BundleFindings(pRun), Flags, Report.HasPrevious, Previous);
  if not WriteComment(pOptions.Output, BuildPrComment(Report), Reason) then
    Exit(Fail('cannot write ' + pOptions.Output + ': ' + Reason));
  Result:= if PrFails(Report.Selection.New, Report.FailOn) then EXIT_FAIL else EXIT_OK;
  Writeln(Format('%s: %d new and %d fixed finding(s), status %s -> %s', [VERB_NAME, Length(Report.Selection.New),
    Length(Report.Selection.Fixed), if Result = EXIT_OK then 'pass' else 'fail', ExpandFileName(pOptions.Output)]));
end;

end.
