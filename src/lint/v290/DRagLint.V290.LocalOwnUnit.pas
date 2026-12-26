unit DRagLint.V290.LocalOwnUnit;

{ interface-name-used-only-here: a routine or constant of the interface section that only the implementation section of its own unit
  uses. Every unit that uses this one sees the name in code completion, can collide with it, and is compiled again when it changes.

  WHO IS ASKED. Only units that can see the name: those whose uses clause names this unit, with their include files. The same name in a
  unit that does not use this one is another name. Each of them is read as text, comments and strings left out, so a use in a branch that
  the index did not compile keeps the name silent.

  SILENT
    * the interface section itself needs the name (an array bound, a default value, a type), in any branch;
    * the body of an inline routine or of a generic type or routine needs it: the compiler wants the name visible there;
    * nobody uses the unit, or the index holds a package or no program: then the users are somewhere else;
    * a program that lists the unit has no index or an old one (TSharedScope), or its index is not known to this run;
    * a constant in a list of constants of which another one is used outside or not at all: the list is one thing;
    * Register, external routines, and names the unit declares twice (overloads). }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: an interface name that only its own implementation section uses.</summary>
  RULE_USED_ONLY_HERE = 'interface-name-used-only-here';

/// <summary>Runs the rule over a project index.</summary>
/// <param name="ACtx">The project; its sibling resolver tells about other programs that list a unit.</param>
/// <returns>One finding per name, on its declaration, in file and line order.</returns>
/// <remarks>Reads the source text of every unit that declares a suspect and of the units that use it, one at a time.</remarks>
function CheckUsedOnlyHere(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.SharedScope
  , DRagLint.V270.Support
  ;

const
  SQL_PROGRAM = 'SELECT f.path FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind = ''program'' ' +
    'AND NOT EXISTS (SELECT 1 FROM symbols WHERE kind = ''package'')';
  SQL_SUSPECTS =
    'SELECT s.id, s.file_id, s.name, s.kind, s.start_line, s.start_col, p.name AS unit_name, f.path ' +
    'FROM symbols s JOIN symbols p ON p.id = s.parent_id AND p.kind = ''unit'' JOIN files f ON f.id = s.file_id ' +
    'WHERE s.section = ''interface'' AND s.kind IN (''procedure'', ''function'', ''const'') AND s.name <> ''Register'' ' +
    'AND COALESCE(s.directives, '''') NOT LIKE ''%external%'' ' +
    'AND EXISTS (SELECT 1 FROM refs r WHERE r.symbol_id = s.id AND r.file_id = s.file_id AND COALESCE(r.enclosing_symbol_id, 0) <> s.id) ' +
    'AND NOT EXISTS (SELECT 1 FROM refs r WHERE r.symbol_id = s.id AND r.file_id <> s.file_id) ' +
    'AND NOT EXISTS (SELECT 1 FROM refs r JOIN symbols e ON e.id = r.enclosing_symbol_id LEFT JOIN symbols o ON o.id = e.parent_id ' +
    'WHERE r.symbol_id = s.id AND (e.directives LIKE ''%inline%'' OR COALESCE(e.generic_params, '''') <> '''' OR COALESCE(o.generic_params, '''') <> '''')) ' +
    'ORDER BY f.path, s.start_line, s.start_col';
  SQL_CONSTS = 'SELECT s.id, s.start_line, s.end_line FROM symbols s JOIN symbols p ON p.id = s.parent_id AND p.kind = ''unit'' ' +
    'WHERE s.file_id = :p0 AND s.kind = ''const'' AND s.section = ''interface'' ORDER BY s.start_line, s.start_col';
  SQL_USERS = 'SELECT DISTINCT f.id, f.path FROM unit_uses w JOIN files f ON f.id = w.file_id ' +
    'WHERE w.file_id <> :p0 AND (w.target_file_id = :p1 OR (w.target_file_id IS NULL AND w.unit_name = :p2 COLLATE NOCASE))';
  SQL_INCLUDES = 'SELECT inc_path FROM file_includes WHERE file_id = :p0';
  KIND_CONST = 'const';
  WORD_IMPLEMENTATION = 'implementation';
  WHOLE_FILE = MaxInt;
  MSG_ONLY_HERE = '%s %s stands in the interface section, but in this index only the implementation of %s uses it: move the declaration there';

type
  TSuspect = record
    Id, FileId: Int64;
    Name, Kind, UnitName, Path: string;
    Line, Col: Integer;
  end;

  { The suspects of one project and the texts they are looked for in. }
  TOwnUnitScan = class
  strict private
    FDb: TIndexReader;
    FNames: TDictionary<string, Boolean>;                          { every suspect name, lower case }
    FWords: TObjectDictionary<string, TDictionary<string, Boolean>>;  { file -> the suspect names it holds; nil = not readable }
    function WordsIn(const AText: string): TDictionary<string, Boolean>;
    function Holds(const APath, AName: string): Boolean;
    function IncludesOf(AFileId: Int64): TArray<string>;
    procedure DropNamesTheUnitNeeds(ASuspects: TList<TSuspect>);
    procedure DropNamesUsersHold(ASuspects: TList<TSuspect>);
    procedure DropPartsOfLists(ASuspects: TList<TSuspect>);
  public
    constructor Create(const AStore: ISymbolStore);
    destructor Destroy; override;
    function ProgramFile: string;
    function Suspects: TArray<TSuspect>;
  end;

constructor TOwnUnitScan.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FDb:= TIndexReader.Create(AStore);
  FNames:= TDictionary<string, Boolean>.Create;
  FWords:= TObjectDictionary<string, TDictionary<string, Boolean>>.Create([doOwnsValues]);
end;

destructor TOwnUnitScan.Destroy;
begin
  FWords.Free;
  FNames.Free;
  FDb.Free;
  inherited Destroy;
end;

{ The source file of the program the index was made for; '' for an index of a package or of a folder without a program. }
function TOwnUnitScan.ProgramFile: string;
begin
  if not FDb.Ready then Exit('');
  var LRow: TFDQuery:= FDb.Open(SQL_PROGRAM, []);
  try
    Result:= if LRow.Eof then '' else LRow.Fields[0].AsString;
  finally
    LRow.Free;
  end;
end;

{ The suspect names among the words of AText. }
function TOwnUnitScan.WordsIn(const AText: string): TDictionary<string, Boolean>;
const
  WORD_CHARS = ['A'..'Z', 'a'..'z', '_', '0'..'9'];
begin
  Result:= TDictionary<string, Boolean>.Create;
  var I: Integer:= 1;
  while I <= Length(AText) do
  begin
    var LFrom: Integer:= I;
    while (I <= Length(AText)) and CharInSet(AText[I], WORD_CHARS) do Inc(I);
    if I = LFrom then Inc(I)
    else
    begin
      var LWord: string:= LowerCase(Copy(AText, LFrom, I - LFrom));
      if FNames.ContainsKey(LWord) then Result.AddOrSetValue(LWord, True);
    end;
  end;
end;

{ A file that cannot be read may hold every name. The text itself is not kept: a project has thousands of units. }
function TOwnUnitScan.Holds(const APath, AName: string): Boolean;
begin
  var LWords: TDictionary<string, Boolean>;
  if not FWords.TryGetValue(LowerCase(APath), LWords) then
  begin
    LWords:= nil;
    var LText: TSourceText:= TSourceText.Create(APath);
    try
      if LText.Readable then LWords:= WordsIn(LText.CodeOf(1, WHOLE_FILE));
    finally
      LText.Free;
    end;
    FWords.Add(LowerCase(APath), LWords);
  end;
  Result:= (LWords = nil) or LWords.ContainsKey(LowerCase(AName));
end;

function TOwnUnitScan.IncludesOf(AFileId: Int64): TArray<string>;
begin
  Result:= nil;
  var LRows: TFDQuery:= FDb.Open(SQL_INCLUDES, [AFileId]);
  try
    while not LRows.Eof do
    begin
      Result:= Result + [LRows.Fields[0].AsString];
      LRows.Next;
    end;
  finally
    LRows.Free;
  end;
end;

{ The suspects of one file: the interface section holds the name once, its own include files never. }
procedure TOwnUnitScan.DropNamesTheUnitNeeds(ASuspects: TList<TSuspect>);
begin
  var LText: TSourceText:= TSourceText.Create(ASuspects[0].Path);
  try
    var LEnd: Integer:= 0;
    for var LAt: TWordAt in LText.Places(WORD_IMPLEMENTATION) do
      if not LAt.InText and (LEnd = 0) then LEnd:= LAt.Line;
    var LIncludes: TArray<string>:= IncludesOf(ASuspects[0].FileId);
    for var I: Integer:= ASuspects.Count - 1 downto 0 do
    begin
      var LPlaces: Integer:= 0;
      for var LAt: TWordAt in LText.Places(ASuspects[I].Name) do
        if LAt.Line < LEnd then Inc(LPlaces);
      var LNeeded: Boolean:= LPlaces <> 1;
      for var LInclude: string in LIncludes do LNeeded:= LNeeded or Holds(LInclude, ASuspects[I].Name);
      if LNeeded then ASuspects.Delete(I);
    end;
  finally
    LText.Free;
  end;
end;

{ The suspects of one file: drops those a unit that uses this one names, and all of them when no unit does. }
procedure TOwnUnitScan.DropNamesUsersHold(ASuspects: TList<TSuspect>);
begin
  if ASuspects.Count = 0 then Exit;
  var LUsers: TArray<string>:= nil;
  var LRows: TFDQuery:= FDb.Open(SQL_USERS, [ASuspects[0].FileId, ASuspects[0].FileId, ASuspects[0].UnitName]);
  try
    while not LRows.Eof do
    begin
      LUsers:= LUsers + [LRows.Fields[1].AsString] + IncludesOf(LRows.Fields[0].AsLargeInt);
      LRows.Next;
    end;
  finally
    LRows.Free;
  end;
  if LUsers = nil then ASuspects.Clear;
  for var I: Integer:= ASuspects.Count - 1 downto 0 do
    for var LUser: string in LUsers do
      if Holds(LUser, ASuspects[I].Name) then
      begin
        ASuspects.Delete(I);
        Break;
      end;
end;

{ The suspects of one file: constants on lines without a gap are one list, and it stays together. }
procedure TOwnUnitScan.DropPartsOfLists(ASuspects: TList<TSuspect>);
var
  LIds: TDictionary<Int64, Boolean>;

  procedure CloseList(AList: TList<Int64>; AComplete: Boolean);
  begin
    if not AComplete then
      for var LId: Int64 in AList do LIds.Remove(LId);
    AList.Clear;
  end;

begin
  LIds:= TDictionary<Int64, Boolean>.Create;
  var LList: TList<Int64>:= TList<Int64>.Create;
  var LRows: TFDQuery:= nil;
  try
    for var LSuspect: TSuspect in ASuspects do
      if LSuspect.Kind = KIND_CONST then LIds.Add(LSuspect.Id, True);
    if LIds.Count = 0 then Exit;
    LRows:= FDb.Open(SQL_CONSTS, [ASuspects[0].FileId]);
    var LLastLine: Integer:= -1;
    var LComplete: Boolean:= True;
    while not LRows.Eof do
    begin
      if LRows.Fields[1].AsInteger > LLastLine + 1 then
      begin
        CloseList(LList, LComplete);
        LComplete:= True;
      end;
      LList.Add(LRows.Fields[0].AsLargeInt);
      LComplete:= LComplete and LIds.ContainsKey(LRows.Fields[0].AsLargeInt);
      LLastLine:= LRows.Fields[2].AsInteger;
      LRows.Next;
    end;
    CloseList(LList, LComplete);
    for var I: Integer:= ASuspects.Count - 1 downto 0 do
      if (ASuspects[I].Kind = KIND_CONST) and not LIds.ContainsKey(ASuspects[I].Id) then ASuspects.Delete(I);
  finally
    LRows.Free;
    LList.Free;
    LIds.Free;
  end;
end;

function TOwnUnitScan.Suspects: TArray<TSuspect>;
begin
  var LAll: TList<TSuspect>:= TList<TSuspect>.Create;
  var LUnit: TList<TSuspect>:= TList<TSuspect>.Create;
  var LRows: TFDQuery:= FDb.Open(SQL_SUSPECTS, []);
  try
    while not LRows.Eof do
    begin
      var LSuspect: TSuspect;
      LSuspect.Id:= LRows.FieldByName('id').AsLargeInt;  // dl:ok field-by-name-in-loop@274a -- REVIEWED 2026-12-25 W37: one pass over a small result, names keep the columns readable
      LSuspect.FileId:= LRows.FieldByName('file_id').AsLargeInt;
      LSuspect.Name:= LRows.FieldByName('name').AsString;
      LSuspect.Kind:= LRows.FieldByName('kind').AsString;
      LSuspect.UnitName:= LRows.FieldByName('unit_name').AsString;
      LSuspect.Path:= LRows.FieldByName('path').AsString;
      LSuspect.Line:= LRows.FieldByName('start_line').AsInteger;
      LSuspect.Col:= LRows.FieldByName('start_col').AsInteger;
      LAll.Add(LSuspect);
      FNames.AddOrSetValue(LowerCase(LSuspect.Name), True);
      LRows.Next;
    end;
    Result:= nil;
    var LAt: Integer:= 0;
    while LAt < LAll.Count do
    begin
      LUnit.Clear;
      var LFile: Int64:= LAll[LAt].FileId;
      while (LAt < LAll.Count) and (LAll[LAt].FileId = LFile) do
      begin
        LUnit.Add(LAll[LAt]);
        Inc(LAt);
      end;
      DropNamesTheUnitNeeds(LUnit);
      DropNamesUsersHold(LUnit);
      DropPartsOfLists(LUnit);
      Result:= Result + LUnit.ToArray;
    end;
  finally
    LRows.Free;
    LUnit.Free;
    LAll.Free;
  end;
end;

function FindingOf(const ASuspect: TSuspect): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId:= RULE_USED_ONLY_HERE;
  Result.Severity:= 'hint';
  Result.FileId:= ASuspect.FileId;
  Result.FilePath:= ASuspect.Path;
  Result.StartLine:= ASuspect.Line;
  Result.EndLine:= ASuspect.Line;
  Result.StartCol:= ASuspect.Col;
  Result.EndCol:= ASuspect.Col + Length(ASuspect.Name);
  Result.SymbolName:= ASuspect.Name;
  Result.Message:= Format(MSG_ONLY_HERE, [if ASuspect.Kind = KIND_CONST then 'Constant' else 'Routine', ASuspect.Name, ASuspect.UnitName]);
end;

{ Keeps the findings that no other program which lists the unit contradicts. }
function KeptBySiblings(const ACtx: TV151ProjectCtx; const AProgram: string; const ASuspects: TArray<TSuspect>): TArray<TLintFinding>;
begin
  Result:= nil;
  var LNames: TArray<string>:= nil;
  for var LSuspect: TSuspect in ASuspects do LNames:= LNames + [LowerCase(LSuspect.Name)];
  var LRefs: TSiblingRefsByName:= TSiblingRefsByName.Create(LNames);
  var LShared: TSharedScope:= TSharedScope.Create(ACtx.Store, ACtx.SiblingStore, ACtx.SiblingNames);
  var LOthers: TOtherPrograms:= TOtherPrograms.Create(AProgram);
  try
    for var LSuspect: TSuspect in ASuspects do
    begin
      var LPath: string:= LSuspect.Path;
      var LName: string:= LowerCase(LSuspect.Name);
      var LPrograms: string;
      var LVerdict: TSharedVerdict:= LShared.Judge(LPath,
        function(const ASibling: ISymbolStore): Boolean
        begin
          Result:= False;
          for var LRef in LRefs.RefsNaming(ASibling, LName) do
            if not SameText(ASibling.GetFilePath(LRef.FileId), LPath) then Exit(True);
        end, LPrograms);
      if LVerdict = svUndecided then NoteUndecidedSite(LPath, LSuspect.Line, RULE_USED_ONLY_HERE, LShared.Blocker);
      if (LVerdict = svNotShared) and (LOthers.Lists(LPath) <> '') then Continue;  // a program this run has no index of
      if LVerdict not in [svUsedElsewhere, svUndecided] then Result:= Result + [FindingOf(LSuspect)];
    end;
  finally
    LOthers.Free;
    LShared.Free;
    LRefs.Free;
  end;
end;

function CheckUsedOnlyHere(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if ACtx.Store = nil then Exit;
  var LScan: TOwnUnitScan:= TOwnUnitScan.Create(ACtx.Store);
  try
    var LProgram: string:= LScan.ProgramFile;
    if LProgram <> '' then Result:= KeptBySiblings(ACtx, LProgram, LScan.Suspects);
  finally
    LScan.Free;
  end;
end;

end.
