unit DLT.T170r.Common;

/// <summary>Shared helpers of the t170r twins (TESTCONVR, 1.70): null-safe access to a parsed engine JSON answer (the runners' ConvertFrom-Json property
/// reads) and the engine text / JSON answers the runners compare.</summary>
/// <remarks>Only the answers handed in are read; nothing is written. Category t170r.</remarks>

interface

uses
  System.JSON;

type
  /// <summary>Null-safe reads of a parsed JSON value; a missing key reads as the empty / zero / false default, like a PowerShell property of $null.</summary>
  TJ170 = class
  public
    /// <summary>Parses an engine answer (stdout); an unparsable answer is nil, like the runners' try / catch around ConvertFrom-Json.</summary>
    /// <param name="pText">The answer text.</param>
    /// <returns>The parsed value; the caller frees it. Nil when the text is no JSON.</returns>
    class function Parse(const pText: string): TJSONValue;
    /// <summary>The value at a dotted path, or nil.</summary>
    /// <param name="pV">The root value, may be nil.</param>
    /// <param name="pPath">Dotted property path.</param>
    /// <returns>The value (owned by the root), nil when absent.</returns>
    class function At(pV: TJSONValue; const pPath: string): TJSONValue;
    /// <summary>The text of a value (a string as is, a number or boolean as its JSON text), empty when absent.</summary>
    /// <param name="pV">The root value, may be nil.</param>
    /// <param name="pPath">Dotted property path.</param>
    /// <returns>The text.</returns>
    class function Str(pV: TJSONValue; const pPath: string): string;
    /// <summary>The elements of an array value; empty when the value is absent or no array.</summary>
    /// <param name="pV">The root value, may be nil.</param>
    /// <param name="pPath">Dotted property path.</param>
    /// <returns>The element values (owned by the root).</returns>
    class function Items(pV: TJSONValue; const pPath: string): TArray<TJSONValue>;
    /// <summary>The property of every element of an array, joined with a comma (the runners' Names helper).</summary>
    /// <param name="pV">The root value, may be nil.</param>
    /// <param name="pPath">Path of the array.</param>
    /// <param name="pProp">Property of each element; empty joins the elements themselves.</param>
    /// <returns>The joined text.</returns>
    class function Names(pV: TJSONValue; const pPath, pProp: string): string;
    /// <summary>The leaf file name of a path text (the runners' Leaf helper); empty stays empty.</summary>
    /// <param name="pPath">A path.</param>
    /// <returns>The file name.</returns>
    class function Leaf(const pPath: string): string;
    /// <summary>Writes ASCII text with CRLF line ends, creating the folder first (the runners' WriteAnsi).</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pText">The text; LF or CRLF.</param>
    class procedure PutAscii(const pPath, pText: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir;

class function TJ170.Parse(const pText: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pText);
end;

class function TJ170.At(pV: TJSONValue; const pPath: string): TJSONValue;
begin
  Result:= nil;
  if pV = nil then
    Exit;
  if pPath = '' then
    Exit(pV);
  Result:= pV.FindValue(pPath);
end;

class function TJ170.Str(pV: TJSONValue; const pPath: string): string;
begin
  var V: TJSONValue:= At(pV, pPath);
  if V = nil then
    Exit('');
  if V is TJSONNull then
    Exit('');
  if V is TJSONString then
    Exit(TJSONString(V).Value);
  Result:= V.ToString;
end;

class function TJ170.Items(pV: TJSONValue; const pPath: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var V: TJSONValue:= At(pV, pPath);
  if V is TJSONArray then
    for var I: TJSONValue in TJSONArray(V) do
      Result:= Result + [I];
end;

class function TJ170.Names(pV: TJSONValue; const pPath, pProp: string): string;
begin
  var S: TArray<string>:= nil;
  for var I: TJSONValue in Items(pV, pPath) do
    S:= S + [Str(I, pProp)];
  Result:= string.Join(',', S);
end;

class function TJ170.Leaf(const pPath: string): string;
begin
  Result:= '';
  if pPath <> '' then
    Result:= ExtractFileName(pPath.Replace('/', '\'));
end;

class procedure TJ170.PutAscii(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFileDir(pPath));
  TDLWorkDir.WriteAsciiCrlf(pPath, pText);
end;

end.
