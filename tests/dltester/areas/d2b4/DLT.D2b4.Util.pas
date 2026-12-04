unit DLT.D2b4.Util;

/// <summary>Helpers shared by the d2b4 twins (tests\autotest\run_doc*.ps1): stage a one-file fixture from
/// source lines, index it, run the spawned `document` verb, read doc blocks back.</summary>
/// <remarks>Builds on TD1 (DLT.Doc1.Util). Every `document` call is a SPAWNED engine process (the in-process
/// verb caches across --db). One call at a time.</remarks>

interface

type
  /// <summary>A staged one-unit fixture: work folder, source folder, unit file and database.</summary>
  TD4Fx = record
    /// <summary>Scratch work folder (drop with TDLWorkDir.Drop).</summary>
    Work: string;
    /// <summary>Folder holding the unit.</summary>
    Dir: string;
    /// <summary>The unit file.</summary>
    Pas: string;
    /// <summary>The database path.</summary>
    Db: string;
  end;

  /// <summary>Static helpers for the d2b4 twins.</summary>
  TD4 = class
  public
    /// <summary>Writes a unit under a fresh scratch folder and indexes it.</summary>
    /// <param name="pTag">Readable tag.</param>
    /// <param name="pUnit">Unit name (file name without .pas).</param>
    /// <param name="pLines">Source lines.</param>
    /// <param name="pSub">Sub folder name under the work folder ('' = the src folder).</param>
    /// <returns>The staged fixture.</returns>
    class function Stage(const pTag, pUnit: string; const pLines: array of string; const pSub: string = ''): TD4Fx;
    /// <summary>Adds one more unit file next to a staged fixture (no re-index).</summary>
    /// <param name="pFx">The fixture.</param>
    /// <param name="pUnit">Unit name.</param>
    /// <param name="pLines">Source lines.</param>
    class procedure AddUnit(const pFx: TD4Fx; const pUnit: string; const pLines: array of string);
    /// <summary>Incremental `index &lt;dir&gt; --db` of the fixture (also the mandatory re-index after an apply).</summary>
    /// <param name="pFx">The fixture.</param>
    /// <returns>The engine exit code.</returns>
    class function Reindex(const pFx: TD4Fx): Integer;
    /// <summary>Runs `document` (spawned) with extra arguments; the --db is added.</summary>
    /// <param name="pFx">The fixture.</param>
    /// <param name="pArgs">Arguments after `document`.</param>
    /// <param name="pExit">Out: the exit code.</param>
    /// <returns>Stdout.</returns>
    class function Doc(const pFx: TD4Fx; const pArgs: array of string; out pExit: Integer): string;
    /// <summary>Makes an empty fixture (work folder, src folder, database path); the caller writes the files.</summary>
    /// <param name="pTag">Readable tag.</param>
    /// <returns>The fixture; Pas is empty.</returns>
    class function NewFx(const pTag: string): TD4Fx;
    /// <summary>Writes one file of a fixture (7-bit ASCII, CRLF).</summary>
    /// <param name="pFx">The fixture.</param>
    /// <param name="pName">File name inside the src folder.</param>
    /// <param name="pLines">Source lines.</param>
    class procedure Put(const pFx: TD4Fx; const pName: string; const pLines: array of string);
    /// <summary>Runs index --project &lt;dpr&gt; --db.</summary>
    /// <param name="pFx">The fixture.</param>
    /// <param name="pDpr">Project file name inside the src folder.</param>
    /// <returns>The engine exit code.</returns>
    class function IndexProject(const pFx: TD4Fx; const pDpr: string): Integer;
    /// <summary>Runs any engine verb spawned in the fixture's src folder; stdout and stderr merged.</summary>
    /// <param name="pFx">The fixture.</param>
    /// <param name="pArgs">Full argument list after the exe.</param>
    /// <param name="pExit">Out: the exit code.</param>
    /// <returns>Stdout then stderr.</returns>
    class function Run(const pFx: TD4Fx; const pArgs: array of string; out pExit: Integer): string;
    /// <summary>The /// block directly above the nth line matching a pattern, with para tags removed.</summary>
    /// <param name="pText">File text.</param>
    /// <param name="pPattern">Declaration regex (case-insensitive).</param>
    /// <returns>The block joined with LF; '' when none.</returns>
    class function Block(const pText, pPattern: string): string;
    /// <summary>Number of non-overlapping occurrences of a substring.</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pSub">Substring.</param>
    /// <returns>The count.</returns>
    class function Count(const pText, pSub: string): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Doc1.Util;

class function TD4.Stage(const pTag, pUnit: string; const pLines: array of string; const pSub: string): TD4Fx;
begin
  var Src: string;
  Result.Work:= TD1.NewWork(pTag, Src);
  Result.Dir:= Src;
  if pSub <> '' then
  begin
    Result.Dir:= TPath.Combine(Result.Work, pSub);
    TDirectory.CreateDirectory(Result.Dir);
  end;
  Result.Pas:= TPath.Combine(Result.Dir, pUnit + '.pas');
  Result.Db:= TPath.Combine(Result.Work, pTag + '.sqlite');
  TD1.Put(Result.Pas, string.Join(#10, pLines) + #10);
  Reindex(Result);
end;

class procedure TD4.AddUnit(const pFx: TD4Fx; const pUnit: string; const pLines: array of string);
begin
  TD1.Put(TPath.Combine(pFx.Dir, pUnit + '.pas'), string.Join(#10, pLines) + #10);
end;

class function TD4.Reindex(const pFx: TD4Fx): Integer;
begin
  Result:= TD1.Spawn(['index', pFx.Dir, '--db', pFx.Db], pFx.Work).ExitCode;
end;

class function TD4.Doc(const pFx: TD4Fx; const pArgs: array of string; out pExit: Integer): string;
begin
  var A: TArray<string>:= ['document'];
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--db', pFx.Db];
  var R:= TD1.Spawn(A, pFx.Dir);
  pExit:= R.ExitCode;
  Result:= R.StdOut;
end;

class function TD4.NewFx(const pTag: string): TD4Fx;
begin
  var Src: string;
  Result.Work:= TD1.NewWork(pTag, Src);
  Result.Dir:= Src;
  Result.Pas:= '';
  Result.Db:= TPath.Combine(Result.Work, pTag + '.sqlite');
end;

class procedure TD4.Put(const pFx: TD4Fx; const pName: string; const pLines: array of string);
begin
  TD1.Put(TPath.Combine(pFx.Dir, pName), string.Join(#10, pLines) + #10);
end;

class function TD4.IndexProject(const pFx: TD4Fx; const pDpr: string): Integer;
begin
  Result:= TD1.Spawn(['index', '--project', TPath.Combine(pFx.Dir, pDpr), '--db', pFx.Db], pFx.Work).ExitCode;
end;

class function TD4.Run(const pFx: TD4Fx; const pArgs: array of string; out pExit: Integer): string;
begin
  var R:= TD1.Spawn(pArgs, pFx.Dir);
  pExit:= R.ExitCode;
  Result:= R.Both;
end;
class function TD4.Block(const pText, pPattern: string): string;
begin
  Result:= TD1.BlockAbove(TD1.Lines(pText), pPattern).Replace('<para>', '').Replace('</para>', '');
end;

class function TD4.Count(const pText, pSub: string): Integer;
begin
  Result:= 0;
  var P: Integer:= pText.IndexOf(pSub);
  while P >= 0 do
  begin
    Inc(Result);
    P:= pText.IndexOf(pSub, P + pSub.Length);
  end;
end;

end.
