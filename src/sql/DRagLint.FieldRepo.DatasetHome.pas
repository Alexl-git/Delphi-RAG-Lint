unit DRagLint.FieldRepo.DatasetHome;

{ drag-lint 1.67 -- lane TT-1 (spec lanes\v166\TT-SPEC\SPEC-TT-R1-dfm-fields.md, owner "TT-SPEC OK" 2026-12-04).

  A dataset with no Firebird table (a memory table, a TTable / TQuery with no TableName and no SQL) gets a DATASET HOME:
  its persistent fields are DL_FIELDS_INFO rows whose TABLE_NAME is `@<Form>.<Dataset>` (Kinds.DatasetHomeName), and one
  DL_DATASET_HOMES row (schema 9) says where the dataset is. This unit holds the row, its DFM path rule, the length rule
  and the reads `repo write-dfm` / `repo check` need; DfmReadPlan plans and applies the rows. }

interface

uses
  FireDAC.Comp.Client;

type
  /// <summary>One DL_DATASET_HOMES row (schema 9).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DatasetHome.pas) ?, DRagLint.FieldRepo.Check.CalcOrderDfms (DRagLint.FieldRepo.Check.pas) ?, DRagLint.FieldRepo.Check.CheckHomes (DRagLint.FieldRepo.Check.pas) ?, DRagLint.FieldRepo.Check.CheckRepository (DRagLint.FieldRepo.Check.pas) ?, DRagLint.FieldRepo.DatasetHome.FindDatasetHome (DRagLint.FieldRepo.DatasetHome.pas) (+9 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Check, DRagLint.FieldRepo.DatasetHome, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.DfmWritePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrDatasetHome = record
    /// <summary>HOME_NAME: `@Form.Dataset`, the TABLE_NAME of the dataset's DL_FIELDS_INFO rows.</summary>
    Name: string;
    /// <summary>FORM_NAME: the DFM root component.</summary>
    FormName: string;
    /// <summary>DATASET_NAME: the dataset component.</summary>
    Dataset: string;
    /// <summary>DATASET_CLASS, e.g. TFDMemTable.</summary>
    DatasetClass: string;
    /// <summary>DFM_PATH: the DFM relative to the project folder (DatasetHomeDfmPath).</summary>
    DfmPath: string;
    /// <summary>LINKED_FROM: the dataset its one CopyDataSet / AttachedTo link names; '' = none.</summary>
    LinkedFrom: string;
    /// <summary>FIELD_DEFS: the FieldDefs lines as the DFM has them; '' = none.</summary>
    FieldDefs: string;
  end;

/// <summary>The folder a repository's DFM paths are relative to: the folder of the repository file, or its parent when
/// that folder is the default repository folder _DL-REPO (the project folder).</summary>
/// <param name="pRepoFile">The repository file path.</param>
/// <returns>An absolute folder path without a trailing delimiter.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Check.CalcOrderDfms (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.CheckHomes (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.DatasetHome.DatasetHomeDfmPath (DRagLint.FieldRepo.DatasetHome.pas)</para>
/// <para>Calls: System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileName, System.SysUtils.ExtractFilePath, System.SysUtils.SameText/2</para>
/// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DatasetHomeBaseFolder(const pRepoFile: string): string;

/// <summary>DFM_PATH of a home: the DFM relative to DatasetHomeBaseFolder (`..\` steps allowed); the absolute path when
/// the DFM is on another drive.</summary>
/// <param name="pRepoFile">The repository file path.</param>
/// <param name="pDfmFile">The DFM path as read.</param>
/// <returns>The stored path text.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.AddHome (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DatasetHome.DatasetHomeBaseFolder, System.SysUtils.ExpandFileName, System.SysUtils.ExtractRelativePath, System.SysUtils.IncludeTrailingPathDelimiter</para>
/// <para>Returns: ExtractRelativePath(IncludeTrailingPathDelimiter(DatasetHomeBaseFolder(pRepoFile)), ExpandFileName(pDfmFile))</para>
/// <seealso cref="DRagLint.FieldRepo.DatasetHome.DatasetHomeBaseFolder"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.ExtractRelativePath"/>
/// <seealso cref="System.SysUtils.IncludeTrailingPathDelimiter"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DatasetHomeDfmPath(const pRepoFile, pDfmFile: string): string;

/// <summary>Why a home name cannot be stored: it is longer than DL_FIELDS_INFO.TABLE_NAME (spec T3: blocked, never
/// truncated).</summary>
/// <param name="pHome">The home name.</param>
/// <returns>'' when it fits; else `the home name has N characters, more than 68`.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.AddCacheLookup (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlanHomes (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
/// <para>Calls: System.SysUtils.Format/2</para>
/// <para>Returns: if Length(pHome) &gt; HOME_NAME_LEN then</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DatasetHomeBlock(const pHome: string): string;

/// <summary>Reads one DL_DATASET_HOMES row.</summary>
/// <param name="pRepo">An open repository; a schema below 9 has no such table and finds nothing.</param>
/// <param name="pName">The HOME_NAME, exact.</param>
/// <param name="pHome">The row when found.</param>
/// <returns>True when the row exists.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlanHomes (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanDataset (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.DatasetHome.HomeOfRow, DRagLint.FieldRepo.Schema.RepoSchemaVersion, DRagLint.Sql.WideBind.OpenWide</para>
/// <para>Returns: False; not VQuery.Eof</para>
/// <para>Mutates: pHome (out)</para>
/// <seealso cref="DRagLint.FieldRepo.DatasetHome.HomeOfRow"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoSchemaVersion"/>
/// <seealso cref="DRagLint.Sql.WideBind.OpenWide"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindDatasetHome(pRepo: TFDConnection; const pName: string; out pHome: TFrDatasetHome): Boolean;

/// <summary>Every DL_DATASET_HOMES row in HOME_NAME order (repo check).</summary>
/// <param name="pRepo">An open repository; a schema below 9 gives none.</param>
/// <returns>The rows.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Check.CalcOrderDfms (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.CheckHomes (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.CheckRepository (DRagLint.FieldRepo.Check.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DatasetHome.HomeOfRow, DRagLint.FieldRepo.Schema.RepoSchemaVersion</para>
/// <seealso cref="DRagLint.FieldRepo.DatasetHome.HomeOfRow"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoSchemaVersion"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadDatasetHomes(pRepo: TFDConnection): TArray<TFrDatasetHome>;

implementation

uses
  System.SysUtils,
  DRagLint.Sql.WideBind,
  DRagLint.FieldRepo.Schema;

const
  SQL_HOME_ROW = 'SELECT * FROM "DL_DATASET_HOMES" WHERE "HOME_NAME" = :H'; // also DfmReadPlan.SQL_HOME_ROW (the apply)
  SQL_HOMES = 'SELECT * FROM "DL_DATASET_HOMES" ORDER BY "HOME_NAME"';
  HOME_NAME_LEN = 68; // DL_FIELDS_INFO.TABLE_NAME and DL_DATASET_HOMES.HOME_NAME

function DatasetHomeBaseFolder(const pRepoFile: string): string;
begin
  Result := ExcludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(pRepoFile)));
  if SameText(ExtractFileName(Result), REPO_FOLDER_NAME) then
    Result := ExcludeTrailingPathDelimiter(ExtractFilePath(Result));
end;

function DatasetHomeDfmPath(const pRepoFile, pDfmFile: string): string;
begin
  Result := ExtractRelativePath(IncludeTrailingPathDelimiter(DatasetHomeBaseFolder(pRepoFile)), ExpandFileName(pDfmFile));
end;

function DatasetHomeBlock(const pHome: string): string;
begin
  Result := if Length(pHome) > HOME_NAME_LEN then
    Format('the home name has %d characters, more than %d', [Length(pHome), HOME_NAME_LEN]) else '';
end;

function HomeOfRow(pQuery: TFDQuery): TFrDatasetHome;
begin
  Result.Name := pQuery.FieldByName(REPO_COL_HOME_NAME).AsString;
  Result.FormName := pQuery.FieldByName(REPO_COL_FORM_NAME).AsString;
  Result.Dataset := pQuery.FieldByName(REPO_COL_DATASET_NAME).AsString;
  Result.DatasetClass := pQuery.FieldByName(REPO_COL_DATASET_CLASS).AsString;
  Result.DfmPath := pQuery.FieldByName(REPO_COL_DFM_PATH).AsString;
  Result.LinkedFrom := pQuery.FieldByName(REPO_COL_LINKED_FROM).AsString;
  Result.FieldDefs := pQuery.FieldByName(REPO_COL_FIELD_DEFS).AsString;
end;

function FindDatasetHome(pRepo: TFDConnection; const pName: string; out pHome: TFrDatasetHome): Boolean;
var
  VQuery: TFDQuery;
begin
  pHome := Default(TFrDatasetHome);
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_HOMES then
    Exit(False);
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, SQL_HOME_ROW, [pName]);
    Result := not VQuery.Eof;
    if Result then
      pHome := HomeOfRow(VQuery);
  finally
    VQuery.Free;
  end;
end;

function LoadDatasetHomes(pRepo: TFDConnection): TArray<TFrDatasetHome>;
var
  VQuery: TFDQuery;
begin
  Result := nil;
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_HOMES then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.Open(SQL_HOMES);
    while not VQuery.Eof do
    begin
      Result := Result + [HomeOfRow(VQuery)];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

end.
