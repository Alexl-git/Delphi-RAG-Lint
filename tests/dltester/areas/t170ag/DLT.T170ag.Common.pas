unit DLT.T170ag.Common;

/// <summary>Shared helpers of the t170ag twins (chunk 013, the run_cyclefix_* runners): text edits on LF-normalised fixture text,
/// first-matching-line lookup, and the platform-library guard of the runners that pass a real library DB.</summary>
/// <remarks>All helpers are pure string / file reads; scratch space comes from TC4Fx (TDLWorkDir), never a bare TEMP path.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>A fixture edit whose old text is missing.</summary>
  EAgFixture = class(Exception);

  /// <summary>Text helpers shared by the t170ag fixtures.</summary>
  TAg = class
  public
    /// <summary>Converts CRLF to LF (the edit patterns of the twins are LF).</summary>
    /// <param name="pText">Text.</param>
    /// <returns>The text with LF line ends.</returns>
    class function Lf(const pText: string): string;
    /// <summary>Replace-Once of the runners: the old text must occur (checked on LF text).</summary>
    /// <param name="pText">LF text.</param>
    /// <param name="pOld">Text to replace (LF).</param>
    /// <param name="pNew">Replacement (LF).</param>
    /// <returns>The edited text.</returns>
    /// <exception cref="EAgFixture">Raised (fixture edit: text not found) when pOld does not occur.</exception>
    class function Once(const pText, pOld, pNew: string): string;
    /// <summary>First line of the text that matches the regular expression (CR stripped), or ''.</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pPattern">Pattern matched against each line (case sensitive).</param>
    /// <returns>The line, or an empty string.</returns>
    class function Line(const pText, pPattern: string): string;
    /// <summary>Case-sensitive regular-expression match (the PowerShell -cmatch).</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pPattern">Pattern.</param>
    /// <returns>True when it matches anywhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>1-based line of the first line containing pMarker in a file (0 when none).</summary>
    /// <param name="pPath">File.</param>
    /// <param name="pMarker">Marker text.</param>
    /// <returns>The line number or 0.</returns>
    class function MarkerLine(const pPath, pMarker: string): Integer;
    /// <summary>Size and last-write stamp of a file as one comparable string (empty when absent).</summary>
    /// <param name="pPath">File.</param>
    /// <returns>The stamp.</returns>
    class function Stamp(const pPath: string): string;
    /// <summary>Get-LibStamp of the runners: name, size and UTC stamp of every library-*.sqlite beside the platform libraries.</summary>
    /// <returns>One comparable string.</returns>
    class function LibStamp: string;
  end;

const
  /// <summary>The platform library DB of Delphi 13 Win64 (read only; absent on a bare machine).</summary>
  AG_LIBRARY_WIN64 = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@3058 -- TESTCONVAG: the platform library location is a fixed machine path every runner of this family probes

implementation

uses
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions;

class function TAg.Lf(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10);
end;

class function TAg.Once(const pText, pOld, pNew: string): string;
begin
  if not pText.Contains(pOld) then
    raise EAgFixture.Create('fixture edit: text not found: ' + pOld);
  Result:= pText.Replace(pOld, pNew);
end;

class function TAg.Line(const pText, pPattern: string): string;
begin
  Result:= '';
  for var L: string in Lf(pText).Split([#10]) do
    if TRegEx.IsMatch(L, pPattern) then
      Exit(L.TrimRight([#13]));
end;

class function TAg.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

class function TAg.MarkerLine(const pPath, pMarker: string): Integer;
begin
  Result:= 0;
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath);
  for var K: Integer:= 0 to High(Lines) do
    if Lines[K].Contains(pMarker) then
      Exit(K + 1);
end;

class function TAg.LibStamp: string;
begin
  Result:= '';
  var Files: TArray<string>:= TDirectory.GetFiles('C:\Projects\.drag-lint', 'library-*.sqlite');  // dl:ok hardcoded-absolute-path@e5af -- TESTCONVAG: the platform library location is a fixed machine path every runner of this family probes
  TArray.Sort<string>(Files);
  for var F: string in Files do
    Result:= Result + TPath.GetFileName(F) + '=' + IntToStr(TFile.GetSize(F)) + '@' + FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(F)) + ' ';
end;

class function TAg.Stamp(const pPath: string): string;
begin
  Result:= '';
  if TFile.Exists(pPath) then
    Result:= IntToStr(TFile.GetSize(pPath)) + '/' + FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTime(pPath));
end;

end.
