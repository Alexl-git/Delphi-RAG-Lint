unit DLT.CR.G3Util;

/// <summary>Helpers shared by the group-3 callresolve twins (DTEST1a-2 helper 3): the
/// `query find-callers --resolved --json` reader and the unique-anchor line finder.</summary>
/// <remarks>Every call runs in-process through TDLEngine; one Run at a time.</remarks>

interface

type
  /// <summary>One row of `query find-callers --resolved --json`.</summary>
  TG3Caller = record
    /// <summary>caller_qname.</summary>
    CallerQName: string;
    /// <summary>file.</summary>
    FileName: string;
    /// <summary>confidence ('' when absent).</summary>
    Confidence: string;
    /// <summary>target_qname.</summary>
    TargetQName: string;
    /// <summary>mode ('' when absent).</summary>
    Mode: string;
    /// <summary>The SITE line (0 when absent).</summary>
    Line: Integer;
    /// <summary>The caller's declaration line (0 when absent).</summary>
    CallerLine: Integer;
  end;

  /// <summary>Static helpers for the group-3 twins.</summary>
  TG3 = class
  public
    /// <summary>Runs `query find-callers --name N --resolved --json --db D` and parses the array.</summary>
    /// <param name="pDb">Database path.</param>
    /// <param name="pWork">Working directory for the call.</param>
    /// <param name="pName">Bare member name.</param>
    /// <returns>The rows; empty when the output holds no JSON array.</returns>
    class function FindCallers(const pDb, pWork, pName: string): TArray<TG3Caller>;
    /// <summary>1-based number of the single line of a file that contains an anchor.</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pAnchor">Text the line must contain.</param>
    /// <returns>The line number.</returns>
    /// <exception cref="EInvalidOpException">The anchor matches zero or several lines -- a broken fixture, not a failed expectation.</exception>
    class function LineOf(const pPath, pAnchor: string): Integer;
    /// <summary>1-based number of the FIRST line that ends with a `// marker` comment.</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pMarker">Marker text after the `// `.</param>
    /// <returns>The line number, or -1 when no line ends with the marker.</returns>
    class function LineOfMarker(const pPath, pMarker: string): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine;

class function TG3.FindCallers(const pDb, pWork, pName: string): TArray<TG3Caller>;
begin
  Result:= nil;
  var Raw: string:= TDLEngine.Run(['query', 'find-callers', '--name', pName, '--resolved', '--json', '--db', pDb], pWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  if B < 0 then
    Exit;
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(B));
  try
    if Arr is TJSONArray then
      for var V: TJSONValue in TJSONArray(Arr) do
      begin
        var C: TG3Caller;
        C.CallerQName:= V.GetValue<string>('caller_qname', '');
        C.FileName:= V.GetValue<string>('file', '');
        C.Confidence:= V.GetValue<string>('confidence', '');
        C.TargetQName:= V.GetValue<string>('target_qname', '');
        C.Mode:= V.GetValue<string>('mode', '');
        C.Line:= V.GetValue<Integer>('line', 0);
        C.CallerLine:= V.GetValue<Integer>('caller_line', 0);
        Result:= Result + [C];
      end;
  finally
    Arr.Free;
  end;
end;

class function TG3.LineOf(const pPath, pAnchor: string): Integer;
begin
  Result:= 0;
  var N: Integer:= 0;
  var Lines: TArray<string>:= TFile.ReadAllText(pPath).Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains(pAnchor) then
    begin
      Inc(N);
      Result:= I + 1;
    end;
  if N <> 1 then
    raise EInvalidOpException.CreateFmt('fixture anchor ''%s'' matched %d lines in %s', [pAnchor, N, pPath]);
end;

class function TG3.LineOfMarker(const pPath, pMarker: string): Integer;
begin
  var Lines: TArray<string>:= TFile.ReadAllText(pPath).Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].TrimRight.EndsWith('// ' + pMarker) then
      Exit(I + 1);
  Result:= -1;
end;

end.
