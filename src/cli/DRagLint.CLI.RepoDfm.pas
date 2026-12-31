unit DRagLint.CLI.RepoDfm;

{ drag-lint 1.54 -- lane TT-DFMREAD: `repo read-dfm`, the DFM -> field repository change set (design
  2026-11-22-field-repository-v2-design.md sections 3 and 9). DRagLint.CLI.Repo resolves the repository path and
  dispatches here in ONE line; the flags are read from the command line (ParseArgs only has to accept them). The DFMs
  and their units are only READ. }

interface

/// <summary>True for the sub-verb this unit runs: read-dfm.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoDfmVerb handles it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.IsLaneSub (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_READ_DFM)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoDfmSub(const pSub: string): Boolean;

/// <summary>Runs `repo read-dfm (--dfm FILE[;...] | --project-dfms --db INDEX) [--dataset NAME] [--charset CS] --direction dfm-to-repo
/// [--apply | --select FILE]`. --project-dfms (1.67 TT-1, spec S2) reads every DFM the project index holds.</summary>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: one JSON object (datasets, totals, changeSet, warnings, applied) instead of text. With
/// --dataset a dataset also has its persistent fields and the repository's fields of its table (the IDE's field
/// selection reads them).</param>
/// <returns>0 = ok (a dry run included); 1 = a missing repository, a failed read or apply; 2 = a usage error: no --dfm,
/// --dfm and --project-dfms together, --project-dfms without --db, --direction missing or not dfm-to-repo, a bad
/// --select file (nothing is applied).</returns>
/// <remarks>
/// The default is a DRY RUN: no byte of the repository changes. --apply writes the checked changes, --select
/// exactly the ids its file names; --dry-run wins over both.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoDfm.ReadOnRepo, DRagLint.CLI.RepoDfm.ReadOptions, Writeln</para>
/// <para>Returns: EXIT_USAGE; if VError = '' then EXIT_OK; if E is EFrChangeSetError then EXIT_USAGE</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.RepoDfm.ReadOnRepo"/>
/// <seealso cref="DRagLint.CLI.RepoDfm.ReadOptions"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoDfmVerb(const pPath: string; pJson: Boolean): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.Storage.FileMembership,
  DRagLint.FieldRepo.Kinds,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.DfmReadSelection,
  DRagLint.FieldRepo.DfmRead,
  DRagLint.FieldRepo.DfmReadLinks,
  DRagLint.FieldRepo.DfmReadPlan,
  DRagLint.FieldRepo.ConnCharset,
  DRagLint.CLI.RepoDfmWrite; { DfmOwnFireDacQueries }

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SUB_READ_DFM = 'read-dfm';
  DRY_RUN_LINE = 'dry run: nothing written (add --apply, or --select <file>, to write)';
  FLAG_PROJECT_DFMS = '--project-dfms';
  FLAG_CHARSET = '--charset';
  { Every DFM file of a project index (1.67 TT-1, spec S2): a file that has DFM objects. }
  SQL_PROJECT_DFMS = 'SELECT f.path FROM files f WHERE EXISTS (SELECT 1 FROM dfm_objects o WHERE o.file_id = f.id) ' +
    'ORDER BY f.path';

type
  TRunOptions = record
    Files: TArray<string>;
    Dataset: string;
    Charset: string; // --charset: character set of the connection (2.14)
    SelectFile: string;
    Write: Boolean;
    Json: Boolean;
  end;

  TTotals = record
    Unresolved: Integer;
    Homes: Integer;       // datasets read into a dataset home (schema 9)
    HomeFields: Integer;
    Unattributed: Integer;
    BodyOk: Integer;
    BodyBlocked: Integer;
    BodyNone: Integer;
    Counts: TDfmrKindCounts;
    Joins: Integer;       // join datasets
    JoinCalc: Integer;    // calc / internal-calc fields of joins with a table
    JoinLookup: Integer;
    JoinData: Integer;
    JoinWithout: Integer; // fields of joins without a table
    Links: array[TDfmrLinkKind] of Integer; // datasets whose source came through a link of that kind first
    LinkTotal: Integer;
    LinkFailed: Integer;  // datasets with a link that gives no source
    procedure Add(const pReport: TDfmrDatasetReport);
  end;

function CommandLineFlag(const pFlag: string): Boolean;
var
  VI: Integer;
begin
  Result := False;
  for VI := 1 to ParamCount do
    if SameText(ParamStr(VI), pFlag) then
      Exit(True);
end;

function CommandLineValue(const pFlag: string): string;
var
  VI: Integer;
begin
  Result := '';
  for VI := 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), pFlag) then
      Exit(ParamStr(VI + 1));
end;

function IsRepoDfmSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_READ_DFM);
end;

procedure TTotals.Add(const pReport: TDfmrDatasetReport);
var
  VKind: TFrFieldKind;
  VRef: TDfmrFieldRef;
  VLink: TDfmrLinkKind;
begin
  for VLink := Low(TDfmrLinkKind) to High(TDfmrLinkKind) do
    if SameText(pReport.LinkKind, DfmrLinkKindName(VLink)) then
    begin
      Inc(Links[VLink]);
      Inc(LinkTotal);
    end;
  if pReport.LinkFailed then
    Inc(LinkFailed);
  if (pReport.TableName = '') and (Length(pReport.JoinTables) = 0) then
    Inc(Unresolved);
  if pReport.Home <> '' then
  begin
    Inc(Homes);
    Inc(HomeFields, Length(pReport.Fields));
  end;
  if Length(pReport.JoinTables) > 0 then
  begin
    Inc(Joins);
    Inc(JoinWithout, Length(pReport.NoTable));
    for VRef in pReport.Fields do
      if VRef.TableName <> '' then
        case VRef.Kind of
          frkData: Inc(JoinData);
          frkLookup: Inc(JoinLookup);
          frkCalc, frkInternalCalc: Inc(JoinCalc);
        end;
  end;
  Inc(Unattributed, Length(pReport.Unattributed));
  Inc(BodyOk, pReport.BodyOk);
  Inc(BodyBlocked, pReport.BodyBlocked);
  Inc(BodyNone, pReport.BodyNone);
  for VKind := Low(TFrFieldKind) to High(TFrFieldKind) do
    Inc(Counts[VKind], pReport.Counts[VKind]);
end;

{ `12 data, 2 calc, ...` without the graphical kind: a DFM has no such field. }
function CountsText(const pCounts: TDfmrKindCounts): string;
var
  VKind: TFrFieldKind;
begin
  Result := '';
  for VKind := frkData to frkAggregate do
    Result := Result + (if VKind = frkData then '' else ', ') + IntToStr(pCounts[VKind]) + ' ' + FrKindName(VKind);
end;

function TotalsOf(const pPlan: TDfmrPlan): TTotals;
var
  VReport: TDfmrDatasetReport;
begin
  Result := Default(TTotals);
  for VReport in pPlan.Datasets do
    Result.Add(VReport);
end;

{ `ORDERS`, `JOIN ORDERS TOOLS` or `UNRESOLVED (why)`. }
function SourceText(const pReport: TDfmrDatasetReport): string;
begin
  if pReport.Home <> '' then
    Result := 'HOME ' + pReport.Home + (if pReport.LinkedFrom = '' then '' else ' (linked from ' + pReport.LinkedFrom + ')')
  else if pReport.TableName <> '' then
    Result := pReport.TableName
  else if Length(pReport.JoinTables) > 0 then
    Result := 'JOIN ' + string.Join(' ', pReport.JoinTables)
  else
    Result := 'UNRESOLVED (' + pReport.Unresolved + ')';
  if pReport.Via <> '' then
    Result := Result + ' (via ' + pReport.Via + ')';
end;

{ `links: N datasets got a source: AttachedTo 2, ...; M unresolved`; '' when no dataset has a link. }
function LinksText(const pTotals: TTotals): string;
var
  VLink: TDfmrLinkKind;
begin
  Result := '';
  if pTotals.LinkTotal + pTotals.LinkFailed = 0 then
    Exit;
  for VLink := Low(TDfmrLinkKind) to High(TDfmrLinkKind) do
    if pTotals.Links[VLink] > 0 then
      Result := Result + (if Result = '' then '' else ', ') + DfmrLinkKindName(VLink) + ' ' + IntToStr(pTotals.Links[VLink]);
  Result := Format('links: %d datasets got a source: %s; %d unresolved', [pTotals.LinkTotal,
    if Result = '' then 'none' else Result, pTotals.LinkFailed]);
end;

procedure PrintText(const pPlan: TDfmrPlan);
var
  VReport: TDfmrDatasetReport;
  VTotals: TTotals;
  VLine: string;
  VWhy: TDfmrPair;
begin
  for VReport in pPlan.Datasets do
  begin
    Writeln('dataset ', VReport.DfmName, ' ', VReport.Dataset, ' (', VReport.DatasetClass, ') -> ', SourceText(VReport), ': ',
      CountsText(VReport.Counts));
    if Length(VReport.Unattributed) > 0 then
      Writeln('  no table column: ', string.Join(', ', VReport.Unattributed));
    for VWhy in VReport.NoTable do
      Writeln('  no table: ', VWhy.Name, ': ', VWhy.Value);
  end;
  VTotals := TotalsOf(pPlan);
  Writeln(Format('total %d datasets, %d unresolved; %s; %d without a table column', [Length(pPlan.Datasets), VTotals.Unresolved,
    CountsText(VTotals.Counts), VTotals.Unattributed]));
  Writeln(Format('calc bodies: %d read, %d blocked, %d none', [VTotals.BodyOk, VTotals.BodyBlocked, VTotals.BodyNone]));
  if VTotals.Homes > 0 then
    Writeln(Format('dataset homes: %d datasets with no table, %d fields', [VTotals.Homes, VTotals.HomeFields]));
  if VTotals.Joins > 0 then
    Writeln(Format('joins: %d datasets; %d calc, %d lookup, %d data fields with a table; %d without', [VTotals.Joins,
      VTotals.JoinCalc, VTotals.JoinLookup, VTotals.JoinData, VTotals.JoinWithout]));
  if pPlan.CrossTable.Placed + pPlan.CrossTable.Unresolved + pPlan.CrossTable.Offered > 0 then
    Writeln(Format('cross-table calc: %d placed, %d unresolved; %d inputs; relations: %d FK used, %d offered',
      [pPlan.CrossTable.Placed, pPlan.CrossTable.Unresolved, pPlan.CrossTable.Inputs, pPlan.CrossTable.FkUsed,
      pPlan.CrossTable.Offered]));
  if LinksText(VTotals) <> '' then
    Writeln(LinksText(VTotals));
  for VLine in RenderChangeSetText(pPlan.ChangeSet) do
    Writeln(VLine);
  for VLine in pPlan.Warnings do
    Writeln('warning: ', VLine);
end;

function CountsJson(const pCounts: TDfmrKindCounts): TJSONObject;
var
  VKind: TFrFieldKind;
begin
  Result := TJSONObject.Create;
  for VKind := frkData to frkAggregate do
    Result.AddPair(FrKindName(VKind), TJSONNumber.Create(pCounts[VKind]));
end;

function StringsJson(const pLines: TArray<string>): TJSONArray;
var
  VLine: string;
begin
  Result := TJSONArray.Create;
  for VLine in pLines do
    Result.Add(VLine);
end;

function PersistentJson(const pReport: TDfmrDatasetReport): TJSONArray;
var
  VRef: TDfmrFieldRef;
  VItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for VRef in pReport.Fields do
  begin
    VItem := TJSONObject.Create;
    Result.AddElement(VItem);
    VItem.AddPair('field', VRef.FieldName);
    VItem.AddPair('component', VRef.CompName);
    VItem.AddPair('class', VRef.FieldClass);
    VItem.AddPair('kind', FrKindName(VRef.Kind));
    VItem.AddPair('table', VRef.TableName);
    VItem.AddPair('column', VRef.Column);
  end;
end;

function TableFieldsJson(const pFields: TArray<TFrSelectionField>): TJSONArray;
var
  VField: TFrSelectionField;
  VItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for VField in pFields do
  begin
    VItem := TJSONObject.Create;
    Result.AddElement(VItem);
    VItem.AddPair('field', VField.Name);
    VItem.AddPair('kind', FrKindName(VField.Kind));
    VItem.AddPair('sourceKey', VField.SourceKey);
    VItem.AddPair('body', VField.Body);
  end;
end;

function NoTableJson(const pWhy: TArray<TDfmrPair>): TJSONArray;
var
  VPair: TDfmrPair;
  VItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for VPair in pWhy do
  begin
    VItem := TJSONObject.Create;
    Result.AddElement(VItem);
    VItem.AddPair('field', VPair.Name);
    VItem.AddPair('why', VPair.Value);
  end;
end;

{ pRepo = nil: without the field lists. }
function DatasetsJson(const pPlan: TDfmrPlan; pRepo: TFDConnection): TJSONArray;
var
  VReport: TDfmrDatasetReport;
  VItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for VReport in pPlan.Datasets do
  begin
    VItem := TJSONObject.Create;
    Result.AddElement(VItem);
    VItem.AddPair('dfm', VReport.DfmName);
    VItem.AddPair('dataset', VReport.Dataset);
    VItem.AddPair('class', VReport.DatasetClass);
    VItem.AddPair('table', VReport.TableName);
    VItem.AddPair('unresolved', VReport.Unresolved);
    VItem.AddPair('fields', CountsJson(VReport.Counts));
    VItem.AddPair('noColumn', StringsJson(VReport.Unattributed));
    VItem.AddPair('join', StringsJson(VReport.JoinTables));
    VItem.AddPair('noTable', NoTableJson(VReport.NoTable));
    VItem.AddPair('via', VReport.Via);
    VItem.AddPair('home', VReport.Home);
    VItem.AddPair('linkedFrom', VReport.LinkedFrom);
    if pRepo = nil then
      Continue;
    VItem.AddPair('persistent', PersistentJson(VReport));
    VItem.AddPair('tableFields', TableFieldsJson(TableFieldsOf(pRepo, VReport.TableName)));
  end;
end;

function TotalsJson(const pPlan: TDfmrPlan): TJSONObject;
var
  VTotals: TTotals;
  VJoins, VCross, VLinks: TJSONObject;
  VLink: TDfmrLinkKind;
begin
  VTotals := TotalsOf(pPlan);
  Result := TJSONObject.Create;
  Result.AddPair('datasets', TJSONNumber.Create(Length(pPlan.Datasets)));
  Result.AddPair('unresolved', TJSONNumber.Create(VTotals.Unresolved));
  Result.AddPair('homes', TJSONNumber.Create(VTotals.Homes));
  Result.AddPair('fields', CountsJson(VTotals.Counts));
  Result.AddPair('noColumn', TJSONNumber.Create(VTotals.Unattributed));
  Result.AddPair('bodiesRead', TJSONNumber.Create(VTotals.BodyOk));
  Result.AddPair('bodiesBlocked', TJSONNumber.Create(VTotals.BodyBlocked));
  Result.AddPair('bodiesNone', TJSONNumber.Create(VTotals.BodyNone));
  VJoins := TJSONObject.Create;
  Result.AddPair('joins', VJoins);
  VJoins.AddPair('datasets', TJSONNumber.Create(VTotals.Joins));
  VJoins.AddPair('calc', TJSONNumber.Create(VTotals.JoinCalc));
  VJoins.AddPair('lookup', TJSONNumber.Create(VTotals.JoinLookup));
  VJoins.AddPair('data', TJSONNumber.Create(VTotals.JoinData));
  VJoins.AddPair('without', TJSONNumber.Create(VTotals.JoinWithout));
  VCross := TJSONObject.Create;
  Result.AddPair('crossTable', VCross);
  VCross.AddPair('placed', TJSONNumber.Create(pPlan.CrossTable.Placed));
  VCross.AddPair('unresolved', TJSONNumber.Create(pPlan.CrossTable.Unresolved));
  VCross.AddPair('inputs', TJSONNumber.Create(pPlan.CrossTable.Inputs));
  VCross.AddPair('fkUsed', TJSONNumber.Create(pPlan.CrossTable.FkUsed));
  VCross.AddPair('offered', TJSONNumber.Create(pPlan.CrossTable.Offered));
  VLinks := TJSONObject.Create;
  Result.AddPair('links', VLinks);
  for VLink := Low(TDfmrLinkKind) to High(TDfmrLinkKind) do
    VLinks.AddPair(DfmrLinkKindName(VLink), TJSONNumber.Create(VTotals.Links[VLink]));
  VLinks.AddPair('total', TJSONNumber.Create(VTotals.LinkTotal));
  VLinks.AddPair('unresolved', TJSONNumber.Create(VTotals.LinkFailed));
end;

procedure PrintJson(const pPlan: TDfmrPlan; pRepo: TFDConnection; pApplied: Integer);
var
  VRoot: TJSONObject;
begin
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('datasets', DatasetsJson(pPlan, pRepo));
    VRoot.AddPair('totals', TotalsJson(pPlan));
    VRoot.AddPair('changeSet', TJSONObject.ParseJSONValue(RenderChangeSetJson(pPlan.ChangeSet)));
    VRoot.AddPair('warnings', StringsJson(pPlan.Warnings));
    VRoot.AddPair('applied', TJSONNumber.Create(pApplied));
    if pPlan.Unreadable <> nil then
      VRoot.AddPair('unreadable', StringsJson(pPlan.Unreadable));
    Writeln(VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

function ChosenChanges(const pSet: TFrChangeSet; const pSelectFile: string): TArray<TFrChange>;
var
  VChange: TFrChange;
begin
  if pSelectFile <> '' then
    Exit(SelectChanges(pSet, TSourceFile.ReadAllLines(pSelectFile)));
  Result := nil;
  for VChange in pSet.Changes do
    if VChange.Checked and (VChange.Blocked = '') then
      Result := Result + [VChange];
end;

{ False when a form could not be read; each of them is named on stderr, the others are read. }
function ReadOnRepo(const pPath: string; const pOptions: TRunOptions): Boolean;
var
  VRepo: TFDConnection;
  VPlan: TDfmrPlan;
  VLog: TArray<string>;
  VLine: string;
begin
  VLog := nil;
  VRepo := OpenRepository(pPath, not pOptions.Write);
  try
    VPlan := PlanDfmReadSkipping(VRepo, pOptions.Files, pOptions.Dataset, pOptions.Charset, DfmOwnFireDacQueries(pOptions.Files, pPath));
    for VLine in VPlan.Unreadable do
      Writeln(ErrOutput, 'repo ', SUB_READ_DFM, ': not read: ', VLine);
    Result := VPlan.Unreadable = nil;
    if not pOptions.Json then
      PrintText(VPlan);
    if pOptions.Write then
      VLog := ApplyDfmRead(VRepo, VPlan, ChosenChanges(VPlan.ChangeSet, pOptions.SelectFile));
    if pOptions.Json then
      PrintJson(VPlan, if pOptions.Dataset = '' then nil else VRepo, Length(VLog));
  finally
    VRepo.Free;
  end;
  if pOptions.Json then
    Exit;
  for VLine in VLog do
    Writeln(VLine);
  Writeln(if pOptions.Write then 'applied: ' + IntToStr(Length(VLog)) + ' changes' else DRY_RUN_LINE);
end;

{ The DFM files of a project index, path order; the index is opened read-only (spec S2). }
function ProjectDfms(const pIndexDb: string): TArray<string>;
var
  VConn: TFDConnection;
  VQuery: TFDQuery;
begin
  Result := nil;
  if not TFile.Exists(pIndexDb) then
    raise EFileNotFoundException.Create('the project index does not exist: ' + pIndexDb);
  VConn := TFDConnection.Create(nil);
  try
    ConnectReadOnly(VConn, pIndexDb);
    VQuery := TFDQuery.Create(nil);
    try
      VQuery.Connection := VConn;
      VQuery.Open(SQL_PROJECT_DFMS);
      while not VQuery.Eof do
      begin
        Result := Result + [VQuery.Fields[0].AsString];
        VQuery.Next;
      end;
      VQuery.Close;
    finally
      VQuery.Free;
    end;
  finally
    VConn.Free;
  end;
end;

function ReadOptions(pJson: Boolean; out pError: string): TRunOptions;
var
  VDirection: string;
  VI: Integer;
begin
  pError := '';
  Result.Json := pJson;
  Result.Files := CommandLineValue('--dfm').Split([';'], TStringSplitOptions.ExcludeEmpty);
  for VI := 0 to High(Result.Files) do
    Result.Files[VI] := Trim(Result.Files[VI]);
  if CommandLineFlag(FLAG_PROJECT_DFMS) then
  begin
    if Length(Result.Files) > 0 then
      pError := 'give --dfm or ' + FLAG_PROJECT_DFMS + ', not both'
    else if CommandLineValue('--db') = '' then
      pError := 'give the project index with ' + FLAG_PROJECT_DFMS + ': --db <project index>'
    else
      try
        Result.Files := ProjectDfms(CommandLineValue('--db'));
      except
        on E: Exception do
          pError := E.Message;
      end;
    if pError <> '' then
      Exit;
  end;
  Result.Dataset := CommandLineValue('--dataset');
  Result.Charset := CommandLineValue(FLAG_CHARSET);
  Result.SelectFile := CommandLineValue('--select');
  Result.Write := (CommandLineFlag('--apply') or (Result.SelectFile <> '')) and not CommandLineFlag('--dry-run');
  VDirection := CommandLineValue('--direction');
  if Length(Result.Files) = 0 then
    pError := 'give the form: --dfm <file.dfm>[;...]' + (if CommandLineFlag(FLAG_PROJECT_DFMS) then ' (the index holds no DFM)' else '')
  else if not SameText(VDirection, FrDirectionName(fdDfmToRepo)) then
    pError := 'give --direction ' + FrDirectionName(fdDfmToRepo) + ' (there is no default direction)'
  else if (Result.SelectFile <> '') and (not TFile.Exists(Result.SelectFile)) then
    pError := 'the --select file does not exist: ' + Result.SelectFile
  else
    pError := CharsetOptionError(CommandLineFlag(FLAG_CHARSET), Result.Charset);
end;

function RunRepoDfmVerb(const pPath: string; pJson: Boolean): Integer;
var
  VOptions: TRunOptions;
  VError: string;
begin
  VOptions := ReadOptions(pJson, VError);
  Result := EXIT_USAGE;
  if VError = '' then
    try
      var VAllRead: Boolean := False;
      if TFile.Exists(pPath) then
        VAllRead := ReadOnRepo(pPath, VOptions)
      else
        VError := 'the repository does not exist (run repo init first): ' + pPath;
      Result := if VAllRead then EXIT_OK else EXIT_FAIL;
    except
      on E: Exception do
      begin
        VError := E.Message;
        Result := if E is EFrChangeSetError then EXIT_USAGE else EXIT_FAIL;
      end;
    end;
  if VError <> '' then
    Writeln(ErrOutput, 'repo ', SUB_READ_DFM, ': ', VError);
end;

end.
