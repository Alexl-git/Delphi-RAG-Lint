unit DRagLint.Report.ChangeHistory;

{ drag-lint 2.8 -- lane RISK28: how often and how recently each file changed, from the history of git and hg working copies.
  Counting is the one of `ask change-coupling`: no merge commits, no commit over MECHANICAL_FILES files, no guess of renames (a
  renamed file starts again). The age of a commit is measured from the NEWEST commit read, never from today: the same
  repository gives the same numbers tomorrow. Holds ids and days only: no author, no commit message. }

interface

uses
  System.Generics.Collections, DRagLint.Query.Vcs;

type
  /// <summary>One commit that added or modified a file.</summary>
  TFileCommit = record
    /// <summary>The full id, as git show / hg log -r take it.</summary>
    Id: string;
    /// <summary>Commit time, seconds since 1970, UTC.</summary>
    TimeUnix: Int64;
    /// <summary>1 for the newest commit of the history, half of it for each half-life of age.</summary>
    Weight: Double;
    /// <summary>The day as YYYY-MM-DD, UTC.</summary>
    function Day: string;
  end;

  /// <summary>The commits per file of a set of files, over every working copy the files lie in.</summary>
  /// <remarks>Reads the tools' logs in Load; read-only. Not thread-safe.</remarks>
  TChangeHistory = class  // dl:ok high-response@155b -- REVIEWED 2026-12-25 INT28: one reader of one question; the calls are its queries
  strict private
    FHalfLifeDays: Double;
    FByFile: TObjectDictionary<string, TList<TFileCommit>>;
    FById: TDictionary<string, TFileCommit>;
    FKnown: TDictionary<string, Boolean>;
    FCopies: TDictionary<string, TVcsWorkingCopy>;
    FProblems: TArray<string>;
    FTools: string;
    FCommits: Integer;
    FLeftOut: Integer;
    FOldest: Int64;
    FNewest: Int64;
    class function KeyOf(const pPath: string): string; static;
    procedure AddProblem(const pText: string);
    function CopyOf(const pFile: string; out pRefusal: string): TVcsWorkingCopy;
    procedure ReadCopy(const pCopy: TVcsWorkingCopy; const pSince: string);
    procedure Weigh;
  public
    /// <summary>An empty history.</summary>
    /// <param name="pHalfLifeDays">After how many days a commit counts for half; above 0.</param>
    constructor Create(pHalfLifeDays: Double);
    destructor Destroy; override;
    /// <summary>Reads the commits of the files.</summary>
    /// <param name="pFiles">The files; one that is not on disk is left out.</param>
    /// <param name="pSince">'' = all; a day YYYY-MM-DD, or a revision (its later commits), as ReadCommitLog takes it.</param>
    procedure Load(const pFiles: TArray<string>; const pSince: string);
    /// <summary>Whether the history of the file could be read.</summary>
    /// <param name="pFile">The path, any case.</param>
    /// <returns>False for a file outside every working copy or in one whose log could not be read.</returns>
    function Knows(const pFile: string): Boolean;
    /// <summary>The commits that touched a file, newest first.</summary>
    /// <param name="pFile">The path, any case.</param>
    /// <returns>Empty when none did, or when Knows is False.</returns>
    function CommitsOf(const pFile: string): TArray<TFileCommit>;
    /// <summary>Finds a counted commit by its id.</summary>
    /// <param name="pId">The full id.</param>
    /// <param name="pCommit">The commit with its weight when the result is True.</param>
    /// <returns>False for a commit that was not read or was left out.</returns>
    function Find(const pId: string; out pCommit: TFileCommit): Boolean;
    /// <summary>Whether a commit is not older than one half-life, counted from the newest commit.</summary>
    /// <param name="pCommit">A commit CommitsOf returned.</param>
    /// <returns>True for a recent one.</returns>
    class function IsRecent(const pCommit: TFileCommit): Boolean; static;
    /// <summary>'git', 'hg', 'git, hg', or '' when no history was read.</summary>
    property Tools: string read FTools;
    /// <summary>The commits counted.</summary>
    property Commits: Integer read FCommits;
    /// <summary>The commits left out because they touch more than MECHANICAL_FILES files.</summary>
    property LeftOut: Integer read FLeftOut;
    /// <summary>Time of the oldest commit read; 0 when none.</summary>
    property Oldest: Int64 read FOldest;
    /// <summary>Time of the newest commit read; 0 when none.</summary>
    property Newest: Int64 read FNewest;
    /// <summary>Why a history, or a part of it, could not be read; each reason once.</summary>
    property Problems: TArray<string> read FProblems;
  end;

/// <summary>A time as a day.</summary>
/// <param name="pTimeUnix">Seconds since 1970, UTC.</param>
/// <returns>YYYY-MM-DD, UTC.</returns>
function UnixDay(pTimeUnix: Int64): string;

implementation

uses
  System.SysUtils, System.DateUtils, System.Math, System.Generics.Defaults,
  DRagLint.Charts.Q.ChangeCoupling; // dl:unit DRagLint.Charts.Q.ChangeCoupling accepted -- mechanical_files: both reports leave out the same commits

const
  HALF = 0.5;
  GIT_SHALLOW = '.git\shallow';

function UnixDay(pTimeUnix: Int64): string;
begin
  Result:= FormatDateTime('yyyy-mm-dd', UnixToDateTime(pTimeUnix), TFormatSettings.Invariant);
end;

{ TFileCommit }

function TFileCommit.Day: string;
begin
  Result:= UnixDay(TimeUnix);
end;

{ TChangeHistory }

class function TChangeHistory.KeyOf(const pPath: string): string;
begin
  Result:= ExpandFileName(pPath.Replace('/', '\')).ToLowerInvariant;
end;

procedure TChangeHistory.AddProblem(const pText: string);
begin
  if not TArray.Contains<string>(FProblems, pText) then
    FProblems:= FProblems + [pText];
end;

{ Per folder, because the units of one project can lie in several repositories. }
function TChangeHistory.CopyOf(const pFile: string; out pRefusal: string): TVcsWorkingCopy;
begin
  pRefusal:= '';
  var Folder:= ExtractFileDir(pFile);
  if FCopies.TryGetValue(Folder.ToLowerInvariant, Result) then
    Exit;
  if not FindWorkingCopy(Folder, Result, pRefusal) then
    Result:= Default(TVcsWorkingCopy);
  FCopies.Add(Folder.ToLowerInvariant, Result);
end;

procedure TChangeHistory.ReadCopy(const pCopy: TVcsWorkingCopy; const pSince: string);
var
  Log: TArray<TVcsCommit>;
  Refusal: string;
begin
  if not ReadCommitLog(pCopy, pSince, Log, Refusal) then
  begin
    AddProblem(Refusal);
    for var Key in FKnown.Keys.ToArray do
      if Key.StartsWith(IncludeTrailingPathDelimiter(pCopy.Root).ToLowerInvariant) then
        FKnown.Remove(Key);
    Exit;
  end;
  if (pCopy.Kind = vkGit) and FileExists(IncludeTrailingPathDelimiter(pCopy.Root) + GIT_SHALLOW) then
    AddProblem(pCopy.Root + ' is a shallow clone: the commits before it was cloned are missing');
  var Tool:= VcsKindName(pCopy.Kind);
  if not FTools.Contains(Tool) then
    FTools:= FTools + (if FTools = '' then '' else ', ') + Tool;
  for var C in Log do
  begin
    FNewest:= Max(FNewest, C.TimeUnix);
    FOldest:= if FOldest = 0 then C.TimeUnix else Min(FOldest, C.TimeUnix);
    if Length(C.Files) > MECHANICAL_FILES then
    begin
      Inc(FLeftOut);
      Continue;
    end;
    Inc(FCommits);
    var Row:= Default(TFileCommit);
    Row.Id:= C.Id;
    Row.TimeUnix:= C.TimeUnix;
    FById.AddOrSetValue(Row.Id, Row);
    for var F in C.Files do
    begin
      var List: TList<TFileCommit>;
      if (F.Status <> 'D') and FByFile.TryGetValue(KeyOf(F.Path), List) then
        List.Add(Row);
    end;
  end;
end;

procedure TChangeHistory.Weigh;

  function WeightOf(const pCommit: TFileCommit): Double;
  begin
    Result:= Power(HALF, (FNewest - pCommit.TimeUnix) / SecsPerDay / FHalfLifeDays);
  end;

begin
  for var Id in FById.Keys.ToArray do
  begin
    var Commit:= FById[Id];
    Commit.Weight:= WeightOf(Commit);
    FById[Id]:= Commit;
  end;
  for var List in FByFile.Values do
  begin
    for var I:= 0 to List.Count - 1 do
    begin
      var Row:= List[I];
      Row.Weight:= WeightOf(Row);
      List[I]:= Row;
    end;
    List.Sort(TComparer<TFileCommit>.Construct(
      function(const pA, pB: TFileCommit): Integer
      begin
        Result:= CompareValue(pB.TimeUnix, pA.TimeUnix);
        if Result = 0 then
          Result:= CompareStr(pA.Id, pB.Id);
      end));
  end;
end;

constructor TChangeHistory.Create(pHalfLifeDays: Double);
begin
  inherited Create;
  FHalfLifeDays:= pHalfLifeDays;
  FByFile:= TObjectDictionary<string, TList<TFileCommit>>.Create([doOwnsValues]);
  FById:= TDictionary<string, TFileCommit>.Create;
  FKnown:= TDictionary<string, Boolean>.Create;
  FCopies:= TDictionary<string, TVcsWorkingCopy>.Create;
end;

destructor TChangeHistory.Destroy;
begin
  FCopies.Free;
  FKnown.Free;
  FById.Free;
  FByFile.Free;
  inherited;
end;

procedure TChangeHistory.Load(const pFiles: TArray<string>; const pSince: string);
begin
  var Roots:= TDictionary<string, Boolean>.Create;
  try
    var Order: TArray<TVcsWorkingCopy>:= [];
    for var Path in pFiles do
    begin
      if not FileExists(Path) then
        Continue;
      var Refusal: string;
      var Wc:= CopyOf(ExpandFileName(Path), Refusal);
      if Refusal <> '' then
        AddProblem(Refusal);
      if Wc.Kind = vkNone then
        Continue;
      var Key:= KeyOf(Path);
      FKnown.AddOrSetValue(Key, True);
      if not FByFile.ContainsKey(Key) then
        FByFile.Add(Key, TList<TFileCommit>.Create);
      if Roots.TryAdd(Wc.Root.ToLowerInvariant, True) then
        Order:= Order + [Wc];
    end;
    for var Wc in Order do
      ReadCopy(Wc, pSince);
  finally
    Roots.Free;
  end;
  Weigh;
end;

function TChangeHistory.Knows(const pFile: string): Boolean;
begin
  Result:= (pFile <> '') and FKnown.ContainsKey(KeyOf(pFile));
end;

function TChangeHistory.CommitsOf(const pFile: string): TArray<TFileCommit>;
begin
  Result:= nil;
  var List: TList<TFileCommit>;
  if Knows(pFile) and FByFile.TryGetValue(KeyOf(pFile), List) then
    Result:= List.ToArray;
end;

function TChangeHistory.Find(const pId: string; out pCommit: TFileCommit): Boolean;
begin
  Result:= FById.TryGetValue(pId, pCommit);
end;

class function TChangeHistory.IsRecent(const pCommit: TFileCommit): Boolean;
begin
  Result:= pCommit.Weight >= HALF;
end;

end.
