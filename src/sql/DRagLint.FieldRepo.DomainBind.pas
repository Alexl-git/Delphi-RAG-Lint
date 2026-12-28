unit DRagLint.FieldRepo.DomainBind;

{ drag-lint 2.6 lane ORMBIND26: the domain binding of the ORM generator (--domain-bind). A binding belongs to a domain
  NAME that is data (a DL_META row); no domain name is known to this code. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema; // dl:unit DRagLint.FieldRepo.Schema accepted -- DOMAIN_NAME exists above the first schema version, which that unit owns

const
  /// <summary>The value that says "this domain is plain on purpose" (stored, never deleted).</summary>
  DOMAIN_BIND_NONE = 'none';
  /// <summary>Prefix of the DL_META key of a saved binding; the domain name follows.</summary>
  DOMAIN_BIND_META_PREFIX = 'domain_bind:';

type
  /// <summary>A --domain-bind value (or a saved one) that cannot be used; the message names the domain and the reason.</summary>
  EDomainBindError = class(ERepoError);

  /// <summary>The binding of one domain: how the ORM generator treats every column that uses the domain.</summary>
  /// <remarks>Text form: DOMAIN:key=Unit.Name;key=Unit.Name... or DOMAIN:none. S is the stored type (VAR_TYPE of the
  /// column), T the property type (T = S without TypeRef). TypeRef, ReadRef, WriteRef and SameRef come all four (a
  /// converted binding) or without TypeRef, ReadRef and WriteRef (a plain one). A plain record, no ownership.</remarks>
  TOrmDomainBind = record
    /// <summary>DOMAIN_NAME; compared without case.</summary>
    Domain: string;
    /// <summary>True for DOMAIN:none: known, and plain on purpose; every reference is '' then.</summary>
    IsNone: Boolean;
    /// <summary>type: Unit.Type, the type T of the property.</summary>
    TypeRef: string;
    /// <summary>read: Unit.Function, function(const Stored: S): T.</summary>
    ReadRef: string;
    /// <summary>write: Unit.Function, function(const Value: T): S.</summary>
    WriteRef: string;
    /// <summary>same: Unit.Function, function(const A, B: T): Boolean.</summary>
    SameRef: string;
    /// <summary>reset: Unit.Function, function: S, the value of a new object.</summary>
    ResetRef: string;
    /// <summary>save: Unit.Routine, procedure(Param: TFDParam; const Value: S).</summary>
    SaveRef: string;
    /// <summary>True when the property has a type of its own (TypeRef is set).</summary>
    /// <returns>TypeRef is not ''.</returns>
    function Converted: Boolean;
    /// <summary>The part after the domain name, as it is stored.</summary>
    /// <returns>none, or key=value pairs joined with ';' in the order type, read, write, same, reset, save.</returns>
    function Text: string;
    /// <summary>The Unit.Name references that are set, in the order of Text.</summary>
    /// <returns>Up to six references; nil for none.</returns>
    function Refs: TArray<string>;
  end;

/// <summary>The last part of a Unit.Name reference.</summary>
/// <param name="pRef">E.g. System.TimeSpan.TTimeSpan.</param>
/// <returns>The name behind the last dot; pRef itself without a dot.</returns>
function BindRefName(const pRef: string): string;

/// <summary>The unit of a Unit.Name reference.</summary>
/// <param name="pRef">E.g. System.TimeSpan.TTimeSpan.</param>
/// <returns>The text before the last dot; '' without a dot.</returns>
function BindRefUnit(const pRef: string): string;

/// <summary>Reads every --domain-bind value of one run.</summary>
/// <param name="pOptions">The values in command line order.</param>
/// <returns>One binding per value.</returns>
/// <exception cref="EDomainBindError">No domain or no value, an unknown or repeated key, a value that is no Unit.Name, an
/// incomplete converted binding (the missing keys are named), a domain name or a value too long for DL_META, one domain given
/// twice.</exception>
function ParseDomainBinds(const pOptions: TArray<string>): TArray<TOrmDomainBind>;

/// <summary>Finds the binding of a domain.</summary>
/// <param name="pBinds">The bindings to search.</param>
/// <param name="pDomain">The domain name; '' is never found.</param>
/// <param name="pBind">Receives the binding; empty when there is none.</param>
/// <returns>True when pBinds has the domain, also with IsNone.</returns>
function FindDomainBind(const pBinds: TArray<TOrmDomainBind>; const pDomain: string; out pBind: TOrmDomainBind): Boolean;

/// <summary>The saved bindings with the ones of this run on top.</summary>
/// <param name="pSaved">The saved bindings.</param>
/// <param name="pRun">The bindings of the run; each replaces the whole saved binding of its domain.</param>
/// <returns>pSaved without the domains of pRun, then pRun.</returns>
function MergeDomainBinds(const pSaved, pRun: TArray<TOrmDomainBind>): TArray<TOrmDomainBind>;

/// <summary>The saved bindings of a repository.</summary>
/// <param name="pRepo">An open repository.</param>
/// <returns>One binding per DL_META row domain_bind:DOMAIN, ordered by key.</returns>
/// <exception cref="EDomainBindError">A stored text cannot be read (edited by hand).</exception>
function LoadDomainBinds(pRepo: TFDConnection): TArray<TOrmDomainBind>;

/// <summary>Saves bindings, one DL_META row per domain; DOMAIN:none is stored too.</summary>
/// <param name="pRepo">A repository open for writing.</param>
/// <param name="pBinds">The bindings to save.</param>
procedure SaveDomainBinds(pRepo: TFDConnection; const pBinds: TArray<TOrmDomainBind>);

/// <summary>Checks the bindings of a run against the columns of the repository.</summary>
/// <param name="pRepo">An open repository.</param>
/// <param name="pRun">The bindings of the run; each gets the spelling the repository has for its domain.</param>
/// <param name="pTimeStampBind">The active --timestamp-bind routine (option or setting); '' = none active.</param>
/// <returns>The bindings in force: the saved ones merged with pRun.</returns>
/// <exception cref="EDomainBindError">A domain of pRun is not in the repository; a converted binding on a key column, on a
/// stored type that is no plain value or beside a column named X_STORED; a save routine for a timestamp column while
/// pTimeStampBind is active; one routine name in two units.</exception>
/// <remarks>Every table is checked, not only the ones of the run: a binding belongs to the domain. Enumeration columns are
/// left out, they ignore a binding (DomainBindNotes).</remarks>
function CheckDomainBinds(pRepo: TFDConnection; var pRun: TArray<TOrmDomainBind>;
  const pTimeStampBind: string): TArray<TOrmDomainBind>;

/// <summary>One line per bound domain that has enumeration columns, which ignore the binding.</summary>
/// <param name="pRepo">An open repository.</param>
/// <param name="pBinds">The bindings in force.</param>
/// <returns>The note lines; nil when no bound domain has an enumeration column.</returns>
function DomainBindNotes(pRepo: TFDConnection; const pBinds: TArray<TOrmDomainBind>): TArray<string>;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  System.StrUtils,
  System.Variants,
  System.RegularExpressions;

const
  KEY_TYPE = 'type';
  KEY_READ = 'read';
  KEY_WRITE = 'write';
  KEY_SAME = 'same';
  KEY_RESET = 'reset';
  KEY_SAVE = 'save';
  { declared widths of DL_META.META_KEY and META_VALUE }
  META_KEY_WIDTH = 63;
  META_VALUE_WIDTH = 1000;
  STORED_SUFFIX = '_STORED';
  { the stored types a converted binding can read and write as one value }
  VALUE_TYPES: array [0 .. 20] of string = ('Byte', 'ShortInt', 'SmallInt', 'Word', 'Integer', 'Cardinal', 'Int64', 'UInt64',
    'LongInt', 'LongWord', 'Double', 'Single', 'Extended', 'Currency', 'Boolean', 'TDate', 'TTime', 'TDateTime',
    'TSQLTimeStamp', 'TSQLTimeStampOffset', 'TBcd');
  TIMESTAMP_TYPE = 'TSQLTimeStamp';

type
  { one stored column that uses a domain }
  TDomainColumn = record
    Table: string;
    Name: string;
    VarType: string;
    Domain: string;
    IsKey: Boolean;
    IsEnum: Boolean;
    StoredTaken: Boolean;
    function FullName: string;
  end;

function TDomainColumn.FullName: string;
begin
  Result:= Table + '.' + Name;
end;

function BindRefName(const pRef: string): string;
begin
  Result:= pRef.Substring(pRef.LastIndexOf('.') + 1);
end;

function BindRefUnit(const pRef: string): string;
begin
  Result:= if pRef.LastIndexOf('.') < 0 then '' else pRef.Substring(0, pRef.LastIndexOf('.'));
end;

{ TOrmDomainBind }

function TOrmDomainBind.Converted: Boolean;
begin
  Result:= TypeRef <> '';
end;

function TOrmDomainBind.Text: string;
var
  Parts: TArray<string>;

  procedure Add(const pKey, pRef: string);
  begin
    if pRef <> '' then
      Parts:= Parts + [pKey + '=' + pRef];
  end;

begin
  if IsNone then
    Exit(DOMAIN_BIND_NONE);
  Parts:= nil;
  Add(KEY_TYPE, TypeRef);
  Add(KEY_READ, ReadRef);
  Add(KEY_WRITE, WriteRef);
  Add(KEY_SAME, SameRef);
  Add(KEY_RESET, ResetRef);
  Add(KEY_SAVE, SaveRef);
  Result:= string.Join(';', Parts);
end;

function TOrmDomainBind.Refs: TArray<string>;
begin
  Result:= nil;
  for var Ref: string in [TypeRef, ReadRef, WriteRef, SameRef, ResetRef, SaveRef] do
    if Ref <> '' then
      Result:= Result + [Ref];
end;

procedure Refuse(const pDomain, pReason: string); noreturn;
begin
  raise EDomainBindError.CreateFmt('--domain-bind %s: %s', [pDomain, pReason]);
end;

{ stores one key=value of a binding text }
procedure ReadPair(var pBind: TOrmDomainBind; const pPair: string);

  procedure Put(var pRef: string; const pKey, pValue: string);
  begin
    if pRef <> '' then
      Refuse(pBind.Domain, 'the key ' + pKey + ' is given twice');
    pRef:= pValue;
  end;

begin
  var At: Integer:= pPair.IndexOf('=');
  if At < 0 then
    Refuse(pBind.Domain, '"' + pPair + '" is no <key>=<Unit>.<Name>');
  var Key: string:= pPair.Substring(0, At).Trim.ToLower;
  var Value: string:= pPair.Substring(At + 1).Trim;
  if not MatchStr(Key, [KEY_TYPE, KEY_READ, KEY_WRITE, KEY_SAME, KEY_RESET, KEY_SAVE]) then
    Refuse(pBind.Domain, 'unknown key ' + Key + '; use type, read, write, same, reset, save');
  if not TRegEx.IsMatch(Value, '\A[A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)+\z') then
    Refuse(pBind.Domain, Key + ' = "' + Value + '" is no <Unit>.<Name>');
  if Key = KEY_TYPE then
    Put(pBind.TypeRef, Key, Value)
  else if Key = KEY_READ then
    Put(pBind.ReadRef, Key, Value)
  else if Key = KEY_WRITE then
    Put(pBind.WriteRef, Key, Value)
  else if Key = KEY_SAME then
    Put(pBind.SameRef, Key, Value)
  else if Key = KEY_RESET then
    Put(pBind.ResetRef, Key, Value)
  else
    Put(pBind.SaveRef, Key, Value);
end;

{ type, read, write and same come together; same alone is a plain binding }
procedure CheckComplete(const pBind: TOrmDomainBind);
var
  Missing: TArray<string>;

  procedure Need(const pKey, pRef: string);
  begin
    if pRef = '' then
      Missing:= Missing + [pKey];
  end;

begin
  if (pBind.TypeRef = '') and (pBind.ReadRef = '') and (pBind.WriteRef = '') then
    Exit;
  Missing:= nil;
  Need(KEY_TYPE, pBind.TypeRef);
  Need(KEY_READ, pBind.ReadRef);
  Need(KEY_WRITE, pBind.WriteRef);
  Need(KEY_SAME, pBind.SameRef);
  if Missing <> nil then
    Refuse(pBind.Domain, 'type, read, write and same belong together; missing: ' + string.Join(', ', Missing));
end;

{ one DOMAIN:none or DOMAIN:key=Unit.Name;... }
function ParseDomainBind(const pOption: string): TOrmDomainBind;
begin
  Result:= Default(TOrmDomainBind);
  var At: Integer:= pOption.IndexOf(':');
  if At >= 0 then
    Result.Domain:= pOption.Substring(0, At).Trim;
  var Value: string:= pOption.Substring(At + 1).Trim;
  if (Result.Domain = '') or (Value = '') then
    raise EDomainBindError.CreateFmt('--domain-bind "%s": give "<DOMAIN>:<key>=<Unit>.<Name>;..." or "<DOMAIN>:%s"',
      [pOption, DOMAIN_BIND_NONE]);
  if Length(DOMAIN_BIND_META_PREFIX) + Length(Result.Domain) > META_KEY_WIDTH then
    Refuse(Result.Domain, Format('the domain name is longer than %d characters', [META_KEY_WIDTH - Length(DOMAIN_BIND_META_PREFIX)]));
  Result.IsNone:= SameText(Value, DOMAIN_BIND_NONE);
  if Result.IsNone then
    Exit;
  for var Pair: string in Value.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    if Pair.Trim <> '' then
      ReadPair(Result, Pair.Trim);
  if Result.Refs = nil then
    Refuse(Result.Domain, 'no <key>=<Unit>.<Name> given');
  CheckComplete(Result);
  if Length(Result.Text) > META_VALUE_WIDTH then
    Refuse(Result.Domain, Format('the binding is longer than %d characters', [META_VALUE_WIDTH]));
end;

function ParseDomainBinds(const pOptions: TArray<string>): TArray<TOrmDomainBind>;
var
  Known: TOrmDomainBind;  // dl:ok local-only-out-arg@8f0d -- REVIEWED 2026-12-24 SELFLZ26: only whether the domain is bound matters here
begin
  Result:= nil;
  for var Option: string in pOptions do
  begin
    var Bind: TOrmDomainBind:= ParseDomainBind(Option);
    if FindDomainBind(Result, Bind.Domain, Known) then
      Refuse(Bind.Domain, 'the domain is given twice; put all keys into one --domain-bind');
    Result:= Result + [Bind];
  end;
end;

function FindDomainBind(const pBinds: TArray<TOrmDomainBind>; const pDomain: string; out pBind: TOrmDomainBind): Boolean;
begin
  pBind:= Default(TOrmDomainBind);
  Result:= False;
  if pDomain = '' then
    Exit;
  for var Bind: TOrmDomainBind in pBinds do
    if SameText(Bind.Domain, pDomain) then
    begin
      pBind:= Bind;
      Exit(True);
    end;
end;

function MergeDomainBinds(const pSaved, pRun: TArray<TOrmDomainBind>): TArray<TOrmDomainBind>;
var
  Known: TOrmDomainBind;  // dl:ok local-only-out-arg@8f0d -- REVIEWED 2026-12-24 SELFLZ26: only whether the domain is bound matters here
begin
  Result:= nil;
  for var Bind: TOrmDomainBind in pSaved do
    if not FindDomainBind(pRun, Bind.Domain, Known) then
      Result:= Result + [Bind];
  Result:= Result + pRun;
end;

function LoadDomainBinds(pRepo: TFDConnection): TArray<TOrmDomainBind>;
var
  Q: TFDQuery;
begin
  Result:= nil;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pRepo;
    OpenWide(Q, 'SELECT META_KEY, META_VALUE FROM DL_META WHERE substr(META_KEY, 1, :L) = :P ORDER BY META_KEY',
      [Length(DOMAIN_BIND_META_PREFIX), DOMAIN_BIND_META_PREFIX]);
    while not Q.Eof do
    begin
      Result:= Result + [ParseDomainBind(Q.Fields[0].AsString.Substring(Length(DOMAIN_BIND_META_PREFIX)) + ':' + Q.Fields[1].AsString)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure SaveDomainBinds(pRepo: TFDConnection; const pBinds: TArray<TOrmDomainBind>);
begin
  for var Bind: TOrmDomainBind in pBinds do
    SetRepoMeta(pRepo, DOMAIN_BIND_META_PREFIX + Bind.Domain, Bind.Text);
end;

{ the stored columns that use a domain (FIELD_KIND 1, as TOrmGenerator.LoadTable reads them); DOMAIN_NAME came with schema 2 }
function DomainColumns(pRepo: TFDConnection): TArray<TDomainColumn>;
const
  { column positions of SQL_COLUMNS }
  DC_TABLE = 0;
  DC_NAME = 1;
  DC_VARTYPE = 2;
  DC_DOMAIN = 3;
  DC_KEY = 4;
  DC_ENUM = 5;
  DC_TAKEN = 6;
  SQL_COLUMNS = 'SELECT F.TABLE_NAME, F.FIELD_NAME, F.VAR_TYPE, F.DOMAIN_NAME, F.PRIMARY_KEY, F.ISENUM, ' +
    '(SELECT COUNT(*) FROM DL_FIELDS_INFO S WHERE S.TABLE_NAME = F.TABLE_NAME AND S.FIELD_KIND = 1 AND ' +
    'upper(replace(S.FIELD_NAME, ''$'', ''_'')) = upper(replace(F.FIELD_NAME, ''$'', ''_'')) || :S) AS TAKEN ' +
    'FROM DL_FIELDS_INFO F WHERE F.FIELD_KIND = 1 AND F.DOMAIN_NAME IS NOT NULL ORDER BY F.TABLE_NAME, F.FIELD_NAME';
var
  Q: TFDQuery;
  Column: TDomainColumn;
begin
  Result:= nil;
  if RepoSchemaVersion(pRepo) <= REPO_SCHEMA_MIN_VERSION then
    Exit;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pRepo;
    OpenWide(Q, SQL_COLUMNS, [STORED_SUFFIX]);
    while not Q.Eof do
    begin
      Column.Table:= Q.Fields[DC_TABLE].AsString.TrimRight;
      Column.Name:= Q.Fields[DC_NAME].AsString.TrimRight;
      Column.VarType:= Q.Fields[DC_VARTYPE].AsString.TrimRight;
      Column.Domain:= Q.Fields[DC_DOMAIN].AsString.TrimRight;
      Column.IsKey:= Q.Fields[DC_KEY].AsBoolean;
      Column.IsEnum:= Q.Fields[DC_ENUM].AsBoolean;
      Column.StoredTaken:= Q.Fields[DC_TAKEN].AsInteger > 0;
      Result:= Result + [Column];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ the domain as the repository spells it; '' when no column and no DL_DOMAINS row has it }
function RepoDomainName(pRepo: TFDConnection; const pColumns: TArray<TDomainColumn>; const pDomain: string): string;
begin
  for var Column: TDomainColumn in pColumns do
    if SameText(Column.Domain, pDomain) then
      Exit(Column.Domain);
  Result:= '';
  if RepoSchemaVersion(pRepo) > REPO_SCHEMA_MIN_VERSION then
    Result:= VarToStrDef(ScalarWide(pRepo, 'SELECT MAX(DOMAIN_NAME) FROM DL_DOMAINS WHERE upper(DOMAIN_NAME) = upper(:D)', [pDomain]), '');
end;

procedure CheckConverted(const pBind: TOrmDomainBind; const pColumn: TDomainColumn);
begin
  if pColumn.IsKey then
    Refuse(pBind.Domain, 'type cannot be used, ' + pColumn.FullName + ' is a key column');
  if not MatchText(pColumn.VarType, VALUE_TYPES) then
    Refuse(pBind.Domain, Format('type cannot be used, %s is stored as %s, which is no plain value', [pColumn.FullName, pColumn.VarType]));
  if pColumn.StoredTaken then
    Refuse(pBind.Domain, Format('type cannot be used, %s has a column %s%s beside it, the name of the stored value',
      [pColumn.FullName, pColumn.Name, STORED_SUFFIX]));
end;

{ the generated units name type and routines without their unit, so a name must mean one unit }
procedure CheckNamesUnique(const pBinds: TArray<TOrmDomainBind>);
var
  Seen: TArray<string>;
begin
  Seen:= nil;
  for var Bind: TOrmDomainBind in pBinds do
    for var Ref: string in Bind.Refs do
    begin
      for var Other: string in Seen do
        if SameText(BindRefName(Ref), BindRefName(Other)) and not SameText(Ref, Other) then
          Refuse(Bind.Domain, Format('%s and %s have the same name in two units', [Ref, Other]));
      Seen:= Seen + [Ref];
    end;
end;

function CheckDomainBinds(pRepo: TFDConnection; var pRun: TArray<TOrmDomainBind>;
  const pTimeStampBind: string): TArray<TOrmDomainBind>;
var
  Bind: TOrmDomainBind;
begin
  var Saved: TArray<TOrmDomainBind>:= LoadDomainBinds(pRepo);
  if (Saved = nil) and (pRun = nil) then
    Exit(nil);
  var Columns: TArray<TDomainColumn>:= DomainColumns(pRepo);
  for var I: Integer:= 0 to High(pRun) do
  begin
    var Name: string:= RepoDomainName(pRepo, Columns, pRun[I].Domain);
    if Name = '' then
      Refuse(pRun[I].Domain, 'the repository has no such domain');
    pRun[I].Domain:= Name;
  end;
  Result:= MergeDomainBinds(Saved, pRun);
  CheckNamesUnique(Result);
  for var Column: TDomainColumn in Columns do
  begin
    if Column.IsEnum or not FindDomainBind(Result, Column.Domain, Bind) then
      Continue;
    if Bind.Converted then
      CheckConverted(Bind, Column);
    if (Bind.SaveRef <> '') and (pTimeStampBind <> '') and SameText(Column.VarType, TIMESTAMP_TYPE) then
      Refuse(Bind.Domain, Format('save = %s and --timestamp-bind %s (option or repository setting timestamp_bind) both bind %s; ' +
        'keep one of them', [Bind.SaveRef, pTimeStampBind, Column.FullName]));
  end;
end;

function DomainBindNotes(pRepo: TFDConnection; const pBinds: TArray<TOrmDomainBind>): TArray<string>;
begin
  Result:= nil;
  if pBinds = nil then
    Exit;
  var Columns: TArray<TDomainColumn>:= DomainColumns(pRepo);
  for var Bind: TOrmDomainBind in pBinds do
  begin
    var Names: TArray<string>:= nil;
    for var Column: TDomainColumn in Columns do
      if Column.IsEnum and SameText(Column.Domain, Bind.Domain) then
        Names:= Names + [Column.FullName];
    if (Names <> nil) and not Bind.IsNone then
      Result:= Result + [Format('note: the binding of domain %s is not used for the enumeration column(s) %s',
        [Bind.Domain, string.Join(', ', Names)])];
  end;
end;

end.
