unit DRagLint.FieldRepo.CalcGen;

(* drag-lint 1.61 -- lane FR2-CALC: the generator behind `repo gen-calc` (PLAN-161 row 4, INBOX R2, owner A2 / A3;
  design docs\superpowers\specs\2026-11-30-fieldrepo-slice2-design.md section 3).

  The calc / internal-calc bodies of a dataset's fields (CALC_BODY, `{{FIELD}}` macros = the dependency annotations)
  go, macros expanded and in dependency order, into ONE volatile region of the OnCalcFields handler the DFM names:
    {$REGION 'DLFR <Dataset>.OnCalcFields volatile'} ... {$ENDREGION 'DLFR <Dataset>.OnCalcFields'}
  DL owns the region and rewrites it on every run; code before and after it is the user's. The planning itself is
  DRagLint.FieldRepo.Handlers.PlanVolatileCalc (it shares the 1.54 handler edit and its checks); this unit makes a
  change set of it: a plan id, one change per region that is written, `--select`, the text and JSON reports. *)

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.Handlers;

type
  /// <summary>Raised when a selection does not belong to the plan, or the unit changed after the plan was made.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoCalcGen.RunOptions (DRagLint.CLI.RepoCalcGen.pas), DRagLint.FieldRepo.CalcGen.CalcGenTextFor (DRagLint.FieldRepo.CalcGen.pas), DRagLint.FieldRepo.CalcGen.SelectCalcGen (DRagLint.FieldRepo.CalcGen.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoCalcGen, DRagLint.FieldRepo.CalcGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ECalcGenError = class(Exception);

  /// <summary>The plan of one `repo gen-calc` run: one form unit.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoCalcGen.ChosenIds (DRagLint.CLI.RepoCalcGen.pas) ?, DRagLint.CLI.RepoCalcGen.PrintResult (DRagLint.CLI.RepoCalcGen.pas) ?, DRagLint.CLI.RepoCalcGen.RunOptions (DRagLint.CLI.RepoCalcGen.pas) ?, DRagLint.CLI.RepoCalcGen.WriteUnit (DRagLint.CLI.RepoCalcGen.pas) ?, DRagLint.FieldRepo.CalcGen.PlanCalcGen (DRagLint.FieldRepo.CalcGen.pas) (+9 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoCalcGen, DRagLint.FieldRepo.CalcGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCalcGenPlan = record
    /// <summary>16 hex digits over the DFM, the unit and the plan; what `# plan ID` of a --select file names.</summary>
    PlanId: string;
    /// <summary>Full path of the DFM.</summary>
    DfmFile: string;
    /// <summary>The unit plan: FileName, OldText, NewText (every change applied) and one item per region.</summary>
    Plan: TFrhPlan;
    /// <summary>One change per item that writes (inserted / updated), ids 1..n in item order. Target = the region id,
    /// Prop = the handler, Op = insert or update; never blocked (a refused region is no change).</summary>
    Changes: TArray<TFrChange>;
  end;

/// <summary>Plans `repo gen-calc` for one form.</summary>
/// <param name="pRepo">Open repository (read-only is enough).</param>
/// <param name="pDfm">The DFM.</param>
/// <param name="pUnit">The form unit; '' = the .pas beside the DFM.</param>
/// <param name="pDataset">Dataset component to limit the plan to; '' = every dataset of the form.</param>
/// <returns>The plan; nothing is written.</returns>
/// <exception cref="EDfmReadError">The DFM cannot be read.</exception>
/// <exception cref="EDlfrError">The unit does not exist or is not ASCII.</exception>
/// <exception cref="ERepoError">The repository is schema 1 or 2.</exception>
/// <remarks>
/// Region rules: Handlers.PlanVolatileCalc.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoCalcGen.RunOptions (DRagLint.CLI.RepoCalcGen.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.FieldRepo.CalcGen.BytesHash, DRagLint.FieldRepo.CalcGen.RenderCalcGenJson, DRagLint.FieldRepo.Handlers.PlanVolatileCalc, System.SysUtils.ExpandFileName, System.SysUtils.TStringHelper.Substring/2</para>
/// <para>Returns: Default(TCalcGenPlan)</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
/// <seealso cref="DRagLint.FieldRepo.CalcGen.BytesHash"/>
/// <seealso cref="DRagLint.FieldRepo.CalcGen.RenderCalcGenJson"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.PlanVolatileCalc"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanCalcGen(pRepo: TFDConnection; const pDfm, pUnit, pDataset: string): TCalcGenPlan;

/// <summary>The ids `--apply` writes: every change.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>1..n.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoCalcGen.ChosenIds (DRagLint.CLI.RepoCalcGen.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CalcGenDefaultIds(const pPlan: TCalcGenPlan): TArray<Integer>;

/// <summary>Resolves the lines of a `--select` file against a plan.</summary>
/// <param name="pPlan">The plan.</param>
/// <param name="pLines">The file's lines: `# plan ID`, then one id per line or `all`.</param>
/// <returns>The chosen ids in id order.</returns>
/// <exception cref="ECalcGenError">A `# plan` line names another plan.</exception>
/// <exception cref="EFrChangeSetError">An unknown id or a line that is neither an id nor `all`.</exception>
/// <remarks>
/// The caller checks that the file holds a `# plan` line at all.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoCalcGen.ChosenIds (DRagLint.CLI.RepoCalcGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ChangeSet.SelectChanges, System.SysUtils.Exception.Create/1, System.SysUtils.SameText/2, System.SysUtils.Trim</para>
/// <seealso cref="DRagLint.FieldRepo.ChangeSet.SelectChanges"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SelectCalcGen(const pPlan: TCalcGenPlan; const pLines: TArray<string>): TArray<Integer>;

/// <summary>The unit text with the chosen changes only.</summary>
/// <param name="pRepo">The repository the plan was made from.</param>
/// <param name="pPlan">The plan.</param>
/// <param name="pIds">Chosen change ids.</param>
/// <returns>Plan.NewText when every change is chosen, Plan.OldText when none is; else the text of a new plan limited to
/// the datasets of the chosen regions.</returns>
/// <exception cref="ECalcGenError">An id the plan does not have, or the unit changed after the plan was made.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoCalcGen.WriteUnit (DRagLint.CLI.RepoCalcGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Handlers.PlanVolatileCalc, System.StrUtils.LeftStr/2, System.SysUtils.Exception.Create/1, System.SysUtils.Exception.CreateFmt</para>
/// <para>Returns: pPlan.Plan.OldText; pPlan.Plan.NewText; VPart.NewText</para>
/// <seealso cref="DRagLint.FieldRepo.Handlers.PlanVolatileCalc"/>
/// <seealso cref="System.StrUtils.LeftStr"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CalcGenTextFor(pRepo: TFDConnection; const pPlan: TCalcGenPlan; const pIds: TArray<Integer>): string;

/// <summary>The plan as text.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>`# plan ID`; `gen-calc UNIT (DFM): N changes, U unchanged, S skipped, R refused`; per item
/// `[id] insert|update REGION (HANDLER)` for a change, else `  unchanged|skipped|REFUSED REGION (TARGET): reason`; each
/// note as `    note: ...`.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoCalcGen.PrintResult (DRagLint.CLI.RepoCalcGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.CalcGen.CalcGenRefused, DRagLint.FieldRepo.CalcGen.ChangeIdOf, DRagLint.FieldRepo.CalcGen.CountState, System.SysUtils.Format/2</para>
/// <seealso cref="DRagLint.FieldRepo.CalcGen.CalcGenRefused"/>
/// <seealso cref="DRagLint.FieldRepo.CalcGen.ChangeIdOf"/>
/// <seealso cref="DRagLint.FieldRepo.CalcGen.CountState"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderCalcGenText(const pPlan: TCalcGenPlan): TArray<string>;

/// <summary>The plan as one JSON object.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>`{"verb":"gen-calc","plan","dfm","unit","changes","refused","regions":[{"id","region","target","state",
/// "reason","notes"}]}`; id 0 = not a change; state = unchanged, inserted, updated, skipped or refused.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoCalcGen.PrintResult (DRagLint.CLI.RepoCalcGen.pas), DRagLint.FieldRepo.CalcGen.PlanCalcGen (DRagLint.FieldRepo.CalcGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.CalcGen.CalcGenRefused, DRagLint.FieldRepo.CalcGen.ChangeIdOf, System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONArray.Add/1, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.SysUtils.TStringHelper.ToLower/0</para>
/// <para>Returns: VRoot.ToJSON</para>
/// <seealso cref="DRagLint.FieldRepo.CalcGen.CalcGenRefused"/>
/// <seealso cref="DRagLint.FieldRepo.CalcGen.ChangeIdOf"/>
/// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
/// <seealso cref="System.JSON.TJSONArray.Add"/>
/// <seealso cref="System.JSON.TJSONArray.AddElement"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderCalcGenJson(const pPlan: TCalcGenPlan): string;

/// <summary>Number of refused regions of a plan.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>Items in state fhsRefused.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoCalcGen.RunOptions (DRagLint.CLI.RepoCalcGen.pas), DRagLint.FieldRepo.CalcGen.RenderCalcGenJson (DRagLint.FieldRepo.CalcGen.pas), DRagLint.FieldRepo.CalcGen.RenderCalcGenText (DRagLint.FieldRepo.CalcGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.CalcGen.CountState</para>
/// <para>Returns: CountState(pPlan, fhsRefused)</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="DRagLint.FieldRepo.CalcGen.CountState"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CalcGenRefused(const pPlan: TCalcGenPlan): Integer;

implementation

uses
  DRagLint.Core.Encoding,
  System.StrUtils,
  System.Hash,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions;

const
  PLAN_ID_LENGTH = 16;
  VERB = 'gen-calc';
  EVENT_SUFFIX = '.OnCalcFields';
  STATE_NAMES: array[TFrhState] of string = ('unchanged', 'inserted', 'updated', 'skipped', 'REFUSED');
  OP_NAMES: array[TFrChangeOp] of string = ('insert', 'update', 'delete', 'add-column');
  PAT_PLAN_LINE = '^#\s*plan\s+(\S+)\s*$';

function CountState(const pPlan: TCalcGenPlan; pState: TFrhState): Integer;
var
  VItem: TFrhItem;
begin
  Result := 0;
  for VItem in pPlan.Plan.Items do
    if VItem.State = pState then
      Inc(Result);
end;

function CalcGenRefused(const pPlan: TCalcGenPlan): Integer;
begin
  Result := CountState(pPlan, fhsRefused);
end;

{ The change id of an item; 0 = not a change. }
function ChangeIdOf(const pPlan: TCalcGenPlan; const pItem: TFrhItem): Integer;
var
  VChange: TFrChange;
begin
  Result := 0;
  if pItem.State in [fhsInserted, fhsUpdated] then
    for VChange in pPlan.Changes do
      if SameText(VChange.Target, pItem.RegionId) then
        Exit(VChange.Id);
end;

function RenderCalcGenJson(const pPlan: TCalcGenPlan): string;
var
  VRoot, VObj: TJSONObject;
  VRegions, VNotes: TJSONArray;
  VItem: TFrhItem;
  VNote: string;
begin
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('verb', VERB);
    VRoot.AddPair('plan', pPlan.PlanId);
    VRoot.AddPair('dfm', pPlan.DfmFile);
    VRoot.AddPair('unit', pPlan.Plan.FileName);
    VRoot.AddPair('changes', TJSONNumber.Create(Length(pPlan.Changes)));
    VRoot.AddPair('refused', TJSONNumber.Create(CalcGenRefused(pPlan)));
    VRegions := TJSONArray.Create;
    VRoot.AddPair('regions', VRegions);
    for VItem in pPlan.Plan.Items do
    begin
      VObj := TJSONObject.Create;
      VRegions.AddElement(VObj);
      VObj.AddPair('id', TJSONNumber.Create(ChangeIdOf(pPlan, VItem)));
      VObj.AddPair('region', VItem.RegionId);
      VObj.AddPair('target', VItem.Target);
      VObj.AddPair('state', STATE_NAMES[VItem.State].ToLower);
      VObj.AddPair('reason', VItem.Reason);
      VNotes := TJSONArray.Create;
      VObj.AddPair('notes', VNotes);
      for VNote in VItem.Notes do
        VNotes.Add(VNote);
    end;
    Result := VRoot.ToJSON;
  finally
    VRoot.Free;
  end;
end;

function BytesHash(const pBytes: TBytes): string;
var
  VHash: THashSHA2;
begin
  VHash := THashSHA2.Create;
  VHash.Update(pBytes);
  Result := VHash.HashAsString;
end;

function PlanCalcGen(pRepo: TFDConnection; const pDfm, pUnit, pDataset: string): TCalcGenPlan;
var
  VItem: TFrhItem;
  VChange: TFrChange;
begin
  Result := Default(TCalcGenPlan);
  Result.DfmFile := ExpandFileName(pDfm);
  Result.Plan := PlanVolatileCalc(pRepo, Result.DfmFile, pUnit, if pDataset = '' then nil else [pDataset]);
  for VItem in Result.Plan.Items do
    if VItem.State in [fhsInserted, fhsUpdated] then
    begin
      VChange := Default(TFrChange);
      VChange.Id := Length(Result.Changes) + 1;
      VChange.Op := if VItem.State = fhsInserted then fcoInsert else fcoUpdate;
      VChange.Target := VItem.RegionId;
      VChange.Prop := VItem.Target;
      VChange.Checked := True;
      Result.Changes := Result.Changes + [VChange];
    end;
  Result.PlanId := THashSHA2.GetHashString(BytesHash(TSourceFile.ReadAllBytes(Result.DfmFile)) + #10 +
    THashSHA2.GetHashString(Result.Plan.OldText) + #10 + RenderCalcGenJson(Result)).Substring(0, PLAN_ID_LENGTH);
end;

function CalcGenDefaultIds(const pPlan: TCalcGenPlan): TArray<Integer>;
var
  VChange: TFrChange;
begin
  Result := nil;
  for VChange in pPlan.Changes do
    Result := Result + [VChange.Id];
end;

function SelectCalcGen(const pPlan: TCalcGenPlan; const pLines: TArray<string>): TArray<Integer>;
var
  VSet: TFrChangeSet;
  VLine: string;
  VMatch: TMatch;
  VChange: TFrChange;
begin
  for VLine in pLines do
  begin
    VMatch := TRegEx.Match(Trim(VLine), PAT_PLAN_LINE);
    if VMatch.Success and not SameText(VMatch.Groups[1].Value, pPlan.PlanId) then
      raise ECalcGenError.Create('the selection is of plan ' + VMatch.Groups[1].Value + ', this is plan ' + pPlan.PlanId +
        ': make the selection from a new dry run');
  end;
  VSet.Direction := fdRepoToDfm;
  VSet.Changes := pPlan.Changes;
  Result := nil;
  for VChange in SelectChanges(VSet, pLines) do
    Result := Result + [VChange.Id];
end;

function CalcGenTextFor(pRepo: TFDConnection; const pPlan: TCalcGenPlan; const pIds: TArray<Integer>): string;
var
  VDatasets: TArray<string>;
  VId: Integer;
  VPart: TFrhPlan;
begin
  VDatasets := nil;
  for VId in pIds do
  begin
    if (VId < 1) or (VId > Length(pPlan.Changes)) then
      raise ECalcGenError.CreateFmt('the plan has no change %d', [VId]);
    VDatasets := VDatasets + [LeftStr(pPlan.Changes[VId - 1].Target, Length(pPlan.Changes[VId - 1].Target) - Length(EVENT_SUFFIX))];
  end;
  if VDatasets = nil then
    Exit(pPlan.Plan.OldText);
  if Length(VDatasets) = Length(pPlan.Changes) then
    Exit(pPlan.Plan.NewText);
  VPart := PlanVolatileCalc(pRepo, pPlan.DfmFile, pPlan.Plan.FileName, VDatasets);
  if VPart.OldText <> pPlan.Plan.OldText then
    raise ECalcGenError.Create('the unit changed after the plan was made: make a new dry run');
  Result := VPart.NewText;
end;

function RenderCalcGenText(const pPlan: TCalcGenPlan): TArray<string>;
var
  VItem: TFrhItem;
  VNote: string;
  VId: Integer;
begin
  Result := ['# plan ' + pPlan.PlanId,
    Format('%s %s (%s): %d changes, %d unchanged, %d skipped, %d refused', [VERB, pPlan.Plan.FileName, pPlan.DfmFile,
      Length(pPlan.Changes), CountState(pPlan, fhsUnchanged), CountState(pPlan, fhsSkipped), CalcGenRefused(pPlan)])];
  for VItem in pPlan.Plan.Items do
  begin
    VId := ChangeIdOf(pPlan, VItem);
    Result := Result + [if VId > 0 then
      Format('[%d] %s %s (%s)', [VId, OP_NAMES[pPlan.Changes[VId - 1].Op], VItem.RegionId, VItem.Target])
      else '  ' + STATE_NAMES[VItem.State] + ' ' + (if VItem.RegionId = '' then VItem.Target else VItem.RegionId + ' (' + VItem.Target + ')')
        + (if VItem.Reason = '' then '' else ': ' + VItem.Reason)];
    for VNote in VItem.Notes do
      Result := Result + ['    note: ' + VNote];
  end;
end;

end.
