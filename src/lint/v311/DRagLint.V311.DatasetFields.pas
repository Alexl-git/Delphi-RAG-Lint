unit DRagLint.V311.DatasetFields;

{ dataset-field-unknown, over the fields a form file gives a dataset (the ones the Fields Editor writes, called persistent fields):
  `Orders.FieldByName('CUSTID')`, and the form lists the fields of Orders without a CUSTID. As soon as a dataset has
  persistent fields it has only these, so the call raises EDatabaseError "Field 'CUSTID' not found".

  PROOF. The form is found by the class of the method, or by the name of the form or data module in front of the dataset, and only one form of the
  project has that name. SILENT for a form that inherits from another form, for a dataset whose AutoCreateMode adds the missing fields, for a dataset
  whose fields the code creates or clears, for FindField (it answers nil), and for a local variable of that name. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Query.Flow.Scope
  ;

const
  /// <summary>Rule id: FieldByName of a field the dataset does not have.</summary>
  RULE_UNKNOWN_FIELD = 'dataset-field-unknown';

/// <summary>Checks field accesses against the fields in the form files.</summary>
/// <param name="AScope">Types and names of the project.</param>
/// <returns>One finding per access.</returns>
function UnknownFieldFindings(AScope: TFlowScope): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , DRagLint.Core.Encoding
  , DRagLint.V270.CallPaths
  ;

const
  FIELD_END = 'Field';
  KIND_INHERITED = 'inherited';
  SHAPE_BY_NAME = 'byname';
  SELF_DOT = 'self.';
  SEVERITY = 'warning';
  SQL_OBJECTS =
    'SELECT o.file_id, f.path, o.ordinal, o.name, o.class_name, COALESCE(o.parent_name, ''''), COALESCE(o.obj_kind, ''''), ' +
    'COALESCE((SELECT p.value_text FROM dfm_properties p WHERE p.file_id = o.file_id AND p.object_ordinal = o.ordinal AND p.parent = -1 AND ' +
    'p.name = ''FieldName''), ''''), ' +
    'EXISTS (SELECT 1 FROM dfm_properties p WHERE p.file_id = o.file_id AND p.object_ordinal = o.ordinal AND p.name LIKE ''%AutoCreateMode'') ' +
    'FROM dfm_objects o JOIN files f ON f.id = o.file_id ORDER BY o.file_id, o.start_line, o.ordinal';
  SQL_ACCESSES =
    'SELECT f.path, a.line, a.col, a.shape, a.dataset_text, COALESCE(a.field_name, ''''), ' +
    'a.root_kind, COALESCE(c.name, ''''), s.qualified_name FROM ds_field_accesses a JOIN files f ON f.id = a.file_id ' +
    'JOIN symbols s ON s.id = a.symbol_id LEFT JOIN symbols c ON c.id = s.parent_id AND c.kind = ''class'' ' +
    'WHERE a.name_kind = ''literal'' ORDER BY f.path, a.line, a.col';
  MSG_UNKNOWN = '%s has %d fields in %s, and none is called %s: FieldByName raises EDatabaseError. Correct the name, or add the field in the Fields Editor';

type
  TFormDataset = class
  public
    Fields: TDictionary<string, string>;  { name of the field -> its class }
    IsOpen: Boolean;  { more fields can come in }
    constructor Create;
    destructor Destroy; override;
  end;

  TFormRow = class
  public
    Path, ClassName, Name: string;
    IsOut: Boolean;  { inherits from another form, or two forms have the name }
    Components: TDictionary<string, string>;  { component -> class }
    Datasets: TObjectDictionary<string, TFormDataset>;  { the datasets with fields }
    constructor Create;
    destructor Destroy; override;
  end;

  TAccess = record
    Path: string;
    Line, Col: Integer;
    Shape, Dataset, FieldName, RootKind, ClassName, Routine: string;
  end;

  TFieldRun = class
  strict private
    FScope: TFlowScope;
    FForms: TObjectList<TFormRow>;
    FByClass, FByName: TDictionary<string, TFormRow>;
    FCode: TDictionary<string, string>;
    FFound: TList<TLintFinding>;
    procedure Load;
    function CodeOf(const APath: string): string;
    function PlaceOf(const AAccess: TAccess; const AText: string; out AForm: TFormRow; out AName: string): Boolean;
    function ChangesFields(AForm: TFormRow; const AAccess: TAccess; const ADataset: string): Boolean;
    procedure Add(const AAccess: TAccess; const ARule, AMessage: string);
    procedure Look(const AAccess: TAccess);
  public
    constructor Create(AScope: TFlowScope);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TFormDataset.Create;
begin
  inherited Create;
  Fields:= TDictionary<string, string>.Create;
end;

destructor TFormDataset.Destroy;
begin
  Fields.Free;
  inherited Destroy;
end;

constructor TFormRow.Create;
begin
  inherited Create;
  Components:= TDictionary<string, string>.Create;
  Datasets:= TObjectDictionary<string, TFormDataset>.Create([doOwnsValues]);
end;

destructor TFormRow.Destroy;
begin
  Datasets.Free;
  Components.Free;
  inherited Destroy;
end;

{ ---------- TFieldRun ---------- }

constructor TFieldRun.Create(AScope: TFlowScope);
begin
  inherited Create;
  FScope:= AScope;
  FForms:= TObjectList<TFormRow>.Create;
  FByClass:= TDictionary<string, TFormRow>.Create;
  FByName:= TDictionary<string, TFormRow>.Create;
  FCode:= TDictionary<string, string>.Create;
  FFound:= TList<TLintFinding>.Create;
end;

destructor TFieldRun.Destroy;
begin
  FFound.Free;
  FCode.Free;
  FByName.Free;
  FByClass.Free;
  FForms.Free;
  inherited Destroy;
end;

{ Two forms of one name: nobody knows which one is meant. }
procedure AddForm(AForm: TFormRow; AIndex: TDictionary<string, TFormRow>; const AKey: string);
var
  LOther: TFormRow;
begin
  if AIndex.TryGetValue(AKey, LOther) then
  begin
    LOther.IsOut:= True;
    AForm.IsOut:= True;
  end
  else AIndex.Add(AKey, AForm);
end;

procedure TFieldRun.Load;
var
  LForm: TFormRow;
  LFile: string;
begin
  LForm:= nil;
  LFile:= '';
  PathQuery(FScope.Paths.Ctx, SQL_OBJECTS,
    procedure(ARow: TArray<string>)
    var
      LDataset: TFormDataset;
    begin
      var LName: string:= LowerCase(ARow[3]);
      if ARow[0] <> LFile then
      begin
        LFile:= ARow[0];
        LForm:= TFormRow.Create;
        FForms.Add(LForm);
        LForm.Path:= ARow[1];
        LForm.Name:= LName;
        LForm.ClassName:= LowerCase(ARow[4]);
        LForm.IsOut:= SameText(ARow[6], KIND_INHERITED);
        AddForm(LForm, FByClass, LForm.ClassName);
        AddForm(LForm, FByName, LForm.Name);
        Exit;
      end;
      LForm.Components.AddOrSetValue(LName, ARow[4]);
      if ARow[8] <> '0' then
      begin
        if not LForm.Datasets.TryGetValue(LName, LDataset) then
        begin
          LDataset:= TFormDataset.Create;
          LForm.Datasets.Add(LName, LDataset);
        end;
        LDataset.IsOpen:= True;
      end;
      var LField: string:= LowerCase(ARow[7].DeQuotedString);
      if (LField = '') or not EndsText(FIELD_END, ARow[4]) or (ARow[5] = '') then Exit;
      if not LForm.Datasets.TryGetValue(LowerCase(ARow[5]), LDataset) then
      begin
        LDataset:= TFormDataset.Create;
        LForm.Datasets.Add(LowerCase(ARow[5]), LDataset);
      end;
      LDataset.Fields.AddOrSetValue(LField, ARow[4]);
    end);
end;

{ The unit in lower case without blanks. }
function TFieldRun.CodeOf(const APath: string): string;
begin
  if FCode.TryGetValue(APath, Result) then Exit;
  Result:= LowerCase(ReadSourceFileText(APath)).Replace(' ', '');
  FCode.Add(APath, Result);
end;

{ The form and the component that AText names, as seen from the access: `Orders`, `Self.Orders`, `DM.Orders`. }
function TFieldRun.PlaceOf(const AAccess: TAccess; const AText: string; out AForm: TFormRow; out AName: string): Boolean;
begin
  Result:= False;
  AForm:= nil;
  if MatchText(AAccess.RootKind, ['local', 'param', 'with']) or (AText = '') then Exit;
  AName:= LowerCase(AText);
  if AName.StartsWith(SELF_DOT) then AName:= AName.Substring(Length(SELF_DOT));
  var LParts: TArray<string>:= AName.Split(['.']);
  case Length(LParts) of
    1: Result:= FByClass.TryGetValue(LowerCase(AAccess.ClassName), AForm);
    2:
      begin
        AName:= LParts[1];
        Result:= FByName.TryGetValue(LParts[0], AForm);
      end;
  end;
  Result:= Result and not AForm.IsOut and AForm.Components.ContainsKey(AName);
end;

{ The unit of the form or of the access makes or removes fields of the dataset. }
function TFieldRun.ChangesFields(AForm: TFormRow; const AAccess: TAccess; const ADataset: string): Boolean;

  function Changes(const APath: string): Boolean;
  begin
    var LCode: string:= CodeOf(APath);
    Result:= LCode.Contains('.dataset:=' + ADataset) or LCode.Contains(ADataset + '.fields.clear') or LCode.Contains(ADataset + '.fielddefs') or
      LCode.Contains(ADataset + '.defaultfields') or LCode.Contains(ADataset + '.fieldoptions');
  end;

begin
  Result:= Changes(ChangeFileExt(AForm.Path, '.pas')) or Changes(AAccess.Path);
end;

procedure TFieldRun.Add(const AAccess: TAccess; const ARule, AMessage: string);
begin
  var LFinding: TLintFinding:= Default(TLintFinding);
  LFinding.RuleId:= ARule;
  LFinding.Severity:= FScope.Paths.Ctx.Cfg.ApplySeverity(ARule, SEVERITY);
  LFinding.FilePath:= AAccess.Path;
  LFinding.StartLine:= AAccess.Line;
  LFinding.StartCol:= AAccess.Col;
  LFinding.EndLine:= AAccess.Line;
  LFinding.EndCol:= AAccess.Col + 1;
  LFinding.SymbolName:= AAccess.Routine;
  LFinding.Message:= AMessage;
  FFound.Add(LFinding);
end;

procedure TFieldRun.Look(const AAccess: TAccess);
var
  LForm: TFormRow;
  LName: string;
  LDataset: TFormDataset;
begin
  if (AAccess.Shape <> SHAPE_BY_NAME) or AAccess.FieldName.Contains('.') or not PlaceOf(AAccess, AAccess.Dataset, LForm, LName) then Exit;
  if not LForm.Datasets.TryGetValue(LName, LDataset) or LDataset.IsOpen or (LDataset.Fields.Count = 0) then Exit;
  if LDataset.Fields.ContainsKey(LowerCase(AAccess.FieldName)) or ChangesFields(LForm, AAccess, LName) then Exit;
  Add(AAccess, RULE_UNKNOWN_FIELD, Format(MSG_UNKNOWN, [AAccess.Dataset, LDataset.Fields.Count, ExtractFileName(LForm.Path), AAccess.FieldName]));
end;

function TFieldRun.Run: TArray<TLintFinding>;
begin
  Load;
  PathQuery(FScope.Paths.Ctx, SQL_ACCESSES,
    procedure(ARow: TArray<string>)
    var
      LAccess: TAccess;
    begin
      LAccess.Path:= ARow[0];
      LAccess.Line:= StrToInt(ARow[1]);
      LAccess.Col:= StrToInt(ARow[2]);
      LAccess.Shape:= ARow[3];
      LAccess.Dataset:= ARow[4];
      LAccess.FieldName:= ARow[5];
      LAccess.RootKind:= ARow[6];
      LAccess.ClassName:= ARow[7];
      LAccess.Routine:= ARow[8];
      Look(LAccess);
    end);
  Result:= FFound.ToArray;
end;

function UnknownFieldFindings(AScope: TFlowScope): TArray<TLintFinding>;
begin
  var LRun: TFieldRun:= TFieldRun.Create(AScope);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
