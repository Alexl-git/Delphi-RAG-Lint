unit DRagLint.Query.VcsLines;

{ drag-lint 2.9 -- lane HISTORY29: which commit each line of a file comes from, from `git blame` and `hg annotate`, for the files as they
  are on disk now: a line that was edited and not committed belongs to no commit. Renames of the whole file are followed by both tools.
  git needs one start of the tool per file; hg takes many files in one. Reads only, like DRagLint.Query.Vcs. }

interface

uses
  System.Generics.Collections, DRagLint.Query.Vcs;

const
  /// <summary>TVcsLineRun.Commit of lines that are not committed.</summary>
  LINES_NOT_COMMITTED = -1;

type
  /// <summary>A commit that lines come from.</summary>
  TVcsLineCommit = record
    /// <summary>The full id, lower case.</summary>
    Id: string;
    /// <summary>Commit time, seconds since 1970, UTC.</summary>
    TimeUnix: Int64;
    /// <summary>The author as committed (git: after the .mailmap of the repository); can be ''.</summary>
    Author: string;
    /// <summary>The address as committed; '' when there is none.</summary>
    Mail: string;
  end;

  /// <summary>Lines that follow each other and come from one commit.</summary>
  TVcsLineRun = record
    /// <summary>A position in the commits, or LINES_NOT_COMMITTED.</summary>
    Commit: Integer;
    /// <summary>The number of lines, 1 or more.</summary>
    Count: Integer;
  end;

  /// <summary>The lines of one file.</summary>
  TVcsFileLines = record
    /// <summary>False when the tool gave no answer for the file.</summary>
    Known: Boolean;
    /// <summary>From line 1 on without a gap; two neighbours never have the same commit.</summary>
    Runs: TArray<TVcsLineRun>;
  end;

  /// <summary>Gives the position of a commit, a new one at its first use.</summary>
  TCommitPlace = reference to function(const pCommit: TVcsLineCommit): Integer;

/// <summary>Lists the files the tool tracks.</summary>
/// <param name="pCopy">A working copy FindWorkingCopy returned.</param>
/// <param name="pFiles">The full path in lower case -> the path below the root as the tool spells it. Filled, not owned.</param>
/// <param name="pRefusal">Why not; '' when the result is True.</param>
/// <returns>False when the tool fails.</returns>
/// <remarks>One start of the tool. The spelling matters: git and hg compare paths with regard to case.</remarks>
function ReadTrackedFiles(const pCopy: TVcsWorkingCopy; pFiles: TDictionary<string, string>; out pRefusal: string): Boolean;

/// <summary>Lists the files that the commits on either side of two revisions touch.</summary>
/// <param name="pCopy">A working copy FindWorkingCopy returned.</param>
/// <param name="pOldId">A full id.</param>
/// <param name="pNewId">A full id.</param>
/// <param name="pFiles">Full paths in lower case; a renamed file under both names.</param>
/// <param name="pRefusal">Why not; '' when the result is True.</param>
/// <returns>False when the tool fails, for example because the old commit is gone.</returns>
/// <remarks>One start of the tool. Every other file has the same history at both revisions.</remarks>
function ReadFilesBetween(const pCopy: TVcsWorkingCopy; const pOldId, pNewId: string; out pFiles: TArray<string>; out pRefusal: string): Boolean;

/// <summary>Reads the commit of every line of some files.</summary>
/// <param name="pCopy">A working copy FindWorkingCopy returned.</param>
/// <param name="pPaths">The files as ReadTrackedFiles spells them.</param>
/// <param name="pPlace">Called for each commit; its answer stands in the runs.</param>
/// <param name="pStarts">Raised by the number of times the tool was started.</param>
/// <param name="pRefusal">Why the first file that could not be read was not; '' when all were.</param>
/// <returns>One entry per path, in the same order. A file the tool cannot read is not Known; the others are not affected.</returns>
function ReadFileLines(const pCopy: TVcsWorkingCopy; const pPaths: TArray<string>; const pPlace: TCommitPlace; var pStarts: Integer;
  out pRefusal: string): TArray<TVcsFileLines>;

implementation

uses
  System.SysUtils, System.Math;

const
  GIT_TRACKED = 'ls-files';
  HG_TRACKED = 'manifest';
  { -m: a merge names the files that differ from any of its parents; too many are only read again }
  GIT_BETWEEN = 'log -m --no-renames --name-only --no-color --no-show-signature --format= %s...%s';
  HG_BETWEEN = 'log -r "only(%0:s,%1:s) or only(%1:s,%0:s)" --template "{files %% ''{file}\n''}"';
  { blame.ignoreRevsFile of the user holds, and no option takes it back: where that file is missing git stops, as it does for the user }
  GIT_LINES = 'blame --incremental --encoding=UTF-8 -- "%s"';
  { wdir(): the file on disk, not the committed one }
  HG_LINES = 'annotate --text -r "wdir()" --template "@@{path}\n{lines %% ''{node}\t{date|hgdate}\t{author|person}\t{author|email}\n''}"%s';
  HG_FILE_MARK = '@@';
  HG_FILES_PER_START = 50;
  HG_COMMAND_LENGTH = 24000; { Windows takes 32767 characters }
  ID_LENGTH = 40;
  HEAD_PARTS = 4; { id, line in the old file, line now, number of lines }
  PART_LINE = 2;
  PART_COUNT = 3;
  KEY_AUTHOR = 'author ';
  KEY_MAIL = 'author-mail ';
  KEY_TIME = 'committer-time ';
  KEY_LAST = 'filename ';
  HG_FIELDS = 4; { id, time and zone, person, address }
  HG_PERSON = 2;
  HG_MAIL = 3;
  NOT_READ = -2;

function KeyBelow(const pRoot, pPath: string): string;
begin
  Result:= (IncludeTrailingPathDelimiter(pRoot) + pPath.Replace('/', '\')).ToLowerInvariant;
end;

function LinesOf(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13, '').Split([#10], TStringSplitOptions.ExcludeEmpty);
end;

function ReadTrackedFiles(const pCopy: TVcsWorkingCopy; pFiles: TDictionary<string, string>; out pRefusal: string): Boolean;
begin
  var Text: string;
  Result:= ReadToolText(pCopy, GIT_TRACKED, HG_TRACKED, 'the list of files', Text, pRefusal);
  if Result then
    for var Path in LinesOf(Text) do
      pFiles.AddOrSetValue(KeyBelow(pCopy.Root, Path), Path);
end;

function ReadFilesBetween(const pCopy: TVcsWorkingCopy; const pOldId, pNewId: string; out pFiles: TArray<string>; out pRefusal: string): Boolean;
begin
  var Text: string;
  Result:= ReadToolText(pCopy, Format(GIT_BETWEEN, [pOldId, pNewId]), Format(HG_BETWEEN, [pOldId, pNewId]), 'the files that changed', Text, pRefusal);
  pFiles:= LinesOf(Text);
  for var I:= 0 to High(pFiles) do
    pFiles[I]:= KeyBelow(pCopy.Root, pFiles[I]);
end;

{ An id of one digit only is how both tools write "not committed": zeros in git, f in hg. }
function IsCommitted(const pId: string): Boolean;
begin
  Result:= pId.Trim([pId[1]]) <> '';
end;

function RunsOf(const pOwners: TArray<Integer>): TVcsFileLines;
begin
  Result:= Default(TVcsFileLines);
  var Runs:= TList<TVcsLineRun>.Create;
  try
    var Run:= Default(TVcsLineRun);
    for var Owner in pOwners do
    begin
      if Owner = NOT_READ then
        Exit; { a gap: the output was not what this unit expects }
      if (Run.Count > 0) and (Run.Commit <> Owner) then
      begin
        Runs.Add(Run);
        Run.Count:= 0;
      end;
      Run.Commit:= Owner;
      Inc(Run.Count);
    end;
    if Run.Count > 0 then
      Runs.Add(Run);
    Result.Runs:= Runs.ToArray;
    Result.Known:= True;
  finally
    Runs.Free;
  end;
end;

type
  { a run in the order git reports it: newest commit first, not by line }
  TGitPiece = record
    First, Count: Integer;
    Commit: TVcsLineCommit;
  end;

{ '<id> <old line> <line> <count>', then the facts of the commit at its first use, then 'filename <path>'. }
function ReadGitText(const pText: string; const pPlace: TCommitPlace): TVcsFileLines;
begin
  Result:= Default(TVcsFileLines);
  var Places:= TDictionary<string, Integer>.Create;
  try
    var Owners: TArray<Integer>:= nil;
    var InHead:= True;
    var Piece:= Default(TGitPiece);
    for var Line in LinesOf(pText) do
    begin
      if InHead then
      begin
        var Parts:= Line.Split([' ']);
        Piece:= Default(TGitPiece);
        if (Length(Parts) < HEAD_PARTS) or (Length(Parts[0]) < ID_LENGTH) or not TryStrToInt(Parts[PART_LINE], Piece.First)
          or not TryStrToInt(Parts[PART_COUNT], Piece.Count) or (Piece.First < 1) then
          Exit;
        Piece.Commit.Id:= Parts[0].ToLowerInvariant;
        InHead:= False;
      end
      else if Line.StartsWith(KEY_AUTHOR) then
        Piece.Commit.Author:= Line.Substring(Length(KEY_AUTHOR)).Trim
      else if Line.StartsWith(KEY_MAIL) then
        Piece.Commit.Mail:= Line.Substring(Length(KEY_MAIL)).Trim(['<', '>', ' '])
      else if Line.StartsWith(KEY_TIME) then
        Piece.Commit.TimeUnix:= StrToInt64Def(Line.Substring(Length(KEY_TIME)), 0)
      else if Line.StartsWith(KEY_LAST) then
      begin
        InHead:= True;
        var Place: Integer;
        if not Places.TryGetValue(Piece.Commit.Id, Place) then
        begin
          Place:= if IsCommitted(Piece.Commit.Id) then pPlace(Piece.Commit) else LINES_NOT_COMMITTED;
          Places.Add(Piece.Commit.Id, Place);
        end;
        var Had:= Length(Owners);
        SetLength(Owners, Max(Had, Piece.First + Piece.Count - 1));
        for var I:= Had to High(Owners) do
          Owners[I]:= NOT_READ;
        for var I:= Piece.First - 1 to Piece.First + Piece.Count - 2 do
          Owners[I]:= Place;
      end;
    end;
    Result:= RunsOf(Owners);
  finally
    Places.Free;
  end;
end;

{ '@@<path>', then one line per line of the file. }
procedure ReadHgText(const pText: string; pAt: TDictionary<string, Integer>; const pPlace: TCommitPlace; var pInto: TArray<TVcsFileLines>);
begin
  var Places:= TDictionary<string, Integer>.Create;
  var Owners:= TList<Integer>.Create;
  try
    var At:= -1;
    for var Line in LinesOf(pText) + [HG_FILE_MARK] do
      if Line.StartsWith(HG_FILE_MARK) then
      begin
        if At >= 0 then
          pInto[At]:= RunsOf(Owners.ToArray);
        Owners.Clear;
        if not pAt.TryGetValue(Line.Substring(Length(HG_FILE_MARK)).Replace('\', '/').ToLowerInvariant, At) then
          At:= -1;
      end
      else
      begin
        var Id:= Line.Substring(0, ID_LENGTH);
        var Place: Integer;
        if not Places.TryGetValue(Id, Place) then
        begin
          var Fields:= Line.Split([#9]);
          Place:= NOT_READ;
          if (Length(Fields) >= HG_FIELDS) and (Id.Length = ID_LENGTH) then
          begin
            var Commit:= Default(TVcsLineCommit);
            Commit.Id:= Id.ToLowerInvariant;
            Commit.Author:= Fields[HG_PERSON].Trim;
            Commit.Mail:= Fields[HG_MAIL].Trim;
            Commit.TimeUnix:= StrToInt64Def(Fields[1].Split([' '])[0], 0);
            Place:= if IsCommitted(Commit.Id) then pPlace(Commit) else LINES_NOT_COMMITTED;
          end;
          Places.Add(Id, Place);
        end;
        Owners.Add(Place);
      end;
  finally
    Owners.Free;
    Places.Free;
  end;
end;

type
  TToolUse = record
    Starts: Integer;
    { why the first file that could not be read was not }
    Refusal: string;
  end;

{ One start for the files pFirst .. pLast; when it fails, one start per file, because one bad file stops the whole command. }
procedure ReadHgFiles(const pCopy: TVcsWorkingCopy; const pPaths: TArray<string>; pFirst, pLast: Integer; const pPlace: TCommitPlace;
  var pUse: TToolUse; var pInto: TArray<TVcsFileLines>);
begin
  var At:= TDictionary<string, Integer>.Create;
  try
    var Names: TArray<string>;
    SetLength(Names, pLast - pFirst + 1);
    for var I:= pFirst to pLast do
    begin
      At.AddOrSetValue(pPaths[I].Replace('\', '/').ToLowerInvariant, I);
      Names[I - pFirst]:= ' "path:' + pPaths[I] + '"';
    end;
    var Command:= Format(HG_LINES, [string.Join('', Names)]);
    var Text, Refusal: string;
    Inc(pUse.Starts);
    if ReadToolText(pCopy, '', Command, 'the lines', Text, Refusal) then
      ReadHgText(Text, At, pPlace, pInto)
    else if pLast > pFirst then
      for var I:= pFirst to pLast do
        ReadHgFiles(pCopy, pPaths, I, I, pPlace, pUse, pInto)
    else if pUse.Refusal = '' then
    begin
      Inc(pUse.Starts);
      pUse.Refusal:= Refusal + ': ' + ToolComplaint(pCopy, '', Command);
    end;
  finally
    At.Free;
  end;
end;

function ReadFileLines(const pCopy: TVcsWorkingCopy; const pPaths: TArray<string>; const pPlace: TCommitPlace; var pStarts: Integer;
  out pRefusal: string): TArray<TVcsFileLines>;
begin
  Result:= nil;
  pRefusal:= '';
  SetLength(Result, Length(pPaths));
  if pCopy.Kind = vkGit then
  begin
    for var I:= 0 to High(pPaths) do
    begin
      var Text, Refusal: string;
      Inc(pStarts);
      if ReadToolText(pCopy, Format(GIT_LINES, [pPaths[I]]), '', 'the lines', Text, Refusal) then
        Result[I]:= ReadGitText(Text, pPlace)
      else if pRefusal = '' then
      begin
        Inc(pStarts);
        pRefusal:= Refusal + ': ' + ToolComplaint(pCopy, Format(GIT_LINES, [pPaths[I]]), '');
      end;
    end;
    Exit;
  end;
  var Use:= Default(TToolUse);
  var First:= 0;
  while First <= High(pPaths) do
  begin
    var Last:= First;
    var Size:= pPaths[First].Length;
    while (Last < High(pPaths)) and (Last - First + 1 < HG_FILES_PER_START) and (Size + pPaths[Last + 1].Length < HG_COMMAND_LENGTH) do
    begin
      Inc(Last);
      Inc(Size, pPaths[Last].Length + Length(' "path:"'));
    end;
    ReadHgFiles(pCopy, pPaths, First, Last, pPlace, Use, Result);
    First:= Last + 1;
  end;
  Inc(pStarts, Use.Starts);
  pRefusal:= Use.Refusal;
end;

end.
