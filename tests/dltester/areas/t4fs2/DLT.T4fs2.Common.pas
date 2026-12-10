unit DLT.T4fs2.Common;

/// <summary>Shared helpers of the t4fs2 twins (DTEST4F slice 2, 1.68/1.69): spawn the engine under test in a TC4Fx scratch folder,
/// read its stdout the way the PowerShell runners do (`2>$null`), and the PowerShell -match / -cmatch operators.</summary>
/// <remarks>Every call is a spawned engine (DLTESTER_ENGINE_EXE, no drag-lint.json beside it); nothing here touches a real DB. Category t4fs2.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Static helpers of the t4fs2 twins.</summary>
  TS2 = class
  public
    /// <summary>The engine under test (DLTESTER_ENGINE_EXE).</summary>
    /// <returns>Full path.</returns>
    /// <exception cref="EFileNotFoundException">No engine exe.</exception>
    class function Exe: string;
    /// <summary>Spawns the engine in the fixture folder with a 3 minute limit.</summary>
    /// <param name="pFx">The scratch fixture (its cwd is the child cwd).</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>Exit code and output.</returns>
    class function Go(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
    /// <summary>Spawns the engine and returns stdout only (the runners' `2>$null`), lines joined with CRLF.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>The stdout text.</returns>
    class function Txt(pFx: TC4Fx; const pArgs: array of string): string;
    /// <summary>`index pSrc --db pDb`.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pSrc">Folder to index.</param>
    /// <param name="pDb">Scratch DB (never a real one).</param>
    /// <returns>The exit code.</returns>
    class function Index(pFx: TC4Fx; const pSrc, pDb: string): Integer;
    /// <summary>`hover --qname pQName --db pDb --format pFmt`, stdout only.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Scratch DB.</param>
    /// <param name="pQName">Qualified name.</param>
    /// <param name="pFmt">plain, md or json.</param>
    /// <returns>The hover text.</returns>
    class function Hover(pFx: TC4Fx; const pDb, pQName, pFmt: string): string;
    /// <summary>PowerShell -match: case-insensitive regex search.</summary>
    /// <param name="pText">The subject.</param>
    /// <param name="pPattern">A regex.</param>
    /// <returns>True when it matches anywhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>PowerShell -cmatch: case-sensitive regex search.</summary>
    /// <param name="pText">The subject.</param>
    /// <param name="pPattern">A regex.</param>
    /// <returns>True when it matches anywhere.</returns>
    class function RxC(const pText, pPattern: string): Boolean;
    /// <summary>Count of regex matches (case-sensitive, [regex]::Matches().Count).</summary>
    /// <param name="pText">The subject.</param>
    /// <param name="pPattern">A regex.</param>
    /// <returns>The count.</returns>
    class function Cnt(const pText, pPattern: string): Integer;
    /// <summary>First match of a regex with (?im) options, '' when none ([regex]::Match(..).Value).</summary>
    /// <param name="pText">The subject.</param>
    /// <param name="pPattern">A regex.</param>
    /// <returns>The matched text.</returns>
    class function First(const pText, pPattern: string): string;
    /// <summary>Parses pText as one JSON object (ConvertFrom-Json).</summary>
    /// <param name="pText">The text.</param>
    /// <returns>A new object the caller frees, or nil when it does not parse as an object.</returns>
    class function Obj(const pText: string): TJSONObject;
    /// <summary>The lines of pText that match pPattern (case-insensitive), joined with " / " (the runners' Where-Object { $_ -match .. } -join).</summary>
    /// <param name="pText">The subject.</param>
    /// <param name="pPattern">A regex.</param>
    /// <returns>The joined lines.</returns>
    class function Lines(const pText, pPattern: string): string;
    /// <summary>`sql --json` on pDb: the signature of the symbol with this qualified name (the runners' SigOf).</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Scratch DB.</param>
    /// <param name="pQn">Qualified name.</param>
    /// <returns>The signature; '' for NULL; '&lt;no row&gt;' when absent.</returns>
    class function SigOf(pFx: TC4Fx; const pDb, pQn: string): string;
    /// <summary>One scripted lsp session: initialize, initialized, textDocument/hover (id 2) at pLine/pChar of pFile, shutdown.</summary>
    /// <param name="pFx">The scratch fixture (child cwd, stdin file).</param>
    /// <param name="pDbs">The --db values, in order (scratch DBs).</param>
    /// <param name="pFile">Absolute path of the document (uri file:///...).</param>
    /// <param name="pLine">0-based line.</param>
    /// <param name="pChar">0-based character.</param>
    /// <returns>The hover contents.value; '' for a null result; '<no-reply>' when no reply to id 2 arrived.</returns>
    class function HoverAt(pFx: TC4Fx; const pDbs: array of string; const pFile: string; pLine, pChar: Integer): string;
    /// <summary>Cuts a failure detail to 300 characters.</summary>
    /// <param name="pText">Text to cut.</param>
    /// <returns>pText cut to 300 chars.</returns>
    class function Cut(const pText: string): string;
  end;

implementation

uses
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4f.Common;

const
  GO_TIMEOUT_MS = 180000;
  CUT_LEN = 300;

class function TS2.Exe: string;
begin
  Result:= TDLPaths.EngineExe;
  if Result = '' then
    raise EFileNotFoundException.Create('no engine exe: set DLTESTER_ENGINE_EXE');
end;

class function TS2.Go(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(Exe, pArgs, (if pFx.Cwd = '' then pFx.Work else pFx.Cwd), GO_TIMEOUT_MS);
end;

class function TS2.Txt(pFx: TC4Fx; const pArgs: array of string): string;
begin
  Result:= Go(pFx, pArgs).StdOut;
end;

class function TS2.Index(pFx: TC4Fx; const pSrc, pDb: string): Integer;
begin
  Result:= Go(pFx, ['index', pSrc, '--db', pDb]).ExitCode;
end;

class function TS2.Hover(pFx: TC4Fx; const pDb, pQName, pFmt: string): string;
begin
  Result:= Txt(pFx, ['hover', '--qname', pQName, '--db', pDb, '--format', pFmt]);
end;

class function TS2.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TS2.RxC(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

class function TS2.Cnt(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

class function TS2.First(const pText, pPattern: string): string;
begin
  Result:= TRegEx.Match(pText, pPattern, [roIgnoreCase, roMultiLine]).Value;
end;

class function TS2.Obj(const pText: string): TJSONObject;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  if V is TJSONObject then
    Exit(TJSONObject(V));
  V.Free;
  Result:= nil;
end;

class function TS2.Lines(const pText, pPattern: string): string;
begin
  Result:= '';
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if Rx(L, pPattern) then
      Result:= Result + (if Result = '' then '' else ' / ') + L;
end;

class function TS2.SigOf(pFx: TC4Fx; const pDb, pQn: string): string;
begin
  Result:= '<no row>';
  var J: TJSONObject:= Obj(Txt(pFx, ['sql', '--db', TT4fDb.Guard(pDb), '--json', '--query',
    'select signature from symbols where qualified_name = ''' + pQn + '''']));  // dl:ok sql-injection-concat@5f4a -- REVIEWED 2026-12-08 DTEST4F: the query text is built from a qualified name the twin itself holds (a fixture symbol), against a scratch DB; not user input
  try
    if J = nil then
      Exit;
    var Rows: TJSONArray:= J.GetValue<TJSONArray>('rows', nil);
    if (Rows = nil) or (Rows.Count = 0) then
      Exit;
    var V: TJSONValue:= TJSONArray(Rows.Items[0]).Items[0];
    Result:= (if V is TJSONNull then '' else V.Value);
  finally
    J.Free;
  end;
end;

class function TS2.HoverAt(pFx: TC4Fx; const pDbs: array of string; const pFile: string; pLine, pChar: Integer): string;
const
  ID_INIT = 1;
  ID_HOVER = 2;
  ID_SHUTDOWN = 3;
begin
  var Uri: string:= 'file:///' + pFile.Replace(PathDelim, '/');
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(ID_INIT, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(ID_HOVER, 'textDocument/hover', TT4fRpc.PosParams(Uri, pLine, pChar))) +
    TT4fRpc.Frame(TT4fRpc.Msg(ID_SHUTDOWN, 'shutdown', '{}'));
  var A: TArray<string>:= ['lsp'];
  for var D: string in pDbs do
    A:= A + ['--db', TT4fDb.Guard(D)];
  var R: TT4fRpcResult:= TT4fRpc.Script(Exe, A, Stdin, pFx.Work, True);
  try
    Result:= '<no-reply>';
    if R.Response(ID_HOVER) = nil then
      Exit;
    Result:= '';
    var V: TJSONValue:= R.ResultOf(ID_HOVER);
    if V is TJSONObject then
      Result:= TJSONObject(V).GetValue<string>('contents.value', '');
  finally
    R.Free;
  end;
end;

class function TS2.Cut(const pText: string): string;
begin
  Result:= (if pText.Length > CUT_LEN then pText.Substring(0, CUT_LEN) else pText);
end;

end.
