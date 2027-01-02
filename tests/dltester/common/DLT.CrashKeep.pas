unit DLT.CrashKeep;

/// <summary>Keeps what is needed to look into an engine that ended with an access violation (0xC0000005): the command line, both outputs and the work folder.</summary>
/// <remarks>Three such ends were seen in the batteries of 2.13, all with a complete output, and each time the tester had deleted the folder before anybody could read it.
/// One folder holds all cases of all testers of the machine; its number and size are limited, so a crash that comes back in every run does not fill the disk.</remarks>

interface

type
  /// <summary>How much TDLCrashKeep may keep.</summary>
  TDLCrashLimits = record
    /// <summary>Cases in the folder; the oldest goes first.</summary>
    Cases: Integer;
    /// <summary>Cases of one tester process: a crash in every test of a run must not push out the rare one of another day.</summary>
    PerRun: Integer;
    /// <summary>Bytes of the work files of one case.</summary>
    Bytes: Int64;
    /// <summary>The limits of a real run: 20 cases, 3 of one process, 50 MB each (at most 1 GB).</summary>
    /// <returns>The record.</returns>
    class function Standard: TDLCrashLimits; static;
  end;

  /// <summary>One ended engine.</summary>
  TDLCrashCase = record
    /// <summary>Full path of the program.</summary>
    Exe: string;
    /// <summary>The whole command line, quoted as it was started.</summary>
    CommandLine: string;
    /// <summary>Its working folder; '' = that of the tester.</summary>
    WorkDir: string;
    /// <summary>Its exit code.</summary>
    ExitCode: Integer;
    /// <summary>Captured stdout.</summary>
    StdOut: string;
    /// <summary>Captured stderr.</summary>
    StdErr: string;
  end;

  /// <summary>The store of crash cases.</summary>
  TDLCrashKeep = class
  public
    /// <summary>The name of the running test, set by the run logger; '' outside a test.</summary>
    class var CurrentTest: string;
    /// <summary>The one folder of all cases.</summary>
    /// <returns>DL_CRASH_KEEP, else %ProgramData%\drag-lint-tests\crashes: outside every temp folder, so neither the tester nor a clean-up takes it.</returns>
    class function Folder: string;
    /// <summary>True for a program and an exit code that are kept: drag-lint*.exe that ended with 0xC0000005.</summary>
    /// <param name="pExe">Path or name of the program.</param>
    /// <param name="pExitCode">Its exit code.</param>
    /// <returns>False for every other program and code.</returns>
    class function IsCase(const pExe: string; pExitCode: Integer): Boolean;
    /// <summary>Keeps a case with the standard limits when IsCase says so.</summary>
    /// <param name="pCase">The ended engine.</param>
    /// <returns>One line for the stderr of the run, with the folder of the case or why nothing was kept; '' when it is no case.</returns>
    /// <remarks>Never raises: evidence that cannot be written must not change the result of the test.</remarks>
    class function Keep(const pCase: TDLCrashCase): string;
    /// <summary>Writes a case into pFolder: run.txt, stdout.txt, stderr.txt and work\ with the files of the tester's run below its work folder.</summary>
    /// <param name="pFolder">The store.</param>
    /// <param name="pCase">The ended engine.</param>
    /// <param name="pLimits">What may be kept. A file that does not fit any more is named in run.txt with its size.</param>
    /// <returns>The folder of the case; '' when this process has kept its share already.</returns>
    /// <exception cref="EInOutError">The store cannot be written.</exception>
    /// <remarks>The files of the engine's own working folder come first, then the other work folders of the run, newest first.
    /// A working folder outside the run (a repository) is named, not copied.</remarks>
    class function SaveTo(const pFolder: string; const pCase: TDLCrashCase; const pLimits: TDLCrashLimits): string;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.StrUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Defaults,
  System.Generics.Collections,
  DLT.Temp,
  DLT.WorkDir,
  DLT.Paths;

const
  ACCESS_VIOLATION = Integer($C0000005);
  KEEP_ENV = 'DL_CRASH_KEEP';
  STORE = 'crashes';
  CASE_MARK = 'av-';           // the store deletes folders of this name only
  MAX_CASES = 20;
  MAX_PER_RUN = 3;
  MAX_BYTES = 50 * 1024 * 1024;

type
  { copies the work files of one case until its bytes are used up }
  TWorkCopy = class
  private
    FLeft: Int64;
    FNotes: TStringList;
  public
    constructor Create(pBytes: Int64);
    destructor Destroy; override;
    procedure Take(const pSource, pTarget: string);
    property Notes: TStringList read FNotes;
  end;

class function TDLCrashLimits.Standard: TDLCrashLimits;
begin
  Result.Cases:= MAX_CASES;
  Result.PerRun:= MAX_PER_RUN;
  Result.Bytes:= MAX_BYTES;
end;

{ TWorkCopy }

constructor TWorkCopy.Create(pBytes: Int64);
begin
  inherited Create;
  FLeft:= pBytes;
  FNotes:= TStringList.Create;
end;

destructor TWorkCopy.Destroy;
begin
  FNotes.Free;
  inherited;
end;

procedure TWorkCopy.Take(const pSource, pTarget: string);
begin
  { a lane's work folder is deep and the store adds to it: without the long form such files were lost }
  var Source: string:= TDLTemp.LongPath(pSource);
  for var F: string in TDirectory.GetFiles(Source, '*', TSearchOption.soAllDirectories) do
  begin
    var Target: string:= TDLTemp.LongPath(pTarget) + F.Substring(Length(Source));
    try
      var Size: Int64:= TFile.GetSize(F);
      if Size > FLeft then
      begin
        FNotes.Add(Format('not kept, over the limit: %s (%d bytes)', [F, Size]));
        Continue;
      end;
      TDirectory.CreateDirectory(ExtractFileDir(Target));
      TFile.Copy(F, Target, True);
      Dec(FLeft, Size);
    except
      on E: Exception do FNotes.Add(Format('not kept: %s: %s', [F, E.Message]));  // a file another process holds must not lose the rest of the case
    end;
  end;
end;

{ TDLCrashKeep }

class function TDLCrashKeep.Folder: string;
begin
  Result:= GetEnvironmentVariable(KEEP_ENV);
  if Result = '' then Result:= TPath.Combine(TDLPaths.FrozenReleases, STORE);
end;

class function TDLCrashKeep.IsCase(const pExe: string; pExitCode: Integer): Boolean;
begin
  Result:= (pExitCode = ACCESS_VIOLATION) and StartsText('drag-lint', ExtractFileName(pExe));
end;

class function TDLCrashKeep.Keep(const pCase: TDLCrashCase): string;
begin
  if not IsCase(pCase.Exe, pCase.ExitCode) then Exit('');
  try
    Result:= SaveTo(Folder, pCase, TDLCrashLimits.Standard);
    Result:= if Result = '' then Format('this run has kept %d cases already, see %s', [MAX_PER_RUN, Folder]) else 'kept in ' + Result;
  except
    on E: Exception do Result:= 'NOT kept: ' + E.Message;  // the note is the report; the test goes on with the engine's own result
  end;
  Result:= Format('DLT.CrashKeep: %s ended with 0xC0000005; %s', [ExtractFileName(pCase.Exe), Result]) + sLineBreak;
  TDLTemp.Say(Result.TrimRight);
end;

{ The case folders of the store, oldest first: the name begins with the time. }
function CasesOf(const pFolder: string): TArray<string>;
begin
  Result:= TDirectory.GetDirectories(pFolder, CASE_MARK + '*');
  TArray.Sort<string>(Result);
end;

{ Of all testers together; two that end at the same moment may both see the oldest one: the second finds it gone. }
procedure MakeRoom(const pFolder: string; pCases: Integer);
begin
  var All: TArray<string>:= CasesOf(pFolder);
  for var I: Integer:= 0 to Length(All) - pCases do TDLTemp.DeleteTree(All[I], 1);
end;

function KeptByThisRun(const pFolder, pRunMark: string): Integer;
begin
  Result:= Length(TDirectory.GetDirectories(pFolder, CASE_MARK + '*' + pRunMark + '*'));
end;

{ The engine's folder first, then the other work folders of the run, newest first. A folder below one that is listed is left out. }
function WorkFolders(const pWorkDir: string): TArray<string>;
begin
  var Root: string:= IncludeTrailingPathDelimiter(TDLWorkDir.Root);
  var All: TArray<string>:= TDirectory.GetDirectories(Root);
  TArray.Sort<string>(All, TComparer<string>.Construct(
    function(const L, R: string): Integer
    begin
      Result:= TComparer<TDateTime>.Default.Compare(TDirectory.GetLastWriteTime(R), TDirectory.GetLastWriteTime(L));
    end));
  Result:= nil;
  if pWorkDir <> '' then
  begin
    var Own: string:= IncludeTrailingPathDelimiter(TPath.GetFullPath(pWorkDir));
    for var D: string in All do
      if StartsText(IncludeTrailingPathDelimiter(D), Own) then Result:= Result + [D];
  end;
  var First: TArray<string>:= Result;
  for var D: string in All do
    if not MatchText(D, First) then Result:= Result + [D];
end;

class function TDLCrashKeep.SaveTo(const pFolder: string; const pCase: TDLCrashCase; const pLimits: TDLCrashLimits): string;
begin
  TDirectory.CreateDirectory(pFolder);
  var RunMark: string:= Format('-p%d-', [GetCurrentProcessId]);
  if KeptByThisRun(pFolder, RunMark) >= pLimits.PerRun then Exit('');
  MakeRoom(pFolder, pLimits.Cases);
  Result:= TPath.Combine(pFolder, CASE_MARK + FormatDateTime('yyyymmdd-hhnnss-zzz', Now) + RunMark + TDLWorkDir.UniqueTag);
  TDirectory.CreateDirectory(Result);
  TFile.WriteAllText(TPath.Combine(Result, 'stdout.txt'), pCase.StdOut, TEncoding.UTF8);
  TFile.WriteAllText(TPath.Combine(Result, 'stderr.txt'), pCase.StdErr, TEncoding.UTF8);
  var Work: TWorkCopy:= TWorkCopy.Create(pLimits.Bytes);
  try
    for var D: string in WorkFolders(pCase.WorkDir) do Work.Take(D, TPath.Combine(TPath.Combine(Result, 'work'), ExtractFileName(D)));
    TFile.WriteAllText(TPath.Combine(Result, 'run.txt'), string.Join(sLineBreak, ['test: ' + CurrentTest, 'engine: ' + pCase.Exe,
      'command line: ' + pCase.CommandLine, 'working folder: ' + pCase.WorkDir, Format('exit code: %d (0x%.8x)', [pCase.ExitCode, Cardinal(pCase.ExitCode)]),
      'time: ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now), 'TEMP: ' + GetEnvironmentVariable('TEMP'), 'work folders of the run: ' + TDLWorkDir.Root, Work.Notes.Text]),  // dl-hyg:ok TEMP is a line of text in run.txt, no place to write
      TEncoding.UTF8);
  finally
    Work.Free;
  end;
end;

end.
