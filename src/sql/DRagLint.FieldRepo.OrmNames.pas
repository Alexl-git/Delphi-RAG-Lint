unit DRagLint.FieldRepo.OrmNames;

/// <summary>What the ORM generator writes for a column or table name that Delphi or Firebird reserves (2.7), that is no Delphi
/// name, or that hides a name the generated code uses (2.9).</summary>
/// <remarks>A name that is not reserved comes back as it is, so the units of other tables do not change. The two lists were asked of
/// the tools themselves: each word as a property name compiled with Delphi 13, each word as an alias prepared on Firebird 4 and 5 (both
/// reserve the same words). A Delphi directive (READ, INDEX, DEFAULT) is a legal property name and needs nothing.</remarks>

interface

uses
  System.Classes;

/// <summary>A table or column name as it stands in SQL.</summary>
/// <param name="pName">The name of the repository.</param>
/// <param name="pExact">Whether the repository has the letters of the database: False = it was filled by hand, and small letters
/// say nothing about the name in the database.</param>
/// <returns>The name in double quotes when Firebird reserves the word or would read another name without them (small letters,
/// blanks), else pName. The letters stay as they are.</returns>
function OrmSqlName(const pName: string; pExact: Boolean): string;

/// <summary>Whether Firebird reads a name without quotes as it is written (2.9).</summary>
/// <param name="pName">The name.</param>
/// <param name="pExact">False = small letters stand for capital ones.</param>
/// <returns>True for capital letters, digits, '_' and '$' behind a capital letter; a reserved word is not looked for.</returns>
function IsPlainSqlName(const pName: string; pExact: Boolean): Boolean;

/// <summary>A table or column name as a Delphi name (2.9).</summary>
/// <param name="pName">The name of the repository.</param>
/// <returns>pName with '_' for every character a Delphi name cannot have; a first letter in upper case, and '_' before a first
/// digit. A name of capital letters, digits and '_' comes back as it is.</returns>
function OrmIdentifier(const pName: string): string;

/// <summary>The columns of one table as Delphi names, all different (2.9).</summary>
/// <param name="pColumns">The column names.</param>
/// <returns>One name per column, in their order: OrmIdentifier, with _2, _3, .. where another column has that name. A column whose
/// name is a Delphi name keeps it, except MODIFIED and FMODIFIED.</returns>
/// <remarks>The generated setters and services write the change flag of the base class as Modified and fModified. A property with that
/// name would take the value instead: a Boolean column was saved as True, another type did not compile. So it is MODIFIED_2.</remarks>
function OrmColumnIdentifiers(const pColumns: TArray<string>): TArray<string>;

/// <summary>Why no class can be written for a table with these names (2.9).</summary>
/// <param name="pTable">The table.</param>
/// <param name="pColumns">Its columns.</param>
/// <returns>'' = it can; else the sentence that names the first column in the way.</returns>
function OrmNameProblem(const pTable: string; const pColumns: TArray<string>): string;

/// <summary>Writes '&amp;' before the columns named with a Delphi keyword, the unit before an RTL name a column hides, and another
/// field name for a column X beside a column FX, whose property has the name of that field.</summary>
/// <param name="pCode">Generated lines. Literals and comments stay as they are, and a second call changes nothing.</param>
/// <param name="pColumns">The column names of the table, as identifiers.</param>
procedure EscapeKeywordColumns(pCode: TStrings; const pColumns: TArray<string>);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions;

const
  DELPHI_KEYWORDS: array [0 .. 63] of string = (
    'AND', 'ARRAY', 'AS', 'ASM', 'BEGIN', 'CASE', 'CLASS', 'CONST', 'CONSTRUCTOR', 'DESTRUCTOR', 'DISPINTERFACE', 'DIV', 'DO',
    'DOWNTO', 'ELSE', 'END', 'EXCEPT', 'EXPORTS', 'FILE', 'FINALIZATION', 'FINALLY', 'FOR', 'FUNCTION', 'GOTO', 'IF',
    'IMPLEMENTATION', 'IN', 'INHERITED', 'INITIALIZATION', 'INLINE', 'INTERFACE', 'IS', 'LABEL', 'LIBRARY', 'MOD', 'NIL', 'NOT',
    'OBJECT', 'OF', 'OR', 'PACKED', 'PROCEDURE', 'PROGRAM', 'PROPERTY', 'RAISE', 'RECORD', 'REPEAT', 'RESOURCESTRING', 'SET',
    'SHL', 'SHR', 'STRING', 'THEN', 'THREADVAR', 'TO', 'TRY', 'TYPE', 'UNIT', 'UNTIL', 'USES', 'VAR', 'WHILE', 'WITH', 'XOR');

  FIREBIRD_RESERVED: array [0 .. 207] of string = (
    'ADD', 'ADMIN', 'ALL', 'ALTER', 'AND', 'ANY', 'AS', 'AT', 'BEGIN', 'BETWEEN', 'BIGINT', 'BINARY', 'BIT_LENGTH', 'BLOB',
    'BOOLEAN', 'BOTH', 'BY', 'CASE', 'CAST', 'CHAR', 'CHAR_LENGTH', 'CHARACTER', 'CHARACTER_LENGTH', 'CHECK', 'CLOSE', 'COLLATE',
    'COLUMN', 'COMMIT', 'CONNECT', 'CONSTRAINT', 'CORR', 'COUNT', 'COVAR_POP', 'COVAR_SAMP', 'CREATE', 'CROSS', 'CURRENT',
    'CURRENT_CONNECTION', 'CURRENT_DATE', 'CURRENT_ROLE', 'CURRENT_TIME', 'CURRENT_TIMESTAMP', 'CURRENT_TRANSACTION',
    'CURRENT_USER', 'CURSOR', 'DATE', 'DAY', 'DEC', 'DECFLOAT', 'DECIMAL', 'DECLARE', 'DEFAULT', 'DELETE', 'DELETING',
    'DETERMINISTIC', 'DISCONNECT', 'DISTINCT', 'DOUBLE', 'DROP', 'ELSE', 'END', 'ESCAPE', 'EXECUTE', 'EXISTS', 'EXTERNAL',
    'EXTRACT', 'FALSE', 'FETCH', 'FILTER', 'FLOAT', 'FOR', 'FOREIGN', 'FROM', 'FULL', 'FUNCTION', 'GDSCODE', 'GLOBAL', 'GRANT',
    'GROUP', 'HAVING', 'HOUR', 'IN', 'INDEX', 'INNER', 'INSENSITIVE', 'INSERT', 'INSERTING', 'INT', 'INT128', 'INTEGER', 'INTO',
    'IS', 'JOIN', 'LATERAL', 'LEADING', 'LEFT', 'LIKE', 'LOCAL', 'LOCALTIME', 'LOCALTIMESTAMP', 'LONG', 'LOWER', 'MAX', 'MERGE',
    'MIN', 'MINUTE', 'MONTH', 'NATIONAL', 'NATURAL', 'NCHAR', 'NO', 'NOT', 'NULL', 'NUMERIC', 'OCTET_LENGTH', 'OF', 'OFFSET',
    'ON', 'ONLY', 'OPEN', 'OR', 'ORDER', 'OUTER', 'OVER', 'PARAMETER', 'PLAN', 'POSITION', 'POST_EVENT', 'PRECISION', 'PRIMARY',
    'PROCEDURE', 'PUBLICATION', 'REAL', 'RECORD_VERSION', 'RECREATE', 'RECURSIVE', 'REFERENCES', 'REGR_AVGX', 'REGR_AVGY',
    'REGR_COUNT', 'REGR_INTERCEPT', 'REGR_R2', 'REGR_SLOPE', 'REGR_SXX', 'REGR_SXY', 'REGR_SYY', 'RELEASE', 'RESETTING', 'RETURN',
    'RETURNING_VALUES', 'RETURNS', 'REVOKE', 'RIGHT', 'ROLLBACK', 'ROW', 'ROW_COUNT', 'ROWS', 'SAVEPOINT', 'SCROLL', 'SECOND',
    'SELECT', 'SENSITIVE', 'SET', 'SIMILAR', 'SMALLINT', 'SOME', 'SQLCODE', 'SQLSTATE', 'START', 'STDDEV_POP', 'STDDEV_SAMP',
    'SUM', 'TABLE', 'THEN', 'TIME', 'TIMESTAMP', 'TIMEZONE_HOUR', 'TIMEZONE_MINUTE', 'TO', 'TRAILING', 'TRIGGER', 'TRIM', 'TRUE',
    'UNBOUNDED', 'UNION', 'UNIQUE', 'UNKNOWN', 'UPDATE', 'UPDATING', 'UPPER', 'USER', 'USING', 'VALUE', 'VALUES', 'VAR_POP',
    'VAR_SAMP', 'VARBINARY', 'VARCHAR', 'VARIABLE', 'VARYING', 'VIEW', 'WHEN', 'WHERE', 'WHILE', 'WINDOW', 'WITH', 'WITHOUT',
    'YEAR');

function IsPlainSqlName(const pName: string; pExact: Boolean): Boolean;
begin
  var Name: string:= if pExact then pName else UpperCase(pName);
  Result:= (Name <> '') and CharInSet(Name[1], ['A'..'Z']);
  for var Letter: Char in Name do
    Result:= Result and CharInSet(Letter, ['A'..'Z', '0'..'9', '_', '$']);
end;

function OrmSqlName(const pName: string; pExact: Boolean): string;
begin
  Result:= if MatchText(pName, FIREBIRD_RESERVED) or not IsPlainSqlName(pName, pExact) then '"' + pName + '"' else pName;
end;

function OrmIdentifier(const pName: string): string;
begin
  Result:= pName;
  for var I: Integer:= 1 to Length(Result) do
    if not CharInSet(Result[I], ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
      Result[I]:= '_';
  if (Result = '') or CharInSet(Result[1], ['0'..'9']) then
    Result:= '_' + Result;
  Result[1]:= UpCase(Result[1]);
end;

function OrmColumnIdentifiers(const pColumns: TArray<string>): TArray<string>;
const
  { the change flag of the base class, as property and as field }
  FLAG_NAMES: array [0 .. 1] of string = ('MODIFIED', 'FMODIFIED');
begin
  Result:= nil;
  SetLength(Result, Length(pColumns));
  for var Regular: Boolean in [True, False] do
    for var I: Integer:= 0 to High(pColumns) do
    begin
      var Name: string:= OrmIdentifier(pColumns[I]);
      if ((Name = pColumns[I]) and not MatchText(Name, FLAG_NAMES)) <> Regular then
        Continue;
      var Free: string:= Name;
      var Number: Integer:= 1;
      while MatchText(Free, Result) or MatchText(Free, FLAG_NAMES) do
      begin
        Inc(Number);
        Free:= Name + '_' + Number.ToString;
      end;
      Result[I]:= Free;
    end;
end;

function OrmNameProblem(const pTable: string; const pColumns: TArray<string>): string;
const
  { the methods a generated class declares or gets from its base; a property cannot have the name of one (E2004) }
  CLASS_METHODS: array [0 .. 9] of string = ('ASSIGN', 'ASSIGNTO', 'BINREAD', 'BINWRITE', 'CREATE', 'DEFINEPROPERTIES', 'DESTROY',
    'INITIALIZE', 'READER', 'WRITER');
  PAT_WRITABLE = '^[ !#-&(-z|~]*$';
begin
  Result:= '';
  var Names: TArray<string>:= OrmColumnIdentifiers(pColumns);
  var Writable: TRegEx:= TRegEx.Create(PAT_WRITABLE);
  if not Writable.IsMatch(pTable) then
    Exit(Format('the name of the table %s has a quotation mark, a brace or a letter outside ASCII; give the table another name', [pTable]));
  for var I: Integer:= 0 to High(pColumns) do
  begin
    if not Writable.IsMatch(pColumns[I]) then
      Exit(Format('the name of the column %s.%s has a quotation mark, a brace or a letter outside ASCII; give the column another name', [pTable, pColumns[I]]));
    if MatchText(Names[I], CLASS_METHODS) then
      Exit(Format('the column %s.%s would be a property with the name of the %s; give the column another name', [pTable, pColumns[I],
        if SameText(Names[I], 'CREATE') then 'constructor' else 'method ' + Names[I]]));
    if (StartsText('GET', Names[I]) or StartsText('SET', Names[I])) and MatchText(Names[I].Substring(Length('GET')), Names) then
      Exit(Format('the column %s.%s would be a property with the name of a method that reads or writes the column %s; give the column another name',
        [pTable, pColumns[I], Names[I].Substring(Length('GET'))]));
  end;
end;

{ pBefore goes before the names of pNames in pCode where pPattern (%s = the names) finds them outside literals and comments }
procedure Escape(pCode: TStrings; const pNames: TArray<string>; const pPattern, pBefore: string; pOptions: TRegExOptions);
const
  PAT_SKIP = '''(?:[^'']|'''')*''(*SKIP)(*F)|//.*(*SKIP)(*F)|\{[^}]*\}(*SKIP)(*F)|';
begin
  if pNames = nil then
    Exit;
  var Use: TRegEx:= TRegEx.Create(PAT_SKIP + Format(pPattern, [string.Join('|', pNames)]), pOptions);
  for var I: Integer:= 0 to pCode.Count - 1 do
    pCode[I]:= Use.Replace(pCode[I], '$1' + pBefore + '$2');
end;

{ another name for a field, wherever it stands outside literals and comments; the letters tell fX from the property FX }
procedure Rename(pCode: TStrings; const pField, pNew: string);
const
  PAT_FIELD = '''(?:[^'']|'''')*''(*SKIP)(*F)|//.*(*SKIP)(*F)|(?<![\w&])%s\b';
begin
  var Use: TRegEx:= TRegEx.Create(Format(PAT_FIELD, [pField]));
  for var I: Integer:= 0 to pCode.Count - 1 do
    pCode[I]:= Use.Replace(pCode[I], pNew);
end;

type
  { a unit, and the names of it that generated classes use }
  TRtlNames = array [0 .. 1] of string;

procedure EscapeKeywordColumns(pCode: TStrings; const pColumns: TArray<string>);
const
  { what the generator writes before a column name: the field, a parameter, a local variable }
  PREFIXES: array [0 .. 2] of string = ('f', 'A', 'L');
  PAT_COLUMN = '((?<!\.)\.|\bproperty\s+)(%s)\b';
  PAT_PREFIXED = '(?<![\w&])()(%s)\b';
  { a property TRUE hides the constant in the methods of its class, a property LENGTH the function: the generated lines name the
    unit. SetLength is hidden by the setter of a column LENGTH too }
  RTL_NAMES: array [0 .. 5] of TRtlNames = (
    ('System', 'TRUE,FALSE,BOOLEAN,DOUBLE,INTEGER,BYTE,SMALLINT,INT64,CURRENCY,EXTENDED,SINGLE,SHORTINT,WORD,CARDINAL,UINT64,TDATE,TTIME,' +
      'TDATETIME,TARRAY,LENGTH,SETLENGTH,COPY,SIZEOF,LOW,ORD,ASSIGNED'),
    ('System.SysUtils', 'TBYTES,ECONVERTERROR,STRTODATE,STRTOTIME,STRTODATETIME,ENCODEDATE,ENCODETIME,FORMATSETTINGS'),
    ('System.Classes', 'TCOMPONENT,TPERSISTENT,TSTREAM,TMEMORYSTREAM,TSTRINGLIST,TFILER,TREADER,TWRITER'),
    ('Data.SqlTimSt', 'TSQLTIMESTAMP,TSQLTIMESTAMPOFFSET,NULLSQLTIMESTAMP,NULLSQLTIMESTAMPOFFSET,STRTOSQLTIMESTAMP'),
    ('Data.FmtBcd', 'TBCD,NULLBCD'),
    ('uMicBinaryStream', 'TMICBINARYWRITER,TMICBINARYREADER,EMICSTREAMERROR'));
  PAT_RTL = '(?<![\w&.])(?<!property )(?<!procedure )(?<!function )(?<!read )(?<!write )(?<!\): )()(%s)\b';
  GETTER = 'GET';
  SETTER = 'SET';
var
  Columns: TArray<string>;
  Prefixed: TArray<string>;
begin
  Columns:= nil;
  Prefixed:= nil;
  for var Column: string in pColumns do
  begin
    if MatchText('f' + Column, pColumns) then
    begin
      { X beside FX: the field is fX_, the property and the names in the streams stay }
      var Count: Integer:= 1;
      while MatchText(Column + StringOfChar('_', Count), pColumns) or MatchText('f' + Column + StringOfChar('_', Count), pColumns) do
        Inc(Count);
      var Free: string:= Column + StringOfChar('_', Count);
      Rename(pCode, 'f' + Column, 'f' + Free);
    end;
    if MatchText(Column, DELPHI_KEYWORDS) then
      Columns:= Columns + [Column];
    for var Prefix: string in PREFIXES do
      if MatchText(Prefix + Column, DELPHI_KEYWORDS) then
        Prefixed:= Prefixed + [Prefix + Column];
  end;
  Escape(pCode, Columns, PAT_COLUMN, '&', [roIgnoreCase]);
  { the field of a column OR is fOR; the letters tell it from the keyword 'for' the generator writes in lower case }
  Escape(pCode, Prefixed, PAT_PREFIXED, '&', []);
  for var Rtl: TRtlNames in RTL_NAMES do
  begin
    var Hidden: TArray<string>:= nil;
    for var Name: string in Rtl[1].Split([',']) do
      if MatchText(Name, pColumns) or ((StartsStr(GETTER, Name) or StartsStr(SETTER, Name)) and MatchText(Name.Substring(Length(GETTER)), pColumns)) then
        Hidden:= Hidden + [Name];
    Escape(pCode, Hidden, PAT_RTL, Rtl[0] + '.', [roIgnoreCase]);
  end;
end;
end.