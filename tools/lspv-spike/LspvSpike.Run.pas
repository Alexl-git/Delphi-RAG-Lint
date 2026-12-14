unit LspvSpike.Run;

{ 1.69 LSPV-SPIKE -- NOT SHIPPED: the process half of LspvSpike.dpr (one DelphiLSP session per run; see the
  program file for the command line and tools\lspv-spike\RESULTS.md for the measurement). }

interface

/// <summary>Runs the spike on the command line of the process.</summary>
/// <returns>The exit code: 0 ran, 1 crashed, 2 usage, 3 DelphiLSP could not be started or initialized.</returns>
function RunMain: Integer;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.NetEncoding,
  System.Generics.Collections,
  DRagLint.LSP.VerifyClient,
  LspvSpike.Diag;

const
  DEFAULT_EXE = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin64\DelphiLSP.exe';  // dl:ok hardcoded-absolute-path@c2c0 -- LSPV-SPIKE: default DelphiLSP location of Delphi 13; --exe overrides it; spike, not shipped
  DEFAULT_TIMEOUT_MS = 120000;
  { After the first publish for the document, wait this long for a later one (DelphiLSP may publish twice). }
  DEFAULT_QUIET_MS = 3000;
  PUMP_SLICE_MS = 200;
  EXIT_USAGE = 2;
  EXIT_NO_SERVER = 3;

var
  GUri      : string;
  GLast     : TArray<TLspDiag>;
  GPublishes: Integer;
  GLastAt   : UInt64;
  GOther    : TDictionary<string, TArray<TLspDiag>>; { --also documents: lower(decoded uri) -> last diagnostics }
  GOtherSeq : TDictionary<string, Integer>;          { --also documents: publishes seen }

function Flag(const pName, pDefault: string): string;
var
  K: Integer;
begin
  Result:= pDefault;
  for K:= 1 to ParamCount - 1 do
    if SameText(ParamStr(K), pName) then Exit(ParamStr(K + 1));
end;

function PathToUri(const pPath: string): string;
begin
  { DelphiLSP's own form: file:///C%3A/dir/x.pas }
  Result:= 'file:///' + TNetEncoding.URL.Encode(ExpandFileName(pPath).Replace('\', '/')).Replace('%2F', '/')
    .Replace('+', '%20');
end;

function SameUri(const pA, pB: string): Boolean;
begin
  Result:= SameText(TNetEncoding.URL.Decode(pA), TNetEncoding.URL.Decode(pB));
end;

procedure OnNote(pMethod: string; pParams: TJSONValue);
var
  Uri  : string;
  Diags: TArray<TLspDiag>;
begin
  if pMethod <> 'textDocument/publishDiagnostics' then Exit;
  Diags:= ParseDiagnostics(pParams, Uri);
  if not SameUri(Uri, GUri) then
  begin
    var Key: string:= LowerCase(TNetEncoding.URL.Decode(Uri));
    if GOther.ContainsKey(Key) then
    begin
      GOther[Key]:= Diags;
      GOtherSeq[Key]:= GOtherSeq[Key] + 1;
    end;
    Exit;
  end;
  GLast:= Diags;
  Inc(GPublishes);
  GLastAt:= GetTickCount64;
end;

{ Pumps until a publish for GUri arrived after pSince and pQuietMs passed without another, or the timeout. }
function WaitPublish(pClient: TLspVerifyClient; pSince, pTimeoutMs, pQuietMs: Integer; out pMs: Int64): Boolean;
var
  T0: UInt64;
begin
  T0:= GetTickCount64;
  while GetTickCount64 - T0 < UInt64(pTimeoutMs) do
  begin
    pClient.Pump(PUMP_SLICE_MS);
    if (GPublishes > pSince) and (GetTickCount64 - GLastAt >= UInt64(pQuietMs)) then Break;
  end;
  Result:= GPublishes > pSince;
  pMs:= if Result then Int64(GLastAt - T0) else -1;
end;

function SettingsOf(const pConfig: string): string;
var
  Json: TJSONValue;
begin
  Result:= '';
  Json:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pConfig, TEncoding.UTF8));
  try
    if (Json is TJSONObject) and (TJSONObject(Json).GetValue('settings') is TJSONObject) then
      Result:= TJSONObject(Json).GetValue('settings').ToJSON;
  finally
    Json.Free;
  end;
end;

procedure PrintDiags(const pTag: string; const pDiags: TArray<TLspDiag>);
var
  D: TLspDiag;
begin
  for D in pDiags do Writeln('diag'#9, pTag, #9, DiagTsv(D));
end;

procedure OpenDoc(pClient: TLspVerifyClient; const pPath: string);
var
  Doc: TJSONObject;
  Par: TJSONObject;
begin
  Doc:= TJSONObject.Create;
  Doc.AddPair('uri', PathToUri(pPath));
  Doc.AddPair('languageId', 'delphi');
  Doc.AddPair('version', TJSONNumber.Create(1));
  Doc.AddPair('text', TFile.ReadAllText(pPath));
  Par:= TJSONObject.Create;
  Par.AddPair('textDocument', Doc);
  pClient.Notify('textDocument/didOpen', Par);
end;

{ Publishes seen for a key; 0 when the key is unknown. }
function SeqOf(pSeq: TDictionary<string, Integer>; const pKey: string): Integer;
begin
  if not pSeq.TryGetValue(pKey, Result) then Result:= 0;
end;

function AllSeen(const pKeys: TArray<string>): Boolean;
begin
  Result:= True;
  for var K in pKeys do
    if SeqOf(GOtherSeq, K) = 0 then Exit(False);
end;

function AllRepublished(const pKeys: TArray<string>; pSeqBefore: TDictionary<string, Integer>): Boolean;
begin
  Result:= True;
  for var K in pKeys do
    if SeqOf(GOtherSeq, K) <= SeqOf(pSeqBefore, K) then Exit(False);
end;

function RunSpike: Integer;
var
  Client  : TLspVerifyClient;
  Sett    : string;
  Res     : TJSONValue;
  Err     : string;
  Par     : TJSONObject;
  Doc     : TJSONObject;
  Before  : TArray<TLspDiag>;
  After   : TArray<TLspDiag>;
  PubB    : Boolean;
  PubA    : Boolean;
  MsB     : Int64;
  MsA     : Int64;
  NewE    : TArray<TLspDiag>;
begin
  var Config:= Flag('--config', '');
  var FileName:= Flag('--file', '');
  var AfterFile:= Flag('--after', '');
  var Timeout:= StrToIntDef(Flag('--timeout', ''), DEFAULT_TIMEOUT_MS);
  var Quiet:= StrToIntDef(Flag('--quiet-ms', ''), DEFAULT_QUIET_MS);
  if (Config = '') or (FileName = '') or not TFile.Exists(Config) or not TFile.Exists(FileName) then
  begin
    Writeln('usage: LspvSpike --config <x.delphilsp.json> --file <unit.pas> [--after <edited.pas>] [--exe <DelphiLSP.exe>]');
    Exit(EXIT_USAGE);
  end;
  Sett:= SettingsOf(Config);
  GUri:= PathToUri(FileName);
  Client:= TLspVerifyClient.Create(Flag('--exe', DEFAULT_EXE), Flag('--trace', ''));
  try
    Client.OnServerRequest:=
      function(pMethod: string; pParams: TJSONValue): string
      begin
        Result:= if pMethod = 'workspace/configuration' then '[' + Sett + ']' else 'null';
      end;
    Client.OnNotification:= OnNote;
    try
      Client.Start;
    except
      on E: Exception do
      begin
        Writeln('lspv: cannot start DelphiLSP: ', E.Message);
        Exit(EXIT_NO_SERVER);
      end;
    end;
    Par:= TJSONObject.Create;
    Par.AddPair('processId', TJSONNumber.Create(Integer(GetCurrentProcessId)));
    Par.AddPair('rootUri', PathToUri(ExcludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(Config)))));
    Par.AddPair('capabilities', TJSONObject.Create);
    Par.AddPair('initializationOptions', TJSONObject.ParseJSONValue(Sett));
    if not Client.Request('initialize', Par, Timeout, Res, Err) then
    begin
      Writeln('lspv: DelphiLSP did not answer initialize: ', Err);
      Exit(EXIT_NO_SERVER);
    end;
    Res.Free;
    Client.Notify('initialized', TJSONObject.Create);
    Par:= TJSONObject.Create;
    Par.AddPair('settings', TJSONObject.ParseJSONValue(Sett));
    Client.Notify('workspace/didChangeConfiguration', Par);
    OpenDoc(Client, FileName);

    PubB:= WaitPublish(Client, 0, Timeout, Quiet, MsB);
    Before:= GLast;
    PrintDiags('before', Before);
    { --also: open the dependants too (e.g. drag-lint's find-callers units) and keep their diagnostics. }
    var AlsoFiles: TArray<string>:= Flag('--also', '').Split([';'], TStringSplitOptions.ExcludeEmpty);
    var AlsoKeys: TArray<string>:= nil;
    for var A in AlsoFiles do
    begin
      var Key: string:= LowerCase(TNetEncoding.URL.Decode(PathToUri(A)));
      AlsoKeys:= AlsoKeys + [Key];
      GOther.AddOrSetValue(Key, nil);
      GOtherSeq.AddOrSetValue(Key, 0);
      OpenDoc(Client, A);
    end;
    var T0: UInt64:= GetTickCount64;
    while (Length(AlsoKeys) > 0) and (GetTickCount64 - T0 < UInt64(Timeout)) and not AllSeen(AlsoKeys) do
      Client.Pump(PUMP_SLICE_MS);
    if Length(AlsoKeys) > 0 then Client.Pump(Quiet);
    var AlsoBefore: TDictionary<string, TArray<TLspDiag>>:= TDictionary<string, TArray<TLspDiag>>.Create(GOther);
    var SeqBefore: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create(GOtherSeq);
    PubA:= False;
    MsA:= -1;
    After:= nil;
    if AfterFile <> '' then
    begin
      var Seen:= GPublishes;
      Doc:= TJSONObject.Create;
      Doc.AddPair('uri', GUri);
      Doc.AddPair('version', TJSONNumber.Create(2));
      var Change:= TJSONObject.Create;
      Change.AddPair('text', TFile.ReadAllText(AfterFile));
      Par:= TJSONObject.Create;
      Par.AddPair('textDocument', Doc);
      Par.AddPair('contentChanges', TJSONArray.Create(Change));
      Client.Notify('textDocument/didChange', Par);
      PubA:= WaitPublish(Client, Seen, Timeout, Quiet, MsA);
      After:= if PubA then GLast else nil;
      PrintDiags('after', After);
      { DelphiLSP re-checks only the document that changed: re-send each dependant unchanged (version 2) so it is
        checked again against the edited unit. }
      for var A in AlsoFiles do
      begin
        Doc:= TJSONObject.Create;
        Doc.AddPair('uri', PathToUri(A));
        Doc.AddPair('version', TJSONNumber.Create(2));
        var Same:= TJSONObject.Create;
        Same.AddPair('text', TFile.ReadAllText(A));
        Par:= TJSONObject.Create;
        Par.AddPair('textDocument', Doc);
        Par.AddPair('contentChanges', TJSONArray.Create(Same));
        Client.Notify('textDocument/didChange', Par);
      end;
      var T1: UInt64:= GetTickCount64;
      while (Length(AlsoKeys) > 0) and (GetTickCount64 - T1 < UInt64(Timeout)) and not AllRepublished(AlsoKeys, SeqBefore) do
        Client.Pump(PUMP_SLICE_MS);
      if Length(AlsoKeys) > 0 then Client.Pump(Quiet);
    end;
    NewE:= NewErrors(Before, After);
    var AlsoNew: Integer:= 0;
    var AlsoRepub: Integer:= 0;
    for var K in AlsoKeys do
    begin
      if SeqOf(GOtherSeq, K) > SeqOf(SeqBefore, K) then Inc(AlsoRepub);
      var Was: TArray<TLspDiag>:= nil;
      var Now_: TArray<TLspDiag>:= nil;
      if not AlsoBefore.TryGetValue(K, Was) then Was:= nil;
      if not GOther.TryGetValue(K, Now_) then Now_:= nil;
      var N: TArray<TLspDiag>:= NewErrors(Was, Now_);
      Inc(AlsoNew, Length(N));
      PrintDiags('also-new:' + ExtractFileName(K), N);
    end;
    AlsoBefore.Free;
    SeqBefore.Free;
    var Verdict: string:= if AfterFile = '' then (if PubB then 'opened' else 'no-answer') else EditVerdict(PubA, NewE);
    if (AlsoNew > 0) and (Verdict = 'clean') then Verdict:= 'breaks';
    Writeln(Format('lspv: file=%s published_before=%d before_errors=%d t_open_ms=%d published_after=%d after_errors=%d ' +
      'new_errors=%d t_change_ms=%d also=%d also_republished=%d also_new_errors=%d verdict=%s', [ExtractFileName(FileName),
      Ord(PubB), ErrorCount(Before), MsB, Ord(PubA), ErrorCount(After), Length(NewE), MsA, Length(AlsoKeys), AlsoRepub,
      AlsoNew, Verdict]));
    Client.Shutdown;
    Result:= 0;
  finally
    Client.Free;
  end;
end;

function RunMain: Integer;
begin
  GOther:= TDictionary<string, TArray<TLspDiag>>.Create;
  GOtherSeq:= TDictionary<string, Integer>.Create;
  try
    try
      Result:= RunSpike;
    except
      on E: Exception do
      begin
        Writeln('lspv: ', E.ClassName, ': ', E.Message);
        Result:= 1;
      end;
    end;
  finally
    GOtherSeq.Free;
    GOther.Free;
  end;
end;

end.
