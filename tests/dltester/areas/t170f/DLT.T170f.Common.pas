unit DLT.T170f.Common;

/// <summary>Shared helpers of the t170f twins (TESTCONVF, 1.70): one engine answer (exit code, stdout, stderr, parsed JSON) and a flat folder copy.</summary>
/// <remarks>Only the files and folders handed in are touched; no real database is opened. Category t170f.</remarks>

interface

uses
  System.JSON;

type
  /// <summary>A list that owns parsed JSON values.</summary>
  TD170fKeep = class
  strict private
    FItems: TArray<TJSONValue>;
  public
    /// <summary>Takes ownership of a value (nil ignored).</summary>
    /// <param name="pValue">The value.</param>
    procedure Add(pValue: TJSONValue);
    /// <summary>Frees every owned value.</summary>
    destructor Destroy; override;
  end;

  /// <summary>One engine answer: what the runners keep from `$raw = &amp; $Engine ... 2&gt;$err`.</summary>
  TD170fAns = record
    /// <summary>The exit code.</summary>
    Rc: Integer;
    /// <summary>The stdout text.</summary>
    Out: string;
    /// <summary>The stderr text.</summary>
    Err: string;
    /// <summary>The stdout parsed as one JSON value; nil when it is no JSON. Owned by the TD170fKeep passed to Ask.</summary>
    J: TJSONValue;
  end;

  /// <summary>Helpers of the t170f twins.</summary>
  TD170f = class
  public
    /// <summary>Runs the engine under test and parses its stdout as JSON.</summary>
    /// <param name="pArgs">The engine arguments.</param>
    /// <param name="pKeep">The list that takes ownership of the parsed JSON.</param>
    /// <returns>The answer.</returns>
    class function Ask(const pArgs: array of string; pKeep: TD170fKeep): TD170fAns;
    /// <summary>Copies the files of a folder (not its sub-folders) into another, creating it.</summary>
    /// <param name="pFrom">The source folder.</param>
    /// <param name="pTo">The destination folder.</param>
    class procedure CopyFiles(const pFrom, pTo: string);
    /// <summary>The string member of a JSON object, empty when absent.</summary>
    /// <param name="pObj">A JSON value (nil allowed).</param>
    /// <param name="pName">The member name.</param>
    /// <returns>The text.</returns>
    class function Str(pObj: TJSONValue; const pName: string): string;
    /// <summary>The array member of a JSON object, nil when absent.</summary>
    /// <param name="pObj">A JSON value (nil allowed).</param>
    /// <param name="pName">The member name.</param>
    /// <returns>The array or nil; owned by its parent.</returns>
    class function Arr(pObj: TJSONValue; const pName: string): TJSONArray;
    /// <summary>Whether a string array member contains a value.</summary>
    /// <param name="pObj">A JSON value (nil allowed).</param>
    /// <param name="pName">The member name.</param>
    /// <param name="pValue">The value.</param>
    /// <returns>True when present.</returns>
    class function ArrHas(pObj: TJSONValue; const pName, pValue: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;

procedure TD170fKeep.Add(pValue: TJSONValue);
begin
  if pValue <> nil then
    FItems:= FItems + [pValue];
end;

destructor TD170fKeep.Destroy;
begin
  for var V: TJSONValue in FItems do
    V.Free;
  inherited Destroy;
end;

class function TD170f.Ask(const pArgs: array of string; pKeep: TD170fKeep): TD170fAns;
begin
  var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, pArgs, '', CTimeoutMs);
  Result.Rc:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
  Result.J:= nil;
  if Trim(R.StdOut) <> '' then
  begin
    Result.J:= TJSONObject.ParseJSONValue(R.StdOut);
    pKeep.Add(Result.J);
  end;
end;

class procedure TD170f.CopyFiles(const pFrom, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
    TFile.Copy(F, TPath.Combine(pTo, ExtractFileName(F)), True);
end;

class function TD170f.Str(pObj: TJSONValue; const pName: string): string;
begin
  Result:= '';
  if pObj is TJSONObject then
    Result:= TJSONObject(pObj).GetValue<string>(pName, '');
end;

class function TD170f.Arr(pObj: TJSONValue; const pName: string): TJSONArray;
begin
  Result:= nil;
  if pObj is TJSONObject then
    Result:= TJSONObject(pObj).GetValue(pName) as TJSONArray;
end;

class function TD170f.ArrHas(pObj: TJSONValue; const pName, pValue: string): Boolean;
begin
  Result:= False;
  var A: TJSONArray:= Arr(pObj, pName);
  if A <> nil then
    for var I: TJSONValue in A do
      if I.Value = pValue then
        Exit(True);
end;

end.