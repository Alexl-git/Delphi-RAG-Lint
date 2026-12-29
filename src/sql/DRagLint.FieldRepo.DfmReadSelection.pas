unit DRagLint.FieldRepo.DfmReadSelection;

{ drag-lint 1.54 -- lane TT-DFMREAD: the per-dataset field selection rules (design
  2026-11-22-field-repository-v2-design.md section 4.4). The selection itself lives in the DFM (its persistent
  fields); this unit is the pure rule the field-selection dialog uses. No repository, no I/O. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.Kinds;

type
  /// <summary>Raised by ExpandSelection for a field the table does not have (rule S5).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard]DRagLint.FieldRepo.DfmReadSelection.ExpandSelection (DRagLint.FieldRepo.DfmReadSelection.pas), [dclDragLintWizard]DragLint.Plugin.FieldSelectModel.TFieldSelection.Expand (DragLint.Plugin.FieldSelectModel.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.RepoDfmWrite, [dclDragLintWizard]DRagLint.FieldRepo.DfmReadSelection, [dclDragLintWizard]DragLint.Plugin.FieldSelectModel</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EFrSelectionError = class(Exception);

  /// <summary>One field of the table as the selection rules see it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmReadPlan.pas), [dclDragLintWizard]declaration (DRagLint.FieldRepo.DfmReadSelection.pas), [dclDragLintWizard]declaration (DragLint.Plugin.FieldSelectModel.pas), DRagLint.CLI.RepoDfm.TableFieldsJson (DRagLint.CLI.RepoDfm.pas), DRagLint.FieldRepo.DfmReadPlan.TableFieldsOf (DRagLint.FieldRepo.DfmReadPlan.pas), [dclDragLintWizard]DRagLint.FieldRepo.DfmReadSelection.DependenciesOf (DRagLint.FieldRepo.DfmReadSelection.pas), [dclDragLintWizard]DRagLint.FieldRepo.DfmReadSelection.ExpandSelection (DRagLint.FieldRepo.DfmReadSelection.pas), [dclDragLintWizard]DRagLint.FieldRepo.DfmReadSelection.IndexOfField (DRagLint.FieldRepo.DfmReadSelection.pas), [dclDragLintWizard]DragLint.Plugin.FieldSelectModel.TableFieldOf (DragLint.Plugin.FieldSelectModel.pas), [dclDragLintWizard]DragLint.Plugin.FieldSelectModel.TFieldSelection.AddRepositoryRow (DragLint.Plugin.FieldSelectModel.pas),
  /// [dclDragLintWizard]DragLint.Plugin.FieldSelectModel.TFieldSelection.Create (DragLint.Plugin.FieldSelectModel.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoDfm, DRagLint.FieldRepo.DfmReadPlan, [dclDragLintWizard]DRagLint.FieldRepo.DfmReadSelection, DRagLint.FieldRepo.DfmWritePlan, [dclDragLintWizard]DragLint.Plugin.FieldSelectModel</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrSelectionField = record
    /// <summary>FIELD_NAME.</summary>
    Name: string;
    /// <summary>Field kind; calc, internal-calc and aggregate fields pull their dependencies in.</summary>
    Kind: TFrFieldKind;
    /// <summary>Lookup only: SOURCEKEY, the key field in the same table; '' otherwise.</summary>
    SourceKey: string;
    /// <summary>CALC_BODY; '' for a field without one.</summary>
    Body: string;
  end;

/// <summary>Adds to a selection every field the selected fields depend on.</summary>
/// <param name="pSelected">Selected field names (case-insensitive; duplicates allowed).</param>
/// <param name="pAllFieldsOfTable">Every field of the table.</param>
/// <returns>The expanded selection in the order of pAllFieldsOfTable, spelled as there, without duplicates.</returns>
/// <exception cref="EFrSelectionError">A selected field, or a field a selected body names, is not in the table.</exception>
/// <exception cref="EFrKindError">A selected body has a malformed macro.</exception>
/// <remarks>
/// S1: a calc / internal-calc / aggregate field adds its CalcDependencies transitively (a cycle ends, it is
/// not an error here); a lookup field adds its SOURCEKEY. S2: the result always contains pSelected, so unselecting a
/// field removes nothing else. S3: expanding an expanded selection gives the same selection. Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanSelection (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmReadSelection.DependenciesOf, DRagLint.FieldRepo.DfmReadSelection.IndexOfField, System.Generics.Collections.TStack.Create/0, System.Generics.Collections.TStack.Pop, System.Generics.Collections.TStack.Push, System.SysUtils.Exception.CreateFmt</para>
/// <seealso cref="DRagLint.FieldRepo.DfmReadSelection.DependenciesOf"/>
/// <seealso cref="DRagLint.FieldRepo.DfmReadSelection.IndexOfField"/>
/// <seealso cref="System.Generics.Collections.TStack.Create"/>
/// <seealso cref="System.Generics.Collections.TStack.Pop"/>
/// <seealso cref="System.Generics.Collections.TStack.Push"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExpandSelection(const pSelected: TArray<string>;
  const pAllFieldsOfTable: TArray<TFrSelectionField>): TArray<string>;

implementation

uses
  System.Generics.Collections;

function IndexOfField(const pFields: TArray<TFrSelectionField>; const pName: string): Integer;
var
  VI: Integer;
begin
  Result := -1;
  for VI := 0 to High(pFields) do
    if SameText(pFields[VI].Name, pName) then
      Exit(VI);
end;

// The body without its ALIAS.FIELD macros (design 2026-11-26-cross-table-fields 2.4): a field of another table is no
// field of this table to select; the caller refuses such a body itself.
function OwnBody(const pBody: string): string;
const
  FOREIGN_PLACEHOLDER = 'DLFR_FOREIGN_INPUT';
var
  VMacro: string;
begin
  Result := pBody;
  for VMacro in ForeignMacros(pBody) do
    Result := StringReplace(Result, VMacro, FOREIGN_PLACEHOLDER, [rfReplaceAll, rfIgnoreCase]);
end;

function DependenciesOf(const pField: TFrSelectionField): TArray<string>;
begin
  Result := nil;
  if FrKindHasBody(pField.Kind) then
    Result := CalcDependencies(OwnBody(pField.Body), pField.Name)
  else if (pField.Kind = frkLookup) and (pField.SourceKey <> '') then
    Result := [pField.SourceKey];
end;

function ExpandSelection(const pSelected: TArray<string>;
  const pAllFieldsOfTable: TArray<TFrSelectionField>): TArray<string>;
var
  VTodo: TStack<string>;
  VIn: TArray<Boolean>;
  VName, VDep: string;
  VIdx: Integer;
begin
  Result := nil;
  SetLength(VIn, Length(pAllFieldsOfTable));
  VTodo := TStack<string>.Create;
  try
    for VName in pSelected do
      VTodo.Push(VName);
    while VTodo.Count > 0 do
    begin
      VName := VTodo.Pop;
      VIdx := IndexOfField(pAllFieldsOfTable, VName);
      if VIdx < 0 then
        raise EFrSelectionError.CreateFmt('unknown field: %s', [VName]);
      if VIn[VIdx] then
        Continue;
      VIn[VIdx] := True;
      for VDep in DependenciesOf(pAllFieldsOfTable[VIdx]) do
        VTodo.Push(VDep);
    end;
  finally
    VTodo.Free;
  end;
  for VIdx := 0 to High(VIn) do
    if VIn[VIdx] then
      Result := Result + [pAllFieldsOfTable[VIdx].Name];
end;

end.
