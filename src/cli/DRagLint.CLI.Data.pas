unit DRagLint.CLI.Data;

(* drag-lint 1.67 lane PIPEMOD-HOST (SPEC-PIPEMOD section 5.1): the `data` verb -- the plug-in data modules
   (dl-data-<kind>.exe, protocol dl-data 1). EXPERIMENTAL in 1.67 and opt-in: nothing else in the engine uses them
   unless asked (`repo regen-build --via-modules` is the other entry point).

     data modules [--json]                                              every module found, or why it is unusable
     data probe   --kind <k> [--json]                                   start, hello, close; exit 0 / 2
     data list    --kind <k> (--conn-file <f> | --conn-env <VAR>) [--password-stdin] [--describe <table>] [--json]
     data export  --kind <k> (--conn-file <f> | --conn-env <VAR>) [--password-stdin] [--table <T> ...] --output <new dir>
                  [--to csv|excel] [--batch-rows N] [--timeouts name=ms,...] [--apply] [--verbose] [--json]
     data resume  --job-dir <dir> [--conn-file <f> | --conn-env <VAR>] [--password-stdin] [--verbose] [--json]
     data discard --job-dir <dir> [--json]

   No verb takes an existing database as a write target (S3, SPEC Q1; E_TARGET_NOT_NEW): export writes a NEW folder through the CSV module, a later data import only into a NEW or job-owned target, and
   discard deletes only a folder whose journal says this job created it and which holds nothing a data export does not
   write. No credential on the command line (S6): --conn / --password are refused; the connection comes from a file or
   an environment variable, a password from stdin. Parses its own flags; exit 0 done, 1 done with module warnings,
   2 refused / failed / usage, 3 unknown flag. *)

interface

uses
  System.SysUtils;

type
  /// <summary>The parsed command line of `data`.</summary>
  TPmDataArgs = record
    /// <summary>modules / probe / list / export / resume / discard.</summary>
    Sub: string;
    /// <summary>--kind.</summary>
    Kind: string;
    /// <summary>--conn-file.</summary>
    ConnFile: string;
    /// <summary>--conn-env.</summary>
    ConnEnv: string;
    /// <summary>--password-stdin.</summary>
    PasswordStdin: Boolean;
    /// <summary>--table (repeatable, comma lists allowed).</summary>
    Tables: TArray<string>;
    /// <summary>--describe.</summary>
    Describe: string;
    /// <summary>--output (alias --out).</summary>
    OutDir: string;
    /// <summary>--job-dir.</summary>
    JobDir: string;
    /// <summary>--batch-rows (0 = default).</summary>
    BatchRows: Integer;
    /// <summary>--timeouts.</summary>
    Timeouts: string;
    /// <summary>--to: the sink kind of export (csv default, or excel: one NEW workbook &lt;output&gt;\&lt;leaf&gt;.xlsx).</summary>
    SinkTo: string;
    /// <summary>--apply.</summary>
    Apply: Boolean;
    /// <summary>--json.</summary>
    Json: Boolean;
    /// <summary>--verbose: module stderr and progress on stderr too (job.log always has them).</summary>
    Verbose: Boolean;
    /// <summary>--help / -h.</summary>
    Help: Boolean;
  end;

/// <summary>Runs `drag-lint data ...` (reads ParamStr itself).</summary>
/// <returns>The process exit code.</returns>
function RunDataVerb: Integer;

implementation

uses
  System.Classes,
  System.JSON,
  System.Math,
  System.RegularExpressions,
  System.IOUtils,
  System.StrUtils,
  System.SyncObjs,
  DRagLint.Core.Model,
  DRagLint.Core.CliError,
  DRagLint.Core.ControlChannel,
  DRagLint.CLI.HelpText,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Driver,
  DRagLint.PipeMod.Client,
  DRagLint.PipeMod.Registry,
  DRagLint.PipeMod.Job;

type
  { The flags of data: value flags first (dfKind..dfBatchRows take a value), then switches, then the refused ones. }
  TPmDataFlag = (dfKind, dfConnFile, dfConnEnv, dfTable, dfDescribe, dfOut, dfJobDir, dfTimeouts, dfTo, dfBatchRows, dfJson,
    dfApply, dfVerbose, dfPasswordStdin, dfHelp, dfConn, dfPassword);

const
  VERB = 'data';
  FIRST_ARG = 2;
  EXIT_OK = 0;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  KEY_PASSWORD = 'password';  // dl:ok hardcoded-credential@0c32 -- REVIEWED 2026-12-05 v167 PIPEMOD-HOST: the KEY NAME of the connection object the password from --password-stdin is stored under, not a secret
  E_USAGE = 'E_USAGE';
  E_CONN = 'E_CONN';
  CHAIN_SHOWN = 16;
  SUBS: array[0..5] of string = ('modules', 'probe', 'list', 'export', 'resume', 'discard');
  { every flag data recognises, in TPmDataFlag order (the docs-sync guard reads this table: check 9 / F1v) }
  DATA_FLAG_NAMES: array[TPmDataFlag] of string = ('--kind', '--conn-file', '--conn-env', '--table', '--describe',
    '--output', '--job-dir', '--timeouts', '--to', '--batch-rows', '--json', '--apply', '--verbose', '--password-stdin', '--help',
    '--conn', '--password');
  HELP_FLAGS: array[0..2] of string = ('-h', '/?', 'help');
  OUT_ALIAS = '--out';
  { a kind is a lookup key into the discovered modules, never part of a path or a command line }
  KIND_PATTERN = '^[a-z0-9_-]{1,32}$';

var
  GOutLock: TCriticalSection;

procedure ErrLine(const pText: string);
begin
  GOutLock.Enter;
  try
    Writeln(ErrOutput, pText);
  finally
    GOutLock.Leave;
  end;
end;

{ Stores the value of a value flag (dfKind..dfBatchRows); '' or the usage error. }
function SetValue(var pArgs: TPmDataArgs; pFlag: TPmDataFlag; const pValue: string): string;
begin
  Result := '';
  case pFlag of
    dfKind:
      begin
        pArgs.Kind := LowerCase(pValue);
        if not TRegEx.IsMatch(pArgs.Kind, KIND_PATTERN) then
          Result := '--kind takes a module kind (letters, digits, - or _; got "' + pValue + '")';
      end;
    dfConnFile:
      pArgs.ConnFile := pValue;
    dfConnEnv:
      pArgs.ConnEnv := pValue;
    dfTable:
      for var VName in pValue.Split([','], TStringSplitOptions.ExcludeEmpty) do
        pArgs.Tables := pArgs.Tables + [Trim(VName)];
    dfDescribe:
      pArgs.Describe := pValue;
    dfOut:
      pArgs.OutDir := pValue;
    dfJobDir:
      pArgs.JobDir := pValue;
    dfTimeouts:
      pArgs.Timeouts := pValue;
    dfTo:
      begin
        pArgs.SinkTo := LowerCase(pValue);
        if not MatchStr(pArgs.SinkTo, [PM_SINK_KIND_CSV, PM_SINK_KIND_EXCEL]) then
          Result := '--to takes csv or excel (got "' + pValue + '")';
      end;
  else
    if not TryStrToInt(pValue, pArgs.BatchRows) or (pArgs.BatchRows < 1) then
      Result := '--batch-rows takes a positive number (got "' + pValue + '")';
  end;
end;

{ Parses the arguments after `data` (ParamStr(2)..); False on a usage error or an unknown flag (pBadFlag set). }
function ParseDataArgs(const pArgs: TArray<string>; out pResult: TPmDataArgs; out pError, pBadFlag: string): Boolean;
var
  i, VIndex: Integer;
  VFlag: TPmDataFlag;
  VArg: string;
begin
  pResult := Default(TPmDataArgs);
  pError := '';
  pBadFlag := '';
  i := 0;
  if (Length(pArgs) > 0) and not pArgs[0].StartsWith('-') then
  begin
    pResult.Sub := LowerCase(pArgs[0]);
    i := 1;
  end;
  while (i <= High(pArgs)) and (pError = '') do
  begin
    VArg := pArgs[i];
    if VArg = OUT_ALIAS then
      VArg := DATA_FLAG_NAMES[dfOut]; { features\flag-aliases.json: --out is an alias of --output }
    VIndex := IndexStr(VArg, DATA_FLAG_NAMES);
    VFlag := TPmDataFlag(Max(0, VIndex));
    if (VIndex >= 0) and (VFlag <= dfBatchRows) then
    begin
      if (i < High(pArgs)) and not pArgs[i + 1].StartsWith('--') then
      begin
        Inc(i);
        pError := SetValue(pResult, VFlag, pArgs[i]);
      end
      else
        pError := VArg + ' needs a value';
    end
    else if (VIndex >= 0) and (VFlag >= dfConn) then
      pError := 'no credential on the command line (' + VArg + ' is refused): give the connection with --conn-file ' +
        'or --conn-env and a password with --password-stdin'
    else if VIndex >= 0 then
      case VFlag of
        dfJson:
          pResult.Json := True;
        dfApply:
          pResult.Apply := True;
        dfVerbose:
          pResult.Verbose := True;
        dfPasswordStdin:
          pResult.PasswordStdin := True;
      else
        pResult.Help := True;
      end
    else if MatchText(VArg, HELP_FLAGS) then
      pResult.Help := True
    else
    begin
      pError := 'unknown flag for data: ' + VArg;
      pBadFlag := VArg;
    end;
    Inc(i);
  end;
  if pResult.Sub = 'help' then
    pResult.Help := True;
  if (pError = '') and not pResult.Help and not MatchStr(pResult.Sub, SUBS) then
    pError := if pResult.Sub = '' then 'give a sub-verb: ' + string.Join(' | ', SUBS) else 'unknown data sub-verb "' +
      pResult.Sub + '" (' + string.Join(' | ', SUBS) + ')';
  Result := pError = '';
end;

function Usage(const pError: string): Integer;
begin
  ErrLine('data: REFUSED ' + E_USAGE + ': ' + pError + '   (drag-lint data --help)');
  Result := EXIT_USAGE;
end;

function ExeDir: string;
begin
  Result := ExtractFilePath(ParamStr(0));
end;

function Timeouts(const pArgs: TPmDataArgs; const pStored: string; out pError: string): TPmTimeouts;
begin
  Result := TPmTimeouts.Defaults;
  pError := Result.Apply(pStored);
  if pError = '' then
    pError := Result.Apply(pArgs.Timeouts);
  if pError <> '' then
    pError := '--timeouts: cannot read "' + pError + '" (names hello, open, first_frame, frame, ack, done, close; ' +
      'values in ms)';
end;

function LoadConn(const pArgs: TPmDataArgs; out pConn: TJSONObject; out pError: string): Boolean;
var
  VText, VPassword: string;
  VValue: TJSONValue;
begin
  pConn := nil;
  pError := '';
  if (pArgs.ConnFile <> '') and (pArgs.ConnEnv <> '') then
  begin
    pError := 'give --conn-file OR --conn-env, not both';
    Exit(False);
  end;
  if pArgs.ConnFile <> '' then
  begin
    if not TFile.Exists(pArgs.ConnFile) then
    begin
      pError := 'connection file not found: ' + pArgs.ConnFile;
      Exit(False);
    end;
    VText := TEncoding.UTF8.GetString(TFile.ReadAllBytes(pArgs.ConnFile));
    if VText.StartsWith(#$FEFF) then
      Delete(VText, 1, 1);
  end
  else if pArgs.ConnEnv <> '' then
  begin
    VText := GetEnvironmentVariable(pArgs.ConnEnv);
    if VText = '' then
    begin
      pError := 'environment variable ' + pArgs.ConnEnv + ' is empty or unset';
      Exit(False);
    end;
  end
  else
  begin
    pError := 'give the connection with --conn-file <file> or --conn-env <VAR> (a JSON object)';
    Exit(False);
  end;
  VValue := TJSONObject.ParseJSONValue(VText);
  if VValue is not TJSONObject then
  begin
    VValue.Free;
    pError := 'the connection is not a JSON object (' + (if pArgs.ConnFile <> '' then pArgs.ConnFile else pArgs.ConnEnv) +
      ')';
    Exit(False);
  end;
  pConn := TJSONObject(VValue);
  if pArgs.PasswordStdin then
  begin
    Readln(VPassword);
    pConn.RemovePair(KEY_PASSWORD).Free;
    pConn.AddPair(KEY_PASSWORD, VPassword);
  end;
  Result := True;
end;

function Resolve(const pKind: string; const pTimeouts: TPmTimeouts; out pInfo: TPmModuleInfo): Boolean;
begin
  Result := PmResolveModule(pKind, ExeDir, PmEngineManifestPath(ExeDir), pTimeouts, pInfo);
  if not Result then
    ErrLine(Format('data: REFUSED %s %s: %s', [pInfo.Code, pKind, pInfo.Reason]));
end;

{ Prints pObject as one JSON line and FREES it: the object is owned by this call. }
function JsonOut(pObject: TJSONObject): Integer;
begin
  try
    Writeln(pObject.ToJSON);
  finally
    pObject.Free;  // dl:ok free-of-parameter@475b -- REVIEWED 2026-12-05 v167 PIPEMOD-HOST: JsonOut takes ownership of the object it prints (documented contract; every caller passes a fresh object)
  end;
  Result := EXIT_OK;
end;

{ ---- modules / probe ---- }

function DoModules(const pArgs: TPmDataArgs): Integer;
var
  VList: TArray<TPmModuleInfo>;
  VSeen: TArray<string>;
  VUsed: Boolean;
  VManifest: string;
  VRoot, VItem: TJSONObject;
  VArray: TJSONArray;
begin
  VManifest := PmEngineManifestPath(ExeDir);
  VList := PmDiscoverModules(ExeDir, VManifest);
  VSeen := nil;
  VArray := TJSONArray.Create;
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('engine_version', DRAGLINT_VERSION);
    VRoot.AddPair('manifest', VManifest);
    VRoot.AddPair('modules_dir', TPath.Combine(ExeDir, 'modules'));
    if not pArgs.Json then
      Writeln(Format('data: %d module(s) found (engine %s)', [Length(VList), DRAGLINT_VERSION]));
    for var i := 0 to High(VList) do
    begin
      PmProbeModule(VList[i], TPmTimeouts.Defaults);
      VUsed := IndexText(VList[i].Kind, VSeen) < 0;
      if VUsed then
        VSeen := VSeen + [VList[i].Kind];
      VItem := PmModuleInfoToJson(VList[i]);
      VItem.AddPair('used', TJSONBool.Create(VUsed));
      VArray.AddElement(VItem);
      if pArgs.Json then
        Continue;
      if VList[i].Usable then
      begin
        Writeln(Format('  %-10s %-12s %s  protocol %d..%d rev %d  %d-bit  caps %s  %s%s%s  [%s]', [VList[i].Kind, VList[i].Rule,
          VList[i].Version, VList[i].ProtocolMin, VList[i].Protocol, VList[i].ProtocolRev, VList[i].Bitness, string.Join(',', VList[i].Caps),
          VList[i].Path, (if VList[i].Warning <> '' then '  (warning: ' + VList[i].Warning + ')' else ''),
          (if not VUsed then '  (not used: an earlier rule found this kind)' else ''), PmModuleStatus(VList[i].Kind)]));
      end
      else
        Writeln(Format('  %-10s %-12s UNUSABLE %s: %s  %s%s', [VList[i].Kind, VList[i].Rule, VList[i].Code,
          VList[i].Reason, VList[i].Path, (if not VUsed then '  (not used: an earlier rule found this kind)' else '')]));
    end;
    VRoot.AddPair('modules', VArray);
    VArray := nil;
    VRoot.AddPair('known_kinds', PmKnownKindsJson);
    if pArgs.Json then
      Writeln(VRoot.ToJSON)
    else if VList = nil then
      Writeln('  looked in: data.modules.<kind> of the manifest (' + (if VManifest <> '' then VManifest else 'none') + '), ' +
        TPath.Combine(ExeDir, 'modules') + ', ' + TPath.Combine(ExeDir, 'modules\x86'));
  finally
    VArray.Free;
    VRoot.Free;
  end;
  Result := EXIT_OK;
end;

function DoProbe(const pArgs: TPmDataArgs): Integer;
var
  VInfo: TPmModuleInfo;
  VOk: Boolean;
begin
  if pArgs.Kind = '' then
    Exit(Usage('data probe needs --kind <k>'));
  VOk := PmResolveModule(pArgs.Kind, ExeDir, PmEngineManifestPath(ExeDir), TPmTimeouts.Defaults, VInfo);
  if pArgs.Json then
    JsonOut(PmModuleInfoToJson(VInfo))
  else if VOk then
    Writeln(Format('data: probe %s OK -- version %s, protocol %d..%d, %d-bit, caps %s, %s (%s)%s', [VInfo.Kind,
      VInfo.Version, VInfo.ProtocolMin, VInfo.Protocol, VInfo.Bitness, string.Join(',', VInfo.Caps), VInfo.Path,
      VInfo.Rule, (if VInfo.Warning <> '' then '; warning: ' + VInfo.Warning else '')]));
  if not VOk then
    ErrLine(Format('data: REFUSED %s %s: %s', [VInfo.Code, pArgs.Kind, VInfo.Reason]));
  Result := if VOk then EXIT_OK else PM_JOB_EXIT_REFUSED;
end;

function LogTo(const pArgs: TPmDataArgs): TPmLogProc;
var
  VVerbose: Boolean;
begin
  VVerbose := pArgs.Verbose;
  Result :=
    procedure(const pLine: string)
    begin
      if VVerbose or pLine.StartsWith('data: ') then
        ErrLine(pLine);
    end;
end;

{ ---- list ---- }

function DoList(const pArgs: TPmDataArgs): Integer;
var
  VInfo: TPmModuleInfo;
  VConn: TJSONObject;
  VError: string;
  VClient: TPipeModClient;
  VTables: TArray<TPipeModTable>;
  VTable: TPipeModTableInfo;
  VRoot: TJSONObject;
  VArray: TJSONArray;
  VTimeouts: TPmTimeouts;
begin
  if pArgs.Kind = '' then
    Exit(Usage('data list needs --kind <k>'));
  VTimeouts := Timeouts(pArgs, '', VError);
  if VError <> '' then
    Exit(Usage(VError));
  if not LoadConn(pArgs, VConn, VError) then
    Exit(Usage(VError));
  try
    if not Resolve(pArgs.Kind, VTimeouts, VInfo) then
      Exit(PM_JOB_EXIT_REFUSED);
    VClient := TPipeModClient.Create(VInfo.Path, VInfo.Kind, VTimeouts, LogTo(pArgs));
    try
      try
        VClient.Start;
        VClient.Connect(VConn, False, Default(TPipeModJob));
        VRoot := TJSONObject.Create;
        try
          VRoot.AddPair('kind', VInfo.Kind);
          VRoot.AddPair('server', VClient.Server);
          if pArgs.Describe = '' then
          begin
            VTables := VClient.ListTables;
            VArray := TJSONArray.Create;
            VRoot.AddPair('tables', VArray);
            for var VItem in VTables do
              VArray.AddElement(TJSONObject.Create.AddPair('name', VItem.Name).AddPair('kind', VItem.Kind).AddPair(
                'rows', TJSONNumber.Create(VItem.Rows)));
            if not pArgs.Json then
            begin
              Writeln(Format('data: %d table(s) in %s (%s)', [Length(VTables), VClient.Server, VInfo.Kind]));
              for var VItem in VTables do
                Writeln(Format('  %-30s %-6s %d', [VItem.Name, VItem.Kind, VItem.Rows]));
            end;
          end
          else
          begin
            VTable := VClient.Describe(pArgs.Describe);
            VRoot.AddPair('table', pArgs.Describe);
            VRoot.AddPair('columns', PmColumnsToJson(VTable.Columns));
            VRoot.AddPair('key', PmStrArrayJson(VTable.Key));
            VRoot.AddPair('rows', TJSONNumber.Create(VTable.Rows));
            if not pArgs.Json then
            begin
              Writeln(Format('data: %s: %d column(s), key %s, %d row(s)', [pArgs.Describe, Length(VTable.Columns),
                (if VTable.Key <> nil then string.Join(',', VTable.Key) else '-'), VTable.Rows]));
              for var VColumn in VTable.Columns do
                Writeln(Format('  %-30s %-11s %-20s size %d  %s%s', [VColumn.Name, PmWireName(VColumn.Wire),
                  VColumn.Native, VColumn.Size, (if VColumn.Nullable then 'null' else 'not null'),
                  (if VColumn.Key then '  key' else '')]));
            end;
          end;
          VClient.Close;
          if pArgs.Json then
            Writeln(VRoot.ToJSON);
        finally
          VRoot.Free;
        end;
        Result := EXIT_OK;
      except
        on E: EPipeModError do
        begin
          ErrLine(PmRefusedLine(VInfo.Kind, E));
          Result := PM_JOB_EXIT_REFUSED;
        end;
      end;
    finally
      VClient.Free;
    end;
  finally
    VConn.Free;
  end;
end;

{ ---- export / resume ---- }

procedure PrintResult(const pArgs: TPmDataArgs; const pKind: string; const pResult: TPmExportResult);
var
  VRows, VPlanned: Int64;
begin
  if pArgs.Json then
  begin
    JsonOut(pResult.ToJson(pKind));
    if pResult.Refusal <> '' then
      ErrLine(pResult.Refusal);
    Exit;
  end;
  Writeln(Format('data: %s %s -> %s (%s)', [pResult.Verb, pKind, pResult.OutDir,
    (if pResult.Applied then 'job ' + pResult.JobId else 'dry run: nothing written')]));
  VRows := 0;
  VPlanned := 0;
  for var VTable in pResult.Tables do
  begin
    Inc(VRows, VTable.Rows);
    if VTable.SourceRows > 0 then
      Inc(VPlanned, VTable.SourceRows);
    Writeln(Format('  %-30s %-10s rows %d / %d  batches %d  chain %s%s%s', [VTable.Name, VTable.Status, VTable.Rows,
      VTable.SourceRows, VTable.Batches, (if VTable.Chain <> '' then Copy(VTable.Chain, 1, CHAIN_SHOWN) else '-'),
      (if VTable.Sheet <> '' then '  sheet ' + VTable.Sheet else ''),
      (if VTable.Note <> '' then '  (' + VTable.Note + ')' else '')]));
  end;
  for var VWarning in pResult.Warnings do
    Writeln('  warning: ' + VWarning);
  if pResult.Finished <> '' then
    Writeln('  finished: ' + pResult.Finished);
  if pResult.Refusal <> '' then
    ErrLine(pResult.Refusal)
  else if pResult.Applied then
    Writeln(Format('data: %d table(s), %d row(s) in %s', [Length(pResult.Tables), VRows, pResult.OutDir]))
  else
    Writeln(Format('data: dry run -- %d table(s), %d row(s) would be exported; add --apply to write %s',
      [Length(pResult.Tables), VPlanned, pResult.OutDir]));
end;

{ Runs one export / resume. Cancel: Ctrl+C (PmCancelOnCtrlC) or a maintenance stand-down -- `drag-lint stop-now --db
  <out dir>` reaches this job's control channel, whose one "database" is the output folder (v167 TAILS167B B5). Both
  take the relay's cancel path, so the journal ends CANCELLED and `data resume` continues; a stand-down exits
  CONTROL_EXIT_STOOD_DOWN, after the job has closed its files. }
function RunJob(const pArgs: TPmDataArgs; var pOptions: TPmExportOptions; pResume: Boolean): Integer;
var
  VSource, VSink: TPmModuleInfo;
  VJob: TPmExportJob;
  VResult: TPmExportResult;
  VStoodDown: Boolean;
begin
  if not Resolve(pOptions.Kind, pOptions.Timeouts, VSource) or not Resolve((if pOptions.SinkKind = '' then
    PM_SINK_KIND_CSV else pOptions.SinkKind), pOptions.Timeouts, VSink) then
    Exit(PM_JOB_EXIT_REFUSED);
  pOptions.SourceExe := VSource.Path;
  pOptions.SinkExe := VSink.Path;
  VStoodDown := False;
  PmResetCancel;
  PmCancelOnCtrlC(True);
  try
    if BatchChannelOpen(VERB, [ExpandFileName(pOptions.OutDir)], DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION,
      pArgs.Json) then
      PmSetCancelProbe(
        function: Boolean
        begin
          Result := BatchStandDownTaken;
          VStoodDown := VStoodDown or Result;
        end);
    VJob := TPmExportJob.Create(pOptions, LogTo(pArgs));
    try
      VResult := if pResume then VJob.Resume(pOptions.OutDir) else VJob.Run;
    finally
      VJob.Free;
    end;
  finally
    PmSetCancelProbe(nil);
    PmCancelOnCtrlC(False);
    BatchChannelClose; { every file of the job is closed by now }
  end;
  PrintResult(pArgs, pOptions.Kind, VResult);
  Result := if VStoodDown then CONTROL_EXIT_STOOD_DOWN else VResult.ExitCode;
end;

function DoExport(const pArgs: TPmDataArgs): Integer;
var
  VOptions: TPmExportOptions;
  VError: string;
begin
  if pArgs.Kind = '' then
    Exit(Usage('data export needs --kind <k>'));
  if pArgs.OutDir = '' then
    Exit(Usage('data export needs --output <new folder>'));
  { Q1 (S3): an existing file (a database) or a non-empty folder is never a write target; refused before any module starts }
  if TFile.Exists(pArgs.OutDir) or (TDirectory.Exists(pArgs.OutDir) and not TDirectory.IsEmpty(pArgs.OutDir)) then
  begin
    ErrLine(Format('data: REFUSED %s: %s exists: data export writes only a NEW folder (never an existing database or file)',
      [E_TARGET_NOT_NEW, TPath.GetFullPath(pArgs.OutDir)]));
    Exit(EXIT_USAGE);
  end;
  VOptions := Default(TPmExportOptions);
  VOptions.Timeouts := Timeouts(pArgs, '', VError);
  if VError <> '' then
    Exit(Usage(VError));
  if not LoadConn(pArgs, VOptions.Conn, VError) then
    Exit(Usage(VError));
  try
    VOptions.Kind := pArgs.Kind;
    VOptions.ConnFile := if pArgs.ConnFile <> '' then TPath.GetFullPath(pArgs.ConnFile) else '';
    VOptions.ConnEnv := pArgs.ConnEnv;
    VOptions.Tables := pArgs.Tables;
    VOptions.SinkKind := if pArgs.SinkTo <> '' then pArgs.SinkTo else PM_SINK_KIND_CSV;
    VOptions.OutDir := TPath.GetFullPath(pArgs.OutDir);
    VOptions.BatchRows := if pArgs.BatchRows > 0 then pArgs.BatchRows else PM_DEFAULT_BATCH_ROWS;
    VOptions.Apply := pArgs.Apply;
    Result := RunJob(pArgs, VOptions, False);
  finally
    VOptions.Conn.Free;
  end;
end;

function DoResume(const pArgs: TPmDataArgs): Integer;
var
  VOptions: TPmExportOptions;
  VOut, VError: string;
  VJob: TJSONObject;
  VArgs: TPmDataArgs;
begin
  if pArgs.JobDir = '' then
    Exit(Usage('data resume needs --job-dir <the export folder>'));
  if not PmLocateJob(pArgs.JobDir, VOut) then
  begin
    ErrLine(Format('data: REFUSED %s: %s holds no %s\%s', [E_NOT_A_JOB, pArgs.JobDir, PM_JOB_DIR, PM_JOB_FILE]));
    Exit(PM_JOB_EXIT_REFUSED);
  end;
  VOptions := Default(TPmExportOptions);
  VArgs := pArgs;
  try
    VJob := PmReadJobFile(VOut);
  except
    on E: EPipeModError do
    begin
      ErrLine('data: REFUSED ' + E.Code + ': ' + E.Message);
      Exit(PM_JOB_EXIT_REFUSED);
    end;
  end;
  try
    VOptions.Kind := PmStr(VJob, 'kind');
    VOptions.SinkKind := PmStr(VJob, 'sink_kind', PM_SINK_KIND_CSV);
    VOptions.BatchRows := PmInt32(VJob, 'batch_rows', PM_DEFAULT_BATCH_ROWS);
    VOptions.Timeouts := Timeouts(pArgs, PmStr(VJob, 'timeouts'), VError);
    if (VArgs.ConnFile = '') and (VArgs.ConnEnv = '') then
    begin
      VArgs.ConnFile := PmStr(VJob, 'conn_file');
      VArgs.ConnEnv := PmStr(VJob, 'conn_env');
    end;
  finally
    VJob.Free;
  end;
  if VError <> '' then
    Exit(Usage(VError));
  if not LoadConn(VArgs, VOptions.Conn, VError) then
    Exit(Usage(VError + ' (the connection of the interrupted export; override with --conn-file / --conn-env)'));
  try
    VOptions.ConnFile := VArgs.ConnFile;
    VOptions.ConnEnv := VArgs.ConnEnv;
    VOptions.OutDir := VOut;
    VOptions.Apply := True;
    Result := RunJob(pArgs, VOptions, True);
  finally
    VOptions.Conn.Free;
  end;
end;

function DoDiscard(const pArgs: TPmDataArgs): Integer;
var
  VMessage: string;
  VRoot: TJSONObject;
begin
  if pArgs.JobDir = '' then
    Exit(Usage('data discard needs --job-dir <the export folder>'));
  Result := PmDiscardExport(pArgs.JobDir, VMessage);
  if pArgs.Json then
  begin
    VRoot := TJSONObject.Create;
    VRoot.AddPair('verb', 'discard');
    VRoot.AddPair('job_dir', pArgs.JobDir);
    VRoot.AddPair('exit', TJSONNumber.Create(Result));
    VRoot.AddPair('message', VMessage);
    JsonOut(VRoot);
  end
  else if Result = PM_JOB_EXIT_OK then
    Writeln(VMessage);
  if Result <> PM_JOB_EXIT_OK then
    ErrLine(VMessage);
end;

function RunDataVerb: Integer;
var
  VRaw: TArray<string>;
  VArgs: TPmDataArgs;
  VError, VBadFlag: string;
begin
  VRaw := nil;
  for var i := FIRST_ARG to ParamCount do
    VRaw := VRaw + [ParamStr(i)];
  if not ParseDataArgs(VRaw, VArgs, VError, VBadFlag) then
  begin
    if VBadFlag <> '' then
    begin
      WriteCliError(CLI_ERR_UNKNOWN_FLAG, VError, CommandLineWantsJson, 'flag', VBadFlag);
      Exit(EXIT_UNKNOWN_FLAG);
    end;
    Exit(Usage(VError));
  end;
  if VArgs.Help then
  begin
    WriteVerbHelp(VERB);
    Exit(EXIT_OK);
  end;
  try
    if VArgs.Sub = 'modules' then
      Result := DoModules(VArgs)
    else if VArgs.Sub = 'probe' then
      Result := DoProbe(VArgs)
    else if VArgs.Sub = 'list' then
      Result := DoList(VArgs)
    else if VArgs.Sub = 'export' then
      Result := DoExport(VArgs)
    else if VArgs.Sub = 'resume' then
      Result := DoResume(VArgs)
    else
      Result := DoDiscard(VArgs);
  except
    on E: EPipeModError do
    begin
      ErrLine('data: REFUSED ' + E.Code + ': ' + E.Message);
      Result := PM_JOB_EXIT_REFUSED;
    end;
  end;
end;

initialization
  GOutLock := TCriticalSection.Create;

finalization
  GOutLock.Free;

end.
