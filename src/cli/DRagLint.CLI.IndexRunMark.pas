unit DRagLint.CLI.IndexRunMark;

/// <summary>Writes the "started, not finished" mark of an index run (DRagLint.Core.IndexRunState) into its database.</summary>
/// <remarks>The counters are written inside the walk's file batch, so a kill rolls them back together with the files of that
/// batch: what a reader sees is what is stored. Order: BeginIndexRunMark after every refusal and before the walk; ExpectIndexRunFiles /
/// ExpectIndexRunFolder while it walks; TickIndexRunMark from the storage layer's between-files gate;
/// IndexRunFilesDone before the link stages; FinishIndexRunMark after the fingerprint is stamped. One run at a
/// time per process (`index --all` builds its sections one after the other). The store and the indexer are
/// referenced without a count, so a run that raised keeps no database open. Not thread-safe: the walk's
/// writer thread only.</remarks>

interface

uses
  DRagLint.Core.Interfaces
  , DRagLint.Index.Plan
  , DRagLint.CLI.Common;

type
  /// <summary>What a run covers, which decides the marks it removes when it completes.</summary>
  TIndexRunCover = (
    /// <summary>The whole database: a project, a manifest section, a library scan, any --rebuild.</summary>
    ircDatabase,
    /// <summary>One folder: its own mark and those of targets inside it.</summary>
    ircFolder,
    /// <summary>One file: its own mark.</summary>
    ircFile,
    /// <summary>No file (--resolve-only): it completes the links only.</summary>
    ircLinks);

/// <summary>Marks the database as "an index run started and has not finished".</summary>
/// <param name="AStore">The writer store of the run.</param>
/// <param name="AIndexer">The run's indexer (its up-to-date count is read).</param>
/// <param name="ATarget">What is indexed: project file, folder, file or section roots.</param>
/// <param name="ACommand">The command line that finishes the run, shown by readers.</param>
/// <param name="ACover">What the run covers.</param>
procedure BeginIndexRunMark(const AStore: ISymbolStore; const AIndexer: IIndexer; const ATarget, ACommand: string; ACover: TIndexRunCover);

/// <summary>Marks the database of an `index <target>` / `index --project` run (BeginIndexRunMark with the target, the cover
/// and the finishing command taken from the command line).</summary>
/// <param name="AStore">The writer store of the run.</param>
/// <param name="AIndexer">The run's indexer.</param>
/// <param name="AArgs">The parsed command line.</param>
/// <param name="ADbPath">The database the run writes.</param>
procedure BeginTargetRunMark(const AStore: ISymbolStore; const AIndexer: IIndexer; const AArgs: TArgs; const ADbPath: string);

/// <summary>Marks the database of one `index --all` section.</summary>
/// <param name="AStore">The writer store of the section.</param>
/// <param name="AIndexer">The section's indexer.</param>
/// <param name="AItem">The section.</param>
/// <param name="AResolveOnly">True for --resolve-only, which walks no file.</param>
procedure BeginSectionRunMark(const AStore: ISymbolStore; const AIndexer: IIndexer; const AItem: TPlanSection; AResolveOnly: Boolean);

/// <summary>Announces files the walk is about to process one by one (a project's members).</summary>
/// <param name="ACount">How many.</param>
procedure ExpectIndexRunFiles(ACount: Integer);

/// <summary>Announces a folder walk; its size is taken from the engine heartbeat once the walk has counted it.</summary>
/// <param name="AIsLast">False when more folders follow, so the total stays a lower bound.</param>
procedure ExpectIndexRunFolder(AIsLast: Boolean);

/// <summary>One more file is about to be written: refreshes the counters in the database, at most once a second.</summary>
/// <param name="AStore">The store that opens the file; another store than the run's is ignored.</param>
procedure TickIndexRunMark(AStore: TObject);

/// <summary>Writes the exact counters now: the run is being stopped.</summary>
/// <param name="AStore">As for TickIndexRunMark.</param>
procedure FlushIndexRunMark(AStore: TObject);

/// <summary>The walk is complete; what is left is linking the files.</summary>
/// <param name="AStore">The writer store.</param>
procedure IndexRunFilesDone(const AStore: ISymbolStore);

/// <summary>The run is complete: removes its mark, every mark it covers, and every mark that only waited for the links.</summary>
/// <param name="AStore">The writer store.</param>
/// <remarks>A mark of another target stays: a run over folder B does not complete an interrupted run over folder A.</remarks>
procedure FinishIndexRunMark(const AStore: ISymbolStore);

/// <summary>Forgets the run without touching its database (the end of the verb, however it ended).</summary>
procedure ForgetIndexRunMark;

implementation

uses
  Winapi.Windows
  , System.SysUtils
  , System.Math
  , System.IOUtils
  , DRagLint.Core.ControlChannel { BeatSnapshot: the folder walk's file count }
  , DRagLint.Core.FileTime       { NowUnixUtc }
  , DRagLint.Core.IndexRunState
  ;

const
  TICK_WRITE_MS = 1000; { one schema_meta write a second: exact enough, and free beside a parse }

type
  TActiveRun = record
    StoreObj   : TObject; { identity only }
    Indexer    : Pointer; { an IIndexer without a reference count }
    Cover      : TIndexRunCover;
    Mark       : TIndexRunMark;
    SkippedBase: Integer; { the indexer counts over its whole life; --watch keeps one }
    Opened     : Integer; { files the gate let through, the one being opened now included }
    FolderBase : Integer; { files done when the current folder walk began; -1 = no folder walk }
    FolderSeq  : Int64;   { heartbeat number then: an older total belongs to something else }
    LastWrite  : UInt64;
  end;

var
  GRun: TActiveRun; // dl:ok mutable-global-variable -- one index run per process, like Storage.GFileTxGate that calls this

function SkippedSoFar: Integer;
begin
  Result:= if GRun.Indexer = nil then 0 else IIndexer(GRun.Indexer).SkippedUpToDate - GRun.SkippedBase;
end;

{ Writes the active run's mark over its previous one; the marks of other targets stay. }
procedure WriteMark(const AStore: ISymbolStore);
begin
  var Marks: TArray<TIndexRunMark>:= nil;
  for var M: TIndexRunMark in ParseIndexRunMarks(AStore.GetMetaValue(INDEX_RUN_STATE_META_KEY)) do
    if M.Target <> GRun.Mark.Target then Marks:= Marks + [M];
  AStore.SetMetaValue(INDEX_RUN_STATE_META_KEY, IndexRunMarksToText(Marks + [GRun.Mark]));
  GRun.LastWrite:= GetTickCount64;
end;

procedure BeginIndexRunMark(const AStore: ISymbolStore; const AIndexer: IIndexer; const ATarget, ACommand: string; ACover: TIndexRunCover);
begin
  GRun:= Default(TActiveRun);
  GRun.StoreObj        := AStore as TObject;
  GRun.Indexer         := Pointer(AIndexer);
  GRun.Cover           := ACover;
  GRun.SkippedBase     := AIndexer.SkippedUpToDate;
  GRun.FolderBase      := -1;
  { a --resolve-only of a project must not replace the mark of the project's interrupted walk }
  GRun.Mark.Target     := (if ACover = ircLinks then 'links|' else '') + LowerCase(ATarget);
  GRun.Mark.Command    := ACommand;
  GRun.Mark.StartedUnix:= NowUnixUtc;
  GRun.Mark.Phase      := if ACover = ircLinks then irpLinks else irpFiles;
  WriteMark(AStore);
end;

procedure BeginTargetRunMark(const AStore: ISymbolStore; const AIndexer: IIndexer; const AArgs: TArgs; const ADbPath: string);
begin
  var Project: string:= if AArgs.ProjectPath <> '' then AArgs.ProjectPath
    else if SameText(ExtractFileExt(AArgs.Path), '.dproj') or SameText(ExtractFileExt(AArgs.Path), '.dpr') or
      SameText(ExtractFileExt(AArgs.Path), '.dpk') then AArgs.Path else '';
  var Target: string:= if AArgs.ScanLibraries then '--scan-libraries' else ExcludeTrailingPathDelimiter(ExpandFileName(if Project <> '' then Project else AArgs.Path));
  var Cover: TIndexRunCover:= if AArgs.ResolveOnly then ircLinks
    else if (Project <> '') or AArgs.ScanLibraries or AArgs.Rebuild then ircDatabase
    else if TFile.Exists(Target) then ircFile else ircFolder;
  var Cmd: string:= 'drag-lint index ' + (if Project <> '' then '--project ' else '') +
    (if AArgs.ScanLibraries then Target else '"' + Target + '"') + ' --db "' + ADbPath + '"';
  if AArgs.CheckPlatform <> '' then Cmd:= Cmd + ' --platform ' + AArgs.CheckPlatform;
  if AArgs.ResolveOnly then Cmd:= Cmd + ' --resolve-only';
  BeginIndexRunMark(AStore, AIndexer, Target, Cmd, Cover);
end;

procedure BeginSectionRunMark(const AStore: ISymbolStore; const AIndexer: IIndexer; const AItem: TPlanSection; AResolveOnly: Boolean);
begin
  var Cmd: string:= 'drag-lint index --all --only "' + AItem.Name + '"';
  if AItem.Platform <> '' then Cmd:= Cmd + ' --platform ' + AItem.Platform;
  if AResolveOnly then Cmd:= Cmd + ' --resolve-only';
  BeginIndexRunMark(AStore, AIndexer, string.Join('|', AItem.Roots), Cmd, if AResolveOnly then ircLinks else ircDatabase);
end;

procedure ExpectIndexRunFolder(AIsLast: Boolean);
begin
  GRun.FolderBase:= SkippedSoFar + GRun.Opened;
  GRun.FolderSeq := BeatSnapshot.Seq;
  GRun.Mark.TotalIsMin:= not AIsLast;
end;

{ Takes one count of the run into the mark. True when the total has just become known. }
function Count: Boolean;
begin
  GRun.Mark.FilesDone:= SkippedSoFar + Max(GRun.Opened - 1, 0);
  var Before: Integer:= GRun.Mark.FilesTotal;
  if GRun.FolderBase >= 0 then
  begin
    var Beat: TEngineBeat:= BeatSnapshot;
    if (Beat.Seq > GRun.FolderSeq) and (Beat.Total > 0) then GRun.Mark.FilesTotal:= GRun.FolderBase + Integer(Beat.Total);
  end;
  Result:= (Before = 0) and (GRun.Mark.FilesTotal > 0);
end;

function IsActive(AStore: TObject): Boolean;
begin
  Result:= (GRun.StoreObj <> nil) and (GRun.StoreObj = AStore) and (GRun.Mark.Phase = irpFiles);
end;

procedure WriteMarkOf(AStore: TObject);
var
  Store: ISymbolStore;
begin
  if Supports(AStore, ISymbolStore, Store) then WriteMark(Store);
end;

procedure ExpectIndexRunFiles(ACount: Integer);
begin
  if GRun.StoreObj = nil then Exit;
  Inc(GRun.Mark.FilesTotal, ACount);
  WriteMarkOf(GRun.StoreObj); { before the walk's first batch opens, where the caller can: a kill then still leaves the total }
end;

procedure TickIndexRunMark(AStore: TObject);
begin
  if not IsActive(AStore) then Exit;
  Inc(GRun.Opened);
  if Count or (GetTickCount64 - GRun.LastWrite >= TICK_WRITE_MS) then WriteMarkOf(AStore);
end;

procedure FlushIndexRunMark(AStore: TObject);
begin
  if not IsActive(AStore) then Exit;
  Count;
  WriteMarkOf(AStore);
end;

procedure IndexRunFilesDone(const AStore: ISymbolStore);
begin
  if not IsActive(AStore as TObject) then Exit;
  GRun.Mark.FilesDone := SkippedSoFar + GRun.Opened;
  GRun.Mark.FilesTotal:= GRun.Mark.FilesDone;
  GRun.Mark.TotalIsMin:= False;
  GRun.Mark.Phase     := irpLinks;
  WriteMark(AStore);
end;

{ Does the completed run also complete AMark? }
function Covers(const AMark: TIndexRunMark): Boolean;
begin
  Result:= (GRun.Cover = ircDatabase) or (AMark.Phase = irpLinks) or (AMark.Target = GRun.Mark.Target)
    or ((GRun.Cover = ircFolder) and AMark.Target.StartsWith(IncludeTrailingPathDelimiter(GRun.Mark.Target)));
end;

procedure FinishIndexRunMark(const AStore: ISymbolStore);
begin
  if GRun.StoreObj <> (AStore as TObject) then Exit;
  var Kept: TArray<TIndexRunMark>:= nil;
  for var M: TIndexRunMark in ParseIndexRunMarks(AStore.GetMetaValue(INDEX_RUN_STATE_META_KEY)) do
    if not Covers(M) then Kept:= Kept + [M];
  AStore.SetMetaValue(INDEX_RUN_STATE_META_KEY, IndexRunMarksToText(Kept));
  ForgetIndexRunMark;
end;

procedure ForgetIndexRunMark;
begin
  GRun:= Default(TActiveRun);
end;

end.
