unit DRagLint.Lint.RepairTime;

{ drag-lint 1.62 -- G-52: estimated repair minutes per rule, summed over a lint run and printed as an ESTIMATE.
  Owned by lane Q2RULES (contract docs\superpowers\specs\2026-12-01-contracts-162.md section 10.4).

  Every number here is a stated estimate of the minutes a developer needs to read, decide and fix ONE finding of the
  rule -- a planning aid, never a measurement. A rule not in the table falls back to a per-severity default; a severity
  not in the default table counts 0. The lint-all summary prints the sum with the words "estimate" and "not a
  measurement" next to it. }

interface

uses
  DRagLint.Core.Model
  ;

/// <summary>Estimated repair minutes of one finding of a rule.</summary>
/// <param name="pRuleId">The rule id, as `rules --json` spells it.</param>
/// <returns>Minutes from the per-rule table; 0 = the rule has no entry (no estimate of its own).</returns>
/// <remarks>
/// An estimate, printed as one; never a measurement. Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.RepairTime.RepairMinutesOf (DRagLint.Lint.RepairTime.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: 0</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RepairMinutes(const pRuleId: string): Integer;  // dl:ok unused-public-symbol@0c17 -- REVIEWED 2026-12-01 INT 3b:

/// <summary>Estimated repair minutes of one finding: the rule's own entry, else the severity default.</summary>
/// <param name="pRuleId">The rule id.</param>
/// <param name="pSeverity">'error', 'warning', 'info' or 'hint' (any case).</param>
/// <returns>Minutes; 0 when neither the rule nor the severity is known.</returns>
/// <remarks>
/// Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.RepairTime.RepairTimeSummaryLine (DRagLint.Lint.RepairTime.pas), DRagLint.Lint.RepairTime.TotalRepairMinutes (DRagLint.Lint.RepairTime.pas)</para>
/// <para>Calls: DRagLint.Lint.RepairTime.RepairMinutes, System.SysUtils.SameText/2</para>
/// <para>Returns: RepairMinutes(pRuleId); SEVERITY_ERROR_MINUTES; SEVERITY_WARNING_MINUTES; SEVERITY_INFO_MINUTES; SEVERITY_HINT_MINUTES</para>
/// <seealso cref="DRagLint.Lint.RepairTime.RepairMinutes"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RepairMinutesOf(const pRuleId, pSeverity: string): Integer;  // dl:ok unused-public-symbol@179a -- REVIEWED 2026-12-01 INT 3b:

/// <summary>Sum of the estimates over a set of findings.</summary>
/// <param name="pFindings">The findings of a run.</param>
/// <returns>Estimated minutes in total.</returns>
/// <remarks>
/// An estimate. Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.RepairTime.RepairTimeSummaryLine (DRagLint.Lint.RepairTime.pas)</para>
/// <para>Calls: DRagLint.Lint.RepairTime.RepairMinutesOf</para>
/// <seealso cref="DRagLint.Lint.RepairTime.RepairMinutesOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TotalRepairMinutes(const pFindings: TArray<TLintFinding>): Integer;  // dl:ok unused-public-symbol@9fc7 -- REVIEWED 2026-12-01 INT 3b:

/// <summary>The one-line lint summary of the estimate.</summary>
/// <param name="pFindings">The findings of a run.</param>
/// <returns>'' when the estimate is 0; otherwise a line starting 'lint-all: estimated repair time ~' that names the
/// project total, the number of findings, the file with the largest share, and that it is an estimate.</returns>
/// <remarks>
/// Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: DRagLint.Lint.RepairTime.MinutesText, DRagLint.Lint.RepairTime.RepairMinutesOf, DRagLint.Lint.RepairTime.TotalRepairMinutes, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetEnumerator, System.Generics.Collections.TDictionary.TPairEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TPairEnumerator.MoveNext, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.CompareStr/2, System.SysUtils.Format/2</para>
/// <para>Returns: ''</para>
/// <seealso cref="DRagLint.Lint.RepairTime.MinutesText"/>
/// <seealso cref="DRagLint.Lint.RepairTime.RepairMinutesOf"/>
/// <seealso cref="DRagLint.Lint.RepairTime.TotalRepairMinutes"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RepairTimeSummaryLine(const pFindings: TArray<TLintFinding>): string;

implementation

uses
  System.SysUtils
  , System.Generics.Collections
  ;

type
  TRuleMinutes = record
    Rule: string;
    Minutes: Integer;
  end;

const
  MINUTES_PER_HOUR = 60;
  { Per-rule estimates (minutes per finding): quick mechanical edits 1-3, a local code change 5, a design decision 10-20. }
  RULE_TABLE: array[0..31] of TRuleMinutes = (
    (Rule: 'unused-global'; Minutes: 2),
    (Rule: 'unused-local'; Minutes: 1),
    (Rule: 'unused-private-member'; Minutes: 2),
    (Rule: 'unused-public-symbol'; Minutes: 3),
    (Rule: 'unused-unit-in-uses'; Minutes: 1),
    (Rule: 'unused-enum-value'; Minutes: 3),
    (Rule: 'empty-except'; Minutes: 5),
    (Rule: 'bare-except'; Minutes: 5),
    (Rule: 'try-except-swallowed'; Minutes: 5),
    (Rule: 'object-leak'; Minutes: 10),
    (Rule: 'maybe-object-leak'; Minutes: 10),
    (Rule: 'magic-literal'; Minutes: 2),
    (Rule: 'line-too-long'; Minutes: 1),
    (Rule: 'missing-doc'; Minutes: 5),
    (Rule: 'method-too-long'; Minutes: 20),
    (Rule: 'god-class'; Minutes: 20),
    (Rule: 'circular-uses'; Minutes: 20),
    (Rule: 'too-many-locals'; Minutes: 10),
    (Rule: 'deep-nesting'; Minutes: 10),
    (Rule: 'unit-too-large'; Minutes: 20),
    (Rule: 'data-clump'; Minutes: 15),
    (Rule: 'speculative-generality'; Minutes: 10),
    (Rule: 'duplicate-code'; Minutes: 15),
    (Rule: 'goto-statement'; Minutes: 10),
    (Rule: 'inline-assembly'; Minutes: 10),
    (Rule: 'hardcoded-credential'; Minutes: 10),
    (Rule: 'hardcoded-connection-string'; Minutes: 10),
    (Rule: 'enum-ordinal-cast'; Minutes: 5),
    (Rule: 'virtual-never-overridden'; Minutes: 5),
    (Rule: 'secret-literal-value'; Minutes: 10),
    (Rule: 'division-by-zero-flow'; Minutes: 10),
    (Rule: 'variant-record-punning'; Minutes: 10));
  { Per-severity default (minutes per finding) for a rule with no table entry. }
  SEVERITY_ERROR_MINUTES = 15;
  SEVERITY_WARNING_MINUTES = 5;
  SEVERITY_INFO_MINUTES = 2;
  SEVERITY_HINT_MINUTES = 2;

function RepairMinutes(const pRuleId: string): Integer;
begin
  Result:= 0;
  for var Row in RULE_TABLE do
    if SameText(Row.Rule, pRuleId) then Exit(Row.Minutes);
end;

function RepairMinutesOf(const pRuleId, pSeverity: string): Integer;
begin
  Result:= RepairMinutes(pRuleId);
  if Result > 0 then Exit;
  if SameText(pSeverity, 'error') then Result:= SEVERITY_ERROR_MINUTES
  else if SameText(pSeverity, 'warning') then Result:= SEVERITY_WARNING_MINUTES
  else if SameText(pSeverity, 'info') then Result:= SEVERITY_INFO_MINUTES
  else if SameText(pSeverity, 'hint') then Result:= SEVERITY_HINT_MINUTES;
end;

function TotalRepairMinutes(const pFindings: TArray<TLintFinding>): Integer;
begin
  Result:= 0;
  for var F in pFindings do
    Inc(Result, RepairMinutesOf(F.RuleId, F.Severity));
end;

function MinutesText(pMinutes: Integer): string;
begin
  Result:= if pMinutes < MINUTES_PER_HOUR then Format('%d min', [pMinutes])
    else Format('%d h %d min', [pMinutes div MINUTES_PER_HOUR, pMinutes mod MINUTES_PER_HOUR]);
end;

function RepairTimeSummaryLine(const pFindings: TArray<TLintFinding>): string;
var
  PerFile: TDictionary<string, Integer>;
  Total, Share, Best: Integer;
  BestFile: string;
begin
  Result:= '';
  Total:= TotalRepairMinutes(pFindings);
  if Total = 0 then Exit;
  PerFile:= TDictionary<string, Integer>.Create;
  try
    for var F in pFindings do
    begin
      Share:= 0;
      PerFile.TryGetValue(F.FilePath, Share);
      PerFile.AddOrSetValue(F.FilePath, Share + RepairMinutesOf(F.RuleId, F.Severity));
    end;
    Best:= 0;
    BestFile:= '';
    for var Pair in PerFile do
      if (Pair.Value > Best) or ((Pair.Value = Best) and (CompareStr(Pair.Key, BestFile) < 0)) then
      begin
        Best:= Pair.Value;
        BestFile:= Pair.Key;
      end;
  finally
    PerFile.Free;
  end;
  Result:= Format('lint-all: estimated repair time ~%s over %d finding(s); largest share %s in %s ' +
    '(per-rule minute ESTIMATES, not a measurement)', [MinutesText(Total), Length(pFindings), MinutesText(Best), BestFile]);
end;

end.
