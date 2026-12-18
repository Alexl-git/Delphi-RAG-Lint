unit DLT.T170h.McpReadonlyDbGuard;

/// <summary>Twin of run_mcp_readonly_db_guard.ps1 (v152 lane MCPDESC): the MCP server (`serve --db`) opens the index READ-ONLY. A session that calls EVERY
/// tool tools/list advertises (rename_symbol with dry_run; run_compile_check is skipped, it spawns a compiler) must leave the DB byte-identical (SHA-256), the
/// same length and LastWriteTime, and no -wal / -shm / -journal sidecar beside it. R4 is the positive control: a one-byte write and an mtime-only touch of a
/// DB copy are detected by the same snapshot compare.</summary>
/// <remarks>All 11 checks of the runner, one test case each (the ids are the runner's messages). Only a scratch folder is written; the DB is a scratch copy of
/// the raise-handle-types fixture index. Category t170h.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_mcp_readonly_db_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t170h')]
  TDLT170hMcpReadonlyDbGuardTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1McpReadonlyCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Hash,
  System.DateUtils,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  CMinCalled = 10;
  CMinReal = 5;
  CIdBase = 100;
  CListId = 2;
  CClockSettleMs = 1200;
  CTouchMinutes = 5;
  CHighShift = 32;
  CFlipMask = $FF;

type
  TSnap = record
    Hash: string;
    Len: Int64;
    Stamp: Int64;
  end;

/// <summary>The last-write time of a file as its 64-bit FILETIME (100 ns ticks), the runner's LastWriteTimeUtc.Ticks.</summary>
function FileStamp(const pPath: string): Int64;
begin
  var D: TWin32FileAttributeData;
  Result:= 0;
  if GetFileAttributesEx(PChar(pPath), GetFileExInfoStandard, @D) then
    Result:= (Int64(D.ftLastWriteTime.dwHighDateTime) shl CHighShift) or D.ftLastWriteTime.dwLowDateTime;
end;

function GetSnap(const pPath: string): TSnap;
begin
  Result.Hash:= THashSHA2.GetHashStringFromFile(pPath, THashSHA2.TSHA2Version.SHA256);
  Result.Len:= TFile.GetSize(pPath);
  Result.Stamp:= FileStamp(pPath);
end;

function SnapEqual(const pA, pB: TSnap): Boolean;
begin
  Result:= SameText(pA.Hash, pB.Hash) and (pA.Len = pB.Len) and (pA.Stamp = pB.Stamp);
end;

/// <summary>The JSON-RPC answers of a `serve` session, one object per stdout line that parses (the runner's per-line try / catch).</summary>
function ParseLines(const pText: string): TArray<TJSONObject>;
begin
  Result:= nil;
  for var Ln: string in pText.Replace(#13#10, #10).Split([#10]) do
  begin
    var V: TJSONValue:= TJSONObject.ParseJSONValue(Ln.Trim);
    if V is TJSONObject then
      Result:= Result + [TJSONObject(V)]
    else
      V.Free;
  end;
end;

procedure FreeAll(const pObjs: TArray<TJSONObject>);
begin
  for var O: TJSONObject in pObjs do
    O.Free;
end;

/// <summary>Copies the fixture sources (.pas and .dpr) of a folder into another, creating it.</summary>
procedure CopyFixture(const pFrom, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var Pat: string in ['*.pas', '*.dpr'] do
    for var F: string in TDirectory.GetFiles(pFrom, Pat) do  // dl:ok taint-path-traversal@2084 -- REVIEWED 2026-12-18 TESTCONVH: pFrom is the repo fixture folder (TDLPaths.Repo of a literal), not user input
      TFile.Copy(F, TPath.Combine(pTo, ExtractFileName(F)), True);
end;

/// <summary>Whether a required property of a tool schema is named in its `required` array.</summary>
function IsRequired(pReq: TJSONArray; const pName: string): Boolean;
begin
  Result:= False;
  if pReq <> nil then
    for var R: TJSONValue in pReq do
      if R.Value = pName then
        Exit(True);
end;

/// <summary>The call arguments derived from one tool's inputSchema (the runner's $callArgs): dry_run true, db skipped, optional properties skipped, required ones by type.</summary>
function CallArgsOf(pTool: TJSONObject; const pFix, pFirstPas: string): TJSONObject;
begin
  Result:= TJSONObject.Create;
  var Props: TJSONObject:= nil;
  var Req: TJSONArray:= nil;
  if pTool.TryGetValue<TJSONObject>('inputSchema.properties', Props) then
  begin
    if not pTool.TryGetValue<TJSONArray>('inputSchema.required', Req) then
      Req:= nil;
    for var P: TJSONPair in Props do
    begin
      var PName: string:= P.JsonString.Value;
      var Ty: string:= '';
      if P.JsonValue is TJSONObject then
        Ty:= TJSONObject(P.JsonValue).GetValue<string>('type', '');
      if PName = 'dry_run' then
        Result.AddPair('dry_run', TJSONTrue.Create)
      else if (PName <> 'db') and IsRequired(Req, PName) then
      begin
        if Ty = 'boolean' then
          Result.AddPair(PName, TJSONFalse.Create)
        else if (Ty = 'integer') or (Ty = 'number') then
          Result.AddPair(PName, TJSONNumber.Create(1))
        else if (PName = 'target') or (PName = 'qname') then
          Result.AddPair(PName, 'TypeFacts.Stamp')
        else if PName = 'path' then
          Result.AddPair(PName, pFix)
        else if PName = 'file' then
          Result.AddPair(PName, TPath.Combine(pFix, pFirstPas))
        else
          Result.AddPair(PName, 'Stamp');  // name / symbol / query and every other required string
      end;
    end;
  end;
  if pTool.GetValue<string>('name', '') = 'rename_symbol' then
  begin
    if Result.GetValue('dry_run') = nil then
      Result.AddPair('dry_run', TJSONTrue.Create);
    if Result.GetValue('new_name') = nil then
      Result.AddPair('new_name', 'StampX');
  end;
end;

/// <summary>One `tools/call` JSON-RPC line.</summary>
function CallLine(pId: Integer; const pName: string; pArgs: TJSONObject): string;
begin
  var Msg: TJSONObject:= TJSONObject.Create;
  try
    Msg.AddPair('jsonrpc', '2.0');
    Msg.AddPair('id', TJSONNumber.Create(pId));
    Msg.AddPair('method', 'tools/call');
    var Par: TJSONObject:= TJSONObject.Create;
    Par.AddPair('name', pName);
    Par.AddPair('arguments', pArgs);
    Msg.AddPair('params', Par);
    Result:= Msg.ToJSON;
  finally
    Msg.Free;
  end;
end;

/// <summary>Pass 2 of the runner: calls every advertised tool and records the three R1 checks from the answers.</summary>
procedure RunAllCalls(pRec: TS8Rec; const pExe, pDb, pWork, pFix: string; const pTools: TArray<TJSONObject>);
begin
  var FirstPas: string:= TPath.GetFileName(TDirectory.GetFiles(pFix, '*.pas')[0]);
  var Lines: TStringList:= TStringList.Create;
  try
    Lines.Add('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}');
    var Id: Integer:= CIdBase;
    var Called: Integer:= 0;
    for var T: TJSONObject in pTools do
    begin
      var Name: string:= T.GetValue<string>('name', '');
      if Name = 'run_compile_check' then
        Continue;  // spawns a compiler: documented as NOT read-only
      Inc(Id);
      Inc(Called);
      Lines.Add(CallLine(Id, Name, CallArgsOf(T, pFix, FirstPas)));
    end;
    pRec.Add('R1 coverage: >= 10 tools called', Called >= CMinCalled, 'called=' + IntToStr(Called));
    var CallReq: string:= TPath.Combine(pWork, 'calls.jsonl');
    TFile.WriteAllText(CallReq, Lines.Text.Replace(#13#10, #10), TEncoding.ASCII);
    var Out2: TDLProcResult:= TDLProcess.RunStdIn(pExe, ['serve', '--db', pDb], CallReq, '', CTimeoutMs);
    var Objs2: TArray<TJSONObject>:= ParseLines(Out2.StdOut);
    try
      var Answered: Integer:= 0;
      var Ok: Integer:= 0;
      for var O: TJSONObject in Objs2 do
        if O.GetValue<Integer>('id', 0) > CIdBase then
        begin
          Inc(Answered);
          var IsErr: Boolean:= False;
          if O.GetValue('error') <> nil then
            IsErr:= True
          else
            O.TryGetValue<Boolean>('result.isError', IsErr);
          if not IsErr then
            Inc(Ok);
        end;
      pRec.Add('R1 every call got an answer', Answered = Called, 'answered=' + IntToStr(Answered) + ' called=' + IntToStr(Called) + ' ok=' + IntToStr(Ok));
      pRec.Add('R1 at least 5 calls were real (non-error) answers', Ok >= CMinReal, 'ok=' + IntToStr(Ok));
    finally
      FreeAll(Objs2);
    end;
  finally
    Lines.Free;
  end;
end;

/// <summary>Pass 1 plus the whole of pass 2: lists the tools, records `tools/list answers`, then calls them all.</summary>
procedure RunSession(pRec: TS8Rec; const pExe, pDb, pWork, pFix: string);
begin
  var ListReq: string:= TPath.Combine(pWork, 'list.jsonl');
  TFile.WriteAllText(ListReq, '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'#10 + '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'#10,
    TEncoding.ASCII);
  var Out1: TDLProcResult:= TDLProcess.RunStdIn(pExe, ['serve', '--db', pDb], ListReq, '', CTimeoutMs);
  var Objs1: TArray<TJSONObject>:= ParseLines(Out1.StdOut);
  try
    var Tools: TArray<TJSONObject>:= nil;  // owned by Objs1
    for var O: TJSONObject in Objs1 do
      if O.GetValue<Integer>('id', -1) = CListId then
      begin
        var Arr: TJSONArray:= nil;
        if O.TryGetValue<TJSONArray>('result.tools', Arr) then
          for var T: TJSONValue in Arr do
            if T is TJSONObject then
              Tools:= Tools + [TJSONObject(T)];
      end;
    pRec.Add('tools/list answers', Length(Tools) > 0, 'count=' + IntToStr(Length(Tools)));
    RunAllCalls(pRec, pExe, pDb, pWork, pFix, Tools);
  finally
    FreeAll(Objs1);
  end;
end;

/// <summary>R4: a deliberate write and an mtime-only touch of a DB copy must be detected by the same snapshot compare.</summary>
procedure RunControls(pRec: TS8Rec; const pDb, pWork: string);
begin
  var Ctl: string:= TPath.Combine(pWork, 'control.sqlite');
  TFile.Copy(pDb, Ctl, True);
  var C0: TSnap:= GetSnap(Ctl);
  pRec.Add('R4 control: identical copy compares equal', SnapEqual(C0, GetSnap(Ctl)));
  var Fs: TFileStream:= TFileStream.Create(Ctl, fmOpenReadWrite);
  try
    Fs.Seek(-1, soEnd);
    var B: Byte:= 0;
    Fs.ReadBuffer(B, 1);
    Fs.Seek(-1, soEnd);
    B:= B xor CFlipMask;
    Fs.WriteBuffer(B, 1);
  finally
    Fs.Free;
  end;
  pRec.Add('R4 control: a one-byte write is detected', not SnapEqual(C0, GetSnap(Ctl)));
  var Ctl2: string:= TPath.Combine(pWork, 'control2.sqlite');
  TFile.Copy(pDb, Ctl2, True);
  var D0: TSnap:= GetSnap(Ctl2);
  TFile.SetLastWriteTimeUtc(Ctl2, IncMinute(TFile.GetLastWriteTimeUtc(Ctl2), CTouchMinutes));
  pRec.Add('R4 control: an mtime-only touch is detected', not SnapEqual(D0, GetSnap(Ctl2)));
end;

procedure TDLT170hMcpReadonlyDbGuardTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1McpReadonlyCheck');
  var Work: string:= TDLWorkDir.New('mcpro');
  try
    var Exe: string:= TT3.Exe;
    var Fix: string:= TPath.Combine(Work, 'fixture');
    CopyFixture(TDLPaths.Repo('tests\fixtures\raise-handle-types'), Fix);
    var Db: string:= TPath.Combine(Work, 'ro.sqlite');
    var Idx: TDLProcResult:= TDLProcess.Run(Exe, ['index', Fix, '--db', Db], '', CTimeoutMs);
    FRec.Add('index exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode));
    Sleep(CClockSettleMs);  // an accidental mtime bump must be distinguishable on coarse clocks
    var Before: TSnap:= GetSnap(Db);
    RunSession(FRec, Exe, Db, Work, Fix);
    var After: TSnap:= GetSnap(Db);
    FRec.Add('R2 DB bytes unchanged', SameText(Before.Hash, After.Hash) and (Before.Len = After.Len));
    FRec.Add('R2 DB mtime unchanged', Before.Stamp = After.Stamp);
    var Side: string:= '';
    for var Suf: string in ['-wal', '-shm', '-journal'] do
      if TFile.Exists(Db + Suf) then
        Side:= Side + (if Side = '' then '' else ',') + Suf;
    FRec.Add('R3 no -wal/-shm/-journal sidecar', Side = '', 'found=' + Side);
    RunControls(FRec, Db, Work);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170hMcpReadonlyDbGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170hMcpReadonlyDbGuardTest.T1McpReadonlyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1McpReadonlyCheck', ['index exits 0', 'tools/list answers', 'R1 coverage: >= 10 tools called', 'R1 every call got an answer',
    'R1 at least 5 calls were real (non-error) answers', 'R2 DB bytes unchanged', 'R2 DB mtime unchanged', 'R3 no -wal/-shm/-journal sidecar',
    'R4 control: identical copy compares equal', 'R4 control: a one-byte write is detected', 'R4 control: an mtime-only touch is detected']);
  TDUnitX.RegisterTestFixture(TDLT170hMcpReadonlyDbGuardTest);

end.