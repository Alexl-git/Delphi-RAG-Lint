unit DLT.T4ds4.Common;

/// <summary>Shared helpers of the DTEST4D slice 4 twins (area t4ds4): PowerShell -match semantics, JSON field reads, line-ending-exact file writes.</summary>
/// <remarks>Static helpers only; no state. Engine calls go through TT3 (DLT.T3s1.Common), scratch folders through TC4Fx (DLT.T2c4.Common).</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>Static helpers for the t4ds4 twins.</summary>
  TT4s4 = class
  public
    /// <summary>PowerShell -match: .NET regex, case-insensitive, unanchored.</summary>
    /// <param name="pText">Subject text.</param>
    /// <param name="pPattern">Regex pattern.</param>
    /// <returns>True when the pattern matches anywhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Multiline PowerShell -match with (?m) semantics (^ and $ per line), case-insensitive.</summary>
    /// <param name="pText">Subject text.</param>
    /// <param name="pPattern">Regex pattern.</param>
    /// <returns>True when the pattern matches anywhere.</returns>
    class function RxM(const pText, pPattern: string): Boolean;
    /// <summary>Writes ASCII text with CRLF line ends, creating the folder.</summary>
    /// <param name="pPath">Target file.</param>
    /// <param name="pText">Text; LF or CRLF.</param>
    class procedure Put(const pPath, pText: string);
    /// <summary>Text of a fixture file of this area (tests\dltester\areas\t4ds4\fixtures).</summary>
    /// <param name="pName">File name inside the fixtures folder.</param>
    /// <returns>The file text (ASCII).</returns>
    class function FixText(const pName: string): string;
    /// <summary>Whether the bytes start with the UTF-8 byte order mark EF BB BF.</summary>
    /// <param name="pBytes">File bytes.</param>
    /// <returns>True for a BOM.</returns>
    class function HasUtf8Bom(const pBytes: TBytes): Boolean;
    /// <summary>Number of bytes above 127.</summary>
    /// <param name="pBytes">File bytes.</param>
    /// <returns>The count.</returns>
    class function HighBytes(const pBytes: TBytes): Integer;
    /// <summary>Whether the text holds a character above 127.</summary>
    /// <param name="pText">Text.</param>
    /// <returns>True when any character is non-ASCII.</returns>
    class function HasNonAscii(const pText: string): Boolean;
  end;

implementation

uses
  System.IOUtils,
  DLT.Paths,
  System.RegularExpressions;

class function TT4s4.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT4s4.RxM(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase, roMultiLine]);
end;

class procedure TT4s4.Put(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TFile.WriteAllText(pPath, pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;


class function TT4s4.FixText(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4ds4\fixtures\' + pName), TEncoding.ASCII);
end;

const
  BOM_LEN = 3;
  BOM_0 = $EF;
  BOM_1 = $BB;
  BOM_2 = $BF;
  ASCII_MAX = 127;

class function TT4s4.HasUtf8Bom(const pBytes: TBytes): Boolean;
begin
  Result:= (Length(pBytes) >= BOM_LEN) and (pBytes[0] = BOM_0) and (pBytes[1] = BOM_1) and (pBytes[2] = BOM_2);
end;

class function TT4s4.HighBytes(const pBytes: TBytes): Integer;
begin
  Result:= 0;
  for var B: Byte in pBytes do
    if B > ASCII_MAX then
      Inc(Result);
end;

class function TT4s4.HasNonAscii(const pText: string): Boolean;
begin
  Result:= False;
  for var Ch: Char in pText do
    if Ord(Ch) > ASCII_MAX then
      Exit(True);
end;


end.
