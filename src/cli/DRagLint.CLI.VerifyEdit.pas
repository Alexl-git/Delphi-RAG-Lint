unit DRagLint.CLI.VerifyEdit;

{ 1.70 LSPV-4: verify-edit -- compile errors of an edited unit and of the units that depend on it, from DelphiLSP.

  WHO DEPENDS ON THE UNIT. DelphiLSP checks one open document at a time and never says which other units an edit
  breaks, so drag-lint names them:
    1. every project unit whose uses clause names it, read from the sources, so no stale index can hide one;
    2. from the project's index, units that reach its symbols without using it (a method called through a field of
       another unit's class, a descendant of one of its classes);
    3. project units the index does not know in their present state: whether they belong to 2 is unknown.

  THE ONE RULE. 'ok' means: the unit and every dependant found was answered for, and the index was there to find them.
  Anything less is 'incomplete' or 'not-checked', with the reason and another exit code. An 'ok' never stands alone:
  it names what was checked, and the unresolved name matches in other units, which nobody checked.

  BEFORE A WRITE (LSPV-2, CheckBeforeWrite). rename and lint --fix hand over the texts they are about to write. The same
  session checks them in memory, with the dependants of every unit whose interface part changes. Only when there are
  errors are the texts on disk checked too: an error that is there already does not stop the write. }

interface

uses
    DRagLint.CLI.Common
  , DRagLint.Refactor.CompileGate
  ;

const
  /// <summary>Dependants checked when --max-dependants is absent.</summary>
  VERIFY_EDIT_MAX_DEPENDANTS = 40;
  /// <summary>Longest wait without an answer, in milliseconds, when --timeout-ms is absent.</summary>
  VERIFY_EDIT_TIMEOUT_MS = 60000;

type
  /// <summary>An edit that a verb is about to write.</summary>
  TPlannedWrite = record
    /// <summary>The .dproj the verb works for; '' = the project whose settings list the first unit.</summary>
    Project: string;
    /// <summary>The index; '' = the project's own.</summary>
    DbPath: string;
    /// <summary>The files with the bytes to write.</summary>
    Files: TArray<TGateFile>;
    /// <summary>The names the edit changes, for the count of unresolved matches; nil = every name the units declare.</summary>
    Names: TArray<string>;
    /// <summary>Other projects that compile the files; they are not checked and are named as such.</summary>
    AlsoProjects: TArray<string>;
  end;

  /// <summary>What CheckBeforeWrite decided.</summary>
  TWriteCheck = record
    /// <summary>0 = write; 1 = the edit brings compile errors; 2 = not verified and --verify-strict was given.</summary>
    ExitCode: Integer;
    /// <summary>The refusal in one line, '' when ExitCode is 0.</summary>
    Refusal: string;
  end;

/// <summary>Checks an edit with DelphiLSP before a verb writes it.</summary>
/// <param name="pArgs">VerifyStrict, TimeoutMs and the DelphiLSP options; --delphi-lsp-config and --max-dependants are read
/// from ParamStr.</param>
/// <param name="pWrite">The edit.</param>
/// <returns>Whether to write. An edit that could not be verified is written unless VerifyStrict is set.</returns>
/// <remarks>
/// Writes no file. The new errors, as `file(line): Error code: message` with the lines of the edited text, and one
/// `verify-edits:` line go to standard error. Costs a start of DelphiLSP per call.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: Default, DRagLint.CLI.VerifyEdit.PrintWriteReport, DRagLint.CLI.VerifyEdit.ReadOptions, DRagLint.CLI.VerifyEdit.TReport.ErrorCount, DRagLint.CLI.VerifyEdit.TVerifier.Create, DRagLint.CLI.VerifyEdit.TVerifier.VerifyWrite, GetTickCount64, Int64, System.SysUtils.Format/2</para>
/// <para>Returns: Default(TWriteCheck)</para>
/// <seealso cref="DRagLint.CLI.VerifyEdit.PrintWriteReport"/>
/// <seealso cref="DRagLint.CLI.VerifyEdit.ReadOptions"/>
/// <seealso cref="DRagLint.CLI.VerifyEdit.TReport.ErrorCount"/>
/// <seealso cref="DRagLint.CLI.VerifyEdit.TVerifier.Create"/>
/// <seealso cref="DRagLint.CLI.VerifyEdit.TVerifier.VerifyWrite"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CheckBeforeWrite(const pArgs: TArgs; const pWrite: TPlannedWrite): TWriteCheck;

/// <summary>Refuses a --timeout-ms that is no whole number from 1; it used to mean the default time.</summary>
/// <param name="pVerb">The verb, for the message.</param>
/// <returns>True when the value was refused; the ERROR line is written then. The caller ends with exit code 2.</returns>
/// <remarks>Reads ParamStr: the parsed TimeoutMs cannot tell a typed 0 from no flag.</remarks>
function VerifyWaitRefused(const pVerb: string): Boolean;

/// <summary>Runs `verify-edit`.</summary>
/// <param name="pArgs">Target = the unit; GhostBuffer, ProjectPath, DbPaths, TimeoutMs, LspDelphiExe, LspDelphiBits,
/// LspTraceFile, AsJson and Format as parsed. --delphi-lsp-config, --max-dependants and --stdin are read from ParamStr.</param>
/// <returns>0 ok, 1 errors, 2 not checked or wrong usage, 3 incomplete. With --stdin: 1 when any answer had errors, else the
/// highest code of all answers.</returns>
/// <remarks>
/// Read-only: sources, settings and index are never written. DelphiLSP ends with the verb.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.ExplicitDbsExist, DRagLint.CLI.VerifyEdit.Answer, DRagLint.CLI.VerifyEdit.AnswerLines, DRagLint.CLI.VerifyEdit.ReadOptions, DRagLint.CLI.VerifyEdit.TVerifier.Create, System.SysUtils.SameText/2, Writeln</para>
/// <para>Returns: EXIT_UNCHECKED; if FromStdIn then AnswerLines(Verifier, Opts)</para>
/// <seealso cref="DRagLint.CLI.Common.ExplicitDbsExist"/>
/// <seealso cref="DRagLint.CLI.VerifyEdit.Answer"/>
/// <seealso cref="DRagLint.CLI.VerifyEdit.AnswerLines"/>
/// <seealso cref="DRagLint.CLI.VerifyEdit.ReadOptions"/>
/// <seealso cref="DRagLint.CLI.VerifyEdit.TVerifier.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunVerifyEditVerb(const pArgs: TArgs): Integer;

implementation

uses
  System.JSON,
  DRagLint.Core.CmdArgs, DRagLint.Core.Encoding, { TSourceFile }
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
  , DRagLint.LSP.Proxy  // dl:unit DRagLint.LSP.Proxy accepted -- LSP_BITS_32 / LSP_BITS_64 name the DelphiLSP the proxy starts; verify-edit must start the same one
  , DRagLint.LSP.Proxy.Settings
  , DRagLint.Refactor.TextEdit
  ;

type
  TEditVerdict = (
    evOk,          { everything checked, no error }
    evErrors,      { at least one compile error }
    evNotChecked,  { the edited unit itself got no answer }
    evIncomplete); { no error found, but something was not checked }

const
  VERB            = 'verify-edit';
  WRITE_CHECK     = 'verify-edits';
  ERRORS_SHOWN    = 20;
  UNKNOWN_MATCHES = -1;
  START_MS        = 30000; { the least time DelphiLSP gets to start, whatever --timeout-ms says }
  EXIT_OK         = 0;
  EXIT_ERRORS     = 1;
  EXIT_UNCHECKED  = 2;
  EXIT_INCOMPLETE = 3;
  NAMES_SHOWN     = 10;
  VERDICT_JSON: array[TEditVerdict] of string = ('ok', 'errors', 'not-checked', 'incomplete');
  VERDICT_TEXT: array[TEditVerdict] of string = ('OK for what was checked', 'ERRORS', 'NOT CHECKED', 'INCOMPLETE');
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
    Writing   : Boolean;           { CheckBeforeWrite: Edited are the units, FileName the first of them }
    Edited    : TArray<string>;
    SameShape : Boolean;           { Writing: no interface part changes, so no other unit can notice }
    Unresolved: Integer;           { uses of the units' names the index could not resolve, in units not looked at; UNKNOWN_MATCHES }
    UnresolvedIn: TArray<string>;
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
    procedure CheckDependants(pConfig: TProxyProjectConfig; pReport: TReport; const pOf, pNames: TArray<string>);
    function CheckEdited(const pTexts: TArray<TEditText>; pReport: TReport): Boolean;
    function DropOldErrors(pConfig: TProxyProjectConfig; pReport: TReport): Boolean;
    procedure CheckWrite(const pWrite: TPlannedWrite; pReport: TReport);
    function Prepare(const pSource: string; pReport: TReport): TProxyProjectConfig;
    procedure CheckAll(const pBuffer: string; pReport: TReport);
  public
    constructor Create(const pOpts: TOptions);
    destructor Destroy; override;
    { The caller frees the report. }
    function Verify(const pFile, pBuffer: string): TReport;
    { The caller frees the report. }
    function VerifyWrite(const pWrite: TPlannedWrite): TReport;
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
  Edited:= [pFile];
  Unresolved:= UNKNOWN_MATCHES;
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

{ 1: the project units whose uses clauses name one of the units pOf. An unreadable one is a candidate: nobody knows. }
function DirectUsers(pConfig: TProxyProjectConfig; const pUnits, pOf: TArray<string>): TArray<string>;
var
  Line: Integer;
begin
  Result:= nil;
  var Names: TArray<string>:= nil;
  for var F in pOf do Names:= Names + UsesNamesOf(TPath.GetFileNameWithoutExtension(F), pConfig.Settings);
  for var Path in pUnits do
  begin
    if not TFile.Exists(Path) then Continue;
    var Hit: Boolean:= False;
    try
      var Source: string:= TSourceFile.ReadAllText(Path);
      var Named: Boolean:= False;
      for var N in Names do Named:= Named or ContainsText(Source, N);
      if Named then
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

{ A condition on files t: it is one of pFiles. }
function FileIs(const pFiles: TArray<string>): string;
begin
  Result:= '';
  for var F in pFiles do Result:= Result + (if Result = '' then '' else ', ') + '''' + TChartsIndex.SqlText(NormPath(F)) + '''';
  Result:= 'LOWER(REPLACE(t.path, ''/'', ''\'')) IN (' + Result + ')';
end;

{ 2: files with a reference to a symbol of the units, or with a descendant (at any depth) of one of their classes. }
function IndexUsersSql(const pOf: TArray<string>): string;
begin
  Result:= 'WITH RECURSIVE mine(id) AS (SELECT s.id FROM symbols s JOIN files t ON t.id = s.file_id ' +
    'WHERE ' + FileIs(pOf) + '), ' +
    'heirs(id) AS (SELECT a.symbol_id FROM type_ancestors a JOIN mine m ON m.id = a.ancestor_symbol_id ' +
    'UNION SELECT a.symbol_id FROM type_ancestors a JOIN heirs h ON h.id = a.ancestor_symbol_id) ' +
    'SELECT f.path AS path FROM files f WHERE f.id IN (' +
    'SELECT r.file_id FROM refs r JOIN mine m ON m.id = r.symbol_id ' +
    'UNION SELECT r.file_id FROM call_edges c JOIN mine m ON m.id = c.target_symbol_id JOIN refs r ON r.id = c.ref_id ' +
    'UNION SELECT s.file_id FROM symbols s JOIN heirs h ON h.id = s.id) ORDER BY f.path';
end;

{ Uses, per file, of a name that other units can see in the units pOf (or of pNames), where the index has no symbol for that
  place in any of its rows: such a use may mean the edited unit, and nothing tells. }
function UnresolvedSql(const pOf, pNames: TArray<string>): string;
begin
  var Wanted: string:= '';
  for var N in pNames do Wanted:= Wanted + (if Wanted = '' then '' else ', ') + '''' + TChartsIndex.SqlText(N) + '''';
  if Wanted = '' then
    Wanted:= 'SELECT s.name FROM symbols s JOIN files t ON t.id = s.file_id WHERE ' + FileIs(pOf) +
      ' AND COALESCE(s.section, '''') <> ''implementation'' AND s.kind NOT IN (''unit'', ''program'', ''param'', ''local_var'', ' +
      '''initialization'', ''finalization'')';
  Result:= 'SELECT f.path AS path, COUNT(DISTINCT r.start_line || '':'' || r.start_col) AS n FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.name_text COLLATE NOCASE IN (' + Wanted + ') AND r.symbol_id IS NULL AND NOT EXISTS (SELECT 1 FROM refs k ' +
    'LEFT JOIN call_edges c ON c.ref_id = k.id WHERE k.file_id = r.file_id AND k.start_line = r.start_line ' +
    'AND k.start_col = r.start_col AND (k.symbol_id IS NOT NULL OR c.ref_id IS NOT NULL)) GROUP BY f.path ORDER BY f.path';
end;

{ Fills Unresolved and UnresolvedIn; the units in pSeen are checked or named as unchecked already. }
procedure CountUnresolved(pIndex: TChartsIndex; pReport: TReport; const pOf, pNames, pSeen: TArray<string>);
begin
  pReport.Unresolved:= 0;
  var Rows: TObjectList<TIndexRow>:= pIndex.Query(UnresolvedSql(pOf, pNames));
  try
    for var R in Rows do
    begin
      var Path: string:= R.S('path').Replace('/', '\');
      if MatchText(Path, pSeen) or MatchText(Path, pReport.Edited) then Continue;
      Inc(pReport.Unresolved, StrToIntDef(R.S('n'), 0));
      pReport.UnresolvedIn:= pReport.UnresolvedIn + [Path];
    end;
  finally
    Rows.Free;
  end;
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

{ Every dependant of the units pOf, the surest first. What could not be looked for goes to Reasons; pNames as in
  UnresolvedSql. }
function FindDependants(const pOpts: TOptions; pConfig: TProxyProjectConfig; pReport: TReport; const pOf, pNames: TArray<string>): TArray<string>;
var
  Found: TArray<string>;

  procedure Add(const pFiles: TArray<string>);
  begin
    for var F in pFiles do
    begin
      var Path: string:= F.Replace('/', '\');
      if not MatchText(Path, pReport.Edited) and not MatchText(Path, Found) then Found:= Found + [Path];
    end;
  end;

const
  INDIRECT = '; units that reach it only through other units were not looked for';
begin
  Found:= nil;
  var Units: TArray<string>:= ProjectUnits(pConfig);
  Add(DirectUsers(pConfig, Units, pOf));
  try
    var Db: string:= IndexOf(pOpts, pConfig);
    if Db = '' then
    begin
      pReport.Reasons.Add('no index of the project' + INDIRECT + ' (drag-lint index --project "' + pConfig.ProjectFile + '")');
      Exit(Found);
    end;
    var Index: TChartsIndex:= TChartsIndex.Create(Db);
    try
      for var F in pOf do
        if Column(Index, 'SELECT t.path AS path FROM files t WHERE ' + FileIs([F]), 'path') = nil then
          pReport.Reasons.Add('the index ' + Db + ' does not hold ' + ExtractFileName(F) + INDIRECT);
      for var F in Column(Index, IndexUsersSql(pOf), 'path') do
        if MatchText(ExtractFileExt(F), ['.pas', '.dpr', '.dpk']) then Add([F]);
      Add(UnitsTheIndexMissed(Index, Units));
      CountUnresolved(Index, pReport, pOf, pNames, Found);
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
  Inc(pReport.StartMs, Int64(GetTickCount64 - T0));
  Result:= Problem = '';
  if not Result then pReport.NotChecked(Problem);
end;

{ Checks the dependants of the units pOf. }
procedure TVerifier.CheckDependants(pConfig: TProxyProjectConfig; pReport: TReport; const pOf, pNames: TArray<string>);
begin
  var Found: TArray<string>:= FindDependants(FOpts, pConfig, pReport, pOf, pNames);
  pReport.Dependants:= Length(Found);
  if not pReport.Writing and (pReport.ErrorCount > 0) then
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
      T.Text:= TSourceFile.ReadAllText(Path);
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
  Edited.Text:= TSourceFile.ReadAllText(Source);
  var T0: UInt64:= GetTickCount64;
  var Answer: TEditResult:= FSession.Check([Edited], FOpts.TimeoutMs)[0];
  pReport.UnitMs:= Int64(GetTickCount64 - T0);
  if not Answer.Checked then
  begin
    pReport.NotChecked(FSession.NoAnswer(FOpts.TimeoutMs));
    Exit;
  end;
  pReport.Checked.Add(Answer);
  CheckDependants(Config, pReport, pReport.Edited, nil);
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

{ ---- before a write ---------------------------------------------------------------------- }

{ The source up to its implementation part. The LAST such word counts: one in a comment makes the part longer, never shorter. }
function InterfacePart(const pSource: string): string;
begin
  var M: TMatchCollection:= TRegEx.Matches(pSource, '\bimplementation\b', [roIgnoreCase]);
  Result:= if M.Count = 0 then pSource else Copy(pSource, 1, M[M.Count - 1].Index);
end;

{ The text of a file as the writers of drag-lint decode it. }
function DiskText(const pFile: string): TEditText;
begin
  Result.FileName:= pFile;
  TTextFileFormat.ReadFile(pFile, Result.Text);
end;

{ The errors of pAfter that pBefore does not have. An old error may stand on another line, or name a renamed symbol
  differently on the same line; each old error accounts for one. }
function NewErrors(const pAfter, pBefore: TArray<TEditError>): TArray<TEditError>;
begin
  var Old: TList<TEditError>:= TList<TEditError>.Create;
  try
    Old.AddRange(pBefore);
    Result:= pAfter;
    for var ByLine in [False, True] do
    begin
      var Left: TArray<TEditError>:= nil;
      for var E in Result do
      begin
        var Hit: Integer:= -1;
        for var I: Integer:= 0 to Old.Count - 1 do
          if (Hit < 0) and (Old[I].Code = E.Code) and (if ByLine then Old[I].Line = E.Line else Old[I].Message = E.Message) then Hit:= I;
        if Hit >= 0 then Old.Delete(Hit) else Left:= Left + [E];
      end;
      Result:= Left;
    end;
  finally
    Old.Free;
  end;
end;

{ True when DelphiLSP answered for every edited text, each checked against all the others. }
function TVerifier.CheckEdited(const pTexts: TArray<TEditText>; pReport: TReport): Boolean;
begin
  var T0: UInt64:= GetTickCount64;
  var Answers: TArray<TEditResult>:= FSession.Check(pTexts, FOpts.TimeoutMs);
  if (Length(pTexts) > 1) and FSession.Usable then Answers:= FSession.Recheck(pTexts, FOpts.TimeoutMs);
  pReport.UnitMs:= Int64(GetTickCount64 - T0);
  Result:= FSession.Usable;
  if Result then pReport.Checked.AddRange(Answers)
  else pReport.NotChecked(FSession.NoAnswer(FOpts.TimeoutMs));
end;

{ Leaves only the errors that the texts on disk do not have. False: DelphiLSP did not say what those have. }
function TVerifier.DropOldErrors(pConfig: TProxyProjectConfig; pReport: TReport): Boolean;
begin
  var Texts: TArray<TEditText>:= nil;
  for var R in pReport.Checked do
    if R.Errors <> nil then Texts:= Texts + [DiskText(R.FileName)];
  FSession.CloseAll;
  if not Ready(pConfig, pReport) then Exit(False);
  var Before: TArray<TEditResult>:= FSession.Check(Texts, FOpts.TimeoutMs);
  if not FSession.Usable then
  begin
    pReport.NotChecked('there are compile errors, and whether they are new is unknown: ' + FSession.NoAnswer(FOpts.TimeoutMs));
    Exit(False);
  end;
  var Total: Integer:= pReport.ErrorCount;
  for var I: Integer:= 0 to pReport.Checked.Count - 1 do
    for var B in Before do
      if SameText(B.FileName, pReport.Checked[I].FileName) then
      begin
        var R: TEditResult:= pReport.Checked[I];
        R.Errors:= NewErrors(R.Errors, B.Errors);
        pReport.Checked[I]:= R;
      end;
  if Total > pReport.ErrorCount then
    pReport.Notes.Add(Format('%d compile error(s) were there before the edit; they do not stop it, and they can hide a new one', [Total - pReport.ErrorCount]));
  Result:= True;
end;

procedure TVerifier.CheckWrite(const pWrite: TPlannedWrite; pReport: TReport);
begin
  var Texts: TArray<TEditText>:= nil;
  var Shown: TArray<string>:= nil; { edited units that show their users something new }
  for var F in pWrite.Files do
  begin
    var Edited: TEditText;
    Edited.FileName:= F.Path;
    TTextFileFormat.Decode(F.Bytes, Edited.Text, F.Path);
    if MatchText(ExtractFileExt(F.Path), ['.pas', '.dpr', '.dpk']) then
    begin
      Texts:= Texts + [Edited];
      if SameText(ExtractFileExt(F.Path), '.pas') and (InterfacePart(Edited.Text) <> InterfacePart(DiskText(F.Path).Text)) then
        Shown:= Shown + [F.Path];
    end
    else if SameText(ExtractFileExt(F.Path), '.dfm') then pReport.Notes.Add('DelphiLSP does not check form files: ' + F.Path)
    else pReport.Skip([F.Path], 'DelphiLSP reads it from disk and cannot see the edit');
  end;
  if Texts = nil then
  begin
    pReport.NotChecked('no Delphi source in the edit');
    Exit;
  end;
  pReport.Edited:= nil;
  for var T in Texts do pReport.Edited:= pReport.Edited + [T.FileName];
  pReport.FileName:= pReport.Edited[0];
  for var P in pWrite.AlsoProjects do pReport.Reasons.Add('the edit was not checked in ' + P + ', which compiles it too');
  var Config: TProxyProjectConfig:= Prepare(pReport.FileName, pReport);
  if (Config = nil) or not CheckEdited(Texts, pReport) then Exit;
  pReport.SameShape:= Shown = nil;
  if not pReport.SameShape then CheckDependants(Config, pReport, Shown, pWrite.Names);
  if (pReport.ErrorCount > 0) and not DropOldErrors(Config, pReport) then Exit;
  if pReport.ErrorCount > 0 then pReport.Verdict:= evErrors
  else if (pReport.Unchecked.Count > 0) or (pReport.Reasons.Count > 0) then pReport.Verdict:= evIncomplete
  else pReport.Verdict:= evOk;
end;

function TVerifier.VerifyWrite(const pWrite: TPlannedWrite): TReport;
begin
  Result:= TReport.Create('');
  Result.Writing:= True;
  try
    CheckWrite(pWrite, Result);
  except
    on E: Exception do
    begin
      FreeAndNil(FSession);
      Result.NotChecked(E.ClassName + ': ' + E.Message);
    end;
  end;
end;

{ ---- output ------------------------------------------------------------------------------ }

{ The first names of a list, and how many more there are. }
function SomeNames(const pFiles: TArray<string>; const pWhereAll: string): string;
begin
  var Names: TArray<string>:= nil;
  for var F in Copy(pFiles, 0, NAMES_SHOWN) do Names:= Names + [ExtractFileName(F)];
  Result:= string.Join(', ', Names);
  if Length(pFiles) > NAMES_SHOWN then Result:= Result + Format(' and %d more%s', [Length(pFiles) - NAMES_SHOWN, pWhereAll]);
end;

{ The units checked, for the verdict line. }
function CheckedText(pReport: TReport): string;
begin
  Result:= Format('%s and %d of %d dependant(s) found',
    [(if pReport.Writing then Format('%d edited unit(s)', [Length(pReport.Edited)]) else ExtractFileName(pReport.FileName)),
     Max(0, pReport.Checked.Count - Length(pReport.Edited)), pReport.Dependants]);
end;

{ The calls nobody checked, for the verdict line. }
function UnresolvedText(pReport: TReport): string;
begin
  if pReport.SameShape then Result:= 'other units were not checked: no interface part changes'
  else if pReport.Unresolved = UNKNOWN_MATCHES then Result:= 'not checked: unresolved name matches in other units, number unknown without an index'
  else if pReport.Unresolved = 0 then Result:= 'the index knows of no unresolved name match in other units'
  else Result:= Format('not checked: %d unresolved name match(es) in %d other unit(s): %s',
    [pReport.Unresolved, Length(pReport.UnresolvedIn), SomeNames(pReport.UnresolvedIn, if pReport.Writing then '' else ' (--json lists all)')]);
end;

function CoverageJson(pReport: TReport): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('text', CheckedText(pReport) + '; ' + UnresolvedText(pReport));
  Result.AddPair('editedUnit', pReport.FileName);
  Result.AddPair('dependantsFound', TJSONNumber.Create(pReport.Dependants));
  Result.AddPair('dependantsChecked', TJSONNumber.Create(Max(0, pReport.Checked.Count - 1)));
  if pReport.Unresolved = UNKNOWN_MATCHES then Result.AddPair('unresolvedMatches', TJSONNull.Create)
  else Result.AddPair('unresolvedMatches', TJSONNumber.Create(pReport.Unresolved));
  var Units: TJSONArray:= TJSONArray.Create;
  for var U in pReport.UnresolvedIn do Units.Add(U);
  Result.AddPair('unresolvedUnits', Units);
end;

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
    Doc.AddPair('coverage', CoverageJson(pReport));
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
procedure PrintUnchecked(pReport: TReport; var pOut: TextFile);
begin
  var Order: TList<string>:= TList<string>.Create;
  try
    for var U in pReport.Unchecked do
      if not Order.Contains(U.Reason) then Order.Add(U.Reason);
    for var Reason in Order do
    begin
      var Files: TArray<string>:= nil;
      for var U in pReport.Unchecked do
        if U.Reason = Reason then Files:= Files + [U.FileName];
      Writeln(pOut, Format('not checked: %d %s, %s: %s', [Length(Files), (if pReport.Writing then 'file(s)' else 'dependant(s)'), Reason,
        SomeNames(Files, if pReport.Writing then '' else ' (--json lists all)')]));
    end;
  finally
    Order.Free;
  end;
end;

procedure PrintReport(pReport: TReport);
begin
  for var R in pReport.Checked do
    for var E in R.Errors do Writeln(Format('%s(%d): Error %s: %s', [R.FileName, E.Line, E.Code, E.Message]));
  PrintUnchecked(pReport, Output);
  for var N in pReport.Notes do Writeln('note: ', N);
  var Tail: string:= string.Join('; ', pReport.Reasons.ToArray);
  if pReport.Verdict = evNotChecked then
  begin
    Writeln(Format('%s: %s -- %s: %s', [VERB, VERDICT_TEXT[evNotChecked], ExtractFileName(pReport.FileName), Tail]));
    Exit;
  end;
  if Tail <> '' then Writeln('not checked: ', Tail);
  Writeln(Format('%s: %s -- %d error(s); checked %s; %s; DelphiLSP start %d ms, unit %d ms, dependants %d ms',
    [VERB, VERDICT_TEXT[pReport.Verdict], pReport.ErrorCount, CheckedText(pReport), UnresolvedText(pReport),
     pReport.StartMs, pReport.UnitMs, pReport.DependMs]));
  Writeln('scope: ', SCOPE_TEXT);
end;

{ ---- CLI entry --------------------------------------------------------------------------- }

function OptionValue(const pFlag, pDefault: string): string;
begin
  Result:= pDefault;
  for var I: Integer:= 1 to ParamCount - 1 do
    if ParamStr(I) = pFlag then Exit(ParamStr(I + 1));
end;

function VerifyWaitRefused(const pVerb: string): Boolean;
begin
  var Wait: string:= OptionValue('--timeout-ms', '');
  Result:= (Wait <> '') and (StrToIntDef(Wait, 0) < 1);
  if Result then
    Writeln(ErrOutput, 'ERROR: ', pVerb, ': --timeout-ms must be a whole number of milliseconds, 1 or more, got: ', Wait);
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

{ The options of a check; False with the reason on standard error. }
function ReadOptions(const pArgs: TArgs; const pVerb, pProject, pDb: string; out pOpts: TOptions): Boolean;
begin
  pOpts:= Default(TOptions);
  var Limit: string:= OptionValue('--max-dependants', IntToStr(VERIFY_EDIT_MAX_DEPENDANTS));
  Result:= TryStrToInt(Limit, pOpts.MaxDependants) and (pOpts.MaxDependants >= 0);
  if not Result then Writeln(ErrOutput, 'ERROR: ', pVerb, ': --max-dependants must be a whole number, 0 or more; got: ', Limit);
  pOpts.ConfigPath:= OptionValue('--delphi-lsp-config', '');
  pOpts.ProjectPath:= pProject;
  pOpts.DbPath:= pDb;
  pOpts.LspExe:= ResolveDelphiLspPath(pArgs.LspDelphiExe, if pArgs.LspDelphiBits = LSP_BITS_32 then LSP_BITS_32 else LSP_BITS_64);
  pOpts.TraceFile:= pArgs.LspTraceFile;
  pOpts.TimeoutMs:= if pArgs.TimeoutMs > 0 then pArgs.TimeoutMs else VERIFY_EDIT_TIMEOUT_MS;
end;

{ The verify-edits: lines of a check before a write. }
procedure PrintWriteReport(pReport: TReport; pTotalMs: Int64; const pWhatNow: string);
begin
  var Shown: Integer:= 0;
  for var R in pReport.Checked do
    for var E in R.Errors do
    begin
      Inc(Shown);
      if (pReport.Verdict = evErrors) and (Shown <= ERRORS_SHOWN) then
        Writeln(ErrOutput, Format('%s(%d): Error %s: %s', [R.FileName, E.Line, E.Code, E.Message]));
    end;
  PrintUnchecked(pReport, ErrOutput);
  for var N in pReport.Notes do Writeln(ErrOutput, WRITE_CHECK, ': note: ', N);
  var Why: string:= string.Join('; ', pReport.Reasons.ToArray);
  if pReport.Verdict = evNotChecked then
  begin
    Writeln(ErrOutput, Format('%s: NOT VERIFIED -- %s%s', [WRITE_CHECK, Why, pWhatNow]));
    Exit;
  end;
  if Why <> '' then Writeln(ErrOutput, 'not checked: ', Why);
  Writeln(ErrOutput, Format('%s: %s -- %d new compile error(s); checked %s; %s; %d ms%s',
    [WRITE_CHECK, (if pReport.Verdict = evIncomplete then 'NOT FULLY VERIFIED' else VERDICT_TEXT[pReport.Verdict]), pReport.ErrorCount,
     CheckedText(pReport), UnresolvedText(pReport), pTotalMs, pWhatNow]));
end;

function CheckBeforeWrite(const pArgs: TArgs; const pWrite: TPlannedWrite): TWriteCheck;
var
  Opts: TOptions;
begin
  Result:= Default(TWriteCheck);
  if not ReadOptions(pArgs, WRITE_CHECK, pWrite.Project, pWrite.DbPath, Opts) then
  begin
    Result.ExitCode:= EXIT_UNCHECKED;
    Result.Refusal:= '--max-dependants is not a number';
    Exit;
  end;
  var T0: UInt64:= GetTickCount64;
  var Verifier: TVerifier:= TVerifier.Create(Opts);
  try
    var Report: TReport:= Verifier.VerifyWrite(pWrite);
    try
      var WhatNow: string:= '';
      if Report.Verdict = evErrors then
      begin
        Result.ExitCode:= EXIT_ERRORS;
        Result.Refusal:= Format('the edit brings %d new compile error(s), listed above with the lines of the edited text; nothing written', [Report.ErrorCount]);
      end
      else if Report.Verdict <> evOk then
        if pArgs.VerifyStrict then
        begin
          Result.ExitCode:= EXIT_UNCHECKED;
          Result.Refusal:= 'the edit could not be fully verified and --verify-strict was given; nothing written';
        end
        else WhatNow:= '; going on as without ' + '--' + WRITE_CHECK + ' (--verify-strict refuses instead)';
      PrintWriteReport(Report, Int64(GetTickCount64 - T0), WhatNow);
    finally
      Report.Free;
    end;
  finally
    Verifier.Free;
  end;
end;

function RunVerifyEditVerb(const pArgs: TArgs): Integer;
var
  Opts: TOptions;
begin
  var FromStdIn: Boolean:= pArgs.FromStdIn;
  if FromStdIn = (pArgs.Target <> '') then
  begin
    Writeln(ErrOutput, 'ERROR: ', VERB, ': name one unit, or give --stdin and one unit per line');
    Exit(EXIT_UNCHECKED);
  end;
  if VerifyWaitRefused(VERB) then Exit(EXIT_UNCHECKED);
  if not ReadOptions(pArgs, VERB, pArgs.ProjectPath, (if Length(pArgs.DbPaths) > 0 then pArgs.DbPaths[0] else ''), Opts) then Exit(EXIT_UNCHECKED);
  if not ExplicitDbsExist(pArgs, VERB) then Exit(EXIT_UNCHECKED);
  Opts.Json:= FromStdIn or pArgs.AsJson or SameText(pArgs.Format, 'json');
  var Verifier: TVerifier:= TVerifier.Create(Opts);
  try
    Result:= if FromStdIn then AnswerLines(Verifier, Opts) else Answer(Verifier, pArgs.Target, pArgs.GhostBuffer, Opts);
  finally
    Verifier.Free;
  end;
end;

end.
