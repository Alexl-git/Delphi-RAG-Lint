unit DLT.V170proxytwins.Common;

/// <summary>Shared context of area v170proxytwins (twins of the run_lsp_proxy_merge_* and run_lsp_proxy_stub_modes runners): the engine
/// under test, the stub server, a scratch folder, the check recorder, numbered stub scripts and small JSON readers.</summary>
/// <remarks>A twin runs its whole runner script once in [SetupFixture] through TPxCtx and one test per runner Check asserts the recorded
/// verdict (TC4Rec / TC4Registry, the DLTC4Checks provider). Every child runs through DLT.LspProxy (piped, drained, job-scoped). Not
/// thread-safe.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.T2c4.Common,
  DLT.LspProxy;

type
  /// <summary>One twin run: engine, stub, scratch folder, recorder.</summary>
  TPxCtx = class
  strict private
    FFx: TC4Fx;
    FRec: TC4Rec;
    FKeep: TObjectList<TJSONValue>;
    FExe: string;
    FStub: string;
    FScriptN: Integer;
  public
    /// <summary>Makes the scratch folder and finds the engine (DLTESTER_ENGINE_EXE) and the stub (built once per run).</summary>
    /// <param name="pTag">Scratch folder tag.</param>
    /// <param name="pRec">The fixture's recorder (not owned).</param>
    constructor Create(const pTag: string; pRec: TC4Rec);
    /// <summary>Drops the scratch folder and the parsed JSON.</summary>
    destructor Destroy; override;
    /// <summary>Records one check (the runner's Check).</summary>
    /// <param name="pId">The check name.</param>
    /// <param name="pOk">The verdict.</param>
    /// <param name="pDetail">Detail shown when red.</param>
    procedure Check(const pId: string; pOk: Boolean; const pDetail: string = '');
    /// <summary>A path in the scratch folder.</summary>
    /// <param name="pName">Relative name.</param>
    /// <returns>The full path.</returns>
    function P(const pName: string): string;
    /// <summary>Writes the stub script scriptN.tsv (lines: method #9 delay #9 result) and names the log stubN.log.</summary>
    /// <param name="pLines">The script lines.</param>
    /// <param name="pLog">The log path of this script.</param>
    /// <returns>The environment pairs DRAGLINT_STUB_SCRIPT and DRAGLINT_STUB_LOG.</returns>
    function Script(const pLines: array of string; out pLog: string): TArray<string>;
    /// <summary>Runs `index pDir --db pDb` with the engine.</summary>
    /// <param name="pDir">Source folder.</param>
    /// <param name="pDb">DB path.</param>
    procedure Index(const pDir, pDb: string);
    /// <summary>The runners' Invoke-Raw (TDLProxyWire.Invoke) in the scratch folder.</summary>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pEnv">NAME=VALUE pairs.</param>
    /// <param name="pC1">First write.</param>
    /// <param name="pC2">Second write.</param>
    /// <param name="pGapMs">Pause before pC2.</param>
    /// <param name="pAfterReplyId">Reply to wait for before pC2.</param>
    /// <returns>The run.</returns>
    function Run(const pArgs: array of string; const pEnv: array of string; const pC1: TBytes; const pC2: TBytes = nil;
      pGapMs: Integer = 0; pAfterReplyId: Integer = 0): TDLProxyRun;
    /// <summary>The first reply to pId (TDLProxyWire.Reply), parsed objects kept by this context.</summary>
    /// <param name="pOut">The stream.</param>
    /// <param name="pId">The id.</param>
    /// <param name="pNeedResult">Only a reply that carries a result.</param>
    /// <param name="pFrame">Its frame.</param>
    /// <returns>The reply or nil.</returns>
    function Reply(const pOut: TBytes; pId: Integer; pNeedResult: Boolean; out pFrame: TDLProxyFrame): TJSONObject;
    /// <summary>Every reply to pId (TDLProxyWire.Replies).</summary>
    /// <param name="pOut">The stream.</param>
    /// <param name="pId">The id.</param>
    /// <param name="pFrames">Their frames.</param>
    /// <returns>The replies.</returns>
    function Replies(const pOut: TBytes; pId: Integer; out pFrames: TArray<TDLProxyFrame>): TArray<TJSONObject>;
    /// <summary>Every parsed JSON object of the stream (the runners' Split-Frames | ConvertFrom-Json), kept by this context.</summary>
    /// <param name="pOut">The stream.</param>
    /// <returns>The objects in order.</returns>
    function Objects(const pOut: TBytes): TArray<TJSONObject>;
    /// <summary>The engine under test.</summary>
    property Exe: string read FExe;
    /// <summary>The stub server ('' when it could not be built).</summary>
    property Stub: string read FStub;
  end;

  /// <summary>JSON readers with the runners' hashtable semantics.</summary>
  TPxJ = class
  public
    /// <summary>Walks object members by name; nil as soon as one is missing or not an object.</summary>
    /// <param name="pV">Start value.</param>
    /// <param name="pPath">Member names.</param>
    /// <returns>The value or nil.</returns>
    class function At(pV: TJSONValue; const pPath: array of string): TJSONValue;
    /// <summary>True when pV is JSON true (`-eq $true`).</summary>
    /// <param name="pV">A value or nil.</param>
    /// <returns>The verdict.</returns>
    class function IsTrue(pV: TJSONValue): Boolean;
    /// <summary>The integer of a JSON number, pDefault otherwise.</summary>
    /// <param name="pV">A value or nil.</param>
    /// <param name="pDefault">The fallback.</param>
    /// <returns>The number.</returns>
    class function Int(pV: TJSONValue; pDefault: Integer = -1): Integer;
    /// <summary>The text of a JSON string, '' otherwise.</summary>
    /// <param name="pV">A value or nil.</param>
    /// <returns>The text.</returns>
    class function Str(pV: TJSONValue): string;
    /// <summary>pV as a JSON array, nil otherwise.</summary>
    /// <param name="pV">A value or nil.</param>
    /// <returns>The array or nil.</returns>
    class function Arr(pV: TJSONValue): TJSONArray;
    /// <summary>The compact JSON of pV, '&lt;none&gt;' for nil.</summary>
    /// <param name="pV">A value or nil.</param>
    /// <returns>The text.</returns>
    class function Show(pV: TJSONValue): string;
  end;

implementation

uses
  System.IOUtils,
  DLT.Paths,
  DLT.Process;

const
  INDEX_TIMEOUT_MS = 120000;

{ TPxCtx }

constructor TPxCtx.Create(const pTag: string; pRec: TC4Rec);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= TC4Fx.Create(pTag);
  FKeep:= TObjectList<TJSONValue>.Create(True);
  FExe:= TDLPaths.EngineExe;
  FStub:= TDLProxyWire.StubExe;
end;

destructor TPxCtx.Destroy;
begin
  FKeep.Free;
  FFx.Free;
  inherited;
end;

procedure TPxCtx.Check(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(pId, pOk, pDetail);
end;

function TPxCtx.P(const pName: string): string;
begin
  Result:= FFx.P(pName);
end;

function TPxCtx.Script(const pLines: array of string; out pLog: string): TArray<string>;
begin
  Inc(FScriptN);
  var F: string:= P('script' + IntToStr(FScriptN) + '.tsv');
  pLog:= P('stub' + IntToStr(FScriptN) + '.log');
  TDLProxyWire.WriteScript(F, pLines);
  Result:= ['DRAGLINT_STUB_SCRIPT=' + F, 'DRAGLINT_STUB_LOG=' + pLog];
end;

procedure TPxCtx.Index(const pDir, pDb: string);
begin
  TDLProcess.Run(FExe, ['index', pDir, '--db', pDb], FFx.Work, INDEX_TIMEOUT_MS);
end;

function TPxCtx.Run(const pArgs: array of string; const pEnv: array of string; const pC1, pC2: TBytes; pGapMs,
  pAfterReplyId: Integer): TDLProxyRun;
begin
  Result:= TDLProxyWire.Invoke(FExe, pArgs, FFx.Work, pEnv, pC1, pC2, pGapMs, pAfterReplyId);
end;

function TPxCtx.Reply(const pOut: TBytes; pId: Integer; pNeedResult: Boolean; out pFrame: TDLProxyFrame): TJSONObject;
begin
  Result:= TDLProxyWire.Reply(pOut, pId, pNeedResult, FKeep, pFrame);
end;

function TPxCtx.Replies(const pOut: TBytes; pId: Integer; out pFrames: TArray<TDLProxyFrame>): TArray<TJSONObject>;
begin
  Result:= TDLProxyWire.Replies(pOut, pId, False, FKeep, pFrames);
end;

function TPxCtx.Objects(const pOut: TBytes): TArray<TJSONObject>;
begin
  Result:= nil;
  for var F: TDLProxyFrame in TDLProxyWire.Split(pOut) do
  begin
    var V: TJSONValue:= TJSONObject.ParseJSONValue(F.Body);
    if V = nil then
      Continue;
    FKeep.Add(V);
    if V is TJSONObject then
      Result:= Result + [TJSONObject(V)];
  end;
end;

{ TPxJ }

class function TPxJ.At(pV: TJSONValue; const pPath: array of string): TJSONValue;
begin
  Result:= pV;
  for var N: string in pPath do
  begin
    if Result is not TJSONObject then
      Exit(nil);
    Result:= TJSONObject(Result).GetValue(N);
  end;
end;

class function TPxJ.IsTrue(pV: TJSONValue): Boolean;
begin
  Result:= pV is TJSONTrue;
end;

class function TPxJ.Int(pV: TJSONValue; pDefault: Integer): Integer;
begin
  Result:= if pV is TJSONNumber then TJSONNumber(pV).AsInt else pDefault;
end;

class function TPxJ.Str(pV: TJSONValue): string;
begin
  Result:= if pV is TJSONString then TJSONString(pV).Value else '';
end;

class function TPxJ.Arr(pV: TJSONValue): TJSONArray;
begin
  Result:= if pV is TJSONArray then TJSONArray(pV) else nil;
end;

class function TPxJ.Show(pV: TJSONValue): string;
begin
  Result:= if pV = nil then '<none>' else pV.ToJSON;
end;

end.
