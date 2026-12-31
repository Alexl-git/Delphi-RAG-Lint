unit DRagLint.LSP.Proxy.Settings;

{ 1.70 PROXY-SETTINGS -- the project settings `lsp --proxy` gives DelphiLSP itself.

  HOW RAD STUDIO DOES IT. DelphiLSP learns a project from ONE message: the
  notification workspace/didChangeConfiguration whose settings hold project, dllname, dccOptions,
  projectFiles, ... RAD Studio's own Pascal manager (delphicoreide370.bpl) sends it
  after `initialize`; neither the command line (only -LogModes) nor the initialize
  options (serverType, agentCount, returnDccFlags, ...) name a project. To a server
  registered by the user (LSP\UserDefined, which is how drag-lint is registered)
  RAD Studio sends empty initializationOptions and never the notification. DelphiLSP
  behind the proxy then knows no search path and completes `Ta` to 2 items, not 1183.

  So the proxy sends that notification, with the `settings` object of the
  `<Project>.delphilsp.json` beside the project. The file holds exactly what RAD
  Studio would send.

  2.16 LSP316: RAD Studio writes that file only while its OWN server is the one in use. Where it is missing, not
  usable or older than the .dproj, the settings are made from the .dproj (Maker, DRagLint.LSP.Proxy.MakeSettings)
  and stay in memory: no `.delphilsp.json` is ever written or changed here. }

interface

uses
    System.SysUtils
  , System.Generics.Collections
  ;

type
  /// <summary>Makes the `settings` object of a project that has no usable `.delphilsp.json`.</summary>
  /// <param name="AProject">The .dproj, full path.</param>
  /// <param name="AWhyNot">Why there are none; '' when there are.</param>
  /// <returns>JSON text, or ''.</returns>
  TSettingsMaker = reference to function(const AProject: string; out AWhyNot: string): string;

  /// <summary>One `.delphilsp.json`, or one .dproj settings are made from, read and judged.</summary>
  TProxyProjectConfig = class
  strict private
    FRetryAt: UInt64;
  public
    /// <summary>Full path of the file.</summary>
    Path: string;  // dl:ok public-field@4449 -- REVIEWED 2026-12-16 PROXYSET: a plain data holder, filled once by ReadConfig in this unit
    /// <summary>Its write time when it was read.</summary>
    Stamp: TDateTime;  // dl:ok public-field@c7dc -- REVIEWED 2026-12-16 PROXYSET: a plain data holder, filled once by ReadConfig in this unit
    /// <summary>The project's main source (.dpr / .dpk) the settings name.</summary>
    ProjectFile: string;  // dl:ok public-field@642e -- REVIEWED 2026-12-16 PROXYSET: a plain data holder, filled once by ReadConfig in this unit
    /// <summary>The `settings` object as JSON text; '' when the file is not usable, and for a .dproj until they were made.</summary>
    Settings: string;  // dl:ok public-field@6468 -- REVIEWED 2026-12-16 PROXYSET: a plain data holder, filled once by ReadConfig in this unit
    /// <summary>The project's units as the file writes their paths, the main source first.</summary>
    Units: TArray<string>;  // dl:ok public-field@0cf6 -- REVIEWED 2026-12-16 LSPV4: a plain data holder, filled once by ReadConfig in this unit
    /// <summary>Why the file is not usable; '' when it is.</summary>
    Problem: string;  // dl:ok public-field@cc02 -- REVIEWED 2026-12-16 PROXYSET: a plain data holder, filled once by ReadConfig in this unit
    /// <summary>True when the project's .dproj was written after the file. Such a file is still used.</summary>
    OlderThanProject: Boolean;  // dl:ok public-field@e37b -- REVIEWED 2026-12-16 PROXYSET: a plain data holder, filled once by ReadConfig in this unit
    /// <summary>The project's units, lower-case full paths, the main source included.</summary>
    Files: THashSet<string>;  // dl:ok public-field@100e -- REVIEWED 2026-12-16 PROXYSET: a plain data holder, filled once by ReadConfig in this unit
    /// <summary>The constructor: creates an empty config.</summary>
    constructor Create;
    /// <summary>Frees the unit list.</summary>
    destructor Destroy; override;
    /// <summary>True when the project lists AFile.</summary>
    /// <param name="AFile">Full path; letter case does not matter.</param>
    /// <returns>True for a unit of the project or its main source.</returns>
    function Lists(const AFile: string): Boolean;
    /// <summary>GetTickCount64 from which a failed making is tried again; 0 = only when the file changes.</summary>
    property RetryAt: UInt64 read FRetryAt write FRetryAt;
  end;

  /// <summary>Watches the client's messages and says when DelphiLSP must get project settings.</summary>
  /// <remarks>
  /// Not thread-safe: the proxy calls it on its client-to-server pump only, the one
  /// thread that writes to DelphiLSP, so the settings never land inside another message.
  /// The client's own settings win: after the first one (didChangeConfiguration or
  /// initialize with `dccOptions` or `settingsFile`) Observe never answers a frame again.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.VerifyEdit.pas) ?, declaration (DRagLint.LSP.Proxy.pas) ?, DRagLint.CLI.VerifyEdit.TVerifier.Create (DRagLint.CLI.VerifyEdit.pas), DRagLint.LSP.Proxy.RunLspProxy (DRagLint.LSP.Proxy.pas)</para>
  /// <para>Used in units: DRagLint.CLI.VerifyEdit, DRagLint.LSP.Proxy</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TProxySettingsFeed = class
  strict private
    FConfigs   : TObjectDictionary<string, TProxyProjectConfig>; { by lower-case path }
    FClientOwns: Boolean;
    FSentPath  : string;    { the file DelphiLSP has now, '' = none }
    FSentStamp : TDateTime;
    FLastFile  : string;
    FLastNote  : string;
    FLastLook  : UInt64;    { tick of the last search for FLastFile }
    FRetryMs   : Cardinal;
    FSentProject: string;   { its main source }
    FSentDproj : TDateTime; { write time of the .dproj the settings in force belong to }
    FMaker     : TSettingsMaker;
    FTrouble   : string;
    FOwnFails  : Boolean;          { the last search met the project of the file, not only a bad file of others on the way up }
    FToldReason: string;           { the last reason the client got as a message }
    FWarned    : TList<string>;    { the documents (URI as the client writes it) that carry the reason as a finding }
    FForClient : TArray<string>;
    procedure Tell(const AUri: string);
    procedure TakeBack(const AUri: string);
    procedure TakeBackAll;
    function Made(AConfig: TProxyProjectConfig): TProxyProjectConfig;
    function Load(const APath: string): TProxyProjectConfig;
    function ListedIn(const ADir, AFile: string; ADecided: Boolean; var ANearest: TProxyProjectConfig; var AWhyNot: string): TProxyProjectConfig;
    function Pick(const AFile: string; out AWhyNot: string): TProxyProjectConfig;
    function FrameForFile(const AFile: string; AOpened: Boolean; out ANote: string): TBytes;
  public
    /// <summary>The constructor: creates a feed that has sent nothing.</summary>
    constructor Create;
    /// <summary>Frees the configs read.</summary>
    destructor Destroy; override;
    /// <summary>Looks at one client message before it is forwarded.</summary>
    /// <param name="AFrame">The message, header included. Never changed.</param>
    /// <param name="ALen">Its length in bytes.</param>
    /// <param name="ANote">One line for the trace and stderr; '' when there is nothing new to say.</param>
    /// <returns>A complete didChangeConfiguration message to write to DelphiLSP BEFORE this one;
    /// nil when DelphiLSP has the right settings, or none can be given.</returns>
    /// <remarks>
    /// A file belongs to the project whose settings list it. A file no project lists keeps
    /// the settings DelphiLSP has; when it has none, the nearest folder upwards that holds a
    /// `.delphilsp.json` decides. A .dpr / .dpk is taken only with its own file. With a Maker a .dproj counts
    /// like a settings file (one that lists the file; as the nearest, only when it is alone in its folder), and it
    /// also takes the place of its own `.delphilsp.json` when that is older or not usable.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Proxy.FeedSettings (DRagLint.LSP.Proxy.pas)</para>
    /// <para>Calls: DRagLint.LSP.Proxy.Settings.LocalPath, DRagLint.LSP.Proxy.Settings.StringValue, DRagLint.LSP.Proxy.Settings.TProxySettingsFeed.FrameForFile, DRagLint.LSP.Proxy.Settings.ValueStart, System.StrUtils.IndexStr</para>
    /// <para>Returns: nil; FrameForFile(FileName, Kind = M_OPEN, ANote)</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 24 lines (full implementation)</para>
    /// <para>Reads: FClientOwns, FLastNote   Writes: FClientOwns, FLastNote</para>
    /// <para>Mutates: ANote (out)</para>
    /// <seealso cref="DRagLint.LSP.Proxy.Settings.LocalPath"/>
    /// <seealso cref="DRagLint.LSP.Proxy.Settings.StringValue"/>
    /// <seealso cref="DRagLint.LSP.Proxy.Settings.TProxySettingsFeed.FrameForFile"/>
    /// <seealso cref="DRagLint.LSP.Proxy.Settings.ValueStart"/>
    /// <seealso cref="System.StrUtils.IndexStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Observe(const AFrame: TBytes; ALen: Integer; out ANote: string): TBytes;
    /// <summary>The settings of the project AFile belongs to, chosen as Observe chooses them.</summary>
    /// <param name="AFile">Full path of a source file.</param>
    /// <param name="AWhyNot">Why there are none; '' when there are.</param>
    /// <returns>Owned by the feed, valid until the next call; nil when no usable file was found. It may be a project that does
    /// not list AFile: test Lists.</returns>
    function ConfigFor(const AFile: string; out AWhyNot: string): TProxyProjectConfig;
    /// <summary>The settings in one named `.delphilsp.json`.</summary>
    /// <param name="APath">Full path of the settings file.</param>
    /// <param name="AWhyNot">Why it cannot be used; '' when it can.</param>
    /// <returns>Owned by the feed, valid until the next call; nil when it cannot be used.</returns>
    function ConfigAt(const APath: string; out AWhyNot: string): TProxyProjectConfig;
    /// <summary>How long a file without usable settings is left alone before the folders are searched
    /// again, in milliseconds; a didOpen searches at once. Default 2000: a search per keystroke would
    /// slow the relay, most on a network drive.</summary>
    property RetryMs: Cardinal read FRetryMs write FRetryMs;
    /// <summary>Makes the settings of a project without a usable file; called once per state of the .dproj. nil (the
    /// default): only files RAD Studio wrote count.</summary>
    property Maker: TSettingsMaker read FMaker write FMaker;
    /// <summary>After Observe: what the user should be told, because the file he is in has no settings and DelphiLSP
    /// will answer next to nothing. '' when there is nothing to tell, also for a single file: no project, or only an unusable settings file of another one in a folder above.</summary>
    property Trouble: string read FTrouble;
    /// <summary>After Observe: the notifications to write to the client, as JSON bodies without a header; empty when there is
    /// nothing new.</summary>
    /// <remarks>A Trouble goes out as window/showMessage, once for each reason, and as a finding at the first line of every
    /// document concerned, because RAD Studio shows findings but no messages of a server. The finding is taken back when
    /// the document is closed or DelphiLSP gets settings. DelphiLSP publishes nothing for a document without settings, so
    /// nothing replaces it before.</remarks>
    property ForClient: TArray<string> read FForClient;
  end;

implementation

uses
  DRagLint.Core.Encoding,
    Winapi.Windows
  , System.DateUtils
  , System.IOUtils
  , System.JSON
  , System.NetEncoding
  , System.StrUtils
  , DRagLint.LSP.Proxy.MakeSettings
  ;

const
  CONFIG_EXT  = '.delphilsp.json';
  PROJECT_EXT = '.dproj';
  MAKE_AGAIN = 30; { a maker that raised (time-out on a busy PC) is asked again after this many times RetryMs }
  FILE_SCHEME = 'file:///';
  { The compiler DLLs of the one Studio the proxy starts (TStudioEnv is pinned to 37.0). }
  RETRY_DEFAULT_MS = 2000;
  DLL_SUFFIX  = '370.dll';
  PREFIX      = 'drag-lint lsp --proxy: ';
  ORD_QUOTE   = Ord('"');
  ORD_ESCAPE  = Ord('\');
  ORD_COLON   = Ord(':');

  { What the user does in an editor. documentSymbol, resolve and the like are left out: the IDE
    sends them for files nobody is looking at. }
  ACTIVE_METHODS: array[0..7] of string = (
    'textDocument/didOpen', 'textDocument/didChange', 'textDocument/completion', 'textDocument/hover',
    'textDocument/definition', 'textDocument/declaration', 'textDocument/implementation', 'textDocument/signatureHelp');
  M_OPEN = 0; { index of didOpen }
  METHOD_CLOSE = 'textDocument/didClose';
  NOTIFY = '{"jsonrpc":"2.0","method":"%s","params":{%s}}';
  FINDING = '{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":4}},"severity":2,"source":"drag-lint","code":"project-settings","message":%s}';

{ The offset just after the colon of the first member AKey, or -1. A document's text cannot match:
  inside a JSON string the quotes of "uri" are escaped. }
function ValueStart(const AFrame: TBytes; ALen: Integer; const AKey: string): Integer;
var
  Key : TBytes;
  I, J: Integer;
begin
  Key:= TEncoding.ASCII.GetBytes('"' + AKey + '"');
  for I:= 0 to ALen - Length(Key) - 1 do
  begin
    if (AFrame[I] <> ORD_QUOTE) or not CompareMem(@AFrame[I], @Key[0], Length(Key)) then Continue;
    J:= I + Length(Key);  // dl:ok index-possibly-out-of-range@27ab -- REVIEWED 2026-12-16 PROXYSET: ALen <= Length(AFrame) is the pump's contract, J < ALen is tested before each read
    while (J < ALen) and (AFrame[J] <= Ord(' ')) do Inc(J);  // dl:ok index-possibly-out-of-range@febd -- REVIEWED 2026-12-16 PROXYSET: ALen <= Length(AFrame) is the pump's contract and the index is tested against ALen before each read
    if (J < ALen) and (AFrame[J] = ORD_COLON) then Exit(J + 1);
  end;
  Result:= -1;
end;

{ The string value of the first member AKey, or ''. Only that literal is decoded, so a didChange
  that carries a whole unit costs a scan up to its uri and no JSON parse. }
function StringValue(const AFrame: TBytes; ALen: Integer; const AKey: string): string;
var
  First, Last: Integer;
  Json       : TJSONValue;
begin
  Result:= '';
  First:= ValueStart(AFrame, ALen, AKey);  // dl:ok index-possibly-out-of-range@7d33 -- REVIEWED 2026-12-16 PROXYSET: ALen <= Length(AFrame) is the pump's contract and the index is tested against ALen before each read
  if First < 0 then Exit;
  while (First < ALen) and (AFrame[First] <= Ord(' ')) do Inc(First);  // dl:ok index-possibly-out-of-range@6ca1 -- REVIEWED 2026-12-16 PROXYSET: ALen <= Length(AFrame) is the pump's contract and the index is tested against ALen before each read
  if (First >= ALen) or (AFrame[First] <> ORD_QUOTE) then Exit;
  Last:= First + 1;  // dl:ok index-possibly-out-of-range@a841 -- REVIEWED 2026-12-16 PROXYSET: ALen <= Length(AFrame) is the pump's contract and the index is tested against ALen before each read
  while (Last < ALen) and (AFrame[Last] <> ORD_QUOTE) do
    if AFrame[Last] = ORD_ESCAPE then Inc(Last, 2) else Inc(Last);
  if Last >= ALen then Exit;
  Json:= TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(AFrame, First, Last - First + 1));
  try
    if Json is TJSONString then Result:= Json.Value;
  finally
    Json.Free;
  end;
end;

{ file:///C%3A/a/b.pas -> C:\a\b.pas; '' for any other scheme. A '+' is a plus, not a blank. }
function LocalPath(const AUri: string): string;
begin
  if not StartsText(FILE_SCHEME, AUri) then Exit('');
  Result:= TNetEncoding.URL.Decode(Copy(AUri, Length(FILE_SCHEME) + 1, MaxInt).Replace('+', '%2B'));
  Result:= Result.Replace('/', '\');
end;

function IsProjectSource(const AFile: string): Boolean;
begin
  Result:= EndsText('.dpr', AFile) or EndsText('.dpk', AFile);
end;

{ TProxyProjectConfig }

constructor TProxyProjectConfig.Create;
begin
  inherited Create;
  Files:= THashSet<string>.Create;
end;

destructor TProxyProjectConfig.Destroy;
begin
  Files.Free;
  inherited;
end;

function TProxyProjectConfig.Lists(const AFile: string): Boolean;
begin
  Result:= Files.Contains(LowerCase(AFile));
end;

{ The write time of a file, 0 when it is gone. }
function AgeOf(const APath: string): TDateTime;
begin
  if (APath = '') or not FileAge(APath, Result) then Result:= 0;
end;

{ Fills AConfig from its .dproj: which files it has. The settings are made later, when a file of it is opened. }
procedure ReadProject(AConfig: TProxyProjectConfig);
begin
  var Members:= ReadProjectMembers(AConfig.Path);
  AConfig.ProjectFile:= Members.MainSource;
  AConfig.Units:= [Members.MainSource] + Members.Units;
  for var Name in AConfig.Units do AConfig.Files.Add(LowerCase(Name));
end;

{ Fills AConfig from its file; what makes the file unusable goes to Problem. }
procedure ReadConfig(AConfig: TProxyProjectConfig);
var
  Root    : TJSONValue;
  Settings: TJSONObject;
  Units   : TJSONArray;
  Text    : string;
begin
  Root:= TJSONObject.ParseJSONValue(TSourceFile.ReadUserText(AConfig.Path));
  try
    if (Root = nil) or not Root.TryGetValue<TJSONObject>('settings', Settings) then
    begin
      AConfig.Problem:= 'it is not JSON with a "settings" object';
      Exit;
    end;
    if Settings.TryGetValue<string>('project', Text) then AConfig.ProjectFile:= LocalPath(Text);
    if not Settings.TryGetValue<string>('dccOptions', Text) or (Text.Trim = '') then
    begin
      AConfig.Problem:= 'it has no compiler options';
      Exit;
    end;
    if (AConfig.ProjectFile = '') or not FileExists(AConfig.ProjectFile) then
    begin
      AConfig.Problem:= 'stale: its project does not exist: ' + AConfig.ProjectFile;
      Exit;
    end;
    if not SameText(ExtractFilePath(AConfig.ProjectFile), ExtractFilePath(AConfig.Path)) then
    begin
      AConfig.Problem:= 'stale: it describes a project in another folder: ' + AConfig.ProjectFile;
      Exit;
    end;
    if Settings.TryGetValue<string>('dllname', Text) and (Text <> '') and not EndsText(DLL_SUFFIX, Text) then
    begin
      AConfig.Problem:= 'stale: it was written by another RAD Studio version (' + Text + ')';
      Exit;
    end;
    AConfig.Files.Add(LowerCase(AConfig.ProjectFile));
    AConfig.Units:= [AConfig.ProjectFile];
    if Settings.TryGetValue<TJSONArray>('projectFiles', Units) then
      for var Item in Units do
        if Item.TryGetValue<string>('file', Text) and AConfig.Files.Add(LowerCase(LocalPath(Text))) then
          AConfig.Units:= AConfig.Units + [LocalPath(Text)];
    AConfig.Settings:= Settings.ToJSON;
  finally
    Root.Free;
  end;
end;

{ TProxySettingsFeed }

constructor TProxySettingsFeed.Create;
begin
  inherited Create;
  FConfigs:= TObjectDictionary<string, TProxyProjectConfig>.Create([doOwnsValues]);
  FWarned:= TList<string>.Create;
  FRetryMs:= RETRY_DEFAULT_MS;
end;

destructor TProxySettingsFeed.Destroy;
begin
  FWarned.Free;
  FConfigs.Free;
  inherited;
end;

{ The config of APath, re-read when the file changed; nil when the file is gone. }
function TProxySettingsFeed.Load(const APath: string): TProxyProjectConfig;
var
  Stamp: TDateTime;
  Key  : string;
begin
  if not FileAge(APath, Stamp) then Exit(nil);
  Key:= LowerCase(APath);
  if not (FConfigs.TryGetValue(Key, Result) and SameDateTime(Result.Stamp, Stamp) and ((Result.RetryAt = 0) or (GetTickCount64 < Result.RetryAt))) then
  begin
    Result:= TProxyProjectConfig.Create;
    FConfigs.AddOrSetValue(Key, Result);
    Result.Path := APath;
    Result.Stamp:= Stamp;
    try
      if EndsText(PROJECT_EXT, APath) then ReadProject(Result) else ReadConfig(Result);
    except
      on E: Exception do Result.Problem:= 'it cannot be read (' + E.Message + ')';
    end;
  end;
  { the .dproj can change while its settings file stays as it is }
  Result.OlderThanProject:= (Result.ProjectFile <> '') and (AgeOf(ChangeFileExt(Result.ProjectFile, PROJECT_EXT)) > Stamp);
end;

{ AConfig with its settings, made now when it is a .dproj that has none yet; a failure goes to Problem, so it is tried once
  per state of the file. }
function TProxySettingsFeed.Made(AConfig: TProxyProjectConfig): TProxyProjectConfig;
var
  WhyNot: string;
begin
  Result:= AConfig;
  if (AConfig = nil) or (AConfig.Problem <> '') or (AConfig.Settings <> '') or not Assigned(FMaker) then Exit;
  try
    AConfig.Settings:= FMaker(AConfig.Path, WhyNot);
    if AConfig.Settings = '' then AConfig.Problem:= WhyNot;
  except
    on E: Exception do
    begin
      AConfig.Problem:= 'its settings could not be made (' + E.Message + ')';
      AConfig.RetryAt:= GetTickCount64 + UInt64(FRetryMs) * MAKE_AGAIN;
    end;
  end;
end;

{ The config AFile belongs to (see Observe's remarks), or nil with the reason. }
{ Adds why a file is not used to the reasons found before it. }
procedure AddProblem(AConfig: TProxyProjectConfig; var AWhyNot: string);
begin
  AWhyNot:= AWhyNot + (if AWhyNot = '' then '' else '; ') + AConfig.Path + ' is not used: ' + AConfig.Problem;
end;

{ The usable project of one folder that lists AFile, else nil. Before a folder decided (ADecided), the only project there becomes
  the nearest one (ANearest), and AWhyNot says why none can be taken. }
function TProxySettingsFeed.ListedIn(const ADir, AFile: string; ADecided: Boolean; var ANearest: TProxyProjectConfig; var AWhyNot: string): TProxyProjectConfig;
begin
  Result:= nil;
  var Projects:= TDirectory.GetFiles(ADir, '*' + PROJECT_EXT);
  var Failed:= False;
  for var Name in Projects do
  begin
    var Config:= Load(Name);
    if (Config = nil) or not Config.Lists(AFile) then Continue;
    if Config.Problem = '' then Exit(Config);
    if not ADecided then AddProblem(Config, AWhyNot);
    Failed:= True;
    FOwnFails:= True;
  end;
  if (ANearest <> nil) or ADecided or Failed or (Length(Projects) = 0) then Exit;
  if Length(Projects) = 1 then ANearest:= Load(Projects[0])
  else if AWhyNot = '' then AWhyNot:= 'none of the projects in ' + ADir + ' lists it';
end;

function TProxySettingsFeed.Pick(const AFile: string; out AWhyNot: string): TProxyProjectConfig;
var
  Current, Nearest, Config: TProxyProjectConfig;
  Dir, Up                 : string;
  Decided                 : Boolean; { a folder with a config was reached: none further up is a fallback }
begin
  AWhyNot:= '';
  Current:= if FSentPath = '' then nil else Load(FSentPath);
  if (Current <> nil) and Current.Lists(AFile) then Exit(Current);
  Nearest:= nil;
  Decided:= False;
  Dir:= ExtractFileDir(AFile);
  while Dir <> '' do
  begin
    if DirectoryExists(Dir) then
    begin
      var Here: TProxyProjectConfig:= nil;
      for var Name in TDirectory.GetFiles(Dir, '*' + CONFIG_EXT) do
      begin
        Config:= Load(Name);
        if Config = nil then Continue;
        if Config.Problem <> '' then
        begin
          if not Decided then AWhyNot:= Config.Path + ' is not used: ' + Config.Problem;
          Continue;
        end;
        if Config.Lists(AFile) then Exit(Config);
        if (Here = nil) or (Config.Stamp > Here.Stamp) then Here:= Config;
      end;
      if Assigned(FMaker) then
      begin
        Config:= ListedIn(Dir, AFile, Decided, Here, AWhyNot);
        if Config <> nil then Exit(Config);
      end;
      if not Decided then
      begin
        Nearest:= Here;
        Decided:= (Here <> nil) or (AWhyNot <> '');
      end;
    end;
    Up:= ExtractFileDir(Dir);
    if Up = Dir then Break;
    Dir:= Up;
  end;
  if IsProjectSource(AFile) then Result:= nil
  else if FSentPath <> '' then Result:= Current
  else Result:= Nearest;
  if (Result = nil) and (AWhyNot = '') then AWhyNot:= 'no ' + CONFIG_EXT + (if Assigned(FMaker) then ' and no .dproj' else '') + ' found for it';
end;

{ AConfig when it can be used, else nil with the reason. }
function Usable(AConfig: TProxyProjectConfig; var AWhyNot: string): TProxyProjectConfig;
begin
  Result:= AConfig;
  if (Result = nil) or (Result.Problem = '') then Exit;
  AddProblem(Result, AWhyNot);
  Result:= nil;
end;

function TProxySettingsFeed.ConfigFor(const AFile: string; out AWhyNot: string): TProxyProjectConfig;
begin
  FOwnFails:= False;
  Result:= Pick(AFile, AWhyNot);
  FOwnFails:= FOwnFails or (Result <> nil);
  { an old file of RAD Studio is kept for the case that the .dproj gives nothing }
  if (Result <> nil) and Result.OlderThanProject and Assigned(FMaker) then
  begin
    var Fresh:= Made(Load(ChangeFileExt(Result.ProjectFile, PROJECT_EXT)));
    if (Fresh <> nil) and (Fresh.Problem = '') then Result:= Fresh;
  end;
  Result:= Usable(Made(Result), AWhyNot);
  if Result <> nil then AWhyNot:= '';
end;

function TProxySettingsFeed.ConfigAt(const APath: string; out AWhyNot: string): TProxyProjectConfig;
begin
  AWhyNot:= '';
  Result:= Load(APath);
  if Result = nil then AWhyNot:= 'the settings file does not exist: ' + APath;
  Result:= Usable(Result, AWhyNot);
end;

function TProxySettingsFeed.FrameForFile(const AFile: string; AOpened: Boolean; out ANote: string): TBytes;
var
  Config: TProxyProjectConfig;
  WhyNot: string;
  Stamp : TDateTime;
  Body  : TBytes;
begin
  ANote := '';
  Result:= nil;
  FTrouble:= '';
  { the file the user is already in: every keystroke ends here, unless its settings changed on disk }
  if not AOpened and SameText(AFile, FLastFile) then
  begin
    if GetTickCount64 - FLastLook < FRetryMs then Exit;
    if (FSentPath <> '') and FileAge(FSentPath, Stamp) and SameDateTime(Stamp, FSentStamp) and
       SameDateTime(FSentDproj, AgeOf(ChangeFileExt(FSentProject, PROJECT_EXT))) then Exit;
  end;
  FLastFile:= AFile;
  FLastLook:= GetTickCount64;
  Config:= ConfigFor(AFile, WhyNot);
  if Config = nil then
  begin
    ANote:= PREFIX + 'no project settings sent to DelphiLSP for ' + AFile + ': ' + WhyNot + '. ' +
            (if FSentPath = '' then 'It answers without the project''s search path'
             else 'It keeps the settings of ' + FSentPath) +
            '. RAD Studio writes the file when its Code Insight option "Generate LSP Config" is on AND its own server is the one selected for Pascal, not this one.';
    if (FSentPath = '') and FOwnFails then
      FTrouble:= 'drag-lint: no code completion from Delphi here, because the settings of the project are not known: ' + WhyNot +
                 '. Save the unit in a project, or let RAD Studio write the settings file once (wiki page lsp-proxy-merge).';
    Exit;
  end;
  FSentProject:= Config.ProjectFile;
  FSentDproj:= AgeOf(ChangeFileExt(Config.ProjectFile, PROJECT_EXT));
  if SameText(Config.Path, FSentPath) and SameDateTime(Config.Stamp, FSentStamp) then Exit;
  FSentPath := Config.Path;
  FSentStamp:= Config.Stamp;
  ANote:= PREFIX + 'project settings sent to DelphiLSP: ' + (if EndsText(PROJECT_EXT, Config.Path) then 'made from ' else '') + Config.Path + ' (for ' + AFile + ')' +
          (if Config.OlderThanProject then '; the file is OLDER than the .dproj, so recent project options may be missing' else '');
  Body:= TEncoding.UTF8.GetBytes('{"jsonrpc":"2.0","method":"workspace/didChangeConfiguration","params":{"settings":' + Config.Settings + '}}');
  Result:= TEncoding.ASCII.GetBytes('Content-Length: ' + IntToStr(Length(Body)) + #13#10#13#10) + Body;
end;

{ A string as JSON, quotes included. }
function Quoted(const AText: string): string;
begin
  var Json:= TJSONString.Create(AText);
  try
    Result:= Json.ToJSON;
  finally
    Json.Free;
  end;
end;

{ The findings of one document; '' = none. }
function FindingsBody(const AUri, AFindings: string): string;
begin
  Result:= Format(NOTIFY, ['textDocument/publishDiagnostics', '"uri":' + Quoted(AUri) + ',"diagnostics":[' + AFindings + ']']);
end;

procedure TProxySettingsFeed.Tell(const AUri: string);
begin
  if FTrouble <> FToldReason then
    FForClient:= FForClient + [Format(NOTIFY, ['window/showMessage', '"type":2,"message":' + Quoted(FTrouble)])];
  FToldReason:= FTrouble;
  if not FWarned.Contains(AUri) then FWarned.Add(AUri);
  FForClient:= FForClient + [FindingsBody(AUri, Format(FINDING, [Quoted(FTrouble)]))];
end;

procedure TProxySettingsFeed.TakeBack(const AUri: string);
begin
  if FWarned.Remove(AUri) >= 0 then FForClient:= FForClient + [FindingsBody(AUri, '')];
end;

procedure TProxySettingsFeed.TakeBackAll;
begin
  for var Uri in FWarned.ToArray do TakeBack(Uri);
end;

function TProxySettingsFeed.Observe(const AFrame: TBytes; ALen: Integer; out ANote: string): TBytes;
var
  Method  : string;
  Kind    : Integer;
  FileName: string;
  Uri     : string;
begin
  ANote := '';
  Result:= nil;
  FTrouble:= '';
  FForClient:= nil;
  if FClientOwns then Exit;
  Method:= StringValue(AFrame, ALen, 'method');
  if (Method = 'initialize') or (Method = 'workspace/didChangeConfiguration') then
  begin
    FClientOwns:= (ValueStart(AFrame, ALen, 'dccOptions') >= 0) or (ValueStart(AFrame, ALen, 'settingsFile') >= 0);
    if FClientOwns then
    begin
      ANote:= PREFIX + 'the client sends DelphiLSP the project settings itself; the proxy sends none.';
      TakeBackAll;
    end;
    Exit;
  end;
  Kind:= IndexStr(Method, ACTIVE_METHODS);
  if (Kind < 0) and (Method <> METHOD_CLOSE) then Exit;
  Uri:= StringValue(AFrame, ALen, 'uri');
  if Kind < 0 then
  begin
    TakeBack(Uri);
    Exit;
  end;
  FileName:= LocalPath(Uri);
  if FileName = '' then Exit;
  Result:= FrameForFile(FileName, Kind = M_OPEN, ANote);
  if FTrouble <> '' then Tell(Uri)
  else if Length(Result) > 0 then TakeBackAll;
  { said once, not on every keystroke }
  if ANote = FLastNote then ANote:= ''
  else if ANote <> '' then FLastNote:= ANote;
end;

end.
