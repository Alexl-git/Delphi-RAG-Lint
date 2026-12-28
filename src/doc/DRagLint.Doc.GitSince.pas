unit DRagLint.Doc.GitSince;

{ AutoDocument (ADF T5) -- the <since> doc-source's ISOLATED git helper.
  2.9 HISTORY29: a file in an hg working copy is asked with hg annotate, the whole file at once (hg takes long to start) and kept for the
  next declaration of the same file; the contract below holds for it too, but for the time limit.

  Derives a YYYY-MM-DD date for a declaration line from git, for the OPT-IN
  <since> tag. This is the milestone's ONE external dependency (git), so it
  is quarantined here behind a single class function whose contract is:

    * Returns 'YYYY-MM-DD' ONLY when git CONFIDENTLY attributes the line.
    * Returns '' in EVERY failure mode -- git not installed / not on PATH, the
      file untracked / not in a repo, a non-zero exit, empty or unparseable
      output, OR any exception in the spawn / parse. NEVER a guessed or stale
      date. ABSENCE OVER A WRONG FACT (the milestone's no-fabrication rule).

  The whole body is wrapped in try/except -> '' so no git failure can ever crash
  the documenter or leak a partial result. The git subprocess is a cost, so the
  CALLER runs this ONLY when the --since opt-in is set (TDocBatchOptions
  .IncludeSince); when --since is off no spawn happens.

  Spawn idiom: CreateProcessW + a single redirected stdout pipe with a BOUNDED
  timeout (WaitForSingleObject with GIT_TIMEOUT_MS; a timed-out child is
  TerminateProcess'd and treated as a failure -> ''). Modeled on
  DRagLint.Diagnostics.CompileCheck.TCompileChecker.SpawnAndCapture, but
  time-boxed (that one waits INFINITE) and self-contained (returns '' instead of
  raising). }

interface

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas)</para>
  /// <para>Used in units: DRagLint.Doc.Facts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGitSince = class
  public
    /// <summary>Authoring date of the commit that INTRODUCED the declaration
    /// at line ALine (1-based) of AFile, as 'YYYY-MM-DD'. Runs
    /// <c>git -C ARepoDir blame --line-porcelain --contents AFile -L ALine,ALine
    /// HEAD -- &lt;file&gt;</c> with a bounded timeout and parses the porcelain
    /// author-time/author-tz.</summary>
    /// <param name="ARepoDir">Repo root passed to <c>git -C</c>. '' -&gt; the
    /// file's own directory (so git discovers the enclosing repo, if any).</param>
    /// <param name="AFile">Path to the WORKING-TREE source file. Passed to git
    /// via --contents so the blame maps ALine to HEAD even when the working tree
    /// has UNCOMMITTED edits above it (e.g. a just-inserted doc-comment) -- this
    /// is what makes the &lt;since&gt; date idempotent across apply+reindex.</param>
    /// <param name="ALine">1-based declaration line to attribute.</param>
    /// <returns>'YYYY-MM-DD' on a confident attribution; '' on ANY failure
    /// (no git, untracked file, uncommitted line, non-zero exit, empty/
    /// unparseable output, timeout, or exception). NEVER a guessed or wrong
    /// date.</returns>
    /// <remarks>
    /// In an hg working copy the date comes from hg annotate over the file on disk, with the same
    /// contract; not thread-safe there.
    /// Degrades silently: absence over a wrong fact. Spawns a git
    /// subprocess -- the caller must gate this behind the --since opt-in so a
    /// batch run without --since never pays the per-decl process cost.
    /// IDEMPOTENCY: --contents blames the WORKING-TREE line against HEAD's
    /// history, so a declaration keeps its introducing-commit date even after
    /// document --apply inserts comment lines above it; author-time (not the
    /// drifting committer-time) is used, so re-committing the fixture never
    /// changes the emitted date.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas)</para>
    /// <para>Calls: DRagLint.Doc.GitSince.ParsePorcelainAuthorDate, DRagLint.Doc.GitSince.SayLeftOut, DRagLint.Doc.GitSince.SpawnGit, DRagLint.Doc.GitSince.THgDays.DayOf, DRagLint.Query.Vcs.FindWorkingCopy, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileDir, System.SysUtils.ExtractFileName, System.SysUtils.Format/2, System.SysUtils.GetCurrentDir, System.SysUtils.Trim</para>
    /// <para>Returns: ''; THgDays.DayOf(WorkingCopy, System.SysUtils.ExpandFileName(AFile), ALine); ParsePorcelainAuthorDate(Output)</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 60 lines (full implementation)</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Doc.GitSince.ParsePorcelainAuthorDate"/>
    /// <seealso cref="DRagLint.Doc.GitSince.SayLeftOut"/>
    /// <seealso cref="DRagLint.Doc.GitSince.SpawnGit"/>
    /// <seealso cref="DRagLint.Doc.GitSince.THgDays.DayOf"/>
    /// <seealso cref="DRagLint.Query.Vcs.FindWorkingCopy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FirstCommitDate(const ARepoDir, AFile: string; ALine: Integer): string;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.DateUtils, System.StrUtils,
  System.RegularExpressions, Winapi.Windows, DRagLint.Core.FileTime, DRagLint.Query.Vcs;

const
  // Bounded timeout for the git spawn (ms). A well-behaved `git log -L` on one
  // line returns in a few ms; this cap protects against a hung/paging child.
  GIT_TIMEOUT_MS = 5000;

// Spawns ACmd via CreateProcessW with stdout+stderr redirected into one pipe,
// waits up to GIT_TIMEOUT_MS, and returns the exit code (AOutput = merged
// output). A timed-out child is terminated and reported as -1. Raises on a spawn
// setup failure (no git on PATH -> CreateProcessW fails); the caller catches it.
function SpawnGit(const ACmd: string; out AOutput: string): Integer;
var
  SA       : TSecurityAttributes       ;
  ReadPipe : THandle                   ;
  WritePipe: THandle                   ;
  SI       : TStartupInfoW             ;
  PI       : TProcessInformation       ;
  Buf      : array[0..4095] of AnsiChar;
  BytesRead: DWORD                     ;
  ExitCode : DWORD                     ;
  SB       : TStringBuilder            ;
  WideCmd  : string                    ;
  WaitRes  : DWORD                     ;
begin
  Result := -1;
  AOutput:= '';
  SA.nLength:= SizeOf(SA);
  SA.bInheritHandle:= True;
  SA.lpSecurityDescriptor:= nil;
  if not CreatePipe(ReadPipe, WritePipe, @SA, 0) then raise EOSError.Create('CreatePipe failed');
  try
    // Read end must not be inherited by the child, or the pipe never EOFs.
    SetHandleInformation(ReadPipe, HANDLE_FLAG_INHERIT, 0);
    FillChar(SI, SizeOf(SI), 0);
    SI.cb:= SizeOf(SI);
    SI.dwFlags   := STARTF_USESTDHANDLES;
    SI.hStdOutput:= WritePipe;
    SI.hStdError := WritePipe;
    SI.hStdInput := GetStdHandle(STD_INPUT_HANDLE);
    FillChar(PI, SizeOf(PI), 0);
    WideCmd:= ACmd;
    UniqueString(WideCmd);
    if not CreateProcessW(nil, PWideChar(WideCmd), nil, nil, True, CREATE_NO_WINDOW, nil, nil, SI, PI) then
    begin
      var LCode: Cardinal:= GetLastError; { before CloseHandle, which can replace it }
      CloseHandle(WritePipe);
      raise EOSError.CreateFmt('CreateProcessW failed: %d', [LCode]);
    end;
    // Close the parent's write end so the read loop EOFs when git exits.
    CloseHandle(WritePipe);
    SB:= TStringBuilder.Create;
    try
      repeat
        BytesRead:= 0;
        if not ReadFile(ReadPipe, Buf[0], SizeOf(Buf) - 1, BytesRead, nil) then Break;
        if BytesRead = 0 then Break;
        Buf[BytesRead]:= #0;
        SB.Append(string(AnsiString(Buf)));
      until False;
      AOutput:= SB.ToString;
    finally
      SB.Free;
    end;
    // Bounded wait: a git that overruns GIT_TIMEOUT_MS is killed and treated as
    // a failure (-1) so the caller degrades to '' rather than blocking.
    WaitRes:= WaitForSingleObject(PI.hProcess, GIT_TIMEOUT_MS);
    if WaitRes = WAIT_OBJECT_0 then
    begin
      Result:= if GetExitCodeProcess(PI.hProcess, ExitCode) then Integer(ExitCode) else -1;
    end
    else
    begin
      TerminateProcess(PI.hProcess, 1);
      Result:= -1;
    end;
    CloseHandle(PI.hProcess);
    CloseHandle(PI.hThread );
  finally
    CloseHandle(ReadPipe);
  end; // try
end; // function

// Parses git blame --line-porcelain output for the introducing commit's
// AUTHOR date, returning 'YYYY-MM-DD'. Reads 'author-time <epoch>' and
// 'author-tz <+HHMM>' and formats the author's LOCAL date (epoch + tz offset,
// rendered UTC) to match git's own --date=short. '' on ANY of: missing
// author-time, a zero/absent epoch (a 'Not Committed Yet' line), an unparseable
// value. Never a guessed date -- absence over a wrong fact.
function ParsePorcelainAuthorDate(const AOutput: string): string;
var
  Lines    : TArray<string>;
  Ln       : string        ;
  AuthEpoch: Int64         ;
  TzStr    : string        ;
  TzSign   : Integer       ;
  TzHours  : Integer       ;
  TzMins   : Integer       ;
  TzSeconds: Int64         ;
  HaveTime : Boolean       ;
  DT       : TDateTime     ;
begin
  Result   := '';
  AuthEpoch:= 0;
  TzStr    := '+0000';
  HaveTime := False;
  Lines := AOutput.Replace(#13#10, #10, [rfReplaceAll]).Replace(#13, #10, [rfReplaceAll]).Split([#10]);
  for Ln in Lines do
  begin
    if Ln.StartsWith('author-time ') then
    begin
      if TryStrToInt64(Trim(Copy(Ln, Length('author-time ') + 1, MaxInt)), AuthEpoch) then
        HaveTime := True;
    end
    else if Ln.StartsWith('author-tz ') then
      TzStr := Trim(Copy(Ln, Length('author-tz ') + 1, MaxInt));
  end;
  if (not HaveTime) or (AuthEpoch <= 0) then Exit; // no commit / not-committed-yet

  // Parse the tz as +HHMM / -HHMM; default +0000 on any deviation.
  TzSeconds:= 0;
  if (Length(TzStr) = 5) and ((TzStr[1] = '+') or (TzStr[1] = '-')) then  // dl:ok magic-literal@6005 -- REVIEWED 2026-11-22 SLZ-S07: magic-literal 5 is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up
  begin
    TzSign := if TzStr[1] = '-' then -1 else 1;
    if TryStrToInt(Copy(TzStr, 2, 2), TzHours) and TryStrToInt(Copy(TzStr, 4, 2), TzMins) then  // dl:ok magic-literal@5206 -- REVIEWED 2026-11-22 SLZ-S07: magic-literal 2/4 is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up
      TzSeconds := TzSign * (Int64(TzHours) * 3600 + Int64(TzMins) * 60);  // dl:ok large-magic-number@9181 -- REVIEWED 2026-11-22 SLZ-S07: large-magic-number 3600/60 is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up; magic-literal 3600/60 is a length/offset/limit tied to the literal, format or loop on this line; kept inline under the SLZ batch default (Q10 a); where it repeats in the unit a shared named constant is a follow-up
  end;

  // Author's local wall-clock = epoch + tz offset, rendered as a UTC date so no
  // machine-local timezone leaks in (deterministic, idempotent).
  DT := UnixDateDelta + (AuthEpoch + TzSeconds) / SecsPerDay;
  Result := FormatDateTime('yyyy-mm-dd', DT);
  // Final shape guard: only a well-formed date survives.
  if not TRegEx.IsMatch(Result, '^\d{4}-\d{2}-\d{2}$') then Result := '';
end;

type
  { The days of the lines of the hg file that was asked last. }
  THgDays = class
  strict private
    class var FFile: string;
    class var FTime, FSize: Int64;
    class var FDays: TArray<string>;
  public
    class function DayOf(const pCopy: TVcsWorkingCopy; const pFile: string; pLine: Integer): string; static;
  end;

const
  HG_DAYS = 'annotate --text -r "wdir()" --template "{lines %% ''{node} {date|shortdate}\n''}" "path:%s"';
  HG_NOT_COMMITTED = 'ffffffff';
  HG_DAY_LINE = '^[0-9a-f]{40,} (\d{4}-\d{2}-\d{2})$';

var
  GSaidFor: TArray<string>; // the folders a reason was said for, in this process

{ One line on stderr per folder: the dates are optional, so the run goes on, but it says what it left out. }
procedure SayLeftOut(const pFile, pWhy: string);
begin
  var Folder: string:= LowerCase(ExtractFileDir(ExpandFileName(pFile)));
  if MatchStr(Folder, GSaidFor) then Exit;
  GSaidFor:= GSaidFor + [Folder];
  var Why: string:= Trim(pWhy.Split([#10])[0]);
  Writeln(ErrOutput, 'WARNING: --since: dates are left out for files in ', ExtractFileDir(ExpandFileName(pFile)), ': ', Why);
end;

class function THgDays.DayOf(const pCopy: TVcsWorkingCopy; const pFile: string; pLine: Integer): string;
begin
  Result:= '';
  var Time, Size: Int64;
  if not TryGetFileMTimeAndSize(pFile, Time, Size) then
    Exit;
  if not SameText(FFile, pFile) or (FTime <> Time) or (FSize <> Size) then
  begin
    var Text, Refusal: string;
    var Below:= ExtractRelativePath(IncludeTrailingPathDelimiter(pCopy.Root), pFile).Replace('\', '/');
    FDays:= nil;
    if ReadToolText(pCopy, '', Format(HG_DAYS, [Below]), 'the lines', Text, Refusal) then FDays:= Text.Replace(#13, '').Split([#10])
    else SayLeftOut(pFile, Refusal);
    FFile:= pFile;
    FTime:= Time;
    FSize:= Size;
  end;
  if (pLine < 1) or (pLine > Length(FDays)) or FDays[pLine - 1].StartsWith(HG_NOT_COMMITTED) then
    Exit;
  var Match:= TRegEx.Match(FDays[pLine - 1], HG_DAY_LINE);
  if Match.Success then
    Result:= Match.Groups[1].Value;
end;

class function TGitSince.FirstCommitDate(const ARepoDir, AFile: string; ALine: Integer): string;
var
  RepoDir : string ;
  GitFile : string ;
  Cmd     : string ;
  Output  : string ;
  ExitCode: Integer;
begin
  // Absence over a wrong fact: ANY failure below -> ''. The whole body is
  // wrapped so no git/OS error can escape as an exception or a partial date.
  Result := '';
  try
    if (AFile = '') or (ALine <= 0) then Exit;

    var WorkingCopy: TVcsWorkingCopy;
    var Refusal: string;
    if FindWorkingCopy(System.SysUtils.ExtractFileDir(System.SysUtils.ExpandFileName(AFile)), WorkingCopy, Refusal) and (WorkingCopy.Kind = vkHg) then
      Exit(THgDays.DayOf(WorkingCopy, System.SysUtils.ExpandFileName(AFile), ALine));

    // Repo root for `git -C`. '' -> the file's own directory, so git discovers
    // the enclosing repo (if any); a non-repo dir simply makes git exit non-zero.
    RepoDir := ARepoDir;
    if RepoDir = '' then RepoDir := System.SysUtils.ExtractFileDir(AFile);
    if RepoDir = '' then RepoDir := System.SysUtils.GetCurrentDir;

    // The path git sees: file name relative to RepoDir (git -C makes the pathspec
    // relative to it). Quoting guards spaces. Also used as the --contents path so
    // the blame reconciles the WORKING-TREE line offsets against HEAD.
    GitFile := System.SysUtils.ExtractFileName(AFile);
    if GitFile = '' then Exit;

    // git -C <repo> blame --line-porcelain --contents <workingfile> -L n,n HEAD -- <file>
    // --contents supplies the current working-tree file so git maps ALine (which
    // may sit below UNCOMMITTED doc-comment inserts) back to the HEAD commit that
    // introduced it -- this keeps <since> idempotent across document --apply. The
    // --line-porcelain output carries 'author-time <epoch>' + 'author-tz <+HHMM>'
    // for the introducing commit; we format that as the author's local date.
    Cmd := Format('git -C "%s" blame --line-porcelain --contents "%s" -L %d,%d HEAD -- "%s"',
      [RepoDir, AFile, ALine, ALine, GitFile]);

    ExitCode := SpawnGit(Cmd, Output);
    if ExitCode <> 0 then
    begin { no git repo / untracked / git error }
      SayLeftOut(AFile, if Trim(Output) = '' then Format('git gave no answer (exit %d)', [ExitCode]) else Output);
      Exit;
    end;
    if Trim(Output) = '' then Exit;          // no output -> nothing

    // Parse 'author-time <epoch>' and 'author-tz <+HHMM>' from the porcelain. If
    // either is missing/unparseable, degrade to '' (never a guessed date). The
    // line was blamed to 'Not Committed Yet' (a zero/absent author-time) -> '' too.
    Result := ParsePorcelainAuthorDate(Output);
    // Result is either 'YYYY-MM-DD' or '' -- absence over a wrong fact.
  except
    on E: Exception do
    begin
      SayLeftOut(AFile, E.Message);
      Result := ''; // ANY exception -> no date, and it is said
    end;
  end;
end;

end.
