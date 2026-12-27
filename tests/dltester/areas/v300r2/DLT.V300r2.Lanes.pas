unit DLT.V300r2.Lanes;

/// <summary>`lsp --proxy` answers hover, completion and definition on a lane of their own, so a long references search does not hold
/// them; the order of edits and requests of one document stays right, no answer describes text an edit has replaced, and the process
/// ends while a job still runs.</summary>
/// <remarks>A long search is not timed: DRAGLINT_MERGE_TEST_ANSWER_GATE / _HOVER_GATE hold the job on a Windows event, and a test
/// asserts what arrived while the event was still closed. The stub DelphiLSP answers every hover and completion with null, so each
/// reply is drag-lint's own. The fixture line under the cursor reads `A.Alpha;` or `B.Omega;`: the same columns, other names, so a
/// reply tells which text it was computed from. Category v300r2.</remarks>

interface

uses
  System.SysUtils,
  System.SyncObjs,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.LspProxy,
  DLT.Process,
  DLT.V170proxytwins.Common;

type
  /// <summary>The lanes of the merge proxy.</summary>
  [TestFixture]
  [Category('v300r2')]
  TDLV300R2LanesTest = class
  strict private
    FRec: TC4Rec;
    FCtx: TPxCtx;
    FUnit: string;
    FDb: string;
    FArrived: TEvent;
    FGate: TEvent;
    FGateName: string;
    FVersion: Integer;
    class function Text(pOmega: Boolean): string; static;
    function Start(const pEnv: array of string): TDLProxySession;
    class function Open(const pFile, pText: string): TBytes; static;
    function Change(const pFile, pText: string): TBytes;
    class function At(const pMethod: string; pId: Integer; const pFile: string; pLine0, pCol0: Integer; const pMore: string = ''): TBytes; static;
    function Hover(pId: Integer): TBytes;
    function Completion(pId: Integer): TBytes;
    function References(pId: Integer; const pFile: string = ''): TBytes;
    function CallLine: Integer;
    function HoverValue(pRun: TDLProxySession; pId: Integer): string;
    function Raw(pRun: TDLProxySession; pId: Integer): string;
    class procedure Await(pRun: TDLProxySession; pId: Integer; const pWhat: string); static;
    procedure CheckHover(pRun: TDLProxySession; pId: Integer; pOmega: Boolean; const pWhat: string);
    class procedure CheckOnlyFrames(pRun: TDLProxySession); static;
    function SearchHeld(out pRun: TDLProxySession): Boolean;
    procedure WriteReindexFixture;
    procedure WriteDep(pNew: Boolean; pRound: Integer);
    procedure Ask(pRun: TDLProxySession; pId: Integer; const pWhat: string);
    procedure CheckAfterIndex(pRun: TDLProxySession; pId: Integer; pNew: Boolean; const pWhat: string);
    class procedure CheckNoLock(pRun: TDLProxySession); static;
  public
    /// <summary>Writes and indexes the fixture unit, makes the gate events.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder and the events.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A hover sent while a references search runs gets its real text before that search ends.</summary>
    [Test] procedure Hover_DuringReferences_IsTheRealAnswer;
    /// <summary>The same for completion.</summary>
    [Test] procedure Completion_DuringReferences_HasOurItems;
    /// <summary>The same for the definition fallback.</summary>
    [Test] procedure Definition_DuringReferences_IsAnswered;
    /// <summary>An edit made while the search runs is seen by the hover after it, and the search still answers.</summary>
    [Test] procedure Hover_AfterEditDuringReferences_SeesTheEdit;
    /// <summary>A hover that was being computed when its document was edited is not kept for the next hover.</summary>
    [Test] procedure Hover_ComputedBeforeAnEdit_IsNotServedAfterIt;
    /// <summary>Sixty rounds of edits, hovers, completions and searches: every reply belongs to the text it was asked for.</summary>
    [Test] procedure Rounds_EveryReplyBelongsToItsText;
    /// <summary>Fifty rounds over two files no index owns: both lanes build their one-file index and stdout carries frames only.</summary>
    [Test] procedure Rounds_UnindexedFilesOnBothLanes;
    /// <summary>The proxy ends while a search is held, and while a hover is held.</summary>
    [Test] [TestCase('search', 'DRAGLINT_MERGE_TEST_ANSWER_GATE')] [TestCase('hover', 'DRAGLINT_MERGE_TEST_HOVER_GATE')]
    procedure Exit_WithAJobRunning_DoesNotHang(const pGate: string);
    /// <summary>Fifty engines freed right after a search and a hover were queued: Destroy joins both lanes each time.</summary>
    [Test] procedure Engine_FreedInTheMiddle_FiftyTimes;
    /// <summary>Six `index` runs of another process on the session's database: hover, completion and definition are answered while each of
    /// them runs, no store reports a lock, and the first answers after a run show what it wrote.</summary>
    [Test] procedure Reindex_ByAnotherProcess_AnswersGoOnAndAreNewAfterwards;
    /// <summary>The same for the re-index the server itself starts in the background.</summary>
    [Test] procedure Reindex_StartedByTheServer_AnswersGoOnAndAreNewAfterwards;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.Diagnostics,
  System.IOUtils,
  System.JSON,
  DRagLint.LSP.Proxy,
  DRagLint.LSP.Proxy.Merge;

const
  BUDGET_MS = '4000';        { long enough for a loaded machine, short enough for the red run }
  LONG_BUDGET_MS = '90000';
  WAIT_MS = 100000;
  INDEX_MS = 400000;         { an index run of a few files; it took over 100 s once on a full machine }
  ROUNDS = 60;
  UNINDEXED_ROUNDS = 50;
  ENGINES = 50;
  SEARCH_ID = 900000;
  ALPHA_DOC = 'Alpha counts the open doors.';
  OMEGA_DOC = 'Omega closes the last window.';
  REFS_PER_UNIT = 3;         { two calls and the declaration }
  SRC = '''
    unit Ln;

    interface

    type
      TA = class
      public
        /// <summary>Alpha counts the open doors.</summary>
        procedure Alpha;
      end;

      TB = class
      public
        /// <summary>Omega closes the last window.</summary>
        procedure Omega;
      end;

    procedure Use;

    implementation

    procedure TA.Alpha;
    begin
    end;

    procedure TB.Omega;
    begin
    end;

    procedure Use;
    var
      A: TA;
      B: TB;
    begin
      A.Alpha;
      A.Alpha;
      B.Omega;
      %s
    end;

    end.

    ''';
  INDEX_ROUNDS = 10;
  FILLERS = 10;              { units that change in each round, so that a run is long enough to ask during it }
  ASK_STEP = 10;             { ids of one round of questions }
  ID_COMPLETION = 1;         { offsets in it; the hover has offset 0 }
  ID_DEFINITION = 2;
  POLL_MS = 100;
  DEP_OLD_DOC = 'Counts the old doors.';
  DEP_NEW_DOC = 'Counts the new doors.';
  DEP_NEW_LINES = '    procedure Gamma;'#10#10;
  DEP_LINE0_OLD = 8;         { procedure Alpha; in RxDep.pas }
  DEP_LINE0_NEW = 10;
  DEP_SRC = '''
    unit RxDep;

    interface

    type
      TDep = class
      public
    %s    /// <summary>%s</summary>
        procedure Alpha;
      end;

    implementation

    procedure TDep.Alpha;
    begin
    end;
    %s
    end.

    ''';
  DEP_GAMMA_BODY = #10'procedure TDep.Gamma;'#10'begin'#10'end;'#10;
  CALLER_UNIT = 'RxCaller';
  CALLER_SRC = '''
    unit RxCaller;

    interface

    procedure Extra;

    implementation

    uses
      RxDep;

    procedure Extra;
    var
      A: TDep;
    begin
      %s
    end;

    end.

    ''';
  USER_SRC = '''
    unit RxUser;

    interface

    uses
      RxDep;

    procedure Use;

    implementation

    procedure Use;
    var
      A: TDep;
    begin
      A.Alpha;
    end;

    end.

    ''';
  USER_CALL_LINE0 = 15;
  FILLER_SRC = '''
    unit RxFill%0:d;

    interface

    procedure Fill%0:dRound%1:d;

    implementation

    procedure Fill%0:dRound%1:d;
    begin
    end;

    end.

    ''';
  PROJECT_SRC = '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
      <PropertyGroup>
        <Config Condition="'$(Config)'==''">Debug</Config>
        <Platform Condition="'$(Platform)'==''">Win64</Platform>
      </PropertyGroup>
      <ItemGroup>
        <DCCReference Include="RxDep.pas"/>
        <DCCReference Include="RxUser.pas"/>
        <DCCReference Include="RxCaller.pas"/>
      </ItemGroup>
    </Project>
    ''';
  LINE_ALPHA = 'A.Alpha;';
  LINE_OMEGA = 'B.Omega;';
  DECL_LINE0 = 8;            { procedure Alpha; in TA }
  DECL_COL0 = 15;
  COL_DOT = 4;               { behind `A.` }
  COL_NAME = 5;

type
  // One `index` run beside the session; Failure is '' when it ended well.
  TIndexRun = class(TThread)
  strict private
    FExe: string;
    FDir: string;
    FDb: string;
    FFailure: string;
  protected
    procedure Execute; override;
  public
    constructor Create(const pExe, pDir, pDb: string);
    property Failure: string read FFailure;
  end;

constructor TIndexRun.Create(const pExe, pDir, pDb: string);
begin
  FExe:= pExe;
  FDir:= pDir;
  FDb:= pDb;
  inherited Create(False);
end;

procedure TIndexRun.Execute;
begin
  try
    var R:= TDLProcess.Run(FExe, ['index', FDir, '--db', FDb], FDir, INDEX_MS);
    if R.ExitCode <> 0 then FFailure:= Format('exit %d: %s', [R.ExitCode, R.StdErr]);
  except
    on E: Exception do FFailure:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV300R2LanesTest.Setup;
begin
  FRec:= TC4Rec.Create;
  FCtx:= TPxCtx.Create('v300r2', FRec);
  Assert.IsTrue(FCtx.Stub <> '', 'stub server');
  var Dir: string:= FCtx.P('src');
  TDirectory.CreateDirectory(Dir);
  FUnit:= TPath.Combine(Dir, 'Ln.pas');
  TFile.WriteAllText(FUnit, Text(False), TEncoding.ASCII);
  FDb:= FCtx.P('ln.sqlite');
  var R:= TDLProcess.Run(FCtx.Exe, ['index', Dir, '--db', FDb], Dir, INDEX_MS);
  Assert.IsTrue((R.ExitCode = 0) and TFile.Exists(FDb), Format('fixture index: exit %d, timed out %s, %s', [R.ExitCode, BoolToStr(R.TimedOut, True), R.StdErr]));
  FGateName:= 'dlt-r2-' + TGUID.NewGuid.ToString;
  FArrived:= TEvent.Create(nil, True, False, FGateName + '-in');
  FGate:= TEvent.Create(nil, True, False, FGateName);
  FVersion:= 1;
end;

procedure TDLV300R2LanesTest.TearDown;
begin
  if FGate <> nil then FGate.SetEvent;   { nil: Setup failed, and its message has to come through }
  FreeAndNil(FGate);
  FreeAndNil(FArrived);
  FreeAndNil(FCtx);
  FreeAndNil(FRec);
end;

class function TDLV300R2LanesTest.Text(pOmega: Boolean): string;
begin
  Result:= Format(SRC, [if pOmega then LINE_OMEGA else LINE_ALPHA]).Replace(#13#10, #10).Replace(#10, #13#10);
end;

// The 0-based line of the last call, the one the edits change.
function TDLV300R2LanesTest.CallLine: Integer;
begin
  var Lines: TArray<string>:= Text(False).Split([#13#10]);
  Result:= High(Lines);
  while not Lines[Result].Contains(LINE_ALPHA) do Dec(Result);
end;

function TDLV300R2LanesTest.Start(const pEnv: array of string): TDLProxySession;
var
  Log: string;
begin
  var Env: TArray<string>:= FCtx.Script(['textDocument/hover'#9'0'#9'null', 'textDocument/completion'#9'0'#9'null',
    'textDocument/definition'#9'0'#9'null', 'initialize'#9'0'#9'{"capabilities":{}}'], Log);
  for var E: string in pEnv do Env:= Env + [E];
  Result:= TDLProxySession.Create(FCtx.Exe, ['lsp', '--proxy', '--merge-hover', '--merge-completion', '--merge-definition', '--db', FDb,
    '--merge-budget-ms', (if Length(pEnv) > 0 then BUDGET_MS else LONG_BUDGET_MS), '--delphi-lsp', FCtx.Stub], FCtx.P(''), Env);
end;

class function TDLV300R2LanesTest.Open(const pFile, pText: string): TBytes;
begin
  Result:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"' + TDLProxyWire.Uri(pFile) +
    '","languageId":"pascal","version":1,"text":' + TDLProxyWire.JStr(pText) + '}}}');
end;

function TDLV300R2LanesTest.Change(const pFile, pText: string): TBytes;
begin
  Inc(FVersion);
  Result:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"textDocument/didChange","params":{"textDocument":{"uri":"' + TDLProxyWire.Uri(pFile) +
    '","version":' + IntToStr(FVersion) + '},"contentChanges":[{"text":' + TDLProxyWire.JStr(pText) + '}]}}');
end;

class function TDLV300R2LanesTest.At(const pMethod: string; pId: Integer; const pFile: string; pLine0, pCol0: Integer; const pMore: string): TBytes;
begin
  Result:= TDLProxyWire.Frame(Format('{"jsonrpc":"2.0","id":%d,"method":"%s","params":{"textDocument":{"uri":"%s"},"position":{"line":%d,"character":%d}%s}}',
    [pId, pMethod, TDLProxyWire.Uri(pFile), pLine0, pCol0, pMore]));
end;

function TDLV300R2LanesTest.Hover(pId: Integer): TBytes;
begin
  Result:= At('textDocument/hover', pId, FUnit, CallLine, COL_NAME);
end;

function TDLV300R2LanesTest.Completion(pId: Integer): TBytes;
begin
  Result:= At('textDocument/completion', pId, FUnit, CallLine, COL_DOT);
end;

function TDLV300R2LanesTest.References(pId: Integer; const pFile: string): TBytes;
begin
  Result:= At('textDocument/references', pId, (if pFile = '' then FUnit else pFile), DECL_LINE0, DECL_COL0, ',"context":{"includeDeclaration":true}');
end;

class procedure TDLV300R2LanesTest.Await(pRun: TDLProxySession; pId: Integer; const pWhat: string);
begin
  Assert.IsTrue(pRun.WaitReply(pId, WAIT_MS), pWhat + ': no reply; stderr: ' + TEncoding.UTF8.GetString(pRun.ErrBytes));
end;

function TDLV300R2LanesTest.Raw(pRun: TDLProxySession; pId: Integer): string;
var
  F: TDLProxyFrame;
begin
  F:= Default(TDLProxyFrame);
  FCtx.Reply(pRun.OutBytes, pId, False, F);
  Result:= F.Body;
end;

function TDLV300R2LanesTest.HoverValue(pRun: TDLProxySession; pId: Integer): string;
var
  F: TDLProxyFrame;
begin
  Result:= TPxJ.Str(TPxJ.At(FCtx.Reply(pRun.OutBytes, pId, False, F), ['result', 'contents', 'value']));
end;

procedure TDLV300R2LanesTest.CheckHover(pRun: TDLProxySession; pId: Integer; pOmega: Boolean; const pWhat: string);
begin
  var V: string:= HoverValue(pRun, pId);
  Assert.IsTrue(V.Contains(if pOmega then OMEGA_DOC else ALPHA_DOC), pWhat + ': got [' + V + ']');
  Assert.IsFalse(V.Contains(if pOmega then ALPHA_DOC else OMEGA_DOC), pWhat + ': the other text too: ' + V);
end;

// Nothing but LSP frames on stdout: an engine line in between would desynchronise the client.
class procedure TDLV300R2LanesTest.CheckOnlyFrames(pRun: TDLProxySession);
begin
  var Bytes: TBytes:= pRun.OutBytes;
  var Total: Integer:= 0;
  for var F: TDLProxyFrame in TDLProxyWire.Split(Bytes) do
  begin
    Assert.AreEqual(F.Declared, F.Actual, 'a cut frame');
    Inc(Total, Length(Format('Content-Length: %d'#13#10#13#10, [F.Declared])) + F.Actual);
  end;
  Assert.AreEqual(Integer(Length(Bytes)), Total, 'bytes outside of the frames');
end;

// A session whose references search SEARCH_ID is held at the gate.
function TDLV300R2LanesTest.SearchHeld(out pRun: TDLProxySession): Boolean;
begin
  pRun:= Start(['DRAGLINT_MERGE_TEST_ANSWER_GATE=' + FGateName]);
  pRun.Write(Open(FUnit, Text(False)));
  pRun.Write(References(SEARCH_ID));
  Result:= FArrived.WaitFor(WAIT_MS) = wrSignaled;
end;

procedure TDLV300R2LanesTest.Hover_DuringReferences_IsTheRealAnswer;
var
  Run: TDLProxySession;
begin
  var Held: Boolean:= SearchHeld(Run);
  try
    Assert.IsTrue(Held, 'the search is running');
    Run.Write(Hover(1));
    Await(Run, 1, 'the hover');
    CheckHover(Run, 1, False, 'the hover during the search');
    Assert.IsFalse(Run.WaitReply(SEARCH_ID, 0), 'the search was still running');
    FGate.SetEvent;
    Await(Run, SEARCH_ID, 'the search');
    Assert.AreEqual(Integer(REFS_PER_UNIT + 1), Integer(Length(Raw(Run, SEARCH_ID).Split(['"range"']))) - 1, Raw(Run, SEARCH_ID));
  finally
    Run.Free;
  end;
end;

procedure TDLV300R2LanesTest.Completion_DuringReferences_HasOurItems;
var
  Run: TDLProxySession;
begin
  var Held: Boolean:= SearchHeld(Run);
  try
    Assert.IsTrue(Held, 'the search is running');
    Run.Write(Completion(1));
    Await(Run, 1, 'the completion');
    Assert.IsTrue(Raw(Run, 1).Contains('"Alpha"'), Raw(Run, 1));
    Assert.IsFalse(Run.WaitReply(SEARCH_ID, 0), 'the search was still running');
  finally
    Run.Free;
  end;
end;

procedure TDLV300R2LanesTest.Definition_DuringReferences_IsAnswered;
var
  Run: TDLProxySession;
begin
  var Held: Boolean:= SearchHeld(Run);
  try
    Assert.IsTrue(Held, 'the search is running');
    Run.Write(At('textDocument/definition', 1, FUnit, CallLine, COL_NAME));
    Await(Run, 1, 'the definition');
    Assert.IsTrue(Raw(Run, 1).Contains('Ln.pas'), Raw(Run, 1));
    Assert.IsFalse(Run.WaitReply(SEARCH_ID, 0), 'the search was still running');
  finally
    Run.Free;
  end;
end;

procedure TDLV300R2LanesTest.Hover_AfterEditDuringReferences_SeesTheEdit;
var
  Run: TDLProxySession;
begin
  var Held: Boolean:= SearchHeld(Run);
  try
    Assert.IsTrue(Held, 'the search is running');
    Run.Write(Change(FUnit, Text(True)));
    Run.Write(Hover(1));
    Await(Run, 1, 'the hover');
    CheckHover(Run, 1, True, 'the hover after the edit');
    Run.Write(TDLProxyWire.Cat([Change(FUnit, Text(False)), Hover(2)]));
    Await(Run, 2, 'the second hover');
    CheckHover(Run, 2, False, 'the hover after the second edit');
    FGate.SetEvent;
    Await(Run, SEARCH_ID, 'the search');
    Assert.IsTrue(Raw(Run, SEARCH_ID).Contains('"range"'), Raw(Run, SEARCH_ID));
  finally
    Run.Free;
  end;
end;

procedure TDLV300R2LanesTest.Hover_ComputedBeforeAnEdit_IsNotServedAfterIt;
var
  Run: TDLProxySession;
begin
  Run:= Start(['DRAGLINT_MERGE_TEST_HOVER_GATE=' + FGateName]);
  try
    Run.Write(TDLProxyWire.Cat([Open(FUnit, Text(False)), Hover(1)]));
    Assert.IsTrue(FArrived.WaitFor(WAIT_MS) = wrSignaled, 'the first hover is computed and held');
    Run.Write(TDLProxyWire.Cat([Change(FUnit, Text(True)), Completion(2)]));
    { the completion's reply comes back only after the edit was read, and its merge waits for the held lane }
    FGate.SetEvent;
    Await(Run, 1, 'the first hover');
    Await(Run, 2, 'the completion');
    Run.Write(Hover(3));
    Await(Run, 3, 'the hover after the edit');
    CheckHover(Run, 3, True, 'the hover after the edit');
  finally
    Run.Free;
  end;
end;

procedure TDLV300R2LanesTest.Rounds_EveryReplyBelongsToItsText;
const
  STEP = 10;
var
  Run: TDLProxySession;
begin
  Run:= Start([]);
  try
    Run.Write(Open(FUnit, Text(False)));
    for var I: Integer:= 1 to ROUNDS do
    begin
      var Omega: Boolean:= Odd(I div 2);
      var Id: Integer:= I * STEP;
      var Name: string:= Format('round %d', [I]);
      Run.Write(TDLProxyWire.Cat([Change(FUnit, Text(Omega)), References(Id), Hover(Id + 1), Completion(Id + 2), Change(FUnit, Text(not Omega)),
        Hover(Id + 3), References(Id + 4), Completion(Id + 5)]));
      for var N: Integer:= 0 to 5 do Await(Run, Id + N, Name);
      { asked before the second edit: its own text or nothing, never the later one }
      Assert.IsFalse(HoverValue(Run, Id + 1).Contains(if Omega then ALPHA_DOC else OMEGA_DOC), Name + ': an early hover of the later text');
      CheckHover(Run, Id + 3, not Omega, Name + ', hover after the edit');
      Assert.IsTrue(Raw(Run, Id + 2).Contains(if Omega then '"Omega"' else '"Alpha"'), Name + ', completion 1: ' + Raw(Run, Id + 2));
      Assert.IsFalse(Raw(Run, Id + 2).Contains(if Omega then '"Alpha"' else '"Omega"'), Name + ', completion 1 of the later text');
      Assert.IsTrue(Raw(Run, Id + 5).Contains(if Omega then '"Alpha"' else '"Omega"'), Name + ', completion 2: ' + Raw(Run, Id + 5));
      Assert.IsTrue(Raw(Run, Id).Contains('"range"') and Raw(Run, Id + 4).Contains('"range"'), Name + ', searches');
    end;
    CheckOnlyFrames(Run);
  finally
    Run.Free;
  end;
end;

procedure TDLV300R2LanesTest.Rounds_UnindexedFilesOnBothLanes;
const
  STEP = 10;
var
  Run: TDLProxySession;
  Files: array[Boolean] of string;
begin
  TDirectory.CreateDirectory(FCtx.P('loose'));
  for var B: Boolean:= False to True do
  begin
    Files[B]:= FCtx.P(if B then 'loose\LooseTwo.pas' else 'loose\LooseOne.pas');
    TFile.WriteAllText(Files[B], Text(B).Replace('unit Ln;', if B then 'unit LooseTwo;' else 'unit LooseOne;'), TEncoding.ASCII);
  end;
  Run:= Start([]);
  try
    for var B: Boolean:= False to True do Run.Write(Open(Files[B], TFile.ReadAllText(Files[B])));
    for var I: Integer:= 1 to UNINDEXED_ROUNDS do
    begin
      var B: Boolean:= Odd(I);
      var Id: Integer:= I * STEP;
      Run.Write(TDLProxyWire.Cat([References(Id, Files[B]), At('textDocument/hover', Id + 1, Files[not B], CallLine, COL_NAME),
        References(Id + 2, Files[not B]), At('textDocument/hover', Id + 3, Files[B], CallLine, COL_NAME)]));
      for var N: Integer:= 0 to 3 do Await(Run, Id + N, Format('round %d', [I]));
      CheckHover(Run, Id + 1, not B, Format('round %d, first hover', [I]));
      CheckHover(Run, Id + 3, B, Format('round %d, second hover', [I]));
      { the cached hover of an unedited file would hide the race: an edit drops it }
      Run.Write(TDLProxyWire.Cat([Change(Files[B], TFile.ReadAllText(Files[B])), Change(Files[not B], TFile.ReadAllText(Files[not B]))]));
    end;
    CheckOnlyFrames(Run);
    Assert.IsFalse(TEncoding.UTF8.GetString(Run.ErrBytes).Contains('ephemeral index failed'), TEncoding.UTF8.GetString(Run.ErrBytes));
  finally
    Run.Free;
  end;
end;

procedure TDLV300R2LanesTest.Exit_WithAJobRunning_DoesNotHang(const pGate: string);
var
  Run: TDLProxySession;
begin
  Run:= Start([pGate + '=' + FGateName]);
  try
    Run.Write(TDLProxyWire.Cat([Open(FUnit, Text(False)), References(SEARCH_ID), Hover(1)]));
    Assert.IsTrue(FArrived.WaitFor(WAIT_MS) = wrSignaled, 'the job is held');
    Run.CloseStdIn;
    Assert.IsTrue(Run.WaitExit(WAIT_MS), 'the proxy ends although the job never does; stderr: ' + TEncoding.UTF8.GetString(Run.ErrBytes));
    Assert.IsFalse(FGate.WaitFor(0) = wrSignaled, 'control: the gate was still closed');
  finally
    Run.Free;
  end;
end;

procedure TDLV300R2LanesTest.Engine_FreedInTheMiddle_FiftyTimes;
var
  Options: TLspProxyOptions;
begin
  Options:= Default(TLspProxyOptions);
  Options.MergeHover:= True;
  Options.MergeCompletion:= True;
  Options.MergeDefinition:= True;
  Options.MergeBudgetMs:= StrToInt(LONG_BUDGET_MS);
  Options.DbPaths:= [FDb];
  for var I: Integer:= 1 to ENGINES do
  begin
    var Freed: TEvent:= TEvent.Create(nil, True, False, '');
    try
      var Round: Integer:= I;
      var Fault: string:= '';
      var Work: TThread:= TThread.CreateAnonymousThread(
        procedure
        var
          Unused: TBytes;
          Frame: TBytes;
        begin
          try
            var Engine: TProxyMergeEngine:= TProxyMergeEngine.Create(Options);
            try
              Engine.ClientWriter:= function(const AFrame: TBytes): Boolean begin Result:= True; end;
              for Frame in [Open(FUnit, Text(False)), Completion(1), At('textDocument/definition', 2, FUnit, CallLine, COL_NAME)] do
                Engine.Intercept(mdClientToServer, Frame, Length(Frame), Unused);
              Frame:= References(3);
              Engine.Answer(Frame, Length(Frame));
              Sleep(Round mod 5);
            finally
              Engine.Free;
            end;
          except  // dl:ok try-except-swallowed@5736 -- REVIEWED 2026-12-27 R2: kept in Fault, which the test asserts after the join
            on E: Exception do Fault:= E.ClassName + ': ' + E.Message;  // dl:ok parallel-for-shared-write@ecba -- REVIEWED 2026-12-27 R2: one thread per round, joined before Fault is read
          end;
          Freed.SetEvent;
        end);
      Work.FreeOnTerminate:= False;
      Work.Start;
      try
        Assert.IsTrue(Freed.WaitFor(WAIT_MS) = wrSignaled, Format('engine %d was freed', [I]));
        Work.WaitFor;
        Assert.AreEqual('', Fault, Format('engine %d', [I]));
      finally
        if Work.Finished then Work.Free;
      end;
    finally
      Freed.Free;
    end;
  end;
end;

procedure TDLV300R2LanesTest.WriteDep(pNew: Boolean; pRound: Integer);
begin
  var Dir: string:= TPath.GetDirectoryName(FUnit);
  var Txt: string:= Format(DEP_SRC, [if pNew then DEP_NEW_LINES else '', if pNew then DEP_NEW_DOC else DEP_OLD_DOC, if pNew then DEP_GAMMA_BODY else '']);
  TFile.WriteAllText(TPath.Combine(Dir, 'RxDep.pas'), Txt.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, CALLER_UNIT + '.pas'), Format(CALLER_SRC, [if pNew then LINE_ALPHA else '']), TEncoding.ASCII);
  for var I: Integer:= 1 to FILLERS do
    TFile.WriteAllText(TPath.Combine(Dir, Format('RxFill%d.pas', [I])), Format(FILLER_SRC, [I, pRound]), TEncoding.ASCII);
end;

// The database of these two tests: RxUser calls TDep.Alpha, and RxDep is what changes. FUnit and FDb name it from here on.
procedure TDLV300R2LanesTest.WriteReindexFixture;
begin
  var Dir: string:= FCtx.P('reindex');
  TDirectory.CreateDirectory(Dir);
  FUnit:= TPath.Combine(Dir, 'RxUser.pas');
  FDb:= FCtx.P('RxApp.sqlite');
  TFile.WriteAllText(FUnit, USER_SRC, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'RxApp.dproj'), PROJECT_SRC, TEncoding.ASCII);
  WriteDep(False, 0);
  var R:= TDLProcess.Run(FCtx.Exe, ['index', Dir, '--db', FDb], Dir, INDEX_MS);
  Assert.AreEqual(0, R.ExitCode, 'the first index: ' + R.StdErr);
end;

// Hover, completion and definition on the call of TDep.Alpha; each is answered by drag-lint, from the old or from the new index.
procedure TDLV300R2LanesTest.Ask(pRun: TDLProxySession; pId: Integer; const pWhat: string);
begin
  pRun.Write(TDLProxyWire.Cat([At('textDocument/hover', pId, FUnit, USER_CALL_LINE0, COL_NAME),
    At('textDocument/completion', pId + ID_COMPLETION, FUnit, USER_CALL_LINE0, COL_DOT),
    At('textDocument/definition', pId + ID_DEFINITION, FUnit, USER_CALL_LINE0, COL_NAME)]));
  for var N: Integer:= 0 to ID_DEFINITION do Await(pRun, pId + N, pWhat);
  var V: string:= HoverValue(pRun, pId);
  Assert.IsTrue(V.Contains(DEP_OLD_DOC) or V.Contains(DEP_NEW_DOC), pWhat + ', hover: [' + V + '], stderr: ' + TEncoding.UTF8.GetString(pRun.ErrBytes));
  Assert.IsTrue(Raw(pRun, pId + ID_COMPLETION).Contains('"Alpha"'), pWhat + ', completion: ' + Raw(pRun, pId + ID_COMPLETION));
  Assert.IsTrue(Raw(pRun, pId + ID_DEFINITION).Contains('RxDep.pas'), pWhat + ', definition: ' + Raw(pRun, pId + ID_DEFINITION));
end;

procedure TDLV300R2LanesTest.CheckAfterIndex(pRun: TDLProxySession; pId: Integer; pNew: Boolean; const pWhat: string);
begin
  var V: string:= HoverValue(pRun, pId);
  Assert.IsTrue(V.Contains(if pNew then DEP_NEW_DOC else DEP_OLD_DOC), pWhat + ', hover: ' + V);
  Assert.AreEqual(pNew, V.Contains(CALLER_UNIT), pWhat + ', the callers in the hover: ' + V);
  Assert.AreEqual(pNew, Raw(pRun, pId + ID_COMPLETION).Contains('"Gamma"'), pWhat + ', completion: ' + Raw(pRun, pId + ID_COMPLETION));
  Assert.IsTrue(Raw(pRun, pId + ID_DEFINITION).Contains(Format('"line":%d,', [if pNew then DEP_LINE0_NEW else DEP_LINE0_OLD])),
    pWhat + ', definition: ' + Raw(pRun, pId + ID_DEFINITION));
end;

class procedure TDLV300R2LanesTest.CheckNoLock(pRun: TDLProxySession);
begin
  var Err: string:= TEncoding.UTF8.GetString(pRun.ErrBytes);
  Assert.IsFalse(Err.ToLower.Contains('locked') or Err.ToLower.Contains('busy'), Err);
end;

procedure TDLV300R2LanesTest.Reindex_ByAnotherProcess_AnswersGoOnAndAreNewAfterwards;
var
  Run: TDLProxySession;
begin
  WriteReindexFixture;
  Run:= Start([]);
  try
    Run.Write(Open(FUnit, TFile.ReadAllText(FUnit)));
    var Id: Integer:= ASK_STEP;
    Ask(Run, Id, 'before');
    CheckAfterIndex(Run, Id, False, 'before');
    var During: Integer:= 0;
    for var Round: Integer:= 1 to INDEX_ROUNDS do
    begin
      var Name: string:= Format('round %d', [Round]);
      WriteDep(Odd(Round), Round);
      var Indexer: TIndexRun:= TIndexRun.Create(FCtx.Exe, TPath.GetDirectoryName(FUnit), FDb);
      try
        while not Indexer.Finished do
        begin
          Inc(Id, ASK_STEP);
          Ask(Run, Id, Name + ', during');
          if not Indexer.Finished then Inc(During);
          Sleep(POLL_MS);   { each check reads the whole output again }
        end;
        Assert.AreEqual('', Indexer.Failure, Name + ', the index run');
      finally
        Indexer.Free;
      end;
      Inc(Id, ASK_STEP);
      Ask(Run, Id, Name + ', after');
      CheckAfterIndex(Run, Id, Odd(Round), Name + ', after');
    end;
    Assert.IsTrue(During >= INDEX_ROUNDS, Format('control: only %d rounds of questions fell into a run', [During]));
    CheckNoLock(Run);
    CheckOnlyFrames(Run);
  finally
    Run.Free;
  end;
end;

procedure TDLV300R2LanesTest.Reindex_StartedByTheServer_AnswersGoOnAndAreNewAfterwards;
var
  Run: TDLProxySession;
begin
  WriteReindexFixture;
  WriteDep(True, 1);
  { the engine's own run behind a pause: long enough to ask during it }
  var Stub: string:= FCtx.P('reindex.cmd');
  var Done: string:= FCtx.P('reindex.done');
  TFile.WriteAllText(Stub, '@ping -n 4 127.0.0.1 >nul'#13#10'@"' + FCtx.Exe + '" %*'#13#10'@if errorlevel 1 exit /b 1'#13#10'@echo x>"' + Done + '"'#13#10,
    TEncoding.ASCII);
  Run:= Start(['DRAGLINT_LSP_TEST_MARK_INCOMPLETE=' + FDb, 'DRAGLINT_LSP_REINDEX_EXE=' + Stub, 'DRAGLINT_CONTEXT_DEFAULTS=' + FCtx.P('none.json')]);
  try
    Run.Write(Open(FUnit, TFile.ReadAllText(FUnit)));
    var Id: Integer:= ASK_STEP;
    Ask(Run, Id, 'before');
    CheckAfterIndex(Run, Id, False, 'before');
    var Watch: TStopwatch:= TStopwatch.StartNew;
    var During: Integer:= 0;
    while not TFile.Exists(Done) and (Watch.ElapsedMilliseconds < WAIT_MS) do
    begin
      Inc(Id, ASK_STEP);
      Ask(Run, Id, 'during');
      Inc(During);
      Sleep(POLL_MS);
    end;
    Assert.IsTrue(TFile.Exists(Done), 'the run ended; stderr: ' + TEncoding.UTF8.GetString(Run.ErrBytes));
    Assert.IsTrue(During > 1, 'control: questions fell into the run');
    { the process is over, the server is told a moment later }
    Watch:= TStopwatch.StartNew;
    repeat
      Sleep(POLL_MS);
      Inc(Id, ASK_STEP);
      Ask(Run, Id, 'after');
    until HoverValue(Run, Id).Contains(DEP_NEW_DOC) or (Watch.ElapsedMilliseconds > WAIT_MS);
    CheckAfterIndex(Run, Id, True, 'after');
    CheckNoLock(Run);
    CheckOnlyFrames(Run);
  finally
    Run.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300R2LanesTest);

end.