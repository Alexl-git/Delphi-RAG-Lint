unit DLB.Tree;

/// <summary>Facts about the tree the battery counts in (register K41): where it is, its commit,
/// whether it is dirty, which runners are untracked, how many legacy .bat tests nothing reaches,
/// whether the rule catalogue and casts.castlib beside the exe match the tracked sources, and which
/// previous-release engine the old-vs-new runners compare against.</summary>
/// <remarks>Each routine prints nothing; DLB.Battery prints the lines.</remarks>

interface

uses
  System.Generics.Collections;

type
  /// <summary>git facts of the tree.</summary>
  TDLBGitFacts = record
    /// <summary>Short HEAD; '' when git is unavailable.</summary>
    Head: string;
    /// <summary>'clean', 'DIRTY (N entr(ies))', or '' when unknown.</summary>
    Dirty: string;
    /// <summary>Lower-cased repo-relative paths git tracks under tests\ (empty when git failed).</summary>
    Tracked: TArray<string>;
  end;

  /// <summary>Outcome of the old-engine resolution.</summary>
  TDLBOldEngine = record
    /// <summary>Full path of the previous-release engine; '' when none was found.</summary>
    Path: string;
    /// <summary>Non-empty when the resolution must stop the run (exit 2): the message to print.</summary>
    Refusal: string;
  end;

  /// <summary>Tree facts; stateless class functions.</summary>
  TDLBTree = class
  public
    /// <summary>The repo root: the first folder at or above pStart holding this driver's sources.</summary>
    /// <param name="pStart">Folder to start from.</param>
    /// <returns>Full path without a trailing backslash; '' when none.</returns>
    class function FindRepo(const pStart: string): string;
    /// <summary>Runs an exe and returns its stdout lines (stderr discarded).</summary>
    /// <param name="pExe">Executable (full path or on PATH).</param>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pWorkDir">Working folder.</param>
    /// <param name="pScratch">Folder for the capture file (deleted after).</param>
    /// <returns>Lines; nil when the exe is missing or fails to start.</returns>
    class function Capture(const pExe: string; const pArgs: array of string; const pWorkDir, pScratch: string): TArray<string>;
    /// <summary>HEAD, dirty state and the tracked tests\ files.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <param name="pScratch">Scratch folder for captures.</param>
    /// <returns>The facts; empty fields when git is unavailable.</returns>
    class function Git(const pRepo, pScratch: string): TDLBGitFacts;
    /// <summary>Legacy .bat tests under tests\: total and how many no runner drives.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <param name="pDark">Out: the count reached by nothing.</param>
    /// <returns>Total .bat files.</returns>
    class function LegacyBat(const pRepo: string; out pDark: Integer): Integer;
    /// <summary>The rule-catalogue folders beside the exes that are absent or hold no .scm.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>Relative folder names.</returns>
    class function MissingRules(const pRepo: string): TArray<string>;
    /// <summary>MISSING / DIFFERS / ORPHAN lines for the catalogue beside the exes vs rules\.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>One line per problem.</returns>
    class function StaleRules(const pRepo: string): TArray<string>;
    /// <summary>casts.castlib copies beside the exes that are missing or differ from docs\examples\convrules.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>Relative paths.</returns>
    class function StaleCast(const pRepo: string): TArray<string>;
    /// <summary>Deletes the work folders drag-lint-*-&lt;pid&gt; of one runner: a runner killed on its budget never cleans up itself.</summary>
    /// <param name="pPid">Process id of the runner.</param>
    /// <param name="pRoots">Temp folders to look in; '' or a missing one is skipped.</param>
    /// <param name="pLocked">Folders that could not be deleted, with the reason.</param>
    /// <returns>Number of folders deleted.</returns>
    class function RemoveRunnerTemp(pPid: Cardinal; const pRoots: TArray<string>; out pLocked: TArray<string>): Integer;
    /// <summary>Resolves DRAGLINT_OLD_EXE: explicit, else env, else the newest rel-* below the tree's version in C:\TEMP
    /// or TDLPaths.FrozenReleases.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <param name="pExplicit">--old-exe value or ''.</param>
    /// <returns>The path, or a refusal (inside the tree / byte-identical to the tree's engines / not found).</returns>
    class function OldEngine(const pRepo, pExplicit: string): TDLBOldEngine;
    /// <summary>Byte equality of two files (False when either is missing).</summary>
    /// <param name="pA">File.</param>
    /// <param name="pB">File.</param>
    /// <returns>Whether both exist with identical content.</returns>
    class function SameBytes(const pA, pB: string): Boolean;
    /// <summary>The relative folders of the rule catalogues beside the exes .</summary>
    /// <returns>src\cli\Win64\Debug\rules and third_party\dll-win64\rules.</returns>
    class function RulesDsts: TArray<string>;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLB.Spawn;

const
  CAPTURE_TIMEOUT_MS = 120000;
  REL_ROOT = 'C:\TEMP';

class function TDLBTree.FindRepo(const pStart: string): string;
begin
  var Dir: string:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(pStart));
  while Dir <> '' do
  begin
    if TFile.Exists(TPath.Combine(Dir, 'tests\dltester\battery\DLBattery.dpr')) then Exit(Dir);
    var Up: string:= ExtractFileDir(Dir);
    if SameText(Up, Dir) then Break;
    Dir:= Up;
  end;
  Result:= '';
end;

class function TDLBTree.Capture(const pExe: string; const pArgs: array of string; const pWorkDir, pScratch: string): TArray<string>;
begin
  Result:= nil;
  if TDLBChild.FindOnPath(pExe) = '' then Exit;
  var OutFile: string:= TPath.Combine(pScratch, Format('dlb-capture-%d-%s.txt', [GetCurrentProcessId,
    TGUID.NewGuid.ToString.Substring(1, 8)]));
  var C: TDLBChild:= TDLBChild.Create;
  try
    try
      C.Start(pExe, pArgs, pWorkDir, OutFile, '');
      if not C.Wait(CAPTURE_TIMEOUT_MS) then C.KillTree;
    except
      on EOSError do Exit(nil);
    end;
  finally
    C.Free;
  end;
  try
    if TFile.Exists(OutFile) then
    begin
      var L: TStringList:= TStringList.Create;
      try
        L.LoadFromFile(OutFile, TEncoding.UTF8);
        Result:= L.ToStringArray;
      finally
        L.Free;
      end;
    end;
  finally
    System.SysUtils.DeleteFile(OutFile); { False when it was never written: nothing to undo }
  end;
end;

class function TDLBTree.Git(const pRepo, pScratch: string): TDLBGitFacts;
begin
  Result:= Default(TDLBGitFacts);
  var Head: TArray<string>:= Capture('git.exe', ['rev-parse', '--short', 'HEAD'], pRepo, pScratch);
  if Length(Head) > 0 then Result.Head:= Trim(string.Join(sLineBreak, Head));
  var Porcelain: TArray<string>:= Capture('git.exe', ['status', '--porcelain'], pRepo, pScratch);
  if Length(Porcelain) > 0 then Result.Dirty:= Format('DIRTY (%d entr(ies))', [Length(Porcelain)])
  else Result.Dirty:= 'clean';
  var Files: TArray<string>:= Capture('git.exe', ['ls-files', '--', 'tests'], pRepo, pScratch);
  SetLength(Result.Tracked, Length(Files));
  for var I: Integer:= 0 to High(Files) do Result.Tracked[I]:= Files[I].ToLowerInvariant;
end;

class function TDLBTree.LegacyBat(const pRepo: string; out pDark: Integer): Integer;
begin
  var Bats: TArray<string>:= TDirectory.GetFiles(TPath.Combine(pRepo, 'tests'), '*.bat', TSearchOption.soAllDirectories);
  var Covered: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var Twin: string:= TPath.Combine(pRepo, 'tests\dltester\areas\t5cs2\DLT.T5cs2.LegacyCliFixtures.pas');
    if TFile.Exists(Twin) then
      for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(Twin), '''(T[A-Za-z0-9_]+)''') do
        Covered.AddOrSetValue(M.Groups[1].Value, True);
    pDark:= 0;
    for var B: string in Bats do
      if not Covered.ContainsKey(TPath.GetFileNameWithoutExtension(B)) then Inc(pDark);
    Result:= Length(Bats);
  finally
    Covered.Free;
  end;
end;

class function TDLBTree.RulesDsts: TArray<string>;
begin
  Result:= ['src\cli\Win64\Debug\rules', 'third_party\dll-win64\rules'];
end;

class function TDLBTree.MissingRules(const pRepo: string): TArray<string>;
begin
  Result:= nil;
  for var D: string in RulesDsts do
  begin
    var P: string:= TPath.Combine(pRepo, D);
    if (not TDirectory.Exists(P)) or (Length(TDirectory.GetFiles(P, '*.scm')) = 0) then Result:= Result + [D];
  end;
end;

class function TDLBTree.SameBytes(const pA, pB: string): Boolean;
begin
  if not (TFile.Exists(pA) and TFile.Exists(pB)) then Exit(False);
  var A: TBytes:= TFile.ReadAllBytes(pA);
  var B: TBytes:= TFile.ReadAllBytes(pB);
  Result:= (Length(A) = Length(B)) and ((Length(A) = 0) or CompareMem(@A[0], @B[0], Length(A)));
end;

function CatalogFiles(const pDir: string): TArray<string>;
begin
  Result:= TDirectory.GetFiles(pDir, '*.scm', TSearchOption.soAllDirectories) +
    TDirectory.GetFiles(pDir, '*.json', TSearchOption.soAllDirectories);
end;

class function TDLBTree.StaleRules(const pRepo: string): TArray<string>;
begin
  Result:= nil;
  if Length(MissingRules(pRepo)) > 0 then Exit;
  var Src: string:= TPath.Combine(pRepo, 'rules');
  if not TDirectory.Exists(Src) then Exit;
  for var D: string in RulesDsts do
  begin
    var Dst: string:= TPath.Combine(pRepo, D);
    for var F: string in CatalogFiles(Src) do
    begin
      var DstFile: string:= TPath.Combine(Dst, ExtractFileName(F));
      if not TFile.Exists(DstFile) then Result:= Result + [Format('%s: MISSING %s', [D, ExtractFileName(F)])]
      else if not SameBytes(F, DstFile) then Result:= Result + [Format('%s: DIFFERS %s', [D, ExtractFileName(F)])];
    end;
    for var F: string in CatalogFiles(Dst) do
      if not TFile.Exists(TPath.Combine(Src, ExtractFileName(F))) then
        Result:= Result + [Format('%s: ORPHAN %s (retired from rules\ but still beside the exe)', [D, ExtractFileName(F)])];
  end;
end;

class function TDLBTree.StaleCast(const pRepo: string): TArray<string>;
begin
  Result:= nil;
  var Src: string:= TPath.Combine(pRepo, 'docs\examples\convrules\casts.castlib');
  for var D: string in RulesDsts do
  begin
    var Rel: string:= TPath.Combine(ExtractFileDir(D), 'casts.castlib');
    if not SameBytes(TPath.Combine(pRepo, Rel), Src) then Result:= Result + [Rel];
  end;
end;

function ParseVersion(const pText: string; out pParts: TArray<Integer>): Boolean;
begin
  pParts:= nil;
  var M: TMatch:= TRegEx.Match(pText, '^(\d+)\.(\d+)\.(\d+)');
  Result:= M.Success;
  if Result then pParts:= [M.Groups[1].Value.ToInteger, M.Groups[2].Value.ToInteger, M.Groups[3].Value.ToInteger];
end;

function CompareVersion(const pA, pB: TArray<Integer>): Integer;
begin
  for var I: Integer:= 0 to 2 do
    if pA[I] <> pB[I] then Exit(pA[I] - pB[I]);
  Result:= 0;
end;

class function TDLBTree.RemoveRunnerTemp(pPid: Cardinal; const pRoots: TArray<string>; out pLocked: TArray<string>): Integer;
begin
  Result:= 0;
  pLocked:= nil;
  for var Root: string in pRoots do
  begin
    if (Root = '') or not TDirectory.Exists(Root) then Continue;
    for var D: string in TDirectory.GetDirectories(Root, Format('drag-lint-*-%d', [pPid])) do
      try
        TDirectory.Delete(D, True);
        Inc(Result);
      except
        on E: Exception do pLocked:= pLocked + [D + ' -- ' + E.Message];
      end;
  end;
end;

class function TDLBTree.OldEngine(const pRepo, pExplicit: string): TDLBOldEngine;
var
  Cur, Best, V: TArray<Integer>;
begin
  Result:= Default(TDLBOldEngine);
  var Cand: string:= pExplicit;
  if Cand = '' then Cand:= GetEnvironmentVariable('DRAGLINT_OLD_EXE');
  if Cand = '' then
  begin
    Cur:= [0, 0, 0];
    var Mf: string:= TPath.Combine(pRepo, 'src\core\DRagLint.Core.Model.pas');
    if TFile.Exists(Mf) then
    begin
      var M: TMatch:= TRegEx.Match(TFile.ReadAllText(Mf), 'DRAGLINT_VERSION\s*=\s*''(\d+\.\d+\.\d+)');
      if M.Success then ParseVersion(M.Groups[1].Value, Cur);
    end;
    Best:= [0, 0, 0];
    for var Root: string in [REL_ROOT, TDLPaths.FrozenReleases] do
    begin
      if not TDirectory.Exists(Root) then Continue;
      for var D: string in TDirectory.GetDirectories(Root, 'rel-*') do
      begin
        var Ver: string:= ExtractFileName(D).Substring(Length('rel-'));
        if not ParseVersion(Ver, V) then Continue;
        var Exe: string:= TPath.Combine(D, Format('drag-lint-v%s-win64\drag-lint.exe', [Ver]));
        if (CompareVersion(V, Cur) < 0) and (CompareVersion(V, Best) > 0) and TFile.Exists(Exe) then
        begin
          Cand:= Exe;
          Best:= V;
        end;
      end;
    end;
  end;
  if Cand = '' then Exit;
  if not TFile.Exists(Cand) then
  begin
    Result.Refusal:= 'DLBattery: DRAGLINT_OLD_EXE not found: ' + Cand;
    Exit;
  end;
  var Full: string:= TPath.GetFullPath(Cand);
  var Same: Boolean:= False;
  for var Rel: string in ['third_party\dll-win64\drag-lint.exe', 'src\cli\Win64\Debug\drag-lint.exe'] do
    if SameBytes(Full, TPath.Combine(pRepo, Rel)) then Same:= True;
  if Full.StartsWith(IncludeTrailingPathDelimiter(pRepo), True) or Same then
  begin
    Result.Refusal:= 'DLBattery: REFUSED -- DRAGLINT_OLD_EXE (' + Full + ') is the engine under test (inside the tree ' +
      'or byte-identical to the tree''s third_party\dll-win64 / src\cli\Win64\Debug engine). Use a frozen previous-release copy.';
    Exit;
  end;
  Result.Path:= Full;
end;

end.
