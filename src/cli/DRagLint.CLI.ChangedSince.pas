unit DRagLint.CLI.ChangedSince;

{ drag-lint 1.56 -- lane VCS-1: `lint-all --changed-since <rev>` (gap-plan S4 + G-50): only the findings on
  lines changed since the revision, in an hg or a git working copy (DRagLint.Query.Vcs).
  DRagLint.CLI.DoLintAll makes exactly two calls, both written by W2FRAME:
    1. CheckChangedSince, before the scan: an unknown revision or a folder under no version control is
       refused there, so nobody waits for a whole lint-all to learn the flag was wrong;
    2. KeepFindingsChangedSince, after the --project scope filter and before the report is written.
  The working copy is the one that holds the --project file's folder; without --project, the one that holds
  the current directory (as git and hg themselves read it). It is never taken from the --db path: an index
  may live anywhere. Lane VCS-1 owns this unit.
  A repository INSIDE that working copy (an hg or git repository in a subfolder, a submodule) is not tracked by the
  outer tool, which therefore answers nothing about its files: each one is compared with its own working-copy parent
  (1.69, G-50 tail; before, every finding in it was dropped as unchanged). }

interface

uses
  DRagLint.Core.Model;

type
  /// <summary>One `lint-all --changed-since` request, as DRagLint.CLI.DoLintAll knows it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.ChangedSince.pas) ?, [drag-lint]DRagLint.CLI.ChangedSince.CheckChangedSince (DRagLint.CLI.ChangedSince.pas) ?, [drag-lint]DRagLint.CLI.ChangedSince.KeepFindingsChangedSince (DRagLint.CLI.ChangedSince.pas) ?, [drag-lint]DRagLint.CLI.ChangedSince.StartFolder (DRagLint.CLI.ChangedSince.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.ChangedSince, [drag-lint]DRagLint.CLI.LintRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TChangedSinceRequest = record
    /// <summary>The --changed-since value; not empty.</summary>
    Revision: string;
    /// <summary>The --project file, '' when the run has none.</summary>
    ProjectPath: string;
    /// <summary>The project index. In CheckChangedSince: the --db value or the --project default, '' when
    /// neither resolved yet. In KeepFindingsChangedSince: the index the run linted; not empty. The working copy is
    /// found from the project folder, else from the index's sources (see StartFolder).</summary>
    DbPath: string;
  end;

/// <summary>Decides, before the scan, whether the run can be narrowed to the revision.</summary>
/// <param name="pRequest">The request; Revision is not empty.</param>
/// <param name="pRefusal">Why not, as one line without the 'ERROR: ' prefix; '' when the result is True.</param>
/// <returns>True = a git or hg working copy was found and its tool knows the revision as one changeset;
/// False = the caller prints pRefusal and exits 2 (no working copy, both a .git and a .hg in one folder, the
/// tool does not start, unknown revision, a revset naming several changesets).</returns>
/// <remarks>
/// Read-only; prints nothing. Runs `git rev-parse` or `hg log` once.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: DRagLint.CLI.ChangedSince.StartFolder, DRagLint.Query.Vcs.FindWorkingCopy, DRagLint.Query.Vcs.ResolveRevision, System.SysUtils.Format/2</para>
/// <para>Returns: True; FindWorkingCopy(Start, WorkingCopy, Why)</para>
/// <para>Mutates: pRefusal (out)</para>
/// <seealso cref="DRagLint.CLI.ChangedSince.StartFolder"/>
/// <seealso cref="DRagLint.Query.Vcs.FindWorkingCopy"/>
/// <seealso cref="DRagLint.Query.Vcs.ResolveRevision"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CheckChangedSince(const pRequest: TChangedSinceRequest; out pRefusal: string): Boolean;

/// <summary>Keeps the findings that sit on lines changed since the revision.</summary>
/// <param name="pRequest">The request CheckChangedSince accepted, with DbPath set to the linted index.</param>
/// <param name="pFindings">Every finding of the run; replaced by the kept ones when the result is True, left
/// untouched when it is False. A finding is kept when its span StartLine..EndLine (StartLine alone when
/// EndLine is smaller) overlaps a changed run of its file, or its file is not in the revision at all (added,
/// renamed, not tracked yet). A file of a repository nested in the working copy is judged by that repository: its
/// changes since its own working-copy parent (git HEAD, hg '.'), because the revision names a changeset of the outer
/// one only; when that comparison fails every finding of the nested repository is kept. Dropped: findings on
/// unchanged lines, in files outside the working copy, and findings that name no file.</param>
/// <param name="pMessage">True: the note line for the report, with the kept and the dropped counts, and one clause
/// per nested repository (what it was compared with or why it could not be, findings kept). False:
/// the refusal, as one line without the 'ERROR: ' prefix.</param>
/// <returns>True = pFindings was narrowed; False = the caller prints pMessage and exits 2 (every reason of
/// CheckChangedSince, and a diff the tool could not produce or this engine could not read).</returns>
/// <remarks>
/// Read-only on the working copy; prints nothing. The diff is the working copy on disk against the
/// revision, so the lines match what lint-all just scanned.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: Copy, DRagLint.CLI.ChangedSince.StartFolder, DRagLint.CLI.ChangedSince.TNestedRepo.Keeps, DRagLint.CLI.ChangedSince.TNestedRepos.Create, DRagLint.CLI.ChangedSince.TNestedRepos.Note, DRagLint.CLI.ChangedSince.TNestedRepos.RepoOf, DRagLint.Query.Vcs.ChangedLinesSince, DRagLint.Query.Vcs.FindWorkingCopy, DRagLint.Query.Vcs.IVcsChangedLines.Files, DRagLint.Query.Vcs.IVcsChangedLines.InWorkingCopy, DRagLint.Query.Vcs.IVcsChangedLines.IsChanged, DRagLint.Query.Vcs.IVcsChangedLines.RevisionId, DRagLint.Query.Vcs.VcsKindName, System.SysUtils.Format/2</para>
/// <para>Returns: FindWorkingCopy(StartFolder(pRequest), WorkingCopy, Why)</para>
/// <para>Mutates: pMessage (out), pFindings (var)</para>
/// <seealso cref="DRagLint.CLI.ChangedSince.StartFolder"/>
/// <seealso cref="DRagLint.CLI.ChangedSince.TNestedRepo.Keeps"/>
/// <seealso cref="DRagLint.CLI.ChangedSince.TNestedRepos.Create"/>
/// <seealso cref="DRagLint.CLI.ChangedSince.TNestedRepos.Note"/>
/// <seealso cref="DRagLint.CLI.ChangedSince.TNestedRepos.RepoOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function KeepFindingsChangedSince(const pRequest: TChangedSinceRequest; var pFindings: TArray<TLintFinding>;
  out pMessage: string): Boolean;

implementation

uses
  System.SysUtils, System.Generics.Collections, DRagLint.Query.Vcs, DRagLint.Core.Interfaces, DRagLint.Storage.SQLite;

const
  REFUSED = 'lint-all: --changed-since %s: %s. Nothing was answered.';
  KEPT_NOTE = 'lint-all: --changed-since %s (%s %s, working copy %s) -- %d of %d finding(s) are on lines changed ' +
    'since it, in %d changed file(s); dropped: %d on unchanged lines, %d outside the working copy, %d without a file';
  NESTED_NOTE = '; nested %s repository %s: compared with its own working-copy parent %s, %d of %d finding(s) kept';
  NESTED_FAILED_NOTE = '; nested repository %s could not be compared (%s), all %d finding(s) kept';
  GIT_PARENT = 'HEAD';
  HG_PARENT = '.';
  SHORT_ID = 12;

type
  /// <summary>One repository found inside the working copy, with its own changed lines.</summary>
  TNestedRepo = class
  strict private
    FRoot   : string;
    FWhy    : string;
    FKind   : TVcsKind;
    FChanged: IVcsChangedLines;
    FSeen   : Integer;
    FKept   : Integer;
  public
    constructor Create(const pCopy: TVcsWorkingCopy);
    constructor CreateUnreadable(const pFolder, pWhy: string);
    /// <summary>Counts one finding of this repository and decides it.</summary>
    /// <returns>True = keep: on a changed line, or the repository could not be compared.</returns>
    function Keeps(const pFinding: TLintFinding): Boolean;
    /// <summary>The note clause of this repository.</summary>
    function Note: string;
    /// <summary>Its root folder; for an unreadable one the folder of the first finding met.</summary>
    property Root: string read FRoot;
    /// <summary>Why it could not be compared; '' when it was.</summary>
    property Why: string read FWhy;
  end;

  /// <summary>Maps a finding's file to the nested repository that holds it. Owns the repositories.</summary>
  TNestedRepos = class
  strict private
    FOuter   : IVcsChangedLines;
    FRepos   : TObjectList<TNestedRepo>;
    FByFolder: TDictionary<string, TNestedRepo>;
    function Find(const pFolder: string): TNestedRepo;
  public
    constructor Create(const pOuter: IVcsChangedLines);
    destructor Destroy; override;
    /// <summary>The nested repository of a file inside the working copy; nil when the file is the outer one's.</summary>
    function RepoOf(const pFile: string): TNestedRepo;
    /// <summary>One clause per nested repository; '' when there is none.</summary>
    function Note: string;
  end;

{ TNestedRepo }

constructor TNestedRepo.Create(const pCopy: TVcsWorkingCopy);
begin
  inherited Create;
  FRoot:= pCopy.Root;
  FKind:= pCopy.Kind;
  if not ChangedLinesSince(pCopy, (if pCopy.Kind = vkGit then GIT_PARENT else HG_PARENT), FChanged, FWhy) then FChanged:= nil;
end;

constructor TNestedRepo.CreateUnreadable(const pFolder, pWhy: string);
begin
  inherited Create;
  FRoot:= pFolder;
  FWhy:= pWhy;
end;

function TNestedRepo.Keeps(const pFinding: TLintFinding): Boolean;
begin
  Inc(FSeen);
  Result:= (FChanged = nil) or FChanged.IsChanged(pFinding.FilePath, pFinding.StartLine, pFinding.EndLine);
  if Result then Inc(FKept);
end;

function TNestedRepo.Note: string;
begin
  Result:= if FChanged = nil then Format(NESTED_FAILED_NOTE, [FRoot, FWhy, FSeen])
    else Format(NESTED_NOTE, [VcsKindName(FKind), FRoot, Copy(FChanged.RevisionId(), 1, SHORT_ID), FKept, FSeen]);
end;

{ TNestedRepos }

constructor TNestedRepos.Create(const pOuter: IVcsChangedLines);
begin
  inherited Create;
  FOuter:= pOuter;
  FRepos:= TObjectList<TNestedRepo>.Create;
  FByFolder:= TDictionary<string, TNestedRepo>.Create;
end;

destructor TNestedRepos.Destroy;
begin
  FByFolder.Free;
  FRepos.Free;
  inherited;
end;

function TNestedRepos.Find(const pFolder: string): TNestedRepo;
begin
  Result:= nil;
  if not DirectoryExists(pFolder) then Exit; { a stale index row: the outer diff answers }
  var Found: TVcsWorkingCopy;
  var Refusal: string;
  var Readable: Boolean:= FindWorkingCopy(pFolder, Found, Refusal);
  { the outer root itself is not INSIDE the outer working copy, a nested root is }
  if Readable and not FOuter.InWorkingCopy(Found.Root) then Exit;
  for var Known: TNestedRepo in FRepos do
    if (if Readable then SameText(Known.Root, Found.Root) else Known.Why = Refusal) then Exit(Known);
  Result:= if Readable then TNestedRepo.Create(Found) else TNestedRepo.CreateUnreadable(pFolder, Refusal);
  FRepos.Add(Result);
end;

function TNestedRepos.RepoOf(const pFile: string): TNestedRepo;
begin
  var Folder: string:= ExtractFileDir(ExpandFileName(pFile));
  var Key: string:= LowerCase(Folder);
  if FByFolder.TryGetValue(Key, Result) then Exit;
  Result:= Find(Folder);
  FByFolder.Add(Key, Result);
end;

function TNestedRepos.Note: string;
begin
  var Clauses: TArray<string>;
  SetLength(Clauses, FRepos.Count);
  for var I: Integer:= 0 to FRepos.Count - 1 do Clauses[I]:= FRepos[I].Note;
  Result:= string.Join('', Clauses);
end;

/// <summary>The deepest folder that holds every indexed file; '' for an index without files or with files on two drives.</summary>
function CommonSourceFolder(const pDbPath: string): string;
begin
  var Common: string:= '';
  var Store: ISymbolStore:= TSQLiteSymbolStore.CreateReadable(pDbPath);
  for var Stamp in Store.GetAllFileStamps do
  begin
    var Folder: string:= IncludeTrailingPathDelimiter(ExtractFileDir(ExpandFileName(Stamp.Path)));
    if Common = '' then Common:= Folder;
    while (Common <> '') and not SameText(Copy(Folder, 1, Length(Common)), Common) do
    begin
      var Parent: string:= ExtractFilePath(ExcludeTrailingPathDelimiter(Common));
      Common:= if Length(Parent) < Length(Common) then Parent else '';
    end;
    if Common = '' then Break;
  end;
  Result:= ExcludeTrailingPathDelimiter(Common);
end;

/// <summary>The folder of the index's sources: the folder that holds its _D-RAG when that is under version control, else the
/// common folder of the indexed files.</summary>
function IndexRoot(const pDbPath: string): string;
begin
  var DbFolder: string:= ExtractFileDir(ExpandFileName(pDbPath));
  if SameText(ExtractFileName(DbFolder), DRAG_HOME_DIR) then
  begin
    Result:= ExtractFileDir(DbFolder);
    var Found: TVcsWorkingCopy;
    var Why: string;
    if FindWorkingCopy(Result, Found, Why) then Exit;
  end;
  Result:= CommonSourceFolder(pDbPath);
  if Result = '' then Result:= DbFolder;
end;

/// <summary>The folder the working copy is looked up from: the project folder; without --project the current folder when it
/// lies in the index's sources (a nested repository then judges by itself), else the root of those sources. A current
/// folder elsewhere never decides. '' when neither a project nor an index is known yet.</summary>
function StartFolder(const pRequest: TChangedSinceRequest): string;
begin
  if pRequest.ProjectPath <> '' then Exit(ExtractFileDir(ExpandFileName(pRequest.ProjectPath)));
  if (pRequest.DbPath = '') or not FileExists(pRequest.DbPath) then Exit('');
  Result:= IndexRoot(pRequest.DbPath);
  var Here: string:= IncludeTrailingPathDelimiter(GetCurrentDir);
  if SameText(Copy(Here, 1, Length(IncludeTrailingPathDelimiter(Result))), IncludeTrailingPathDelimiter(Result)) then
    Result:= GetCurrentDir;
end;

function CheckChangedSince(const pRequest: TChangedSinceRequest; out pRefusal: string): Boolean;
begin
  var WorkingCopy: TVcsWorkingCopy;
  var Why, RevisionId: string;
  var Start: string:= StartFolder(pRequest);
  if Start = '' then
  begin
    pRefusal:= '';
    Exit(True); { no index named yet: KeepFindingsChangedSince decides with the index the run linted }
  end;
  Result:= FindWorkingCopy(Start, WorkingCopy, Why)
    and ResolveRevision(WorkingCopy, pRequest.Revision, RevisionId, Why);
  pRefusal:= if Result then '' else Format(REFUSED, [pRequest.Revision, Why]);
end;

function KeepFindingsChangedSince(const pRequest: TChangedSinceRequest; var pFindings: TArray<TLintFinding>;
  out pMessage: string): Boolean;
begin
  var WorkingCopy: TVcsWorkingCopy;
  var Why: string;
  var Changed: IVcsChangedLines;
  Result:= FindWorkingCopy(StartFolder(pRequest), WorkingCopy, Why)
    and ChangedLinesSince(WorkingCopy, pRequest.Revision, Changed, Why);
  if not Result then
  begin
    pMessage:= Format(REFUSED, [pRequest.Revision, Why]);
    Exit;
  end;
  var Kept: TArray<TLintFinding>;
  SetLength(Kept, Length(pFindings));
  var KeptCount: Integer:= 0;
  var Unchanged: Integer:= 0;
  var Outside: Integer:= 0;
  var NoFile: Integer:= 0;
  var Nested: TNestedRepos:= TNestedRepos.Create(Changed);
  try
    for var Finding: TLintFinding in pFindings do
    begin
      var Keep: Boolean:= False;
      if Finding.FilePath = '' then Inc(NoFile)
      else if not Changed.InWorkingCopy(Finding.FilePath) then Inc(Outside)
      else
      begin
        var Repo: TNestedRepo:= Nested.RepoOf(Finding.FilePath);
        Keep:= if Repo <> nil then Repo.Keeps(Finding)
          else Changed.IsChanged(Finding.FilePath, Finding.StartLine, Finding.EndLine);
        if not Keep then Inc(Unchanged);
      end;
      if not Keep then Continue;
      Kept[KeptCount]:= Finding;
      Inc(KeptCount);
    end;
    SetLength(Kept, KeptCount);
    var ShortId: string:= Copy(Changed.RevisionId(), 1, SHORT_ID);
    var FileCount: Integer:= Length(Changed.Files());
    pMessage:= Format(KEPT_NOTE, [pRequest.Revision, VcsKindName(WorkingCopy.Kind), ShortId, WorkingCopy.Root, KeptCount,
      Length(pFindings), FileCount, Unchanged, Outside, NoFile]) + Nested.Note;
  finally
    Nested.Free;
  end;
  pFindings:= Kept;
end;

end.
