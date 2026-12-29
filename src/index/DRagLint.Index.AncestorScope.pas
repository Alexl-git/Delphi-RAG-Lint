unit DRagLint.Index.AncestorScope;

{ 2.8 -- can the unit that writes `class(TFoo)` see a given TFoo of the index?

  A name that occurs once in the index used to be taken without that question: `TMainForm = class(TForm)` in a unit that
  uses Vcl.Forms became a descendant of a TForm in a unit it never names, and `TButton = class(Vcl.StdCtrls.TButton)`
  became its own ancestor. Every reader of ancestors then answered for the wrong class. }

interface

uses
  System.Generics.Collections
  , System.SysUtils
  , FireDAC.Comp.Client
  , DRagLint.Core.Model
  ;

type
  /// <summary>Whether a heritage entry can mean a given type.</summary>
  TAncestorSight = (
    /// <summary>The compiler can see the type from there.</summary>
    asVisible,
    /// <summary>The index does not hold enough to tell: a used unit is in no index, the uses clause names the type's unit
    /// in a branch that is switched off, or the file is a fragment.</summary>
    asUnknown,
    /// <summary>The compiler cannot see it, so the entry means another type.</summary>
    asInvisible);

  /// <summary>Where a heritage entry is written.</summary>
  TAncestorSite = record
    /// <summary>The type that has the entry.</summary>
    SymbolId: Int64;
    /// <summary>The file that declares it.</summary>
    FileId: Int64;
    /// <summary>`interface`, `implementation`, or empty in a program.</summary>
    Section: string;
    /// <summary>True for a type declared inside another type: it also sees the types its owner inherits.</summary>
    IsNested: Boolean;
    /// <summary>What stands before the last dot of the entry (`Vcl.Forms`, `TOuter`); empty without a dot.</summary>
    Qualifier: string;
    /// <summary>Creates a site.</summary>
    /// <param name="ASymbol">The type that has the entry.</param>
    /// <param name="ANested">See IsNested.</param>
    /// <param name="AEntry">The entry as written, with its unit and type arguments.</param>
    /// <returns>The filled record.</returns>
    class function Create(const ASymbol: TSymbol; ANested: Boolean; const AEntry: string): TAncestorSite; static;
  end;

  /// <summary>Decides which types of an index a unit can name.</summary>
  /// <remarks>Reads the index, never writes it. Keeps what it read: drop the object after the uses clauses or the symbols
  /// changed. Not thread-safe.</remarks>
  TAncestorScope = class
  strict private type
    TUse = record
      Name: string;       { lower case }
      TargetId: Int64;
      IsPrivate: Boolean; { implementation section }
    end;
    TFileFacts = record
      UnitName: string;   { lower case; '' = no unit and no program }
      Folder: string;     { of a unit or program, lower case with the last backslash }
      Uses_: TArray<TUse>;
    end;
    TWritten = record     { the uses clauses as written, every branch of a conditional }
      IsKnown: Boolean;   { False = no source to read, or a uses clause with an include file }
      Public_: TArray<string>;
      Private_: TArray<string>;
    end;
    TAlias = record
      FileId: Int64;
      IsPrivate: Boolean;
      Target: string;
      Owner: string;  { the class it is nested in, lower case; empty at unit level }
    end;
  strict private
    FConnection: TFDConnection;
    FFiles: TDictionary<Int64, TFileFacts>;
    FWritten: TDictionary<Int64, TWritten>;
    FAliases: TDictionary<string, TArray<TAlias>>;
    FUnits: TDictionary<string, Boolean>;   // unit names of the index and their endings after each dot
    FOwners: TDictionary<Int64, string>;    // a type declared in another type -> the owner's name; '' for the others
    function Query(const ASql: string): TFDQuery;
    function FactsOf(AFileId: Int64): TFileFacts;
    function AliasesOf(const AName: string): TArray<TAlias>;
    function OwnerOf(const AType: TSymbol): string;
    function IsIndexed(const AUse: TUse): Boolean;
    function Reaches(const ASite: TAncestorSite; AFileId: Int64; AIsPrivate: Boolean): Boolean;
    function IsOtherCopy(const ASite: TAncestorSite; AFileId: Int64): Boolean;
    function HasUnknownUnit(const ASite: TAncestorSite): Boolean;
    function WrittenOf(AFileId: Int64): TWritten;
    function MayBeSwitchedOff(const ASite: TAncestorSite; const AUnit: string): Boolean;
    function ByQualifier(const ASite: TAncestorSite; const AName, AUnit, AOwner: string; out ASight: TAncestorSight): Boolean;
    function ByAlias(const ASite: TAncestorSite; const AType: TSymbol; const AUnit: string; out ASight: TAncestorSight): Boolean;
  public
    /// <summary>Creates the reader; reads nothing yet.</summary>
    /// <param name="AConnection">An open index; must outlive this object.</param>
    constructor Create(AConnection: TFDConnection);
    destructor Destroy; override;
    /// <summary>Whether the entry at ASite can mean AType.</summary>
    /// <param name="ASite">Where the entry is written.</param>
    /// <param name="AType">A type with the entry's name; Id, FileId, Section, Name and QualifiedName are read.</param>
    /// <returns>asInvisible only when the uses clauses prove it.</returns>
    function SightOf(const ASite: TAncestorSite; const AType: TSymbol): TAncestorSight;
    /// <summary>The types the entry can mean: those proved to be in reach; without one, those not proved impossible.</summary>
    /// <param name="ASite">Where the entry is written.</param>
    /// <param name="ATypes">Types with the entry's name.</param>
    /// <param name="AUnknown">How many of the kept ones are asUnknown.</param>
    /// <returns>A subset of ATypes in the same order.</returns>
    function Visible(const ASite: TAncestorSite; const ATypes: TArray<TSymbol>; out AUnknown: Integer): TArray<TSymbol>;
    /// <summary>What an entry means that names an alias of the unit System, as IUnknown names IInterface.</summary>
    /// <param name="ASite">Where the entry is written.</param>
    /// <param name="AName">The name of the entry without its unit.</param>
    /// <param name="ATarget">The simple name the alias stands for.</param>
    /// <param name="AFileId">The file of the unit System, which must declare that type too.</param>
    /// <returns>False when System has no such alias, or a nearer alias of that name is in reach.</returns>
    function IsSystemAlias(const ASite: TAncestorSite; const AName: string; out ATarget: string; out AFileId: Int64): Boolean;
  end;

  /// <summary>The units an index holds in more than one file, and which of the files a uses clause means.</summary>
  /// <remarks>Used by one resolve pass, inside its transaction. Not thread-safe.</remarks>
  TUnitCopies = class
  strict private
    FByFolder: TDictionary<string, Int64>;   // unit name | folder -> file
    FFiles: TObjectDictionary<string, TList<Int64>>; // unit name -> its files, in the order of Add
    FCopied: TDictionary<Int64, string>;     // file of a unit with two or more files -> unit name
    class function KeyOf(const AUnit, AFolder: string): string; static;
    function DeclaringFiles(AConnection: TFDConnection): THashSet<Int64>;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Notes a file.</summary>
    /// <param name="AUnit">The lower-case unit name, from the file name.</param>
    /// <param name="AFolder">The folder of the file, with the last backslash.</param>
    /// <param name="AFileId">Its row in files.</param>
    /// <remarks>The file added last is the one a uses entry has without a copy beside it.</remarks>
    procedure Add(const AUnit, AFolder: string; AFileId: Int64);
    /// <summary>Binds each uses entry to the copy in the folder of the file that writes it, where there is one.</summary>
    /// <param name="AConnection">The index, inside a write transaction.</param>
    /// <remarks>Changes unit_uses.target_file_id of entries that are bound to another copy; the rest stays as it is. 2.11: a copy without
    /// declarations (all of it is for another platform, or the parse lost the unit) is passed over; the last file added that has some
    /// takes its place.</remarks>
    procedure BindBeside(AConnection: TFDConnection);
  end;

  /// <summary>Which file a uses entry means whose name is a unit alias of a project (DCC_UnitAlias, -A, UnitAliases=).</summary>
  /// <remarks>An alias counts for the units a program reaches through its uses clauses, so the programs and packages of the index are walked
  /// with their own aliases. A unit that two of them reach gets a file only when both mean the same one, and a unit no program reaches keeps
  /// what it has. As with dcc32 an alias goes before a unit of that name. Used by one resolve pass, inside its transaction. Not thread-safe.</remarks>
  TUnitAliasLinks = class
  strict private type
    TEntry = record
      Row, FileId, Target: Int64;
      Name: string; { lower case; empty when it is no alias in any project }
    end;
    { The programs that have the same aliases: a name means the same in all of them, so they are walked together. }
    TPrograms = class
      Files: TArray<Int64>;
      Aliases: TDictionary<string, TArray<string>>; { alias -> the units meant }
      constructor Create(const AAliases: string);
      destructor Destroy; override;
    end;
  strict private
    FConnection: TFDConnection;
    FPrograms: TObjectDictionary<string, TPrograms>; // the aliases as one text -> the programs
    FNames: TDictionary<string, Boolean>;  // every alias of every project
    FBefore: TDictionary<Int64, Int64>;    // uses entry with such a name -> its file before the pass
    function Entries: TArray<TEntry>;
    procedure Load;
  public
    /// <summary>Reads the stored aliases, and what the entries that name one are linked to now.</summary>
    /// <param name="AConnection">The index, inside a write transaction; must outlive this object.</param>
    /// <param name="AFormerNames">Names that were an alias before this run, lower case.</param>
    constructor Create(AConnection: TFDConnection; const AFormerNames: TArray<string>);
    destructor Destroy; override;
    /// <summary>Links the entries.</summary>
    /// <param name="AFileOf">The file of a unit name in lower case by the rules for a name that is no alias; 0 = none.</param>
    /// <returns>How many entries were changed.</returns>
    /// <remarks>Runs after every entry has its file by its written name.</remarks>
    function Bind(const AFileOf: TFunc<string, Int64>): Integer;
    /// <summary>The files with an entry that is linked otherwise than when this object was made.</summary>
    /// <returns>Ids of files, each once.</returns>
    function MovedFiles: TArray<Int64>;
  end;

/// <summary>Whether a used unit comes with Delphi, by its name.</summary>
/// <param name="ALowerName">Lower-case name as the uses clause writes it.</param>
/// <returns>True for `vcl.forms` and for the short `forms`.</returns>
function IsEmbarcaderoUnitName(const ALowerName: string): Boolean;

implementation

uses
  Data.DB
  , System.StrUtils
  , System.IOUtils
  , DRagLint.Core.Encoding
  , FireDAC.Stan.Param
  ;

const
  DOT = '.';
  SECTION_INTERFACE = 'interface';
  SECTION_IMPLEMENTATION = 'implementation';
  SYSTEM_UNIT = 'system';
  P_ID = 'id';
  SQL_PATH = 'SELECT path FROM files WHERE id = :id AND EXISTS (SELECT 1 FROM pp_directives p WHERE p.file_id = files.id ' +
    'AND p.directive IN (''if'', ''ifdef'', ''ifndef'', ''ifopt'', ''i'', ''include''))';
  P_NAME = 'n';
  P_FILE = 'f';
  SQL_BOUND_USES = 'SELECT u.rowid, u.target_file_id, f.path FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE u.target_file_id > 0';
  SQL_DECLARES = 'SELECT 1 FROM symbols u WHERE u.file_id = :id AND u.kind = ''unit'' AND EXISTS ' +
    '(SELECT 1 FROM symbols s WHERE s.file_id = :id AND s.kind <> ''unit'') LIMIT 1';
  SQL_BIND_USE = 'UPDATE unit_uses SET target_file_id = :f WHERE rowid = :id';
  SQL_ALIASES_OF_PROJECTS = 'SELECT p.file_id, p.value FROM project_settings p WHERE p.setting = ''DCC_UnitAlias'' ORDER BY p.file_id, p.ordinal';
  ALIAS_END = ';';
  SQL_PROGRAMS = 'SELECT id FROM files WHERE path LIKE ''%.dpr'' OR path LIKE ''%.dpk''';
  SQL_ALL_USES = 'SELECT id, file_id, COALESCE(target_file_id, 0), LOWER(unit_name) FROM unit_uses ORDER BY file_id';
  SQL_LINK_ALIAS = 'UPDATE unit_uses SET target_file_id = NULLIF(:f, 0) WHERE id = :id';
  SQL_UNIT_OF = 'SELECT LOWER(s.name), f.path FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.file_id = :id ' +
    'AND s.kind IN (''unit'', ''program'') ORDER BY s.id LIMIT 1';
  SQL_USES = 'SELECT LOWER(unit_name), COALESCE(target_file_id, 0), section FROM unit_uses WHERE file_id = :id';
  SQL_UNITS = 'SELECT LOWER(name) FROM symbols WHERE kind = ''unit''';
  SQL_ALIASES = 'SELECT s.file_id, s.section, COALESCE(s.signature, ''''), LOWER(COALESCE(p.name, '''')) FROM symbols s LEFT JOIN symbols p ON ' +
    'p.id = s.parent_id AND p.kind IN (''class'', ''record'', ''interface'') WHERE s.name = :n COLLATE NOCASE AND s.kind = ''type''';
  SQL_OWNER = 'SELECT LOWER(p.name) FROM symbols s JOIN symbols p ON p.id = s.parent_id ' +
    'WHERE s.id = :id AND p.kind IN (''class'', ''record'', ''interface'')';

function IsEmbarcaderoUnitName(const ALowerName: string): Boolean;
const
  PREFIXES: array[0..12] of string = ('system.', 'winapi.', 'vcl.', 'data.', 'firedac.', 'xml.', 'soap.', 'web.',
    'rest.', 'fmx.', 'datasnap.', 'bde.', 'ibx.');
  BARE: string = '|windows|messages|sysutils|classes|variants|graphics|controls|forms|dialogs|stdctrls|extctrls|' +
    'comctrls|math|strutils|dateutils|types|typinfo|activex|comobj|shellapi|shlobj|registry|inifiles|syncobjs|' +
    'contnrs|db|menus|buttons|grids|imglist|commctrl|richedit|multimon|wininet|zlib|sysconst|rtlconsts|uitypes|' +
    'printers|clipbrd|jpeg|pngimage|mmsystem|winsock|winsock2|ansistrings|widestrings|character|ioutils|rtti|';
begin
  Result:= ContainsStr(BARE, '|' + ALowerName + '|');
  for var LPrefix: string in PREFIXES do
    Result:= Result or ALowerName.StartsWith(LPrefix);
end;

{ `Forms` names Vcl.Forms, as with a unit scope name; `Vcl.Forms` names only itself. Both lower case. }
function NamesUnit(const AWritten, AUnit: string): Boolean;
begin
  Result:= (AUnit <> '') and ((AWritten = AUnit) or AUnit.EndsWith(DOT + AWritten));
end;

{ The part before the last dot, without type arguments; lower case. }
function QualifierOf(const AEntry: string): string;
begin
  var LName: string:= LowerCase(AEntry).Replace(' ', '').Replace('&', '');
  var LArgs: Integer:= LName.IndexOf('<');
  if LArgs >= 0 then LName:= LName.Substring(0, LArgs);
  var LDot: Integer:= LName.LastIndexOf(DOT);
  Result:= if LDot < 0 then '' else LName.Substring(0, LDot);
end;

{ ---------- TUnitCopies ---------- }

constructor TUnitCopies.Create;
begin
  inherited Create;
  FByFolder:= TDictionary<string, Int64>.Create;
  FFiles:= TObjectDictionary<string, TList<Int64>>.Create([doOwnsValues]);
  FCopied:= TDictionary<Int64, string>.Create;
end;

destructor TUnitCopies.Destroy;
begin
  FCopied.Free;
  FFiles.Free;
  FByFolder.Free;
  inherited Destroy;
end;

class function TUnitCopies.KeyOf(const AUnit, AFolder: string): string;
begin
  Result:= AUnit + '|' + LowerCase(AFolder);
end;

procedure TUnitCopies.Add(const AUnit, AFolder: string; AFileId: Int64);
begin
  FByFolder.AddOrSetValue(KeyOf(AUnit, AFolder), AFileId);
  var LFiles: TList<Int64>;
  if FFiles.TryGetValue(AUnit, LFiles) then
  begin
    FCopied.AddOrSetValue(LFiles.First, AUnit);
    FCopied.AddOrSetValue(AFileId, AUnit);
  end
  else
  begin
    LFiles:= TList<Int64>.Create;
    FFiles.Add(AUnit, LFiles);
  end;
  LFiles.Add(AFileId);
end;

{ The copies that have a unit row and another symbol. }
function TUnitCopies.DeclaringFiles(AConnection: TFDConnection): THashSet<Int64>;
begin
  Result:= THashSet<Int64>.Create;
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= AConnection;
    LQuery.SQL.Text:= SQL_DECLARES;
    var LFile: TFDParam:= LQuery.ParamByName(P_ID);
    for var LFileId: Int64 in FCopied.Keys do
    begin
      LFile.AsLargeInt:= LFileId;
      LQuery.Open;  // dl:ok query-in-loop@5644 -- one prepared, indexed read per copy of a unit; none in an index without copies
      if not LQuery.Eof then Result.Add(LFileId);
      LQuery.Close;
    end;
  finally
    LQuery.Free;
  end;
end;

procedure TUnitCopies.BindBeside(AConnection: TFDConnection);
type
  TMove = record Row, FileId: Int64; end;
var
  LMove: TMove;
  LDeclaring: THashSet<Int64>;

  { The copy in the folder, else the last one added; first of those that declare something. }
  function WantedCopy(const AUnit, AFolder: string): Int64;
  begin
    var LBeside: Boolean:= FByFolder.TryGetValue(KeyOf(AUnit, AFolder), Result);
    if LBeside and LDeclaring.Contains(Result) then Exit;
    var LFiles: TList<Int64>;
    if not FFiles.TryGetValue(AUnit, LFiles) then Exit;
    for var I: Integer:= LFiles.Count - 1 downto 0 do
      if LDeclaring.Contains(LFiles[I]) then Exit(LFiles[I]);
    if not LBeside then Result:= LFiles.Last;
  end;

begin
  if FCopied.Count = 0 then Exit;
  LDeclaring:= DeclaringFiles(AConnection);
  var LMoves: TList<TMove>:= TList<TMove>.Create;
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= AConnection;
    LQuery.SQL.Text:= SQL_BOUND_USES;
    LQuery.Open;
    while not LQuery.Eof do
    begin
      var LTarget: Int64:= LQuery.Fields[1].AsLargeInt;
      var LUnit: string;
      if FCopied.TryGetValue(LTarget, LUnit) then
      begin
        LMove.FileId:= WantedCopy(LUnit, ExtractFilePath(LQuery.Fields[2].AsString));
        LMove.Row:= LQuery.Fields[0].AsLargeInt;
        if LMove.FileId <> LTarget then LMoves.Add(LMove);
      end;
      LQuery.Next;
    end;
    LQuery.Close;
    LQuery.SQL.Text:= SQL_BIND_USE;
    var LFile: TFDParam:= LQuery.ParamByName(P_FILE);
    var LRow: TFDParam:= LQuery.ParamByName(P_ID);
    for LMove in LMoves do
    begin
      LFile.AsLargeInt:= LMove.FileId;
      LRow.AsLargeInt:= LMove.Row;
      LQuery.ExecSQL;  // dl:ok query-in-loop@262d -- one prepared UPDATE per uses entry that names another copy; none in an index without two copies of a unit
    end;
  finally
    LQuery.Free;
    LMoves.Free;
    LDeclaring.Free;
  end;
end;

{ ---------- TAncestorSite ---------- }

class function TAncestorSite.Create(const ASymbol: TSymbol; ANested: Boolean; const AEntry: string): TAncestorSite;
begin
  Result.SymbolId:= ASymbol.Id;
  Result.FileId:= ASymbol.FileId;
  Result.Section:= ASymbol.Section;
  Result.IsNested:= ANested;
  Result.Qualifier:= QualifierOf(AEntry);
end;

{ ---------- TUnitAliasLinks ---------- }

constructor TUnitAliasLinks.TPrograms.Create(const AAliases: string);
begin
  inherited Create;
  Aliases:= TDictionary<string, TArray<string>>.Create;
  for var LAlias: string in AAliases.Split([ALIAS_END], TStringSplitOptions.ExcludeEmpty) do
  begin
    var LPair: TArray<string>:= LAlias.Split(['=']);
    if Length(LPair) <> 2 then Continue;
    var LUnits: TArray<string>;
    if not Aliases.TryGetValue(LPair[0], LUnits) then LUnits:= nil;
    Aliases.AddOrSetValue(LPair[0], LUnits + [LPair[1]]);
  end;
end;

destructor TUnitAliasLinks.TPrograms.Destroy;
begin
  Aliases.Free;
  inherited Destroy;
end;

constructor TUnitAliasLinks.Create(AConnection: TFDConnection; const AFormerNames: TArray<string>);
begin
  inherited Create;
  FConnection:= AConnection;
  FPrograms:= TObjectDictionary<string, TPrograms>.Create([doOwnsValues]);
  FNames:= TDictionary<string, Boolean>.Create;
  FBefore:= TDictionary<Int64, Int64>.Create;
  for var LName: string in AFormerNames do FNames.AddOrSetValue(LName, True);
  Load;
  if FNames.Count = 0 then Exit;
  for var LEntry: TEntry in Entries do
    if LEntry.Name <> '' then FBefore.Add(LEntry.Row, LEntry.Target);
end;

destructor TUnitAliasLinks.Destroy;
begin
  FBefore.Free;
  FNames.Free;
  FPrograms.Free;
  inherited Destroy;
end;

procedure TUnitAliasLinks.Load;
begin
  var LAliasesOf: TDictionary<Int64, string>:= TDictionary<Int64, string>.Create;
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= FConnection;
    LQuery.Open(SQL_ALIASES_OF_PROJECTS);
    while not LQuery.Eof do
    begin
      var LText: string;
      if not LAliasesOf.TryGetValue(LQuery.Fields[0].AsLargeInt, LText) then LText:= '';
      LAliasesOf.AddOrSetValue(LQuery.Fields[0].AsLargeInt, LText + LQuery.Fields[1].AsString + ALIAS_END);
      LQuery.Next;
    end;
    if LAliasesOf.Count = 0 then Exit;
    LQuery.Close;
    LQuery.Open(SQL_PROGRAMS);
    while not LQuery.Eof do
    begin
      var LText: string;
      var LPrograms: TPrograms;
      if not LAliasesOf.TryGetValue(LQuery.Fields[0].AsLargeInt, LText) then LText:= '';
      if not FPrograms.TryGetValue(LText, LPrograms) then
      begin
        LPrograms:= TPrograms.Create(LText);
        FPrograms.Add(LText, LPrograms);
        for var LName: string in LPrograms.Aliases.Keys do FNames.AddOrSetValue(LName, True);
      end;
      LPrograms.Files:= LPrograms.Files + [LQuery.Fields[0].AsLargeInt];
      LQuery.Next;
    end;
  finally
    LQuery.Free;
    LAliasesOf.Free;
  end;
end;
function TUnitAliasLinks.Entries: TArray<TEntry>;
begin
  var LList: TList<TEntry>:= TList<TEntry>.Create;
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= FConnection;
    LQuery.Open(SQL_ALL_USES);
    var LRow: TField:= LQuery.Fields[0];
    var LFile: TField:= LQuery.Fields[1];
    var LTarget: TField:= LQuery.Fields[2];
    var LName: TField:= LQuery.Fields[3];
    while not LQuery.Eof do
    begin
      var LEntry: TEntry;
      LEntry.Row:= LRow.AsLargeInt;
      LEntry.FileId:= LFile.AsLargeInt;
      LEntry.Target:= LTarget.AsLargeInt;
      LEntry.Name:= LName.AsString;
      if not FNames.ContainsKey(LEntry.Name) then LEntry.Name:= '';
      LList.Add(LEntry);
      LQuery.Next;
    end;
    Result:= LList.ToArray;
  finally
    LQuery.Free;
    LList.Free;
  end;
end;

function TUnitAliasLinks.Bind(const AFileOf: TFunc<string, Int64>): Integer;
const
  NO_FILE = 0;
type
  TSpan = record First, Last: Integer; end;
var
  LEntries: TArray<TEntry>;
  LSpans: TDictionary<Int64, TSpan>;      // file -> its entries
  LMeant: TDictionary<Int64, Int64>;      // entry with an alias name -> the file all programs so far mean, NO_FILE = none
  LAliases: TDictionary<string, TArray<string>>;
  LSpan: TSpan;
  LUnits: TArray<string>;

  { The file the entry has in the program being walked. }
  function FileIn(const AEntry: TEntry): Int64;
  begin
    if (AEntry.Name = '') or not LAliases.TryGetValue(AEntry.Name, LUnits) then Exit(AEntry.Target);
    Result:= AFileOf(LUnits[0]);
    for var LUnit: string in LUnits do
      if AFileOf(LUnit) <> Result then Exit(NO_FILE); { two configurations mean different units }
  end;

  procedure Walk(APrograms: TPrograms);
  begin
    LAliases:= APrograms.Aliases;
    var LSeen: THashSet<Int64>:= THashSet<Int64>.Create;
    var LQueue: TQueue<Int64>:= TQueue<Int64>.Create;
    try
      for var LProgram: Int64 in APrograms.Files do
        if LSeen.Add(LProgram) then LQueue.Enqueue(LProgram);
      while LQueue.Count > 0 do
      begin
        if not LSpans.TryGetValue(LQueue.Dequeue, LSpan) then Continue;
        for var I: Integer:= LSpan.First to LSpan.Last do
        begin
          var LFile: Int64:= FileIn(LEntries[I]);
          if LEntries[I].Name <> '' then
          begin
            var LOther: Int64;
            if not LMeant.TryGetValue(LEntries[I].Row, LOther) then LOther:= LFile;
            LMeant.AddOrSetValue(LEntries[I].Row, if LOther = LFile then LFile else NO_FILE);
          end;
          if (LFile <> NO_FILE) and LSeen.Add(LFile) then LQueue.Enqueue(LFile);
        end;
      end;
    finally
      LQueue.Free;
      LSeen.Free;
    end;
  end;

begin
  Result:= 0;
  if (FPrograms.Count = 0) or (FBefore.Count = 0) then Exit;
  LEntries:= Entries;
  LSpans:= TDictionary<Int64, TSpan>.Create;
  LMeant:= TDictionary<Int64, Int64>.Create;
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    for var I: Integer:= 0 to High(LEntries) do
    begin
      if not LSpans.TryGetValue(LEntries[I].FileId, LSpan) then LSpan.First:= I;
      LSpan.Last:= I;
      LSpans.AddOrSetValue(LEntries[I].FileId, LSpan);
    end;
    LQuery.Connection:= FConnection;
    for var LPrograms: TPrograms in FPrograms.Values do Walk(LPrograms);
    LQuery.SQL.Text:= SQL_LINK_ALIAS;
    var LFileParam: TFDParam:= LQuery.ParamByName(P_FILE);
    var LRowParam: TFDParam:= LQuery.ParamByName(P_ID);
    var LFile: Int64;
    for var LEntry: TEntry in LEntries do
    begin
      if not LMeant.TryGetValue(LEntry.Row, LFile) or (LFile = LEntry.Target) then Continue;
      LFileParam.AsLargeInt:= LFile;
      LRowParam.AsLargeInt:= LEntry.Row;
      LQuery.ExecSQL;  // dl:ok query-in-loop@262d -- one prepared UPDATE per uses entry that names an alias; a handful in an index
      Inc(Result);
    end;
  finally
    LQuery.Free;
    LMeant.Free;
    LSpans.Free;
  end;
end;

function TUnitAliasLinks.MovedFiles: TArray<Int64>;
begin
  Result:= nil;
  if FBefore.Count = 0 then Exit;
  var LFiles: THashSet<Int64>:= THashSet<Int64>.Create;
  try
    var LTarget: Int64;
    for var LEntry: TEntry in Entries do
      if FBefore.TryGetValue(LEntry.Row, LTarget) and (LTarget <> LEntry.Target) then LFiles.Add(LEntry.FileId);
    Result:= LFiles.ToArray;
  finally
    LFiles.Free;
  end;
end;

{ ---------- TAncestorScope ---------- }

constructor TAncestorScope.Create(AConnection: TFDConnection);
begin
  inherited Create;
  FConnection:= AConnection;
  FFiles:= TDictionary<Int64, TFileFacts>.Create;
  FWritten:= TDictionary<Int64, TWritten>.Create;
  FAliases:= TDictionary<string, TArray<TAlias>>.Create;
  FOwners:= TDictionary<Int64, string>.Create;
end;

destructor TAncestorScope.Destroy;
begin
  FOwners.Free;
  FUnits.Free;
  FAliases.Free;
  FWritten.Free;
  FFiles.Free;
  inherited Destroy;
end;

function TAncestorScope.Query(const ASql: string): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  Result.Connection:= FConnection;
  Result.SQL.Text:= ASql;
end;

function TAncestorScope.FactsOf(AFileId: Int64): TFileFacts;
var
  LUse: TUse;
begin
  if FFiles.TryGetValue(AFileId, Result) then Exit;
  Result:= Default(TFileFacts);
  var LQuery: TFDQuery:= Query(SQL_UNIT_OF);
  try
    LQuery.ParamByName(P_ID).AsLargeInt:= AFileId;
    LQuery.Open;
    if not LQuery.Eof then
    begin
      Result.UnitName:= LQuery.Fields[0].AsString;
      Result.Folder:= LowerCase(ExtractFilePath(LQuery.Fields[1].AsString));
    end;
    LQuery.Close;
    LQuery.SQL.Text:= SQL_USES;
    LQuery.ParamByName(P_ID).AsLargeInt:= AFileId;
    LQuery.Open;
    while not LQuery.Eof do
    begin
      LUse.Name:= LQuery.Fields[0].AsString;
      LUse.TargetId:= LQuery.Fields[1].AsLargeInt;
      LUse.IsPrivate:= SameText(LQuery.Fields[2].AsString, SECTION_IMPLEMENTATION);
      Result.Uses_:= Result.Uses_ + [LUse];
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
  FFiles.Add(AFileId, Result);
end;

function TAncestorScope.AliasesOf(const AName: string): TArray<TAlias>;
var
  LAlias: TAlias;
begin
  var LKey: string:= LowerCase(AName);
  if FAliases.TryGetValue(LKey, Result) then Exit;
  Result:= nil;
  var LQuery: TFDQuery:= Query(SQL_ALIASES);
  try
    LQuery.ParamByName(P_NAME).AsWideString:= AName;
    LQuery.Open;
    while not LQuery.Eof do
    begin
      LAlias.FileId:= LQuery.Fields[0].AsLargeInt;
      LAlias.IsPrivate:= SameText(LQuery.Fields[1].AsString, SECTION_IMPLEMENTATION);
      LAlias.Target:= LQuery.Fields[2].AsString;
      LAlias.Owner:= LQuery.Fields[3].AsString;
      Result:= Result + [LAlias];
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
  FAliases.Add(LKey, Result);
end;

function TAncestorScope.OwnerOf(const AType: TSymbol): string;
begin
  { Unit.TOuter.TInner: only a name with an owner is longer than unit and name together }
  if SameText(AType.QualifiedName, FactsOf(AType.FileId).UnitName + DOT + AType.Name) then Exit('');
  if FOwners.TryGetValue(AType.Id, Result) then Exit;
  Result:= '';
  var LQuery: TFDQuery:= Query(SQL_OWNER);
  try
    LQuery.ParamByName(P_ID).AsLargeInt:= AType.Id;
    LQuery.Open;
    if not LQuery.Eof then Result:= LQuery.Fields[0].AsString;
  finally
    LQuery.Free;
  end;
  FOwners.Add(AType.Id, Result);
end;

function TAncestorScope.IsIndexed(const AUse: TUse): Boolean;
begin
  if AUse.TargetId > 0 then Exit(True);
  if FUnits = nil then
  begin
    FUnits:= TDictionary<string, Boolean>.Create;
    var LQuery: TFDQuery:= Query(SQL_UNITS);
    try
      LQuery.Open;
      while not LQuery.Eof do
      begin
        var LName: string:= LQuery.Fields[0].AsString;
        FUnits.AddOrSetValue(LName, True);
        for var LDot: Integer:= LName.IndexOf(DOT) to LName.Length - 1 do
          if (LDot >= 0) and (LName.Chars[LDot] = DOT) then FUnits.AddOrSetValue(LName.Substring(LDot + 1), True);
        LQuery.Next;
      end;
    finally
      LQuery.Free;
    end;
  end;
  Result:= FUnits.ContainsKey(AUse.Name);
end;

{ True when AFileId is a second copy of a unit that the site uses and has beside it in its own folder: an old release kept in
  another folder of the index. The copy beside the site is the one ResolveUnitUseTargets binds. }
function TAncestorScope.IsOtherCopy(const ASite: TAncestorSite; AFileId: Int64): Boolean;
begin
  Result:= False;
  if AFileId = ASite.FileId then Exit;
  var LUnit: string:= FactsOf(AFileId).UnitName;
  var LFolder: string:= FactsOf(ASite.FileId).Folder;
  if (LUnit = '') or (LFolder = '') then Exit;
  for var LUse: TUse in FactsOf(ASite.FileId).Uses_ do
    if (LUse.TargetId > 0) and (LUse.TargetId <> AFileId) and NamesUnit(LUse.Name, LUnit) then
      Result:= Result or ((FactsOf(LUse.TargetId).UnitName = LUnit) and (FactsOf(LUse.TargetId).Folder = LFolder));
end;

{ True when a declaration of AFileId is in reach of the site: the same file, or a used unit's interface. A short name that
  is bound (ResolveUnitUseTargets, by the project's unit scope names) means that one unit and no other of its ending. }
function TAncestorScope.Reaches(const ASite: TAncestorSite; AFileId: Int64; AIsPrivate: Boolean): Boolean;
begin
  if AFileId = ASite.FileId then Exit(True);
  if AIsPrivate or IsOtherCopy(ASite, AFileId) then Exit(False);
  var LUnit: string:= FactsOf(AFileId).UnitName;
  if LUnit = SYSTEM_UNIT then Exit(True);
  for var LUse: TUse in FactsOf(ASite.FileId).Uses_ do
  begin
    if LUse.IsPrivate and SameText(ASite.Section, SECTION_INTERFACE) then Continue;
    if LUse.TargetId = AFileId then Exit(True);
    if not NamesUnit(LUse.Name, LUnit) then Continue;
    if (LUse.TargetId = 0) or (LUse.Name = LUnit) or (FactsOf(LUse.TargetId).UnitName = LUnit) then Exit(True);
  end;
  Result:= False;
end;

{ True when a used unit is in no index and does not come with Delphi: it may give the type another name of its own. }
function TAncestorScope.HasUnknownUnit(const ASite: TAncestorSite): Boolean;
begin
  for var LUse: TUse in FactsOf(ASite.FileId).Uses_ do
    if not (LUse.IsPrivate and SameText(ASite.Section, SECTION_INTERFACE)) and not IsEmbarcaderoUnitName(LUse.Name)
      and not IsIndexed(LUse) then Exit(True);
  Result:= False;
end;

{ Reads every uses clause of a unit's source, all branches of a conditional together. AComplete = False: one of them has
  an include file. One pass over the text: a library has 80 MB of units with conditionals. }
procedure ReadUses(const AText: string; var APublic, APrivate: TArray<string>; out AComplete: Boolean);
const
  WORD_CHARS = ['A'..'Z', 'a'..'z', '0'..'9', '_', DOT];
var
  LPos: Integer;

  { Moves behind the closing mark of a comment and returns what the comment holds. }
  function Skipped(ALead: Integer; const AEnd: string): string;
  begin
    var LEnd: Integer:= PosEx(AEnd, AText, LPos + ALead);
    if LEnd = 0 then LEnd:= AText.Length + 1;
    Result:= Copy(AText, LPos + ALead, if AText[LPos + ALead - 1] = '/' then 0 else LEnd - LPos - ALead);
    LPos:= LEnd + AEnd.Length;
  end;

  function IsInclude(const AComment: string): Boolean;
  begin
    Result:= StartsText('$I ', AComment) or StartsText('$INCLUDE ', AComment);
  end;

begin
  AComplete:= True;
  LPos:= 1;
  var LInUses: Boolean:= False;
  var LIsPrivate: Boolean:= False;
  while LPos <= AText.Length do
  begin
    var LNext: Char:= if LPos < AText.Length then AText[LPos + 1] else #0;
    case (if IsNameCharOutsideAscii(AText[LPos]) then '_' else AText[LPos]) of
      '{': if IsInclude(Skipped(1, '}')) and LInUses then AComplete:= False;
      '(':
        if LNext <> '*' then
          Inc(LPos)
        else if IsInclude(Skipped(2, '*)')) and LInUses then
          AComplete:= False;
      '/': if LNext = '/' then Skipped(2, #10) else Inc(LPos);
      '''': Skipped(1, '''');
      ';':
        begin
          LInUses:= False;
          Inc(LPos);
        end;
      'A'..'Z', 'a'..'z', '_':
        begin
          var LStart: Integer:= LPos;
          while (LPos <= AText.Length) and (CharInSet(AText[LPos], WORD_CHARS) or IsNameCharOutsideAscii(AText[LPos])) do Inc(LPos);
          var LWord: string:= LowerCase(Copy(AText, LStart, LPos - LStart));
          if LWord = SECTION_IMPLEMENTATION then
            LIsPrivate:= True
          else if LWord = 'uses' then
            LInUses:= True
          else if LInUses and LIsPrivate then
            APrivate:= APrivate + [LWord]
          else if LInUses then
            APublic:= APublic + [LWord];
        end;
    else
      Inc(LPos);
    end;
  end;
end;

{ The index keeps the uses of the active branches only, so the source has to say what the others name. }
function TAncestorScope.WrittenOf(AFileId: Int64): TWritten;
begin
  if FWritten.TryGetValue(AFileId, Result) then Exit;
  Result:= Default(TWritten);
  var LQuery: TFDQuery:= Query(SQL_PATH);
  try
    LQuery.ParamByName(P_ID).AsLargeInt:= AFileId;
    LQuery.Open;
    { no row: the file has no conditional, so the index already holds every unit it names }
    if LQuery.Eof then
      Result.IsKnown:= True
    else if TFile.Exists(LQuery.Fields[0].AsString) then
      ReadUses(TSourceFile.ReadAllText(LQuery.Fields[0].AsString), Result.Public_, Result.Private_, Result.IsKnown);
  finally
    LQuery.Free;
  end;
  FWritten.Add(AFileId, Result);
end;
{ True when the site's uses clauses name AUnit in a branch that is off, or when that cannot be read. }
function TAncestorScope.MayBeSwitchedOff(const ASite: TAncestorSite; const AUnit: string): Boolean;
begin
  var LWritten: TWritten:= WrittenOf(ASite.FileId);
  Result:= not LWritten.IsKnown;
  var LNames: TArray<string>:= LWritten.Public_;
  if not SameText(ASite.Section, SECTION_INTERFACE) then LNames:= LNames + LWritten.Private_;
  for var LName: string in LNames do
    Result:= Result or NamesUnit(LName, AUnit);
end;

{ What the written qualifier says; False when there is none, or when it names the owner of a nested type. }
function TAncestorScope.ByQualifier(const ASite: TAncestorSite; const AName, AUnit, AOwner: string; out ASight: TAncestorSight): Boolean;
begin
  Result:= ASite.Qualifier <> '';
  if not Result then Exit;
  if NamesUnit(ASite.Qualifier, AUnit) then
    ASight:= asVisible
  else if (AOwner <> '') and ((ASite.Qualifier = AOwner) or ASite.Qualifier.EndsWith(DOT + AOwner)) then
    Result:= False
  else
  begin
    ASight:= asUnknown;
    { TImpl.TItem, where TImpl passes TItem on or gives another type that name: the target of its alias decides }
    for var LAlias: TAlias in AliasesOf(AName) do
      if (LAlias.Owner <> '') and ((ASite.Qualifier = LAlias.Owner) or ASite.Qualifier.EndsWith(DOT + LAlias.Owner)) and
        Reaches(ASite, LAlias.FileId, LAlias.IsPrivate) then
      begin
        var LFrom: string:= QualifierOf(LAlias.Target);
        var LSame: Boolean:= SameText(LAlias.Target.Substring(LAlias.Target.LastIndexOf(DOT) + 1).Trim, AName);
        ASight:= if LSame and (NamesUnit(LFrom, AUnit) or ((AOwner <> '') and ((LFrom = AOwner) or LFrom.EndsWith(DOT + AOwner)))) then asVisible
          else asInvisible;
        Exit;
      end;
    if ASite.Qualifier = SYSTEM_UNIT then ASight:= asInvisible;
    { another unit of the uses clause: not this type }
    for var LUse: TUse in FactsOf(ASite.FileId).Uses_ do
      if NamesUnit(ASite.Qualifier, LUse.Name) or NamesUnit(LUse.Name, ASite.Qualifier) then ASight:= asInvisible;
  end;
end;

{ `TBase = OtherUnit.TBase` in reach of the site decides instead of the uses clause. }
function TAncestorScope.ByAlias(const ASite: TAncestorSite; const AType: TSymbol; const AUnit: string; out ASight: TAncestorSight): Boolean;
begin
  for var LAlias: TAlias in AliasesOf(AType.Name) do
  begin
    { an alias inside a class has another name outside of it }
    if (LAlias.Owner <> '') or not Reaches(ASite, LAlias.FileId, LAlias.IsPrivate) then Continue;
    var LQualifier: string:= QualifierOf(LAlias.Target);
    var LName: string:= LAlias.Target.Substring(LAlias.Target.LastIndexOf(DOT) + 1).Trim;
    if not SameText(LName, AType.Name) then
      ASight:= asInvisible
    else if LQualifier = '' then
      ASight:= asUnknown
    else
      ASight:= if NamesUnit(LQualifier, AUnit) then asVisible else asInvisible;
    Exit(True);
  end;
  Result:= False;
end;

function TAncestorScope.SightOf(const ASite: TAncestorSite; const AType: TSymbol): TAncestorSight;
begin
  if AType.Id = ASite.SymbolId then Exit(asInvisible);
  var LUnit: string:= FactsOf(AType.FileId).UnitName;
  { a fragment without a unit of its own: its host is not known here }
  if (LUnit = '') or (FactsOf(ASite.FileId).UnitName = '') then Exit(asUnknown);
  var LOwner: string:= OwnerOf(AType);
  if ByQualifier(ASite, AType.Name, LUnit, LOwner, Result) then Exit;
  if Reaches(ASite, AType.FileId, SameText(AType.Section, SECTION_IMPLEMENTATION)) then Exit(asVisible);
  { no uses clause reaches the implementation section of another unit }
  if SameText(AType.Section, SECTION_IMPLEMENTATION) or IsOtherCopy(ASite, AType.FileId) then Exit(asInvisible);
  if (LOwner <> '') and ASite.IsNested then Exit(asUnknown);
  if ByAlias(ASite, AType, LUnit, Result) then Exit;
  Result:= if HasUnknownUnit(ASite) or MayBeSwitchedOff(ASite, LUnit) then asUnknown else asInvisible;
end;

function TAncestorScope.Visible(const ASite: TAncestorSite; const ATypes: TArray<TSymbol>; out AUnknown: Integer): TArray<TSymbol>;
begin
  Result:= nil;
  AUnknown:= 0;
  var LUnproven: TArray<TSymbol>:= nil;
  for var LType: TSymbol in ATypes do
    case SightOf(ASite, LType) of
      asVisible: Result:= Result + [LType];
      asUnknown: LUnproven:= LUnproven + [LType];
    end;
  { a type that is in reach for certain leaves no room for the others }
  if Result <> nil then Exit;
  AUnknown:= Length(LUnproven);
  Result:= LUnproven;
end;

function TAncestorScope.IsSystemAlias(const ASite: TAncestorSite; const AName: string; out ATarget: string; out AFileId: Int64): Boolean;
begin
  Result:= False;
  ATarget:= '';
  AFileId:= 0;
  if (ASite.Qualifier <> '') and (ASite.Qualifier <> SYSTEM_UNIT) then Exit;
  for var LAlias: TAlias in AliasesOf(AName) do
    if (LAlias.Owner = '') and Reaches(ASite, LAlias.FileId, LAlias.IsPrivate) then
      if FactsOf(LAlias.FileId).UnitName = SYSTEM_UNIT then
      begin
        ATarget:= LAlias.Target.Trim;
        AFileId:= LAlias.FileId;
      end
      else if ASite.Qualifier = '' then
        Exit;
  Result:= AFileId > 0;
end;

end.