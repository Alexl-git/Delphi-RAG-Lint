unit DragLint.Plugin.NarrowParamModel;

{ Narrow Parameter Type IDE dialog, model half (2.1 row F10). Pure: no VCL, no ToolsAPI, so DLTester links it
  (area v210f10). The command unit DragLint.Plugin.Cmd.NarrowParam runs the plan, calls BuildNarrowParamSpec and
  hands the spec to the shared refactor dialog (F02). }

interface

uses
  DragLint.Plugin.RefactorDialogModel;

/// <summary>The parameters `narrow-param --plan --format json` can narrow, for the dialog's parameter combo.</summary>
/// <param name="pOutput">The engine's stdout (notes before the JSON are skipped).</param>
/// <returns>Each distinct `param` of the plan's `fixes`, in plan order; refused parameters are left out. Empty when the output is no narrow-param/1 plan.</returns>
function ParseNarrowCandidates(const pOutput: string): TArray<string>;

/// <summary>The command line that lists what a routine can narrow.</summary>
/// <param name="pExe">drag-lint.exe.</param>
/// <param name="pDb">The project index.</param>
/// <param name="pProjectFile">The active .dproj.</param>
/// <param name="pRoutine">The routine's qualified name.</param>
/// <returns>`"exe" narrow-param --routine R --plan --format json --db D --project P`, arguments quoted when they need it.</returns>
function NarrowPlanCmdLine(const pExe, pDb, pProjectFile, pRoutine: string): string;

/// <summary>The dialog spec of one Narrow Parameter Type run.</summary>
/// <param name="pBase">NewIdeRefactorSpec's spec (exe, verb, FixedArgs = --db ...).</param>
/// <param name="pRoutine">The routine under the caret ('' = empty field); ignored when pAllInProject.</param>
/// <param name="pParams">ParseNarrowCandidates of the plan; the combo adds 'all parameters' (empty) before them.</param>
/// <param name="pAllInProject">True = every routine of the project (--all, no fields).</param>
/// <param name="pProjectFile">The active .dproj; `--project` is added to FixedArgs.</param>
/// <param name="pSpec">The spec to show; pBase unchanged when refused.</param>
/// <param name="pWhy">Why there is no spec ('' on success).</param>
/// <returns>False when there is no active project: Apply builds the project to prove the change, so nothing can be applied without one.</returns>
function BuildNarrowParamSpec(const pBase: TRefactorDialogSpec; const pRoutine: string; const pParams: TArray<string>;
  pAllInProject: Boolean; const pProjectFile: string; out pSpec: TRefactorDialogSpec; out pWhy: string): Boolean;

implementation

uses
  System.SysUtils,
  System.JSON;

function ParseNarrowCandidates(const pOutput: string): TArray<string>;
begin
  Result:= nil;
  var First : Integer:= pOutput.IndexOf('{');
  var Last  : Integer:= pOutput.LastIndexOf('}');
  if (First < 0) or (Last < First) then Exit;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pOutput.Substring(First, Last - First + 1));
  try
    var Fixes: TJSONArray;
    if (Root is not TJSONObject) or not TJSONObject(Root).TryGetValue<TJSONArray>('fixes', Fixes) then Exit;
    for var Item: TJSONValue in Fixes do
    begin
      var Name: string;
      if (Item is TJSONObject) and TJSONObject(Item).TryGetValue<string>('param', Name) and (Name <> '') then
      begin
        var Seen: Boolean:= False;
        for var Known: string in Result do Seen:= Seen or SameText(Known, Name);
        if not Seen then Result:= Result + [Name];
      end;
    end;
  finally
    Root.Free;
  end;
end;

function NarrowPlanCmdLine(const pExe, pDb, pProjectFile, pRoutine: string): string;
begin
  var Spec: TRefactorDialogSpec:= Default(TRefactorDialogSpec);
  Spec.ExePath:= pExe;
  Spec.Verb:= 'narrow-param';
  Spec.FixedArgs:= ['--db', pDb, '--project', pProjectFile];
  Spec.Fields:= [TRefactorField.Edit('Routine', '--routine', pRoutine, True)];
  { the preview line ends in --preview-json; the plan line asks for the verb's own JSON instead }
  Result:= BuildPreviewCmdLine(Spec, [pRoutine]).Replace(' --preview-json', ' --plan --format json');
end;

function BuildNarrowParamSpec(const pBase: TRefactorDialogSpec; const pRoutine: string; const pParams: TArray<string>;
  pAllInProject: Boolean; const pProjectFile: string; out pSpec: TRefactorDialogSpec; out pWhy: string): Boolean;
begin
  pSpec:= pBase;
  pWhy:= '';
  if pProjectFile = '' then
  begin
    pWhy:= 'Narrow Parameter Type: no active project -- open the .dproj first (Apply builds it to prove the change).';
    Exit(False);
  end;
  pSpec.FixedArgs:= pBase.FixedArgs + ['--project', pProjectFile];
  if pAllInProject then
  begin
    pSpec.FixedArgs:= pSpec.FixedArgs + ['--all'];
    pSpec.Fields:= nil;
    Exit(True);
  end;
  var Combo: TRefactorField:= Default(TRefactorField);
  Combo.Caption:= 'Parameter';
  Combo.Flag:= '--param';
  Combo.Kind:= rfkCombo;
  Combo.Items:= [''] + pParams;
  Combo.Value:= '';
  pSpec.Fields:= [TRefactorField.Edit('Routine', '--routine', pRoutine, True), Combo];
  Result:= True;
end;

end.
