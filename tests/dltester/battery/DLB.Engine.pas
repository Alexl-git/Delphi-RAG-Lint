unit DLB.Engine;

/// <summary>The engine folder a test run needs: the companions beside a build output, the staged copy of a worktree, a private copy without the machine's manifest.</summary>
/// <remarks>Port of tests\autotest\lib\EngineCompanions.ps1, CliBuildPaths.ps1 (Copy-TreeSitterDlls) and HermeticEngine.ps1 (-Root form). Stateless
/// class functions; not thread-safe against another process that writes the same folder.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>An engine folder cannot be made or used.</summary>
  EDLBEngine = class(Exception);

  /// <summary>Engine folder helpers.</summary>
  TDLBEngine = class
  public
    /// <summary>No modal error box in this process and its children: a missing DLL is an exit code, not a dialog that stalls a battery.</summary>
    class procedure NoErrorPopup; static;
    /// <summary>What an engine needs beside it and does not have.</summary>
    /// <param name="pExe">The engine.</param>
    /// <returns>Names (the exe itself, tree-sitter*.dll, sqlite3.dll); empty = runnable.</returns>
    class function MissingCompanions(const pExe: string): TArray<string>; static;
    /// <summary>Stages the companions of an engine home: tree-sitter*.dll, sqlite3.dll, casts.castlib and a mirror of rules\.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <param name="pDir">The folder of the exe; created when missing.</param>
    /// <exception cref="EDLBEngine">The repo holds no tree-sitter*.dll.</exception>
    /// <exception cref="EInOutError">A file that differs from its source is locked; an equal one is not touched, so it may be loaded.</exception>
    /// <remarks>Retired rule files are deleted from the mirror: one would load beside its replacement under the same rule id.</remarks>
    class procedure StageCompanions(const pRepo, pDir: string); static;
    /// <summary>StageCompanions, only when pExe is the build output of pRepo.</summary>
    /// <param name="pExe">The engine.</param>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>False when pExe is missing or is another engine; nothing is touched then.</returns>
    class function InitBuildOutput(const pExe, pRepo: string): Boolean; static;
    /// <summary>Copies the build output of pRepo into its own third_party\dll-win64 when that holds no engine, or, in a git worktree, one with other bytes.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <param name="pKeep">True = an engine that is there is never replaced.</param>
    /// <returns>Whether it staged.</returns>
    /// <remarks>In the main checkout (.git is a folder) an engine that is there is the deployed one and is never touched. A drag-lint.json is never copied.
    /// In a git worktree the tracked drag-lint.json beside the engine is replaced by one without projects, whatever the answer: it names the
    /// projects of the main checkout by absolute path, so a test engine beside it would open, and could write, the real databases. The tracked
    /// text is kept as DLB_TRACKED_MANIFEST and git is told to skip the file (undo: git update-index --no-skip-worktree).</remarks>
    class function StageDeployed(const pRepo: string; pKeep: Boolean): Boolean; static;
    /// <summary>The engine to test with: pExe itself, or a copy without the manifest when a drag-lint.json lies beside it.</summary>
    /// <param name="pExe">The engine asked for.</param>
    /// <param name="pRoot">Folder of this run; the copy goes to pRoot\hermetic-engine and dies with it.</param>
    /// <returns>Full path of the engine; a copy is always called drag-lint.exe and holds the bytes of pExe, whatever pExe is called.</returns>
    /// <exception cref="EDLBEngine">The copy is not there after copying.</exception>
    class function Hermetic(const pExe, pRoot: string): string; static;
    /// <summary>Whether an exe carries its EurekaLog options (resource ELDATA); one that was compiled with EurekaLog and lacks them shows a modal box at start.</summary>
    /// <param name="pExe">The exe.</param>
    /// <returns>True when the resource is there.</returns>
    class function HasEurekaLogOptions(const pExe: string): Boolean; static;
  end;

const
  /// <summary>The engine a tree builds, below the repo root.</summary>
  DLB_BUILT_ENGINE = 'src\cli\Win64\Debug\drag-lint.exe';
  /// <summary>The engine a tree deploys, below the repo root.</summary>
  DLB_DEPLOYED_ENGINE = 'third_party\dll-win64\drag-lint.exe';
  /// <summary>File name of every engine copy.</summary>
  DLB_ENGINE_NAME = 'drag-lint.exe';
  /// <summary>The tracked manifest of a worktree, below the repo root, once StageDeployed has put an empty one in its place.</summary>
  DLB_TRACKED_MANIFEST = 'third_party\dll-win64\drag-lint.json.tracked';

implementation

uses
  Winapi.Windows,
  System.StrUtils,
  System.IOUtils,
  DLB.Tree;

const
  SQLITE_SRC = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin64\sqlite3.dll';  // dl:ok hardcoded-absolute-path@075f -- REVIEWED 2026-12-24 PSINFRA26: a deliberate developer machine default of the test driver
  MANIFEST = 'drag-lint.json';
  NO_PROJECTS = '{"indexes":{"sections":[]}}';
  CASTLIB = 'casts.castlib';
  { folders beside the engine that belong to it: the rules, and the method formatter with parser DLLs of its own (2.12) }
  ENGINE_FOLDERS: array[0..1] of string = ('rules', 'yadf2');
  STAMP = '.sources';
  RULE_TEXTS: array[0..4] of string = ('builtin-symbols.txt', 'compiler-needs.tsv', 'enum-persist-sinks.txt', 'form-object-without-field.exempt.txt', 'rule-examples.jsonl');
  LOAD_AS_IMAGE_RESOURCE = $20; // LOAD_LIBRARY_AS_IMAGE_RESOURCE of libloaderapi.h; not in Winapi.Windows
  NO_POPUP = SEM_FAILCRITICALERRORS or SEM_NOGPFAULTERRORBOX or SEM_NOALIGNMENTFAULTEXCEPT or SEM_NOOPENFILEERRORBOX;

procedure SyncFile(const pSrc, pDst: string);
begin
  if TFile.Exists(pSrc) and not TDLBTree.SameBytes(pSrc, pDst) then TFile.Copy(pSrc, pDst, True);
end;

function IsRuleFile(const pName: string): Boolean;
begin
  Result:= MatchText(ExtractFileExt(pName), ['.scm', '.json']);
end;

procedure CopyTree(const pSrc, pDst: string);
begin
  TDirectory.CreateDirectory(pDst);
  for var F: string in TDirectory.GetFiles(pSrc) do TFile.Copy(F, TPath.Combine(pDst, ExtractFileName(F)), True);
  for var D: string in TDirectory.GetDirectories(pSrc) do CopyTree(D, TPath.Combine(pDst, ExtractFileName(D)));
end;

procedure CopyFolders(const pSrc, pDst: string);
begin
  for var Name: string in ENGINE_FOLDERS do
    if TDirectory.Exists(TPath.Combine(pSrc, Name)) then CopyTree(TPath.Combine(pSrc, Name), TPath.Combine(pDst, Name));
end;

class procedure TDLBEngine.NoErrorPopup;
begin
  SetErrorMode(SetErrorMode(NO_POPUP) or NO_POPUP);
end;

class function TDLBEngine.MissingCompanions(const pExe: string): TArray<string>;
begin
  if not TFile.Exists(pExe) then Exit(TArray<string>.Create('the exe itself'));
  Result:= nil;
  var Dir: string:= ExtractFileDir(TPath.GetFullPath(pExe));
  if Length(TDirectory.GetFiles(Dir, 'tree-sitter*.dll')) = 0 then Result:= Result + ['tree-sitter*.dll'];
  if not TFile.Exists(TPath.Combine(Dir, 'sqlite3.dll')) then Result:= Result + ['sqlite3.dll'];
end;

class procedure TDLBEngine.StageCompanions(const pRepo, pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  var DllDir: string:= TPath.Combine(pRepo, 'third_party\dll-win64');
  var Dlls: TArray<string>:= nil;
  if TDirectory.Exists(DllDir) then Dlls:= TDirectory.GetFiles(DllDir, 'tree-sitter*.dll');
  if Length(Dlls) = 0 then raise EDLBEngine.Create('no tree-sitter*.dll in ' + DllDir);
  for var F: string in Dlls do SyncFile(F, TPath.Combine(pDir, ExtractFileName(F)));
  SyncFile(SQLITE_SRC, TPath.Combine(pDir, 'sqlite3.dll'));
  SyncFile(TPath.Combine(pRepo, 'docs\examples\convrules\' + CASTLIB), TPath.Combine(pDir, CASTLIB));
  var Src: string:= TPath.Combine(pRepo, 'rules');
  if not TDirectory.Exists(Src) then Exit;
  var Dst: string:= TPath.Combine(pDir, 'rules');
  TDirectory.CreateDirectory(Dst);
  for var F: string in TDirectory.GetFiles(Dst) do
    if IsRuleFile(F) and not TFile.Exists(TPath.Combine(Src, ExtractFileName(F))) then TFile.Delete(F);  // dl:ok stat-gated-destructive@68ce -- REVIEWED 2026-12-24 PSINFRA26: scratch or build output of this run; a false stat only leaves a file that the next run replaces
  for var F: string in TDirectory.GetFiles(Src) do
    if IsRuleFile(F) or MatchText(ExtractFileName(F), RULE_TEXTS) then SyncFile(F, TPath.Combine(Dst, ExtractFileName(F)));
end;

class function TDLBEngine.InitBuildOutput(const pExe, pRepo: string): Boolean;
begin
  Result:= TFile.Exists(pExe) and SameText(ExtractFileDir(TPath.GetFullPath(pExe)),
    ExtractFileDir(TPath.GetFullPath(TPath.Combine(pRepo, DLB_BUILT_ENGINE))));
  if Result then StageCompanions(pRepo, ExtractFileDir(TPath.GetFullPath(pExe)));
end;

{ Puts a manifest without projects beside the engine of a worktree; the tracked text goes to DLB_TRACKED_MANIFEST. }
procedure IsolateManifest(const pRepo: string);
begin
  var Beside: string:= TPath.Combine(ExtractFileDir(TPath.Combine(pRepo, DLB_DEPLOYED_ENGINE)), MANIFEST);
  if not TFile.Exists(Beside) then Exit;
  var Bytes: TBytes:= TFile.ReadAllBytes(Beside);
  if SameStr(TEncoding.UTF8.GetString(Bytes), NO_PROJECTS) then Exit;
  TFile.WriteAllBytes(TPath.Combine(pRepo, DLB_TRACKED_MANIFEST), Bytes);
  TFile.WriteAllText(Beside, NO_PROJECTS, TEncoding.ASCII);
  TDLBTree.Capture('git.exe', ['update-index', '--skip-worktree', '--', 'third_party/dll-win64/' + MANIFEST], pRepo, ExtractFileDir(Beside));
end;

class function TDLBEngine.StageDeployed(const pRepo: string; pKeep: Boolean): Boolean;  // dl:ok boolean-flag-parameter@6481 -- REVIEWED 2026-12-24 SELFLZ26: a fact of the one caller (interactive shard, killed shard, EurekaLog, keep the exe, strict), not a mode of the code
begin
  var Built: string:= TPath.Combine(pRepo, DLB_BUILT_ENGINE);
  var Dst: string:= TPath.Combine(pRepo, DLB_DEPLOYED_ENGINE);
  if not TFile.Exists(Built) then Exit(False);
  var IsWorktree: Boolean:= TFile.Exists(TPath.Combine(pRepo, '.git'));
  if IsWorktree then IsolateManifest(pRepo);
  var StampThere: Boolean:= TFile.Exists(Dst + STAMP) or not TFile.Exists(Built + STAMP);
  if TFile.Exists(Dst) and (pKeep or not IsWorktree or (StampThere and TDLBTree.SameBytes(Built, Dst))) then Exit(False);
  var DstDir: string:= ExtractFileDir(Dst);
  TDirectory.CreateDirectory(DstDir);
  for var F: string in TDirectory.GetFiles(ExtractFileDir(Built)) do
    if MatchText(ExtractFileExt(F), ['.exe', '.dll', '.sources']) or SameText(ExtractFileName(F), CASTLIB) then
      TFile.Copy(F, TPath.Combine(DstDir, ExtractFileName(F)), True);
  CopyFolders(ExtractFileDir(Built), DstDir);
  Result:= True;
end;

class function TDLBEngine.Hermetic(const pExe, pRoot: string): string;
begin
  var Src: string:= TPath.GetFullPath(pExe);
  var Dir: string:= ExtractFileDir(Src);
  if not TFile.Exists(TPath.Combine(Dir, MANIFEST)) then Exit(Src);
  var Own: string:= TPath.Combine(pRoot, 'hermetic-engine');
  Result:= TPath.Combine(Own, DLB_ENGINE_NAME);
  TDirectory.CreateDirectory(Own);
  for var F: string in TDirectory.GetFiles(Dir) do
    if MatchText(ExtractFileExt(F), ['.exe', '.dll', '.castlib']) and not ContainsText(ExtractFileName(F), '.bak') then
      TFile.Copy(F, TPath.Combine(Own, ExtractFileName(F)), True);
  CopyFolders(Dir, Own);
  if not SameText(ExtractFileName(Src), DLB_ENGINE_NAME) then TFile.Copy(Src, Result, True);
  if not TFile.Exists(Result) then raise EDLBEngine.CreateFmt('no engine copy at %s (made from %s)', [Result, Src]);
end;

class function TDLBEngine.HasEurekaLogOptions(const pExe: string): Boolean;
begin
  var H: HMODULE:= LoadLibraryEx(PChar(pExe), 0, LOAD_LIBRARY_AS_DATAFILE or LOAD_AS_IMAGE_RESOURCE);
  if H = 0 then Exit(False);
  try
    Result:= FindResource(H, 'ELDATA', RT_RCDATA) <> 0;
  finally
    FreeLibrary(H);
  end;
end;

end.
