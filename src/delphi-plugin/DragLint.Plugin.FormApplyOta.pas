unit DragLint.Plugin.FormApplyOta;

{ TTOTA (drag-lint 1.61): binds DragLint.Plugin.FormApply to the IDE. The module's form editor gives the designer
  (INTAFormEditor.FormDesigner), the designer gives the root of the open form, FormApply changes it, IDesigner.Modified
  marks the module dirty and refreshes the Object Inspector. Not buildable without ToolsAPI: proven by an owner live
  check, the logic by tests\plugin\formapply. }

interface

uses
  ToolsAPI,
  DragLint.Plugin.FieldSelectModel,
  DragLint.Plugin.FormApply;

/// <summary>Applies the checked changes of a write-dfm dry run to the form open in the designer, in process.</summary>
/// <param name="pModule">The module of the form; nil = not open.</param>
/// <param name="pDataset">The dataset of the run (write-dfm --dataset): inserted fields go to it.</param>
/// <param name="pPlan">The plan as the dialog left it.</param>
/// <param name="pMessage">faoFallback: why the disk path must do it; faoFailed: the error and what was undone.</param>
/// <returns>faoApplied: the form holds the changes, is marked modified and is NOT saved; faoFallback: nothing was
/// changed, run today's path (write the .dfm, reload); faoFailed: see pMessage, marked modified (Revert restores the saved form), do not run the disk path.</returns>
/// <remarks>Main thread only. The caller refuses a form with unsaved changes first, as for the disk path: the plan was
/// made from the .dfm on disk. There is no designer undo: File > Revert restores the saved form.</remarks>
function ApplyPlanInProcess(const pModule: IOTAModule; const pDataset: string; const pPlan: TFsPlan;
  out pMessage: string): TFaOutcome;

implementation

uses
  System.SysUtils,
  DesignIntf;

{ The designer of the module's form; nil when it has none open. }
function FormDesignerOf(const pModule: IOTAModule): IDesigner;
var
  VI: Integer;
  VEditor: INTAFormEditor;
begin
  Result := nil;
  for VI := 0 to pModule.ModuleFileCount - 1 do
    if Supports(pModule.ModuleFileEditors[VI], INTAFormEditor, VEditor) and (VEditor.FormDesigner <> nil) then
      Exit(VEditor.FormDesigner);
end;

function ApplyPlanInProcess(const pModule: IOTAModule; const pDataset: string; const pPlan: TFsPlan;
  out pMessage: string): TFaOutcome;
var
  VDesigner: IDesigner;
  VSteps: TArray<TFaStep>;
begin
  VDesigner := if pModule = nil then nil else FormDesignerOf(pModule);
  if (VDesigner = nil) or (VDesigner.GetRoot = nil) then
  begin
    pMessage := 'the form is not open in the designer';
    Exit(faoFallback);
  end;
  if not PlanSteps(pPlan, VSteps, pMessage) then
    Exit(faoFallback);
  Result := ApplySteps(VDesigner.GetRoot, pDataset, VSteps, pMessage);
  if Result <> faoFallback then
    VDesigner.Modified;
end;

end.
