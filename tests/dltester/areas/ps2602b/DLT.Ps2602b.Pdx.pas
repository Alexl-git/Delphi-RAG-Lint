unit DLT.Ps2602b.Pdx;

/// <summary>Helpers of the two Paradox twins: the exes under test, dl-data protocol frames (written and split here, independent of the product units), raw-byte module runs with peak memory, and the expected-value builders of the runner.</summary>
/// <remarks>The frame reader is deliberately NOT DRagLint.PipeMod.*: a wrong frame must not be read back as right by the code that wrote it. Not thread-safe.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Ps2602b.Common;

type
  /// <summary>One frame of a module's stdout.</summary>
  TPdxFrame = record
    /// <summary>J control message, R row batch, B blob part.</summary>
    Kind: Char;
    /// <summary>Position of the payload in the stdout bytes.</summary>
    Start: Integer;
    /// <summary>Payload length.</summary>
    Len: Integer;
  end;

  /// <summary>One finished module run: exit code, raw output, its frames and control messages.</summary>
  TPdxRun = class
  strict private
    FMsgs: TObjectList<TJSONObject>;
    FFrames: TArray<TPdxFrame>;
    FNoise: Boolean;
    FCode: Integer;
    FOut: TBytes;
    FErr: string;
    procedure Split;
  public
    /// <summary>Runs pExe with the control messages on stdin; "id":1.. is appended to each message.</summary>
    /// <param name="pExe">Module exe.</param>
    /// <param name="pWork">Folder for the redirect files.</param>
    /// <param name="pMessages">Control messages, JSON objects.</param>
    /// <exception cref="EPdxRun">The module did not exit in 120 s (it is killed).</exception>
    constructor Create(const pExe, pWork: string; const pMessages: array of string);
    /// <summary>Frees the parsed messages.</summary>
    destructor Destroy; override;
    /// <summary>The pIndex-th control message of a type.</summary>
    /// <param name="pType">Value of "t".</param>
    /// <param name="pIndex">0 = the first.</param>
    /// <returns>The message (owned by this object), nil when there is none.</returns>
    function Msg(const pType: string; pIndex: Integer = 0): TJSONObject;  // dl:ok default-parameter@907d -- REVIEWED 2026-12-24 SELFLZ26: test helper; most checks want the default
    /// <summary>The value of one key of an error answer.</summary>
    /// <param name="pId">Id of the request that failed.</param>
    /// <param name="pKey">code, native, message.</param>
    /// <returns>The text, '' without such an answer.</returns>
    function Error(pId: Integer; const pKey: string): string;
    /// <summary>Number of warnings with a code.</summary>
    /// <param name="pCode">Warning code.</param>
    /// <returns>The count.</returns>
    function Warnings(const pCode: string): Integer;
    /// <summary>The bytes of one referenced blob, joined from its B frames.</summary>
    /// <param name="pBatch">Batch number.</param>
    /// <param name="pBlob">Blob id in the batch.</param>
    /// <param name="pParts">Receives the number of B frames.</param>
    /// <returns>The bytes.</returns>
    function Blob(pBatch, pBlob: Cardinal; out pParts: Integer): TBytes;
    /// <summary>All control messages as one text, for a red check.</summary>
    /// <returns>The text with the exit code and stderr.</returns>
    function Dump: string;
    /// <summary>True when stdout holds a byte sequence that is not a frame.</summary>
    property Noise: Boolean read FNoise;
    /// <summary>Exit code of the module.</summary>
    property Code: Integer read FCode;
    /// <summary>Raw stdout.</summary>
    property Out: TBytes read FOut;
    /// <summary>stderr as UTF-8; undecodable bytes are replaced.</summary>
    property Err: string read FErr;
  end;

  /// <summary>The module run did not end.</summary>
  EPdxRun = class(Exception);

  /// <summary>Static helpers.</summary>
  TPdx = class
  public
    /// <summary>True when a 32-bit BDE is installed (registry DLLPATH and idapi32.dll): without it the twins SKIP.</summary>
    /// <returns>The flag.</returns>
    class function HasBde: Boolean;
    /// <summary>Builds PdxTests.exe (private folder, once per process).</summary>
    /// <returns>The exe.</returns>
    class function Tests: TPrivateExe;
    /// <summary>Builds dl-data-paradox.exe (private folder, once per process).</summary>
    /// <returns>The exe.</returns>
    class function Module: TPrivateExe;
    /// <summary>The committed fixture folder tests\pipemod\fixtures\paradox.</summary>
    /// <returns>Its path.</returns>
    class function FixtureDir: string;
    /// <summary>Copies the committed tables to a fresh folder (BDE never opens the committed set).</summary>
    /// <param name="pTarget">Folder to create.</param>
    /// <returns>pTarget.</returns>
    class function CopyTables(const pTarget: string): string;
    /// <summary>name=SHA-256 of every file of a folder, sorted.</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>One line per file.</returns>
    class function TreeHash(const pDir: string): string;
    /// <summary>The bytes the fixture writes into a generated blob: byte i = (i * 31 + 7) mod 251.</summary>
    /// <param name="pSize">Length.</param>
    /// <returns>The bytes.</returns>
    class function Pattern(pSize: Integer): TBytes;
    /// <summary>A JSON string literal.</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The quoted and escaped text.</returns>
    class function Quote(const pText: string): string;
    /// <summary>The hello message every run starts with.</summary>
    /// <returns>JSON.</returns>
    class function Hello: string;
    /// <summary>An open-for-read message.</summary>
    /// <param name="pConn">Connection object, JSON.</param>
    /// <param name="pJobId">Job id.</param>
    /// <param name="pTmp">job.tmp_dir.</param>
    /// <returns>JSON.</returns>
    class function Open(const pConn, pJobId, pTmp: string): string;
    /// <summary>Control messages as J frames, "id":1.. appended.</summary>
    /// <param name="pMessages">JSON objects.</param>
    /// <returns>The stdin bytes.</returns>
    class function Input(const pMessages: array of string): TBytes;
    /// <summary>Runs an exe with stdin, stdout and stderr as files.</summary>
    /// <param name="pExe">The exe.</param>
    /// <param name="pIn">File read as stdin.</param>
    /// <param name="pOut">File written with the raw stdout.</param>
    /// <param name="pErr">File written with the raw stderr.</param>
    /// <param name="pTimeoutMs">Hard limit.</param>
    /// <param name="pPeak">Receives the peak working set in bytes, 0 when unreadable.</param>
    /// <returns>Exit code.</returns>
    /// <exception cref="EPdxRun">The limit was reached (the process is killed).</exception>
    class function Raw(const pExe, pIn, pOut, pErr: string; pTimeoutMs: Cardinal; out pPeak: UInt64): Integer;  // dl:ok primitive-obsession@6590 -- REVIEWED 2026-12-24 SELFLZ26: parts of one call of a test helper, named at the parameter
  end;

const
  /// <summary>Bytes of a frame header: 'DL', kind, flags, payload length.</summary>
  PDX_HEADER = 8;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.Win.Registry,
  Winapi.Windows,
  Winapi.PsAPI,
  DLT.Paths,
  DLT.Process;

const
  BDE_KEY = 'SOFTWARE\Borland\Database Engine';
  FIXTURE = 'tests\pipemod\fixtures\paradox';
  MODULE_MS = 120_000;
  KILL_MS = 10_000;
  BLOB_HEAD = 9;  { batch, blob id (4 bytes each), last flag }

class function TPdx.HasBde: Boolean;
begin
  var Reg: TRegistry:= TRegistry.Create(KEY_READ or KEY_WOW64_32KEY);
  try
    Reg.RootKey:= HKEY_LOCAL_MACHINE;
    Result:= Reg.OpenKeyReadOnly(BDE_KEY) and Reg.ValueExists('DLLPATH')
      and TFile.Exists(TPath.Combine(Reg.ReadString('DLLPATH'), 'idapi32.dll'));
  finally
    Reg.Free;
  end;
end;

class function TPdx.Tests: TPrivateExe;
begin
  Result:= TPrivateExe.Build(FIXTURE + '\build_pdx_tests.bat', 'PdxTests.exe');
end;

class function TPdx.Module: TPrivateExe;
begin
  Result:= TPrivateExe.Build('src\tools\data-modules\paradox\build_paradox.bat', 'dl-data-paradox.exe');
end;

class function TPdx.FixtureDir: string;
begin
  Result:= TDLPaths.Repo(FIXTURE);
end;

class function TPdx.CopyTables(const pTarget: string): string;
begin
  TDirectory.CreateDirectory(pTarget);
  for var F: string in TDirectory.GetFiles(TPath.Combine(FixtureDir, 'tables')) do
    TFile.Copy(F, TPath.Combine(pTarget, TPath.GetFileName(F)));
  Result:= pTarget;
end;

class function TPdx.TreeHash(const pDir: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir);
  TArray.Sort<string>(Files);
  var Lines: TArray<string>:= [];
  for var F: string in Files do
    Lines:= Lines + [TPath.GetFileName(F) + '=' + THashSHA2.GetHashStringFromFile(F)];
  Result:= string.Join(sLineBreak, Lines);
end;

class function TPdx.Pattern(pSize: Integer): TBytes;
const
  FACTOR = 31;
  OFFSET = 7;
  PERIOD = 251;
begin
  SetLength(Result, pSize);
  for var I: Integer:= 0 to pSize - 1 do
    Result[I]:= Byte((I * FACTOR + OFFSET) mod PERIOD);
end;

class function TPdx.Quote(const pText: string): string;
begin
  var S: TJSONString:= TJSONString.Create(pText);
  try
    Result:= S.ToJSON;
  finally
    S.Free;
  end;
end;

class function TPdx.Hello: string;
begin
  Result:= '{"t":"hello","protocol":1,"host_version":"1.67.0","max_frame":16777216}';
end;

class function TPdx.Open(const pConn, pJobId, pTmp: string): string;
begin
  Result:= Format('{"t":"open","mode":"read","conn":%s,"job":{"id":"%s","tmp_dir":%s}}', [pConn, pJobId, Quote(pTmp)]);
end;

class function TPdx.Input(const pMessages: array of string): TBytes;
begin
  Result:= [];
  for var I: Integer:= 0 to High(pMessages) do
  begin
    var Payload: TBytes:= TEncoding.UTF8.GetBytes(Copy(pMessages[I], 1, Length(pMessages[I]) - 1) + Format(',"id":%d}', [I + 1]));
    var Head: TBytes:= [Ord('D'), Ord('L'), Ord('J'), 0, 0, 0, 0, 0];
    PCardinal(@Head[4])^:= Length(Payload);
    Result:= Result + Head + Payload;
  end;
end;

/// <summary>Opens a redirect file as an inheritable handle.</summary>
function Inheritable(const pPath: string; pAccess, pDisposition: DWORD): THandle;
begin
  var Sa: TSecurityAttributes:= Default(TSecurityAttributes);
  Sa.nLength:= SizeOf(Sa);
  Sa.bInheritHandle:= True;
  Result:= CreateFile(PChar(pPath), pAccess, FILE_SHARE_READ, @Sa, pDisposition, 0, 0);
  Win32Check(Result <> INVALID_HANDLE_VALUE);
end;

/// <summary>Starts pExe with the three redirect files; the handles this process holds are closed again.</summary>
function Spawn(const pExe, pIn, pOut, pErr: string): TProcessInformation;  // dl:ok data-clump@e252, primitive-obsession@e252 -- REVIEWED 2026-12-24 SELFLZ26: the parts of one call of a test helper; a record would be filled and read once; REVIEWED 2026-12-24 SELFLZ26: parts of one call of a test helper, named at the parameter
begin
  var Si: TStartupInfo:= Default(TStartupInfo);
  Si.cb:= SizeOf(Si);
  Si.dwFlags:= STARTF_USESTDHANDLES;
  Si.hStdInput:= Inheritable(pIn, GENERIC_READ, OPEN_EXISTING);
  try
    Si.hStdOutput:= Inheritable(pOut, GENERIC_WRITE, CREATE_ALWAYS);
    try
      Si.hStdError:= Inheritable(pErr, GENERIC_WRITE, CREATE_ALWAYS);
      try
        var Cmd: string:= TDLProcess.QuoteArg(pExe);
        UniqueString(Cmd);
        Win32Check(CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, nil, Si, Result));
      finally
        CloseHandle(Si.hStdError);
      end;
    finally
      CloseHandle(Si.hStdOutput);
    end;
  finally
    CloseHandle(Si.hStdInput);
  end;
  TDLProcess.NoteSpawn;
end;

class function TPdx.Raw(const pExe, pIn, pOut, pErr: string; pTimeoutMs: Cardinal; out pPeak: UInt64): Integer;
begin
  pPeak:= 0;
  var Proc: TProcessInformation:= Spawn(pExe, pIn, pOut, pErr);
  try
    if WaitForSingleObject(Proc.hProcess, pTimeoutMs) <> WAIT_OBJECT_0 then
    begin
      TerminateProcess(Proc.hProcess, 1);
      WaitForSingleObject(Proc.hProcess, KILL_MS);
      raise EPdxRun.CreateFmt('module %s did not exit in %d s', [pExe, pTimeoutMs div MSecsPerSec]);
    end;
    var Code: DWORD:= 0;
    Win32Check(GetExitCodeProcess(Proc.hProcess, Code));
    Result:= Integer(Code);
    var Mem: TProcessMemoryCounters:= Default(TProcessMemoryCounters);
    Mem.cb:= SizeOf(Mem);
    if GetProcessMemoryInfo(Proc.hProcess, @Mem, SizeOf(Mem)) then
      pPeak:= Mem.PeakWorkingSetSize;
  finally
    CloseHandle(Proc.hThread);
    CloseHandle(Proc.hProcess);
  end;
end;

{ TPdxRun }

constructor TPdxRun.Create(const pExe, pWork: string; const pMessages: array of string);
begin
  inherited Create;
  FMsgs:= TObjectList<TJSONObject>.Create(True);
  var InFile: string:= TPath.Combine(pWork, 'module-in.bin');
  var OutFile: string:= TPath.Combine(pWork, 'module-out.bin');
  var ErrFile: string:= TPath.Combine(pWork, 'module-err.txt');
  TFile.WriteAllBytes(InFile, TPdx.Input(pMessages));
  var Peak: UInt64;
  FCode:= TPdx.Raw(pExe, InFile, OutFile, ErrFile, MODULE_MS, Peak);
  FOut:= TFile.ReadAllBytes(OutFile);
  var Lossy: TEncoding:= TUTF8Encoding.Create(CP_UTF8, 0, 0);
  try
    FErr:= Lossy.GetString(TFile.ReadAllBytes(ErrFile));
  finally
    Lossy.Free;
  end;
  Split;
end;

destructor TPdxRun.Destroy;
begin
  FMsgs.Free;
  inherited;
end;

procedure TPdxRun.Split;  // dl:ok method-order@ddcd -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  var At: Integer:= 0;
  while At < Length(FOut) do
  begin
    FNoise:= (Length(FOut) - At < PDX_HEADER) or (FOut[At] <> Ord('D')) or (FOut[At + 1] <> Ord('L'));
    if FNoise then
      Exit;
    var Size: Int64:= PCardinal(@FOut[At + 4])^;
    FNoise:= At + PDX_HEADER + Size > Length(FOut);
    if FNoise then
      Exit;
    var F: TPdxFrame;
    F.Kind:= Char(FOut[At + 2]);
    F.Start:= At + PDX_HEADER;
    F.Len:= Integer(Size);  { at most Length(FOut), checked above }
    FFrames:= FFrames + [F];
    if F.Kind = 'J' then
      FMsgs.Add(TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(FOut, F.Start, F.Len), False, True) as TJSONObject);
    At:= F.Start + F.Len;
  end;
end;

function TPdxRun.Msg(const pType: string; pIndex: Integer): TJSONObject;
begin
  var Left: Integer:= pIndex;
  for var M: TJSONObject in FMsgs do
    if M.GetValue<string>('t', '') = pType then
    begin
      if Left = 0 then
        Exit(M);
      Dec(Left);
    end;
  Result:= nil;
end;

function TPdxRun.Error(pId: Integer; const pKey: string): string;
begin
  for var M: TJSONObject in FMsgs do
    if (M.GetValue<string>('t', '') = 'error') and (M.GetValue<Integer>('id', -1) = pId) then
      Exit(M.GetValue<string>(pKey, ''));
  Result:= '';
end;

function TPdxRun.Warnings(const pCode: string): Integer;
begin
  Result:= 0;
  for var M: TJSONObject in FMsgs do
    if (M.GetValue<string>('t', '') = 'warning') and (M.GetValue<string>('code', '') = pCode) then
      Inc(Result);
end;

function TPdxRun.Blob(pBatch, pBlob: Cardinal; out pParts: Integer): TBytes;
begin
  Result:= [];
  pParts:= 0;
  for var F: TPdxFrame in FFrames do
    if (F.Kind = 'B') and (F.Len >= BLOB_HEAD) and (PCardinal(@FOut[F.Start])^ = pBatch) and (PCardinal(@FOut[F.Start + 4])^ = pBlob) then
    begin
      Inc(pParts);
      Result:= Result + Copy(FOut, F.Start + BLOB_HEAD, F.Len - BLOB_HEAD);
    end;
end;

function TPdxRun.Dump: string;
begin
  Result:= Format('exit=%d frames=%d err=%s', [FCode, Length(FFrames), FErr]);
  for var M: TJSONObject in FMsgs do
    Result:= Result + sLineBreak + M.ToJSON;  // dl:ok concat-in-loop@56dd -- REVIEWED 2026-12-24 PS26-02B: a few short items for a red check's text
end;

end.
