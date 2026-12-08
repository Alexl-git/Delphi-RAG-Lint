unit DLT.T4fs6.McpRenameAtomicProbe;

/// <summary>Twin of run_mcp_rename_atomic_probe.ps1 (1.40 lane mcp, INBOX-139 #3 and #5). A: rename_symbol (dry_run=false) is all-or-nothing: with
/// the test seam DRAGLINT_TEST_FAIL_WRITE_AT=2 the second file write raises, the first (already written) file is restored byte for byte and the
/// call answers isError; without the seam both units are rewritten. B: the MCP freshness probe is throttled: with DRAGLINT_MCP_PROBE_TTL_MS=60000 a
/// file touched between two calls does NOT add the note to the second call, with TTL=0 it does; the first call is fresh in both.</summary>
/// <remarks>5 tests, 1:1 with the runner's Check lines. Live `serve` sessions (TT4fPipe, one JSON line per read, 30 s per answer) on scratch
/// fixtures indexed with `index --project`; the seams are process environment variables scoped around the spawn. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_mcp_rename_atomic_probe.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6McpRenameAtomicProbeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1McpRenameAtomicProbeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_A1 = 'A write #2 fails: the call answers isError';
  ID_A2 = 'A ... and NEITHER unit is left renamed (rolled back)';
  ID_A3 = 'A control (no seam): applied, both units rewritten';
  ID_B1 = 'B control TTL=0: first call fresh (1 item), second carries the note (2 items)';
  ID_B2 = 'B TTL=60000: second call within the window does not re-probe (1 item)';
  ANSWER_MS = 30000;
  EXIT_MS = 10000;
  TOUCH_DAYS = 5 / 1440;
  LIB_SRC = 'unit uLib;'#10#10'interface'#10#10'procedure Helper;'#10#10'implementation'#10#10'procedure Helper;'#10'begin'#10'end;'#10#10'end.'#10;
  USE_SRC = 'unit uUse;'#10#10'interface'#10#10'procedure Go;'#10#10'implementation'#10#10'uses uLib;'#10#10'procedure Go;'#10'begin'#10'  Helper;'#10'end;'#10#10'end.'#10;
  DPR_SRC = 'program P;'#10#10'uses uLib, uUse;'#10#10'begin'#10'  Go;'#10'end.'#10;
  INIT_REQ = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"guard","version":"1"}}}';
  INITED = '{"jsonrpc":"2.0","method":"notifications/initialized"}';
  CALL_FIND = '{"jsonrpc":"2.0","id":%d,"method":"tools/call","params":{"name":"find_symbol","arguments":{"name":"Helper"}}}';
  CALL_RENAME = '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"rename_symbol","arguments":{"qname":"uLib.Helper","to":"HelperRenamed","dry_run":false}}}';

type
  TFixture = record
    Src: string;
    Db: string;
  end;

function NewFixture(pFx: TC4Fx; const pName: string): TFixture;
begin
  pFx.Put(pName + '\src\uLib.pas', LIB_SRC);
  pFx.Put(pName + '\src\uUse.pas', USE_SRC);
  pFx.Put(pName + '\src\P.dpr', DPR_SRC);
  Result.Src:= pFx.P(pName + '\src');
  Result.Db:= TT4fDb.Guard(pFx.P(pName + '\p.sqlite'));
  TS4.SetEnv('DRAGLINT_RULE_CACHE', '0');
  try
    TS2.Go(pFx, ['index', '--project', Result.Src + '\P.dpr', '--db', Result.Db]);
  finally
    TS4.SetEnv('DRAGLINT_RULE_CACHE', '');
  end;
end;

/// <summary>The runners' Ask: sends one line, reads one answer line, parses it (nil on timeout).</summary>
function Ask(pPipe: TT4fPipe; const pLine: string): TJSONObject;
begin
  Result:= nil;
  pPipe.SendLine(pLine);
  var Line: string;
  if pPipe.ReadLine(ANSWER_MS, Line) then
    Result:= TJSONObject.ParseJSONValue(Line) as TJSONObject;
end;

/// <summary>The runners' Open-Session: spawns serve (seam variable scoped around the spawn), initialize + initialized.</summary>
function OpenSession(pFx: TC4Fx; const pDb, pSeam, pSeamValue: string): TT4fPipe;
begin
  if pSeam <> '' then
    TS4.SetEnv(pSeam, pSeamValue);
  try
    Result:= TT4fPipe.Create(TS2.Exe, ['serve', '--db', pDb], pFx.Work);
  finally
    if pSeam <> '' then
      TS4.SetEnv(pSeam, '');
  end;
  Ask(Result, INIT_REQ).Free;
  Result.SendLine(INITED);
end;

/// <summary>Ends a session: stdin EOF, the child gets pMs to exit, else it is killed. The caller frees the pipe.</summary>
procedure StopServe(pPipe: TT4fPipe);
begin
  pPipe.CloseStdIn;
  if not pPipe.WaitExit(EXIT_MS) then
    pPipe.Kill;
end;

function RenameWith(pFx: TC4Fx; const pDb, pFailAt: string): TJSONObject;
begin
  var P: TT4fPipe:= OpenSession(pFx, pDb, (if pFailAt = '' then '' else 'DRAGLINT_TEST_FAIL_WRITE_AT'), pFailAt);
  try
    Result:= Ask(P, CALL_RENAME);
  finally
    StopServe(P);
    P.Free;
  end;
end;

function IsErr(pO: TJSONObject): Boolean;
begin
  Result:= False;
  var R: TJSONObject:= (if pO = nil then nil else pO.GetValue('result') as TJSONObject);
  if R <> nil then
    Result:= R.GetValue<Boolean>('isError', False);
end;

function ItemCount(pO: TJSONObject): Integer;
begin
  Result:= -1;
  var R: TJSONObject:= (if pO = nil then nil else pO.GetValue('result') as TJSONObject);
  var A: TJSONArray:= (if R = nil then nil else R.GetValue<TJSONArray>('content', nil));
  if A <> nil then
    Result:= A.Count;
end;

function Md5Of(const pPath: string): string;
begin
  Result:= THashMD5.GetHashStringFromFile(pPath);
end;

function ProbeRun(pFx: TC4Fx; const pTtl: string; out pN1, pN2: Integer): string;
begin
  var Fix: TFixture:= NewFixture(pFx, 'P' + pTtl);
  var P: TT4fPipe:= OpenSession(pFx, Fix.Db, 'DRAGLINT_MCP_PROBE_TTL_MS', pTtl);
  try
    var R1: TJSONObject:= Ask(P, Format(CALL_FIND, [2]));
    pN1:= ItemCount(R1);
    R1.Free;
    TFile.SetLastWriteTime(Fix.Src + '\uUse.pas', Now + TOUCH_DAYS);
    var R2: TJSONObject:= Ask(P, Format(CALL_FIND, [3]));  // dl:ok magic-literal@5f1a -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    pN2:= ItemCount(R2);
    R2.Free;
    Result:= 'n1=' + IntToStr(pN1) + ' n2=' + IntToStr(pN2);
  finally
    StopServe(P);
    P.Free;
  end;
end;

procedure TDLT4fs6McpRenameAtomicProbeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6ra');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  TS4.SetEnv('DRAGLINT_RENAME_TEST_UNGATED', '1');  // these fixtures do not compile; run_rename_precise proves the gate
  try
    var A: TFixture:= NewFixture(Fx, 'A');
    var H0: string:= Md5Of(A.Src + '\uLib.pas') + Md5Of(A.Src + '\uUse.pas');
    var Ra: TJSONObject:= RenameWith(Fx, A.Db, '2');
    FRec.Add(ID_A1, IsErr(Ra), (if Ra = nil then 'no answer' else Ra.ToJSON));
    Ra.Free;
    FRec.Add(ID_A2, Md5Of(A.Src + '\uLib.pas') + Md5Of(A.Src + '\uUse.pas') = H0);
    var B: TFixture:= NewFixture(Fx, 'B');
    var Rb: TJSONObject:= RenameWith(Fx, B.Db, '');
    FRec.Add(ID_A3, (Rb <> nil) and not IsErr(Rb) and TFile.ReadAllText(B.Src + '\uLib.pas').Contains('HelperRenamed') and
      TFile.ReadAllText(B.Src + '\uUse.pas').Contains('HelperRenamed'), (if Rb = nil then 'no answer' else Rb.ToJSON));
    Rb.Free;
    var N1, N2: Integer;
    var D0: string:= ProbeRun(Fx, '0', N1, N2);
    FRec.Add(ID_B1, (N1 = 1) and (N2 = 2), D0);
    var D6: string:= ProbeRun(Fx, '60000', N1, N2);
    FRec.Add(ID_B2, (N1 = 1) and (N2 = 1), D6);
  finally
    TS4.SetEnv('DRAGLINT_RENAME_TEST_UNGATED', '');
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs6McpRenameAtomicProbeTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6McpRenameAtomicProbeTest.T1McpRenameAtomicProbeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1McpRenameAtomicProbeCheck', [ID_A1, ID_A2, ID_A3, ID_B1, ID_B2]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6McpRenameAtomicProbeTest);

end.
