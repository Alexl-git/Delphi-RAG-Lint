unit DRagLint.Lint.FormatSettingsWrites;

{ v163 FP-TAIL163 (PLAN-163 T5): the index arm of global-formatsettings-modified. The rule's tree-sitter
  query (rules\global-formatsettings-modified.scm) sees only `FormatSettings.X := v`. A 1.63 index stores
  the access mode of every member-access ref (X6-1 refs.access_mode), so a write that is not an
  assignment -- `Inc(FormatSettings.X)` (readwrite) or `TakeVar(FormatSettings.X)` (var argument) --
  becomes provable and is reported here. `@FormatSettings.X` (addr) proves no write and stays silent.
  A pre-1.63 index has no access_mode (column missing, or NULL rows) and this arm adds nothing: the
  answer is the .scm rule's alone, as before. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>The rule id this arm reports under (shared with the .scm query of the same id).</summary>
  FORMATSETTINGS_MODIFIED_RULE = 'global-formatsettings-modified';

/// <summary>Reports every member access of the process-wide FormatSettings that a 1.63 index records
/// as a readwrite (Inc / Dec / compound) or var-argument write.</summary>
/// <param name="AStore">The project index; a non-SQLite store or a pre-1.63 index yields no finding.</param>
/// <returns>One warning per site; empty when the index carries no access_mode facts.</returns>
/// <remarks>
/// Plain `FormatSettings.X :=` writes are the .scm query's and are never repeated here
/// (access_mode 'write' is not selected). A routine that declares its own local or parameter named
/// FormatSettings shadows the global: its sites are skipped. Not thread-safe; lint-all thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: Default, DRagLint.Lint.FormatSettingsWrites.HasAccessModeColumn, DRagLint.Lint.FormatSettingsWrites.ShadowedLocally, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection, System.Classes.TStrings.SetTextStr, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.Format/2</para>
/// <para>Returns: nil; Findings.ToArray</para>
/// <para>SQL: reads FILES, REFS</para>
/// <seealso cref="DRagLint.Lint.FormatSettingsWrites.HasAccessModeColumn"/>
/// <seealso cref="DRagLint.Lint.FormatSettingsWrites.ShadowedLocally"/>
/// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection"/>
/// <seealso cref="System.Classes.TStrings.SetTextStr"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectFormatSettingsNonAssignWrites(const AStore: ISymbolStore): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.Storage.SQLite
  ;

const
  FS_MESSAGE = 'The process-wide FormatSettings is modified (%s): every thread and every later conversion ' +
    'sees the change. Keep a local TFormatSettings (TFormatSettings.Create / TFormatSettings.Invariant) ' +
    'and pass it to the conversion instead.';

function HasAccessModeColumn(AConn: TFDCustomConnection): Boolean;
begin
  try
    Result:= AConn.ExecSQLScalar('SELECT COUNT(*) FROM pragma_table_info(''refs'') WHERE name = ''access_mode''') = 1;
  except
    on E: Exception do Result:= False;
  end;
end;

function ShadowedLocally(const AStore: ISymbolStore; AEnclosingId: Int64): Boolean;
var
  Local: TSymbol;
begin
  Result:= False;
  if AEnclosingId <= 0 then Exit;
  Local:= AStore.FindChildSymbolByName(AEnclosingId, 'FormatSettings');
  Result:= (Local.Id > 0) and (Local.Kind in [skLocalVar, skParam, skVarDecl, skConstDecl]);
end;

function CollectFormatSettingsNonAssignWrites(const AStore: ISymbolStore): TArray<TLintFinding>;
var
  Findings: TList<TLintFinding>;
  Q       : TFDQuery;
  F       : TLintFinding;
  Mode    : string;
begin
  Result:= nil;
  if AStore is not TSQLiteSymbolStore then Exit;
  Findings:= TList<TLintFinding>.Create;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= (AStore as TSQLiteSymbolStore).GetConnection;
    if not HasAccessModeColumn(Q.Connection) then Exit;
    Q.SQL.Text:= 'SELECT f.path, r.start_line, r.start_col, r.end_line, r.end_col, ' +
      'COALESCE(r.enclosing_symbol_id, 0), r.access_mode FROM refs r JOIN files f ON f.id = r.file_id ' +
      'WHERE r.kind = ''member-access'' AND r.access_mode IN (''readwrite'', ''var'') ' +
      'AND (r.receiver_text = ''FormatSettings'' COLLATE NOCASE ' +
      'OR r.receiver_text LIKE ''%.FormatSettings'') ' +
      'ORDER BY f.path, r.start_line, r.start_col';
    Q.Open;
    while not Q.Eof do
    begin
      if not ShadowedLocally(AStore, Q.Fields[5].AsLargeInt) then
      begin
        Mode:= if Q.Fields[6].AsString = 'var' then 'passed as a var argument' else 'Inc / Dec or a compound write';
        F:= Default(TLintFinding);
        F.RuleId   := FORMATSETTINGS_MODIFIED_RULE;
        F.Severity := 'warning';
        F.FilePath := Q.Fields[0].AsString;
        F.StartLine:= Q.Fields[1].AsInteger;
        F.StartCol := Q.Fields[2].AsInteger;
        F.EndLine  := Q.Fields[3].AsInteger;
        F.EndCol   := Q.Fields[4].AsInteger;
        F.Message  := Format(FS_MESSAGE, [Mode]);
        Findings.Add(F);
      end;
      Q.Next;
    end;
    Result:= Findings.ToArray;
  finally
    Q.Free;
    Findings.Free;
  end;
end;

end.