unit DRagLint.FieldRepo.OrmUses;

{ v159 ORMGEN2 S6 (owner Q158-ORM-4): the uses clauses of the units the ORM generator writes, computed
  from what each unit names instead of a fixed list per template. A unit is listed when a symbol the
  section names is declared there: the drag-lint index answers first (TOrmUnitResolver over the
  project and library DBs), the generator's own table (TOrmUnitMap) when the index does not know the
  symbol (no DB given, or a unit not indexed yet such as a sibling the same run generates).
  Spec: docs\superpowers\specs\2026-11-29-ormgen-v2-lint-clean-design.md, slice S6. }

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Answers the unit that declares a symbol, from the drag-lint index.</summary>
  /// <param name="pSymbol">A bare identifier the generated code names (type, routine, constant).</param>
  /// <returns>The declaring unit; '' when the index does not know the symbol or more than one unit
  /// declares it (the generator's table decides then).</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DataServiceGen.pas), declaration (DRagLint.FieldRepo.LookupLayer.pas), DRagLint.CLI.Repo.IndexUnitResolver (DRagLint.CLI.Repo.pas), DRagLint.FieldRepo.DataServiceGen.BaseUnitWhere (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.DataServiceGen.PlanGenDataService (DRagLint.FieldRepo.DataServiceGen.pas) (+9 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmUnitResolver = reference to function(const pSymbol: string): string;

  /// <summary>The generator's own symbol -> unit table: the fallback of a TOrmUnitResolver.</summary>
  /// <remarks>
  /// Case-insensitive keys. Built by OrmDefaultUnitMap; the generator adds the per-table
  /// names (Imc&lt;T&gt; -> i&lt;T&gt;, Tmc&lt;T&gt; -> u&lt;T&gt;, enumeration types). The caller owns it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmGen.pas) ?, DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses (DRagLint.FieldRepo.OrmGen.pas) ?, DRagLint.FieldRepo.OrmGen.TOrmGenerator.UnitMap (DRagLint.FieldRepo.OrmGen.pas) ?, DRagLint.FieldRepo.OrmGen.TOrmGenerator.UpdateRegions (DRagLint.FieldRepo.OrmGen.pas) ?, DRagLint.FieldRepo.OrmUses.OrmDefaultUnitMap (DRagLint.FieldRepo.OrmUses.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.OrmGen, DRagLint.FieldRepo.OrmUses</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmUnitMap = class(TDictionary<string, string>)
  public
    /// <summary>Constructor: creates an empty, case-insensitive table.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmUses.OrmDefaultUnitMap (DRagLint.FieldRepo.OrmUses.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/1</para>
    /// <para>Overrides: System.Generics.Collections.TDictionary.Create</para>
    /// <para>constructor</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
  end;

  /// <summary>One declaration the index returned for a bare name, as OrmPickUnit weighs it.</summary>
  /// <remarks>
  /// Filled by the index reader (DRagLint.CLI.Repo IndexUnitResolver), one per symbol row.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmUses.pas) ?, DRagLint.CLI.Repo.IndexUnitResolver (DRagLint.CLI.Repo.pas), DRagLint.FieldRepo.OrmUses.OrmPickUnit (DRagLint.FieldRepo.OrmUses.pas) ?, DRagLint.FieldRepo.OrmUses.OrmPickUnit.Pick (DRagLint.FieldRepo.OrmUses.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.Repo, DRagLint.FieldRepo.OrmUses</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmSymbolHit = record
    /// <summary>The declaring unit (file base name); '' = unknown, the hit is ignored.</summary>
    UnitName: string;
    /// <summary>True when the qualified name is Unit.Name (a unit-level declaration).</summary>
    AtUnitLevel: Boolean;
    /// <summary>True when the hit is a value of an unscoped enumeration (Unit.TEnum.Name).</summary>
    UnscopedEnumValue: Boolean;
    /// <summary>True when the declaration sits in an implementation section (never visible to another unit).</summary>
    InImplementation: Boolean;
  end;

/// <summary>A new table holding every symbol the generator's templates name, with its unit.</summary>
/// <returns>The table; the caller frees it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.UnitMap (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmUses.TOrmUnitMap.Create, System.Generics.Collections.TDictionary.AddOrSetValue</para>
/// <para>Returns: TOrmUnitMap.Create</para>
/// <para>Owns returned: new (caller owns)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.TOrmUnitMap.Create"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmDefaultUnitMap: TOrmUnitMap;

/// <summary>The text with comments, compiler directives and string literals blanked to spaces (same length, same
/// line ends), so a regex over it sees only code and its offsets are the offsets of pText.</summary>
/// <param name="pText">Object Pascal source.</param>
/// <returns>The blanked text; Length(Result) = Length(pText).</returns>
/// <remarks>
/// 1.66 ORMT2-A made it public: update-orm finds the interface uses clause of a unit with it.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.WithInterfaceUnit (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmUses.OrmComputeUses (DRagLint.FieldRepo.OrmUses.pas), DRagLint.FieldRepo.OrmUses.OrmNeededUnits (DRagLint.FieldRepo.OrmUses.pas), DRagLint.FieldRepo.OrmUses.OrmRefreshUses (DRagLint.FieldRepo.OrmUses.pas), DRagLint.FieldRepo.OrmUses.ScanSection (DRagLint.FieldRepo.OrmUses.pas)</para>
/// <para>Calls: CharInSet, DRagLint.FieldRepo.OrmUses.CodeOnly.Blank, System.StrUtils.PosEx, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: SB.ToString</para>
/// <para>Complexity: 16 (cyclomatic, outer body), 46 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.CodeOnly.Blank"/>
/// <seealso cref="System.StrUtils.PosEx"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CodeOnly(const pText: string): string;

/// <summary>True for a name the compiler knows without any unit: the intrinsic types (Integer, string,
/// Double, ...) and routines (Length, Round, SizeOf, ...). They are declared in no unit the index can hold.</summary>
/// <param name="pSymbol">A bare identifier; case-insensitive.</param>
/// <returns>True when pSymbol is a compiler intrinsic.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmUses.OrmPickUnit (DRagLint.FieldRepo.OrmUses.pas)</para>
/// <para>Calls: System.StrUtils.MatchText</para>
/// <para>Returns: MatchText(pSymbol, COMPILER_INTRINSICS)</para>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmIsCompilerIntrinsic(const pSymbol: string): Boolean;  // dl:ok unused-public-symbol@0382 -- REVIEWED v160 INT: public for tests\fieldrepo\OrmGenTests.dpr, which this project index does not cover

/// <summary>The declaring unit of a bare name from the hits ONE index returned for it (v160 ORMGEN3, item 9).</summary>
/// <param name="pSymbol">The bare name the hits were looked up by.</param>
/// <param name="pHits">The index rows for that name; implementation-section hits and hits without a unit are ignored.</param>
/// <param name="pUnit">Receives the unit; '' when more than one unit answers at the deciding level (ambiguous).</param>
/// <returns>True when the hits decide (pUnit set, possibly ''); False when they say nothing, so the next index is asked.</returns>
/// <remarks>
/// Order: unit-level declarations win (one unit = it, more = ''); else a compiler intrinsic is 'System'
/// (Integer must never become a library enumeration value such as TdxFastComparerType.Integer); else the values of
/// unscoped enumerations decide the same way. A unit-level declaration still shadows an intrinsic, as in Delphi.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.IndexUnitResolver (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmUses.OrmIsCompilerIntrinsic, DRagLint.FieldRepo.OrmUses.OrmPickUnit.Pick, MatchText</para>
/// <para>Returns: True; Pick( True, pUnit)</para>
/// <para>Mutates: pUnit (out)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.OrmIsCompilerIntrinsic"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.OrmPickUnit.Pick"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmPickUnit(const pSymbol: string; const pHits: TArray<TOrmSymbolHit>; out pUnit: string): Boolean;


/// <summary>Rewrites both uses clauses of a unit the generator just wrote: each lists exactly the
/// units its section needs (OrmNeededUnits), the implementation section not repeating the interface.</summary>
/// <param name="pText">The whole unit text, CRLF lines.</param>
/// <param name="pResolver">The index; nil = the table only.</param>
/// <param name="pMap">The generator's table.</param>
/// <returns>The unit text with the clauses replaced (a clause that would be empty is removed, a missing
/// one is inserted after the section keyword line and the line after it).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: Copy, DRagLint.FieldRepo.OrmUses.CodeOnly, DRagLint.FieldRepo.OrmUses.FindUses, DRagLint.FieldRepo.OrmUses.OrmNeededUnits, DRagLint.FieldRepo.OrmUses.ReplaceClause, DRagLint.FieldRepo.OrmUses.UnitName, System.StrUtils.MatchText</para>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.CodeOnly"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.FindUses"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.OrmNeededUnits"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.ReplaceClause"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.UnitName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmComputeUses(const pText: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap): string;

/// <summary>update-orm over an EXISTING unit: drops the units the generator knows (TableTools
/// boilerplate and its own table) that nothing in the unit needs, adds the needed ones it lacks, and
/// keeps every other unit where it is.</summary>
/// <param name="pText">The unit text.</param>
/// <param name="pResolver">The index. Must not be nil: without it hand-written code could lose a unit
/// the table cannot see; update-orm does not call this then.</param>
/// <param name="pMap">The generator's table.</param>
/// <param name="pChanges">Receives one 'uses -X' / 'uses +X' entry per unit removed / added, or
/// 'uses ?-X' / 'uses ?+X' for a change it suggests but did not make (a clause with directives or comments).</param>
/// <returns>The unit text; byte-identical when nothing changes.</returns>
/// <remarks>
/// Removal needs POSITIVE evidence (REV-159 S1): a unit is removed only when every identifier
/// the unit names resolved to a unit (index or table) -- one unknown or ambiguous name (more than one
/// unit declares it, or no index has it) and nothing is removed, only added. A unit named as a
/// qualifier (`Data.DB.TField`) is kept, and so is the unit of a name the code may declare itself
/// (`Name:` is a field, a parameter -- or a case label such as `mtError:`).
/// Existing code compiles with the units it lists (1.71): a symbol the table places in a listed unit stays there
/// whatever the index answers (DWORD, declared by a third-party unit of the project too), and a name either section
/// declares (a field, a property, a constant, a parameter) never adds a unit.
/// A clause holding a compiler directive or a comment (`{$IFDEF}`, `{ }`, `(* *)`, `//`) is never
/// rewritten (REV-159 S2): its changes are reported as 'uses ?-X' / 'uses ?+X' and the clause is left
/// byte-identical.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.UpdateRegions (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: Copy, DRagLint.FieldRepo.OrmUses.ClauseHasNonCode, DRagLint.FieldRepo.OrmUses.CodeOnly, DRagLint.FieldRepo.OrmUses.FindUses, DRagLint.FieldRepo.OrmUses.OrmRefreshUses.Refresh, DRagLint.FieldRepo.OrmUses.OrmRefreshUses.Report, DRagLint.FieldRepo.OrmUses.ReplaceClause, DRagLint.FieldRepo.OrmUses.ScanSection, DRagLint.FieldRepo.OrmUses.UnitName, DRagLint.FieldRepo.OrmUses.WithoutUses, MatchText, Qualified, SameText</para>
/// <para>Mutates: pChanges (out)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.ClauseHasNonCode"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.CodeOnly"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.FindUses"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.OrmRefreshUses.Refresh"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.OrmRefreshUses.Report"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmRefreshUses(const pText: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap;
  out pChanges: TArray<string>): string;

implementation

uses
  System.StrUtils,
  System.Generics.Defaults,
  System.RegularExpressions;

const
  { every symbol the templates name -> its unit (the TableTools / ORM3 runtime layout) }
  DEFAULT_UNITS: array [0 .. 83] of array [0 .. 1] of string = (
    ('Format', 'System.SysUtils'), ('Exception', 'System.SysUtils'), ('Trim', 'System.SysUtils'),
    ('SysErrorMessage', 'System.SysUtils'), ('TEncoding', 'System.SysUtils'), ('TBytes', 'System.SysUtils'),
    ('StrToDate', 'System.SysUtils'), ('StrToTime', 'System.SysUtils'), ('StrToDateTime', 'System.SysUtils'),
    ('FormatSettings', 'System.SysUtils'), ('IntToStr', 'System.SysUtils'), ('Now', 'System.SysUtils'),
    ('Date', 'System.SysUtils'), ('Time', 'System.SysUtils'), ('EncodeDate', 'System.SysUtils'),
    ('TStringHelper', 'System.SysUtils'), ('TPersistent', 'System.Classes'), ('TComponent', 'System.Classes'),
    ('TStringList', 'System.Classes'), ('TStrings', 'System.Classes'), ('TStream', 'System.Classes'),
    ('TCollection', 'System.Classes'), ('pidWin32', 'System.Classes'), ('pidWin64', 'System.Classes'),
    ('ComponentPlatformsAttribute', 'System.Classes'), ('TPicture', 'Vcl.Graphics'),
    ('TSQLTimeStamp', 'Data.SqlTimSt'), ('TSQLTimeStampOffset', 'Data.SqlTimSt'),
    ('NullSQLTimeStamp', 'Data.SqlTimSt'), ('SQLTimeStampToStr', 'Data.SqlTimSt'),
    ('TBcd', 'Data.FmtBcd'), ('TBlobField', 'Data.DB'), ('TField', 'Data.DB'),
    ('TFDQuery', 'FireDAC.Comp.Client'), ('TFDCommand', 'FireDAC.Comp.Client'),
    ('TFDConnection', 'FireDAC.Comp.Client'), ('TFDCustomTransaction', 'FireDAC.Comp.Client'), ('TFDTransaction', 'FireDAC.Comp.Client'),
    ('EFDException', 'FireDAC.Stan.Error'), ('TFDParam', 'FireDAC.Stan.Param'),
    ('TFDParams', 'FireDAC.Stan.Param'), ('TFDDatSRow', 'FireDAC.DatS'),
    ('DWORD', 'Winapi.Windows'), ('ERROR_SUCCESS', 'Winapi.Windows'),
    ('InjectAttribute', 'Spring.Container.Common'), ('Inject', 'Spring.Container.Common'),
    ('IABZLoggingSys', 'iLoggingServiceP'), ('TLogContext', 'iLoggingServiceP'),
    ('TMessageType', 'iLoggingServiceP'), ('mtError', 'iLoggingServiceP'), ('mtInfo', 'iLoggingServiceP'),
    ('mtWarning', 'iLoggingServiceP'), ('IDataService', 'IuMicObject'), ('IThreadStorage', 'IuMicObject'),
    ('IMicObject', 'IuMicObject'), ('TPipeClientConnection', 'uPipeClientConnection'),
    ('TPipeMessageHeader', 'Pipes.Protocol'), ('TCommandID', 'Pipes.Protocol'), ('cmdLoad', 'Pipes.Protocol'),
    ('cmdSave', 'Pipes.Protocol'), ('cmdDelete', 'Pipes.Protocol'), ('cmdNextID', 'Pipes.Protocol'),
    ('rspData', 'Pipes.Protocol'), ('rspOK', 'Pipes.Protocol'), ('rspNotFound', 'Pipes.Protocol'),
    ('CommandIDToStr', 'Pipes.Protocol'), ('EUndefinedKeyValue', 'CommonExceptions'),
    ('TABZMemoryStream', 'MStreams'), ('NewName', 'MStreams'), ('Get1Byte', 'MStreams'),
    ('Set1Byte', 'MStreams'), ('GetBytes', 'MStreams'), ('SetBytes', 'MStreams'),
    ('LoadImageField', 'MStreams'), ('SaveImageField', 'MStreams'), ('TMicObjectBase', 'uMicObjectBase'),
    ('TMicServerDataService', 'uMicServerDataService'), ('TMicClientDataService', 'uMicClientDataService'),
    ('IntegerToBcd', 'Data.FmtBcd'), ('DateTimeToSQLTimeStamp', 'Data.SqlTimSt'),
    { v166 ORMGEN6: the region 10 / 11 stream helpers (generated once, beside the units) }
    ('StreamOut', 'uMicStreamFields'), ('StreamIn', 'uMicStreamFields'),
    { 1.66 ORMT2-A: the Binary object format of regions 18 / 19 }
    ('TMicBinaryWriter', 'uMicBinaryStream'), ('TMicBinaryReader', 'uMicBinaryStream'));

  { a member access whose type (helper, inline setter) must be in scope although no identifier names it }
  MEMBER_NEEDS: array [0 .. 9] of array [0 .. 1] of string = (
    ('\.(Trim|TrimLeft|TrimRight|Replace|ToUpper|ToLower|Contains|StartsWith|EndsWith|Split|Substring|IndexOf|PadLeft|PadRight|IsEmpty|ToInteger)\b', 'TStringHelper'),
    ('\.(SQL|CommandText)\.(Add|Clear|Text)\b', 'TStrings'),
    ('\.Params\s*\[', 'TFDParams'),
    ('\.Params\s*\[', 'TCollection'),
    ('\.ParamByName\s*\(', 'TFDParam'),
    ('\.AsSQLTimeStamp\b', 'TSQLTimeStamp'),
    ('\.AsFMTBCD\b', 'TBcd'),
    ('\.Define\.Rows\b', 'TFDDatSRow'),
    ('\.(ToByte|FromByte|FromInteger)\b', '@enum-helper'),
    ('\.Text\s*:?=', 'TStrings'));

  { the units TableTools wrote into every generated unit, and the ones this generator emits: what
    OrmRefreshUses may remove from an existing unit when nothing there needs it }
  REMOVABLE_UNITS: array [0 .. 21] of string = ('Spring.Container.Common', 'Data.FmtBcd', 'System.Classes',
    'Data.SqlTimSt', 'FireDAC.Comp.DataSet', 'System.StrUtils', 'FireDAC.Stan.Intf', 'FireDAC.Stan.Option',
    'FireDAC.DApt.Intf', 'FireDAC.DApt', 'FireDAC.DatS', 'FireDAC.Stan.Param', 'FireDAC.Stan.Error',
    'FireDAC.Comp.Client', 'Data.DB', 'Vcl.Graphics', 'System.Variants', 'MStreams', 'CommonExceptions',
    'iLoggingServiceP', 'Winapi.Windows', 'Pipes.Protocol');

  PASCAL_WORDS: array [0 .. 93] of string = ('and', 'array', 'as', 'asm', 'begin', 'case', 'class', 'const',
    'constructor', 'destructor', 'dispinterface', 'div', 'do', 'downto', 'else', 'end', 'except', 'exports',
    'file', 'finalization', 'finally', 'for', 'function', 'goto', 'if', 'implementation', 'in', 'inherited',
    'initialization', 'inline', 'interface', 'is', 'label', 'library', 'mod', 'nil', 'not', 'object', 'of', 'on', 'or',
    'out', 'packed', 'procedure', 'program', 'property', 'raise', 'record', 'repeat', 'resourcestring', 'set',
    'shl', 'shr', 'string', 'then', 'threadvar', 'to', 'try', 'type', 'unit', 'until', 'uses', 'var', 'while',
    'with', 'xor', 'abstract', 'override', 'overload', 'reintroduce', 'virtual', 'dynamic', 'private',
    'protected', 'public', 'published', 'strict', 'static', 'read', 'write', 'default', 'stored', 'result',
    'self', 'true', 'false', 'exit', 'length', 'low', 'high', 'ord', 'inc', 'dec', 'move');

  { members of the base classes the generated units derive from (TMicObjectBase, TMicServerDataService,
    TMicClientDataService): a generated unit names them unqualified, they are never a unit's symbol -- without this
    the index found Log in FMX.Types and listed it (measured on the fixture, v159 ORMGEN2) }
  BASE_MEMBERS: array [0 .. 59] of string = ('Log', 'DeleteByKey', 'RequestNextID', 'KeyError', 'KeyPayload', 'KeyText',
    'CheckKeys', 'NextID', 'Load', 'Save', 'Ready', 'Finish', 'Failed', 'Send', 'ReportReply', 'ReadReply', 'ObjectPayload',
    'FQryLoad', 'FQrySave', 'FCmdNextID', 'ThreadStorage', 'GetThreadStorage', 'SetThreadStorage', 'Modified', 'FModified',
    'GetModified', 'SetModified', 'Initialize', 'Reader', 'Writer', 'Assign', 'AssignTo', 'PrepareLoadSql', 'PrepareSaveSql',
    'LoadKeys', 'ReadRow', 'SaveKeys', 'WriteParams',
    { inherited TObject / TComponent members and the System types: never a unit of their own }
    'Create', 'Destroy', 'Free', 'Owner', 'Integer', 'Int64', 'Boolean', 'Byte', 'SmallInt', 'Word', 'Cardinal', 'Double',
    'Single', 'Char', 'TObject', 'TInterfacedObject', 'TGUID', 'IInterface', 'Default', 'SizeOf', 'Assigned', 'Copy');

  { a unit that hand-written code reaches by member syntax only (string helpers) }
  NEVER_REMOVED = 'System.SysUtils';

  { v160 ORMGEN3 item 9: names the compiler knows without a unit (OrmIsCompilerIntrinsic) }
  COMPILER_INTRINSICS: array [0 .. 92] of string = ('Integer', 'Cardinal', 'ShortInt', 'SmallInt', 'LongInt',
    'Int64', 'Byte', 'Word', 'LongWord', 'UInt64', 'NativeInt', 'NativeUInt', 'FixedInt', 'FixedUInt', 'Int8', 'Int16',
    'Int32', 'UInt8', 'UInt16', 'UInt32', 'Boolean', 'ByteBool', 'WordBool', 'LongBool', 'Char', 'AnsiChar', 'WideChar',
    'string', 'AnsiString', 'WideString', 'UnicodeString', 'ShortString', 'RawByteString', 'Pointer', 'PChar',
    'PAnsiChar', 'PWideChar', 'Real', 'Real48', 'Single', 'Double', 'Extended', 'Currency', 'Comp', 'Variant',
    'OleVariant', 'Abs', 'Addr', 'Assert', 'Assigned', 'Break', 'Chr', 'Concat', 'Continue', 'Copy', 'Dec', 'Default',
    'Delete', 'Dispose', 'Exclude', 'Exit', 'FillChar', 'Finalize', 'GetTypeKind', 'Halt', 'HasWeakRef', 'Hi', 'High',
    'Inc', 'Include', 'Initialize', 'Insert', 'IsManagedType', 'Length', 'Lo', 'Low', 'New', 'Odd', 'Ord', 'Pred', 'Ptr',
    'Round', 'SetLength', 'SetString', 'SizeOf', 'Sqr', 'Str', 'Succ', 'Swap', 'Trunc', 'TypeInfo', 'TypeOf', 'Val');

constructor TOrmUnitMap.Create;
begin
  inherited Create(TIStringComparer.Ordinal);
end;

function OrmDefaultUnitMap: TOrmUnitMap;
var
  I: Integer;
begin
  Result:= TOrmUnitMap.Create;
  for I:= Low(DEFAULT_UNITS) to High(DEFAULT_UNITS) do
    Result.AddOrSetValue(DEFAULT_UNITS[I][0], DEFAULT_UNITS[I][1]);
  { '' = a member, no unit: the index is not asked }
  for I:= Low(BASE_MEMBERS) to High(BASE_MEMBERS) do
    Result.AddOrSetValue(BASE_MEMBERS[I], '');
end;

function OrmIsCompilerIntrinsic(const pSymbol: string): Boolean;
begin
  Result:= MatchText(pSymbol, COMPILER_INTRINSICS);
end;

function OrmPickUnit(const pSymbol: string; const pHits: TArray<TOrmSymbolHit>; out pUnit: string): Boolean;

  function Pick(pEnumLevel: Boolean; out pFound: string): Boolean;
  var
    Units: TArray<string>;
  begin
    Units:= nil;
    for var H: TOrmSymbolHit in pHits do
      if (H.UnitName <> '') and not H.InImplementation and
        (if pEnumLevel then H.UnscopedEnumValue else H.AtUnitLevel) and not MatchText(H.UnitName, Units) then
        Units:= Units + [H.UnitName];
    pFound:= if Length(Units) = 1 then Units[0] else '';
    Result:= Length(Units) > 0;
  end;

begin
  pUnit:= '';
  if Pick({pEnumLevel=}False, pUnit) then
    Exit(True);
  if OrmIsCompilerIntrinsic(pSymbol) then
  begin
    pUnit:= 'System';
    Exit(True);
  end;
  Result:= Pick({pEnumLevel=}True, pUnit);
end;

{ The code with comments, compiler directives and string literals blanked (same length, same lines), so a
  regex over it sees only code. }
function CodeOnly(const pText: string): string;
var
  SB: TStringBuilder;
  I, N: Integer;
  C: Char;

  procedure Blank(pUntil: Integer);
  begin
    while I <= pUntil do
    begin
      SB.Append(if CharInSet(pText[I], [#13, #10]) then pText[I] else ' ');
      Inc(I);
    end;
  end;

begin
  SB:= TStringBuilder.Create;
  try
    N:= Length(pText);
    I:= 1;
    while I <= N do
    begin
      C:= pText[I];
      if (C = '/') and (I < N) and (pText[I + 1] = '/') then
        Blank(PosEx(#10, pText + #10, I) - 1)
      else if C = '{' then
        Blank(PosEx('}', pText + '}', I))
      else if (C = '(') and (I < N) and (pText[I + 1] = '*') then
        Blank(PosEx('*)', pText + '*)', I) + 1)
      else if C = '''' then
      begin
        var J: Integer:= I + 1;
        while (J <= N) and ((pText[J] <> '''') or ((J < N) and (pText[J + 1] = ''''))) do
          Inc(J, if pText[J] = '''' then 2 else 1);
        Blank(if J > N then N else J);
      end
      else
      begin
        SB.Append(C);
        Inc(I);
      end;
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ The code without its uses clause(s): from a `uses` word to the next ';'. }
function WithoutUses(const pCode: string): string;
begin
  Result:= TRegEx.Replace(pCode, '(?is)\buses\b[^;]*;', ' ');
end;

{ Identifiers the code declares itself: names before ':' (fields, parameters, variables), after
  procedure / function / constructor / destructor / property, before '=' of a type or const declaration,
  and the last part of a qualified method header (TX.Name). }
function DeclaredNames(const pCode: string; pWithColon: Boolean = True): TDictionary<string, Boolean>;
var
  M: TMatch;
begin
  Result:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  { `Name:` is a field / parameter / variable -- or a case label (REV-159 S1): pWithColon = False leaves
    those out, for the caller that must tell a declaration from a use }
  if pWithColon then
    for M in TRegEx.Matches(pCode, '([A-Za-z_]\w*)\s*(?=:(?!=))') do
      Result.AddOrSetValue(M.Groups[1].Value, True);
  for M in TRegEx.Matches(pCode, '(?i)\b(?:procedure|function|constructor|destructor|property)\s+([A-Za-z_]\w*)(?:\.([A-Za-z_]\w*))?') do
  begin
    Result.AddOrSetValue(M.Groups[1].Value, True);
    if (M.Groups.Count > 2) and (M.Groups[2].Value <> '') then
      Result.AddOrSetValue(M.Groups[2].Value, True);
  end;
  { the name may follow `type` on its own line (`type T = class`): REV-159 S1 counts an undeclared name as unsure }
  for M in TRegEx.Matches(pCode, '(?im)^\s*(?:type\s+)?([A-Za-z_]\w*)\s*(?:<[^>]*>)?\s*=\s*(?:class|interface|record|type|\()') do
    Result.AddOrSetValue(M.Groups[1].Value, True);
  for M in TRegEx.Matches(pCode, '(?i)\bvar\s+([A-Za-z_]\w*)') do
    Result.AddOrSetValue(M.Groups[1].Value, True);
end;

{ 1.71 UPDATEORM: adds what DeclaredNames does not see: the constants of a const section, and (pWithLists) every name of
  an A, B: T list but the last. Only ScanSection asks: a wrong name here keeps a unit, it never removes one it knows. }
procedure AddConstAndListNames(const pCode: string; pWithLists: Boolean; pNames: TDictionary<string, Boolean>);
const
  CONST_DECL = '([A-Za-z_]\w*)\s*(?::[^=;()]+)?=[^;]*;';
var
  M, N: TMatch;
begin
  for M in TRegEx.Matches(pCode, '(?i)\bconst\s+(?:' + CONST_DECL + '\s*)+') do
    for N in TRegEx.Matches(M.Value.Substring('const'.Length), '(?i)\s*' + CONST_DECL) do
      pNames.AddOrSetValue(N.Groups[1].Value, True);
  if not pWithLists then
    Exit;
  for M in TRegEx.Matches(pCode, '([A-Za-z_]\w*)(?=(?:\s*,\s*[A-Za-z_]\w*)+\s*:(?!=))') do
    pNames.AddOrSetValue(M.Groups[1].Value, True);
end;

function UnitOf(const pSymbol: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap): string;
begin
  Result:= '';
  if (pMap <> nil) and pMap.TryGetValue(pSymbol, Result) and (Result = '') then
    Exit;
  var Mapped: string:= Result;
  if Assigned(pResolver) and not pSymbol.StartsWith('@') then
    Result:= pResolver(pSymbol);
  if Result = '' then
    Result:= Mapped;
end;

/// <summary>(implementation-only since v159 INT-FIN: OrmComputeUses / OrmRefreshUses are its only callers.) The units one section of Object Pascal code needs, in the order their first symbol occurs.</summary>
/// <param name="pCode">The section text (its own uses clause is ignored).</param>
/// <param name="pOwnUnit">The unit the section belongs to; never listed.</param>
/// <param name="pResolver">The index; nil = the table only.</param>
/// <param name="pMap">The generator's table; nil = the index only.</param>
/// <param name="pAlsoDeclared">Names declared outside pCode (the unit's other section); nil = none.</param>
/// <returns>Unit names, no duplicates (case-insensitive), never System or pOwnUnit.</returns>
/// <remarks>Symbols are the identifiers the code names (not after a '.', not declared in the code
/// itself, no keyword), plus the type a member access needs in scope (a string helper for `.Trim`,
/// TStrings for `.SQL.Add`, the TFDParam setters, the enumeration helpers of MSCTYPES ...).</remarks>
function OrmNeededUnits(const pCode, pOwnUnit: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap;
  pAlsoDeclared: TDictionary<string, Boolean> = nil): TArray<string>;
var
  Code: string;
  Declared, Seen, Listed: TDictionary<string, Boolean>;
  M: TMatch;
  Ident, U: string;
  Order: TList<TPair<Integer, string>>;
  I: Integer;

  procedure Need(pAt: Integer; const pSymbol: string);
  begin
    U:= UnitOf(pSymbol, pResolver, pMap);
    if (U <> '') and not SameText(U, 'System') and not SameText(U, pOwnUnit) and not Listed.ContainsKey(U) then
    begin
      Listed.Add(U, True);
      Order.Add(TPair<Integer, string>.Create(pAt, U));
    end;
  end;

begin
  Code:= WithoutUses(CodeOnly(pCode));
  Declared:= DeclaredNames(Code);
  Seen:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  Listed:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  Order:= TList<TPair<Integer, string>>.Create;
  try
    for M in TRegEx.Matches(Code, '(?<![\w.&])&?([A-Za-z_]\w*)') do
    begin
      Ident:= M.Groups[1].Value;
      if Seen.ContainsKey(Ident) or Declared.ContainsKey(Ident) or MatchText(Ident, PASCAL_WORDS) or
        ((pAlsoDeclared <> nil) and pAlsoDeclared.ContainsKey(Ident)) then
        Continue;
      Seen.Add(Ident, True);
      Need(M.Index, Ident);
    end;
    for I:= Low(MEMBER_NEEDS) to High(MEMBER_NEEDS) do
    begin
      M:= TRegEx.Match(Code, MEMBER_NEEDS[I][0], [roIgnoreCase]);
      if M.Success then
        Need(M.Index, MEMBER_NEEDS[I][1]);
    end;
    Order.Sort(TComparer<TPair<Integer, string>>.Construct(
      function(const pLeft, pRight: TPair<Integer, string>): Integer
      begin
        Result:= pLeft.Key - pRight.Key;
      end));
    Result:= nil;
    for I:= 0 to Order.Count - 1 do
      Result:= Result + [Order[I].Value];
  finally
    Order.Free;
    Listed.Free;
    Seen.Free;
    Declared.Free;
  end;
end;

type
  { what OrmRefreshUses learns of one section (REV-159 S1): the units it needs, the units it must not lose
    though it may not need them (the unit of a name it may declare itself: `mtError:` in a case reads like a
    field), and whether some identifier it names resolved to no unit (unknown, ambiguous, not indexed) }
  TNeedScan = record
    Need: TArray<string>;
    Keep: TArray<string>;
    Unknown: TArray<string>; { the names no unit answered, the first UNKNOWN_SHOWN of them }
    Unsure: Boolean;
  end;

const
  UNKNOWN_SHOWN = 5;

{ pUnitCode = the whole unit's code (CodeOnly, no uses): a name declared in the other section -- a field the
  interface declares and the implementation uses -- is declared all the same. pListed = the units of both clauses: the
  first word of a listed unit's qualified name (Spring.Container.Common.Inject) is that unit, no unknown name }
function ScanSection(const pCode, pUnitCode, pOwnUnit: string; const pListed: TArray<string>; const pResolver: TOrmUnitResolver;
  pMap: TOrmUnitMap): TNeedScan;
var
  Code, Ident, U, Mapped: string;
  Strong, Colon, Seen: TDictionary<string, Boolean>;
  M: TMatch;

  function NamesListedUnit(pAt: Integer): Boolean;
  begin
    Result:= False;
    for var U1: string in pListed do
      if U1.Contains('.') and (StrLIComp(PChar(Code) + pAt - 1, PChar(U1 + '.'), U1.Length + 1) = 0) then
        Exit(True);
  end;

begin
  Result:= Default(TNeedScan);
  Code:= WithoutUses(CodeOnly(pCode));
  Strong:= DeclaredNames(pUnitCode, {pWithColon=}False);
  Colon:= DeclaredNames(pUnitCode);
  AddConstAndListNames(pUnitCode, {pWithLists=}False, Strong);
  AddConstAndListNames(pUnitCode, {pWithLists=}True, Colon);
  Seen:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  try
    Result.Need:= OrmNeededUnits(pCode, pOwnUnit, pResolver, pMap, Colon);
    for M in TRegEx.Matches(Code, '(?<![\w.&])&?([A-Za-z_]\w*)') do
    begin
      Ident:= M.Groups[1].Value;
      if Seen.ContainsKey(Ident) or Strong.ContainsKey(Ident) or MatchText(Ident, PASCAL_WORDS) or NamesListedUnit(M.Index) then
        Continue;
      Seen.Add(Ident, True);
      U:= UnitOf(Ident, pResolver, pMap);
      if Colon.ContainsKey(Ident) then
      begin
        { a field, a parameter or a case label: never a reason to add, always one to keep }
        if (U <> '') and not MatchText(U, Result.Keep) then
          Result.Keep:= Result.Keep + [U];
      end
      else if (U = '') and not ((pMap <> nil) and pMap.TryGetValue(Ident, Mapped) and (Mapped = '')) then
      begin
        Result.Unsure:= True; { no unit answers: unknown, ambiguous or not indexed }
        if Length(Result.Unknown) < UNKNOWN_SHOWN then
          Result.Unknown:= Result.Unknown + [Ident];
      end;
    end;
  finally
    Seen.Free;
    Colon.Free;
    Strong.Free;
  end;
end;

type
  { where one section's uses clause sits in a unit text (1-based char positions; Start = 0: none) }
  TUsesSpan = record
    Keyword: Integer; { the section keyword's line end (insertion point when there is no clause) }
    Start: Integer;   { the 'uses' word }
    Finish: Integer;  { one past the ';' }
    Units: TArray<string>;
  end;

{ The section keyword line (interface / implementation) and the uses clause right after it. }
function FindUses(const pCode, pKeyword: string; pFrom: Integer): TUsesSpan;
var
  M, U: TMatch;
begin
  Result:= Default(TUsesSpan);
  M:= TRegEx.Match(Copy(pCode, pFrom, MaxInt), '(?im)^[ \t]*' + pKeyword + '\b[^\r\n]*\r?\n');
  if not M.Success then
    Exit;
  Result.Keyword:= pFrom + M.Index - 1 + M.Length;
  U:= TRegEx.Match(Copy(pCode, Result.Keyword, MaxInt), '(?is)\A\s*\buses\b([^;]*);');
  if not U.Success then
    Exit;
  Result.Start:= Result.Keyword + TRegEx.Match(U.Value, '(?i)\buses\b').Index - 1;
  Result.Finish:= Result.Keyword + U.Length;
  for var S: string in U.Groups[1].Value.Split([',']) do
  begin
    { blanks around a dot are legal: `FireDAC.Comp     .Client` is FireDAC.Comp.Client }
    var Listed: string:= TRegEx.Replace(TRegEx.Replace(S, '(?is)\s+in\s+.*', '').Trim, '\s*\.\s*', '.');
    if Listed <> '' then
      Result.Units:= Result.Units + [Listed];
  end;
end;

function UsesText(const pUnits: TArray<string>): string;
var
  I: Integer;
begin
  Result:= 'uses';
  for I:= 0 to High(pUnits) do
    Result:= Result + #13#10'  ' + pUnits[I] + (if I = High(pUnits) then ';' else ',');
end;

{ Replaces (or inserts, or removes) the clause of one span; returns the text. }
function ReplaceClause(const pText: string; const pSpan: TUsesSpan; const pUnits: TArray<string>): string;
begin
  if pSpan.Start > 0 then
  begin
    { an emptied clause takes its line end with it }
    Result:= Copy(pText, 1, pSpan.Start - 1) + (if Length(pUnits) = 0 then
      Copy(pText, pSpan.Finish + (if Copy(pText, pSpan.Finish, 2) = #13#10 then 2 else 0), MaxInt)
      else UsesText(pUnits) + Copy(pText, pSpan.Finish, MaxInt));
  end
  else if Length(pUnits) = 0 then
    Result:= pText
  else
  begin
    { after the keyword line and the (blank) line that follows it, as the generator lays a unit out }
    var At: Integer:= PosEx(#10, pText + #10, pSpan.Keyword) + 1;
    Result:= Copy(pText, 1, At - 1) + UsesText(pUnits) + #13#10#13#10 + Copy(pText, At, MaxInt);
  end;
end;

function UnitName(const pText: string): string;
begin
  Result:= TRegEx.Match(pText, '(?im)^\s*unit\s+([\w.]+)').Groups[1].Value;
end;

function OrmComputeUses(const pText: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap): string;
var
  Code, Own: string;
  Intf, Impl: TUsesSpan;
  IntfUnits, ImplUnits: TArray<string>;
begin
  Own:= UnitName(pText);
  Code:= CodeOnly(pText);
  Intf:= FindUses(Code, 'interface', 1);
  if Intf.Keyword = 0 then
    Exit(pText);
  Impl:= FindUses(Code, 'implementation', Intf.Keyword);
  if Impl.Keyword = 0 then
    Exit(pText);
  IntfUnits:= OrmNeededUnits(Copy(pText, Intf.Keyword, Impl.Keyword - Intf.Keyword), Own, pResolver, pMap);
  ImplUnits:= nil;
  for var U: string in OrmNeededUnits(Copy(pText, Impl.Keyword, MaxInt), Own, pResolver, pMap) do
    if not MatchText(U, IntfUnits) then
      ImplUnits:= ImplUnits + [U];
  { implementation first: its positions lie after the interface clause }
  Result:= ReplaceClause(pText, Impl, ImplUnits);
  Result:= ReplaceClause(Result, Intf, IntfUnits);
end;

{ True when the clause of pSpan holds a compiler directive or a comment, which a rewrite from the parsed
  unit list would lose (REV-159 S2: an IFDEF DEBUG around FastMM4 became an unconditional FastMM4). }
function ClauseHasNonCode(const pText: string; const pSpan: TUsesSpan): Boolean;
begin
  if pSpan.Start = 0 then
    Exit(False);
  var S: string:= Copy(pText, pSpan.Start, pSpan.Finish - pSpan.Start);
  Result:= S.Contains('{') or S.Contains('(*') or S.Contains('//');
end;

function OrmRefreshUses(const pText: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap;
  out pChanges: TArray<string>): string;
var
  Code, Own, AllCode: string;
  Intf, Impl: TUsesSpan;
  ScanIntf, ScanImpl: TNeedScan;
  NewIntf, NewImpl, Keep, IntfChanges, ImplChanges, Notes: TArray<string>;
  Listed: TArray<string>;
  Resolver: TOrmUnitResolver;
  MayRemove: Boolean;
  Why: string;

  { a unit named as a qualifier (`Data.DB.TField`, `MStreams.NewName`) is in use }
  function Qualified(const pUnit: string): Boolean;
  begin
    Result:= TRegEx.IsMatch(AllCode, '(?i)(?<![\w.])' + TRegEx.Escape(pUnit) + '\s*\.');
  end;

  function Refresh(const pOld, pNeed, pOther: TArray<string>; var pLog: TArray<string>): TArray<string>;
  begin
    Result:= nil;
    for var U: string in pOld do
      if MatchText(U, pOther) then
        pLog:= pLog + ['-' + U]
      else if MatchText(U, pNeed) or not MatchText(U, REMOVABLE_UNITS) or SameText(U, NEVER_REMOVED) or
        MatchText(U, Keep) or Qualified(U) then
        Result:= Result + [U]
      else if not MayRemove then
      begin
        { no evidence either way: keep it, and say why it was not removed }
        Result:= Result + [U];
        Notes:= Notes + ['uses ?-' + U + Why];
      end
      else
        pLog:= pLog + ['-' + U];
    for var U: string in pNeed do
      if not MatchText(U, Result) and not MatchText(U, pOther) then
      begin
        Result:= Result + [U];
        pLog:= pLog + ['+' + U];
      end;
  end;

  { the clause's changes into pChanges: made ('uses -X') or, for a clause with non-code, suggested ('uses ?-X') }
  procedure Report(const pLog: TArray<string>; pSuggestOnly: Boolean);
  begin
    for var S: string in pLog do
      pChanges:= pChanges + [(if pSuggestOnly then 'uses ?' else 'uses ') + S];
  end;

begin
  pChanges:= nil;
  Result:= pText;
  Own:= UnitName(pText);
  Code:= CodeOnly(pText);
  Intf:= FindUses(Code, 'interface', 1);
  if Intf.Keyword = 0 then
    Exit;
  Impl:= FindUses(Code, 'implementation', Intf.Keyword);
  if Impl.Keyword = 0 then
    Exit;
  AllCode:= WithoutUses(Code);
  Listed:= Intf.Units + Impl.Units;
  Resolver:= function(const pSymbol: string): string
    begin
      if not (pMap.TryGetValue(pSymbol, Result) and MatchText(Result, Listed)) then
        Result:= pResolver(pSymbol);
    end;
  ScanIntf:= ScanSection(Copy(pText, Intf.Keyword, Impl.Keyword - Intf.Keyword), AllCode, Own, Listed, Resolver, pMap);
  ScanImpl:= ScanSection(Copy(pText, Impl.Keyword, MaxInt), AllCode, Own, Listed, Resolver, pMap);
  { an interface unit serves the implementation too, so one unsure section stops every removal }
  MayRemove:= not ScanIntf.Unsure and not ScanImpl.Unsure;
  Why:= ' (kept: no unit is known for ' + string.Join(', ', ScanIntf.Unknown + ScanImpl.Unknown) + ')';
  Notes:= nil;
  Keep:= ScanIntf.Keep + ScanImpl.Keep;
  IntfChanges:= nil;
  ImplChanges:= nil;
  NewIntf:= Refresh(Intf.Units, ScanIntf.Need, nil, IntfChanges);
  { a clause with directives / comments stays as written: the implementation then sees the old list }
  if ClauseHasNonCode(pText, Intf) then
    NewIntf:= Intf.Units;
  { a unit the interface lists serves the implementation too }
  NewImpl:= Refresh(Impl.Units, ScanImpl.Need, NewIntf, ImplChanges);
  Report(IntfChanges, ClauseHasNonCode(pText, Intf));
  Report(ImplChanges, ClauseHasNonCode(pText, Impl));
  pChanges:= pChanges + Notes;
  if (Length(ImplChanges) > 0) and not ClauseHasNonCode(pText, Impl) then
    Result:= ReplaceClause(Result, Impl, NewImpl);
  if (Length(IntfChanges) > 0) and not ClauseHasNonCode(pText, Intf) then
    Result:= ReplaceClause(Result, Intf, NewIntf);
end;

end.
