unit DRagLint.Report.KnowledgeHistory;

{ drag-lint 2.9 -- lane KNOWMAP29: who made the commits of each file, from the history of git and hg working copies.
  Which commits count is the rule of `ask change-coupling`: no merge, no commit over MECHANICAL_FILES files. Other than there, a rename
  is followed when the tool reports one, also in a commit that does not count (a folder move is such a commit). }

interface

uses
  System.Generics.Collections, DRagLint.Query.Vcs, DRagLint.Report.AuthorNames;

type
  /// <summary>One commit that added, changed or renamed a file.</summary>
  TAuthorCommit = record
    /// <summary>The person: a position in TKnowledgeHistory.Names.</summary>
    Author: Integer;
    /// <summary>Commit time, seconds since 1970, UTC.</summary>
    TimeUnix: Int64;
  end;

  /// <summary>The commits of a set of files with their authors, over every working copy the files lie in.</summary>
  /// <remarks>Load runs git / hg; read-only. Not thread-safe.</remarks>
  TKnowledgeHistory = class
  strict private
    FFiles: TArray<string>;
    FCommitsOf: TArray<TList<Integer>>; { file -> positions in FAll }
    FKnown: TArray<Boolean>;
    FRoots: TArray<string>;
    FAll: TList<TAuthorCommit>;
    FNames: TAuthorNames;
    FProblems: TArray<string>;
    FTools: string;
    FCommits, FLeftOut, FRenames: Integer;
    FOldest, FNewest: Int64;
    procedure AddProblem(const pText: string);
    procedure ReadCopy(const pCopy: TVcsWorkingCopy; const pFiles: TArray<Integer>; const pSince: string);
    procedure Walk(const pCommits: TArray<TVcsCommit>; pPaths: TDictionary<string, Integer>; pMap: TMailmap);
  public
    /// <summary>An empty history of these files.</summary>
    /// <param name="pFiles">Full paths; a file is named by its position from here on.</param>
    constructor Create(const pFiles: TArray<string>);
    destructor Destroy; override;
    /// <summary>Reads the commits.</summary>
    /// <param name="pSince">'' = all; a day YYYY-MM-DD, or a revision (its later commits), as ReadAuthorLog takes it.</param>
    /// <remarks>A working copy that cannot be read is named in Problems; its files stay unknown. A .mailmap in the root of a working copy
    /// is used. Call once.</remarks>
    procedure Load(const pSince: string);
    /// <summary>Whether the file lies in a working copy whose log could be read.</summary>
    /// <param name="pFile">A position.</param>
    /// <returns>True when CommitsOf is an answer.</returns>
    function Knows(pFile: Integer): Boolean;
    /// <summary>The folder of the repository a file lies in.</summary>
    /// <param name="pFile">A position.</param>
    /// <returns>The full path; '' when the file is in no working copy.</returns>
    function RootOf(pFile: Integer): string;
    /// <summary>The counted commits of a file, each once.</summary>
    /// <param name="pFile">A position.</param>
    /// <returns>Newest first as the log gives them; empty when no counted commit touched it.</returns>
    function CommitsOf(pFile: Integer): TArray<TAuthorCommit>;
    /// <summary>The people. Owned by the history.</summary>
    property Names: TAuthorNames read FNames;
    /// <summary>'git', 'hg', 'git, hg', or '' when no history was read.</summary>
    property Tools: string read FTools;
    /// <summary>The commits counted.</summary>
    property Commits: Integer read FCommits;
    /// <summary>The commits left out because they touch more than MECHANICAL_FILES files.</summary>
    property LeftOut: Integer read FLeftOut;
    /// <summary>The renames of the files that were followed.</summary>
    property Renames: Integer read FRenames;
    /// <summary>Time of the oldest commit read; 0 when none.</summary>
    property Oldest: Int64 read FOldest;
    /// <summary>Time of the newest commit read; 0 when none. "The last 12 months" are counted from it, so the answer does not change with
    /// the day it is asked.</summary>
    property Newest: Int64 read FNewest;
    /// <summary>Why a history, or a part of it, could not be read; each reason once.</summary>
    property Problems: TArray<string> read FProblems;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.Math,
  DRagLint.Core.Encoding,
  DRagLint.Charts.Q.ChangeCoupling; // dl:unit DRagLint.Charts.Q.ChangeCoupling accepted -- mechanical_files: all history reports leave out the same commits

const
  GIT_SHALLOW = '.git\shallow';
  MAILMAP_FILE = '.mailmap';
  RENAME_FILES = 2; { a rename touches the old and the new file, as ReadCommitLog lists it }

function KeyOf(const pPath: string): string;
begin
  Result:= ExpandFileName(pPath.Replace('/', '\')).ToLowerInvariant;
end;

{ How many files a commit touches, counted as change-coupling counts them. }
function TouchedFiles(const pCommit: TVcsCommit): Integer;
begin
  Result:= 0;
  for var F in pCommit.Files do
    Inc(Result, if F.Status = 'R' then RENAME_FILES else 1);
end;

function ReadMailmap(const pRoot: string): string;
begin
  Result:= '';
  var Path:= TPath.Combine(pRoot, MAILMAP_FILE);
  if TFile.Exists(Path) then
    Result:= TEncoding.UTF8.GetString(TSourceFile.ReadAllBytes(Path)).TrimLeft([#$FEFF]);
end;

constructor TKnowledgeHistory.Create(const pFiles: TArray<string>);
begin
  inherited Create;
  FFiles:= pFiles;
  SetLength(FKnown, Length(pFiles));
  SetLength(FRoots, Length(pFiles));
  SetLength(FCommitsOf, Length(pFiles));
  for var I:= 0 to High(pFiles) do
    FCommitsOf[I]:= TList<Integer>.Create;
  FAll:= TList<TAuthorCommit>.Create;
  FNames:= TAuthorNames.Create;
end;

destructor TKnowledgeHistory.Destroy;
begin
  FNames.Free;
  FAll.Free;
  for var List in FCommitsOf do
    List.Free;
  inherited;
end;

procedure TKnowledgeHistory.AddProblem(const pText: string);
begin
  if not TArray.Contains<string>(FProblems, pText) then
    FProblems:= FProblems + [pText];
end;

{ Newest commit first: pPaths says which file a name in this commit stands for. A name can appear before its rename does (a branch that
  still used the old name); such commits wait and are given to the file when the rename comes. They are dropped where the waiting name is
  added as a file, because then they are commits of another, deleted file. }
procedure TKnowledgeHistory.Walk(const pCommits: TArray<TVcsCommit>; pPaths: TDictionary<string, Integer>; pMap: TMailmap);
begin
  var Waiting:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  try
    for var C in pCommits do
    begin
      FNewest:= Max(FNewest, C.TimeUnix);
      FOldest:= if FOldest = 0 then C.TimeUnix else Min(FOldest, C.TimeUnix);
      var Counts:= TouchedFiles(C) <= MECHANICAL_FILES;
      var Place:= -1;
      if Counts then
      begin
        Inc(FCommits);
        var Name:= C.Author;
        var Mail:= C.Mail;
        pMap.Map(Name, Mail);
        var Row: TAuthorCommit;
        Row.Author:= FNames.Add(Name, Mail);
        Row.TimeUnix:= C.TimeUnix;
        Place:= FAll.Add(Row);
      end
      else
        Inc(FLeftOut);
      var Moves: TArray<TPair<string, Integer>>:= nil; { taken over after the commit: two files can swap their names in one }
      for var F in C.Files do
      begin
        if F.Status = 'D' then
          Continue;
        var Key:= KeyOf(F.Path);
        var At: Integer;
        var List: TList<Integer>;
        if pPaths.TryGetValue(Key, At) then
        begin
          if Counts then
            FCommitsOf[At].Add(Place);
          if F.Status = 'R' then
            Moves:= Moves + [TPair<string, Integer>.Create(KeyOf(F.OldPath), At)];
        end
        else if F.Status = 'A' then
          Waiting.Remove(Key)
        else if Counts then
        begin
          if not Waiting.TryGetValue(Key, List) then
          begin
            List:= TList<Integer>.Create;
            Waiting.Add(Key, List);
          end;
          List.Add(Place);
        end;
      end;
      for var M in Moves do
      begin
        Inc(FRenames);
        pPaths.AddOrSetValue(M.Key, M.Value);
        var List: TList<Integer>;
        if Waiting.TryGetValue(M.Key, List) then
        begin
          FCommitsOf[M.Value].AddRange(List);
          Waiting.Remove(M.Key);
        end;
      end;
    end;
  finally
    Waiting.Free;
  end;
end;

procedure TKnowledgeHistory.ReadCopy(const pCopy: TVcsWorkingCopy; const pFiles: TArray<Integer>; const pSince: string);
begin
  var Log: TArray<TVcsCommit>;
  var Refusal: string;
  if not ReadAuthorLog(pCopy, pSince, Log, Refusal) then
  begin
    AddProblem(Refusal);
    Exit;
  end;
  if (pCopy.Kind = vkGit) and TFile.Exists(TPath.Combine(pCopy.Root, GIT_SHALLOW)) then
    AddProblem('a working copy is a shallow clone: the commits before it was cloned are missing');
  var Tool:= VcsKindName(pCopy.Kind);
  if not FTools.Contains(Tool) then
    FTools:= FTools + (if FTools = '' then '' else ', ') + Tool;
  var Map:= TMailmap.Create(ReadMailmap(pCopy.Root));
  try
    var Paths:= TDictionary<string, Integer>.Create;
    try
      for var I in pFiles do
      begin
        FKnown[I]:= True;
        Paths.AddOrSetValue(KeyOf(FFiles[I]), I);
      end;
      Walk(Log, Paths, Map);
    finally
      Paths.Free;
    end;
  finally
    Map.Free;
  end;
end;

procedure TKnowledgeHistory.Load(const pSince: string);
begin
  var ByFolder:= TDictionary<string, Integer>.Create; { folder -> position in Copies, -1 = none }
  try
    var Copies: TArray<TVcsWorkingCopy>:= nil;
    var Members: TArray<TArray<Integer>>:= nil;
    for var I:= 0 to High(FFiles) do
    begin
      if not TFile.Exists(FFiles[I]) then
        Continue;
      var Folder:= ExtractFileDir(ExpandFileName(FFiles[I]));
      var At: Integer;
      if not ByFolder.TryGetValue(Folder.ToLowerInvariant, At) then
      begin
        var Copy: TVcsWorkingCopy;
        var Refusal: string;
        At:= -1;
        if FindWorkingCopy(Folder, Copy, Refusal) then
        begin
          for var K:= 0 to High(Copies) do
            if SameText(Copies[K].Root, Copy.Root) then
              At:= K;
          if At < 0 then
          begin
            At:= Length(Copies);
            Copies:= Copies + [Copy];
            Members:= Members + [nil];
          end;
        end
        else
          AddProblem(Refusal);
        ByFolder.Add(Folder.ToLowerInvariant, At);
      end;
      if At < 0 then
        Continue;
      Members[At]:= Members[At] + [I];
      FRoots[I]:= Copies[At].Root;
    end;
    for var K:= 0 to High(Copies) do
      ReadCopy(Copies[K], Members[K], pSince);
  finally
    ByFolder.Free;
  end;
  { a commit that touched a file under two names is one commit }
  for var List in FCommitsOf do
  begin
    List.Sort;
    for var I:= List.Count - 1 downto 1 do
      if List[I] = List[I - 1] then
        List.Delete(I);
  end;
end;

function TKnowledgeHistory.Knows(pFile: Integer): Boolean;
begin
  Result:= FKnown[pFile];
end;

function TKnowledgeHistory.RootOf(pFile: Integer): string;
begin
  Result:= FRoots[pFile];
end;

function TKnowledgeHistory.CommitsOf(pFile: Integer): TArray<TAuthorCommit>;
begin
  Result:= nil;
  for var At in FCommitsOf[pFile] do
    Result:= Result + [FAll[At]];
end;

end.
