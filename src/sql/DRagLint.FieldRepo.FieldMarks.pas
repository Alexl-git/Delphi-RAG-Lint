unit DRagLint.FieldRepo.FieldMarks;

{ drag-lint 2.15 -- lane SCHEMA315: the two texts repository schema 15 adds to a field: LONG_LABEL, the optional long text beside
  the short DISPLAY_LABEL, and SENSITIVE, the kind of sensitive data the field holds. Both are entered by hand; no reader of forms
  and no generator writes them. }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema;

const
  /// <summary>What SENSITIVE can hold.</summary>
  SENSITIVE_KINDS: array[0..4] of string = ('personal', 'health', 'financial', 'secret', 'other');
  /// <summary>The value of --set that takes a mark away.</summary>
  SENSITIVE_NONE = 'none';

type
  /// <summary>A --set that cannot be done: its form, an unknown field, an unknown kind, a text that does not fit.</summary>
  EFieldMarkError = class(ERepoError);

  /// <summary>Which of the two texts is meant.</summary>
  TFieldMarkKind = (fmLongLabel, fmSensitive);

  /// <summary>A field and its texts.</summary>
  TFieldMark = record
    /// <summary>The field, spelled as stored; TableName can be a dataset home (@form.dataset).</summary>
    TableName, FieldName: string;
    /// <summary>DISPLAY_LABEL, what forms and grids show; '' = none.</summary>
    ShortLabel: string;
    /// <summary>LONG_LABEL; '' = none.</summary>
    LongLabel: string;
    /// <summary>One of SENSITIVE_KINDS; '' = not marked.</summary>
    Sensitive: string;
    /// <summary>TABLE.FIELD.</summary>
    /// <returns>Spelled as stored.</returns>
    function Path: string;
  end;

/// <summary>The fields that have the asked text.</summary>
/// <param name="pRepo">An open repository; not owned, read only.</param>
/// <param name="pKind">Which text.</param>
/// <param name="pTable">Only this table; '' = all. Case does not count.</param>
/// <returns>In the order of table and field; nil below schema 15.</returns>
function LoadFieldMarks(pRepo: TFDConnection; pKind: TFieldMarkKind; const pTable: string = ''): TArray<TFieldMark>;

/// <summary>Stores one text of one field.</summary>
/// <param name="pRepo">A repository of schema 15 in a transaction of the caller.</param>
/// <param name="pKind">Which text.</param>
/// <param name="pAssignment">TABLE.FIELD=value. For the long label the rest of the line is the text and an empty one takes it away;
/// for the mark it is one of SENSITIVE_KINDS, or none.</param>
/// <returns>The field as it is now.</returns>
/// <exception cref="EFieldMarkError">Wrong form, no such field, an unknown kind, more than 220 characters or a line break.</exception>
function SetFieldMark(pRepo: TFDConnection; pKind: TFieldMarkKind; const pAssignment: string): TFieldMark;

/// <summary>What to do when the file is too old to hold the texts.</summary>
/// <param name="pRepo">An open repository.</param>
/// <param name="pPath">Its file, for the text.</param>
/// <returns>'' for schema 15 or newer.</returns>
function FieldMarkSchemaNote(pRepo: TFDConnection; const pPath: string): string;

implementation

uses
  System.StrUtils,
  DRagLint.Sql.WideBind;

const
  COLUMNS: array[TFieldMarkKind] of string = (REPO_COL_LONG_LABEL, REPO_COL_SENSITIVE);
  SQL_FIELDS = 'SELECT "TABLE_NAME", "FIELD_NAME", COALESCE("DISPLAY_LABEL", ''''), COALESCE("LONG_LABEL", ''''), COALESCE("SENSITIVE", '''') ' +
    'FROM "DL_FIELDS_INFO" WHERE ';
  BY_TABLE = ' AND UPPER("TABLE_NAME") = UPPER(:T)';

function TFieldMark.Path: string;
begin
  Result := TableName + '.' + FieldName;
end;

function ReadMarks(pRepo: TFDConnection; const pWhere: string; const pValues: array of Variant): TArray<TFieldMark>;
const
  C_TABLE = 0;
  C_FIELD = 1;
  C_SHORT = 2;
  C_LONG = 3;
  C_SENSITIVE = 4;
var
  VQuery: TFDQuery;
  VMark: TFieldMark;
begin
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, SQL_FIELDS + pWhere + ' ORDER BY "TABLE_NAME", "FIELD_NAME"', pValues);
    while not VQuery.Eof do
    begin
      VMark.TableName := VQuery.Fields[C_TABLE].AsString;
      VMark.FieldName := VQuery.Fields[C_FIELD].AsString;
      VMark.ShortLabel := VQuery.Fields[C_SHORT].AsString;
      VMark.LongLabel := VQuery.Fields[C_LONG].AsString;
      VMark.Sensitive := VQuery.Fields[C_SENSITIVE].AsString;
      Result := Result + [VMark];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function LoadFieldMarks(pRepo: TFDConnection; pKind: TFieldMarkKind; const pTable: string): TArray<TFieldMark>;
var
  VWhere: string;
begin
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_MARKS then
    Exit(nil);
  VWhere := 'COALESCE("' + COLUMNS[pKind] + '", '''') <> ''''';
  Result := if pTable = '' then ReadMarks(pRepo, VWhere, []) else ReadMarks(pRepo, VWhere + BY_TABLE, [pTable]);
end;

{ The value as it is stored; '' = NULL. }
function CheckedValue(pKind: TFieldMarkKind; const pText: string): string;
const
  FIRST_PRINTABLE = ' ';
var
  VChar: Char;
begin
  Result := Trim(pText);
  if pKind = fmSensitive then
  begin
    Result := Result.ToLower;
    if Result = SENSITIVE_NONE then
      Exit('');
    if not MatchStr(Result, SENSITIVE_KINDS) then
      raise EFieldMarkError.CreateFmt('unknown kind "%s": give %s or %s', [Result, string.Join(', ', SENSITIVE_KINDS), SENSITIVE_NONE]);
    Exit;
  end;
  if Length(Result) > LONG_LABEL_LEN then
    raise EFieldMarkError.CreateFmt('the text has %d characters, the longest is %d: %s', [Length(Result), LONG_LABEL_LEN, Result]);
  for VChar in Result do
    if VChar < FIRST_PRINTABLE then
      raise EFieldMarkError.Create('a long label is one line without control characters');
end;

function SetFieldMark(pRepo: TFDConnection; pKind: TFieldMarkKind; const pAssignment: string): TFieldMark;
const
  SQL_SET = 'UPDATE "DL_FIELDS_INFO" SET "%s" = NULLIF(:V, '''') WHERE "TABLE_NAME" = :T AND "FIELD_NAME" = :F';
var
  VEquals, VDot: Integer;
  VName, VTable, VField, VValue: string;
  VFound: TArray<TFieldMark>;
begin
  VEquals := pAssignment.IndexOf('=');
  VName := Trim(pAssignment.Substring(0, VEquals));
  VDot := VName.LastIndexOf('.'); // the table can be a dataset home with dots
  if (VEquals < 0) or (VDot <= 0) or VName.EndsWith('.') then
    raise EFieldMarkError.CreateFmt('"%s" is not TABLE.FIELD=value', [pAssignment]);
  VTable := VName.Substring(0, VDot);
  VField := VName.Substring(VDot + 1);
  VValue := CheckedValue(pKind, pAssignment.Substring(VEquals + 1));
  VFound := ReadMarks(pRepo, 'UPPER("FIELD_NAME") = UPPER(:F)' + BY_TABLE, [VField, VTable]);
  if VFound = nil then
    raise EFieldMarkError.CreateFmt('the repository has no field %s', [VName]);
  if Length(VFound) > 1 then
    raise EFieldMarkError.CreateFmt('%s is ambiguous: the repository has %s and %s', [VName, VFound[0].Path, VFound[1].Path]);
  Result := VFound[0];
  ExecWide(pRepo, Format(SQL_SET, [COLUMNS[pKind]]), [VValue, Result.TableName, Result.FieldName]);
  if pKind = fmLongLabel then
    Result.LongLabel := VValue
  else
    Result.Sensitive := VValue;
end;

function FieldMarkSchemaNote(pRepo: TFDConnection; const pPath: string): string;
begin
  Result := '';
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_MARKS then
    Result := Format('the repository is schema %d, long labels and sensitive marks need schema %d. The step is yours to make, because a ' +
      'drag-lint before 2.15 cannot open the file afterwards: drag-lint repo migrate --apply --repo "%s" (--undo --apply goes back)',
      [RepoSchemaVersion(pRepo), REPO_SCHEMA_VERSION_MARKS, pPath]);
end;

end.
