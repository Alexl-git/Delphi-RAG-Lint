unit DLT.T4fs11.Common;

/// <summary>Shared helpers of the t4fs11 twins (DTEST4F slice 11, helper h3: the cyclefix / library-default runners): the platform library DBs and their once-per-process scratch copies, the library stamp of check z1, an engine copy with its own manifest, and the memberwrite-family variant / plan machinery (New-Variant + Get-VariantPlan of run_cyclefix_b1 / c1 / c7 / instmethod).</summary>
/// <remarks>The real library DBs are never given to an engine: TS11Lib.Path copies one platform once per process into a run-scoped folder (TDLWorkDir, under DLTESTER_TEMP) after a free-disk check, and the unit finalization deletes the copies. TS11Lib.Stamp only reads directory entries (size + mtime), exactly as the runners' Get-LibStamp. The platform libraries are named library-Win64-D13.sqlite / library-Win32-D13.sqlite since the D13 rename; the runners' -LibraryDb default (library-Win64.sqlite / library-Win32.sqlite) no longer exists on this machine, so a runner run without -LibraryDb SKIPs silently with exit 0 while the twin resolves the D13 name first and the legacy name second. Every engine call is a spawned process; nothing here runs dcc or msbuild.</remarks>

interface

uses
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.T3s5b.Common;

/// <summary>The runners' PowerShell -match: a regex search that ignores case (PowerShell's default).</summary>
/// <param name="pText">The text.</param>
/// <param name="pPattern">The pattern.</param>
/// <returns>True when the pattern matches somewhere in the text.</returns>
function PsMatch(const pText, pPattern: string): Boolean;


type
  /// <summary>The platform library DBs and their once-per-process scratch copies.</summary>
  TS11Lib = class
  public
    /// <summary>The real library DB of a platform: the D13-named file when present, else the runners' legacy default name.</summary>
    /// <param name="pWin64">True for Win64, false for Win32.</param>
    /// <returns>Absolute path (the legacy name when neither exists).</returns>
    class function Source(pWin64: Boolean): string;
    /// <summary>The runners' `Test-Path $LibraryDb`.</summary>
    /// <param name="pWin64">True for Win64, false for Win32.</param>
    /// <returns>True when the real library DB of the platform exists.</returns>
    class function Available(pWin64: Boolean): Boolean;
    /// <summary>The scratch copy of a platform library: made on the first call per platform, deleted at process end.</summary>
    /// <param name="pWin64">True for Win64, false for Win32.</param>
    /// <returns>Absolute path of the copy.</returns>
    /// <exception cref="EInOutError">Not enough free disk for the copy.</exception>
    class function Path(pWin64: Boolean): string;
    /// <summary>The runners' Get-LibStamp: name=size@mtime of every library-*.sqlite of the library folder, sorted by name; reads directory entries only.</summary>
    /// <returns>The stamp text.</returns>
    class function Stamp: string;
    /// <summary>Size in bytes of a file without opening it.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The size; -1 when the file does not exist.</returns>
    class function SizeOf(const pPath: string): Int64;
  end;

  /// <summary>A private copy of the engine (exe, dlls, castlibs, rules) with its own drag-lint.json beside it (the runner Get-HermeticEngine copy plus a manifest).</summary>
  TS11Engine = class
  public
    /// <summary>Copies the engine under test into a fresh run-scoped folder.</summary>
    /// <param name="pTag">Readable folder tag.</param>
    /// <returns>The folder (holding drag-lint.exe).</returns>
    class function Make(const pTag: string): string;
  end;

  /// <summary>One memberwrite-family variant: its folder and whether every edit changed its file.</summary>
  TS11Var = record
    /// <summary>The variant folder.</summary>
    Dir: string;
    /// <summary>True when every edit changed its file.</summary>
    Ok: Boolean;
  end;

  /// <summary>One planned variant: the runners' Get-VariantPlan hash.</summary>
  TS11Plan = record
    /// <summary>The variant edits applied, indexed (exit 0) and planned (exit 0).</summary>
    Ok: Boolean;
    /// <summary>stdout of `cycles --plan`.</summary>
    Text: string;
    /// <summary>The file holding the plan text (the follower reads it).</summary>
    OutFile: string;
    /// <summary>The variant's index DB.</summary>
    Db: string;
    /// <summary>The variant's project file.</summary>
    Dproj: string;
    /// <summary>The variant folder.</summary>
    Dir: string;
    /// <summary>True when the plan dump held a row for cycle 1.</summary>
    Found: Boolean;
    /// <summary>Verdict of cycle 1; '&lt;no dump&gt;' when none.</summary>
    Verdict: string;
    /// <summary>Refusal kinds of cycle 1, comma separated.</summary>
    Refusals: string;
    /// <summary>The runners' "[verdict / refusals]".</summary>
    /// <returns>The detail.</returns>
    function Detail: string;
    /// <summary>The runners' `($v.Dump.refusals -split ',') -contains kind`.</summary>
    /// <param name="pKind">Refusal kind.</param>
    /// <returns>True when listed.</returns>
    function HasKind(const pKind: string): Boolean;
  end;

  /// <summary>The runners' New-Variant / Get-VariantPlan over one scratch fixture and one library copy.</summary>
  TS11Mw = class
  strict private
    FFx: TC4Fx;
    FLib: string;
  public
    /// <summary>Binds the machinery.</summary>
    /// <param name="pFx">The scratch fixture (not owned).</param>
    /// <param name="pLib">The --library-db value (the scratch copy).</param>
    constructor Create(pFx: TC4Fx; const pLib: string);
    /// <summary>The --library-db value (the scratch copy).</summary>
    property Lib: string read FLib;
    /// <summary>New-Variant: a copy of the sources of pFrom in the folder pTag with the edits applied.</summary>
    /// <param name="pFrom">Absolute source folder.</param>
    /// <param name="pTag">Variant folder name.</param>
    /// <param name="pEdits">The edits (file, old, new).</param>
    /// <returns>The variant.</returns>
    function Variant(const pFrom, pTag: string; const pEdits: TArray<TEd>): TS11Var;
    /// <summary>Get-VariantPlan: indexes the variant's project file and plans it against the library copy; the plan dump of cycle 1 gives verdict / refusals.</summary>
    /// <param name="pV">The variant.</param>
    /// <param name="pTag">Tag of the DB and the plan files.</param>
    /// <returns>The plan.</returns>
    function Plan(const pV: TS11Var; const pTag: string): TS11Plan;
    /// <summary>The runners' Get-NewText: the new text of the edit that replaces line pLine in the plan text.</summary>
    /// <param name="pPlan">The plan text.</param>
    /// <param name="pLine">The line number.</param>
    /// <returns>The text, or ''.</returns>
    class function NewText(const pPlan: string; pLine: Integer): string;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.WorkDir,
  DLT.T3s5.Common,
  DLT.T3s1.Common;

const
  /// <summary>The platform library folder.</summary>
  LibDir = 'C:\Projects\.drag-lint';  // dl:ok hardcoded-absolute-path@11e2 -- REVIEWED 2026-12-09 DTEST4F: fixture text or an installed Firebird 4 the runner copies files FROM (read only), no filesystem operation on it
  /// <summary>Free disk a copy must leave behind (4 GiB).</summary>
  LibFreeMargin = Int64(4) shl 30;
  /// <summary>Drive number base of DiskFree (A = 1).</summary>
  DriveBase = 1;

var
  GCopy: array[Boolean] of string;

function PsMatch(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

{ TS11Lib }

class function TS11Lib.Source(pWin64: Boolean): string;
begin
  var Plat: string:= (if pWin64 then 'Win64' else 'Win32');
  Result:= TPath.Combine(LibDir, 'library-' + Plat + '-D13.sqlite');
  if not TFile.Exists(Result) then
    Result:= TPath.Combine(LibDir, 'library-' + Plat + '.sqlite');
end;

class function TS11Lib.Available(pWin64: Boolean): Boolean;
begin
  Result:= TFile.Exists(Source(pWin64));
end;

class function TS11Lib.Path(pWin64: Boolean): string;  // dl:ok boolean-flag-parameter@71ab -- REVIEWED 2026-12-09 DTEST4F: pWin64 names the platform (Win64 or Win32) the way the runners -LibraryDb defaults do; two routines would duplicate the copy logic
begin
  if (GCopy[pWin64] <> '') and TFile.Exists(GCopy[pWin64]) then
    Exit(GCopy[pWin64]);
  var Src: string:= Source(pWin64);
  var Size: Int64:= SizeOf(Src);
  var Dir: string:= TDLWorkDir.New('t4fs11-library');
  var Free: Int64:= DiskFree(Ord(UpCase(Dir[1])) - Ord('A') + DriveBase);
  if Free < Size + LibFreeMargin then
    raise EInOutError.CreateFmt('t4fs11: not enough free disk for the library copy in %s: need %d + %d bytes, free %d', [Dir, Size, LibFreeMargin, Free]);
  var Dest: string:= TPath.Combine(Dir, ExtractFileName(Src));
  TFile.Copy(Src, Dest, False);
  GCopy[pWin64]:= Dest;
  Result:= Dest;
end;

class function TS11Lib.Stamp: string;
begin
  var Names: TList<string>:= TList<string>.Create;
  try
    if TDirectory.Exists(LibDir) then
      for var F: string in TDirectory.GetFiles(LibDir, 'library-*.sqlite') do
        Names.Add(ExtractFileName(F));
    Names.Sort(TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareText(pA, pB);
      end));
    Result:= '';
    for var N: string in Names do
    begin
      var P: string:= TPath.Combine(LibDir, N);
      Result:= Result + (if Result = '' then '' else ' ') + N + '=' + IntToStr(SizeOf(P)) + '@' + FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', TFile.GetLastWriteTimeUtc(P));
    end;
  finally
    Names.Free;
  end;
end;

class function TS11Lib.SizeOf(const pPath: string): Int64;
var
  SR: TSearchRec;
begin
  if FindFirst(pPath, faAnyFile, SR) <> 0 then
    Exit(-1);
  try
    Result:= SR.Size;
  finally
    FindClose(SR);
  end;
end;

{ TS11Engine }

class function TS11Engine.Make(const pTag: string): string;
begin
  var Src: string:= ExcludeTrailingPathDelimiter(ExtractFileDir(TT3.Exe));
  Result:= TDLWorkDir.New(pTag);
  for var F: string in TDirectory.GetFiles(Src) do
  begin
    var N: string:= ExtractFileName(F);
    if SameText(N, 'drag-lint.exe') or SameText(ExtractFileExt(N), '.dll') or SameText(ExtractFileExt(N), '.castlib') then
      TFile.Copy(F, TPath.Combine(Result, N), True);
  end;
  var RulesSrc: string:= TPath.Combine(Src, 'rules');
  if TDirectory.Exists(RulesSrc) then
    for var F: string in TDirectory.GetFiles(RulesSrc, '*', TSearchOption.soAllDirectories) do
    begin
      var Dst: string:= TPath.Combine(TPath.Combine(Result, 'rules'), F.Substring(RulesSrc.Length + 1));
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
end;

{ TS11Plan }

function TS11Plan.Detail: string;
begin
  Result:= '[' + Verdict + ' / ' + Refusals + ']';
end;

function TS11Plan.HasKind(const pKind: string): Boolean;
begin
  Result:= False;
  for var K: string in Refusals.Split([',']) do
    if SameText(K, pKind) then
      Exit(True);
end;

{ TS11Mw }

constructor TS11Mw.Create(pFx: TC4Fx; const pLib: string);
begin
  inherited Create;
  FFx:= pFx;
  FLib:= pLib;
end;

function TS11Mw.Variant(const pFrom, pTag: string; const pEdits: TArray<TEd>): TS11Var;
begin
  Result.Ok:= TT3s5bTx.NewVariant(FFx, pFrom, pTag, pEdits, Result.Dir);
end;

function TS11Mw.Plan(const pV: TS11Var; const pTag: string): TS11Plan;
begin
  Result.Dir:= pV.Dir;
  Result.Dproj:= TDirectory.GetFiles(pV.Dir, '*.dproj')[0];
  Result.Db:= FFx.P(pTag + '.sqlite');
  var IxOk: Boolean:= TT3s5.IndexProject(FFx, Result.Dproj, Result.Db) = 0;
  var R: TCfRun:= TT3s5.RunCycles(FFx, Result.Db, 'plan-' + pTag, ['--plan', '--library-db', FLib]);
  Result.Ok:= pV.Ok and IxOk and (R.ExitCode = 0);
  Result.Text:= R.Text;
  Result.OutFile:= R.PlanFile;
  var C: TCfCycle:= R.Cycle(1);
  Result.Found:= C.Found;
  Result.Verdict:= (if C.Found then C.Verdict else '<no dump>');
  Result.Refusals:= (if C.Found then C.Refusals else '');
end;

class function TS11Mw.NewText(const pPlan: string; pLine: Integer): string;
begin
  var M: TMatch:= TRegEx.Match(pPlan, '(?s)Replace line ' + IntToStr(pLine) + '\. .*?New text:\r?\n```pascal\r?\n(.*?)\r?\n```');
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

initialization

finalization
  // DLT.Temp EndRun normally removed the run root (and the copies) already; this delete is for a run that skipped it
  for var Win64: Boolean:= False to True do
    if (GCopy[Win64] <> '') and TFile.Exists(GCopy[Win64]) and not DeleteFile(GCopy[Win64]) then
      Writeln(ErrOutput, 't4fs11: library scratch copy NOT deleted: ' + GCopy[Win64]);

end.
