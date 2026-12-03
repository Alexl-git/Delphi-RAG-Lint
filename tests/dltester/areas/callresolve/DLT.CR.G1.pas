unit DLT.CR.G1;

/// <summary>Private helpers of the DTEST1a group-1 callresolve twins (fixture folders, marker lines,
/// project indexing). Kept apart from DLT.CR so the shared unit stays untouched.</summary>
/// <remarks>Every call runs in-process through TDLEngine (route W); one Run at a time.</remarks>

interface

uses
  DLT.Engine;

type
  /// <summary>Static helpers for the group-1 callresolve twins.</summary>
  TG1 = class
  public
    /// <summary>Stages every file of a fixture folder into a fresh scratch work folder.</summary>
    /// <param name="pTag">Readable tag for the scratch folder.</param>
    /// <param name="pFolder">Folder under tests\callresolve\fixtures whose files are all copied.</param>
    /// <param name="pSrc">Out: the src folder inside the work folder.</param>
    /// <returns>The work folder (caller drops it with TDLWorkDir.Drop).</returns>
    class function StageFolder(const pTag, pFolder: string; out pSrc: string): string;
    /// <summary>Runs `index --project &lt;pDpr&gt; --db &lt;pDb&gt;`.</summary>
    /// <param name="pDpr">The .dpr project file.</param>
    /// <param name="pDb">Database path to create.</param>
    /// <param name="pWork">Working directory for the call.</param>
    /// <returns>The run result.</returns>
    class function IndexProject(const pDpr, pDb, pWork: string): TDLRunResult;
    /// <summary>1-based line of a source file whose text ends with '// ' + marker.</summary>
    /// <param name="pPath">Source file.</param>
    /// <param name="pMarker">Marker word (e.g. 'P1').</param>
    /// <returns>The line number, or -1 when absent.</returns>
    class function LineOfMarker(const pPath, pMarker: string): Integer;
    /// <summary>1-based line of a source file whose trimmed text equals a needle.</summary>
    /// <param name="pPath">Source file.</param>
    /// <param name="pNeedle">The exact trimmed line text.</param>
    /// <returns>The line number, or -1 when absent.</returns>
    class function LineOfTrimmed(const pPath, pNeedle: string): Integer;
    /// <summary>The lines of stdout+stderr that contain a text.</summary>
    /// <param name="pText">Captured output.</param>
    /// <param name="pNeedle">Substring to look for.</param>
    /// <returns>The matching lines.</returns>
    class function LinesWith(const pText, pNeedle: string): TArray<string>;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.WorkDir;

class function TG1.StageFolder(const pTag, pFolder: string; out pSrc: string): string;
begin
  Result:= TDLWorkDir.New(pTag);
  pSrc:= TPath.Combine(Result, 'src');
  TDirectory.CreateDirectory(pSrc);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\callresolve\fixtures\' + pFolder)) do
    TDLWorkDir.CopyInto(F, pSrc);
end;

class function TG1.IndexProject(const pDpr, pDb, pWork: string): TDLRunResult;
begin
  Result:= TDLEngine.Run(['index', '--project', pDpr, '--db', pDb], pWork);
end;

class function TG1.LineOfMarker(const pPath, pMarker: string): Integer;
begin
  Result:= -1;
  var Ls: TArray<string>:= TFile.ReadAllLines(pPath);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].EndsWith('// ' + pMarker) then
      Exit(I + 1);
end;

class function TG1.LineOfTrimmed(const pPath, pNeedle: string): Integer;
begin
  Result:= -1;
  var Ls: TArray<string>:= TFile.ReadAllLines(pPath);
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Trim = pNeedle then
      Exit(I + 1);
end;

class function TG1.LinesWith(const pText, pNeedle: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if L.Contains(pNeedle) then
      Result:= Result + [L];
end;

end.
