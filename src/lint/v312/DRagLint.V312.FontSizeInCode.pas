unit DRagLint.V312.FontSizeInCode;

{ drag-lint 2.16, lane FORMS316: the font sizes the code of a project gives the controls of its forms. The code is read by
  DRagLint.Report.FontCode; here the size the form file stores is added, so `Label1.Font.Size:= Label1.Font.Size - 2` has a value.

  The stored size counts only when the statement itself is the one place that changes it: no other statement sets that font or one it is
  inherited from, and the control is not handed to a routine. The statement can run more than once; the value is that of the first time. }

interface

uses
  System.Generics.Collections,
  DRagLint.Report.FontCode,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Model;

type
  /// <summary>The statements of a project that set a font size, with the numbers of the form files.</summary>
  /// <remarks>Reads the units at the first question. Not thread-safe.</remarks>
  TFontSizesInCode = class
  strict private
    FRun: TVisualRun;
    FUnits: TObjectList<TFontCodeUnit>;
    FConstants: TFontConstants;
    FIsRead: Boolean;
    function AddUnit(const pPath: string): Boolean;
    function AddUnits(const pSql: string; const pValues: array of Variant): Boolean;
    procedure ReadCode;
    procedure ReadConstantUnits;
    function GetUnits: TObjectList<TFontCodeUnit>;
    function IsUntouched(const pForm: TVisualForm; const pCode: TFontCodeUnit; const pLevel, pTarget: TVisualObject): Boolean;
    function StoredSize(const pForm: TVisualForm; const pCode: TFontCodeUnit; const pAsk: TFontSizeAsk; out pValue: Integer; out pWhere: string): Boolean;
  public
    /// <summary>Keeps the project.</summary>
    /// <param name="pRun">The forms and the index; not owned, must outlive this object.</param>
    constructor Create(const pRun: TVisualRun);
    /// <summary>Frees the units.</summary>
    destructor Destroy; override;
    /// <summary>The unit beside a form file.</summary>
    /// <param name="pForm">The form.</param>
    /// <returns>Nil when that unit sets no font.</returns>
    function CodeOf(const pForm: TVisualForm): TFontCodeUnit;
    /// <summary>The statements in the unit of a form that set the size of a font.</summary>
    /// <param name="pForm">The form.</param>
    /// <returns>The places, in the order of the file.</returns>
    function PlacesOf(const pForm: TVisualForm): TArray<TFontSizePlace>;
    /// <summary>The one size the code gives a control.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">A control of it.</param>
    /// <param name="pPlace">Receives the statement.</param>
    /// <returns>False when more than one statement of the project changes its font, or when the number is not known.</returns>
    function TryOnlySize(const pForm: TVisualForm; const pObj: TVisualObject; out pPlace: TFontSizePlace): Boolean;
    /// <summary>Is this code the form itself?</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pComponent">Component of a font place.</param>
    /// <returns>True for Self and for the name of the form.</returns>
    class function IsForm(const pForm: TVisualForm; const pComponent: string): Boolean; static;
    /// <summary>The object of the form that a piece of code names.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pComponent">Component of a font place: Label1, Self.Label1, Self.</param>
    /// <returns>Nil when it is none.</returns>
    class function ObjectOf(const pForm: TVisualForm; const pComponent: string): TVisualObject; static;
    /// <summary>The line that sets a font in the file of the form.</summary>
    /// <param name="pFrom">The object that gives the font; nil gives 0.</param>
    /// <param name="pPath">The form file.</param>
    /// <returns>0 when another file sets it.</returns>
    class function LineOfFont(const pFrom: TVisualObject; const pPath: string): Integer; static;
    /// <summary>The names, sizes and constants of all units that were read.</summary>
    property Constants: TFontConstants read FConstants;
    /// <summary>All units that were read; owned by this object.</summary>
    property Units: TObjectList<TFontCodeUnit> read GetUnits;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  DRagLint.Core.Encoding,
  DRagLint.Visual.TextPlace;

const
  FORM_EXTENSION = '.dfm';
  UNIT_EXTENSION = '.pas';
  FONT_PROPERTY = 'Font';
  POINTS_PER_INCH = 72;
  STANDARD_PIXELS = 96;
  OWN_FONTS: array[0..2] of string = ('Style.Font.', 'Font.', 'TitleFont.');
  SQL_CODE = 'SELECT DISTINCT f.path FROM refs r JOIN files f ON f.id = r.file_id WHERE LOWER(r.name_text) IN (''size'', ''height'', ''name'') ' +
    'AND LOWER(COALESCE(r.receiver_text, '''')) LIKE ''%font'' ORDER BY f.path';
  SQL_CONSTANT = 'SELECT DISTINCT f.path FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind = ''const'' AND s.name = :p0 COLLATE NOCASE ' +
    'ORDER BY f.path';

constructor TFontSizesInCode.Create(const pRun: TVisualRun);
begin
  inherited Create;
  FRun:= pRun;
  FUnits:= TObjectList<TFontCodeUnit>.Create;
  FConstants:= TFontConstants.Create(FUnits);
end;

destructor TFontSizesInCode.Destroy;
begin
  FConstants.Free;
  FUnits.Free;
  inherited;
end;

{ False for a file that is there already, for a form file and for one that is gone. }
function TFontSizesInCode.AddUnit(const pPath: string): Boolean;
begin
  Result:= FileExists(pPath) and not SameText(ExtractFileExt(pPath), FORM_EXTENSION);
  for var CodeUnit in FUnits do
    Result:= Result and not SameText(CodeUnit.Path, pPath);
  if Result then
    FUnits.Add(TFontCodeUnit.Create(pPath, ReadSourceFileText(pPath)));
end;

function TFontSizesInCode.AddUnits(const pSql: string; const pValues: array of Variant): Boolean;
begin
  Result:= False;
  var Query:= FRun.Index.Open(pSql, pValues);
  try
    while not Query.Eof do
    begin
      Result:= AddUnit(Query.Fields[0].AsString) or Result;
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ The units that set the name or size of a font, found in the index: only these are read. }
procedure TFontSizesInCode.ReadCode;
begin
  if FIsRead then
    Exit;
  FIsRead:= True;
  if not FRun.Index.Ready then
    Exit;
  AddUnits(SQL_CODE, []);
  ReadConstantUnits;
end;

{ A unit that only declares sizes sets no font, so ReadCode did not take it. A constant can lead to the next one. }
procedure TFontSizesInCode.ReadConstantUnits;
begin
  var Asked:= TDictionary<string, Boolean>.Create;
  try
    var More:= True;
    while More do
    begin
      for var CodeUnit in FUnits do
        CodeUnit.SizePlaces(FConstants);
      More:= False;
      for var Name in FConstants.TakeUnknown do
        if Asked.TryAdd(Name, True) then
          More:= AddUnits(SQL_CONSTANT, [Name]) or More;
    end;
  finally
    Asked.Free;
  end;
end;

function TFontSizesInCode.GetUnits: TObjectList<TFontCodeUnit>;
begin
  ReadCode;
  Result:= FUnits;
end;

function TFontSizesInCode.CodeOf(const pForm: TVisualForm): TFontCodeUnit;
begin
  Result:= nil;
  var Path:= ChangeFileExt(pForm.Path, UNIT_EXTENSION);
  for var CodeUnit in Units do
    if SameText(CodeUnit.Path, Path) then
      Exit(CodeUnit);
end;

class function TFontSizesInCode.IsForm(const pForm: TVisualForm; const pComponent: string): Boolean;
begin
  Result:= SameText(pComponent, 'Self') or SameText(pComponent, pForm.Root.ObjName);
end;

class function TFontSizesInCode.ObjectOf(const pForm: TVisualForm; const pComponent: string): TVisualObject;
begin
  if IsForm(pForm, pComponent) then
    Exit(pForm.Root);
  Result:= nil;
  var Parts:= pComponent.Split(['.']);
  if (Length(Parts) = 1) or (Length(Parts) = 2) and IsForm(pForm, Parts[0]) then
    Result:= pForm.Find(Parts[High(Parts)]);
end;

class function TFontSizesInCode.LineOfFont(const pFrom: TVisualObject; const pPath: string): Integer;
begin
  Result:= 0;
  if pFrom = nil then
    Exit;
  for var Prefix in OWN_FONTS do
    for var Name in ['Height', 'Size', 'Name'] do
    begin
      var Prop: TVisualProp;
      if pFrom.Find(Prefix + Name, Prop) and SameText(Prop.Path, pPath) then
        Exit(Prop.Line);
    end;
end;

{ No statement changes the font of pLevel, except the one that is judged when it is about pLevel itself. }
function TFontSizesInCode.IsUntouched(const pForm: TVisualForm; const pCode: TFontCodeUnit; const pLevel, pTarget: TVisualObject): Boolean;
begin
  var Count:= 0;
  for var Place in pCode.SizePlaces(FConstants) do
    if ObjectOf(pForm, Place.Component) = pLevel then
      Inc(Count);
  for var Place in pCode.FontPlaces(FConstants) do
    if (Place.Kind = fckCopied) and (ObjectOf(pForm, Place.Component) = pLevel) then
      Exit(False);
  Result:= if pLevel = pTarget then (Count = 1) and (FRun.ChangesInCode(pForm, pLevel, [ccHanded]) = [])
    else (Count = 0) and (FRun.ChangesInCode(pForm, pLevel, [ccFont, ccHanded, ccWith]) = []);
end;

{ The size the form file gives the font, as Font.Size and Font.Height answer at 96 dpi. }
function TFontSizesInCode.StoredSize(const pForm: TVisualForm; const pCode: TFontCodeUnit; const pAsk: TFontSizeAsk; out pValue: Integer; out pWhere: string): Boolean;
begin
  Result:= False;
  pValue:= 0;
  pWhere:= '';
  var Obj:= ObjectOf(pForm, pAsk.Component);
  if (Obj = nil) or not SameText(pAsk.Prop, FONT_PROPERTY) or not pForm.PixelsPerInch.Known then
    Exit;
  var Font:= EffectiveFont(Obj, pForm.PixelsPerInch.Value, DefaultFormFont(0));
  var Line:= LineOfFont(Font.From, pForm.Path);
  if not Font.Known or (Font.Why <> '') or (Line = 0) or (Font.Font.Height >= 0) then
    Exit;
  var Target:= ObjectOf(pForm, pAsk.Target);
  var Level:= Obj;
  var IsSource: Boolean;
  repeat
    if (Level = nil) or not IsUntouched(pForm, pCode, Level, Target) then
      Exit;
    IsSource:= Level = Font.From;
    Level:= Level.Parent;
  until IsSource;
  pValue:= MulDiv(-Font.Font.Height, if pAsk.IsHeight then STANDARD_PIXELS else POINTS_PER_INCH, pForm.PixelsPerInch.Value);
  if pAsk.IsHeight then
    pValue:= -pValue;
  pWhere:= Format('%s, line %d', [ExtractFileName(pForm.Path), Line]);
  Result:= True;
end;

function TFontSizesInCode.PlacesOf(const pForm: TVisualForm): TArray<TFontSizePlace>;
begin
  Result:= nil;
  var Code:= CodeOf(pForm);
  if Code <> nil then
    Result:= Code.SizePlaces(FConstants,
      function(const pAsk: TFontSizeAsk; out pValue: Integer; out pWhere: string): Boolean
      begin
        Result:= StoredSize(pForm, Code, pAsk, pValue, pWhere);
      end);
end;

function TFontSizesInCode.TryOnlySize(const pForm: TVisualForm; const pObj: TVisualObject; out pPlace: TFontSizePlace): Boolean;
begin
  Result:= False;
  pPlace:= Default(TFontSizePlace);
  var Writes:= FRun.WritesOf(pForm, pObj, [ccFont]);
  if (Length(Writes) <> 1) or Writes[0].IsUncertain or not SameText(Writes[0].FilePath, ChangeFileExt(pForm.Path, UNIT_EXTENSION)) then
    Exit;
  for var Place in PlacesOf(pForm) do
    if Place.Known and (Place.Line = Writes[0].Line) and SameText(Place.Prop, FONT_PROPERTY) and (ObjectOf(pForm, Place.Component) = pObj) then
    begin
      pPlace:= Place;
      Exit(True);
    end;
end;

end.
