unit DRagLint.FieldRepo.OrmNames;

/// <summary>Reserved words as column and table names (2.7): what the ORM generator writes for a name that Delphi or Firebird reserves.</summary>
/// <remarks>A name that is not reserved comes back as it is, so the units of other tables do not change. The two lists were asked of
/// the tools themselves: each word as a property name compiled with Delphi 13, each word as an alias prepared on Firebird 4 and 5 (both
/// reserve the same words). A Delphi directive (READ, INDEX, DEFAULT) is a legal property name and needs nothing.</remarks>

interface

uses
  System.Classes;

/// <summary>A table or column name as it stands in SQL.</summary>
/// <param name="pName">The name of the repository.</param>
/// <returns>The name in double quotes when Firebird reserves the word, else pName. The letters stay as they are.</returns>
function OrmSqlName(const pName: string): string;

/// <summary>Writes '&amp;' before the columns named with a Delphi keyword.</summary>
/// <param name="pCode">Generated lines; changed where such a name stands behind a dot or as the name of a property. Literals and
/// comments stay as they are, and a second call changes nothing.</param>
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

function OrmSqlName(const pName: string): string;
begin
  Result:= if MatchText(pName, FIREBIRD_RESERVED) then '"' + pName + '"' else pName;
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

procedure EscapeKeywordColumns(pCode: TStrings; const pColumns: TArray<string>);
const
  { what the generator writes before a column name: the field, a parameter, a local variable }
  PREFIXES: array [0 .. 2] of string = ('f', 'A', 'L');
  PAT_COLUMN = '((?<!\.)\.|\bproperty\s+)(%s)\b';
  PAT_PREFIXED = '(?<![\w&])()(%s)\b';
  { a property TRUE hides the constant in the methods of its class, a property DOUBLE the type. Firebird reserves these words;
    a column LENGTH or COPY, which it does not, is left as it is }
  SYSTEM_NAMES: array [0 .. 4] of string = ('TRUE', 'FALSE', 'BOOLEAN', 'DOUBLE', 'INTEGER');
  PAT_SYSTEM = '(?<![\w&.])(?<!property )(?<!\): )()(%s)\b';
var
  Columns: TArray<string>;
  Prefixed: TArray<string>;
  Hidden: TArray<string>;
begin
  Columns:= nil;
  Prefixed:= nil;
  Hidden:= nil;
  for var Column: string in pColumns do
  begin
    if MatchText(Column, DELPHI_KEYWORDS) then
      Columns:= Columns + [Column]
    else if MatchText(Column, SYSTEM_NAMES) then
      Hidden:= Hidden + [Column];
    for var Prefix: string in PREFIXES do
      if MatchText(Prefix + Column, DELPHI_KEYWORDS) then
        Prefixed:= Prefixed + [Prefix + Column];
  end;
  Escape(pCode, Columns, PAT_COLUMN, '&', [roIgnoreCase]);
  { the field of a column OR is fOR; the letters tell it from the keyword 'for' the generator writes in lower case }
  Escape(pCode, Prefixed, PAT_PREFIXED, '&', []);
  Escape(pCode, Hidden, PAT_SYSTEM, 'System.', [roIgnoreCase]);
end;
end.