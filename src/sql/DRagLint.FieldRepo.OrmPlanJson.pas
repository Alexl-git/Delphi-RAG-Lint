unit DRagLint.FieldRepo.OrmPlanJson;

{ drag-lint 1.65 -- lane ORMT-B (ORM redo T7): the --json plan of the ORM generator verbs (repo gen-orm / update-orm /
  gen-dataservice / upgrade-orm-headers / adopt-regions). One JSON document per run: every planned unit with its kind,
  the regions whose body changes, the uses changes and the dry-run diff, every skipped / REFUSED line and a summary,
  so a reviewer (or the ORM redo session) reads the plan before --apply writes anything. }

interface

uses
  System.Classes,
  System.JSON,
  DRagLint.FieldRepo.OrmGen;

/// <summary>The JSON plan document of one generator verb run.</summary>
/// <param name="pSub">The sub-verb ('update-orm', 'adopt-regions', ...).</param>
/// <param name="pApply">True when the run wrote the files (--apply); the units then carry no diff.</param>
/// <param name="pPlan">The planned files, in plan order.</param>
/// <param name="pSkipped">The skipped lines of the run; a line holding ': REFUSED' counts as refused.</param>
/// <param name="pWritten">Files written (0 for a dry run).</param>
/// <returns>A new object (the caller owns it): "verb", "apply", "units" (OrmUnitJson per planned file, same order as
/// pPlan), "skipped" (one {"text", "refused"} per line) and "summary" {"new", "changed", "unchanged", "skipped",
/// "missing_files", "refused", "unit_sets_not_written", "written"}; "missing_files" (2.20) says how many of the skipped are units without
/// a file. "hand_code" (2.6) lists the lines of hand-written code to change; they are not
/// in "skipped". "columns" (2.12) lists the properties that are new, gone or of another type, neither.</returns>
/// <remarks>
/// The document only describes the plan; it never writes a file. adopt-regions adds its own members to the
/// unit objects and the summary (DRagLint.FieldRepo.OrmAdopt).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.ReportPlan (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.OrmAdopt.ReportAdoptPlan (DRagLint.FieldRepo.OrmAdopt.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmPlanJson.IsRefusedLine, DRagLint.FieldRepo.OrmPlanJson.OrmUnitJson, DRagLint.FieldRepo.OrmUnitSet.IsOrmSetRefusal, System.Classes.TStrings.GetEnumerator, System.Classes.TStringsEnumerator.GetCurrent, System.Classes.TStringsEnumerator.MoveNext, System.JSON.TJSONArray.Add/1, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONArray.GetCount (+6 more)</para>
/// <para>Returns: TJSONObject.Create</para>
/// <para>Owns returned: new (caller owns)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmPlanJson.IsRefusedLine"/>
/// <seealso cref="DRagLint.FieldRepo.OrmPlanJson.OrmUnitJson"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUnitSet.IsOrmSetRefusal"/>
/// <seealso cref="System.Classes.TStrings.GetEnumerator"/>
/// <seealso cref="System.Classes.TStringsEnumerator.GetCurrent"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmPlanJson(const pSub: string; pApply: Boolean; const pPlan: TArray<TOrmFileChange>; pSkipped: TStrings;
  pWritten: Integer): TJSONObject;

/// <summary>True when a skipped line names a REFUSED unit or region ('&lt;file&gt;: REFUSED ...').</summary>
/// <param name="pLine">One skipped line.</param>
/// <returns>True for a refusal.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.AnyRefused (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.OrmPlanJson.OrmPlanJson (DRagLint.FieldRepo.OrmPlanJson.pas)</para>
/// <para>Calls: System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: pLine.Contains(REFUSED_MARK)</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRefusedLine(const pLine: string): Boolean;

implementation

uses
  System.SysUtils,
  DRagLint.FieldRepo.OrmUnitSet;

const
  KIND_WORD: array [TOrmChangeKind] of string = ('new', 'changed', 'unchanged');
  REFUSED_MARK = ': REFUSED';
  REGION_SEP = ': ';

function IsRefusedLine(const pLine: string): Boolean;
begin
  Result := pLine.Contains(REFUSED_MARK);
end;

/// <summary>The JSON object of one planned unit.</summary>
/// <param name="pChange">The planned file.</param>
/// <param name="pWithDiff">True adds "diff": the dry-run diff text (OrmChangeDiff, '' for an unchanged unit).</param>
/// <returns>A new object (the caller owns it): "file", "kind" (new / changed / unchanged), "regions" (one
/// {"id", "differing_lines"} per '&lt;id&gt;: &lt;n&gt;' entry of pChange.Regions), "uses" (pChange.UsesChanges), "caller_fixes"
/// (pChange.CallerFixes, upgrade-orm-headers --fix-callers, 1.66), "number_fixes" (pChange.NumberFixes, 2.12; only when there is one) and,
/// with pWithDiff, "diff".</returns>
function OrmUnitJson(const pChange: TOrmFileChange; pWithDiff: Boolean): TJSONObject;
var
  VRegions, VUses, VFixes: TJSONArray;
  VRegion: TJSONObject;
  VEntry: string;
  VPos, VCount: Integer;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', pChange.FileName);
  Result.AddPair('kind', KIND_WORD[pChange.Kind]);
  VRegions := TJSONArray.Create;
  Result.AddPair('regions', VRegions);
  for VEntry in pChange.Regions do
  begin
    VRegion := TJSONObject.Create;
    VRegions.AddElement(VRegion);
    VPos := VEntry.LastIndexOf(REGION_SEP);
    if (VPos >= 0) and TryStrToInt(VEntry.Substring(VPos + REGION_SEP.Length).Trim, VCount) then
    begin
      VRegion.AddPair('id', VEntry.Substring(0, VPos));
      VRegion.AddPair('differing_lines', TJSONNumber.Create(VCount));
    end
    else
      VRegion.AddPair('id', VEntry);
  end;
  VUses := TJSONArray.Create;
  Result.AddPair('uses', VUses);
  for VEntry in pChange.UsesChanges do
    VUses.Add(VEntry);
  VFixes := TJSONArray.Create;
  Result.AddPair('caller_fixes', VFixes);
  for VEntry in pChange.CallerFixes do
    VFixes.Add(VEntry);
  { 2.7 ORMBIN27: only a run with --stream-form has it }
  if pChange.FormChanges <> nil then
  begin
    var VForm: TJSONArray := TJSONArray.Create;
    Result.AddPair('stream_form', VForm);
    for VEntry in pChange.FormChanges do
      VForm.Add(VEntry);
  end;
  { 2.16: only a unit whose labels change has it }
  if pChange.LabelChanges <> nil then
  begin
    var VLabels: TJSONArray := TJSONArray.Create;
    Result.AddPair('labels', VLabels);
    for VEntry in pChange.LabelChanges do
      VLabels.Add(VEntry);
  end;
  { 2.12: only a unit update-orm repairs has it }
  if pChange.NumberFixes <> nil then
  begin
    var VNumbers: TJSONArray := TJSONArray.Create;
    Result.AddPair('number_fixes', VNumbers);
    for VEntry in pChange.NumberFixes do
      VNumbers.Add(VEntry);
  end;
  if pChange.FormKept then
    Result.AddPair('stream_form_kept', TJSONBool.Create(True));
  if pWithDiff then
    Result.AddPair('diff', OrmChangeDiff(pChange));
end;

function OrmPlanJson(const pSub: string; pApply: Boolean; const pPlan: TArray<TOrmFileChange>; pSkipped: TStrings;
  pWritten: Integer): TJSONObject;
var
  VUnits  : TJSONArray;
  VSkipped: TJSONArray;
  VHand   : TJSONArray;
  VSkip, VSummary: TJSONObject;
  VChange: TOrmFileChange;
  VLine: string;
  VCounts: array [TOrmChangeKind] of Integer;
  VRefused: Integer;
  VSets   : Integer;
  VNoFile : Integer;
begin
  Result := TJSONObject.Create;
  Result.AddPair('verb', pSub);
  Result.AddPair('apply', TJSONBool.Create(pApply));
  VUnits := TJSONArray.Create;
  Result.AddPair('units', VUnits);
  VCounts[ockNew] := 0;
  VCounts[ockChanged] := 0;
  VCounts[ockUnchanged] := 0;
  for VChange in pPlan do
  begin
    Inc(VCounts[VChange.Kind]);
    VUnits.AddElement(OrmUnitJson(VChange, not pApply));
  end;
  VSkipped := TJSONArray.Create;
  Result.AddPair('skipped', VSkipped);
  VRefused := 0;
  VHand := TJSONArray.Create;
  Result.AddPair('hand_code', VHand);
  var Columns: TJSONArray := TJSONArray.Create;
  Result.AddPair('columns', Columns);
  VSets := 0;
  VNoFile := 0;
  for VLine in pSkipped do
  begin
    if VLine.StartsWith(ORM_HAND_CODE_PREFIX) then
    begin
      VHand.Add(VLine.Substring(Length(ORM_HAND_CODE_PREFIX)));
      Continue;
    end;
    if VLine.StartsWith(ORM_COLUMN_PREFIX) then
    begin
      Columns.Add(VLine.Substring(Length(ORM_COLUMN_PREFIX)));
      Continue;
    end;
    if IsOrmSetRefusal(VLine) then
      Inc(VSets);
    Inc(VNoFile, Ord(VLine.EndsWith(ORM_NO_FILE)));
    VSkip := TJSONObject.Create;
    VSkipped.AddElement(VSkip);
    VSkip.AddPair('text', VLine);
    VSkip.AddPair('refused', TJSONBool.Create(IsRefusedLine(VLine)));
    if IsRefusedLine(VLine) then
      Inc(VRefused);
  end;
  VSummary := TJSONObject.Create;
  Result.AddPair('summary', VSummary);
  VSummary.AddPair('new', TJSONNumber.Create(VCounts[ockNew]));
  VSummary.AddPair('changed', TJSONNumber.Create(VCounts[ockChanged]));
  VSummary.AddPair('unchanged', TJSONNumber.Create(VCounts[ockUnchanged]));
  VSummary.AddPair('skipped', TJSONNumber.Create(VSkipped.Count));
  VSummary.AddPair('missing_files', TJSONNumber.Create(VNoFile));
  VSummary.AddPair('refused', TJSONNumber.Create(VRefused));
  VSummary.AddPair('unit_sets_not_written', TJSONNumber.Create(VSets));
  VSummary.AddPair('written', TJSONNumber.Create(pWritten));
end;

end.
