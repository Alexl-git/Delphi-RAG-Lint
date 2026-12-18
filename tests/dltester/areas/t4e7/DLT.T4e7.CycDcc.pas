unit DLT.T4e7.CycDcc;

/// <summary>Shared helpers of the cyclefix compile twins (run_cyclefix_r2_dcc / r2_inherited_dcc / r2_typedecl_dcc /
/// r1r2_compose_dcc / raisecast_dcc / r2_multiclass_dcc): copy a fixture tree, patch a source file, gated msbuild, run
/// the built program, plan with `cycles --plan` and read the result.</summary>
/// <remarks>Edit texts use the tilde as the line break (the fixtures contain none), so a runner's here-string maps onto
/// one Pascal literal; every file written is ASCII with CRLF line ends. Builds go through TT4e7.GatedBat (machine-wide
/// dcc gate). Engine calls are spawned processes (TDLPaths.EngineExe). Not thread-safe; one fixture at a time.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>Result of one msbuild.</summary>
  TCycBuild = record
    /// <summary>BUILD_EXITCODE=0 and no `error E` / `fatal F` line.</summary>
    Ok: Boolean;
    /// <summary>The distinct error lines joined with a bar.</summary>
    Errors: string;
  end;

  /// <summary>Result of one `cycles --plan`.</summary>
  TCycPlan = record
    /// <summary>The engine's exit code.</summary>
    Exit: Integer;
    /// <summary>The plan file written from stdout.</summary>
    FilePath: string;
    /// <summary>The plan text (stdout).</summary>
    Text: string;
  end;

  /// <summary>Static helpers; see the unit remarks.</summary>
  TCycDcc = class
  public
    /// <summary>What InvokeProgram returns when the build produced no exe.</summary>
    const NO_EXE = '<no exe>';
    /// <summary>The marker that a plan cut an edge by member hand-over.</summary>
    const HANDOVER = 'by **member hand-over through an extracted interface**';
    /// <summary>Maps the tilde of an edit text to a line feed.</summary>
    /// <param name="pText">Edit text.</param>
    /// <returns>The text with every tilde a line feed.</returns>
    class function Nl(const pText: string): string;
    /// <summary>Copies the .pas / .dpr / .dproj files of a folder (the runners' Copy-Tree).</summary>
    /// <param name="pFrom">Source folder.</param>
    /// <param name="pTo">Destination folder, created.</param>
    class procedure CopyTree(const pFrom, pTo: string);
    /// <summary>Writes an ASCII file with CRLF line ends (the runners' Set-Text).</summary>
    /// <param name="pPath">File.</param>
    /// <param name="pText">Text, any line ends.</param>
    class procedure SetText(const pPath, pText: string);
    /// <summary>Reads an ASCII file.</summary>
    /// <param name="pPath">File.</param>
    /// <returns>Its text.</returns>
    class function ReadText(const pPath: string): string;
    /// <summary>Replaces pOld by pNew in one file (tilde = line break), CRLF out (the runners' Edit-File).</summary>
    /// <param name="pPath">File.</param>
    /// <param name="pOld">Old text.</param>
    /// <param name="pNew">New text.</param>
    /// <returns>True when the file changed.</returns>
    class function EditFile(const pPath, pOld, pNew: string): Boolean;
    /// <summary>Like EditFile, but raises when the anchor is not found (the runners' Edit-Text).</summary>
    /// <param name="pPath">File.</param>
    /// <param name="pOld">Old text.</param>
    /// <param name="pNew">New text.</param>
    /// <exception cref="ET4e7">The anchor is not in the file.</exception>
    class procedure EditText(const pPath, pOld, pNew: string);
    /// <summary>Gated msbuild (Win64 Debug) of a project.</summary>
    /// <param name="pWork">Scratch folder for the .bat.</param>
    /// <param name="pDproj">The .dproj.</param>
    /// <returns>Ok and the error lines.</returns>
    class function Build(const pWork, pDproj: string): TCycBuild;
    /// <summary>Runs the built exe of a project in its own folder.</summary>
    /// <param name="pDproj">The .dproj.</param>
    /// <param name="pWithErr">Append `|stderr:` and the stderr (the raise-cast runner's shape).</param>
    /// <returns>stdout (and stderr), or NO_EXE.</returns>
    class function RunProgram(const pDproj: string; pWithErr: Boolean = False): string;
    /// <summary>Indexes a project into a DB (stdout/stderr dropped), cwd = the scratch folder.</summary>
    /// <param name="pWork">Scratch folder.</param>
    /// <param name="pDproj">The .dproj.</param>
    /// <param name="pDb">DB path.</param>
    /// <param name="pLib">--library-db argument, or '' for none given.</param>
    class procedure IndexProject(const pWork, pDproj, pDb, pLib: string);
    /// <summary>`cycles --plan` of an indexed project, stdout kept apart and written to a plan file.</summary>
    /// <param name="pWork">Scratch folder (cwd, plan file).</param>
    /// <param name="pDb">DB path.</param>
    /// <param name="pLib">--library-db argument.</param>
    /// <param name="pTag">Plan file tag.</param>
    /// <param name="pProject">--project argument or '' for none.</param>
    /// <returns>Exit, plan file, text.</returns>
    class function PlanOf(const pWork, pDb, pLib, pTag, pProject: string): TCycPlan;
    /// <summary>An engine call, cwd = the scratch folder, stdout only.</summary>
    /// <param name="pWork">Scratch folder.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>Exit code and stdout.</returns>
    class function Engine(const pWork: string; const pArgs: array of string): TDLProcResult;
    /// <summary>The text of a source with every `//` comment removed, lines joined with LF.</summary>
    /// <param name="pText">Source text.</param>
    /// <returns>The code without comments.</returns>
    class function NoComments(const pText: string): string;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

class function TCycDcc.Nl(const pText: string): string;
begin
  Result:= pText.Replace('~', #10);
end;

class procedure TCycDcc.CopyTree(const pFrom, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
  begin
    var Ext: string:= TPath.GetExtension(F);
    if SameText(Ext, '.pas') or SameText(Ext, '.dpr') or SameText(Ext, '.dproj') then
      TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
  end;
end;

class procedure TCycDcc.SetText(const pPath, pText: string);
begin
  TFile.WriteAllText(pPath, TRegEx.Replace(pText, '\r?\n', #13#10), TEncoding.ASCII);
end;

class function TCycDcc.ReadText(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ASCII);
end;

class function TCycDcc.EditFile(const pPath, pOld, pNew: string): Boolean;
begin
  var Old: string:= ReadText(pPath);
  var Edited: string:= Old.Replace(TRegEx.Replace(Nl(pOld), '\r?\n', #13#10), TRegEx.Replace(Nl(pNew), '\r?\n', #13#10));
  SetText(pPath, Edited);
  Result:= Edited <> Old;
end;

class procedure TCycDcc.EditText(const pPath, pOld, pNew: string);
begin
  var Old: string:= TRegEx.Replace(Nl(pOld), '\r?\n', #13#10);
  if not ReadText(pPath).Contains(Old) then
    raise ET4e7.Create('patch anchor not found in ' + pPath + ': ' + pOld);
  EditFile(pPath, pOld, pNew);
end;

class function TCycDcc.Build(const pWork, pDproj: string): TCycBuild;
begin
  var Dir: string:= TPath.GetDirectoryName(pDproj);
  var R: TDLProcResult:= TT4e7.GatedBat(pWork, 'build-' + TPath.GetFileName(Dir) + '.bat',
    ['cd /d "' + Dir + '"', 'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal "' + pDproj + '"']);
  var Text: string:= R.Both.Replace(#13#10, #10);
  var Errs: TStringList:= TStringList.Create;
  try
    for var M: TMatch in TRegEx.Matches(Text, '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$') do
      if Errs.IndexOf(M.Value.Trim) < 0 then
        Errs.Add(M.Value.Trim);
    Result.Ok:= C4Rx(Text, 'BUILD_EXITCODE=0') and (Errs.Count = 0);
    Result.Errors:= string.Join(' | ', Errs.ToStringArray);
  finally
    Errs.Free;
  end;
end;

class function TCycDcc.RunProgram(const pDproj: string; pWithErr: Boolean): string;
begin
  var Exe: string:= TPath.Combine(TPath.GetDirectoryName(pDproj), 'Win64\Debug\' + TPath.GetFileNameWithoutExtension(pDproj) + '.exe');
  if not TFile.Exists(Exe) then
    Exit(NO_EXE);
  var R: TDLProcResult:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe));
  Result:= R.StdOut;
  if pWithErr then
    Result:= Result + '|stderr:' + R.StdErr;
end;

class procedure TCycDcc.IndexProject(const pWork, pDproj, pDb, pLib: string);
begin
  var A: TArray<string>:= ['index', '--project', pDproj, '--db', pDb];
  if pLib <> '' then
    A:= A + ['--library-db', pLib];
  TDLProcess.Run(TDLPaths.EngineExe, A, pWork);
end;

class function TCycDcc.PlanOf(const pWork, pDb, pLib, pTag, pProject: string): TCycPlan;
begin
  var A: TArray<string>:= ['cycles'];
  if pProject <> '' then
    A:= A + ['--plan', '--project', pProject, '--db', pDb, '--library-db', pLib]
  else
    A:= A + ['--db', pDb, '--plan', '--library-db', pLib];
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, A, pWork);
  Result.Exit:= R.ExitCode;
  Result.Text:= R.StdOut;
  Result.FilePath:= TPath.Combine(pWork, 'plan-' + pTag + '.out');
  TFile.WriteAllText(Result.FilePath, R.StdOut);
end;

class function TCycDcc.Engine(const pWork: string; const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pWork);
end;

class function TCycDcc.NoComments(const pText: string): string;
begin
  var L: TArray<string>:= TT4e7.Lines(pText);
  for var I: Integer:= 0 to High(L) do
    L[I]:= TRegEx.Replace(L[I], '//.*$', '');
  Result:= string.Join(#10, L);
end;

end.
