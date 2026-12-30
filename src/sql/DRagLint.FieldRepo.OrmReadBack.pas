unit DRagLint.FieldRepo.OrmReadBack;

{ drag-lint 2.9 -- lane FEV29-D: the properties of hand-edited ORM units (i<T>.PAS, u<T>.PAS) compared with what the
  repository generates. A new property = a column to add, another type = a column to change, a removed one is only named.
  The generator output in memory is the measure, read by the same small parser as the files, so a unit nobody touched has
  no difference. The code events of the fields (DL_EVENT_SIDES) are never read or written here. }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.DfmRead;

type
  /// <summary>A table that is not in the repository, a folder that is not there.</summary>
  EFrOrmReadError = class(Exception);

  /// <summary>One property a type declares.</summary>
  TFrOrmProperty = record
    /// <summary>Name as declared.</summary>
    Name: string;
    /// <summary>Type as declared, without blanks.</summary>
    TypeName: string;
    /// <summary>1-based line of the name.</summary>
    Line: Integer;
    /// <summary>It has a write part.</summary>
    Writable: Boolean;
    /// <summary>It says `stored False`.</summary>
    NotStored: Boolean;
    /// <summary>It stands between {$IF...} and {$ENDIF}.</summary>
    Conditional: Boolean;
  end;

  /// <summary>The length (precision and scale) of a property whose declaration does not hold it.</summary>
  TFrOrmSize = record
    /// <summary>TABLE.FIELD, any case.</summary>
    Path: string;
    /// <summary>Length of a string or byte array, precision of a TBCD.</summary>
    Size: Integer;
    /// <summary>Decimals of a TBCD.</summary>
    Scale: Integer;
  end;

  /// <summary>The row one change writes.</summary>
  TFrOrmReadItem = record
    /// <summary>TABLE_NAME and FIELD_NAME.</summary>
    TableName: string;
    FieldName: string;
    /// <summary>The cells to write.</summary>
    Cells: TArray<TDfmrPair>;
  end;

  /// <summary>What reading back the units found.</summary>
  TFrOrmReadPlan = record
    /// <summary>Direction orm-to-repo; no change is checked.</summary>
    ChangeSet: TFrChangeSet;
    /// <summary>One per change, same order.</summary>
    Items: TArray<TFrOrmReadItem>;
    /// <summary>What is only named: removed properties, properties that are no column, tables without a unit.</summary>
    Notes: TArray<string>;
  end;

type
  /// <summary>How a property of a unit differs from the repository (2.14).</summary>
  /// <remarks>odMissing: the generator writes it, the unit has none of that name. odType: the column has a type the declared one does not fit.
  /// odNoColumn: the unit declares it for writing and the repository has no such column.</remarks>
  TFrOrmDriftKind = (odMissing, odType, odNoColumn);

  /// <summary>One difference between a unit and the repository (2.14).</summary>
  TFrOrmDrift = record
    Kind: TFrOrmDriftKind;
    /// <summary>The property.</summary>
    Name: string;
    /// <summary>Its type in the unit; '' for odMissing.</summary>
    Declared: string;
    /// <summary>The type the generator writes; '' for odNoColumn.</summary>
    Generated: string;
    /// <summary>1-based line in the unit; 0 for odMissing.</summary>
    Line: Integer;
  end;

/// <summary>Compares the properties of one unit i&lt;T&gt;.PAS or u&lt;T&gt;.PAS with what the repository generates today (2.14).</summary>
/// <param name="pRepo">Open repository; only read.</param>
/// <param name="pFile">The unit. The other one of the pair is read too when it stands beside it.</param>
/// <param name="pTable">Receives the table as the repository writes it; '' when the unit belongs to none.</param>
/// <returns>The differences in the order of the unit, missing ones last; nil when the unit belongs to no table of the repository.</returns>
/// <remarks>A type the column fits (Currency or TBCD for one NUMERIC) is no difference, and neither is a calculated field.</remarks>
function OrmUnitDrift(pRepo: TFDConnection; const pFile: string; out pTable: string): TArray<TFrOrmDrift>;

/// <summary>Compares the units of a folder with the repository.</summary>
/// <param name="pRepo">Open repository; only read.</param>
/// <param name="pCodeDir">Folder of the i and u units; sub folders are not read.</param>
/// <param name="pTables">Tables to read, any case; none = every table of the repository.</param>
/// <param name="pSizes">Sizes given by hand.</param>
/// <returns>The plan.</returns>
/// <exception cref="EFrOrmReadError">The folder or a named table is not there, or a size names no property that needs it.</exception>
function PlanOrmRead(pRepo: TFDConnection; const pCodeDir: string; const pTables: TArray<string>;
  const pSizes: TArray<TFrOrmSize>): TFrOrmReadPlan;

/// <summary>Writes the chosen changes to DL_FIELDS_INFO, all or none.</summary>
/// <param name="pRepo">Repository open for writing.</param>
/// <param name="pPlan">The plan.</param>
/// <param name="pChosen">Changes of the plan.</param>
/// <returns>One log line per change.</returns>
function ApplyOrmRead(pRepo: TFDConnection; const pPlan: TFrOrmReadPlan; const pChosen: TArray<TFrChange>): TArray<string>;

implementation

uses
  DRagLint.Sql.WideBind,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.AddColumn,
  DRagLint.FieldRepo.Alter,
  DRagLint.FieldRepo.AlterFacts,
  DRagLint.FieldRepo.DbProvider,
  DRagLint.FieldRepo.DbProviderFb,
  DRagLint.FieldRepo.DomainBind,
  DRagLint.FieldRepo.OrmGen,
  DRagLint.FieldRepo.OrmNames;

const
  INTF_TYPE_PREFIX = 'Imc';
  CLASS_TYPE_PREFIX = 'Tmc';
  CLASS_UNIT_PREFIX = 'u';
  FIELDS_TABLE = 'DL_FIELDS_INFO';
  COL_TABLE = 'TABLE_NAME';
  COL_FIELD = 'FIELD_NAME';
  COL_FIELD_TYPE = 'FIELD_TYPE';
  FIELD_KIND_COLUMN = '1';
  TYPE_HEAD = 3; // words of `Name = class`
  FB_CHAR = 14;
  FB_VARCHAR = 37;
  FB_BLOB = 261;
  FB_DECFLOAT = [24, 25];
  SQL_ROW = 'SELECT * FROM "DL_FIELDS_INFO" WHERE "TABLE_NAME" = :T AND "FIELD_NAME" = :F';
  SQL_ENUM_COLUMNS = 'SELECT "FIELD_NAME" FROM "DL_FIELDS_INFO" WHERE "TABLE_NAME" = :T AND "ISENUM" <> 0';

{ ---- the declarations of a unit ---- }

type
  TToken = record
    Text: string;
    Line: Integer;
    Conditional: Boolean;
  end;

  { The words and signs of the interface part; comments and strings are no tokens. }
  TDeclarationScanner = class
  strict private
    FText: string;
    FPos: Integer;
    FLine: Integer;
    FNesting: Integer; // open {$IF...} blocks
    FTokens: TList<TToken>;
    procedure SkipTo(const pEnd: string);
    procedure Directive(const pText: string);
    procedure Take(pLength: Integer);
    procedure Next;
    function WordLength: Integer;
  public
    constructor Create(const pText: string);
    destructor Destroy; override;
    function Scan: TArray<TToken>;
  end;

  { Walks over the members of one type. }
  TMemberReader = class
  strict private
    FTokens: TArray<TToken>;
    FAt: Integer;
    FFound: TArray<TFrOrmProperty>;
    function Text(pOffset: Integer = 0): string;
    function FindType(const pName: string): Boolean;
    procedure ReadProperty;
    procedure ReadMembers;
  public
    constructor Create(const pTokens: TArray<TToken>);
    function Execute(const pTypeName: string; out pProperties: TArray<TFrOrmProperty>): Boolean;
  end;

constructor TDeclarationScanner.Create(const pText: string);
begin
  inherited Create;
  FText := pText + #0;
  FPos := 1;
  FLine := 1;
  FTokens := TList<TToken>.Create;
end;

destructor TDeclarationScanner.Destroy;
begin
  FTokens.Free;
  inherited;
end;

{ Moves behind pEnd, or to the end of the text. }
procedure TDeclarationScanner.SkipTo(const pEnd: string);
var
  VEnd, VI: Integer;
begin
  VEnd := Pos(pEnd, FText, FPos);
  VEnd := if VEnd = 0 then Length(FText) else VEnd + Length(pEnd);
  for VI := FPos to VEnd - 1 do
    if FText[VI] = #10 then
      Inc(FLine);
  FPos := VEnd;
end;

procedure TDeclarationScanner.Directive(const pText: string);
begin
  if StartsText('{$ENDIF', pText) or StartsText('{$IFEND', pText) or StartsText('(*$ENDIF', pText) or StartsText('(*$IFEND', pText) then
    Dec(FNesting) // asked for first: IFEND starts with IF
  else if StartsText('{$IF', pText) or StartsText('(*$IF', pText) then
    Inc(FNesting);
end;

procedure TDeclarationScanner.Take(pLength: Integer);
var
  VToken: TToken;
begin
  VToken.Text := Copy(FText, FPos, pLength);
  VToken.Line := FLine;
  VToken.Conditional := FNesting > 0;
  FTokens.Add(VToken);
  Inc(FPos, pLength);
end;

function TDeclarationScanner.WordLength: Integer;
begin
  Result := 0;
  while CharInSet(FText[FPos + Result], ['A'..'Z', 'a'..'z', '0'..'9', '_', '&']) or (FText[FPos + Result] > #127) do
    Inc(Result);
end;

procedure TDeclarationScanner.Next;
var
  VStart: Integer;
begin
  VStart := FPos;
  case FText[FPos] of
    #10:
      begin
        Inc(FLine);
        Inc(FPos);
      end;
    #1..#9, #11..' ': Inc(FPos);
    '''':
      begin
        Inc(FPos);
        SkipTo('''');
      end;
    '{':
      begin
        SkipTo('}');
        Directive(Copy(FText, VStart, FPos - VStart));
      end;
    '/':
      if FText[FPos + 1] = '/' then
        SkipTo(#10)
      else
        Take(1);
    '(':
      if FText[FPos + 1] = '*' then
      begin
        SkipTo('*)');
        Directive(Copy(FText, VStart, FPos - VStart));
      end
      else
        Take(1);
  else
    Take(if WordLength > 0 then WordLength else 1);
  end;
end;

function TDeclarationScanner.Scan: TArray<TToken>;
begin
  while (FPos < Length(FText)) and ((FTokens.Count = 0) or not SameText(FTokens.Last.Text, 'implementation')) do
    Next;
  Result := FTokens.ToArray;
end;

constructor TMemberReader.Create(const pTokens: TArray<TToken>);
begin
  inherited Create;
  FTokens := pTokens;
end;

{ '' behind the last token }
function TMemberReader.Text(pOffset: Integer): string;
begin
  Result := if (FAt + pOffset >= 0) and (FAt + pOffset < Length(FTokens)) then FTokens[FAt + pOffset].Text else '';
end;

{ Moves behind the class or interface word of the declaration; a forward declaration (`= class;`) is none. }
function TMemberReader.FindType(const pName: string): Boolean;
begin
  Result := False;
  FAt := 0;
  while (FAt < Length(FTokens)) and not Result do
  begin
    Result := SameText(Text, pName) and (Text(1) = '=') and MatchText(Text(2), ['class', 'interface']) and (Text(TYPE_HEAD) <> ';');
    Inc(FAt, if Result then TYPE_HEAD else 1);
  end;
end;

{ FAt is on the word property; it is moved to the semicolon. }
procedure TMemberReader.ReadProperty;
var
  VItem: TFrOrmProperty;
  VClassProperty: Boolean;
begin
  VClassProperty := SameText(Text(-1), 'class');
  Inc(FAt);
  VItem := Default(TFrOrmProperty);
  VItem.Name := Text;
  if FAt < Length(FTokens) then
  begin
    VItem.Line := FTokens[FAt].Line;
    VItem.Conditional := FTokens[FAt].Conditional;
  end;
  if Text(1) = ':' then
  begin
    Inc(FAt, 2);
    while (Text <> '') and not MatchText(Text, [';', 'read', 'write', 'index', 'stored', 'default', 'nodefault', 'implements', 'readonly',
      'dispid']) do
    begin
      VItem.TypeName := VItem.TypeName + Text;
      Inc(FAt);
    end;
  end;
  while (Text <> '') and (Text <> ';') do
  begin
    VItem.Writable := VItem.Writable or SameText(Text, 'write');
    VItem.NotStored := VItem.NotStored or (SameText(Text, 'stored') and SameText(Text(1), 'False'));
    Inc(FAt);
  end;
  if (VItem.TypeName <> '') and not VClassProperty then // none for `property X;` and for an array property
    FFound := FFound + [VItem];
end;

procedure TMemberReader.ReadMembers;
var
  VDepth: Integer;
  VVisible: Boolean;
begin
  VDepth := 1;
  VVisible := True;
  while (FAt < Length(FTokens)) and (VDepth > 0) do
  begin
    if SameText(Text, 'end') then
      Dec(VDepth)
    else if MatchText(Text, ['record', 'object']) and MatchText(Text(-1), ['=', ':', 'packed', 'of']) or
      MatchText(Text, ['class', 'interface']) and (Text(-1) = '=') and not MatchText(Text(1), [';', 'of']) then
      Inc(VDepth) // a nested type
    else if (VDepth = 1) and MatchText(Text, ['private', 'protected']) then
      VVisible := False
    else if (VDepth = 1) and MatchText(Text, ['public', 'published']) then
      VVisible := True
    else if VVisible and (VDepth = 1) and SameText(Text, 'property') then
      ReadProperty;
    Inc(FAt);
  end;
end;

function TMemberReader.Execute(const pTypeName: string; out pProperties: TArray<TFrOrmProperty>): Boolean;
begin
  Result := FindType(pTypeName);
  if Result then
    ReadMembers;
  pProperties := FFound;
end;

{ The public and published properties a class or interface declares, in source order, without array properties, class
  properties and redeclarations (`property X;`). pFound = the unit declares the type. }
function ReadOrmProperties(const pText, pTypeName: string; out pFound: Boolean): TArray<TFrOrmProperty>;
var
  VScanner: TDeclarationScanner;
  VReader: TMemberReader;
begin
  VScanner := TDeclarationScanner.Create(pText);
  try
    VReader := TMemberReader.Create(VScanner.Scan);
    try
      pFound := VReader.Execute(pTypeName, Result);
    finally
      VReader.Free;
    end;
  finally
    VScanner.Free;
  end;
end;

{ ---- plan ---- }

type
  { One of the two units of a table. }
  TOrmSide = record
    FileName: string; // without the folder
    Found: Boolean;
    Properties: TArray<TFrOrmProperty>; // as the file has them
    Generated: TArray<TFrOrmProperty>;
    function Find(const pName: string; out pProperty: TFrOrmProperty): Boolean;
    function Was(const pName: string; out pProperty: TFrOrmProperty): Boolean;
    function Changed(const pProperty: TFrOrmProperty): Boolean;
    function Where(const pProperty: TFrOrmProperty): string;
  end;

  TOrmReader = class
  strict private
    FRepo: TFDConnection;
    FCodeDir: string;
    FSizes: TArray<TFrOrmSize>;
    FSizeUsed: TArray<Boolean>;
    FGenerator: TOrmGenerator;
    FPlan: TFrOrmReadPlan;
    FTable: TFrRepoTable;
    FTableName: string; // as the repository writes it
    FEnums: TArray<string>;
    FIntf: TOrmSide;
    FClass: TOrmSide;
    FDrift: TArray<TFrOrmDrift>;
    procedure Note(const pText: string);
    procedure ReadSide(var pSide: TOrmSide; const pUnitPrefix, pTypePrefix: string; pGenerated: TStrings);
    procedure ReadTable(const pTable: string);
    function FindSize(const pField: string; out pSize: TFrOrmSize): Boolean;
    function Disagreement(const pName: string): string;
    procedure Compare(const pProperty: TFrOrmProperty; const pSide: TOrmSide);
    procedure AddProperty(const pProperty: TFrOrmProperty; const pSide: TOrmSide);
    procedure ChangeProperty(const pProperty, pWas: TFrOrmProperty; const pSide: TOrmSide);
    procedure NoteRemoved(const pSide: TOrmSide);
    function DeclaredColumn(const pField, pTypeName: string): TFrNewColumn;
    procedure AddChange(pOp: TFrChangeOp; const pField, pOld: string; const pColumn: TFrNewColumn; const pBlocked: string);
    procedure AddDrift(pKind: TFrOrmDriftKind; const pProperty: TFrOrmProperty; const pGenerated: string);
    function CompareSide(const pSide: TOrmSide): TArray<TFrOrmDrift>;
  public
    constructor Create(pRepo: TFDConnection; const pCodeDir: string; const pSizes: TArray<TFrOrmSize>);
    destructor Destroy; override;
    function Execute(const pTables: TArray<string>): TFrOrmReadPlan;
    function Drift(const pFile: string; out pTable: string): TArray<TFrOrmDrift>;
  end;

function FindProperty(const pList: TArray<TFrOrmProperty>; const pName: string; out pProperty: TFrOrmProperty): Boolean;
var
  VItem: TFrOrmProperty;
begin
  Result := False;
  pProperty := Default(TFrOrmProperty);
  for VItem in pList do
    if SameText(VItem.Name, pName) then
    begin
      pProperty := VItem;
      Exit(True);
    end;
end;

{ A unit name in front of a type does not count: System.Integer = Integer. }
function SameTypeName(const pLeft, pRight: string): Boolean;
begin
  Result := SameText(pLeft.Substring(pLeft.LastIndexOf('.') + 1), pRight.Substring(pRight.LastIndexOf('.') + 1));
end;

function TOrmSide.Find(const pName: string; out pProperty: TFrOrmProperty): Boolean;
begin
  Result := FindProperty(Properties, pName, pProperty);
end;

function TOrmSide.Was(const pName: string; out pProperty: TFrOrmProperty): Boolean;
begin
  Result := FindProperty(Generated, pName, pProperty);
end;

function TOrmSide.Changed(const pProperty: TFrOrmProperty): Boolean;
var
  VWas: TFrOrmProperty;
begin
  Result := not Was(pProperty.Name, VWas) or not SameTypeName(VWas.TypeName, pProperty.TypeName);
end;

function TOrmSide.Where(const pProperty: TFrOrmProperty): string;
begin
  Result := Format('property %s: %s (%s:%d)', [pProperty.Name, pProperty.TypeName, FileName, pProperty.Line]);
end;

constructor TOrmReader.Create(pRepo: TFDConnection; const pCodeDir: string; const pSizes: TArray<TFrOrmSize>);
begin
  inherited Create;
  FRepo := pRepo;
  FCodeDir := pCodeDir;
  FSizes := pSizes;
  SetLength(FSizeUsed, Length(pSizes));
  FPlan.ChangeSet.Direction := fdOrmToRepo;
  FGenerator := TOrmGenerator.Create(pRepo);
  FGenerator.EnumSource := OrmEnumSourceFile([pCodeDir]);
  FGenerator.DomainBinds := LoadDomainBinds(pRepo);
end;

destructor TOrmReader.Destroy;
begin
  FGenerator.Free;
  inherited;
end;

procedure TOrmReader.Note(const pText: string);
begin
  FPlan.Notes := FPlan.Notes + [pText];
end;

procedure TOrmReader.ReadSide(var pSide: TOrmSide; const pUnitPrefix, pTypePrefix: string; pGenerated: TStrings);
var
  VIdent, VPath: string;
  VFound: Boolean;
begin
  VIdent := OrmIdentifier(FTableName);
  pSide := Default(TOrmSide);
  pSide.FileName := pUnitPrefix + VIdent + ORM_FILE_EXT;
  pSide.Generated := ReadOrmProperties(pGenerated.Text, pTypePrefix + VIdent, VFound);
  VPath := TPath.Combine(FCodeDir, pSide.FileName);
  if not TFile.Exists(VPath) then
    Exit;
  pSide.Properties := ReadOrmProperties(TSourceFile.ReadAllText(VPath), pTypePrefix + VIdent, pSide.Found);
  if not pSide.Found then
    Note(Format('not read: %s declares no %s', [pSide.FileName, pTypePrefix + VIdent]));
end;

procedure TOrmReader.ReadTable(const pTable: string);
var
  VIntf, VClass, VRefused: TStringList;
  VQuery: TFDQuery;
  VProperty: TFrOrmProperty;
  VOther: TFrOrmProperty;
begin
  FTableName := pTable;
  VIntf := TStringList.Create;
  VClass := TStringList.Create;
  VRefused := TStringList.Create;
  VQuery := TFDQuery.Create(nil);
  try
    if RefuseTypeless(FRepo, pTable, ORM_INTF_PREFIX + OrmIdentifier(pTable) + ORM_FILE_EXT, VRefused) then
    begin
      Note('not read: ' + Trim(VRefused.Text));
      Exit;
    end;
    FGenerator.GenerateNewTableObject(pTable, VIntf, VClass);
    ReadSide(FIntf, ORM_INTF_PREFIX, INTF_TYPE_PREFIX, VIntf);
    ReadSide(FClass, CLASS_UNIT_PREFIX, CLASS_TYPE_PREFIX, VClass);
    if not (FIntf.Found or FClass.Found) then
    begin
      Note('no unit: ' + pTable);
      Exit;
    end;
    FTable := ReadRepoTable(FRepo, pTable);
    FEnums := nil;
    VQuery.Connection := FRepo;
    OpenWide(VQuery, SQL_ENUM_COLUMNS, [pTable]);
    while not VQuery.Eof do
    begin
      FEnums := FEnums + [VQuery.Fields[0].AsString];
      VQuery.Next;
    end;
    for VProperty in FClass.Properties do
      Compare(VProperty, FClass);
    for VProperty in FIntf.Properties do
      if not FClass.Find(VProperty.Name, VOther) then
        Compare(VProperty, FIntf);
    NoteRemoved(FIntf);
    NoteRemoved(FClass);
  finally
    VQuery.Free;
    VRefused.Free;
    VClass.Free;
    VIntf.Free;
  end;
end;

procedure TOrmReader.NoteRemoved(const pSide: TOrmSide);
var
  VWas, VNow: TFrOrmProperty;
begin
  if pSide.Found then
    for VWas in pSide.Generated do
      if not pSide.Find(VWas.Name, VNow) then
        Note(Format('removed: %s.%s is not in %s; the column stays', [FTableName, VWas.Name, pSide.FileName]));
end;

{ '' or the sentence for a property the two units declare with different types. }
function TOrmReader.Disagreement(const pName: string): string;
var
  VIntf, VClass: TFrOrmProperty;
begin
  Result := '';
  if FIntf.Find(pName, VIntf) and FClass.Find(pName, VClass) and not SameTypeName(VIntf.TypeName, VClass.TypeName) then
    Result := Format('%s says %s, %s says %s', [FIntf.FileName, VIntf.TypeName, FClass.FileName, VClass.TypeName]);
end;

{ True when a column of this type is what a property of the declared type needs: no change of the column. }
function FitsColumn(const pTypeName: string; const pStored: TFrTypeFacts; const pDeclared: TFrNewColumn): Boolean;
var
  VName: string;
  VBytes, VChars: Boolean;
begin
  VName := pTypeName.Substring(pTypeName.LastIndexOf('.') + 1);
  VBytes := pStored.SubType = 1; // OCTETS for characters, NUMERIC for numbers
  VChars := pStored.FieldType in [FB_CHAR, FB_VARCHAR];
  if MatchText(VName, ['Currency', 'TBCD']) then
    Result := (pStored.FieldType in FB_DECFLOAT) or (pStored.SubType <> 0) and not VChars and (pStored.FieldType <> FB_BLOB)
  else if EndsText('string', VName) then
    Result := VChars and not VBytes
  else if SameText(VName, 'TBytes') and VChars then
    Result := VBytes
  else
    Result := (pDeclared.Problem = '') and (pDeclared.DataType.FieldType = pStored.FieldType)
      and (pDeclared.DataType.SubType = pStored.SubType);
end;

procedure TOrmReader.Compare(const pProperty: TFrOrmProperty; const pSide: TOrmSide);
var
  VWas, VIntf: TFrOrmProperty;
begin
  if not pSide.Was(pProperty.Name, VWas) then
    AddProperty(pProperty, pSide)
  else if pSide.Changed(pProperty) then
    ChangeProperty(pProperty, VWas, pSide)
  else if FIntf.Find(pProperty.Name, VIntf) and FIntf.Changed(VIntf) then
    ChangeProperty(VIntf, VWas, FIntf); // only the interface was edited
end;

function TOrmReader.FindSize(const pField: string; out pSize: TFrOrmSize): Boolean;
var
  VI: Integer;
begin
  Result := False;
  pSize := Default(TFrOrmSize);
  for VI := 0 to High(FSizes) do
    if SameText(FSizes[VI].Path, FTableName + '.' + pField) then
    begin
      pSize := FSizes[VI];
      FSizeUsed[VI] := True;
      Exit(True);
    end;
end;

function TOrmReader.DeclaredColumn(const pField, pTypeName: string): TFrNewColumn;
var
  VSize: TFrOrmSize;
  VSized: Boolean;
begin
  VSized := FindSize(pField, VSize);
  if not VSized and (ColumnOfDelphiType(pTypeName, 1, 0).Problem = '')
    and (ColumnOfDelphiType(pTypeName, 0, 0).Problem <> '') then
  begin
    Result := ColumnOfDelphiType(pTypeName, 0, 0);
    Result.Problem := Format('%s; give it: --size %s.%s=<%s>', [Result.Problem, FTableName, pField,
      if EndsText('TBCD', pTypeName) then 'precision,scale' else 'length']);
  end
  else
    Result := ColumnOfDelphiType(pTypeName, VSize.Size, VSize.Scale);
  FitToRepository(FRepo, Result);
end;

procedure TOrmReader.AddChange(pOp: TFrChangeOp; const pField, pOld: string; const pColumn: TFrNewColumn; const pBlocked: string);
var
  VChange: TFrChange;
  VItem: TFrOrmReadItem;
begin
  VChange := Default(TFrChange);
  VChange.Id := Length(FPlan.ChangeSet.Changes) + 1;
  VChange.Op := pOp;
  VChange.Target := FIELDS_TABLE + ' ' + FTableName + '|' + pField;
  VChange.Prop := if pOp = fcoUpdate then COL_FIELD_TYPE else '';
  VChange.OldValue := pOld;
  VChange.NewValue := (if pColumn.Problem = '' then pColumn.TypeText + '; ' else '') + 'from ' + pColumn.Source;
  VChange.Blocked := if pBlocked <> '' then pBlocked else pColumn.Problem;
  VItem.TableName := FTableName;
  VItem.FieldName := pField;
  VItem.Cells := if VChange.Blocked <> '' then nil
    else if pOp = fcoAddColumn then NewColumnCells(FRepo, pColumn.DataType)
    else ColumnTypeCells(FRepo, pColumn.DataType);
  FPlan.ChangeSet.Changes := FPlan.ChangeSet.Changes + [VChange];
  FPlan.Items := FPlan.Items + [VItem];
end;

procedure TOrmReader.AddProperty(const pProperty: TFrOrmProperty; const pSide: TOrmSide);
var
  VColumn: TFrNewColumn;
  VStored: TFrRepoColumn;
  VField, VBlocked, VOther: string;
begin
  VField := UpperCase(pProperty.Name);
  for VOther in FTable.OtherRows do
    if SameText(OrmIdentifier(VOther), pProperty.Name) then
    begin
      Note(Format('not a column: %s.%s is a calculated or lookup field of the repository', [FTableName, pProperty.Name]));
      Exit;
    end;
  for VStored in FTable.Columns do
    if SameText(VStored.Name, VField) then // a unit of 2.8: the property MODIFIED of a column whose property is MODIFIED_2 since 2.9
    begin
      Note(Format('not a new column: %s.%s is the column %s, whose property has another name now; run repo update-orm', [FTableName,
        pProperty.Name, VStored.Name]));
      Exit;
    end;
  if (not pProperty.Writable) or pProperty.NotStored then
  begin
    Note(Format('not a column: %s.%s in %s:%d is %s', [FTableName, pProperty.Name, pSide.FileName, pProperty.Line,
      if pProperty.NotStored then 'stored False' else 'read only']));
    Exit;
  end;
  VColumn := DeclaredColumn(VField, pProperty.TypeName);
  VColumn.Source := pSide.Where(pProperty);
  VBlocked := Disagreement(pProperty.Name);
  if (VBlocked = '') and pProperty.Conditional then
    VBlocked := 'the property stands in an {$IF} block: which column it is depends on the build';
  if VBlocked = '' then
    VBlocked := NewColumnNameProblem(VField);
  AddChange(fcoAddColumn, VField, '', VColumn, VBlocked);
  AddDrift(odNoColumn, pProperty, '');
end;

procedure TOrmReader.ChangeProperty(const pProperty, pWas: TFrOrmProperty; const pSide: TOrmSide);
var
  VStored: TFrRepoColumn;
  VNames, VIdents: TArray<string>;
  VColumn: TFrNewColumn;
  VBlocked: string;
  VI: Integer;
begin
  VNames := nil;
  for VStored in FTable.Columns do
    VNames := VNames + [VStored.Name];
  VIdents := OrmColumnIdentifiers(VNames);
  VI := IndexText(pProperty.Name, VIdents);
  if VI < 0 then // the stored value of a converted column and other properties that are no column
  begin
    Note(Format('not a column: %s.%s is declared %s, the generator writes %s', [FTableName, pProperty.Name, pProperty.TypeName,
      pWas.TypeName]));
    Exit;
  end;
  VStored := FTable.Columns[VI];
  VColumn := DeclaredColumn(VStored.Name, pProperty.TypeName);
  VColumn.Source := pSide.Where(pProperty);
  VBlocked := Disagreement(pProperty.Name);
  if (VBlocked = '') and FitsColumn(pProperty.TypeName, VStored.DataType, VColumn) then
  begin
    Note(Format('same column: %s.%s is declared %s, the generator writes %s; the column type is the same', [FTableName, pProperty.Name,
      pProperty.TypeName, pWas.TypeName]));
    Exit;
  end;
  if (VBlocked = '') and pProperty.Conditional then
    VBlocked := 'the property stands in an {$IF} block: which type it has depends on the build';
  if (VBlocked = '') and (VStored.DomainName <> '') and not StartsText('RDB$', VStored.DomainName) then
    VBlocked := 'the column has the domain ' + VStored.DomainName + ': change the domain or give the column another one';
  if (VBlocked = '') and MatchText(VStored.Name, FEnums) then
    VBlocked := 'the repository says the column holds an enumeration: change that first';
  AddChange(fcoUpdate, VStored.Name, FirebirdDialect.TypeClause(VStored.DataType, True), VColumn, VBlocked);
  AddDrift(odType, pProperty, pWas.TypeName);
end;

procedure TOrmReader.AddDrift(pKind: TFrOrmDriftKind; const pProperty: TFrOrmProperty; const pGenerated: string);
var
  VDrift: TFrOrmDrift;
begin
  VDrift.Kind := pKind;
  VDrift.Name := pProperty.Name;
  VDrift.Declared := pProperty.TypeName;
  VDrift.Generated := pGenerated;
  VDrift.Line := pProperty.Line;
  FDrift := FDrift + [VDrift];
end;

{ What one unit of the pair has differently; the other one can be right. }
function TOrmReader.CompareSide(const pSide: TOrmSide): TArray<TFrOrmDrift>;
var
  VProperty, VWas, VNow: TFrOrmProperty;
begin
  FDrift := nil;
  for VProperty in pSide.Properties do
    if not pSide.Was(VProperty.Name, VWas) then
      AddProperty(VProperty, pSide)
    else if pSide.Changed(VProperty) then
      ChangeProperty(VProperty, VWas, pSide);
  for VWas in pSide.Generated do
    if not pSide.Find(VWas.Name, VNow) then
    begin
      VNow.Name := VWas.Name;
      AddDrift(odMissing, VNow, VWas.TypeName);
    end;
  Result := FDrift;
end;

function TOrmReader.Drift(const pFile: string; out pTable: string): TArray<TFrOrmDrift>;
var
  VName, VTable: string;
begin
  Result := nil;
  pTable := '';
  VName := ExtractFileName(pFile);
  for VTable in FGenerator.TableNames do
    if MatchText(VName, [ORM_INTF_PREFIX + OrmIdentifier(VTable) + ORM_FILE_EXT, CLASS_UNIT_PREFIX + OrmIdentifier(VTable) + ORM_FILE_EXT]) then
      pTable := VTable;
  if pTable = '' then
    Exit;
  ReadTable(pTable);
  if FIntf.Found and SameText(VName, FIntf.FileName) then
    Result := CompareSide(FIntf)
  else if FClass.Found and SameText(VName, FClass.FileName) then
    Result := CompareSide(FClass);
end;

function TOrmReader.Execute(const pTables: TArray<string>): TFrOrmReadPlan;
var
  VAll: TArray<string>;
  VTable: string;
  VI: Integer;
begin
  VAll := FGenerator.TableNames;
  for VTable in pTables do
    if not MatchText(VTable, VAll) then
      raise EFrOrmReadError.Create('the repository has no table ' + VTable);
  for VTable in VAll do
    if (pTables = nil) or MatchText(VTable, pTables) then
      ReadTable(VTable);
  for VI := 0 to High(FSizes) do
    if not FSizeUsed[VI] then
      raise EFrOrmReadError.CreateFmt('--size %s names no new or changed property', [FSizes[VI].Path]);
  Result := FPlan;
end;

function PlanOrmRead(pRepo: TFDConnection; const pCodeDir: string; const pTables: TArray<string>;
  const pSizes: TArray<TFrOrmSize>): TFrOrmReadPlan;
var
  VReader: TOrmReader;
begin
  if not TDirectory.Exists(pCodeDir) then
    raise EFrOrmReadError.Create('the folder does not exist: ' + pCodeDir);
  VReader := TOrmReader.Create(pRepo, pCodeDir, pSizes);
  try
    Result := VReader.Execute(pTables);
  finally
    VReader.Free;
  end;
end;

function OrmUnitDrift(pRepo: TFDConnection; const pFile: string; out pTable: string): TArray<TFrOrmDrift>;
var
  VReader: TOrmReader;
begin
  VReader := TOrmReader.Create(pRepo, ExtractFileDir(pFile), nil);
  try
    Result := VReader.Drift(pFile, pTable);
  finally
    VReader.Free;
  end;
end;

{ ---- apply ---- }

procedure WriteRow(pQuery: TFDQuery; const pChange: TFrChange; const pItem: TFrOrmReadItem);
var
  VCell: TDfmrPair;
  VPosition: Integer;
begin
  VPosition := if pChange.Op = fcoAddColumn then NextFieldPosition(pQuery.Connection as TFDConnection, pItem.TableName) else -1;
  OpenWide(pQuery, SQL_ROW, [pItem.TableName, pItem.FieldName]);
  if (pChange.Op = fcoAddColumn) <> pQuery.Eof then
    raise EFrOrmReadError.CreateFmt('change %d: the row of %s %s', [pChange.Id, pChange.Target,
      if pQuery.Eof then 'does not exist' else 'already exists']);
  if pChange.Op = fcoAddColumn then
  begin
    pQuery.Append;
    pQuery.FieldByName(COL_TABLE).AsString := pItem.TableName;
    pQuery.FieldByName(COL_FIELD).AsString := pItem.FieldName;
    pQuery.FieldByName('FIELD_KIND').AsString := FIELD_KIND_COLUMN;
    pQuery.FieldByName('ISCALCULATED').AsBoolean := False;
    pQuery.FieldByName('ISLOOKUP').AsBoolean := False;
    pQuery.FieldByName('VISIBLE').AsBoolean := True;
  end
  else
    pQuery.Edit;
  for VCell in pItem.Cells do
    if VCell.Value = '' then
      pQuery.FieldByName(VCell.Name).Clear
    else
      pQuery.FieldByName(VCell.Name).AsString := VCell.Value;
  if pChange.Op = fcoAddColumn then
    CompleteNewRow(pQuery, VPosition);
  pQuery.Post;
  pQuery.Close;
end;

function ApplyOrmRead(pRepo: TFDConnection; const pPlan: TFrOrmReadPlan; const pChosen: TArray<TFrChange>): TArray<string>;
var
  VChange: TFrChange;
  VQuery: TFDQuery;
begin
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.UpdateOptions.CheckRequired := False; // a NOT NULL column that is not set takes its SQL default
    pRepo.StartTransaction;
    try
      for VChange in pChosen do
      begin
        WriteRow(VQuery, VChange, pPlan.Items[VChange.Id - 1]);
        Result := Result + [ApplyLogLine(VChange)];
      end;
      pRepo.Commit;
    except
      VQuery.Close;
      pRepo.Rollback;
      raise;
    end;
  finally
    VQuery.Free;
  end;
end;

end.
