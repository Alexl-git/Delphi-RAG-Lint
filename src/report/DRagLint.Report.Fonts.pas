unit DRagLint.Report.Fonts;

{ drag-lint 2.7 -- lane FONTS27: which fonts a set of Delphi files sets, and where. No index, no project knowledge: the caller
  hands in the files.

  A .dfm (text or binary) is read with the reader the field repository uses, so a font property is found by its name on any
  component: X.Font.Name for every X, and every property whose name ends in FontName. A code file is read token by token:
  `<any>.Font.Name := <value>` and its `with` forms. Both branches of a conditional directive are read.

  What sets a font without telling its name is a place too: fpkComputed and fpkCopied (code), fpkNoName (an inherited control in a
  .dfm that changes only size or style). A control that takes the font of its parent sets nothing and is no place. }

interface

uses
  DRagLint.Report.FontCode; // a place in code carries the spans that unit found

type
  /// <summary>What a place says about its font.</summary>
  TFontPlaceKind = (
    /// <summary>The name is known.</summary>
    fpkNamed,
    /// <summary>Code computes the name while the program runs.</summary>
    fpkComputed,
    /// <summary>Code takes the font, or its name, from another font.</summary>
    fpkCopied,
    /// <summary>A .dfm changes size, style, colour or charset and leaves the name to the ancestor form or the default.</summary>
    fpkNoName);

  /// <summary>Where a place was read.</summary>
  TFontSource = (fsoDfm, fsoDfmBinary, fsoCode);

  /// <summary>One place that sets a font.</summary>
  TFontPlace = record
    /// <summary>What the place says about the font.</summary>
    Kind: TFontPlaceKind;
    /// <summary>The kind of file the place was read from.</summary>
    Source: TFontSource;
    /// <summary>The font name as written; '' unless Kind is fpkNamed.</summary>
    Font: string;
    /// <summary>The unit: the file name without its extension.</summary>
    UnitName: string;
    /// <summary>The name of the form; '' for code.</summary>
    Form: string;
    /// <summary>The component path below the form (Panel.Grid.Columns[1]), the form itself, or the code before `.Font`.</summary>
    Component: string;
    /// <summary>The font property: Font, TitleFont, Style.Font, HeaderFontName.</summary>
    Prop: string;
    /// <summary>The size in points, `13 px` for a height that includes the line gap, or '' = not set here.</summary>
    Size: string;
    /// <summary>The style set without its brackets, `regular` for the empty set, or '' = not set here.</summary>
    Style: string;
    /// <summary>The charset as written, or ''.</summary>
    Charset: string;
    /// <summary>The right side of the assignment when the font is not known; else ''.</summary>
    Text: string;
    /// <summary>The full path of the file.</summary>
    FilePath: string;
    /// <summary>1-based line; for a binary .dfm the line of its text form.</summary>
    Line: Integer;
    /// <summary>Form only: index of the object in the object list of the parser; -1 = not found there.</summary>
    ObjectNo: Integer;
    /// <summary>Form only: the collection items between the object and the property (.Columns[1]), or ''.</summary>
    ItemPath: string;
    /// <summary>Form only: the whole name of the property that holds the font name (Title.Font.Name).</summary>
    NameProp: string;
    /// <summary>Form only: the property that sets the size (Title.Font.Height), or ''.</summary>
    SizeProp: string;
    /// <summary>Its value as written.</summary>
    SizeValue: string;
    /// <summary>Its 1-based line.</summary>
    SizeLine: Integer;
    /// <summary>Form only: pixels per inch of the form; 0 = an inherited form that leaves it to its ancestor.</summary>
    Pixels: Integer;
    /// <summary>Code only: where the name is written, see TFontCodePlace.Spans.</summary>
    Spans: TArray<TFontSpan>;
    /// <summary>Code only: position of the constant in the statement; 0 = none.</summary>
    ConstPos: Integer;
  end;

  /// <summary>One size and style of a font and how many places use it.</summary>
  TFontSizeRow = record
    /// <summary>As TFontPlace.Size.</summary>
    Size: string;
    /// <summary>As TFontPlace.Style.</summary>
    Style: string;
    /// <summary>Number of places.</summary>
    Places: Integer;
  end;

  /// <summary>One font name, in one spelling.</summary>
  TFontRow = record
    /// <summary>The name as written.</summary>
    Name: string;
    /// <summary>Where the font comes from, in words: see FontOriginText.</summary>
    Origin: string;
    /// <summary>The same as a fixed key: one of FONT_ORIGIN_NAMES.</summary>
    OriginKey: string;
    /// <summary>True when Windows on this machine has the font.</summary>
    Installed: Boolean;
    /// <summary>The font Windows shows instead of a name it only knows as a substitute; else ''.</summary>
    Substitute: string;
    /// <summary>The font Windows draws on this machine for one that is neither installed nor replaced by name; else ''.</summary>
    DrawnWith: string;
    /// <summary>The other spellings of the name: they differ in case or spaces only.</summary>
    Alike: TArray<string>;
    /// <summary>Number of units with a place.</summary>
    Units: Integer;
    /// <summary>Indexes into TFontReport.Places, by unit and line.</summary>
    PlaceNos: TArray<Integer>;
    /// <summary>The sizes and styles, most used first.</summary>
    Sizes: TArray<TFontSizeRow>;
  end;

  /// <summary>How often one unit sets one font.</summary>
  TFontUse = record
    /// <summary>The font name.</summary>
    Name: string;
    /// <summary>Number of places in the unit.</summary>
    Places: Integer;
  end;

  /// <summary>One unit and the fonts it sets.</summary>
  TFontUnitRow = record
    /// <summary>The unit name.</summary>
    UnitName: string;
    /// <summary>Path of the unit without its extension; two units of one name are two rows.</summary>
    BasePath: string;
    /// <summary>The fonts, most used first.</summary>
    Fonts: TArray<TFontUse>;
  end;

  /// <summary>Answers whether this machine has a font.</summary>
  /// <param name="pName">The font name.</param>
  /// <param name="pSubstitute">Receives the font Windows takes instead; '' when there is none.</param>
  /// <returns>True when the font is installed.</returns>
  TFontLookup = reference to function(const pName: string; out pSubstitute: string): Boolean;

  /// <summary>The fonts of a project.</summary>
  TFontReport = record
    /// <summary>The project file or folder that was read.</summary>
    Source: string;
    /// <summary>Number of code files read.</summary>
    UnitsRead: Integer;
    /// <summary>Number of .dfm files read.</summary>
    FormsRead: Integer;
    /// <summary>How many of them are binary.</summary>
    BinaryForms: Integer;
    /// <summary>Every place, by unit, file and line.</summary>
    Places: TArray<TFontPlace>;
    /// <summary>The fonts, most places first.</summary>
    Fonts: TArray<TFontRow>;
    /// <summary>The units that set a known font, by name.</summary>
    Units: TArray<TFontUnitRow>;
    /// <summary>One line per file that could not be read.</summary>
    Problems: TArray<string>;
    /// <summary>Paths of the files that could be opened, but are damaged or no form. The other files of Problems are held by another program.</summary>
    Damaged: TArray<string>;
    /// <summary>Number of places of one kind.</summary>
    /// <param name="pKind">The kind to count.</param>
    /// <returns>The count.</returns>
    function CountOf(pKind: TFontPlaceKind): Integer;
  end;

const
  /// <summary>The style text of an empty style set.</summary>
  FONT_STYLE_REGULAR = 'regular';
  /// <summary>The source names of --json.</summary>
  FONT_SOURCE_NAMES: array[TFontSource] of string = ('dfm', 'dfm-binary', 'code');

/// <summary>Reads the font places of a set of files.</summary>
/// <param name="pSource">The project file or folder, for the heading only.</param>
/// <param name="pFiles">Full paths of .dfm files and code files (.pas .dpr .dpk .inc); each is read once.</param>
/// <param name="pLookup">Answers whether a font is installed; nil = every font counts as installed.</param>
/// <returns>The report. A file that cannot be read is named in Problems and the others are still reported.</returns>
/// <remarks>Reads files only. Same files, same report, apart from Installed and Substitute.</remarks>
function ReadFontReport(const pSource: string; const pFiles: TArray<string>; const pLookup: TFontLookup): TFontReport;

/// <summary>A font name for comparison: lower case and without spaces.</summary>
/// <param name="pName">The name as written.</param>
/// <returns>The key; two names with one key differ in case or spaces only.</returns>
function FontKey(const pName: string): string;

implementation

uses
  System.SysUtils
, System.StrUtils
, System.Math
, System.Generics.Collections
, System.Generics.Defaults
, System.RegularExpressions
, Winapi.Windows
, DRagLint.Core.Encoding
, DRagLint.Core.Model
, DRagLint.Report.FormSource
, DRagLint.Report.FontsInstalled
, DRagLint.Report.FontOrigin // dl:unit DRagLint.Report.FontOrigin accepted -- the fixed keys of the origins
  ;

const
  FONT_SUFFIX = 'Font';
  FONT_NAME_SUFFIX = 'FontName';
  LEAF_NAME = 'Name';
  LEAF_SIZE = 'Size';
  LEAF_HEIGHT = 'Height';
  LEAF_STYLE = 'Style';
  LEAF_CHARSET = 'Charset';
  LEAF_COLOR = 'Color';
  LEAF_PITCH = 'Pitch';
  PROP_PIXELS = 'PixelsPerInch';
  KIND_ITEM = 'item';
  POINTS_PER_INCH = 72;
  DEFAULT_PIXELS = 96;
  NOT_FOUND_COMPONENT = '(inside a nested object)';
  { a line of a .dfm that sets a font name; a string list element starts with a quote and does not match }
  FONT_LINE = '^\s*((?:\w+\.)*\w*Font)(?:\.Name|(Name))\s*=\s*(.*)$';

type
  { the font properties of one component that belong together }
  TFontGroup = record
    Row: Integer;        { the property row of the name, else the first one }
    Prop: string;
    HasName: Boolean;
    Font: string;
    Height: string;
    Size: string;
    Style: string;
    Charset: string;
    SizeRow: Integer;    { -1 = no size }
  end;

  TFormReader = class
  private
    FPath: string;
    FBinary: Boolean;
    FText: string;
    FObjects: TArray<TDfmObjectRow>;
    FRows: TArray<TDfmPropertyRow>;
    FObjectPaths: TArray<string>;
    FItemNos: TArray<Integer>;
    FPixels: Integer;
    FPixelsSet: Boolean;
    FPlaces: TList<TFontPlace>;
    FGap: TFormGap;
    procedure BuildObjectPaths;
    procedure BuildItemNos;
    function ItemPathOf(const pRow: TDfmPropertyRow): string;
    function ComponentOf(const pRow: TDfmPropertyRow): string;
    procedure AddToGroup(const pGroups: TDictionary<string, TFontGroup>; const pOrder: TList<string>; pRow: Integer);
    function PlaceOf(const pGroup: TFontGroup): TFontPlace;
    procedure AddMissedLines(const pSeen: TDictionary<Integer, Boolean>);
  public
    constructor Create(const pPath: string; const pPlaces: TList<TFontPlace>);
    procedure Read;
    property Binary: Boolean read FBinary;
    { what of the file was not read }
    property Gap: TFormGap read FGap;
  end;

function FontKey(const pName: string): string;
begin
  Result:= '';
  for var C in pName do
    if C > ' ' then
      Result:= Result + C;  // dl:ok concat-in-loop@79b1 -- 2026-12-24 FONTS27: one font name, some thirty characters
  Result:= AnsiLowerCase(Result);
end;

{ ---------- .dfm ---------- }

constructor TFormReader.Create(const pPath: string; const pPlaces: TList<TFontPlace>);
begin
  inherited Create;
  FPath:= pPath;
  FPlaces:= pPlaces;
  FPixels:= DEFAULT_PIXELS;
end;

{ The path of each object below the form; the form itself keeps its name. }
procedure TFormReader.BuildObjectPaths;
begin
  SetLength(FObjectPaths, Length(FObjects));
  var Open:= TList<Integer>.Create; { the enclosing objects by depth }
  try
    for var I:= 0 to High(FObjects) do
    begin
      while Open.Count > FObjects[I].Depth do
        Open.Delete(Open.Count - 1);
      var Name:= if FObjects[I].Name <> '' then FObjects[I].Name else FObjects[I].ClassName;
      FObjectPaths[I]:= if Open.Count > 1 then FObjectPaths[Open.Last] + '.' + Name else Name;
      Open.Add(I);
    end;
  finally
    Open.Free;
  end;
end;

{ The number of each collection item inside its collection. }
procedure TFormReader.BuildItemNos;
begin
  SetLength(FItemNos, Length(FRows));
  var Next:= TDictionary<Integer, Integer>.Create;
  try
    for var I:= 0 to High(FRows) do
      if FRows[I].ValueKind = KIND_ITEM then
      begin
        var No:= 0;
        Next.TryGetValue(FRows[I].Parent, No);
        FItemNos[I]:= No;
        Next.AddOrSetValue(FRows[I].Parent, No + 1);
      end;
  finally
    Next.Free;
  end;
end;

function TFormReader.ItemPathOf(const pRow: TDfmPropertyRow): string;
begin
  var Items:= '';
  var Up:= pRow.Parent;
  while InRange(Up, 0, High(FRows)) do
  begin
    if FRows[Up].ValueKind = KIND_ITEM then
      Items:= Format('[%d]', [FItemNos[Up]]) + Items
    else
      Items:= '.' + FRows[Up].Name + Items;
    Up:= FRows[Up].Parent;
  end;
  Result:= Items;
end;

function TFormReader.ComponentOf(const pRow: TDfmPropertyRow): string;
begin
  var Owner:= if InRange(pRow.ObjectOrdinal, 0, High(FObjectPaths)) then FObjectPaths[pRow.ObjectOrdinal] else '';
  Result:= Owner + ItemPathOf(pRow);
end;

procedure TFormReader.AddToGroup(const pGroups: TDictionary<string, TFontGroup>; const pOrder: TList<string>; pRow: Integer);
begin
  var Name:= FRows[pRow].Name;
  var Value:= FRows[pRow].ValueText;
  var Dot:= Name.LastIndexOf('.');
  var Leaf:= Name.Substring(Dot + 1);
  var Owner:= if Dot > 0 then Name.Substring(0, Dot) else '';
  if EndsText(FONT_NAME_SUFFIX, Leaf) then
  begin
    Owner:= Name;
    Leaf:= LEAF_NAME;
  end
  else if not (EndsText(FONT_SUFFIX, Owner) and
    MatchText(Leaf, [LEAF_NAME, LEAF_SIZE, LEAF_HEIGHT, LEAF_STYLE, LEAF_CHARSET, LEAF_COLOR, LEAF_PITCH])) then
    Exit;
  var Key:= Format('%d|%d|%s', [FRows[pRow].ObjectOrdinal, FRows[pRow].Parent, LowerCase(Owner)]);
  var Group: TFontGroup;
  if not pGroups.TryGetValue(Key, Group) then
  begin
    Group:= Default(TFontGroup);
    Group.Row:= pRow;
    Group.SizeRow:= -1;
    Group.Prop:= Owner;
    pOrder.Add(Key);
  end;
  if SameText(Leaf, LEAF_NAME) and (Value <> '') then
  begin
    Group.Row:= pRow;
    Group.HasName:= True;
    Group.Font:= Value;
  end
  else if SameText(Leaf, LEAF_HEIGHT) then
  begin
    Group.Height:= Value;
    if Group.SizeRow < 0 then
      Group.SizeRow:= pRow;
  end
  else if SameText(Leaf, LEAF_SIZE) then
  begin
    Group.Size:= Value;
    Group.SizeRow:= pRow;
  end
  else if SameText(Leaf, LEAF_CHARSET) then
    Group.Charset:= Value
  else if SameText(Leaf, LEAF_STYLE) then
  begin
    Group.Style:= TRegEx.Replace(Value.Trim(['[', ']', ' ']), '\s*,\s*', ', ');
    if Group.Style = '' then
      Group.Style:= FONT_STYLE_REGULAR;
  end;
  pGroups.AddOrSetValue(Key, Group);
end;

{ Points as TFont.Size gives them; a positive height counts the line gap in and has no size in points. }
function SizeText(const pHeight, pSize: string; pPixels: Integer): string;
begin
  var Height: Integer;
  if pSize <> '' then
    Result:= pSize
  else if not TryStrToInt(pHeight, Height) then
    Result:= ''
  else if Height > 0 then
    Result:= Format('%d px', [Height])
  else
    Result:= IntToStr(MulDiv(-Height, POINTS_PER_INCH, pPixels));
end;

function TFormReader.PlaceOf(const pGroup: TFontGroup): TFontPlace;
begin
  Result:= Default(TFontPlace);
  Result.Kind:= if pGroup.HasName then fpkNamed else fpkNoName;
  Result.Source:= if FBinary then fsoDfmBinary else fsoDfm;
  Result.Font:= pGroup.Font;
  Result.UnitName:= ChangeFileExt(ExtractFileName(FPath), '');
  Result.Form:= if Length(FObjects) > 0 then FObjects[0].Name else '';
  Result.Component:= ComponentOf(FRows[pGroup.Row]);
  Result.Prop:= pGroup.Prop;
  Result.Size:= SizeText(pGroup.Height, pGroup.Size, FPixels);
  Result.Style:= pGroup.Style;
  Result.Charset:= pGroup.Charset;
  Result.FilePath:= FPath;
  Result.Line:= FRows[pGroup.Row].StartLine;
  Result.ObjectNo:= FRows[pGroup.Row].ObjectOrdinal;
  Result.ItemPath:= ItemPathOf(FRows[pGroup.Row]);
  Result.NameProp:= FRows[pGroup.Row].Name;
  Result.Pixels:= if FPixelsSet or (Length(FObjects) = 0) or not SameText(FObjects[0].ObjKind, 'inherited') then FPixels else 0;
  if pGroup.SizeRow < 0 then
    Exit;
  Result.SizeProp:= FRows[pGroup.SizeRow].Name;
  Result.SizeValue:= FRows[pGroup.SizeRow].ValueText;
  Result.SizeLine:= FRows[pGroup.SizeRow].StartLine;
end;

{ The object walk has no rows for an object inside a collection item, and none behind a syntax error. Every line that names a font
  and gave no row is a place all the same, without its component. }
procedure TFormReader.AddMissedLines(const pSeen: TDictionary<Integer, Boolean>);
begin
  var Lines:= FText.Replace(#13#10, #10).Split([#10]);
  var FontLine:= TRegEx.Create(FONT_LINE, [roIgnoreCase]);
  for var I:= 0 to High(Lines) do
  begin
    if pSeen.ContainsKey(I + 1) or not ContainsText(Lines[I], FONT_SUFFIX) then
      Continue;
    var Found:= FontLine.Match(Lines[I]);
    if not Found.Success then
      Continue;
    var Value:= Found.Groups[3].Value;
    if (Value.Trim = '') and (I < High(Lines)) then
      Value:= Lines[I + 1];  // a long value starts on the next line
    var Place:= Default(TFontPlace);
    if not DecodeStringLiteral(Value.Trim, Place.Font) or (Place.Font = '') then
      Continue;
    Place.Source:= if FBinary then fsoDfmBinary else fsoDfm;
    Place.UnitName:= ChangeFileExt(ExtractFileName(FPath), '');
    Place.Form:= if Length(FObjects) > 0 then FObjects[0].Name else '';
    Place.Component:= NOT_FOUND_COMPONENT;
    Place.Prop:= Found.Groups[1].Value + Found.Groups[2].Value;
    Place.FilePath:= FPath;
    Place.Line:= I + 1;
    Place.ObjectNo:= -1;
    Place.NameProp:= if Found.Groups[2].Value <> '' then Place.Prop else Place.Prop + '.' + LEAF_NAME;
    FPlaces.Add(Place);
  end;
end;

procedure TFormReader.Read;
begin
  var Source:= TFormSource.Read(FPath);
  FBinary:= Source.Binary;
  FGap:= Source.Gap;
  FText:= TEncoding.UTF8.GetString(Source.Bytes);
  if not ContainsText(FText, FONT_SUFFIX) then
    Exit;
  FObjects:= Source.Objects;
  FRows:= Source.Rows;
  BuildObjectPaths;
  BuildItemNos;
  var Groups:= TDictionary<string, TFontGroup>.Create;
  var Order:= TList<string>.Create;
  var Seen:= TDictionary<Integer, Boolean>.Create;
  try
    for var I:= 0 to High(FRows) do
    begin
      if (FRows[I].ObjectOrdinal = 0) and SameText(FRows[I].Name, PROP_PIXELS) then
      begin
        FPixels:= Max(1, StrToIntDef(FRows[I].ValueText, DEFAULT_PIXELS));
        FPixelsSet:= True;
      end;
      AddToGroup(Groups, Order, I);
      Seen.AddOrSetValue(FRows[I].StartLine, True);
    end;
    for var Key in Order do
      FPlaces.Add(PlaceOf(Groups[Key]));  // dl:ok dictionary-get-without-check@7f5a -- 2026-12-24 FONTS27: Order holds the keys AddToGroup put into Groups
    AddMissedLines(Seen);
  finally
    Seen.Free;
    Order.Free;
    Groups.Free;
  end;
end;

{ ---------- code ---------- }

procedure AddCodePlaces(const pUnits: TObjectList<TFontCodeUnit>; const pPlaces: TList<TFontPlace>);
const
  KINDS: array[TFontCodeKind] of TFontPlaceKind = (fpkNamed, fpkComputed, fpkCopied);
begin
  var Names:= TFontConstants.Create(pUnits);
  try
    for var CodeUnit in pUnits do
      for var Found in CodeUnit.FontPlaces(Names) do
      begin
        var Place:= Default(TFontPlace);
        Place.Kind:= KINDS[Found.Kind];
        Place.Source:= fsoCode;
        Place.Font:= Found.Font;
        Place.UnitName:= ChangeFileExt(ExtractFileName(CodeUnit.Path), '');
        Place.Component:= Found.Component;
        Place.Prop:= Found.Prop;
        Place.Text:= Found.Text;
        Place.FilePath:= CodeUnit.Path;
        Place.Line:= Found.Line;
        Place.ObjectNo:= -1;
        Place.Spans:= Found.Spans;
        Place.ConstPos:= Found.ConstPos;
        pPlaces.Add(Place);
      end;
  finally
    Names.Free;
  end;
end;

{ ---------- the report ---------- }

function ComparePlaces(const pA, pB: TFontPlace): Integer;
begin
  Result:= CompareText(pA.UnitName, pB.UnitName);
  if Result = 0 then
    Result:= CompareText(pA.FilePath, pB.FilePath);
  if Result = 0 then
    Result:= CompareValue(pA.Line, pB.Line);
  if Result = 0 then
    Result:= CompareText(pA.Component + ' ' + pA.Prop, pB.Component + ' ' + pB.Prop);
end;

function SizeRows(const pPlaces: TArray<TFontPlace>; const pNos: TArray<Integer>): TArray<TFontSizeRow>;
begin
  Result:= nil;
  var Index:= TDictionary<string, Integer>.Create;
  try
    for var No in pNos do
    begin
      var Key:= pPlaces[No].Size + '|' + pPlaces[No].Style;
      var At: Integer;
      if not Index.TryGetValue(Key, At) then
      begin
        At:= Length(Result);
        Index.Add(Key, At);
        var Row: TFontSizeRow;
        Row.Size:= pPlaces[No].Size;
        Row.Style:= pPlaces[No].Style;
        Row.Places:= 0;
        Result:= Result + [Row];
      end;
      Inc(Result[At].Places);
    end;
  finally
    Index.Free;
  end;
  TArray.Sort<TFontSizeRow>(Result, TComparer<TFontSizeRow>.Construct(
    function(const pA, pB: TFontSizeRow): Integer
    begin
      Result:= CompareValue(pB.Places, pA.Places);
      if Result = 0 then
        Result:= CompareText(pA.Size + '|' + pA.Style, pB.Size + '|' + pB.Style);
    end));
end;

function BasePathOf(const pPlace: TFontPlace): string;
begin
  Result:= ChangeFileExt(pPlace.FilePath, '');
end;

procedure BuildFonts(var pReport: TFontReport; const pLookup: TFontLookup);
begin
  var ByName:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  var ByKey:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  var Units:= TDictionary<string, Boolean>.Create;
  try
    for var I:= 0 to High(pReport.Places) do
    begin
      if pReport.Places[I].Kind <> fpkNamed then
        Continue;
      var Nos: TList<Integer>;
      var Name:= pReport.Places[I].Font;
      if not ByName.TryGetValue(Name, Nos) then
      begin
        Nos:= TList<Integer>.Create;
        ByName.Add(Name, Nos);
        var Spellings: TList<string>;
        if not ByKey.TryGetValue(FontKey(Name), Spellings) then
        begin
          Spellings:= TList<string>.Create;
          ByKey.Add(FontKey(Name), Spellings);
        end;
        Spellings.Add(Name);
      end;
      Nos.Add(I);
    end;
    for var Pair in ByName do
    begin
      var Row:= Default(TFontRow);
      Row.Name:= Pair.Key;
      Row.Origin:= FontOriginText(Pair.Key);
      var Known: TFontFact;
      FindFont(Pair.Key, Known);
      Row.OriginKey:= FONT_ORIGIN_NAMES[Known.Origin];
      Row.PlaceNos:= Pair.Value.ToArray;
      var Here:= LookAtFont(pLookup, Pair.Key);
      Row.Installed:= Here.State = fstInstalled;
      if Here.State = fstAlias then
        Row.Substitute:= Here.DrawnWith
      else
        Row.DrawnWith:= Here.DrawnWith;
      for var Other in ByKey[FontKey(Pair.Key)] do
        if Other <> Pair.Key then
          Row.Alike:= Row.Alike + [Other];
      TArray.Sort<string>(Row.Alike);
      Units.Clear;
      for var No in Row.PlaceNos do
        Units.AddOrSetValue(LowerCase(BasePathOf(pReport.Places[No])), True);
      Row.Units:= Units.Count;
      Row.Sizes:= SizeRows(pReport.Places, Row.PlaceNos);
      pReport.Fonts:= pReport.Fonts + [Row];
    end;
  finally
    Units.Free;
    ByKey.Free;
    ByName.Free;
  end;
  TArray.Sort<TFontRow>(pReport.Fonts, TComparer<TFontRow>.Construct(
    function(const pA, pB: TFontRow): Integer
    begin
      Result:= CompareValue(Length(pB.PlaceNos), Length(pA.PlaceNos));
      if Result = 0 then
        Result:= CompareText(pA.Name, pB.Name);
      if Result = 0 then
        Result:= CompareStr(pA.Name, pB.Name);
    end));
end;

{ The places are sorted by unit, so the places of one unit are one run. }
procedure BuildUnits(var pReport: TFontReport);

  procedure Count(var pUnit: TFontUnitRow; const pFont: string);
  begin
    for var I:= 0 to High(pUnit.Fonts) do  // dl:ok index-loop-to-for-in@2b40 -- 2026-12-24 FONTS27: the loop writes the element, for-in gives a copy
      if pUnit.Fonts[I].Name = pFont then
      begin
        Inc(pUnit.Fonts[I].Places);
        Exit;
      end;
    var Use: TFontUse;
    Use.Name:= pFont;
    Use.Places:= 1;
    pUnit.Fonts:= pUnit.Fonts + [Use];
  end;

begin
  for var Place in pReport.Places do
  begin
    if Place.Kind <> fpkNamed then
      Continue;
    var Last:= High(pReport.Units);
    if (Last < 0) or not SameText(pReport.Units[Last].BasePath, BasePathOf(Place)) then
    begin
      var Row:= Default(TFontUnitRow);
      Row.UnitName:= Place.UnitName;
      Row.BasePath:= BasePathOf(Place);
      pReport.Units:= pReport.Units + [Row];
      Last:= High(pReport.Units);
    end;
    Count(pReport.Units[Last], Place.Font);
  end;
  for var I:= 0 to High(pReport.Units) do  // dl:ok index-loop-to-for-in@caec -- 2026-12-24 FONTS27: the loop writes the element, for-in gives a copy
    TArray.Sort<TFontUse>(pReport.Units[I].Fonts, TComparer<TFontUse>.Construct(
      function(const pA, pB: TFontUse): Integer
      begin
        Result:= CompareValue(pB.Places, pA.Places);
        if Result = 0 then
          Result:= CompareStr(pA.Name, pB.Name);
      end));
end;

function TFontReport.CountOf(pKind: TFontPlaceKind): Integer;
begin
  Result:= 0;
  for var Place in Places do
    if Place.Kind = pKind then
      Inc(Result);
end;

procedure ReadForm(const pPath: string; const pPlaces: TList<TFontPlace>; var pReport: TFontReport);
begin
  var Reader:= TFormReader.Create(pPath, pPlaces);
  try
    Reader.Read;
    Inc(pReport.FormsRead);
    if Reader.Binary then
      Inc(pReport.BinaryForms);
    for var Gap in NameFormGaps(if Reader.Gap.Exists then [Reader.Gap] else nil, nil) do
    begin
      pReport.Problems:= pReport.Problems + [pPath + ': ' + Gap.Reason];
      pReport.Damaged:= pReport.Damaged + [pPath];
    end;
  finally
    Reader.Free;
  end;
end;

function ReadFontReport(const pSource: string; const pFiles: TArray<string>; const pLookup: TFontLookup): TFontReport;
begin
  Result:= Default(TFontReport);
  Result.Source:= pSource;
  var Places:= TList<TFontPlace>.Create;
  var CodeUnits:= TObjectList<TFontCodeUnit>.Create;
  var Done:= TDictionary<string, Boolean>.Create;
  try
    for var Path in pFiles do
    begin
      if not Done.TryAdd(LowerCase(Path), True) then
        Continue;
      try
        if SameText(ExtractFileExt(Path), '.dfm') then
          ReadForm(Path, Places, Result)
        else
        begin
          CodeUnits.Add(TFontCodeUnit.Create(Path, ReadSourceFileText(Path)));
          Inc(Result.UnitsRead);
        end;
      except
        on E: Exception do  // one unreadable file is named and must not cost the report of the others
        begin
          for var Gap in NameFormGaps([TFormGap.Make(Path, E.Message, False)], nil) do
            Result.Problems:= Result.Problems + [Path + ': ' + Gap.Reason];
          if E is not ESourceUnreadable then
            Result.Damaged:= Result.Damaged + [Path];
        end;
      end;
    end;
    AddCodePlaces(CodeUnits, Places);
    Places.Sort(TComparer<TFontPlace>.Construct(ComparePlaces));
    Result.Places:= Places.ToArray;
  finally
    Done.Free;
    CodeUnits.Free;
    Places.Free;
  end;
  BuildFonts(Result, pLookup);
  BuildUnits(Result);
end;

end.