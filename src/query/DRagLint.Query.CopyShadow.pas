unit DRagLint.Query.CopyShadow;

{ 1.67 COND-READ (SPEC-COND-INDEX section 3): the shadow rule of every MERGING reader.

  `index --project` may hold a library unit as a CONDITIONAL COPY (project_copies, lane COND-SEL):
  the same absolute path the library index holds, parsed with the project's defines. Readers walk
  their databases project first, library last; a FIRST-HIT reader therefore answers from the copy
  and needs nothing. A reader that MERGES rows from every database would list the unit twice -- once
  from the copy, once from the library build the project does not compile. The rule: a row whose
  file is a copy of some project index of the session, read from a LIBRARY-LIKE database (scan_type
  is not 'project'), is dropped. A project index never shadows another project index (two projects
  may both hold a copy: two builds, two answers).

  Not hashed: a reader, never the indexer or the resolve pass (the resolve pass has its own rule in
  DRagLint.Index.LibraryOracle.SetShadow, lane COND-ORACLE). }

interface

uses
  DRagLint.Core.Model, DRagLint.Core.Interfaces, DRagLint.Query.Callers;

type
  /// <summary>The shadow set of one reader session (SPEC-COND-INDEX 3): the library files that a
  /// PROJECT index of the session holds as a conditional copy, and which databases of the session
  /// are library-like (their scan_type is not 'project').</summary>
  /// <remarks>
  /// Built once per command (CLI), per request (LSP, MCP). Empty when no project index of the
  /// session has a project_copies row -- every pre-1.67 index, and every run with
  /// settings.conditionalCopies off -- and then it drops nothing: today's answers, unchanged.
  /// Immutable after the load; safe to read from several threads.
  /// </remarks>
  ICopyShadow = interface
    ['{37A0EA57-3610-4B34-8888-CBD837F7F75E}']
    /// <summary>True when no database of the session holds a copy.</summary>
    /// <returns>True = the rule drops nothing.</returns>
    function IsEmpty: Boolean;
    /// <summary>True when a project index of the session holds this file as a copy.</summary>
    /// <param name="ALibraryFilePath">Absolute path of a source file; compared case-insensitively.</param>
    /// <returns>True for a copied file, whatever database the caller read it from.</returns>
    function IsShadowed(const ALibraryFilePath: string): Boolean;
    /// <summary>The rule: True when a row about AFilePath read from the database ADbPath must be
    /// dropped because a project index of the session answers for that file.</summary>
    /// <param name="ADbPath">The database the row came from, as the reader opened it.</param>
    /// <param name="AFilePath">The file the row belongs to (a symbol's or a site's file).</param>
    /// <returns>True only when the file is shadowed AND ADbPath is a library-like database the
    /// load saw; a project index, or a database the load did not see, keeps its rows.</returns>
    function Drops(const ADbPath, AFilePath: string): Boolean;
    /// <summary>Drops, with the database named by the store that produced the row.</summary>
    /// <param name="AStore">The store the row came from; nil keeps the row.</param>
    /// <param name="AFilePath">The file the row belongs to.</param>
    /// <returns>Drops(AStore.DbPath, AFilePath).</returns>
    function DropsFromStore(const AStore: ISymbolStore; const AFilePath: string): Boolean;
  end;

/// <summary>Loads the shadow set of a reader session from the database paths it reads.</summary>
/// <param name="ADbPaths">The session's databases in any order; a path that does not exist or
/// does not open (an old or broken index) is skipped and keeps its rows.</param>
/// <returns>The shadow set; IsEmpty when no project index of the list holds a copy.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// Opens each database read-only once (schema_meta scan_type and project_copies), quietly:
/// the reader's own open reports any stale or unreadable index.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DoFindCallersByReceiverType (DRagLint.CLI.pas), DRagLint.CLI.DoQuery (DRagLint.CLI.pas), DRagLint.CLI.DoQueryNameLike (DRagLint.CLI.pas), DRagLint.CLI.DoQueryRegions (DRagLint.CLI.pas), DRagLint.CLI.DoQueryText (DRagLint.CLI.pas) (+13 more)</para>
/// <para>Calls: DRagLint.Query.CopyShadow.ShadowKey, DRagLint.Query.CopyShadow.TCopyShadow.AddStore, DRagLint.Query.CopyShadow.TCopyShadow.Create, DRagLint.Storage.SQLite.TSQLiteSymbolStore.CreateReadable, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.SysUtils.FileExists</para>
/// <para>Returns: Shadow</para>
/// <para>Overload 1 of 2</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.Query.CopyShadow.ShadowKey"/>
/// <seealso cref="DRagLint.Query.CopyShadow.TCopyShadow.AddStore"/>
/// <seealso cref="DRagLint.Query.CopyShadow.TCopyShadow.Create"/>
/// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.CreateReadable"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadShadow(const ADbPaths: TArray<string>): ICopyShadow; overload;

/// <summary>Loads the shadow set of a reader session from stores it already holds open.</summary>
/// <param name="AStores">The session's stores; nil entries are skipped. Each is keyed by its DbPath.</param>
/// <returns>The shadow set; IsEmpty when no project store of the list holds a copy.</returns>
function LoadShadow(const AStores: TArray<ISymbolStore>): ICopyShadow; overload;

/// <summary>The symbols of one store that survive the shadow rule.</summary>
/// <param name="AShadow">The session's shadow set; nil or empty keeps every row.</param>
/// <param name="ADbPath">The database AStore was opened from.</param>
/// <param name="AStore">The store the symbols came from (their FileId is its files.id).</param>
/// <param name="ASyms">The rows, in reader order.</param>
/// <returns>ASyms minus the symbols of a shadowed file read from a library-like database; the
/// input array itself when nothing is dropped.</returns>
function KeepSymbols(const AShadow: ICopyShadow; const ADbPath: string; const AStore: ISymbolStore;
  const ASyms: TArray<TSymbol>): TArray<TSymbol>;

/// <summary>The references of one store that survive the shadow rule (keyed on the SITE's file).</summary>
/// <param name="AShadow">The session's shadow set; nil or empty keeps every row.</param>
/// <param name="ADbPath">The database AStore was opened from.</param>
/// <param name="AStore">The store the references came from.</param>
/// <param name="ARefs">The rows, in reader order.</param>
/// <returns>ARefs minus the sites inside a shadowed file read from a library-like database. A site
/// in an unshadowed library file that targets a copied unit is KEPT: the project build has no such
/// site of its own.</returns>
function KeepRefs(const AShadow: ICopyShadow; const ADbPath: string; const AStore: ISymbolStore;
  const ARefs: TArray<TReference>): TArray<TReference>;

/// <summary>The resolved-caller rows of one store that survive the shadow rule (keyed on the
/// caller site's file, FullPath), with the per-target and per-via group headers repaired.</summary>
/// <param name="AShadow">The session's shadow set; nil or empty keeps every row.</param>
/// <param name="ADbPath">The database the rows were read from.</param>
/// <param name="ARows">ResolvedCallersForName's rows of that database, in its order.</param>
/// <returns>The kept rows; a dropped FirstOfTarget row hands the flag to the next kept row of its
/// target run, and a via group's ViaCount is recounted onto its first kept row.</returns>
function KeepCallerRows(const AShadow: ICopyShadow; const ADbPath: string;
  const ARows: TQueryCallerRows): TQueryCallerRows;

/// <summary>The readers / writers targets of one store (usages --rw) that survive the shadow rule.</summary>
/// <param name="AShadow">The session's shadow set; nil or empty keeps every row.</param>
/// <param name="ADbPath">The database the targets were read from.</param>
/// <param name="AUsers">MemberUsersForName's targets of that database.</param>
/// <returns>Each target with its reader / writer / call rows inside a shadowed file removed; a target
/// declared in a shadowed file is dropped when no row is left (the project copy reports it). A target
/// of a shadowed file that keeps rows from unshadowed library files stays: those sites exist only in
/// the library build's callers.</returns>
function KeepMemberUsers(const AShadow: ICopyShadow; const ADbPath: string;
  const AUsers: TArray<TMemberUsers>): TArray<TMemberUsers>;

implementation

uses
  System.SysUtils, System.Generics.Collections,
  DRagLint.Storage.SQLite;

const
  META_SCAN_TYPE = 'scan_type';
  SCAN_PROJECT   = 'project';

type
  TCopyShadow = class(TInterfacedObject, ICopyShadow)
  strict private
    FCopied     : TDictionary<string, Boolean>; // shadow key of a copied file -> True
    FLibraryLike: TDictionary<string, Boolean>; // shadow key of a library-like database -> True
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddStore(const AStore: ISymbolStore; const ADbPath: string);
    function IsEmpty: Boolean;
    function IsShadowed(const ALibraryFilePath: string): Boolean;
    function Drops(const ADbPath, AFilePath: string): Boolean;
    function DropsFromStore(const AStore: ISymbolStore; const AFilePath: string): Boolean;
  end;

function ShadowKey(const APath: string): string;
begin
  Result:= if APath = '' then '' else LowerCase(ExpandFileName(APath));
end; // function

constructor TCopyShadow.Create;
begin
  inherited Create;
  FCopied     := TDictionary<string, Boolean>.Create;
  FLibraryLike:= TDictionary<string, Boolean>.Create;
end; // constructor

destructor TCopyShadow.Destroy;
begin
  FCopied.Free;
  FLibraryLike.Free;
  inherited Destroy;
end; // destructor

procedure TCopyShadow.AddStore(const AStore: ISymbolStore; const ADbPath: string);
var
  Row: TProjectCopyRow;
begin
  if (AStore = nil) or (ADbPath = '') then Exit;
  if not SameText(AStore.GetMetaValue(META_SCAN_TYPE), SCAN_PROJECT) then
  begin
    FLibraryLike.AddOrSetValue(ShadowKey(ADbPath), True);
    Exit;
  end;
  if not AStore.HasProjectCopies then Exit;
  for Row in AStore.GetProjectCopies do FCopied.AddOrSetValue(ShadowKey(Row.Path), True);
end; // procedure

function TCopyShadow.IsEmpty: Boolean;
begin
  Result:= FCopied.Count = 0;
end; // function

function TCopyShadow.IsShadowed(const ALibraryFilePath: string): Boolean;
begin
  Result:= (FCopied.Count > 0) and (ALibraryFilePath <> '') and FCopied.ContainsKey(ShadowKey(ALibraryFilePath));
end; // function

function TCopyShadow.Drops(const ADbPath, AFilePath: string): Boolean;
begin
  Result:= IsShadowed(AFilePath) and FLibraryLike.ContainsKey(ShadowKey(ADbPath));
end; // function

function TCopyShadow.DropsFromStore(const AStore: ISymbolStore; const AFilePath: string): Boolean;
begin
  Result:= (AStore <> nil) and Drops(AStore.DbPath, AFilePath);
end; // function

function LoadShadow(const ADbPaths: TArray<string>): ICopyShadow;
var
  Shadow: TCopyShadow;
  Seen  : TDictionary<string, Boolean>;
  Path  : string;
  Store : ISymbolStore;
begin
  Shadow:= TCopyShadow.Create;
  Result:= Shadow;
  Seen:= TDictionary<string, Boolean>.Create;
  try
    for Path in ADbPaths do
    begin
      if (Path = '') or Seen.ContainsKey(ShadowKey(Path)) or not FileExists(Path) then Continue;
      Seen.Add(ShadowKey(Path), True);
      try
        Store:= TSQLiteSymbolStore.CreateReadable(Path, {AReadOnly=}True);  // dl:ok query-in-loop@23a2 -- one open per database of the session (a handful), each read once; there is no set form across files
        Shadow.AddStore(Store, Path);
      except  // dl:ok try-except-swallowed@83c7 -- deliberate: an index that does not open keeps its rows (fail toward today's answer); the reader's own open reports it
        on Exception do
          Store:= nil; { an index that does not open keeps its rows; the reader's own open reports it }
      end;
      Store:= nil;
    end;
  finally
    Seen.Free;
  end;
end; // function

function LoadShadow(const AStores: TArray<ISymbolStore>): ICopyShadow;
var
  Shadow: TCopyShadow;
  Store : ISymbolStore;
begin
  Shadow:= TCopyShadow.Create;
  Result:= Shadow;
  for Store in AStores do
    if Store <> nil then Shadow.AddStore(Store, Store.DbPath);
end; // function

type
  { One shape for every row type that names its file by id (TSymbol, TReference). }
  TFileRows = record
    class function Keep<T>(const AShadow: ICopyShadow; const ADbPath: string; const AStore: ISymbolStore;
      const ARows: TArray<T>; const AFileIdOf: TFunc<T, Int64>): TArray<T>; static;
  end;

class function TFileRows.Keep<T>(const AShadow: ICopyShadow; const ADbPath: string; const AStore: ISymbolStore;
  const ARows: TArray<T>; const AFileIdOf: TFunc<T, Int64>): TArray<T>;
var
  Cache: TDictionary<Int64, Boolean>; { one GetFilePath per distinct file id: the rows of one call share few files }
  Kept : TList<T>;
  Row  : T;
  Drop : Boolean;
begin
  Result:= ARows;
  if (AShadow = nil) or AShadow.IsEmpty or (AStore = nil) or (Length(ARows) = 0) then Exit;
  Cache:= TDictionary<Int64, Boolean>.Create;
  Kept := TList<T>.Create;
  try
    for Row in ARows do
    begin
      var FileId: Int64:= AFileIdOf(Row);
      if not Cache.TryGetValue(FileId, Drop) then
      begin
        Drop:= AShadow.Drops(ADbPath, AStore.GetFilePath(FileId));
        Cache.Add(FileId, Drop);
      end;
      if not Drop then Kept.Add(Row);
    end;
    if Kept.Count < Length(ARows) then Result:= Kept.ToArray;
  finally
    Kept.Free;
    Cache.Free;
  end;
end; // function

function KeepSymbols(const AShadow: ICopyShadow; const ADbPath: string; const AStore: ISymbolStore;
  const ASyms: TArray<TSymbol>): TArray<TSymbol>;
begin
  Result:= TFileRows.Keep<TSymbol>(AShadow, ADbPath, AStore, ASyms,
    function(S: TSymbol): Int64
    begin
      Result:= S.FileId;
    end);
end; // function

function KeepRefs(const AShadow: ICopyShadow; const ADbPath: string; const AStore: ISymbolStore;
  const ARefs: TArray<TReference>): TArray<TReference>;
begin
  Result:= TFileRows.Keep<TReference>(AShadow, ADbPath, AStore, ARefs,
    function(R: TReference): Int64
    begin
      Result:= R.FileId;
    end);
end; // function
function KeepCallerRows(const AShadow: ICopyShadow; const ADbPath: string;
  const ARows: TQueryCallerRows): TQueryCallerRows;
var
  Kept        : TList<TQueryCallerRow>;
  Row         : TQueryCallerRow;
  I           : Integer;
  PendingFirst: Boolean;
  ViaLeft     : Integer; { rows of the current via group still to visit }
  ViaHead     : Integer; { Kept index of the group's first kept row; -1 = none yet }
  ViaKept     : Integer;
begin
  Result:= ARows;
  if (AShadow = nil) or AShadow.IsEmpty or (Length(ARows) = 0) then Exit;
  Kept:= TList<TQueryCallerRow>.Create;
  try
    PendingFirst:= False;
    ViaLeft:= 0;
    ViaHead:= -1;
    ViaKept:= 0;
    for I:= 0 to High(ARows) do
    begin
      Row:= ARows[I];
      if Row.FirstOfTarget then PendingFirst:= True;
      if Row.ViaCount > 0 then
      begin
        ViaLeft:= Row.ViaCount;
        ViaHead:= -1;
        ViaKept:= 0;
      end;
      var InVia: Boolean:= ViaLeft > 0;
      if InVia then Dec(ViaLeft);
      Row.ViaCount:= 0;
      if not AShadow.Drops(ADbPath, Row.FullPath) then
      begin
        { A callback row never heads a target run (the text form prints it with no header). }
        Row.FirstOfTarget:= PendingFirst and (Row.Confidence <> 'callback');
        if Row.FirstOfTarget then PendingFirst:= False;
        Kept.Add(Row);
        if InVia then
        begin
          if ViaHead < 0 then ViaHead:= Kept.Count - 1;
          Inc(ViaKept);
        end;
      end;
      if InVia and (ViaLeft = 0) and (ViaHead >= 0) then
      begin
        var Head: TQueryCallerRow:= Kept[ViaHead];
        Head.ViaCount:= ViaKept;
        Kept[ViaHead]:= Head;
      end;
    end; // for I
    if Kept.Count < Length(ARows) then Result:= Kept.ToArray;
  finally
    Kept.Free;
  end;
end; // function

function KeepUserRows(const AShadow: ICopyShadow; const ADbPath: string;
  const ARows: TArray<TMemberUserRow>): TArray<TMemberUserRow>;
var
  Row: TMemberUserRow;
begin
  Result:= nil;
  for Row in ARows do
    if not AShadow.Drops(ADbPath, Row.FullPath) then Result:= Result + [Row];
end; // function

function KeepMemberUsers(const AShadow: ICopyShadow; const ADbPath: string;
  const AUsers: TArray<TMemberUsers>): TArray<TMemberUsers>;
var
  U: TMemberUsers;
begin
  Result:= AUsers;
  if (AShadow = nil) or AShadow.IsEmpty or (Length(AUsers) = 0) then Exit;
  Result:= nil;
  for U in AUsers do
  begin
    var K: TMemberUsers:= U;
    K.Readers:= KeepUserRows(AShadow, ADbPath, U.Readers);
    K.Writers:= KeepUserRows(AShadow, ADbPath, U.Writers);
    K.Calls  := KeepUserRows(AShadow, ADbPath, U.Calls);
    if AShadow.Drops(ADbPath, U.FilePath) and (Length(K.Readers) + Length(K.Writers) + Length(K.Calls) = 0) then Continue;
    Result:= Result + [K];
  end;
end; // function

end.
