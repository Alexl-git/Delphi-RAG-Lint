unit DRagLint.FieldRepo.RuntimeSources;

{ drag-lint 2.16 -- lane FIELDREPO316: the data sources a program connects while it runs, read from a project index. A form of a view
  model program states no DataSet in its DFM; the constructor says `dsrOrders.DataSet := FViewModel.OrdersMT`. The commands of the
  field repository read DFMs, so they do not see such a dataset. This unit only finds the places and says whose dataset it is; it
  changes nothing and never guesses a table. }

interface

uses
  FireDAC.Comp.Client;

type
  /// <summary>Whose dataset or data source a place hands over.</summary>
  /// <remarks>rskViewModel: a member of a class, interface or record that has no form. rskForm: a member of another form or data module. rskOwn: the class
  /// that runs the code has it itself. rskPassed: a parameter or a local variable. rskCleared: nil. rskUnclear: anything else, for
  /// example the result of a call, or a source file that changed since the index was made.</remarks>
  TRuntimeSourceKind = (rskViewModel, rskForm, rskOwn, rskPassed, rskCleared, rskUnclear);

  /// <summary>One assignment to DataSet of a data source or grid view, or to DataSource of a control.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TRuntimeSource = record
    /// <summary>The unit, as the index names it.</summary>
    FileName: string;
    /// <summary>1-based line of the member name.</summary>
    Line: Integer;
    /// <summary>The class whose method has the statement; '' = a routine.</summary>
    ClassName: string;
    /// <summary>What stands before the member, e.g. dsrOrders.</summary>
    Component: string;
    /// <summary>DataSet or DataSource.</summary>
    Member: string;
    /// <summary>The text on the right side, without line ends; '' = the source does not match the index.</summary>
    Value: string;
    /// <summary>The class that declares the last name on the right side; '' = not known.</summary>
    Owner: string;
    /// <summary>Whose it is.</summary>
    Kind: TRuntimeSourceKind;
  end;

  /// <summary>A data source of a form with no DataSet in the DFM and no assignment in the index.</summary>
  TOpenDataSource = record
    /// <summary>The DFM.</summary>
    FileName: string;
    /// <summary>1-based line of the object.</summary>
    Line: Integer;
    /// <summary>The class of the form.</summary>
    FormClass: string;
    /// <summary>The component.</summary>
    Component: string;
  end;

const
  /// <summary>The words of the kinds in a report and in the JSON.</summary>
  RUNTIME_SOURCE_WORDS: array[TRuntimeSourceKind] of string = ('view-model', 'other-form', 'own', 'passed-in', 'cleared', 'not-clear');

/// <summary>Finds every place of a project that connects a data source, grid view or control in code.</summary>
/// <param name="pIndex">An open project index; only read.</param>
/// <returns>In file and line order. A Field.DataSet assignment is none of them: it makes a field.</returns>
function RuntimeSources(pIndex: TFDConnection): TArray<TRuntimeSource>;

/// <summary>Finds the data sources of forms that get no dataset in the DFM and none in RuntimeSources.</summary>
/// <param name="pIndex">An open project index; only read.</param>
/// <param name="pSources">What RuntimeSources returned.</param>
/// <returns>In file and line order. An inherited component is left out: the ancestor form has it.</returns>
function OpenDataSources(pIndex: TFDConnection; const pSources: TArray<TRuntimeSource>): TArray<TOpenDataSource>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.HandlersRegions;

const
  MAX_VALUE = 300; // characters of a right side that are read
  { read by position: file id, path, line, column, end column, member, receiver, class }
  SQL_PLACES = 'SELECT F."id" AS "fid", F."path", R."start_line", R."start_col", R."end_col", R."name_text", R."receiver_text", ' +
    'COALESCE(C."name", '''') AS "cls" FROM "refs" R JOIN "files" F ON F."id" = R."file_id" LEFT JOIN "symbols" E ON E."id" = R."enclosing_symbol_id" ' +
    'LEFT JOIN "symbols" C ON C."id" = E."parent_id" AND C."kind" = ''class'' LEFT JOIN "symbols" M ON M."id" = R."symbol_id" ' +
    { a table can have a column DATASOURCE: its property is a number or a text }
    'WHERE LOWER(COALESCE(M."signature", '''')) NOT IN (''integer'', ''smallint'', ''int64'', ''word'', ''byte'', ''cardinal'', ''boolean'', ''string'', ''double'', ' +
    '''extended'', ''single'', ''currency'', ''tdatetime'', ''tdate'', ''ttime'', ''char'', ''ansistring'', ''widestring'') AND R."kind" = ''member-access'' AND R."access_mode" = ''write'' ' +
    'AND ((R."name_text" = ''DataSet'' COLLATE NOCASE AND COALESCE(R."receiver_type_text", '''') NOT LIKE ''%Field'' AND ' +
    'COALESCE(R."external_target", '''') <> ''Data.DB.TField.DataSet'') OR (R."name_text" = ''DataSource'' COLLATE NOCASE AND ' +
    'COALESCE(R."receiver_type_text", '''') NOT LIKE ''%DataLink'')) ORDER BY F."path", R."start_line", R."start_col"';
  { what the last name of the right side stands for }
  SQL_VALUE = 'SELECT S."kind", COALESCE(P."name", '''') AS "owner", COALESCE(P."kind", '''') AS "owner_kind", ' +
    'EXISTS (SELECT 1 FROM "dfm_objects" O WHERE O."ordinal" = 0 AND O."class_name" = P."name" COLLATE NOCASE) AS "is_form" ' +
    'FROM "refs" R JOIN "symbols" S ON S."id" = R."symbol_id" LEFT JOIN "symbols" P ON P."id" = S."parent_id" ' +
    'WHERE R."file_id" = :F AND R."start_line" = :L AND R."start_col" = :C ORDER BY R."id"';
  SQL_OPEN = 'SELECT F."path", O."start_line", O."name", R."class_name" FROM "dfm_objects" O JOIN "files" F ON F."id" = O."file_id" ' +
    'JOIN "dfm_objects" R ON R."file_id" = O."file_id" AND R."ordinal" = 0 WHERE O."class_name" LIKE ''%DataSource'' AND O."obj_kind" <> ''inherited'' ' +
    'AND NOT EXISTS (SELECT 1 FROM "dfm_properties" P WHERE P."file_id" = O."file_id" AND P."object_ordinal" = O."ordinal" AND P."name" = ''DataSet'') ' +
    'ORDER BY F."path", O."start_line"';
  PAT_COMMENT = '(''[^''\n]*'')|\{[^}]*\}|//[^\n]*|\(\*.*?\*\)';
  PAT_PATH = '^[A-Za-z_]\w*(?:\s*\.\s*[A-Za-z_]\w*)*$';
  PAT_ASSIGN = '^\s*:=\s*';
  NIL_WORD = 'nil';
  TYPE_KINDS: array[0..2] of string = ('class', 'interface', 'record');
  LOCAL_KINDS: array[0..1] of string = ('local_var', 'param');

type
  { The code of one unit, comments and texts blanked, by offset. }
  TUnitCode = record
    FileName: string;
    Raw: string; // as it is in the file, same offsets
    Code: string;
    Starts: TArray<Integer>; // 0-based offset of each line
    procedure Load(const pFileName: string);
    function Offset(pLine, pCol: Integer): Integer;
    procedure Position(pOffset: Integer; out pLine, pCol: Integer);
  end;

procedure TUnitCode.Load(const pFileName: string);
var
  VI: Integer;
begin
  FileName := pFileName;
  Raw := '';
  Code := '';
  Starts := [0];
  if not TFile.Exists(pFileName) then
    Exit;
  Raw := ReadSourceFileText(pFileName); // the columns of the index count the characters of this text
  Code := ScanPascal(Raw).Code;
  for VI := 1 to Length(Code) do
    if Code[VI] = #10 then
      Starts := Starts + [VI];
end;

{ 0-based offset of a 1-based line and column; -1 = past the end. }
function TUnitCode.Offset(pLine, pCol: Integer): Integer;
begin
  Result := if pLine > Length(Starts) then -1 else Starts[pLine - 1] + pCol - 1;
  if Result >= Length(Code) then
    Result := -1;
end;

procedure TUnitCode.Position(pOffset: Integer; out pLine, pCol: Integer);
begin
  pLine := Length(Starts);
  while Starts[pLine - 1] > pOffset do
    Dec(pLine);
  pCol := pOffset - Starts[pLine - 1] + 1;
end;

{ The right side of the assignment that starts at pOffset, and the offset of its last name; -1 = it is no plain path. }
function RightSide(const pRaw, pCode: string; pOffset: Integer; out pLastName: Integer): string;
var
  VText: string;
  VAssign: TMatch;
  VEnd: Integer;
begin
  pLastName := -1;
  VText := pCode.Substring(pOffset, MAX_VALUE);
  VAssign := TRegEx.Match(VText, PAT_ASSIGN);
  if not VAssign.Success then
    Exit('');
  VEnd := VText.IndexOf(';', VAssign.Length);
  Result := (if VEnd < 0 then VText else VText.Substring(0, VEnd)).Substring(VAssign.Length);
  { `if A then X.DataSet := B else ...` and a last statement without a semicolon }
  Result := TRegEx.Split(Result, NamePattern('\b(?:else|end|until)\b'), [roIgnoreCase])[0].TrimRight;
  if TRegEx.IsMatch(Result, NamePattern(PAT_PATH)) then
    pLastName := pOffset + VAssign.Length + Result.LastIndexOf('.') + 1;
  while (pLastName > 0) and CharInSet(pCode.Chars[pLastName], [' ', #9, #13, #10]) do
    Inc(pLastName);
  Result := pRaw.Substring(pOffset + VAssign.Length, Length(Result)); // with its texts, without its comments
  Result := TRegEx.Replace(TRegEx.Replace(Result, PAT_COMMENT, '$1', [roSingleLine]), '\s+', ' ').Trim;
end;

{ Fills Owner and Kind from the symbol the last name stands for. }
procedure Classify(pQuery: TFDQuery; pFileId: Int64; pLine, pCol: Integer; var pSource: TRuntimeSource);
begin
  pQuery.Close;
  pQuery.ParamByName('F').AsLargeInt := pFileId;
  pQuery.ParamByName('L').AsInteger := pLine;
  pQuery.ParamByName('C').AsInteger := pCol;
  pQuery.Open;
  if pQuery.Eof then
    Exit;
  if MatchText(pQuery.Fields[0].AsString, LOCAL_KINDS) then
  begin
    pSource.Kind := rskPassed;
    Exit;
  end;
  if not MatchText(pQuery.Fields[2].AsString, TYPE_KINDS) then
    Exit;
  pSource.Owner := pQuery.Fields[1].AsString;
  if SameText(pSource.Owner, pSource.ClassName) then
    pSource.Kind := rskOwn
  else
    pSource.Kind := if pQuery.Fields[3].AsInteger <> 0 then rskForm else rskViewModel;
end;

function RuntimeSources(pIndex: TFDConnection): TArray<TRuntimeSource>;
var
  VPlaces, VValue: TFDQuery;
  VUnit: TUnitCode;
  VSource: TRuntimeSource;
  VOffset, VLast, VLine, VCol: Integer;
begin
  Result := nil;
  VUnit := Default(TUnitCode);
  VPlaces := TFDQuery.Create(nil);
  VValue := TFDQuery.Create(nil);
  try
    VPlaces.Connection := pIndex;
    VValue.Connection := pIndex;
    VValue.SQL.Text := SQL_VALUE;
    VPlaces.Open(SQL_PLACES);
    while not VPlaces.Eof do
    begin
      VSource := Default(TRuntimeSource);
      VSource.Kind := rskUnclear;
      VSource.FileName := VPlaces.Fields[1].AsString;
      VSource.Line := VPlaces.Fields[2].AsInteger;
      VSource.ClassName := VPlaces.Fields[7].AsString;
      VSource.Component := VPlaces.Fields[6].AsString;
      VSource.Member := VPlaces.Fields[5].AsString;
      if not SameText(VUnit.FileName, VSource.FileName) then
        VUnit.Load(VSource.FileName);
      VOffset := VUnit.Offset(VSource.Line, VPlaces.Fields[3].AsInteger);
      { the member has to stand where the index says: else the file changed since }
      if (VOffset >= 0) and SameText(VUnit.Code.Substring(VOffset, Length(VSource.Member)), VSource.Member) then
      begin
        VSource.Value := RightSide(VUnit.Raw, VUnit.Code, VOffset + Length(VSource.Member), VLast);
        if SameText(VSource.Value, NIL_WORD) then
          VSource.Kind := rskCleared
        else if VLast >= 0 then
        begin
          VUnit.Position(VLast, VLine, VCol);
          Classify(VValue, VPlaces.Fields[0].AsLargeInt, VLine, VCol, VSource);
        end;
      end;
      Result := Result + [VSource];
      VPlaces.Next;
    end;
  finally
    VValue.Free;
    VPlaces.Free;
  end;
end;

function OpenDataSources(pIndex: TFDConnection; const pSources: TArray<TRuntimeSource>): TArray<TOpenDataSource>;
var
  VQuery: TFDQuery;
  VOne: TOpenDataSource;
  VSource: TRuntimeSource;
  VIsConnected: Boolean;
begin
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pIndex;
    VQuery.Open(SQL_OPEN);
    while not VQuery.Eof do
    begin
      VOne.FileName := VQuery.Fields[0].AsString;
      VOne.Line := VQuery.Fields[1].AsInteger;
      VOne.Component := VQuery.Fields[2].AsString;
      VOne.FormClass := VQuery.Fields[3].AsString;
      VIsConnected := False;
      for VSource in pSources do
        { another unit can connect it too: frmOrders.dsrOrders }
        VIsConnected := VIsConnected or ((VSource.Kind <> rskCleared) and (SameText(VSource.Component, VOne.Component) and SameText(VSource.ClassName, VOne.FormClass)
          or VSource.Component.EndsWith('.' + VOne.Component, True)));
      if not VIsConnected then
        Result := Result + [VOne];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

end.
