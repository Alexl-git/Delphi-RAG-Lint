unit DRagLint.CLI.DataModule;

{ drag-lint 1.67 -- lane DATAMOD-1 (data-module tooling slice D1): the `datamodule` verb.

    drag-lint datamodule report <module> (--db <project.sqlite> | --project <x.dproj>) [--json]
    drag-lint datamodule list [--all] (--db <project.sqlite> | --project <x.dproj>) [--json]
    drag-lint datamodule split (<module> | --name <module>) --plan [--threshold N] (--db <project.sqlite> | --project <x.dproj>) [--json]

  <module> = the root object name (dmMain), the class (TdmMain) or the unit / .dfm base name (DmMain), of a data
  module or of a form. One page per module: its components by role, grouped by connection and transaction; per
  dataset the tables, persistent fields, SQL, update object, master source, .dfm events, the code calls on it
  (Open / Post / ApplyUpdates ...) and the .dfm properties that bind it; the consumers (units naming the module,
  .dfm files binding its components); its links to other modules; the data components nothing is seen to use; the
  DataSet assignments made in its own unit. The model: DRagLint.Charts.DataModule (read-only, nothing extracted).
  1.67 DATAMOD-2: with no .dfm of that name, a class or unit whose class fields are datasets (an ORM3 ViewModel) is
  reported as a code holder instead of refused; `list` prints one line of sizes per data module, biggest first
  (--all: also the forms holding a data component and the code holders).
  2.2 D05: split --plan proposes how to cut one data module into smaller modules (DRagLint.Refactor.DmSplit, the D04 plan
  engine): parts with their components, handlers, routines and the consumers to rewrite, the core that stays, and refusals.
  Plan only: it never writes a file.

  Parses its own flags (like site / sbom): DRagLint.CLI.ParseArgs returns before its flag loop for this verb and
  DRagLint.CLI.RunCommand dispatches here in one line. }

interface

/// <summary>Runs `drag-lint datamodule ...` from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = report or list written; 1 = no form, data module or code holder (a class / unit with no .dfm whose
/// field are datasets) of that name in the index, or the index cannot be read, or (split --plan) a plan was written but is
/// refused (single-part, shared-handler, cross-part-code, inherited-module, has-descendants (a class descends from the module class), not-a-datamodule); 2 = usage error (no sub-verb,
/// no target for report / split, a target for list, split without --plan or with a --threshold outside 0..1, no --db /
/// --project, no index for the project); 3 = unknown flag.</returns>
/// <remarks>
/// The report goes to stdout (text, or one JSON document with --json / --format json), errors to stderr.
/// split --plan prints the plan even when it is refused (the parts show why); exit 0 only for a plan that can be applied.
/// Read-only for the index. Not thread-safe; reads ParamStr.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.CLI.DataModule.Execute, DRagLint.CLI.DataModule.Fail, DRagLint.CLI.DataModule.ParseDmArgs, DRagLint.CLI.DataModule.Usage, DRagLint.CLI.HelpText.WriteVerbHelp, DRagLint.Core.CliError.CommandLineWantsJson, DRagLint.Core.CliError.WriteCliError, Writeln</para>
/// <para>Returns: CExitUnknownFlag; Usage(Error); CExitOk; Execute(Args); Fail(E.Message)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.CLI.DataModule.Execute"/>
/// <seealso cref="DRagLint.CLI.DataModule.Fail"/>
/// <seealso cref="DRagLint.CLI.DataModule.ParseDmArgs"/>
/// <seealso cref="DRagLint.CLI.DataModule.Usage"/>
/// <seealso cref="DRagLint.CLI.HelpText.WriteVerbHelp"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunDataModuleVerb: Integer;

implementation

uses
  System.SysUtils, System.JSON, System.Generics.Collections, System.Generics.Defaults,
  DRagLint.Core.CliError, DRagLint.Core.Interfaces,
  DRagLint.Index.Manifest, DRagLint.CLI.Common, DRagLint.CLI.HelpText,
  DRagLint.Charts.Index, DRagLint.Charts.DataModule, DRagLint.Query.DfmRefs, DRagLint.Refactor.DmSplit;

const
  CVerb = 'datamodule';
  CSubReport = 'report';
  CSubList = 'list';
  CSubSplit = 'split';
  CExitOk = 0;
  CExitFail = 1;
  CExitUsage = 2;
  CExitUnknownFlag = 3;
  CFirstArg = 2; // ParamStr(1) is the verb
  CUsage = 'usage: drag-lint datamodule report <module> | list [--all] | split (<module> | --name <module>) --plan [--threshold N] ' +
    '(--db <project.sqlite> | --project <x.dproj>) [--json]';
  CFormatJson = 'json';
  CNone = '(none)';

type
  TDmFlag = (dfDb, dfProject, dfJson, dfFormat, dfHelp, dfOutputEncoding, dfAll, dfName, dfPlan, dfThreshold);

const
  DM_FLAG_NAMES: array[TDmFlag] of string = ('--db', '--project', '--json', '--format', '--help', '--output-encoding',
    '--all', '--name', '--plan', '--threshold');
  DM_VALUE_FLAGS = [dfDb, dfProject, dfFormat, dfOutputEncoding, dfName, dfThreshold];

type
  TDmArgs = record
    Sub, Target, DbPath, Project, NameFlag, ThresholdText: string;
    AsJson, ShowHelp, All, Plan: Boolean;
  end;

function Usage(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, CVerb + ': ' + pWhy);
  Writeln(ErrOutput, CUsage);
  Result:= CExitUsage;
end;

function Fail(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ' + CVerb + ': ' + pWhy);
  Result:= CExitFail;
end;

function FlagOf(const pTok: string; out pFlag: TDmFlag): Boolean;
begin
  for var F: TDmFlag:= Low(TDmFlag) to High(TDmFlag) do
    if pTok = DM_FLAG_NAMES[F] then
    begin
      pFlag:= F;
      Exit(True);
    end;
  pFlag:= dfHelp;
  Result:= (pTok = '-h') or (pTok = '/?');
end;

function ParseDmArgs(out pArgs: TDmArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TDmArgs);
  pError:= '';
  pBadFlag:= '';
  var I: Integer:= CFirstArg;
  while I <= ParamCount do
  begin
    var Tok: string:= ParamStr(I);
    var Flag: TDmFlag;
    if FlagOf(Tok, Flag) then
    begin
      var Value: string:= '';
      if Flag in DM_VALUE_FLAGS then
      begin
        if (I + 1 > ParamCount) or ParamStr(I + 1).StartsWith('--') then
        begin
          pError:= Tok + ' needs a value';
          Exit(False);
        end;
        Inc(I);
        Value:= ParamStr(I);
      end;
      case Flag of
        dfDb: pArgs.DbPath:= ExpandFileName(Value);
        dfProject: pArgs.Project:= ExpandFileName(Value);
        dfJson: pArgs.AsJson:= True;
        dfFormat: pArgs.AsJson:= SameText(Value, CFormatJson);
        dfHelp: pArgs.ShowHelp:= True;
        dfOutputEncoding: ; { consumed by Run before the dispatch; accepted so it is not "unknown" }
        dfAll: pArgs.All:= True;
        dfName: pArgs.NameFlag:= Value;
        dfPlan: pArgs.Plan:= True;
        dfThreshold: pArgs.ThresholdText:= Value;
      end;
    end
    else if Tok.StartsWith('-') then
    begin
      pBadFlag:= Tok;
      pError:= 'Unknown argument: ' + Tok;
      Exit(False);
    end
    else if pArgs.Sub = '' then pArgs.Sub:= Tok
    else if pArgs.Target = '' then pArgs.Target:= Tok
    else
    begin
      pError:= 'one module per run, got a second: ' + Tok;
      Exit(False);
    end;
    Inc(I);
  end;
  Result:= True;
end;

{ --db, else the project index of --project (the manifest section that owns it, else the _D-RAG default) }
function ResolveDb(var pArgs: TDmArgs): Integer;
begin
  Result:= CExitOk;
  if pArgs.DbPath <> '' then Exit;
  var Manifest: TIndexManifest;
  try
    Manifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
  except
    on E: Exception do
      Manifest:= Default(TIndexManifest); { no manifest: the _D-RAG default below }
  end;
  var Claimants: TArray<string>;
  if ResolveOwnProjectDb(Manifest, pArgs.Project, pArgs.DbPath, Claimants) = pdmAmbiguous then
  begin
    ReportAmbiguousProject(CVerb, pArgs.Project, Claimants);
    Result:= CExitUsage;
  end;
end;

function JoinOrNone(const pItems: TArray<string>): string;
begin
  Result:= if Length(pItems) = 0 then CNone else string.Join(', ', pItems);
end;

function StrArray(const pItems: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var S: string in pItems do Result.Add(S);
end;

function BindingsJson(const pRows: TArray<TDfmBinding>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var B: TDfmBinding in pRows do Result.AddElement(DfmBindingJson(B));
end;

function ConsumersJson(const pRows: TArray<TDmConsumer>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var C: TDmConsumer in pRows do
  begin
    var O: TJSONObject:= TJSONObject.Create;
    O.AddPair('file', C.FilePath);
    O.AddPair('sites', TJSONNumber.Create(C.Sites));
    Result.AddElement(O);
  end;
end;

function GroupsJson(pReport: TDataModuleReport; pTransaction: Boolean): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var K: string in pReport.GroupKeys(pTransaction) do
  begin
    var O: TJSONObject:= TJSONObject.Create;
    O.AddPair('name', K);
    O.AddPair('external', TJSONBool.Create(K.Contains('.')));
    O.AddPair('members', StrArray(pReport.GroupMembers(K, pTransaction)));
    Result.AddElement(O);
  end;
end;

function ComponentJson(const pC: TDmComponent): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('name', pC.Obj.Name);
  Result.AddPair('class', pC.Obj.ClsName);
  Result.AddPair('role', DM_ROLE_NAMES[pC.Role]);
  Result.AddPair('line', TJSONNumber.Create(pC.Obj.Line));
  if pC.Connection <> '' then Result.AddPair('connection', pC.Connection);
  if pC.Transaction <> '' then Result.AddPair('transaction', pC.Transaction);
  if pC.Role = dmrDataset then
  begin
    Result.AddPair('tables', StrArray(pC.Tables));
    Result.AddPair('fields', TJSONNumber.Create(pC.FieldCount));
    Result.AddPair('sql', pC.SqlHead);
  end;
  if pC.UpdateObject <> '' then Result.AddPair('update_object', pC.UpdateObject);
  if pC.MasterSource <> '' then Result.AddPair('master_source', pC.MasterSource);
  var JEvents: TJSONArray:= TJSONArray.Create;
  for var E: TDmEvent in pC.Events do
  begin
    var O: TJSONObject:= TJSONObject.Create;
    O.AddPair('object', E.ObjectName);
    O.AddPair('event', E.EventName);
    O.AddPair('handler', E.Handler);
    JEvents.AddElement(O);
  end;
  Result.AddPair('events', JEvents);
  var JOps: TJSONArray:= TJSONArray.Create;
  for var Op: TDmCodeOp in pC.CodeOps do
  begin
    var O: TJSONObject:= TJSONObject.Create;
    O.AddPair('op', Op.Op);
    O.AddPair('receiver', Op.Receiver);
    O.AddPair('file', Op.FilePath);
    O.AddPair('line', TJSONNumber.Create(Op.Line));
    JOps.AddElement(O);
  end;
  Result.AddPair('code_ops', JOps);
  Result.AddPair('dfm_local', BindingsJson(pC.LocalBindings));
  Result.AddPair('dfm_inbound', BindingsJson(pC.InboundBindings));
  Result.AddPair('code_refs', TJSONNumber.Create(pC.CodeRefs));
  Result.AddPair('unused', TJSONBool.Create(pC.Unused));
end;

function ReportJson(pReport: TDataModuleReport): TJSONObject;
begin
  Result:= TJSONObject.Create;
  var JModule: TJSONObject:= TJSONObject.Create;
  JModule.AddPair('name', pReport.Dfm.RootName);
  JModule.AddPair('class', pReport.Dfm.RootClass);
  JModule.AddPair('data_module', TJSONBool.Create(pReport.IsDataModule));
  JModule.AddPair('kind', DM_KIND_NAMES[pReport.Kind]);
  JModule.AddPair('dfm', if pReport.Kind = dmkCode then '' else pReport.Dfm.Path);
  JModule.AddPair('unit', pReport.UnitPath);
  Result.AddPair('module', JModule);
  var JCounts: TJSONObject:= TJSONObject.Create;
  JCounts.AddPair('components', TJSONNumber.Create(Length(pReport.Components)));
  for var R: TDmRole:= Low(TDmRole) to High(TDmRole) do
    JCounts.AddPair(DM_ROLE_NAMES[R], TJSONNumber.Create(Length(pReport.OfRole(R))));
  JCounts.AddPair('consumer_units', TJSONNumber.Create(Length(pReport.CodeConsumers)));
  JCounts.AddPair('consumer_dfms', TJSONNumber.Create(Length(pReport.DfmConsumers)));
  JCounts.AddPair('links_out', TJSONNumber.Create(Length(pReport.LinksOut)));
  JCounts.AddPair('unused', TJSONNumber.Create(Length(pReport.UnusedComponents)));
  Result.AddPair('counts', JCounts);
  Result.AddPair('connections', GroupsJson(pReport, False));
  Result.AddPair('transactions', GroupsJson(pReport, True));
  var JComps: TJSONArray:= TJSONArray.Create;
  for var C: TDmComponent in pReport.Components do
    if C.Role <> dmrField then JComps.AddElement(ComponentJson(C));
  Result.AddPair('components', JComps);
  var JConsumers: TJSONObject:= TJSONObject.Create;
  JConsumers.AddPair('code', ConsumersJson(pReport.CodeConsumers));
  JConsumers.AddPair('dfm', ConsumersJson(pReport.DfmConsumers));
  Result.AddPair('consumers', JConsumers);
  Result.AddPair('links_out', BindingsJson(pReport.LinksOut));
  var JUnused: TJSONArray:= TJSONArray.Create;
  for var C: TDmComponent in pReport.UnusedComponents do JUnused.Add(C.Obj.Name);
  Result.AddPair('unused', JUnused);
  var JCode: TJSONArray:= TJSONArray.Create;
  for var B: TDmCodeBinding in pReport.CodeBindings do
  begin
    var O: TJSONObject:= TJSONObject.Create;
    O.AddPair('target', B.Target);
    O.AddPair('source', B.Source);
    O.AddPair('line', TJSONNumber.Create(B.Line));
    JCode.AddElement(O);
  end;
  Result.AddPair('code_bindings', JCode);
end;

procedure WriteGroups(pReport: TDataModuleReport; pTransaction: Boolean);
begin
  var Keys: TArray<string>:= pReport.GroupKeys(pTransaction);
  Writeln(Format('  %s: %d', [if pTransaction then 'transactions' else 'connections', Length(Keys)]));
  for var K: string in Keys do
    Writeln(Format('    %s%s -> %s', [K, if K.Contains('.') then ' [other module]' else '',
      JoinOrNone(pReport.GroupMembers(K, pTransaction))]));
end;

procedure WriteDataset(const pC: TDmComponent);
begin
  Writeln(Format('    %s (%s)  line %d  fields %d  tables %s', [pC.Obj.Name, pC.Obj.ClsName, pC.Obj.Line, pC.FieldCount,
    JoinOrNone(pC.Tables)]));
  if pC.SqlHead <> '' then Writeln('      sql: ' + pC.SqlHead);
  if pC.UpdateObject <> '' then Writeln('      update object: ' + pC.UpdateObject);
  if pC.MasterSource <> '' then Writeln('      master source: ' + pC.MasterSource);
  for var E: TDmEvent in pC.Events do
    Writeln(Format('      event: %s.%s = %s', [E.ObjectName, E.EventName, E.Handler]));
  for var Op: TDmCodeOp in pC.CodeOps do
    Writeln(Format('      code: %s.%s  %s:%d', [Op.Receiver, Op.Op, Op.FilePath, Op.Line]));
  for var B: TDfmBinding in pC.LocalBindings + pC.InboundBindings do
    Writeln(Format('      dfm: %s.%s = %s  %s:%d', [B.ObjectName, B.PropName, B.ValueText, B.FilePath, B.Line]));
end;

procedure WriteReport(pReport: TDataModuleReport);
begin
  var Dfm:= pReport.Dfm;
  Writeln(Format('%s %s (%s)  %s', [DM_KIND_NAMES[pReport.Kind], Dfm.RootClass, Dfm.RootName, Dfm.Path]));
  if pReport.Kind = dmkCode then
    Writeln('  no .dfm: the data fields of its class(es), read from code; consumers = units that use it');
  Writeln(Format('  components: %d (datasets %d, data sources %d, fields %d, connections %d, transactions %d, ' +
    'update objects %d, other %d)', [Length(pReport.Components), Length(pReport.OfRole(dmrDataset)),
    Length(pReport.OfRole(dmrDataSource)), Length(pReport.OfRole(dmrField)), Length(pReport.OfRole(dmrConnection)),
    Length(pReport.OfRole(dmrTransaction)), Length(pReport.OfRole(dmrUpdate)), Length(pReport.OfRole(dmrOther))]));
  WriteGroups(pReport, False);
  WriteGroups(pReport, True);
  var Datasets: TArray<TDmComponent>:= pReport.OfRole(dmrDataset);
  Writeln(Format('  datasets: %d', [Length(Datasets)]));
  for var C: TDmComponent in Datasets do WriteDataset(C);
  Writeln(Format('  consumers: %d unit(s) in code, %d .dfm file(s)', [Length(pReport.CodeConsumers),
    Length(pReport.DfmConsumers)]));
  for var C: TDmConsumer in pReport.CodeConsumers do Writeln(Format('    code %s  (%d line(s))', [C.FilePath, C.Sites]));
  for var C: TDmConsumer in pReport.DfmConsumers do Writeln(Format('    dfm  %s  (%d binding(s))', [C.FilePath, C.Sites]));
  Writeln(Format('  links to other modules: %d', [Length(pReport.LinksOut)]));
  for var B: TDfmBinding in pReport.LinksOut do
    Writeln(Format('    %s.%s = %s  line %d', [B.ObjectName, B.PropName, B.ValueText, B.Line]));
  var Unused: TArray<TDmComponent>:= pReport.UnusedComponents;
  Writeln(Format('  unused (no code reference, no .dfm binding, no string literal): %d', [Length(Unused)]));
  for var C: TDmComponent in Unused do Writeln(Format('    %s (%s)  line %d', [C.Obj.Name, C.Obj.ClsName, C.Obj.Line]));
  if Length(pReport.CodeBindings) > 0 then
  begin
    Writeln(Format('  DataSet assigned in code: %d', [Length(pReport.CodeBindings)]));
    for var B: TDmCodeBinding in pReport.CodeBindings do
      Writeln(Format('    %s.DataSet := %s  %s:%d', [B.Target, B.Source, pReport.UnitPath, B.Line]));
  end;
end;

{ The --threshold text as a number from 0 to 1 ('.' as the decimal point, whatever the locale); False when it is neither. }
function ParseThreshold(const pText: string; out pValue: Double): Boolean;
begin
  Result:= TryStrToFloat(pText, pValue, TFormatSettings.Invariant) and (pValue >= 0) and (pValue <= 1);
end;

{ '' when the arguments name a sub-verb, a module (report, split) and an index; else the usage message }
function ArgsProblem(var pArgs: TDmArgs): string;
begin
  var IsList: Boolean:= SameText(pArgs.Sub, CSubList);
  var IsSplit: Boolean:= SameText(pArgs.Sub, CSubSplit);
  if pArgs.NameFlag <> '' then
    if pArgs.Target <> '' then Exit('one module per run: both ' + pArgs.Target + ' and --name ' + pArgs.NameFlag)
    else pArgs.Target:= pArgs.NameFlag;
  var Threshold: Double:= 0;
  if not (SameText(pArgs.Sub, CSubReport) or IsList or IsSplit) then
    Result:= if pArgs.Sub = '' then 'give a sub-verb: report, list or split'
      else 'unknown sub-verb "' + pArgs.Sub + '"; use report, list or split'
  else if (not IsList) and (pArgs.Target = '') then Result:= 'give the module: root name, class or unit name'
  else if IsList and (pArgs.Target <> '') then Result:= 'list takes no module, got ' + pArgs.Target
  else if (not IsSplit) and (pArgs.Plan or (pArgs.ThresholdText <> '')) then Result:= '--plan and --threshold belong to split'
  else if IsSplit and not pArgs.Plan then Result:= 'split needs --plan (it only proposes the split; nothing is applied)'
  else if IsSplit and (pArgs.ThresholdText <> '') and not ParseThreshold(pArgs.ThresholdText, Threshold) then
    Result:= '--threshold must be a number from 0 to 1, got ' + pArgs.ThresholdText
  else if (pArgs.DbPath = '') and (pArgs.Project = '') then Result:= 'give --db <project.sqlite> or --project <x.dproj>'
  else Result:= '';
end;

{ The data components of a report (datasets, data sources, connections, transactions, update objects). }
function DataComponentCount(pReport: TDataModuleReport): Integer;
begin
  Result:= 0;
  for var C: TDmComponent in pReport.Components do
    if C.IsDataComponent then Inc(Result);
end;

{ `datamodule list`: every data module (with --all also the forms holding a data component and the code holders),
  biggest first. }
function RunList(pIndex: TChartsIndex; const pArgs: TDmArgs): Integer;
begin
  var Model: TDataModuleModel:= TDataModuleModel.Create(pIndex);
  var Reports: TObjectList<TDataModuleReport>:= TObjectList<TDataModuleReport>.Create(True);
  try
    var Ids: TArray<Integer>:= Model.DfmFileIds(True);
    if pArgs.All then Ids:= Ids + Model.DfmFileIds(False);
    Model.Prime(Ids);
    for var Id: Integer in Ids do
    begin
      var R: TDataModuleReport:= Model.Build(Id);
      if R = nil then Continue;
      if (R.Kind = dmkForm) and (DataComponentCount(R) = 0) then R.Free
      else Reports.Add(R);
    end;
    if pArgs.All then
      for var P: string in Model.CodeHolderUnits do
      begin
        var R: TDataModuleReport:= Model.BuildCode(P);
        if R <> nil then Reports.Add(R);
      end;
    Reports.Sort(TComparer<TDataModuleReport>.Construct(
      function(const L, R: TDataModuleReport): Integer
      begin
        Result:= Length(R.Components) - Length(L.Components);
        if Result = 0 then Result:= CompareText(L.Dfm.RootName, R.Dfm.RootName);
      end));
    if pArgs.AsJson then
    begin
      var J: TJSONObject:= TJSONObject.Create;
      try
        J.AddPair('count', TJSONNumber.Create(Reports.Count));
        var JMods: TJSONArray:= TJSONArray.Create;
        J.AddPair('modules', JMods);
        for var R: TDataModuleReport in Reports do
        begin
          var O: TJSONObject:= TJSONObject.Create;
          O.AddPair('name', R.Dfm.RootName);
          O.AddPair('class', R.Dfm.RootClass);
          O.AddPair('kind', DM_KIND_NAMES[R.Kind]);
          O.AddPair('dfm', if R.Kind = dmkCode then '' else R.Dfm.Path);
          O.AddPair('unit', R.UnitPath);
          O.AddPair('components', TJSONNumber.Create(Length(R.Components)));
          O.AddPair('datasets', TJSONNumber.Create(Length(R.OfRole(dmrDataset))));
          O.AddPair('datasources', TJSONNumber.Create(Length(R.OfRole(dmrDataSource))));
          O.AddPair('fields', TJSONNumber.Create(Length(R.OfRole(dmrField))));
          O.AddPair('connections', TJSONNumber.Create(Length(R.OfRole(dmrConnection))));
          O.AddPair('transactions', TJSONNumber.Create(Length(R.OfRole(dmrTransaction))));
          O.AddPair('updates', TJSONNumber.Create(Length(R.OfRole(dmrUpdate))));
          O.AddPair('others', TJSONNumber.Create(Length(R.OfRole(dmrOther))));
          O.AddPair('consumer_units', TJSONNumber.Create(Length(R.CodeConsumers)));
          O.AddPair('consumer_dfms', TJSONNumber.Create(Length(R.DfmConsumers)));
          O.AddPair('links_out', TJSONNumber.Create(Length(R.LinksOut)));
          O.AddPair('unused', TJSONNumber.Create(Length(R.UnusedComponents)));
          JMods.AddElement(O);
        end;
        Writeln(J.Format(2));
      finally
        J.Free;
      end;
    end
    else
    begin
      Writeln(Format('%s: %d, biggest first  (%s)', [if pArgs.All then 'data holders' else 'data modules', Reports.Count,
        pArgs.DbPath]));
      for var R: TDataModuleReport in Reports do
        Writeln(Format('  %s  [%s] %s  components %d  datasets %d  sources %d  fields %d  connections %d  ' +
          'transactions %d  updates %d  consumers %d unit(s) %d .dfm  links out %d  unused %d  %s',
          [R.Dfm.RootName, DM_KIND_NAMES[R.Kind], R.Dfm.RootClass, Length(R.Components), Length(R.OfRole(dmrDataset)),
          Length(R.OfRole(dmrDataSource)), Length(R.OfRole(dmrField)), Length(R.OfRole(dmrConnection)),
          Length(R.OfRole(dmrTransaction)), Length(R.OfRole(dmrUpdate)), Length(R.CodeConsumers), Length(R.DfmConsumers),
          Length(R.LinksOut), Length(R.UnusedComponents), R.Dfm.Path]));
    end;
    Result:= CExitOk;
  finally
    Reports.Free;
    Model.Free;
  end;
end;

function PartJson(const pPart: TDmSplitPart): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('index', TJSONNumber.Create(pPart.Index));
  Result.AddPair('name', pPart.Name);
  Result.AddPair('components', StrArray(pPart.Components));
  Result.AddPair('consumers', StrArray(pPart.Consumers));
  Result.AddPair('handlers', StrArray(pPart.Handlers));
  Result.AddPair('routines', StrArray(pPart.Routines));
end;

function RefusalJson(const pRefusal: TDmSplitRefusal): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('code', pRefusal.Code);
  Result.AddPair('subject', pRefusal.Subject);
  Result.AddPair('line', TJSONNumber.Create(pRefusal.Line));
  Result.AddPair('detail', pRefusal.Detail);
end;

{ The plan as one document: module, class, unit, threshold, ok, core, core_code, parts[], refusals[]. }
function PlanJson(const pPlan: TDmSplitPlan): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('module', pPlan.Module);
  Result.AddPair('class', pPlan.ModuleClass);
  Result.AddPair('unit', pPlan.UnitPath);
  Result.AddPair('threshold', TJSONNumber.Create(pPlan.Threshold));
  Result.AddPair('ok', TJSONBool.Create(pPlan.Ok));
  Result.AddPair('core', StrArray(pPlan.Core));
  Result.AddPair('core_code', StrArray(pPlan.CoreCode));
  var JParts: TJSONArray:= TJSONArray.Create;
  Result.AddPair('parts', JParts);
  for var P: TDmSplitPart in pPlan.Parts do JParts.AddElement(PartJson(P));
  var JRefusals: TJSONArray:= TJSONArray.Create;
  Result.AddPair('refusals', JRefusals);
  for var R: TDmSplitRefusal in pPlan.Refusals do JRefusals.AddElement(RefusalJson(R));
end;

{ stderr: nothing in the index answers to the module name; the exit code of report and split }
function NoSuchModule(const pArgs: TDmArgs): Integer;
begin
  Writeln(ErrOutput, Format('%s: no form, data module or class / unit owning a dataset named "%s" in %s ' +
    '(root name, class or unit name)', [CVerb, pArgs.Target, pArgs.DbPath]));
  Result:= CExitFail;
end;

{ datamodule split <module> --plan: the D04 plan of one module; written even when refused. 0 = a plan that can be
  applied, 1 = a refused plan or no such module. }
function RunSplit(pIndex: TChartsIndex; const pArgs: TDmArgs): Integer;
begin
  var Report: TDataModuleReport:= BuildDataModuleReport(pIndex, pArgs.Target);
  if Report = nil then Exit(NoSuchModule(pArgs));
  try
    var Threshold: Double:= DMSPLIT_DEFAULT_THRESHOLD;
    if pArgs.ThresholdText <> '' then ParseThreshold(pArgs.ThresholdText, Threshold); { ArgsProblem proved it parses }
    var Plan: TDmSplitPlan:= DmSplitPlan(DmSplitInputOf(pIndex, Report), Threshold);
    if pArgs.AsJson then
    begin
      var J: TJSONObject:= PlanJson(Plan);
      try
        Writeln(J.Format(2));
      finally
        J.Free;
      end;
    end
    else Write(Plan.ToText.Replace(#10, sLineBreak));
    Result:= if Plan.Ok then CExitOk else CExitFail;
  finally
    Report.Free;
  end;
end;

{ datamodule report <module>`: the page of one module, text or JSON. }
function RunReport(pIndex: TChartsIndex; const pArgs: TDmArgs): Integer;
begin
  var Report: TDataModuleReport:= BuildDataModuleReport(pIndex, pArgs.Target);
  if Report = nil then Exit(NoSuchModule(pArgs));
  try
    if pArgs.AsJson then
    begin
      var J: TJSONObject:= ReportJson(Report);
      try
        Writeln(J.Format(2));
      finally
        J.Free;
      end;
    end
    else WriteReport(Report);
  finally
    Report.Free;
  end;
  Result:= CExitOk;
end;

function Execute(var pArgs: TDmArgs): Integer;
begin
  var Problem: string:= ArgsProblem(pArgs);
  if Problem <> '' then Exit(Usage(Problem));
  Result:= ResolveDb(pArgs);
  if Result <> CExitOk then Exit;
  if not FileExists(pArgs.DbPath) then
    Exit(Usage('no index at ' + pArgs.DbPath + (if pArgs.Project <> '' then ' -- run: drag-lint index --project ' +
      pArgs.Project + ', or pass --db' else '')));
  var RoOk: Boolean;
  var Store: ISymbolStore:= OpenReadOnlyStore(pArgs.DbPath, RoOk);
  if (not RoOk) or (Store = nil) then Exit(Fail('cannot read the index ' + pArgs.DbPath + ' (stale schema? reindex it)'));
  Store:= nil; { the check above is all it was opened for; the model reads through its own handle }
  var Idx: TChartsIndex:= TChartsIndex.Create(pArgs.DbPath);
  try
    if SameText(pArgs.Sub, CSubList) then Result:= RunList(Idx, pArgs)
    else if SameText(pArgs.Sub, CSubSplit) then Result:= RunSplit(Idx, pArgs)
    else Result:= RunReport(Idx, pArgs);
  finally
    Idx.Free;
  end;
end;

function RunDataModuleVerb: Integer;
begin
  var Args: TDmArgs;
  var Error, BadFlag: string;
  if not ParseDmArgs(Args, Error, BadFlag) then
  begin
    if BadFlag <> '' then
    begin
      WriteCliError(CLI_ERR_UNKNOWN_FLAG, Error, CommandLineWantsJson, 'flag', BadFlag);
      Exit(CExitUnknownFlag);
    end;
    Exit(Usage(Error));
  end;
  if Args.ShowHelp then
  begin
    if not WriteVerbHelp(CVerb) then Writeln(CUsage);
    Exit(CExitOk);
  end;
  try
    Result:= Execute(Args);
  except
    on E: Exception do Result:= Fail(E.Message);
  end;
end;

end.
