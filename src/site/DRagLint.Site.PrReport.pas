unit DRagLint.Site.PrReport;

{ The text of a pull-request comment (`pr-report`): which findings a change brought, which it removed, and whether the build
  step should fail. A text builder only: it reads no file, runs no tool and posts nothing. The build step posts the file with
  the platform's own command line or token.

  New = an open finding on a line the change touched. When the bundle of the base revision is given, a finding whose
  fingerprint (DRagLint.Lint.Baseline, version 2: the text of the line, not its number) the base already had is not new, so a
  change that only moves code reports nothing. Fixed = a finding of the base bundle that the working copy no longer has, open
  or accepted; only told when that bundle is given.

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

type
  /// <summary>The comment dialects.</summary>
  TPrFormat = (
    /// <summary>Plain markdown.</summary>
    pfMarkdown,
    /// <summary>Markdown with GitHub's alert block and a collapsed list of fixed findings.</summary>
    pfGitHub);

  /// <summary>What a change brought and removed.</summary>
  TPrSelection = record
    /// <summary>Open findings on changed lines the base did not have; bundle order.</summary>
    New: TArray<TTeamFinding>;
    /// <summary>Findings of the base bundle that are gone; empty without a base bundle.</summary>
    Fixed: TArray<TTeamFinding>;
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
  end;

/// <summary>Reads a --format value.</summary>
/// <param name="pName">markdown or github, any case.</param>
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

/// <summary>The comment.</summary>
/// <param name="pReport">The inputs.</param>
/// <returns>The text, lines ending in LF, the marker line first.</returns>
/// <remarks>Deterministic: the same input gives the same bytes. 7-bit ASCII unless a message holds more.</remarks>
function BuildPrComment(const pReport: TPrReport): string;

implementation

uses
  System.SysUtils, System.StrUtils, System.Math, System.Generics.Collections;

const
  LF = #10;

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
  Result:= SameText(pName, 'markdown') or SameText(pName, 'github');
  if SameText(pName, 'github') then
    pFormat:= pfGitHub;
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

function BuildPrComment(const pReport: TPrReport): string;
begin
  var New_:= pReport.Selection.New;
  var Fixed:= pReport.Selection.Fixed;
  var Fails:= PrFails(New_, pReport.FailOn);
  var Headline:= if Length(New_) = 0 then 'drag-lint: no new findings' else 'drag-lint: ' + Count(Length(New_), 'new finding');
  var Status:= if Fails then 'Status: **fail** (a new finding is ' + Plain(LowerCase(pReport.FailOn)) + ' or worse)'
    else 'Status: **pass**';
  Result:= PR_MARKER_OPEN + TeamFileName(pReport.Project) + ' -->' + LF;
  if pReport.Format = pfGitHub then
    Result:= Result + (if Fails then '> [!CAUTION]' else '> [!NOTE]') + LF + '> ' + Headline + LF + '>' + LF + '> ' + Status + LF
  else
    Result:= Result + '## ' + Headline + LF + LF + Status + LF;
  Result:= Result + LF + Format('Project %s, changes since `%s`.', [Plain(pReport.Project), pReport.Base.Replace('`', '').Replace(#13, ' ').Replace(#10, ' ')]) + LF;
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
