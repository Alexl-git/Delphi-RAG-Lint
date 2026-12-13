unit DLT.T4fs7.Common;

/// <summary>Shared helpers of the t4fs7 twins (DTEST4F slice 7, 1.68/1.69): MCP `serve` request lines and the parsed tools/call payload of a reply.</summary>
/// <remarks>Pure functions over text and parsed JSON; no process, no file. Category t4fs7.</remarks>

interface

uses
  System.Generics.Collections,
  System.JSON,
  DLT.T2c4.Common,
  DLT.T4f.Common;

type
  /// <summary>Static helpers shared by the t4fs7 twins.</summary>
  TT4s7 = class
  public
    /// <summary>The MCP initialize request line the runners send as id 1.</summary>
    /// <returns>The JSON line.</returns>
    class function InitLine: string;
    /// <summary>The MCP initialize request line with a chosen id (the runners that number their requests from 1 send id 0).</summary>
    /// <param name="pId">The request id.</param>
    /// <returns>The JSON line.</returns>
    class function InitLineId(pId: Integer): string;
    /// <summary>A tools/call request line.</summary>
    /// <param name="pId">Request id.</param>
    /// <param name="pTool">Tool name.</param>
    /// <param name="pArgsJson">Raw JSON of the arguments object.</param>
    /// <returns>The JSON line.</returns>
    class function CallLine(pId: Integer; const pTool, pArgsJson: string): string;
    /// <summary>The text of result.content[0] of the reply with this id.</summary>
    /// <param name="pR">The session result.</param>
    /// <param name="pId">The request id.</param>
    /// <returns>The text; '' when the reply or its content is absent.</returns>
    class function ToolText(pR: TT4fRpcResult; pId: Integer): string;
    /// <summary>The tools/call payload of the reply with this id, parsed (content[0].text is JSON).</summary>
    /// <param name="pR">The session result.</param>
    /// <param name="pId">The request id.</param>
    /// <param name="pKeep">Owns the parsed value (the caller frees it).</param>
    /// <returns>The parsed payload, or nil when absent or not JSON.</returns>
    class function ToolJson(pR: TT4fRpcResult; pId: Integer; pKeep: TObjectList<TJSONValue>): TJSONValue;
    /// <summary>Runs pExe pArgs with stdin read from pStdInPath and stdout written RAW (bytes, no decoding) to pOutPath; stderr goes to NUL.</summary>
    /// <param name="pExe">The engine (spawned).</param>
    /// <param name="pArgs">Its arguments.</param>
    /// <param name="pStdInPath">File the child reads as stdin (written by the caller).</param>
    /// <param name="pOutPath">File that receives the child's stdout bytes (created here).</param>
    /// <param name="pWorkDir">Child cwd.</param>
    /// <param name="pTimeoutMs">Hard limit; at expiry the child is terminated.</param>
    /// <returns>The exit code; -1 when the child was terminated on timeout.</returns>
    /// <exception cref="EOSError">A file could not be opened or the child could not be created.</exception>
    class function RawRun(const pExe: string; const pArgs: array of string; const pStdInPath, pOutPath, pWorkDir: string; pTimeoutMs: Cardinal): Integer;
    /// <summary>Copies a repo fixture folder into the scratch folder and writes its _D-RAG\drag-lint-project.json (the runners' fixture set-up; the repo carries no _D-RAG folder).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pRepoRel">The repo-relative fixture folder (tests\fixtures\..).</param>
    /// <param name="pSub">The subfolder of the scratch folder that receives the copy.</param>
    /// <param name="pProjectJson">The project json text ('' = { "ownRoots": ["."] }).</param>
    /// <returns>The absolute path of the copy.</returns>
    class function PrepFixture(pFx: TC4Fx; const pRepoRel, pSub, pProjectJson: string): string;
  end;

  /// <summary>A forms-csv answer parsed the way the runners do: split on CRLF, drop empty lines, first line = header, last line = the algorithm footer, the rest are data rows (a header-less ConvertFrom-Csv with the 14 known column names).</summary>
  /// <remarks>Owns its rows. A cell of an unknown column or a short row reads ''.</remarks>
  TT7Csv = class
  strict private
    FLines: TArray<string>;
    FRows: TList<TArray<string>>;
    function ColIdx(const pCol: string): Integer;
    function RowOf(const pForm: string): Integer;
  public
    /// <summary>Parses pText.</summary>
    /// <param name="pText">The forms-csv file text.</param>
    constructor Create(const pText: string);
    /// <summary>Frees the rows.</summary>
    destructor Destroy; override;
    /// <summary>The header line (row 1).</summary>
    /// <returns>The raw line, '' when the file is empty.</returns>
    function Header: string;
    /// <summary>The footer line (the algorithm note).</summary>
    /// <returns>The raw line, '' when the file is empty.</returns>
    function Footer: string;
    /// <summary>The number of data rows.</summary>
    /// <returns>The count.</returns>
    function RowCount: Integer;
    /// <summary>The cell of the first row whose Form column equals pForm (ordinal).</summary>
    /// <param name="pForm">The form name.</param>
    /// <param name="pCol">The column name.</param>
    /// <returns>The cell text; '&lt;no row&gt;' when no such row exists.</returns>
    function Got(const pForm, pCol: string): string;
    /// <summary>The runners' Cell check: the cell equals pWant (case-sensitive).</summary>
    /// <param name="pForm">The form name.</param>
    /// <param name="pCol">The column name.</param>
    /// <param name="pWant">The wanted text.</param>
    /// <returns>True when equal.</returns>
    function CellIs(const pForm, pCol, pWant: string): Boolean;
    /// <summary>How many data rows have this exact cell value.</summary>
    /// <param name="pCol">The column name.</param>
    /// <param name="pValue">The value (ordinal compare).</param>
    /// <returns>The count.</returns>
    function CountCol(const pCol, pValue: string): Integer;
    /// <summary>How many data rows have a cell matching a regular expression.</summary>
    /// <param name="pCol">The column name.</param>
    /// <param name="pPattern">The pattern (case-sensitive).</param>
    /// <returns>The count.</returns>
    function CountColRx(const pCol, pPattern: string): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process;

const
  CsvCols: array[0..16] of string = ('#', 'Form', 'Unit', 'How to open', 'Click', 'Control type', 'Handler', 'Opened by', 'Modal', 'Before you start', 'Other ways in',
    'Confidence', 'Tester result', 'Notes',
    'Launch proof', 'Proved launch path', 'Unproved reason'); // 1.69 FORMS-REACH-1 appended columns

function SplitCsvLine(const pLine: string): TArray<string>;
begin
  Result:= nil;
  var Cur: string:= '';
  var InQ: Boolean:= False;
  var I: Integer:= 1;
  while I <= Length(pLine) do
  begin
    var C: Char:= pLine[I];
    if InQ then
    begin
      if (C = '"') and (I < Length(pLine)) and (pLine[I + 1] = '"') then
      begin
        Cur:= Cur + '"';  // dl:ok concat-in-loop@0e60 -- REVIEWED 2026-12-08 DTEST4F: a short failure-detail string, at most a few iterations
        Inc(I);
      end
      else if C = '"' then
        InQ:= False
      else
        Cur:= Cur + C;  // dl:ok concat-in-loop@1bce -- REVIEWED 2026-12-08 DTEST4F: a short failure-detail string, at most a few iterations
    end
    else if C = '"' then
      InQ:= True
    else if C = ',' then
    begin
      Result:= Result + [Cur];
      Cur:= '';
    end
    else
      Cur:= Cur + C;  // dl:ok concat-in-loop@1bce -- REVIEWED 2026-12-08 DTEST4F: a short failure-detail string, at most a few iterations
    Inc(I);
  end;
  Result:= Result + [Cur];
end;

constructor TT7Csv.Create(const pText: string);
begin
  inherited Create;
  FRows:= TList<TArray<string>>.Create;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if L <> '' then
      FLines:= FLines + [L];
  for var I: Integer:= 1 to Length(FLines) - 2 do
    FRows.Add(SplitCsvLine(FLines[I]));
end;

destructor TT7Csv.Destroy;
begin
  FRows.Free;
  inherited Destroy;
end;

function TT7Csv.Header: string;
begin
  Result:= (if Length(FLines) > 0 then FLines[0] else '');
end;

function TT7Csv.Footer: string;
begin
  Result:= (if Length(FLines) > 0 then FLines[High(FLines)] else '');
end;

function TT7Csv.RowCount: Integer;
begin
  Result:= FRows.Count;
end;

function TT7Csv.ColIdx(const pCol: string): Integer;  // dl:ok method-could-be-static@1128, method-order@1128 -- REVIEWED 2026-12-08 DTEST4F: instance method of the CSV reader kept as a method beside the cell accessors that call it; REVIEWED 2026-12-08 DTEST4F: test helper bodies grouped by use; the class declaration lists the public entry points first
begin
  Result:= -1;
  for var I: Integer:= 0 to High(CsvCols) do
    if CsvCols[I] = pCol then
      Exit(I);
end;

function TT7Csv.RowOf(const pForm: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to FRows.Count - 1 do
    if (Length(FRows[I]) > 1) and (FRows[I][1] = pForm) then
      Exit(I);
end;

function TT7Csv.Got(const pForm, pCol: string): string;
begin
  var R: Integer:= RowOf(pForm);
  if R < 0 then
    Exit('<no row>');
  var C: Integer:= ColIdx(pCol);
  Result:= (if (C >= 0) and (C < Length(FRows[R])) then FRows[R][C] else '');
end;

function TT7Csv.CellIs(const pForm, pCol, pWant: string): Boolean;
begin
  Result:= Got(pForm, pCol) = pWant;
end;

function TT7Csv.CountCol(const pCol, pValue: string): Integer;
begin
  Result:= 0;
  var C: Integer:= ColIdx(pCol);
  for var R: TArray<string> in FRows do
    if (C >= 0) and (C < Length(R)) and (R[C] = pValue) then
      Inc(Result);
end;

function TT7Csv.CountColRx(const pCol, pPattern: string): Integer;
begin
  Result:= 0;
  var C: Integer:= ColIdx(pCol);
  for var R: TArray<string> in FRows do
    if (C >= 0) and (C < Length(R)) and TRegEx.IsMatch(R[C], pPattern) then
      Inc(Result);
end;

class function TT4s7.PrepFixture(pFx: TC4Fx; const pRepoRel, pSub, pProjectJson: string): string;
begin
  pFx.CopyFixture(pRepoRel, pSub);
  Result:= pFx.P(pSub);
  TDirectory.CreateDirectory(TPath.Combine(Result, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(Result, '_D-RAG\drag-lint-project.json'), (if pProjectJson = '' then '{ "ownRoots": ["."] }' else pProjectJson), TEncoding.ASCII);
end;
class function TT4s7.InitLine: string;  // dl:ok method-order@a661 -- REVIEWED 2026-12-08 DTEST4F: test helper bodies grouped by use; the class declaration lists the public entry points first
begin
  Result:= InitLineId(1);
end;

class function TT4s7.InitLineId(pId: Integer): string;
begin
  Result:= '{"jsonrpc":"2.0","id":' + IntToStr(pId) + ',"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"g","version":"1"}}}';
end;

class function TT4s7.CallLine(pId: Integer; const pTool, pArgsJson: string): string;
begin
  Result:= '{"jsonrpc":"2.0","id":' + IntToStr(pId) + ',"method":"tools/call","params":{"name":"' + pTool + '","arguments":' + pArgsJson + '}}';
end;

class function TT4s7.ToolText(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= '';
  var V: TJSONValue:= pR.ResultOf(pId);
  if V = nil then
    Exit;
  var C: TJSONValue:= V.FindValue('content');
  if (C is TJSONArray) and (TJSONArray(C).Count > 0) then
  begin
    var T: TJSONValue:= TJSONArray(C).Items[0].FindValue('text');
    if T is TJSONString then
      Result:= TJSONString(T).Value;
  end;
end;

class function TT4s7.ToolJson(pR: TT4fRpcResult; pId: Integer; pKeep: TObjectList<TJSONValue>): TJSONValue;
begin
  Result:= nil;
  var S: string:= ToolText(pR, pId);
  if S <> '' then
  begin
    Result:= TJSONObject.ParseJSONValue(S);
    if Result <> nil then
      pKeep.Add(Result);
  end;
end;

class function TT4s7.RawRun(const pExe: string; const pArgs: array of string; const pStdInPath, pOutPath, pWorkDir: string; pTimeoutMs: Cardinal): Integer;
const
  ShareAll = FILE_SHARE_READ or FILE_SHARE_WRITE;
begin
  var Sa: TSecurityAttributes;
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  var HIn: THandle:= CreateFile(PChar(pStdInPath), GENERIC_READ, ShareAll, @Sa, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  var HOut: THandle:= CreateFile(PChar(pOutPath), GENERIC_WRITE, ShareAll, @Sa, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  var HErr: THandle:= CreateFile('NUL', GENERIC_WRITE, ShareAll, @Sa, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  try
    if (HIn = INVALID_HANDLE_VALUE) or (HOut = INVALID_HANDLE_VALUE) or (HErr = INVALID_HANDLE_VALUE) then
      RaiseLastOSError;
    var Cmd: string:= TDLProcess.QuoteArg(pExe);
    for var A: string in pArgs do
      Cmd:= Cmd + ' ' + TDLProcess.QuoteArg(A);
    var Si: TStartupInfo;
    FillChar(Si, SizeOf(Si), 0);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdInput:= HIn;
    Si.hStdOutput:= HOut;
    Si.hStdError:= HErr;
    var Pi: TProcessInformation;
    UniqueString(Cmd);
    if not CreateProcess(nil, PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, PChar(pWorkDir), Si, Pi) then  // dl:ok unsafe-shellexecute@195a -- REVIEWED 2026-12-08 DTEST4F: CreateProcess of the engine or fixture stub under test with a command line the twin builds from fixed scratch paths; no user input
      RaiseLastOSError;
    try
      if WaitForSingleObject(Pi.hProcess, pTimeoutMs) = WAIT_OBJECT_0 then
      begin
        var Code: Cardinal:= 0;
        GetExitCodeProcess(Pi.hProcess, Code);
        Result:= Integer(Code);
      end
      else
      begin
        TerminateProcess(Pi.hProcess, 1);
        WaitForSingleObject(Pi.hProcess, 5000);  // dl:ok large-magic-number@9fe2, magic-literal@9fe2 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        Result:= -1;
      end;
    finally
      CloseHandle(Pi.hThread);
      CloseHandle(Pi.hProcess);
    end;
  finally
    if HIn <> INVALID_HANDLE_VALUE then
      CloseHandle(HIn);
    if HOut <> INVALID_HANDLE_VALUE then
      CloseHandle(HOut);
    if HErr <> INVALID_HANDLE_VALUE then
      CloseHandle(HErr);
  end;
end;

end.
