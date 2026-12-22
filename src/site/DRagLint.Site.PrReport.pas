unit DRagLint.Site.PrReport;

{ The text of a pull-request comment (`pr-report`): which findings a change brought, which it removed, and whether the build
  step should fail. A text builder only: it reads no file, runs no tool and posts nothing. The build step posts the file with
  the platform's own command line or token.

  New = an open finding on a line the change touched. When the bundle of the base revision is given, a finding whose
  fingerprint (DRagLint.Lint.Baseline, version 2: the text of the line, not its number) the base already had is not new, so a
  change that only moves code reports nothing. Fixed = a finding of the base bundle that the working copy no longer has, open
  or accepted; only told when that bundle is given.

  The GitLab format is a Code Quality report (JSON, the new findings only) that a pipeline publishes with `artifacts:reports:codequality`;
  GitLab itself shows it in the merge request, so no comment is posted and the status is the exit code.

  All text of a finding is escaped: a message can quote any string of the source, and a comment is rendered by the platform
  (a `@name` would notify somebody, `<` would start a tag). }

interface

uses
  DRagLint.Report.TeamBundle;

const
  /// <summary>The first characters of the hidden marker line; the project name follows, then the closing of the comment.</summary>
  PR_MARKER_OPEN = '<!-- drag-lint-pr-report:';
  /// <summary>The most findings a comment lists; the rest is a count.</summary>
  PR_MAX_LISTED = 20;
  /// <summary>A whole share, in percent: the scale of --min-new-coverage.</summary>
  PR_PERCENT = 100;

type
  /// <summary>The comment dialects.</summary>
  TPrFormat = (
    /// <summary>Plain markdown.</summary>
    pfMarkdown,
    /// <summary>Markdown with GitHub's alert block and a collapsed list of fixed findings.</summary>
    pfGitHub,
    /// <summary>A GitLab Code Quality report: a JSON array of the new findings, not a comment.</summary>
    pfGitLab);

  /// <summary>What a change brought and removed.</summary>
  TPrSelection = record
    /// <summary>Open findings on changed lines the base did not have; bundle order.</summary>
    New: TArray<TTeamFinding>;
    /// <summary>Findings of the base bundle that are gone; empty without a base bundle.</summary>
    Fixed: TArray<TTeamFinding>;
  end;

  /// <summary>The coverage of the changed lines (`--min-new-coverage`).</summary>
  TPrCoverage = record
    /// <summary>True when --min-new-coverage was given; False = no coverage line, no gate.</summary>
    Checked: Boolean;
    /// <summary>Changed lines that ran.</summary>
    Covered: Integer;
    /// <summary>Changed lines the coverage report counts; 0 = no changed line can run.</summary>
    Counted: Integer;
    /// <summary>The least percentage that passes, 0 to 100.</summary>
    Min: Double;
  end;

  /// <summary>Everything the text is made of.</summary>
  TPrReport = record
    /// <summary>The project name.</summary>
    Project: string;
    /// <summary>The base revision as the user named it.</summary>
    Base: string;
    /// <summary>The dialect.</summary>
    Format: TPrFormat;
    /// <summary>The --fail-on value: error, warning, info, hint, none or ''.</summary>
    FailOn: string;
    /// <summary>True when --previous named a bundle (the fixed list is then meaningful, even when empty).</summary>
    HasPrevious: Boolean;
    /// <summary>The selection.</summary>
    Selection: TPrSelection;
    /// <summary>The coverage of the changed lines; not checked by default.</summary>
    Coverage: TPrCoverage;
  end;

/// <summary>Reads a --format value.</summary>
/// <param name="pName">markdown, github or gitlab, any case.</param>
/// <param name="pFormat">The dialect.</param>
/// <returns>False when the name is unknown (pFormat is then pfMarkdown).</returns>
function TryParsePrFormat(const pName: string; out pFormat: TPrFormat): Boolean;

/// <summary>Picks the new and the fixed findings.</summary>
/// <param name="pCurrent">Every finding of the run, open and accepted.</param>
/// <param name="pChanged">One flag per pCurrent entry: the finding sits on a line the change touched.</param>
/// <param name="pHasPrevious">True when pPrevious is the finding list of the base revision.</param>
/// <param name="pPrevious">The findings of the base bundle; ignored unless pHasPrevious.</param>
/// <returns>The selection.</returns>
/// <remarks>Fingerprints decide, never line numbers. A previously accepted finding that is open now is new.</remarks>
function SelectPrFindings(const pCurrent: TArray<TTeamFinding>; const pChanged: TArray<Boolean>; pHasPrevious: Boolean;
  const pPrevious: TArray<TTeamFinding>): TPrSelection;

/// <summary>Whether the new findings fail the build.</summary>
/// <param name="pNew">The new findings.</param>
/// <param name="pFailOn">The --fail-on value; '' or none never fails.</param>
/// <returns>True when a finding has at least that severity.</returns>
function PrFails(const pNew: TArray<TTeamFinding>; const pFailOn: string): Boolean;

/// <summary>Whether the coverage of the changed lines is under the limit.</summary>
/// <param name="pCoverage">The measured coverage and the limit.</param>
/// <returns>True when checked, something can run and the share that ran is below Min. Integer-exact: 3 of 4 is not under 75.
/// False when not checked or when no changed line can run.</returns>
function PrCoverageFails(const pCoverage: TPrCoverage): Boolean;

/// <summary>The fingerprint of one finding in a GitLab Code Quality report.</summary>
/// <param name="pPortable">The portable fingerprint of the finding (rule, file, text of the line; not the line number).</param>
/// <param name="pOccurrence">1 for the first finding of that portable fingerprint in the report, 2 for the next, and so on.</param>
/// <returns>32 lower-case hex digits: the MD5 of the portable fingerprint, a hash sign and the occurrence. The same input always
/// gives the same value; GitLab merges findings with equal fingerprints, which the occurrence prevents.</returns>
function GitLabFingerprint(const pPortable: string; pOccurrence: Integer): string;  // dl:ok unused-public-symbol@396b -- REVIEWED 2026-12-21: public contract of the unit: pinned directly by the PrReport tests (not in this project's closure)

/// <summary>The GitLab Code Quality report of the new findings.</summary>
/// <param name="pReport">The inputs; only Selection.New is used.</param>
/// <returns>A JSON array, one element per new finding, one element per line, LF endings: description, check_name, fingerprint,
/// severity (critical for error, major for warning, minor for info, info for hint) and location.path / location.lines.begin.
/// '[]' plus LF when nothing is new.</returns>
/// <remarks>Deterministic. 7-bit ASCII: other characters are written as \u escapes. Not capped: GitLab lists them.</remarks>
function BuildPrGitLab(const pReport: TPrReport): string;  // dl:ok unused-public-symbol@6df0 -- REVIEWED 2026-12-21: public contract: tests call it directly, BuildPrComment delegates to it

/// <summary>The comment.</summary>
/// <param name="pReport">The inputs.</param>
/// <returns>The text, lines ending in LF, the marker line first. For pfGitLab the Code Quality report of BuildPrGitLab instead: no marker, no status line.</returns>
/// <remarks>Deterministic: the same input gives the same bytes. 7-bit ASCII unless a message holds more.</remarks>
function BuildPrComment(const pReport: TPrReport): string;

implementation

uses
  System.SysUtils, System.StrUtils, System.Math, System.Hash, System.Generics.Collections;

const
  LF = #10;
  JSON_HEX_DIGITS = 4; { \u escapes carry four hex digits }

{ error 3, warning 2, info 1, anything else 0: the order of --fail-on (DRagLint.Output.ExitCode keeps its own copy private). }
function SeverityRank(const pSeverity: string): Integer;
begin
  Result:= IndexText(pSeverity, ['hint', 'info', 'warning', 'error']);
  if Result < 0 then
    Result:= 0;
end;

function TryParsePrFormat(const pName: string; out pFormat: TPrFormat): Boolean;
begin
  pFormat:= pfMarkdown;
  Result:= SameText(pName, 'markdown') or SameText(pName, 'github') or SameText(pName, 'gitlab');
  if SameText(pName, 'github') then
    pFormat:= pfGitHub;
  if SameText(pName, 'gitlab') then
  begin
    pFormat:= pfGitLab;
  end;
end;

function SelectPrFindings(const pCurrent: TArray<TTeamFinding>; const pChanged: TArray<Boolean>; pHasPrevious: Boolean;
  const pPrevious: TArray<TTeamFinding>): TPrSelection;
begin
  Result:= Default(TPrSelection); { the caller may assign the result to a variable that is already in use }
  var Known:= TDictionary<string, Boolean>.Create;
  var Now_:= TDictionary<string, Boolean>.Create;
  try
    if pHasPrevious then
      for var Item in pPrevious do
        if not Item.Accepted then
          Known.AddOrSetValue(Item.Fingerprint, True);
    for var I:= 0 to High(pCurrent) do
    begin
      Now_.AddOrSetValue(pCurrent[I].Fingerprint, True);
      if pCurrent[I].Accepted or (I > High(pChanged)) or not pChanged[I] or Known.ContainsKey(pCurrent[I].Fingerprint) then
        Continue;
      Result.New:= Result.New + [pCurrent[I]];
    end;
    if pHasPrevious then
      for var Item in pPrevious do
        if not Item.Accepted and not Now_.ContainsKey(Item.Fingerprint) then
          Result.Fixed:= Result.Fixed + [Item];
  finally
    Now_.Free;
    Known.Free;
  end;
end;

function PrFails(const pNew: TArray<TTeamFinding>; const pFailOn: string): Boolean;
begin
  Result:= False;
  if (pFailOn = '') or SameText(pFailOn, 'none') then
    Exit;
  for var Item in pNew do
    if SeverityRank(Item.Severity) >= SeverityRank(pFailOn) then
      Exit(True);
end;

function PrCoverageFails(const pCoverage: TPrCoverage): Boolean;
begin
  Result:= pCoverage.Checked and (pCoverage.Counted > 0) and (pCoverage.Covered * PR_PERCENT < pCoverage.Min * pCoverage.Counted);
end;

function PercentText(pValue: Double): string;
begin
  Result:= FloatToStr(pValue, TFormatSettings.Invariant);
end;

{ One line of text a platform shows as typed: no tag, no link, no emphasis, no mention. }
function Plain(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, ' ').Replace(#13, ' ').Replace(#10, ' ').Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;')
    .Replace('\', '\\').Replace('`', '\`').Replace('*', '\*').Replace('_', '\_').Replace('[', '\[').Replace(']', '\]')
    .Replace('@', '&#64;');
end;

function Line(const pItem: TTeamFinding): string;
begin
  Result:= Format('- %s `%s`: %s:%d', [pItem.Severity, pItem.Rule.Replace('`', ''), Plain(pItem.Path), pItem.Line]);
  if pItem.Message <> '' then
    Result:= Result + ' - ' + Plain(pItem.Message);
  Result:= Result + LF;
end;

function Listed(const pItems: TArray<TTeamFinding>; const pMoreWord: string): string;
begin
  var Text:= TStringBuilder.Create;
  try
    for var I:= 0 to Min(High(pItems), PR_MAX_LISTED - 1) do
      Text.Append(Line(pItems[I]));
    if Length(pItems) > PR_MAX_LISTED then
      Text.AppendFormat('- and %d more %s'#10, [Length(pItems) - PR_MAX_LISTED, pMoreWord]);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function Count(pCount: Integer; const pWhat: string): string;
begin
  Result:= Format('%d %s%s', [pCount, pWhat, if pCount = 1 then '' else 's']);
end;

function GitLabFingerprint(const pPortable: string; pOccurrence: Integer): string;
begin
  Result:= THashMD5.GetHashString(pPortable + '#' + pOccurrence.ToString);
end;

{ A JSON string literal, ASCII only: quote, backslash, controls and everything above 126 as escapes; line breaks become one space. }
function JsonText(const pText: string): string;
begin
  var Flat: string:= pText.Replace(#13#10, ' ').Replace(#13, ' ').Replace(#10, ' ');
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    Text.Append('"');
    for var C: Char in Flat do
      case C of
        '"': Text.Append('\"');
        '\': Text.Append('\\');
        #9: Text.Append('\t');
        #0..#8, #11, #12, #14..#31, #127..#$FFFF: Text.Append('\u' + IntToHex(Ord(C), JSON_HEX_DIGITS).ToLower);
      else
        Text.Append(C);
      end;
    Text.Append('"');
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function GitLabSeverity(const pSeverity: string): string;
const
  NAMES: array[0..3] of string = ('info', 'minor', 'major', 'critical'); { by SeverityRank: hint, info, warning, error }
begin
  Result:= NAMES[SeverityRank(pSeverity)];
end;

function BuildPrGitLab(const pReport: TPrReport): string;
begin
  var New_: TArray<TTeamFinding>:= pReport.Selection.New;
  if Length(New_) = 0 then
  begin
    Exit('[]' + LF);
  end;
  var Seen: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    Text.Append('[').Append(LF);
    for var I: Integer:= 0 to High(New_) do
    begin
      var Occurrence: Integer:= 0;
      if not Seen.TryGetValue(New_[I].Fingerprint, Occurrence) then
      begin
        Occurrence:= 0;
      end;
      Inc(Occurrence);
      Seen.AddOrSetValue(New_[I].Fingerprint, Occurrence);
      Text.Append('{"description":').Append(JsonText(if New_[I].Message <> '' then New_[I].Message else New_[I].Rule))
        .Append(',"check_name":').Append(JsonText(New_[I].Rule))
        .Append(',"fingerprint":"').Append(GitLabFingerprint(New_[I].Fingerprint, Occurrence)).Append('"')
        .Append(',"severity":"').Append(GitLabSeverity(New_[I].Severity)).Append('"')
        .Append(',"location":{"path":').Append(JsonText(New_[I].Path)).Append(',"lines":{"begin":').Append(Max(New_[I].Line, 1))
        .Append('}}}').Append(if I < High(New_) then ',' else '').Append(LF);
    end;
    Text.Append(']').Append(LF);
    Result:= Text.ToString;
  finally
    Text.Free;
    Seen.Free;
  end;
end;

function BuildPrComment(const pReport: TPrReport): string;
begin
  if pReport.Format = pfGitLab then
  begin
    Exit(BuildPrGitLab(pReport));
  end;
  var New_: TArray<TTeamFinding>:= pReport.Selection.New;
  var Fixed: TArray<TTeamFinding>:= pReport.Selection.Fixed;
  var FindingsFail: Boolean:= PrFails(New_, pReport.FailOn);
  var CoverageFails: Boolean:= PrCoverageFails(pReport.Coverage);
  var Fails: Boolean:= FindingsFail or CoverageFails;
  var Headline: string:= if Length(New_) = 0 then 'drag-lint: no new findings' else 'drag-lint: ' + Count(Length(New_), 'new finding');
  var Reasons: TArray<string>:= nil;
  if FindingsFail then
  begin
    Reasons:= Reasons + ['a new finding is ' + Plain(LowerCase(pReport.FailOn)) + ' or worse'];
  end;
  if CoverageFails then
  begin
    Reasons:= Reasons + ['new-code coverage is under ' + PercentText(pReport.Coverage.Min) + '%'];
  end;
  var Status: string:= if Fails then 'Status: **fail** (' + string.Join('; ', Reasons) + ')' else 'Status: **pass**';
  Result:= PR_MARKER_OPEN + TeamFileName(pReport.Project) + ' -->' + LF;
  if pReport.Format = pfGitHub then
    Result:= Result + (if Fails then '> [!CAUTION]' else '> [!NOTE]') + LF + '> ' + Headline + LF + '>' + LF + '> ' + Status + LF
  else
    Result:= Result + '## ' + Headline + LF + LF + Status + LF;
  Result:= Result + LF + Format('Project %s, changes since `%s`.', [Plain(pReport.Project), pReport.Base.Replace('`', '').Replace(#13, ' ').Replace(#10, ' ')]) + LF;
  if pReport.Coverage.Checked then
  begin
    Result:= Result + LF + 'New-code coverage: ' + (if pReport.Coverage.Counted = 0 then 'no changed line can run' else
      Format('%d of %d changed lines ran (%s%%)', [pReport.Coverage.Covered, pReport.Coverage.Counted,
      Format('%.1f', [pReport.Coverage.Covered * PR_PERCENT / pReport.Coverage.Counted], TFormatSettings.Invariant)])) +
      ', minimum ' + PercentText(pReport.Coverage.Min) + '%.' + LF;
  end;
  if Length(New_) > 0 then
    Result:= Result + LF + '### New findings on changed lines' + LF + LF + Listed(New_, 'new findings');
  if pReport.HasPrevious and (Length(Fixed) > 0) then
  begin
    var Title:= Count(Length(Fixed), 'fixed finding');
    Result:= Result + LF + (if pReport.Format = pfGitHub then '<details><summary>' + Title + '</summary>' + LF + LF + Listed(Fixed, 'fixed') +
      LF + '</details>' + LF else '### ' + Title + LF + LF + Listed(Fixed, 'fixed'));
  end;
end;

end.
