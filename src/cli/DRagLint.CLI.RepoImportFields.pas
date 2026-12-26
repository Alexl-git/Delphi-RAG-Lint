unit DRagLint.CLI.RepoImportFields;

{ drag-lint 2.4 lane FIELDIMP24 (field-import spec 2026-12-22 section 3): `repo import-fields` -- the tables and fields
  a data module describes become a change set on the field repository (dry run by default, --apply / --select write),
  the same contract as `repo seed-fb` / `refresh-schema`. DRagLint.CLI.Repo resolves the repository path and
  dispatches here in one line; the flags are read from ParamStr (DRagLint.CLI.ParseArgs only accepts them). The module
  is asked for hello, open read, list-tables, describe with meta and close -- it never writes, and no row data moves. }

interface

/// <summary>True for the sub-verb this unit runs: import-fields.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoImportFieldsVerb handles it.</returns>
function IsRepoImportFieldsSub(const pSub: string): Boolean;

/// <summary>Runs `repo import-fields --kind &lt;k&gt; (--conn-file &lt;f&gt; | --conn-env &lt;VAR&gt;) [--password-stdin]
/// [--table &lt;T&gt;[,...]]... [--table-prefix &lt;P&gt;] [--zone &lt;Z&gt;]
/// [--text-size &lt;TABLE.FIELD or DOMAIN&gt;=&lt;n, text or none&gt;[,...]]... [--apply | --select &lt;file&gt;] [--json]`.</summary>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: the change set as one JSON document on stdout, every other line on stderr.</param>
/// <returns>0 done (a dry run included); 1 failure (no connection, module error, missing repository); 2 refused
/// (E_CAP_MISSING, E_NO_TABLE, E_TABLE_OWNED, E_NAME_COLLISION, E_NAME_TOO_LONG, E_TEXT_SIZE, E_NO_COLUMN, E_NO_DOMAIN, a --select id not in the set).</returns>
/// <remarks>The capability field-meta is checked BEFORE open and before the repository is touched: a kind without it
/// (firebird, any 2.3 module) is refused with E_CAP_MISSING and nothing is created. A refusal prints ONE line on
/// stderr: `repo import-fields: REFUSED &lt;code&gt; &lt;kind&gt; &lt;table&gt;: &lt;message&gt;`. A password of the connection
/// never reaches the output nor DL_META (the provenance holds the module's scrubbed server text and a path).</remarks>
function RunRepoImportFieldsVerb(const pPath: string; pJson: Boolean): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.IOUtils,
  System.StrUtils,
  System.DateUtils,
  FireDAC.Comp.Client,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Driver,
  DRagLint.PipeMod.Client,
  DRagLint.PipeMod.Registry,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.SchemaSeed,
  DRagLint.FieldRepo.ModuleImport,
  DRagLint.FieldRepo.ImportTextSize;

const
  SUB_IMPORT_FIELDS = 'import-fields';
  VERB_TEXT = 'repo import-fields';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_REFUSED = 2;
  { the KEY NAME of the connection object the --password-stdin value is stored under }
  KEY_SECRET = 'password';
  KIND_FIREBIRD = 'firebird';
  FIREBIRD_ALTERNATIVE = 'use repo refresh-schema --connection (or repo seed-fb) for Firebird';
  OTHER_ALTERNATIVE = 'a module of protocol revision 2 that lists field-meta is needed';

function IsRepoImportFieldsSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_IMPORT_FIELDS);
end;

function HasFlag(const pFlag: string): Boolean;
begin
  for var i := 1 to ParamCount do
    if SameText(ParamStr(i), pFlag) then
      Exit(True);
  Result := False;
end;

function FlagValue(const pFlag: string): string;
begin
  for var i := 1 to ParamCount - 1 do
    if SameText(ParamStr(i), pFlag) then
      Exit(ParamStr(i + 1));
  Result := '';
end;

{ every value of a repeatable flag (--table, --text-size), comma lists split }
function FlagValues(const pFlag: string): TArray<string>;
begin
  Result := nil;
  for var i := 1 to ParamCount - 1 do
    if SameText(ParamStr(i), pFlag) then
      for var VItem in ParamStr(i + 1).Split([','], TStringSplitOptions.ExcludeEmpty) do
        Result := Result + [Trim(VItem)];
end;

procedure Say(pJson: Boolean; const pText: string);
begin
  if pJson then
    Writeln(ErrOutput, pText)
  else
    Writeln(pText);
end;

function Refused(const pCode, pKind, pTable, pMessage: string): Integer;
begin
  Writeln(ErrOutput, Format('%s: REFUSED %s %s %s: %s', [VERB_TEXT, pCode, pKind, pTable, pMessage]));
  Result := EXIT_REFUSED;
end;

function LoadConnection(out pConn: TJSONObject; out pError: string): Boolean;
var
  VFile, VEnv, VText, VPassword: string;
  VValue: TJSONValue;
begin
  pConn := nil;
  pError := '';
  VFile := FlagValue('--conn-file');
  VEnv := FlagValue('--conn-env');
  if (VFile <> '') = (VEnv <> '') then
  begin
    pError := 'give the connection with --conn-file <file> OR --conn-env <VAR> (a JSON object)';
    Exit(False);
  end;
  if VFile <> '' then
  begin
    if not TFile.Exists(VFile) then
    begin
      pError := 'connection file not found: ' + VFile;
      Exit(False);
    end;
    VText := TEncoding.UTF8.GetString(TSourceFile.ReadAllBytes(VFile));
    if VText.StartsWith(#$FEFF) then
      Delete(VText, 1, 1);
  end
  else
  begin
    VText := GetEnvironmentVariable(VEnv);
    if VText = '' then
    begin
      pError := 'environment variable ' + VEnv + ' is empty or unset';
      Exit(False);
    end;
  end;
  VValue := TJSONObject.ParseJSONValue(VText);
  if VValue is not TJSONObject then
  begin
    VValue.Free;
    pError := 'the connection is not a JSON object';
    Exit(False);
  end;
  pConn := TJSONObject(VValue);
  if HasFlag('--password-stdin') then
  begin
    Readln(VPassword);
    pConn.RemovePair(KEY_SECRET).Free;
    pConn.AddPair(KEY_SECRET, VPassword);
  end;
  Result := True;
end;

function CapMissingMessage(const pKind, pPath: string): string;
begin
  Result := Format('module %s (%s) does not list the %s capability: %s', [pKind, pPath, PM_CAP_FIELD_META,
    if SameText(pKind, KIND_FIREBIRD) then FIREBIRD_ALTERNATIVE else OTHER_ALTERNATIVE]);
end;

{ The tables to import: every listed table, or the --table names (case-insensitive, as the source spells them). }
function PickTables(const pListed: TArray<TPipeModTable>; const pWanted: TArray<string>; out pMissing: string): TArray<string>;
var
  VFound: Boolean;
begin
  Result := nil;
  pMissing := '';
  if pWanted = nil then
  begin
    for var VTable in pListed do
      Result := Result + [VTable.Name];
    Exit;
  end;
  for var VName in pWanted do
  begin
    VFound := False;
    for var VTable in pListed do
      if SameText(VTable.Name, VName) then
      begin
        Result := Result + [VTable.Name];
        VFound := True;
        Break;
      end;
    if not VFound then
    begin
      pMissing := VName;
      Exit(nil);
    end;
  end;
end;

{ hello (cap check), open read, list-tables, describe with meta, close: everything the module is asked. }
function DescribeSource(const pInfo: TPmModuleInfo; const pConn: TJSONObject; out pSources: TArray<TModuleImportSource>;
  out pServer: string): Integer;
var
  VClient: TPipeModClient;
  VNames: TArray<string>;
  VMissing: string;
  VSource: TModuleImportSource;
begin
  pSources := nil;
  pServer := '';
  VClient := TPipeModClient.Create(pInfo.Path, pInfo.Kind, TPmTimeouts.Defaults, nil);
  try
    VClient.Start;
    if not VClient.HasCap(PM_CAP_FIELD_META) then
      Exit(Refused(E_CAP_MISSING, pInfo.Kind, '-', CapMissingMessage(pInfo.Kind, pInfo.Path)));
    VClient.Connect(pConn, False, Default(TPipeModJob));
    pServer := VClient.Server;
    VNames := PickTables(VClient.ListTables, FlagValues('--table'), VMissing);
    if VMissing <> '' then
    begin
      VClient.Close;
      Exit(Refused(E_NO_TABLE, pInfo.Kind, PmAscii(VMissing), 'no such table in the source (names as list-tables ' +
        'spells them, case-insensitive)'));
    end;
    for var VName in VNames do
    begin
      VSource.SourceName := VName;
      VSource.Meta := VClient.DescribeMeta(VName);
      pSources := pSources + [VSource];
    end;
    VClient.Close;
    Result := EXIT_OK;
  finally
    VClient.Free;
  end;
end;

function ChosenChanges(const pSet: TFrChangeSet; const pSelectFile: string): TArray<TFrChange>;
begin
  if pSelectFile <> '' then
    Exit(SelectChanges(pSet, TSourceFile.ReadAllLines(pSelectFile)));
  Result := nil;
  for var VChange in pSet.Changes do
    if VChange.Checked and (VChange.Blocked = '') then
      Result := Result + [VChange];
end;

function PlanOnRepo(const pPath: string; const pOptions: TModuleImportOptions; var pPlan: TModuleImportPlan;
  const pSizes: TArray<TImportTextSize>; pWrite, pJson: Boolean; const pSelectFile: string): Integer;  // dl:ok boolean-flag-parameter@34b8 -- REVIEWED 2026-12-24 SELFLZ26: --apply and --json of the verb, passed through; both only guard output or the write at the end of one run
var
  VRepo: TFDConnection;
  VMode: TSchemaSeedMode;
  VSet: TFrChangeSet;
  VWarn: TArray<string>;
  VChosen: TArray<TFrChange>;
  VRes: TSchemaApplyResult;
  VMerged: TArray<TImportTextSize>;
begin
  if not TFile.Exists(pPath) then
  begin
    if not pWrite then
    begin
      Writeln(ErrOutput, VERB_TEXT, ': the repository does not exist (run repo init first, or add --apply): ', pPath);
      Exit(EXIT_FAIL);
    end;
    { a new repository has no domain: refuse before the file is made }
    for var VSize: TImportTextSize in pSizes do
      if VSize.Table = '' then
        Exit(Refused(E_NO_DOMAIN, pOptions.Kind, PmAscii(VSize.Name), 'the repository is new and has no domains'));
    CreateRepository(pPath);
  end;
  VRepo := OpenRepository(pPath, not pWrite);
  try
    if not CheckImportScope(VRepo, pOptions, pPlan, FlagValues('--table') = nil) then
      Exit(Refused(pPlan.RefusalCode, pOptions.Kind, pPlan.RefusalTable, pPlan.RefusalMessage));
    if not ApplyTextSizes(VRepo, pPlan, pSizes, VMerged) then
      Exit(Refused(pPlan.RefusalCode, pOptions.Kind, pPlan.RefusalTable, pPlan.RefusalMessage));
    ReportForeignGenerators(VRepo, pPlan);
    VMode := if RepoIsEmpty(VRepo) then ssmSeed else ssmRefresh;
    VSet := PlanSchemaChanges(VRepo, pPlan.Model, VMode, pPlan.Hints, VWarn);
    BlockUnsupportedTables(pPlan, VSet);
    if pJson then
      Writeln(RenderChangeSetJson(VSet))
    else
      for var VLine in RenderChangeSetText(VSet) do
        Writeln(VLine);
    for var VLine in pPlan.Warnings + VWarn do
      Say(pJson, 'warning: ' + VLine);
    for var VSize: TImportTextSize in VMerged do
      if VSize.Chars <> TEXT_SIZE_NONE then
        Say(pJson, Format('text size: %s = %s (%s)', [VSize.Target, VSize.Value, if VSize.FromFlag then '--text-size'
          else 'saved']));
    if not pWrite then
    begin
      Say(pJson, 'dry run: nothing written (add --apply, or --select <file>, to write)');
      Exit(EXIT_OK);
    end;
    VChosen := ChosenChanges(VSet, pSelectFile);
    VRes := ApplySchemaChanges(VRepo, pPlan.Model, VMode, pPlan.Hints, VChosen, TTimeZone.Local.ToUniversalTime(Now));
    WriteImportProvenance(VRepo, pOptions, pPlan, VChosen);
    SaveTextSizes(VRepo, pPlan, VMerged);
    for var VLine in VRes.Log do
      Say(pJson, VLine);
    Say(pJson, Format('applied: %d changes%s', [VRes.Applied, IfThen(VMode = ssmSeed, ' (seed)', '')]));
    Say(pJson, Format('datasets inserted: %d, updated: %d, skipped: %d', [VRes.DatasetsInserted, VRes.DatasetsUpdated,
      VRes.DatasetsSkipped]));
    for var VLine in VRes.Warnings do
      Say(pJson, 'warning: ' + VLine);
  finally
    VRepo.Free;
  end;
  Result := EXIT_OK;
end;

function RunRepoImportFieldsVerb(const pPath: string; pJson: Boolean): Integer;
var
  VKind   : string;
  VError  : string;
  VSelect : string;
  VBadSize: string;
  VConn: TJSONObject;
  VInfo: TPmModuleInfo;
  VSources: TArray<TModuleImportSource>;
  VOptions: TModuleImportOptions;
  VPlan: TModuleImportPlan;
  VSecrets: TArray<string>;
  VSizes: TArray<TImportTextSize>;
begin
  VKind := FlagValue('--kind');
  if VKind = '' then
  begin
    Writeln(ErrOutput, VERB_TEXT, ': give --kind <k> (data modules lists the kinds)');
    Exit(EXIT_FAIL);
  end;
  VSelect := FlagValue('--select');
  if (VSelect <> '') and not TFile.Exists(VSelect) then
  begin
    Writeln(ErrOutput, VERB_TEXT, ': the --select file does not exist: ', VSelect);
    Exit(EXIT_FAIL);
  end;
  if not ParseTextSizes(FlagValues('--text-size'), VSizes, VBadSize) then
    Exit(Refused(E_TEXT_SIZE, VKind, '-', Format('--text-size %s: write <TABLE>.<FIELD>=<n> or <DOMAIN>=<n>, n = 1..%d ' +
      'characters, text (a BLOB) or none (remove the saved size)', [PmAscii(VBadSize), IMPORT_MAX_TEXT_CHARS])));
  if not PmResolveModule(VKind, ExtractFilePath(ParamStr(0)), PmEngineManifestPath(ExtractFilePath(ParamStr(0))),
    TPmTimeouts.Defaults, VInfo) then
    Exit(Refused(VInfo.Code, VKind, '-', VInfo.Reason));
  { the cap is known from the probe's hello: refuse before the connection is read or the repository touched }
  if not PmHasCap(VInfo.Caps, PM_CAP_FIELD_META) then
    Exit(Refused(E_CAP_MISSING, VKind, '-', CapMissingMessage(VKind, VInfo.Path)));
  if not LoadConnection(VConn, VError) then
  begin
    Writeln(ErrOutput, VERB_TEXT, ': ', VError);
    Exit(EXIT_FAIL);
  end;
  VSecrets := nil;
  try
    for var VPair in VConn do
      if LowerCase(VPair.JsonString.Value).Contains(KEY_SECRET) and (VPair.JsonValue is TJSONString) and
        (VPair.JsonValue.Value <> '') then
        VSecrets := VSecrets + [VPair.JsonValue.Value];
    try
      Result := DescribeSource(VInfo, VConn, VSources, VOptions.Server);
      if Result <> EXIT_OK then
        Exit;
      VOptions.Kind := VKind;
      VOptions.Server := PmScrub(VOptions.Server, VSecrets);
      VOptions.TablePrefix := FlagValue('--table-prefix');
      VOptions.Zone := FlagValue('--zone');
      if VOptions.Zone = '' then
        VOptions.Zone := TTimeZone.Local.ID;
      VOptions.StampUtc := DateToISO8601(TTimeZone.Local.ToUniversalTime(Now), True);
      VPlan := BuildModuleImport(VSources, VOptions);
      if VPlan.RefusalCode <> '' then
        Exit(Refused(VPlan.RefusalCode, VKind, VPlan.RefusalTable, VPlan.RefusalMessage));
      if not CheckTextSizes(VPlan, VSizes) then
        Exit(Refused(VPlan.RefusalCode, VKind, VPlan.RefusalTable, VPlan.RefusalMessage));
      Result := PlanOnRepo(pPath, VOptions, VPlan, VSizes, (HasFlag('--apply') or (VSelect <> '')) and not HasFlag('--dry-run'),
        pJson, VSelect);
    except
      on E: EFrChangeSetError do
      begin
        Writeln(ErrOutput, VERB_TEXT, ': --select: ', PmScrub(E.Message, VSecrets));
        Result := EXIT_REFUSED;
      end;
      on E: EPipeModError do
      begin
        Writeln(ErrOutput, PmRefusedLine(VKind, E));
        Result := if E.Code = E_NO_TABLE then EXIT_REFUSED else EXIT_FAIL;
      end;
      on E: Exception do
      begin
        Writeln(ErrOutput, VERB_TEXT, ': ', PmScrub(E.Message, VSecrets));
        Result := EXIT_FAIL;
      end;
    end;
  finally
    VConn.Free;
  end;
end;

end.
