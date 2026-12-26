unit DRagLint.Report.RoutineHistory;

{ drag-lint 2.9 -- lane HISTORY29: who changed a routine last, for the `routine-history` verb, the site, the hover card and the repair order.
  The answer is made from the lines of the routine as they are today (DRagLint.Report.RoutineHistoryStore), not from a search in the whole
  history: see HISTORY_LIMITS for what that cannot tell. }

interface

uses
  System.Generics.Collections, DRagLint.Core.Interfaces, DRagLint.Core.Model, DRagLint.Report.AuthorNames, DRagLint.Report.RoutineHistoryStore;

const
  /// <summary>What the numbers are and what they cannot tell; shown wherever they are.</summary>
  HISTORY_LIMITS = 'Read from the lines of the routine as they are today: the last change is the newest commit one of them comes from, and changes are ' +
    'the commits they come from. A commit whose lines were all changed again is not counted, and one that only removed lines leaves no trace.';

type
  /// <summary>A routine with a body, and its history.</summary>
  TRoutineRow = record
    /// <summary>symbols.id.</summary>
    Id: Integer;
    Name: string;
    /// <summary>The file that holds the body, with its hash in the index.</summary>
    Source: TIndexedFile;
    /// <summary>The lines of the body, heading included.</summary>
    First, Last: Integer;
    History: TRoutineHistory;
  end;

  /// <summary>The names of the people as they are shown: as committed, or letters.</summary>
  /// <remarks>Letters are given in the order the people are asked for, so the same answer has the same letters. Not thread-safe.</remarks>
  TShownNames = class
  strict private
    FNames: TArray<string>;
    FHide: Boolean;
    FLetters: TDictionary<Integer, string>;
  public
    /// <summary>Takes the names over.</summary>
    /// <param name="pNames">The people of a store. Read once, not owned.</param>
    /// <param name="pHide">True = letters (A1, A2, ...).</param>
    constructor Create(pNames: TAuthorNames; pHide: Boolean);
    destructor Destroy; override;
    /// <summary>A person.</summary>
    /// <param name="pAuthor">A position in the names.</param>
    /// <returns>The name or the letter.</returns>
    function Shown(pAuthor: Integer): string;
  end;

/// <summary>The routines of an index that have a body.</summary>
/// <param name="pDbPath">The index.</param>
/// <returns>By file and line. History is not filled.</returns>
/// <exception cref="EDatabaseError">The index cannot be read.</exception>
function LoadRoutineRows(const pDbPath: string): TArray<TRoutineRow>;

/// <summary>The files of an index.</summary>
/// <param name="pDbPath">The index.</param>
/// <returns>Every file with its hash.</returns>
/// <exception cref="EDatabaseError">The index cannot be read.</exception>
function LoadIndexedFiles(const pDbPath: string): TArray<TIndexedFile>;

/// <summary>The files of some routines.</summary>
/// <param name="pRows">The routines.</param>
/// <returns>Each file once, in the order of the routines.</returns>
function FilesOfRoutines(const pRows: TArray<TRoutineRow>): TArray<TIndexedFile>;

/// <summary>Fills the history of routines from a store.</summary>
/// <param name="pRows">The routines.</param>
/// <param name="pStore">The store, refreshed or not.</param>
procedure FillHistories(var pRows: TArray<TRoutineRow>; pStore: TRoutineHistoryStore);

/// <summary>The number of different people.</summary>
/// <param name="pHistory">A history.</param>
/// <returns>0 when no line is committed.</returns>
function PeopleOf(const pHistory: TRoutineHistory): Integer;

/// <summary>A history as one phrase.</summary>
/// <param name="pHistory">A history that is Known.</param>
/// <param name="pNames">Says who is who.</param>
/// <returns>'2026-06-30 by Ada North; 3 changes by 2 people in its lines; 2 lines not committed'.</returns>
function HistoryText(const pHistory: TRoutineHistory; pNames: TShownNames): string;

/// <summary>The line of the hover card about the last change.</summary>
/// <param name="pStore">The index of the symbol.</param>
/// <param name="pSymbol">The symbol.</param>
/// <returns>One line, or none: no body, no history kept beside the index, or the unit changed after the history was read.</returns>
/// <remarks>Never starts git or hg. The store is read again only when its file changed. Thread-safe.</remarks>
function HoverHistoryLines(const pStore: ISymbolStore; const pSymbol: TSymbol): TArray<string>;

implementation

uses
  System.SysUtils, System.SyncObjs, DRagLint.Charts.Index, DRagLint.Core.FileTime, DRagLint.Report.ChangeHistory;

const
  HOVER_LABEL = 'Last changed: ';

{ TShownNames }

constructor TShownNames.Create(pNames: TAuthorNames; pHide: Boolean);
begin
  inherited Create;
  FNames:= pNames.Names;
  FHide:= pHide;
  FLetters:= TDictionary<Integer, string>.Create;
end;

destructor TShownNames.Destroy;
begin
  FLetters.Free;
  inherited;
end;

function TShownNames.Shown(pAuthor: Integer): string;
begin
  if not FHide then
    Exit(FNames[pAuthor]);
  if not FLetters.TryGetValue(pAuthor, Result) then
  begin
    Result:= AuthorLetter(FLetters.Count);
    FLetters.Add(pAuthor, Result);
  end;
end;

{ ---------- the routines ---------- }

function LoadRoutineRows(const pDbPath: string): TArray<TRoutineRow>;
begin
  Result:= nil;
  var Index:= TChartsIndex.Create(pDbPath);
  try
    { a body in an include file belongs to that file }
    var Rows:= Index.Query('SELECT s.id AS id, s.qualified_name AS name, f.path AS path, f.sha256 AS sha, s.impl_start_line AS a, s.impl_end_line AS b' +
      ' FROM symbols s JOIN files f ON f.id = COALESCE(NULLIF(s.impl_file_id, 0), s.file_id)' +
      ' WHERE s.impl_start_line > 0 AND s.impl_end_line >= s.impl_start_line ORDER BY f.path COLLATE NOCASE, s.impl_start_line, s.id');
    try
      SetLength(Result, Rows.Count);
      for var I:= 0 to Rows.Count - 1 do
      begin
        Result[I].Id:= Rows[I].I('id');
        Result[I].Name:= Rows[I].S('name');
        Result[I].Source.Path:= Rows[I].S('path');
        Result[I].Source.Sha:= Rows[I].S('sha');
        Result[I].First:= Rows[I].I('a');
        Result[I].Last:= Rows[I].I('b');
      end;
    finally
      Rows.Free;
    end;
  finally
    Index.Free;
  end;
end;

function LoadIndexedFiles(const pDbPath: string): TArray<TIndexedFile>;
begin
  Result:= nil;
  var Index:= TChartsIndex.Create(pDbPath);
  try
    var Rows:= Index.Query('SELECT path, sha256 AS sha FROM files ORDER BY id');
    try
      SetLength(Result, Rows.Count);
      for var I:= 0 to Rows.Count - 1 do
      begin
        Result[I].Path:= Rows[I].S('path');
        Result[I].Sha:= Rows[I].S('sha');
      end;
    finally
      Rows.Free;
    end;
  finally
    Index.Free;
  end;
end;

function FilesOfRoutines(const pRows: TArray<TRoutineRow>): TArray<TIndexedFile>;
begin
  var Seen:= TDictionary<string, Boolean>.Create;
  var Files:= TList<TIndexedFile>.Create;
  try
    for var Row in pRows do
      if Seen.TryAdd(Row.Source.Path, True) then
        Files.Add(Row.Source);
    Result:= Files.ToArray;
  finally
    Files.Free;
    Seen.Free;
  end;
end;

procedure FillHistories(var pRows: TArray<TRoutineRow>; pStore: TRoutineHistoryStore);
begin
  for var I:= 0 to High(pRows) do
    pRows[I].History:= pStore.HistoryOf(pRows[I].Source.Path, pRows[I].Source.Sha, pRows[I].First, pRows[I].Last);
end;

{ ---------- the words ---------- }

function PeopleOf(const pHistory: TRoutineHistory): Integer;
begin
  var People: TArray<Integer>:= [];
  for var C in pHistory.Commits do
    if not TArray.Contains<Integer>(People, C.Author) then
      People:= People + [C.Author];
  Result:= Length(People);
end;

function HistoryText(const pHistory: TRoutineHistory; pNames: TShownNames): string;
begin
  if Length(pHistory.Commits) = 0 then
    Exit('not committed yet');
  var Last:= pHistory.Commits[0];
  var People:= PeopleOf(pHistory);
  Result:= Format('%s by %s; %d %s by %d %s in its lines', [UnixDay(Last.TimeUnix), pNames.Shown(Last.Author),
    Length(pHistory.Commits), if Length(pHistory.Commits) = 1 then 'change' else 'changes', People, if People = 1 then 'person' else 'people']);
  if pHistory.Uncommitted > 0 then
    Result:= Result + Format('; %d %s not committed', [pHistory.Uncommitted, if pHistory.Uncommitted = 1 then 'line' else 'lines']);
end;

{ ---------- the hover card ---------- }

type
  { The store of the index that was hovered last. A language server answers from more than one thread. }
  THoverStore = class
  strict private
    class var FLock: TCriticalSection;
    class var FStore: TRoutineHistoryStore;
    class var FNames: TShownNames;
    class var FPath: string;
    class var FTime, FSize: Int64;
    class procedure Forget; static;
  public
    class constructor Create;
    class destructor Destroy;
    class function LineOf(const pDbPath, pPath, pSha: string; pFirst, pLast: Integer): string; static;
  end;

class constructor THoverStore.Create;
begin
  FLock:= TCriticalSection.Create;
end;

class destructor THoverStore.Destroy;
begin
  Forget;
  FLock.Free;
end;

class procedure THoverStore.Forget;
begin
  FreeAndNil(FNames);
  FreeAndNil(FStore);
  FPath:= '';
end;

class function THoverStore.LineOf(const pDbPath, pPath, pSha: string; pFirst, pLast: Integer): string;
begin
  Result:= '';
  var Time, Size: Int64;
  if not TryGetFileMTimeAndSize(RoutineHistoryPath(pDbPath), Time, Size) then
    Exit;
  FLock.Enter;
  try
    if (FPath <> pDbPath) or (FTime <> Time) or (FSize <> Size) then
    begin
      Forget;
      FStore:= TRoutineHistoryStore.Create(pDbPath);
      FNames:= TShownNames.Create(FStore.Names, False);
      FPath:= pDbPath;
      FTime:= Time;
      FSize:= Size;
    end;
    var History:= FStore.HistoryOf(pPath, pSha, pFirst, pLast);
    if History.Known then
      Result:= HistoryText(History, FNames);
  finally
    FLock.Leave;
  end;
end;

{ The hash of a file in the index: the lines of the symbol are counted in that text. }
function ShaOf(const pDbPath: string; pFileId: Int64): string;
begin
  Result:= '';
  var Index:= TChartsIndex.Create(pDbPath);
  try
    var Rows:= Index.Query(Format('SELECT sha256 AS sha FROM files WHERE id = %d', [pFileId]));
    try
      if Rows.Count > 0 then
        Result:= Rows[0].S('sha');
    finally
      Rows.Free;
    end;
  finally
    Index.Free;
  end;
end;

function HoverHistoryLines(const pStore: ISymbolStore; const pSymbol: TSymbol): TArray<string>;
begin
  Result:= nil;
  if (pSymbol.ImplStartLine <= 0) or not FileExists(RoutineHistoryPath(pStore.DbPath)) then
    Exit;
  var FileId:= if pSymbol.ImplFileId > 0 then pSymbol.ImplFileId else pSymbol.FileId;
  var Line:= THoverStore.LineOf(pStore.DbPath, pStore.GetFilePath(FileId), ShaOf(pStore.DbPath, FileId), pSymbol.ImplStartLine, pSymbol.ImplEndLine);
  if Line <> '' then
    Result:= [HOVER_LABEL + Line];
end;

end.
