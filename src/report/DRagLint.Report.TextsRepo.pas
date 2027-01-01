unit DRagLint.Report.TextsRepo;

{ drag-lint 2.17, translation helper, lane TRANSA317: the texts of the field repository: labels, long labels and descriptions of fields,
  captions of grid columns and bands, texts of values, messages of constraints. Read-only, any version of the repository. }

interface

uses
  DRagLint.Report.Texts;

/// <summary>The texts of pInput.RepoFile.</summary>
/// <returns>A new source. Without a repository it gives nothing.</returns>
/// <remarks>Collect raises ERepoError for a file that is no repository or is newer than this program.</remarks>
function RepoTextSource: ITextSource;

implementation

uses
  System.SysUtils,
  Data.DB,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema;

type
  { One column that holds texts. }
  TTextColumn = record
    Table: string;
    { The key columns; the names in them name the text. }
    Owner: string;
    Column: string;
    { The first part of the key: field, value .. }
    What: string;
    Kind: TTextKind;
    { Why it is no text for the user; '' = it is one. }
    NoText: string;
  end;

  TRepoTextSource = class(TInterfacedObject, ITextSource)
  private
    procedure ReadColumn(const pRepo: TFDConnection; const pColumn: TTextColumn; pMaxLength: Integer; const pFile: string; const pTexts: TTextList);
  public
    procedure Collect(const pInput: TTextInput; const pTexts: TTextList);
  end;

const
  FOR_DEVELOPERS = 'description for developers';
  T_FIELDS = 'DL_FIELDS_INFO';
  T_VALUES = 'DL_ENUMVALUES';
  FIELD_OWNER = 'TABLE_NAME,FIELD_NAME';
  VALUE_OWNER = 'ENUMTYPE,NAME';
  TEXT_COLUMNS_OF_REPO: array[0..9] of TTextColumn = (
    (Table: T_FIELDS; Owner: FIELD_OWNER; Column: 'DISPLAY_LABEL'; What: 'field'; Kind: tkRepoField),
    (Table: T_FIELDS; Owner: FIELD_OWNER; Column: REPO_COL_LONG_LABEL; What: 'field'; Kind: tkRepoField),
    (Table: T_FIELDS; Owner: FIELD_OWNER; Column: 'DOCUMENTATION'; What: 'field'; Kind: tkRepoField; NoText: FOR_DEVELOPERS),
    (Table: T_FIELDS; Owner: FIELD_OWNER; Column: REPO_COL_DB_DESCRIPTION; What: 'field'; Kind: tkRepoField; NoText: FOR_DEVELOPERS),
    (Table: REPO_TABLE_GRID_COLUMNS; Owner: 'FORM_NAME,VIEW_NAME,COLUMN_NAME'; Column: REPO_COL_CAPTION; What: 'grid'; Kind: tkRepoGrid),
    (Table: REPO_TABLE_GRID_CONTAINERS; Owner: 'FORM_NAME,VIEW_NAME,CONTAINER_NAME'; Column: REPO_COL_CAPTION; What: 'band'; Kind: tkRepoGrid),
    (Table: T_VALUES; Owner: VALUE_OWNER; Column: 'ESTRING'; What: 'value'; Kind: tkRepoValue),
    (Table: T_VALUES; Owner: VALUE_OWNER; Column: REPO_COL_ENUM_CAPTION; What: 'value'; Kind: tkRepoValue),
    (Table: T_VALUES; Owner: VALUE_OWNER; Column: 'DOCUMENTATION'; What: 'value'; Kind: tkRepoValue; NoText: FOR_DEVELOPERS),
    (Table: 'DL_ERROR_MESSAGES'; Owner: 'CONSTRAINT_NAME'; Column: 'MESSAGE_STRING'; What: 'message'; Kind: tkRepoMessage));

{ The column as the version of this repository has it; False = it has none. }
function FindColumn(const pTables: TArray<TRepoTable>; const pColumn: TTextColumn; out pMaxLength: Integer): Boolean;
begin
  Result:= False;
  for var Table in pTables do
    if SameText(Table.Name, pColumn.Table) then
      for var Column in Table.Columns do
        if SameText(Column.Name, pColumn.Column) then
        begin
          pMaxLength:= Column.MaxLen;
          Exit(True);
        end;
end;

procedure TRepoTextSource.ReadColumn(const pRepo: TFDConnection; const pColumn: TTextColumn; pMaxLength: Integer; const pFile: string; const pTexts: TTextList);
begin
  var Query:= TFDQuery.Create(nil);
  try
    Query.Connection:= pRepo;
    { the names are constants of this unit }
    Query.Open(Format('SELECT %0:s, %1:s FROM %2:s WHERE %0:s <> '''' ORDER BY %1:s', [pColumn.Column, pColumn.Owner, pColumn.Table]));  // dl:ok sql-injection-format@2b64 -- REVIEWED 2026-12-31 TRANSA317: names of tables and columns from a constant of this unit; a name cannot be a parameter
    while not Query.Eof do
    begin
      var Names: TArray<string>:= nil;
      for var I:= 1 to Query.FieldCount - 1 do
        Names:= Names + [Query.Fields[I].AsString.Trim];
      var Row:= Default(TUserText);
      Row.Text:= Query.Fields[0].AsString;
      Row.Place:= string.Join('.', Names);
      Row.Key:= RepoTextKey(pColumn.What, Row.Place, pColumn.Column);
      Row.Kind:= pColumn.Kind;
      Row.FilePath:= pFile;
      Row.Prop:= pColumn.Column;
      Row.MaxLength:= pMaxLength;
      Row.NoText:= if pColumn.NoText <> '' then pColumn.NoText else NoTextReason(Row.Text);
      { a label that is still the name of the field was never written by anybody }
      if (Row.NoText = '') and SameText(Row.Text, Names[High(Names)]) and LooksLikeName(Row.Text) then
        Row.NoText:= 'name of the field';
      pTexts.Add(Row);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

procedure TRepoTextSource.Collect(const pInput: TTextInput; const pTexts: TTextList);
begin
  if pInput.RepoFile = '' then
    Exit;
  var Repo:= OpenRepository(pInput.RepoFile, True);
  try
    var Tables:= RepoTablesFor(RepoSchemaVersion(Repo));
    for var Column in TEXT_COLUMNS_OF_REPO do
    begin
      var MaxLength:= 0;
      if FindColumn(Tables, Column, MaxLength) then
        ReadColumn(Repo, Column, MaxLength, pInput.RepoFile, pTexts);
    end;
  finally
    Repo.Free;
  end;
end;

function RepoTextSource: ITextSource;
begin
  Result:= TRepoTextSource.Create;
end;

end.
