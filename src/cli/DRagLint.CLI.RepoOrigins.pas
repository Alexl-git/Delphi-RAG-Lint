unit DRagLint.CLI.RepoOrigins;

{ drag-lint 2.2 -- lane LSPSORIG: `repo read-origins`. The schema rules (schema-type-mismatch, schema-precision-loss,
  schema-unknown-column) need the table behind a dataset; a memory table a class owns and a pipe fills states none. This
  verb traces every such table in the project index (DRagLint.FieldRepo.CacheOriginTrace: LoadFromStream with the one
  table its request text names, CopyDataSet from a dataset of a known table, ...) and records the fills as
  DL_DATASET_ORIGINS rows under the home `@Class.Field`. The rules read a table through those rows only when every fill
  names the same one table (CacheOrigin.CacheOriginTable); a field name never picks a table. The index is only READ. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_ORIGINS_SUBS = ', read-origins';

/// <summary>True for the sub-verb this unit runs: read-origins.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoOriginsVerb handles it.</returns>
function IsRepoOriginsSub(const pSub: string): Boolean;

/// <summary>Runs `repo read-origins (--repo R | --project P) --db INDEX [--apply]`: one line per memory table a class of the
/// project owns, `@Class.Field -> TABLE` (or `-` when no one table is known) and its fills, then a count line.</summary>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <returns>0 = the report was printed (and with --apply the changed homes written in one transaction); 1 = no --db, a
/// missing repository or index, a repository below schema 12 (the message names `repo migrate --apply`), or a read or
/// write error (the message is on stderr).</returns>
/// <remarks>Without --apply nothing is written. A home whose rows are already the traced rows is not a change. Rows of a
/// home the trace no longer finds are left alone. Reads ParamStr; not thread-safe.</remarks>
function RunRepoOriginsVerb(const pPath: string): Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.SchemaFactsEx,
  DRagLint.FieldRepo.CacheOrigin,
  DRagLint.FieldRepo.CacheOriginTrace;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  SUB_NAME = 'read-origins';
  NO_TABLE = '-';

function IsRepoOriginsSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_NAME);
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

function CommandLineFlag(const pFlag: string): Boolean;
var
  VI: Integer;
begin
  Result := False;
  for VI := 1 to ParamCount do
    if SameText(ParamStr(VI), pFlag) then
      Exit(True);
end;

{ Traces every member memory table; prints a line each and writes the changed homes when pApply. }
function ReadOrigins(pRepo: TFDConnection; const pIndex: string; pApply: Boolean): Integer;
var
  VFacts: ISchemaFacts;
  VTracer: IFrCacheOriginTracer;
  VMember: TFrMemberDataset;
  VNew: TArray<TFrCacheOrigin>;
  VHome, VTable: string;
  VCount, VLinked, VChanges: Integer;
begin
  VFacts := LoadSchemaFacts(pRepo);
  VTracer := NewCacheOriginTracer(pIndex,
    function(const pName: string): Boolean
    begin
      Result := (VFacts <> nil) and VFacts.KnowsTable(pName);
    end);
  VCount := 0;
  VLinked := 0;
  VChanges := 0;
  if pApply then
    pRepo.StartTransaction;
  try
    for VMember in VTracer.MemberDatasets do
    begin
      Inc(VCount);
      VHome := MemberHomeName(VMember.OwnerClass, VMember.Field);
      VNew := VTracer.TraceMember(VMember.SymbolId);
      VTable := CacheOriginTable(VNew);
      if VTable <> '' then
        Inc(VLinked);
      Writeln(Format('%s -> %s  (%s: %s)', [VHome, if VTable = '' then NO_TABLE else VTable, VMember.UnitName,
        CacheOriginsText(VNew)]));
      if CacheOriginsText(VNew) = CacheOriginsText(LoadCacheOrigins(pRepo, VHome)) then
        Continue;
      Inc(VChanges);
      if pApply then
        SaveCacheOrigins(pRepo, VHome, VNew);
    end;
    if pApply then
      pRepo.Commit;
  except
    if pApply then
      pRepo.Rollback;
    raise;
  end;
  Writeln(Format('%d member datasets: %d linked to one table, %d not linked; %d changes %s', [VCount, VLinked,
    VCount - VLinked, VChanges, if pApply then 'written' else '(dry run: --apply writes them)']));
  Result := EXIT_OK;
end;

function RunRepoOriginsVerb(const pPath: string): Integer;
var
  VIndex, VError: string;
  VRepo: TFDConnection;
begin
  Result := EXIT_FAIL;
  VIndex := CommandLineValue('--db');
  VError := '';
  if VIndex = '' then
    VError := 'give --db <project index>'
  else if not TFile.Exists(VIndex) then
    VError := 'the project index does not exist: ' + VIndex
  else if not TFile.Exists(pPath) then
    VError := 'the repository does not exist (run repo init first): ' + pPath;
  if VError = '' then
    try
      VRepo := OpenRepository(pPath, not CommandLineFlag('--apply'));
      try
        if RepoSchemaVersion(VRepo) < REPO_SCHEMA_VERSION_ORIGINS then
          VError := Format('the repository is schema %d; DL_DATASET_ORIGINS needs %d -- run repo migrate --apply --repo "%s"',
            [RepoSchemaVersion(VRepo), REPO_SCHEMA_VERSION_ORIGINS, pPath])
        else
          Result := ReadOrigins(VRepo, VIndex, CommandLineFlag('--apply'));
      finally
        VRepo.Free;
      end;
    except
      on E: Exception do
        VError := E.Message;
    end;
  if VError <> '' then
  begin
    Writeln(ErrOutput, 'repo ', SUB_NAME, ': ', VError);
    Result := EXIT_FAIL;
  end;
end;

end.