unit DragLint.Plugin.FormApply;

{ TTOTA (drag-lint 1.61): applies the change set of a `repo write-dfm` dry run to the form OPEN in the designer, in process,
  instead of writing the .dfm on disk and reloading the module. No ToolsAPI here: the designer's root is a plain TComponent
  (a TForm, TFrame or TDataModule of this process), so the console tests drive the same code on a TDataModule.
  DragLint.Plugin.FormApplyOta binds it to the IDE. Spike verdict and the OTA calls: lane TTOTA REPORT-1. }

interface

uses
  System.Classes,
  DragLint.Plugin.FieldSelectModel;

type
  /// <summary>What one in-process step does to the form.</summary>
  TFaStepKind = (fskUpdate, fskInsert, fskDelete);

  /// <summary>One property assignment of a step.</summary>
  TFaProp = record
    /// <summary>Published property; a dotted path reaches a property of a nested object (an update only).</summary>
    Name: string;
    /// <summary>The value. An update: as the engine shows it (the text of a string property as is, else a number, an
    /// identifier or a set). An insert: a one-line DFM literal ('text', 20, True, fkLookup, [pfInKey], qryB).</summary>
    Value: string;
  end;

  /// <summary>One checked change of the plan, as the designer will apply it.</summary>
  TFaStep = record
    /// <summary>Id of the change in its plan.</summary>
    ChangeId: Integer;
    /// <summary>Update, insert or delete.</summary>
    Kind: TFaStepKind;
    /// <summary>Name of the component the step changes, creates or removes.</summary>
    Component: string;
    /// <summary>An insert: the class of the new field.</summary>
    FieldClass: string;
    /// <summary>An update: the one property; an insert: the properties of the new field in DFM order.</summary>
    Props: TArray<TFaProp>;
  end;

  /// <summary>How an in-process apply ended: applied; not tried, the disk path must do it (nothing was changed);
  /// tried and failed (what was changed is rolled back, see the message).</summary>
  TFaOutcome = (faoApplied, faoFallback, faoFailed);

/// <summary>The component a change target names.</summary>
/// <param name="pTarget">`file.dfm Component`, as write-dfm prints it; the file name may hold spaces.</param>
/// <returns>The text after the last space; '' when there is none.</returns>
function TargetComponent(const pTarget: string): string;

/// <summary>Splits the `new` text of a write-dfm insert into the class and the property lines of its DFM block.</summary>
/// <param name="pText">`TClass; Prop = literal; ...` (DfmWritePlan BlockSummary); a ';' inside a quoted string is kept.</param>
/// <param name="pClass">The class.</param>
/// <param name="pProps">The properties in block order.</param>
/// <param name="pReason">Why it cannot be applied in process; '' on success.</param>
/// <returns>False for a line that is no one-line `Name = literal` (a multi-line string, a list, binary data, a nested
/// object).</returns>
function SplitSummary(const pText: string; out pClass: string; out pProps: TArray<TFaProp>; out pReason: string): Boolean;

/// <summary>The in-process steps of the checked, unblocked changes of a write-dfm dry run.</summary>
/// <param name="pPlan">The plan as the dialog left it.</param>
/// <param name="pSteps">The steps in change-id order.</param>
/// <param name="pReason">Why the plan must take the disk path, naming the change; '' on success.</param>
/// <returns>False when one checked change cannot be done in process: an event property (its handler is code in the
/// .pas), an op other than insert / update / delete, a target without a component, an insert that SplitSummary refuses,
/// an update of a component the same plan inserts, or no checked change at all.</returns>
function PlanSteps(const pPlan: TFsPlan; out pSteps: TArray<TFaStep>; out pReason: string): Boolean;

/// <summary>Checks every step against the form WITHOUT changing it.</summary>
/// <param name="pRoot">The form (designer root); must not be nil.</param>
/// <param name="pDataset">The dataset the inserted fields go to (write-dfm --dataset).</param>
/// <param name="pSteps">The steps of PlanSteps.</param>
/// <returns>'' = ApplySteps can run them; else `[id] why` of the first step that cannot: a missing component or
/// property, a value that does not convert, a class that is not registered or is no TField, a name already taken, a
/// dataset that is missing or open, a delete of a control or of a component the form does not own.</returns>
function CheckSteps(pRoot: TComponent; const pDataset: string; const pSteps: TArray<TFaStep>): string;

/// <summary>Applies the steps to the form: updates and inserts in plan order, deletes last.</summary>
/// <param name="pRoot">The form (designer root); must not be nil. New fields are owned by it, as the Fields Editor does.</param>
/// <param name="pDataset">The dataset the inserted fields go to.</param>
/// <param name="pSteps">The steps of PlanSteps.</param>
/// <param name="pMessage">faoFallback: the CheckSteps reason; faoFailed: the error; faoApplied: ''.</param>
/// <returns>faoFallback when CheckSteps refuses (nothing changed); faoFailed when a step raised: every update and
/// insert done so far is undone in reverse order (a delete is never undone: deletes run only after everything else
/// succeeded); faoApplied otherwise.</returns>
/// <remarks>Main thread only. Does not mark the module modified: the OTA caller does (IDesigner.Modified).</remarks>
function ApplySteps(pRoot: TComponent; const pDataset: string; const pSteps: TArray<TFaStep>; out pMessage: string): TFaOutcome;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Rtti,
  System.TypInfo,
  Vcl.Controls;

const
  OP_UPDATE = 'update';
  OP_INSERT = 'insert';
  OP_DELETE = 'delete';
  EVENT_PREFIX = 'On';
  QUOTE = '''';
  NIL_WORD = 'nil';
  MAX_SET_BYTES = SizeOf(Integer);
  { by NAME, so the plugin needs no dbrtl: a design package without it in `requires` must not link Data.DB (W1033) }
  FIELD_BASE = 'TField';
  DATASET_BASE = 'TDataSet';
  PROP_ACTIVE = 'Active';

type
  { Reaches the protected SetParentComponent, as the DFM reader does: for a TField it sets DataSet. }
  TComponentAccess = class(TComponent);

  { One undo entry: a created component, or a property and its value before the step. }
  TFaUndo = record
    Created: TComponent;
    Target: TObject;
    Prop: TRttiProperty;
    Old: TValue;
  end;

function TargetComponent(const pTarget: string): string;
var
  VAt: Integer;
begin
  VAt := LastDelimiter(' ', pTarget);
  Result := if VAt = 0 then '' else Trim(Copy(pTarget, VAt + 1, MaxInt));
end;

{ pText split at ';' outside a quoted string, each piece trimmed. }
function SplitOutsideQuotes(const pText: string): TArray<string>;
var
  VInQuote: Boolean;
  VStart, VI: Integer;
begin
  Result := nil;
  VInQuote := False;
  VStart := 1;
  for VI := 1 to Length(pText) do
    if pText[VI] = QUOTE then
      VInQuote := not VInQuote
    else if (pText[VI] = ';') and not VInQuote then
    begin
      Result := Result + [Trim(Copy(pText, VStart, VI - VStart))];
      VStart := VI + 1;
    end;
  Result := Result + [Trim(Copy(pText, VStart, MaxInt))];
end;

{ A one-line DFM value: not the opener of a list, a collection or binary data, not continued on the next line. }
function IsOneLineLiteral(const pValue: string): Boolean;
begin
  Result := (pValue <> '') and not CharInSet(pValue[1], ['(', '<', '{']) and not pValue.EndsWith('+');
end;

function SplitSummary(const pText: string; out pClass: string; out pProps: TArray<TFaProp>; out pReason: string): Boolean;
var
  VPieces: TArray<string>;
  VI, VEq: Integer;
  VProp: TFaProp;
begin
  pProps := nil;
  pReason := '';
  VPieces := SplitOutsideQuotes(pText);
  pClass := VPieces[0];
  if not IsValidIdent(pClass) then
    pReason := 'no class in "' + pText + '"';
  for VI := 1 to High(VPieces) do
  begin
    if pReason <> '' then
      Break;
    VEq := Pos('=', VPieces[VI]);
    VProp.Name := Trim(Copy(VPieces[VI], 1, VEq - 1));
    VProp.Value := Trim(Copy(VPieces[VI], VEq + 1, MaxInt));
    if (VEq = 0) or not IsValidIdent(VProp.Name, True) or not IsOneLineLiteral(VProp.Value) then
      pReason := 'not a one-line property: "' + VPieces[VI] + '"'
    else
      pProps := pProps + [VProp];
  end;
  Result := pReason = '';
  if not Result then
    pProps := nil;
end;

function IsEventName(const pProp: string): Boolean;
begin
  Result := (Length(pProp) > Length(EVENT_PREFIX)) and pProp.StartsWith(EVENT_PREFIX) and
    CharInSet(pProp[Length(EVENT_PREFIX) + 1], ['A'..'Z']);
end;

{ The step of one checked change; '' or why it takes the disk path. }
function StepOf(const pChange: TFsChange; const pInserted: TArray<string>; out pStep: TFaStep): string;
var
  VProp: TFaProp;
  VName: string;
begin
  pStep := Default(TFaStep);
  pStep.ChangeId := pChange.Id;
  pStep.Component := TargetComponent(pChange.Target);
  Result := '';
  if pStep.Component = '' then
    Result := 'no component in "' + pChange.Target + '"'
  else if pChange.Op = OP_UPDATE then
  begin
    pStep.Kind := fskUpdate;
    VProp.Name := pChange.Prop;
    VProp.Value := pChange.NewText;
    pStep.Props := [VProp];
    for VName in pInserted do
      if SameText(VName, pStep.Component) then
        Result := 'updates ' + pStep.Component + ', which the same plan inserts';
  end
  else if pChange.Op = OP_INSERT then
  begin
    pStep.Kind := fskInsert;
    SplitSummary(pChange.NewText, pStep.FieldClass, pStep.Props, Result);
  end
  else if pChange.Op = OP_DELETE then
    pStep.Kind := fskDelete
  else
    Result := 'op "' + pChange.Op + '" is not done in process';
  for VProp in pStep.Props do
    if Result <> '' then
      Break
    else if VProp.Name = '' then
      Result := 'no property'
    else if IsEventName(VProp.Name) then
      Result := VProp.Name + ' is an event: its handler is code in the .pas';
end;

function PlanSteps(const pPlan: TFsPlan; out pSteps: TArray<TFaStep>; out pReason: string): Boolean;
var
  VChange: TFsChange;
  VStep: TFaStep;
  VInserted: TArray<string>;
begin
  pSteps := nil;
  pReason := '';
  VInserted := nil;
  for VChange in pPlan.Changes do
  begin
    if not VChange.Checked or (VChange.Blocked <> '') then
      Continue;
    pReason := StepOf(VChange, VInserted, VStep);
    if pReason <> '' then
    begin
      pReason := Format('[%d] %s', [VChange.Id, pReason]);
      Break;
    end;
    if VStep.Kind = fskInsert then
      VInserted := VInserted + [VStep.Component];
    pSteps := pSteps + [VStep];
  end;
  if (pReason = '') and (pSteps = nil) then
    pReason := 'no checked change';
  Result := pReason = '';
  if not Result then
    pSteps := nil;
end;

{ ---- values ---- }

{ Appends the decoded DFM string literal pText to pOut: quoted runs ('' = one quote) and #nnn characters. }
function DecodeInto(const pText: string; pOut: TStringBuilder): Boolean;
var
  VI, VStart, VCode: Integer;
begin
  VI := 1;
  Result := (pText <> '') and CharInSet(pText[1], [QUOTE, '#']);
  while Result and (VI <= Length(pText)) do
    if pText[VI] = QUOTE then
    begin
      Inc(VI);
      while (VI <= Length(pText)) and not ((pText[VI] = QUOTE) and ((VI = Length(pText)) or (pText[VI + 1] <> QUOTE))) do
      begin
        pOut.Append(pText[VI]);
        Inc(VI, if pText[VI] = QUOTE then 2 else 1);
      end;
      Result := VI <= Length(pText);
      Inc(VI);
    end
    else if pText[VI] = '#' then
    begin
      VStart := VI + 1;
      Inc(VI);
      while (VI <= Length(pText)) and CharInSet(pText[VI], ['0'..'9']) do
        Inc(VI);
      Result := TryStrToInt(Copy(pText, VStart, VI - VStart), VCode);
      if Result then
        pOut.Append(Char(VCode));
    end
    else
      Result := False;
end;

{ A DFM string literal decoded; False when pText is not one. }
function DecodeString(const pText: string; out pValue: string): Boolean;
var
  VOut: TStringBuilder;
begin
  VOut := TStringBuilder.Create;
  try
    Result := DecodeInto(pText, VOut);
    pValue := VOut.ToString;
  finally
    VOut.Free;
  end;
end;

function FloatValue(pType: PTypeInfo; const pText: string; out pValue: TValue): Boolean;
var
  VFloat: Extended;
begin
  pValue := TValue.Empty;
  Result := TryStrToFloat(pText, VFloat, TFormatSettings.Invariant);
  if Result then
    case GetTypeData(pType).FloatType of
      System.TypInfo.ftSingle: pValue := TValue.From<Single>(VFloat);
      System.TypInfo.ftDouble: pValue := TValue.From<Double>(VFloat);
      System.TypInfo.ftCurr: pValue := TValue.From<Currency>(VFloat);
    else
      pValue := TValue.From<Extended>(VFloat);
    end;
  if Result then
    pValue := pValue.Cast(pType);
end;

function SetOfText(pProp: TRttiProperty; const pText: string; out pValue: TValue): Boolean;
var
  VBits: Integer;
begin
  pValue := TValue.Empty;
  Result := (pProp.PropertyType.TypeSize <= MAX_SET_BYTES) and pText.StartsWith('[') and pText.EndsWith(']');
  if not Result then
    Exit;
  try
    VBits := StringToSet(pProp.PropertyType.Handle, pText);
  except
    on EPropertyConvertError do
      Exit(False);
  end;
  TValue.Make(@VBits, pProp.PropertyType.Handle, pValue);
end;

function ReferenceValue(pRoot: TComponent; pProp: TRttiProperty; const pText: string; out pValue: TValue; out pReason: string): Boolean;
var
  VFound: TComponent;
  VWant: TClass;
begin
  pValue := TValue.Empty;
  pReason := '';
  VWant := TRttiInstanceType(pProp.PropertyType).MetaclassType;
  if SameText(pText, NIL_WORD) then
  begin
    TValue.Make(nil, pProp.PropertyType.Handle, pValue);
    Exit(True);
  end;
  VFound := if IsValidIdent(pText) then pRoot.FindComponent(pText) else nil;
  Result := (VFound <> nil) and VFound.InheritsFrom(VWant);
  if Result then
    pValue := TValue.From<TObject>(VFound).Cast(pProp.PropertyType.Handle)
  else
    pReason := pText + ' is no ' + VWant.ClassName + ' of the form';
end;

{ pText as a value of pProp. pLiteral: pText is a DFM literal (an insert), else the raw value of an update. }
function ToValue(pRoot: TComponent; pProp: TRttiProperty; const pText: string; pLiteral: Boolean; out pValue: TValue;
  out pReason: string): Boolean;
var
  VText: string;
  VIsString: Boolean;
  VInt: Int64;
  VOrd: Integer;
  VType: PTypeInfo;
begin
  pReason := '';
  pValue := TValue.Empty;
  VType := pProp.PropertyType.Handle;
  VIsString := pLiteral and DecodeString(pText, VText);
  if not VIsString then
    VText := pText;
  if pLiteral and not VIsString and (VText <> '') and CharInSet(VText[1], [QUOTE, '#']) then
    Result := False
  else if pProp.PropertyType.TypeKind in [tkUString, tkWString, tkLString, tkString] then
  begin
    Result := VIsString or not pLiteral;
    if Result then
      pValue := TValue.From<string>(VText).Cast(VType);
  end
  else if VIsString then
    Result := False
  else
    case pProp.PropertyType.TypeKind of
      tkInteger, tkInt64:
      begin
        Result := TryStrToInt64(VText, VInt);
        if Result then
          pValue := TValue.FromOrdinal(VType, VInt);
      end;
      tkEnumeration:
      begin
        VOrd := if IsValidIdent(VText) then GetEnumValue(VType, VText) else -1;
        Result := VOrd >= 0;
        if Result then
          pValue := TValue.FromOrdinal(VType, VOrd);
      end;
      tkFloat: Result := FloatValue(VType, VText, pValue);
      tkSet: Result := SetOfText(pProp, VText, pValue);
      tkClass: Result := pProp.PropertyType.IsInstance and
        TRttiInstanceType(pProp.PropertyType).MetaclassType.InheritsFrom(TComponent) and
        ReferenceValue(pRoot, pProp, VText, pValue, pReason);
    else
      Result := False;
    end;
  if not Result and (pReason = '') then
    pReason := Format('"%s" is no value of %s (%s)', [pText, pProp.Name, pProp.PropertyType.Name]);
end;

{ ---- properties ---- }

function PublishedProp(pContext: TRttiContext; pClass: TClass; const pName: string): TRttiProperty;
begin
  Result := pContext.GetType(pClass).GetProperty(pName);
  if (Result <> nil) and ((Result.Visibility <> mvPublished) or not Result.IsWritable) then
    Result := nil;
end;

{ The object and property a dotted path names, from pInstance; False with pReason when there is none. }
function ResolveProp(pContext: TRttiContext; pInstance: TObject; const pPath: string; out pTarget: TObject;
  out pProp: TRttiProperty; out pReason: string): Boolean;
var
  VParts: TArray<string>;
  VI: Integer;
  VStep: TRttiProperty;
begin
  pTarget := pInstance;
  pProp := nil;
  pReason := '';
  VParts := pPath.Split(['.']);
  for VI := 0 to High(VParts) - 1 do
  begin
    VStep := pContext.GetType(pTarget.ClassType).GetProperty(VParts[VI]);
    pTarget := if (VStep = nil) or (VStep.Visibility <> mvPublished) or (VStep.PropertyType.TypeKind <> tkClass) then nil
      else VStep.GetValue(pTarget).AsObject;
    if pTarget = nil then
      Break;
  end;
  if (pTarget <> nil) and (Length(VParts) > 0) then
    pProp := PublishedProp(pContext, pTarget.ClassType, VParts[High(VParts)]);
  Result := pProp <> nil;
  if not Result then
    pReason := Format('%s has no published, writable property %s', [pInstance.ClassName, pPath]);
end;

{ ---- check ---- }

{ pClass is or descends from the class named pBase. }
function DescendsFrom(pClass: TClass; const pBase: string): Boolean;
begin
  Result := False;
  while (pClass <> nil) and not Result do
  begin
    Result := SameText(pClass.ClassName, pBase);
    pClass := pClass.ClassParent;
  end;
end;

function FieldClassOf(const pName: string; out pReason: string): TComponentClass;
var
  VClass: TPersistentClass;
begin
  Result := nil;
  pReason := '';
  VClass := GetClass(pName);
  if VClass = nil then
    pReason := 'class ' + pName + ' is not registered'
  else if not DescendsFrom(VClass, FIELD_BASE) then
    pReason := pName + ' is no ' + FIELD_BASE
  else
    Result := TComponentClass(VClass);
end;

function DatasetOf(pContext: TRttiContext; pRoot: TComponent; const pDataset: string; out pReason: string): TComponent;
var
  VActive: TRttiProperty;
begin
  pReason := '';
  Result := pRoot.FindComponent(pDataset);
  VActive := if Result = nil then nil else pContext.GetType(Result.ClassType).GetProperty(PROP_ACTIVE);
  if (Result = nil) or not DescendsFrom(Result.ClassType, DATASET_BASE) or (VActive = nil) then
  begin
    pReason := 'no dataset ' + pDataset + ' on the form';
    Result := nil;
  end
  else if VActive.GetValue(Result).AsBoolean then
  begin
    pReason := pDataset + ' is open in the designer: a field cannot be added to an open dataset';
    Result := nil;
  end;
end;

function CheckUpdate(pContext: TRttiContext; pRoot: TComponent; const pStep: TFaStep): string;
var
  VComponent: TComponent;
  VTarget: TObject;
  VProp: TRttiProperty;
  VValue: TValue;
begin
  Result := '';
  VComponent := pRoot.FindComponent(pStep.Component);
  if VComponent = nil then
    Exit('no component ' + pStep.Component);
  if ResolveProp(pContext, VComponent, pStep.Props[0].Name, VTarget, VProp, Result) then
    ToValue(pRoot, VProp, pStep.Props[0].Value, False, VValue, Result);
end;

function CheckInsert(pContext: TRttiContext; pRoot: TComponent; const pStep: TFaStep): string;
var
  VClass: TComponentClass;
  VFaProp: TFaProp;
  VProp: TRttiProperty;
  VValue: TValue;
begin
  Result := '';
  if not IsValidIdent(pStep.Component) then
    Exit(pStep.Component + ' is no component name');
  if pRoot.FindComponent(pStep.Component) <> nil then
    Exit('the form already has a component ' + pStep.Component);
  VClass := FieldClassOf(pStep.FieldClass, Result);
  if VClass = nil then
    Exit;
  for VFaProp in pStep.Props do
  begin
    VProp := if not VFaProp.Name.Contains('.') then PublishedProp(pContext, VClass, VFaProp.Name) else nil;
    if VProp = nil then
      Exit(Format('%s has no published, writable property %s', [VClass.ClassName, VFaProp.Name]));
    if not ToValue(pRoot, VProp, VFaProp.Value, True, VValue, Result) then
      Exit;
  end;
end;

function CheckDelete(pRoot: TComponent; const pStep: TFaStep): string;
var
  VComponent: TComponent;
begin
  Result := '';
  VComponent := pRoot.FindComponent(pStep.Component);
  if VComponent = nil then
    Result := 'no component ' + pStep.Component
  else if VComponent is TControl then
    Result := pStep.Component + ' is a control: removing it is left to the disk path'
  else if VComponent.Owner <> pRoot then
    Result := pStep.Component + ' is not owned by the form';
end;

function CheckWith(pContext: TRttiContext; pRoot: TComponent; const pDataset: string; const pSteps: TArray<TFaStep>): string;
var
  VStep: TFaStep;
  VInserted, VDeleted: TArray<string>;
begin
  Result := '';
  VInserted := nil;
  VDeleted := nil;
  for VStep in pSteps do
  begin
    case VStep.Kind of
      fskUpdate: Result := CheckUpdate(pContext, pRoot, VStep);
      fskInsert:
      begin
        Result := CheckInsert(pContext, pRoot, VStep);
        if (Result = '') and (IndexText(VStep.Component, VInserted) >= 0) then
          Result := VStep.Component + ' is inserted twice';
        if Result = '' then
          DatasetOf(pContext, pRoot, pDataset, Result);
        VInserted := VInserted + [VStep.Component];
      end;
      fskDelete:
      begin
        Result := CheckDelete(pRoot, VStep);
        if (Result = '') and (IndexText(VStep.Component, VDeleted) >= 0) then
          Result := VStep.Component + ' is deleted twice';
        VDeleted := VDeleted + [VStep.Component];
      end;
    end;
    if Result <> '' then
      Exit(Format('[%d] %s', [VStep.ChangeId, Result]));
  end;
end;

function CheckSteps(pRoot: TComponent; const pDataset: string; const pSteps: TArray<TFaStep>): string;
var
  VContext: TRttiContext;
begin
  VContext := TRttiContext.Create;
  try
    Result := CheckWith(VContext, pRoot, pDataset, pSteps);
  finally
    VContext.Free;
  end;
end;

{ ---- apply ---- }

{ Undoes pUndo in reverse order; '' or what could not be undone (each entry is tried). }
function Rollback(const pUndo: TArray<TFaUndo>): string;
var
  VI: Integer;
begin
  Result := '';
  for VI := High(pUndo) downto 0 do
    try
      if pUndo[VI].Created <> nil then
        pUndo[VI].Created.Free
      else
        pUndo[VI].Prop.SetValue(pUndo[VI].Target, pUndo[VI].Old);
    except
      on E: Exception do
        Result := Result + '; undo failed: ' + E.Message;
    end;
end;

procedure SetProp(pContext: TRttiContext; pRoot: TComponent; pInstance: TObject; const pProp: TFaProp; pLiteral: Boolean;
  var pUndo: TArray<TFaUndo>);
var
  VTarget: TObject;
  VProp: TRttiProperty;
  VValue: TValue;
  VReason: string;
  VUndo: TFaUndo;
begin
  if not (ResolveProp(pContext, pInstance, pProp.Name, VTarget, VProp, VReason) and
    ToValue(pRoot, VProp, pProp.Value, pLiteral, VValue, VReason)) then
    raise EConvertError.Create(VReason);
  VUndo := Default(TFaUndo);
  VUndo.Target := VTarget;
  VUndo.Prop := VProp;
  VUndo.Old := VProp.GetValue(VTarget);
  VProp.SetValue(VTarget, VValue);
  pUndo := pUndo + [VUndo];
end;

procedure InsertField(pContext: TRttiContext; pRoot, pDataset: TComponent; const pStep: TFaStep;
  var pUndo: TArray<TFaUndo>);
var
  VReason: string;
  VUndo: TFaUndo;
  VFaProp: TFaProp;
  VField: TComponent;
begin
  VField := FieldClassOf(pStep.FieldClass, VReason).Create(pRoot);
  VUndo := Default(TFaUndo);
  VUndo.Created := VField;
  pUndo := pUndo + [VUndo];
  VField.Name := pStep.Component;
  for VFaProp in pStep.Props do
    SetProp(pContext, pRoot, VField, VFaProp, True, pUndo);
  TComponentAccess(VField).SetParentComponent(pDataset);
end;

{ ApplySteps after the check passed; pContext owns the TRttiProperty objects of the undo entries. }
function ApplyChecked(pContext: TRttiContext; pRoot: TComponent; const pDataset: string; const pSteps: TArray<TFaStep>;
  out pMessage: string): TFaOutcome;
var
  VUndo: TArray<TFaUndo>;
  VStep: TFaStep;
  VCurrent: Integer;
  VReason: string;
  VDoomed: TComponent;
begin
  pMessage := '';
  VUndo := nil;
  VCurrent := 0;
  try
    for VStep in pSteps do
    begin
      VCurrent := VStep.ChangeId;
      if VStep.Kind = fskUpdate then
        SetProp(pContext, pRoot, pRoot.FindComponent(VStep.Component), VStep.Props[0], False, VUndo)
      else if VStep.Kind = fskInsert then
        InsertField(pContext, pRoot, DatasetOf(pContext, pRoot, pDataset, VReason), VStep, VUndo);
    end;
  except
    on E: Exception do
    begin
      pMessage := Format('[%d] %s: %s; the changes before it are undone', [VCurrent, E.ClassName, E.Message]) + Rollback(VUndo);
      Exit(faoFailed);
    end;
  end;
  try
    for VStep in pSteps do
      if VStep.Kind = fskDelete then
      begin
        VCurrent := VStep.ChangeId;
        VDoomed := pRoot.FindComponent(VStep.Component);
        if VDoomed <> nil then
          VDoomed.Free;
      end;
  except
    on E: Exception do
    begin
      pMessage := Format('[%d] %s: %s; the form is partly changed: revert it', [VCurrent, E.ClassName, E.Message]);
      Exit(faoFailed);
    end;
  end;
  Result := faoApplied;
end;

function ApplySteps(pRoot: TComponent; const pDataset: string; const pSteps: TArray<TFaStep>; out pMessage: string): TFaOutcome;
var
  VContext: TRttiContext;
begin
  VContext := TRttiContext.Create;
  try
    pMessage := CheckWith(VContext, pRoot, pDataset, pSteps);
    Result := if pMessage <> '' then faoFallback else ApplyChecked(VContext, pRoot, pDataset, pSteps, pMessage);
  finally
    VContext.Free;
  end;
end;

end.
