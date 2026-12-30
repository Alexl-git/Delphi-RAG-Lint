unit DRagLint.CLI.RepoReconcile;

{ drag-lint 1.69 -- lane TT-RECON-ENG: `repo reconcile` (spec lanes\v168\TT-RECON-SPEC\SPEC-TT-RECON.txt section 5,
  contract lanes\v169\TT-RECON-ENG\CONTRACT.md). DRagLint.CLI.Repo resolves the repository path and dispatches here in
  ONE line; the flags are read from the command line (ParseArgs only has to accept them). The DFMs, their units and the
  project index are only READ. }

interface

/// <summary>True for the sub-verb this unit runs: reconcile.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoReconcileVerb handles it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.IsLaneSub (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_RECONCILE)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoReconcileSub(const pSub: string): Boolean;

/// <summary>Runs `repo reconcile (--dfm FILE[;...] | --project-dfms --db INDEX) [--table T[,...]] [--property P[,...]]
/// [--only-status S[,...]] [--include-agree] [--absent-votes] [--apply --select FILE] [--json]`.</summary>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: one JSON object (schema reconcile/1, CONTRACT.md) instead of text.</param>
/// <returns>0 = ok (a report, or picks written); 1 = a missing repository, a failed read, a repository older than
/// schema 10 for --apply; 2 = a usage error (no --dfm, --dfm and --project-dfms together, --project-dfms without --db,
/// --apply without --select, a missing or bad --select file, a stale plan, a pick the report cannot take).</returns>
/// <remarks>
/// Without --apply nothing is written. --apply --select writes the picked winners and their provenance (a text backup of
/// the repository first, beside it). The listing filters (--table, --property, --only-status, --include-agree) change
/// what is printed, never the plan hash; --absent-votes changes the rule, so the report and its apply must agree on it.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoReconcile.ReadOptions, DRagLint.CLI.RepoReconcile.ReconcileOnRepo, Writeln</para>
/// <para>Returns: EXIT_USAGE; if VError = '' then EXIT_OK; if E is EUsage then EXIT_USAGE</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.RepoReconcile.ReadOptions"/>
/// <seealso cref="DRagLint.CLI.RepoReconcile.ReconcileOnRepo"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoReconcileVerb(const pPath: string; pJson: Boolean): Integer;

/// <summary>The DFM files of a project index, in path order.</summary>
/// <param name="pIndexDb">The project index; opened read-only.</param>
/// <returns>The full paths; nil when the index holds no DFM.</returns>
/// <exception cref="Exception">The index does not exist or cannot be read.</exception>
function ProjectDfms(const pIndexDb: string): TArray<string>;

implementation

uses
  DRagLint.Core.CmdArgs, System.SysUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.Storage.FileMembership,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.Reconcile,
  DRagLint.FieldRepo.ReconcileRun;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SUB_RECONCILE = 'reconcile';
  FLAG_PROJECT_DFMS = '--project-dfms';
  LIST_SEP = ',';
  SQL_PROJECT_DFMS = 'SELECT f.path FROM files f WHERE EXISTS (SELECT 1 FROM dfm_objects o WHERE o.file_id = f.id) ' +
    'ORDER BY f.path';

type
  TRunOptions = record
    Files: TArray<string>;
    IndexDb: string;
    SelectFile: string;
    Apply: Boolean;
    Json: Boolean;
    Rule: TRcOptions;
    Filter: TRcFilter;
  end;

  { A usage error found while running (a bad picks file, a stale plan): exit 2. }
  EUsage = class(Exception);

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

function ListValue(const pFlag: string): TArray<string>;
var
  VI: Integer;
begin
  Result := CommandLineValue(pFlag).Split([LIST_SEP], TStringSplitOptions.ExcludeEmpty);
  for VI := 0 to High(Result) do
    Result[VI] := Trim(Result[VI]);
end;

function IsRepoReconcileSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_RECONCILE);
end;

{ The DFM files of a project index, path order; the index is opened read-only (as read-dfm --project-dfms). }
function ProjectDfms(const pIndexDb: string): TArray<string>;
var
  VConn: TFDConnection;
  VQuery: TFDQuery;
begin
  Result := nil;
  if not TFile.Exists(pIndexDb) then
    raise EUsage.Create('the project index does not exist: ' + pIndexDb);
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
  VI: Integer;
begin
  pError := '';
  Result := Default(TRunOptions);
  Result.Json := pJson;
  Result.Files := CommandLineValue('--dfm').Split([';'], TStringSplitOptions.ExcludeEmpty);
  for VI := 0 to High(Result.Files) do
    Result.Files[VI] := Trim(Result.Files[VI]);
  if CommandLineFlag(FLAG_PROJECT_DFMS) then
  begin
    Result.IndexDb := CommandLineValue('--db');
    if Length(Result.Files) > 0 then
      pError := 'give --dfm or ' + FLAG_PROJECT_DFMS + ', not both'
    else if Result.IndexDb = '' then
      pError := 'give the project index with ' + FLAG_PROJECT_DFMS + ': --db <project index>'
    else
      try
        Result.Files := ProjectDfms(Result.IndexDb);
      except
        on E: Exception do
          pError := E.Message;
      end;
    if pError <> '' then
      Exit;
  end;
  Result.SelectFile := CommandLineValue('--select');
  Result.Apply := CommandLineFlag('--apply');
  Result.Rule.AbsentVotes := CommandLineFlag('--absent-votes');
  Result.Filter.Tables := ListValue('--table');
  for VI := 0 to High(Result.Filter.Tables) do
    Result.Filter.Tables[VI] := UpperCase(Result.Filter.Tables[VI]);
  Result.Filter.Props := ListValue('--property');
  Result.Filter.Statuses := ListValue('--only-status');
  Result.Filter.IncludeAgree := CommandLineFlag('--include-agree');
  if Length(Result.Files) = 0 then
    pError := 'give the forms: --dfm <file.dfm>[;...] or ' + FLAG_PROJECT_DFMS + ' --db <project index>' +
      (if Result.IndexDb <> '' then ' (the index holds no DFM)' else '')
  else if Result.Apply and (Result.SelectFile = '') then
    pError := 'give the picks with --apply: --select <picks file> (one line per row: KEY<TAB>id | =value | keep | preselect)'
  else if (Result.SelectFile <> '') and not Result.Apply then
    pError := '--select needs --apply (without --apply nothing is written)'
  else if (Result.SelectFile <> '') and not TFile.Exists(Result.SelectFile) then
    pError := 'the --select file does not exist: ' + Result.SelectFile;
end;

procedure Report(const pPath: string; const pOptions: TRunOptions; const pReport: TRcReport; const pLog: TArray<string>;
  const pBackup: string);
var
  VHeader: TRcHeader;
  VJson: TJSONObject;
  VLine: string;
begin
  VHeader := pReport.Header;
  VHeader.Repository := pPath;
  VHeader.Index := pOptions.IndexDb;
  if pOptions.Json then
  begin
    VJson := RcReportJson(VHeader, pReport.Rows, pOptions.Filter);
    try
      if pOptions.Apply then
      begin
        VJson.AddPair('applied', TJSONNumber.Create(Length(pLog)));
        VJson.AddPair('backup', pBackup);
      end;
      Writeln(VJson.ToJSON);
    finally
      VJson.Free;
    end;
    Exit;
  end;
  for VLine in RcReportText(VHeader, pReport.Rows, pOptions.Filter) do
    Writeln(VLine);
  for VLine in pLog do
    Writeln(VLine);
  if pOptions.Apply then
    Writeln(Format('applied: %d picks; backup: %s', [Length(pLog), pBackup]))
  else
    Writeln('report only: nothing written (answer with --apply --select <picks file>)');
end;

procedure ReconcileOnRepo(const pPath: string; const pOptions: TRunOptions);
var
  VRepo: TFDConnection;
  VReport, VAfter: TRcReport;
  VPicks: TArray<TRcPick>;
  VPlan, VBackup: string;
  VLog: TArray<string>;
begin
  VLog := nil;
  VBackup := '';
  VPicks := nil;
  VPlan := '';
  if pOptions.Apply then
    try
      VPicks := RcParsePicks(TFile.ReadAllLines(pOptions.SelectFile), VPlan);
    except
      on E: ERcPickError do
        Exception.RaiseOuterException(EUsage.Create(E.Message));
    end;
  VRepo := OpenRepository(pPath, not pOptions.Apply);
  try
    VReport := BuildReconcileReport(VRepo, pOptions.Files, pOptions.Rule);
    VAfter := VReport;
    if pOptions.Apply then
    begin
      try
        VLog := ApplyReconcilePicks(VRepo, pPath, VReport, VPicks, VPlan, VBackup);
      except
        on E: ERcPickError do
          Exception.RaiseOuterException(EUsage.Create(E.Message));
      end;
      VAfter := BuildReconcileReport(VRepo, pOptions.Files, pOptions.Rule);
    end;
  finally
    VRepo.Free;
  end;
  Report(pPath, pOptions, VAfter, VLog, VBackup);
end;

function RunRepoReconcileVerb(const pPath: string; pJson: Boolean): Integer;
var
  VOptions: TRunOptions;
  VError: string;
begin
  VOptions := ReadOptions(pJson, VError);
  Result := EXIT_USAGE;
  if VError = '' then
    try
      if TFile.Exists(pPath) then
        ReconcileOnRepo(pPath, VOptions)
      else
        VError := 'the repository does not exist (run repo init first): ' + pPath;
      Result := if VError = '' then EXIT_OK else EXIT_FAIL;
    except
      on E: Exception do
      begin
        VError := E.Message;
        Result := if E is EUsage then EXIT_USAGE else EXIT_FAIL;
      end;
    end;
  if VError <> '' then
    Writeln(ErrOutput, 'repo ', SUB_RECONCILE, ': ', VError);
end;

end.
