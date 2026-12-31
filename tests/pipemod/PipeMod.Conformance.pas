unit PipeMod.Conformance;  // dl:ok unit-too-large@2277 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: ONE check list by SPEC 7 (tests\pipemod\PipeMod.Conformance.pas); transports and descriptors are already split out (ConfSession, ConfFixtures)

{ drag-lint 1.67 lane PIPEMOD-CONF (SPEC-PIPEMOD section 7): the conformance suite every data module must pass --
  interface (IPipeModDriver in-process, protocol dl-data 1 out-of-process) + fake (dl-data-fake / TFakeDriver) + this
  suite. One list of checks for every kind; a kind declares through its hello caps which capability-dependent groups
  apply, and a group skipped for a missing capability is REPORTED as skipped, by name (never a silent pass).

  Groups (SPEC 7): C-HELLO, C-FRAME, C-LIST (C-LIST / C-DESC), C-READ, C-WRITE, C-RESUME, C-CANCEL, C-RO, C-OWN,
  C-CRED, C-TMP, C-DEAD, C-OLD, C-CLI, C-MEM.

  Guards against vacuous checks (house lessons):
  * every group has a POSITIVE CONTROL wired to a fake fault switch (or, where no switch can break that group, to a
    named variation of the check's own set-up): with the fake, the suite re-runs the group under the control and
    requires the named outcome to FAIL -- a check that cannot fail is reported as FAIL;
  * expected values are literals / formulas of the fixture descriptor (PipeMod.ConfFixtures), never values read back
    through the module under test;
  * the suite prints run / skipped / failed per group and per module and FAILS on zero checks run.

  Output: one line per outcome -- "PASS|FAIL|SKIP <kind> <group>.<check> [-- detail]" -- then "GROUP ..." lines and
  "SUMMARY kind=<k> mode=<inproc|exe> run=N skipped=S failed=F controls=C". Test-only. }

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  DRagLint.PipeMod.Protocol,  // dl:ok uses-global-census@de31 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: constants only (protocol names, codes, defaults), no global variable
  DRagLint.PipeMod.Wire,  // dl:ok uses-global-census@9da4 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: constants only (protocol names, codes, defaults), no global variable
  DRagLint.PipeMod.Driver,
  PipeMod.ConfSession,  // dl:ok uses-global-census@dea1 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: constants only (protocol names, codes, defaults), no global variable
  PipeMod.ConfFixtures;

const
  /// <summary>The password the C-CRED checks hunt for in every byte the module emits.</summary>
  CONF_CANARY = 'Conf-Canary-Pw-8812';
  /// <summary>C-MEM base: 64 MiB (SPEC 7).</summary>
  CONF_MEM_BASE = Int64(67_108_864);
  /// <summary>C-MEM: batches a module may hold besides its base.</summary>
  CONF_MEM_BATCHES = 3;
  /// <summary>C-MEM bound: 64 MiB + 3 batches of 8 MiB (SPEC 7).</summary>
  CONF_MEM_BOUND = CONF_MEM_BASE + CONF_MEM_BATCHES * PM_DEFAULT_MAX_BATCH_BYTES;

type
  /// <summary>Fault switches / variation a check runs under (the positive controls).</summary>
  TPmConfFaults = record
    /// <summary>Short label printed with the control.</summary>
    Name: string;
    /// <summary>JSON object of switches acting before open (the fake: DL_DATA_FAKE_FAULTS); '' = none.</summary>
    Env: string;
    /// <summary>JSON object merged into the conn of every open; '' = none.</summary>
    Conn: string;
    /// <summary>A check-specific variation of the set-up ('' = none).</summary>
    Variant: string;
    /// <summary>No fault.</summary>
    /// <returns>The record.</returns>
    class function None: TPmConfFaults; static;
    /// <summary>A control.</summary>
    /// <param name="pName">Label.</param>
    /// <param name="pEnv">Pre-open switches.</param>
    /// <param name="pConn">Conn switches.</param>
    /// <param name="pVariant">Variation.</param>
    /// <returns>The record.</returns>
    class function Make(const pName, pEnv, pConn, pVariant: string): TPmConfFaults; static;
  end;

  /// <summary>The module under test.</summary>
  TPmConfTarget = record
    /// <summary>Its kind (equals the dl-data-KIND of its exe).</summary>
    Kind: string;
    /// <summary>The exe (out-of-process); '' = in-process through Factory.</summary>
    ExePath: string;
    /// <summary>The driver factory (in-process).</summary>
    Factory: TPmConfFactory;
    /// <summary>True for the fake: the positive controls run.</summary>
    FaultSwitches: Boolean;
  end;

  /// <summary>Options of a run.</summary>
  TPmConfOptions = record
    /// <summary>The suite's own scratch folder (created; everything is written below it).</summary>
    ScratchDir: string;
    /// <summary>Longest wait for one reply (ms).</summary>
    ReplyTimeoutMs: Cardinal;
    /// <summary>Comma list of group names to run ('' = all).</summary>
    Groups: string;
    /// <summary>C-MEM bound in bytes.</summary>
    MemBoundBytes: Int64;
    /// <summary>module_version the hello must report ('' = not checked).</summary>
    ExpectedVersion: string;
    /// <summary>Defaults: 30 s replies, every group, the SPEC 7 memory bound.</summary>
    /// <param name="pScratch">The scratch folder.</param>
    /// <returns>The options.</returns>
    class function Defaults(const pScratch: string): TPmConfOptions; static;
  end;

  /// <summary>Receives one output line.</summary>
  TPmConfLineProc = reference to procedure(const pLine: string);

  /// <summary>One outcome of a check.</summary>
  TPmConfOutcome = record
    /// <summary>Check name inside its group.</summary>
    Name: string;
    /// <summary>'P' pass, 'F' fail, 'S' skipped.</summary>
    Status: Char;
    /// <summary>Why it failed / was skipped.</summary>
    Detail: string;
  end;

  /// <summary>Collects the outcomes of one run of a group.</summary>
  TPmConfSink = class
  private
    FItems: TList<TPmConfOutcome>;
  public
    /// <summary>Constructor: creates an empty sink.</summary>
    constructor Create;
    /// <summary>Frees the list.</summary>
    destructor Destroy; override;
    /// <summary>Adds a pass / fail outcome.</summary>
    /// <param name="pName">Check name.</param>
    /// <param name="pOk">Passed.</param>
    /// <param name="pDetail">Detail (printed on failure).</param>
    procedure Add(const pName: string; pOk: Boolean; const pDetail: string = '');
    /// <summary>Adds a skipped outcome.</summary>
    /// <param name="pName">Check name.</param>
    /// <param name="pReason">Why.</param>
    procedure Skip(const pName, pReason: string);
    /// <summary>Finds an outcome by name.</summary>
    /// <param name="pName">Check name.</param>
    /// <param name="pOutcome">The outcome.</param>
    /// <returns>False when the check did not report.</returns>
    function Find(const pName: string; out pOutcome: TPmConfOutcome): Boolean;
    /// <summary>The outcomes in order.</summary>
    property Items: TList<TPmConfOutcome> read FItems;
  end;

  /// <summary>One group: runs its sessions under a fault set and reports into the sink.</summary>
  TPmConfCheckProc = reference to procedure(const pFaults: TPmConfFaults; const pSink: TPmConfSink);

  /// <summary>A positive control: under Faults, the outcome MustFail must fail.</summary>
  TPmConfControl = record
    /// <summary>The faults.</summary>
    Faults: TPmConfFaults;
    /// <summary>The outcome that must fail.</summary>
    MustFail: string;
    /// <summary>True when only an out-of-process run can observe it.</summary>
    ProcessOnly: Boolean;
    /// <summary>True when only an in-process run can observe it (the driver's interfaces).</summary>
    InProcOnly: Boolean;
  end;

  /// <summary>Per-group counters.</summary>
  TPmConfGroupStats = record
    /// <summary>Group name.</summary>
    Group: string;
    /// <summary>Outcomes run (pass + fail, controls included).</summary>
    Ran: Integer;
    /// <summary>Outcomes skipped.</summary>
    Skipped: Integer;
    /// <summary>Outcomes failed.</summary>
    Failed: Integer;
  end;

  /// <summary>The conformance suite for one module.</summary>
  /// <remarks>Not thread-safe; one Run per instance. Uses only its scratch folder; never touches anything else on
  /// disk (the fixture it reads is the descriptor's, written by Prepare under the scratch folder).</remarks>
  TPmConformance = class  // dl:ok high-response@c2ef -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: the suite runs every SPEC 7 group against one module: one class by design
  private
    FTarget: TPmConfTarget;
    FFixture: TPmConfFixture;
    FOptions: TPmConfOptions;
    FOut: TPmConfLineProc;
    FRan, FSkipped, FFailed, FControls: Integer;
    FStats: TList<TPmConfGroupStats>;
    FCaps: TArray<string>;
    FSeq: Integer;
    FJobTmp: string;
    FFixtureHash: string;
    FInControl: Boolean;
    procedure Emit(const pLine: string);
    function Mode: string;
    function Wanted(const pGroup: string): Boolean;
    function HasCap(const pCap: string): Boolean;
    function NewDir(const pTag: string): string;
    procedure RunGroup(const pGroup: string; const pNeeds: TArray<string>; const pProc: TPmConfCheckProc;
      const pControls: TArray<TPmConfControl>);
    procedure Count(var pStats: TPmConfGroupStats; const pOutcome: TPmConfOutcome; const pPrefix: string);
    function Spawn(const pFaults: TPmConfFaults; const pEnv: TArray<string> = nil): TPmConfClient;
    function Hello(const pClient: TPmConfClient; const pExtra: string = ''): TJSONObject;
    function Job(const pId: string; pCreateNew: Boolean = False): TPipeModJob;
    function OpenWith(const pClient: TPmConfClient; const pMode: string; const pConn: TJSONObject;
      const pFaults: TPmConfFaults; const pJob: TPipeModJob): TJSONObject;
    function StartRead(const pFaults: TPmConfFaults; out pClient: TPmConfClient; out pWhy: string;
      const pConn: TJSONObject = nil): Boolean;
    function StartWrite(const pFaults: TPmConfFaults; const pDir, pJobId: string; out pClient: TPmConfClient;
      out pWhy: string): Boolean;
    function ReadOf(const pTable: string; pBatchRows: Integer = PM_DEFAULT_BATCH_ROWS): TPipeModRead;
    function Checksum(const pClient: TPmConfClient; const pTable: string; pBatchRows: Integer): TJSONObject;
    function CountRows(const pClient: TPmConfClient; const pTable: string): Int64;
    function FinishTarget(const pClient: TPmConfClient; out pWhy: string): Boolean;
    function WrittenChain(const pFaults: TPmConfFaults; const pClient: TPmConfClient; const pDir, pTable: string): string;
    function SampleHasBlob: Boolean;
    function CompareRows(const pSpec: TPmConfTableSpec; const pRows: TArray<TPipeModRow>; pFirstRow: Int64;
      out pDetail: string): Boolean;
    function CompareSample(const pRows: TArray<TPipeModRow>; const pExpected: TArray<TPipeModRow>;
      const pColumns: TArray<TPipeModColumn>; out pDetail: string): Boolean;
    function WriteTable(const pClient: TPmConfClient; const pTable: string; const pColumns: TArray<TPipeModColumn>;
      const pBatches: TArray<TPmConfBatch>; pFrom: Integer; const pStartChain: string; out pWhy: string): Boolean;
    function BeginWrite(const pClient: TPmConfClient; const pTable: string; const pColumns: TArray<TPipeModColumn>;
      pFirstBatch: Cardinal; const pChain: string; out pWhy: string): Boolean;
    function SendAcked(const pClient: TPmConfClient; const pBatch: TPmConfBatch; out pWhy: string): Boolean;
    function KilledAfterTwoAcks(const pFaults: TPmConfFaults; const pDir, pJob, pTable: string;
      const pColumns: TArray<TPipeModColumn>; const pBatches: TArray<TPmConfBatch>; out pWhy: string): Boolean;
    function CliRun(const pArgs: TArray<string>; const pFaults: TPmConfFaults; out pStdout, pStderr: string): Integer;
    function ConnFile(const pConn: TJSONObject; const pTag: string): string;
    procedure GroupHello(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure CheckCapInterfaces(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupFrame(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupList(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupRead(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupWrite(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupResume(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupCancel(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupReadOnly(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupOwn(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupCred(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupTmp(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupDead(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupOld(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupCli(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupMem(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupMeta(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
    procedure GroupFinish(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
  public
    /// <summary>Creates the suite for one module.</summary>
    /// <param name="pTarget">The module (exe or in-process factory).</param>
    /// <param name="pFixture">Its fixture descriptor (not owned; Prepare is called by Run).</param>
    /// <param name="pOptions">Scratch folder, timeouts, group filter.</param>
    /// <param name="pOut">Receives every output line.</param>
    constructor Create(const pTarget: TPmConfTarget; const pFixture: TPmConfFixture; const pOptions: TPmConfOptions;
      const pOut: TPmConfLineProc);
    /// <summary>Frees the counters.</summary>
    destructor Destroy; override;
    /// <summary>Runs every wanted group, then the C-RO fixture hash check, then prints the summary.</summary>
    /// <returns>True when at least one check ran and none failed.</returns>
    function Run: Boolean;
    /// <summary>Outcomes run (pass + fail).</summary>
    property Ran: Integer read FRan;
    /// <summary>Outcomes skipped (by name).</summary>
    property Skipped: Integer read FSkipped;
    /// <summary>Outcomes failed.</summary>
    property Failed: Integer read FFailed;
    /// <summary>Positive controls run.</summary>
    property Controls: Integer read FControls;
    /// <summary>Counters per group, in run order.</summary>
    property Stats: TList<TPmConfGroupStats> read FStats;
  end;

/// <summary>The group names in run order.</summary>
/// <returns>The names.</returns>
function PmConfGroups: TArray<string>;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.StrUtils,
  System.Hash,
  System.Math,
  DRagLint.PipeMod.ModuleMain;  // dl:ok uses-global-census@ace6 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: constants only (protocol names, codes, defaults), no global variable

const
  G_HELLO = 'C-HELLO';
  G_FRAME = 'C-FRAME';
  G_LIST = 'C-LIST';
  G_READ = 'C-READ';
  G_WRITE = 'C-WRITE';
  G_RESUME = 'C-RESUME';
  G_CANCEL = 'C-CANCEL';
  G_RO = 'C-RO';
  G_OWN = 'C-OWN';
  G_CRED = 'C-CRED';
  G_TMP = 'C-TMP';
  G_DEAD = 'C-DEAD';
  G_OLD = 'C-OLD';
  G_CLI = 'C-CLI';
  G_MEM = 'C-MEM';
  { revision 2 (field-import spec section 7) }
  G_META = 'C-META';
  G_FINISH = 'C-FINISH';
  HELLO_MS = 60000;
  CANCEL_MS = 10000;
  STALL_READ_MS = 15000;
  { The cancelled read has more batches than the client (INBOX_DEPTH) and the pipe can hold, so a module whose host reads no further has to wait. }
  CANCEL_BATCHES = 300;
  { How long the host reads no further after its cancel. The next one is used when the module had sent everything before its reader thread came to
    the cancel, which on a full machine is no fault of the module; one that never looks at a cancel fails all of them. }
  CANCEL_PAUSE_MS: array[0..2] of Cardinal = (100, 2000, 8000);
  CLI_MS = 300000;
  HUGE_FRAME = 16 * 1024 * 1024;
  MIB = 1024 * 1024;
  SMALL_BATCH = 7;
  WRITE_BATCH = 4;
  RESUME_BATCH = 2;
  EXPORT_BATCH = 8;
  MEM_SAMPLE_EVERY = 64;
  TAIL_ROWS = 5;
  { row index of the write session the target refuses: in batch 2 of [1-4] [5] [6-9] }
  REFUSED_ROW = 6;
  NO_AT_BATCH = -2;
  MISSING_TABLE = 'NO_SUCH_TABLE_CONF';
  SAMPLE = 'SAMPLE';
  NOKEY_SAMPLE = 'NOKEYS';
  JOB_DIR = '.dl-data-job';
  JOB_ID_FILE = 'job.id';
  EXIT_PROTOCOL = 2;
  EXIT_DIED = 3;
  CONTROL_REPLY_MS = 10000;
  { the fake's pre-open fault switches (PipeMod.FakeDriver.FAKE_FAULTS_ENV); harmless for every other kind }
  FAKE_FAULTS_ENV_NAME = 'DL_DATA_FAKE_FAULTS';

function PmConfGroups: TArray<string>;
begin
  Result := [G_HELLO, G_FRAME, G_LIST, G_READ, G_WRITE, G_RESUME, G_CANCEL, G_RO, G_OWN, G_CRED, G_TMP, G_DEAD, G_OLD,
    G_CLI, G_MEM, G_META, G_FINISH];
end;

{ ---- small helpers ---- }

function IsMsg(const pMsg: TJSONObject; const pName: string): Boolean;
begin
  Result := (pMsg <> nil) and (PmMessageName(pMsg) = pName);
end;

function ErrorOf(const pMsg: TJSONObject): string;
begin
  Result := if IsMsg(pMsg, PM_T_ERROR) then PmStr(pMsg, 'code') else '';
end;

function Why(const pMsg: TJSONObject; const pClient: TPmConfClient): string;
begin
  if pMsg = nil then
    Result := if pClient <> nil then pClient.Failure else 'no session'
  else if IsMsg(pMsg, PM_T_ERROR) then
    Result := PmStr(pMsg, 'code') + ': ' + PmStr(pMsg, 'msg')
  else
    Result := 'got "' + PmMessageName(pMsg) + '"';
end;

function JsonText(const pText: string): string;
var
  VValue: TJSONString;
begin
  VValue := TJSONString.Create(pText);
  try
    Result := VValue.ToJSON;
  finally
    VValue.Free;
  end;
end;

function ParseObject(const pText: string): TJSONObject;
var
  VValue: TJSONValue;
begin
  VValue := TJSONObject.ParseJSONValue(pText);
  if (VValue is not TJSONObject) then
  begin
    VValue.Free;
    raise EArgumentException.Create('conformance suite bug: not a JSON object: ' + pText);
  end;
  Result := TJSONObject(VValue);
end;

{ adds the members of a JSON object text to an object (replacing same-named ones) }
procedure MergeInto(const pTarget: TJSONObject; const pMembers: string);
var
  VAdd: TJSONObject;
begin
  if pMembers = '' then
    Exit;
  VAdd := ParseObject(pMembers);
  try
    for var VPair in VAdd do
    begin
      pTarget.RemovePair(VPair.JsonString.Value).Free;
      pTarget.AddPair(VPair.JsonString.Value, TJSONValue(VPair.JsonValue.Clone));
    end;
  finally
    VAdd.Free;
  end;
end;

function FileSha256(const pPath: string): string;
var
  VHash: THashSHA2;
  VStream: TFileStream;
  VBuffer: TBytes;
  VRead: Integer;
begin
  VHash := THashSHA2.Create; { SHA-256 }
  VStream := TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    SetLength(VBuffer, MIB);
    repeat
      VRead := VStream.Read(VBuffer[0], Length(VBuffer));
      if VRead > 0 then
        VHash.Update(VBuffer, VRead);
    until VRead <= 0;
  finally
    VStream.Free;
  end;
  Result := VHash.HashAsString;
end;

{ every file below a folder with its hash, sorted: equal snapshots = nothing was written }
function Snapshot(const pDir: string): string;
var
  VLines: TStringList;
begin
  if not TDirectory.Exists(pDir) then
    Exit('<missing>');
  VLines := TStringList.Create;
  try
    for var VPath in TDirectory.GetFileSystemEntries(pDir, TSearchOption.soAllDirectories, nil) do
      if TFile.Exists(VPath) then
        VLines.Add(Copy(VPath, Length(pDir) + 2, MaxInt) + ' ' + FileSha256(VPath))
      else
        VLines.Add(Copy(VPath, Length(pDir) + 2, MaxInt) + '\');
    VLines.Sort;
    Result := VLines.Text;
  finally
    VLines.Free;
  end;
end;

{ the codes of the CLI's "warning <code> ..." stderr lines that are not in pExpected (also when exit 1 came without a
  warning line: then '<none>', so a warnings exit is never accepted blind) }
function UnexpectedWarnings(const pStderr: string; const pExpected: TArray<string>): TArray<string>;
var
  VSeen: Boolean;
  VCode: string;
begin
  Result := nil;
  VSeen := False;
  for var VLine in pStderr.Split([#13#10, #10]) do
    if VLine.StartsWith('warning ') then
    begin
      VSeen := True;
      VCode := VLine.Split([' '])[1];
      if not MatchStr(VCode, pExpected) then
        Result := Result + [VCode];
    end;
  if not VSeen then
    Result := ['<none>'];
end;

{ True when both objects carry the key with the same JSON value }
function SameMember(const pA, pB: TJSONObject; const pKey: string): Boolean;
var
  VA, VB: TJSONValue;
begin
  VA := pA.GetValue(pKey);
  VB := pB.GetValue(pKey);
  Result := (VA <> nil) and (VB <> nil) and (VA.ToJSON = VB.ToJSON);
end;

function ZeroChain: string;
begin
  Result := StringOfChar('0', 64);
end;

{ ---- TPmConfFaults / TPmConfOptions ---- }

class function TPmConfFaults.None: TPmConfFaults;
begin
  Result := Default(TPmConfFaults);
end;

class function TPmConfFaults.Make(const pName, pEnv, pConn, pVariant: string): TPmConfFaults;
begin
  Result.Name := pName;
  Result.Env := pEnv;
  Result.Conn := pConn;
  Result.Variant := pVariant;
end;

class function TPmConfOptions.Defaults(const pScratch: string): TPmConfOptions;
begin
  Result := Default(TPmConfOptions);
  Result.ScratchDir := pScratch;
  Result.ReplyTimeoutMs := CONF_REPLY_MS;
  Result.MemBoundBytes := CONF_MEM_BOUND;
end;

function Control(const pFaults: TPmConfFaults; const pMustFail: string; pProcessOnly: Boolean = False): TPmConfControl;
begin
  Result.Faults := pFaults;
  Result.MustFail := pMustFail;
  Result.ProcessOnly := pProcessOnly;
  Result.InProcOnly := False;
end;

{ A control only an in-process run can observe (it inspects the driver object). }
function ControlInProc(const pFaults: TPmConfFaults; const pMustFail: string): TPmConfControl;
begin
  Result := Control(pFaults, pMustFail);
  Result.InProcOnly := True;
end;

{ ---- TPmConfSink ---- }

constructor TPmConfSink.Create;
begin
  inherited Create;
  FItems := TList<TPmConfOutcome>.Create;
end;

destructor TPmConfSink.Destroy;
begin
  FItems.Free;
  inherited;
end;

procedure TPmConfSink.Add(const pName: string; pOk: Boolean; const pDetail: string);
var
  VOutcome: TPmConfOutcome;
begin
  VOutcome.Name := pName;
  VOutcome.Status := if pOk then 'P' else 'F';
  VOutcome.Detail := pDetail;
  FItems.Add(VOutcome);
end;

procedure TPmConfSink.Skip(const pName, pReason: string);
var
  VOutcome: TPmConfOutcome;
begin
  VOutcome.Name := pName;
  VOutcome.Status := 'S';
  VOutcome.Detail := pReason;
  FItems.Add(VOutcome);
end;

function TPmConfSink.Find(const pName: string; out pOutcome: TPmConfOutcome): Boolean;
begin
  pOutcome := Default(TPmConfOutcome);
  for var VItem in FItems do
    if VItem.Name = pName then
    begin
      pOutcome := VItem;
      Exit(True);
    end;
  Result := False;
end;

{ ---- TPmConformance: plumbing ---- }

constructor TPmConformance.Create(const pTarget: TPmConfTarget; const pFixture: TPmConfFixture;
  const pOptions: TPmConfOptions; const pOut: TPmConfLineProc);
begin
  inherited Create;
  FTarget := pTarget;
  FFixture := pFixture;
  FOptions := pOptions;
  if FOptions.ReplyTimeoutMs = 0 then
    FOptions.ReplyTimeoutMs := CONF_REPLY_MS;
  if FOptions.MemBoundBytes = 0 then
    FOptions.MemBoundBytes := CONF_MEM_BOUND;
  FOut := pOut;
  FStats := TList<TPmConfGroupStats>.Create;
end;

destructor TPmConformance.Destroy;
begin
  FStats.Free;
  inherited;
end;

procedure TPmConformance.Emit(const pLine: string);
begin
  if Assigned(FOut) then
    FOut(pLine);
end;

function TPmConformance.Mode: string;
begin
  Result := if FTarget.ExePath <> '' then 'exe' else 'inproc';
end;

function TPmConformance.Wanted(const pGroup: string): Boolean;
begin
  if FOptions.Groups = '' then
    Exit(True);
  for var VName in FOptions.Groups.Split([',']) do
    if SameText(Trim(VName), pGroup) then
      Exit(True);
  Result := False;
end;

function TPmConformance.HasCap(const pCap: string): Boolean;
begin
  Result := PmHasCap(FCaps, pCap);
end;

function TPmConformance.NewDir(const pTag: string): string;
begin
  Inc(FSeq);
  Result := TPath.Combine(FOptions.ScratchDir, Format('%s-%.3d', [pTag, FSeq]));
end;

procedure TPmConformance.Count(var pStats: TPmConfGroupStats; const pOutcome: TPmConfOutcome; const pPrefix: string);
var
  VLine: string;
begin
  case pOutcome.Status of
    'P':
      begin
        Inc(FRan);
        Inc(pStats.Ran);
        VLine := 'PASS';
      end;
    'S':
      begin
        Inc(FSkipped);
        Inc(pStats.Skipped);
        VLine := 'SKIP';
      end;
  else
    begin
      Inc(FRan);
      Inc(FFailed);
      Inc(pStats.Ran);
      Inc(pStats.Failed);
      VLine := 'FAIL';
    end;
  end;
  VLine := Format('%s %s %s.%s', [VLine, FTarget.Kind, pPrefix, pOutcome.Name]);
  if (pOutcome.Status <> 'P') and (pOutcome.Detail <> '') then
    VLine := VLine + ' -- ' + pOutcome.Detail;
  Emit(VLine);
end;

procedure TPmConformance.RunGroup(const pGroup: string; const pNeeds: TArray<string>; const pProc: TPmConfCheckProc;
  const pControls: TArray<TPmConfControl>);
var
  VStats: TPmConfGroupStats;
  VSink: TPmConfSink;
  VOutcome, VFound: TPmConfOutcome;
  VMissing: string;
begin
  if not Wanted(pGroup) then
    Exit;
  Emit(Format('BEGIN %s %s', [FTarget.Kind, pGroup]));
  VStats := Default(TPmConfGroupStats);
  VStats.Group := pGroup;
  VMissing := '';
  for var VCap in pNeeds do
    if not HasCap(VCap) then
      VMissing := VMissing + ' ' + VCap;
  if VMissing <> '' then
  begin
    VOutcome.Name := '*';
    VOutcome.Status := 'S';
    VOutcome.Detail := 'the kind lacks the capability' + VMissing;
    Count(VStats, VOutcome, pGroup);
    FStats.Add(VStats);
    Exit;
  end;
  VSink := TPmConfSink.Create;
  try
    try
      pProc(TPmConfFaults.None, VSink);
    except
      on E: Exception do
        VSink.Add('suite', False, 'the check raised ' + E.ClassName + ': ' + E.Message);
    end;
    if VSink.Items.Count = 0 then
      VSink.Add('suite', False, 'the group reported nothing');
    for var VItem in VSink.Items do
      Count(VStats, VItem, pGroup);
  finally
    VSink.Free;
  end;
  if FTarget.FaultSwitches then
    for var VControl in pControls do
    begin
      VOutcome.Name := Format('control[%s]', [VControl.Faults.Name]);
      if VControl.ProcessOnly and (FTarget.ExePath = '') then
      begin
        VOutcome.Status := 'S';
        VOutcome.Detail := 'observable out-of-process only';
        Count(VStats, VOutcome, pGroup);
        Continue;
      end;
      if VControl.InProcOnly and (FTarget.ExePath <> '') then
      begin
        VOutcome.Status := 'S';
        VOutcome.Detail := 'observable in-process only';
        Count(VStats, VOutcome, pGroup);
        Continue;
      end;
      Inc(FControls);
      VSink := TPmConfSink.Create;
      try
        FInControl := True;
        try
          pProc(VControl.Faults, VSink);
        except
          on E: Exception do
            VSink.Add('suite', False, E.ClassName + ': ' + E.Message);
        end;
        FInControl := False;
        if VSink.Find(VControl.MustFail, VFound) and (VFound.Status = 'F') then
        begin
          VOutcome.Status := 'P';
          VOutcome.Detail := '';
        end
        else
        begin
          VOutcome.Status := 'F';
          VOutcome.Detail := Format('%s did not fail under the control (a check that cannot fail)%s',
            [VControl.MustFail, if VSink.Find(VControl.MustFail, VFound) then '' else ' -- it did not even report']);
        end;
        Count(VStats, VOutcome, pGroup);
      finally
        VSink.Free;
      end;
    end;
  FStats.Add(VStats);
end;

function TPmConformance.Spawn(const pFaults: TPmConfFaults; const pEnv: TArray<string>): TPmConfClient;
var
  VSession: TPmConfSession;
  VEnv: TArray<string>;
begin
  if FTarget.ExePath <> '' then
  begin
    VEnv := pEnv;
    VEnv := VEnv + [FAKE_FAULTS_ENV_NAME + '=' + pFaults.Env];
    VSession := PmConfProcessSession(FTarget.ExePath, VEnv);
  end
  else
    VSession := PmConfInProcSession(FTarget.Factory(if pFaults.Env <> '' then pFaults.Env else '{}'));
  { a control is expected to break things: it need not wait the full reply time for every reply that never comes }
  Result := TPmConfClient.Create(VSession, if FInControl then Min(FOptions.ReplyTimeoutMs, CONTROL_REPLY_MS) else
    FOptions.ReplyTimeoutMs);
end;

function TPmConformance.Hello(const pClient: TPmConfClient; const pExtra: string): TJSONObject;
var
  VMsg: TJSONObject;
begin
  VMsg := ParseObject('{"t":"hello","protocol":1,"host_version":"conformance","max_frame":' +
    IntToStr(HUGE_FRAME) + '}');
  MergeInto(VMsg, pExtra);
  Result := pClient.Request(VMsg, HELLO_MS);
end;

function TPmConformance.Job(const pId: string; pCreateNew: Boolean): TPipeModJob;
begin
  Result := Default(TPipeModJob);
  Result.Id := pId;
  Result.TmpDir := FJobTmp;
  Result.CreateNew := pCreateNew;
end;

function TPmConformance.OpenWith(const pClient: TPmConfClient; const pMode: string; const pConn: TJSONObject;
  const pFaults: TPmConfFaults; const pJob: TPipeModJob): TJSONObject;
var
  VMsg: TJSONObject;
begin
  VMsg := PmMessage(PM_T_OPEN);
  try
    VMsg.AddPair('mode', pMode);
    MergeInto(pConn, pFaults.Conn);
    VMsg.AddPair('conn', pConn);
    VMsg.AddPair('job', PmJobToJson(pJob));
  except
    VMsg.Free;
    raise;
  end;
  Result := pClient.Request(VMsg);
end;

function TPmConformance.StartRead(const pFaults: TPmConfFaults; out pClient: TPmConfClient; out pWhy: string;
  const pConn: TJSONObject): Boolean;
var
  VReply: TJSONObject;
  VConn: TJSONObject;
begin
  VConn := if pConn <> nil then pConn else FFixture.ReadConn;
  pClient := Spawn(pFaults);
  VReply := Hello(pClient);
  if not IsMsg(VReply, PM_T_HELLO) then
  begin
    VConn.Free;
    pWhy := 'hello: ' + Why(VReply, pClient);
    Exit(False);
  end;
  VReply := OpenWith(pClient, 'read', VConn, pFaults, Job('conf-read'));
  Result := IsMsg(VReply, PM_T_OPENED);
  pWhy := if Result then '' else 'open read: ' + Why(VReply, pClient);
end;

function TPmConformance.StartWrite(const pFaults: TPmConfFaults; const pDir, pJobId: string;
  out pClient: TPmConfClient; out pWhy: string): Boolean;
var
  VReply: TJSONObject;
begin
  pClient := Spawn(pFaults);
  VReply := Hello(pClient);
  if not IsMsg(VReply, PM_T_HELLO) then
  begin
    pWhy := 'hello: ' + Why(VReply, pClient);
    Exit(False);
  end;
  VReply := OpenWith(pClient, PM_CAP_WRITE_NEW, FFixture.WriteConn(pDir), pFaults, Job(pJobId));
  Result := IsMsg(VReply, PM_T_OPENED);
  pWhy := if Result then '' else 'open write-new: ' + Why(VReply, pClient);
end;

function TPmConformance.ReadOf(const pTable: string; pBatchRows: Integer): TPipeModRead;
var
  VSpec: TPmConfTableSpec;
begin
  Result := PmDefaultRead(pTable);
  Result.BatchRows := pBatchRows;
  for var VItem in FFixture.Tables do
    if VItem.Name = pTable then
    begin
      VSpec := VItem;
      if HasCap(PM_CAP_ORDER_BY) and (VSpec.Key <> nil) then
        Result.OrderBy := VSpec.Key;
    end;
end;

function TPmConformance.Checksum(const pClient: TPmConfClient; const pTable: string; pBatchRows: Integer): TJSONObject;
var
  VMsg: TJSONObject;
begin
  VMsg := PmReadToJson(ReadOf(pTable, pBatchRows), 0);
  VMsg.RemovePair('t').Free;
  VMsg.AddPair('t', PM_T_CHECKSUM);
  Result := pClient.Request(VMsg);
end;

function TPmConformance.CountRows(const pClient: TPmConfClient; const pTable: string): Int64;
var
  VReply: TJSONObject;
begin
  VReply := pClient.RequestText('{"t":"count","table":' + JsonText(pTable) + '}');
  Result := if IsMsg(VReply, PM_T_COUNTED) then PmInt(VReply, 'rows', -1) else -1;
end;

{ a kind with the finish cap (excel) shows what was written only after `finish`; the others need nothing }
function TPmConformance.FinishTarget(const pClient: TPmConfClient; out pWhy: string): Boolean;
var
  VReply: TJSONObject;
begin
  pWhy := '';
  if not HasCap(PM_CAP_FINISH) then
    Exit(True);
  VReply := pClient.RequestText('{"t":"finish"}');
  Result := IsMsg(VReply, PM_T_FINISHED);
  if not Result then
    pWhy := 'finish: ' + Why(VReply, pClient);
end;

{ the checksum chain of a table the write session pClient wrote into pDir, else why there is none: asked in that session,
  or -- a kind with the finish cap, whose write session reads nothing -- after finish in a read session of its own }
function TPmConformance.WrittenChain(const pFaults: TPmConfFaults; const pClient: TPmConfClient; const pDir,
  pTable: string): string;
var
  VReader: TPmConfClient;
  VWhy: string;

  function ChainOf(const pOn: TPmConfClient): string;
  var
    VReply: TJSONObject;
  begin
    VReply := Checksum(pOn, pTable, RESUME_BATCH);
    Result := if IsMsg(VReply, PM_T_CHECKSUMMED) then PmStr(VReply, 'chain') else Why(VReply, pOn);
  end;

begin
  if not HasCap(PM_CAP_FINISH) then
    Exit(ChainOf(pClient));
  if not FinishTarget(pClient, VWhy) then
    Exit(VWhy);
  try
    if not StartRead(pFaults, VReader, VWhy, FFixture.ReadBackConn(pDir)) then
      Exit(VWhy);
    Result := ChainOf(VReader);
    VReader.Close;
  finally
    FreeAndNil(VReader);
  end;
end;

function TPmConformance.SampleHasBlob: Boolean;
begin
  for var VColumn in FFixture.SampleColumns do
    if VColumn.Wire = pwBlob then
      Exit(True);
  Result := False;
end;

function TPmConformance.CompareRows(const pSpec: TPmConfTableSpec; const pRows: TArray<TPipeModRow>;
  pFirstRow: Int64; out pDetail: string): Boolean;
var
  VDetail: string;
begin
  pDetail := '';
  for var i := 0 to High(pRows) do
  begin
    if Length(pRows[i]) <> Length(pSpec.Columns) then
    begin
      pDetail := Format('row %d has %d value(s), the table %d column(s)', [pFirstRow + i, Length(pRows[i]),
        Length(pSpec.Columns)]);
      Exit(False);
    end;
    for var c := 0 to High(pSpec.Columns) do
      if not PmConfSameValue(pSpec.Columns[c].Wire, pSpec.Expected(pFirstRow + i, c), pRows[i][c], VDetail) then
      begin
        pDetail := Format('row %d column %s: %s', [pFirstRow + i, pSpec.Columns[c].Name, VDetail]);
        Exit(False);
      end;
  end;
  Result := True;
end;

function TPmConformance.CompareSample(const pRows: TArray<TPipeModRow>; const pExpected: TArray<TPipeModRow>;
  const pColumns: TArray<TPipeModColumn>; out pDetail: string): Boolean;
var
  VDetail: string;
begin
  pDetail := '';
  if Length(pRows) <> Length(pExpected) then
  begin
    pDetail := Format('%d row(s) read back, %d written', [Length(pRows), Length(pExpected)]);
    Exit(False);
  end;
  for var i := 0 to High(pRows) do
    for var c := 0 to High(pColumns) do
      if (Length(pRows[i]) <= c) or not PmConfSameValue(pColumns[c].Wire, pExpected[i][c], pRows[i][c], VDetail) then
      begin
        pDetail := Format('row %d column %s: %s', [i + 1, pColumns[c].Name, VDetail]);
        Exit(False);
      end;
  Result := True;
end;

function TPmConformance.BeginWrite(const pClient: TPmConfClient; const pTable: string;
  const pColumns: TArray<TPipeModColumn>; pFirstBatch: Cardinal; const pChain: string; out pWhy: string): Boolean;
var
  VWrite: TPipeModWrite;
  VReply: TJSONObject;
begin
  VWrite := Default(TPipeModWrite);
  VWrite.Table := pTable;
  VWrite.Columns := pColumns;
  VWrite.FirstBatch := pFirstBatch;
  VWrite.Chain := pChain;
  VReply := pClient.Request(PmWriteToJson(VWrite, 0));
  Result := IsMsg(VReply, PM_T_WRITE_READY);
  pWhy := if Result then '' else 'write-begin: ' + Why(VReply, pClient);
end;

function TPmConformance.SendAcked(const pClient: TPmConfClient; const pBatch: TPmConfBatch; out pWhy: string): Boolean;
var
  VAck: TJSONObject;
begin
  pWhy := '';
  if not pClient.SendBatch(pBatch) then
  begin
    pWhy := Format('batch %d: the module no longer reads', [pBatch.Number]);
    Exit(False);
  end;
  VAck := pClient.WaitFor([PM_T_ACK], CONF_ANY_ID);
  Result := IsMsg(VAck, PM_T_ACK) and (PmInt(VAck, 'batch', -1) = pBatch.Number);
  if not Result then
    pWhy := Format('batch %d: %s', [pBatch.Number, Why(VAck, pClient)]);
end;

{ a write session of job pJob on pDir that wrote batches 0 and 1 of pTable (both acknowledged); then the host is killed }
function TPmConformance.KilledAfterTwoAcks(const pFaults: TPmConfFaults; const pDir, pJob, pTable: string;
  const pColumns: TArray<TPipeModColumn>; const pBatches: TArray<TPmConfBatch>; out pWhy: string): Boolean;
var
  VClient: TPmConfClient;
begin
  Result := StartWrite(pFaults, pDir, pJob, VClient, pWhy);
  try
    Result := Result and BeginWrite(VClient, pTable, pColumns, 0, '', pWhy) and SendAcked(VClient, pBatches[0], pWhy)
      and SendAcked(VClient, pBatches[1], pWhy);
    VClient.Session.Kill;
  finally
    FreeAndNil(VClient);
  end;
end;

function TPmConformance.WriteTable(const pClient: TPmConfClient; const pTable: string;
  const pColumns: TArray<TPipeModColumn>; const pBatches: TArray<TPmConfBatch>; pFrom: Integer;
  const pStartChain: string; out pWhy: string): Boolean;
var
  VEnd, VReply: TJSONObject;
  VRows: Int64;
begin
  if not BeginWrite(pClient, pTable, pColumns, if InRange(pFrom, 0, High(pBatches)) then pBatches[pFrom].Number else 0,
    pStartChain, pWhy) then
    Exit(False);
  for var i := pFrom to High(pBatches) do
    if not SendAcked(pClient, pBatches[i], pWhy) then
      Exit(False);
  VRows := PmConfRowsOf(pBatches, pFrom, High(pBatches));
  VEnd := PmMessage(PM_T_WRITE_END);
  VEnd.AddPair('rows', TJSONNumber.Create(VRows));
  VEnd.AddPair('batches', TJSONNumber.Create(Length(pBatches) - pFrom));
  VEnd.AddPair('chain', PmConfChainOf(pTable, pBatches, pFrom, High(pBatches), pStartChain));
  VReply := pClient.Request(VEnd);
  Result := IsMsg(VReply, PM_T_WRITE_DONE) and (PmInt(VReply, 'rows', -1) = VRows);
  pWhy := if Result then '' else 'write-end: ' + Why(VReply, pClient);
end;

function TPmConformance.ConnFile(const pConn: TJSONObject; const pTag: string): string;
begin
  try
    Result := NewDir(pTag) + '.json';
    TFile.WriteAllText(Result, pConn.ToJSON, TEncoding.UTF8);
  finally
    pConn.Free;  // dl:ok free-of-parameter@e5e1 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: ownership transfer by contract: the conn object goes into the open message, which Request frees
  end;
end;

function TPmConformance.CliRun(const pArgs: TArray<string>; const pFaults: TPmConfFaults; out pStdout,
  pStderr: string): Integer;
var
  VOut, VErr: TStringList;
  VCommand: string;
begin
  if FTarget.ExePath <> '' then
    Exit(PmConfRunExe(FTarget.ExePath, pArgs, [FAKE_FAULTS_ENV_NAME + '=' + pFaults.Env], CLI_MS, pStdout, pStderr,
      VCommand));
  VOut := TStringList.Create;
  VErr := TStringList.Create;
  try
    Result := RunCli(FTarget.Factory(if pFaults.Env <> '' then pFaults.Env else '{}'), pArgs,
      procedure(const pLine: string)
      begin
        VOut.Add(pLine);
      end,
      procedure(const pLine: string)
      begin
        VErr.Add(pLine);
      end);
    pStdout := VOut.Text;
    pStderr := VErr.Text;
  finally
    VErr.Free;
    VOut.Free;
  end;
end;

{ ---- C-HELLO ---- }

{ revision 2: field-meta in the caps <=> the driver implements IPipeModFieldMeta; finish in the caps => it implements
  IPipeModFinisher (the fake implements the finisher behind an opt-in cap). In-process only: an exe hides its driver,
  and its skeleton answers a cap without the interface with E_INTERNAL at hello. }
procedure TPmConformance.CheckCapInterfaces(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VImpl: IPipeModDriver;
  VCaps: TArray<string>;
  VMeta, VFinish: Boolean;
begin
  if FTarget.ExePath <> '' then
  begin
    pSink.Skip('cap-interface', 'exe mode: the driver interfaces are not visible over the pipe');
    Exit;
  end;
  VImpl := FTarget.Factory(if pFaults.Env <> '' then pFaults.Env else '{}')(nil);
  VCaps := VImpl.Caps;
  VMeta := PmHasCap(VCaps, PM_CAP_FIELD_META) = Supports(VImpl, IPipeModFieldMeta);
  VFinish := (not PmHasCap(VCaps, PM_CAP_FINISH)) or Supports(VImpl, IPipeModFinisher);
  pSink.Add('cap-interface', VMeta and VFinish, Format('caps [%s]; IPipeModFieldMeta %s, IPipeModFinisher %s',
    [string.Join(' ', VCaps), BoolToStr(Supports(VImpl, IPipeModFieldMeta), True),
    BoolToStr(Supports(VImpl, IPipeModFinisher), True)]));
end;

procedure TPmConformance.GroupHello(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VClient: TPmConfClient;
  VHello, VFirst: TJSONObject;
  VFirstOk, VRange, VCapsOk, VKind, VBits, VDriver, VMax: Boolean;
  VDetail, VUnknown, VExeName: string;
  VCaps: TArray<string>;
  VDriverValue: TJSONValue;
  VCode: Integer;
begin
  VClient := Spawn(pFaults);
  try
    VHello := Hello(VClient);
    VFirstOk := False;
    VDetail := VClient.Failure;
    if VClient.HaveFirst and (VClient.FirstEvent.Kind = ceFrame) and
      (VClient.FirstEvent.Frame.Kind = PM_FRAME_CONTROL) then
    begin
      VFirst := nil;
      try
        try
          VFirst := PmParseMessage(VClient.FirstEvent.Frame.Payload);
          VFirstOk := (PmMessageName(VFirst) = PM_T_HELLO) and (PmMessageId(VFirst) = 1);
          VDetail := Format('first frame "%s" id %d', [PmMessageName(VFirst), PmMessageId(VFirst)]);
        except
          on E: Exception do
            VDetail := 'first frame is not a message: ' + E.Message;
        end;
      finally
        VFirst.Free;
      end;
    end
    else if VClient.BadFrames.Count > 0 then
      VDetail := 'first bytes are not a frame: ' + VClient.BadFrames[0];
    pSink.Add('first-frame', VFirstOk, VDetail);
    if not IsMsg(VHello, PM_T_HELLO) then
    begin
      for var VName in TArray<string>.Create('protocol-range', 'caps-known', 'kind', 'bitness', 'driver-named',
        'max-frame') do
        pSink.Add(VName, False, 'no hello reply: ' + Why(VHello, VClient));
    end
    else
    begin
      VRange := (PmInt(VHello, 'protocol_min', -1) <= PM_PROTOCOL) and (PmInt(VHello, 'protocol', -1) >= PM_PROTOCOL);
      pSink.Add('protocol-range', VRange, Format('protocol_min %d, protocol %d does not include %d',
        [PmInt(VHello, 'protocol_min', -1), PmInt(VHello, 'protocol', -1), PM_PROTOCOL]));
      VCaps := PmStrArray(VHello, 'caps');
      VUnknown := '';
      for var VCap in VCaps do
        if not PmIsKnownCap(VCap) then
          VUnknown := VUnknown + ' ' + VCap;
      VCapsOk := (VCaps <> nil) and (VUnknown = '') and PmHasCap(VCaps, PM_CAP_READ);
      pSink.Add('caps-known', VCapsOk, Format('caps [%s], unknown [%s], read present: %s', [string.Join(' ', VCaps),
        Trim(VUnknown), BoolToStr(PmHasCap(VCaps, PM_CAP_READ), True)]));
      VExeName := if FTarget.ExePath <> '' then ExtractFileName(FTarget.ExePath) else '';
      VKind := (PmStr(VHello, 'kind') = FTarget.Kind) and ((VExeName = '') or
        SameText(VExeName, 'dl-data-' + FTarget.Kind + '.exe'));
      pSink.Add('kind', VKind, Format('hello kind "%s", expected "%s" (exe %s)', [PmStr(VHello, 'kind'), FTarget.Kind,
        VExeName]));
      VBits := PmInt(VHello, 'bitness', 0) = VClient.Session.Bitness;
      pSink.Add('bitness', VBits, Format('hello bitness %d, the module runs as %d-bit', [PmInt(VHello, 'bitness', 0),
        VClient.Session.Bitness]));
      VDriverValue := VHello.GetValue('driver');
      VDriver := (VDriverValue is TJSONObject) and (PmStr(TJSONObject(VDriverValue), 'name') <> '');
      pSink.Add('driver-named', VDriver, 'hello has no driver.name');
      VMax := InRange(PmInt(VHello, 'max_frame', 0), PM_MIN_MAX_FRAME, HUGE_FRAME);
      pSink.Add('max-frame', VMax, Format('hello max_frame %d', [PmInt(VHello, 'max_frame', 0)]));
      { revision 2: protocol_rev is optional (absent = 1); when present it is this source's revision }
      pSink.Add('protocol-rev', (VHello.GetValue('protocol_rev') = nil) or (PmInt(VHello, 'protocol_rev', -1) =
        PM_PROTOCOL_REV), Format('hello protocol_rev %d, expected %d', [PmInt(VHello, 'protocol_rev', -1),
        PM_PROTOCOL_REV]));
    end;
    CheckCapInterfaces(pFaults, pSink);
    VCode := VClient.Close;
    pSink.Add('closed-exit-0', VCode = PM_EXIT_OK, Format('close gave exit %d (-2 = no closed reply)', [VCode]));
  finally
    FreeAndNil(VClient);
  end;
end;

{ ---- C-META (revision 2, cap field-meta) ---- }

{ The literal labels of the fake's FIELDMETA fixture (PipeMod.FakeDriver FieldMetaColumns), in column order. }
function FieldMetaLabels: TArray<string>;
begin
  Result := ['ID', 'Unit price', 'unit-price', '1st', 'Flag', 'Small', 'Big', 'Ratio', 'Amount', 'Wide', 'Money', 'Born',
    'At', 'Stamp', 'StampZ', 'TimeZ', 'Name', 'Code', 'Notes', 'Raw', 'Data', 'Photo', 'Memo'];
end;

function MetaRequest(const pTable: string; pMeta: Boolean): string;
begin
  Result := '{"t":"describe","table":' + JsonText(pTable) + (if pMeta then ',"meta":true}' else '}');
end;

procedure TPmConformance.GroupMeta(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VClient: TPmConfClient;
  VReply: TJSONObject;
  VMeta: TPipeModTableMeta;
  VWhy, VDetail, VFirst: string;
  VOk, VPlainOk: Boolean;
  VConn: TJSONObject;
  VLabels: TArray<string>;
  VColumns: TJSONValue;
begin
  if not StartRead(pFaults, VClient, VWhy) then
  begin
    for var VSpec in FFixture.Tables do
      pSink.Add('meta.' + VSpec.Name, False, VWhy);
    FreeAndNil(VClient);
    Exit;
  end;
  try
    for var VSpec in FFixture.Tables do
    begin
      VReply := VClient.RequestText(MetaRequest(VSpec.Name, True));
      VOk := IsMsg(VReply, PM_T_DESCRIBED);
      VDetail := Why(VReply, VClient);
      VFirst := '';
      if VOk then
      begin
        VReply.RemovePair('id').Free; { the request id differs per request; the description must not }
        VFirst := VReply.ToJSON;
        try
          VMeta := PmTableMetaFromJson(VReply);
          VOk := (Length(VMeta.Columns) = Length(VSpec.Columns)) and (VMeta.TableLabel <> '');
          VDetail := Format('%d meta column(s) for %d column(s), table label "%s"', [Length(VMeta.Columns),
            Length(VSpec.Columns), VMeta.TableLabel]);
          for var c := 0 to Min(High(VMeta.Columns), High(VSpec.Columns)) do
            if VOk and (VMeta.Columns[c].SourceLabel <> VSpec.Columns[c].Name) then
            begin
              VOk := False;
              VDetail := Format('column %d label "%s", the descriptor says "%s"', [c, VMeta.Columns[c].SourceLabel,
                VSpec.Columns[c].Name]);
            end;
        except
          on E: EPipeModError do
          begin
            VOk := False;
            VDetail := 'meta does not parse: ' + E.Message;
          end;
        end;
      end;
      pSink.Add('meta.' + VSpec.Name, VOk, VDetail);
      VReply := VClient.RequestText(MetaRequest(VSpec.Name, True));
      if VReply <> nil then
        VReply.RemovePair('id').Free;
      pSink.Add('meta-deterministic.' + VSpec.Name, (VFirst <> '') and IsMsg(VReply, PM_T_DESCRIBED) and
        (VReply.ToJSON = VFirst), 'two describes with meta differ: ' + Why(VReply, VClient));
      VReply := VClient.RequestText(MetaRequest(VSpec.Name, False));
      VPlainOk := IsMsg(VReply, PM_T_DESCRIBED) and (VReply.GetValue('table_meta') = nil);
      VColumns := if VReply <> nil then VReply.GetValue('columns') else nil;
      if VPlainOk and (VColumns is TJSONArray) then
        for var VItem in TJSONArray(VColumns) do
          if (VItem is TJSONObject) and (TJSONObject(VItem).GetValue('meta') <> nil) then
            VPlainOk := False;
      pSink.Add('plain-describe-unchanged.' + VSpec.Name, VPlainOk, 'describe without meta carries meta keys: ' +
        Why(VReply, VClient));
    end;
    VClient.Close;
  finally
    FreeAndNil(VClient);
  end;
  if FTarget.Kind <> 'fake' then
    Exit;
  { the fake's FIELDMETA fixture: every key of cap field-meta against its literals }
  VConn := FFixture.ReadConn;
  VConn.AddPair('meta_fixture', TJSONBool.Create(True));
  if not StartRead(pFaults, VClient, VWhy, VConn) then
  begin
    pSink.Add('fieldmeta-literals', False, VWhy);
    FreeAndNil(VClient);
    Exit;
  end;
  try
    VReply := VClient.RequestText(MetaRequest('FIELDMETA', True));
    VOk := IsMsg(VReply, PM_T_DESCRIBED);
    VDetail := Why(VReply, VClient);
    if VOk then
    begin
      VMeta := PmTableMetaFromJson(VReply);
      VLabels := nil;
      for var VCol in VMeta.Columns do
        VLabels := VLabels + [VCol.SourceLabel];
      VOk := (string.Join('|', VLabels) = string.Join('|', FieldMetaLabels)) and (VMeta.TableLabel = 'FieldMeta') and
        (VMeta.Source = 'fake:FIELDMETA') and (VMeta.Columns[3].MaxChars = 17) and (VMeta.Columns[3].ScannedRows = 3) and
        (VMeta.Columns[8].DisplayFormat = '#,##0.00') and (VMeta.Columns[8].FormatDialect = 'excel') and
        (VMeta.Columns[8].DisplayWidth = 14) and (VMeta.Columns[16].DefaultText = 'n/a') and
        (VMeta.Columns[16].DisplayWidth = 25) and (VMeta.Columns[17].EditMask = '>LLL') and
        (VMeta.Columns[18].Description = 'free text') and (VMeta.Columns[18].MaxChars = 500) and
        (VMeta.Columns[0].MaxChars = -1);
      VDetail := Format('labels [%s], table "%s" source "%s"', [string.Join('|', VLabels), VMeta.TableLabel,
        VMeta.Source]);
    end;
    pSink.Add('fieldmeta-literals', VOk, VDetail);
    VClient.Close;
  finally
    FreeAndNil(VClient);
  end;
end;

{ ---- C-FINISH (revision 2, cap finish) ---- }

procedure TPmConformance.GroupFinish(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
const
  FIN_JOB = 'conf-finish';
var
  VFaults: TPmConfFaults;
  VClient: TPmConfClient;
  VDir, VWhy, VDetail, VFirstSha: string;
  VBatches: TArray<TPmConfBatch>;
  VReply, VEnd, VAck: TJSONObject;
  VInfo, VAgain: TPipeModFinishInfo;
  VOk: Boolean;
  VRows: Int64;
begin
  VFaults := pFaults;
  if FTarget.FaultSwitches then
  begin
    if VFaults.Env = '' then
      VFaults.Env := '{"finish_cap":true}';
  end
  else if not HasCap(PM_CAP_FINISH) then
  begin
    pSink.Skip('*', 'the kind lacks the finish capability');
    Exit;
  end;
  VBatches := PmConfEncodeBatches(FFixture.SampleColumns, FFixture.SampleRows, WRITE_BATCH);
  VDir := NewDir('finish');
  VFirstSha := '';
  VInfo := Default(TPipeModFinishInfo);
  if not StartWrite(VFaults, VDir, FIN_JOB, VClient, VWhy) then
  begin
    for var VName in TArray<string>.Create('finish-sha', 'finish-idempotent', 'finish-after-restart') do
      pSink.Add(VName, False, VWhy);
    FreeAndNil(VClient);
    Exit;
  end;
  try
    VOk := BeginWrite(VClient, SAMPLE, FFixture.SampleColumns, 0, '', VWhy);
    VRows := 0;
    for var VBatch in VBatches do
      if VOk then
      begin
        VClient.SendBatch(VBatch);
        VAck := VClient.WaitFor([PM_T_ACK], CONF_ANY_ID);
        Inc(VRows, VBatch.Rows);
        VOk := IsMsg(VAck, PM_T_ACK);
        if not VOk then
          VWhy := 'ack: ' + Why(VAck, VClient);
      end;
    if VOk then
    begin
      VEnd := PmMessage(PM_T_WRITE_END);
      VEnd.AddPair('rows', TJSONNumber.Create(VRows));
      VEnd.AddPair('batches', TJSONNumber.Create(Length(VBatches)));
      VEnd.AddPair('chain', PmConfChainOf(SAMPLE, VBatches, 0, High(VBatches)));
      VReply := VClient.Request(VEnd);
      VOk := IsMsg(VReply, PM_T_WRITE_DONE);
      VWhy := 'write-end: ' + Why(VReply, VClient);
    end;
    if VOk then
    begin
      VReply := VClient.RequestText('{"t":"finish"}');
      VOk := IsMsg(VReply, PM_T_FINISHED);
      VDetail := Why(VReply, VClient);
      if VOk then
      begin
        VInfo := PmFinishedFromJson(VReply);
        VOk := FileExists(VInfo.FileName) and SameText(FileSha256(VInfo.FileName), VInfo.Sha256) and
          (TFile.GetSize(VInfo.FileName) = VInfo.Bytes);
        VDetail := Format('finished %s bytes %d sha %s; the file says sha %s', [VInfo.FileName, VInfo.Bytes,
          VInfo.Sha256, if FileExists(VInfo.FileName) then FileSha256(VInfo.FileName) else '<missing>']);
        VFirstSha := VInfo.Sha256;
      end;
      pSink.Add('finish-sha', VOk, VDetail);
      VReply := VClient.RequestText('{"t":"finish"}');
      VOk := IsMsg(VReply, PM_T_FINISHED);
      if VOk then
      begin
        VAgain := PmFinishedFromJson(VReply);
        VOk := (VAgain.Sha256 = VFirstSha) and (VAgain.FileName = VInfo.FileName);
      end;
      pSink.Add('finish-idempotent', VOk, 'a second finish differs: ' + Why(VReply, VClient));
    end
    else
      for var VName in TArray<string>.Create('finish-sha', 'finish-idempotent') do
        pSink.Add(VName, False, VWhy);
    VClient.Close;
  finally
    FreeAndNil(VClient);
  end;
  { a new session on the same job-owned target: finish alone rebuilds the same bytes }
  if StartWrite(VFaults, VDir, FIN_JOB, VClient, VWhy) then
  try
    VReply := VClient.RequestText('{"t":"finish"}');
    VOk := IsMsg(VReply, PM_T_FINISHED) and (VFirstSha <> '') and (PmFinishedFromJson(VReply).Sha256 = VFirstSha);
    pSink.Add('finish-after-restart', VOk, 'finish after a restart: ' + Why(VReply, VClient));
    VClient.Close;
  finally
    FreeAndNil(VClient);
  end
  else
  begin
    pSink.Add('finish-after-restart', False, VWhy);
    FreeAndNil(VClient);
  end;
end;

{ ---- C-FRAME ---- }

procedure TPmConformance.GroupFrame(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VClient: TPmConfClient;
  VReply: TJSONObject;
  VRead: TPmConfRead;
  VWhy, VPad: string;
  VCode: Integer;
  VKeyOk, VUnknownOk, VAlive: Boolean;

  { a session that must end with E_PROTOCOL and exit 2 after pSend }
  procedure Refused(const pName: string; const pSend: TProc<TPmConfClient>);
  var
    VC: TPmConfClient;
    VErr: TJSONObject;
    VExit: Integer;
  begin
    VC := Spawn(pFaults);
    try
      if not IsMsg(Hello(VC), PM_T_HELLO) then
      begin
        pSink.Add(pName, False, 'hello: ' + VC.Failure);
        Exit;
      end;
      pSend(VC);
      VErr := VC.WaitFor([PM_T_ERROR], CONF_ANY_ID);
      VExit := VC.Finish;
      pSink.Add(pName, (ErrorOf(VErr) = E_PROTOCOL) and (VExit = EXIT_PROTOCOL),
        Format('%s, exit %d (want E_PROTOCOL, exit 2)', [Why(VErr, VC), VExit]));
    finally
      FreeAndNil(VC);
    end;
  end;

begin
  { session 1: unknown keys / messages, every frame well formed }
  VClient := Spawn(pFaults);
  try
    VReply := Hello(VClient, '{"x_future_key":{"nested":[1,2,3]}}');
    VKeyOk := IsMsg(VReply, PM_T_HELLO);
    VWhy := Why(VReply, VClient);
    if VKeyOk then
    begin
      OpenWith(VClient, 'read', FFixture.ReadConn, pFaults, Job('conf-frame'));
      VReply := VClient.RequestText('{"t":"list-tables","x_future_key":true}');
      VKeyOk := IsMsg(VReply, PM_T_TABLES);
      VWhy := 'list-tables with an unknown key: ' + Why(VReply, VClient);
    end;
    pSink.Add('unknown-key-ignored', VKeyOk, VWhy);
    VReply := VClient.RequestText('{"t":"x-conformance-teleport"}');
    VUnknownOk := (ErrorOf(VReply) = E_UNSUPPORTED) and not PmBool(VReply, 'fatal', True);
    pSink.Add('unknown-message-not-fatal', VUnknownOk, Why(VReply, VClient) + ' (want E_UNSUPPORTED, fatal false)');
    VAlive := CountRows(VClient, FFixture.KeyedTable) = FFixture.Table(FFixture.KeyedTable).Rows;
    pSink.Add('alive-after-unknown', VAlive, 'count after the unknown message: ' + VClient.Failure);
    VRead := VClient.Read(ReadOf(FFixture.KeyedTable));
    VCode := VClient.Close;
    pSink.Add('frames-well-formed', (VClient.BadFrames.Count = 0) and (VClient.StrayFrames = 0) and VRead.Done and  // dl:ok boolean-expression-complexity@8b5d -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: one outcome = the conjunction of the protocol facts the check asserts; its detail text names each
      (VRead.Failure = '') and (VRead.RowsBeforeBegin = 0) and (VCode = PM_EXIT_OK), Format('bad [%s], stray %d, ' +
      'read done %s (%s), R before read-begin %d, exit %d', [VClient.BadFrames.CommaText, VClient.StrayFrames,
      BoolToStr(VRead.Done, True), VRead.Failure, VRead.RowsBeforeBegin, VCode]));
  finally
    FreeAndNil(VClient);
  end;
  { session 2: a negotiated 1 MiB max_frame is honoured; a larger host frame is refused }
  VClient := Spawn(pFaults);
  try
    VReply := Hello(VClient, Format('{"max_frame":%d}', [PM_MIN_MAX_FRAME]));
    pSink.Add('max-frame-negotiated', IsMsg(VReply, PM_T_HELLO) and (PmInt(VReply, 'max_frame', 0) <= PM_MIN_MAX_FRAME),
      Why(VReply, VClient) + Format(' max_frame %d', [if VReply <> nil then PmInt(VReply, 'max_frame', 0) else -1]));
    OpenWith(VClient, 'read', FFixture.ReadConn, pFaults, Job('conf-frame'));
    VRead := VClient.Read(ReadOf(if FFixture.BlobTable <> '' then FFixture.BlobTable else FFixture.KeyedTable));
    pSink.Add('max-frame-honoured', VRead.Done and (VRead.MaxPayload <= PM_MIN_MAX_FRAME), Format('read done %s (%s ' +
      '%s), largest payload %d', [BoolToStr(VRead.Done, True), VRead.ErrorCode, VRead.Failure, VRead.MaxPayload]));
    VClient.Close;
  finally
    FreeAndNil(VClient);
  end;
  { session 3: a host frame over the negotiated max_frame is refused (its own session: independent of the read) }
  VClient := Spawn(pFaults);
  try
    Hello(VClient, Format('{"max_frame":%d}', [PM_MIN_MAX_FRAME]));
    VPad := StringOfChar('a', PM_MIN_MAX_FRAME + PM_MIN_MAX_FRAME div 2);
    VReply := ParseObject('{"t":"count","table":"X","pad":"' + VPad + '"}');
    try
      VClient.Session.SendMsg(VReply);
    finally
      VReply.Free;
    end;
    VReply := VClient.WaitFor([PM_T_ERROR], CONF_ANY_ID);
    VCode := VClient.Finish;
    pSink.Add('oversize-frame-refused', (ErrorOf(VReply) = E_PROTOCOL) and (VCode = EXIT_PROTOCOL),
      Format('%s, exit %d', [Why(VReply, VClient), VCode]));
  finally
    FreeAndNil(VClient);
  end;
  Refused('unknown-type-refused',
    procedure(pC: TPmConfClient)
    begin
      pC.Session.Send(Ord('X'), TEncoding.UTF8.GetBytes('{}'));
    end);
  Refused('bad-magic-refused',
    procedure(pC: TPmConfClient)
    begin
      pC.Session.SendRaw(TBytes.Create(Ord('X'), Ord('Y'), Ord('J'), 0, 2, 0, 0, 0, Ord('{'), Ord('}')));
    end);
  Refused('unknown-flag-refused',
    procedure(pC: TPmConfClient)
    begin
      pC.Session.SendRaw(TBytes.Create(Ord('D'), Ord('L'), Ord('J'), 1, 2, 0, 0, 0, Ord('{'), Ord('}')));
    end);
end;

{ ---- C-LIST / C-DESC ---- }

procedure TPmConformance.GroupList(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VClient: TPmConfClient;
  VWhy, VDetail: string;
  VReply: TJSONObject;
  VTables: TArray<TPipeModTable>;
  VInfo: TPipeModTableInfo;
  VFound, VOk: Boolean;
  VKind: string;
begin
  if not StartRead(pFaults, VClient, VWhy) then
  begin
    for var VSpec in FFixture.Tables do
      pSink.Add('list.' + VSpec.Name, False, VWhy);
    FreeAndNil(VClient);
    Exit;
  end;
  try
    VReply := VClient.RequestText('{"t":"list-tables"}');
    VTables := nil;
    if IsMsg(VReply, PM_T_TABLES) then
      VTables := PmTablesFromJson(VReply);
    for var VSpec in FFixture.Tables do
    begin
      VFound := False;
      VKind := '';
      for var VTable in VTables do
        if VTable.Name = VSpec.Name then
        begin
          VFound := True;
          VKind := VTable.Kind;
        end;
      pSink.Add('list.' + VSpec.Name, VFound and (VKind = VSpec.Kind), if not VFound then 'not listed (' +
        Why(VReply, VClient) + ')' else Format('kind "%s", expected "%s"', [VKind, VSpec.Kind]));
    end;
    pSink.Add('list.exactly-the-fixture', Length(VTables) = Length(FFixture.Tables), Format('%d table(s) listed, ' +
      'the fixture has %d', [Length(VTables), Length(FFixture.Tables)]));
    for var VSpec in FFixture.Tables do
    begin
      VReply := VClient.RequestText('{"t":"describe","table":' + JsonText(VSpec.Name) + '}');
      VOk := IsMsg(VReply, PM_T_DESCRIBED);
      VDetail := Why(VReply, VClient);
      if VOk then
      begin
        VInfo := PmTableInfoFromJson(VReply);
        VOk := Length(VInfo.Columns) = Length(VSpec.Columns);
        VDetail := Format('%d column(s), expected %d', [Length(VInfo.Columns), Length(VSpec.Columns)]);
        for var c := 0 to Min(High(VInfo.Columns), High(VSpec.Columns)) do
          if VOk and ((VInfo.Columns[c].Name <> VSpec.Columns[c].Name) or (VInfo.Columns[c].Wire <>
            VSpec.Columns[c].Wire) or (VInfo.Columns[c].Key <> VSpec.Columns[c].Key) or (VInfo.Columns[c].Nullable <>
            VSpec.Columns[c].Nullable)) then
          begin
            VOk := False;
            VDetail := Format('column %d: %s %s key=%s nullable=%s, expected %s %s key=%s nullable=%s', [c,
              VInfo.Columns[c].Name, PmWireName(VInfo.Columns[c].Wire), BoolToStr(VInfo.Columns[c].Key, True),
              BoolToStr(VInfo.Columns[c].Nullable, True), VSpec.Columns[c].Name, PmWireName(VSpec.Columns[c].Wire),
              BoolToStr(VSpec.Columns[c].Key, True), BoolToStr(VSpec.Columns[c].Nullable, True)]);
          end;
        if VOk and (string.Join(',', VInfo.Key) <> string.Join(',', VSpec.Key)) then
        begin
          VOk := False;
          VDetail := Format('key [%s], expected [%s]', [string.Join(',', VInfo.Key), string.Join(',', VSpec.Key)]);
        end;
      end;
      pSink.Add('describe.' + VSpec.Name, VOk, VDetail);
    end;
    VReply := VClient.RequestText('{"t":"describe","table":"' + MISSING_TABLE + '"}');
    pSink.Add('describe.missing-refused', (ErrorOf(VReply) = E_NO_TABLE) and
      (CountRows(VClient, FFixture.KeyedTable) >= 0), Why(VReply, VClient) + ' (want E_NO_TABLE, module alive)');
    VClient.Close;
  finally
    FreeAndNil(VClient);
  end;
end;

{ ---- C-READ ---- }

procedure TPmConformance.GroupRead(const pFaults: TPmConfFaults; const pSink: TPmConfSink);  // dl:ok cyclomatic-complexity@2fe3 -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: one SPEC 7 group = one check list; every named check reports in place, also when an earlier step failed
var
  VClient: TPmConfClient;
  VWhy, VDetail: string;
  VRead, VSmall, VOne, VCapped: TPmConfRead;
  VRequest: TPipeModRead;
  VSpec: TPmConfTableSpec;
  VOk: Boolean;
  VSkip, VMaxRow: Int64;
  VReply: TJSONObject;
  VBatches: Integer;
  VNames: TArray<string>;
  VCap, VAcc, VInBatch: Integer;
  VExpected, VGot: string;
  VProblems: TArray<string>;
begin
  if not StartRead(pFaults, VClient, VWhy) then
  begin
    pSink.Add('read.' + FFixture.KeyedTable, False, VWhy);
    FreeAndNil(VClient);
    Exit;
  end;
  try
    { every value of every small table, against the descriptor (the keyed table first: the controls break it) }
    VNames := [FFixture.KeyedTable];
    for var VItem in FFixture.Tables do
      if VItem.CheckAll and (VItem.Name <> FFixture.KeyedTable) then
        VNames := VNames + [VItem.Name];
    for var VTable in VNames do
    begin
      VSpec := FFixture.Table(VTable);
      VRead := VClient.Read(ReadOf(VTable));
      VOk := VRead.Done and (VRead.RowCount = VSpec.Rows) and (Length(VRead.Rows) = VSpec.Rows);
      VDetail := Format('done %s %s %s, rows %d/%d, expected %d', [BoolToStr(VRead.Done, True), VRead.ErrorCode,
        VRead.Failure, VRead.RowCount, Length(VRead.Rows), VSpec.Rows]);
      if VOk then
        VOk := CompareRows(VSpec, VRead.Rows, 1, VDetail);
      pSink.Add('read.' + VTable, VOk, VDetail);
      pSink.Add('read-end.' + VTable, VRead.Done and (VRead.EndRows = VRead.RowCount) and  // dl:ok boolean-expression-complexity@387e -- REVIEWED 2026-12-05 v167 PIPEMOD-CONF: one outcome = the conjunction of the protocol facts the check asserts; its detail text names each
        (VRead.EndBatches = Length(VRead.BatchRows)) and (VRead.EndChain = VRead.HostChain) and
        (VRead.EndId = VRead.RequestId) and (VRead.RowsBeforeBegin = 0), Format('read-end rows %d batches %d chain %s ' +
        'id %d; host: rows %d batches %d chain %s id %d', [VRead.EndRows, VRead.EndBatches, VRead.EndChain,
        VRead.EndId, VRead.RowCount, Length(VRead.BatchRows), VRead.HostChain, VRead.RequestId]));
    end;
    VSpec := FFixture.Table(FFixture.KeyedTable);
    { order_by }
    if HasCap(PM_CAP_ORDER_BY) then
    begin
      VRequest := ReadOf(FFixture.KeyedTable);
      VRead := VClient.Read(VRequest);
      VOk := VRead.Done and (VRead.Rows <> nil);
      for var i := 1 to High(VRead.Rows) do
        VOk := VOk and (VRead.Rows[i][0].AsInt > VRead.Rows[i - 1][0].AsInt);
      pSink.Add('order-by', VOk, 'rows not in ascending key order: ' + VRead.ErrorCode + ' ' + VRead.Failure);
    end
    else
    begin
      pSink.Skip('order-by', 'the kind lacks the order-by capability');
      VRequest := PmDefaultRead(FFixture.KeyedTable);
      { a kind without keys (Excel) is refused on its first column: the refusal is the skeleton's, whatever the column }
      VRequest.OrderBy := VSpec.Key;
      if VRequest.OrderBy = nil then
        VRequest.OrderBy := TArray<string>.Create(VSpec.Columns[0].Name);
      VRead := VClient.Read(VRequest);
      pSink.Add('order-by.refused-without-cap', VRead.ErrorCode = E_UNSUPPORTED, 'got ' + VRead.ErrorCode + ' ' +
        VRead.Failure + ' (want E_UNSUPPORTED)');
    end;
    { skip_rows: exactly the tail }
    VSkip := Max(0, VSpec.Rows - TAIL_ROWS);
    VRequest := ReadOf(FFixture.KeyedTable);
    VRequest.SkipRows := VSkip;
    VRead := VClient.Read(VRequest);
    VOk := VRead.Done and (Length(VRead.Rows) = VSpec.Rows - VSkip);
    VDetail := Format('%d row(s) after skip_rows %d, expected %d (%s %s)', [Length(VRead.Rows), VSkip,
      VSpec.Rows - VSkip, VRead.ErrorCode, VRead.Failure]);
    if VOk then
      VOk := CompareRows(VSpec, VRead.Rows, VSkip + 1, VDetail);
    pSink.Add('skip-rows', VOk, VDetail);
    { batch_rows }
    VSmall := VClient.Read(ReadOf(FFixture.KeyedTable, SMALL_BATCH));
    VBatches := (VSpec.Rows + SMALL_BATCH - 1) div SMALL_BATCH;
    VOk := VSmall.Done and (Length(VSmall.BatchRows) = VBatches);
    for var i := 0 to High(VSmall.BatchRows) do
      VOk := VOk and (VSmall.BatchRows[i] <= SMALL_BATCH) and (VSmall.BatchNumbers[i] = Cardinal(i));
    pSink.Add('batch-rows', VOk, Format('%d batch(es) for batch_rows %d, expected %d, numbered from 0 (%s)',
      [Length(VSmall.BatchRows), SMALL_BATCH, VBatches, VSmall.Failure]));
    { max_batch_bytes: a batch closes once it passes the cap (so at most one row over it) }
    { the boundaries are a function of the encoded bytes (SPEC 3.4): a batch closes once its payload (header
      included) reaches the cap. A read with batch_rows 1 gives every row's encoded size, so the batch sequence under
      a cap of one largest row is predictable exactly. }
    VOne := VClient.Read(ReadOf(FFixture.KeyedTable, 1));
    VMaxRow := 0;
    for var VSize in VOne.PayloadSizes do
      VMaxRow := Max(VMaxRow, VSize - PM_ROWS_HEADER);
    { two caps, whatever the fixture's size: header + 1 byte (every row closes its batch) and one largest row (rows
      share a batch until they reach it) }
    VOk := VOne.Done and (VOne.RowCount = VSpec.Rows);
    VProblems := nil;
    for VCap in TArray<Integer>.Create(PM_ROWS_HEADER + 1, Integer(VMaxRow) + PM_ROWS_HEADER + 1) do
    begin
      VExpected := '';
      VAcc := PM_ROWS_HEADER;
      VInBatch := 0;
      for var VSize in VOne.PayloadSizes do
      begin
        Inc(VAcc, VSize - PM_ROWS_HEADER);
        Inc(VInBatch);
        if VAcc >= VCap then
        begin
          VExpected := VExpected + IntToStr(VInBatch) + ' ';
          VAcc := PM_ROWS_HEADER;
          VInBatch := 0;
        end;
      end;
      if VInBatch > 0 then
        VExpected := VExpected + IntToStr(VInBatch) + ' ';
      VRequest := ReadOf(FFixture.KeyedTable);
      VRequest.MaxBatchBytes := VCap;
      VCapped := VClient.Read(VRequest);
      VGot := '';
      for var VCount in VCapped.BatchRows do
        VGot := VGot + IntToStr(VCount) + ' ';
      if not (VCapped.Done and (VCapped.RowCount = VSpec.Rows) and (VGot = VExpected)) then
      begin
        VOk := False;
        VProblems := VProblems + [Format('max_batch_bytes %d: batch row counts [%s], expected [%s] (%s %s)', [VCap,
          Trim(VGot), Trim(VExpected), VCapped.ErrorCode, VCapped.Failure])];
      end;
    end;
    pSink.Add('max-batch-bytes', VOk, if VOne.Done then string.Join('; ', VProblems) else 'the batch_rows 1 read: ' +
      VOne.ErrorCode + ' ' + VOne.Failure);
    { checksum = the chain of the same read, no rows travel }
    VReply := Checksum(VClient, FFixture.KeyedTable, SMALL_BATCH);
    pSink.Add('checksum', IsMsg(VReply, PM_T_CHECKSUMMED) and (PmStr(VReply, 'chain') = VSmall.EndChain) and
      (PmInt(VReply, 'rows', -1) = VSpec.Rows), Why(VReply, VClient) + ' vs read chain ' + VSmall.EndChain);
    { count }
    VProblems := nil;
    for var VItem in FFixture.Tables do
      if VItem.CheckAll and (CountRows(VClient, VItem.Name) <> VItem.Rows) then
        VProblems := VProblems + [Format('%s: %d, expected %d', [VItem.Name, CountRows(VClient, VItem.Name),
          VItem.Rows])];
    pSink.Add('count', VProblems = nil, string.Join('; ', VProblems));
    { blob chunks }
    if FFixture.BlobTable = '' then
      pSink.Skip('blob-chunks', 'the fixture has no blob table')
    else
    begin
      VRead := VClient.Read(ReadOf(FFixture.BlobTable));
      pSink.Add('blob-chunks', VRead.Done and (VRead.ChunkCount > 0) and (VRead.MaxChunk <= PM_BLOB_CHUNK)
        and (VRead.Failure = ''), Format('%d chunk(s), largest %d, %s %s', [VRead.ChunkCount,
        VRead.MaxChunk, VRead.ErrorCode, VRead.Failure]));
    end;
    { unsupported type }
    if FFixture.UnsupportedTable = '' then
      pSink.Skip('unsupported-type-refused', 'the fixture has no column without a wire type')
    else
    begin
      VRead := VClient.Read(ReadOf(FFixture.UnsupportedTable));
      VRequest := ReadOf(FFixture.UnsupportedTable);
      SetLength(VRequest.Columns, 1);
      VRequest.Columns[0].Name := FFixture.Table(FFixture.UnsupportedTable).Columns[0].Name;
      VSmall := VClient.Read(VRequest);
      pSink.Add('unsupported-type-refused', (VRead.ErrorCode = E_TYPE_UNSUPPORTED) and (VRead.RowCount = 0) and
        VSmall.Done, Format('whole table: %s with %d row(s); key column only: done %s', [VRead.ErrorCode,
        VRead.RowCount, BoolToStr(VSmall.Done, True)]));
    end;
    VRead := VClient.Read(ReadOf(MISSING_TABLE));
    pSink.Add('missing-table-refused', VRead.ErrorCode = E_NO_TABLE, 'got ' + VRead.ErrorCode + ' ' + VRead.Failure);
    VClient.Close;
  finally
    FreeAndNil(VClient);
  end;
end;

{ ---- C-WRITE ---- }

procedure TPmConformance.GroupWrite(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VClient: TPmConfClient;
  VBatches: TArray<TPmConfBatch>;
  VDir, VWhy, VDetail, VRefusal: string;
  VAcksOk, VOk: Boolean;
  VAck, VReply, VEnd: TJSONObject;
  VRows: Int64;
  VRead: TPmConfRead;
  VInfo: TPipeModTableInfo;
  VFaults: TPmConfFaults;
begin
  VBatches := PmConfEncodeBatches(FFixture.SampleColumns, FFixture.SampleRows, WRITE_BATCH);
  { W1: write, acks, write-done, count, read back }
  VDir := NewDir('write');
  if not StartWrite(pFaults, VDir, 'conf-w1', VClient, VWhy) then
  begin
    for var VName in TArray<string>.Create('write-ready', 'acks', 'write-done', 'count-after-write', 'read-back-types',
      'read-back-values') do
      pSink.Add(VName, False, VWhy);
    FreeAndNil(VClient);
    Exit;
  end;
  try
    VOk := BeginWrite(VClient, SAMPLE, FFixture.SampleColumns, 0, '', VWhy);
    pSink.Add('write-ready', VOk, VWhy);
    VAcksOk := VOk;
    VRows := 0;
    VDetail := VWhy;
    for var VBatch in VBatches do
      if VAcksOk then
      begin
        VClient.SendBatch(VBatch);
        VAck := VClient.WaitFor([PM_T_ACK], CONF_ANY_ID);
        Inc(VRows, VBatch.Rows);
        VAcksOk := IsMsg(VAck, PM_T_ACK) and (PmInt(VAck, 'batch', -1) = VBatch.Number) and
          (PmInt(VAck, 'rows_total', -1) = VRows);
        if not VAcksOk then
          VDetail := Format('batch %d: %s (rows_total %d expected)', [VBatch.Number, Why(VAck, VClient), VRows]);
      end;
    pSink.Add('acks', VAcksOk, VDetail);
    VEnd := PmMessage(PM_T_WRITE_END);
    VEnd.AddPair('rows', TJSONNumber.Create(VRows));
    VEnd.AddPair('batches', TJSONNumber.Create(Length(VBatches)));
    VEnd.AddPair('chain', PmConfChainOf(SAMPLE, VBatches, 0, High(VBatches)));
    VReply := VClient.Request(VEnd);
    pSink.Add('write-done', IsMsg(VReply, PM_T_WRITE_DONE) and (PmInt(VReply, 'rows', -1) = Length(FFixture.SampleRows)),
      Why(VReply, VClient));
    VRows := CountRows(VClient, SAMPLE);
    pSink.Add('count-after-write', VRows = Length(FFixture.SampleRows), Format('count %d', [VRows]));
    if HasCap(PM_CAP_FINISH) then
    begin
      VOk := FinishTarget(VClient, VDetail);
      pSink.Add('finish-before-read-back', VOk, VDetail);
    end;
    VClient.Close;
  finally
    FreeAndNil(VClient);
  end;
  if StartRead(pFaults, VClient, VWhy, FFixture.ReadBackConn(VDir)) then
    try
      VReply := VClient.RequestText('{"t":"describe","table":"' + SAMPLE + '"}');
      VOk := IsMsg(VReply, PM_T_DESCRIBED);
      VDetail := Why(VReply, VClient);
      if VOk then
      begin
        VInfo := PmTableInfoFromJson(VReply);
        VOk := Length(VInfo.Columns) = Length(FFixture.SampleColumns);
        for var c := 0 to Min(High(VInfo.Columns), High(FFixture.SampleColumns)) do
          VOk := VOk and (VInfo.Columns[c].Name = FFixture.SampleColumns[c].Name) and
            (VInfo.Columns[c].Wire = FFixture.SampleColumns[c].Wire);
        VDetail := 'the read-back columns differ from the written ones';
      end;
      pSink.Add('read-back-types', VOk, VDetail);
      VRead := VClient.Read(ReadOf(SAMPLE));
      VOk := VRead.Done;
      VDetail := VRead.ErrorCode + ' ' + VRead.Failure;
      if VOk then
        VOk := CompareSample(VRead.Rows, FFixture.SampleRows, FFixture.SampleColumns, VDetail);
      pSink.Add('read-back-values', VOk, VDetail);
      VClient.Close;
    finally
      FreeAndNil(VClient);
    end
  else
  begin
    pSink.Add('read-back-types', False, VWhy);
    pSink.Add('read-back-values', False, VWhy);
    FreeAndNil(VClient);
  end;
  { W2: E_ROW rolls back the refused batch only (row 6 = batch 2 of [1-4] [5] [6-9]) }
  VRefusal := FFixture.RowRefusalConn(REFUSED_ROW);
  if VRefusal = '' then
    pSink.Skip('e-row-rolls-back-batch', 'the kind has no row its target refuses')
  else
  begin
    VFaults := pFaults;
    VFaults.Conn := VRefusal;
    if pFaults.Conn <> '' then
      VFaults.Conn := Copy(pFaults.Conn, 1, Length(pFaults.Conn) - 1) + ',' + Copy(VRefusal, 2, MaxInt);
    if StartWrite(VFaults, NewDir('erow'), 'conf-w2', VClient, VWhy) and
      BeginWrite(VClient, SAMPLE, FFixture.SampleColumns, 0, '', VWhy) then
      try
        VOk := SendAcked(VClient, VBatches[0], VWhy) and SendAcked(VClient, VBatches[1], VWhy);
        VClient.SendBatch(VBatches[2]);
        VReply := VClient.WaitFor([PM_T_ACK], CONF_ANY_ID);
        VRows := CountRows(VClient, SAMPLE);
        pSink.Add('e-row-rolls-back-batch', VOk and (ErrorOf(VReply) = E_ROW) and
          (VRows = PmConfRowsOf(VBatches, 0, 1)), Format('%s; batch 2: %s; count %d, expected %d', [VWhy,
          Why(VReply, VClient), VRows, PmConfRowsOf(VBatches, 0, 1)]));
        VClient.Close;
      finally
        FreeAndNil(VClient);
      end
    else
    begin
      pSink.Add('e-row-rolls-back-batch', False, VWhy);
      FreeAndNil(VClient);
    end;
  end;
  { W3: the host is killed after ack 1: a new session of the job finds exactly batches 0..1 }
  VDir := NewDir('kill');
  VOk := KilledAfterTwoAcks(pFaults, VDir, 'conf-w3', SAMPLE, FFixture.SampleColumns, VBatches, VWhy);
  if VOk and StartWrite(pFaults, VDir, 'conf-w3', VClient, VWhy) then
    try
      VRows := CountRows(VClient, SAMPLE);
      pSink.Add('kill-after-ack-keeps-acked', VRows = PmConfRowsOf(VBatches, 0, 1), Format('count %d, expected %d',
        [VRows, PmConfRowsOf(VBatches, 0, 1)]));
      VClient.Close;
    finally
      FreeAndNil(VClient);
    end
  else
  begin
    pSink.Add('kill-after-ack-keeps-acked', False, VWhy);
    FreeAndNil(VClient);
  end;
  { W4: write-end with another row count / another chain = E_CHECKSUM }
  if StartWrite(pFaults, NewDir('mismatch'), 'conf-w4', VClient, VWhy) then
    try
      for var VCase := 0 to 1 do
      begin
        VOk := BeginWrite(VClient, if VCase = 0 then SAMPLE else SAMPLE + '2', FFixture.SampleColumns, 0, '', VWhy);
        for var VBatch in VBatches do
          VOk := VOk and SendAcked(VClient, VBatch, VWhy);
        VEnd := PmMessage(PM_T_WRITE_END);
        VEnd.AddPair('rows', TJSONNumber.Create(Length(FFixture.SampleRows) + (if VCase = 0 then 1 else 0)));
        VEnd.AddPair('batches', TJSONNumber.Create(Length(VBatches)));
        VEnd.AddPair('chain', if VCase = 0 then PmConfChainOf(SAMPLE, VBatches, 0, High(VBatches)) else ZeroChain);
        VReply := VClient.Request(VEnd);
        pSink.Add(if VCase = 0 then 'write-end-rows-mismatch' else 'write-end-chain-mismatch', VOk and
          (ErrorOf(VReply) = E_CHECKSUM), VWhy + ' ' + Why(VReply, VClient) + ' (want E_CHECKSUM)');
      end;
      VClient.Close;
    finally
      FreeAndNil(VClient);
    end
  else
  begin
    pSink.Add('write-end-rows-mismatch', False, VWhy);
    pSink.Add('write-end-chain-mismatch', False, VWhy);
    FreeAndNil(VClient);
  end;
end;

{ ---- C-RESUME ---- }

procedure TPmConformance.GroupResume(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VClient: TPmConfClient;
  VBatches, VNoKey: TArray<TPmConfBatch>;
  VWhy, VChainA, VChainNk, VJournal, VDir, VBranch, VFinal: string;
  VReply: TJSONObject;
  VOk: Boolean;
  VCount, VJournalRows: Int64;
  VFull, VTail: TPmConfRead;
  VRequest: TPipeModRead;
  VK: Integer;

  { a session of job pJob on pDir that wrote batches 0..1 and was then cut off by pCut }
  function Interrupted(const pDir, pJob: string; const pCut: TProc<TPmConfClient>; out pWhyCut: string): Boolean;
  var
    VC: TPmConfClient;
  begin
    Result := StartWrite(pFaults, pDir, pJob, VC, pWhyCut) and BeginWrite(VC, SAMPLE, FFixture.SampleColumns, 0, '',
      pWhyCut) and SendAcked(VC, VBatches[0], pWhyCut) and SendAcked(VC, VBatches[1], pWhyCut);
    try
      if Result then
        pCut(VC);
      VC.Session.Kill;
    finally
      FreeAndNil(VC);
    end;
  end;

  { resumes SAMPLE from the journal (rows of batches 0..1) or restarts it; returns the final checksum chain }
  function Resume(const pDir, pJob: string; out pChain, pHow: string): Boolean;
  var
    VC: TPmConfClient;
    VW: string;
  begin
    pChain := '';
    pHow := '';
    Result := StartWrite(pFaults, pDir, pJob, VC, VW);
    try
      if Result then
      begin
        VCount := CountRows(VC, SAMPLE);
        if VCount = VJournalRows then
        begin
          pHow := Format('count %d = journal: resumed at batch 2', [VCount]);
          Result := WriteTable(VC, SAMPLE, FFixture.SampleColumns, VBatches, 2, VJournal, VW);
        end
        else
        begin
          VReply := VC.RequestText('{"t":"truncate","table":"' + SAMPLE + '"}');
          pHow := Format('count %d <> journal %d: truncate (%s), count %d, reloaded from 0', [VCount, VJournalRows,
            PmMessageName(VReply), CountRows(VC, SAMPLE)]);
          Result := IsMsg(VReply, PM_T_TRUNCATED) and WriteTable(VC, SAMPLE, FFixture.SampleColumns, VBatches, 0, '', VW);
        end;
        pChain := WrittenChain(pFaults, VC, pDir, SAMPLE);
        VC.Close;
      end;
      if VW <> '' then
        pHow := pHow + ' -- ' + VW;
    finally
      FreeAndNil(VC);
    end;
  end;

begin
  VBatches := PmConfEncodeBatches(FFixture.SampleColumns, FFixture.SampleRows, RESUME_BATCH);
  VNoKey := PmConfEncodeBatches(FFixture.NoKeyColumns, FFixture.NoKeyRows, RESUME_BATCH);
  VJournalRows := PmConfRowsOf(VBatches, 0, 1);
  VJournal := PmConfChainOf(SAMPLE, VBatches, 0, 1);
  { R0: the uninterrupted run every resumed one must equal }
  VChainA := '';
  VChainNk := '';
  VDir := NewDir('resume-a');
  if StartWrite(pFaults, VDir, 'conf-ra', VClient, VWhy) then
    try
      VOk := WriteTable(VClient, SAMPLE, FFixture.SampleColumns, VBatches, 0, '', VWhy) and
        WriteTable(VClient, NOKEY_SAMPLE, FFixture.NoKeyColumns, VNoKey, 0, '', VWhy);
      if VOk then
      begin
        VChainA := WrittenChain(pFaults, VClient, VDir, SAMPLE);
        VChainNk := WrittenChain(pFaults, VClient, VDir, NOKEY_SAMPLE);
      end;
      VClient.Close;
    finally
      FreeAndNil(VClient);
    end
  else
    FreeAndNil(VClient);
  pSink.Add('uninterrupted', (VChainA = PmConfChainOf(SAMPLE, VBatches, 0, High(VBatches))) and (VChainNk =
    PmConfChainOf(NOKEY_SAMPLE, VNoKey, 0, High(VNoKey))), VWhy + ' chain ' + VChainA + ' vs host ' + PmConfChainOf(SAMPLE, VBatches, 0, High(VBatches)));
  { R1: killed after ack 1 }
  VDir := NewDir('resume-b');
  VOk := Interrupted(VDir, 'conf-rb',
    procedure(pC: TPmConfClient)
    begin
    end, VWhy);
  VOk := VOk and Resume(VDir, 'conf-rb', VFinal, VBranch);
  pSink.Add('kill-after-ack.resumed-equals-uninterrupted', VOk and (VFinal = VChainA) and (VCount = VJournalRows),
    Format('%s %s; final chain %s, uninterrupted %s', [VWhy, VBranch, VFinal, VChainA]));
  { R2: lost ack -- batch 2 sent, the host dies before its ack }
  VDir := NewDir('resume-c');
  VOk := Interrupted(VDir, 'conf-rc',
    procedure(pC: TPmConfClient)
    begin
      pC.SendBatch(VBatches[2]);
    end, VWhy);
  VOk := VOk and Resume(VDir, 'conf-rc', VFinal, VBranch);
  pSink.Add('lost-ack.resumed-equals-uninterrupted', VOk and (VFinal = VChainA), Format('%s %s; final chain %s, ' +
    'uninterrupted %s', [VWhy, VBranch, VFinal, VChainA]));
  { R3: killed mid-blob -- batch 2 holds the 1.5 MiB blob: its R frame and ONE of its two chunks }
  if SampleHasBlob then
  begin
    VDir := NewDir('resume-d');
    VOk := Interrupted(VDir, 'conf-rd',
      procedure(pC: TPmConfClient)
      begin
        pC.SendBatch(VBatches[2], 1);
      end, VWhy);
    VOk := VOk and Resume(VDir, 'conf-rd', VFinal, VBranch);
    pSink.Add('mid-blob.uncommitted', VOk and (VCount = VJournalRows), Format('%s count after the cut %d, journal %d (%s)',
      [VWhy, VCount, VJournalRows, VBranch]));
    pSink.Add('mid-blob.resumed-equals-uninterrupted', VOk and (VFinal = VChainA), Format('final chain %s, ' +
      'uninterrupted %s', [VFinal, VChainA]));
  end
  else
    pSink.Skip('mid-blob', 'the kind writes no blob');
  { R4: a table without a key restarts: truncate + reload equals the uninterrupted run }
  VDir := NewDir('resume-e');
  VOk := KilledAfterTwoAcks(pFaults, VDir, 'conf-re', NOKEY_SAMPLE, FFixture.NoKeyColumns, VNoKey, VWhy);
  if VOk and StartWrite(pFaults, VDir, 'conf-re', VClient, VWhy) then
    try
      VReply := VClient.RequestText('{"t":"truncate","table":"' + NOKEY_SAMPLE + '"}');
      VCount := CountRows(VClient, NOKEY_SAMPLE);
      pSink.Add('no-key.truncate-empties', IsMsg(VReply, PM_T_TRUNCATED) and (VCount = 0), Why(VReply, VClient) +
        Format(', count %d', [VCount]));
      VOk := WriteTable(VClient, NOKEY_SAMPLE, FFixture.NoKeyColumns, VNoKey, 0, '', VWhy);
      VFinal := WrittenChain(pFaults, VClient, VDir, NOKEY_SAMPLE);
      pSink.Add('no-key.restart-equals-uninterrupted', VOk and (VFinal = VChainNk), VWhy + ' ' + VFinal + ' vs ' +
        VChainNk);
      VClient.Close;
    finally
      FreeAndNil(VClient);
    end
  else
  begin
    pSink.Add('no-key.truncate-empties', False, VWhy);
    pSink.Add('no-key.restart-equals-uninterrupted', False, VWhy);
    FreeAndNil(VClient);
  end;
  { R5: the source side -- a read restarted at a row count continues the chain (3.8 step 5) }
  if StartRead(pFaults, VClient, VWhy) then
    try
      VFull := VClient.Read(ReadOf(FFixture.KeyedTable, RESUME_BATCH));
      VK := Min(1, High(VFull.BatchChains) - 1);
      VOk := VFull.Done and (VK >= 0);
      if VOk then
      begin
        VRequest := ReadOf(FFixture.KeyedTable, RESUME_BATCH);
        VRequest.SkipRows := 0;
        for var i := 0 to VK do
          Inc(VRequest.SkipRows, VFull.BatchRows[i]);
        VRequest.FirstBatch := VK + 1;
        VRequest.Chain := VFull.BatchChains[VK];
        VTail := VClient.Read(VRequest);
        VOk := VTail.Done and (VTail.EndChain = VFull.EndChain) and (VTail.RowCount = VFull.RowCount -
          VRequest.SkipRows) and (VTail.BatchNumbers <> nil) and (VTail.BatchNumbers[0] = Cardinal(VK + 1));
        VWhy := Format('tail chain %s, full %s, tail rows %d (%s %s)', [VTail.EndChain, VFull.EndChain, VTail.RowCount,
          VTail.ErrorCode, VTail.Failure]);
      end;
      pSink.Add('read-resume.chain-continues', VOk, VWhy);
      VCount := CountRows(VClient, FFixture.KeyedTable);
      VClient.Close;
    finally
      FreeAndNil(VClient);
    end
  else
  begin
    pSink.Add('read-resume.chain-continues', False, VWhy);
    FreeAndNil(VClient);
    VCount := -1;
  end;
  pSink.Add('source-count-stable', VCount = FFixture.Table(FFixture.KeyedTable).Rows, Format('count %d, the fixture ' +
    'holds %d', [VCount, FFixture.Table(FFixture.KeyedTable).Rows]));
end;

{ ---- C-CANCEL ---- }

procedure TPmConformance.GroupCancel(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VClient: TPmConfClient;
  VWhy: string;
  VRead: TPmConfRead;
  VCancelId: Int64;
  VReply, VMsg: TJSONObject;
  VCode: Integer;
  VBatches: TArray<TPmConfBatch>;
  VAt, VCount: Int64;
  VOk: Boolean;
  VLocal: TPmConfClient;
begin
  { read }
  if FFixture.BigTable = '' then
    pSink.Skip('read.cancelled', 'the fixture has no big table')
  else if StartRead(pFaults, VClient, VWhy) then
    try
      VLocal := VClient;
      VReply := nil;
      VRead := Default(TPmConfRead);
      for var VPause: Cardinal in CANCEL_PAUSE_MS do
      begin
        VCancelId := -1;
        VRead := VClient.Read(ReadOf(FFixture.BigTable, Max(1, FFixture.Table(FFixture.BigTable).Rows div CANCEL_BATCHES)), rmCount,
          procedure(pIndex: Integer)
          begin
            if pIndex = 0 then
            begin
              VCancelId := VLocal.NewId;
              VMsg := PmMessage(PM_T_CANCEL, VCancelId);
              try
                VLocal.Session.SendMsg(VMsg);
              finally
                VMsg.Free;
              end;
              Sleep(VPause);
            end;
          end, STALL_READ_MS);
        VReply := nil;
        if VCancelId >= 0 then
          VReply := VClient.WaitFor([PM_T_CANCELLED], VCancelId, CANCEL_MS);
        if (VRead.ErrorCode <> '') or (VRead.Failure <> '') or not IsMsg(VReply, PM_T_CANCELLED) then
          Break; { cancelled, or a fault that another try does not explain }
      end;
      pSink.Add('read.cancelled', (VRead.ErrorCode = E_CANCELLED) and IsMsg(VReply, PM_T_CANCELLED) and
        (VRead.RowCount < FFixture.Table(FFixture.BigTable).Rows), Format('read: %s %s after %d row(s); cancel: %s',
        [VRead.ErrorCode, VRead.Failure, VRead.RowCount, Why(VReply, VClient)]));
      pSink.Add('read.no-torn-frame', (VClient.BadFrames.Count = 0) and (VRead.Failure = ''), VRead.Failure + ' ' +
        VClient.BadFrames.CommaText);
      pSink.Add('read.alive-after-cancel', CountRows(VClient, FFixture.KeyedTable) =
        FFixture.Table(FFixture.KeyedTable).Rows, VClient.Failure);
      VCode := VClient.Close;
      pSink.Add('read.exit-0', VCode = PM_EXIT_OK, Format('exit %d', [VCode]));
    finally
      FreeAndNil(VClient);
    end
  else
  begin
    pSink.Add('read.cancelled', False, VWhy);
    FreeAndNil(VClient);
  end;
  { write }
  if not HasCap(PM_CAP_WRITE_NEW) then
  begin
    pSink.Skip('write.cancelled', 'the kind lacks the write-new capability');
    Exit;
  end;
  VBatches := PmConfEncodeBatches(FFixture.SampleColumns, FFixture.SampleRows, WRITE_BATCH);
  if StartWrite(pFaults, NewDir('cancel'), 'conf-cancel', VClient, VWhy) then
    try
      VOk := BeginWrite(VClient, SAMPLE, FFixture.SampleColumns, 0, '', VWhy) and SendAcked(VClient, VBatches[0], VWhy);
      VClient.SendBatch(VBatches[1]);
      VCancelId := VClient.NewId;
      VMsg := PmMessage(PM_T_CANCEL, VCancelId);
      try
        VClient.Session.SendMsg(VMsg);
      finally
        VMsg.Free;
      end;
      VReply := VClient.WaitFor([PM_T_CANCELLED], VCancelId, CANCEL_MS);
      VAt := if IsMsg(VReply, PM_T_CANCELLED) then PmInt(VReply, 'at_batch', NO_AT_BATCH) else NO_AT_BATCH;
      pSink.Add('write.cancelled', VOk and InRange(VAt, 0, 1), Format('%s; %s, at_batch %d (want 0 or 1)', [VWhy,
        Why(VReply, VClient), VAt]));
      VCount := CountRows(VClient, SAMPLE);
      pSink.Add('write.nothing-uncommitted', (VAt >= 0) and (VCount = PmConfRowsOf(VBatches, 0, Integer(VAt))),
        Format('count %d after cancelled at_batch %d', [VCount, VAt]));
      VCode := VClient.Close;
      pSink.Add('write.exit-0', VCode = PM_EXIT_OK, Format('exit %d', [VCode]));
    finally
      FreeAndNil(VClient);
    end
  else
  begin
    pSink.Add('write.cancelled', False, VWhy);
    FreeAndNil(VClient);
  end;
end;

{ ---- C-RO ---- }

procedure TPmConformance.GroupReadOnly(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VClient: TPmConfClient;
  VReply: TJSONObject;
  VWrite: TPipeModWrite;
  VOk: Boolean;
  VWhy: string;
begin
  { the variation 'open-write-new' is the positive control: the same verbs on a write-new connection are allowed }
  VOk := if pFaults.Variant = 'open-write-new' then StartWrite(pFaults, NewDir('ro-control'), 'conf-ro', VClient, VWhy)
    else StartRead(pFaults, VClient, VWhy);
  try
    if not VOk then
    begin
      pSink.Add('write-begin-refused', False, VWhy);
      Exit;
    end;
    VReply := VClient.Messages.Last;
    pSink.Add('opened-read-only', IsMsg(VReply, PM_T_OPENED) and PmBool(VReply, 'read_only', False),
      'opened.read_only is not true');
    VWrite := Default(TPipeModWrite);
    VWrite.Table := SAMPLE;
    VWrite.Columns := FFixture.SampleColumns;
    VReply := VClient.Request(PmWriteToJson(VWrite, 0));
    pSink.Add('write-begin-refused', ErrorOf(VReply) = E_READ_ONLY, Why(VReply, VClient) + ' (want E_READ_ONLY)');
    if IsMsg(VReply, PM_T_WRITE_READY) then
      VClient.RequestText('{"t":"write-end","rows":0,"batches":0,"chain":"' +
        PmConfChainOf(SAMPLE, nil, 0, -1) + '"}');
    VReply := VClient.RequestText('{"t":"truncate","table":' + JsonText(FFixture.KeyedTable) + '}');
    pSink.Add('truncate-refused', ErrorOf(VReply) = E_READ_ONLY, Why(VReply, VClient) + ' (want E_READ_ONLY)');
    pSink.Add('alive-after-refusals', CountRows(VClient, FFixture.KeyedTable) >= 0, VClient.Failure);
    VClient.Close;
  finally
    FreeAndNil(VClient);
  end;
  if HasCap(PM_CAP_WRITE_NEW) then
    pSink.Skip('write-new-open-refused', 'the kind has write-new')
  else
  begin
    VClient := Spawn(pFaults);
    try
      Hello(VClient);
      VReply := OpenWith(VClient, PM_CAP_WRITE_NEW, FFixture.WriteConn(NewDir('ro')), pFaults, Job('conf-ro'));
      pSink.Add('write-new-open-refused', ErrorOf(VReply) = E_READ_ONLY, Why(VReply, VClient));
    finally
      FreeAndNil(VClient);
    end;
  end;
end;

{ ---- C-OWN ---- }

procedure TPmConformance.GroupOwn(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VDir, VBefore, VWhy, VJobFile: string;
  VClient: TPmConfClient;
  VReply: TJSONObject;
  VOk: Boolean;

  function TryOpen(const pDir, pJob: string; pCreateNew: Boolean): TJSONObject;
  var
    VC: TPmConfClient;
  begin
    VC := Spawn(pFaults);
    try
      Hello(VC);
      Result := OpenWith(VC, PM_CAP_WRITE_NEW, FFixture.WriteConn(pDir), pFaults, Job(pJob, pCreateNew));
      { the reply belongs to the client: keep what the caller needs as text }
      if Result <> nil then
        Result := TJSONObject(Result.Clone);
      VC.Close;
    finally
      FreeAndNil(VC);
    end;
  end;

  procedure Refusal(const pName, pDir, pJob: string; pCreateNew: Boolean);
  var
    VR: TJSONObject;
    VSnap: string;
  begin
    VSnap := Snapshot(pDir);
    VR := TryOpen(pDir, pJob, pCreateNew);
    try
      pSink.Add(pName + '-refused', ErrorOf(VR) = E_TARGET_NOT_JOB_OWNED, Why(VR, nil) +
        ' (want E_TARGET_NOT_JOB_OWNED)');
      pSink.Add(pName + '-untouched', Snapshot(pDir) = VSnap, 'the refused target changed');
    finally
      VR.Free;
    end;
  end;

begin
  { a non-empty folder that is not a job's (the control leaves the stray file out: then it is accepted) }
  VDir := NewDir('own-stray');
  TDirectory.CreateDirectory(VDir);
  if pFaults.Variant <> 'no-stray-file' then
    TFile.WriteAllText(TPath.Combine(VDir, 'stray.txt'), 'not a job file', TEncoding.ASCII);
  Refusal('non-empty', VDir, 'conf-own', False);
  { another job's mark }
  VDir := NewDir('own-other');
  TDirectory.CreateDirectory(TPath.Combine(VDir, JOB_DIR));
  TFile.WriteAllText(TPath.Combine(TPath.Combine(VDir, JOB_DIR), JOB_ID_FILE), 'another-job', TEncoding.ASCII);
  Refusal('other-job', VDir, 'conf-own', False);
  { a new folder is accepted and claimed with the job id (SPEC 5.2 / 8.3: .dl-data-job is a FOLDER holding job.id) }
  VDir := NewDir('own-new');
  VOk := StartWrite(pFaults, VDir, 'conf-own', VClient, VWhy);
  try
    pSink.Add('new-dir-accepted', VOk, VWhy);
    VJobFile := TPath.Combine(TPath.Combine(VDir, JOB_DIR), JOB_ID_FILE);
    pSink.Add('claimed-with-job-id', TFile.Exists(VJobFile) and (Trim(TFile.ReadAllText(VJobFile)) = 'conf-own'),
      'no ' + JOB_DIR + '\' + JOB_ID_FILE + ' naming the job');
    if VOk then
    begin
      VOk := WriteTable(VClient, SAMPLE, FFixture.SampleColumns, PmConfEncodeBatches(FFixture.SampleColumns,
        FFixture.SampleRows, WRITE_BATCH), 0, '', VWhy);
      pSink.Add('new-dir-written', VOk, VWhy);
    end;
    VClient.Close;
  finally
    FreeAndNil(VClient);
  end;
  Refusal('create-new-existing', VDir, 'conf-own', True);
  VReply := TryOpen(VDir, 'conf-own', False);
  try
    pSink.Add('same-job-reopens', IsMsg(VReply, PM_T_OPENED), Why(VReply, nil));
  finally
    VReply.Free;
  end;
  { a folder holding only the host's (empty) job folder is claimable }
  VDir := NewDir('own-hostjob');
  TDirectory.CreateDirectory(TPath.Combine(VDir, JOB_DIR));
  VBefore := Snapshot(VDir);
  VReply := TryOpen(VDir, 'conf-own', False);
  try
    pSink.Add('host-job-folder-accepted', IsMsg(VReply, PM_T_OPENED), Why(VReply, nil) + ' (target held ' +
      Trim(VBefore) + ')');
  finally
    VReply.Free;
  end;
end;

{ ---- C-CRED ---- }

procedure TPmConformance.GroupCred(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VClient: TPmConfClient;
  VConn: TJSONObject;
  VWhy, VStderr, VCommand: string;
  VHits: Integer;
  VReply: TJSONObject;
  VOk: Boolean;
begin
  VHits := 0;
  VStderr := '';
  VCommand := '';
  { a working session with a password in its conn }
  VConn := FFixture.ReadConn;
  VConn.AddPair('password', CONF_CANARY);
  VOk := StartRead(pFaults, VClient, VWhy, VConn);
  try
    VClient.Watch := CONF_CANARY;
    if VOk then
    begin
      VClient.Read(ReadOf(FFixture.KeyedTable));
      CountRows(VClient, FFixture.KeyedTable);
      VClient.RequestText('{"t":"describe","table":"' + MISSING_TABLE + '"}');
    end;
    VClient.Close;
    Inc(VHits, VClient.WatchHits);
    VStderr := VStderr + VClient.Session.StderrText;
    VCommand := VCommand + VClient.Session.CommandLine;
  finally
    FreeAndNil(VClient);
  end;
  { an open that fails on a path holding the password: the error must be scrubbed }
  VConn := FFixture.BadOpenConn(TPath.Combine(FOptions.ScratchDir, 'missing-' + CONF_CANARY));
  VConn.AddPair('password', CONF_CANARY);
  VClient := Spawn(pFaults);
  try
    VClient.Watch := CONF_CANARY;
    Hello(VClient);
    VReply := OpenWith(VClient, 'read', VConn, pFaults, Job('conf-cred'));
    pSink.Add('bad-open-refused', ErrorOf(VReply) = E_OPEN, Why(VReply, VClient) + ' (want E_OPEN)');
    VClient.Close;
    Inc(VHits, VClient.WatchHits);
    VStderr := VStderr + VClient.Session.StderrText;
    VCommand := VCommand + VClient.Session.CommandLine;
  finally
    FreeAndNil(VClient);
  end;
  pSink.Add('session-worked', VOk, VWhy);
  pSink.Add('frames-clean', VHits = 0, Format('the password is in %d frame(s)', [VHits]));
  pSink.Add('stderr-clean', not VStderr.Contains(CONF_CANARY), 'the password is in the module''s stderr / log');
  pSink.Add('command-line-clean', not VCommand.Contains(CONF_CANARY), 'the password is on a command line');
end;

{ ---- C-TMP ---- }

procedure TPmConformance.GroupTmp(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VEnvTmp, VTarget, VWatched, VWhy: string;
  VClient: TPmConfClient;
  VOk: Boolean;
  VEnv, VOld: TArray<string>;
  VEntries: TArray<string>;
begin
  VEnvTmp := NewDir('envtmp');
  TDirectory.CreateDirectory(VEnvTmp);
  VTarget := NewDir('tmp-target');
  VEnv := ['TEMP=' + VEnvTmp, 'TMP=' + VEnvTmp];
  { in-process the module is this process: point its own TEMP / TMP at the watched folder for the duration }
  VOld := nil;
  if FTarget.ExePath = '' then
    for var VItem in VEnv do
    begin
      VOld := VOld + [Copy(VItem, 1, Pos('=', VItem)) + GetEnvironmentVariable(Copy(VItem, 1, Pos('=', VItem) - 1))];
      SetEnvironmentVariable(PChar(Copy(VItem, 1, Pos('=', VItem) - 1)), PChar(VEnvTmp));
    end;
  try
    VClient := Spawn(pFaults, VEnv);
    try
      VOk := IsMsg(Hello(VClient), PM_T_HELLO) and IsMsg(OpenWith(VClient, 'read', FFixture.ReadConn, pFaults,
        Job('conf-tmp')), PM_T_OPENED);
      if VOk then
      begin
        VClient.Read(ReadOf(FFixture.KeyedTable));
        if FFixture.BlobTable <> '' then
          VClient.Read(ReadOf(FFixture.BlobTable));
        CountRows(VClient, FFixture.KeyedTable);
      end;
      VClient.Close;
    finally
      FreeAndNil(VClient);
    end;
    if HasCap(PM_CAP_WRITE_NEW) then
    begin
      VClient := Spawn(pFaults, VEnv);
      try
        VOk := VOk and IsMsg(Hello(VClient), PM_T_HELLO) and IsMsg(OpenWith(VClient, PM_CAP_WRITE_NEW,
          FFixture.WriteConn(VTarget), pFaults, Job('conf-tmp')), PM_T_OPENED) and WriteTable(VClient, SAMPLE,
          FFixture.SampleColumns, PmConfEncodeBatches(FFixture.SampleColumns, FFixture.SampleRows, WRITE_BATCH), 0, '', VWhy);
        VClient.Close;
      finally
        FreeAndNil(VClient);
      end;
    end;
  finally
    for var VItem in VOld do
      if Pos('=', VItem) = Length(VItem) then
        SetEnvironmentVariable(PChar(Copy(VItem, 1, Length(VItem) - 1)), nil)
      else
        SetEnvironmentVariable(PChar(Copy(VItem, 1, Pos('=', VItem) - 1)), PChar(Copy(VItem, Pos('=', VItem) + 1,
          MaxInt)));
  end;
  pSink.Add('sessions-worked', VOk, VWhy);
  { the control watches the write target instead: it is not empty, so the check must fail }
  VWatched := if pFaults.Variant = 'watch-target' then VTarget else VEnvTmp;
  VEntries := if TDirectory.Exists(VWatched) then TDirectory.GetFileSystemEntries(VWatched) else nil;
  pSink.Add('no-temp-outside-job-dir', VEntries = nil, Format('%d entr(y/ies) in the module''s TEMP %s, first %s',
    [Length(VEntries), VWatched, if VEntries <> nil then VEntries[0] else '']));
end;

{ ---- C-DEAD ---- }

procedure TPmConformance.GroupDead(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VClient: TPmConfClient;
  VWhy: string;
  VCode: Integer;
  VReply: TJSONObject;
  VRead: TPmConfRead;
begin
  if StartRead(pFaults, VClient, VWhy) then
    try
      VCode := VClient.Finish;
      pSink.Add('input-end-exits-3', VCode = EXIT_DIED, Format('exit %d after the input ended without close', [VCode]));
    finally
      FreeAndNil(VClient);
    end
  else
  begin
    pSink.Add('input-end-exits-3', False, VWhy);
    FreeAndNil(VClient);
  end;
  if StartRead(pFaults, VClient, VWhy) then
    try
      VRead := VClient.Read(ReadOf(FFixture.KeyedTable, SMALL_BATCH));
      VCode := VClient.Close;
      pSink.Add('close-exits-0', VRead.Done and (VCode = PM_EXIT_OK), Format('read %s %s %s, close exit %d',
        [BoolToStr(VRead.Done, True), VRead.ErrorCode, VRead.Failure, VCode]));
    finally
      FreeAndNil(VClient);
    end
  else
  begin
    pSink.Add('close-exits-0', False, VWhy);
    FreeAndNil(VClient);
  end;
  VClient := Spawn(pFaults);
  try
    VReply := VClient.RequestText('{"t":"open","mode":"read","conn":{}}');
    VCode := VClient.Finish;
    pSink.Add('protocol-error-exits-2', (ErrorOf(VReply) = E_PROTOCOL) and (VCode = EXIT_PROTOCOL),
      Format('open before hello: %s, exit %d', [Why(VReply, VClient), VCode]));
  finally
    FreeAndNil(VClient);
  end;
end;

{ ---- C-OLD ---- }

procedure TPmConformance.GroupOld(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VClient: TPmConfClient;
  VReply: TJSONObject;
  VCode: Integer;
begin
  VClient := Spawn(pFaults);
  try
    VReply := Hello(VClient);
    if FOptions.ExpectedVersion = '' then
      pSink.Skip('module-version-matches', 'no expected version given')
    else
      pSink.Add('module-version-matches', IsMsg(VReply, PM_T_HELLO) and (PmStr(VReply, 'module_version') =
        FOptions.ExpectedVersion), Format('module_version "%s", host %s', [if VReply <> nil then
        PmStr(VReply, 'module_version') else '', FOptions.ExpectedVersion]));
    pSink.Add('protocol-range', IsMsg(VReply, PM_T_HELLO) and (PmInt(VReply, 'protocol_min', -1) <= PM_PROTOCOL) and
      (PmInt(VReply, 'protocol', -1) >= PM_PROTOCOL), Why(VReply, VClient));
    VClient.Close;
  finally
    FreeAndNil(VClient);
  end;
  VClient := Spawn(pFaults);
  try
    VReply := VClient.RequestText('{"t":"hello","protocol":0,"host_version":"0.0.1"}', HELLO_MS);
    VCode := VClient.Finish;
    pSink.Add('old-host-refused', (ErrorOf(VReply) = E_PROTOCOL_VERSION) and (VCode = EXIT_PROTOCOL),
      Format('%s, exit %d (want E_PROTOCOL_VERSION, exit 2)', [Why(VReply, VClient), VCode]));
  finally
    FreeAndNil(VClient);
  end;
end;

{ ---- C-CLI ---- }

procedure TPmConformance.GroupCli(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
var
  VOut, VErr, VConnFile, VExport, VImport, VTargetConn, VDetail, VWhy: string;
  VCode: Integer;
  VCaps: TJSONValue;
  VClient: TPmConfClient;
  VHello, VReply: TJSONObject;
  VOk: Boolean;
  VExported: TArray<string>;
  VDescriptor: TJSONValue;
  VArgs, VProblems, VUnexpected: TArray<string>;
begin
  { --caps --json = the hello of a protocol session }
  VClient := Spawn(pFaults);
  try
    VHello := Hello(VClient);
    VCode := CliRun(['--caps', '--json'], pFaults, VOut, VErr);
    VCaps := TJSONObject.ParseJSONValue(VOut);
    try
      VOk := (VCode = PM_EXIT_OK) and (VCaps is TJSONObject) and IsMsg(VHello, PM_T_HELLO);
      if VOk then
        for var VKey in TArray<string>.Create('kind', 'module_version', 'protocol', 'protocol_min', 'bitness', 'caps') do
          VOk := VOk and SameMember(TJSONObject(VCaps), VHello, VKey);
      pSink.Add('caps-json-equals-hello', VOk, Format('exit %d, --caps --json: %s; hello: %s', [VCode, Trim(VOut),
        if VHello <> nil then VHello.ToJSON else VClient.Failure]));
    finally
      VCaps.Free;
    end;
    VClient.Close;
  finally
    FreeAndNil(VClient);
  end;
  VCode := CliRun(['--version'], pFaults, VOut, VErr);
  pSink.Add('version', (VCode = PM_EXIT_OK) and VOut.Contains('dl-data-' + FTarget.Kind) and
    VOut.Contains(PM_PROTOCOL_NAME), Format('exit %d: %s', [VCode, Trim(VOut)]));
  { a password on the command line is refused (the control passes it through --conn-file instead: accepted) }
  if pFaults.Variant = 'password-in-conn-file' then
  begin
    VConnFile := ConnFile(FFixture.ReadConn, 'cli-pw');
    VArgs := ['list', '--conn-file', VConnFile];
  end
  else
    VArgs := ['list', '--conn', '{"password":"' + CONF_CANARY + '"}'];
  VCode := CliRun(VArgs, pFaults, VOut, VErr);
  pSink.Add('password-on-command-line-refused', (VCode = PM_EXIT_FAILED) and not (VOut + VErr).Contains(CONF_CANARY),
    Format('exit %d (want 2), echoed: %s', [VCode, BoolToStr((VOut + VErr).Contains(CONF_CANARY), True)]));
  { list }
  VConnFile := ConnFile(FFixture.ReadConn, 'cli-conn');
  VCode := CliRun(['list', '--conn-file', VConnFile], pFaults, VOut, VErr);
  VOk := VCode = PM_EXIT_OK;
  VDetail := Format('exit %d %s', [VCode, Trim(VErr)]);
  for var VSpec in FFixture.Tables do
    if VOk and not VOut.Contains(VSpec.Name) then
    begin
      VOk := False;
      VDetail := VSpec.Name + ' not listed';
    end;
  pSink.Add('list', VOk, VDetail);
  { export, then (write-new kinds) import --new: the imported tables checksum to the export.json chains }
  VExport := NewDir('cli-export');
  VExported := FFixture.CliTables;
  VArgs := ['export', '--conn-file', VConnFile];
  for var VName in VExported do
    VArgs := VArgs + ['--table', VName];
  VArgs := VArgs + ['--out', VExport, '--batch-rows', IntToStr(EXPORT_BATCH)];
  VCode := CliRun(VArgs, pFaults, VOut, VErr);
  { exit 1 = done with warnings (SPEC 6): accepted only when every warning is one the SPEC prescribes for the kind }
  VUnexpected := UnexpectedWarnings(VErr, FFixture.ExpectedWarnings);
  VOk := ((VCode = PM_EXIT_OK) or ((VCode = PM_EXIT_WARNINGS) and (VUnexpected = nil))) and
    TFile.Exists(TPath.Combine(VExport, PM_EXPORT_JSON));
  for var VName in VExported do
    VOk := VOk and TFile.Exists(TPath.Combine(VExport, VName + '.csv'));
  pSink.Add('export', VOk, Format('exit %d, warnings the SPEC does not prescribe for %s: [%s] %s', [VCode,
    FTarget.Kind, string.Join(' ', VUnexpected), Trim(VErr)]));
  VCode := CliRun(VArgs, pFaults, VOut, VErr);
  pSink.Add('export-non-empty-refused', VCode = PM_EXIT_FAILED, Format('a second export into the same folder: exit %d',
    [VCode]));
  if not HasCap(PM_CAP_WRITE_NEW) then
  begin
    pSink.Skip('import-new', 'the kind lacks the write-new capability');
    Exit;
  end;
  VImport := NewDir('cli-import');
  VTargetConn := ConnFile(FFixture.WriteConn(VImport), 'cli-target');
  VCode := CliRun(['import', '--conn-file', VTargetConn, '--from', VExport], pFaults, VOut, VErr);
  pSink.Add('import-without-new-refused', VCode = PM_EXIT_FAILED, Format('exit %d', [VCode]));
  VCode := CliRun(['import', '--conn-file', VTargetConn, '--from', VExport, '--new'], pFaults, VOut, VErr);
  VUnexpected := UnexpectedWarnings(VErr, FFixture.ExpectedImportWarnings);
  VOk := (VCode = PM_EXIT_OK) or ((VCode = PM_EXIT_WARNINGS) and (VUnexpected = nil));
  pSink.Add('import-new', VOk, Format('exit %d, warnings the kind does not document: [%s] %s', [VCode,
    string.Join(' ', VUnexpected), Trim(VErr)]));
  VProblems := nil;
  if VOk and StartRead(pFaults, VClient, VWhy, FFixture.ReadBackConn(VImport)) then
    try
      VDescriptor := TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(VExport, PM_EXPORT_JSON),
        TEncoding.UTF8));
      try
        for var VName in VExported do
        begin
          VReply := Checksum(VClient, VName, EXPORT_BATCH);
          for var VItem in TJSONArray(TJSONObject(VDescriptor).GetValue('tables')) do
            if (PmStr(TJSONObject(VItem), 'name') = VName) and not (IsMsg(VReply, PM_T_CHECKSUMMED) and
              SameMember(VReply, TJSONObject(VItem), if FFixture.ImportChangesTypes(VName) then 'rows' else 'chain')) then
              VProblems := VProblems + [Format('%s: %s %s vs export.json %s', [VName, Why(VReply, VClient),
                if VReply <> nil then PmStr(VReply, 'chain') else '', PmStr(TJSONObject(VItem), 'chain')])];
        end;
      finally
        VDescriptor.Free;
      end;
      VClient.Close;
    finally
      FreeAndNil(VClient);
    end
  else
  begin
    VOk := False;
    VProblems := [VWhy];
  end;
  pSink.Add('round-trip-chains', VOk and (VProblems = nil), string.Join('; ', VProblems));
end;

{ ---- C-MEM ---- }

procedure TPmConformance.GroupMem(const pFaults: TPmConfFaults; const pSink: TPmConfSink);
const
  PEAK_CHECKS: array[0..2] of string = ('big-table-peak', 'blob-table-peak', 'huge-blob-peak');
var
  VClient: TPmConfClient;
  VWhy: string;
  VRead: TPmConfRead;
  VPeak, VBound: Int64;
  VLocal: TPmConfClient;
  VTables: array[0..2] of string;
begin
  if FTarget.ExePath = '' then
  begin
    pSink.Skip('big-table-peak', 'in-process: the module shares the tester''s address space');
    pSink.Skip('blob-table-peak', 'in-process: the module shares the tester''s address space');
    pSink.Skip('huge-blob-peak', 'in-process: the module shares the tester''s address space');
    Exit;
  end;
  VBound := if pFaults.Variant = 'bound-1mib' then MIB else FOptions.MemBoundBytes;
  { huge-blob-peak (v167 TAILS167B B2): one blob above the bound itself -- passes only when the module streams it }
  VTables[0] := FFixture.BigTable;
  VTables[1] := FFixture.BlobTable;
  VTables[2] := FFixture.HugeBlobTable;
  for var k := Low(PEAK_CHECKS) to High(PEAK_CHECKS) do
  begin
    var VTable := VTables[k];
    var VName := PEAK_CHECKS[k];
    if VTable = '' then
    begin
      pSink.Skip(VName, 'the fixture has no such table');
      Continue;
    end;
    if not StartRead(pFaults, VClient, VWhy) then
    begin
      pSink.Add(VName, False, VWhy);
      FreeAndNil(VClient);
      Continue;
    end;
    try
      VPeak := 0;
      VLocal := VClient;
      VRead := VClient.Read(ReadOf(VTable), rmCount,
        procedure(pIndex: Integer)
        begin
          if pIndex mod MEM_SAMPLE_EVERY = 0 then
            VPeak := Max(VPeak, VLocal.Session.PeakWorkingSet);
        end);
      VPeak := Max(VPeak, VClient.Session.PeakWorkingSet);
      if not FInControl then
        Emit(Format('MEASURE %s C-MEM %s rows=%d peak_mib=%.1f bound_mib=%.1f', [FTarget.Kind, VTable, VRead.RowCount,
          VPeak / MIB, VBound / MIB], TFormatSettings.Invariant));
      pSink.Add(VName, VRead.Done and (VRead.RowCount = FFixture.Table(VTable).Rows) and (VPeak > 0) and
        (VPeak <= VBound), Format('%s: %d row(s) of %d, peak working set %.1f MiB, bound %.1f MiB (%s %s)', [VTable,
        VRead.RowCount, FFixture.Table(VTable).Rows, VPeak / MIB, VBound / MIB, VRead.ErrorCode, VRead.Failure],
        TFormatSettings.Invariant));
      VClient.Close;
    finally
      FreeAndNil(VClient);
    end;
  end;
end;

{ ---- Run ---- }

function TPmConformance.Run: Boolean;
var
  VClient: TPmConfClient;
  VHello: TJSONObject;
  VStats: TPmConfGroupStats;
  VOutcome: TPmConfOutcome;
  VHashes: TStringList;
  VAfter: string;
begin
  TDirectory.CreateDirectory(FOptions.ScratchDir);
  FJobTmp := TPath.Combine(FOptions.ScratchDir, 'jobtmp');
  TDirectory.CreateDirectory(FJobTmp);
  FFixture.Prepare(TPath.Combine(FOptions.ScratchDir, 'fixture-' + FFixture.Kind));
  VHashes := TStringList.Create;
  try
    for var VPath in FFixture.FixtureFiles do
      VHashes.Add(VPath + ' ' + FileSha256(VPath));
    FFixtureHash := VHashes.Text;
  finally
    VHashes.Free;
  end;
  Emit(Format('START kind=%s mode=%s exe=%s scratch=%s', [FTarget.Kind, Mode, FTarget.ExePath, FOptions.ScratchDir]));
  { the probe: capabilities decide which groups apply }
  VClient := Spawn(TPmConfFaults.None);
  try
    VHello := Hello(VClient);
    FCaps := if IsMsg(VHello, PM_T_HELLO) then PmStrArray(VHello, 'caps') else nil;
    Emit(Format('CAPS %s', [if VHello <> nil then string.Join(' ', FCaps) else '<no hello: ' + VClient.Failure + '>']));
    VClient.Close;
  finally
    FreeAndNil(VClient);
  end;
  RunGroup(G_HELLO, [], GroupHello, [Control(TPmConfFaults.Make('protocol=future', '{"protocol":"future"}', '', ''),
    'protocol-range'), ControlInProc(TPmConfFaults.Make('no_field_meta', '{"no_field_meta":true}', '', ''),
    'cap-interface')]);
  RunGroup(G_FRAME, [], GroupFrame, [Control(TPmConfFaults.Make('stdout_noise', '{"stdout_noise":true}', '', ''),
    'frames-well-formed')]);
  RunGroup(G_LIST, [PM_CAP_READ], GroupList, [Control(TPmConfFaults.Make('fixture=false', '', '{"fixture":false}', ''),
    'list.' + FFixture.KeyedTable)]);
  RunGroup(G_READ, [PM_CAP_READ], GroupRead, [Control(TPmConfFaults.Make('fail_at_batch=0', '',
    '{"fail_at_batch":0}', ''), 'read.' + FFixture.KeyedTable), Control(TPmConfFaults.Make('garbage_at_batch=0', '',
    '{"garbage_at_batch":0}', ''), 'read.' + FFixture.KeyedTable)]);
  RunGroup(G_WRITE, [PM_CAP_WRITE_NEW], GroupWrite, [Control(TPmConfFaults.Make('ack_lost_at_batch=0', '',
    '{"ack_lost_at_batch":0}', ''), 'acks'), Control(TPmConfFaults.Make('die_at_batch=1', '', '{"die_at_batch":1}', ''),
    'write-done')]);
  RunGroup(G_RESUME, [PM_CAP_WRITE_NEW, PM_CAP_TRUNCATE], GroupResume, [Control(TPmConfFaults.Make('fail_at_batch=2',
    '', '{"fail_at_batch":2}', ''), 'kill-after-ack.resumed-equals-uninterrupted')]);
  RunGroup(G_CANCEL, [PM_CAP_READ], GroupCancel, [Control(TPmConfFaults.Make('stall_at_batch=0', '',
    '{"stall_at_batch":0}', ''), 'read.cancelled')]);
  RunGroup(G_RO, [PM_CAP_READ], GroupReadOnly, [Control(TPmConfFaults.Make('open write-new', '', '',
    'open-write-new'), 'write-begin-refused')]);
  RunGroup(G_OWN, [PM_CAP_WRITE_NEW], GroupOwn, [Control(TPmConfFaults.Make('no stray file', '', '', 'no-stray-file'),
    'non-empty-refused')]);
  RunGroup(G_CRED, [PM_CAP_READ], GroupCred, [Control(TPmConfFaults.Make('leak_password', '',
    '{"leak_password":true}', ''), 'stderr-clean', True)]);
  RunGroup(G_TMP, [PM_CAP_READ], GroupTmp, [Control(TPmConfFaults.Make('watch the target', '', '', 'watch-target'),
    'no-temp-outside-job-dir')]);
  RunGroup(G_DEAD, [PM_CAP_READ], GroupDead, [Control(TPmConfFaults.Make('die_at_batch=0', '', '{"die_at_batch":0}',
    ''), 'close-exits-0')]);
  RunGroup(G_OLD, [], GroupOld, [Control(TPmConfFaults.Make('module_version=0.0.1', '{"module_version":"0.0.1"}', '',
    ''), 'module-version-matches'), Control(TPmConfFaults.Make('protocol=old', '{"protocol":"old"}', '', ''),
    'protocol-range')]);
  RunGroup(G_CLI, [], GroupCli, [Control(TPmConfFaults.Make('password in a conn file', '', '',
    'password-in-conn-file'), 'password-on-command-line-refused')]);
  RunGroup(G_MEM, [PM_CAP_READ], GroupMem, [Control(TPmConfFaults.Make('bound 1 MiB', '', '', 'bound-1mib'),
    'big-table-peak', True)]);
  RunGroup(G_META, [PM_CAP_FIELD_META], GroupMeta, [Control(TPmConfFaults.Make('meta_garbage_at_column=0', '',
    '{"meta_garbage_at_column":0}', ''), 'meta.' + FFixture.KeyedTable)]);
  RunGroup(G_FINISH, [], GroupFinish, [Control(TPmConfFaults.Make('finish_corrupt', '{"finish_cap":true,"finish_corrupt":true}',
    '', ''), 'finish-sha')]);
  { C-RO, the second half: the fixture is byte-for-byte what it was before the whole suite }
  if Wanted(G_RO) then
  begin
    VStats := Default(TPmConfGroupStats);
    VStats.Group := G_RO + ' (fixture)';
    VOutcome.Name := 'fixture-unchanged';
    if FFixture.FixtureFiles = nil then
    begin
      VOutcome.Status := 'S';
      VOutcome.Detail := 'the fixture is generated in memory (no files)';
    end
    else
    begin
      VHashes := TStringList.Create;
      try
        for var VPath in FFixture.FixtureFiles do
          VHashes.Add(VPath + ' ' + FileSha256(VPath));
        VAfter := VHashes.Text;
      finally
        VHashes.Free;
      end;
      VOutcome.Status := if VAfter = FFixtureHash then 'P' else 'F';
      VOutcome.Detail := 'a fixture file changed during the suite (SHA-256 before / after differ)';
    end;
    Count(VStats, VOutcome, G_RO);
    FStats.Add(VStats);
  end;
  for var VItem in FStats do
    Emit(Format('GROUP %s %s run=%d skipped=%d failed=%d', [FTarget.Kind, VItem.Group, VItem.Ran, VItem.Skipped,
      VItem.Failed]));
  if FRan = 0 then
    Emit(Format('FAIL %s suite -- zero checks ran', [FTarget.Kind]));
  Emit(Format('SUMMARY kind=%s mode=%s run=%d skipped=%d failed=%d controls=%d', [FTarget.Kind, Mode, FRan, FSkipped,
    FFailed, FControls]));
  Result := (FRan > 0) and (FFailed = 0);
end;

end.
