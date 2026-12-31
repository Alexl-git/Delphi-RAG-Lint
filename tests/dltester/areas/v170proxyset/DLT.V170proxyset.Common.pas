unit DLT.V170proxyset.Common;

/// <summary>Shared fixture of area v170proxyset: two small private projects with the `.delphilsp.json` RAD Studio would
/// write for them, and an LSP session with `lsp --proxy` or with RAD Studio's DelphiLSP.exe itself.</summary>
/// <remarks>Each project has a unit on its search path only (`lib\LibAlpha.pas`, `lib\LibBeta.pas`), so a server that does
/// not know the project cannot complete, hover or find it. Not thread-safe.</remarks>

interface

uses
  System.JSON,
  DLT.T2c4.Common,
  DLT.T4f.Common;

const
  /// <summary>Extension of the settings file.</summary>
  CFG_EXT = '.delphilsp.json';

type
  /// <summary>The two projects on disk.</summary>
  TPsDemo = class
  strict private
    FFx: TC4Fx;
  public
    /// <summary>Writes the projects Alpha and Beta, both with settings.</summary>
    constructor Create;
    /// <summary>Deletes them.</summary>
    destructor Destroy; override;
    /// <summary>A path inside the fixture folder.</summary>
    /// <param name="pName">Relative name.</param>
    /// <returns>The full path.</returns>
    function P(const pName: string): string;
    /// <summary>Writes an ASCII file.</summary>
    /// <param name="pName">Relative name.</param>
    /// <param name="pText">The text.</param>
    procedure Put(const pName, pText: string);
    /// <summary>The JSON a settings file of project pName holds.</summary>
    /// <param name="pName">Alpha or Beta.</param>
    /// <returns>{"settings": {...}}</returns>
    function Config(const pName: string): string;
    /// <summary>Gives a project the .dproj RAD Studio would write (a search path, a namespace list, a define, a build event)
    /// and takes its settings file away.</summary>
    /// <param name="pName">Alpha or Beta.</param>
    /// <param name="pMore">XML for the end of the file.</param>
    procedure RealProject(const pName: string; const pMore: string = '');
    /// <summary>The main unit of a project (Alpha\AlphaMain.pas).</summary>
    /// <param name="pName">Alpha or Beta.</param>
    /// <returns>The full path.</returns>
    function MainUnit(const pName: string): string;
    /// <summary>The settings file of a project.</summary>
    /// <param name="pName">Alpha or Beta.</param>
    /// <returns>The full path.</returns>
    function ConfigFile(const pName: string): string;
    /// <summary>Text of the main unit; pTyped stands as a statement in Run.</summary>
    /// <param name="pName">Alpha or Beta.</param>
    /// <param name="pTyped">What was typed, '' for nothing.</param>
    /// <returns>The source.</returns>
    class function Source(const pName, pTyped: string): string;
    /// <summary>The scratch folder.</summary>
    /// <returns>The full path.</returns>
    function Root: string;
  end;

  /// <summary>One LSP session over live pipes.</summary>
  TPsSession = class
  strict private
    FPipe   : TT4fPipe;
    FNextId : Integer;
    FVersion: Integer;
    FTrace  : string;
    function Ask(const pMethod, pParams: string; pTimeoutMs: Cardinal): TJSONValue;
    procedure Tell(const pMethod, pParams: string);
  public
    /// <summary>Starts pExe and does initialize / initialized the way RAD Studio does for a registered server
    /// (empty options), or for its own (pStock: serverType controller).</summary>
    /// <param name="pExe">The engine or DelphiLSP.exe.</param>
    /// <param name="pArgs">Its arguments.</param>
    /// <param name="pWork">Working folder.</param>
    /// <param name="pTrace">The --trace file among pArgs, '' for none.</param>
    /// <param name="pStock">True for the options of RAD Studio's own manager.</param>
    constructor Create(const pExe: string; const pArgs: TArray<string>; const pWork, pTrace: string; pStock: Boolean);
    /// <summary>shutdown, exit; kills what is left.</summary>
    destructor Destroy; override;
    /// <summary>`lsp --proxy` of the engine under test, with a trace.</summary>
    /// <param name="pDemo">The projects; the trace file lies beside them.</param>
    /// <param name="pExtra">More arguments.</param>
    /// <returns>The session.</returns>
    class function Proxy(pDemo: TPsDemo; const pExtra: TArray<string>): TPsSession;
    /// <summary>RAD Studio's own DelphiLSP with the settings of project pName, as the IDE starts it.</summary>
    /// <param name="pDemo">The projects.</param>
    /// <param name="pName">Alpha or Beta.</param>
    /// <returns>The session.</returns>
    class function Stock(pDemo: TPsDemo; const pName: string): TPsSession;
    /// <summary>Sends the client's own settings.</summary>
    /// <param name="pConfig">{"settings": {...}}</param>
    procedure SendConfig(const pConfig: string);
    /// <summary>textDocument/didOpen of the main unit of pName.</summary>
    /// <param name="pDemo">The projects.</param>
    /// <param name="pName">Alpha or Beta.</param>
    procedure Open(pDemo: TPsDemo; const pName: string);
    /// <summary>Types pTyped into the main unit of pName and completes there until pWanted is offered or pTimeoutMs is over.</summary>
    /// <param name="pDemo">The projects.</param>
    /// <param name="pName">Alpha or Beta.</param>
    /// <param name="pTyped">The prefix.</param>
    /// <param name="pWanted">The item to wait for.</param>
    /// <param name="pTimeoutMs">Limit.</param>
    /// <returns>The labels of the last answer, sorted.</returns>
    function Complete(pDemo: TPsDemo; const pName, pTyped, pWanted: string; pTimeoutMs: Cardinal): TArray<string>;
    /// <summary>Hover or definition on the call of the library routine in the main unit of pName; waits for an answer that names it.</summary>
    /// <param name="pDemo">The projects.</param>
    /// <param name="pName">Alpha or Beta.</param>
    /// <param name="pMethod">textDocument/hover or textDocument/definition.</param>
    /// <param name="pTimeoutMs">Limit.</param>
    /// <returns>The result as JSON text, '' for null.</returns>
    function AtCall(pDemo: TPsDemo; const pName, pMethod: string; pTimeoutMs: Cardinal): string;
    /// <summary>The trace so far.</summary>
    /// <returns>The text.</returns>
    function Trace: string;
    /// <summary>How many settings messages the proxy wrote to DelphiLSP itself (trace tag P&gt;S).</summary>
    /// <returns>The count.</returns>
    function Sent: Integer;
    /// <summary>stderr so far.</summary>
    /// <returns>The text.</returns>
    function StdErr: string;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths;

const
  STUDIO = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';
  LF = #10;
  REPLY_MS = 20000;
  RETRY_MS = 500;
  EXIT_MS = 4000;
  CAPS = '{"workspace":{"didChangeConfiguration":{"dynamicRegistration":true}},"textDocument":{"completion":{"completionItem":{"snippetSupport":false}}}}';
  { returnHoverModel, which the IDE sets too, is left out: it asks for a private model, not an LSP hover. }
  STOCK_OPTIONS = '{"serverType":"controller","agentCount":1,"returnDccFlags":true,"storeProjectSettings":false}';

{ TPsDemo }

constructor TPsDemo.Create;
begin
  inherited Create;
  FFx:= TC4Fx.Create('v170-proxyset');
  for var Name in ['Alpha', 'Beta'] do
  begin
    Put(Name + '\' + Name + '.dpr', 'program ' + Name + ';' + LF + 'uses' + LF + '  ' + Name + 'Main in ''' + Name + 'Main.pas'';' + LF + 'begin' + LF + '  Run;' + LF + 'end.' + LF);
    Put(Name + '\' + Name + '.dproj', '<Project/>' + LF);
    Put(Name + '\' + Name + 'Main.pas', Source(Name, ''));
    Put(Name + '\lib\Lib' + Name + '.pas', 'unit Lib' + Name + ';' + LF + 'interface' + LF + 'procedure Only' + Name + 'Proc(Count: Integer);' + LF +
      'implementation' + LF + 'procedure Only' + Name + 'Proc(Count: Integer);' + LF + 'begin' + LF + 'end;' + LF + 'end.' + LF);
    Put(Name + '\' + Name + CFG_EXT, Config(Name));
  end;
end;

destructor TPsDemo.Destroy;
begin
  FFx.Free;
  inherited;
end;

function TPsDemo.P(const pName: string): string;
begin
  Result:= FFx.P(pName);
end;

procedure TPsDemo.Put(const pName, pText: string);
begin
  FFx.Put(pName, pText);
end;

function TPsDemo.Root: string;
begin
  Result:= FFx.Work;
end;

function TPsDemo.Config(const pName: string): string;
begin
  var Search: string:= '"' + STUDIO + '\lib\win64\release";' + P(pName + '\lib');
  Result:= '{"settings":{"project":' + TT4fRpc.JStr(TT4fRpc.FileUri(P(pName + '\' + pName + '.dpr'))) +
    ',"dllname":"dcc64370.dll","dccOptions":' + TT4fRpc.JStr('--no-config -NSWinapi;System.Win;Data;System;Vcl -U' + Search + ' -I' + Search + ' -CC') +
    ',"projectFiles":[{"name":"' + pName + 'Main","file":' + TT4fRpc.JStr(TT4fRpc.FileUri(MainUnit(pName))) + '}]' +
    ',"includeDCUsInUsesCompletion":true,"enableKeyWordCompletion":true,"browsingPaths":[]}}';
end;

{ The define carries the name; the build event leaves a file, which shows whether a build step ran. }
procedure TPsDemo.RealProject(const pName, pMore: string);
begin
  Put(pName + '\' + pName + '.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' + LF +
    '<PropertyGroup><ProjectVersion>20.3</ProjectVersion><FrameworkType>VCL</FrameworkType><Base>True</Base>' +
    '<Config Condition="''$(Config)''==''''">Debug</Config><Platform Condition="''$(Platform)''==''''">Win64</Platform>' +
    '<AppType>Application</AppType><MainSource>' + pName + '.dpr</MainSource></PropertyGroup>' + LF +
    '<PropertyGroup Condition="''$(Base)''!=''''"><DCC_UnitSearchPath>lib;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>' +
    '<DCC_Namespace>Winapi;System.Win;System;Data;Vcl;$(DCC_Namespace)</DCC_Namespace><DCC_Define>ONLY_' + pName.ToUpper + ';$(DCC_Define)</DCC_Define>' +
    '<PreBuildEvent>echo x&gt;ran.txt</PreBuildEvent></PropertyGroup>' + LF +
    '<ItemGroup><DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile><DCCReference Include="' + pName + 'Main.pas"/></ItemGroup>' + LF +
    '<Import Project="$(BDS)\Bin\CodeGear.Delphi.Targets" Condition="Exists(''$(BDS)\Bin\CodeGear.Delphi.Targets'')"/>' + LF + pMore + '</Project>' + LF);
  TFile.Delete(ConfigFile(pName));
end;

function TPsDemo.MainUnit(const pName: string): string;
begin
  Result:= P(pName + '\' + pName + 'Main.pas');
end;

function TPsDemo.ConfigFile(const pName: string): string;
begin
  Result:= P(pName + '\' + pName + CFG_EXT);
end;

{ Line 9 (0-based) is the typed text, line 10 the call. }
class function TPsDemo.Source(const pName, pTyped: string): string;
begin
  Result:= 'unit ' + pName + 'Main;' + LF + 'interface' + LF + 'procedure Run;' + LF + 'implementation' + LF +
    'uses' + LF + '  System.SysUtils, System.Classes, Lib' + pName + ';' + LF + 'procedure Run;' + LF + 'begin' + LF +
    '  Sleep(0);' + LF + pTyped + LF + '  Only' + pName + 'Proc(1);' + LF + 'end;' + LF + 'end.' + LF;
end;

{ TPsSession }

constructor TPsSession.Create(const pExe: string; const pArgs: TArray<string>; const pWork, pTrace: string; pStock: Boolean);
begin
  inherited Create;
  FTrace:= pTrace;
  FPipe:= TT4fPipe.Create(pExe, pArgs, pWork);
  Ask('initialize', '{"processId":' + UIntToStr(GetCurrentProcessId) + ',"rootUri":"file:///","clientInfo":{"name":"RAD Studio"},"initializationOptions":' +
    (if pStock then STOCK_OPTIONS else '{}') + ',"capabilities":' + CAPS + '}', REPLY_MS).Free;
  Tell('initialized', '{}');
end;

destructor TPsSession.Destroy;
begin
  if FPipe <> nil then
  begin
    Ask('shutdown', 'null', EXIT_MS).Free;
    Tell('exit', 'null');
    FPipe.WaitExit(EXIT_MS);
    FPipe.Free;
  end;
  inherited;
end;

class function TPsSession.Proxy(pDemo: TPsDemo; const pExtra: TArray<string>): TPsSession;
begin
  var TraceFile: string:= pDemo.P('trace-' + UIntToStr(GetTickCount64) + '.txt');
  var Args: TArray<string>:= ['lsp', '--proxy', '--trace', TraceFile];
  Result:= TPsSession.Create(TDLPaths.EngineExe, Args + pExtra, pDemo.Root, TraceFile, False);
end;

class function TPsSession.Stock(pDemo: TPsDemo; const pName: string): TPsSession;
begin
  Result:= TPsSession.Create(STUDIO + '\bin64\DelphiLSP.exe', nil, pDemo.Root, '', True);
  Result.SendConfig(pDemo.Config(pName));
end;

procedure TPsSession.Tell(const pMethod, pParams: string);
begin
  FPipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, pMethod, pParams)));
end;

{ The "result" of the answer (a copy the caller frees), nil on timeout or error. A request from the server gets null. }
function TPsSession.Ask(const pMethod, pParams: string; pTimeoutMs: Cardinal): TJSONValue;
begin
  Result:= nil;
  Inc(FNextId);
  FPipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(FNextId, pMethod, pParams)));
  var Deadline: UInt64:= GetTickCount64 + pTimeoutMs;
  while GetTickCount64 < Deadline do
  begin
    var Msg: TJSONObject:= FPipe.ReadFrame(pTimeoutMs);
    if Msg = nil then Exit;
    try
      var Id: TJSONValue:= Msg.GetValue('id');
      if Id = nil then Continue;
      if Msg.GetValue('method') <> nil then
        FPipe.Send(TT4fRpc.Frame('{"jsonrpc":"2.0","id":' + Id.ToJSON + ',"result":null}'))
      else if Id.Value = IntToStr(FNextId) then
      begin
        if Msg.GetValue('result') <> nil then Result:= Msg.GetValue('result').Clone as TJSONValue;
        Exit;
      end;
    finally
      Msg.Free;
    end;
  end;
end;

procedure TPsSession.SendConfig(const pConfig: string);
begin
  Tell('workspace/didChangeConfiguration', pConfig);
end;

procedure TPsSession.Open(pDemo: TPsDemo; const pName: string);
begin
  Tell('textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(pDemo.MainUnit(pName))) +
    ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(TPsDemo.Source(pName, '')) + '}}');
end;

function TPsSession.Complete(pDemo: TPsDemo; const pName, pTyped, pWanted: string; pTimeoutMs: Cardinal): TArray<string>;
const
  TYPED_LINE = 9;
begin
  Inc(FVersion);
  var Uri: string:= TT4fRpc.FileUri(pDemo.MainUnit(pName));
  Tell('textDocument/didChange', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"version":' + IntToStr(FVersion + 1) + '},"contentChanges":[{"text":' +
    TT4fRpc.JStr(TPsDemo.Source(pName, pTyped)) + '}]}');
  var Deadline: UInt64:= GetTickCount64 + pTimeoutMs;
  repeat
    Result:= nil;
    var Answer: TJSONValue:= Ask('textDocument/completion', TT4fRpc.PosParams(Uri, TYPED_LINE, Length(pTyped)), REPLY_MS);
    try
      var Items: TJSONArray:= nil;
      if Answer is TJSONArray then Items:= TJSONArray(Answer)
      else if Answer is TJSONObject then Answer.TryGetValue<TJSONArray>('items', Items);
      if Items <> nil then
        for var Item in Items do Result:= Result + [Item.GetValue<string>('label', '').Trim];
    finally
      Answer.Free;
    end;
    TArray.Sort<string>(Result);
    if TArray.Contains<string>(Result, pWanted) then Exit;
    Sleep(RETRY_MS);
  until GetTickCount64 > Deadline;
end;

function TPsSession.AtCall(pDemo: TPsDemo; const pName, pMethod: string; pTimeoutMs: Cardinal): string;
const
  CALL_LINE = 10;
  CALL_COL = 5;
begin
  var Deadline: UInt64:= GetTickCount64 + pTimeoutMs;
  repeat
    var Answer: TJSONValue:= Ask(pMethod, TT4fRpc.PosParams(TT4fRpc.FileUri(pDemo.MainUnit(pName)), CALL_LINE, CALL_COL), REPLY_MS);
    try
      Result:= if (Answer = nil) or (Answer is TJSONNull) then '' else Answer.ToJSON;
    finally
      Answer.Free;
    end;
    if Result.Contains('Only' + pName) or Result.Contains('Lib' + pName) then Exit;
    Sleep(RETRY_MS);
  until GetTickCount64 > Deadline;
end;

function TPsSession.Trace: string;
begin
  Result:= '';
  if not TFile.Exists(FTrace) then Exit;
  var Stream: TFileStream:= TFileStream.Create(FTrace, fmOpenRead or fmShareDenyNone);
  try
    var Bytes: TBytes;
    SetLength(Bytes, Stream.Size);
    Stream.ReadBuffer(Bytes, Length(Bytes));
    Result:= TEncoding.UTF8.GetString(Bytes);
  finally
    Stream.Free;
  end;
end;

function TPsSession.Sent: Integer;
begin
  Result:= TRegEx.Matches(Trace, '(?m)^===== P>S \d+ bytes =====').Count;
end;

function TPsSession.StdErr: string;
begin
  Result:= FPipe.StdErr;
end;

end.
