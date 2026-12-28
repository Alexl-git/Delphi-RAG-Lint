unit DRagLint.V165.REPO.Ext2;

{ drag-lint 1.65 -- lane R3b (PLAN-RULES-165 section A, rows A11 A12 A13 A15 A16 A17 A19): seven more field-repository rules,
  all OFF by default (unmeasured). Like lane R3a they go through DRagLint.V164.RepoFacts and stay SILENT without a repository,
  with an unresolved repository table or on a conflicting table source.

    repo-key-field-drift          A11  UpdateOptions.KeyFields of a dataset differs (as a set of names) from DL_DATASETS_INFO.KEY_FIELD
    repo-generator-drift          A12  UpdateOptions.GeneratorName differs from DL_DATASETS_INFO.NAME_GENERATOR (when that is empty:
                                       from SEQUENCE_NAME of the key field)
    repo-enum-drift               A13  an ISENUM field whose Delphi enum (found in the index by ENUMTYPE, exactly one) has other
                                       member names than the DL_ENUMVALUES rows
    repo-displayformat-drift      A15  DisplayFormat / EditFormat of a field or grid column differs from DISPLAY_FORMAT / EDIT_FORMAT
    repo-visible-drift            A16  VISIBLE of the repository and Visible of the field / grid column disagree
    repo-field-unused             A17  a plain repository field that no DFM control, grid column, lookup, persistent field or code uses
                                       (DRagLint.FieldRepo.FieldUsage); skips primary-key, derived, lookup-key and foreign-key fields
    repo-constraint-without-message A19 a UNIQUE / CHECK / FK constraint of a table the project uses with no DL_ERROR_MESSAGES row

  A18 repo-lookup-source-missing is NOT here: it needs the `@layer` fact, which the index does not carry (see the lane report).
  Project-wide (lint-all). Findings of A11-A13, A15, A16 sit in the .dfm; A17 and A19 are repository-only: they sit on the source line that
  declares their table (UpdateTableName / TableName of the first dataset naming it in a .dfm, else the first field / grid column
  bound to it) with the repository file named in the message, and fall back to line 1 of the binary repository file (FileId 0)
  with that reason only when no form line is known (REPOANCHOR23, 2.3). Suppressible through DL_EXCEPTIONS (rule id, dataset key, table, field, property) and `dl:ok`.
  No extraction fact is needed. Called only by DRagLint.V151.Dispatch (INT adds the lane). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Checker entry points of v165 lane R3b REPO-EXT2; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. Only CheckProject does work. Thread-safety as DRagLint.V164.RepoFacts.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV165RepoExt2Rules = class
  public
    /// <summary>Declares the seven rule ids of this lane (all default OFF).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas; this lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling .dfm; this lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; this lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check of the seven rules.</summary>
    /// <param name="ACtx">The project; Store is not nil. A rule not wanted by ACtx.NarrowRule is skipped.</param>
    /// <returns>Findings; nil when none, when no repository is configured or readable, or when the project has no form.</returns>
    /// <remarks>
    /// Reads the index and the repository read-only. Unresolved or conflicting tables and unknown fields are skipped, never guessed.
    /// repo-field-unused and repo-constraint-without-message anchor on the .dfm line of the first dataset that names their table
    /// (UpdateOptions.UpdateTableName, else TableName, else the object line), else on the first field / grid column bound to it, and
    /// name the repository file in the message; line 1 of the repository file, with the reason in the message, only when no form
    /// line is known for the table.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: Default, DRagLint.V151.Api.TV151ProjectCtx.Wants, DRagLint.V164.RepoFacts.ILintRepoFacts.RepoFile, DRagLint.V164.RepoFacts.LintRepoFactsOf, DRagLint.V164.RepoFacts.RepoFormsOf, DRagLint.V165.REPO.Ext2.CheckConstraints, DRagLint.V165.REPO.Ext2.CheckForm, DRagLint.V165.REPO.Ext2.CheckUnused, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: nil; VPass.Found.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.TV151ProjectCtx.Wants"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.RepoFile"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.LintRepoFactsOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.RepoFormsOf"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext2.CheckConstraints"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

const
  /// <summary>Rule id A11.</summary>
  RULE_KEY_FIELD_DRIFT = 'repo-key-field-drift';
  /// <summary>Rule id A12.</summary>
  RULE_GENERATOR_DRIFT = 'repo-generator-drift';
  /// <summary>Rule id A13.</summary>
  RULE_ENUM_DRIFT = 'repo-enum-drift';
  /// <summary>Rule id A15.</summary>
  RULE_DISPLAYFORMAT_DRIFT = 'repo-displayformat-drift';
  /// <summary>Rule id A16.</summary>
  RULE_VISIBLE_DRIFT = 'repo-visible-drift';
  /// <summary>Rule id A17.</summary>
  RULE_FIELD_UNUSED = 'repo-field-unused';
  /// <summary>Rule id A19.</summary>
  RULE_CONSTRAINT_NO_MESSAGE = 'repo-constraint-without-message';

implementation

uses
  DRagLint.Sql.WideBind,
  System.Classes
  , System.Math
  , FireDAC.Comp.Client
  , FireDAC.Stan.Param
  , DRagLint.Core.Interfaces
  , DRagLint.Storage.SQLite
  , DRagLint.FieldRepo.Exceptions
  , DRagLint.FieldRepo.FieldUsage
  , DRagLint.Lint.SchemaRules
  , DRagLint.V164.RepoFacts
  ;

const
  CATEGORY = 'field-repo';
  SEVERITY = 'warning';
  VALUE_FALSE = 'False';
  KEY_SEP = '|';
  KIND_DATA = 1;
  PROP_KEY_FIELDS = 'UpdateOptions.KeyFields';
  PROP_GENERATOR = 'UpdateOptions.GeneratorName';
  PROP_FIELD_VISIBLE = 'Visible';
  PROP_FIELD_DISPLAY = 'DisplayFormat';
  PROP_FIELD_EDIT = 'EditFormat';
  PROP_COLUMN_DISPLAY = 'Properties.DisplayFormat';
  PROP_COLUMN_EDIT = 'Properties.EditFormat';
  PROP_UPDATE_TABLE = 'UpdateOptions.UpdateTableName';
  PROP_TABLE_NAME = 'TableName';

type
  { Everything one form pass needs. }
  TPass = record
    Facts: ILintRepoFacts;
    Form: IRepoForm;
    Found: TList<TLintFinding>;
    Want: array[0..6] of Boolean;
    { Upper-case table -> a finding positioned on the dataset that names that table in a .dfm (REPOANCHOR23); the
      repository-only rules A17 / A19 anchor there instead of on the binary repository file. First dataset wins. }
    Anchors: TDictionary<string, TLintFinding>;
    { Upper-case table -> a finding on the first field / grid column bound to it, for a table no dataset of the forms
      names (columns of views wired in another module). Used only when Anchors has no entry. }
    BoundAnchors: TDictionary<string, TLintFinding>;
  end;

class procedure TV165RepoExt2Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_KEY_FIELD_DRIFT, CATEGORY, SEVERITY,
    'UpdateOptions.KeyFields of a dataset differs from DL_DATASETS_INFO.KEY_FIELD', False));
  ADecls.Add(V151Rule(RULE_GENERATOR_DRIFT, CATEGORY, SEVERITY,
    'UpdateOptions.GeneratorName of a dataset differs from the generator the field repository records', False));
  ADecls.Add(V151Rule(RULE_ENUM_DRIFT, CATEGORY, SEVERITY,
    'Delphi enum of an ISENUM repository field has other members than its DL_ENUMVALUES rows', False));
  ADecls.Add(V151Rule(RULE_DISPLAYFORMAT_DRIFT, CATEGORY, SEVERITY,
    'DisplayFormat / EditFormat of a field or grid column differs from the field repository', False));
  ADecls.Add(V151Rule(RULE_VISIBLE_DRIFT, CATEGORY, SEVERITY,
    'Visible of a field or grid column disagrees with the VISIBLE flag of the field repository', True));  // ON since 2.3: RULEON23 sample 20/20 TP on ORM3
  ADecls.Add(V151Rule(RULE_FIELD_UNUSED, CATEGORY, SEVERITY,
    'Field repository field that no control, grid column, lookup, persistent field or code of the project uses', False));
  ADecls.Add(V151Rule(RULE_CONSTRAINT_NO_MESSAGE, CATEGORY, SEVERITY,
    'UNIQUE, CHECK or foreign-key constraint without a DL_ERROR_MESSAGES row (the user sees the raw database error)', False));
end;

class function TV165RepoExt2Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@20df -- REVIEWED 2026-12-03 v165 R3b: signature fixed by the V151 dispatcher
begin
  Result := nil;
end;

class function TV165RepoExt2Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@4461 -- REVIEWED 2026-12-03 v165 R3b: signature fixed by the V151 dispatcher
begin
  Result := nil;
end;

class function TV165RepoExt2Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@5391 -- REVIEWED 2026-12-03 v165 R3b: signature fixed by the V151 dispatcher
begin
  Result := nil;
end;

{ ---- helpers ---- }

function MakeFinding(const pRule: string; const pForm: IRepoForm; const pComp: TRepoDfmComponent; const pProp: string;  // dl:ok duplicate-code@f7e2 -- REVIEWED 2026-12-03 INT-165: sibling rule-lane scaffolding (per-lane provider pattern); merging lanes is a refactor of its own, not part of the 1.65 integration
  const pMessage: string): TLintFinding;
var
  VProp: TRepoDfmProp;
begin
  Result := Default(TLintFinding);
  Result.RuleId := pRule;
  Result.FileId := pForm.FileId;
  Result.FilePath := pForm.DfmPath;
  Result.Severity := SEVERITY;
  Result.Message := pMessage;
  if (pProp <> '') and pComp.Prop(pProp, VProp) then
  begin
    Result.StartLine := VProp.Line;
    Result.StartCol := VProp.Col;
    Result.EndLine := VProp.EndLine;
    Result.EndCol := VProp.EndCol;
  end
  else
  begin
    Result.StartLine := pComp.Line;
    Result.StartCol := pComp.Col;
    Result.EndLine := pComp.Line;
    Result.EndCol := pComp.EndCol;
  end;
end;

function Silenced(const pFacts: ILintRepoFacts; const pRule, pDatasetKey, pTable, pField, pProp: string): Boolean;
var
  VKey: TFrFinding;
begin
  VKey := Default(TFrFinding);
  VKey.RuleId := pRule;
  VKey.DatasetKey := pDatasetKey;
  VKey.TableName := pTable;
  VKey.FieldName := pField;
  VKey.Prop := pProp;
  Result := pFacts.Excepted(VKey);
end;

{ The repository row of a field or column component, or False (-> silent) when its table is unresolved / conflicting or the field unknown. }
function FieldFact(const pPass: TPass; const pComp: TRepoDfmComponent; out pKey: TRepoKey; out pFact: TRepoFieldFact): Boolean;
begin
  Result := False;
  pKey := Default(TRepoKey);
  pFact := Default(TRepoFieldFact);
  if (pComp.Role = rdrOther) or not pPass.Form.RepoKeyOf(pComp.Name, pKey) or (pKey.TableSource = rtsConflict) then
    Exit;
  Result := pPass.Facts.FindField(pKey.Table, pKey.Field, pFact);
end;

{ Names of a KeyFields value ('A;B' or 'A,B'), upper case, sorted, joined by ';'. }
function NormNames(const pValue: string): string;
var
  VList: TStringList;
begin
  VList := TStringList.Create;
  try
    VList.Sorted := True;
    VList.Duplicates := dupIgnore;
    VList.Delimiter := ';';
    VList.StrictDelimiter := True;
    VList.DelimitedText := StringReplace(UpperCase(StringReplace(pValue, ' ', '', [rfReplaceAll])), ',', ';', [rfReplaceAll]);
    Result := VList.DelimitedText;
  finally
    VList.Free;
  end;
end;

function ShownText(pShown: Boolean): string;
begin
  Result := if pShown then 'shown' else 'hidden';
end;

function VisibleFlag(pVisible: Boolean): string;
begin
  Result := if pVisible then '1' else '0';
end;

function FormatProp(pRole: TRepoDfmRole; const pFieldProp, pColumnProp: string): string;
begin
  Result := if pRole = rdrField then pFieldProp else pColumnProp;
end;

function HasTable(pRepo: TFDConnection; const pName: string): Boolean;
var
  VQuery: TFDQuery;
begin
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.SQL.Text := 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = :n';
    BindText(VQuery.ParamByName('n'), pName);
    VQuery.Open;
    Result := not VQuery.Eof;
  finally
    VQuery.Free;
  end;
end;

{ ---- A11 / A12: dataset level ---- }

procedure CheckDataset(const pPass: TPass; const pComp: TRepoDfmComponent);
var
  VTable, VKeys, VGen, VWanted: string;
  VInfo: TRepoDatasetInfo;
  VKeyFact: TRepoFieldFact;
begin
  VKeys := pComp.Value(PROP_KEY_FIELDS);
  VGen := pComp.Value(PROP_GENERATOR);
  if (VKeys = '') and (VGen = '') then
    Exit;
  if (pPass.Form.DatasetTable(pComp.Name, VTable) not in [rtsGridRows, rtsLookupRows, rtsDfmTable])
    or not pPass.Facts.FindDatasetInfo(VTable, VInfo) then
    Exit;
  if pPass.Want[0] and (VKeys <> '') and (VInfo.KeyField <> '') and (NormNames(VKeys) <> NormNames(VInfo.KeyField))
    and not Silenced(pPass.Facts, RULE_KEY_FIELD_DRIFT, pPass.Form.DatasetKey(pComp.Name), VTable, '', PROP_KEY_FIELDS) then
    pPass.Found.Add(MakeFinding(RULE_KEY_FIELD_DRIFT, pPass.Form, pComp, PROP_KEY_FIELDS,
      Format('KeyFields of %s is ''%s'' but the field repository records KEY_FIELD ''%s'' for %s', [pComp.Name, VKeys, VInfo.KeyField, VTable])));
  if pPass.Want[1] and (VGen <> '') then
  begin
    VWanted := VInfo.NameGenerator;
    if (VWanted = '') and (VInfo.KeyField <> '') and pPass.Facts.FindField(VTable, VInfo.KeyField, VKeyFact) then
      VWanted := VKeyFact.SequenceName;
    if (VWanted <> '') and not SameText(VGen, VWanted)
      and not Silenced(pPass.Facts, RULE_GENERATOR_DRIFT, pPass.Form.DatasetKey(pComp.Name), VTable, '', PROP_GENERATOR) then
      pPass.Found.Add(MakeFinding(RULE_GENERATOR_DRIFT, pPass.Form, pComp, PROP_GENERATOR,
        Format('GeneratorName of %s is ''%s'' but the field repository records generator ''%s'' for %s', [pComp.Name, VGen, VWanted, VTable])));
  end;
end;

{ ---- A15 / A16: field and column level ---- }

procedure CheckFormat(const pPass: TPass; const pComp: TRepoDfmComponent; const pKey: TRepoKey; const pProp, pWanted: string);
var
  VStated: string;
begin
  VStated := pComp.Value(pProp);
  if (VStated = '') or (pWanted = '') or SameStr(VStated, pWanted)
    or Silenced(pPass.Facts, RULE_DISPLAYFORMAT_DRIFT, pPass.Form.DatasetKey(pKey.Dataset), pKey.Table, pKey.Field, pProp) then
    Exit;
  pPass.Found.Add(MakeFinding(RULE_DISPLAYFORMAT_DRIFT, pPass.Form, pComp, pProp,
    Format('%s of %s is ''%s'' but the field repository records ''%s'' for %s.%s', [pProp, pComp.Name, VStated, pWanted, pKey.Table, pKey.Field])));
end;

procedure CheckVisible(const pPass: TPass; const pComp: TRepoDfmComponent; const pKey: TRepoKey; const pFact: TRepoFieldFact);
var
  VShown: Boolean;
begin
  VShown := not SameText(pComp.Value(PROP_FIELD_VISIBLE), VALUE_FALSE);
  if (VShown = pFact.Visible)
    or Silenced(pPass.Facts, RULE_VISIBLE_DRIFT, pPass.Form.DatasetKey(pKey.Dataset), pKey.Table, pKey.Field, PROP_FIELD_VISIBLE) then
    Exit;
  pPass.Found.Add(MakeFinding(RULE_VISIBLE_DRIFT, pPass.Form, pComp, PROP_FIELD_VISIBLE,
    Format('%s is %s but the field repository records VISIBLE = %s for %s.%s',
      [pComp.Name, ShownText(VShown), VisibleFlag(pFact.Visible), pKey.Table, pKey.Field])));
end;

{ The FireDAC connection of the project index (RepoFacts already returned nil for a non-SQLite store). }
function IndexConnection(const pStore: ISymbolStore): TFDConnection;
begin
  Result := (pStore as TSQLiteSymbolStore).GetConnection;
end;

{ ---- A13: enum members from the index ---- }

function EnumMembers(const pStore: ISymbolStore; const pEnum: string; out pMembers: TArray<string>): Boolean;
var
  VQuery: TFDQuery;
  VId: Int64;
begin
  Result := False;
  pMembers := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := IndexConnection(pStore);
    VQuery.SQL.Text := 'SELECT id FROM symbols WHERE kind = ''enum'' AND name = :n COLLATE NOCASE';
    BindText(VQuery.ParamByName('n'), pEnum);
    VQuery.Open;
    if VQuery.Eof then
      Exit;
    VId := VQuery.Fields[0].AsLargeInt;
    VQuery.Next;
    if not VQuery.Eof then
      Exit;   // two enums of that name: ambiguous, stay silent
    VQuery.Close;
    VQuery.SQL.Text := 'SELECT name FROM symbols WHERE parent_id = :p AND kind = ''enum_value'' ORDER BY start_line, start_col, id';
    VQuery.ParamByName('p').AsLargeInt := VId;
    VQuery.Open;
    while not VQuery.Eof do
    begin
      pMembers := pMembers + [VQuery.Fields[0].AsString];
      VQuery.Next;
    end;
    Result := Length(pMembers) > 0;
  finally
    VQuery.Free;
  end;
end;

procedure CheckEnum(const pPass: TPass; const pStore: ISymbolStore; const pComp: TRepoDfmComponent; const pKey: TRepoKey;
  const pFact: TRepoFieldFact; const pDone: TDictionary<string, Boolean>);
var
  VRows: TArray<TRepoEnumValue>;
  VMembers: TArray<string>;
  VIdx: Integer;
  VSame: Boolean;
begin
  if not pFact.IsEnum or (pFact.EnumType = '') or (pComp.Role <> rdrField) or pDone.ContainsKey(UpperCase(pKey.Table + KEY_SEP + pKey.Field)) then
    Exit;
  pDone.Add(UpperCase(pKey.Table + KEY_SEP + pKey.Field), True);
  VRows := pPass.Facts.EnumValuesOf(pFact.EnumType);
  if (Length(VRows) = 0) or not EnumMembers(pStore, pFact.EnumType, VMembers) then
    Exit;
  VSame := Length(VRows) = Length(VMembers);
  for VIdx := 0 to Min(High(VRows), High(VMembers)) do
    if not SameText(VRows[VIdx].Name, VMembers[VIdx]) then
      VSame := False;
  if VSame or Silenced(pPass.Facts, RULE_ENUM_DRIFT, pPass.Form.DatasetKey(pKey.Dataset), pKey.Table, pKey.Field, '') then
    Exit;
  pPass.Found.Add(MakeFinding(RULE_ENUM_DRIFT, pPass.Form, pComp, '',
    Format('Enum %s has %d members in the source but %d DL_ENUMVALUES rows (or other names) for %s.%s',
      [pFact.EnumType, Length(VMembers), Length(VRows), pKey.Table, pKey.Field])));
end;

{ Records where the table of pKey is declared in source. First choice: the UpdateTableName (else TableName, else object)
  line of the dataset pKey names in this form. Second choice, kept only until a dataset is found: the object line of pComp
  itself, the field or grid column bound to the table (a column of a view wired in another module has no dataset here). }
procedure NoteAnchor(const pPass: TPass; const pComp: TRepoDfmComponent; const pKey: TRepoKey);
var
  VComp: TRepoDfmComponent;
  VTable: string;
begin
  VTable := UpperCase(pKey.Table);
  if pPass.Anchors.ContainsKey(VTable) then
    Exit;
  if pKey.Dataset <> '' then
    for VComp in pPass.Form.Components do
      if SameText(VComp.Name, pKey.Dataset) and (VComp.Line > 0) then
      begin
        pPass.Anchors.Add(VTable, MakeFinding('', pPass.Form, VComp,
          if VComp.Value(PROP_UPDATE_TABLE) <> '' then PROP_UPDATE_TABLE else PROP_TABLE_NAME, ''));
        pPass.BoundAnchors.Remove(VTable);
        Exit;
      end;
  if (pComp.Line > 0) and not pPass.BoundAnchors.ContainsKey(VTable) then
    pPass.BoundAnchors.Add(VTable, MakeFinding('', pPass.Form, pComp, '', ''));
end;

procedure CheckForm(const pPass: TPass; const pStore: ISymbolStore; const pEnumDone: TDictionary<string, Boolean>;
  const pTouched, pDeclared: TDictionary<string, Boolean>);
var
  VComp: TRepoDfmComponent;
  VKey: TRepoKey;
  VFact: TRepoFieldFact;
begin
  for VComp in pPass.Form.Components do
  begin
    if pPass.Want[0] or pPass.Want[1] then
      CheckDataset(pPass, VComp);
    if not FieldFact(pPass, VComp, VKey, VFact) then
      Continue;
    pTouched.AddOrSetValue(UpperCase(VKey.Table), True);
    NoteAnchor(pPass, VComp, VKey);
    if VComp.Role = rdrField then
      pDeclared.AddOrSetValue(UpperCase(VKey.Table + KEY_SEP + VKey.Field), True);
    if pPass.Want[2] then
      CheckEnum(pPass, pStore, VComp, VKey, VFact, pEnumDone);
    if pPass.Want[3] then
    begin
      CheckFormat(pPass, VComp, VKey, FormatProp(VComp.Role, PROP_FIELD_DISPLAY, PROP_COLUMN_DISPLAY), VFact.DisplayFormat);
      CheckFormat(pPass, VComp, VKey, FormatProp(VComp.Role, PROP_FIELD_EDIT, PROP_COLUMN_EDIT), VFact.EditFormat);
    end;
    if pPass.Want[4] then
      CheckVisible(pPass, VComp, VKey, VFact);
  end;
end;

{ ---- A17 / A19: repository only ---- }

{ A17 / A19 finding about pTable: on the source line that declares the table (NoteAnchor: dataset, else the first bound
  field / column), the repository file named in the message; only when no source line is known, on line 1 of the
  repository file, with that reason. }
function RepoFinding(const pPass: TPass; const pRule, pRepoFile, pTable, pMessage: string): TLintFinding;
begin
  if pPass.Anchors.TryGetValue(UpperCase(pTable), Result) or pPass.BoundAnchors.TryGetValue(UpperCase(pTable), Result) then
  begin
    Result.RuleId := pRule;
    Result.Message := Format('%s (field repository %s)', [pMessage, ExtractFileName(pRepoFile)]);
    Exit;
  end;
  Result := Default(TLintFinding);
  Result.RuleId := pRule;
  Result.FilePath := pRepoFile;
  Result.Severity := SEVERITY;
  Result.Message := Format('%s; no form line of the project names or binds %s, so the finding sits on the field repository',
    [pMessage, pTable]);
  Result.StartLine := 1;
  Result.EndLine := 1;
  Result.StartCol := 1;
  Result.EndCol := 1;
end;

{ Upper-case TABLE|COLUMN of every column of a foreign-key constraint, and the tables the project's lookups use as keys. }
function ForeignKeyColumns(const pRepo: TFDConnection): TDictionary<string, Boolean>;
var
  VQuery: TFDQuery;
begin
  Result := TDictionary<string, Boolean>.Create;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.SQL.Text := 'SELECT C.TABLE_NAME, K.COLUMN_NAME FROM DL_CONSTRAINTS C JOIN DL_CONSTRAINT_COLUMNS K ' +
      'ON K.CONSTRAINT_NAME = C.CONSTRAINT_NAME WHERE C.KIND = ''FK''';
    if not (HasTable(pRepo, 'DL_CONSTRAINTS') and HasTable(pRepo, 'DL_CONSTRAINT_COLUMNS')) then
      Exit;   // a repository without the constraint tables: nothing is exempted
    VQuery.Open;
    while not VQuery.Eof do
    begin
      Result.AddOrSetValue(UpperCase(VQuery.Fields[0].AsString + KEY_SEP + VQuery.Fields[1].AsString), True);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

procedure CheckUnused(const pPass: TPass; const pStore: ISymbolStore; const pRepoFile: string;
  const pTouched, pDeclared: TDictionary<string, Boolean>);
var
  VNote: string;
  VRepo: TFDConnection;
  VFk, VLookupKeys: TDictionary<string, Boolean>;
  VTable: string;
  VFact, VOther: TRepoFieldFact;
begin
  VRepo := OpenSchemaRepository(pRepoFile, VNote);
  if VRepo = nil then
    Exit;
  VFk := nil;
  VLookupKeys := TDictionary<string, Boolean>.Create;
  try
    VFk := ForeignKeyColumns(VRepo);
    for VOther in pPass.Facts.AllFields do
      if VOther.IsLookup or (VOther.FieldKind = 3) then   // dl:ok magic-literal@0f47 -- REVIEWED 2026-12-03 v165 R3b: FIELD_KIND 3 = lookup (RepoFacts doc)
      begin
        VLookupKeys.AddOrSetValue(UpperCase(VOther.Table + KEY_SEP + VOther.SourceKey), True);
        VLookupKeys.AddOrSetValue(UpperCase(VOther.DestTable + KEY_SEP + VOther.DestKey), True);
      end;
    for VFact in pPass.Facts.AllFields do
    begin
      VTable := UpperCase(VFact.Table);
      if not pTouched.ContainsKey(VTable) or VFact.PrimaryKey or (VFact.FieldKind <> KIND_DATA) then
        Continue;
      if pDeclared.ContainsKey(VTable + KEY_SEP + UpperCase(VFact.Field)) or VFk.ContainsKey(VTable + KEY_SEP + UpperCase(VFact.Field))
        or VLookupKeys.ContainsKey(VTable + KEY_SEP + UpperCase(VFact.Field)) then
        Continue;
      if (FieldUseKinds(IndexConnection(pStore), VFact.Field) <> []) or Silenced(pPass.Facts, RULE_FIELD_UNUSED, '', VFact.Table, VFact.Field, '') then
        Continue;
      pPass.Found.Add(RepoFinding(pPass, RULE_FIELD_UNUSED, pRepoFile, VFact.Table,
        Format('%s.%s is in the field repository but no control, grid column, lookup, persistent field or code of the project uses it',
          [VFact.Table, VFact.Field])));
    end;
  finally
    VLookupKeys.Free;
    VFk.Free;
    VRepo.Free;
  end;
end;

procedure CheckConstraints(const pPass: TPass; const pRepoFile: string; const pTouched: TDictionary<string, Boolean>);
var
  VNote: string;
  VRepo: TFDConnection;
  VQuery: TFDQuery;
  VTable, VName, VKind: string;
begin
  VRepo := OpenSchemaRepository(pRepoFile, VNote);
  if VRepo = nil then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := VRepo;
    VQuery.SQL.Text := 'SELECT C.CONSTRAINT_NAME, C.TABLE_NAME, C.KIND FROM DL_CONSTRAINTS C ' +
      'WHERE C.KIND IN (''UNIQUE'', ''CHECK'', ''FK'') AND NOT EXISTS ' +
      '(SELECT 1 FROM DL_ERROR_MESSAGES M WHERE UPPER(M.CONSTRAINT_NAME) = UPPER(C.CONSTRAINT_NAME)) ORDER BY C.TABLE_NAME, C.CONSTRAINT_NAME';
    if not (HasTable(VRepo, 'DL_CONSTRAINTS') and HasTable(VRepo, 'DL_ERROR_MESSAGES')) then
      Exit;   // a repository without DL_CONSTRAINTS / DL_ERROR_MESSAGES: silent
    VQuery.Open;
    while not VQuery.Eof do
    begin
      VName := VQuery.Fields[0].AsString;
      VTable := VQuery.Fields[1].AsString;
      VKind := VQuery.Fields[2].AsString;
      if pTouched.ContainsKey(UpperCase(VTable)) and not Silenced(pPass.Facts, RULE_CONSTRAINT_NO_MESSAGE, '', VTable, '', VName) then
        pPass.Found.Add(RepoFinding(pPass, RULE_CONSTRAINT_NO_MESSAGE, pRepoFile, VTable,
          Format('%s constraint %s of %s has no DL_ERROR_MESSAGES row; the user sees the raw database error', [VKind, VName, VTable])));
      VQuery.Next;
    end;
  finally
    VQuery.Free;
    VRepo.Free;
  end;
end;

class function TV165RepoExt2Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
const
  IDS: array[0..6] of string = (RULE_KEY_FIELD_DRIFT, RULE_GENERATOR_DRIFT, RULE_ENUM_DRIFT, RULE_DISPLAYFORMAT_DRIFT,
    RULE_VISIBLE_DRIFT, RULE_FIELD_UNUSED, RULE_CONSTRAINT_NO_MESSAGE);
var
  VPass: TPass;
  VForms: TArray<IRepoForm>;
  VForm: IRepoForm;
  VIdx: Integer;
  VAny: Boolean;
  VEnumDone, VTouched, VDeclared: TDictionary<string, Boolean>;
begin
  Result := nil;
  VPass := Default(TPass);
  VAny := False;
  for VIdx := Low(IDS) to High(IDS) do
  begin
    VPass.Want[VIdx] := ACtx.Wants(IDS[VIdx]);
    VAny := VAny or VPass.Want[VIdx];
  end;
  if not VAny then
    Exit;
  VPass.Facts := LintRepoFactsOf(ACtx.Store);
  if VPass.Facts = nil then
    Exit;
  VForms := RepoFormsOf(ACtx.Store, VPass.Facts);
  if Length(VForms) = 0 then
    Exit;
  VPass.Found := TList<TLintFinding>.Create;
  VEnumDone := TDictionary<string, Boolean>.Create;
  VTouched := TDictionary<string, Boolean>.Create;
  VDeclared := TDictionary<string, Boolean>.Create;
  VPass.Anchors := TDictionary<string, TLintFinding>.Create;
  VPass.BoundAnchors := TDictionary<string, TLintFinding>.Create;
  try
    for VForm in VForms do
    begin
      VPass.Form := VForm;
      CheckForm(VPass, ACtx.Store, VEnumDone, VTouched, VDeclared);
    end;
    if VPass.Want[5] then
      CheckUnused(VPass, ACtx.Store, VPass.Facts.RepoFile, VTouched, VDeclared);
    if VPass.Want[6] then
      CheckConstraints(VPass, VPass.Facts.RepoFile, VTouched);
    Result := VPass.Found.ToArray;
  finally
    VPass.BoundAnchors.Free;
    VPass.Anchors.Free;
    VDeclared.Free;
    VTouched.Free;
    VEnumDone.Free;
    VPass.Found.Free;
  end;
end;

end.
