unit DLT.T3s5b.Common;

/// <summary>Shared helpers of the t3s5b twins (DTEST3 slice 5b, 1.67): the ONE scratch copy of the platform library DB per DLTester process (owner ruling 2026-12-05), a fixture edit list (the runners' New-Variant edits) and the W6 plan machinery of run_cyclefix_w6_rest / run_cyclefix_w6_more (Get-Plan, Invoke-FollowAndCycles, Test-Mechanical, Test-Refused).</summary>
/// <remarks>The real library DB is never given to an engine: TT3s5bLib.Path copies it once per process into a run-scoped folder (TDLWorkDir, under DLTESTER_TEMP), after a free-disk check, and the unit finalization deletes the copy (DeleteFile). Every engine call is a spawned hermetic engine (DLT.T3s1.Common TT3.Go); the follower runs in a pwsh child (DLT.T3s5.Common TT3s5.Follow). Nothing here runs dcc or msbuild.</remarks>

interface

uses
  System.SysUtils,
  DLT.T2c4.Common;

type
  /// <summary>The platform library DB and its once-per-process scratch copy.</summary>
  TT3s5bLib = class
  public
    /// <summary>The real library DB the runners default to (-LibraryDb); only ever copied, never given to an engine.</summary>
    /// <returns>Absolute path.</returns>
    class function Source: string;
    /// <summary>The runners' `Test-Path $LibraryDb` (they print SKIP and exit 0 without it).</summary>
    /// <returns>True when the source exists.</returns>
    class function Available: Boolean;
    /// <summary>The scratch copy: made on the first call of the process (free disk checked first), deleted at process end.</summary>
    /// <returns>Absolute path of the copy.</returns>
    /// <exception cref="EInOutError">Not enough free disk for the copy, or the library was being renewed for more than 30 minutes.</exception>
    /// <remarks>A library that is being renewed is waited for: the copy is one that nobody wrote into while it was made.</remarks>
    class function Path: string;
    /// <summary>Size in bytes of the source when the copy was made (run_cyclefix_r2 s0).</summary>
    /// <returns>The size; -1 before the copy.</returns>
    class function SourceSize: Int64;
    /// <summary>Size in bytes of a file without opening it.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The size; -1 when the file does not exist.</returns>
    class function SizeOf(const pPath: string): Int64;
  end;

  /// <summary>One fixture edit of the runners' New-Variant: (file, old, new); old '&lt;new&gt;' writes a new file.</summary>
  TEd = record
    /// <summary>File name inside the variant folder.</summary>
    FileName: string;
    /// <summary>Text to replace (every occurrence), or '&lt;new&gt;'.</summary>
    OldText: string;
    /// <summary>Replacement, or the new file's text.</summary>
    NewText: string;
  end;

  /// <summary>Fixture text helpers of the runners (Set-Text, Edit-File, New-Variant).</summary>
  TT3s5bTx = class
  public
    /// <summary>The runners' `-replace "`r?`n", "`r`n"`.</summary>
    /// <param name="pText">Text with LF or CRLF line ends.</param>
    /// <returns>The text with CRLF line ends.</returns>
    class function Crlf(const pText: string): string;
    /// <summary>Set-Text: writes ASCII with CRLF line ends.</summary>
    /// <param name="pPath">Absolute path.</param>
    /// <param name="pText">The text.</param>
    class procedure SetText(const pPath, pText: string);
    /// <summary>Edit-File: replaces every occurrence of pOld (CRLF-normalised) by pNew (CRLF-normalised).</summary>
    /// <param name="pPath">Absolute path.</param>
    /// <param name="pOld">Text to find; must be present.</param>
    /// <param name="pNew">Replacement.</param>
    /// <exception cref="EArgumentException">pOld is not in the file (the runners' "fixture edit: text not found").</exception>
    class procedure EditFile(const pPath, pOld, pNew: string);
    /// <summary>One edit of an edit list.</summary>
    /// <param name="pFile">File name.</param>
    /// <param name="pOld">Old text or '&lt;new&gt;'.</param>
    /// <param name="pNew">New text.</param>
    /// <returns>The edit.</returns>
    class function Ed(const pFile, pOld, pNew: string): TEd;
    /// <summary>New-Variant: copies the sources of pFrom into the scratch folder pTag and applies the edits.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pFrom">Absolute source folder.</param>
    /// <param name="pTag">Target folder name.</param>
    /// <param name="pEdits">The edits.</param>
    /// <param name="pDir">The variant folder.</param>
    /// <returns>True when every replacing edit changed its file.</returns>
    class function NewVariant(pFx: TC4Fx; const pFrom, pTag: string; const pEdits: TArray<TEd>; out pDir: string): Boolean;
    /// <summary>The bytes of a file decoded one byte per char (code page 28591).</summary>
    /// <param name="pBytes">The bytes.</param>
    /// <returns>The text.</returns>
    class function Latin1(const pBytes: TBytes): string;
  end;

  /// <summary>One W6 plan: the runners' Get-Plan result.</summary>
  TW6Plan = record
    /// <summary>Exit code of `cycles --plan`.</summary>
    ExitCode: Integer;
    /// <summary>The plan text (stdout).</summary>
    Text: string;
    /// <summary>Verdict of cycle 1 in the plan dump.</summary>
    Verdict: string;
    /// <summary>Refusal kinds of cycle 1, comma separated.</summary>
    Refusals: string;
    /// <summary>The case root (the edited fixture copy).</summary>
    Root: string;
    /// <summary>The file holding the plan text (the follower reads it).</summary>
    OutFile: string;
    /// <summary>Absolute path of the case's project file.</summary>
    Dproj: string;
    /// <summary>The runners' "[verdict / refusals]".</summary>
    /// <returns>The detail.</returns>
    function Detail: string;
    /// <summary>The runners' `($Pl.Refusals -split ',') -contains pKind`.</summary>
    /// <param name="pKind">Refusal kind.</param>
    /// <returns>True when listed.</returns>
    function HasKind(const pKind: string): Boolean;
  end;

  /// <summary>The runners' Invoke-FollowAndCycles result.</summary>
  TW6Run = record
    /// <summary>The runners' $LASTEXITCODE after it: the exit code of the final `cycles --db` (NOT of the follower).</summary>
    Follow: Integer;
    /// <summary>The follower's merged output, line ends as " | ".</summary>
    Text: string;
    /// <summary>stdout of `cycles --db` on the re-indexed result.</summary>
    Cycles: string;
  end;

  /// <summary>The W6 machinery bound to one scratch fixture, one recorder and the library copy.</summary>
  TW6 = class
  strict private
    FFx: TC4Fx;
    FRec: TC4Rec;
    FLib: string;
  public
    /// <summary>Binds the machinery.</summary>
    /// <param name="pFx">The scratch fixture (not owned).</param>
    /// <param name="pRec">The recorder (not owned).</param>
    /// <param name="pLib">The --library-db value (the scratch copy).</param>
    constructor Create(pFx: TC4Fx; pRec: TC4Rec; const pLib: string);
    /// <summary>The scratch fixture the machinery works in (for a script that runs the engine itself, e.g. w6_more na / rsv).</summary>
    /// <returns>The fixture (not owned).</returns>
    property Fx: TC4Fx read FFx;
    /// <summary>Get-Plan: copies tests\fixtures\cyclefix\pFixture, applies pEdit to the copy, indexes it, plans with the library copy.</summary>
    /// <param name="pFixture">Fixture folder name.</param>
    /// <param name="pDproj">Project file name.</param>
    /// <param name="pTag">Case tag (folder and file names).</param>
    /// <param name="pEdit">Edit of the case root, or nil.</param>
    /// <returns>The plan.</returns>
    function Plan(const pFixture, pDproj, pTag: string; const pEdit: TProc<string>): TW6Plan;
    /// <summary>Invoke-FollowAndCycles: follows cycle 1 of the plan, re-indexes, runs `cycles --db`.</summary>
    /// <param name="pPl">The plan.</param>
    /// <param name="pTag">Case tag.</param>
    /// <returns>The run.</returns>
    function FollowAndCycles(const pPl: TW6Plan; const pTag: string): TW6Run;
    /// <summary>Test-Mechanical: checks m0 (exit 0), m1 (no "refused: kind"), m2 (verdict mechanical).</summary>
    /// <param name="pTag">Check prefix.</param>
    /// <param name="pPl">The plan.</param>
    /// <param name="pKind">Refusal kind.</param>
    procedure Mechanical(const pTag: string; const pPl: TW6Plan; const pKind: string);
    /// <summary>Test-Refused: checks r0 (exit 0) and r1 (refused: kind, in text and dump).</summary>
    /// <param name="pTag">Check prefix.</param>
    /// <param name="pPl">The plan.</param>
    /// <param name="pKind">Refusal kind.</param>
    procedure Refused(const pTag: string; const pPl: TW6Plan; const pKind: string);
    /// <summary>The followed check of Test-Accepted / the c2 / c7 cases: "pTag followed (exit 0) and no cycle remains".</summary>
    /// <param name="pName">Full check name.</param>
    /// <param name="pRun">The run.</param>
    procedure FollowedCheck(const pName: string; const pRun: TW6Run);
  end;

  /// <summary>Base of a W6 twin script (run_cyclefix_w6_rest / w6_more): the machinery and the recorder; Execute runs one subclass in a fresh scratch fixture.</summary>
  TW6Script = class
  protected
    /// <summary>The machinery (owned by Execute).</summary>
    FW: TW6;
    /// <summary>The recorder (owned by the test fixture).</summary>
    FRec: TC4Rec;
  public
    /// <summary>Binds the script.</summary>
    /// <param name="pW">The machinery.</param>
    /// <param name="pRec">The recorder.</param>
    constructor Create(pW: TW6; pRec: TC4Rec); virtual;
    /// <summary>The runner's script body, check for check.</summary>
    procedure Run; virtual; abstract;
    /// <summary>Runs the script of this class: a TC4Fx scratch fixture, the library copy, a TW6 bound to both; frees them.</summary>
    /// <param name="pTag">Scratch tag.</param>
    /// <param name="pRec">The recorder (not owned).</param>
    class procedure Execute(const pTag: string; pRec: TC4Rec);
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.Diagnostics,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.T3s1.Common,
  DLT.T3s5.Common;

const
  /// <summary>The runners' -LibraryDb default.</summary>
  LibSource = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@9fce -- REVIEWED 2026-12-06 DTEST3: the runners -LibraryDb default; only copied into the run root (owner ruling 2026-12-05), never given to an engine
  /// <summary>Free disk the copy must leave behind (4 GiB).</summary>
  LibFreeMargin = Int64(4) shl 30;
  /// <summary>How long a copy waits for a library that is being renewed.</summary>
  LibWaitMs = 30 * 60 * 1000;
  LibLookMs = 2000;
  /// <summary>Drive number base of DiskFree (A = 1).</summary>
  DriveBase = 1;

var
  GLibCopy: string;
  GLibSize: Int64 = -1;

{ TT3s5bLib }

class function TT3s5bLib.Source: string;
begin
  Result:= LibSource;
end;

class function TT3s5bLib.Available: Boolean;
begin
  Result:= TFile.Exists(LibSource);
end;

class function TT3s5bLib.SizeOf(const pPath: string): Int64;
var
  SR: TSearchRec;
begin
  if FindFirst(pPath, faAnyFile, SR) <> 0 then
    Exit(-1);
  try
    Result:= SR.Size;
  finally
    System.SysUtils.FindClose(SR);
  end;
end;

{ size and time of a database and of its write-ahead log: the same before and after a copy when nobody wrote in between }
function StampOf(const pDb: string): string;
begin
  Result:= '';
  for var Name: string in [pDb, pDb + '-wal'] do
  begin
    var SR: TSearchRec;
    if FindFirst(Name, faAnyFile, SR) <> 0 then
      Continue;
    Result:= Result + Format('%s %d %d.%d;', [Name, SR.Size, SR.FindData.ftLastWriteTime.dwHighDateTime, SR.FindData.ftLastWriteTime.dwLowDateTime]);
    System.SysUtils.FindClose(SR);
  end;
end;

{ Copies until a copy is whole: a library that is being renewed is locked, or changes while it is read. }
procedure CopyWhole(const pSource, pDest: string);
begin
  var Clock: TStopwatch:= TStopwatch.StartNew;
  repeat
    var Before: string:= StampOf(pSource);
    var Why: string:= 'it changed while it was copied';
    if CopyFile(PChar(pSource), PChar(pDest), False) then
    begin
      if StampOf(pSource) = Before then
        Exit;
    end
    else
      Why:= SysErrorMessage(GetLastError);
    if Clock.ElapsedMilliseconds > LibWaitMs then
      raise EInOutError.CreateFmt('t3s5b: no whole copy of %s: %s', [pSource, Why]);
    TThread.Sleep(LibLookMs);
  until False;
end;

class function TT3s5bLib.Path: string;
begin
  if (GLibCopy <> '') and TFile.Exists(GLibCopy) then
    Exit(GLibCopy);
  var Size: Int64:= SizeOf(LibSource);
  var Dir: string:= TDLWorkDir.New('t3s5b-library');
  var Free: Int64:= DiskFree(Ord(UpCase(Dir[1])) - Ord('A') + DriveBase);
  if Free < Size + LibFreeMargin then
    raise EInOutError.CreateFmt('t3s5b: not enough free disk for the library copy in %s: need %d + %d bytes, free %d', [Dir, Size, LibFreeMargin, Free]);
  var Dest: string:= TPath.Combine(Dir, 'library-Win64.sqlite');
  CopyWhole(LibSource, Dest);
  GLibSize:= SizeOf(LibSource);
  GLibCopy:= Dest;
  Result:= Dest;
end;

class function TT3s5bLib.SourceSize: Int64;
begin
  Result:= GLibSize;
end;

{ TT3s5bTx }

class function TT3s5bTx.Crlf(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '\r?\n', #13#10);
end;

class procedure TT3s5bTx.SetText(const pPath, pText: string);
begin
  TFile.WriteAllText(pPath, Crlf(pText), TEncoding.ASCII);
end;

class procedure TT3s5bTx.EditFile(const pPath, pOld, pNew: string);
begin
  var T: string:= TT3s5.ReadText(pPath);
  var Old: string:= Crlf(pOld);
  if not T.Contains(Old) then
    raise EArgumentException.Create('fixture edit: text not found in ' + pPath + ': ' + pOld);
  SetText(pPath, T.Replace(Old, Crlf(pNew)));
end;

class function TT3s5bTx.Ed(const pFile, pOld, pNew: string): TEd;
begin
  Result.FileName:= pFile;
  Result.OldText:= pOld;
  Result.NewText:= pNew;
end;

class function TT3s5bTx.NewVariant(pFx: TC4Fx; const pFrom, pTag: string; const pEdits: TArray<TEd>; out pDir: string): Boolean;
begin
  pDir:= TT3s5.TreeFrom(pFx, pFrom, pTag, True);
  Result:= True;
  for var E: TEd in pEdits do
  begin
    var P: string:= TPath.Combine(pDir, E.FileName);
    if E.OldText = '<new>' then
    begin
      SetText(P, E.NewText);
      Continue;
    end;
    var T: string:= TT3s5.ReadText(P);
    var N: string:= T.Replace(Crlf(E.OldText), Crlf(E.NewText));
    if N = T then
      Result:= False;
    SetText(P, N);
  end;
end;

class function TT3s5bTx.Latin1(const pBytes: TBytes): string;
begin
  SetLength(Result, Length(pBytes));
  for var I: Integer:= 0 to High(pBytes) do
    Result[I + 1]:= Char(pBytes[I]);
end;

{ TW6Plan }

function TW6Plan.Detail: string;
begin
  Result:= '[' + Verdict + ' / ' + Refusals + ']';
end;

function TW6Plan.HasKind(const pKind: string): Boolean;
begin
  Result:= False;
  for var K: string in Refusals.Split([',']) do
    if SameText(K, pKind) then
      Exit(True);
end;

{ TW6 }

constructor TW6.Create(pFx: TC4Fx; pRec: TC4Rec; const pLib: string);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
  FLib:= pLib;
end;

function TW6.Plan(const pFixture, pDproj, pTag: string; const pEdit: TProc<string>): TW6Plan;
begin
  Result.Root:= TT3s5.Tree(FFx, 'tests\fixtures\cyclefix\' + pFixture, pTag, True);
  if Assigned(pEdit) then
    pEdit(Result.Root);
  Result.Dproj:= TPath.Combine(Result.Root, pDproj);
  TT3s5.IndexProject(FFx, Result.Dproj, FFx.P(pTag + '.sqlite'));
  var R: TCfRun:= TT3s5.RunCycles(FFx, FFx.P(pTag + '.sqlite'), 'plan-' + pTag, ['--plan', '--library-db', FLib]);
  Result.ExitCode:= R.ExitCode;
  Result.Text:= R.Text;
  Result.OutFile:= R.PlanFile;
  var C: TCfCycle:= R.Cycle(1);
  Result.Verdict:= C.Verdict;
  Result.Refusals:= C.Refusals;
end;

function TW6.FollowAndCycles(const pPl: TW6Plan; const pTag: string): TW6Run;
begin
  var Fo: TCfFollow:= TT3s5.Follow(FFx, pPl.OutFile, 1, '');
  Result.Text:= Fo.Text;
  var Db: string:= FFx.P('after-' + pTag + '.sqlite');
  TT3s5.IndexProject(FFx, pPl.Dproj, Db);
  var R: TDLProcResult:= TT3.Go(FFx, ['cycles', '--db', Db], True);
  Result.Follow:= R.ExitCode;
  Result.Cycles:= R.StdOut;
end;

procedure TW6.Mechanical(const pTag: string; const pPl: TW6Plan; const pKind: string);
begin
  FRec.Add(pTag + ' m0 planned (exit 0)', pPl.ExitCode = 0, 'exit=' + IntToStr(pPl.ExitCode));
  FRec.Add(pTag + ' m1 no refused: ' + pKind, not pPl.Text.Contains('refused: ' + pKind),
    TRegEx.Match(pPl.Text, '(?m)^.*refused: ' + pKind + '.*$', [roIgnoreCase]).Value);
  FRec.Add(pTag + ' m2 verdict mechanical', SameText(pPl.Verdict, 'mechanical'), pPl.Detail);
end;

procedure TW6.Refused(const pTag: string; const pPl: TW6Plan; const pKind: string);
begin
  FRec.Add(pTag + ' r0 planned (exit 0)', pPl.ExitCode = 0, 'exit=' + IntToStr(pPl.ExitCode));
  FRec.Add(pTag + ' r1 refused: ' + pKind, pPl.Text.Contains('refused: ' + pKind) and pPl.HasKind(pKind), pPl.Detail);
end;

procedure TW6.FollowedCheck(const pName: string; const pRun: TW6Run);
begin
  FRec.Add(pName, (pRun.Follow = 0) and pRun.Cycles.Contains('No circular unit dependencies found.'), pRun.Text.Trim);
end;

{ TW6Script }

constructor TW6Script.Create(pW: TW6; pRec: TC4Rec);
begin
  inherited Create;
  FW:= pW;
  FRec:= pRec;
end;

class procedure TW6Script.Execute(const pTag: string; pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create(pTag);
  try
    var W: TW6:= TW6.Create(Fx, pRec, TT3s5bLib.Path);
    try
      var Script: TW6Script:= Create(W, pRec);
      try
        Script.Run;
      finally
        Script.Free;
      end;
    finally
      W.Free;
    end;
  finally
    Fx.Free;
  end;
end;

initialization

finalization
  // DLT.Temp EndRun normally removed the run root (and the copy) already; this delete is for a run that skipped it
  if (GLibCopy <> '') and TFile.Exists(GLibCopy) and not System.SysUtils.DeleteFile(GLibCopy) then
    Writeln(ErrOutput, 't3s5b: library scratch copy NOT deleted: ' + GLibCopy);

end.
