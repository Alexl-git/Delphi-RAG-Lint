unit DLT.T4fS10.Common;

/// <summary>Shared helpers of the t4fS10 twins (DTEST4F slice S10, 1.68/1.69): runner-style ASCII fixture writes and engine calls.</summary>
/// <remarks>Pure helpers over files and the spawned private engine; every scratch path comes from a TC4Fx. Category t4fS10.</remarks>

interface

uses
  DLT.Process;

type
  /// <summary>Static helpers shared by the t4fS10 twins.</summary>
  TT4S10 = class
  public
    /// <summary>The runners' Write-Ascii: the lines joined by CRLF plus a final CRLF, 7-bit ASCII; creates the folder.</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pLines">The lines.</param>
    class procedure PutAscii(const pPath: string; const pLines: array of string);
    /// <summary>Runs the private engine (stdout and stderr captured apart).</summary>
    /// <param name="pArgs">The engine arguments.</param>
    /// <param name="pWorkDir">The child's working directory.</param>
    /// <returns>The process result.</returns>
    class function Eng(const pArgs: array of string; const pWorkDir: string): TDLProcResult;
    /// <summary>PowerShell -match: a case-INsensitive, unanchored regex test.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The regex.</param>
    /// <returns>True when the pattern matches anywhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>The runners' Sql helper: sql --json --limit 0 on pDb; rows are POSITIONAL, each value rendered as text ('' for null).</summary>
    /// <param name="pDb">A scratch DB.</param>
    /// <param name="pQuery">The query.</param>
    /// <param name="pWorkDir">The child's working directory.</param>
    /// <returns>The rows (empty when the output is not JSON).</returns>
    class function SqlRows(const pDb, pQuery, pWorkDir: string): TArray<TArray<string>>;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T4f.Common,
  DLT.T3s1.Common;

class procedure TT4S10.PutAscii(const pPath: string; const pLines: array of string);
begin
  var S: string:= '';
  for var L: string in pLines do S:= S + L + #13#10;
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TFile.WriteAllText(pPath, S, TEncoding.ASCII);
end;

class function TT4S10.Eng(const pArgs: array of string; const pWorkDir: string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TT3.Exe, pArgs, pWorkDir);
end;

class function TT4S10.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT4S10.SqlRows(const pDb, pQuery, pWorkDir: string): TArray<TArray<string>>;
begin
  Result:= nil;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Eng(['sql', '--query', pQuery, '--db', TT4fDb.Guard(pDb), '--json', '--limit', '0'], pWorkDir).StdOut);
  try
    if J is TJSONObject then
    begin
      var Rows: TJSONArray:= TJSONObject(J).GetValue('rows') as TJSONArray;
      if Rows <> nil then
        for var R: TJSONValue in Rows do
        begin
          var Row: TArray<string>:= nil;
          for var V: TJSONValue in TJSONArray(R) do Row:= Row + [if V is TJSONNull then '' else V.Value];
          Result:= Result + [Row];
        end;
    end;
  finally
    J.Free;
  end;
end;

end.
