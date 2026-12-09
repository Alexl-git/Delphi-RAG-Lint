unit DLT.T4fs12.H2Common;

/// <summary>Shared helpers of the t4fs12 helper-2 twins (the library-resolve runners and their neighbours): PowerShell-shaped text helpers, a private engine copy that carries its own drag-lint.json, the xtyped library/app fixture layout, engine runs with merged or stdout-only text, positional `sql --json` reads and the schema_meta edits of a scratch library DB.</summary>
/// <remarks>No state. Every function is pure except the ones that write into a folder the caller owns (NewEngine, XtLayout, SetMeta). Scratch folders come from TDLWorkDir (deleted at the end of the fixture). Category t4fs12.</remarks>

interface

uses
  System.SysUtils,
  System.JSON;

type
  /// <summary>Folders of one xtyped library/app fixture run.</summary>
  TH12Layout = record
    /// <summary>Run root.</summary>
    Root: string;
    /// <summary>Engine copy folder.</summary>
    Eng: string;
    /// <summary>Output (index DB) folder.</summary>
    Out: string;
    /// <summary>Library source folder (xt_lib.pas).</summary>
    Lib: string;
    /// <summary>App source folder (xt_app.pas, xt_app2.pas, App.dpr).</summary>
    App: string;
    /// <summary>Neutral working folder for engine runs.</summary>
    Cwd: string;
  end;

  /// <summary>PowerShell-shaped helpers used by the helper-2 twins of slice 12.</summary>
  TH12 = class
  public
    /// <summary>Splits text into lines like PowerShell's -split on a line feed (a trailing CR is dropped from each line).</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The lines.</returns>
    class function Lines(const pText: string): TArray<string>;
    /// <summary>PowerShell -match: a case-insensitive regular-expression search.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>True when the pattern matches somewhere.</returns>
    class function Match(const pText, pPattern: string): Boolean;
    /// <summary>Number of matches of a case-sensitive pattern (the runners' [regex]::Matches count).</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>The count.</returns>
    class function Cnt(const pText, pPattern: string): Integer;
    /// <summary>Copies the engine exe, its DLLs and its rules folder into pDir and optionally writes a drag-lint.json there (the runners' hermetic engine copy).</summary>
    /// <param name="pSrcExe">The engine exe to copy.</param>
    /// <param name="pDir">Destination folder (created).</param>
    /// <param name="pManifest">Manifest JSON text; '' writes none.</param>
    /// <returns>The path of the copied drag-lint.exe.</returns>
    class function NewEngine(const pSrcExe, pDir, pManifest: string): string;
    /// <summary>Makes the run root with engine, out, lib, app and neutral cwd folders, copies the xtyped fixture units and writes App.dpr.</summary>
    /// <param name="pTag">Readable tag of the run root.</param>
    /// <returns>The folders.</returns>
    class function XtLayout(const pTag: string): TH12Layout;
    /// <summary>Writes 7-bit ASCII text with CRLF line ends.</summary>
    /// <param name="pPath">Target file.</param>
    /// <param name="pText">The text (LF or CRLF).</param>
    class procedure Ascii(const pPath, pText: string);
    /// <summary>Spawns an engine and merges stdout and stderr (the runners' 2&gt;&amp;1 | Out-String).</summary>
    /// <param name="pExe">The engine.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pCwd">Working folder.</param>
    /// <param name="pCode">Receives the exit code.</param>
    /// <returns>stdout followed by stderr.</returns>
    class function Both(const pExe: string; const pArgs: array of string; const pCwd: string; out pCode: Integer): string;
    /// <summary>Spawns an engine and returns stdout only (the runners' 2&gt;$null).</summary>
    /// <param name="pExe">The engine.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pCwd">Working folder.</param>
    /// <returns>stdout.</returns>
    class function Out(const pExe: string; const pArgs: array of string; const pCwd: string): string;
    /// <summary>Parses the text between the first '{' and the last '}' (ConvertFrom-Json of the substring from the first brace).</summary>
    /// <param name="pText">Engine output.</param>
    /// <returns>The parsed value or nil; the caller owns it.</returns>
    class function JsonOf(const pText: string): TJSONValue;
    /// <summary>A JSON member as text ('' when absent or null).</summary>
    /// <param name="pJ">Parent object (may be nil).</param>
    /// <param name="pKey">Member name.</param>
    /// <returns>The text.</returns>
    class function Str(pJ: TJSONValue; const pKey: string): string;
    /// <summary>A JSON member as an integer (0 when absent).</summary>
    /// <param name="pJ">Parent object (may be nil).</param>
    /// <param name="pKey">Member name.</param>
    /// <returns>The number.</returns>
    class function Int(pJ: TJSONValue; const pKey: string): Int64;
    /// <summary>The runners' Q helper: `sql --db --json --limit 5000 --query` and the positional rows as text cells (JSON null becomes an empty cell).</summary>
    /// <param name="pExe">The engine.</param>
    /// <param name="pDb">The DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <param name="pCwd">Working folder.</param>
    /// <returns>The rows; empty when the output is not JSON.</returns>
    class function Rows(const pExe, pDb, pQuery, pCwd: string): TArray<TArray<string>>;
    /// <summary>The first cell of the first row as a number, the shape of (Q ...)[0][0] in a numeric comparison.</summary>
    /// <param name="pExe">The engine.</param>
    /// <param name="pDb">The DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <param name="pCwd">Working folder.</param>
    /// <returns>The number, or -1 when there is no row (PowerShell $null never equals or exceeds a number).</returns>
    class function Num(const pExe, pDb, pQuery, pCwd: string): Int64;
    /// <summary>The runners' Meta helper: a schema_meta value, '' when the row is absent.</summary>
    /// <param name="pExe">The engine.</param>
    /// <param name="pDb">The DB.</param>
    /// <param name="pKey">The key.</param>
    /// <param name="pCwd">Working folder.</param>
    /// <returns>The value.</returns>
    class function Meta(const pExe, pDb, pKey, pCwd: string): string;
    /// <summary>Runs one SQL statement against a scratch SQLite DB (the runners' DlSqlite Exec).</summary>
    /// <param name="pDb">The scratch DB (never a real DB).</param>
    /// <param name="pSql">The statement.</param>
    class procedure Exec(const pDb, pSql: string);
    /// <summary>Runs one SQL statement with a single text parameter :v against a scratch SQLite DB.</summary>
    /// <param name="pDb">The scratch DB (never a real DB).</param>
    /// <param name="pSql">The statement using :v.</param>
    /// <param name="pValue">The value bound to :v.</param>
    class procedure ExecValue(const pDb, pSql, pValue: string);
    /// <summary>The first cell of a query against a scratch SQLite DB as text (the runners' DlSqlite Scalar).</summary>
    /// <param name="pDb">The scratch DB (never a real DB).</param>
    /// <param name="pSql">The SELECT.</param>
    /// <returns>The cell text.</returns>
    class function Scalar(const pDb, pSql: string): string;
  end;

implementation

uses
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  SqlLimit = '5000';
  XtDpr = 'program App;'#10#10'uses'#10'  xt_app in ''xt_app.pas'','#10'  xt_app2 in ''xt_app2.pas'';'#10#10'begin'#10'end.'#10;

class function TH12.Lines(const pText: string): TArray<string>;
begin
  Result:= pText.Split([#10]);
  for var I: Integer:= 0 to High(Result) do
    if (Result[I] <> '') and (Result[I][Result[I].Length] = #13) then
      Result[I]:= Result[I].Substring(0, Result[I].Length - 1);
end;

class function TH12.Match(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TH12.Cnt(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

class function TH12.NewEngine(const pSrcExe, pDir, pManifest: string): string;
begin
  TDirectory.CreateDirectory(pDir);
  var SrcDir: string:= ExcludeTrailingPathDelimiter(ExtractFileDir(pSrcExe));
  Result:= TPath.Combine(pDir, 'drag-lint.exe');
  TFile.Copy(pSrcExe, Result, True);
  for var F: string in TDirectory.GetFiles(SrcDir, '*.dll') do
    TFile.Copy(F, TPath.Combine(pDir, ExtractFileName(F)), True);
  var RulesSrc: string:= TPath.Combine(SrcDir, 'rules');
  if TDirectory.Exists(RulesSrc) then
    for var F: string in TDirectory.GetFiles(RulesSrc, '*', TSearchOption.soAllDirectories) do
    begin
      var Dst: string:= TPath.Combine(TPath.Combine(pDir, 'rules'), F.Substring(RulesSrc.Length + 1));
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
  if pManifest <> '' then
    Ascii(TPath.Combine(pDir, 'drag-lint.json'), pManifest);
end;

class function TH12.XtLayout(const pTag: string): TH12Layout;
begin
  Result.Root:= TDLWorkDir.New(pTag);
  Result.Eng:= TPath.Combine(Result.Root, 'eng');
  Result.Out:= TPath.Combine(Result.Root, 'out');
  Result.Lib:= TPath.Combine(Result.Root, 'lib');
  Result.App:= TPath.Combine(Result.Root, 'app');
  Result.Cwd:= TPath.Combine(Result.Root, 'neutral');
  for var D: string in [Result.Eng, Result.Out, Result.Lib, Result.App, Result.Cwd] do
    TDirectory.CreateDirectory(D);
  var Fix: string:= TDLPaths.Repo('tests\callresolve\fixtures\xtyped');
  TFile.Copy(TPath.Combine(Fix, 'xt_lib.pas'), TPath.Combine(Result.Lib, 'xt_lib.pas'), True);
  TFile.Copy(TPath.Combine(Fix, 'xt_app.pas'), TPath.Combine(Result.App, 'xt_app.pas'), True);
  TFile.Copy(TPath.Combine(Fix, 'xt_app2.pas'), TPath.Combine(Result.App, 'xt_app2.pas'), True);
  Ascii(TPath.Combine(Result.App, 'App.dpr'), XtDpr);
end;

class procedure TH12.Ascii(const pPath, pText: string);
begin
  TDLWorkDir.WriteAsciiCrlf(pPath, pText);
end;

class function TH12.Both(const pExe: string; const pArgs: array of string; const pCwd: string; out pCode: Integer): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(pExe, pArgs, pCwd);
  pCode:= R.ExitCode;
  Result:= R.Both;
end;

class function TH12.Out(const pExe: string; const pArgs: array of string; const pCwd: string): string;
begin
  Result:= TDLProcess.Run(pExe, pArgs, pCwd).StdOut;
end;

class function TH12.JsonOf(const pText: string): TJSONValue;
begin
  Result:= nil;
  var A: Integer:= pText.IndexOf('{');
  var B: Integer:= pText.LastIndexOf('}');
  if (A < 0) or (B <= A) then
    Exit;
  Result:= TJSONObject.ParseJSONValue(pText.Substring(A, B - A + 1));
end;

class function TH12.Str(pJ: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pKey));
  if (V <> nil) and (V is not TJSONNull) then
    Result:= (if V is TJSONString then TJSONString(V).Value else V.ToString);
end;

class function TH12.Int(pJ: TJSONValue; const pKey: string): Int64;
begin
  Result:= StrToInt64Def(Str(pJ, pKey), 0);
end;

class function TH12.Rows(const pExe, pDb, pQuery, pCwd: string): TArray<TArray<string>>;
begin
  Result:= nil;
  var J: TJSONValue:= JsonOf(Out(pExe, ['sql', '--db', pDb, '--json', '--limit', SqlLimit, '--query', pQuery], pCwd));
  try
    var Arr: TJSONValue:= (if J = nil then nil else J.FindValue('rows'));
    if Arr is not TJSONArray then
      Exit;
    SetLength(Result, TJSONArray(Arr).Count);
    for var R: Integer:= 0 to High(Result) do
    begin
      var Row: TJSONValue:= TJSONArray(Arr).Items[R];
      if Row is TJSONArray then
      begin
        SetLength(Result[R], TJSONArray(Row).Count);
        for var C: Integer:= 0 to High(Result[R]) do
        begin
          var Cell: TJSONValue:= TJSONArray(Row).Items[C];
          Result[R][C]:= (if Cell is TJSONNull then '' else if Cell is TJSONString then TJSONString(Cell).Value else Cell.ToString);
        end;
      end;
    end;
  finally
    J.Free;
  end;
end;

class function TH12.Num(const pExe, pDb, pQuery, pCwd: string): Int64;
begin
  Result:= -1;
  var R: TArray<TArray<string>>:= Rows(pExe, pDb, pQuery, pCwd);
  if (Length(R) > 0) and (Length(R[0]) > 0) then
    Result:= StrToInt64Def(R[0][0], -1);
end;

class function TH12.Meta(const pExe, pDb, pKey, pCwd: string): string;
begin
  Result:= '';
  var R: TArray<TArray<string>>:= Rows(pExe, pDb, Format('select value from schema_meta where key = ''%s''', [pKey]), pCwd);
  if (Length(R) > 0) and (Length(R[0]) > 0) then
    Result:= R[0][0];
end;

class procedure TH12.Exec(const pDb, pSql: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL(pSql);
    C.Close;
  finally
    C.Free;
  end;
end;

class procedure TH12.ExecValue(const pDb, pSql, pValue: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    var Q: TFDQuery:= TFDQuery.Create(nil);
    try
      Q.Connection:= C;
      Q.SQL.Text:= pSql;
      Q.ParamByName('v').AsString:= pValue;
      Q.ExecSQL;
    finally
      Q.Free;
    end;
    C.Close;
  finally
    C.Free;
  end;
end;
class function TH12.Scalar(const pDb, pSql: string): string;
begin
  Result:= '';
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    var Q: TFDQuery:= TFDQuery.Create(nil);
    try
      Q.Connection:= C;
      Q.Open(pSql);
      if not Q.IsEmpty then
        Result:= Q.Fields[0].AsString;
    finally
      Q.Free;
    end;
    C.Close;
  finally
    C.Free;
  end;
end;

end.
