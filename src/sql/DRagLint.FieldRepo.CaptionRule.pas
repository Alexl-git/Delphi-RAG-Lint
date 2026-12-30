unit DRagLint.FieldRepo.CaptionRule;

{ drag-lint 1.62 OC5 (lane ORM3-FILL): the OQ3 caption rule as a pure function. The repository caption wins,
  EXCEPT when it is a default caption (empty, or the field name compared trimmed, with case) and another
  source states a better one. Used by Describe (FR3-CLI), import-fb and the read-dfm planner. No I/O. }

interface

type
  /// <summary>Where a chosen caption came from.</summary>
  /// <remarks>
  /// coNone = no source has a caption (the result is ''); coRepository = the repository caption kept;
  /// coOther = the other source's caption replaces a default repository caption.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.CaptionRule.pas), DRagLint.FieldRepo.CaptionRule.ChooseCaption (DRagLint.FieldRepo.CaptionRule.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCaptionOrigin = (coNone, coRepository, coOther);

  /// <summary>One caption another source states for a field, with how many components state it.</summary>
  /// <remarks>
  /// Count &gt;= 1; the read-dfm planner counts the TField components of every read form.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.CaptionRule.pas), DRagLint.FieldRepo.CaptionRule.BestCaption (DRagLint.FieldRepo.CaptionRule.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlanCaption (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.CaptionRule, DRagLint.FieldRepo.DfmReadPlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCaptionCandidate = record
    /// <summary>The caption text as the source states it.</summary>
    Caption: string;
    /// <summary>How many components state this caption.</summary>
    Count: Integer;
  end;

/// <summary>True when pCaption tells a user nothing beyond the field name: empty, or equal to pFieldName.</summary>
/// <param name="pFieldName">The field (column) name.</param>
/// <param name="pCaption">The caption to test.</param>
/// <returns>True when Trim(pCaption) is empty or equals Trim(pFieldName), case included.</returns>
/// <remarks>
/// OQ3: compared TRIMMED and, since 2.13.1, WITH CASE: a form that says Net for the field NET says something. Spaces and underscores are NOT folded: 'ORDER NO' for
/// ORDER_NO is a real caption (ORM3-FILL.0 counted 50 such labels as real).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.CaptionRule.BestCaption (DRagLint.FieldRepo.CaptionRule.pas), DRagLint.FieldRepo.CaptionRule.ChooseCaption (DRagLint.FieldRepo.CaptionRule.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlanCaption (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadField (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.ReconcileRun.BuildReconcileReport (DRagLint.FieldRepo.ReconcileRun.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2, System.SysUtils.Trim</para>
/// <para>Returns: (Trim(pCaption) = '') or SameText(Trim(pCaption), Trim(pFieldName))</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsDefaultCaption(const pFieldName, pCaption: string): Boolean;

/// <summary>A caption another source states, in the form the repository stores it.</summary>
/// <param name="pCaption">The raw caption (a DFM DisplayLabel, a grid caption, a FIB$ caption).</param>
/// <returns>pCaption trimmed, every '~' (the old M2022 line break) turned into a space, runs of spaces collapsed to
/// one.</returns>
/// <remarks>
/// Applied to candidates only, never to a stored repository caption.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.CaptionRule.BestCaption (DRagLint.FieldRepo.CaptionRule.pas), DRagLint.FieldRepo.CaptionRule.ChooseCaption (DRagLint.FieldRepo.CaptionRule.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlanCaption (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadColumn (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadField (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
/// <para>Calls: System.SysUtils.Trim, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.Replace/2</para>
/// <para>Returns: VBuilder.ToString</para>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
/// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NormaliseCaption(const pCaption: string): string;

/// <summary>OQ3: the repository caption wins, EXCEPT when it is a default caption and pOther is not -- then pOther
/// wins.</summary>
/// <param name="pFieldName">The field name (for the default test).</param>
/// <param name="pRepoCaption">The caption the repository holds; '' = none.</param>
/// <param name="pOther">The other source's caption (DFM DisplayLabel, TField.DisplayLabel, FIB$ caption).</param>
/// <param name="pOrigin">Receives where the result came from.</param>
/// <returns>pRepoCaption unchanged when it is not default; else NormaliseCaption(pOther) when that is not default;
/// else pRepoCaption when it is not empty after trimming (coRepository); else '' (coNone).</returns>
/// <remarks>
/// Never asks. Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.FieldRepo.CaptionRule.IsDefaultCaption, DRagLint.FieldRepo.CaptionRule.NormaliseCaption, System.SysUtils.Trim</para>
/// <para>Returns: pRepoCaption; VOther; ''</para>
/// <para>Mutates: pOrigin (out)</para>
/// <seealso cref="DRagLint.FieldRepo.CaptionRule.IsDefaultCaption"/>
/// <seealso cref="DRagLint.FieldRepo.CaptionRule.NormaliseCaption"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ChooseCaption(const pFieldName, pRepoCaption, pOther: string; out pOrigin: TCaptionOrigin): string;  // dl:ok unused-public-symbol@64d5 -- REVIEWED 2026-11-30 public API pinned by tests\fieldrepo\CaptionRuleTests.dpr and kept for LOOKUP-SPEC (stub signature), outside the cli project closure

/// <summary>The best of several captions other sources state for one field whose repository caption is default
/// (OQ3 tie-break).</summary>
/// <param name="pFieldName">The field name; default candidates never win.</param>
/// <param name="pCandidates">The candidates, compared after NormaliseCaption.</param>
/// <returns>The index of the winner in pCandidates: the highest Count, then the ordinally first normalised caption;
/// -1 when every candidate is default (or there is none).</returns>
/// <remarks>
/// Pure; deterministic whatever the order of pCandidates (only the index depends on it).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlanCaption (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.CaptionRule.IsDefaultCaption, DRagLint.FieldRepo.CaptionRule.NormaliseCaption, System.SysUtils.CompareStr/2</para>
/// <para>Returns: -1; VI</para>
/// <seealso cref="DRagLint.FieldRepo.CaptionRule.IsDefaultCaption"/>
/// <seealso cref="DRagLint.FieldRepo.CaptionRule.NormaliseCaption"/>
/// <seealso cref="System.SysUtils.CompareStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BestCaption(const pFieldName: string; const pCandidates: TArray<TCaptionCandidate>): Integer;

implementation

uses
  System.SysUtils;

function IsDefaultCaption(const pFieldName, pCaption: string): Boolean;
begin
  Result := (Trim(pCaption) = '') or SameStr(Trim(pCaption), Trim(pFieldName));
end;

function NormaliseCaption(const pCaption: string): string;
var
  VBuilder: TStringBuilder;
  VChar: Char;
  VSpace: Boolean;
begin
  VBuilder := TStringBuilder.Create;
  try
    VSpace := False;
    for VChar in Trim(pCaption.Replace('~', ' ')) do
      if VChar = ' ' then
        VSpace := True
      else
      begin
        if VSpace then
          VBuilder.Append(' ');
        VSpace := False;
        VBuilder.Append(VChar);
      end;
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

function ChooseCaption(const pFieldName, pRepoCaption, pOther: string; out pOrigin: TCaptionOrigin): string;
var
  VOther: string;
begin
  pOrigin := coRepository;
  Result := pRepoCaption;
  if not IsDefaultCaption(pFieldName, pRepoCaption) then
    Exit;
  VOther := NormaliseCaption(pOther);
  if not IsDefaultCaption(pFieldName, VOther) then
  begin
    pOrigin := coOther;
    Exit(VOther);
  end;
  if Trim(pRepoCaption) = '' then
  begin
    pOrigin := coNone;
    Result := '';
  end;
end;

function BestCaption(const pFieldName: string; const pCandidates: TArray<TCaptionCandidate>): Integer;
var
  VI: Integer;
  VText, VBest: string;
begin
  Result := -1;
  VBest := '';
  for VI := 0 to High(pCandidates) do
  begin
    VText := NormaliseCaption(pCandidates[VI].Caption);
    if IsDefaultCaption(pFieldName, VText) then
      Continue;
    if (Result < 0) or (pCandidates[VI].Count > pCandidates[Result].Count)
      or ((pCandidates[VI].Count = pCandidates[Result].Count) and (CompareStr(VText, VBest) < 0)) then
    begin
      Result := VI;
      VBest := VText;
    end;
  end;
end;

end.
