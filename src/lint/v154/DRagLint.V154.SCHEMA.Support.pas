unit DRagLint.V154.SCHEMA.Support;

{ Wave v154 lane SCHEMA -- helpers of DRagLint.V154.SCHEMA (private to the lane): the repository facts of the run, the
  forms, and the checks
    schema-unknown-column   -- a field, a select item or an INSERT column that a known table does not have
    schema-type-mismatch    -- an accessor or a persistent field class whose kind clashes with the column type
    schema-required-not-set -- an INSERT that leaves out a column the database requires and does not fill
  The dataset side (one known SQL text, its table) comes from DRagLint.V154.SqlText, the column side from
  DRagLint.FieldRepo.SchemaFactsEx. Whatever either side does not state is silent. }

interface

uses
  System.SysUtils
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  , DRagLint.V154.SqlText
  , DRagLint.FieldRepo.SchemaFactsEx
  ;

const
  RULE_UNKNOWN = 'schema-unknown-column';
  RULE_TYPE = 'schema-type-mismatch';
  RULE_REQUIRED = 'schema-required-not-set';
  { 2.2 S2 (typed-rules design R1): a read accessor that loses digits of the column }
  RULE_PRECISION = 'schema-precision-loss';
  { 2.2 S3 (R3): a nullable column read into a value type with no IsNull check }
  RULE_NULLABLE = 'nullable-read-as-value';
  { TField.Clear, lower case, among the accessors of FieldWritesOf }
  MEMBER_CLEAR = 'clear';

type
  /// <summary>A SQL text the source states as a whole, and where.</summary>
  TStatedSql = record
    /// <summary>What the text says.</summary>
    Facts: TSqlTextFacts;
    /// <summary>The .pas or .dfm it stands in.</summary>
    Path: string;
    /// <summary>1-based position; EndCol = Col for a form.</summary>
    Line: Integer;
    Col: Integer;
    EndCol: Integer;
    /// <summary>The DL_EXCEPTIONS key of the component or variable that holds it.</summary>
    Dataset: string;
  end;

  /// <summary>One place where the code sets a field whose table column is known.</summary>
  TFieldWrite = record
    /// <summary>The column.</summary>
    Fact: TSchemaColumn;
    /// <summary>The DL_EXCEPTIONS key of the dataset.</summary>
    Dataset: string;
    /// <summary>The variable or component of the dataset, as the code names it; '' for a persistent field.</summary>
    DatasetName: string;
    /// <summary>The persistent field component; '' for FieldByName and FindField.</summary>
    Component: string;
    /// <summary>The member that sets the value, lower case: asstring, value, clear ...</summary>
    Accessor: string;
    /// <summary>The syntax node of that member's name; valid while the file stays in TAstParseCache.</summary>
    Node: TTSNode;
    /// <summary>1-based position of the field.</summary>
    Line: Integer;
    Col: Integer;
    EndCol: Integer;
    /// <summary>True when the dataset is a memory table and the column is the one the repository records as its origin.</summary>
    Memory: Boolean;
    /// <summary>Asks the index whether other code can give the dataset another table; True = it cannot. Costs a query.</summary>
    Sure: TFunc<Boolean>;
  end;

/// <summary>The schema facts of the project's field repository.</summary>
/// <param name="ACtx">The file being linted.</param>
/// <returns>nil when there is no repository or it holds no schema facts.</returns>
/// <remarks>
/// Kept for the process until the repository file changes. Thread-safe. A run narrowed to one rule says on stderr
/// what it read, or why not; any other run hears it from DRagLint.Lint.SchemaRules.RunSchemaRules.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckDfm (DRagLint.V154.SCHEMA.pas), DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckFile (DRagLint.V154.SCHEMA.pas), DRagLint.V220.TypedRules2.TV220TypedRules2.CheckFile (DRagLint.V220.TypedRules2.pas)</para>
/// <para>Calls: DRagLint.Lint.SchemaRules.RepoOfCommandLine, DRagLint.Lint.SchemaRules.ReportSchemaRun, DRagLint.Lint.SchemaRules.SchemaRepositoryOf, DRagLint.Storage.SQLite.TSQLiteSymbolStore.DbPath, DRagLint.V154.SCHEMA.Support.IsQuiet, DRagLint.V154.SCHEMA.Support.Refresh, GetTickCount64, System.SysUtils.SameText/2</para>
/// <para>Returns: GFacts</para>
/// <seealso cref="DRagLint.Lint.SchemaRules.RepoOfCommandLine"/>
/// <seealso cref="DRagLint.Lint.SchemaRules.ReportSchemaRun"/>
/// <seealso cref="DRagLint.Lint.SchemaRules.SchemaRepositoryOf"/>
/// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.DbPath"/>
/// <seealso cref="DRagLint.V154.SCHEMA.Support.IsQuiet"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FactsOf(const ACtx: TV151FileCtx): ISchemaFacts;

/// <summary>Drops the schema facts kept for the process; the next FactsOf reads the repository again.</summary>
/// <remarks>Thread-safe. For the end of a run: in a host the next run can come within the same second as a change of the repository.</remarks>
procedure ResetSchemaFacts;

/// <summary>True when the unit can hold anything the lane looks at.</summary>
/// <param name="AFile">The .pas file.</param>
/// <returns>False when no field or SQL member is named in it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckFile (DRagLint.V154.SCHEMA.pas)</para>
/// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
/// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
/// <seealso cref="System.SysUtils.TEncoding.GetString"/>
/// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MayUseFields(const AFile: string): Boolean;

/// <summary>The three rules on the datasets and the SQL texts of one unit, and schema-precision-loss on its field reads.</summary>
/// <param name="ACtx">The file.</param>
/// <param name="AScan">Its datasets.</param>
/// <param name="AFacts">The repository facts; not nil.</param>
/// <returns>Findings of the rules ACtx wants; nil when none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckFile (DRagLint.V154.SCHEMA.pas)</para>
/// <para>Calls: DRagLint.V151.Api.TV151FileCtx.Wants, DRagLint.V154.SCHEMA.Support.CheckSites, DRagLint.V154.SCHEMA.Support.MissingInSql, DRagLint.V154.SCHEMA.Support.StatedInUnit, DRagLint.V154.SCHEMA.Support.UnknownInSql</para>
/// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
/// <seealso cref="DRagLint.V154.SCHEMA.Support.CheckSites"/>
/// <seealso cref="DRagLint.V154.SCHEMA.Support.MissingInSql"/>
/// <seealso cref="DRagLint.V154.SCHEMA.Support.StatedInUnit"/>
/// <seealso cref="DRagLint.V154.SCHEMA.Support.UnknownInSql"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CheckUnit(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts): TArray<TLintFinding>;

/// <summary>schema-type-mismatch on persistent fields used by the unit, of its own form or another unit's.</summary>
/// <param name="ACtx">The file; needs its Store.</param>
/// <param name="AFacts">The repository facts; not nil.</param>
/// <returns>Findings; nil when none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckFile (DRagLint.V154.SCHEMA.pas)</para>
/// <para>Calls: Copy, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V154.SCHEMA.Support.CheckUse, DRagLint.V154.SCHEMA.Support.IsWrittenUse, DRagLint.V154.SCHEMA.Support.NewQuery, DRagLint.V154.SCHEMA.Support.UsesOf, System.SysUtils.SameText/2, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8, System.SysUtils.TStringHelper.Split/1</para>
/// <para>SQL: reads SQLITE_MASTER</para>
/// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
/// <seealso cref="DRagLint.V154.SCHEMA.Support.CheckUse"/>
/// <seealso cref="DRagLint.V154.SCHEMA.Support.IsWrittenUse"/>
/// <seealso cref="DRagLint.V154.SCHEMA.Support.NewQuery"/>
/// <seealso cref="DRagLint.V154.SCHEMA.Support.UsesOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CheckFieldUse(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts): TArray<TLintFinding>;

/// <summary>The three rules on the persistent fields and the SQL texts of the unit's form.</summary>
/// <param name="ACtx">The file; DfmPath is not empty.</param>
/// <param name="AFacts">The repository facts; not nil.</param>
/// <returns>Findings in the .dfm; nil when none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckDfm (DRagLint.V154.SCHEMA.pas)</para>
/// <para>Calls: DRagLint.V151.Api.TV151FileCtx.Wants, DRagLint.V154.SCHEMA.Support.CheckFormField, DRagLint.V154.SCHEMA.Support.FormOf, DRagLint.V154.SCHEMA.Support.MissingInSql, DRagLint.V154.SCHEMA.Support.SpeaksDatabase, DRagLint.V154.SCHEMA.Support.UnknownInSql</para>
/// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
/// <seealso cref="DRagLint.V154.SCHEMA.Support.CheckFormField"/>
/// <seealso cref="DRagLint.V154.SCHEMA.Support.FormOf"/>
/// <seealso cref="DRagLint.V154.SCHEMA.Support.MissingInSql"/>
/// <seealso cref="DRagLint.V154.SCHEMA.Support.SpeaksDatabase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CheckForm(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts): TArray<TLintFinding>;

/// <summary>Every place where the unit sets a field of a known table column: FieldByName('X').AsString := .., a persistent field, and
/// Clear of either.</summary>
/// <param name="ACtx">The file. Persistent fields need its Store.</param>
/// <param name="AScan">Its datasets.</param>
/// <param name="AFacts">The repository facts; not nil.</param>
/// <returns>In source order per kind; calculated and lookup fields are left out.</returns>
/// <remarks>Ask Sure of an item before you report it. AScan must live as long as the items.</remarks>
function FieldWritesOf(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts): TArray<TFieldWrite>;

/// <summary>Every place where the unit reads the value of a field of a known table column, in the ways FieldWritesOf knows (2.15).</summary>
/// <param name="ACtx">The file. Persistent fields need its Store.</param>
/// <param name="AScan">Its datasets.</param>
/// <param name="AFacts">The repository facts; not nil.</param>
/// <returns>Reads by AsString and its like, Value, Text and DisplayText; Node is that member.</returns>
/// <remarks>Ask Sure of an item before you report it. AScan must live as long as the items.</remarks>
function FieldReadsOf(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts): TArray<TFieldWrite>;

/// <summary>The SQL texts the unit's code states as a whole.</summary>
/// <param name="ACtx">The file.</param>
/// <param name="AScan">Its datasets.</param>
/// <returns>The one text of a dataset, else each text set by one literal or constant.</returns>
function StatedInUnit(const ACtx: TV151FileCtx; const AScan: TSqlTextScan): TArray<TStatedSql>;

/// <summary>The SQL texts of the unit's form, those of its update components included.</summary>
/// <param name="ACtx">The file; without a form the result is empty.</param>
/// <returns>SQL, CommandText, InsertSQL and ModifySQL of the components that can speak to the database.</returns>
function StatedInForm(const ACtx: TV151FileCtx): TArray<TStatedSql>;

/// <summary>The member used on the result of a call: AsInteger of FieldByName('X').AsInteger.</summary>
/// <param name="ASite">The node of the called name.</param>
/// <returns>A null node when the result is not used that way.</returns>
function AccessorOf(const ASite: TTSNode): TTSNode;

/// <summary>True when the member is assigned to.</summary>
/// <param name="AAccessor">A node of AccessorOf; may be null.</param>
/// <returns>False for a read.</returns>
function IsWritten(const AAccessor: TTSNode): Boolean;

/// <summary>The DL_EXCEPTIONS dataset key of a dataset of the unit.</summary>
/// <param name="ACtx">The file.</param>
/// <param name="AData">The dataset.</param>
/// <returns>unit.component; the bare name of a local variable.</returns>
function DatasetKeyOf(const ACtx: TV151FileCtx; const AData: TSqlDataset): string;

/// <summary>A finding on one line.</summary>
/// <param name="ARule">Rule id.</param>
/// <param name="AMessage">What is wrong.</param>
/// <param name="APath">The file.</param>
/// <param name="ALine">1-based line.</param>
/// <param name="ACol">1-based first column.</param>
/// <param name="AEndCol">Column after the last character.</param>
/// <returns>A warning.</returns>
function FindingAt(const ARule, AMessage, APath: string; ALine, ACol, AEndCol: Integer): TLintFinding;

/// <summary>True when a DL_EXCEPTIONS row accepts the finding.</summary>
/// <param name="AFacts">The repository facts.</param>
/// <param name="ARule">Rule id.</param>
/// <param name="ADataset">Dataset key.</param>
/// <param name="ATable">Table.</param>
/// <param name="AField">Column.</param>
/// <returns>True: do not report.</returns>
function Excepted(const AFacts: ISchemaFacts; const ARule, ADataset, ATable, AField: string): Boolean;

implementation

uses
  DRagLint.Core.DelphiName,
  DRagLint.Sql.WideBind
  , System.IOUtils
  , System.StrUtils
  , System.DateUtils
  , System.Math
  , System.Classes
  , System.Generics.Collections
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , Winapi.Windows
  , FireDAC.Comp.Client
  , FireDAC.Stan.Error
  , FireDAC.Stan.Param
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Encoding
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Parser.DFM
  , DRagLint.Parser.DFMProps
  , DRagLint.Storage.SQLite
  , DRagLint.FieldRepo.DfmReadSql
  , DRagLint.FieldRepo.Exceptions
  , DRagLint.Lint.SchemaRules
  , DRagLint.LSP.TypeFacts
  , DRagLint.V220.TypedFacts
  , DRagLint.Core.FormText  { 2.7: a binary form as its text }
  ;

const
  SEVERITY_WARNING = 'warning';
  BINARY_DFM_BYTE = $FF;
  MAX_LISTED = 6;
  LOCATE_TTL_MS = 2000;      // how long a located repository path is trusted inside one run
  KIND_LIST = 'list';
  OBJECT_KIND = 'object';
  FACT_TABLES = 2;           // the two tables IsFixed needs
  PROP_FIELD_NAME = 'FieldName';
  PROP_TABLE_NAME = 'TableName';
  MEMBER_FIELD_BY_NAME = 'fieldbyname';
  CLASH_RAISES = 'raises at run time';
  CLASH_CONVERTS = 'converts the text and raises EConvertError for anything else';
  LIST_PROPS: array[0..2] of string = ('SQL.Strings', 'CommandText.Strings', 'CommandText');
  { the statements an update component sends }
  UPDATE_PROPS: array[0..1] of string = ('InsertSQL.Strings', 'ModifySQL.Strings');
  { accessors of TField by the kind of value they need }
  NUMBER_ACCESSORS: array[0..7] of string = ('asinteger', 'aslargeint', 'aslongword', 'asfloat', 'assingle', 'asextended',
    'ascurrency', 'asbcd');
  ORDINAL_ACCESSORS: array[0..2] of string = ('asinteger', 'aslargeint', 'aslongword');
  DATE_ACCESSORS: array[0..1] of string = ('asdatetime', 'assqltimestamp');
  ACCESSOR_LIST = '''asinteger'', ''aslargeint'', ''aslongword'', ''asfloat'', ''assingle'', ''asextended'', ''ascurrency'', ' +
    '''asbcd'', ''asdatetime'', ''assqltimestamp'', ''asboolean''';
  { every member that sets a field }
  WRITE_LIST = ACCESSOR_LIST + ', ''asstring'', ''aswidestring'', ''asansistring'', ''asvariant'', ''value'', ''clear''';
  { every member that gives the value of a field }
  READ_LIST = ACCESSOR_LIST + ', ''asstring'', ''aswidestring'', ''asansistring'', ''asvariant'', ''value'', ''text'', ''displaytext''';
  BOOL_ACCESSOR = 'asboolean';
  INTEGER_ACCESSOR = 'asinteger';
  BCD_ACCESSOR = 'asbcd';
  { persistent field classes by the kind of column they can open }
  TEXT_FIELDS: array[0..1] of string = ('TStringField', 'TWideStringField');
  MEMO_FIELDS: array[0..1] of string = ('TMemoField', 'TWideMemoField');
  NUMBER_FIELDS: array[0..14] of string = ('TIntegerField', 'TSmallintField', 'TLargeintField', 'TWordField', 'TLongWordField',
    'TShortintField', 'TByteField', 'TAutoIncField', 'TCurrencyField', 'TFloatField', 'TSingleField', 'TExtendedField',
    'TBCDField', 'TFMTBCDField', 'TLargeUIntField');
  DATE_FIELDS: array[0..4] of string = ('TDateField', 'TTimeField', 'TDateTimeField', 'TSQLTimeStampField', 'TSQLTimeStampOffsetField');
  BLOB_FIELDS: array[0..1] of string = ('TBlobField', 'TGraphicField');
  BOOLEAN_FIELD = 'TBooleanField';
  { words and pseudo columns that stand where a column may }
  NO_COLUMNS: array[0..13] of string = ('ROW_COUNT', 'GDSCODE', 'SQLCODE', 'SQLSTATE', 'INSERTING', 'UPDATING', 'DELETING',
    'CURRENT_CONNECTION', 'CURRENT_TRANSACTION', 'ROWID', 'OID', 'ROWNUM', 'SYSDATE', 'RESETTING');
  SYSTEM_PREFIX = 'RDB$';
  { receiver members that replace or hand out what a dataset reads }
  CHANGE_MEMBERS: array[0..16] of string = ('sql', 'commandtext', 'command', 'assign', 'selectsql', 'insertsql', 'updatesql', 'deletesql',
    'refreshsql', 'sqls', 'macros', 'macrobyname', 'loadfromfile', 'clonecursor', 'data', 'tablename', 'commandtype');

  { dataset and command classes that can speak to the Firebird database a repository describes: FireDAC, IBX, IBDAC,
    FIBPlus, UIB, UniDAC, Zeos, dbExpress. BDE and ADO classes read another database that may reuse the table names. }
  DATABASE_CLASSES = '^T(FD|IB|pFIB|FIB|UIB|Uni|Z(Read|Update|Query|Table|Connection)|SQL(Query|DataSet|Table|Connection))';

type
  { One statement of an update component of a form. }
  TFormSql = record
    Name: string;      // of the component
    Sql : string;
    Line: Integer;
    Col : Integer;
  end;

  { One SQL dataset or table component of a form. }
  TFormDataset = record
    Name     : string;
    ClassName: string;
    ObjKind  : string;
    Facts    : TSqlTextFacts;
    TableName: string;
    Line     : Integer;   // of the SQL property
    Col      : Integer;
    Updates  : TArray<TFormSql>;
  end;

  { One persistent field of a form. }
  TFormField = record
    Name     : string;
    ClassName: string;
    FieldName: string;
    Origin   : string;
    Data     : Boolean;   // False: calculated, lookup, internal, aggregate
    Dataset  : Integer;   // index into Datasets; -1 = its parent is none
    Line     : Integer;   // of the component
    Col      : Integer;
    NameLine : Integer;   // of the FieldName property
    NameCol  : Integer;
  end;

  TSchemaForm = record
    Root    : string;     // class of the form
    Datasets: TArray<TFormDataset>;
    Fields  : TArray<TFormField>;
    Updates : TArray<TFormSql>;
  end;

  TFormEntry = record
    Stamp: TDateTime;
    Form : TSchemaForm;
  end;


  { The columns of a set of rows IsFixed reads. }
  TFixedColumn = (fxSymbol, fxMember, fxRef);  // dl:ok enum-ordinal-persisted@4ce1 -- REVIEWED 2026-11-24 v154 SCHEMA: Ord() only indexes Query.Fields[] of a read; nothing is persisted

var
  GLock     : TObject;
  GForms    : TDictionary<string, TFormEntry>;
  GFacts    : ISchemaFacts;
  GFactsKey : string;        // repository file and stamps GFacts was read from
  GFactsNote: TSchemaLintResult;
  GWhereDb  : string;        // index the last repository path was located for
  GWhereTick: UInt64;

{ ---- the repository ---- }

function StampOf(const AFile: string): string;
begin
  Result:= if TFile.Exists(AFile) then Format('%d|%d', [DateTimeToUnix(TFile.GetLastWriteTimeUtc(AFile)), TFile.GetSize(AFile)]) else '-';
end;

{ Reads the facts of ARepo into the process cache when they are not there yet. Called under GLock. A read that failed leaves
  no key: the next call tries again although the file is the same (a lock, a file being replaced). }
procedure Refresh(const ARepo: string);
var
  Key : string;
  Repo: TFDConnection;
begin
  Key:= string.Join('|', [ARepo, StampOf(ARepo), StampOf(ARepo + '-wal')]);
  if Key = GFactsKey then Exit;
  GFacts    := nil;
  GFactsNote:= Default(TSchemaLintResult);
  GFactsKey := '';
  Repo:= OpenSchemaRepository(ARepo, GFactsNote.Note);
  GFactsNote.Broken:= (Repo = nil) and (ARepo <> '');
  if Repo = nil then Exit;
  try
    try
      GFacts:= LoadSchemaFacts(Repo);
      if GFacts = nil then GFactsNote.Note:= NoSchemaFactsNote(ARepo)
      else GFactsNote.Banner:= SchemaFactsBanner(Repo, ARepo);
      GFactsKey:= Key;
    except
      on E: EFDException do
      begin
        GFacts:= nil;
        GFactsNote.Broken:= True;
        GFactsNote.Note  := Format('schema rules: field repository %s cannot be read: %s', [ARepo, E.Message]);
      end;
    end;
  finally
    Repo.Free;
  end;
end;

function IsQuiet: Boolean;
var
  I: Integer;
begin
  Result:= False;
  for I:= 1 to ParamCount do
    if SameText(ParamStr(I), '--quiet') then Exit(True);
end;

function FactsOf(const ACtx: TV151FileCtx): ISchemaFacts;
var
  Db  : string;
  Note: TSchemaLintResult;
begin
  { the index and the --repo of the run (2.2 S2): an in-process host runs lint after lint }
  Db:= (if ACtx.Store is TSQLiteSymbolStore then (ACtx.Store as TSQLiteSymbolStore).DbPath else '') + '|' + RepoOfCommandLine;
  TMonitor.Enter(GLock);
  try
    if (GWhereTick = 0) or (not SameText(Db, GWhereDb)) or (GetTickCount64 - GWhereTick > LOCATE_TTL_MS) then
    begin
      Refresh(SchemaRepositoryOf(ACtx.Store));
      GWhereDb  := Db;
      GWhereTick:= GetTickCount64;
    end;
    Result:= GFacts;
    Note  := GFactsNote;
  finally
    TMonitor.Exit(GLock);
  end;
  if ACtx.Narrowed or (ACtx.NarrowRule <> '') then ReportSchemaRun(Note, IsQuiet);
end;

procedure ResetSchemaFacts;
begin
  TMonitor.Enter(GLock);
  try
    GFacts    := nil;
    GFactsKey := '';
    GWhereTick:= 0;
  finally
    TMonitor.Exit(GLock);
  end;
end;

function MayUseFields(const AFile: string): Boolean;
begin
  Result:= TRegEx.IsMatch(TEncoding.UTF8.GetString(TAstParseCache.Get(AFile).Src),
    '\b(SQL|CommandText|FieldByName|ExecSQL|Open|As(Integer|LargeInt|LongWord|Float|Single|Extended|Currency|BCD|DateTime|SQLTimeStamp|Boolean))\b',
    [roIgnoreCase]);
end;

{ ---- findings ---- }

function FindingAt(const ARule, AMessage, APath: string; ALine, ACol, AEndCol: Integer): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId   := ARule;
  Result.Severity := SEVERITY_WARNING;
  Result.Message  := AMessage;
  Result.FilePath := APath;
  Result.StartLine:= ALine;
  Result.StartCol := ACol;
  Result.EndLine  := ALine;
  Result.EndCol   := AEndCol;
end;

function Excepted(const AFacts: ISchemaFacts; const ARule, ADataset, ATable, AField: string): Boolean;
var
  Key: TFrFinding;
begin
  Key:= Default(TFrFinding);
  Key.RuleId    := ARule;
  Key.DatasetKey:= ADataset;
  Key.TableName := ATable;
  Key.FieldName := AField;
  Result:= AFacts.Excepted(Key);
end;

{ The table is known and neither has the column nor knows it as a calculated or lookup field. }
function IsUnknown(const AFacts: ISchemaFacts; const ATable, AColumn: string): Boolean;
var
  Fact: TSchemaColumn;
begin
  Result:= AFacts.KnowsTable(ATable) and (not AFacts.FindColumn(ATable, AColumn, Fact)) and (not AColumn.StartsWith(SYSTEM_PREFIX, True)) and
    (not MatchText(AColumn, NO_COLUMNS));
end;

function SpeaksDatabase(const AClass: string): Boolean;
begin
  Result:= TRegEx.IsMatch(AClass, DATABASE_CLASSES, [roIgnoreCase]);
end;

{ ---- kinds ---- }

{ What an accessor of a memo field does (Data.DB): AsInteger converts the text both ways, AsBCD reads the text; the rest raises. }
function MemoClash(const AName: string; AWrite: Boolean): string;
begin
  Result:= if (AName = INTEGER_ACCESSOR) and AWrite then '' else if MatchStr(AName, [INTEGER_ACCESSOR, BCD_ACCESSOR]) and (not AWrite) then CLASH_CONVERTS
    else CLASH_RAISES;
end;

{ Why the accessor does not fit a field of the kind; '' = it fits, or nothing certain is known. Reading a string field
  converts its text; writing one (SetAsInteger and the rest) calls SetAsString and is legal. }
function AccessorClash(AGroup: TSchemaGroup; const AAccessor: string; AWrite: Boolean): string;
var
  Name  : string;
  Number: Boolean;
  Date  : Boolean;
begin
  Name  := LowerCase(AAccessor);
  Number:= MatchStr(Name, NUMBER_ACCESSORS);
  Date  := MatchStr(Name, DATE_ACCESSORS);
  Result:= '';
  case AGroup of
    scgText:
      if (Number or Date) and (not AWrite) then Result:= CLASH_CONVERTS;
    scgMemo:
      if Number or Date or (Name = BOOL_ACCESSOR) then Result:= MemoClash(Name, AWrite);
    scgBinary:
      if Number or Date or (Name = BOOL_ACCESSOR) then Result:= CLASH_RAISES;
    scgDateTime:
      if MatchStr(Name, ORDINAL_ACCESSORS) or (Name = BOOL_ACCESSOR) then Result:= CLASH_RAISES;
    scgNumber:
      if Date then Result:= CLASH_RAISES;
    scgBoolean:
      if Number or Date then Result:= CLASH_RAISES;
  end;
end;

{ The kind of column a persistent field class opens on. }
function ClassGroup(const AClass: string): TSchemaGroup;
begin
  if MatchText(AClass, TEXT_FIELDS) then Result:= scgText
  else if MatchText(AClass, MEMO_FIELDS) then Result:= scgMemo
  else if MatchText(AClass, NUMBER_FIELDS) then Result:= scgNumber
  else if MatchText(AClass, DATE_FIELDS) then Result:= scgDateTime
  else if MatchText(AClass, BLOB_FIELDS) then Result:= scgBinary
  else if SameText(AClass, BOOLEAN_FIELD) then Result:= scgBoolean
  else Result:= scgUnknown;
end;

{ A clear clash only: text, number and date are three kinds; a memo opens on text; boolean is a matter of mapping rules. }
function ClassClash(const AFact: TSchemaColumn; const AClass: string): Boolean;
var
  Own, Col: TSchemaGroup;
begin
  Own:= ClassGroup(AClass);
  Col:= AFact.Group;
  if Own = scgMemo then Own:= scgText;
  if Col = scgMemo then Col:= scgText;
  Result:= (Own in [scgText, scgNumber, scgDateTime]) and (Col in [scgText, scgNumber, scgDateTime]) and (Own <> Col);
end;

{ What a persistent field of AClass does with the accessor; '' = fits, or the class is not the column's kind (its own
  finding) or not known well enough to judge a write. }
function FieldClash(const AFact: TSchemaColumn; const AClass, AAccessor: string; AWrite: Boolean): string;
var
  Own: TSchemaGroup;
begin
  Own:= ClassGroup(AClass);
  if Own = scgUnknown then Exit(if AWrite then '' else AccessorClash(AFact.Group, AAccessor, False));
  if (Own <> AFact.Group) and (not ((Own in [scgText, scgMemo]) and (AFact.Group in [scgText, scgMemo]))) then Exit('');
  Result:= AccessorClash(Own, AAccessor, AWrite);
end;

{ ---- SQL texts ---- }

function IsPlainName(const AName: string): Boolean;
begin
  Result:= HasNameForm(AName.Replace('$', '_'));
end;

{ Select items and INSERT columns that a known table does not have, as one finding. }
function UnknownInSql(const AFacts: ISchemaFacts; const ASql: TStatedSql): TArray<TLintFinding>;
var
  Item  : TDfmrSqlItem;
  Column: string;
  Table, Name, Reason: string;
  Bad   : TStringList;

  procedure Take(const ATable, AColumn: string);
  begin
    if IsUnknown(AFacts, ATable, AColumn) and (not Excepted(AFacts, RULE_UNKNOWN, '', ATable, AColumn)) then Bad.Add(ATable + '.' + AColumn);
  end;

begin
  Result:= nil;
  Bad   := TStringList.Create(dupIgnore, True, False);
  try
    if (ASql.Facts.Verb = svSelect) and (ASql.Facts.Source.Reason = '') then
      for Item in ASql.Facts.Source.Items do
        if Item.Plain and (not Item.Star) and SqlFieldColumn(ASql.Facts.Source, Item.OutName, '', Table, Name, Reason) and
           SameText(Name, Item.Column) then
          Take(Table, Name);
    if ASql.Facts.Verb = svInsert then
      for Column in ASql.Facts.TargetColumns do
        if IsPlainName(Column) then Take(ASql.Facts.TargetTable, Column);
    if Bad.Count > 0 then
      Result:= [FindingAt(RULE_UNKNOWN, Format('The SQL names %s: no such column (field repository)', [string.Join(', ', Bad.ToStringArray)]),
        ASql.Path, ASql.Line, ASql.Col, ASql.EndCol)];
  finally
    Bad.Free;
  end;
end;

{ An INSERT that names its columns and leaves out one the table requires and nothing fills. }
function MissingInSql(const AFacts: ISchemaFacts; const ASql: TStatedSql): TArray<TLintFinding>;
var
  Fact   : TSchemaColumn;
  Column : string;
  Missing: TArray<string>;
  More   : string;
begin
  Result:= nil;
  if (ASql.Facts.Verb <> svInsert) or (Length(ASql.Facts.TargetColumns) = 0) or (not AFacts.KnowsTable(ASql.Facts.TargetTable)) then Exit;
  for Column in ASql.Facts.TargetColumns do
    if not IsPlainName(Column) then Exit;  // a macro or something else that is no plain name
  Missing:= nil;
  for Fact in AFacts.ColumnsOf(ASql.Facts.TargetTable) do
    if Fact.NotNull and (not Fact.Filled) and (not Fact.Calculated) and (not MatchText(Fact.Column, ASql.Facts.TargetColumns)) and
       (not Excepted(AFacts, RULE_REQUIRED, '', Fact.Table, Fact.Column)) then
      Missing:= Missing + [Fact.Column];
  if Length(Missing) = 0 then Exit;
  More  := if Length(Missing) > MAX_LISTED then Format(' and %d more', [Length(Missing) - MAX_LISTED]) else '';
  Result:= [FindingAt(RULE_REQUIRED, Format('This INSERT leaves out %s%s: NOT NULL in %s, without a default, trigger or sequence (field repository)',
    [string.Join(', ', Copy(Missing, 0, MAX_LISTED)), More, ASql.Facts.TargetTable]), ASql.Path, ASql.Line, ASql.Col, ASql.EndCol)];
end;

{ The whole SQL text a site states; '' = none. A dataset built with SQL.Add has one text or none. }
function StatedAt(const AData: TSqlDataset; const ASite: TSqlSite): string;
begin
  Result:= '';
  if (ASite.Kind not in [sskSqlSet, sskSqlAdd]) or (not SpeaksDatabase(AData.DataClass)) then Exit;
  if AData.Has([sskSqlAdd]) then Result:= if AData.InDfm and (AData.Dfm.Sql <> '') then '' else AData.Facts.Sql
  else if ASite.Known then Result:= ASite.Text;
end;

{ The whole SQL texts the unit states: the one text of a dataset, else each text set by one literal or constant. }
function StatedInUnit(const ACtx: TV151FileCtx; const AScan: TSqlTextScan): TArray<TStatedSql>;
var
  Data : TSqlDataset;
  Site : TSqlSite;
  Found: TStatedSql;
begin
  Result:= nil;
  for Data in AScan.Datasets do
    for Site in Data.Sites do
      if StatedAt(Data, Site) <> '' then
      begin
        Found.Facts := ReadSqlText(StatedAt(Data, Site));
        Found.Path  := ACtx.Path;
        Found.Line  := Site.Line;
        Found.Col   := Site.Col;
        Found.EndCol:= Site.EndCol;
        Found.Dataset:= DatasetKeyOf(ACtx, Data);
        Result:= Result + [Found];
        if Data.Has([sskSqlAdd]) then Break;  // reported where the text starts
      end;
end;

{ ---- field sites ---- }

{ AsInteger of FieldByName('X').AsInteger; a null node when the call result is not used that way. }
function AccessorOf(const ASite: TTSNode): TTSNode;
var
  Call: TTSNode;
begin
  Call:= ASite.Parent;
  if (not Call.IsNull) and (Call.NodeType = 'exprDot') then Call:= Call.Parent;
  if Call.IsNull or (Call.NodeType <> 'exprCall') or Call.Parent.IsNull or (Call.Parent.NodeType <> 'exprDot') or
     (Call.Parent.ChildByField('lhs').EndByte <> Call.EndByte) then
    Exit(Default(TTSNode));
  Result:= Call.Parent.ChildByField('rhs');
end;

{ The accessor is assigned to: FieldByName('X').AsInteger := 5. }
function IsWritten(const AAccessor: TTSNode): Boolean;
var
  Path: TTSNode;
begin
  if AAccessor.IsNull then Exit(False);
  Path  := AAccessor.Parent;
  Result:= (Path.Parent.NodeType = 'assignment') and (Path.Parent.ChildByField('lhs') = Path);
end;

function SourceText(const ANode: TTSNode; const ASrc: TBytes): string;
begin
  Result:= '';
  if (not ANode.IsNull) and (Integer(ANode.EndByte) <= Length(ASrc)) then
    Result:= TEncoding.UTF8.GetString(ASrc, Integer(ANode.StartByte), Integer(ANode.EndByte - ANode.StartByte));
end;

function NewQuery(const AStore: ISymbolStore; const ASql: string): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  Result.Connection:= (AStore as TSQLiteSymbolStore).GetConnection;
  Result.SQL.Text  := ASql;
end;

{ The SELECT gives the field by name, not through a star: its own SQL finding says so. }
function IsListed(const AFacts: TSqlTextFacts; const AField: string): Boolean;
var
  Item: TDfmrSqlItem;
begin
  Result:= False;
  if AFacts.Verb = svSelect then
    for Item in AFacts.Source.Items do
      if (not Item.Star) and SameText(Item.OutName, AField) then Exit(True);
end;

{ A field made at run time or on a form: calculated, lookup, or created by the unit's code. }
function IsMadeField(const ACtx: TV151FileCtx; const AData: TSqlDataset; const AField: string; const ASrc: TBytes): Boolean;
var
  Query: TFDQuery;
begin
  Result:= TRegEx.IsMatch(TEncoding.UTF8.GetString(ASrc), '\bFieldName\s*:=\s*''' + TRegEx.Escape(AField) + '''', [roIgnoreCase]);
  if Result or (not AData.InDfm) or (ACtx.Store is not TSQLiteSymbolStore) then Exit;
  Query:= NewQuery(ACtx.Store, 'SELECT COUNT(*) FROM dfm_objects o ' +
    'JOIN dfm_properties n ON n.file_id = o.file_id AND n.object_ordinal = o.ordinal AND n.name = ''FieldName'' AND n.value_text = :n COLLATE NOCASE ' +
    'JOIN dfm_properties k ON k.file_id = o.file_id AND k.object_ordinal = o.ordinal AND k.name = ''FieldKind'' AND k.value_text <> ''fkData'' ' +
    'WHERE o.parent_name = :p COLLATE NOCASE');
  try
    BindText(Query.ParamByName('n'), AField);
    BindText(Query.ParamByName('p'), AData.Dfm.Name);
    Query.Open;
    Result:= Query.Fields[0].AsInteger > 0;
  finally
    Query.Free;
  end;
end;

{ DL_EXCEPTIONS dataset key: <form unit>.<component>, as the other schema rules write it; a local has its own name. }
function DatasetKeyOf(const ACtx: TV151FileCtx; const AData: TSqlDataset): string;
begin
  Result:= if AData.Scope = ssMember then ChangeFileExt(ExtractFileName(ACtx.Path), '') + '.' + AData.Name else AData.Name;
end;

type
  { One FieldByName / FindField site and the column behind it. }
  TFieldSite = record
    Data  : TSqlDataset;
    Site  : TSqlSite;
    Table : string;
    Column: string;
    Source: TBytes;
  end;

  { One accessor read or write at a field site and where the receiver's type came from. }
  TAccessRead = record
    Access : string;
    Written: Boolean;
    Source : string;
    Routine: string;   // text of the routine around the site (nullable-read-as-value)
    VarName: string;   // the variable that holds the field; '' = none
  end;

const
  SOURCE_REPOSITORY = 'field repository';
  SOURCE_TYPED = 'field repository, receiver type from DelphiLSP';

{ The type finding of one accessor at a field site; ASource says where the receiver's type came from. }
function TypeFinding(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts; const ASite: TFieldSite;
  const AFact: TSchemaColumn; const ARead: TAccessRead): TArray<TLintFinding>;
var
  Clash: string;
begin
  Result:= nil;
  Clash:= if AFact.Calculated then '' else AccessorClash(AFact.Group, ARead.Access, ARead.Written);
  if (Clash = '') or Excepted(AFacts, RULE_TYPE, DatasetKeyOf(ACtx, ASite.Data), ASite.Table, ASite.Column) or
     (AScan.OutsideReason(ASite.Data, False) <> '') then
    Exit;
  Result:= [FindingAt(RULE_TYPE, Format('%s.%s is %s: %s %s (%s)', [ASite.Table, ASite.Column, AFact.TypeText, ARead.Access, Clash, ARead.Source]),
    ACtx.Path, ASite.Site.Line, ASite.Site.Col, ASite.Site.EndCol)];
end;

function CheckSiteType(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts; const ASite: TFieldSite;
  const AFact: TSchemaColumn): TArray<TLintFinding>;
var
  Node: TTSNode;
  Read: TAccessRead;
begin
  Node:= AccessorOf(ASite.Site.Node);
  Read:= Default(TAccessRead);
  Read.Access:= SourceText(Node, ASite.Source);
  Read.Written:= IsWritten(Node);
  Read.Source:= SOURCE_REPOSITORY;
  Result:= TypeFinding(ACtx, AScan, AFacts, ASite, AFact, Read);
end;

{ ---- schema-precision-loss ---- }

const
  { RDB$FIELD_TYPE codes the rule tells apart }
  FB_SHORT = 7;
  FB_LONG = 8;
  FB_INT64 = 16;
  FB_DEC16 = 24;
  FB_DEC34 = 25;
  FB_INT128 = 26;
  { significant digits of the storage of an exact column }
  SHORT_DIGITS = 5;
  LONG_DIGITS = 10;
  INT64_DIGITS = 19;
  INT128_DIGITS = 39;
  DEC16_DIGITS = 16;
  DEC34_DIGITS = 34;
  { what the Delphi types keep }
  DOUBLE_DIGITS = 15;
  EXTENDED_DIGITS = 19;      // Win32 Extended; on Win64 it is a Double (15)
  SINGLE_DIGITS = 7;
  CURRENCY_DECIMALS = 4;
  CURRENCY_DIGITS = 19;
  ORDINAL_READS: array[0..2] of string = ('asinteger', 'aslongword', 'aslargeint');
  INT32_READS: array[0..1] of string = ('asinteger', 'aslongword');
  FLOAT_READS: array[0..1] of string = ('asfloat', 'asextended');
  LARGEINT_ACCESSOR = 'aslargeint';
  EXTENDED_ACCESSOR = 'asextended';
  SINGLE_ACCESSOR = 'assingle';
  CURRENCY_ACCESSOR = 'ascurrency';
  LOSS_FRACTION = 'rounds the fraction away (12.75 reads 13)';
  LOSS_LOW32 = 'keeps the low 32 bits: a value past 2147483647 reads wrong, no exception';
  LOSS_INT64 = 'reads a value past 9223372036854775807 wrong, no exception';
  LOSS_DIGITS = 'keeps %d significant digits of %d';
  LOSS_DECIMALS = 'keeps %d decimals of %d';
  LOSS_CURRENCY = 'keeps %d decimals and %d significant digits of %d';

{ The significant digits the column holds; 0 = not known (a NUMERIC whose precision the repository does not state). }
function DigitsOf(const AFact: TSchemaColumn): Integer;
begin
  if AFact.Scale < 0 then
    Result:= if AFact.Precision > 0 then AFact.Precision else if AFact.FbType = FB_INT128 then INT64_DIGITS else 0
  else
    case AFact.FbType of
      FB_SHORT: Result:= SHORT_DIGITS;
      FB_LONG: Result:= LONG_DIGITS;
      FB_INT64: Result:= INT64_DIGITS;
      FB_INT128: Result:= INT128_DIGITS;
      FB_DEC16: Result:= DEC16_DIGITS;
      FB_DEC34: Result:= DEC34_DIGITS;
    else
      Result:= 0;
    end;
end;

{ The column type as DDL spells it: NUMERIC(18,4), DECFLOAT(34); else the repository's text. }
function ExactTypeOf(const AFact: TSchemaColumn): string;
begin
  if (AFact.Scale < 0) and (AFact.Precision > 0) then Result:= Format('NUMERIC(%d,%d)', [AFact.Precision, -AFact.Scale])
  else if AFact.FbType = FB_DEC16 then Result:= Format('DECFLOAT(%d)', [DEC16_DIGITS])
  else if AFact.FbType = FB_DEC34 then Result:= Format('DECFLOAT(%d)', [DEC34_DIGITS])
  else Result:= AFact.TypeText;
end;

{ What reading the column through the accessor loses; '' = nothing certain. Behaviour pinned by DLTester v220lsps2
  FireDacBehaviour: TLargeintField.AsInteger keeps the low 32 bits, TBCDField / TFMTBCDField.AsInteger and AsLargeInt
  round the fraction, a TFMTBCDField past the range reads 0 / Low(Int64). Whole-number columns read as floating point
  are judged by their storage only where every value can be past the float's exact range: AsSingle (2^24) on INTEGER and
  wider, AsFloat / AsExtended (2^53) on INT128 -- not on BIGINT, whose keys stay far below 2^53. }
function PrecisionLoss(const AFact: TSchemaColumn; const AAccessor: string): string;
var
  Name    : string;
  Digits  : Integer;
  Fraction: Boolean;
  Decimal : Boolean;
begin
  Result  := '';
  Name    := LowerCase(AAccessor);
  Digits  := DigitsOf(AFact);
  Decimal := AFact.FbType in [FB_DEC16, FB_DEC34];
  Fraction:= (AFact.Scale < 0) or Decimal;
  if (AFact.Group <> scgNumber) or AFact.Calculated or ((Digits = 0) and (not Fraction)) then Exit;
  if MatchStr(Name, ORDINAL_READS) then
  begin
    if Fraction then Result:= LOSS_FRACTION
    else if MatchStr(Name, INT32_READS) and (AFact.FbType in [FB_INT64, FB_INT128]) then Result:= LOSS_LOW32
    else if (Name = LARGEINT_ACCESSOR) and (AFact.FbType = FB_INT128) then Result:= LOSS_INT64;
  end
  else if MatchStr(Name, FLOAT_READS) then
  begin
    var Keeps: Integer:= if Name = EXTENDED_ACCESSOR then EXTENDED_DIGITS else DOUBLE_DIGITS;
    { DECFLOAT(16) is decimal64, the counterpart of a Double: its 16th digit is not reported (design R1) }
    if (Fraction or (AFact.FbType = FB_INT128)) and (AFact.FbType <> FB_DEC16) and (Digits > Keeps) then
      Result:= Format(LOSS_DIGITS, [Keeps, Digits]);
  end
  else if Name = SINGLE_ACCESSOR then
  begin
    if Digits > SINGLE_DIGITS then Result:= Format(LOSS_DIGITS, [SINGLE_DIGITS, Digits]);
  end
  else if Name = CURRENCY_ACCESSOR then
  begin
    if Decimal then Result:= Format(LOSS_CURRENCY, [CURRENCY_DECIMALS, CURRENCY_DIGITS, Digits])
    else if -AFact.Scale > CURRENCY_DECIMALS then Result:= Format(LOSS_DECIMALS, [CURRENCY_DECIMALS, -AFact.Scale]);
  end;
end;

function PrecisionFinding(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts; const ASite: TFieldSite;
  const AFact: TSchemaColumn; const ARead: TAccessRead): TArray<TLintFinding>;
var
  Loss: string;
begin
  Result:= nil;
  if (ARead.Access = '') or ARead.Written then Exit;
  Loss:= PrecisionLoss(AFact, ARead.Access);
  if (Loss = '') or Excepted(AFacts, RULE_PRECISION, DatasetKeyOf(ACtx, ASite.Data), ASite.Table, ASite.Column) or
     (AScan.OutsideReason(ASite.Data, False) <> '') then
    Exit;
  Result:= [FindingAt(RULE_PRECISION, Format('%s.%s is %s: %s %s (%s)', [ASite.Table, ASite.Column,
    ExactTypeOf(AFact), ARead.Access, Loss, ARead.Source]), ACtx.Path, ASite.Site.Line, ASite.Site.Col, ASite.Site.EndCol)];
end;

function CheckSitePrecision(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts;
  const ASite: TFieldSite; const AFact: TSchemaColumn): TArray<TLintFinding>;
var
  Node: TTSNode;
  Read: TAccessRead;
begin
  Node:= AccessorOf(ASite.Site.Node);
  Read:= Default(TAccessRead);
  Read.Access:= SourceText(Node, ASite.Source);
  Read.Written:= IsWritten(Node);
  Read.Source:= SOURCE_REPOSITORY;
  Result:= PrecisionFinding(ACtx, AScan, AFacts, ASite, AFact, Read);
end;

{ ---- nullable-read-as-value ---- }

const
  NULL_AS_ZERO: array[0..7] of string = ('asinteger', 'aslongword', 'aslargeint', 'asfloat', 'assingle', 'asextended', 'ascurrency', 'asbcd');
  NULL_AS_DATE = 'asdatetime';
  NULL_ZERO_TEXT = '0';
  NULL_DATE_TEXT = 'the date 1899-12-30';
  NULL_FALSE_TEXT = 'False';
  KIND_ROUTINE_NODE = 'defProc';

{ What a NULL reads as through the accessor; '' = the accessor does not turn NULL into a value. }
function NullReadsAs(const AAccess: string): string;
var
  Name: string;
begin
  Name:= LowerCase(AAccess);
  if MatchStr(Name, NULL_AS_ZERO) then Result:= NULL_ZERO_TEXT
  else if Name = NULL_AS_DATE then Result:= NULL_DATE_TEXT
  else if Name = BOOL_ACCESSOR then Result:= NULL_FALSE_TEXT
  else Result:= '';
end;

{ The text of the routine around a node; '' = none. }
function RoutineTextOf(const ANode: TTSNode; const ASrc: TBytes): string;
var
  Up: TTSNode;
begin
  Up:= ANode;
  while (not Up.IsNull) and (Up.NodeType <> KIND_ROUTINE_NODE) do Up:= Up.Parent;
  Result:= SourceText(Up, ASrc);
end;

{ The routine asks IsNull of this field: FieldByName('X').IsNull, or V.IsNull for the variable that holds it. }
function AsksIsNull(const ARoutine, AColumn, AVar: string): Boolean;
begin
  Result:= TRegEx.IsMatch(ARoutine, '''' + TRegEx.Escape(AColumn) + '''\s*\)\s*\.IsNull\b', [roIgnoreCase]) or
    ((AVar <> '') and TRegEx.IsMatch(ARoutine, '\b' + TRegEx.Escape(AVar) + '\s*\.IsNull\b', [roIgnoreCase]));
end;

function NullFinding(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts; const ASite: TFieldSite;
  const AFact: TSchemaColumn; const ARead: TAccessRead): TArray<TLintFinding>;
var
  Reads: string;
begin
  Result:= nil;
  if ARead.Written or AFact.NotNull or AFact.Calculated or (AFact.Group not in [scgNumber, scgDateTime, scgBoolean]) then Exit;
  Reads:= NullReadsAs(ARead.Access);
  if (Reads = '') or (AccessorClash(AFact.Group, ARead.Access, False) <> '') or AsksIsNull(ARead.Routine, ASite.Column, ARead.VarName) or
     Excepted(AFacts, RULE_NULLABLE, DatasetKeyOf(ACtx, ASite.Data), ASite.Table, ASite.Column) or
     (AScan.OutsideReason(ASite.Data, False) <> '') then
    Exit;
  Result:= [FindingAt(RULE_NULLABLE, Format('%s.%s is nullable (%s): %s reads NULL as %s, and this routine never asks IsNull (%s)',
    [ASite.Table, ASite.Column, AFact.TypeText, ARead.Access, Reads, ARead.Source]), ACtx.Path, ASite.Site.Line, ASite.Site.Col, ASite.Site.EndCol)];
end;

function CheckSiteNull(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts; const ASite: TFieldSite;
  const AFact: TSchemaColumn): TArray<TLintFinding>;
var
  Node: TTSNode;
  Read: TAccessRead;
begin
  Node:= AccessorOf(ASite.Site.Node);
  Read:= Default(TAccessRead);
  Read.Access:= SourceText(Node, ASite.Source);
  Read.Written:= IsWritten(Node);
  Read.Source:= SOURCE_REPOSITORY;
  Read.Routine:= RoutineTextOf(ASite.Site.Node, ASite.Source);
  Result:= NullFinding(ACtx, AScan, AFacts, ASite, AFact, Read);
end;

function CheckSiteName(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts; const ASite: TFieldSite): TArray<TLintFinding>;
begin
  Result:= nil;
  { FindField answers nil for a field that is not there: the code asks on purpose }
  if (ASite.Site.Member <> MEMBER_FIELD_BY_NAME) or (not IsUnknown(AFacts, ASite.Table, ASite.Column)) or
     IsListed(ASite.Data.Facts, ASite.Site.Text) then
    Exit;
  if Excepted(AFacts, RULE_UNKNOWN, DatasetKeyOf(ACtx, ASite.Data), ASite.Table, ASite.Column) or
     IsMadeField(ACtx, ASite.Data, ASite.Site.Text, ASite.Source) or (AScan.OutsideReason(ASite.Data, False) <> '') then
    Exit;
  Result:= [FindingAt(RULE_UNKNOWN, Format('%s reads table %s, which has no column %s (field repository) -- FieldByName raises at run time',
    [ASite.Data.Name, ASite.Table, ASite.Column]), ACtx.Path, ASite.Site.Line, ASite.Site.Col, ASite.Site.EndCol)];
end;

{ The field sites the plain scan resolved to a table and a column, by the start byte of their member name. }
function KnownSites(const AScan: TSqlTextScan; const AFacts: ISchemaFacts; const ASource: TBytes): TDictionary<Cardinal, TFieldSite>;
var
  Item  : TFieldSite;
  Reason: string;
  Data  : TSqlDataset;
  Site  : TSqlSite;
begin
  Result:= TDictionary<Cardinal, TFieldSite>.Create;
  Item.Source:= ASource;
  for Data in AScan.Datasets do
    for Site in Data.Sites do
    begin
      Item.Data:= Data;
      Item.Site:= Site;
      if (Site.Kind = sskField) and Site.Known and SpeaksDatabase(Data.DataClass) and
         AScan.ColumnOf(Item.Data, Item.Site.Text, Item.Table, Item.Column, Reason) and AFacts.KnowsTable(Item.Table) then
        Result.AddOrSetValue(Site.Node.StartByte, Item);
    end;
end;

{ The dataset a `with` body call binds to: the LAST target (Delphi looks the innermost target up first), when the scan knows
  it as a database dataset. }
function WithDataset(const AScan: TSqlTextScan; const ASite: TTypedSite): TSqlDataset;
var
  Data: TSqlDataset;
begin
  Result:= nil;
  if Length(ASite.WithTargets) = 0 then Exit;
  for Data in AScan.Datasets do
    if SameText(Data.Name, ASite.WithTargets[High(ASite.WithTargets)]) and SpeaksDatabase(Data.DataClass) then Exit(Data);
end;

const
  TFIELD_CLASS_PATTERN = '^T[A-Za-z0-9_]*Field$';
  DATASET_BASE = 'TDataSet';

{ The DelphiLSP answer says what the shape of the site suggests: a with-body FieldByName declared by a dataset class, a
  variable typed as a TField class. }
function FactConfirms(const ASite: TTypedSite; const AFact: TTypeFact): Boolean;
begin
  if AFact.Outcome <> tfoAnswered then Exit(False);
  Result:= if ASite.Kind = tskWithCall then SameText(AFact.OwnerQName, DATASET_BASE) or SpeaksDatabase(AFact.OwnerQName)
    else TRegEx.IsMatch(AFact.LspTypeText, TFIELD_CLASS_PATTERN);
end;

{ The rules at the sites that need a DelphiLSP fact: a FieldByName in a `with` body and a variable that holds a field. A site
  with no valid fact is silent and counted (DRagLint.V220.TypedFacts). }
function CheckTypedSites(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts; const ASource: TBytes;
  ATypes, APrecise, ANulls: Boolean): TArray<TLintFinding>;
var
  Known: TDictionary<Cardinal, TFieldSite>;
  Typed: TTypedFacts;
  Sites: TArray<TTypedSite>;
  Site : TTypedSite;
  Item : TFieldSite;
  Data : TSqlDataset;
  Fact : TTypeFact;
  Col  : TSchemaColumn;
  Look : TTypedLookup;
  Read : TAccessRead;
  Reason: string;
begin
  Result:= nil;
  NoteTypedRulesRan;
  Sites:= CollectTypedSites(ACtx.Path);
  if Length(Sites) = 0 then Exit;
  Typed:= if ACtx.Store is TSQLiteSymbolStore then TypedFactsFor((ACtx.Store as TSQLiteSymbolStore).DbPath) else nil;
  Known:= KnownSites(AScan, AFacts, ASource);
  try
    for Site in Sites do
    begin
      if Site.Kind = tskWithCall then
      begin
        Data:= WithDataset(AScan, Site);
        Item:= Default(TFieldSite);
        if (Data = nil) or Known.ContainsKey(Site.Origin.StartByte) then Continue;
        Item.Data:= Data;
        if (not AScan.ColumnOfInWith(Data, Site.FieldName, Item.Table, Item.Column, Reason)) or (not AFacts.KnowsTable(Item.Table)) then Continue;
      end
      else if not Known.TryGetValue(Site.Origin.StartByte, Item) then Continue;
      if (Site.Accessor = '') or (not AFacts.FindColumn(Item.Table, Item.Column, Col)) then Continue;
      Look:= if Typed = nil then tlNone else Typed.Lookup(ACtx.Path, Site.Line, Site.Col, Fact);
      CountTyped(Look);
      if (Look <> tlFound) or (not FactConfirms(Site, Fact)) then Continue;
      Item.Source:= ASource;
      Item.Site.Line:= Site.Line;
      Item.Site.Col:= Site.Col;
      Item.Site.EndCol:= Site.EndCol;
      Read:= Default(TAccessRead);
      Read.Access:= Site.Accessor;
      Read.Written:= Site.Written;
      Read.Source:= SOURCE_TYPED;
      Read.Routine:= RoutineTextOf(Site.Node, ASource);
      Read.VarName:= if Site.Kind = tskVarRead then Site.Name else '';
      if ATypes then Result:= Result + TypeFinding(ACtx, AScan, AFacts, Item, Col, Read);
      if APrecise then Result:= Result + PrecisionFinding(ACtx, AScan, AFacts, Item, Col, Read);
      if ANulls then Result:= Result + NullFinding(ACtx, AScan, AFacts, Item, Col, Read);
    end;
  finally
    Known.Free;
  end;
end;

{ The table and column behind a field site: the table the dataset states (SQL text or TableName), else (2.2 LSPSORIG) the
  one table the field repository records as the origin of a memory table the class owns -- the DL_DATASET_ORIGINS rows
  of `@Class.Field` that repo read-origins traced; never a table picked by field name. }
function SiteColumn(const AFacts: ISchemaFacts; var AItem: TFieldSite): Boolean;
var
  Reason: string;
begin
  if SpeaksDatabase(AItem.Data.DataClass) and TSqlTextScan.ColumnOf(AItem.Data, AItem.Site.Text, AItem.Table, AItem.Column, Reason) then
    Exit(True);
  AItem.Table:= if (AItem.Data.Scope = ssMember) and (AItem.Data.OwnerClass <> '') then
    AFacts.OriginTable(AItem.Data.OwnerClass, AItem.Data.Name) else '';
  AItem.Column:= UpperCase(AItem.Site.Text);
  Result:= AItem.Table <> '';
end;

function CheckSites(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts): TArray<TLintFinding>;
var
  Item  : TFieldSite;
  Fact  : TSchemaColumn;
  Data  : TSqlDataset;
  Site  : TSqlSite;
  Names, Types, Precise, Nulls: Boolean;
begin
  Result:= nil;
  Names  := ACtx.Wants(RULE_UNKNOWN);
  Types  := ACtx.Wants(RULE_TYPE);
  Precise:= ACtx.Wants(RULE_PRECISION);
  Nulls  := ACtx.Wants(RULE_NULLABLE);
  if not (Names or Types or Precise or Nulls) then Exit;
  Item.Source:= TAstParseCache.Get(ACtx.Path).Src;
  for Data in AScan.Datasets do
    for Site in Data.Sites do
    begin
      Item.Data:= Data;
      Item.Site:= Site;
      if (Site.Kind <> sskField) or (not Site.Known) or (not SiteColumn(AFacts, Item)) or (not AFacts.KnowsTable(Item.Table)) then
        Continue;
      if AFacts.FindColumn(Item.Table, Item.Column, Fact) then
      begin
        if Types then Result:= Result + CheckSiteType(ACtx, AScan, AFacts, Item, Fact);
        if Precise then Result:= Result + CheckSitePrecision(ACtx, AScan, AFacts, Item, Fact);
        if Nulls then Result:= Result + CheckSiteNull(ACtx, AScan, AFacts, Item, Fact);
      end
      else if Names then Result:= Result + CheckSiteName(ACtx, AScan, AFacts, Item);
    end;
  if Types or Precise or Nulls then Result:= Result + CheckTypedSites(ACtx, AScan, AFacts, Item.Source, Types, Precise, Nulls);
end;

function CheckUnit(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts): TArray<TLintFinding>;
var
  Stated: TStatedSql;
  Names, Required: Boolean;
begin
  Result  := nil;
  Names   := ACtx.Wants(RULE_UNKNOWN);
  Required:= ACtx.Wants(RULE_REQUIRED);
  if Names or Required then
    for Stated in StatedInUnit(ACtx, AScan) do
    begin
      if Names then Result:= Result + UnknownInSql(AFacts, Stated);
      if Required then Result:= Result + MissingInSql(AFacts, Stated);
    end;
  Result:= Result + CheckSites(ACtx, AScan, AFacts);
end;

{ ---- forms ---- }

{ The lines of a list of strings. The index splits a line at every #39 ('a'#39'b' = three rows); rows that touch are one line. }
function ListText(const ARows: TArray<TDfmPropertyRow>; ARow: Integer): string;
var
  I, Last: Integer;
  Parts: TArray<string>;
begin
  if ARows[ARow].ValueKind <> KIND_LIST then Exit(ARows[ARow].ValueText);
  Parts:= nil;
  Last:= -1;
  for I:= ARow + 1 to High(ARows) do
  begin
    if ARows[I].Depth = 0 then Break;
    if ARows[I].Parent <> ARow then Continue;
    if (Last >= 0) and (ARows[I].StartLine = ARows[Last].EndLine) and (ARows[I].StartCol = ARows[Last].EndCol) then
      Parts[High(Parts)]:= Parts[High(Parts)] + ARows[I].ValueText
    else Parts:= Parts + [ARows[I].ValueText];
    Last:= I;
  end;
  Result:= string.Join(sLineBreak, Parts).TrimRight;
end;

{ One property row of a block. }
procedure TakeRow(const ARows: TArray<TDfmPropertyRow>; ARow: Integer; var ADataset: TFormDataset; var AField: TFormField);
var
  Row: TDfmPropertyRow;
begin
  Row:= ARows[ARow];
  if Row.Depth > 0 then Exit;
  if MatchText(Row.Name, LIST_PROPS) and (ADataset.Facts.Sql = '') then
  begin
    ADataset.Facts:= ReadSqlText(ListText(ARows, ARow));
    ADataset.Line := Row.StartLine;
    ADataset.Col  := Row.StartCol;
  end
  else if MatchText(Row.Name, UPDATE_PROPS) then
  begin
    var Statement: TFormSql:= Default(TFormSql);
    Statement.Name:= ADataset.Name;
    Statement.Sql := ListText(ARows, ARow);
    Statement.Line:= Row.StartLine;
    Statement.Col := Row.StartCol;
    ADataset.Updates:= ADataset.Updates + [Statement];
  end
  else if SameText(Row.Name, PROP_TABLE_NAME) then ADataset.TableName:= Row.ValueText
  else if SameText(Row.Name, 'Origin') then AField.Origin:= Row.ValueText
  else if SameText(Row.Name, 'FieldKind') then AField.Data:= SameText(Row.ValueText, 'fkData')
  else if SameText(Row.Name, PROP_FIELD_NAME) then
  begin
    AField.FieldName:= Row.ValueText;
    AField.NameLine := Row.StartLine;
    AField.NameCol  := Row.StartCol;
  end;
end;

function NewDataset(const AObject: TDfmObjectRow): TFormDataset;
begin
  Result:= Default(TFormDataset);
  Result.Name     := AObject.Name;
  Result.ClassName:= AObject.ClassName;
  Result.ObjKind  := AObject.ObjKind;
end;

function NewField(const AObject: TDfmObjectRow): TFormField;
begin
  Result:= Default(TFormField);
  Result.Name     := AObject.Name;
  Result.ClassName:= AObject.ClassName;
  Result.Data     := True;
  Result.Dataset  := -1;
  Result.Line     := AObject.StartLine;
  Result.Col      := AObject.StartCol;
end;

{ Datasets and persistent fields out of the blocks and property rows of a form. }
procedure TakeObjects(const AObjects: TArray<TDfmObjectRow>; const ARows: TArray<TDfmPropertyRow>; var AForm: TSchemaForm);
var
  Dataset: TFormDataset;
  Field  : TFormField;
  Owners : TDictionary<Integer, Integer>;  // depth -> dataset of the open block; -1 = it is none
  I, Row : Integer;
begin
  Row   := 0;
  Owners:= TDictionary<Integer, Integer>.Create;
  try
    for I:= 0 to High(AObjects) do
    begin
      Dataset:= NewDataset(AObjects[I]);
      Field  := NewField(AObjects[I]);
      while (Row <= High(ARows)) and (ARows[Row].ObjectOrdinal <= I) do
      begin
        if ARows[Row].ObjectOrdinal = I then TakeRow(ARows, Row, Dataset, Field);
        Inc(Row);
      end;
      if SpeaksDatabase(Dataset.ClassName) then AForm.Updates:= AForm.Updates + Dataset.Updates;
      Owners.AddOrSetValue(AObjects[I].Depth, -1);
      if (I > 0) and ((Dataset.Facts.Sql <> '') or (Dataset.TableName <> '')) then
      begin
        Owners[AObjects[I].Depth]:= Length(AForm.Datasets);
        AForm.Datasets:= AForm.Datasets + [Dataset];
      end
      else if (Field.FieldName <> '') and EndsText('Field', Field.ClassName) and Owners.TryGetValue(AObjects[I].Depth - 1, Field.Dataset) and
              (Field.Dataset >= 0) then
        AForm.Fields:= AForm.Fields + [Field];
    end;
  finally
    Owners.Free;
  end;
end;

{ One .dfm; a damaged binary one gives nothing. }
function ReadForm(const ADfm: string): TSchemaForm;
var
  Bytes : TBytes;
  Parser: TDFMParser;
  Parsed: TParseResult;
begin
  Result:= Default(TSchemaForm);
  Bytes := ReadFormBytes(ADfm);
  if (Length(Bytes) = 0) or (Bytes[0] = BINARY_DFM_BYTE) or (Bytes[0] = Ord('T')) then Exit;
  Bytes := EnsureUtf8Bytes(Bytes, ADfm);
  Parser:= TDFMParser.Create;
  try
    Parsed:= Parser.Parse(Bytes, ADfm);
  finally
    Parser.Free;
  end;
  if Length(Parsed.DfmObjects) = 0 then Exit;
  Result.Root:= Parsed.DfmObjects[0].ClassName;
  TakeObjects(Parsed.DfmObjects, ExtractDfmPropertyRows(ADfm, TEncoding.UTF8.GetString(Bytes), Parsed.DfmObjects), Result);
end;

{ The form beside a unit, read once per process and again when the file changes. }
function FormOf(const ADfm: string): TSchemaForm;
var
  Key  : string;
  Entry: TFormEntry;
  Stamp: TDateTime;
  Known: Boolean;
begin
  Result:= Default(TSchemaForm);
  if not TFile.Exists(ADfm) then Exit;
  Key  := LowerCase(TPath.GetFullPath(ADfm));
  Stamp:= TFile.GetLastWriteTime(ADfm);
  TMonitor.Enter(GLock);
  try
    Known:= GForms.TryGetValue(Key, Entry) and SameValue(Entry.Stamp, Stamp);
    if not Known then
    begin
      Entry.Stamp:= Stamp;
      Entry.Form := ReadForm(ADfm);
      GForms.AddOrSetValue(Key, Entry);
    end;
    Result:= Entry.Form;
  finally
    TMonitor.Exit(GLock);
  end;
end;

{ The table column behind a persistent field. }
function ColumnOfField(const AForm: TSchemaForm; const AField: TFormField; out ATable, AColumn: string): Boolean;
var
  Data  : TFormDataset;
  Reason: string;
begin
  ATable := '';
  AColumn:= '';
  Data:= AForm.Datasets[AField.Dataset];
  if (not AField.Data) or (not SameText(Data.ObjKind, OBJECT_KIND)) or (not SpeaksDatabase(Data.ClassName)) then Exit(False);
  if Data.Facts.Sql <> '' then
    Exit((Data.Facts.Verb = svSelect) and (Data.Facts.Source.Reason = '') and
      SqlFieldColumn(Data.Facts.Source, AField.FieldName, AField.Origin, ATable, AColumn, Reason));
  Result := Data.TableName <> '';
  ATable := CleanTableName(Data.TableName);
  AColumn:= UpperCase(AField.FieldName);
end;

{ True when no code of the index sets the SQL or table of the form's dataset, hands it on or aliases it. }
function NoCodeChanges(const AStore: ISymbolStore; const APas, ARoot, ADataset: string): Boolean;
var
  Query: TFDQuery;
begin
  Query:= NewQuery(AStore, 'SELECT s.id, m.name_text, r.id FROM symbols s JOIN files f ON f.id = s.file_id JOIN symbols c ON c.id = s.parent_id ' +
    'LEFT JOIN refs r ON r.symbol_id = s.id AND r.kind <> ''write-through'' LEFT JOIN ref_receivers rr ON rr.receiver_ref_id = r.id ' +
    'LEFT JOIN refs m ON m.id = rr.ref_id WHERE s.kind = ''field'' AND s.name = :n COLLATE NOCASE AND c.name = :c COLLATE NOCASE ' +
    'AND f.path = :p COLLATE NOCASE');
  try
    BindText(Query.ParamByName('n'), ADataset);
    BindText(Query.ParamByName('c'), ARoot);
    BindText(Query.ParamByName('p'), APas);
    Query.Open;
    Result:= not Query.Eof;
    while Result and (not Query.Eof) do
    begin
      if not Query.Fields[Ord(fxRef)].IsNull then
        Result:= (Query.Fields[Ord(fxMember)].AsString <> '') and (not MatchText(Query.Fields[Ord(fxMember)].AsString, CHANGE_MEMBERS));
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ True when the index shows that only this .dfm decides what the dataset reads. }
function IsFixed(const AStore: ISymbolStore; const APas, ARoot, ADataset: string): Boolean;
var
  Query: TFDQuery;
begin
  if AStore is not TSQLiteSymbolStore then Exit(False);
  Query:= NewQuery(AStore, 'SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name IN (''ref_receivers'', ''dfm_properties'')');
  try
    Query.Open;
    Result:= Query.Fields[0].AsInteger = FACT_TABLES;
    Query.Close;
    if not Result then Exit;
    { a descendant form with its own SQL }
    Query.SQL.Text:= 'SELECT COUNT(*) FROM dfm_objects o JOIN dfm_properties p ON p.file_id = o.file_id AND p.object_ordinal = o.ordinal ' +
      'WHERE o.name = :n COLLATE NOCASE AND o.obj_kind = ''inherited'' AND p.name IN (''SQL.Strings'', ''CommandText.Strings'', ''CommandText'', ''TableName'')';
    BindText(Query.ParamByName('n'), ADataset);
    Query.Open;
    Result:= Query.Fields[0].AsInteger = 0;
    Query.Close;
  finally
    Query.Free;
  end;
  Result:= Result and NoCodeChanges(AStore, APas, ARoot, ADataset);
end;

function FormKeyOf(const APas, ADataset: string): string;
begin
  Result:= ChangeFileExt(ExtractFileName(APas), '') + '.' + ADataset;
end;

{ One persistent field of the form. }
function CheckFormField(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts; const AForm: TSchemaForm; const AField: TFormField): TArray<TLintFinding>;
var
  Data  : TFormDataset;
  Table, Column, Rule: string;
  Fact  : TSchemaColumn;
begin
  Result:= nil;
  if (not ColumnOfField(AForm, AField, Table, Column)) or (not AFacts.KnowsTable(Table)) then Exit;
  Data:= AForm.Datasets[AField.Dataset];
  Rule:= '';
  if AFacts.FindColumn(Table, Column, Fact) then
  begin
    if (not Fact.Calculated) and ClassClash(Fact, AField.ClassName) then Rule:= RULE_TYPE;
  end
  else if IsUnknown(AFacts, Table, Column) and (not IsListed(Data.Facts, AField.FieldName)) then Rule:= RULE_UNKNOWN;
  if (Rule = '') or (not ACtx.Wants(Rule)) or Excepted(AFacts, Rule, FormKeyOf(ACtx.Path, Data.Name), Table, Column) or
     (not IsFixed(ACtx.Store, ACtx.Path, AForm.Root, Data.Name)) then
    Exit;
  Result:= [if Rule = RULE_TYPE then FindingAt(RULE_TYPE, Format('%s is a %s, but %s.%s is %s (field repository) -- the dataset does not open',
      [AField.Name, AField.ClassName, Table, Column, Fact.TypeText]), ACtx.DfmPath, AField.Line, AField.Col, AField.Col)
    else FindingAt(RULE_UNKNOWN, Format('%s names column %s, which table %s does not have (field repository) -- the dataset does not open',
    [AField.Name, Column, Table]), ACtx.DfmPath, AField.NameLine, AField.NameCol, AField.NameCol)];
end;

function CheckForm(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts): TArray<TLintFinding>;
var
  Form : TSchemaForm;
  Field: TFormField;
  Data : TFormDataset;
  Found: TStatedSql;
begin
  Result:= nil;
  Form  := FormOf(ACtx.DfmPath);
  for Field in Form.Fields do Result:= Result + CheckFormField(ACtx, AFacts, Form, Field);
  for Data in Form.Datasets do
  begin
    if (Data.Facts.Sql = '') or (not SpeaksDatabase(Data.ClassName)) then Continue;
    Found.Facts := Data.Facts;
    Found.Path  := ACtx.DfmPath;
    Found.Line  := Data.Line;
    Found.Col   := Data.Col;
    Found.EndCol:= Data.Col;
    if ACtx.Wants(RULE_UNKNOWN) then Result:= Result + UnknownInSql(AFacts, Found);
    if ACtx.Wants(RULE_REQUIRED) then Result:= Result + MissingInSql(AFacts, Found);
  end;
end;

{ ---- persistent fields in code ---- }

type
  { The columns of the query of UsesOf. }
  TUseColumn = (ucLine, ucCol, ucEndCol, ucName, ucPas, ucRoot, ucAccessor, ucAccessorLine, ucAccessorCol);  // dl:ok enum-ordinal-persisted@1b37 -- REVIEWED 2026-11-24 v154 SCHEMA: Ord() only indexes Query.Fields[] of a read; nothing is persisted

  { A use of a persistent field: dmMain.tblOrdersNOTE.AsInteger. }
  TFieldUse = record
    Line, Col, EndCol: Integer;
    Name    : string;     // of the component
    Pas     : string;     // unit that declares it
    Root    : string;     // its class
    Accessor: string;
    AccessorLine, AccessorCol: Integer;
  end;

{ AMembers: the members that count, quoted, for an IN list. }
function UsesOf(const ACtx: TV151FileCtx; const AMembers: string): TArray<TFieldUse>;
var
  Query: TFDQuery;
  Item : TFieldUse;
begin
  Result:= nil;
  Query:= NewQuery(ACtx.Store, 'SELECT DISTINCT r.start_line, r.start_col, r.end_col, s.name, f.path, c.name, m.name_text, m.start_line, m.start_col FROM refs r ' +
    'JOIN symbols s ON s.id = r.symbol_id AND s.kind = ''field'' JOIN files f ON f.id = s.file_id JOIN symbols c ON c.id = s.parent_id ' +
    'JOIN ref_receivers rr ON rr.receiver_ref_id = r.id JOIN refs m ON m.id = rr.ref_id ' +
    'WHERE r.file_id = :f AND m.name_text COLLATE NOCASE IN (' + AMembers + ') ORDER BY 1, 2');
  try
    Query.ParamByName('f').AsLargeInt:= ACtx.FileId;
    Query.Open;
    while not Query.Eof do
    begin
      Item.Line    := Query.Fields[Ord(ucLine)].AsInteger;
      Item.Col     := Query.Fields[Ord(ucCol)].AsInteger;
      Item.EndCol  := Query.Fields[Ord(ucEndCol)].AsInteger;
      Item.Name    := Query.Fields[Ord(ucName)].AsString;
      Item.Pas     := Query.Fields[Ord(ucPas)].AsString;
      Item.Root    := Query.Fields[Ord(ucRoot)].AsString;
      Item.Accessor:= Query.Fields[Ord(ucAccessor)].AsString;
      Item.AccessorLine:= Query.Fields[Ord(ucAccessorLine)].AsInteger;
      Item.AccessorCol := Query.Fields[Ord(ucAccessorCol)].AsInteger;
      Result:= Result + [Item];
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ The accessor of the use is assigned to; ALines is the source. }
function IsWrittenUse(const AUse: TFieldUse; const ALines: TArray<string>): Boolean;
var
  Rest: string;
begin
  Result:= False;
  if (AUse.AccessorLine < 1) or (AUse.AccessorLine > Length(ALines)) then Exit;
  Rest:= Copy(ALines[AUse.AccessorLine - 1], AUse.AccessorCol + Length(AUse.Accessor), MaxInt);
  if (Trim(Rest) = '') and (AUse.AccessorLine < Length(ALines)) then Rest:= ALines[AUse.AccessorLine];
  Result:= TRegEx.IsMatch(Rest, '^(\s|\{[^}]*\})*:=');
end;

function CheckUse(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts; const AUse: TFieldUse; AWrite: Boolean): TArray<TLintFinding>;
var
  Form : TSchemaForm;
  Field: TFormField;
  Table, Column, Clash: string;
  Fact : TSchemaColumn;
begin
  Result:= nil;
  Form:= FormOf(ChangeFileExt(AUse.Pas, '.dfm'));
  if not SameText(Form.Root, AUse.Root) then Exit;
  for Field in Form.Fields do
    if SameText(Field.Name, AUse.Name) and ColumnOfField(Form, Field, Table, Column) and AFacts.KnowsTable(Table) and
       AFacts.FindColumn(Table, Column, Fact) and (not Fact.Calculated) then
    begin
      Clash:= FieldClash(Fact, Field.ClassName, AUse.Accessor, AWrite);
      if (Clash = '') or Excepted(AFacts, RULE_TYPE, FormKeyOf(AUse.Pas, Form.Datasets[Field.Dataset].Name), Table, Column) or
         (not IsFixed(ACtx.Store, AUse.Pas, Form.Root, Form.Datasets[Field.Dataset].Name)) then
        Continue;
      Result:= Result + [FindingAt(RULE_TYPE, Format('%s.%s is %s: %s %s (field repository)', [Table, Column, Fact.TypeText, AUse.Accessor, Clash]),
        ACtx.Path, AUse.Line, AUse.Col, AUse.EndCol)];
    end;
end;

{ The index can say what a member is used on. }
function KnowsReceivers(const ACtx: TV151FileCtx): Boolean;
var
  Query: TFDQuery;
begin
  if (ACtx.Store is not TSQLiteSymbolStore) or (ACtx.FileId = 0) then Exit(False);
  Query:= NewQuery(ACtx.Store, 'SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name = ''ref_receivers''');
  try
    Query.Open;
    Result:= Query.Fields[0].AsInteger > 0;
  finally
    Query.Free;
  end;
end;

{ The use stands where the index saw it: an edited, not reindexed file is not judged by its old positions. }
function StillThere(const AUse: TFieldUse; const ALines: TArray<string>): Boolean;
begin
  Result:= (AUse.Line <= Length(ALines)) and SameText(Copy(ALines[AUse.Line - 1], AUse.Col, AUse.EndCol - AUse.Col), AUse.Name);
end;

function CheckFieldUse(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts): TArray<TLintFinding>;
var
  Item : TFieldUse;
  Lines: TArray<string>;
begin
  Result:= nil;
  if not KnowsReceivers(ACtx) then Exit;
  Lines:= TEncoding.UTF8.GetString(TAstParseCache.Get(ACtx.Path).RawSrc).Split([#10]);
  for Item in UsesOf(ACtx, ACCESSOR_LIST) do
    if StillThere(Item, Lines) then Result:= Result + CheckUse(ACtx, AFacts, Item, IsWrittenUse(Item, Lines));
end;

{ ---- what sets a field ---- }

{ The smallest node over a character; a null node outside the tree. }
function NodeAt(const ARoot: TTSNode; ARow, ACol: Cardinal): TTSNode;
var
  I    : Integer;
  Child: TTSNode;
  Found: Boolean;
begin
  Result:= ARoot;
  repeat
    Found:= False;
    for I:= 0 to Integer(Result.ChildCount) - 1 do
    begin
      Child:= Result.Child(I);
      if (Child.EndPoint.row < ARow) or ((Child.EndPoint.row = ARow) and (Child.EndPoint.column <= ACol)) then Continue;
      Found:= (Child.StartPoint.row < ARow) or ((Child.StartPoint.row = ARow) and (Child.StartPoint.column <= ACol));
      if Found then Result:= Child;
      Break;
    end;
  until not Found;
end;

type
  TMemberTest = function(const AAccessor: TTSNode; const AName: string): Boolean;

{ The member sets the field. }
function SetsField(const AAccessor: TTSNode; const AName: string): Boolean;
begin
  Result:= (not AAccessor.IsNull) and (SameText(AName, MEMBER_CLEAR) or IsWritten(AAccessor));
end;

{ The member gives the value of the field. }
function ReadsField(const AAccessor: TTSNode; const AName: string): Boolean;
begin
  Result:= (not AAccessor.IsNull) and ContainsStr(READ_LIST, '''' + AName + '''') and not IsWritten(AAccessor);
end;

{ A question about one dataset of the scan; a function of its own, so that each item keeps its own dataset. }
function SureOfScan(const AScan: TSqlTextScan; const AData: TSqlDataset): TFunc<Boolean>;
begin
  Result:=
    function: Boolean
    begin
      Result:= AScan.OutsideReason(AData, False) = '';
    end;
end;

function SureOfForm(const AStore: ISymbolStore; const APas, ARoot, ADataset: string): TFunc<Boolean>;
begin
  Result:=
    function: Boolean
    begin
      Result:= IsFixed(AStore, APas, ARoot, ADataset);
    end;
end;

{ FieldByName and FindField of the unit's datasets; ATakes picks the members. }
function SiteWrites(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts; ATakes: TMemberTest): TArray<TFieldWrite>;
var
  Item  : TFieldSite;
  Data  : TSqlDataset;
  Site  : TSqlSite;
  Found : TFieldWrite;
  Reason: string;
  Source: TBytes;
begin
  Result:= nil;
  Source:= TAstParseCache.Get(ACtx.Path).Src;
  for Data in AScan.Datasets do
    for Site in Data.Sites do
    begin
      if (Site.Kind <> sskField) or (not Site.Known) then Continue;
      Found:= Default(TFieldWrite);
      Found.Node:= AccessorOf(Site.Node);
      Found.Accessor:= LowerCase(SourceText(Found.Node, Source));
      if not ATakes(Found.Node, Found.Accessor) then Continue;
      Item:= Default(TFieldSite);
      Item.Data:= Data;
      Item.Site:= Site;
      if (not SiteColumn(AFacts, Item)) or (not AFacts.KnowsTable(Item.Table)) or (not AFacts.FindColumn(Item.Table, Item.Column, Found.Fact)) or
         Found.Fact.Calculated then
        Continue;
      Found.Memory:= not TSqlTextScan.ColumnOf(Data, Site.Text, Item.Table, Item.Column, Reason);
      Found.Dataset:= DatasetKeyOf(ACtx, Data);
      Found.DatasetName:= Data.Name;
      Found.Line:= Site.Line;
      Found.Col:= Site.Col;
      Found.EndCol:= Site.EndCol;
      Found.Sure:= SureOfScan(AScan, Data);
      Result:= Result + [Found];
    end;
end;

{ One use of a persistent field; AFound.Node, Accessor and the position are set. }
function ColumnOfUse(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts; const AUse: TFieldUse; var AFound: TFieldWrite): Boolean;
var
  Form : TSchemaForm;
  Field: TFormField;
  Table, Column: string;
begin
  Result:= False;
  Form:= FormOf(ChangeFileExt(AUse.Pas, '.dfm'));
  if not SameText(Form.Root, AUse.Root) then Exit;
  for Field in Form.Fields do
  begin
    if not SameText(Field.Name, AUse.Name) then Continue;
    if not (ColumnOfField(Form, Field, Table, Column) and AFacts.KnowsTable(Table) and AFacts.FindColumn(Table, Column, AFound.Fact)) then Exit;
    AFound.Component:= Field.Name;
    AFound.Dataset:= FormKeyOf(AUse.Pas, Form.Datasets[Field.Dataset].Name);
    AFound.Sure:= SureOfForm(ACtx.Store, AUse.Pas, Form.Root, Form.Datasets[Field.Dataset].Name);
    Exit(not AFound.Fact.Calculated);
  end;
end;

{ Persistent fields, of the unit's own form or another unit's; AMembers as in UsesOf. }
function UseWrites(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts; const AMembers: string; ATakes: TMemberTest): TArray<TFieldWrite>;
var
  Item  : TFieldUse;
  Lines : TArray<string>;
  Found : TFieldWrite;
begin
  Result:= nil;
  if not KnowsReceivers(ACtx) then Exit;
  Lines:= TEncoding.UTF8.GetString(TAstParseCache.Get(ACtx.Path).RawSrc).Split([#10]);
  for Item in UsesOf(ACtx, AMembers) do
  begin
    if not StillThere(Item, Lines) then Continue;
    Found:= Default(TFieldWrite);
    Found.Accessor:= LowerCase(Item.Accessor);
    Found.Node:= NodeAt(TAstParseCache.Get(ACtx.Path).Tree.RootNode, Item.AccessorLine - 1,
      TAstParseCache.ByteCol(ACtx.Path, Item.AccessorLine, Item.AccessorCol) - 1);
    Found.Line:= Item.Line;
    Found.Col:= Item.Col;
    Found.EndCol:= Item.EndCol;
    if ATakes(Found.Node, Found.Accessor) and ColumnOfUse(ACtx, AFacts, Item, Found) then Result:= Result + [Found];
  end;
end;

function FieldWritesOf(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts): TArray<TFieldWrite>;
begin
  Result:= SiteWrites(ACtx, AScan, AFacts, SetsField) + UseWrites(ACtx, AFacts, WRITE_LIST, SetsField);
end;

function FieldReadsOf(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts): TArray<TFieldWrite>;
begin
  Result:= SiteWrites(ACtx, AScan, AFacts, ReadsField) + UseWrites(ACtx, AFacts, READ_LIST, ReadsField);
end;

function StatedInForm(const ACtx: TV151FileCtx): TArray<TStatedSql>;
var
  Form : TSchemaForm;
  Data : TFormDataset;
  Extra: TFormSql;
  Found: TStatedSql;
begin
  Result:= nil;
  if ACtx.DfmPath = '' then Exit;
  Form:= FormOf(ACtx.DfmPath);
  Found.Path:= ACtx.DfmPath;
  for Data in Form.Datasets do
  begin
    if (Data.Facts.Sql = '') or (not SpeaksDatabase(Data.ClassName)) then Continue;
    Found.Facts  := Data.Facts;
    Found.Line   := Data.Line;
    Found.Col    := Data.Col;
    Found.EndCol := Data.Col;
    Found.Dataset:= FormKeyOf(ACtx.Path, Data.Name);
    Result:= Result + [Found];
  end;
  for Extra in Form.Updates do
  begin
    Found.Facts  := ReadSqlText(Extra.Sql);
    Found.Line   := Extra.Line;
    Found.Col    := Extra.Col;
    Found.EndCol := Extra.Col;
    Found.Dataset:= FormKeyOf(ACtx.Path, Extra.Name);
    Result:= Result + [Found];
  end;
end;

initialization
  GLock := TObject.Create;
  GForms:= TDictionary<string, TFormEntry>.Create;

finalization
  GFacts:= nil;
  GForms.Free;
  GLock.Free;

end.
