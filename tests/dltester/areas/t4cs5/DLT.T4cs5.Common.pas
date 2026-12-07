unit DLT.T4cs5.Common;

/// <summary>Shared helpers of the t4cs5 twins (DTEST4C slice 5, 1.69): the rename-family runners (run_rename_*.ps1) all index a small generated fixture, run `rename` from the fixture folder and compare edits or file bytes; this unit holds that shared plumbing.</summary>
/// <remarks>Every call spawns the engine (TT3.Go) with the folder the runner pushed into as the working folder. Rename fixtures do not compile, so the twins set DRAGLINT_RENAME_TEST_UNGATED for their own run and restore it afterwards.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process,
  DLT.T2c4.Common;

const
  /// <summary>The environment switch that lets rename run on fixtures that do not compile.</summary>
  S5_UNGATED = 'DRAGLINT_RENAME_TEST_UNGATED';

/// <summary>Sets an environment variable of this process and returns what it held before.</summary>
/// <param name="pName">Variable name.</param>
/// <param name="pValue">New value; empty removes the variable.</param>
/// <returns>The previous value (empty when it was not set).</returns>
function S5SetEnv(const pName, pValue: string): string;

/// <summary>Puts an environment variable back to a value S5SetEnv returned.</summary>
/// <param name="pName">Variable name.</param>
/// <param name="pSaved">The saved value; empty removes the variable.</param>
procedure S5RestoreEnv(const pName, pSaved: string);

/// <summary>Runs the engine with the given working folder.</summary>
/// <param name="pFx">The scratch fixture (its Cwd is set for the call).</param>
/// <param name="pCwd">Working folder of the child.</param>
/// <param name="pArgs">Engine arguments.</param>
/// <returns>Exit code and both streams (kept apart).</returns>
function S5Go(pFx: TC4Fx; const pCwd: string; const pArgs: array of string): TDLProcResult;

/// <summary>Writes raw bytes to a file, creating the folder.</summary>
/// <param name="pPath">Full path.</param>
/// <param name="pBytes">The bytes.</param>
procedure S5PutBytes(const pPath: string; const pBytes: TBytes);

/// <summary>The runner's Snapshot: every file of a folder as name=text, sorted by name, joined with a bar.</summary>
/// <param name="pDir">The folder.</param>
/// <param name="pRecurse">Walk subfolders too.</param>
/// <param name="pExts">When not empty, only files with one of these extensions (with the dot).</param>
/// <returns>The joined snapshot.</returns>
function S5Tree(const pDir: string; pRecurse: Boolean; const pExts: TArray<string>): string;

/// <summary>The runner's -cmatch: a CASE-SENSITIVE regex test (C4Rx is the case-insensitive -match).</summary>
/// <param name="pText">Subject.</param>
/// <param name="pPattern">Pattern.</param>
/// <returns>True when it matches.</returns>
function S5Cx(const pText, pPattern: string): Boolean;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  Winapi.Windows,
  DLT.T3s1.Common;

function S5Cx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

function S5SetEnv(const pName, pValue: string): string;
begin
  Result:= GetEnvironmentVariable(pName);
  if pValue = '' then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

procedure S5RestoreEnv(const pName, pSaved: string);
begin
  S5SetEnv(pName, pSaved);
end;

function S5Go(pFx: TC4Fx; const pCwd: string; const pArgs: array of string): TDLProcResult;
begin
  pFx.Cwd:= pCwd;
  Result:= TT3.Go(pFx, pArgs);
end;

procedure S5PutBytes(const pPath: string; const pBytes: TBytes);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TFile.WriteAllBytes(pPath, pBytes);
end;

function S5Tree(const pDir: string; pRecurse: Boolean; const pExts: TArray<string>): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*', (if pRecurse then TSearchOption.soAllDirectories else TSearchOption.soTopDirectoryOnly));
  TArray.Sort<string>(Files, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareStr(ExtractFileName(pA), ExtractFileName(pB));
      if Result = 0 then
        Result:= CompareStr(pA, pB);
    end));
  Result:= '';
  for var F: string in Files do
  begin
    if (Length(pExts) > 0) and not MatchStr(LowerCase(ExtractFileExt(F)), pExts) then
      Continue;
    var Body: string:= TEncoding.GetEncoding(1252).GetString(TFile.ReadAllBytes(F));  // dl:ok large-magic-number@fd23, magic-literal@fd23 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    Result:= Result + (if Result = '' then '' else '|') + ExtractFileName(F) + '=' + Body;
  end;
end;

end.
