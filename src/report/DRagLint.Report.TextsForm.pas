unit DRagLint.Report.TextsForm;

{ drag-lint 2.17, translation helper, lane TRANSA317: the texts of the form files. Every string a .dfm writes gives a row, also names of
  fields and fonts: those are marked, because a list of properties that hold texts is never complete for components of other makers.
  A form lists only what its own file writes. What it takes from its ancestor form or from the file of a frame is listed there, with the
  forms that show it too. }

interface

uses
  DRagLint.Report.Texts;

/// <summary>The texts of the .dfm and .fmx files, text or binary.</summary>
/// <returns>A new source.</returns>
/// <remarks>A form that was not read, or not to its end, is named with TSourceFile.Report, and so is a list of a tree view or list view
/// whose binary value is damaged or of an unknown version: its texts are not in the table.</remarks>
function FormTextSource: ITextSource;

/// <summary>Why the text of a property probably is none for the user.</summary>
/// <param name="pObject">The name of the component; '' = none.</param>
/// <param name="pProp">The property as the form writes it, dotted, with `.Strings` for a list.</param>
/// <param name="pText">The decoded text.</param>
/// <returns>'' for a text of the user, else a few words.</returns>
/// <remarks>Pure. The name of the property is judged first, then the text.</remarks>
function FormNoText(const pObject, pProp, pText: string): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  DRagLint.Core.Encoding,
  DRagLint.Parser.SecretMask,
  DRagLint.Report.FormItems,
  DRagLint.Report.FormSource,
  DRagLint.Report.FormTree,
  DRagLint.Report.TextsSecret;

type
  TFormTextSource = class(TInterfacedObject, ITextSource)
  public
    procedure Collect(const pInput: TTextInput; const pTexts: TTextList);
  end;

  { A text and what it is compared by in the forms it comes from. }
  TFoundText = record
    Row: TUserText;
    ObjectKey: string;
    PropPath: string;
  end;

  { The own texts of one form. }
  TFormTexts = class
  strict private
    FForm: TFormFile;
    FUnit: string;
    FPaths: TArray<string>;      { of each row of the form: Columns[FieldName=QTY].Title.Caption }
    FNoName: TArray<Boolean>;    { an item on the way has nothing that names it }
    FItemNos: TArray<Integer>;
    FLines: TArray<string>;      { of the text form; read when a tree view or list view is there }
    FFound: TList<TFoundText>;
    FByKey: TDictionary<string, string>;
    FPlaces: TDictionary<string, Integer>; { the texts without a name so far, by the key up to its hash }
    FSecrets: TTextSecrets;
    function IsSecretRow(pRow: Integer): Boolean;
    function ItemName(pRow: Integer): string;
    procedure ReadPaths;
    function PlaceOf(pObject: Integer): string;
    procedure AddText(pRow: Integer; const pText, pNoText: string; pInList: Boolean);
    procedure AddList(pRow: Integer);
    procedure AddItems(pRow: Integer);
    procedure ReadTexts;
    function Values(pList: Integer): TArray<Integer>;
  public
    constructor Create(const pForm: TFormFile);
    destructor Destroy; override;
    { The text this file writes for a property; False = it writes none. }
    function Find(const pObjectKey, pPropPath: string; out pText: string): Boolean;
    property Found: TList<TFoundText> read FFound;
  end;

  { All forms: what a text replaces, and which other forms show it. }
  TFormSet = class
  strict private
    FTree: TFormTree;
    FTexts: TObjectDictionary<TFormFile, TFormTexts>;
    FSecrets: TTextSecrets;
    function Replaced(const pForm: TFormFile; const pObjectKey, pPropPath: string; pLevel: Integer; out pFrom, pText: string): Boolean;
    function Heirs(const pForm: TFormFile; const pFound: TFoundText): string;
  public
    constructor Create(const pFiles: TArray<string>);
    destructor Destroy; override;
    procedure AddTo(const pTexts: TTextList);
  end;

const
  KIND_STRING = 'string';
  KIND_LIST = 'list';
  KIND_COLLECTION = 'collection';
  KIND_ITEM = 'item';
  KIND_BINARY = 'binary';
  MAX_LEVELS = 50; { a frame that lies on itself would never end }
  { the endings a list of lines has in a form file }
  LIST_ENDINGS: array[0..2] of string = ('.Strings', '.UTF8W', '.UTF8');
  { what names an item of a collection, the best first }
  ITEM_NAMES: array[0..5] of string = ('Name', 'FieldName', 'DataBinding.FieldName', 'ItemName', 'ParamName', 'Value');
  { properties that hold a text for the user whatever it looks like: Caption, AlternateCaption, SimpleText .. }
  TEXT_ENDINGS: array[0..14] of string = ('Caption', 'Hint', 'Text', 'Title', 'DisplayLabel', 'Lines', 'Memo', 'Items', 'Description', 'Prompt', 'NullString',
    'DisplayName', 'Categories', 'Header', 'ItemData.Detail');
  { properties that hold a name of the database }
  DATA_ENDINGS: array[0..16] of string = ('Field', 'Fields', 'FieldName', 'FieldNames', 'MemberName', 'TableName', 'IndexName', 'IndexDefs', 'DatabaseName', 'ProcName',
    'ParamName', 'GeneratorName', 'ProcedureName', 'Origin', 'LookupResultField', 'AliasName', 'SessionName');
  FORMAT_PROPS: array[0..7] of string = ('DisplayFormat', 'EditFormat', 'EditMask', 'Format', 'FormatStr', 'Mask', 'DateFormat', 'TimeFormat');
  { properties that are settings of the program }
  SETTING_PROPS: array[0..44] of string = ('Name', 'SkinName', 'StyleName', 'NativeStyle', 'Version', 'UserName', 'DriverName', 'DriverID', 'HelpKeyword',
    'HelpFile', 'HelpContext', 'FileName', 'InitialDir', 'DefaultExt', 'Params', 'Category', 'StyleLookup', 'DesignerDeviceName', 'ToolbarName', 'OldName', 'ItemName', 'ProgID', 'ServerName',
    'Host', 'RegistryPath', 'IniFileName', 'IniSection', 'Section', 'StorageName', 'ImageName', 'Provider', 'ProviderName', 'LibraryName', 'VendorLib', 'BuildNumber',
    'ServiceName', 'LoadedState', 'PasswordChar', 'ColorSchemeName', 'ImageClass', 'Keywords', 'TraceName', 'LogName', 'PreviewDialogStyle', 'Pattern');
  { what a control stores for a choice, not what it shows }
  VALUE_PROPS: array[0..5] of string = ('Value', 'ValueChecked', 'ValueUnchecked', 'ValueGrayed', 'EditValue', 'DefaultExpression');
  CODE_PROPS: array[0..5] of string = ('ScriptText', 'Script', 'ScriptLanguage', 'Expression', 'ControlExpression', 'SourceExpression');

{ ---------- is it a text? ---------- }

{ `Properties.Items.Strings` gives Items. }
function LastName(const pProp: string): string;
begin
  Result:= pProp;
  for var Ending in LIST_ENDINGS do
    if EndsText(Ending, Result) then
      Result:= Result.Substring(0, Result.Length - Ending.Length);
  Result:= Result.Substring(Result.LastIndexOf('.') + 1);
end;

function EndsWithOneOf(const pName: string; const pEndings: array of string): Boolean;
begin
  Result:= False;
  for var Ending in pEndings do
    Result:= Result or EndsText(Ending, pName);
end;

{ By the name of the property alone. }
function PropReason(const pProp: string): string;
begin
  var Name:= LastName(pProp);
  if EndsText('Font.Name', pProp) or EndsText('FontName', pProp) or EndsText('Font.Family', pProp) or EndsText('Font.Families', pProp) then
    Result:= 'font'
  else if ContainsText(pProp, 'SQL') then
    Result:= 'SQL'
  else if EndsWithOneOf(Name, DATA_ENDINGS) then
    Result:= 'name in the database'
  else if MatchText(Name, FORMAT_PROPS) then
    Result:= 'format'
  else if MatchText(Name, CODE_PROPS) then
    Result:= 'program code'
  else if MatchText(Name, VALUE_PROPS) then
    Result:= 'stored value'
  else if MatchText(Name, SETTING_PROPS) or EndsText('ClassName', Name) then
    Result:= 'setting'
  else if TSecretMask.IsSecretKey(Name) then
    Result:= SECRET_REASON
  else
    Result:= '';
end;

function FormNoText(const pObject, pProp, pText: string): string;
begin
  Result:= PropReason(pProp);
  if Result <> '' then
    Exit;
  Result:= NoTextReason(pText);
  if Result <> '' then
    Exit;
  var Name:= LastName(pProp);
  { the name, Label1 or pnlTop, is the caption until somebody writes one; a button named Save can show Save }
  if MatchText(Name, ['Caption', 'Text']) and SameText(pText, pObject) and LooksLikeName(pText) then
    Result:= 'name of the component'
  else if SameText(Name, 'Filter') and not pText.Contains('|') then
    Result:= 'filter of a data set'
  else if not EndsWithOneOf(Name, TEXT_ENDINGS) and LooksLikeName(pText) then
    Result:= 'looks like a name';
end;

{ ---------- one form ---------- }

constructor TFormTexts.Create(const pForm: TFormFile);
begin
  inherited Create;
  FForm:= pForm;
  FUnit:= ChangeFileExt(ExtractFileName(pForm.Path), '');
  FFound:= TList<TFoundText>.Create;
  FByKey:= TDictionary<string, string>.Create;
  FPlaces:= TDictionary<string, Integer>.Create;
  FSecrets:= TTextSecrets.Create;
  ReadPaths;
  ReadTexts;
end;

destructor TFormTexts.Destroy;
begin
  FSecrets.Free;
  FPlaces.Free;
  FByKey.Free;
  FFound.Free;
  inherited;
end;

function TFormTexts.Find(const pObjectKey, pPropPath: string; out pText: string): Boolean;
begin
  Result:= FByKey.TryGetValue(LowerCase(pObjectKey + '/' + pPropPath), pText);
end;

{ The value beside a name that says password: Key = 'Password', Value = 'x'; and the start text of a box for a password. }
function TFormTexts.IsSecretRow(pRow: Integer): Boolean;
begin
  var Row:= FForm.Rows[pRow];
  Result:= False;
  if Row.Parent < 0 then
    Exit(MatchText(Row.Name, ['Text', 'Value', 'EditValue']) and NamesSecret(FForm.Objects[Row.ObjectOrdinal].Name) and CanBeSecret(Row.ValueText));
  if not MatchText(Row.Name, VALUE_PROPS) and not MatchText(Row.Name, ['Text', 'Data', 'Default']) then
    Exit;
  for var I:= Row.Parent + 1 to High(FForm.Rows) do
  begin
    var Beside:= FForm.Rows[I];
    if Beside.Depth <= FForm.Rows[Row.Parent].Depth then
      Break;
    if (Beside.Parent = Row.Parent) and (I <> pRow) and (Beside.ValueKind = KIND_STRING) and NamesSecret(Beside.ValueText) then
      Exit(True);
  end;
end;

{ What names an item of a collection: FieldName=QTY; '' = nothing does. A password names nothing: the key goes to other people. }
function TFormTexts.ItemName(pRow: Integer): string;
begin
  Result:= '';
  var Best:= Length(ITEM_NAMES);
  for var I:= pRow + 1 to High(FForm.Rows) do
  begin
    var Row:= FForm.Rows[I];
    if Row.Depth <= FForm.Rows[pRow].Depth then
      Break;
    var Rank:= IndexText(Row.Name, ITEM_NAMES);
    var IsBetter:= (Row.Parent = pRow) and (Rank >= 0) and (Rank < Best);
    if not IsBetter or (Row.ValueText = '') or MatchStr(Row.ValueKind, [KIND_LIST, KIND_COLLECTION, KIND_BINARY]) then
      Continue;
    var HasPassword:= if SameText(Row.Name, 'Value') then FSecrets.IsSecret(Row.ValueText, False) else FSecrets.Clean(Row.ValueText) <> Row.ValueText;
    if HasPassword or IsSecretRow(I) then
      Continue;
    Best:= Rank;
    Result:= Row.Name + '=' + Row.ValueText;
  end;
end;

{ A parent stands before its children. }
procedure TFormTexts.ReadPaths;
begin
  var Count:= Length(FForm.Rows);
  SetLength(FPaths, Count);
  SetLength(FNoName, Count);
  SetLength(FItemNos, Count);
  var Inside: TArray<Integer>; { how many items each row has so far }
  SetLength(Inside, Count);
  for var I:= 0 to Count - 1 do
  begin
    var Row:= FForm.Rows[I];
    if Row.Parent < 0 then
    begin
      FPaths[I]:= Row.Name;
      Continue;
    end;
    FPaths[I]:= FPaths[Row.Parent];
    FNoName[I]:= FNoName[Row.Parent];
    FItemNos[I]:= FItemNos[Row.Parent];
    if FForm.Rows[Row.Parent].ValueKind = KIND_ITEM then
    begin
      FPaths[I]:= FPaths[I] + '.' + Row.Name;
      Continue;
    end;
    Inc(Inside[Row.Parent]);
    FItemNos[I]:= Inside[Row.Parent];
    if Row.ValueKind <> KIND_ITEM then
      Continue; { a line of a list }
    var Name:= ItemName(I);
    FNoName[I]:= FNoName[I] or (Name = '');
    FPaths[I]:= Format('%s[%s]', [FPaths[I], Name]);
  end;
end;

{ TMainForm > Panel1 > Button1: TButton }
function TFormTexts.PlaceOf(pObject: Integer): string;
begin
  if pObject = 0 then
    Exit(FForm.Objects[0].ClassName);
  var Row:= FForm.Objects[pObject];
  Result:= if Row.ClassName = '' then Row.Name else Row.Name + ': ' + Row.ClassName;
  var Up:= FForm.Parents[pObject];
  while Up > 0 do
  begin
    Result:= FForm.Objects[Up].Name + ' > ' + Result;
    Up:= FForm.Parents[Up];
  end;
  Result:= FForm.Objects[0].ClassName + ' > ' + Result;
end;

procedure TFormTexts.AddText(pRow: Integer; const pText, pNoText: string; pInList: Boolean);
begin
  if pText = '' then
    Exit;
  var Source:= FForm.Rows[pRow];
  var One:= Default(TFoundText);
  One.ObjectKey:= FForm.Keys[Source.ObjectOrdinal];
  One.PropPath:= FPaths[pRow];
  One.Row.Kind:= if pInList then tkFormList else tkForm;
  One.Row.Text:= if pNoText = SECRET_REASON then MASKED_VALUE else pText;
  One.Row.NoText:= pNoText;
  One.Row.Key:= FormTextKey(FUnit, One.ObjectKey, FPaths[pRow] + (if pInList or FNoName[pRow] then '#' + TextHash(One.Row.Text) else ''));
  One.Row.Place:= PlaceOf(Source.ObjectOrdinal);
  One.Row.FilePath:= FForm.Path;
  One.Row.Line:= Source.StartLine;
  One.Row.Prop:= FPaths[pRow];
  One.Row.ItemNo:= FItemNos[pRow];
  { inside of an item the number starts again in the next one, so the texts are counted }
  if (pInList or FNoName[pRow]) and (Length(FPaths[pRow].Split(['['])) + Ord(pInList) > 2) then
  begin
    var Place:= One.Row.Key.Substring(0, One.Row.Key.LastIndexOf('#'));
    FPlaces.TryGetValue(Place, One.Row.ItemNo);
    Inc(One.Row.ItemNo);
    FPlaces.AddOrSetValue(Place, One.Row.ItemNo);
  end;
  FFound.Add(One);
  if not pInList and not FNoName[pRow] then
    FByKey.AddOrSetValue(LowerCase(One.ObjectKey + '/' + One.PropPath), pText);
end;

{ The lines of a list. }
function TFormTexts.Values(pList: Integer): TArray<Integer>;
begin
  Result:= nil;
  for var I:= pList + 1 to High(FForm.Rows) do
    if FForm.Rows[I].Depth <= FForm.Rows[pList].Depth then
      Break
    else if FForm.Rows[I].ValueKind = KIND_STRING then
      Result:= Result + [I];
end;

{ One row for each line; a list that is no text for the user, an SQL statement, is one row. }
procedure TFormTexts.AddList(pRow: Integer);
begin
  var Prop:= FPaths[pRow];
  var Reason:= PropReason(Prop);
  var Lines: TArray<string>:= nil;
  for var I in Values(pRow) do
    if Reason = '' then
      AddText(I, FForm.Rows[I].ValueText, FormNoText('', Prop, FForm.Rows[I].ValueText), True)
    else
      Lines:= Lines + [FForm.Rows[I].ValueText];
  if Lines <> nil then
    AddText(pRow, string.Join(sLineBreak, Lines), Reason, False);
end;

{ The items of a tree view or list view, one row each. }
procedure TFormTexts.AddItems(pRow: Integer);
begin
  if FLines = nil then
    FLines:= TEncoding.UTF8.GetString(TFormSource.Read(FForm.Path).Bytes).Split([#10]);
  var Texts: TArray<string>;
  if not ReadItemTexts(FForm.Rows[pRow].Name, BinaryValue(FLines, FForm.Rows[pRow].StartLine),
    TSourcePage.OfFile(FForm.Path, nil, spfIndex).Encoding, Texts) then
    TSourceFile.Report(FForm.Path, Format('only partly read: line %d, the items of %s are damaged or of an unknown version and not in the table',
      [FForm.Rows[pRow].StartLine, PlaceOf(FForm.Rows[pRow].ObjectOrdinal)]));
  FPaths[pRow]:= FPaths[pRow].Substring(0, FPaths[pRow].LastIndexOf('.')); { Items.NodeData, later perhaps another name }
  for var Text in Texts do
  begin
    Inc(FItemNos[pRow]);
    AddText(pRow, Text, FormNoText('', FPaths[pRow], Text), True);
  end;
end;

procedure TFormTexts.ReadTexts;
begin
  for var I:= 0 to High(FForm.Rows) do
  begin
    var Row:= FForm.Rows[I];
    if (Row.ObjectOrdinal < 0) or (Row.ObjectOrdinal > High(FForm.Objects)) then
      Continue;
    if Row.ValueKind = KIND_LIST then
      AddList(I)
    else if (Row.ValueKind = KIND_STRING) and ((Row.Parent < 0) or (FForm.Rows[Row.Parent].ValueKind = KIND_ITEM)) then
      AddText(I, Row.ValueText, if IsSecretRow(I) then SECRET_REASON else FormNoText(if Row.Parent < 0 then FForm.Objects[Row.ObjectOrdinal].Name else '', FPaths[I], Row.ValueText), False)
    else if (Row.ValueKind = KIND_BINARY) and HoldsItems(Row.Name) then
      AddItems(I);
  end;
end;

{ ---------- all forms ---------- }

constructor TFormSet.Create(const pFiles: TArray<string>);
begin
  inherited Create;
  FTree:= TFormTree.Create(pFiles);
  FTexts:= TObjectDictionary<TFormFile, TFormTexts>.Create([doOwnsValues]);
  FSecrets:= TTextSecrets.Create;
  NameFormGaps(FTree.Gaps, nil);
  for var Form in FTree.Forms do
    if Length(Form.Objects) > 0 then
      FTexts.Add(Form, TFormTexts.Create(Form));
end;

destructor TFormSet.Destroy;
begin
  FSecrets.Free;
  FTexts.Free;
  FTree.Free;
  inherited;
end;

{ The text a property has before this file writes its own: in the innermost frame the object lies in, else in the ancestor form. }
function TFormSet.Replaced(const pForm: TFormFile; const pObjectKey, pPropPath: string; pLevel: Integer; out pFrom, pText: string): Boolean;
begin
  Result:= False;
  if (pLevel > MAX_LEVELS) or (Length(pForm.Objects) = 0) then
    Exit;
  for var I:= High(pForm.Objects) downto 0 do
  begin
    var Source:= pForm.Sources[I];
    var Scope:= pForm.Keys[I];
    var Inner: string;
    if I = 0 then
      Inner:= pObjectKey
    else if SameText(pObjectKey, Scope) then
      Inner:= ''
    else if StartsText(Scope + '.', pObjectKey) then
      Inner:= pObjectKey.Substring(Scope.Length + 1)
    else
      Continue;
    if Source = nil then
      Continue;
    var Texts: TFormTexts;
    if FTexts.TryGetValue(Source, Texts) and Texts.Find(Inner, pPropPath, pText) then
    begin
      pFrom:= ChangeFileExt(ExtractFileName(Source.Path), '');
      Exit(True);
    end;
    if Replaced(Source, Inner, pPropPath, pLevel + 1, pFrom, pText) then
      Exit(True);
  end;
end;

{ The other forms that show this text because they take it from here. }
function TFormSet.Heirs(const pForm: TFormFile; const pFound: TFoundText): string;
const
  MAX_NAMES = 3;
begin
  var Names: TArray<string>:= nil;
  for var Heir in FTree.HeirsOf(pForm, pFound.ObjectKey) do
  begin
    var Own: string;
    var Texts: TFormTexts;
    if FTexts.TryGetValue(Heir.Form, Texts) and Texts.Find(Heir.Key, pFound.PropPath, Own) then
      Continue;
    var Name:= Heir.Form.Objects[0].ClassName;
    if not MatchText(Name, Names) then
      Names:= Names + [Name];
  end;
  if Names = nil then
    Exit('');
  Result:= 'also shown by ' + (if Length(Names) <= MAX_NAMES then string.Join(', ', Names) else Format('%d other forms', [Length(Names)]));
end;

procedure TFormSet.AddTo(const pTexts: TTextList);
begin
  for var Form in FTree.Forms do
  begin
    var Texts: TFormTexts;
    if not FTexts.TryGetValue(Form, Texts) then
      Continue;
    for var Found in Texts.Found do
    begin
      var Row:= Found.Row;
      var From, Old: string;
      if (Row.Kind = tkForm) and (Row.NoText = '') and Replaced(Form, Found.ObjectKey, Found.PropPath, 0, From, Old) then
        Row.Note:= Format('replaces "%s" of %s', [if FSecrets.IsSecret(Old, True) then MASKED_VALUE else Old, From]);
      if Row.NoText = '' then
      begin
        var Others:= Heirs(Form, Found);
        if Others <> '' then
          Row.Note:= Row.Note + (if Row.Note = '' then '' else '; ') + Others;
      end;
      pTexts.Add(Row);
    end;
  end;
end;

{ ---------- the source ---------- }

procedure TFormTextSource.Collect(const pInput: TTextInput; const pTexts: TTextList);
begin
  var Forms:= TFormSet.Create(pInput.Files);
  try
    Forms.AddTo(pTexts);
  finally
    Forms.Free;
  end;
end;

function FormTextSource: ITextSource;
begin
  Result:= TFormTextSource.Create;
end;

end.
