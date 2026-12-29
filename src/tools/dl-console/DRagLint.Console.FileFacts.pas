unit DRagLint.Console.FileFacts;

/// <summary>Reads the engine answers behind the DL Console's Current file view: the structure of a unit, the symbol at a line, and the
/// units it uses.</summary>
/// <remarks>Pure functions, no VCL. Rows are those of DRagLint.Console.Results, so that one list control shows them all.</remarks>

interface

uses
  DRagLint.Console.Results;

const
  /// <summary>Index of the name column of OutlineRows.</summary>
  OUTLINE_NAME_CELL = 1;
  /// <summary>Index of the full-name column of OutlineRows.</summary>
  OUTLINE_QNAME_CELL = 3;

/// <summary>The rows of <c>outline --in U --json</c>.</summary>
/// <param name="pText">The answer; notes before the array are skipped.</param>
/// <param name="pFile">The unit; every row opens it.</param>
/// <param name="pSet">Columns kind, name, line, full name; one row per symbol. Empty when False is returned.</param>
/// <returns>False when the text holds no array.</returns>
function OutlineRows(const pText, pFile: string; out pSet: TDLResultSet): Boolean;

/// <summary>The full name of the symbol a line belongs to.</summary>
/// <param name="pText">The answer of <c>outline --in U --json</c>.</param>
/// <param name="pLine">1-based line.</param>
/// <returns>The symbol with the smallest range around the line, body or declaration; '' when only the unit itself is around it.</returns>
function SymbolAtLine(const pText: string; pLine: Integer): string;

/// <summary>Where a unit holds the symbol of a name.</summary>
/// <param name="pText">The answer of <c>outline --in U --json</c>.</param>
/// <param name="pName">The name alone or the full name, in any case.</param>
/// <param name="pCount">How many symbols of the unit have that name.</param>
/// <returns>The 1-based line of its body, else of its declaration; 0 when the unit declares none, or several of them.</returns>
function LineOfName(const pText, pName: string; out pCount: Integer): Integer;

/// <summary>The line of the body, for a line that stands in a declaration.</summary>
/// <param name="pText">The answer of <c>outline --in U --json</c>.</param>
/// <param name="pLine">1-based line.</param>
/// <returns>The first line of the body when the innermost symbol of the line is a method declared there; else pLine.</returns>
function BodyLineOf(const pText: string; pLine: Integer): Integer;

/// <summary>The query that lists the units a file uses.</summary>
/// <param name="pFile">The file, as the index holds it (full path; upper and lower case are the same).</param>
/// <returns>One SELECT for the engine's read-only sql verb: unit_name, section, start_line, path of the used unit.</returns>
function UsesQuery(const pFile: string): string;

/// <summary>The rows of <c>sql --json</c>.</summary>
/// <param name="pText">The answer.</param>
/// <param name="pFile">The file a row opens at its start_line.</param>
/// <param name="pSet">The columns of the query and its rows.</param>
/// <returns>False when the text is no such answer.</returns>
function SqlRows(const pText, pFile: string; out pSet: TDLResultSet): Boolean;

/// <summary>The symbol a usages answer is about.</summary>
/// <param name="pText">The answer of <c>usages --in F --line N --col C --json</c>.</param>
/// <returns>The full name; '' when the position binds no symbol of the index.</returns>
function BoundSymbol(const pText: string): string;

/// <summary>The databases that hold a file.</summary>
/// <param name="pText">The answer of <c>resolve-dbs --in F --json</c>.</param>
/// <returns>Every path of the array, in the engine's order; nil when the manifest names none.</returns>
function ResolvedDbs(const pText: string): TArray<string>;

/// <summary>The project a database belongs to.</summary>
/// <param name="pDb">The database, <c>folder\_D-RAG\Name.sqlite</c>.</param>
/// <returns><c>folder\Name.dproj</c>, else .dpk or .dpr, whichever exists; '' when none does.</returns>
function ProjectOfDb(const pDb: string): string;

/// <summary>The database of the nearest project at or above a file.</summary>
/// <param name="pFile">Full path of a source file.</param>
/// <returns>The one <c>_D-RAG\*.sqlite</c> with a project beside it in the file's folder or the first parent that has any; '' when there
/// is none, or when that folder has several (a guess would show another project's answers).</returns>
/// <remarks>For a file the engine's manifest does not name.</remarks>
function DbNear(const pFile: string): string;

/// <summary>Where a name stands in a source line, for a caller that knows the line and the word but no column.</summary>
/// <param name="pText">The line.</param>
/// <param name="pWord">The name, in any case.</param>
/// <returns>The 1-based column of its first use as a whole word; 0 = not in the line.</returns>
function ColumnOfWord(const pText, pWord: string): Integer;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.SysUtils;

const
  KIND_UNIT = 'unit';
  COLUMN_LINE = 'start_line';
  INDEX_FOLDER = '_D-RAG';

type
  TSymbol = record
    Kind, Name, QName: string;
    Line, LastLine, BodyLine, LastBodyLine: Integer;
  end;

function TextOf(const pObj: TJSONObject; const pKey: string): string;
begin
  if not pObj.TryGetValue<string>(pKey, Result) then
    Result := '';
end;

function NumberOf(const pObj: TJSONObject; const pKey: string): Integer;
begin
  if not pObj.TryGetValue<Integer>(pKey, Result) then
    Result := 0;
end;

function Symbols(const pText: string; out pSymbols: TArray<TSymbol>): Boolean;
var
  Doc, Item: TJSONValue;
  Obj: TJSONObject;
  Symbol: TSymbol;
begin
  pSymbols := nil;
  Doc := TJSONObject.ParseJSONValue(JsonArrayIn(pText));
  try
    Result := Doc is TJSONArray;
    if not Result then
      Exit;
    for Item in TJSONArray(Doc) do
      if Item is TJSONObject then
      begin
        Obj := TJSONObject(Item);
        Symbol.Kind := TextOf(Obj, 'kind');
        Symbol.Name := TextOf(Obj, 'name');
        Symbol.QName := TextOf(Obj, 'qname');
        Symbol.Line := NumberOf(Obj, 'line');
        Symbol.LastLine := NumberOf(Obj, 'end_line');
        Symbol.BodyLine := NumberOf(Obj, 'impl_start_line');
        Symbol.LastBodyLine := NumberOf(Obj, 'impl_end_line');
        pSymbols := pSymbols + [Symbol];
      end;
  finally
    Doc.Free;
  end;
end;

function OutlineRows(const pText, pFile: string; out pSet: TDLResultSet): Boolean;
var
  List: TArray<TSymbol>;
  I: Integer;
begin
  pSet := Default(TDLResultSet);
  Result := Symbols(pText, List);
  if not Result then
    Exit;
  pSet.Columns := ['kind', 'name', 'Line', 'full name'];
  SetLength(pSet.Rows, Length(List));
  for I := 0 to High(List) do
  begin
    pSet.Rows[I].Cells := [List[I].Kind, List[I].Name, List[I].Line.ToString, List[I].QName];
    pSet.Rows[I].FileName := pFile;
    pSet.Rows[I].Line := List[I].Line;
  end;
end;

function SymbolAtLine(const pText: string; pLine: Integer): string;
var
  List: TArray<TSymbol>;
  Best: Integer;

  procedure Offer(const pName: string; pFirst, pLast: Integer);
  begin
    if (pFirst > 0) and (pLine >= pFirst) and (pLine <= pLast) and (pLast - pFirst < Best) then
    begin
      Best := pLast - pFirst;
      Result := pName;
    end;
  end;

var
  Symbol: TSymbol;
begin
  Result := '';
  Best := MaxInt;
  if Symbols(pText, List) then
    for Symbol in List do
      if Symbol.Kind <> KIND_UNIT then
      begin
        Offer(Symbol.QName, Symbol.Line, Symbol.LastLine);
        Offer(Symbol.QName, Symbol.BodyLine, Symbol.LastBodyLine);
      end;
end;

function LineOfName(const pText, pName: string; out pCount: Integer): Integer;
var
  List: TArray<TSymbol>;
  Symbol: TSymbol;
begin
  Result := 0;
  pCount := 0;
  if not Symbols(pText, List) then
    Exit;
  for Symbol in List do
    if SameText(Symbol.Name, pName) or SameText(Symbol.QName, pName) then
    begin
      Inc(pCount);
      Result := if Symbol.BodyLine > 0 then Symbol.BodyLine else Symbol.Line;
    end;
  if pCount > 1 then
    Result := 0;
end;

function BodyLineOf(const pText: string; pLine: Integer): Integer;
var
  List: TArray<TSymbol>;
begin
  Result := pLine;
  var Best: Integer := MaxInt;
  if Symbols(pText, List) then
    for var Symbol: TSymbol in List do
      if (Symbol.Kind <> KIND_UNIT) and (Symbol.Line > 0) and (pLine >= Symbol.Line) and (pLine <= Symbol.LastLine)
        and (Symbol.LastLine - Symbol.Line < Best) then
      begin
        Best := Symbol.LastLine - Symbol.Line;
        Result := if Symbol.BodyLine > 0 then Symbol.BodyLine else pLine;
      end;
end;

function UsesQuery(const pFile: string): string;
begin
  Result := 'SELECT u.unit_name, u.section, u.start_line, t.path FROM unit_uses u JOIN files f ON f.id = u.file_id'
    + ' LEFT JOIN files t ON t.id = u.target_file_id WHERE lower(f.path) = lower(' + QuotedStr(pFile) + ') ORDER BY u.start_line, u.start_col';
end;

function SqlRows(const pText, pFile: string; out pSet: TDLResultSet): Boolean;
var
  Doc, Column, Row, Cell: TJSONValue;
  Columns, Rows: TJSONArray;
  Next: TDLResultRow;
begin
  pSet := Default(TDLResultSet);
  Doc := TJSONObject.ParseJSONValue(pText.Substring(pText.IndexOf('{')));
  try
    Result := (Doc is TJSONObject) and TJSONObject(Doc).TryGetValue<TJSONArray>('columns', Columns)
      and TJSONObject(Doc).TryGetValue<TJSONArray>('rows', Rows);
    if not Result then
      Exit;
    for Column in Columns do
      pSet.Columns := pSet.Columns + [Column.GetValue<string>('name', '')];
    for Row in Rows do
      if Row is TJSONArray then
      begin
        Next := Default(TDLResultRow);
        for Cell in TJSONArray(Row) do
        begin
          if SameText(pSet.Columns[Length(Next.Cells)], COLUMN_LINE) then
            Next.Line := StrToIntDef(Cell.Value, 0);
          Next.Cells := Next.Cells + [if Cell is TJSONNull then '' else Cell.Value];
        end;
        Next.FileName := pFile;
        pSet.Rows := pSet.Rows + [Next];
      end;
  finally
    Doc.Free;
  end;
end;

function BoundSymbol(const pText: string): string;
var
  Doc: TJSONValue;
begin
  Doc := TJSONObject.ParseJSONValue(pText.Substring(pText.IndexOf('{')));
  try
    Result := if Doc is TJSONObject then TextOf(TJSONObject(Doc), 'bound') else '';
  finally
    Doc.Free;
  end;
end;

function ResolvedDbs(const pText: string): TArray<string>;
var
  Doc, Item: TJSONValue;
begin
  Result := nil;
  Doc := TJSONObject.ParseJSONValue(JsonArrayIn(pText));
  try
    if Doc is TJSONArray then
      for Item in TJSONArray(Doc) do
        Result := Result + [Item.Value];
  finally
    Doc.Free;
  end;
end;

function ProjectOfDb(const pDb: string): string;
var
  Base, Extension: string;
begin
  Base := TPath.Combine(TPath.GetDirectoryName(TPath.GetDirectoryName(pDb)), TPath.GetFileNameWithoutExtension(pDb));
  for Extension in ['.dproj', '.dpk', '.dpr'] do
    if TFile.Exists(Base + Extension) then
      Exit(Base + Extension);
  Result := '';
end;

function DbNear(const pFile: string): string;
var
  Folder, Index, Db: string;
  Found: Integer;
begin
  Result := '';
  Found := 0;
  Folder := TPath.GetDirectoryName(pFile);
  while (Folder <> '') and (Found = 0) do
  begin
    Index := TPath.Combine(Folder, INDEX_FOLDER);
    if TDirectory.Exists(Index) then
      for Db in TDirectory.GetFiles(Index, '*.sqlite') do
        if ProjectOfDb(Db) <> '' then
        begin
          Inc(Found);
          Result := Db;
        end;
    Folder := TPath.GetDirectoryName(Folder);
  end;
  if Found > 1 then
    Result := '';
end;

function ColumnOfWord(const pText, pWord: string): Integer;
const
  NAME_CHARS = ['A'..'Z', 'a'..'z', '0'..'9', '_'];
var
  At: Integer;
  Text: string;
begin
  Result := 0;
  if pWord = '' then
    Exit;
  Text := ' ' + pText.ToLower + ' ';
  At := Pos(pWord.ToLower, Text);
  while At > 0 do
  begin
    if not CharInSet(Text[At - 1], NAME_CHARS) and not CharInSet(Text[At + Length(pWord)], NAME_CHARS) then
      Exit(At - 1);
    At := Pos(pWord.ToLower, Text, At + 1);
  end;
end;

end.
