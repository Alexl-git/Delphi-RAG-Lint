unit DLT.T2a2;

/// <summary>Shared helpers of the DTEST2a helper-2 twins (area t2a2): fixture text from line arrays, Latin-1 file
/// access, byte compare, regex tests with the case rules of the old PowerShell runners.</summary>
/// <remarks>Engine calls are made by the twins themselves (TDLEngine in-process, TFX.Document for the document verb).</remarks>

interface

uses
  System.SysUtils,
  DLT.Process;

type
  /// <summary>Static helpers for the t2a2 twins.</summary>
  TT2 = class
  public
    /// <summary>Runs index <pSrc> --db <pDb> in a SPAWNED engine (never in-process).</summary>
    /// <param name="pSrc">Folder to index.</param>
    /// <param name="pDb">Database path to create.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The process result.</returns>
    /// <exception cref="EInvalidOpException">No engine exe was found.</exception>
    /// <remarks>Why: the document verb (also spawned) reindexes and retries when the file moved under it; an in-process Run keeps the DB open and that reindex then fails (exit 1).</remarks>
    class function IndexProc(const pSrc, pDb, pWork: string): TDLProcResult;
    /// <summary>Joins lines with LF and a final LF (TDLWorkDir.WriteAsciiCrlf turns that into CRLF).</summary>
    /// <param name="pLines">The lines.</param>
    /// <returns>The text.</returns>
    class function Join(const pLines: array of string): string;
    /// <summary>Writes a file byte for byte as Latin-1 (a char above 127 becomes one byte).</summary>
    /// <param name="pPath">Target file.</param>
    /// <param name="pText">The text; every char must be below 256.</param>
    class procedure PutLatin1(const pPath, pText: string);
    /// <summary>Reads a whole file as Latin-1 (one char per byte).</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The text.</returns>
    class function GetLatin1(const pPath: string): string;
    /// <summary>Reads a whole file as bytes.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The bytes.</returns>
    class function Bytes(const pPath: string): TBytes;
    /// <summary>Compares two byte arrays.</summary>
    /// <param name="pA">First array.</param>
    /// <param name="pB">Second array.</param>
    /// <returns>True when length and content are equal.</returns>
    class function SameBytes(const pA, pB: TBytes): Boolean;
    /// <summary>Case-INsensitive regex test (the PowerShell -match default).</summary>
    /// <param name="pText">Text to search.</param>
    /// <param name="pPattern">Regex pattern.</param>
    /// <returns>True when the pattern matches somewhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Case-sensitive regex test (PowerShell -cmatch).</summary>
    /// <param name="pText">Text to search.</param>
    /// <param name="pPattern">Regex pattern.</param>
    /// <returns>True when the pattern matches somewhere.</returns>
    class function RxCs(const pText, pPattern: string): Boolean;
    /// <summary>Counts the non-overlapping regex matches (case-sensitive).</summary>
    /// <param name="pText">Text to search.</param>
    /// <param name="pPattern">Regex pattern.</param>
    /// <returns>The match count.</returns>
    class function CountRx(const pText, pPattern: string): Integer;
    /// <summary>Splits a text into lines on CRLF or LF.</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The lines, without line breaks.</returns>
    class function SplitLines(const pText: string): TArray<string>;
    /// <summary>1-based row of the first line containing a needle (ordinal, case-sensitive).</summary>
    /// <param name="pLines">The lines.</param>
    /// <param name="pNeedle">Text to find.</param>
    /// <returns>The row, or 0 when no line has it.</returns>
    class function RowOf(const pLines: TArray<string>; const pNeedle: string): Integer;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  LATIN1_CODEPAGE = 28591;

class function TT2.IndexProc(const pSrc, pDb, pWork: string): TDLProcResult;
const
  TIMEOUT_MS = 120000;
begin
  var Exe: string:= TDLPaths.EngineExe;
  if Exe = '' then
    raise EInvalidOpException.Create('engine exe not found (set DLTESTER_ENGINE_EXE or build src\cli)');
  Result:= TDLProcess.Run(Exe, ['index', pSrc, '--db', pDb], pWork, TIMEOUT_MS);
end;

class function TT2.Join(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + #10;
end;

class procedure TT2.PutLatin1(const pPath, pText: string);
begin
  TFile.WriteAllBytes(pPath, TEncoding.GetEncoding(LATIN1_CODEPAGE).GetBytes(pText));
end;

class function TT2.GetLatin1(const pPath: string): string;
begin
  Result:= TEncoding.GetEncoding(LATIN1_CODEPAGE).GetString(TFile.ReadAllBytes(pPath));
end;

class function TT2.Bytes(const pPath: string): TBytes;
begin
  Result:= TFile.ReadAllBytes(pPath);
end;

class function TT2.SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

class function TT2.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT2.RxCs(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

class function TT2.CountRx(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

class function TT2.SplitLines(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
end;

class function TT2.RowOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

end.
