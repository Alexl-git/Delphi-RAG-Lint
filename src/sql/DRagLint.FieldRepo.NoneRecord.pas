unit DRagLint.FieldRepo.NoneRecord;

{ drag-lint 2.6 lane ORMNONE26: the none record of a parent table -- the row with key 0 or 'N/A' that child rows without a
  real parent point to, because the columns hold no NULL. One DL_META row per table, so it is repository data without a
  schema step. repo ddl writes its INSERT into phase 2 (DRagLint.FieldRepo.RegenDdl), seed-fb --ddl reads it back
  (DRagLint.FieldRepo.FbDdl). }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema;

const
  /// <summary>Prefix of the DL_META key of a none record; the table name follows.</summary>
  NONE_RECORD_META_PREFIX = 'none:';
  /// <summary>The value that takes a record away: TABLE:off.</summary>
  NONE_RECORD_OFF = 'off';

type
  /// <summary>A none record that cannot be used; the message names the table and the reason.</summary>
  ENoneRecordError = class(ERepoError);

  /// <summary>The none record of one table: the columns that are given, with their values.</summary>
  /// <remarks>Text form: TABLE:COLUMN=value;COLUMN=value... or TABLE:off. A value is an SQL literal in 7-bit ASCII (0, 'N/A',
  /// x'00', DATE '2000-01-01', TRUE, NULL) or a context variable such as CURRENT_TIMESTAMP. A plain record, no ownership.</remarks>
  TNoneRecord = record
    /// <summary>The table; compared without case.</summary>
    Table: string;
    /// <summary>True for TABLE:off; Columns is empty then.</summary>
    IsOff: Boolean;
    /// <summary>The given columns, in the order given.</summary>
    Columns: TArray<string>;
    /// <summary>One value per entry of Columns.</summary>
    Values: TArray<string>;
    /// <summary>The value given for a column.</summary>
    /// <param name="pColumn">Column name; compared without case.</param>
    /// <returns>The value; '' when the column is not given.</returns>
    function ValueOf(const pColumn: string): string;
    /// <summary>The part after the table name, as it is stored.</summary>
    /// <returns>COLUMN=value pairs joined with ';', or off.</returns>
    function Text: string;
  end;

/// <summary>Reads every --none-record value of one run.</summary>
/// <param name="pOptions">The values in command line order.</param>
/// <returns>One record per value.</returns>
/// <exception cref="ENoneRecordError">No table or no value, a pair without '=', a value that is no SQL literal, a column or a
/// table given twice, a table name or a record too long for DL_META.</exception>
function ParseNoneRecords(const pOptions: TArray<string>): TArray<TNoneRecord>;

/// <summary>Finds the record of a table.</summary>
/// <param name="pRecords">The records to search.</param>
/// <param name="pTable">Table name; compared without case.</param>
/// <returns>Its index in pRecords, also with IsOff; -1 when there is none.</returns>
function NoneRecordIndex(const pRecords: TArray<TNoneRecord>; const pTable: string): Integer;

/// <summary>The records in force: the saved ones with the ones of this run on top.</summary>
/// <param name="pSaved">The saved records.</param>
/// <param name="pRun">The records of the run; each replaces the whole saved record of its table.</param>
/// <returns>pSaved without the tables of pRun, then pRun; without the records that are off.</returns>
function MergeNoneRecords(const pSaved, pRun: TArray<TNoneRecord>): TArray<TNoneRecord>;

/// <summary>The saved none records of a repository.</summary>
/// <param name="pRepo">An open repository.</param>
/// <returns>One record per DL_META row none:TABLE, ordered by key.</returns>
/// <exception cref="ENoneRecordError">A stored text cannot be read (edited by hand).</exception>
function LoadNoneRecords(pRepo: TFDConnection): TArray<TNoneRecord>;

/// <summary>Saves none records, one DL_META row per table; a record that is off removes the row of its table.</summary>
/// <param name="pRepo">A repository open for writing.</param>
/// <param name="pRecords">The records to save.</param>
procedure SaveNoneRecords(pRepo: TFDConnection; const pRecords: TArray<TNoneRecord>);

/// <summary>True for a value a key column of a none record may have.</summary>
/// <param name="pValue">An SQL literal.</param>
/// <returns>True for the number 0 (also x'00') and for 'N/A' (any case, trailing blanks allowed).</returns>
function IsNoneKey(const pValue: string): Boolean;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  System.RegularExpressions;

const
  { declared widths of DL_META.META_KEY and META_VALUE }
  META_KEY_WIDTH = 63;
  META_VALUE_WIDTH = 1000;
  QUOTE = '''';
  { a number; a quoted text, alone or behind x / a type / a character set; a word that stands for a value }
  VALUE_PATTERN = '\A(?:[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:E[+-]?\d+)?' +
    '|(?:X|DATE|TIME|TIMESTAMP|_[A-Z][A-Z0-9_]*)?\s*''(?:[\x20-\x26\x28-\x7E]|'''')*''' +
    '|TRUE|FALSE|NULL|USER|CURRENT_(?:DATE|USER|ROLE)|(?:CURRENT_TIME|CURRENT_TIMESTAMP|LOCALTIME|LOCALTIMESTAMP)(?:\s*\(\s*\d\s*\))?)\z';
  NONE_KEY_PATTERN = '\A(?:[+-]?0+(?:\.0*)?|X''(?:00)+''|''N/A\s*'')\z';

procedure Refuse(const pTable, pReason: string); noreturn;
begin
  raise ENoneRecordError.CreateFmt('none record of %s: %s', [pTable, pReason]);
end;

{ TNoneRecord }

function TNoneRecord.ValueOf(const pColumn: string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(Columns) do
    if SameText(Columns[I], pColumn) then
      Exit(Values[I]);
end;

function TNoneRecord.Text: string;
var
  Pairs: TArray<string>;
begin
  if IsOff then
    Exit(NONE_RECORD_OFF);
  SetLength(Pairs, Length(Columns));
  for var I: Integer:= 0 to High(Columns) do
    Pairs[I]:= Columns[I] + '=' + Values[I];
  Result:= string.Join(';', Pairs);
end;

{ the parts between the ';' that stand outside quoted text }
function SplitPairs(const pText: string): TArray<string>;
begin
  Result:= nil;
  var Quoted: Boolean:= False;
  var From: Integer:= 0;
  for var I: Integer:= 0 to pText.Length - 1 do
  begin
    if pText.Chars[I] = QUOTE then
      Quoted:= not Quoted;
    if (pText.Chars[I] = ';') and not Quoted then
    begin
      Result:= Result + [pText.Substring(From, I - From).Trim];
      From:= I + 1;
    end;
  end;
  Result:= Result + [pText.Substring(From).Trim];
end;

procedure ReadPair(var pRecord: TNoneRecord; const pPair: string);
begin
  var At: Integer:= pPair.IndexOf('=');
  var Column: string:= pPair.Substring(0, At).Trim;
  if (At < 0) or (Column = '') then
    Refuse(pRecord.Table, '"' + pPair + '" is no <COLUMN>=<value>');
  var Value: string:= pPair.Substring(At + 1).Trim;
  if not TRegEx.IsMatch(Value, VALUE_PATTERN, [roIgnoreCase]) then
    Refuse(pRecord.Table, Format('%s = %s is no SQL literal in 7-bit ASCII (a text needs single quotes, e.g. ''N/A'')', [Column, Value]));
  if pRecord.ValueOf(Column) <> '' then
    Refuse(pRecord.Table, 'the column ' + Column + ' is given twice');
  pRecord.Columns:= pRecord.Columns + [Column];
  pRecord.Values:= pRecord.Values + [Value];
end;

{ one TABLE:COLUMN=value;... or TABLE:off }
function ParseNoneRecord(const pOption: string): TNoneRecord;  // dl:ok duplicate-code@1675 -- REVIEWED 2026-12-24 ORMNONE26: the frame of ParseDomainBind (NAME:key=value, off / none); the two differ in the pair syntax, the error class and every message, a shared routine would take all of them as parameters
begin
  Result:= Default(TNoneRecord);
  var At: Integer:= pOption.IndexOf(':');
  if At >= 0 then
    Result.Table:= pOption.Substring(0, At).Trim;
  var Value: string:= pOption.Substring(At + 1).Trim;
  if (Result.Table = '') or (Value = '') then
    raise ENoneRecordError.CreateFmt('none record "%s": give "<TABLE>:<COLUMN>=<value>;..." or "<TABLE>:%s"', [pOption, NONE_RECORD_OFF]);
  if Length(NONE_RECORD_META_PREFIX) + Length(Result.Table) > META_KEY_WIDTH then
    Refuse(Result.Table, Format('the table name is longer than %d characters', [META_KEY_WIDTH - Length(NONE_RECORD_META_PREFIX)]));
  Result.IsOff:= SameText(Value, NONE_RECORD_OFF);
  if Result.IsOff then
    Exit;
  for var Pair: string in SplitPairs(Value) do
    if Pair <> '' then
      ReadPair(Result, Pair);
  if Length(Result.Text) > META_VALUE_WIDTH then
    Refuse(Result.Table, Format('the record is longer than %d characters; leave out the columns whose default fits', [META_VALUE_WIDTH]));
end;

function ParseNoneRecords(const pOptions: TArray<string>): TArray<TNoneRecord>;
begin
  Result:= nil;
  for var Option: string in pOptions do
  begin
    var Rec: TNoneRecord:= ParseNoneRecord(Option);
    if NoneRecordIndex(Result, Rec.Table) >= 0 then
      Refuse(Rec.Table, 'the table is given twice; put all columns into one record');
    Result:= Result + [Rec];
  end;
end;

function NoneRecordIndex(const pRecords: TArray<TNoneRecord>; const pTable: string): Integer;
begin
  for var I: Integer:= 0 to High(pRecords) do
    if SameText(pRecords[I].Table, pTable) then
      Exit(I);
  Result:= -1;
end;

function MergeNoneRecords(const pSaved, pRun: TArray<TNoneRecord>): TArray<TNoneRecord>;
begin
  Result:= nil;
  for var Rec: TNoneRecord in pSaved do
    if NoneRecordIndex(pRun, Rec.Table) < 0 then
      Result:= Result + [Rec];
  for var Rec: TNoneRecord in pRun do
    if not Rec.IsOff then
      Result:= Result + [Rec];
end;

function LoadNoneRecords(pRepo: TFDConnection): TArray<TNoneRecord>;
begin
  Result:= nil;
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= pRepo;
    OpenWide(Q, 'SELECT META_KEY, META_VALUE FROM DL_META WHERE substr(META_KEY, 1, :L) = :P ORDER BY META_KEY',
      [Length(NONE_RECORD_META_PREFIX), NONE_RECORD_META_PREFIX]);
    while not Q.Eof do
    begin
      Result:= Result + [ParseNoneRecord(Q.Fields[0].AsString.Substring(Length(NONE_RECORD_META_PREFIX)) + ':' + Q.Fields[1].AsString)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure SaveNoneRecords(pRepo: TFDConnection; const pRecords: TArray<TNoneRecord>);
begin
  for var Rec: TNoneRecord in pRecords do
  begin
    ExecWide(pRepo, 'DELETE FROM DL_META WHERE upper(META_KEY) = upper(:K)', [NONE_RECORD_META_PREFIX + Rec.Table]);  // dl:ok query-in-loop@20c6 -- REVIEWED 2026-12-24 ORMNONE26: one SQLite delete per given record, a handful per run; each table name is its own parameter
    if not Rec.IsOff then
      SetRepoMeta(pRepo, NONE_RECORD_META_PREFIX + Rec.Table, Rec.Text);
  end;
end;

function IsNoneKey(const pValue: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pValue, NONE_KEY_PATTERN, [roIgnoreCase]);
end;

end.
