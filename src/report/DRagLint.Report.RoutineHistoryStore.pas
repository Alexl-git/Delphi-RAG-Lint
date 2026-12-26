unit DRagLint.Report.RoutineHistoryStore;

{ drag-lint 2.9 -- lane HISTORY29: the commit of every line, kept in a file beside the index (<index>.routine-history.txt), so that a file is
  asked for once. An entry holds for the text of the file (its hash in the index) AND for the commit the working copy stands on: the same
  text can get another history (pending edits are committed, a change is taken back). When the working copy has moved to another commit the
  files its commits touch are dropped, and all of them when that cannot be told or the .mailmap has changed.
  The file holds names of people, never an address. It is not part of the index and no command copies it into a bundle. }

interface

uses
  System.Generics.Collections, DRagLint.Query.Vcs, DRagLint.Report.AuthorNames,
  DRagLint.Query.VcsLines; // dl:unit DRagLint.Query.VcsLines accepted -- lines_not_committed is the mark the reader writes into its answer

const
  /// <summary>The files read in one run when the caller sets no other limit.</summary>
  ROUTINE_HISTORY_MAX_FILES = 500;

type
  /// <summary>A file as the index holds it.</summary>
  TIndexedFile = record
    Path: string;
    /// <summary>files.sha256.</summary>
    Sha: string;
  end;

  /// <summary>A commit whose lines are still in a routine.</summary>
  TRoutineCommit = record
    Id: string;
    TimeUnix: Int64;
    /// <summary>A position in TRoutineHistoryStore.Names.</summary>
    Author: Integer;
  end;

  /// <summary>Where the lines of one routine come from.</summary>
  TRoutineHistory = record
    /// <summary>False when the store has no answer for the text the index was made from.</summary>
    Known: Boolean;
    /// <summary>Each commit once, newest first.</summary>
    Commits: TArray<TRoutineCommit>;
    /// <summary>Lines that are not committed yet.</summary>
    Uncommitted: Integer;
  end;

  /// <summary>What a refresh did, in files.</summary>
  TRefreshCounts = record
    /// <summary>Asked from git or hg now.</summary>
    Read: Integer;
    /// <summary>Taken from the store.</summary>
    Kept: Integer;
    /// <summary>Not read because the limit was reached.</summary>
    Left: Integer;
    /// <summary>Changed after they were indexed, or gone.</summary>
    Stale: Integer;
    /// <summary>In no working copy, not tracked, or not readable for the tool.</summary>
    NoHistory: Integer;
    /// <summary>Starts of git or hg.</summary>
    Starts: Integer;
    /// <summary>'5 file(s) read, 0 from the store, ...'.</summary>
    /// <returns>One line without a period.</returns>
    function Text: string;
  end;

  /// <summary>The store of one index.</summary>
  /// <remarks>Not thread-safe. Reading never starts a tool; only Refresh does, and only it writes the file.</remarks>
  TRoutineHistoryStore = class
  strict private type
    TRoot = record
      Kind: TVcsKind;
      Head, Mailmap, Path: string;
    end;
    TEntry = record
      Sha: string;
      Root: Integer;
      { 'commit:lines commit:lines ...'; most entries are never looked at in one run, so they stay text }
      Runs: string;
    end;
  strict private
    FPath: string;
    FRoots: TList<TRoot>;
    FCommits: TList<TRoutineCommit>;
    FCommitAt: TDictionary<string, Integer>;
    FEntries: TDictionary<string, TEntry>;
    FNames: TAuthorNames;
    FProblems: TArray<string>;
    FKinds: set of TVcsKind;
    FToolFailure: string;
    FDirty: Boolean;
    procedure AddProblem(const pText: string);
    procedure AddToolFailure(const pText: string);
    procedure Clear;
    function ReadLine(const pLine: string): Boolean;
    procedure Load;
    procedure Save;
    procedure DropRoot(pRoot: Integer);
    function RootOf(const pCopy: TVcsWorkingCopy; var pStarts: Integer): Integer;
    procedure ReadCopy(const pCopy: TVcsWorkingCopy; pRoot: Integer; const pFiles: TArray<TIndexedFile>; const pPaths: TArray<string>; var pCounts: TRefreshCounts);
    function GetTools: string;
    function AddCommit(const pCommit: TVcsLineCommit; pMap: TMailmap): Integer;
  public
    /// <summary>Reads the store of an index; one that is missing, damaged or of another version is empty.</summary>
    /// <param name="pDbPath">The index.</param>
    constructor Create(const pDbPath: string);
    destructor Destroy; override;
    /// <summary>Brings the store up to date for some files.</summary>
    /// <param name="pFiles">The files; the first are read first when the limit does not reach for all.</param>
    /// <param name="pMaxFiles">The most files to ask git or hg for; 0 = no limit.</param>
    /// <param name="pWholeIndex">True when pFiles are all files of the index: entries of other files are removed.</param>
    /// <returns>What was done.</returns>
    /// <remarks>Reads the working copies only. A store that cannot be written is named in Problems; the answers of this instance hold.</remarks>
    function Refresh(const pFiles: TArray<TIndexedFile>; pMaxFiles: Integer; pWholeIndex: Boolean): TRefreshCounts;
    /// <summary>Where some lines of a file come from.</summary>
    /// <param name="pPath">The file as the index names it, any case.</param>
    /// <param name="pSha">files.sha256 of the text the lines are counted in.</param>
    /// <param name="pFirst">The first line, from 1.</param>
    /// <param name="pLast">The last line.</param>
    /// <returns>Not Known when the file was never read, or read with another text.</returns>
    function HistoryOf(const pPath, pSha: string; pFirst, pLast: Integer): TRoutineHistory;
    /// <summary>The people by position. Owned by the store.</summary>
    property Names: TAuthorNames read FNames;
    /// <summary>'git', 'hg', 'git, hg', or '' when Refresh found no working copy.</summary>
    property Tools: string read GetTools;
    /// <summary>What Refresh could not read or write; each reason once.</summary>
    property Problems: TArray<string> read FProblems;
    /// <summary>The first reason a git or hg call of Refresh failed; '' when none did. It is one of Problems too.</summary>
    property ToolFailure: string read FToolFailure;
  end;

/// <summary>The file that keeps the history beside an index.</summary>
/// <param name="pDbPath">The index.</param>
/// <returns>A full path.</returns>
function RoutineHistoryPath(const pDbPath: string): string;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.Hash, System.Math, System.Generics.Defaults, Winapi.Windows,
  DRagLint.Core.Encoding, DRagLint.Project.CondSelect;

const
  STORE_SUFFIX = '.routine-history.txt';
  STORE_FORMAT = 'routine-history/1';
  ROW_ROOT = 'r';
  ROW_COMMIT = 'c';
  ROW_FILE = 'f';
  ROOT_FIELDS = 5;
  COMMIT_FIELDS = 4;
  FILE_FIELDS = 5;
  MAILMAP_FILE = '.mailmap';
  GIT_SHALLOW = '.git\shallow';
  NO_ROOT = -1;

function RoutineHistoryPath(const pDbPath: string): string;
begin
  Result:= ExpandFileName(pDbPath) + STORE_SUFFIX;
end;

function KeyOf(const pPath: string): string;
begin
  Result:= ExpandFileName(pPath.Replace('/', '\')).ToLowerInvariant;
end;

function MailmapText(const pRoot: string): string;
begin
  Result:= '';
  var Path:= TPath.Combine(pRoot, MAILMAP_FILE);
  if TFile.Exists(Path) then
    Result:= TSourceFile.ReadUserText(Path);
end;

{ TRefreshCounts }

function TRefreshCounts.Text: string;
begin
  Result:= Format('%d file(s) read, %d from the store, %d start(s) of git or hg', [Read, Kept, Starts]);
  if Left > 0 then
    Result:= Result + Format('; %d file(s) left for the next run (limit of files per run)', [Left]);
  if Stale > 0 then
    Result:= Result + Format('; %d file(s) changed after they were indexed: reindex first', [Stale]);
  if NoHistory > 0 then
    Result:= Result + Format('; %d file(s) without a history (not tracked, or in no working copy)', [NoHistory]);
end;

{ TRoutineHistoryStore }

constructor TRoutineHistoryStore.Create(const pDbPath: string);
begin
  inherited Create;
  FPath:= RoutineHistoryPath(pDbPath);
  FRoots:= TList<TRoot>.Create;
  FCommits:= TList<TRoutineCommit>.Create;
  FCommitAt:= TDictionary<string, Integer>.Create;
  FEntries:= TDictionary<string, TEntry>.Create;
  FNames:= TAuthorNames.Create;
  Load;
end;

destructor TRoutineHistoryStore.Destroy;
begin
  FNames.Free;
  FEntries.Free;
  FCommitAt.Free;
  FCommits.Free;
  FRoots.Free;
  inherited;
end;

function TRoutineHistoryStore.GetTools: string;
begin
  var Kinds: TArray<string>:= [];
  for var Kind in FKinds do
    Kinds:= Kinds + [VcsKindName(Kind)];
  Result:= string.Join(', ', Kinds);
end;

procedure TRoutineHistoryStore.AddToolFailure(const pText: string);
begin
  if FToolFailure = '' then FToolFailure:= pText;
  AddProblem(pText);
end;

procedure TRoutineHistoryStore.AddProblem(const pText: string);
begin
  if not TArray.Contains<string>(FProblems, pText) then
    FProblems:= FProblems + [pText];
end;

procedure TRoutineHistoryStore.Clear;
begin
  FRoots.Clear;
  FCommits.Clear;
  FCommitAt.Clear;
  FEntries.Clear;
  FreeAndNil(FNames);
  FNames:= TAuthorNames.Create;
end;

{ One row: a working copy, a commit or a file. False = not a row of this format. }
function TRoutineHistoryStore.ReadLine(const pLine: string): Boolean;
begin
  var F:= pLine.Split([#9]);
  Result:= False;
  if (F[0] = ROW_ROOT) and (Length(F) = ROOT_FIELDS) then
  begin
    var Root:= Default(TRoot);
    Root.Kind:= if F[1] = VcsKindName(vkGit) then vkGit else vkHg;
    Root.Head:= F[2];
    Root.Mailmap:= F[3];
    Root.Path:= F[4];
    FRoots.Add(Root);
    Result:= True;
  end
  else if (F[0] = ROW_COMMIT) and (Length(F) = COMMIT_FIELDS) then
  begin
    var Commit:= Default(TRoutineCommit);
    Commit.Id:= F[1];
    Result:= TryStrToInt64(F[2], Commit.TimeUnix);
    Commit.Author:= FNames.Add(F[3], '');
    FCommitAt.AddOrSetValue(Commit.Id, FCommits.Add(Commit));
  end
  else if (F[0] = ROW_FILE) and (Length(F) = FILE_FIELDS) then
  begin
    var Entry:= Default(TEntry);
    Entry.Sha:= F[1];
    Entry.Runs:= F[4];
    Result:= TryStrToInt(F[2], Entry.Root) and InRange(Entry.Root, 0, FRoots.Count - 1);
    FEntries.AddOrSetValue(F[3], Entry);
  end;
end;

procedure TRoutineHistoryStore.Load;
begin
  if not TFile.Exists(FPath) then
    Exit;
  var Lines: TArray<string>;
  try
    Lines:= TEncoding.UTF8.GetString(TFile.ReadAllBytes(FPath)).Split([#10], TStringSplitOptions.ExcludeEmpty);
  except
    on E: EStreamError do
    begin
      AddProblem('the history beside the index could not be opened: ' + E.Message); { another run writes it: this one goes without }
      Exit;
    end;
  end;
  if (Length(Lines) = 0) or (Lines[0] <> STORE_FORMAT) then
    Exit;
  for var I:= 1 to High(Lines) do
    if not ReadLine(Lines[I]) then
    begin
      Clear;
      Exit;
    end;
end;

{ Written beside the target and moved over it, so that a reader never sees half a file. }
procedure TRoutineHistoryStore.Save;
begin
  var People:= FNames.Names;
  var Text:= TStringBuilder.Create;
  try
    Text.Append(STORE_FORMAT).Append(#10);
    for var R in FRoots do
      Text.Append(string.Join(#9, TArray<string>.Create(ROW_ROOT, VcsKindName(R.Kind), R.Head, R.Mailmap, R.Path))).Append(#10);
    for var C in FCommits do
      Text.Append(string.Join(#9, TArray<string>.Create(ROW_COMMIT, C.Id, IntToStr(C.TimeUnix), People[C.Author].Replace(#9, ' ')))).Append(#10);
    for var Pair in FEntries do
      Text.Append(string.Join(#9, TArray<string>.Create(ROW_FILE, Pair.Value.Sha, IntToStr(Pair.Value.Root), Pair.Key, Pair.Value.Runs))).Append(#10);
    var Temp:= FPath + '.' + IntToStr(GetCurrentProcessId) + '.tmp';
    try
      TFile.WriteAllBytes(Temp, TEncoding.UTF8.GetBytes(Text.ToString));
      if not MoveFileEx(PChar(Temp), PChar(FPath), MOVEFILE_REPLACE_EXISTING) then
      begin
        AddProblem('the history could not be kept: ' + SysErrorMessage(GetLastError));
        TFile.Delete(Temp);
      end;
    except
      on E: EInOutError do
        AddProblem('the history could not be kept: ' + E.Message);
      on E: EStreamError do
        AddProblem('the history could not be kept: ' + E.Message);
    end;
  finally
    Text.Free;
  end;
  FDirty:= False;
end;

procedure TRoutineHistoryStore.DropRoot(pRoot: Integer);
begin
  for var Key in FEntries.Keys.ToArray do
    if FEntries[Key].Root = pRoot then
      FEntries.Remove(Key);
end;

{ The working copy as a row of the store, moved to the commit it stands on now; NO_ROOT when it has none. }
function TRoutineHistoryStore.RootOf(const pCopy: TVcsWorkingCopy; var pStarts: Integer): Integer;
begin
  var Now:= Default(TRoot);
  Now.Kind:= pCopy.Kind;
  Now.Path:= pCopy.Root;
  Now.Mailmap:= THashSHA2.GetHashString(MailmapText(pCopy.Root));
  var Refusal: string;
  Inc(pStarts);
  if not ResolveRevision(pCopy, if pCopy.Kind = vkGit then 'HEAD' else '.', Now.Head, Refusal) then
  begin
    AddToolFailure(Refusal);
    Exit(NO_ROOT);
  end;
  for var I:= 0 to FRoots.Count - 1 do
    if SameText(FRoots[I].Path, Now.Path) then
    begin
      var Was:= FRoots[I];
      if (Was.Head = Now.Head) and (Was.Mailmap = Now.Mailmap) and (Was.Kind = Now.Kind) then
        Exit(I);
      FDirty:= True;
      FRoots[I]:= Now;
      var Changed: TArray<string>:= nil;
      var Same:= (Was.Mailmap = Now.Mailmap) and (Was.Kind = Now.Kind);
      if Same and (Was.Head <> Now.Head) then
      begin
        Inc(pStarts);
        Same:= ReadFilesBetween(pCopy, Was.Head, Now.Head, Changed, Refusal);
      end;
      if not Same then
      begin
        DropRoot(I);
        FCommitAt.Clear; { a commit can have another person now: it gets a new row }
      end;
      for var Key in Changed do
        FEntries.Remove(Key);
      Exit(I);
    end;
  FDirty:= True;
  Result:= FRoots.Add(Now);
end;

function TRoutineHistoryStore.AddCommit(const pCommit: TVcsLineCommit; pMap: TMailmap): Integer;
begin
  if FCommitAt.TryGetValue(pCommit.Id, Result) then
    Exit;
  var Name:= pCommit.Author;
  var Mail:= pCommit.Mail;
  pMap.Map(Name, Mail);
  var Row:= Default(TRoutineCommit);
  Row.Id:= pCommit.Id;
  Row.TimeUnix:= pCommit.TimeUnix;
  Row.Author:= FNames.Add(Name, Mail);
  Result:= FCommits.Add(Row);
  FCommitAt.Add(Row.Id, Result);
end;

procedure TRoutineHistoryStore.ReadCopy(const pCopy: TVcsWorkingCopy; pRoot: Integer; const pFiles: TArray<TIndexedFile>; const pPaths: TArray<string>; var pCounts: TRefreshCounts);
begin
  var Map:= TMailmap.Create(MailmapText(pCopy.Root));
  try
    var Refusal: string;
    var Answers:= ReadFileLines(pCopy, pPaths,
      function(const pCommit: TVcsLineCommit): Integer
      begin
        Result:= AddCommit(pCommit, Map);
      end, pCounts.Starts, Refusal);
    if Refusal <> '' then
      AddToolFailure(Refusal);
    for var I:= 0 to High(Answers) do
    begin
      if not Answers[I].Known then
      begin
        Inc(pCounts.NoHistory);
        Continue;
      end;
      Inc(pCounts.Read);
      var Entry:= Default(TEntry);
      Entry.Sha:= pFiles[I].Sha;
      Entry.Root:= pRoot;
      var Parts: TArray<string>;
      SetLength(Parts, Length(Answers[I].Runs));
      for var K:= 0 to High(Parts) do
        Parts[K]:= Format('%d:%d', [Answers[I].Runs[K].Commit, Answers[I].Runs[K].Count]);
      Entry.Runs:= string.Join(' ', Parts);
      FEntries.AddOrSetValue(KeyOf(pFiles[I].Path), Entry);
      FDirty:= True;
    end;
  finally
    Map.Free;
  end;
end;

type
  { a working copy in one refresh }
  TCopyWork = class
    Copy: TVcsWorkingCopy;
    Root: Integer;
    { nil until the first file that is not in the store }
    Tracked: TDictionary<string, string>;
    Files: TArray<TIndexedFile>;
    Paths: TArray<string>;
    destructor Destroy; override;
  end;

destructor TCopyWork.Destroy;
begin
  Tracked.Free;
  inherited;
end;

function TRoutineHistoryStore.Refresh(const pFiles: TArray<TIndexedFile>; pMaxFiles: Integer; pWholeIndex: Boolean): TRefreshCounts;
begin
  Result:= Default(TRefreshCounts);
  var Works:= TObjectList<TCopyWork>.Create(True);
  var ByFolder:= TDictionary<string, TCopyWork>.Create;
  var Listed:= TDictionary<string, Boolean>.Create;
  try
    var Wanted:= 0;
    for var F in pFiles do
    begin
      var Key:= KeyOf(F.Path);
      if not Listed.TryAdd(Key, True) then
        Continue;
      var Folder:= ExtractFileDir(Key);
      var Work: TCopyWork;
      if not ByFolder.TryGetValue(Folder, Work) then
      begin
        Work:= nil;
        var Found: TVcsWorkingCopy;
        var Refusal: string;
        if FindWorkingCopy(Folder, Found, Refusal) then
        begin
          for var W in Works do
            if SameText(W.Copy.Root, Found.Root) then
              Work:= W;
          if not Assigned(Work) then
          begin
            Work:= TCopyWork.Create;
            Works.Add(Work);
            Work.Copy:= Found;
            Work.Root:= RootOf(Found, Result.Starts);
            if Work.Root <> NO_ROOT then
              Include(FKinds, Found.Kind);
            if (Found.Kind = vkGit) and TFile.Exists(TPath.Combine(Found.Root, GIT_SHALLOW)) then
              AddProblem('a working copy is a shallow clone: lines older than the clone are given to its oldest commit');
          end;
        end;
        ByFolder.Add(Folder, Work);
      end;
      if not Assigned(Work) or (Work.Root = NO_ROOT) then
      begin
        Inc(Result.NoHistory);
        Continue;
      end;
      var Entry: TEntry;
      if FEntries.TryGetValue(Key, Entry) and SameText(Entry.Sha, F.Sha) then
      begin
        Inc(Result.Kept);
        Continue;
      end;
      if not Assigned(Work.Tracked) then
      begin
        Work.Tracked:= TDictionary<string, string>.Create;
        var Refusal: string;
        Inc(Result.Starts);
        if not ReadTrackedFiles(Work.Copy, Work.Tracked, Refusal) then
          AddToolFailure(Refusal);
      end;
      var Spelled: string;
      if not Work.Tracked.TryGetValue(Key, Spelled) then
        Inc(Result.NoHistory)
      else if not TFile.Exists(F.Path) or not SameText(IndexerSha(F.Path), F.Sha) then
        Inc(Result.Stale)
      else if (pMaxFiles > 0) and (Wanted >= pMaxFiles) then
        Inc(Result.Left)
      else
      begin
        Inc(Wanted);
        Work.Files:= Work.Files + [F];
        Work.Paths:= Work.Paths + [Spelled];
      end;
    end;
    for var W in Works do
      if Length(W.Files) > 0 then
        ReadCopy(W.Copy, W.Root, W.Files, W.Paths, Result);
    if pWholeIndex then
      for var Key in FEntries.Keys.ToArray do
        if not Listed.ContainsKey(Key) then
        begin
          FEntries.Remove(Key);
          FDirty:= True;
        end;
    if FDirty then
      Save;
  finally
    Listed.Free;
    ByFolder.Free;
    Works.Free;
  end;
end;

function TRoutineHistoryStore.HistoryOf(const pPath, pSha: string; pFirst, pLast: Integer): TRoutineHistory;
begin
  Result:= Default(TRoutineHistory);
  var Entry: TEntry;
  if (pFirst < 1) or (pLast < pFirst) or not FEntries.TryGetValue(KeyOf(pPath), Entry) or not SameText(Entry.Sha, pSha) then
    Exit;
  var Seen:= TDictionary<Integer, Boolean>.Create;
  try
    var Line:= 1;
    for var Part in Entry.Runs.Split([' ']) do
    begin
      var Pair:= Part.Split([':']);
      var Commit, Count: Integer;
      if (Length(Pair) <> 2) or not TryStrToInt(Pair[0], Commit) or not TryStrToInt(Pair[1], Count) or (Commit >= FCommits.Count) then
        Exit(Default(TRoutineHistory));
      var Mine:= Min(pLast, Line + Count - 1) - Max(pFirst, Line) + 1;
      if Mine > 0 then
        if Commit = LINES_NOT_COMMITTED then
          Inc(Result.Uncommitted, Mine)
        else if Seen.TryAdd(Commit, True) then
          Result.Commits:= Result.Commits + [FCommits[Commit]];
      Inc(Line, Count);
    end;
    Result.Known:= Line > pLast;
  finally
    Seen.Free;
  end;
  TArray.Sort<TRoutineCommit>(Result.Commits, TComparer<TRoutineCommit>.Construct(
    function(const pA, pB: TRoutineCommit): Integer
    begin
      Result:= CompareValue(pB.TimeUnix, pA.TimeUnix);
      if Result = 0 then
        Result:= CompareStr(pA.Id, pB.Id);
    end));
end;

end.
