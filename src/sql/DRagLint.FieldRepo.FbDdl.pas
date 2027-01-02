unit DRagLint.FieldRepo.FbDdl;

{ drag-lint 1.53 -- lane FR-SCHEMA: the OFFLINE schema reader. Splits Firebird DDL (an isql script) into
  statements and parses the subset the field repository stores (design 2026-11-22-field-repository-v2-design.md
  section 5) into the same TFbSchemaModel the live reader fills:
    CREATE DOMAIN, CREATE [GLOBAL TEMPORARY] TABLE, CREATE GENERATOR / SEQUENCE,
    ALTER TABLE ... ADD [COLUMN] / ADD [CONSTRAINT] ...
  1.63 lane RG-MODEL.2 (schema-8 facts): COLLATE, COMPUTED BY / GENERATED ALWAYS AS (expr), GENERATED ... AS IDENTITY
  (START WITH / INCREMENT BY), CHECK text, USING [DESC] INDEX, ON COMMIT PRESERVE / DELETE ROWS, EXTERNAL [FILE],
  CREATE [UNIQUE] [ASC | DESC] INDEX (columns or COMPUTED BY), ALTER INDEX ACTIVE / INACTIVE, sequence START WITH /
  INCREMENT BY and ALTER SEQUENCE INCREMENT BY, COMMENT ON TABLE / COLUMN / DOMAIN / INDEX / SEQUENCE / GENERATOR.
  Inside a SET TERM block the PSQL module statements (procedure / trigger / function / package bodies, EXECUTE BLOCK)
  are skipped and every other statement is read as outside one (1.67 TAILS167-LINT: the whole block was skipped, so a
  script that ends ALL its statements with ^ stored nothing). Every other statement is counted and listed with its
  line, never fatal. A malformed CREATE TABLE is an error naming file and line; so is a line holding only ^ while ;
  ends statements (no SET TERM ^ ; before it: read as one statement up to the next ;, the first domain swallowed the
  rest and corrupt facts were stored -- 1.67 TAILS167-LINT). A malformed CREATE INDEX, a COMMENT ON another object kind
  and a COMMENT ON / ALTER INDEX / ALTER SEQUENCE naming nothing declared are listed as unknown.
  2.6 ORMNONE26: a one-row INSERT .. VALUES whose key columns are all 0 or 'N/A' is the none record of its table; any other
  INSERT stays unknown. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.NoneRecord;

type
  /// <summary>A statement the subset parser does not know.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FbDdl.pas) ?, DRagLint.CLI.RepoSchema.ReadModel (DRagLint.CLI.RepoSchema.pas) ?, DRagLint.FieldRepo.FbDdl.TDdlParser.AddUnknown (DRagLint.FieldRepo.FbDdl.pas), DRagLint.FieldRepo.FbDdl.TDdlParser.Create (DRagLint.FieldRepo.FbDdl.pas) ?, DRagLint.FieldRepo.FbDdl.TDdlParser.ParseAlterTable (DRagLint.FieldRepo.FbDdl.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoSchema, DRagLint.FieldRepo.FbDdl</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbDdlUnknown = record
    /// <summary>The file it came from.</summary>
    FileName: string;
    /// <summary>1-based line of the statement's first token.</summary>
    Line: Integer;
    /// <summary>The first words of the statement, whitespace collapsed, at most 60 characters.</summary>
    Text: string;
  end;

  /// <summary>The schema model plus the statements that were not understood.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FbDdl.pas) ?, DRagLint.CLI.RepoSchema.ReadModel (DRagLint.CLI.RepoSchema.pas) ?, DRagLint.FieldRepo.FbDdl.ReadDdlFiles (DRagLint.FieldRepo.FbDdl.pas) ?, DRagLint.FieldRepo.FbDdl.ReadDdlText (DRagLint.FieldRepo.FbDdl.pas) ?, DRagLint.FieldRepo.FbDdl.TDdlParser.Result (DRagLint.FieldRepo.FbDdl.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoSchema, DRagLint.FieldRepo.FbDdl</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbDdlResult = record
    Model: TFbSchemaModel;
    Unknown: TArray<TFbDdlUnknown>;
    /// <summary>PSQL module statements (procedure / trigger / function / package, EXECUTE BLOCK) inside SET TERM
    /// blocks that were skipped silently; any other statement of a block is read.</summary>
    SkippedBlockStatements: Integer;
    /// <summary>2.6: the none records (a one-row INSERT whose primary key columns are all 0 or 'N/A'), one per table; a
    /// column that only repeats its default is left out.</summary>
    NoneRecords: TArray<TNoneRecord>;
  end;

  /// <summary>A malformed statement; the message starts with 'file(line): '.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.FbDdl.ReadDdlFiles (DRagLint.FieldRepo.FbDdl.pas), DRagLint.FieldRepo.FbDdl.TDdlParser.Fail (DRagLint.FieldRepo.FbDdl.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.FbDdl</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EFbDdlError = class(Exception);

/// <summary>Parses the DDL of one or more files into one schema model.</summary>
/// <param name="pFiles">Full paths, in order (an ALTER TABLE may refer to a table of an earlier file).</param>
/// <returns>The model (Source 'ddl', Database = the file names joined with ';') and the unknown statements.</returns>
/// <exception cref="EFbDdlError">A CREATE TABLE / ALTER TABLE ADD is malformed, a file is missing, or a line holds
/// only ^ while ; ends statements (a ^-separated script without SET TERM ^ ;); nothing is returned.</exception>
/// <remarks>
/// Unquoted identifiers are upper-cased, quoted ones are kept exactly (a quoted name may contain $).
/// BINARY(n) / VARBINARY(n) (also BINARY VARYING) read as CHAR / VARCHAR in character set OCTETS with sub type 1 (the
/// binary flag), an x'NN' DEFAULT is kept as written (SEEDFBBINARY25).
/// FIELD_LENGTH is the byte length: VARCHAR(n) CHARACTER SET UTF8 is 4n, any other charset n; CHAR_LENGTH is always n.
/// Text without a character set has the DEFAULT CHARACTER SET that a CREATE DATABASE or ALTER DATABASE before it states, else
/// '' (unknown); NCHAR is ISO8859_1. FLOAT(25) and more digits is a DOUBLE PRECISION; BLOB(80, 1) has sub type 1 (2.20). Each
/// clause of an ALTER TABLE counts for itself: an ADD is read, any other is listed as unknown (2.20). RECREATE TABLE replaces the
/// table an earlier statement declared. DECIMAL up to 9 digits is an INTEGER, only NUMERIC up to 4 digits is a SMALLINT (2.15). A column of a domain declared later in the files takes
/// that domain's type at the end of the read (with its precision, charset and collation; its default stays the
/// effective DefaultSource, never OwnDefaultSource). Schema 8: FactsVersion is 8; an identity or sequence without
/// START WITH / INCREMENT BY gets Firebird 4's 1 / 1; a COLLATE naming the charset's default collation reads as '';
/// a constraint's IndexName is its USING name, else its explicit CONSTRAINT name, else '' (Firebird names it);
/// OwnerName is always ''.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoSchema.ReadModel (DRagLint.CLI.RepoSchema.pas)</para>
/// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllText/1, DRagLint.FieldRepo.FbDdl.TDdlParser.Create, DRagLint.FieldRepo.FbDdl.TDdlParser.Feed, DRagLint.FieldRepo.FbDdl.TDdlParser.Result, System.SysUtils.Exception.CreateFmt, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
/// <seealso cref="DRagLint.FieldRepo.FbDdl.TDdlParser.Create"/>
/// <seealso cref="DRagLint.FieldRepo.FbDdl.TDdlParser.Feed"/>
/// <seealso cref="DRagLint.FieldRepo.FbDdl.TDdlParser.Result"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadDdlFiles(const pFiles: TArray<string>): TFbDdlResult;

/// <summary>Parses DDL text; the file name is used in messages and in the unknown list.</summary>
/// <param name="pText">The script.</param>
/// <param name="pFileName">Label of the text, e.g. the file path.</param>
/// <returns>As ReadDdlFiles.</returns>
/// <exception cref="EFbDdlError">As ReadDdlFiles.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.FieldRepo.FbDdl.TDdlParser.Create, DRagLint.FieldRepo.FbDdl.TDdlParser.Feed, DRagLint.FieldRepo.FbDdl.TDdlParser.Result</para>
/// <seealso cref="DRagLint.FieldRepo.FbDdl.TDdlParser.Create"/>
/// <seealso cref="DRagLint.FieldRepo.FbDdl.TDdlParser.Feed"/>
/// <seealso cref="DRagLint.FieldRepo.FbDdl.TDdlParser.Result"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadDdlText(const pText, pFileName: string): TFbDdlResult;  // dl:ok unused-public-symbol@60b1 -- REVIEWED 2026-11-22 FR-SCHEMA: public API of the schema-in-repository feature: used by the CLI / tests / lane FR-LINT, outside this project index; REVIEWED 2026-11-23: the raise is one call away -- TDdlParser.Feed reports every malformed statement through TDdlParser.Fail, which raises EFbDdlError (line 194)

implementation

uses
  DRagLint.Core.Encoding,
  System.Classes,
  System.IOUtils,
  System.Math,
  System.StrUtils,
  System.Generics.Collections,
  DRagLint.FieldRepo.Schema;  // dl:ok uses-global-census@7cd7 -- the REPO_* schema-8 vocabulary consts of FieldRepo.Schema are the one source of the values the DDL reader stores

const
  FB_SHORT = 7;
  FB_LONG = 8;
  FB_FLOAT = 10;
  FB_DATE = 12;
  FB_TIME = 13;
  FB_CHAR = 14;
  FB_INT64 = 16;
  FB_BOOLEAN = 23;
  FB_DEC16 = 24;
  FB_DEC34 = 25;
  FB_INT128 = 26;
  FB_DOUBLE = 27;
  FB_TIME_TZ = 28;
  FB_TIMESTAMP_TZ = 29;
  FB_TIMESTAMP = 35;
  FB_VARCHAR = 37;
  SIZE_TIMESTAMP_TZ = 12;
  TIME_ZONE_WORDS = 3;            { WITH TIME ZONE }
  FB_BLOB = 261;
  SIZE_SHORT = 2;
  SIZE_LONG = 4;
  SIZE_INT64 = 8;
  SIZE_INT128 = 16;
  SIZE_BOOLEAN = 1;
  SIZE_BLOB = 8;
  PREC_SHORT = 4;
  PREC_LONG = 9;
  PREC_INT64 = 18;
  PREC_DEFAULT = 9;
  DEC16_DIGITS = 16;
  FLOAT_DIGITS = 24;              { binary digits; FLOAT(25) .. FLOAT(53) is a DOUBLE PRECISION }
  UTF8_BYTES = 4;
  NATIONAL_CHARSET = 'ISO8859_1'; { of NCHAR }
  UNKNOWN_TEXT_MAX = 60;
  DEFAULT_PREFIX = 'DEFAULT ';
  AUTO_NAME_PREFIX = 'INTEG_';    { of a constraint the script does not name }
  { Firebird 4: an identity or sequence without START WITH / INCREMENT BY starts at 1 and steps by 1 }
  IDENTITY_DEFAULT_START = 1;
  IDENTITY_DEFAULT_INCREMENT = 1;
  { token offsets of the schema-8 statements }
  GENERATED_EXPR_OFFSET = 3;      { GENERATED ALWAYS AS <(expr)> }
  ON_COMMIT_KIND_OFFSET = 3;      { <)> ON COMMIT <PRESERVE | DELETE> ROWS }
  STMT_ARG_TOKEN = 3;             { ALTER SEQUENCE / INDEX name <arg>; COMMENT ON kind <name> }
  RECREATE_TEMPORARY_NAME = 4;    { RECREATE GLOBAL TEMPORARY TABLE <name> }
  CHARSET_NAME_OFFSET = 3;        { DEFAULT CHARACTER SET <name> }
  INDEX_KEY_OFFSET = 3;           { <name> ON table <key> }
  { the terminator isql scripts switch to around PSQL bodies (SET TERM ^ ;) }
  CARET_TERM = '^';
  LONE_CARET_MSG = 'a line holding only ^ while ; ends statements: the script ends its statements with ^ but has ' +
    'no SET TERM ^ ; before them, so it would read as ONE statement up to the next ; (corrupt facts). Put ' +
    'SET TERM ^ ; before the first statement, or end each statement with ;';

type
  TTokKind = (tkWord, tkQuoted, tkString, tkNumber, tkSym);

  TTok = record
    Kind: TTokKind;
    { upper-cased word, exact quoted identifier, string body, number text, one symbol character }
    Value: string;
    Start, Stop: Integer;
    Line: Integer;
  end;

  TColSpec = record
    FieldType, SubType, FieldLength, CharLength, Scale, Precision: Integer;
    Domain, Charset, DefaultSource, CheckSource: string;
    NotNull: Boolean;
    { schema 8 }
    Collation, ComputedSource: string;
    Identity: TFbIdentity;
    IdentityStart: Int64;
    IdentityIncrement: Int64;
  end;

  { a COMMENT ON / ALTER INDEX applied after the last file (its object may be declared later) }
  TPendingKind = (pkComment, pkIndexState);

  TPending = record
    Kind: TPendingKind;
    ObjectKind, Name, Column, Text: string;
    Inactive: Boolean;
    FileName, Statement: string;
    Line: Integer;
  end;

  { an INSERT judged after the last file: only then its table's key is known }
  TInsert = record
    Table: string;
    Columns: TArray<string>;
    Values: TArray<string>;
    FileName: string;
    Statement: string;
    Line: Integer;
  end;

  TDdlParser = class  // dl:ok god-class@d1aa, high-response@d1aa -- REVIEWED 2026-12-24 ORMNONE26: the INSERT list is one more thing read from the same tokens; REVIEWED 2026-11-22 FR-SCHEMA: one parser object holds the token list and the model being built; the clause routines share both
  strict private
    FFile: string;
    FChunk: string;
    FToks: TArray<TTok>;
    FModel: TFbSchemaModel;
    FDomains: TList<TFbDomain>;
    FColumns: TList<TFbColumn>;
    FConstraints: TList<TFbConstraint>;
    FGenerators: TList<TFbGenerator>;
    FUnknown: TList<TFbDdlUnknown>;
    FSkipped: Integer;
    FAutoNames: TDictionary<string, Integer>;
    { schema 8 }
    FTables: TList<TFbTable>;
    FIndices: TList<TFbIndex>;
    FPending: TList<TPending>;
    FNextPos: TDictionary<string, Integer>;
    { 2.6 ORMNONE26 }
    FInserts: TList<TInsert>;
    FDefaultCharset: string; { 2.15: of CREATE / ALTER DATABASE; '' = not stated }
    procedure ReadDefaultCharset;
    function ValueList(pOpen, pClose: Integer): TArray<string>;
    function ParseInsert: Boolean;
    procedure KeepInsertOrUnknown;
    procedure Fail(pLine: Integer; const pMsg: string); noreturn;
    procedure AddUnknown(const pFile: string; pLine: Integer; const pText: string);
    function IntAt(var pIdx: Integer): Int64;
    procedure SetLastIndex(const pIndexName: string; pDescending: Boolean);
    procedure SetCheckSource(const pSource: string);
    function ParseUsing(var pIdx: Integer): Boolean;
    procedure ParseIdentityOptions(var pIdx: Integer; pEnd: Integer; var pSpec: TColSpec);
    function ParseComputedOrIdentity(var pIdx: Integer; pEnd: Integer; var pSpec: TColSpec; pLine: Integer): Boolean;
    procedure ParseCreateSequence(pIdx: Integer);
    procedure ParseAlterSequence;
    procedure ParseCreateIndex(pIdx: Integer; pUnique, pDescending: Boolean);
    procedure ParseAlterIndex;
    procedure ParseComment;
    procedure ApplyPending;
    procedure Tokenize(const pChunk: string; pFirstLine: Integer);
    function IsWord(pIdx: Integer; const pWord: string): Boolean;
    function IsSym(pIdx: Integer; const pSym: string): Boolean;
    function NameAt(pIdx: Integer): string;
    function MatchClose(pOpen: Integer): Integer;
    function AfterClose(pOpen, pLine: Integer): Integer;
    function SpanText(pFrom, pTo: Integer): string;
    procedure ParseType(var pIdx: Integer; var pSpec: TColSpec; pLine: Integer);
  procedure ReadZoneClause(var pIdx: Integer; var pSpec: TColSpec; pLine: Integer);
    procedure ParseAttrs(var pIdx: Integer; pEnd: Integer; var pSpec: TColSpec; const pTable, pColumn: string;
      pLine: Integer);
    procedure ParseCreateDomain(pLine: Integer);
    procedure ParseCreateTable(pStart: Integer; pLine: Integer; pTemporary: Boolean);
    procedure ParseTableBody(const pTable: string; pOpen, pClose, pLine: Integer);
    procedure ParseColumn(const pTable: string; pFrom, pTo, pLine: Integer);
    procedure ParseTableConstraint(const pTable: string; pFrom, pTo, pLine: Integer);
    procedure ParseAlterTable(pLine: Integer);
    procedure ParseAddClause(const pTable: string; pFrom, pTo, pLine: Integer);
    procedure ForgetTable(const pTable: string);
    procedure ReadFloat(var pIdx: Integer; var pSpec: TColSpec; pLine: Integer);
    procedure ReadBlobHead(var pIdx: Integer; var pSpec: TColSpec; pLine: Integer);
    procedure AddKey(const pTable, pName, pKind: string; const pCols: TArray<string>);
    procedure AddForeignKey(const pTable, pName: string; const pCols: TArray<string>; pRefIdx, pEnd: Integer;
      pLine: Integer);
    function ColumnList(pOpen: Integer; out pClose: Integer; pLine: Integer): TArray<string>;
    function ConstraintName(const pTable, pKind, pExplicit: string): string;
    function IsPsqlModule: Boolean;
    function SkippedInBlock(pInBlock: Boolean): Boolean;
    procedure Statement(const pChunk: string; pFirstLine: Integer; pInBlock: Boolean);
    procedure Finish;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Feed(const pText, pFileName: string);
    function Result(const pDatabase: string): TFbDdlResult;
  end;

{ ---- helpers ---------------------------------------------------------------- }

function IsIdentStart(pCh: Char): Boolean;
begin
  Result := CharInSet(pCh, ['A'..'Z', 'a'..'z', '_']);
end;

function IsIdentPart(pCh: Char): Boolean;
begin
  Result := CharInSet(pCh, ['A'..'Z', 'a'..'z', '_', '0'..'9', '$']);
end;

{ ---- TDdlParser ------------------------------------------------------------- }

constructor TDdlParser.Create;
begin
  inherited Create;
  FDomains := TList<TFbDomain>.Create;
  FColumns := TList<TFbColumn>.Create;
  FConstraints := TList<TFbConstraint>.Create;
  FGenerators := TList<TFbGenerator>.Create;
  FUnknown := TList<TFbDdlUnknown>.Create;
  FAutoNames := TDictionary<string, Integer>.Create;
  FTables := TList<TFbTable>.Create;
  FIndices := TList<TFbIndex>.Create;
  FPending := TList<TPending>.Create;
  FNextPos := TDictionary<string, Integer>.Create;
  FInserts := TList<TInsert>.Create;
end;

destructor TDdlParser.Destroy;
begin
  FInserts.Free;
  FNextPos.Free;
  FPending.Free;
  FIndices.Free;
  FTables.Free;
  FAutoNames.Free;
  FUnknown.Free;
  FGenerators.Free;
  FConstraints.Free;
  FColumns.Free;
  FDomains.Free;
  inherited;
end;

procedure TDdlParser.Fail(pLine: Integer; const pMsg: string);
begin
  raise EFbDdlError.CreateFmt('%s(%d): %s', [FFile, pLine, pMsg]);
end;

procedure TDdlParser.AddUnknown(const pFile: string; pLine: Integer; const pText: string);
var
  VUnknown: TFbDdlUnknown;
begin
  VUnknown := Default(TFbDdlUnknown);
  VUnknown.FileName := pFile;
  VUnknown.Line := pLine;
  VUnknown.Text := LeftStr(string.Join(' ', Trim(pText).Split([#13, #10, #9, ' '], TStringSplitOptions.ExcludeEmpty)),
    UNKNOWN_TEXT_MAX);
  FUnknown.Add(VUnknown);
end;

{ a signed integer literal at pIdx ('-' / '+' then a number); pIdx moves past it; 0 when there is none }
function TDdlParser.IntAt(var pIdx: Integer): Int64;
var
  VSign: Int64;
begin
  VSign := 1;
  if IsSym(pIdx, '-') then
  begin
    VSign := -1;
    Inc(pIdx);
  end
  else if IsSym(pIdx, '+') then
    Inc(pIdx);
  Result := 0;
  if (pIdx < Length(FToks)) and (FToks[pIdx].Kind = tkNumber) then
  begin
    Result := VSign * StrToInt64Def(FToks[pIdx].Value, 0);
    Inc(pIdx);
  end;
end;

{ the backing index of the constraint added last }
procedure TDdlParser.SetLastIndex(const pIndexName: string; pDescending: Boolean);
var
  VCon: TFbConstraint;
begin
  if FConstraints.Count = 0 then
    Exit;
  VCon := FConstraints.Last;
  VCon.IndexName := pIndexName;
  VCon.IndexDescending := pDescending;
  FConstraints[FConstraints.Count - 1] := VCon;
end;

{ the CHECK text of the constraint added last }
procedure TDdlParser.SetCheckSource(const pSource: string);
var
  VCon: TFbConstraint;
begin
  VCon := FConstraints.Last;
  VCon.CheckSource := pSource;
  FConstraints[FConstraints.Count - 1] := VCon;
end;

{ USING [ASC[ENDING] | DESC[ENDING]] INDEX name at pIdx: applied to the constraint added last; False when absent }
function TDdlParser.ParseUsing(var pIdx: Integer): Boolean;
var
  VDesc: Boolean;
begin
  Result := IsWord(pIdx, 'USING');
  if not Result then
    Exit;
  Inc(pIdx);
  VDesc := IsWord(pIdx, 'DESC') or IsWord(pIdx, 'DESCENDING');
  if VDesc or IsWord(pIdx, 'ASC') or IsWord(pIdx, 'ASCENDING') then
    Inc(pIdx);
  if IsWord(pIdx, 'INDEX') then
    Inc(pIdx);
  SetLastIndex(NameAt(pIdx), VDesc);
  Inc(pIdx);
end;

{ ( START WITH n INCREMENT [BY] m ) of an identity column, or of CREATE / ALTER SEQUENCE without the parentheses }
procedure TDdlParser.ParseIdentityOptions(var pIdx: Integer; pEnd: Integer; var pSpec: TColSpec);
begin
  while pIdx < pEnd do
    if IsWord(pIdx, 'START') and IsWord(pIdx + 1, 'WITH') then
    begin
      Inc(pIdx, 2);
      pSpec.IdentityStart := IntAt(pIdx);
    end
    else if IsWord(pIdx, 'INCREMENT') then
    begin
      Inc(pIdx);
      if IsWord(pIdx, 'BY') then
        Inc(pIdx);
      pSpec.IdentityIncrement := IntAt(pIdx);
    end
    else if IsSym(pIdx, ')') then
    begin
      Inc(pIdx);
      Break;
    end
    else
      Inc(pIdx);
end;

procedure TDdlParser.Tokenize(const pChunk: string; pFirstLine: Integer);
var
  VPos, VLine, VStart, VLen: Integer;
  VTok: TTok;
  VList: TList<TTok>;
  VCh: Char;
begin
  FChunk := pChunk;
  VList := TList<TTok>.Create;
  try
    VPos := 1;
    VLine := pFirstLine;
    VLen := Length(pChunk);
    while VPos <= VLen do
    begin
      VCh := pChunk[VPos];
      if VCh = #10 then
      begin
        Inc(VLine);
        Inc(VPos);
        Continue;
      end;
      if VCh <= ' ' then
      begin
        Inc(VPos);
        Continue;
      end;
      VTok := Default(TTok);
      VTok.Start := VPos;
      VTok.Line := VLine;
      if IsIdentStart(VCh) then
      begin
        VStart := VPos;
        while (VPos <= VLen) and IsIdentPart(pChunk[VPos]) do
          Inc(VPos);
        VTok.Kind := tkWord;
        VTok.Value := UpperCase(Copy(pChunk, VStart, VPos - VStart));
      end
      else if CharInSet(VCh, ['0'..'9']) then
      begin
        VStart := VPos;
        while (VPos <= VLen) and (CharInSet(pChunk[VPos], ['0'..'9']) or (pChunk[VPos] = '.')) do
          Inc(VPos);
        VTok.Kind := tkNumber;
        VTok.Value := Copy(pChunk, VStart, VPos - VStart);
      end
      else if (VCh = '"') or (VCh = '''') then
      begin
        VStart := VPos + 1;
        Inc(VPos);
        while VPos <= VLen do
        begin
          if pChunk[VPos] = VCh then
          begin
            if (VPos < VLen) and (pChunk[VPos + 1] = VCh) then
              Inc(VPos, 2)
            else
              Break;
          end
          else
          begin
            if pChunk[VPos] = #10 then
              Inc(VLine);
            Inc(VPos);
          end;
        end;
        VTok.Kind := if VCh = '"' then tkQuoted else tkString;
        VTok.Value := Copy(pChunk, VStart, VPos - VStart);
        Inc(VPos);
      end
      else
      begin
        VTok.Kind := tkSym;
        VTok.Value := VCh;
        Inc(VPos);
      end;
      VTok.Stop := VPos;
      VList.Add(VTok);
    end;
    FToks := VList.ToArray;
  finally
    VList.Free;
  end;
end;

function TDdlParser.IsWord(pIdx: Integer; const pWord: string): Boolean;
begin
  Result := (pIdx >= 0) and (pIdx < Length(FToks)) and (FToks[pIdx].Kind = tkWord) and (FToks[pIdx].Value = pWord);
end;

function TDdlParser.IsSym(pIdx: Integer; const pSym: string): Boolean;
begin
  Result := (pIdx >= 0) and (pIdx < Length(FToks)) and (FToks[pIdx].Kind = tkSym) and (FToks[pIdx].Value = pSym);
end;

{ identifier at pIdx: word (upper-cased) or quoted (exact); '' when the token is neither }
function TDdlParser.NameAt(pIdx: Integer): string;
begin
  Result := '';
  if (pIdx >= 0) and (pIdx < Length(FToks)) and (FToks[pIdx].Kind in [tkWord, tkQuoted]) then
    Result := FToks[pIdx].Value;
end;

{ index of the ')' that closes the '(' at pOpen; -1 when unbalanced }
function TDdlParser.MatchClose(pOpen: Integer): Integer;
var
  VDepth, VIdx: Integer;
begin
  VDepth := 0;
  for VIdx := pOpen to High(FToks) do
  begin
    if IsSym(VIdx, '(') then
      Inc(VDepth)
    else if IsSym(VIdx, ')') then
    begin
      Dec(VDepth);
      if VDepth = 0 then
        Exit(VIdx);
    end;
  end;
  Result := -1;
end;

{ index just after the ')' that closes the '(' at pOpen; fails (never loops) when it is unbalanced }
function TDdlParser.AfterClose(pOpen, pLine: Integer): Integer;
begin
  Result := MatchClose(pOpen);
  if Result < 0 then
    Fail(pLine, 'unbalanced parenthesis');
  Inc(Result);
end;

{ source text of tokens pFrom..pTo-1 as written }
function TDdlParser.SpanText(pFrom, pTo: Integer): string;
begin
  if pTo <= pFrom then
    Exit('');
  Result := Trim(Copy(FChunk, FToks[pFrom].Start, FToks[pTo - 1].Stop - FToks[pFrom].Start));  // dl:ok index-possibly-out-of-range@00e3 -- REVIEWED 2026-11-22 FR-SCHEMA: index comes from the statement span the tokenizer produced (or a fixed column list sized with it), inside the array
end;

function CharBytes(const pCharset: string): Integer;
begin
  Result := if SameText(pCharset, 'UTF8') then UTF8_BYTES else 1;
end;

function IsTextBlob(const pSpec: TColSpec): Boolean;
begin
  Result := (pSpec.FieldType = FB_BLOB) and (pSpec.SubType = 1);
end;

{ COLLATE as stored: '' when it names the charset's default collation (same name as the charset), as Firebird reads it }
function CollationOf(const pSpec: TColSpec): string;
begin
  Result := if SameText(pSpec.Collation, pSpec.Charset) then '' else pSpec.Collation;
end;

{ [WITH | WITHOUT] TIME ZONE after TIME / TIMESTAMP: WITH gives type 28 / 29, WITHOUT keeps 13 / 35; any other WITH / WITHOUT clause is
  listed in Unknown, never dropped silently }
procedure TDdlParser.ReadZoneClause(var pIdx: Integer; var pSpec: TColSpec; pLine: Integer);
begin
  if not (IsWord(pIdx, 'WITH') or IsWord(pIdx, 'WITHOUT')) then
    Exit;
  if ((pSpec.FieldType = FB_TIME) or (pSpec.FieldType = FB_TIMESTAMP)) and IsWord(pIdx + 1, 'TIME') and IsWord(pIdx + 2, 'ZONE') then
  begin
    if IsWord(pIdx, 'WITH') then
      pSpec.FieldType := if pSpec.FieldType = FB_TIME then FB_TIME_TZ else FB_TIMESTAMP_TZ;
  end
  else
    AddUnknown(FFile, pLine, 'type clause not understood: ' + SpanText(pIdx, Min(pIdx + TIME_ZONE_WORDS, Length(FToks))));
  Inc(pIdx, TIME_ZONE_WORDS);
end;

{ FLOAT [(binary digits)] }
procedure TDdlParser.ReadFloat(var pIdx: Integer; var pSpec: TColSpec; pLine: Integer);
begin
  pSpec.FieldType := FB_FLOAT;
  if not IsSym(pIdx, '(') then
    Exit;
  var VAt: Integer := pIdx + 1;
  if IntAt(VAt) > FLOAT_DIGITS then
    pSpec.FieldType := FB_DOUBLE;
  pIdx := AfterClose(pIdx, pLine);
end;

{ BLOB ( [segment size] [, sub type] ) }
procedure TDdlParser.ReadBlobHead(var pIdx: Integer; var pSpec: TColSpec; pLine: Integer);
begin
  var VEnd: Integer := AfterClose(pIdx, pLine);
  for var VAt: Integer := pIdx to VEnd - 1 do
    if IsSym(VAt, ',') then
    begin
      var VNumber: Integer := VAt + 1;
      pSpec.SubType := IntAt(VNumber);
    end;
  pIdx := VEnd;
end;

procedure TDdlParser.ParseType(var pIdx: Integer; var pSpec: TColSpec; pLine: Integer);  // dl:ok cyclomatic-complexity@f7bb, cognitive-complexity@9a9b -- REVIEWED 2026-11-22 FR-SCHEMA; REVIEWED 2026-12-23 SEEDFBBINARY25: two more keyword branches (BINARY / VARBINARY): grammar-driven parser routine: one branch per DDL clause, splitting would hide the clause order ; REVIEWED 2026-12-24 ORMTZDDL26: the WITH [OUT] TIME ZONE clause moved to ReadZoneClause (3 more branches there, not here); rehashed after the call replaced the inline skip
var
  VWord: string;
  VClose, VPrec, VScale: Integer;

  procedure ReadLen(pType: Integer);
  begin
    pSpec.FieldType := pType;
    pSpec.CharLength := 1;
    if IsSym(pIdx, '(') and (pIdx + 1 < Length(FToks)) and (FToks[pIdx + 1].Kind = tkNumber) then
    begin
      pSpec.CharLength := StrToIntDef(FToks[pIdx + 1].Value, 1);
      pIdx := AfterClose(pIdx, pLine);
    end;
  end;

  { BINARY(n) / VARBINARY(n): a CHAR / VARCHAR in OCTETS with the binary sub type, as Firebird 4 declares them }
  procedure ReadBinary;
  begin
    pSpec.Charset := 'OCTETS';
    pSpec.SubType := 1;
  end;

begin
  VWord := if (pIdx < Length(FToks)) and (FToks[pIdx].Kind = tkWord) then FToks[pIdx].Value else '';
  if VWord = '' then
  begin
    { a domain name, quoted or not }
    pSpec.Domain := NameAt(pIdx);
    if pSpec.Domain = '' then
      Fail(pLine, 'a data type or domain name is expected');
    Inc(pIdx);
    Exit;
  end;
  Inc(pIdx);
  if (VWord = 'VARCHAR') or ((VWord = 'CHARACTER') or (VWord = 'CHAR') or (VWord = 'NCHAR')) and IsWord(pIdx, 'VARYING') then
  begin
    if IsWord(pIdx, 'VARYING') then
      Inc(pIdx);
    ReadLen(FB_VARCHAR);
    if VWord = 'NCHAR' then
      pSpec.Charset := NATIONAL_CHARSET;
  end
  else if (VWord = 'VARBINARY') or (VWord = 'BINARY') and IsWord(pIdx, 'VARYING') then
  begin
    if IsWord(pIdx, 'VARYING') then
      Inc(pIdx);
    ReadLen(FB_VARCHAR);
    ReadBinary;
  end
  else if VWord = 'BINARY' then
  begin
    ReadLen(FB_CHAR);
    ReadBinary;
  end
  else if (VWord = 'CHAR') or (VWord = 'CHARACTER') or (VWord = 'NCHAR') then
  begin
    ReadLen(FB_CHAR);
    if VWord = 'NCHAR' then
      pSpec.Charset := NATIONAL_CHARSET;
  end
  else if (VWord = 'NATIONAL') then
  begin
    pSpec.Charset := NATIONAL_CHARSET;
    Inc(pIdx);
    if IsWord(pIdx, 'VARYING') then
    begin
      Inc(pIdx);
      ReadLen(FB_VARCHAR);
    end
    else
      ReadLen(FB_CHAR);
  end
  else if (VWord = 'INTEGER') or (VWord = 'INT') then
    pSpec.FieldType := FB_LONG
  else if VWord = 'SMALLINT' then
    pSpec.FieldType := FB_SHORT
  else if VWord = 'BIGINT' then
    pSpec.FieldType := FB_INT64
  else if VWord = 'INT128' then
    pSpec.FieldType := FB_INT128
  else if VWord = 'FLOAT' then
    ReadFloat(pIdx, pSpec, pLine)
  else if VWord = 'REAL' then
    pSpec.FieldType := FB_FLOAT
  else if (VWord = 'DOUBLE') and IsWord(pIdx, 'PRECISION') or (VWord = 'LONG') and IsWord(pIdx, 'FLOAT') then
  begin
    Inc(pIdx);
    pSpec.FieldType := FB_DOUBLE;
  end
  else if VWord = 'DATE' then
    pSpec.FieldType := FB_DATE
  else if VWord = 'TIME' then
    pSpec.FieldType := FB_TIME
  else if VWord = 'TIMESTAMP' then
    pSpec.FieldType := FB_TIMESTAMP
  else if VWord = 'BOOLEAN' then
    pSpec.FieldType := FB_BOOLEAN
  else if VWord = 'DECFLOAT' then
  begin
    pSpec.FieldType := FB_DEC34;
    if IsSym(pIdx, '(') then
    begin
      if (pIdx + 1 < Length(FToks)) and (FToks[pIdx + 1].Value = IntToStr(DEC16_DIGITS)) then
        pSpec.FieldType := FB_DEC16;
      pIdx := AfterClose(pIdx, pLine);
    end;
  end
  else if (VWord = 'NUMERIC') or (VWord = 'DECIMAL') or (VWord = 'DEC') then
  begin
    VPrec := PREC_DEFAULT;
    VScale := 0;
    if IsSym(pIdx, '(') then
    begin
      VClose := MatchClose(pIdx);
      if VClose < 0 then
        Fail(pLine, 'unbalanced parenthesis in a numeric type');
      if FToks[pIdx + 1].Kind = tkNumber then
        VPrec := StrToIntDef(FToks[pIdx + 1].Value, PREC_DEFAULT);
      if (pIdx + 3 < VClose) and IsSym(pIdx + 2, ',') and (FToks[pIdx + 3].Kind = tkNumber) then  // dl:ok magic-literal@1155 -- REVIEWED 2026-11-22 FR-SCHEMA: column width / type code of a schema table definition, named by the column beside it
        VScale := StrToIntDef(FToks[pIdx + 3].Value, 0);
      pIdx := VClose + 1;
    end;
    pSpec.FieldType := if (VPrec <= PREC_SHORT) and (VWord = 'NUMERIC') then FB_SHORT else if VPrec <= PREC_LONG then FB_LONG
      else if VPrec <= PREC_INT64 then FB_INT64 else FB_INT128;
    pSpec.SubType := if VWord = 'NUMERIC' then 1 else 2;
    pSpec.Precision := VPrec;
    pSpec.Scale := -VScale;
  end
  else if VWord = 'BLOB' then
  begin
    pSpec.FieldType := FB_BLOB;
    while True do
      if IsWord(pIdx, 'SUB_TYPE') then
      begin
        Inc(pIdx);
        if IsWord(pIdx, 'TEXT') then
          pSpec.SubType := 1
        else if IsWord(pIdx, 'BINARY') then
          pSpec.SubType := 0
        else
        begin
          { a type of the project is a negative number }
          pSpec.SubType := IntAt(pIdx);
          Dec(pIdx);
        end;
        Inc(pIdx);
      end
      else if IsWord(pIdx, 'SEGMENT') then
      begin
        Inc(pIdx, 2);
        if (pIdx < Length(FToks)) and (FToks[pIdx].Kind = tkNumber) then
          Inc(pIdx);
      end
      else if IsSym(pIdx, '(') then
        ReadBlobHead(pIdx, pSpec, pLine)
      else
        Break;
  end
  else
  begin
    { not a type word: a domain declared with an unquoted name }
    pSpec.Domain := VWord;
    Exit;
  end;
  ReadZoneClause(pIdx, pSpec, pLine);
  case pSpec.FieldType of
    FB_SHORT: pSpec.FieldLength := SIZE_SHORT;
    FB_LONG, FB_FLOAT, FB_DATE, FB_TIME: pSpec.FieldLength := SIZE_LONG;
    FB_INT64, FB_DOUBLE, FB_TIMESTAMP, FB_DEC16, FB_TIME_TZ: pSpec.FieldLength := SIZE_INT64;
    FB_TIMESTAMP_TZ: pSpec.FieldLength := SIZE_TIMESTAMP_TZ;
    FB_INT128, FB_DEC34: pSpec.FieldLength := SIZE_INT128;
    FB_BOOLEAN: pSpec.FieldLength := SIZE_BOOLEAN;
    FB_BLOB: pSpec.FieldLength := SIZE_BLOB;
  end;
end;

function TDdlParser.ConstraintName(const pTable, pKind, pExplicit: string): string;
var
  VKey: string;
  VNo: Integer;
begin
  if pExplicit <> '' then
    Exit(pExplicit);
  VKey := AUTO_NAME_PREFIX + pTable + '_' + pKind;
  FAutoNames.TryGetValue(VKey, VNo);
  Inc(VNo);
  FAutoNames.AddOrSetValue(VKey, VNo);
  Result := VKey + '_' + IntToStr(VNo);
end;

procedure TDdlParser.AddKey(const pTable, pName, pKind: string; const pCols: TArray<string>);
var
  VItem: TFbConstraint;
begin
  VItem := Default(TFbConstraint);
  VItem.Name := pName;
  VItem.TableName := pTable;
  VItem.Kind := pKind;
  VItem.Columns := pCols;
  FConstraints.Add(VItem);
end;

{ a parenthesised name list starting at the '(' at pOpen; pClose = index of the closing paren }
function TDdlParser.ColumnList(pOpen: Integer; out pClose: Integer; pLine: Integer): TArray<string>;
var
  VIdx: Integer;
begin
  Result := nil;
  if not IsSym(pOpen, '(') then
    Fail(pLine, 'a ( column list ) is expected');
  pClose := MatchClose(pOpen);
  if pClose < 0 then
    Fail(pLine, 'unbalanced parenthesis in a column list');
  for VIdx := pOpen + 1 to pClose - 1 do
    if FToks[VIdx].Kind in [tkWord, tkQuoted] then
      Result := Result + [FToks[VIdx].Value];
end;

procedure TDdlParser.AddForeignKey(const pTable, pName: string; const pCols: TArray<string>; pRefIdx, pEnd: Integer;
  pLine: Integer);
var
  VItem: TFbConstraint;
  VIdx, VClose: Integer;
  VRefCols: TArray<string>;
begin
  VItem := Default(TFbConstraint);
  VItem.Name := pName;
  VItem.TableName := pTable;
  VItem.Kind := 'FK';
  VItem.Columns := pCols;
  VItem.UpdateRule := 'RESTRICT';
  VItem.DeleteRule := 'RESTRICT';
  VItem.RefTable := NameAt(pRefIdx);
  if VItem.RefTable = '' then
    Fail(pLine, 'REFERENCES needs a table name');
  VIdx := pRefIdx + 1;
  if IsSym(VIdx, '(') then
  begin
    VRefCols := ColumnList(VIdx, VClose, pLine);
    VItem.RefConstraint := '(' + string.Join(',', VRefCols) + ')';
    VIdx := VClose + 1;
  end;
  while VIdx < pEnd do
  begin
    if IsWord(VIdx, 'ON') and (IsWord(VIdx + 1, 'DELETE') or IsWord(VIdx + 1, 'UPDATE')) then
    begin
      VClose := VIdx + 2;  // dl:ok index-possibly-out-of-range@c706 -- REVIEWED 2026-11-22 FR-SCHEMA: index comes from the statement span the tokenizer produced (or a fixed column list sized with it), inside the array
      if IsWord(VClose, 'SET') or IsWord(VClose, 'NO') then
      begin
        if IsWord(VIdx + 1, 'DELETE') then
          VItem.DeleteRule := FToks[VClose].Value + ' ' + FToks[VClose + 1].Value
        else
          VItem.UpdateRule := FToks[VClose].Value + ' ' + FToks[VClose + 1].Value;
        Inc(VIdx, 4);  // dl:ok magic-literal@3374 -- REVIEWED 2026-11-22 FR-SCHEMA: column width / type code of a schema table definition, named by the column beside it
      end
      else
      begin
        if IsWord(VIdx + 1, 'DELETE') then
          VItem.DeleteRule := FToks[VClose].Value
        else
          VItem.UpdateRule := FToks[VClose].Value;
        Inc(VIdx, 3);  // dl:ok magic-literal@e1ad -- REVIEWED 2026-11-22 FR-SCHEMA: column width / type code of a schema table definition, named by the column beside it
      end;
    end
    else
      Inc(VIdx);
  end;
  FConstraints.Add(VItem);
end;

{ COMPUTED [BY] (expr), GENERATED ALWAYS AS (expr) or GENERATED ALWAYS / BY DEFAULT AS IDENTITY [(options)] at pIdx;
  False (pIdx unchanged) when none of them starts there }
function TDdlParser.ParseComputedOrIdentity(var pIdx: Integer; pEnd: Integer; var pSpec: TColSpec; pLine: Integer): Boolean;
var
  VStart: Integer;
begin
  Result := True;
  if IsWord(pIdx, 'COMPUTED') then
  begin
    Inc(pIdx);
    if IsWord(pIdx, 'BY') then
      Inc(pIdx);
    VStart := pIdx;
    if IsSym(pIdx, '(') then
      pIdx := AfterClose(pIdx, pLine);
    pSpec.ComputedSource := SpanText(VStart, pIdx);
  end
  else if IsWord(pIdx, 'GENERATED') and IsWord(pIdx + 1, 'ALWAYS') and IsWord(pIdx + 2, 'AS')
    and IsSym(pIdx + GENERATED_EXPR_OFFSET, '(') then
  begin
    { GENERATED ALWAYS AS (expr) is the SQL-standard spelling of COMPUTED BY (expr) }
    VStart := pIdx + GENERATED_EXPR_OFFSET;
    pIdx := AfterClose(VStart, pLine);
    pSpec.ComputedSource := SpanText(VStart, pIdx);
  end
  else if IsWord(pIdx, 'GENERATED') then
  begin
    Inc(pIdx);
    pSpec.Identity := if IsWord(pIdx, 'ALWAYS') then fiAlways else fiByDefault;
    while (pIdx < pEnd) and not IsWord(pIdx, 'IDENTITY') do
      Inc(pIdx);
    Inc(pIdx);
    pSpec.IdentityStart := IDENTITY_DEFAULT_START;
    pSpec.IdentityIncrement := IDENTITY_DEFAULT_INCREMENT;
    if IsSym(pIdx, '(') then
    begin
      Inc(pIdx);
      ParseIdentityOptions(pIdx, pEnd, pSpec);
    end;
  end
  else
    Result := False;
end;

procedure TDdlParser.ParseAttrs(var pIdx: Integer; pEnd: Integer; var pSpec: TColSpec; const pTable, pColumn: string;  // dl:ok cyclomatic-complexity@7219 -- REVIEWED 2026-12-01 RG-MODEL.2: grammar-driven column-attribute loop, one branch per DDL clause; COMPUTED / IDENTITY extracted to ParseComputedOrIdentity
  pLine: Integer);
var
  VStart, VClose: Integer;
  VExplicit: string;
begin
  VExplicit := '';
  while pIdx < pEnd do
  begin
    if IsWord(pIdx, 'CHARACTER') and IsWord(pIdx + 1, 'SET') then
    begin
      pSpec.Charset := UpperCase(NameAt(pIdx + 2));
      Inc(pIdx, 3);  // dl:ok magic-literal@98ac -- REVIEWED 2026-11-22 FR-SCHEMA: column width / type code of a schema table definition, named by the column beside it
    end
    else if IsWord(pIdx, 'DEFAULT') then
    begin
      VStart := pIdx + 1;
      Inc(pIdx);
      while (pIdx < pEnd) and not (IsWord(pIdx, 'NOT') or IsWord(pIdx, 'CONSTRAINT') or IsWord(pIdx, 'PRIMARY')  // dl:ok boolean-expression-complexity@61b3 -- REVIEWED 2026-11-22 FR-SCHEMA: one token-class test of the DDL grammar, kept whole so the accepted forms read in one place
        or IsWord(pIdx, 'UNIQUE') or IsWord(pIdx, 'REFERENCES') or IsWord(pIdx, 'CHECK') or IsWord(pIdx, 'COLLATE')
        or IsWord(pIdx, 'CHARACTER')) do
        if IsSym(pIdx, '(') then
          pIdx := MatchClose(pIdx) + 1
        else
          Inc(pIdx);
      pSpec.DefaultSource := DEFAULT_PREFIX + SpanText(VStart, pIdx);
    end
    else if IsWord(pIdx, 'COLLATE') then
    begin
      pSpec.Collation := UpperCase(NameAt(pIdx + 1));
      Inc(pIdx, 2);
    end
    else if ParseComputedOrIdentity(pIdx, pEnd, pSpec, pLine) then
      { COMPUTED BY / GENERATED ...: consumed }
    else if ParseUsing(pIdx) then
      { USING [DESC] INDEX after a column-level PRIMARY KEY / UNIQUE / REFERENCES: consumed }
    else if IsWord(pIdx, 'NOT') and IsWord(pIdx + 1, 'NULL') then
    begin
      pSpec.NotNull := True;
      Inc(pIdx, 2);
    end
    else if IsWord(pIdx, 'CONSTRAINT') then
    begin
      VExplicit := NameAt(pIdx + 1);
      Inc(pIdx, 2);
    end
    else if IsWord(pIdx, 'PRIMARY') and IsWord(pIdx + 1, 'KEY') then
    begin
      AddKey(pTable, ConstraintName(pTable, 'PK', VExplicit), 'PK', [pColumn]);
      SetLastIndex(VExplicit, False);
      VExplicit := '';
      Inc(pIdx, 2);
    end
    else if IsWord(pIdx, 'UNIQUE') then
    begin
      AddKey(pTable, ConstraintName(pTable, 'UNIQUE', VExplicit), 'UNIQUE', [pColumn]);
      SetLastIndex(VExplicit, False);
      VExplicit := '';
      Inc(pIdx);
    end
    else if IsWord(pIdx, 'REFERENCES') then
    begin
      VClose := pIdx + 1;
      VStart := pIdx + 2;
      if IsSym(VStart, '(') then
        VStart := AfterClose(VStart, pLine);
      while (VStart < pEnd) and not (IsWord(VStart, 'CONSTRAINT') or IsWord(VStart, 'NOT') or IsWord(VStart, 'CHECK')  // dl:ok boolean-expression-complexity@5439 -- REVIEWED 2026-11-22 FR-SCHEMA: one token-class test of the DDL grammar, kept whole so the accepted forms read in one place
        or IsWord(VStart, 'DEFAULT') or IsWord(VStart, 'COLLATE') or IsWord(VStart, 'USING')) do
        Inc(VStart);
      AddForeignKey(pTable, ConstraintName(pTable, 'FK', VExplicit), [pColumn], VClose, VStart, pLine);
      SetLastIndex(VExplicit, False);
      VExplicit := '';
      pIdx := VStart;
    end
    else if IsWord(pIdx, 'CHECK') then
    begin
      VStart := pIdx;
      if IsSym(pIdx + 1, '(') then
        pIdx := AfterClose(pIdx + 1, pLine)
      else
        Inc(pIdx);
      if pIdx > pEnd then
        Fail(pLine, 'unbalanced parenthesis in CHECK');
      pSpec.CheckSource := SpanText(VStart, pIdx);
      if pColumn <> '' then
      begin
        AddKey(pTable, ConstraintName(pTable, 'CHECK', VExplicit), 'CHECK', nil);
        SetCheckSource(pSpec.CheckSource);
      end;
      VExplicit := '';
    end
    else
      Inc(pIdx);
  end;
  if (pSpec.Charset = '') and (pSpec.Domain = '') and ((pSpec.FieldType in [FB_CHAR, FB_VARCHAR]) or IsTextBlob(pSpec)) then
    pSpec.Charset := FDefaultCharset;
end;

procedure TDdlParser.ParseColumn(const pTable: string; pFrom, pTo, pLine: Integer);  // dl:ok unused-parameter@1aa1 -- REVIEWED 2026-11-22 FR-SCHEMA: kept so the three column / constraint routines share one signature
var
  VSpec: TColSpec;
  VIdx: Integer;
  VCol: TFbColumn;
  VName: string;
  VPos: Integer;
begin
  VPos := 0;
  VName := NameAt(pFrom);
  if VName = '' then
    Fail(FToks[pFrom].Line, 'a column name is expected');  // dl:ok index-possibly-out-of-range@4923 -- REVIEWED 2026-11-22 FR-SCHEMA: index comes from the statement span the tokenizer produced (or a fixed column list sized with it), inside the array
  VIdx := pFrom + 1;
  if VIdx >= pTo then
    Fail(FToks[pFrom].Line, 'column ' + VName + ' has no data type');
  VSpec := Default(TColSpec);
  { COMPUTED BY / GENERATED ALWAYS AS without a type: ParseAttrs reads the expression }
  if not (IsWord(VIdx, 'COMPUTED') or IsWord(VIdx, 'GENERATED')) then
    ParseType(VIdx, VSpec, FToks[pFrom].Line);
  ParseAttrs(VIdx, pTo, VSpec, pTable, VName, FToks[pFrom].Line);
  VCol := Default(TFbColumn);
  VCol.TableName := pTable;
  VCol.ColumnName := VName;
  VCol.DomainName := VSpec.Domain;
  VCol.FieldType := VSpec.FieldType;
  VCol.SubType := VSpec.SubType;
  VCol.CharLength := VSpec.CharLength;
  VCol.FieldLength := if VSpec.FieldType in [FB_CHAR, FB_VARCHAR] then VSpec.CharLength * CharBytes(VSpec.Charset)
    else VSpec.FieldLength;
  VCol.Scale := VSpec.Scale;
  VCol.NullFlag := Ord(VSpec.NotNull);
  VCol.DefaultSource := VSpec.DefaultSource;
  FNextPos.TryGetValue(pTable, VPos);
  VCol.Position := VPos;
  FNextPos.AddOrSetValue(pTable, VPos + 1);
  VCol.OwnDefaultSource := VSpec.DefaultSource;
  VCol.ComputedSource := VSpec.ComputedSource;
  VCol.Identity := VSpec.Identity;
  VCol.IdentityStart := VSpec.IdentityStart;
  VCol.IdentityIncrement := VSpec.IdentityIncrement;
  VCol.Precision := VSpec.Precision;
  VCol.Charset := VSpec.Charset;
  VCol.Collation := CollationOf(VSpec);
  FColumns.Add(VCol);
end;

procedure TDdlParser.ParseTableConstraint(const pTable: string; pFrom, pTo, pLine: Integer);
var
  VIdx, VClose: Integer;
  VName, VKind: string;
  VCols: TArray<string>;
begin
  VIdx := pFrom;
  VName := '';
  if IsWord(VIdx, 'CONSTRAINT') then
  begin
    VName := NameAt(VIdx + 1);
    Inc(VIdx, 2);
  end;
  if IsWord(VIdx, 'PRIMARY') then
  begin
    VCols := ColumnList(VIdx + 2, VClose, pLine);
    AddKey(pTable, ConstraintName(pTable, 'PK', VName), 'PK', VCols);
    SetLastIndex(VName, False);
  end
  else if IsWord(VIdx, 'UNIQUE') then
  begin
    VCols := ColumnList(VIdx + 1, VClose, pLine);
    AddKey(pTable, ConstraintName(pTable, 'UNIQUE', VName), 'UNIQUE', VCols);
    SetLastIndex(VName, False);
  end
  else if IsWord(VIdx, 'FOREIGN') then
  begin
    VCols := ColumnList(VIdx + 2, VClose, pLine);
    if not IsWord(VClose + 1, 'REFERENCES') then
      Fail(FToks[VIdx].Line, 'FOREIGN KEY needs REFERENCES');
    AddForeignKey(pTable, ConstraintName(pTable, 'FK', VName), VCols, VClose + 2, pTo, FToks[VIdx].Line);
    SetLastIndex(VName, False);
  end
  else if IsWord(VIdx, 'CHECK') then
  begin
    VKind := 'CHECK';
    if (not IsSym(VIdx + 1, '(')) or (MatchClose(VIdx + 1) < 0) then
      Fail(FToks[VIdx].Line, 'unbalanced parenthesis in CHECK');
    AddKey(pTable, ConstraintName(pTable, VKind, VName), VKind, nil);
    SetCheckSource(SpanText(VIdx, MatchClose(VIdx + 1) + 1));
    Exit;
  end
  else
    Fail(FToks[pFrom].Line, 'unknown table constraint');
  { USING [DESC] INDEX name: the last clause of a PRIMARY KEY / UNIQUE / FOREIGN KEY }
  while VIdx < pTo do
    if not ParseUsing(VIdx) then
      Inc(VIdx);
end;

procedure TDdlParser.ParseTableBody(const pTable: string; pOpen, pClose, pLine: Integer);
var
  VIdx, VFrom, VDepth: Integer;

  procedure Part(pFrom, pTo: Integer);
  begin
    if pTo <= pFrom then
      Fail(FToks[pOpen].Line, 'empty column definition in CREATE TABLE ' + pTable);
    if IsWord(pFrom, 'CONSTRAINT') or IsWord(pFrom, 'PRIMARY') or IsWord(pFrom, 'UNIQUE') or IsWord(pFrom, 'FOREIGN')
      or IsWord(pFrom, 'CHECK') then
      ParseTableConstraint(pTable, pFrom, pTo, pLine)
    else
      ParseColumn(pTable, pFrom, pTo, pLine);
  end;

begin
  if pClose <= pOpen + 1 then
    Fail(FToks[pOpen].Line, 'CREATE TABLE ' + pTable + ' has no columns');
  VFrom := pOpen + 1;
  VDepth := 0;
  for VIdx := pOpen + 1 to pClose - 1 do
    if IsSym(VIdx, '(') then
      Inc(VDepth)
    else if IsSym(VIdx, ')') then
      Dec(VDepth)
    else if (VDepth = 0) and IsSym(VIdx, ',') then
    begin
      Part(VFrom, VIdx);
      VFrom := VIdx + 1;
    end;
  Part(VFrom, pClose);
end;

procedure TDdlParser.ParseCreateTable(pStart: Integer; pLine: Integer; pTemporary: Boolean);
var
  VTable: string;
  VOpen, VClose: Integer;
  VInfo: TFbTable;
begin
  VTable := NameAt(pStart);
  if VTable = '' then
    Fail(pLine, 'CREATE TABLE needs a table name');
  VInfo := Default(TFbTable);
  VInfo.Name := VTable;
  VInfo.RelationKind := REPO_RELKIND_PERSISTENT;
  VOpen := pStart + 1;
  if IsWord(VOpen, 'EXTERNAL') then
  begin
    { EXTERNAL [FILE] 'file' }
    Inc(VOpen);
    if IsWord(VOpen, 'FILE') then
      Inc(VOpen);
    if (VOpen < Length(FToks)) and (FToks[VOpen].Kind = tkString) then
    begin
      VInfo.ExternalFile := FToks[VOpen].Value.Replace('''''', '''');
      Inc(VOpen);
    end;
    VInfo.RelationKind := REPO_RELKIND_EXTERNAL;
  end;
  if not IsSym(VOpen, '(') then
    Fail(pLine, 'CREATE TABLE ' + VTable + ' needs a ( column list )');
  VClose := MatchClose(VOpen);
  if VClose < 0 then
    Fail(pLine, 'unbalanced parenthesis in CREATE TABLE ' + VTable);
  ParseTableBody(VTable, VOpen, VClose, pLine);
  if pTemporary then
    { ON COMMIT PRESERVE ROWS; ON COMMIT DELETE ROWS is the default }
    VInfo.RelationKind := if IsWord(VClose + ON_COMMIT_KIND_OFFSET, 'PRESERVE') then REPO_RELKIND_GTT_PRESERVE
      else REPO_RELKIND_GTT_DELETE;
  FTables.Add(VInfo);
end;

{ All that a declaration says of a domain, as one text to compare }
function DomainFacts(const pDomain: TFbDomain): string;
begin
  Result := string.Join(#10, [pDomain.FieldType, pDomain.SubType, pDomain.FieldLength, pDomain.CharLength, pDomain.Scale,
    pDomain.Precision, pDomain.NullFlag, pDomain.DefaultSource, pDomain.CheckSource, UpperCase(pDomain.Charset),
    UpperCase(pDomain.Collation)]);
end;

{ A domain that a second script declares again counts once; another declaration under the same name is refused: the
  repository holds one row per domain. }
procedure TDdlParser.ParseCreateDomain(pLine: Integer);
var
  VName: string;
  VIdx: Integer;
  VSpec: TColSpec;
  VItem: TFbDomain;
begin
  VName := NameAt(2);
  if VName = '' then
    Fail(pLine, 'CREATE DOMAIN needs a name');
  VIdx := 3;  // dl:ok magic-literal@4848 -- REVIEWED 2026-11-22 FR-SCHEMA: column width / type code of a schema table definition, named by the column beside it
  if IsWord(VIdx, 'AS') then
    Inc(VIdx);
  VSpec := Default(TColSpec);
  ParseType(VIdx, VSpec, pLine);
  ParseAttrs(VIdx, Length(FToks), VSpec, '', '', pLine);
  VItem := Default(TFbDomain);
  VItem.Name := VName;
  VItem.FieldType := VSpec.FieldType;
  VItem.SubType := VSpec.SubType;
  VItem.CharLength := VSpec.CharLength;
  VItem.FieldLength := if VSpec.FieldType in [FB_CHAR, FB_VARCHAR] then VSpec.CharLength * CharBytes(VSpec.Charset)
    else VSpec.FieldLength;
  VItem.Scale := VSpec.Scale;
  VItem.Precision := VSpec.Precision;
  VItem.NullFlag := Ord(VSpec.NotNull);
  VItem.DefaultSource := VSpec.DefaultSource;
  VItem.CheckSource := VSpec.CheckSource;
  VItem.Charset := VSpec.Charset;
  VItem.Collation := CollationOf(VSpec);
  for var VKnown: TFbDomain in FDomains do
    if VKnown.Name = VItem.Name then
    begin
      if DomainFacts(VKnown) <> DomainFacts(VItem) then
        Fail(pLine, 'domain ' + VName + ' is declared before with another type, default, check or character set');
      Exit;
    end;
  FDomains.Add(VItem);
end;

{ the column or constraint behind an ADD }
procedure TDdlParser.ParseAddClause(const pTable: string; pFrom, pTo, pLine: Integer);
begin
  if IsWord(pFrom, 'COLUMN') then
    Inc(pFrom);
  if pFrom >= pTo then
    Fail(pLine, 'ALTER TABLE ' + pTable + ' ADD names nothing');
  if IsWord(pFrom, 'CONSTRAINT') or IsWord(pFrom, 'PRIMARY') or IsWord(pFrom, 'UNIQUE') or IsWord(pFrom, 'FOREIGN')
    or IsWord(pFrom, 'CHECK') then
    ParseTableConstraint(pTable, pFrom, pTo, pLine)
  else
    ParseColumn(pTable, pFrom, pTo, pLine);
end;

{ ALTER TABLE name clause [, clause ...]: every ADD is read, any other clause is listed as unknown }
procedure TDdlParser.ParseAlterTable(pLine: Integer);
var
  VTable: string;
  VIdx, VFrom, VDepth: Integer;

  procedure Clause(pTo: Integer);
  begin
    if IsWord(VFrom, 'ADD') then
      ParseAddClause(VTable, VFrom + 1, pTo, pLine)
    else if (VFrom = STMT_ARG_TOKEN) and (pTo = Length(FToks)) then
      AddUnknown(FFile, pLine, FChunk)
    else
      AddUnknown(FFile, pLine, 'ALTER TABLE ' + VTable + ' ' + SpanText(VFrom, pTo));
    VFrom := pTo + 1;
  end;

begin
  VTable := NameAt(2);
  if VTable = '' then
  begin
    AddUnknown(FFile, pLine, FChunk);
    Exit;
  end;
  VFrom := STMT_ARG_TOKEN;
  VDepth := 0;
  for VIdx := STMT_ARG_TOKEN to High(FToks) do
    if IsSym(VIdx, '(') then
      Inc(VDepth)
    else if IsSym(VIdx, ')') then
      Dec(VDepth)
    else if (VDepth = 0) and IsSym(VIdx, ',') then
      Clause(VIdx);
  Clause(Length(FToks));
end;

{ RECREATE TABLE: what earlier statements said of the table is gone }
procedure TDdlParser.ForgetTable(const pTable: string);
var
  VIdx: Integer;
begin
  for VIdx := FTables.Count - 1 downto 0 do
    if FTables[VIdx].Name = pTable then
      FTables.Delete(VIdx);
  for VIdx := FColumns.Count - 1 downto 0 do
    if FColumns[VIdx].TableName = pTable then
      FColumns.Delete(VIdx);
  for VIdx := FConstraints.Count - 1 downto 0 do
    if FConstraints[VIdx].TableName = pTable then
      FConstraints.Delete(VIdx);
  for VIdx := FIndices.Count - 1 downto 0 do
    if FIndices[VIdx].TableName = pTable then
      FIndices.Delete(VIdx);
  FNextPos.Remove(pTable);
  for var VKind: string in ['PK', 'UNIQUE', 'FK', 'CHECK'] do
    FAutoNames.Remove(AUTO_NAME_PREFIX + pTable + '_' + VKind);
end;

{ CREATE SEQUENCE / GENERATOR name [START WITH n] [INCREMENT [BY] m] }
procedure TDdlParser.ParseCreateSequence(pIdx: Integer);
var
  VSpec: TColSpec;
  VGen: TFbGenerator;
begin
  VGen := Default(TFbGenerator);
  VGen.Name := NameAt(pIdx);
  if VGen.Name = '' then
    Fail(FToks[0].Line, 'CREATE GENERATOR needs a name');
  VSpec := Default(TColSpec);
  VSpec.IdentityStart := IDENTITY_DEFAULT_START;
  VSpec.IdentityIncrement := IDENTITY_DEFAULT_INCREMENT;
  Inc(pIdx);
  ParseIdentityOptions(pIdx, Length(FToks), VSpec);
  VGen.InitialValue := VSpec.IdentityStart;
  VGen.IncrementBy := VSpec.IdentityIncrement;
  FGenerators.Add(VGen);
end;

{ ALTER SEQUENCE / GENERATOR name [RESTART [WITH n]] [INCREMENT [BY] m]: the increment is kept, a restart value is a
  current value (not stored) }
procedure TDdlParser.ParseAlterSequence;
var
  VIdx, VGen: Integer;
  VSpec: TColSpec;
  VItem: TFbGenerator;
begin
  for VGen := 0 to FGenerators.Count - 1 do
    if FGenerators[VGen].Name = NameAt(2) then
    begin
      VItem := FGenerators[VGen];
      VSpec := Default(TColSpec);
      VSpec.IdentityIncrement := VItem.IncrementBy;
      VIdx := STMT_ARG_TOKEN;
      ParseIdentityOptions(VIdx, Length(FToks), VSpec);
      VItem.IncrementBy := VSpec.IdentityIncrement;
      FGenerators[VGen] := VItem;
      Exit;
    end;
  AddUnknown(FFile, FToks[0].Line, FChunk);
end;

{ CREATE [UNIQUE] [ASC | DESC] INDEX name ON table, then (columns) or COMPUTED [BY] (expr), then [WHERE ...];
  malformed = unknown }
procedure TDdlParser.ParseCreateIndex(pIdx: Integer; pUnique, pDescending: Boolean);
var
  VItem: TFbIndex;
  VClose: Integer;
begin
  VItem := Default(TFbIndex);
  VItem.Name := NameAt(pIdx);
  VItem.Unique := pUnique;
  VItem.Descending := pDescending;
  VItem.TableName := NameAt(pIdx + 2);
  pIdx := pIdx + INDEX_KEY_OFFSET;
  if (VItem.Name = '') or (VItem.TableName = '') or not IsWord(pIdx - 2, 'ON') then
  begin
    AddUnknown(FFile, FToks[0].Line, FChunk);
    Exit;
  end;
  if IsWord(pIdx, 'COMPUTED') then
  begin
    Inc(pIdx);
    if IsWord(pIdx, 'BY') then
      Inc(pIdx);
    VClose := if IsSym(pIdx, '(') then MatchClose(pIdx) else -1;
    if VClose < 0 then
    begin
      AddUnknown(FFile, FToks[0].Line, FChunk);
      Exit;
    end;
    VItem.ExpressionSource := SpanText(pIdx, VClose + 1);
  end
  else if IsSym(pIdx, '(') and (MatchClose(pIdx) > 0) then
    VItem.Segments := ColumnList(pIdx, VClose, FToks[0].Line)
  else
  begin
    AddUnknown(FFile, FToks[0].Line, FChunk);
    Exit;
  end;
  FIndices.Add(VItem);
end;

{ ALTER INDEX name ACTIVE | INACTIVE: applied after the last file }
procedure TDdlParser.ParseAlterIndex;
var
  VItem: TPending;
begin
  VItem := Default(TPending);
  VItem.Kind := pkIndexState;
  VItem.Name := NameAt(2);
  VItem.Inactive := IsWord(STMT_ARG_TOKEN, 'INACTIVE');
  VItem.FileName := FFile;
  VItem.Line := FToks[0].Line;
  VItem.Statement := FChunk;
  if (VItem.Name = '') or not (VItem.Inactive or IsWord(STMT_ARG_TOKEN, 'ACTIVE')) then
    AddUnknown(FFile, FToks[0].Line, FChunk)
  else
    FPending.Add(VItem);
end;

{ COMMENT ON TABLE / DOMAIN / INDEX / SEQUENCE / GENERATOR name, or COLUMN t.c, IS 'text' or NULL: applied after the last
  file; any other object kind is listed as unknown (not stored) }
procedure TDdlParser.ParseComment;
var
  VItem: TPending;
  VIdx: Integer;
begin
  VItem := Default(TPending);
  VItem.Kind := pkComment;
  VItem.ObjectKind := if IsWord(2, 'GENERATOR') then 'SEQUENCE' else NameAt(2);
  VItem.FileName := FFile;
  VItem.Line := FToks[0].Line;
  VItem.Statement := FChunk;
  VIdx := STMT_ARG_TOKEN;
  VItem.Name := NameAt(VIdx);
  Inc(VIdx);
  if (VItem.ObjectKind = 'COLUMN') and IsSym(VIdx, '.') then
  begin
    VItem.Column := NameAt(VIdx + 1);
    Inc(VIdx, 2);
  end;
  if not (MatchText(VItem.ObjectKind, ['TABLE', 'COLUMN', 'DOMAIN', 'INDEX', 'SEQUENCE']) and IsWord(VIdx, 'IS')) then
  begin
    AddUnknown(FFile, FToks[0].Line, FChunk);
    Exit;
  end;
  Inc(VIdx);
  if (VIdx < Length(FToks)) and (FToks[VIdx].Kind = tkString) then
    VItem.Text := FToks[VIdx].Value.Replace('''''', '''');
  FPending.Add(VItem);
end;

{ COMMENT ON / ALTER INDEX against everything the files declared; a target that does not exist is listed as unknown }
procedure TDdlParser.ApplyPending;
var
  VItem: TPending;
  VFound: Boolean;
  i: Integer;
  VTab: TFbTable;
  VCol: TFbColumn;
  VDom: TFbDomain;
  VIdx: TFbIndex;
  VGen: TFbGenerator;
begin
  for VItem in FPending do
  begin
    VFound := False;
    if (VItem.Kind = pkIndexState) or (VItem.ObjectKind = 'INDEX') then
      for i := 0 to FIndices.Count - 1 do
        if FIndices[i].Name = VItem.Name then
        begin
          VIdx := FIndices[i];
          if VItem.Kind = pkIndexState then
            VIdx.Inactive := VItem.Inactive
          else
            VIdx.Description := VItem.Text;
          FIndices[i] := VIdx;
          VFound := True;
        end;
    if VItem.ObjectKind = 'TABLE' then
      for i := 0 to FTables.Count - 1 do
        if FTables[i].Name = VItem.Name then
        begin
          VTab := FTables[i];
          VTab.Description := VItem.Text;
          FTables[i] := VTab;
          VFound := True;
        end;
    if VItem.ObjectKind = 'COLUMN' then
      for i := 0 to FColumns.Count - 1 do
        if (FColumns[i].TableName = VItem.Name) and (FColumns[i].ColumnName = VItem.Column) then
        begin
          VCol := FColumns[i];
          VCol.Description := VItem.Text;
          FColumns[i] := VCol;
          VFound := True;
        end;
    if VItem.ObjectKind = 'DOMAIN' then
      for i := 0 to FDomains.Count - 1 do
        if FDomains[i].Name = VItem.Name then
        begin
          VDom := FDomains[i];
          VDom.Description := VItem.Text;
          FDomains[i] := VDom;
          VFound := True;
        end;
    if VItem.ObjectKind = 'SEQUENCE' then
      for i := 0 to FGenerators.Count - 1 do
        if FGenerators[i].Name = VItem.Name then
        begin
          VGen := FGenerators[i];
          VGen.Description := VItem.Text;
          FGenerators[i] := VGen;
          VFound := True;
        end;
    if not VFound then
      AddUnknown(VItem.FileName, VItem.Line, VItem.Statement);
  end;
end;

{ A PSQL module statement (its body holds ;, which is why a script wraps it in SET TERM): [CREATE [OR ALTER] |
  RECREATE | ALTER] PROCEDURE / TRIGGER / FUNCTION / PACKAGE [BODY], or EXECUTE BLOCK. Reads FToks. }
{ the texts between the commas of the parenthesis pOpen .. pClose, as written }
function TDdlParser.ValueList(pOpen, pClose: Integer): TArray<string>;
begin
  Result := nil;
  var VDepth: Integer := 0;
  var VFrom: Integer := pOpen + 1;
  for var VIdx: Integer := pOpen + 1 to pClose do
  begin
    if (VDepth = 0) and (IsSym(VIdx, ',') or (VIdx = pClose)) then
    begin
      Result := Result + [SpanText(VFrom, VIdx)];
      VFrom := VIdx + 1;
    end;
    if IsSym(VIdx, '(') then
      Inc(VDepth)
    else if IsSym(VIdx, ')') then
      Dec(VDepth);
  end;
end;

{ INSERT INTO table (columns) [OVERRIDING SYSTEM VALUE] VALUES (values): kept for ApplyInserts; False for any other shape }
function TDdlParser.ParseInsert: Boolean;
const
  COLUMNS_TOKEN = 3;     { INSERT INTO table <(> }
  OVERRIDING_WORDS = 3;  { OVERRIDING SYSTEM VALUE }
begin
  if not (IsWord(0, 'INSERT') and IsWord(1, 'INTO') and IsSym(COLUMNS_TOKEN, '(')) then
    Exit(False);
  var VClose: Integer := MatchClose(COLUMNS_TOKEN);
  if VClose < 0 then
    Exit(False);
  var VIdx: Integer := VClose + 1;
  if IsWord(VIdx, 'OVERRIDING') then
    Inc(VIdx, OVERRIDING_WORDS);
  if not (IsWord(VIdx, 'VALUES') and IsSym(VIdx + 1, '(') and (MatchClose(VIdx + 1) = High(FToks))) then
    Exit(False);
  var VInsert: TInsert := Default(TInsert);
  VInsert.Table := NameAt(2);
  VInsert.Columns := ColumnList(COLUMNS_TOKEN, VClose, FToks[0].Line);
  VInsert.Values := ValueList(VIdx + 1, High(FToks));
  VInsert.FileName := FFile;
  VInsert.Statement := FChunk;
  VInsert.Line := FToks[0].Line;
  Result := Length(VInsert.Columns) = Length(VInsert.Values);
  if Result then
    FInserts.Add(VInsert);
end;

{ the end of the statement dispatcher: an INSERT is judged after the last file, anything else is unknown }
procedure TDdlParser.KeepInsertOrUnknown;
begin
  if not ParseInsert then
    AddUnknown(FFile, FToks[0].Line, FChunk);
end;

function KeyOf(const pModel: TFbSchemaModel; const pTable: string): TArray<string>;
begin
  Result := nil;
  for var VConstraint: TFbConstraint in pModel.Constraints do
    if SameText(VConstraint.Kind, 'PK') and SameText(VConstraint.TableName, pTable) then
      Exit(VConstraint.Columns);
end;

{ the effective default of a column without the word DEFAULT; '' without one }
function DefaultOf(const pModel: TFbSchemaModel; const pTable, pColumn: string): string;
begin
  Result := '';
  for var VColumn: TFbColumn in pModel.Columns do
    if SameText(VColumn.TableName, pTable) and SameText(VColumn.ColumnName, pColumn) then
      Result := VColumn.DefaultSource.Trim;
  if StartsText(DEFAULT_PREFIX, Result) then
    Result := Trim(Copy(Result, Length(DEFAULT_PREFIX) + 1, MaxInt));
end;

{ the none record the INSERT is, as one element; nil when it is none, or pKept has one of its table already }
function NoneRecordOf(const pModel: TFbSchemaModel; const pInsert: TInsert; const pKept: TArray<TNoneRecord>): TArray<TNoneRecord>;
begin
  Result := nil;
  var VKey: TArray<string> := KeyOf(pModel, pInsert.Table);
  if (VKey = nil) or (NoneRecordIndex(pKept, pInsert.Table) >= 0) then
    Exit;
  var VKeys: Integer := 0;
  var VPairs: TArray<string> := nil;
  for var VIdx: Integer := 0 to High(pInsert.Columns) do
  begin
    var VIsKey: Boolean := MatchText(pInsert.Columns[VIdx], VKey);
    if VIsKey and not IsNoneKey(pInsert.Values[VIdx]) then
      Exit;
    if VIsKey then
      Inc(VKeys);
    if VIsKey or (pInsert.Values[VIdx] <> DefaultOf(pModel, pInsert.Table, pInsert.Columns[VIdx])) then
      VPairs := VPairs + [pInsert.Columns[VIdx] + '=' + pInsert.Values[VIdx]];
  end;
  if VKeys = Length(VKey) then
    try
      Result := ParseNoneRecords([pInsert.Table + ':' + string.Join(';', VPairs)]);
    except
      on ENoneRecordError do
        Result := nil; { a value that is no literal, or too long to keep: the statement is listed as unknown }
    end;
end;

function TDdlParser.IsPsqlModule: Boolean;
var
  VIdx: Integer;
begin
  if IsWord(0, 'EXECUTE') then
    Exit(IsWord(1, 'BLOCK'));
  if not (IsWord(0, 'CREATE') or IsWord(0, 'ALTER') or IsWord(0, 'RECREATE')) then
    Exit(False);
  VIdx := 1;
  if IsWord(VIdx, 'OR') and IsWord(VIdx + 1, 'ALTER') then
    Inc(VIdx, 2);
  Result := IsWord(VIdx, 'PROCEDURE') or IsWord(VIdx, 'TRIGGER') or IsWord(VIdx, 'FUNCTION') or IsWord(VIdx, 'PACKAGE');
end;

{ True (and counted in FSkipped) for a PSQL module statement inside a SET TERM block; reads FToks. }
function TDdlParser.SkippedInBlock(pInBlock: Boolean): Boolean;
begin
  Result := pInBlock and IsPsqlModule;
  if Result then
    Inc(FSkipped);
end;

{ CREATE DATABASE .. DEFAULT CHARACTER SET x, ALTER DATABASE .. SET DEFAULT CHARACTER SET x }
procedure TDdlParser.ReadDefaultCharset;
var
  VI: Integer;
begin
  for VI := 0 to High(FToks) do
    if IsWord(VI, 'DEFAULT') and IsWord(VI + 1, 'CHARACTER') and IsWord(VI + 2, 'SET') then
      FDefaultCharset := UpperCase(NameAt(VI + CHARSET_NAME_OFFSET));
end;

procedure TDdlParser.Statement(const pChunk: string; pFirstLine: Integer; pInBlock: Boolean);  // dl:ok too-many-exit-points@b63f -- REVIEWED 2026-12-01 RG-MODEL.2: statement dispatcher, one guard Exit per statement kind (schema 8 added ALTER SEQUENCE / ALTER INDEX / COMMENT ON / CREATE INDEX)
var
  VIdx: Integer;
  VTemporary, VUnique, VDescending: Boolean;
begin
  Tokenize(pChunk, pFirstLine);
  if Length(FToks) = 0 then
    Exit;
  if IsWord(0, 'SET') and IsWord(1, 'TERM') then
    Exit;
  if SkippedInBlock(pInBlock) then
    Exit;
  VIdx := 1;
  if IsWord(0, 'CREATE') then
  begin
    if IsWord(VIdx, 'OR') then
      Inc(VIdx, 2);
    VTemporary := IsWord(VIdx, 'GLOBAL');
    if VTemporary then
      Inc(VIdx, 2);
    if IsWord(VIdx, 'DOMAIN') then
    begin
      ParseCreateDomain(FToks[0].Line);
      Exit;
    end;
    if IsWord(VIdx, 'TABLE') then
    begin
      ParseCreateTable(VIdx + 1, FToks[0].Line, VTemporary);
      Exit;
    end;
    if IsWord(VIdx, 'GENERATOR') or IsWord(VIdx, 'SEQUENCE') then
    begin
      ParseCreateSequence(VIdx + 1);
      Exit;
    end;
    VUnique := False;
    VDescending := False;
    while IsWord(VIdx, 'UNIQUE') or IsWord(VIdx, 'ASC') or IsWord(VIdx, 'ASCENDING') or IsWord(VIdx, 'DESC')
      or IsWord(VIdx, 'DESCENDING') do
    begin
      VUnique := VUnique or IsWord(VIdx, 'UNIQUE');
      VDescending := VDescending or IsWord(VIdx, 'DESC') or IsWord(VIdx, 'DESCENDING');
      Inc(VIdx);
    end;
    if IsWord(VIdx, 'INDEX') then
    begin
      ParseCreateIndex(VIdx + 1, VUnique, VDescending);
      Exit;
    end;
  end
  else if IsWord(0, 'RECREATE') and (IsWord(1, 'TABLE') or IsWord(1, 'GLOBAL')) then
  begin
    VTemporary := IsWord(1, 'GLOBAL');
    VIdx := if VTemporary then RECREATE_TEMPORARY_NAME else 2;
    ForgetTable(NameAt(VIdx));
    ParseCreateTable(VIdx, FToks[0].Line, VTemporary);
    Exit;
  end
  else if IsWord(0, 'ALTER') and IsWord(1, 'TABLE') then
  begin
    ParseAlterTable(FToks[0].Line);
    Exit;
  end
  else if IsWord(0, 'ALTER') and (IsWord(1, 'SEQUENCE') or IsWord(1, 'GENERATOR')) then
  begin
    ParseAlterSequence;
    Exit;
  end
  else if IsWord(0, 'ALTER') and IsWord(1, 'INDEX') then
  begin
    ParseAlterIndex;
    Exit;
  end
  else if IsWord(0, 'COMMENT') and IsWord(1, 'ON') then
  begin
    ParseComment;
    Exit;
  end;
  if (IsWord(0, 'CREATE') or IsWord(0, 'ALTER')) and (IsWord(1, 'DATABASE') or IsWord(1, 'SCHEMA')) then
    ReadDefaultCharset;
  KeepInsertOrUnknown;
end;

procedure TDdlParser.Feed(const pText, pFileName: string);
var
  VPos, VLen, VLine, VChunkLine: Integer;
  VTerm: string;
  VChunk: TStringBuilder;
  VCh: Char;
  VQuote: Char;
  VHasText: Boolean;

  procedure FlushChunk;
  var
    VText, VNewTerm: string;
    VSetTermTokens: TArray<string>;
  begin
    VText := VChunk.ToString;
    VChunk.Clear;
    VHasText := False;
    if Trim(VText) = '' then
      Exit;
    VSetTermTokens := Trim(VText).Split([' ', #9, #13, #10], TStringSplitOptions.ExcludeEmpty);
    if (Length(VSetTermTokens) >= 3) and SameText(VSetTermTokens[0], 'SET') and SameText(VSetTermTokens[1], 'TERM') then  // dl:ok magic-literal@d325 -- REVIEWED 2026-11-22 FR-SCHEMA: column width / type code of a schema table definition, named by the column beside it
    begin
      VNewTerm := VSetTermTokens[2];
      Statement(VText, VChunkLine, False);
      VTerm := VNewTerm;
      Exit;
    end;
    Statement(VText, VChunkLine, VTerm <> ';');
  end;

  { True when the character at VPos is the only non-blank one of its line. }
  function LoneOnLine: Boolean;
  var
    VAt: Integer;
  begin
    VAt := VPos - 1;
    while (VAt >= 1) and (pText[VAt] <> #10) do
    begin
      if pText[VAt] > ' ' then
        Exit(False);
      Dec(VAt);
    end;
    VAt := VPos + 1;
    while (VAt <= VLen) and (pText[VAt] <> #10) do
    begin
      if pText[VAt] > ' ' then
        Exit(False);
      Inc(VAt);
    end;
    Result := True;
  end;

  { a ^-separated script without SET TERM ^ ; is refused, never read as one statement }
  procedure RefuseLoneCaret;
  begin
    if (VCh = CARET_TERM) and (VTerm <> CARET_TERM) and LoneOnLine then
      Fail(VLine, LONE_CARET_MSG);
  end;

begin
  FFile := pFileName;
  VTerm := ';';
  VLen := Length(pText);
  VPos := 1;
  VLine := 1;
  VChunkLine := 1;
  VChunk := TStringBuilder.Create;
  VHasText := False;
  try
    while VPos <= VLen do
    begin
      VCh := pText[VPos];
      if (VCh = '-') and (VPos < VLen) and (pText[VPos + 1] = '-') then
      begin
        while (VPos <= VLen) and (pText[VPos] <> #10) do
          Inc(VPos);
        Continue;
      end;
      if (VCh = '/') and (VPos < VLen) and (pText[VPos + 1] = '*') then
      begin
        Inc(VPos, 2);
        while (VPos < VLen) and not ((pText[VPos] = '*') and (pText[VPos + 1] = '/')) do
        begin
          if pText[VPos] = #10 then
          begin
            Inc(VLine);
            VChunk.Append(#10);
          end;
          Inc(VPos);
        end;
        Inc(VPos, 2);
        VChunk.Append(' ');
        Continue;
      end;
      if (VCh = '''') or (VCh = '"') then
      begin
        VQuote := VCh;
        VHasText := True;
        VChunk.Append(VCh);
        Inc(VPos);
        while (VPos <= VLen) and (pText[VPos] <> VQuote) do
        begin
          if pText[VPos] = #10 then
            Inc(VLine);
          VChunk.Append(pText[VPos]);
          Inc(VPos);
        end;
        if VPos <= VLen then
          VChunk.Append(VQuote);
        Inc(VPos);
        Continue;
      end;
      RefuseLoneCaret;
      if (VCh = VTerm[1]) and (Copy(pText, VPos, Length(VTerm)) = VTerm) then
      begin
        { a stray terminator (an empty statement) just clears the chunk }
        if VHasText then
          FlushChunk
        else
          VChunk.Clear;
        Inc(VPos, Length(VTerm));
        VChunkLine := VLine;
        Continue;
      end;
      if VCh = #10 then
        Inc(VLine);
      if (not VHasText) and (VCh <= ' ') then
      begin
        { leading blanks are not part of the statement: its first line is the line of its first character }
        Inc(VPos);
        Continue;
      end;
      if not VHasText then
      begin
        VChunkLine := VLine;
        VHasText := True;
      end;
      VChunk.Append(VCh);
      Inc(VPos);
    end;
    if VHasText then
      FlushChunk;
  finally
    VChunk.Free;
  end;
end;

{ After the last file: column and domain types borrowed from domains, FK targets resolved. }
procedure TDdlParser.Finish;
var
  VIdx: Integer;
  VCol: TFbColumn;
  VFk, VKey: TFbConstraint;
  VWanted: string;
begin
  for VIdx := 0 to FColumns.Count - 1 do
  begin
    VCol := FColumns[VIdx];
    if (VCol.DomainName <> '') and (VCol.FieldType = 0) then
      for var Item in FDomains do
        if Item.Name = VCol.DomainName then
        begin
          VCol.FieldType := Item.FieldType;
          VCol.SubType := Item.SubType;
          VCol.FieldLength := Item.FieldLength;
          VCol.CharLength := Item.CharLength;
          VCol.Scale := Item.Scale;
          if VCol.DefaultSource = '' then
            VCol.DefaultSource := Item.DefaultSource;
          if Item.NullFlag <> 0 then
            VCol.NullFlag := 1;
          VCol.Precision := Item.Precision;
          if VCol.Charset = '' then
            VCol.Charset := Item.Charset;
          if VCol.Collation = '' then
            VCol.Collation := Item.Collation;
          FColumns[VIdx] := VCol;
          Break;
        end;
  end;
  for VIdx := 0 to FConstraints.Count - 1 do
  begin
    VFk := FConstraints[VIdx];
    if VFk.Kind <> 'FK' then
      Continue;
    VWanted := VFk.RefConstraint;
    VFk.RefConstraint := '';
    for VKey in FConstraints do
    begin
      if (VKey.TableName = VFk.RefTable) and ((VKey.Kind = 'PK') or (VKey.Kind = 'UNIQUE'))
        and ((VWanted = '') or (VWanted = '(' + string.Join(',', VKey.Columns) + ')')) then
      begin
        if (VWanted <> '') or (VKey.Kind = 'PK') then
        begin
          VFk.RefConstraint := VKey.Name;
          Break;
        end;
      end;
    end;
    FConstraints[VIdx] := VFk;
  end;
  ApplyPending;
end;

function TDdlParser.Result(const pDatabase: string): TFbDdlResult;
var
  VGen: TFbGenerator;
begin
  Finish;
  Result := Default(TFbDdlResult);
  Result.Model.Source := 'ddl';
  Result.Model.Database := pDatabase;
  Result.Model.Domains := FDomains.ToArray;
  Result.Model.Columns := FColumns.ToArray;
  Result.Model.Constraints := FConstraints.ToArray;
  for VGen in FGenerators do
    Result.Model.Generators := Result.Model.Generators + [VGen.Name];
  Result.Model.GeneratorFacts := FGenerators.ToArray;
  Result.Model.Tables := FTables.ToArray;
  Result.Model.Indices := FIndices.ToArray;
  Result.Model.FactsVersion := REPO_SCHEMA_VERSION_REGEN;
  SortSchemaModel(Result.Model);
  for var VInsert: TInsert in FInserts do
  begin
    var VRecord: TArray<TNoneRecord> := NoneRecordOf(Result.Model, VInsert, Result.NoneRecords);
    if VRecord = nil then
      AddUnknown(VInsert.FileName, VInsert.Line, VInsert.Statement);
    Result.NoneRecords := Result.NoneRecords + VRecord;
  end;
  Result.Unknown := FUnknown.ToArray;
  Result.SkippedBlockStatements := FSkipped;
end;

{ ---- API -------------------------------------------------------------------- }

function ReadDdlText(const pText, pFileName: string): TFbDdlResult;
var
  VParser: TDdlParser;
begin
  VParser := TDdlParser.Create;
  try
    VParser.Feed(pText, pFileName);
    Result := VParser.Result(pFileName);
  finally
    VParser.Free;
  end;
end;

function ReadDdlFiles(const pFiles: TArray<string>): TFbDdlResult;
var
  VParser: TDdlParser;
  VFile: string;
begin
  VParser := TDdlParser.Create;
  try
    for VFile in pFiles do
    begin
      if not TFile.Exists(VFile) then
        raise EFbDdlError.CreateFmt('%s(0): the DDL file does not exist', [VFile]);
      VParser.Feed(TSourceFile.ReadAllText(VFile), VFile);
    end;
    Result := VParser.Result(string.Join(';', pFiles));
  finally
    VParser.Free;
  end;
end;

end.
