unit DRagLint.LSP.Proxy.Facts;

{ 2.2 LSPS8 -- type facts on save, collected through the proxy's own DelphiLSP.

  `lsp --proxy --typefacts-on-save`: when the client sends textDocument/didSave the proxy asks the
  DelphiLSP it already relays for (hover) at the saved unit's doubtful sites and writes the answers to the
  same sidecar, with the same keys, the `typefacts` verb uses. No second DelphiLSP is started.

  The proxy's client-to-server pump is the only writer to DelphiLSP; this collector writes through the
  frame writer the proxy gives it, which takes the proxy's child-write lock, so a request never lands
  inside a client frame. Its requests carry ids from a reserved range; their replies are recognised in
  the server-to-client stream and never reach the client. One request is in flight at a time (DelphiLSP
  keeps only the newest hover). Every failure stops the collection silently: a collector fault never
  costs the client a frame. }

interface

uses
    System.SysUtils
  , System.Classes
  , System.SyncObjs
  , System.Generics.Collections
  , System.JSON
  ;

type
  /// <summary>One place the collector may ask about: 1-based line and column like the index's refs.</summary>
  TLspFactSite = record
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>1-based column.</summary>
    Col : Integer;
    /// <summary>The name at the site, as the index has it.</summary>
    Name: string;
  end;

  /// <summary>The doubtful sites of one saved unit, from the project index.</summary>
  /// <param name="pPath">Full path of the saved file.</param>
  /// <returns>The sites; empty when there is none, or when the index is behind the file on disk.</returns>
  /// <remarks>Called on the collector's worker thread, never on a relay pump.</remarks>
  TLspFactSites = reference to function(const pPath: string): TArray<TLspFactSite>;

  /// <summary>Writes one complete LSP frame (header and body) to DelphiLSP's stdin.</summary>
  /// <param name="pFrame">The frame.</param>
  /// <returns>False when DelphiLSP's stdin is closed or the write failed.</returns>
  TLspFrameWriter = reference to function(const pFrame: TBytes): Boolean;

  /// <summary>What the collector needs; a zeroed record means off.</summary>
  TProxyFactsOptions = record
    /// <summary>The sidecar file (see TypeFactsPathFor); '' = off.</summary>
    FactsPath: string;
    /// <summary>Where the doubtful sites of a saved unit come from; nil = off.</summary>
    Sites    : TLspFactSites;
    /// <summary>Budget of one save, in milliseconds; 0 = the default 2000.</summary>
    BudgetMs : Integer;
    /// <summary>Limit of one hover, in milliseconds; 0 = the default 1000.</summary>
    TimeoutMs: Integer;
    /// <summary>Identity of the DelphiLSP executable (see LspIdentity), stored with every fact.</summary>
    LspVersion: string;
  end;

  /// <summary>What a session collected, reported once on stderr when the session ends.</summary>
  TProxyFactsCounts = record
    /// <summary>didSave messages taken.</summary>
    Saves     : Integer;
    /// <summary>Saves with no site to ask about: no doubtful site, or the index is behind the file.</summary>
    NoSites   : Integer;
    /// <summary>Sites whose stored fact is still valid.</summary>
    Cached    : Integer;
    /// <summary>Hover requests sent.</summary>
    Asked     : Integer;
    /// <summary>Hovers that gave a declaration.</summary>
    Answered  : Integer;
    /// <summary>Hovers that gave null or an empty answer.</summary>
    Null      : Integer;
    /// <summary>Hovers that failed (error reply, DelphiLSP gone).</summary>
    Error     : Integer;
    /// <summary>Saves cut short by the budget or a slow hover: the rest of their sites stays unasked.</summary>
    Incomplete: Integer;
  end;

  /// <summary>Collects type facts for saved units through the proxy's DelphiLSP.</summary>
  /// <remarks>
  /// Saved and TakeReply are called on the relay pumps and only look at bytes; the work runs on
  /// one worker thread that owns the sidecar. Never freed by the proxy before process exit (the
  /// pumps are unjoined daemons); Detach stops all further writes.
  /// </remarks>
  TProxyFactsCollector = class
  strict private
    FOpts       : TProxyFactsOptions;
    FWrite      : TLspFrameWriter;
    FLock       : TCriticalSection;
    FJobs       : TQueue<TPair<string, string>>;
    FWake       : TEvent;
    FIdle       : TEvent;
    FReply      : TEvent;
    FOutstanding: Integer;
    FWaitId     : Integer;
    FReplyJson  : string;
    FReplyError : Boolean;
    FNextId     : Integer;
    FCounts     : TProxyFactsCounts;
    FDetached   : Boolean;
    FFaults     : Integer;
    FWorker     : TThread;
    procedure WorkerLoop;
    function NextJob(out pJob: TPair<string, string>): Boolean;
    procedure Enqueue(const pPath, pSettingsHash: string);
    procedure Offer(pId: Integer; pReply: TJSONObject);
    procedure Process(const pPath, pSettingsHash: string);
    function AskDefinition(const pUri: string; const pSite: TLspFactSite; pLimitMs: Integer; out pPath: string; out pLine: Integer): Boolean;
    function Ask(const pMethod, pUri: string; const pSite: TLspFactSite; pLimitMs: Integer; out pResult: string; out pFailed: Boolean): Boolean;
  public
    /// <summary>Starts the worker.</summary>
    /// <param name="pOpts">Sidecar, site source, budget; see TProxyFactsOptions.</param>
    /// <param name="pWrite">How a frame reaches DelphiLSP.</param>
    constructor Create(const pOpts: TProxyFactsOptions; const pWrite: TLspFrameWriter);
    /// <summary>Stops the worker; pending jobs are dropped.</summary>
    destructor Destroy; override;
    /// <summary>Looks at one client frame: a didSave queues its unit.</summary>
    /// <param name="pBody">The buffer holding the frame.</param>
    /// <param name="pStart">Offset of the JSON body.</param>
    /// <param name="pLen">Length of the JSON body.</param>
    /// <param name="pSettingsHashOf">Hash of the project settings DelphiLSP has for a file (its path is the argument); nil or '' when unknown. Called on the calling pump.</param>
    /// <remarks>Cheap for every other message: one byte scan for the method name.</remarks>
    procedure Saved(const pBody: TBytes; pStart, pLen: Integer; const pSettingsHashOf: TFunc<string, string>);
    /// <summary>Looks at one server frame: a reply to one of this collector's requests is taken.</summary>
    /// <param name="pBody">The buffer holding the frame.</param>
    /// <param name="pStart">Offset of the JSON body.</param>
    /// <param name="pLen">Length of the JSON body.</param>
    /// <returns>True when the frame was a reply to a request of this collector: the relay must not forward it.</returns>
    /// <remarks>Costs nothing while no request is outstanding.</remarks>
    function TakeReply(const pBody: TBytes; pStart, pLen: Integer): Boolean;
    /// <summary>No frame is written to DelphiLSP from now on (its stdin is closing).</summary>
    procedure Detach;
    /// <summary>Ends the thread that asks (2.15). Nothing is asked or written any more, whatever the result.</summary>
    /// <param name="pMs">The longest wait.</param>
    /// <returns>True when it has ended; else it still uses this collector, which must stay.</returns>
    function Stop(pMs: Cardinal): Boolean;
    /// <summary>Waits until no save is queued or being asked.</summary>
    /// <param name="pMs">The longest wait.</param>
    /// <returns>True when the collector is idle.</returns>
    function WaitIdle(pMs: Cardinal): Boolean;
    /// <summary>The counters as one stderr line.</summary>
    /// <returns>drag-lint lsp --proxy: typefacts-on-save saves=.. nosites=.. cached=.. asked=.. answered=.. null=.. error=.. incomplete=..</returns>
    function Summary: string;
  end;

/// <summary>How long the relay lets an unfinished save finish when the client closes its end: one save's budget, one hover's limit and a grace.</summary>
/// <param name="pOpts">The collector's options; zero budget or limit means the default.</param>
/// <returns>Milliseconds.</returns>
function FactsDrainMs(const pOpts: TProxyFactsOptions): Cardinal;

/// <summary>The identity of a DelphiLSP executable, as the typefacts verb writes it: name@size@write time.</summary>
/// <param name="pExe">Full path of DelphiLSP.exe.</param>
/// <returns>The identity; '' when the file cannot be read.</returns>
function LspIdentity(const pExe: string): string;

implementation

uses
    Winapi.Windows
  , System.IOUtils
  , System.Diagnostics
  , DRagLint.LSP.TypeFacts
  , DRagLint.LSP.TypeFactsStore
  , DRagLint.LSP.VerifyClient
  ;

const
  /// the reserved id range: far above anything a client counts to
  ID_BASE      = 1_900_000_000;
  ID_SPAN      = 90_000_000;
  DEFAULT_BUDGET_MS  = 2000;
  DEFAULT_TIMEOUT_MS = 1000;
  JOB_WAIT_MS  = 200;
  DRAIN_GRACE_MS = 500;
  METHOD_SAVE  = 'textDocument/didSave';
  METHOD_HOVER = 'textDocument/hover';
  METHOD_DEFINITION = 'textDocument/definition';

function FactsDrainMs(const pOpts: TProxyFactsOptions): Cardinal;
begin
  Result:= Cardinal(if pOpts.BudgetMs > 0 then pOpts.BudgetMs else DEFAULT_BUDGET_MS) +
    Cardinal(if pOpts.TimeoutMs > 0 then pOpts.TimeoutMs else DEFAULT_TIMEOUT_MS) + DRAIN_GRACE_MS;
end;

function LspIdentity(const pExe: string): string;
begin
  Result:= '';
  try
    Result:= ExtractFileName(pExe) + '@' + IntToStr(TFile.GetSize(pExe)) + '@' +
      FormatDateTime('yyyymmddhhnnss', TFile.GetLastWriteTimeUtc(pExe));
  except
    on Exception do Result:= '';
  end;
end;

{ position of pNeedle in pBody[pStart..pStart+pLen), -1 when absent }
function BytesPos(const pBody: TBytes; pStart, pLen: Integer; const pNeedle: RawByteString): Integer;
var
  First: Byte;
  Last : Integer;
  i, k : Integer;
begin
  Result:= -1;
  if (pNeedle = '') or (pLen < Length(pNeedle)) or (pStart < 0) or (pStart + pLen > Length(pBody)) then Exit;
  First:= Byte(pNeedle[1]);
  Last:= pStart + pLen - Length(pNeedle);
  i:= pStart;   // dl:ok index-possibly-out-of-range@8789 -- every access below stays inside pStart..pStart+pLen, which the guard at the top proves lies within pBody
  while i <= Last do
  begin
    if pBody[i] = First then
    begin
      k:= 1;
      while (k < Length(pNeedle)) and (pBody[i + k] = Byte(pNeedle[k + 1])) do Inc(k);
      if k >= Length(pNeedle) then Exit(i);
    end;
    Inc(i);
  end;
end;

function FrameOf(const pJson: string): TBytes;
var
  Body: TBytes;
  Head: TBytes;
begin
  Body:= TEncoding.UTF8.GetBytes(pJson);
  Head:= TEncoding.ASCII.GetBytes('Content-Length: ' + IntToStr(Length(Body)) + #13#10#13#10);
  Result:= Head + Body;
end;

type
  { The worker: one thread, it owns the sidecar connection. }
  TFactsWorker = class(TThread)
  strict private
    FLoop : TProc;
  protected
    procedure Execute; override;
  public
    constructor Create(const pLoop: TProc);
  end;

constructor TFactsWorker.Create(const pLoop: TProc);
begin
  FLoop:= pLoop;
  FreeOnTerminate:= False;
  inherited Create(False);
end;

procedure TFactsWorker.Execute;
begin
  try
    if Assigned(FLoop) then FLoop();
  except  // dl:ok try-except-swallowed@c8db -- a collector fault ends the collection, never the relay
    on Exception do Terminate;
  end;
end;

{ The id of a reply to a request of this collector; 0 for anything else (a request, a notification, another id). }
function IdOfReply(pObj: TJSONObject): Integer;
begin
  Result:= 0;
  if (pObj.GetValue('method') <> nil) or not pObj.TryGetValue<Integer>('id', Result) then Exit(0);
  if (Result < ID_BASE) or (Result >= ID_BASE + ID_SPAN) then Result:= 0;
end;
{ ---- TProxyFactsCollector ---------------------------------------------------------------- }

constructor TProxyFactsCollector.Create(const pOpts: TProxyFactsOptions; const pWrite: TLspFrameWriter);
begin
  inherited Create;
  FOpts:= pOpts;
  if FOpts.BudgetMs <= 0 then FOpts.BudgetMs:= DEFAULT_BUDGET_MS;
  if FOpts.TimeoutMs <= 0 then FOpts.TimeoutMs:= DEFAULT_TIMEOUT_MS;
  FWrite:= pWrite;
  FLock:= TCriticalSection.Create;
  FJobs:= TQueue<TPair<string, string>>.Create;
  FWake:= TEvent.Create(nil, False, False, '');
  FIdle:= TEvent.Create(nil, True, True, '');
  FReply:= TEvent.Create(nil, True, False, '');
  FWorker:= TFactsWorker.Create(WorkerLoop);
end;

destructor TProxyFactsCollector.Destroy;
begin
  FLock.Enter;
  try
    FDetached:= True;
    FJobs.Clear;
  finally
    FLock.Leave;
  end;
  if FWorker <> nil then FWorker.Terminate;
  if FWake <> nil then FWake.SetEvent;
  if FReply <> nil then FReply.SetEvent;
  if FWorker <> nil then FWorker.WaitFor;
  FWorker.Free;
  FReply.Free;
  FIdle.Free;
  FWake.Free;
  FJobs.Free;
  FLock.Free;
  inherited;
end;

procedure TProxyFactsCollector.Saved(const pBody: TBytes; pStart, pLen: Integer; const pSettingsHashOf: TFunc<string, string>);
var
  Json: TJSONValue;
  Uri : string;
  Meth: string;
  Path: string;
  Hash: string;
begin
  if BytesPos(pBody, pStart, pLen, METHOD_SAVE) < 0 then Exit;
  Json:= nil;
  try
    try
      Json:= TJSONObject.ParseJSONValue(Copy(pBody, pStart, pLen), 0, True);
      if (Json is TJSONObject) and TJSONObject(Json).TryGetValue<string>('method', Meth) and (Meth = METHOD_SAVE) and
         TJSONObject(Json).TryGetValue<string>('params.textDocument.uri', Uri) then
      begin
        Path:= UriToPath(Uri);
        Hash:= '';
        if Assigned(pSettingsHashOf) then Hash:= pSettingsHashOf(Path);
        Enqueue(Path, Hash);
      end;
    except  // dl:ok try-except-swallowed@70c9 -- fail open by design: a frame the collector cannot read is the relay's business only
      on Exception do FreeAndNil(Json);
    end;
  finally
    Json.Free;
  end;
end;

procedure TProxyFactsCollector.Enqueue(const pPath, pSettingsHash: string);
begin
  FLock.Enter;
  try
    if FDetached then Exit;
    FJobs.Enqueue(TPair<string, string>.Create(pPath, pSettingsHash));
    FIdle.ResetEvent;
  finally
    FLock.Leave;
  end;
  FWake.SetEvent;
end;

function TProxyFactsCollector.TakeReply(const pBody: TBytes; pStart, pLen: Integer): Boolean;
var
  Json: TJSONValue;
  Id  : Integer;
begin
  Result:= False;
  if TInterlocked.CompareExchange(FOutstanding, 0, 0) = 0 then Exit;
  if BytesPos(pBody, pStart, pLen, '"id"') < 0 then Exit;
  Json:= nil;
  try
    try
      Json:= TJSONObject.ParseJSONValue(Copy(pBody, pStart, pLen), 0, True);
      if Json is TJSONObject then
      begin
        Id:= IdOfReply(TJSONObject(Json));
        if Id <> 0 then
        begin
          Result:= True;   { ours: a late reply is swallowed as well }
          TInterlocked.Decrement(FOutstanding);
          Offer(Id, TJSONObject(Json));
        end;
      end;
    except
      on Exception do Result:= False;
    end;
  finally
    Json.Free;
  end;
end;

procedure TProxyFactsCollector.Offer(pId: Integer; pReply: TJSONObject);
var
  Res: TJSONValue;
begin
  FLock.Enter;
  try
    if pId <> FWaitId then Exit;
    Res:= pReply.GetValue('result');
    FReplyError:= (pReply.GetValue('error') <> nil) or (Res = nil);
    FReplyJson:= if Res <> nil then Res.ToJSON else '';
    FReply.SetEvent;
  finally
    FLock.Leave;
  end;
end;
procedure TProxyFactsCollector.Detach;
begin
  FLock.Enter;
  try
    FDetached:= True;
  finally
    FLock.Leave;
  end;
  FReply.SetEvent;
end;

function TProxyFactsCollector.Stop(pMs: Cardinal): Boolean;
begin
  Detach;
  FWorker.Terminate;
  FWake.SetEvent;
  Result:= WaitForSingleObject(FWorker.Handle, pMs) = WAIT_OBJECT_0;
end;

function TProxyFactsCollector.WaitIdle(pMs: Cardinal): Boolean;
begin
  Result:= FIdle.WaitFor(pMs) = wrSignaled;
end;

function TProxyFactsCollector.Summary: string;
begin
  FLock.Enter;
  try
    Result:= Format('drag-lint lsp --proxy: typefacts-on-save saves=%d nosites=%d cached=%d asked=%d answered=%d null=%d error=%d incomplete=%d',
      [FCounts.Saves, FCounts.NoSites, FCounts.Cached, FCounts.Asked, FCounts.Answered, FCounts.Null, FCounts.Error, FCounts.Incomplete]);
  finally
    FLock.Leave;
  end;
end;

{ The next queued save; False when none is queued (or the collector is detached). }
function TProxyFactsCollector.NextJob(out pJob: TPair<string, string>): Boolean;
begin
  pJob:= Default(TPair<string, string>);
  FLock.Enter;
  try
    Result:= (FJobs.Count > 0) and not FDetached;
    if Result then pJob:= FJobs.Dequeue;
  finally
    FLock.Leave;
  end;
end;

procedure TProxyFactsCollector.WorkerLoop;
var
  Job: TPair<string, string>;
begin
  while not TThread.CheckTerminated do
  begin
    FWake.WaitFor(JOB_WAIT_MS);
    while NextJob(Job) do
    try
      Process(Job.Key, Job.Value);
    except  // dl:ok try-except-swallowed@aee3 -- one unit's failure ends that unit's collection only
      on Exception do Inc(FFaults);
    end;
    FLock.Enter;
    try
      if FJobs.Count = 0 then FIdle.SetEvent;
    finally
      FLock.Leave;
    end;
  end;
end;
{ One position request (hover or definition): True when a reply arrived in time (pFailed then says whether it was an error reply). }
function TProxyFactsCollector.Ask(const pMethod, pUri: string; const pSite: TLspFactSite; pLimitMs: Integer;
  out pResult: string; out pFailed: Boolean): Boolean;
var
  Req   : TJSONObject;
  Params: TJSONObject;
  Doc   : TJSONObject;
  Pos   : TJSONObject;
  Id    : Integer;
begin
  Result:= False;
  pFailed:= True;
  pResult:= '';
  Inc(FNextId);
  if FNextId >= ID_SPAN then FNextId:= 1;
  Id:= ID_BASE + FNextId;
  Doc:= TJSONObject.Create;
  Doc.AddPair('uri', pUri);
  Pos:= TJSONObject.Create;
  Pos.AddPair('line', TJSONNumber.Create(pSite.Line - 1));
  Pos.AddPair('character', TJSONNumber.Create(pSite.Col - 1));
  Params:= TJSONObject.Create;
  Params.AddPair('textDocument', Doc);
  Params.AddPair('position', Pos);
  Req:= TJSONObject.Create;
  try
    Req.AddPair('jsonrpc', '2.0');
    Req.AddPair('id', TJSONNumber.Create(Id));
    Req.AddPair('method', pMethod);
    Req.AddPair('params', Params);
    FLock.Enter;
    try
      FWaitId:= Id;
      FReplyJson:= '';
      FReplyError:= True;
      FReply.ResetEvent;
    finally
      FLock.Leave;
    end;
    TInterlocked.Increment(FOutstanding);
    if not FWrite(FrameOf(Req.ToJSON)) then
    begin
      TInterlocked.Decrement(FOutstanding);
      Exit;
    end;
  finally
    Req.Free;
  end;
  if FReply.WaitFor(pLimitMs) <> wrSignaled then Exit;
  FLock.Enter;
  try
    Result:= not FDetached;
    pFailed:= FReplyError;
    pResult:= FReplyJson;
  finally
    FLock.Leave;
  end;
end;

{ The definition of a link-less hover: sets DeclPath / DeclLine on a location reply; any miss leaves the fact as the hover gave it. }
function TProxyFactsCollector.AskDefinition(const pUri: string; const pSite: TLspFactSite; pLimitMs: Integer; out pPath: string; out pLine: Integer): Boolean;
var
  Json  : string;
  Failed: Boolean;
  Probe : TTypeFact;
begin
  Result:= False;
  pPath:= '';
  pLine:= 0;
  Probe:= Default(TTypeFact);
  if not Ask(METHOD_DEFINITION, pUri, pSite, pLimitMs, Json, Failed) or Failed then Exit;
  var Res: TJSONValue:= TJSONObject.ParseJSONValue(Json);
  try
    Result:= ParseDefinitionReply(Res, Probe);
    pPath:= Probe.DeclPath;
    pLine:= Probe.DeclLine;
  finally
    Res.Free;
  end;
end;
{ A fact the stored one may stand in for: same file content, same settings, same DelphiLSP, answered. }
function StillValid(const pFact: TTypeFact; const pFileHash, pSettingsHash, pLspVersion: string): Boolean;
begin
  var SameAsk: Boolean:= (pFact.FileHash = pFileHash) and (pFact.SettingsHash = pSettingsHash) and (pFact.LspVersion = pLspVersion);
  var DeclKept: Boolean:= (pFact.DeclPath = '') or (pFact.DeclHash = FileContentHash(pFact.DeclPath));
  Result:= (pFact.Outcome <> tfoError) and SameAsk and DeclKept;
end;

procedure TProxyFactsCollector.Process(const pPath, pSettingsHash: string);
var
  Sites   : TArray<TLspFactSite>;
  Todo    : TArray<TLspFactSite>;
  Facts   : TArray<TTypeFact>;
  Store   : TTypeFactsStore;
  Old     : TTypeFact;
  FileHash: string;
  Uri     : string;
  Watch   : TStopwatch;
  Json    : string;
  Failed  : Boolean;
  Res     : TJSONValue;
  Limit   : Int64;
  Cached  : Integer;
  DefPath : string;
  DefLine : Integer;
begin
  FLock.Enter;
  try
    Inc(FCounts.Saves);
  finally
    FLock.Leave;
  end;
  Sites:= nil;
  try
    Sites:= FOpts.Sites(pPath);
  except
    on Exception do Sites:= nil;
  end;
  FileHash:= '';
  if Length(Sites) > 0 then FileHash:= FileContentHash(pPath);
  if (Length(Sites) = 0) or (FileHash = '') then
  begin
    FLock.Enter;
    try
      Inc(FCounts.NoSites);
    finally
      FLock.Leave;
    end;
    Exit;
  end;
  Store:= TTypeFactsStore.Create(FOpts.FactsPath);
  try
    Todo:= nil;
    Cached:= 0;
    for var S in Sites do
      if Store.Find(pPath, S.Line, S.Col, Old) and StillValid(Old, FileHash, pSettingsHash, FOpts.LspVersion) then Inc(Cached)
      else Todo:= Todo + [S];
    FLock.Enter;
    try
      Inc(FCounts.Cached, Cached);
    finally
      FLock.Leave;
    end;
    if Length(Todo) = 0 then Exit;
    Uri:= PathToUri(pPath);
    Facts:= nil;
    Watch:= TStopwatch.StartNew;
    for var S in Todo do
    begin
      Limit:= FOpts.BudgetMs - Watch.ElapsedMilliseconds;
      if Limit <= 0 then
      begin
        FLock.Enter;
        try
          Inc(FCounts.Incomplete);
        finally
          FLock.Leave;
        end;
        Break;
      end;
      if Limit > FOpts.TimeoutMs then Limit:= FOpts.TimeoutMs;
      var Fact: TTypeFact:= Default(TTypeFact);
      Fact.FilePath:= pPath;
      Fact.FileHash:= FileHash;
      Fact.Line:= S.Line;
      Fact.Col:= S.Col;
      Fact.Name:= S.Name;
      Fact.SettingsHash:= pSettingsHash;
      Fact.LspVersion:= FOpts.LspVersion;
      FLock.Enter;
      try
        Inc(FCounts.Asked);
      finally
        FLock.Leave;
      end;
      if not Ask(METHOD_HOVER, Uri, S, Integer(Limit), Json, Failed) then
      begin
        { no answer in time, or DelphiLSP is gone: stop this unit, count it }
        FLock.Enter;
        try
          Inc(FCounts.Incomplete);
          Inc(FCounts.Error);
        finally
          FLock.Leave;
        end;
        Break;
      end;
      if Failed then
      begin
        FLock.Enter;
        try
          Inc(FCounts.Error);
        finally
          FLock.Leave;
        end;
        Continue;
      end;
      Res:= TJSONObject.ParseJSONValue(Json);
      try
        if ParseHoverReply(Res, Fact) then
        begin
          { a hover that names another member means the index is behind the buffer: not this site's fact }
          if (Fact.MemberName <> '') and not SameText(Fact.MemberName, S.Name) then Continue;
          FLock.Enter;
          try
            Inc(FCounts.Answered);
          finally
            FLock.Leave;
          end;
          { a hover without a declaration link: one definition for the site, as the typefacts verb does }
          if (Fact.DeclPath = '') and AskDefinition(Uri, S, Integer(Limit), DefPath, DefLine) then
          begin
            Fact.DeclPath:= DefPath;
            Fact.DeclLine:= DefLine;
          end;
        end
        else
        begin
          FLock.Enter;
          try
            Inc(FCounts.Null);
          finally
            FLock.Leave;
          end;
        end;
      finally
        Res.Free;
      end;
      Fact.DeclHash:= if Fact.DeclPath = '' then '' else FileContentHash(Fact.DeclPath);
      Facts:= Facts + [Fact];
    end;
    Store.BeginBatch;
    try
      for var F in Facts do Store.Put(F);
    finally
      Store.EndBatch;
    end;
  finally
    Store.Free;
  end;
end;

end.
