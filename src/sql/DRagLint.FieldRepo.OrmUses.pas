unit DRagLint.FieldRepo.OrmUses;

{ v159 ORMGEN2 S6 (owner Q158-ORM-4): the uses clauses of the units the ORM generator writes, computed
  from what each unit names instead of a fixed list per template. A unit is listed when a symbol the
  section names is declared there: the drag-lint index answers first (TOrmUnitResolver over the
  project and library DBs), the generator's own table (TOrmUnitMap) when the index does not know the
  symbol (no DB given, or a unit not indexed yet such as a sibling the same run generates).
  Spec: docs\superpowers\specs\2026-11-29-ormgen-v2-lint-clean-design.md, slice S6. }

interface

uses
  System.Generics.Collections;

const
  /// <summary>v240 ORMGEN24: the prefix of the question 'does an index know this unit?' a TOrmUnitResolver answers
  /// ('@unit:Spring.Container' -> 'Spring.Container' when a unit of that name is indexed, '' otherwise).</summary>
  /// <remarks>OrmRefreshUses removes only a unit the index or the generator's table knows: one nobody indexed may
  /// declare what the unit needs, so it is kept, silently, as before.</remarks>
  ORM_UNIT_QUERY = '@unit:';
  /// <summary>2.6 ORMRESID26: the prefix of the question 'which units declare this name?' a TOrmUnitResolver answers
  /// ('@units:ENotImplemented' -> 'DUnitX.Exceptions,System.SysUtils'; '' = none, or the resolver does not know the question).</summary>
  /// <remarks>OrmRefreshUses asks it for a name more than one unit declares: the unit compiles with the units it lists, so the
  /// name is one of the listed ones among them.</remarks>
  ORM_UNITS_QUERY = '@units:';
  /// <summary>2.20: the prefix of the question 'which units have a helper with this member?' a TOrmUnitResolver answers
  /// ('@helpers:IsDigit' -> 'System.Character'; '' = none, or the resolver does not know the question).</summary>
  ORM_HELPERS_QUERY = '@helpers:';
  /// <summary>2.20: as ORM_HELPERS_QUERY, but '' when a class, a record or an interface has a member of that name too: then the code
  /// need not mean the helper.</summary>
  ORM_ONLY_HELPERS_QUERY = '@onlyhelpers:';
  /// <summary>2.11: the prefix of the question 'in which file is this unit?' a TOrmUnitResolver answers ('@file:uMicObjectBase' ->
  /// its full path; '' = not indexed, the file is gone, or the resolver does not know the question).</summary>
  ORM_UNIT_FILE_QUERY = '@file:';
  /// <summary>2.18: the prefix of the question 'does this unit run code when the program starts or ends?' a TOrmUnitResolver answers
  /// ('@init:uRegisters' -> 'uRegisters' for an initialization or finalization part or a class constructor; '' = none, or unknown).</summary>
  /// <remarks>OrmRefreshUses keeps such a unit and says so, unless the generator's own templates or the runtime libraries bring it along.</remarks>
  ORM_UNIT_START_QUERY = '@init:';

type
  /// <summary>Answers the unit that declares a symbol, from the drag-lint index.</summary>
  /// <param name="pSymbol">A bare identifier the generated code names (type, routine, constant).</param>
  /// <returns>The declaring unit; '' when the index does not know the symbol or more than one unit
  /// declares it (the generator's table decides then).</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DataServiceGen.pas), declaration (DRagLint.FieldRepo.FieldEvents.pas), DRagLint.CLI.Repo.IndexUnitResolver (DRagLint.CLI.Repo.pas), DRagLint.FieldRepo.DataServiceGen.BaseUnitWhere (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.DataServiceGen.PlanGenDataService (DRagLint.FieldRepo.DataServiceGen.pas) (+24 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmUnitResolver = reference to function(const pSymbol: string): string;

  /// <summary>The generator's own symbol -> unit table: the fallback of a TOrmUnitResolver.</summary>
  /// <remarks>
  /// Case-insensitive keys. Built by OrmDefaultUnitMap; the generator adds the per-table
  /// names (Imc&lt;T&gt; -> i&lt;T&gt;, Tmc&lt;T&gt; -> u&lt;T&gt;, enumeration types). The caller owns it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmGen.pas) ?, DRagLint.FieldRepo.OrmGen.PlanUpdateOrm.RepairNumbers (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses (DRagLint.FieldRepo.OrmGen.pas) ?, DRagLint.FieldRepo.OrmGen.TOrmGenerator.UnitMap (DRagLint.FieldRepo.OrmGen.pas) ?, DRagLint.FieldRepo.OrmUses.OrmDefaultUnitMap (DRagLint.FieldRepo.OrmUses.pas) (+10 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.OrmGen, DRagLint.FieldRepo.OrmUses</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmUnitMap = class(TDictionary<string, string>)
  public
    /// <summary>Constructor: creates an empty, case-insensitive table.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.OrmGen.PlanUpdateOrm.RepairNumbers (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmUses.OrmDefaultUnitMap (DRagLint.FieldRepo.OrmUses.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/1</para>
    /// <para>Overrides: System.Generics.Collections.TDictionary.Create</para>
    /// <para>constructor</para>
    /// <para>Directives: reintroduce</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create; reintroduce;
  end;

  /// <summary>One declaration the index returned for a bare name, as OrmPickUnit weighs it.</summary>
  /// <remarks>
  /// Filled by the index reader (DRagLint.CLI.Repo IndexUnitResolver), one per symbol row.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmUses.pas) ?, DRagLint.CLI.Repo.HitsOf (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.IndexUnitResolver (DRagLint.CLI.Repo.pas) ?, DRagLint.FieldRepo.OrmUses.OrmPickUnit (DRagLint.FieldRepo.OrmUses.pas) ?, DRagLint.FieldRepo.OrmUses.OrmPickUnit.Pick (DRagLint.FieldRepo.OrmUses.pas) ?</para>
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
/// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.UnitMap (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmUses.MovedNames (DRagLint.FieldRepo.OrmUses.pas)</para>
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
/// <para>Called from: DRagLint.FieldRepo.OrmBlocks.TBlockWriter.Create (DRagLint.FieldRepo.OrmBlocks.pas), DRagLint.FieldRepo.OrmGen.KnowBaseUnit (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.InsertNewKey (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.LostBinding (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.WithNeededUnits (DRagLint.FieldRepo.OrmGen.pas) (+28 more)</para>
/// <para>Calls: CharInSet, DRagLint.FieldRepo.OrmUses.CodeOnly.Blank, DRagLint.FieldRepo.OrmUses.CodeOnly.BlankTo, PosEx, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: SB.ToString</para>
/// <para>Complexity: 16 (cyclomatic, outer body), 54 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.CodeOnly.Blank"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.CodeOnly.BlankTo"/>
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
function OrmIsCompilerIntrinsic(const pSymbol: string): Boolean;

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
/// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.FinishUses (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.WithNeededUnits (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: Copy, DRagLint.FieldRepo.OrmUses.CodeOnly, DRagLint.FieldRepo.OrmUses.FindUses, DRagLint.FieldRepo.OrmUses.OrmNeededUnits, DRagLint.FieldRepo.OrmUses.ReplaceClause, DRagLint.FieldRepo.OrmUses.UnitName, System.StrUtils.MatchText</para>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.CodeOnly"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.FindUses"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.OrmNeededUnits"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.ReplaceClause"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.UnitName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmComputeUses(const pText: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap): string;

/// <summary>update-orm over an EXISTING unit: drops every unit nothing in the unit needs (v240 ORMGEN24, owner
/// Q3: not only TableTools boilerplate), adds the needed ones it lacks, and keeps every other unit where it is.</summary>
/// <param name="pText">The unit text.</param>
/// <param name="pResolver">The index; must not be nil. Without an index update-orm passes one that knows nothing
/// and a pAddOnly list.</param>
/// <param name="pMap">The generator's table.</param>
/// <param name="pChanges">Receives one 'uses -X' / 'uses +X' entry per unit removed / added, or
/// 'uses ?-X (kept: why)' for a removal it suggests but did not make.</param>
/// <param name="pAddOnly">nil = refresh (remove and add). Otherwise (no index): nothing is removed and no 'uses ?-X'
/// is reported; only a needed unit named here is added (the units the generator's own regions call).</param>
/// <param name="pDrop">2.7: units that are removed in spite of pAddOnly, on the same evidence as with an index.</param>
/// <returns>The unit text; byte-identical when nothing changes.</returns>
/// <remarks>
/// Never removed although no identifier names it: a unit linked for its initialization (FireDAC.Phys*, the FireDAC
/// UI / Stan.Def / Async / Pool units, Vcl.Imaging.*), and System.SysUtils while the unit has statements. 2.18: nor another unit
/// that runs code when the program starts (ORM_UNIT_START_QUERY), reported as 'uses ?-X (kept: ...)'; the units of the generator's
/// table and of the runtime libraries go all the same.
/// Removal needs POSITIVE evidence (REV-159 S1): a unit is removed only when every identifier
/// the unit names resolved to a unit (index or table) -- one unknown name (no index has it, or several units declare
/// it and the clauses list none of them) and nothing is removed, only added. An ambiguous name whose declaring units
/// are partly listed (2.6) keeps every listed one of them and blocks no other removal. A unit named as a
/// qualifier (`Data.DB.TField`) is kept, and so is the unit of a name the code may declare itself
/// (`Name:` is a field, a parameter -- or a case label such as `mtError:`).
/// Existing code compiles with the units it lists (1.71): a symbol the table places in a listed unit stays there
/// whatever the index answers (DWORD, declared by a third-party unit of the project too), and a name either section
/// declares (a field, a property, a constant, a parameter) never adds a unit.
/// A clause holding a compiler directive or a comment (`{$IFDEF}`, `{ }`, `(* *)`, `//`) is edited entry by
/// entry (1.71): a removed unit goes with one comma of its own, every other byte stays, so no comment is lost or
/// moved -- one on the line of a removed unit, or above it, is left as a comment line. An entry is kept and
/// reported as 'uses ?-X (kept: why)' when a comment on its line may belong to another unit, or when it (or its
/// comma) is part of a conditional block; conditional blocks stay byte-identical.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.PlanUpdateOrm.RepairNumbers (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.UpdateRegions (DRagLint.FieldRepo.OrmGen.pas), DRagLint.FieldRepo.OrmGen.TOrmGenerator.WithNeededUnits (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: ClauseHasNonCode, Copy, DRagLint.FieldRepo.OrmUses.CodeOnly, DRagLint.FieldRepo.OrmUses.ConditionalUnits, DRagLint.FieldRepo.OrmUses.FindUses, DRagLint.FieldRepo.OrmUses.MovedNames, DRagLint.FieldRepo.OrmUses.OrmRefreshUses.Refresh, DRagLint.FieldRepo.OrmUses.OrmRefreshUses.Write, DRagLint.FieldRepo.OrmUses.ScanSection, DRagLint.FieldRepo.OrmUses.UnitName (+15 more)</para>
/// <para>Returns: pText</para>
/// <para>Complexity: 14 (cyclomatic, outer body), 174 lines (full implementation)</para>
/// <para>Mutates: pChanges (out)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.CodeOnly"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.ConditionalUnits"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.FindUses"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.MovedNames"/>
/// <seealso cref="DRagLint.FieldRepo.OrmUses.OrmRefreshUses.Refresh"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmRefreshUses(const pText: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap;
  out pChanges: TArray<string>; const pAddOnly: TArray<string> = nil; const pDrop: TArray<string> = nil): string;  // dl:ok default-parameter@a56d -- REVIEWED 2026-12-22 v240 ORMGEN24: nil = the 2.3 behaviour every existing caller (and the v171updateorm tests) relies on; only update-orm without an index passes a list

implementation

uses
  System.SysUtils,
  System.Math,
  System.StrUtils,
  System.Generics.Defaults,
  System.RegularExpressions;

const
  { every symbol the templates name -> its unit (the TableTools / ORM3 runtime layout) }
  DEFAULT_UNITS: array [0 .. 102] of array [0 .. 1] of string = (
    ('Format', 'System.SysUtils'), ('Exception', 'System.SysUtils'), ('Trim', 'System.SysUtils'),
    { 2.11: the key of a client service as text }
    ('FormatDateTime', 'System.SysUtils'), ('FloatToStr', 'System.SysUtils'), ('BoolToStr', 'System.SysUtils'),
    ('TFormatSettings', 'System.SysUtils'), ('BcdToStr', 'Data.FmtBcd'), ('THash', 'System.Hash'),
    ('SQLTimeStampOffsetToStr', 'Data.SqlTimSt'),
    { 2.3 ORMN15: region 5 refuses a nil interface }
    ('EConvertError', 'System.SysUtils'),
    ('SysErrorMessage', 'System.SysUtils'), ('TEncoding', 'System.SysUtils'), ('TBytes', 'System.SysUtils'),
    ('StrToDate', 'System.SysUtils'), ('StrToTime', 'System.SysUtils'), ('StrToDateTime', 'System.SysUtils'),
    ('FormatSettings', 'System.SysUtils'), ('IntToStr', 'System.SysUtils'), ('Now', 'System.SysUtils'),
    ('Date', 'System.SysUtils'), ('Time', 'System.SysUtils'), ('EncodeDate', 'System.SysUtils'),
    { 2.5 ORMDEFTS25: region 3 writes a time default as EncodeTime }
    ('EncodeTime', 'System.SysUtils'),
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
    ('dtWideString', 'FireDAC.Stan.Intf'), ('dtWideMemo', 'FireDAC.Stan.Intf'),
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
    ('IntegerToBcd', 'Data.FmtBcd'), ('VarFMTBcdCreate', 'Data.FmtBcd'), ('DateTimeToSQLTimeStamp', 'Data.SqlTimSt'),
    { v166 ORMGEN6: the region 10 / 11 stream helpers (generated once, beside the units) }
    ('StreamOut', 'uMicStreamFields'), ('StreamIn', 'uMicStreamFields'),
    { 1.66 ORMT2-A: the Binary object format of regions 18 / 19 }
    ('TMicBinaryWriter', 'uMicBinaryStream'), ('TMicBinaryReader', 'uMicBinaryStream'),
    { 2.5 ORMENUMTYPED25: the member check of an explicit-ordinal enumeration (regions 19 / 8) }
    ('EMicStreamError', 'uMicBinaryStream'),
    { 2.14: the class with List and Delete }
    ('TMicServerListService', 'uMicServerListService'), ('IListDataService', 'uMicServerListService'), ('TEnumerable', 'System.Generics.Collections'),
    ('EDatabaseError', 'Data.DB'), ('TDataSet', 'Data.DB'), ('TFunc', 'System.SysUtils'));

  { a member access whose type (helper, inline setter) must be in scope although no identifier names it }
  MEMBER_NEEDS: array [0 .. 11] of array [0 .. 1] of string = (
    ('\.(Trim|TrimLeft|TrimRight|Replace|ToUpper|ToLower|Contains|StartsWith|EndsWith|Split|Substring|IndexOf|PadLeft|PadRight|IsEmpty|ToInteger)\b', 'TStringHelper'),
    ('\.(SQL|CommandText)\.(Add|Clear|Text)\b', 'TStrings'),
    ('\.Params\s*\[', 'TFDParams'),
    ('\.Params\s*\[', 'TCollection'),
    ('\.ParamByName\s*\(', 'TFDParam'),
    ('\.AsSQLTimeStamp\b', 'TSQLTimeStamp'),
    ('\.AsFMTBCD\b', 'TBcd'),
    ('\.Define\.Rows\b', 'TFDDatSRow'),
    ('\.(ToByte|FromByte|FromInteger)\b', '@enum-helper'),
    ('\.Text\s*:?=', 'TStrings'),
    { 2.14: inline, so the compiler has hint H2443 when its unit is not used }
    ('\bF?QryLoad\.IsEmpty\b', 'TDataSet'),
    { TList alone is a class of System.Classes too, so the name has no unit in the table }
    ('\bTList<', 'TEnumerable'));

  { v240 ORMGEN24 (owner Q3, 2026-12-22): OrmRefreshUses removes EVERY unit nothing in the unit needs (the 2.3 list of
    TableTools units is retired), except a unit linked for its initialization alone: these name prefixes register a
    driver, a dialog or a graphic format, so no identifier ever names them (the side-effect units of unused-unit-in-uses) }
  SIDE_EFFECT_PREFIXES: array [0 .. 8] of string = ('FireDAC.Phys', 'FireDAC.VCLUI.', 'FireDAC.ConsoleUI.', 'FireDAC.FMXUI.',
    'FireDAC.Comp.UI', 'FireDAC.Stan.Def', 'FireDAC.Stan.Async', 'FireDAC.Stan.Pool', 'Vcl.Imaging.');

  { 2.18: the libraries every generated unit is built on; the program has their units whatever this unit lists }
  RUNTIME_PREFIXES: array [0 .. 5] of string = ('System.', 'Winapi.', 'Vcl.', 'Data.', 'FireDAC.', 'Spring.');

  PASCAL_WORDS: array [0 .. 96] of string = ('and', 'array', 'as', 'asm', 'begin', 'case', 'class', 'const',
    'constructor', 'destructor', 'dispinterface', 'div', 'do', 'downto', 'else', 'end', 'except', 'exports',
    'file', 'finalization', 'finally', 'for', 'function', 'goto', 'if', 'implementation', 'in', 'inherited',
    'initialization', 'inline', 'interface', 'is', 'label', 'library', 'mod', 'nil', 'not', 'object', 'of', 'on', 'or',
    'out', 'packed', 'procedure', 'program', 'property', 'raise', 'record', 'repeat', 'resourcestring', 'set',
    'shl', 'shr', 'string', 'then', 'threadvar', 'to', 'try', 'type', 'unit', 'until', 'uses', 'var', 'while',
    'with', 'xor', 'abstract', 'override', 'overload', 'reintroduce', 'virtual', 'dynamic', 'private',
    'protected', 'public', 'published', 'strict', 'static', 'read', 'write', 'default', 'stored', 'result',
    'self', 'true', 'false', 'exit', 'length', 'low', 'high', 'ord', 'inc', 'dec', 'move',
    { 2.6 ORMRESID26: a class / record helper, a hint directive, reference to procedure }
    'helper', 'deprecated', 'reference');

  { members of the base classes the generated units derive from (TMicObjectBase, TMicServerDataService,
    TMicClientDataService): a generated unit names them unqualified, they are never a unit's symbol -- without this
    the index found Log in FMX.Types and listed it (measured on the fixture, v159 ORMGEN2) }
  BASE_MEMBERS: array [0 .. 61] of string = ('Log', 'DeleteByKey', 'RequestNextID', 'KeyError', 'KeyPayload', 'KeyText',
    'CheckKeys', 'NextID', 'Load', 'Save', 'Connected', 'Finish', 'Failed', 'Send', 'ReportReply', 'ReadReply', 'ObjectPayload',
    'FQryLoad', 'FQrySave', 'FCmdNextID', 'ThreadStorage', 'GetThreadStorage', 'SetThreadStorage', 'Modified', 'FModified',
    'GetModified', 'SetModified', 'Initialize', 'Reader', 'Writer', 'Assign', 'AssignTo', 'PrepareLoadSql', 'PrepareSaveSql',
    'LoadKeys', 'ReadRow', 'SaveKeys', 'WriteParams', 'NewRow',
    { inherited TObject / TComponent members and the System types: never a unit of their own }
    'Create', 'Destroy', 'Free', 'Owner', 'Integer', 'Int64', 'Boolean', 'Byte', 'SmallInt', 'Word', 'Cardinal', 'Double',
    'Single', 'Char', 'TObject', 'TInterfacedObject', 'TGUID', 'IInterface', 'Default', 'SizeOf', 'Assigned', 'Copy', 'SetLength');

  { a unit that hand-written code reaches by member syntax only (string helpers) }
  NEVER_REMOVED = 'System.SysUtils';

  { v160 ORMGEN3 item 9: names the compiler knows without a unit (OrmIsCompilerIntrinsic) }
  COMPILER_INTRINSICS: array [0 .. 93] of string = ('Integer', 'Cardinal', 'ShortInt', 'SmallInt', 'LongInt',
    'Int64', 'Byte', 'Word', 'LongWord', 'UInt64', 'NativeInt', 'NativeUInt', 'FixedInt', 'FixedUInt', 'Int8', 'Int16',
    'Int32', 'UInt8', 'UInt16', 'UInt32', 'Boolean', 'ByteBool', 'WordBool', 'LongBool', 'Char', 'AnsiChar', 'WideChar',
    'string', 'AnsiString', 'WideString', 'UnicodeString', 'ShortString', 'RawByteString', 'Pointer', 'PChar',
    'PAnsiChar', 'PWideChar', 'Real', 'Real48', 'Single', 'Double', 'Extended', 'Currency', 'Comp', 'Variant',
    'OleVariant', 'Abs', 'Addr', 'Assert', 'Assigned', 'Break', 'Chr', 'Concat', 'Continue', 'Copy', 'Dec', 'Default',
    'Delete', 'Dispose', 'Exclude', 'Exit', 'FillChar', 'Finalize', 'GetTypeKind', 'Halt', 'HasWeakRef', 'Hi', 'High',
    'Inc', 'Include', 'Initialize', 'Insert', 'IsManagedType', 'Length', 'Lo', 'Low', 'New', 'Odd', 'Ord', 'Pred', 'Ptr',
    'Round', 'SetLength', 'SetString', 'SizeOf', 'Slice', 'Sqr', 'Str', 'Succ', 'Swap', 'Trunc', 'TypeInfo', 'TypeOf', 'Val');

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

  { up to the next pEnd behind the pStart characters of the opening, plus pMore; to the end of the text when there is none. 2.9: searched
    in pText itself; a copy of the whole text per comment made update-orm need minutes for a wide table }
  procedure BlankTo(const pEnd: string; pMore: Integer; pStart: Integer = 1);
  begin
    var Found: Integer:= PosEx(pEnd, pText, I + pStart);
    Blank(if Found = 0 then N else Found + pMore);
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
        BlankTo(#10, -1)
      else if C = '{' then
        BlankTo('}', 0)
      else if (C = '(') and (I < N) and (pText[I + 1] = '*') then
        BlankTo('*)', 1, 2)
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
  { 2.6 ORMRESID26: the other type forms; an alias (TX = TY;) only under a type-like name, as the last line of a condition
    (`or Foo = Bar;`) looks the same }
  for M in TRegEx.Matches(pCode, '(?im)^\s*(?:type\s+)?([A-Za-z_]\w*)\s*(?:<[^>]*>)?\s*=\s*(?:packed\b|array\b|set\s+of\b|\^|reference\s+to\b|procedure\b|function\b)') do
    Result.AddOrSetValue(M.Groups[1].Value, True);
  for M in TRegEx.Matches(pCode, '(?m)^\s*(?:[Tt][Yy][Pp][Ee]\s+)?([TIEP][A-Z]\w*)\s*(?:<[^>]*>)?\s*=\s*[A-Za-z_][\w.]*\s*(?:<[^;()]*>)?\s*;') do
    Result.AddOrSetValue(M.Groups[1].Value, True);
  for M in TRegEx.Matches(pCode, '(?i)\bvar\s+([A-Za-z_]\w*)') do
    Result.AddOrSetValue(M.Groups[1].Value, True);
end;

{ 1.71 UPDATEORM: adds what DeclaredNames does not see: the constants of a const section, the values of an enumeration
  (2.6), and (pWithLists) every name of an A, B: T list but the last. Only ScanSection asks: a wrong name here keeps a unit, it never removes one it knows. }
procedure AddConstAndListNames(const pCode: string; pWithLists: Boolean; pNames: TDictionary<string, Boolean>);
const
  CONST_DECL = '([A-Za-z_]\w*)\s*(?::[^=;()]+)?=[^;]*;';
var
  M, N: TMatch;
begin
  for M in TRegEx.Matches(pCode, '(?i)\bconst\s+(?:' + CONST_DECL + '\s*)+') do
    for N in TRegEx.Matches(M.Value.Substring('const'.Length), '(?i)\s*' + CONST_DECL) do
      pNames.AddOrSetValue(N.Groups[1].Value, True);
  { T = (vA, vB = 2, vC); }
  for M in TRegEx.Matches(pCode, '(?m)^\s*(?:[Tt][Yy][Pp][Ee]\s+)?[A-Za-z_]\w*\s*=\s*\(([\w\s=$]+(?:,[\w\s=$]+)+)\)\s*;') do
    for var Value: string in M.Groups[1].Value.Split([',']) do
      pNames.AddOrSetValue(Value.Split(['='])[0].Trim, True);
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
  Ident: string;
  Order: TList<TPair<Integer, string>>;
  I: Integer;

  procedure AddUnit(pAt: Integer; const pUnit: string);
  begin
    if (pUnit <> '') and not SameText(pUnit, 'System') and not SameText(pUnit, pOwnUnit) and not Listed.ContainsKey(pUnit) then
    begin
      Listed.Add(pUnit, True);
      Order.Add(TPair<Integer, string>.Create(pAt, pUnit));
    end;
  end;

  procedure Need(pAt: Integer; const pSymbol: string);
  begin
    AddUnit(pAt, UnitOf(pSymbol, pResolver, pMap));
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
    { 2.9: a unit named before the symbol (System.Classes.TStream, where a column hides the name) }
    if Assigned(pMap) then
    begin
      var Known: TArray<string>:= pMap.Values.ToArray;
      for M in TRegEx.Matches(Code, '(?<![\w.&])(\w+(?:\.\w+)*)\.\w') do
        if MatchText(M.Groups[1].Value, Known) then
          AddUnit(M.Index, M.Groups[1].Value);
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
    for var Item in Order do
      Result:= Result + [Item.Value];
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

  { 2.6 ORMRESID26: the listed units among those that declare a name; nil = none }
  function ListedDeclarers(const pName: string): TArray<string>;
  begin
    Result:= nil;
    for var U1: string in pResolver(ORM_UNITS_QUERY + pName).Split([',']) do
      if MatchText(U1, pListed) then
        Result:= Result + [U1];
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
      else if MatchText(U, pListed) then
      begin
        { another listed unit may be the one the name is bound to; with one declarer the unit may still move to the
          implementation clause }
        var Several: TArray<string>:= ListedDeclarers(Ident);
        if Length(Several) > 1 then
          Result.Keep:= Result.Keep + Several;
      end
      else if (U = '') and not ((pMap <> nil) and pMap.TryGetValue(Ident, Mapped) and (Mapped = '')) then
      begin
        var Declarers: TArray<string>:= ListedDeclarers(Ident);
        if Declarers <> nil then
        begin
          Result.Keep:= Result.Keep + Declarers;
          Continue;
        end;
        Result.Unsure:= True; { no unit answers: unknown, ambiguous among units not listed, or not indexed }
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
    { after the keyword line and the blank line that follows it, as the generator lays a unit out; 2.10: without a blank line
      right after the keyword (it stood behind the first declaration) }
    var At: Integer:= PosEx(#10, pText + #10, pSpan.Keyword) + 1;
    if Copy(pText, pSpan.Keyword, At - pSpan.Keyword).Trim <> '' then
      At:= pSpan.Keyword;
    Result:= Copy(pText, 1, At - 1) + UsesText(pUnits) + #13#10#13#10 + Copy(pText, At, MaxInt);
  end;
end;

function UnitName(const pText: string): string;
begin
  { v240 ORMGEN24: a text without a unit header (a region fragment) has no name, not an exception }
  var M: TMatch:= TRegEx.Match(pText, '(?im)^\s*unit\s+([\w.]+)');
  Result:= if M.Success then M.Groups[1].Value else '';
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
  unit list would lose (REV-159 S2: an IFDEF DEBUG around FastMM4 became an unconditional FastMM4): EditClause then. }
function ClauseHasNonCode(const pText: string; const pSpan: TUsesSpan): Boolean;
begin
  if pSpan.Start = 0 then
    Exit(False);
  var S: string:= Copy(pText, pSpan.Start, pSpan.Finish - pSpan.Start);
  Result:= S.Contains('{') or S.Contains('(*') or S.Contains('//');
end;

const
  KEPT_COMMENT = ' (kept: a comment on its line may belong to another unit)';
  KEPT_CONDITIONAL = ' (kept: part of a conditional block or its comma is)';

type
  { one unit of a uses clause; positions are 1-based in the clause text (from the word uses to the semicolon) }
  TUsesEntry = record
    Name: string;         { blanks around the dots removed }
    First, Last: Integer;
    CommaBefore, CommaAfter: Integer; { the commas that go with the entry; 0 = none, or a directive lies between }
    Conditional: Boolean; { inside an IFDEF block }
    Locked: Boolean;      { a comment, a directive or a path inside the entry: never removed }
  end;

  { one comment of a clause (a compiler directive is none), both ends inclusive }
  TClauseComment = record
    First, Last: Integer;
  end;

{ The units and the comments of a clause; pDirectives = it holds a compiler directive. }
function ParseClause(const pClause: string; out pComments: TArray<TClauseComment>; out pDirectives: Boolean): TArray<TUsesEntry>;
const
  TOKENS = '(?s)(\{\$[^}]*\}|\(\*\$.*?\*\))|(\{[^}]*\}|\(\*.*?\*\)|//[^\r\n]*)|(''[^'']*'')|([,;])|([\w.&]+)';
  G_DIRECTIVE = 1;
  G_COMMENT = 2;
  G_PATH = 3;
  G_SEPARATOR = 4;
  G_WORD = 5;
var
  M: TMatch;
  Cur: TUsesEntry;
  Comment: TClauseComment;
  Depth, Comma: Integer;
  Interrupted, Cut: Boolean; { since the last word of Cur: a comment or a directive / a directive }

  function Has(pGroup: Integer): Boolean;
  begin
    Result:= (M.Groups.Count > pGroup) and (M.Groups[pGroup].Length > 0); { Success is True for a group that took no part }
  end;

begin
  Result:= nil;
  pComments:= nil;
  pDirectives:= False;
  Cur:= Default(TUsesEntry);
  Depth:= 0;
  Comma:= 0;
  Interrupted:= False;
  Cut:= False;
  for M in TRegEx.Matches(pClause, TOKENS) do
    if Has(G_DIRECTIVE) then
    begin
      pDirectives:= True;
      Interrupted:= True;
      Cut:= True;
      Comma:= 0;
      if TRegEx.IsMatch(M.Value, '(?i)^(?:\{|\(\*)\$\s*(?:IF|IFDEF|IFNDEF|IFOPT)\b') then
        Inc(Depth)
      else if TRegEx.IsMatch(M.Value, '(?i)^(?:\{|\(\*)\$\s*(?:ENDIF|IFEND)\b') then
        Dec(Depth);
    end
    else if Has(G_COMMENT) then
    begin
      Interrupted:= True;
      Comment.First:= M.Index;
      Comment.Last:= M.Index + M.Length - 1;
      pComments:= pComments + [Comment];
    end
    else if Has(G_PATH) then
      Cur.Locked:= True
    else if Has(G_SEPARATOR) then
    begin
      if (Cur.First > 0) and (M.Value = ',') and (Depth = 0) and not Cut then
        Cur.CommaAfter:= M.Index;
      if Cur.First > 0 then
        Result:= Result + [Cur];
      Cur:= Default(TUsesEntry);
      Comma:= if (M.Value = ',') and (Depth = 0) then M.Index else 0;
    end
    else if Has(G_WORD) and (M.Index > 1) then { the word at 1 is uses itself }
    begin
      if Cur.First = 0 then
      begin
        Cur.First:= M.Index;
        Cur.CommaBefore:= Comma;
        Cur.Conditional:= Depth > 0;
      end
      else if Interrupted or SameText(M.Value, 'in') then
        Cur.Locked:= True;
      if not Cur.Locked then
        Cur.Name:= Cur.Name + M.Value;
      Cur.Last:= M.Index + M.Length - 1;
      Interrupted:= False;
      Cut:= False;
    end;
end;

{ Deletes pLen characters of pText at pAt and tidies that line only: a line left blank goes, blanks left at either end go. }
procedure CutCode(var pText: string; pAt, pLen: Integer);
var
  LineStart, LineEnd: Integer;
  Left, Right: string;
begin
  Delete(pText, pAt, pLen);
  LineStart:= pAt;
  while (LineStart > 1) and (pText[LineStart - 1] <> #10) do
    Dec(LineStart);
  LineEnd:= pAt;
  while (LineEnd <= Length(pText)) and not CharInSet(pText[LineEnd], [#13, #10]) do
    Inc(LineEnd);
  Left:= Copy(pText, LineStart, pAt - LineStart);
  Right:= Copy(pText, pAt, LineEnd - pAt);
  if Right.Trim = '' then
    Right:= '';
  if (Left.Trim = '') or CharInSet(Left[Length(Left)], [' ', #9]) then
    Right:= Right.TrimLeft;
  if Right = '' then
    Left:= Left.TrimRight;
  if Left + Right = '' then
  begin
    { the line end goes with the line: its own, or the one before it at the end of the text }
    if LineEnd <= Length(pText) then
      Inc(LineEnd, if Copy(pText, LineEnd, 2) = #13#10 then 2 else 1)
    else if LineStart > 1 then
      Dec(LineStart, if Copy(pText, LineStart - 2, 2) = #13#10 then 2 else 1);
  end;
  pText:= Copy(pText, 1, LineStart - 1) + Left + Right + Copy(pText, LineEnd, MaxInt);
end;

{ Cuts one entry and the comma that goes with it: the one on its own line first, then the one before it. }
procedure CutEntry(var pClause: string; const pEntry: TUsesEntry);
var
  Comma: Integer;

  function OnItsLine(pComma: Integer): Boolean;
  begin
    Result:= (pComma > 0) and
      not Copy(pClause, Min(pComma, pEntry.First), Abs(pComma - pEntry.First)).Contains(#10);
  end;

begin
  Comma:= if OnItsLine(pEntry.CommaBefore) then pEntry.CommaBefore else if OnItsLine(pEntry.CommaAfter) then pEntry.CommaAfter
    else if pEntry.CommaBefore > 0 then pEntry.CommaBefore else pEntry.CommaAfter;
  { the later position first: the earlier one still holds }
  if Comma > pEntry.First then
    CutCode(pClause, Comma, 1);
  CutCode(pClause, pEntry.First, pEntry.Last - pEntry.First + 1);
  if (Comma > 0) and (Comma < pEntry.First) then
    CutCode(pClause, Comma, 1);
end;

{ Adds a unit behind the last one: on a line of its own in front of a semicolon that stands alone, else behind a comma. }
procedure AppendUnit(var pClause: string; const pUnit: string);
var
  LineStart: Integer;
  Indent: string;
begin
  LineStart:= Length(pClause); { the semicolon }
  while (LineStart > 1) and (pClause[LineStart - 1] <> #10) do
    Dec(LineStart);
  Indent:= Copy(pClause, LineStart, Length(pClause) - LineStart);
  if Indent.Trim = '' then
    Insert((if Indent = '' then '  ' else Indent) + ', ' + pUnit + #13#10, pClause, LineStart)
  else
    pClause:= Copy(pClause, 1, Length(pClause) - 1) + ','#13#10'  ' + pUnit + ';';
end;

{ The entries of pRemove a clause must keep, as Name + reason: a conditional block or a path holds them, or a comment on
  their line is shared with a unit that stays (which may be one kept here: repeated until nothing changes). }
function EntriesToKeep(const pClause: string; const pRemove: TArray<string>): TArray<TPair<string, string>>;
var
  Entries: TArray<TUsesEntry>;
  Comments: TArray<TClauseComment>;
  Directives, Again: Boolean;
  Kept: TArray<string>;

  function LineOf(pAt: Integer): Integer;
  begin
    Result:= Copy(pClause, 1, pAt).CountChar(#10);
  end;

  function Goes(const pEntry: TUsesEntry): Boolean;
  begin
    Result:= MatchText(pEntry.Name, pRemove) and not MatchText(pEntry.Name, Kept);
  end;

  function SharesAComment(const pEntry: TUsesEntry): Boolean;
  begin
    Result:= False;
    for var C: TClauseComment in Comments do
      if InRange(LineOf(pEntry.First), LineOf(C.First), LineOf(C.Last)) then
        for var Other: TUsesEntry in Entries do
          if not Goes(Other) and InRange(LineOf(Other.First), LineOf(C.First), LineOf(C.Last)) then
            Exit(True);
  end;

  { the only entry of a clause without directives needs no comma: the clause goes with it }
  function NoCommaOfItsOwn(const pEntry: TUsesEntry): Boolean;
  begin
    Result:= (pEntry.CommaBefore = 0) and (pEntry.CommaAfter = 0) and (Directives or (Length(Entries) > 1));
  end;

  procedure Keep(const pName, pWhy: string);
  begin
    Kept:= Kept + [pName];
    Result:= Result + [TPair<string, string>.Create(pName, pWhy)];
    Again:= True;
  end;

begin
  Result:= nil;
  Kept:= nil;
  Entries:= ParseClause(pClause, Comments, Directives);
  repeat
    Again:= False;
    for var E: TUsesEntry in Entries do
      if Goes(E) then
        if E.Conditional or E.Locked or NoCommaOfItsOwn(E) then
          Keep(E.Name, KEPT_CONDITIONAL)
        else if SharesAComment(E) then
          Keep(E.Name, KEPT_COMMENT);
  until not Again;
end;

{ A clause with comments or directives, edited entry by entry (1.71 UPDATEORM; the rules: OrmRefreshUses remarks).
  pRemove = the units to remove, none of them in EntriesToKeep. A clause left without a unit leaves only its comments. }
function EditClause(const pClause: string; const pRemove, pAdd: TArray<string>): string;
var
  Entries: TArray<TUsesEntry>;
  Comments: TArray<TClauseComment>;
  Directives, Found: Boolean;
begin
  Result:= pClause;
  for var U: string in pAdd do
    AppendUnit(Result, U);
  repeat
    Found:= False;
    Entries:= ParseClause(Result, Comments, Directives);
    for var E: TUsesEntry in Entries do
      if MatchText(E.Name, pRemove) and ((E.CommaBefore > 0) or (E.CommaAfter > 0)) then
      begin
        CutEntry(Result, E);
        Found:= True;
        Break; { every position moved }
      end;
  until not Found;
  if (Length(Entries) = 1) and not Directives and MatchText(Entries[0].Name, pRemove) then
  begin
    CutCode(Result, Length(Result), 1);
    CutEntry(Result, Entries[0]);
    CutCode(Result, 1, 'uses'.Length);
  end;
end;

{ the units a clause lists only inside a conditional block }
function ConditionalUnits(const pText: string; const pSpan: TUsesSpan): TArray<string>;
var
  Comments: TArray<TClauseComment>;
  Directives: Boolean;
begin
  Result:= nil;
  if pSpan.Start > 0 then
    for var E: TUsesEntry in ParseClause(Copy(pText, pSpan.Start, pSpan.Finish - pSpan.Start), Comments, Directives) do
      if E.Conditional then
        Result:= Result + [E.Name];
end;

{ 2.7 ORMBIN27: the names the default table places in a unit of pDrop and pMap in another one: they are that one's, also when the
  old unit is listed and declares them }
function MovedNames(pMap: TOrmUnitMap; const pDrop: TArray<string>): TArray<string>;
var
  Target: string;
begin
  Result:= nil;
  if pDrop = nil then
    Exit;
  var Defaults: TOrmUnitMap:= OrmDefaultUnitMap;
  try
    for var Pair: TPair<string, string> in Defaults do
      if MatchText(Pair.Value, pDrop) and pMap.TryGetValue(Pair.Key, Target) and not MatchText(Target, pDrop) then
        Result:= Result + [Pair.Key];
  finally
    Defaults.Free;
  end;
end;

function OrmRefreshUses(const pText: string; const pResolver: TOrmUnitResolver; pMap: TOrmUnitMap;
  out pChanges: TArray<string>; const pAddOnly, pDrop: TArray<string>): string;
var
  Code, Own, AllCode: string;
  Intf, Impl: TUsesSpan;
  ScanIntf, ScanImpl: TNeedScan;
  NewIntf, NewImpl, Keep, IntfChanges, ImplChanges, IntfReport, ImplReport, Notes: TArray<string>;
  Listed, IntfSometimes, Moved: TArray<string>;
  Resolver: TOrmUnitResolver;
  MayRemove: Boolean;
  Why: string;

  { a unit named as a qualifier (`Data.DB.TField`, `MStreams.NewName`) is in use }
  function Qualified(const pUnit: string): Boolean;
  begin
    Result:= TRegEx.IsMatch(AllCode, '(?i)(?<![\w.])' + TRegEx.Escape(pUnit) + '\s*\.');
  end;

  { v240 ORMGEN24: never removed though no identifier names it -- a unit linked for its initialization, and
    System.SysUtils while the unit has statements (string helpers are reached by member syntax) }
  function KeptAnyway(const pUnit: string): Boolean;
  begin
    for var P: string in SIDE_EFFECT_PREFIXES do
    begin
      if pUnit.StartsWith(P, True) then
        Exit(True);
    end;
    Result:= SameText(pUnit, NEVER_REMOVED) and TRegEx.IsMatch(AllCode, '(?i)\b(begin|initialization)\b');
  end;

  function InTable(const pUnit: string): Boolean;
  begin
    Result:= False;
    if Assigned(pMap) then
    begin
      for var V: string in pMap.Values do
      begin
        if SameText(V, pUnit) then
          Exit(True);
      end;
    end;
  end;

  { v240 ORMGEN24: a unit the generator's table names or an index knows (ORM_UNIT_QUERY); only such a unit is removed }
  function UnitKnown(const pUnit: string): Boolean;
  begin
    Result:= InTable(pUnit) or (pResolver(ORM_UNIT_QUERY + pUnit) <> '');
  end;

  { 2.18: a unit somebody may have listed for the code it runs at the start of the program }
  function RunsAtStart(const pUnit: string): Boolean;
  begin
    for var P: string in RUNTIME_PREFIXES do
    begin
      if (pUnit + '.').StartsWith(P, True) then { 'Spring' itself too }
        Exit(False);
    end;
    Result:= not InTable(pUnit) and (pResolver(ORM_UNIT_START_QUERY + pUnit) <> '');
  end;

  { kept whatever the evidence: no removal at all (no index), needed, linked for its initialization, a name the unit may
    declare itself, named as a qualifier, or a unit nobody indexed }
  function MustKeep(const pUnit: string; const pNeed: TArray<string>): Boolean;
  begin
    Result:= ((Length(pAddOnly) > 0) and not MatchText(pUnit, pDrop)) or MatchText(pUnit, pNeed) or KeptAnyway(pUnit) or MatchText(pUnit, Keep);
    Result:= Result or Qualified(pUnit) or not UnitKnown(pUnit);
  end;

  function Refresh(const pOld, pNeed, pOther: TArray<string>; var pLog: TArray<string>): TArray<string>;
  begin
    Result:= nil;
    for var U: string in pOld do
      if MatchText(U, pOther) and not MatchText(U, IntfSometimes) then
        pLog:= pLog + ['-' + U]
      else if MustKeep(U, pNeed) then
        Result:= Result + [U]
      else if not MayRemove then
      begin
        { no evidence either way: keep it, and say why it was not removed }
        Result:= Result + [U];
        Notes:= Notes + ['uses ?-' + U + Why];
      end
      else if RunsAtStart(U) then
      begin
        Result:= Result + [U];
        Notes:= Notes + ['uses ?-' + U + ' (kept: it runs code when the program starts)'];
      end
      else
        pLog:= pLog + ['-' + U];
    for var U: string in pNeed do
    begin
      if ((Length(pAddOnly) = 0) or MatchText(U, pAddOnly)) and not MatchText(U, Result) and not MatchText(U, pOther) then
      begin
        Result:= Result + [U];
        pLog:= pLog + ['+' + U];
      end;
    end;
  end;

  { Writes the new clause of pSpan into Result and its changes into pReport ('uses -X', 'uses +X'). A clause with comments
    or directives is edited entry by entry; what must stay goes back into pNew and is reported ('uses ?-X (kept: why)'). }
  procedure Write(const pSpan: TUsesSpan; const pLog: TArray<string>; var pNew, pReport: TArray<string>);
  var
    Remove, Add: TArray<string>;
    Clause: string;
  begin
    pReport:= nil;
    if pLog = nil then
      Exit;
    if not ClauseHasNonCode(Result, pSpan) then
    begin
      for var S: string in pLog do
        pReport:= pReport + ['uses ' + S];
      Result:= ReplaceClause(Result, pSpan, pNew);
      Exit;
    end;
    for var S: string in pLog do
      if S.StartsWith('-') then
        Remove:= Remove + [S.Substring(1)]
      else
        Add:= Add + [S.Substring(1)];
    Clause:= Copy(Result, pSpan.Start, pSpan.Finish - pSpan.Start);
    var Why: TDictionary<string, string>:= TDictionary<string, string>.Create(EntriesToKeep(Clause, Remove), TIStringComparer.Ordinal);
    try
      Remove:= nil;
      for var S: string in pLog do
        if S.StartsWith('-') and Why.ContainsKey(S.Substring(1)) then
        begin
          pReport:= pReport + ['uses ?' + S + Why[S.Substring(1)]];
          pNew:= pNew + [S.Substring(1)];
        end
        else
        begin
          pReport:= pReport + ['uses ' + S];
          if S.StartsWith('-') then
            Remove:= Remove + [S.Substring(1)];
        end;
    finally
      Why.Free;
    end;
    Result:= Copy(Result, 1, pSpan.Start - 1) + EditClause(Clause, Remove, Add) + Copy(Result, pSpan.Finish, MaxInt);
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
  Moved:= MovedNames(pMap, pDrop);
  Resolver:= function(const pSymbol: string): string
    begin
      if MatchText(pSymbol.Replace(ORM_UNITS_QUERY, ''), Moved) then
        Exit(pMap[pSymbol.Replace(ORM_UNITS_QUERY, '')]);
      if pMap.TryGetValue(pSymbol, Result) and MatchText(Result, Listed) then
        Exit;
      Result:= pResolver(pSymbol);
      if (Result = '') or pSymbol.StartsWith('@') or SameText(Result, 'System') or SameText(Result, Own) or MatchText(Result, Listed) then
        Exit;
      { 2.6 ORMRESID26: a listed unit declares the name too: the code compiles with that one, a unit added after it would win }
      for var Declarer: string in pResolver(ORM_UNITS_QUERY + pSymbol).Split([',']) do
        if MatchText(Declarer, Listed) then
          Result:= Declarer;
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
  IntfSometimes:= nil;
  NewIntf:= Refresh(Intf.Units, ScanIntf.Need, nil, IntfChanges);
  IntfSometimes:= ConditionalUnits(pText, Intf);
  { the implementation sees the interface clause as it will be, so that one is written first and moves the other }
  Write(Intf, IntfChanges, NewIntf, IntfReport);
  Inc(Impl.Keyword, Length(Result) - Length(pText));
  if Impl.Start > 0 then
  begin
    Inc(Impl.Start, Length(Result) - Length(pText));
    Inc(Impl.Finish, Length(Result) - Length(pText));
  end;
  { a unit the interface lists serves the implementation too, but not one it lists only inside a conditional block }
  NewImpl:= Refresh(Impl.Units, ScanImpl.Need, NewIntf, ImplChanges);
  Write(Impl, ImplChanges, NewImpl, ImplReport);
  pChanges:= IntfReport + ImplReport + Notes;
end;
end.
