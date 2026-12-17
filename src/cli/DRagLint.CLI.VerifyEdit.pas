unit DRagLint.CLI.VerifyEdit;

{ 1.70 LSPV-4: verify-edit -- compile errors of an edited unit and of the units that depend on it, from DelphiLSP.

  WHO DEPENDS ON THE UNIT. DelphiLSP checks one open document at a time and never says which other units an edit
  breaks, so drag-lint names them:
    1. every project unit whose uses clause names it, read from the sources, so no stale index can hide one;
    2. from the project's index, units that reach its symbols without using it (a method called through a field of
       another unit's class, a descendant of one of its classes);
    3. project units the index does not know in their present state: whether they belong to 2 is unknown.

  THE ONE RULE. 'ok' means: the unit and every dependant found was answered for, and the index was there to find them.
  Anything less is 'incomplete' or 'not-checked', with the reason and another exit code. }

interface

uses
    System.JSON
  , DRagLint.CLI.Common
  ;

const
  /// <summary>Dependants checked when --max-dependants is absent.</summary>
  VERIFY_EDIT_MAX_DEPENDANTS = 40;
  /// <summary>Longest wait without an answer, in milliseconds, when --timeout-ms is absent.</summary>
  VERIFY_EDIT_TIMEOUT_MS = 60000;

/// <summary>Runs `verify-edit`.</summary>
/// <param name="pArgs">Target = the unit; GhostBuffer, ProjectPath, DbPaths, TimeoutMs, LspDelphiExe, LspDelphiBits,
/// LspTraceFile, AsJson and Format as parsed. --delphi-lsp-config, --max-dependants and --stdin are read from ParamStr.</param>
/// <returns>0 ok, 1 errors, 2 not checked or wrong usage, 3 incomplete. With --stdin: 1 when any answer had errors, else the
/// highest code of all answers.</returns>
/// <remarks>Read-only: sources, settings and index are never written. DelphiLSP ends with the verb.</remarks>
function RunVerifyEditVerb(const pArgs: TArgs): Integer;

implementation

uses
    Winapi.Windows
  , System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.Math
  , System.StrUtils
  , System.Generics.Collections
  , System.RegularExpressions
  , DRagLint.Charts.Index
  , DRagLint.Core.FileTime
  , DRagLint.Index.Manifest
  , DRagLint.Lint.ProjectChecks.Parse
  , DRagLint.LSP.EditCheck
  , DRagLint.LSP.Proxy
  , DRagLint.LSP.Proxy.Settings
  ;

type
  TEditVerdict = (
    evOk,          { everything checked, no error }
    evErrors,      { at least one compile error }
    evNotChecked,  { the edited unit itself got no answer }
    evIncomplete); { no error found, but something was not checked }

const
  VERB            = 'verify-edit';
  START_MS        = 30000; { the least time DelphiLSP gets to start, whatever --timeout-ms says }
  EXIT_OK         = 0;
  EXIT_ERRORS     = 1;
  EXIT_UNCHECKED  = 2;
  EXIT_INCOMPLETE = 3;
  NAMES_SHOWN     = 10;
  VERDICT_JSON: array[TEditVerdict] of string = ('ok', 'errors', 'not-checked', 'incomplete');
  VERDICT_TEXT: array[TEditVerdict] of string = ('OK', 'ERRORS', 'NOT CHECKED', 'INCOMPLETE');
  SCOPE_TEXT = 'DelphiLSP''s error check of the units listed as checked, one project and one configuration; not a build: ' +
    'no linking, resources, warnings, forms or other projects';
  HOW_TO_GET_SETTINGS = '. A project in another folder is named with --project <x.dproj>. RAD Studio writes the file when its Code Insight option "Generate LSP Config" is on and the project is opened';

type
  TOptions = record
    ConfigPath   : string;
    ProjectPath  : string;
    DbPath       : string; { explicit --db, '' = the project's own }
    LspExe       : string;
    TraceFile    : string;
    TimeoutMs    : Integer;
    MaxDependants: Integer;
    Json         : Boolean;
  end;

  TUnchecked = record
    FileName: string;
    Reason  : string;
  end;

  { One request and everything that is said about it. }
  TReport = class
  public
    FileName  : string;
    Project   : string;
    Settings  : string;
    Verdict   : TEditVerdict;
    Reasons   : TList<string>;     { why the answer is not a full one }
    Notes     : TList<string>;
    Checked   : TList<TEditResult>;
    Unchecked : TList<TUnchecked>;
    Dependants: Integer;           { found, checked or not }
    Warm      : Boolean;
    StartMs   : Int64;
    UnitMs    : Int64;
    DependMs  : Int64;
    constructor Create(const pFile: string);
    destructor Destroy; override;
    function ErrorCount: Integer;
    procedure Skip(const pFiles: TArray<string>; const pReason: string);
    procedure NotChecked(const pReason: string);
  end;

  { The session and the settings it was started with: kept from one --stdin request to the next. }
  TVerifier = class
  strict private
    FOpts    : TOptions;
    FFeed    : TProxySettingsFeed;
    FSession : TEditCheckSession;
    FSettings: string;             { the settings FSession was started with }
    function FindConfig(const pFile: string; out pWhyNot: string): TProxyProjectConfig;
    function Ready(pConfig: TProxyProjectConfig; pReport: TReport): Boolean;
    procedure CheckDependants(pConfig: TProxyProjectConfig; pReport: TReport);
    function Prepare(const pSource: string; pReport: TReport): TProxyProjectConfig;
    procedure CheckAll(const pBuffer: string; pReport: TReport);
  public
    constructor Create(const pOpts: TOptions);
    destructor Destroy; override;
    { The caller frees the report. }
    function Verify(const pFile, pBuffer: string): TReport;
  end;

function VerdictExitCode(pVerdict: TEditVerdict): Integer;
begin
  case pVerdict of
    evOk    : Result:= EXIT_OK;
    evErrors: Result:= EXIT_ERRORS;
    evIncomplete: Result:= EXIT_INCOMPLETE;
  else
    Result:= EXIT_UNCHECKED;
  end;
end;

{ TReport }

constructor TReport.Create(const pFile: string);
begin
  inherited Create;
  FileName:= pFile;
  Verdict:= evNotChecked;
  Reasons:= TList<string>.Create;
  Notes:= TList<string>.Create;
  Checked:= TList<TEditResult>.Create;
  Unchecked:= TList<TUnchecked>.Create;
end;

destructor TReport.Destroy;
begin
  Unchecked.Free;
  Checked.Free;
  Notes.Free;
  Reasons.Free;
  inherited;
end;

function TReport.ErrorCount: Integer;
begin
  Result:= 0;
  for var R in Checked do Inc(Result, Length(R.Errors));
end;

procedure TReport.Skip(const pFiles: TArray<string>; const pReason: string);
begin
  for var F in pFiles do
  begin
    var U: TUnchecked;
    U.FileName:= F;
    U.Reason:= pReason;
    Unchecked.Add(U);
  end;
end;

procedure TReport.NotChecked(const pReason: string);
begin
  Verdict:= evNotChecked;
  Reasons.Add(pReason);
end;

{ ---- dependants -------------------------------------------------------------------------- }

function NormPath(const pPath: string): string;
begin
  Result:= LowerCase(pPath.Replace('/', '\'));
end;

{ The names a uses clause can give the unit: its own, and without a unit scope of the project's -NS option. }
function UsesNamesOf(const pUnit, pSettings: string): TArray<string>;
begin
  Result:= [pUnit];
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(pSettings);
  try
    var Options: string;
    if (Json = nil) or not Json.TryGetValue<string>('dccOptions', Options) then Exit;
    for var M in TRegEx.Matches(Options, '(?:^|\s)-NS([^\s"]*)') do
      for var Scope in M.Groups[1].Value.Split([';'], TStringSplitOptions.ExcludeEmpty) do
        if StartsText(Scope + '.', pUnit) then Result:= Result + [Copy(pUnit, Length(Scope) + 2, MaxInt)];
  finally
    Json.Free;
  end;
end;

{ The units of the project: those of the settings file, and those of the .dproj that a settings file written earlier misses. }
function ProjectUnits(pConfig: TProxyProjectConfig): TArray<string>;
begin
  Result:= pConfig.Units;
  for var Member in ReadDCCReferences(ChangeFileExt(pConfig.ProjectFile, '.dproj')) do
  begin
    var Path: string:= ExpandFileName(TPath.Combine(ExtractFilePath(pConfig.ProjectFile), Member));
    if not pConfig.Lists(Path) then Result:= Result + [Path];
  end;
end;

{ 1: the project units whose uses clauses name the unit. An unreadable one is a candidate: nobody knows. }
function DirectUsers(pConfig: TProxyProjectConfig; const pUnits: TArray<string>; const pFile: string): TArray<string>;
var
  Line: Integer;
begin
  Result:= nil;
  var Names: TArray<string>:= UsesNamesOf(TPath.GetFileNameWithoutExtension(pFile), pConfig.Settings);
  for var Path in pUnits do
  begin
    if SameText(Path, pFile) or not TFile.Exists(Path) then Continue;
    var Hit: Boolean:= False;
    try
      var Source: string:= TFile.ReadAllText(Path);  // dl:ok taint-path-traversal@b563 -- REVIEWED 2026-12-16 LSPV4: a local command line tool reads the files its own user or the project settings name; nothing is written and no privilege is crossed
      if ContainsText(Source, Names[High(Names)]) then
        for var Used in ParseUsesFromContent(Source, Line) do Hit:= Hit or MatchText(Used, Names);
    except
      on EInOutError do Hit:= True;
    end;
    if Hit then Result:= Result + [Path];
  end;
end;

{ One column of text, every row. }
function Column(pIndex: TChartsIndex; const pSql, pName: string): TArray<string>;
begin
  Result:= nil;
  var Rows: TObjectList<TIndexRow>:= pIndex.Query(pSql);
  try
    for var R in Rows do Result:= Result + [R.S(pName)];
  finally
    Rows.Free;
  end;
end;

{ 2: files with a reference to a symbol of the unit, or with a descendant (at any depth) of one of its classes. }
function IndexUsersSql(const pFile: string): string;
begin
  Result:= 'WITH RECURSIVE mine(id) AS (SELECT s.id FROM symbols s JOIN files t ON t.id = s.file_id ' +
    'WHERE LOWER(REPLACE(t.path, ''/'', ''\'')) = ''' + TChartsIndex.SqlText(NormPath(pFile)) + '''), ' +
    'heirs(id) AS (SELECT a.symbol_id FROM type_ancestors a JOIN mine m ON m.id = a.ancestor_symbol_id ' +
    'UNION SELECT a.symbol_id FROM type_ancestors a JOIN heirs h ON h.id = a.ancestor_symbol_id) ' +
    'SELECT f.path AS path FROM files f WHERE f.id IN (' +
    'SELECT r.file_id FROM refs r JOIN mine m ON m.id = r.symbol_id ' +
    'UNION SELECT r.file_id FROM call_edges c JOIN mine m ON m.id = c.target_symbol_id JOIN refs r ON r.id = c.ref_id ' +
    'UNION SELECT s.file_id FROM symbols s JOIN heirs h ON h.id = s.id) ORDER BY f.path';
end;

{ 3: project units that are not in the index, or changed since it read them. }
function UnitsTheIndexMissed(pIndex: TChartsIndex; const pUnits: TArray<string>): TArray<string>;
var
  OnDisk: Int64;
begin
  Result:= nil;
  var Known: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var Rows: TObjectList<TIndexRow>:= pIndex.Query('SELECT path, mtime_unix FROM files');
  try
    for var R in Rows do Known.AddOrSetValue(NormPath(R.S('path')), R.S('mtime_unix'));
    for var Path in pUnits do
    begin
      var Stamp: string:= '';
      if not TryGetFileMTimeUnix(Path, OnDisk) then Continue;
      if not Known.TryGetValue(NormPath(Path), Stamp) or (Stamp <> IntToStr(OnDisk)) then Result:= Result + [Path];
    end;
  finally
    Rows.Free;
    Known.Free;
  end;
end;

{ The index of the project: --db, else the project's own when it exists; '' = none. }
function IndexOf(const pOpts: TOptions; pConfig: TProxyProjectConfig): string;
var
  Claimants: TArray<string>;
begin
  if pOpts.DbPath <> '' then Exit(pOpts.DbPath);
  var Project: string:= ChangeFileExt(pConfig.ProjectFile, '.dproj');
  if ResolveOwnProjectDb(TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir), Project, Result, Claimants) = pdmAmbiguous then Result:= '';
  if not TFile.Exists(Result) then Result:= '';
end;

{ Every dependant of the report's unit, the surest first. What could not be looked for goes to Reasons. }
function FindDependants(const pOpts: TOptions; pConfig: TProxyProjectConfig; pReport: TReport): TArray<string>;
var
  Found: TArray<string>;

  procedure Add(const pFiles: TArray<string>);
  begin
    for var F in pFiles do
    begin
      var Path: string:= F.Replace('/', '\');
      if not SameText(Path, pReport.FileName) and not MatchText(Path, Found) then Found:= Found + [Path];
    end;
  end;

const
  INDIRECT = '; units that reach it only through other units were not looked for';
begin
  Found:= nil;
  var Units: TArray<string>:= ProjectUnits(pConfig);
  Add(DirectUsers(pConfig, Units, pReport.FileName));
  try
    var Db: string:= IndexOf(pOpts, pConfig);
    if Db = '' then
    begin
      pReport.Reasons.Add('no index of the project' + INDIRECT + ' (drag-lint index --project ' + ChangeFileExt(pConfig.ProjectFile, '.dproj') + ')');
      Exit(Found);
    end;
    var Index: TChartsIndex:= TChartsIndex.Create(Db);
    try
      var Mine: TArray<string>:= Column(Index, 'SELECT path FROM files WHERE LOWER(REPLACE(path, ''/'', ''\'')) = ''' +
        TChartsIndex.SqlText(NormPath(pReport.FileName)) + '''', 'path');
      if Mine = nil then pReport.Reasons.Add('the index ' + Db + ' does not hold the unit' + INDIRECT);
      for var F in Column(Index, IndexUsersSql(pReport.FileName), 'path') do
        if MatchText(ExtractFileExt(F), ['.pas', '.dpr', '.dpk']) then Add([F]);
      Add(UnitsTheIndexMissed(Index, Units));
    finally
      Index.Free;
    end;
  except
    on E: Exception do pReport.Reasons.Add('the index could not be read (' + E.Message + ')' + INDIRECT);
  end;
  Result:= Found;
end;

{ TVerifier }

constructor TVerifier.Create(const pOpts: TOptions);
begin
  inherited Create;
  FOpts:= pOpts;
  FFeed:= TProxySettingsFeed.Create;
end;

destructor TVerifier.Destroy;
begin
  FSession.Free;
  FFeed.Free;
  inherited;
end;

function TVerifier.FindConfig(const pFile: string; out pWhyNot: string): TProxyProjectConfig;
begin
  if FOpts.ConfigPath <> '' then Result:= FFeed.ConfigAt(ExpandFileName(FOpts.ConfigPath), pWhyNot)
  else if FOpts.ProjectPath <> '' then Result:= FFeed.ConfigAt(ChangeFileExt(ExpandFileName(FOpts.ProjectPath), '.delphilsp.json'), pWhyNot)
  else Result:= FFeed.ConfigFor(pFile, pWhyNot);
end;

{ True with a session that has pConfig's settings: the one that is open, or a new one. }
function TVerifier.Ready(pConfig: TProxyProjectConfig; pReport: TReport): Boolean;
begin
  pReport.Warm:= (FSession <> nil) and FSession.Usable and (FSettings = pConfig.Settings);
  if pReport.Warm then Exit(True);
  FreeAndNil(FSession);
  FSession:= TEditCheckSession.Create(FOpts.LspExe, FOpts.TraceFile);
  FSettings:= pConfig.Settings;
  var T0: UInt64:= GetTickCount64;
  var Problem: string:= FSession.Start(FSettings, ExtractFilePath(pConfig.ProjectFile), Max(START_MS, FOpts.TimeoutMs));
  pReport.StartMs:= Int64(GetTickCount64 - T0);
  Result:= Problem = '';
  if not Result then pReport.NotChecked(Problem);
end;

procedure TVerifier.CheckDependants(pConfig: TProxyProjectConfig; pReport: TReport);
begin
  var Found: TArray<string>:= FindDependants(FOpts, pConfig, pReport);
  pReport.Dependants:= Length(Found);
  if pReport.ErrorCount > 0 then
  begin
    { errors of the unit would come back as errors of its users }
    pReport.Skip(Found, 'the edited unit has errors: correct them first');
    Exit;
  end;
  if Length(Found) > FOpts.MaxDependants then
  begin
    pReport.Skip(Copy(Found, FOpts.MaxDependants, MaxInt), 'beyond --max-dependants ' + IntToStr(FOpts.MaxDependants));
    SetLength(Found, FOpts.MaxDependants);
  end;
  var Texts: TArray<TEditText>:= nil;
  for var Path in Found do
  begin
    var T: TEditText;
    T.FileName:= Path;
    try
      T.Text:= TFile.ReadAllText(Path);
      Texts:= Texts + [T];
    except
      on E: Exception do pReport.Skip([Path], 'it cannot be read: ' + E.Message);
    end;
  end;
  var T0: UInt64:= GetTickCount64;
  for var R in FSession.Check(Texts, FOpts.TimeoutMs) do
    if R.Checked then pReport.Checked.Add(R)
    else pReport.Skip([R.FileName], FSession.NoAnswer(FOpts.TimeoutMs));
  pReport.DependMs:= Int64(GetTickCount64 - T0);
end;

{ The settings to check with, once everything a check needs is there and DelphiLSP runs; nil with the reason in the report. }
function TVerifier.Prepare(const pSource: string; pReport: TReport): TProxyProjectConfig;
begin
  Result:= nil;
  if not MatchText(ExtractFileExt(pReport.FileName), ['.pas', '.dpr', '.dpk']) then
  begin
    pReport.NotChecked('not a Delphi source (.pas, .dpr, .dpk)');
    Exit;
  end;
  if not TFile.Exists(pSource) then
  begin
    pReport.NotChecked('file not found: ' + pSource);
    Exit;
  end;
  var WhyNot: string;
  var Config: TProxyProjectConfig:= FindConfig(pReport.FileName, WhyNot);
  if Config = nil then
  begin
    pReport.NotChecked('no project settings for DelphiLSP: ' + WhyNot + HOW_TO_GET_SETTINGS);
    Exit;
  end;
  pReport.Project:= Config.ProjectFile;
  pReport.Settings:= Config.Path;
  if Config.OlderThanProject then pReport.Notes.Add('the settings file is older than the .dproj: recent project options may be missing');
  if not Config.Lists(pReport.FileName) then pReport.Notes.Add('the settings file does not list the unit; it was checked with the options of ' + Config.ProjectFile);
  if not TFile.Exists(FOpts.LspExe) then
  begin
    pReport.NotChecked('DelphiLSP.exe not found: ' + FOpts.LspExe);
    Exit;
  end;
  if Ready(Config, pReport) then Result:= Config;
end;

procedure TVerifier.CheckAll(const pBuffer: string; pReport: TReport);
begin
  var Source: string:= if pBuffer = '' then pReport.FileName else ExpandFileName(pBuffer);
  var Config: TProxyProjectConfig:= Prepare(Source, pReport);
  if Config = nil then Exit;
  var Edited: TEditText;
  Edited.FileName:= pReport.FileName;
  Edited.Text:= TFile.ReadAllText(Source);  // dl:ok taint-path-traversal@7fdb -- REVIEWED 2026-12-16 LSPV4: a local command line tool reads the files its own user or the project settings name; nothing is written and no privilege is crossed
  var T0: UInt64:= GetTickCount64;
  var Answer: TEditResult:= FSession.Check([Edited], FOpts.TimeoutMs)[0];
  pReport.UnitMs:= Int64(GetTickCount64 - T0);
  if not Answer.Checked then
  begin
    pReport.NotChecked(FSession.NoAnswer(FOpts.TimeoutMs));
    Exit;
  end;
  pReport.Checked.Add(Answer);
  CheckDependants(Config, pReport);
  FSession.CloseAll;
  if pReport.ErrorCount > 0 then pReport.Verdict:= evErrors
  else if (pReport.Unchecked.Count > 0) or (pReport.Reasons.Count > 0) then pReport.Verdict:= evIncomplete
  else pReport.Verdict:= evOk;
end;

function TVerifier.Verify(const pFile, pBuffer: string): TReport;
begin
  Result:= TReport.Create(ExpandFileName(pFile));
  try
    CheckAll(pBuffer, Result);
  except
    on E: Exception do
    begin
      { whatever was open is in an unknown state: the next request starts a new session }
      FreeAndNil(FSession);
      Result.NotChecked(E.ClassName + ': ' + E.Message);
    end;
  end;
end;

{ ---- output ------------------------------------------------------------------------------ }

function ReportJson(pReport: TReport): string;

  function Strings(pList: TList<string>): TJSONArray;
  begin
    Result:= TJSONArray.Create;
    for var S in pList do Result.Add(S);
  end;

begin
  var Doc: TJSONObject:= TJSONObject.Create;
  try
    Doc.AddPair('verb', VERB);
    Doc.AddPair('file', pReport.FileName);
    Doc.AddPair('verdict', VERDICT_JSON[pReport.Verdict]);
    Doc.AddPair('exitCode', TJSONNumber.Create(VerdictExitCode(pReport.Verdict)));
    Doc.AddPair('reasons', Strings(pReport.Reasons));
    var Errors: TJSONArray:= TJSONArray.Create;
    var Checked: TJSONArray:= TJSONArray.Create;
    Doc.AddPair('errors', Errors);
    Doc.AddPair('checked', Checked);
    for var R in pReport.Checked do
    begin
      Checked.Add(R.FileName);
      for var E in R.Errors do
      begin
        var Row: TJSONObject:= TJSONObject.Create;
        Row.AddPair('file', R.FileName);
        Row.AddPair('line', TJSONNumber.Create(E.Line));
        Row.AddPair('col', TJSONNumber.Create(E.Col));
        Row.AddPair('code', E.Code);
        Row.AddPair('message', E.Message);
        Errors.AddElement(Row);
      end;
    end;
    var Unchecked: TJSONArray:= TJSONArray.Create;
    Doc.AddPair('notChecked', Unchecked);
    for var U in pReport.Unchecked do
      Unchecked.AddElement(TJSONObject.Create(TJSONPair.Create('file', U.FileName)).AddPair('reason', U.Reason));
    Doc.AddPair('dependants', TJSONNumber.Create(pReport.Dependants));
    Doc.AddPair('project', pReport.Project);
    Doc.AddPair('settings', pReport.Settings);
    Doc.AddPair('notes', Strings(pReport.Notes));
    Doc.AddPair('scope', SCOPE_TEXT);
    Doc.AddPair('warm', TJSONBool.Create(pReport.Warm));
    Doc.AddPair('startMs', TJSONNumber.Create(pReport.StartMs));
    Doc.AddPair('unitMs', TJSONNumber.Create(pReport.UnitMs));
    Doc.AddPair('dependantsMs', TJSONNumber.Create(pReport.DependMs));
    Result:= Doc.ToJSON;
  finally
    Doc.Free;
  end;
end;

{ The unchecked units, one line per reason. }
procedure PrintUnchecked(pReport: TReport);
begin
  var ByReason: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var Order: TList<string>:= TList<string>.Create;
  try
    for var U in pReport.Unchecked do
    begin
      var N: Integer:= 0;
      if not ByReason.TryGetValue(U.Reason, N) then Order.Add(U.Reason);
      ByReason.AddOrSetValue(U.Reason, N + 1);
    end;
    for var Reason in Order do
    begin
      var Names: TArray<string>:= nil;
      var Shown: Integer:= 0;
      for var U in pReport.Unchecked do
      begin
        if U.Reason <> Reason then Continue;
        Inc(Shown);
        if Shown <= NAMES_SHOWN then Names:= Names + [ExtractFileName(U.FileName)];
      end;
      var More: string:= '';
      if Shown > NAMES_SHOWN then More:= Format(' and %d more (--json lists all)', [Shown - NAMES_SHOWN]);
      Writeln(Format('not checked: %d dependant(s), %s: %s', [ByReason[Reason], Reason, string.Join(', ', Names) + More]));
    end;
  finally
    Order.Free;
    ByReason.Free;
  end;
end;

procedure PrintReport(pReport: TReport);
begin
  for var R in pReport.Checked do
    for var E in R.Errors do Writeln(Format('%s(%d): Error %s: %s', [R.FileName, E.Line, E.Code, E.Message]));
  PrintUnchecked(pReport);
  for var N in pReport.Notes do Writeln('note: ', N);
  var Tail: string:= string.Join('; ', pReport.Reasons.ToArray);
  if pReport.Verdict = evNotChecked then
  begin
    Writeln(Format('%s: %s -- %s: %s', [VERB, VERDICT_TEXT[evNotChecked], ExtractFileName(pReport.FileName), Tail]));
    Exit;
  end;
  if Tail <> '' then Writeln('not checked: ', Tail);
  Writeln(Format('%s: %s -- %d error(s); checked %s and %d of %d dependant(s) found; DelphiLSP start %d ms, unit %d ms, dependants %d ms',
    [VERB, VERDICT_TEXT[pReport.Verdict], pReport.ErrorCount, ExtractFileName(pReport.FileName), pReport.Checked.Count - 1,
     pReport.Dependants, pReport.StartMs, pReport.UnitMs, pReport.DependMs]));
  Writeln('scope: ', SCOPE_TEXT);
end;

{ ---- CLI entry --------------------------------------------------------------------------- }

function OptionValue(const pFlag, pDefault: string): string;
begin
  Result:= pDefault;
  for var I: Integer:= 1 to ParamCount - 1 do
    if ParamStr(I) = pFlag then Exit(ParamStr(I + 1));
end;

{ One request and its answer; the exit code. }
function Answer(pVerifier: TVerifier; const pFile, pBuffer: string; const pOpts: TOptions): Integer;
begin
  var Report: TReport:= pVerifier.Verify(pFile, pBuffer);
  try
    if pOpts.Json then Writeln(ReportJson(Report)) else PrintReport(Report);
    Flush(Output);
    Result:= VerdictExitCode(Report.Verdict);
  finally
    Report.Free;
  end;
end;

{ --stdin: one request per line, `<unit>` or `<unit><TAB><buffer file>`; one JSON line per answer. }
function AnswerLines(pVerifier: TVerifier; const pOpts: TOptions): Integer;
begin
  Result:= EXIT_OK;
  while not Eof(Input) do
  begin
    var Line: string;
    Readln(Line);
    if Trim(Line) = '' then Continue;
    var Parts: TArray<string>:= Line.Split([#9]);
    var Code: Integer:= Answer(pVerifier, Trim(Parts[0]), (if Length(Parts) > 1 then Trim(Parts[1]) else ''), pOpts);
    Result:= if (Result = EXIT_ERRORS) or (Code = EXIT_ERRORS) then EXIT_ERRORS else Max(Result, Code);
  end;
end;

function RunVerifyEditVerb(const pArgs: TArgs): Integer;
begin
  var FromStdIn: Boolean:= FindCmdLineSwitch('-stdin', ['-'], True);
  var Opts: TOptions:= Default(TOptions);
  var Limit: string:= OptionValue('--max-dependants', IntToStr(VERIFY_EDIT_MAX_DEPENDANTS));
  if FromStdIn = (pArgs.Target <> '') then
  begin
    Writeln(ErrOutput, 'ERROR: ', VERB, ': name one unit, or give --stdin and one unit per line');
    Exit(EXIT_UNCHECKED);
  end;
  if not TryStrToInt(Limit, Opts.MaxDependants) or (Opts.MaxDependants < 0) then
  begin
    Writeln(ErrOutput, 'ERROR: ', VERB, ': --max-dependants must be a whole number, 0 or more; got: ', Limit);
    Exit(EXIT_UNCHECKED);
  end;
  if not ExplicitDbsExist(pArgs, VERB) then Exit(EXIT_UNCHECKED);
  Opts.ConfigPath:= OptionValue('--delphi-lsp-config', '');
  Opts.ProjectPath:= pArgs.ProjectPath;
  if Length(pArgs.DbPaths) > 0 then Opts.DbPath:= pArgs.DbPaths[0];
  Opts.LspExe:= ResolveDelphiLspPath(pArgs.LspDelphiExe, if pArgs.LspDelphiBits = LSP_BITS_32 then LSP_BITS_32 else LSP_BITS_64);
  Opts.TraceFile:= pArgs.LspTraceFile;
  Opts.TimeoutMs:= if pArgs.TimeoutMs > 0 then pArgs.TimeoutMs else VERIFY_EDIT_TIMEOUT_MS;
  Opts.Json:= FromStdIn or pArgs.AsJson or SameText(pArgs.Format, 'json');
  var Verifier: TVerifier:= TVerifier.Create(Opts);
  try
    Result:= if FromStdIn then AnswerLines(Verifier, Opts) else Answer(Verifier, pArgs.Target, pArgs.GhostBuffer, Opts);
  finally
    Verifier.Free;
  end;
end;

end.
