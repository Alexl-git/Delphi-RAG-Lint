unit DRagLint.Query.GroupCallers;

/// <summary>Who uses one symbol in every project of a group, in one answer: each row names the indexes that hold it.</summary>
/// <remarks>What makes two rows one. A symbol is the same in two indexes when its full name, its signature and its source file are the same:
/// a shared unit compiled into a client and a server is one symbol, two units of one name in two folders are two. A caller is the same when
/// its file, its name and its signature are the same; its places are not added up. A library says where a symbol is declared, never who calls
/// it. An index that is missing, unreadable, out of date or written by an older drag-lint is named, and IsComplete is False.
/// Opens every index read-only.</remarks>

interface

uses
  System.JSON,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Index.ProjectGroup,
  DRagLint.Query.CallerSites,  // dl:unit DRagLint.Query.CallerSites accepted -- the words for how a place uses a symbol are declared once, with the reader of the places
  DRagLint.Query.CallView;  // dl:unit DRagLint.Query.CallView accepted -- one row limit for both lists of the callers view

type
  /// <summary>How one index of the group answered.</summary>
  TGroupIndexState = (
    /// <summary>It was asked.</summary>
    gisAnswered,
    /// <summary>The name is no section of the manifest.</summary>
    gisUnknownSection,
    /// <summary>There is no index file.</summary>
    gisNotIndexed,
    /// <summary>An index this engine does not read any more.</summary>
    gisOldSchema,
    /// <summary>Not an index, or damaged.</summary>
    gisUnreadable);

  /// <summary>What the question is about.</summary>
  TGroupQuestion = record
    /// <summary>A full name (Unit.TType.Member), a part of it (TType.Member), or a bare name.</summary>
    Name: string;
    /// <summary>A place instead of a name: the file, full path; ''.</summary>
    FilePath: string;
    /// <summary>1-based line of the place.</summary>
    Line: Integer;
    /// <summary>1-based column; 0 = the routine around the line.</summary>
    Col: Integer;
    /// <summary>Leave out addresses and form events.</summary>
    CallsOnly: Boolean;
    /// <summary>The symbol itself, when it is known; an empty name when only Name or a place is.</summary>
    /// <remarks>Its id is that of the index it was found in, 0 for a library symbol that no open index declares.</remarks>
    Exact: TSymbol;
    /// <summary>The source file of Exact; ''.</summary>
    ExactFile: string;
  end;

  /// <summary>One index and its share of the answer.</summary>
  TGroupIndexRow = record
    /// <summary>The member of the group.</summary>
    Member: TGroupMember;
    State: TGroupIndexState;
    /// <summary>Why it did not answer; ''.</summary>
    Reason: string;
    /// <summary>Indexed files that differ from the disk.</summary>
    StaleFiles: Integer;
    /// <summary>An older drag-lint wrote it: links can be missing.</summary>
    IsOlder: Boolean;
    /// <summary>Why it holds only a part of its files: no index run has ever completed it, or the last one was stopped; ''.</summary>
    Unfinished: string;
    /// <summary>It declares the symbol (for a project: the unit is compiled into it).</summary>
    IsDeclaring: Boolean;
    /// <summary>Different callers.</summary>
    Callers: Integer;
    /// <summary>The question is about a library symbol, and this index was built without the library: it cannot say who calls it.</summary>
    IsWithoutLibrary: Boolean;
    /// <summary>The command that renews it; '' = nothing to repair.</summary>
    Repair: string;
    /// <summary>Calls of the bare name that no resolver could tie to anything; counted when Callers is 0.</summary>
    Unbound: Integer;
    /// <summary>The open index; nil when it did not answer.</summary>
    Store: ISymbolStore;
    /// <summary>The ids of the symbols the question means, in this index.</summary>
    TargetIds: TArray<Int64>;
    /// <summary>The places that use them, in this index; empty for a library.</summary>
    Sites: TArray<TCallerSite>;
    /// <summary>True when it answered from the source as it is on the disk, with every link this engine knows.</summary>
    /// <returns>False makes the whole answer incomplete.</returns>
    function IsComplete: Boolean;
  end;

  /// <summary>One symbol the question means.</summary>
  TGroupTarget = record
    QName: string;
    Signature: string;
    Kind: string;
    FilePath: string;
    /// <summary>1-based line of the declaration.</summary>
    Line: Integer;
    /// <summary>Names of the indexes that declare it.</summary>
    DeclaredIn: TArray<string>;
    /// <summary>1, or the number of overloads a library declares: a project's index does not hold which of them a call means.</summary>
    Overloads: Integer;
  end;

  /// <summary>One caller.</summary>
  TGroupCaller = record
    /// <summary>Position in Targets.</summary>
    Target: Integer;
    Caller: string;
    FilePath: string;
    /// <summary>1-based line of its first place.</summary>
    Line: Integer;
    /// <summary>Places, in the index that holds most of them.</summary>
    Sites: Integer;
    /// <summary>call, address, event, read, write; access = a library property or field, read or written.</summary>
    How: string;
    Sure: Boolean;
    /// <summary>The interface method it goes through; ''.</summary>
    Via: string;
    /// <summary>Names of the indexes that hold it.</summary>
    Indexes: TArray<string>;
    /// <summary>The first of them, and the caller's id there; 0 = no routine.</summary>
    DbPath: string;
    Id: Int64;
  end;

  /// <summary>The answer.</summary>
  TGroupCallersReport = record
    Group: string;
    /// <summary>What was asked, for the texts.</summary>
    Asked: string;
    /// <summary>Why nothing was looked for (nothing at that place, too many symbols of the name); ''.</summary>
    Notice: string;
    Targets: TArray<TGroupTarget>;
    /// <summary>By target, file and line.</summary>
    Callers: TArray<TGroupCaller>;
    Indexes: TArray<TGroupIndexRow>;
    /// <summary>True when every index answered from the source as it is on the disk.</summary>
    /// <returns>False as soon as one is missing, out of date or older. True says nothing about a project outside the group.</returns>
    function IsComplete: Boolean;
  end;

  /// <summary>Opens an index for reading.</summary>
  /// <param name="pDbPath">Full path of an existing file.</param>
  /// <returns>The store; an exception makes the index "unreadable".</returns>
  TGroupStoreOpener = reference to function(const pDbPath: string): ISymbolStore;

const
  /// <summary>Symbols of one name that are answered; above that a fuller name is asked for.</summary>
  GROUP_TARGETS_MAX = 40;

/// <summary>Opens one index of a group and says in the row what is wrong with it.</summary>
/// <param name="pRow">Its Member is set; receives Store, or a State and Reason, and what makes the index out of date.</param>
/// <param name="pOpen">Opens the file; nil = a new read-only store.</param>
procedure OpenGroupIndex(var pRow: TGroupIndexRow; const pOpen: TGroupStoreOpener);

/// <summary>One line on what an index could not say: not indexed, too old, out of date.</summary>
/// <param name="pRow">From OpenGroupIndex.</param>
/// <returns>'' when it answered in full.</returns>
function GapOf(const pRow: TGroupIndexRow): string;

/// <summary>Asks every index of a group about one symbol.</summary>
/// <param name="pGroup">A group without Error.</param>
/// <param name="pQuestion">The name or the place.</param>
/// <param name="pOpen">Opens an index; nil = a new read-only store for each.</param>
/// <returns>Rows for every member, answered or not. A bare name means the projects' symbols of that name; the library's only when no
/// project declares one.</returns>
function BuildGroupCallers(const pGroup: TProjectGroup; const pQuestion: TGroupQuestion; const pOpen: TGroupStoreOpener): TGroupCallersReport;

/// <summary>The question about a symbol that the callers view has found.</summary>
/// <param name="pSubject">Its State is cvsFound.</param>
/// <returns>A question about exactly this symbol, overload and file.</returns>
function QuestionAbout(const pSubject: TCallViewSubject): TGroupQuestion;

/// <summary>The first lines of the answer: the question and each symbol it means.</summary>
/// <param name="pReport">From BuildGroupCallers.</param>
/// <param name="pWithCallers">Put the callers under each symbol.</param>
/// <returns>Lines, each with a line end.</returns>
function GroupTargetsToText(const pReport: TGroupCallersReport; pWithCallers: Boolean): string;

/// <summary>The last lines of the answer: each index, what it could not say and the command that repairs it.</summary>
/// <param name="pReport">From BuildGroupCallers.</param>
/// <returns>Lines, each with a line end.</returns>
function GroupIndexesToText(const pReport: TGroupCallersReport): string;

/// <summary>The callers in the form the callers view reads.</summary>
/// <param name="pReport">From BuildGroupCallers.</param>
/// <returns>{group, total, unbound, notes[], rows[{name, id, db, file, line, how, sure, via, sites, indexes}]}, CALL_VIEW_ROWS_MAX rows
/// at most; notes has a line for each index that could not answer in full. The caller frees it.</returns>
function GroupCallersToView(const pReport: TGroupCallersReport): TJSONObject;

/// <summary>The answer as JSON.</summary>
/// <param name="pReport">The answer.</param>
/// <returns>A new object the caller owns: group, asked, complete, notice, targets [{name, signature, kind, file, line, overloads, declaredIn,
/// callers {total, rows [{name, file, line, sites, how, sure, via, indexes, db, id}]}}], indexes [{name, kind, db, state, reason, repair,
/// staleFiles, olderIndex, unfinished (why; '' = complete), declares, callers, unbound, withoutLibrary}].</returns>
function GroupCallersToJson(const pReport: TGroupCallersReport): TJSONObject;

/// <summary>The answer as text; it ends in a line that says how many indexes answered.</summary>
/// <param name="pReport">The answer.</param>
/// <returns>Lines ending in CRLF.</returns>
function GroupCallersToText(const pReport: TGroupCallersReport): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.Core.IndexRunState,  // dl:unit DRagLint.Core.IndexRunState accepted -- the key of the run mark is the indexer's, one declaration
  DRagLint.Core.Versions,  // dl:unit DRagLint.Core.Versions accepted -- the key of the index fingerprint is the engine's, one declaration
  DRagLint.Index.Freshness,
  DRagLint.Query.UsageScope,
  DRagLint.Storage.IndexAge,
  DRagLint.Storage.Schema,  // dl:unit DRagLint.Storage.Schema accepted -- the oldest schema the engine reads is declared there
  DRagLint.Storage.SQLite;

const
  STATE_NAMES: array[TGroupIndexState] of string = ('answered', 'unknown-section', 'not-indexed', 'old-schema', 'unreadable');
  STATE_TEXTS: array[TGroupIndexState] of string = ('', 'NOT IN THE MANIFEST', 'NOT INDEXED', 'INDEX TOO OLD', 'UNREADABLE');
  HOW_ACCESS = 'access';
  SCHEMA_KEY = 'schema_version';
  PLATFORM_PART = 'plat=';

type
  { Collects the answer; one instance per question. }
  TGroupAsker = class  // dl:ok high-response@7fb5 -- one question over several indexes: the calls are the reads of one answer, each step is a method of its own
  strict private
    FReport: TGroupCallersReport;
    FQuestion: TGroupQuestion;
    FStores: TArray<ISymbolStore>;
    FTargetByKey: TDictionary<string, Integer>;
    FLibraryTargets: TDictionary<Integer, Boolean>;
    FDeclared: TArray<TArray<TPair<Integer, TSymbol>>>;
    FCallers: TList<TGroupCaller>;
    FCallerByKey: TDictionary<string, Integer>;
    FSignatures: TDictionary<string, string>;
    procedure ReadPlace;
    procedure AddTarget(pIndex: Integer; const pSymbol: TSymbol);
    procedure AddDeclarations(pIsLibrary: Boolean);
    procedure AddSites(pIndex, pTarget: Integer; const pSites: TArray<TCallerSite>; pIsSureTarget: Boolean);
    procedure AskProject(pIndex: Integer);
    function SignatureOf(pIndex: Integer; pId: Int64): string;
    function ExternalTargetOf(const pQName: string; out pIsOnly: Boolean): Integer;
    procedure SortCallers;
    function RepairOf(const pRow: TGroupIndexRow): string;
    function IsWanted(pIndex: Integer; const pSymbol: TSymbol): Boolean;
    function SymbolsNamed(pIndex: Integer): TArray<TSymbol>;
  public
    constructor Create(const pGroup: TProjectGroup; const pQuestion: TGroupQuestion);
    destructor Destroy; override;
    function Ask(const pOpen: TGroupStoreOpener): TGroupCallersReport;
  end;

function PathKey(const pPath: string): string;
begin
  Result:= ExpandFileName(pPath).ToLower;
end;

{ win32 or win64 as the index was built, '' when it does not say. }
function PlatformOf(const pStore: ISymbolStore): string;
begin
  Result:= '';
  for var Part in pStore.GetMetaValue(INDEXER_FINGERPRINT_META_KEY).Split([';']) do
    if Part.StartsWith(PLATFORM_PART) then
      Result:= Part.Substring(Length(PLATFORM_PART));
end;

function QuestionAbout(const pSubject: TCallViewSubject): TGroupQuestion;
begin
  Result:= Default(TGroupQuestion);
  Result.Exact:= pSubject.Found.Symbol;
  Result.Name:= Result.Exact.QualifiedName;
  if pSubject.Found.Store <> nil then
    Result.ExactFile:= pSubject.Found.Store.GetFilePath(Result.Exact.FileId);
end;

constructor TGroupAsker.Create(const pGroup: TProjectGroup; const pQuestion: TGroupQuestion);
begin
  inherited Create;
  FQuestion:= pQuestion;
  if FQuestion.ExactFile <> '' then
    FQuestion.ExactFile:= PathKey(FQuestion.ExactFile);
  FReport.Group:= pGroup.Name;
  FReport.Asked:= if pQuestion.FilePath = '' then pQuestion.Name else Format('%s:%d:%d', [pQuestion.FilePath, pQuestion.Line, pQuestion.Col]);
  SetLength(FReport.Indexes, Length(pGroup.Members));
  for var I:= 0 to High(pGroup.Members) do
    FReport.Indexes[I].Member:= pGroup.Members[I];
  SetLength(FStores, Length(pGroup.Members));
  SetLength(FDeclared, Length(pGroup.Members));
  FTargetByKey:= TDictionary<string, Integer>.Create;
  FLibraryTargets:= TDictionary<Integer, Boolean>.Create;
  FCallers:= TList<TGroupCaller>.Create;
  FCallerByKey:= TDictionary<string, Integer>.Create;
  FSignatures:= TDictionary<string, string>.Create;
end;

destructor TGroupAsker.Destroy;
begin
  FSignatures.Free;
  FCallerByKey.Free;
  FCallers.Free;
  FLibraryTargets.Free;
  FTargetByKey.Free;
  inherited;
end;

{ Why the index is a part only; ''. The version stamp is the last thing a complete run writes: without it nobody knows how far the first run came. }
function UnfinishedReason(const pStore: ISymbolStore; const pDbPath: string): string;
begin
  if IndexRunIsLive(pDbPath) then
    Exit('an index run is writing it now');
  Result:= IndexRunReason(ParseIndexRunMarks(pStore.GetMetaValue(INDEX_RUN_STATE_META_KEY)));
  if Result = '' then
    Result:= if pStore.GetMetaValue(REBUILD_IN_PROGRESS_META_KEY) = '1' then 'a --rebuild of it did not finish'
      else if pStore.GetMetaValue(INDEXER_FINGERPRINT_META_KEY) = '' then 'no index run has ever completed it' else '';
end;

procedure OpenGroupIndex(var pRow: TGroupIndexRow; const pOpen: TGroupStoreOpener);
begin
  if pRow.Member.Problem <> '' then
  begin
    pRow.State:= gisUnknownSection;
    pRow.Reason:= pRow.Member.Problem;
    Exit;
  end;
  if not FileExists(pRow.Member.DbPath) then
  begin
    pRow.State:= gisNotIndexed;
    Exit;
  end;
  try
    var Store: ISymbolStore:= if Assigned(pOpen) then pOpen(pRow.Member.DbPath) else (TSQLiteSymbolStore.Create(pRow.Member.DbPath, {AReadOnly=}True) as ISymbolStore);
    var Schema, Expected: Integer;
    Store.IsSchemaCurrent(Schema, Expected);
    if not IsSchemaReadable(Schema) then
    begin
      pRow.State:= gisOldSchema;
      pRow.Reason:= Format('index schema %d, this engine reads %d and later', [Schema, SCHEMA_READ_MIN]);
      Exit;
    end;
    pRow.IsOlder:= IsOlderIndex(StrToIntDef(Store.GetMetaValue(SCHEMA_KEY), 0), Store.GetMetaValue(INDEXER_FINGERPRINT_META_KEY));
    pRow.Unfinished:= UnfinishedReason(Store, pRow.Member.DbPath);
    { the library's files change with an installation, not with an edit }
    if not pRow.Member.IsLibrary then
      pRow.StaleFiles:= ProbeIndexFreshness(Store, 0).Changed;
    pRow.Store:= Store;
  except
    on E: Exception do
    begin
      pRow.State:= gisUnreadable;
      pRow.Reason:= E.Message;
    end;
  end;
end;

function GapOf(const pRow: TGroupIndexRow): string;
begin
  Result:= '';
  if pRow.State <> gisAnswered then
    Exit(STATE_TEXTS[pRow.State] + (if pRow.Reason = '' then '' else ' (' + pRow.Reason + ')') + ', no answer from it');
  if pRow.Unfinished <> '' then
    Result:= Format('UNFINISHED: %s, so files are missing from it', [pRow.Unfinished]);
  if pRow.StaleFiles > 0 then
    Result:= Result + (if Result = '' then '' else '; ') + Format('STALE: %d file(s) changed since it was built', [pRow.StaleFiles]);
  if pRow.IsOlder then
    Result:= Result + (if Result = '' then '' else '; ') + 'OLDER: built by an older drag-lint, links can be missing';
end;

{ What the place means; the name of it becomes the question. }
procedure TGroupAsker.ReadPlace;
begin
  var Stores: TArray<ISymbolStore>:= nil;
  for var IsLibrary in [False, True] do
    for var I:= 0 to High(FStores) do
      if (FStores[I] <> nil) and (FReport.Indexes[I].Member.IsLibrary = IsLibrary) then
        Stores:= Stores + [FStores[I]];
  var Word:= if FQuestion.Col > 0 then IdentifierAtFilePosition(FQuestion.FilePath, FQuestion.Line, FQuestion.Col) else '';
  var Subject:= CallViewSubjectAt(Stores, FQuestion.FilePath, Word, FQuestion.Line, FQuestion.Col);
  case Subject.State of
    cvsFound:
      begin
        var CallsOnly:= FQuestion.CallsOnly;
        FQuestion:= QuestionAbout(Subject);
        FQuestion.CallsOnly:= CallsOnly;
        FQuestion.ExactFile:= if FQuestion.ExactFile = '' then '' else PathKey(FQuestion.ExactFile);
      end;
    cvsAmbiguous: FReport.Notice:= Format('%d symbols are named %s and nothing at this place decides between them', [Subject.CandidateCount, Word]);
    cvsNotIndexed: FReport.Notice:= 'no index of the group holds this file';
  else
    FReport.Notice:= 'this place names nothing of the index and lies in no routine';
  end;
end;

function TGroupAsker.SymbolsNamed(pIndex: Integer): TArray<TSymbol>;
begin
  Result:= FStores[pIndex].FindSymbolsByQualifiedName(FQuestion.Name);
  if (Result <> nil) or (FQuestion.Exact.QualifiedName <> '') then
    Exit;
  var Bare:= FQuestion.Name.Substring(FQuestion.Name.LastIndexOf('.') + 1);
  for var Symbol in FStores[pIndex].FindSymbolsByNameAnyCase(Bare) do
    if SameText(Bare, FQuestion.Name) or EndsText('.' + FQuestion.Name, Symbol.QualifiedName) then
      Result:= Result + [Symbol];
end;

function TGroupAsker.IsWanted(pIndex: Integer; const pSymbol: TSymbol): Boolean;
begin
  if pSymbol.Kind not in ROUTINE_KINDS + VALUE_KINDS then
    Exit(False);
  Result:= (FQuestion.ExactFile = '') or ((PathKey(FStores[pIndex].GetFilePath(pSymbol.FileId)) = FQuestion.ExactFile) and
    (FReport.Indexes[pIndex].Member.IsLibrary or (pSymbol.Signature = FQuestion.Exact.Signature)));
end;

procedure TGroupAsker.AddTarget(pIndex: Integer; const pSymbol: TSymbol);
begin
  var Member:= FReport.Indexes[pIndex].Member;
  var FilePath:= ExpandFileName(FStores[pIndex].GetFilePath(pSymbol.FileId));
  var NameKey:= (FilePath + '|' + pSymbol.QualifiedName).ToLower;
  var Key:= if Member.IsLibrary then NameKey else NameKey + '|' + pSymbol.Signature.ToLower;
  var At:= -1;
  if Member.IsLibrary then
    { the unit is compiled into a project of the group as well: its symbols are there already, one per overload }
    for var T:= 0 to High(FReport.Targets) do
      if SameText(FReport.Targets[T].FilePath, FilePath) and SameText(FReport.Targets[T].QName, pSymbol.QualifiedName) and
        not FTargetByKey.ContainsKey(NameKey) then
      begin
        FLibraryTargets.AddOrSetValue(T, True);
        if not MatchText(Member.Name, FReport.Targets[T].DeclaredIn) then
          FReport.Targets[T].DeclaredIn:= FReport.Targets[T].DeclaredIn + [Member.Name];
        At:= T;
      end;
  if At >= 0 then
    Exit;
  if FTargetByKey.TryGetValue(Key, At) then
  begin
    if Member.IsLibrary then
      Inc(FReport.Targets[At].Overloads)
    else if not MatchText(Member.Name, FReport.Targets[At].DeclaredIn) then
      FReport.Targets[At].DeclaredIn:= FReport.Targets[At].DeclaredIn + [Member.Name];
  end
  else
  begin
    var Target:= Default(TGroupTarget);
    Target.QName:= pSymbol.QualifiedName;
    Target.Signature:= pSymbol.Signature;
    Target.Kind:= pSymbol.Kind.ToText;
    Target.FilePath:= FilePath;
    Target.Line:= pSymbol.StartLine;
    Target.DeclaredIn:= [Member.Name];
    Target.Overloads:= 1;
    At:= Length(FReport.Targets);
    FReport.Targets:= FReport.Targets + [Target];
    FTargetByKey.Add(Key, At);
    if Member.IsLibrary then
      FLibraryTargets.Add(At, True);
  end;
  if not Member.IsLibrary then
    FDeclared[pIndex]:= FDeclared[pIndex] + [TPair<Integer, TSymbol>.Create(At, pSymbol)];
end;

procedure TGroupAsker.AddDeclarations(pIsLibrary: Boolean);
begin
  for var I:= 0 to High(FStores) do
    if (FStores[I] <> nil) and (FReport.Indexes[I].Member.IsLibrary = pIsLibrary) then
      for var Symbol in SymbolsNamed(I) do
        if IsWanted(I, Symbol) then
        begin
          FReport.Indexes[I].IsDeclaring:= True;
          AddTarget(I, Symbol);
        end;
end;

function TGroupAsker.SignatureOf(pIndex: Integer; pId: Int64): string;
begin
  Result:= '';
  if pId <= 0 then
    Exit;
  var Key:= Format('%d|%d', [pIndex, pId]);
  if FSignatures.TryGetValue(Key, Result) then
    Exit;
  Result:= FStores[pIndex].GetSymbolById(pId).Signature.ToLower;
  FSignatures.Add(Key, Result);
end;

procedure TGroupAsker.AddSites(pIndex, pTarget: Integer; const pSites: TArray<TCallerSite>; pIsSureTarget: Boolean);
begin
  var Name:= FReport.Indexes[pIndex].Member.Name;
  var CountHere:= TDictionary<Integer, Integer>.Create;
  var Kept:= TList<TCallerSite>.Create;
  try
    for var Site in pSites do
    begin
      if FQuestion.CallsOnly and MatchStr(Site.How, [HOW_ADDRESS, HOW_EVENT]) then
        Continue;
      Kept.Add(Site);
      var FilePath:= ExpandFileName(Site.FilePath);
      var Key:= Format('%d|%s|%s|%s|%s|%s', [pTarget, FilePath.ToLower, Site.Caller.ToLower, SignatureOf(pIndex, Site.EnclosingId), Site.How, Site.Via.ToLower]);
      var At: Integer;
      if not FCallerByKey.TryGetValue(Key, At) then
      begin
        var Row:= Default(TGroupCaller);
        Row.Target:= pTarget;
        Row.Caller:= Site.Caller;
        Row.FilePath:= FilePath;
        Row.Line:= Site.Line;
        Row.How:= Site.How;
        Row.Sure:= Site.Sure and pIsSureTarget;
        Row.Via:= Site.Via;
        Row.DbPath:= FReport.Indexes[pIndex].Member.DbPath;
        Row.Id:= Site.EnclosingId;
        At:= FCallers.Add(Row);
        FCallerByKey.Add(Key, At);
      end;
      var Here:= 0;
      CountHere.TryGetValue(At, Here);
      CountHere.AddOrSetValue(At, Here + 1);
    end;
    for var Pair in CountHere do
    begin
      var Row:= FCallers[Pair.Key];
      if Row.Sites < Pair.Value then
        Row.Sites:= Pair.Value;
      if not MatchText(Name, Row.Indexes) then
      begin
        Row.Indexes:= Row.Indexes + [Name];
        Inc(FReport.Indexes[pIndex].Callers);
      end;
      FCallers[Pair.Key]:= Row;
    end;
    FReport.Indexes[pIndex].Sites:= FReport.Indexes[pIndex].Sites + Kept.ToArray;
  finally
    Kept.Free;
    CountHere.Free;
  end;
end;

{ The target a project's library reference means: the one the library declares, else any of the name. }
function TGroupAsker.ExternalTargetOf(const pQName: string; out pIsOnly: Boolean): Integer;
begin
  Result:= -1;
  var Matches:= 0;
  for var WantLibrary in [True, False] do
    if Result < 0 then
      for var T:= 0 to High(FReport.Targets) do
        if SameText(FReport.Targets[T].QName, pQName) and (FLibraryTargets.ContainsKey(T) or not WantLibrary) then
        begin
          Inc(Matches);
          if Result < 0 then
            Result:= T;
        end;
  pIsOnly:= Matches = 1;
end;

procedure TGroupAsker.AskProject(pIndex: Integer);
begin
  for var Declared in FDeclared[pIndex] do
    FReport.Indexes[pIndex].TargetIds:= FReport.Indexes[pIndex].TargetIds + [Declared.Value.Id];
  for var Declared in FDeclared[pIndex] do
    AddSites(pIndex, Declared.Key, CallerSitesOf(FStores[pIndex], Declared.Value), True);

  var Asked: TArray<string>:= nil;
  for var Target in FReport.Targets do
    if not MatchText(Target.QName, Asked) then
    begin
      Asked:= Asked + [Target.QName];
      var IsOnly: Boolean;
      var At:= ExternalTargetOf(Target.QName, IsOnly);
      var Sites:= ExternalCallerSitesOf(FStores[pIndex], Target.QName);  // dl:ok query-in-loop@5e74 -- one query for each full name asked about, nearly always one name
      { the index does not say whether a library property is read or written }
      if not MatchText(FReport.Targets[At].Kind, ['procedure', 'function', 'method', 'constructor', 'destructor']) then
        for var S:= 0 to High(Sites) do
          if Sites[S].How = HOW_CALL then
            Sites[S].How:= HOW_ACCESS;
      AddSites(pIndex, At, Sites, IsOnly);
    end;

  if ((FLibraryTargets.Count > 0) or (FQuestion.Exact.QualifiedName <> '') and (FQuestion.Exact.Id = 0)) and not IsBoundToLibrary(FStores[pIndex]) and
    not FReport.Indexes[pIndex].IsDeclaring then
  begin
    FReport.Indexes[pIndex].IsWithoutLibrary:= True;
    FReport.Indexes[pIndex].Unbound:= UnboundPlacesOf(FStores[pIndex], FReport.Targets[0].QName.Substring(FReport.Targets[0].QName.LastIndexOf('.') + 1));
  end
  else if FReport.Indexes[pIndex].Callers = 0 then
    for var Declared in FDeclared[pIndex] do
      if Declared.Value.Kind in ROUTINE_KINDS then
        Inc(FReport.Indexes[pIndex].Unbound, Length(FStores[pIndex].FindUnresolvedNameCallers(Declared.Value.Name, True, Declared.Value.FileId,
          FStores[pIndex].GetSymbolById(Declared.Value.ParentId).Name)));
end;

procedure TGroupAsker.SortCallers;
begin
  FCallers.Sort(TComparer<TGroupCaller>.Construct(
    function(const pLeft, pRight: TGroupCaller): Integer
    begin
      Result:= pLeft.Target - pRight.Target;
      if Result = 0 then
        Result:= CompareText(pLeft.FilePath, pRight.FilePath);
      if Result = 0 then
        Result:= pLeft.Line - pRight.Line;
      if Result = 0 then
        Result:= CompareText(pLeft.Caller + pLeft.How + pLeft.Via, pRight.Caller + pRight.How + pRight.Via);
    end));
end;

function TGroupAsker.RepairOf(const pRow: TGroupIndexRow): string;
begin
  Result:= pRow.Member.Repair;
  if not pRow.IsWithoutLibrary or (pRow.Member.ProjectFile = '') then
    Exit;
  var Platform:= PlatformOf(pRow.Store);
  var LibraryDb:= Format('<index of the %s library>', [Platform]);
  for var Row in FReport.Indexes do
    if Row.Member.IsLibrary and (Row.Store <> nil) and ((Platform = '') or MatchText(PlatformOf(Row.Store), ['', Platform])) then
      LibraryDb:= Row.Member.DbPath;
  Result:= Format('drag-lint index --project "%s" --db "%s" --library-db "%s"', [pRow.Member.ProjectFile, pRow.Member.DbPath, LibraryDb]);
end;

function TGroupAsker.Ask(const pOpen: TGroupStoreOpener): TGroupCallersReport;
begin
  for var I:= 0 to High(FStores) do
  begin
    OpenGroupIndex(FReport.Indexes[I], pOpen);
    FStores[I]:= FReport.Indexes[I].Store;
  end;
  if FQuestion.FilePath <> '' then
    ReadPlace;
  if FReport.Notice = '' then
  begin
    AddDeclarations(False);
    if FQuestion.Name.Contains('.') or (FReport.Targets = nil) then
      AddDeclarations(True);
    { a library symbol that no open index declares is still known by its full name }
    if (FReport.Targets = nil) and (FQuestion.Exact.QualifiedName <> '') and (FQuestion.Exact.Id = 0) then
    begin
      var Target:= Default(TGroupTarget);
      Target.QName:= FQuestion.Exact.QualifiedName;
      Target.Kind:= FQuestion.Exact.Kind.ToText;
      Target.Overloads:= 1;
      FReport.Targets:= [Target];
    end;
    if Length(FReport.Targets) > GROUP_TARGETS_MAX then
    begin
      FReport.Notice:= Format('%d symbols are named %s: ask with a fuller name (Unit.TType.Member)', [Length(FReport.Targets), FQuestion.Name]);
      FReport.Targets:= Copy(FReport.Targets, 0, GROUP_TARGETS_MAX);
    end
    else
      for var I:= 0 to High(FStores) do
        if (FStores[I] <> nil) and not FReport.Indexes[I].Member.IsLibrary then
          AskProject(I);
  end;
  SortCallers;
  FReport.Callers:= FCallers.ToArray;
  for var I:= 0 to High(FReport.Indexes) do
    if not FReport.Indexes[I].IsComplete then
      FReport.Indexes[I].Repair:= RepairOf(FReport.Indexes[I]);
  Result:= FReport;
end;

function BuildGroupCallers(const pGroup: TProjectGroup; const pQuestion: TGroupQuestion; const pOpen: TGroupStoreOpener): TGroupCallersReport;
begin
  var Asker:= TGroupAsker.Create(pGroup, pQuestion);
  try
    Result:= Asker.Ask(pOpen);
  finally
    Asker.Free;
  end;
end;

function TGroupIndexRow.IsComplete: Boolean;
begin
  Result:= (State = gisAnswered) and (StaleFiles = 0) and (Unfinished = '') and not IsOlder and not IsWithoutLibrary;
end;

function TGroupCallersReport.IsComplete: Boolean;
begin
  for var Row in Indexes do
    if not Row.IsComplete then
      Exit(False);
  Result:= True;
end;

function NamesJson(const pNames: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Name in pNames do
    Result.Add(Name);
end;

function CallerJson(const pCaller: TGroupCaller): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('name', pCaller.Caller);
  Result.AddPair('file', pCaller.FilePath);
  Result.AddPair('line', TJSONNumber.Create(pCaller.Line));
  Result.AddPair('sites', TJSONNumber.Create(pCaller.Sites));
  Result.AddPair('how', pCaller.How);
  Result.AddPair('sure', TJSONBool.Create(pCaller.Sure));
  Result.AddPair('via', pCaller.Via);
  Result.AddPair('indexes', NamesJson(pCaller.Indexes));
  Result.AddPair('db', pCaller.DbPath);
  Result.AddPair('id', TJSONNumber.Create(pCaller.Id));
end;

function CallersJson(const pReport: TGroupCallersReport; pTarget: Integer): TJSONObject;
begin
  Result:= TJSONObject.Create;
  var Rows:= TJSONArray.Create;
  for var Caller in pReport.Callers do
    if Caller.Target = pTarget then
      Rows.AddElement(CallerJson(Caller));
  Result.AddPair('total', TJSONNumber.Create(Rows.Count));
  Result.AddPair('rows', Rows);
end;

function IndexKind(const pMember: TGroupMember): string;
begin
  Result:= if pMember.IsLibrary then 'library' else 'project';
end;

function GroupCallersToJson(const pReport: TGroupCallersReport): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('group', pReport.Group);
  Result.AddPair('asked', pReport.Asked);
  Result.AddPair('complete', TJSONBool.Create(pReport.IsComplete));
  Result.AddPair('notice', pReport.Notice);
  var Targets:= TJSONArray.Create;
  Result.AddPair('targets', Targets);
  for var T:= 0 to High(pReport.Targets) do
  begin
    var Target:= TJSONObject.Create;
    Targets.AddElement(Target);
    Target.AddPair('name', pReport.Targets[T].QName);
    Target.AddPair('signature', pReport.Targets[T].Signature);
    Target.AddPair('kind', pReport.Targets[T].Kind);
    Target.AddPair('file', pReport.Targets[T].FilePath);
    Target.AddPair('line', TJSONNumber.Create(pReport.Targets[T].Line));
    Target.AddPair('overloads', TJSONNumber.Create(pReport.Targets[T].Overloads));
    Target.AddPair('declaredIn', NamesJson(pReport.Targets[T].DeclaredIn));
    Target.AddPair('callers', CallersJson(pReport, T));
  end;
  var Indexes:= TJSONArray.Create;
  Result.AddPair('indexes', Indexes);
  for var Row in pReport.Indexes do
  begin
    var Index:= TJSONObject.Create;
    Indexes.AddElement(Index);
    Index.AddPair('name', Row.Member.Name);
    Index.AddPair('kind', IndexKind(Row.Member));
    Index.AddPair('db', Row.Member.DbPath);
    Index.AddPair('state', STATE_NAMES[Row.State]);
    Index.AddPair('reason', Row.Reason);
    Index.AddPair('repair', Row.Repair);
    if Row.Member.Remark <> '' then
      Index.AddPair('remark', Row.Member.Remark);
    Index.AddPair('staleFiles', TJSONNumber.Create(Row.StaleFiles));
    Index.AddPair('olderIndex', TJSONBool.Create(Row.IsOlder));
    Index.AddPair('unfinished', Row.Unfinished);
    Index.AddPair('declares', TJSONBool.Create(Row.IsDeclaring));
    if Row.Member.IsLibrary then
      Continue;
    Index.AddPair('callers', TJSONNumber.Create(Row.Callers));
    Index.AddPair('unbound', TJSONNumber.Create(Row.Unbound));
    Index.AddPair('withoutLibrary', TJSONBool.Create(Row.IsWithoutLibrary));
  end;
end;

{ A property's signature is its bare type. }
function SignatureText(const pSignature: string): string;
begin
  Result:= if (pSignature = '') or CharInSet(pSignature[1], ['(', ':', '[']) then pSignature else ': ' + pSignature;
end;

function CallerLine(const pCaller: TGroupCaller): string;
begin
  Result:= Format('    %s  (%s:%d)  [%s%s]', [pCaller.Caller, pCaller.FilePath, pCaller.Line, if pCaller.How = HOW_CALL then '' else pCaller.How + ', ',
    if pCaller.Sure then 'certain' else 'ambiguous']);
  if pCaller.Sites > 1 then
    Result:= Result + Format('  %d places', [pCaller.Sites]);
  if pCaller.Via <> '' then
    Result:= Result + '  via ' + pCaller.Via;
  Result:= Result + '  in ' + string.Join(', ', pCaller.Indexes);
end;

function IndexLine(const pRow: TGroupIndexRow): string;
begin
  Result:= Format('  %s [%s]: %s', [pRow.Member.Name, IndexKind(pRow.Member), if pRow.Member.Remark = '' then '' else pRow.Member.Remark + '; ']);
  var Gap:= GapOf(pRow);
  if pRow.State <> gisAnswered then
    Exit(Result + Gap);
  if pRow.Member.IsLibrary then
    Result:= Result + (if pRow.IsDeclaring then 'declares it' else 'does not declare it')
  else
    Result:= Result + Format('%d caller(s)%s', [pRow.Callers, if pRow.IsDeclaring then ', holds the unit' else '']);
  if pRow.IsWithoutLibrary then
    Result:= Result + Format('; BUILT WITHOUT THE LIBRARY: it cannot say who calls a library, %d place(s) use that name', [pRow.Unbound])
  else if pRow.Unbound > 0 then
    Result:= Result + Format('; %d call(s) of that name are tied to no symbol', [pRow.Unbound]);
  if Gap <> '' then
    Result:= Result + '; ' + Gap;
end;

function GroupTargetsToText(const pReport: TGroupCallersReport; pWithCallers: Boolean): string;
begin
  var Text:= TStringBuilder.Create;
  try
    Text.AppendLine(Format('%s  (group %s)', [pReport.Asked, pReport.Group]));
    if pReport.Notice <> '' then
      Text.AppendLine('  ' + pReport.Notice)
    else if pReport.Targets = nil then
      Text.AppendLine('  no routine, property, field, variable or constant of this name in the group');
    for var T:= 0 to High(pReport.Targets) do
    begin
      var Target:= pReport.Targets[T];
      Text.AppendLine(Format('  %s%s  (%s:%d)  declared in %s%s', [Target.QName, SignatureText(Target.Signature), Target.FilePath, Target.Line,
        string.Join(', ', Target.DeclaredIn), if Target.Overloads > 1 then Format('; %d overloads, a call does not say which', [Target.Overloads]) else '']));
      for var Caller in pReport.Callers do
        if pWithCallers and (Caller.Target = T) then
          Text.AppendLine(CallerLine(Caller));
    end;
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function GroupIndexesToText(const pReport: TGroupCallersReport): string;
begin
  var Text:= TStringBuilder.Create;
  try
    Text.AppendLine('Indexes:');
    var Answered:= 0;
    for var Row in pReport.Indexes do
    begin
      if Row.State = gisAnswered then
        Inc(Answered);
      Text.AppendLine(IndexLine(Row));
      if Row.Repair <> '' then
        Text.AppendLine('    repair: ' + Row.Repair);
    end;
    Text.AppendLine(Format('%d of %d index(es) answered.%s', [Answered, Length(pReport.Indexes),
      if pReport.IsComplete then '' else ' INCOMPLETE: repair the indexes marked above and ask again.']));
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function GroupCallersToText(const pReport: TGroupCallersReport): string;
begin
  Result:= GroupTargetsToText(pReport, True) + Format('%d caller(s)', [Length(pReport.Callers)]) + sLineBreak + GroupIndexesToText(pReport);
end;

function GroupCallersToView(const pReport: TGroupCallersReport): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('group', pReport.Group);
  Result.AddPair('total', TJSONNumber.Create(Length(pReport.Callers)));
  var Unbound:= 0;
  var Notes:= TJSONArray.Create;
  for var Row in pReport.Indexes do
  begin
    if not Row.IsWithoutLibrary then
      Inc(Unbound, Row.Unbound);
    if not Row.IsComplete then
      Notes.Add(IndexLine(Row).Trim);
  end;
  Result.AddPair('unbound', TJSONNumber.Create(Unbound));
  Result.AddPair('notes', Notes);
  var Rows:= TJSONArray.Create;
  Result.AddPair('rows', Rows);
  for var Caller in Copy(pReport.Callers, 0, CALL_VIEW_ROWS_MAX) do
    Rows.AddElement(CallerJson(Caller));
end;

end.
