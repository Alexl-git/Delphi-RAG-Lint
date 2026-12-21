unit DragLint.Plugin.DmSplitSpec;

{ Pure part of the Split Data Module command (2.2 row D10): the dialog fields, the plan reader that fills the part
  picker, and the argument composer. No ToolsAPI and no VCL, so DLTester links it; the command unit
  DragLint.Plugin.Cmd.DmSplit holds the IDE glue. }

interface

uses
  System.SysUtils,
  DragLint.Plugin.RefactorDialogModel;

const
  /// <summary>The engine verb of the command (the sub-verb 'split' is the first fixed argument).</summary>
  DM_SPLIT_VERB = 'datamodule';
  /// <summary>The command as the user knows it; names it in the dialog title and the unsaved-buffer refusal.</summary>
  DM_SPLIT_WHAT = 'Split Data Module';
  /// <summary>The menu caption under drag-lint > Refactor.</summary>
  DM_SPLIT_CAPTION = 'Split Data Module...';
  /// <summary>The default --threshold (the engine's own default).</summary>
  DM_SPLIT_DEFAULT_THRESHOLD = '0.5';

type
  /// <summary>What the dialog needs from `datamodule split --plan --json`.</summary>
  /// <remarks>Value type, no ownership.</remarks>
  TDmSplitPlanInfo = record
    /// <summary>True when the document was read (a refused plan is still a read document).</summary>
    Read: Boolean;
    /// <summary>The plan's `ok`: no refusal and at least two parts.</summary>
    Ok: Boolean;
    /// <summary>The picker rows, one per part: '1: PartName (3 components)'.</summary>
    Parts: TArray<string>;
    /// <summary>The first refusal as 'code: detail' ('' when the plan has none); shown as the dialog's banner.</summary>
    Refusal: string;
  end;

  /// <summary>Reads the plan JSON of one module (the engine call is the caller's; a stub in tests).</summary>
  /// <param name="pModule">The module to plan.</param>
  /// <param name="pDone">Receives the read plan (Read = False when the run failed); may run later, on the main thread.</param>
  TDmSplitPlanRunner = reference to procedure(const pModule: string; const pDone: TProc<TDmSplitPlanInfo>);

/// <summary>The fields of the dialog: Module (positional), Threshold (--threshold) and the Part combo (--part).</summary>
/// <param name="pModule">The module to pre-fill ('' when the active file is not a form).</param>
/// <param name="pThreshold">The threshold to pre-fill (DM_SPLIT_DEFAULT_THRESHOLD).</param>
/// <param name="pParts">The part picker rows (ReadSplitPlan); empty before a plan was read.</param>
/// <returns>The fields in the order shown. Module and Part are required; nothing is pre-selected in the picker.</returns>
function DmSplitFields(const pModule, pThreshold: string; const pParts: TArray<string>): TArray<TRefactorField>;

/// <summary>Reads the output of `datamodule split --plan --json`.</summary>
/// <param name="pJson">The engine output (exit code 1 for a refused plan still prints the document).</param>
/// <returns>Read = False when pJson is not a plan document; else the picker rows, Ok and the first refusal.</returns>
function ReadSplitPlan(const pJson: string): TDmSplitPlanInfo;

/// <summary>The part number a picker row stands for.</summary>
/// <param name="pRow">A row of ReadSplitPlan.Parts, or a bare number.</param>
/// <returns>The number (from 1); 0 when pRow does not start with one.</returns>
function PartNumberOfRow(const pRow: string): Integer;  // dl:ok unused-public-symbol@1efe -- test seam: v220d10 pins the row-to-number rule

/// <summary>Builds the Compose callback of the dialog: `Module --part N --threshold T --project P --db D`.</summary>
/// <param name="pProject">The active .dproj; the verb edits it, so an empty one is a banner, never a run.</param>
/// <param name="pDb">The project database.</param>
/// <returns>A TRefactorCompose over the field values of DmSplitFields (module, threshold, part).</returns>
function DmSplitCompose(const pProject, pDb: string): TRefactorCompose;

/// <summary>Builds the OnRefresh hook of the dialog: when the Module field changes the plan is run again for the new
/// module, then the Part picker and the banner are refilled from it.</summary>
/// <param name="pPlan">Runs datamodule split MODULE --plan --json (DragLint.Plugin.Cmd.DmSplit; a stub in tests).</param>
/// <returns>A TRefactorRefresh: Part picker = the new plan's rows (empty when it has none or was not read), banner = its
/// first refusal, else a line naming the module that has no plan.</returns>
/// <remarks>The Part field is the third field (DmSplitFields); its pick is cleared, so the old preview goes stale.</remarks>
function DmSplitRefresh(const pPlan: TDmSplitPlanRunner): TRefactorRefresh;

implementation

uses
  System.JSON;

const
  { Module, Threshold, Part (DmSplitFields) }
  FIELD_COUNT = 3;
  { the Part combo }
  PART_FIELD_INDEX = 2;

function DmSplitFields(const pModule, pThreshold: string; const pParts: TArray<string>): TArray<TRefactorField>;
begin
  var Part: TRefactorField:= TRefactorField.Edit('Part', '--part', '', True);
  Part.Kind:= rfkCombo;
  Part.Items:= pParts;
  var Module: TRefactorField:= TRefactorField.Edit('Module', '', pModule, True);
  Module.RefreshOnChange:= True;
  Result:= [Module, TRefactorField.Edit('Threshold (0..1)', '--threshold',
    pThreshold, False), Part];
end;

function PartNumberOfRow(const pRow: string): Integer;
begin
  var Row: string:= pRow.Trim;
  var Len: Integer:= 0;
  while (Len < Row.Length) and CharInSet(Row[Len + 1], ['0'..'9']) do Inc(Len);
  Result:= StrToIntDef(Row.Substring(0, Len), 0);
end;

function ReadSplitPlan(const pJson: string): TDmSplitPlanInfo;
begin
  Result:= Default(TDmSplitPlanInfo);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if Doc is not TJSONObject then Exit;
    var Obj: TJSONObject:= TJSONObject(Doc);
    var Parts: TJSONArray;
    if not Obj.TryGetValue<TJSONArray>('parts', Parts) then Exit;
    Result.Read:= True;
    Result.Ok:= Obj.GetValue<Boolean>('ok', False);
    for var P: TJSONValue in Parts do
      if P is TJSONObject then
      begin
        var Comps: TJSONArray;
        var N: Integer:= 0;
        if TJSONObject(P).TryGetValue<TJSONArray>('components', Comps) then N:= Comps.Count;
        Result.Parts:= Result.Parts + [Format('%d: %s (%d components)', [TJSONObject(P).GetValue<Integer>('index', 0),
          TJSONObject(P).GetValue<string>('name', ''), N])];
      end;
    var Refusals: TJSONArray;
    if Obj.TryGetValue<TJSONArray>('refusals', Refusals) and (Refusals.Count > 0) and (Refusals.Items[0] is TJSONObject) then
      Result.Refusal:= Format('%s: %s', [TJSONObject(Refusals.Items[0]).GetValue<string>('code', ''),
        TJSONObject(Refusals.Items[0]).GetValue<string>('detail', '')]);
  finally
    Doc.Free;
  end;
end;

function DmSplitRefresh(const pPlan: TDmSplitPlanRunner): TRefactorRefresh;
begin
  Result:=
    procedure(const pValues: TArray<string>; const pDone: TRefactorRefreshDone)
    begin
      var Module: string:= if Length(pValues) > 0 then pValues[0].Trim else '';
      if Module = '' then
      begin
        pDone(PART_FIELD_INDEX, nil, 'Enter the module name.');
        Exit;
      end;
      pPlan(Module,
        procedure(pInfo: TDmSplitPlanInfo)
        begin
          pDone(PART_FIELD_INDEX, pInfo.Parts, if pInfo.Refusal <> '' then pInfo.Refusal
            else if Length(pInfo.Parts) = 0 then 'No plan for "' + Module + '" in the project index.' else '');
        end);
    end;
end;

function DmSplitCompose(const pProject, pDb: string): TRefactorCompose;
begin
  Result:=
    function(const pValues: TArray<string>; out pArgs: TArray<string>): string
    begin
      pArgs:= nil;
      if pProject = '' then Exit('Split Data Module: no active project (the .dpr and .dproj are edited).');
      if Length(pValues) < FIELD_COUNT then Exit('Split Data Module: the fields are incomplete.');
      var Part: Integer:= PartNumberOfRow(pValues[2]);
      if Part < 1 then Exit('Pick a part first (the list comes from the plan of the module).');
      if pValues[0].Trim = '' then Exit('Enter the module name.');
      pArgs:= [pValues[0].Trim, '--part', IntToStr(Part), '--project', pProject, '--db', pDb];
      if pValues[1].Trim <> '' then pArgs:= pArgs + ['--threshold', pValues[1].Trim];
      Result:= '';
    end;
end;

end.
