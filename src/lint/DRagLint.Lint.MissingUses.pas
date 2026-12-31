unit DRagLint.Lint.MissingUses;

{ Rule unit-missing-from-uses: an identifier no declaration in scope explains,
  whether the index left it unbound or bound it through a uses entry the text
  no longer holds, but that a unit the file does NOT use
  declares in its interface -- the IDE's "Undeclared identifier: 'CodeSite'"
  with the answer attached: "'CodeSite' is declared in unit CodeSiteLogging --
  add it to the implementation uses clause".

  The section is the interface when ANY such use of the name sits in the
  interface section, else the implementation. Adding the unit is then checked
  against the uses graph of the file's own index before it is offered: an
  interface edge that closes an interface-only cycle (E2047) is redirected to
  the implementation clause, and any other cycle the edge would close is
  named in the message as a warning.

  PRECISION FIRST. A name is reported only when every one of these holds:
  the index left the site unbound (refs.symbol_id NULL) or bound it to a
  unit-level declaration of a unit the text does not use (the resolver honours
  the uses list, so that means the index is older than the text; any other
  binding keeps the site out); it has no receiver
  (a member after a dot is never a candidate -- judged from the source text too,
  since the index records no receiver past 512 chars); the source still holds the name
  at the indexed position (a stale index answers nothing); no declaration of
  that name exists in this file (locals, fields, generic parameters...); no
  unit-level interface declaration of it -- spelled in any letter case -- lives
  in this unit, in System/SysInit or in any unit the text already uses; and at
  least one does live in some other unit. Inside a method body a name that is a member of ANY class is
  skipped (an inherited member the index could not see), and inside a routine
  holding a `with` a name that is a member of any type is skipped. Code in an
  inactive preprocessor branch has no refs, so it is never reported. Several
  candidate units are listed in the message and get no fix. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Core.UsesInsert;

const
  /// <summary>The rule id.</summary>
  MISSING_USES_RULE = 'unit-missing-from-uses';

type
  /// <summary>One offered edit for a unit-missing-from-uses finding.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.MissingUses.pas) ?, DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.BuildFinding (DRagLint.Lint.MissingUses.pas), DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesDiagnostics (DRagLint.LSP.Completion.pas) ?</para>
  /// <para>Used in units: DRagLint.Lint.MissingUses, DRagLint.LSP.Completion</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMissingUsesFix = record
    /// <summary>The clause the edit extends or creates.</summary>
    Section  : TUsesSection;
    /// <summary>The text insertion (1-based position, CRLF text).</summary>
    Insertion: TUsesInsertion;
    /// <summary>Code-action title; names a cycle the edit would create.</summary>
    Title    : string;
    /// <summary>True for the edit the message recommends.</summary>
    Preferred: Boolean;
  end;

  /// <summary>A finding plus what is needed to fix it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.MissingUses.pas) ?, DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze (DRagLint.Lint.MissingUses.pas) ?, DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.BuildFinding (DRagLint.Lint.MissingUses.pas), DRagLint.Lint.MissingUses.TMissingUsesChecker.Check (DRagLint.Lint.MissingUses.pas) ?, DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesDiagnostics (DRagLint.LSP.Completion.pas) ?</para>
  /// <para>Used in units: DRagLint.Lint.MissingUses, DRagLint.LSP.Completion</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMissingUsesFinding = record
    /// <summary>The lint finding (rule, position, severity, message).</summary>
    Finding : TLintFinding;
    /// <summary>The unit to add; '' when several units declare the name.</summary>
    UnitName: string;
    /// <summary>The clause the message recommends.</summary>
    Section : TUsesSection;
    /// <summary>The offered edits, recommended first; empty for an ambiguous
    /// name or when the text has no clause to extend or create.</summary>
    Fixes   : TArray<TMissingUsesFix>;
  end;

  /// <summary>Store-wide memo of the bound-ref check: symbol id -> the unit whose
  /// interface declares it ('' for a local, a member or a dangling id).</summary>
  /// <remarks>
  /// The answer depends on the store only, never on the file being checked, so
  /// one memo serves every file of a run; the per-file half (is that unit in the
  /// text's uses?) stays inside TMissingUsesChecker.Analyze. Bound to the FIRST
  /// store it is used with: a call with any other store bypasses it, so a memo
  /// can never answer for a store it was not filled from.
  /// Lifetime: owned by the caller and valid only while the store's rows do not
  /// change -- one `lint-all` run (CLI DoLintAll creates and frees it). The LSP
  /// passes nil (a fresh per-call memo = one per document generation), because
  /// its store is re-indexed while the server lives.
  /// Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.MissingUses.pas) ?, DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze (DRagLint.Lint.MissingUses.pas) ?, DRagLint.Lint.MissingUses.TMissingUsesChecker.Check (DRagLint.Lint.MissingUses.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.Lint.MissingUses</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMissingUsesMemo = class
  private
    FStore    : ISymbolStore;
    FUnits    : TDictionary<Int64, string>;
    FLookups  : Int64;
    FStoreReads: Int64;
  public
    /// <summary>An empty memo, not yet bound to a store.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FUnits</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesMemo.Destroy"/>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesMemo.Put"/>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesMemo.TryGet"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <summary>Frees the cache; does not touch the store.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FUnits</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesMemo.Create"/>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesMemo.Put"/>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesMemo.TryGet"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>The cached declaring unit of ASymbolId in AStore.</summary>
    /// <param name="AStore">The store the id belongs to; binds the memo on first use.</param>
    /// <param name="ASymbolId">A symbol id of AStore.</param>
    /// <param name="AUnit">The cached unit ('' = explains itself) when True.</param>
    /// <returns>True on a hit; False on a miss or when AStore is not the bound store.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.BindingExplains (DRagLint.Lint.MissingUses.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Returns: FUnits.TryGetValue(ASymbolId, AUnit)</para>
    /// <para>Reads: FStore, FUnits   Writes: FStore, FLookups, FStoreReads</para>
    /// <para>Mutates: AUnit (out)</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesMemo.Create"/>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesMemo.Destroy"/>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesMemo.Put"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TryGet(const AStore: ISymbolStore; ASymbolId: Int64; out AUnit: string): Boolean;
    /// <summary>Records the declaring unit of ASymbolId (a store read just made).</summary>
    /// <param name="AStore">The store the id belongs to; ignored unless it is the bound store.</param>
    /// <param name="ASymbolId">A symbol id of AStore.</param>
    /// <param name="AUnit">Its declaring unit, '' when the binding explains itself.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.BindingExplains (DRagLint.Lint.MissingUses.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.AddOrSetValue</para>
    /// <para>Reads: FStore, FUnits</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesMemo.Create"/>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesMemo.Destroy"/>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesMemo.TryGet"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Put(const AStore: ISymbolStore; ASymbolId: Int64; const AUnit: string);
    /// <summary>Bound-ref questions asked through this memo (hits + misses).</summary>
    property Lookups: Int64 read FLookups;
    /// <summary>Of Lookups, the ones that had to read the store.</summary>
    property StoreReads: Int64 read FStoreReads;
  end;

  /// <summary>The unit-missing-from-uses checker.</summary>
  /// <remarks>
  /// Store-backed: reads the file's refs, symbols and uses from the
  /// store that indexes it, and looks the candidate names up in every lookup
  /// store (the project index and the platform library). Read-only; never
  /// writes a store. Not thread-safe across calls sharing a store only in the
  /// sense ISymbolStore itself is not.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesDiagnostics (DRagLint.LSP.Completion.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.LSP.Completion</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMissingUsesChecker = class
  public
    /// <summary>The findings of AFile, each with its fixes.</summary>
    /// <param name="AFile">The text to check (the file, or a stand-in snapshot of it).</param>
    /// <param name="AFileStore">The store that indexes the file; nil -> no findings.</param>
    /// <param name="AFileId">The file's id in AFileStore; 0 -> no findings.</param>
    /// <param name="ALookup">Stores to look names up in; AFileStore is used
    /// when it is not among them. nil entries are ignored.</param>
    /// <param name="AMemo">Optional store-wide memo of the bound-ref check, shared
    /// across the files of one run; nil -> a per-call memo (today's behaviour). The
    /// findings are the same either way; only the number of store reads changes.</param>
    /// <returns>One finding per use the text's uses clauses do not explain (unbound,
    /// or bound to a unit-level declaration of a unit the text does not use), grouped
    /// by name in first-use order.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.MissingUses.TMissingUsesChecker.Check (DRagLint.Lint.MissingUses.pas), DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesDiagnostics (DRagLint.LSP.Completion.pas)</para>
    /// <para>Calls: AddAncestors, ContainsText, Copy, CyclePath, DeclaringUnit, Default, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile, DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines, DRagLint.Core.UsesInsert.TUsesText.ImplementationLine (+48 more)</para>
    /// <para>Complexity: 57 (cyclomatic, outer body), 456 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile"/>
    /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines"/>
    /// <seealso cref="DRagLint.Core.UsesInsert.TUsesText.ImplementationLine"/>
    /// <seealso cref="DRagLint.Core.UsesInsert.TUsesText.IsUnitText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Analyze(const AFile: string; const AFileStore: ISymbolStore; AFileId: Int64;
      const ALookup: TArray<ISymbolStore>; AMemo: TMissingUsesMemo = nil): TArray<TMissingUsesFinding>; static;
    /// <summary>The plain findings of Analyze, for the lint verbs.</summary>
    /// <param name="AFile">As Analyze.</param>
    /// <param name="AFileStore">As Analyze.</param>
    /// <param name="AFileId">As Analyze.</param>
    /// <param name="ALookup">As Analyze.</param>
    /// <param name="AMemo">As Analyze (lint-all passes one per run).</param>
    /// <returns>The findings.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze"/>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesChecker.CyclePath"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const AFileStore: ISymbolStore; AFileId: Int64;
      const ALookup: TArray<ISymbolStore>; AMemo: TMissingUsesMemo = nil): TArray<TLintFinding>; static;
    /// <summary>The uses cycle a new edge AFromUnit -> AToUnit would close.</summary>
    /// <param name="AStore">The store whose uses graph is walked (the file's own index).</param>
    /// <param name="AFromFid">The file id of AFromUnit in AStore.</param>
    /// <param name="AFromUnit">The unit gaining the edge.</param>
    /// <param name="AToUnit">The unit being added to its uses.</param>
    /// <param name="AInterfaceOnly">True to follow interface uses only (the
    /// cycles the compiler rejects with E2047).</param>
    /// <returns>'From -> To -> ... -> From', or '' when no path leads back
    /// (including when AToUnit is not indexed in AStore, e.g. a library unit).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.BuildFinding (DRagLint.Lint.MissingUses.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile, DRagLint.Lint.MissingUses.TMissingUsesChecker.CyclePath.UnitFid, LowerCase, SameText, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TQueue.Create/0, System.Generics.Collections.TQueue.Dequeue, System.Generics.Collections.TQueue.Enqueue, System.SysUtils.TStringHelper.Join/2</para>
    /// <para>Returns: ''; AFromUnit + ' -&gt; ' + string.Join(' -&gt; ', Chain)</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 69 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile"/>
    /// <seealso cref="DRagLint.Lint.MissingUses.TMissingUsesChecker.CyclePath.UnitFid"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CyclePath(const AStore: ISymbolStore; AFromFid: Int64; const AFromUnit, AToUnit: string;
      AInterfaceOnly: Boolean): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  System.Math,
  System.IOUtils,
  DRagLint.Core.Encoding,
  DRagLint.Core.LiveDocs,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Refactor.TextEdit,
  DRagLint.Lint.Autofix;

const
  MAX_LISTED_CANDIDATES = 5;
  MAX_CYCLE_VISITS      = 20000;
  MAX_NESTING           = 32; { routine nesting walked out of before giving up }
  { every kind InfoOf reads: IsTopLevelKind + IsMemberKind + enum values }
  NAME_INFO_KINDS: TSymbolKindFilter = [skClass, skInterface, skRecord, skEnum, skEnumValue, skProcedure, skFunction,
    skVarDecl, skConstDecl, skTypeAlias, skClassRef, skMethod, skConstructor, skDestructor, skProperty, skField];

type
  TNameInfo = record
    InScope       : Boolean;
    Candidates    : TArray<string>;
    HasClassMember: Boolean;
    HasAnyMember  : Boolean;
    NestedIn      : TArray<string>; { classes that hold a type of this name }
    AnyGeneric    : Boolean;        { a candidate takes type parameters }
    HasNoType     : Boolean;        { a candidate declares a routine, a variable or a constant }
  end;

  TOccurrence = record
    Ref      : TReference;
    Interface_: Boolean;
  end;

{ Names the compiler supplies without any declaration a library index holds. }
function IsIntrinsicName(const AName: string): Boolean;
begin
  Result:= MatchText(AName, ['Result', 'Self', 'Exit', 'Break', 'Continue', 'Halt', 'Inc', 'Dec',
    'Length', 'High', 'Low', 'SizeOf', 'Ord', 'Chr', 'Assigned', 'New', 'Dispose', 'SetLength',
    'Copy', 'Include', 'Exclude', 'Assert', 'TypeInfo', 'Default', 'Succ', 'Pred', 'Odd',
    'Hi', 'Lo', 'Abs', 'Round', 'Trunc', 'Ptr', 'Addr', 'Str', 'Val', 'Concat', 'Insert',
    'Delete', 'Initialize', 'Finalize', 'GetTypeKind', 'IsManagedType', 'HasWeakRef',
    'TypeOf', 'Swap', 'Slice', 'Inherited', 'True', 'False', 'nil', 'Write', 'Writeln',
    'Read', 'Readln', 'FillChar', 'Move', 'SetString', 'UniqueString', 'Name', 'Value', 'MaxInt',
    'MaxLongint', '_PU',
    { built-in types and file routines the compiler supplies to System without a
      declaration the library index holds }
    'Pointer', 'Extended', 'LongWord', 'LongInt', 'Cardinal', 'Integer', 'Int64', 'UInt64', 'Byte',
    'Word', 'ShortInt', 'SmallInt', 'Boolean', 'ByteBool', 'WordBool', 'LongBool', 'Char',
    'AnsiChar', 'WideChar', 'string', 'AnsiString', 'WideString', 'UnicodeString', 'ShortString',
    'RawByteString', 'UTF8String', 'Single', 'Double', 'Real', 'Real48', 'Comp', 'Currency',
    'NativeInt', 'NativeUInt', 'Variant', 'OleVariant', 'PChar', 'PAnsiChar', 'PWideChar', 'Text',
    'TextFile', 'File', 'AssignFile', 'CloseFile', 'Assign', 'Close', 'Reset', 'Rewrite', 'Append',
    'Eof', 'Eoln', 'Seek', 'BlockRead', 'BlockWrite', 'FileSize', 'FilePos', 'Erase', 'Rename',
    'IOResult', 'Flush', 'Truncate', 'ParamStr', 'ParamCount', 'Random', 'Randomize', 'Exp', 'Ln',
    'Sqrt', 'Sqr', 'Sin', 'Cos', 'ArcTan', 'Frac', 'Int', 'Pi', 'UpCase', 'Pos', 'StringOfChar',
    'Fixed', 'Absolute']);
end;

{ Names the text itself declares where the index records no symbol -- anonymous
  method parameters, inline vars, labels: Left, Right: Integer. Any name
  written before a lone ':' (optionally in a comma list) counts. A case label
  of an enum value counts too, which only ever silences a finding. }
procedure AddTextDeclaredNames(const ALines: TArray<string>; ANames: TDictionary<string, Boolean>);
begin
  { PREC28-B: the values of a set over an enumeration without a name, 'set of (sdComma, sdQuote)' }
  for var Block: TMatch in TRegEx.Matches(string.Join(#10, ALines), '\bset\s+of\s*\(([^)]*)\)', [roIgnoreCase]) do
    for var Value: TMatch in TRegEx.Matches(Block.Groups[1].Value, '[A-Za-z_]\w*') do  // dl:ok regex-created-in-loop@ca13 -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
      ANames.AddOrSetValue(LowerCase(Value.Value), True);
  { 2.9: the values of an enumeration without a name, 'ItemType: (itString, itSep);' }
  for var Block: TMatch in TRegEx.Matches(string.Join(#10, ALines), ':\s*\((\s*[A-Za-z_]\w*(?:\s*,\s*[A-Za-z_]\w*)+\s*)\)\s*[;)]') do
    for var Value: string in Block.Groups[1].Value.Split([',']) do ANames.AddOrSetValue(LowerCase(Trim(Value)), True);
  var QuotedText: TRegEx:= TRegEx.Create('''[^'']*''');
  var DeclaredName: TRegEx:= TRegEx.Create('([A-Za-z_][A-Za-z0-9_]*)(?=(\s*,\s*[A-Za-z_][A-Za-z0-9_]*)*\s*:(?!=))');
  for var L: string in ALines do
  begin
    if not L.Contains(':') then Continue;
    var S: string:= if L.Contains('''') then QuotedText.Replace(L, '''''') else L;
    var C: Integer:= Pos('//', S);
    if C > 0 then S:= Copy(S, 1, C - 1);
    for var M: TMatch in DeclaredName.Matches(S) do
      ANames.AddOrSetValue(LowerCase(M.Groups[1].Value), True);
  end;
end;

{ 2.9 W52: the units of every uses clause for every build. TUsesText.UsesEntries reads one clause as if no directive stood in it:
  it stops at the first semicolon and wants a comma before a name, so it misses Forms and Graph in
  uses Windows, (IFDEF X) Dialogs; (ELSE) Forms; (ENDIF) and in uses (IFDEF X) Crt (ELSE) Graph (ENDIF) ; A semicolon ends the
  clause only for the branch it stands in: a build that takes another branch reads on. }
function UsesOfEveryBuild(const ALines: TArray<string>): TArray<string>;
const
  NEXT_PART: array[0..11] of string = ('type', 'const', 'var', 'threadvar', 'resourcestring', 'procedure', 'function', 'class',
    'implementation', 'initialization', 'begin', 'end');
begin
  Result:= nil;
  var Code: string:= TRegEx.Replace(string.Join(#10, ALines), '//[^\n]*|\{(?!\$)[^}]*\}|\(\*[\s\S]*?\*\)|''[^''\n]*''', ' ');
  var Part: TRegEx:= TRegEx.Create('\{\$(\w+)[^}]*\}|[\w.&]+|[,;]');
  for var Clause: TMatch in TRegEx.Matches(Code, '^[ \t]*(?:\{[^}]*\}[ \t]*)*uses\b', [roIgnoreCase, roMultiLine]) do
  begin
    var Ended  : Boolean:= False;
    var Before : TArray<Boolean>:= nil;   // per open IF: had the clause ended in front of it
    var ReadsOn: TArray<Boolean>:= nil;   // per open IF: a branch before this one did not end the clause
    var HasElse: TArray<Boolean>:= nil;
    var WantsName: Boolean:= True;
    var P: TMatch:= Part.Match(Code, Clause.Index + Clause.Length);
    while P.Success do
    begin
      var Directive: string:= if P.Groups.Count > 1 then P.Groups[1].Value else '';
      if StartsText('IF', Directive) and not SameText(Directive, 'IFEND') then
      begin
        Before := Before + [Ended];
        ReadsOn:= ReadsOn + [False];
        HasElse:= HasElse + [False];
      end
      else if SameText(Directive, 'ENDIF') or SameText(Directive, 'IFEND') then
      begin
        var Last: Integer:= High(Before);
        if Last < 0 then Break;
        Ended    := Before[Last] or Ended and HasElse[Last] and not ReadsOn[Last];
        WantsName:= True;
        SetLength(Before , Last);
        SetLength(ReadsOn, Last);
        SetLength(HasElse, Last);
        if Ended and (Last = 0) then Break;
      end
      else if StartsText('ELSE', Directive) then
      begin
        var Last: Integer:= High(Before);
        if Last < 0 then Break;
        ReadsOn[Last]:= ReadsOn[Last] or not Ended;
        HasElse[Last]:= HasElse[Last] or SameText(Directive, 'ELSE');
        Ended        := Before[Last];
        WantsName    := True;
      end
      else if P.Value = ';' then
      begin
        Ended:= True;
        if Before = nil then Break;
      end
      else if MatchText(P.Value, NEXT_PART) then Break
      else if P.Value = ',' then WantsName:= True
      else if (Directive = '') and WantsName and not Ended then
      begin
        Result   := Result + [P.Value];
        WantsName:= False;
      end;
      P:= P.NextMatch;
    end;
  end;
end;

{ 2.9 W52: names that are declared where the index looks for none: in a branch this build leaves out, and in the include files
  AFile takes in below its interface line. False when such a file cannot be read: it could declare anything. }
function AddHiddenNames(const AFile: string; const ALines: TArray<string>; ANames: TDictionary<string, Boolean>): Boolean;
const
  DECLARED = '^[ \t]*(?:(?:type|const|var|resourcestring)[ \t]+)?(\w+)[ \t]*(?:<[^>\n]*>)?[ \t]*(?:=|:(?!=))|\b(?:function|procedure)[ \t]+(\w+)[ \t]*[(:;]';

  procedure Note(const AText: string);
  begin
    var Code: string:= TRegEx.Replace(AText, '//[^\n]*|\{[^}]*\}|\(\*[\s\S]*?\*\)|''[^''\n]*''', ' ');
    for var M: TMatch in TRegEx.Matches(Code, DECLARED, [roIgnoreCase, roMultiLine]) do
      ANames.AddOrSetValue(LowerCase(M.Groups[if M.Groups[1].Value <> '' then 1 else 2].Value), True);
  end;

begin
  Result:= True;
  Note(TAstParseCache.InactiveText(AFile, 1, Length(ALines)));
  var Below: Boolean:= False;
  var TakesIn: TRegEx:= TRegEx.Create('^\s*\{\$I(?:NCLUDE)?\s+''?([^''}]+?)''?\s*\}', [roIgnoreCase]);
  for var L: string in ALines do
  begin
    if SameText(Trim(L), 'interface') then Below:= True;
    if not Below then Continue;
    var M: TMatch:= TakesIn.Match(L);
    if not M.Success then Continue;
    var Path: string:= M.Groups[1].Value;
    if ExtractFileExt(Path) = '' then Path:= Path + '.pas';
    if not TPath.IsPathRooted(Path) then Path:= TPath.Combine(ExtractFilePath(AFile), Path);
    if not TFile.Exists(Path) then Exit(False);
    Note(TSourceFile.ReadAllText(Path, TSourcePage.Machine));
  end;
end;

{ 2.13: the names the interface of a used unit declares under $IF DECLARED. PtrInt of AbUtils stands under IF NOT DECLARED(PtrInt), which
  the index reads as false because another unit has the name: the user of AbUtils sees it all the same. A branch under any other condition
  is really left out, so the name is missing (TCriticalSection of IdGlobal, for .NET only). Fields and variables are left out of the
  pattern: a name that only looks alike must not hide a missing unit. }
procedure AddHiddenExports(const AFile: string; ANames: TDictionary<string, Boolean>);
const
  EXPORTED = '^[ \t]*(?:(?:type|const|resourcestring)[ \t]+)?(\w+)[ \t]*(?:<[^>\n]*>)?[ \t]*=|^[ \t]*(?:function|procedure)[ \t]+(\w+)[ \t]*[(:;]';
begin
  if not TFile.Exists(AFile) then Exit;
  var Asks: TRegEx:= TRegEx.Create('\{\$(?:ELSE)?IF\b[^}]*\bDECLARED\s*\(', [roIgnoreCase]);
  var Opens: TRegEx:= TRegEx.Create('\{\$IF(?:DEF|NDEF|OPT)?\b', [roIgnoreCase]);
  var Closes: TRegEx:= TRegEx.Create('\{\$(?:ENDIF|IFEND)\b', [roIgnoreCase]);
  var Asked: TArray<string>:= nil;
  var Depth: Integer:= 0;
  for var L: string in TSourceFile.ReadAllLines(AFile) do
  begin
    if SameText(Trim(L), 'implementation') then Break;
    if (Depth > 0) or Asks.IsMatch(L) then
    begin
      Inc(Depth, Opens.Matches(L).Count - Closes.Matches(L).Count);
      Asked:= Asked + [L];
    end;
  end;
  var Code: string:= TRegEx.Replace(string.Join(#10, Asked), '//[^\n]*|\{[^}]*\}|\(\*[\s\S]*?\*\)|''[^''\n]*''', ' ');
  for var M: TMatch in TRegEx.Matches(Code, EXPORTED, [roIgnoreCase, roMultiLine]) do
    ANames.AddOrSetValue(LowerCase(M.Groups[if M.Groups[1].Value <> '' then 1 else 2].Value), True);
end;

function IsRefKindOfInterest(const AKind: string): Boolean;
begin
  Result:= MatchText(AKind, ['read', 'write', 'call', 'type_use']);
end;

function IsTopLevelKind(AKind: TSymbolKind): Boolean;
begin
  Result:= AKind in [skClass, skInterface, skRecord, skEnum, skProcedure, skFunction, skVarDecl,
    skConstDecl, skTypeAlias, skClassRef];
end;

function IsMemberKind(AKind: TSymbolKind): Boolean;
begin
  Result:= AKind in [skMethod, skConstructor, skDestructor, skProperty, skField];
end;

function IsTypeKind(AKind: TSymbolKind): Boolean;
begin
  Result:= AKind in [skClass, skInterface, skRecord];
end;

function PlatformFiltered(const ACands, AUsed: TArray<string>): TArray<string>;
const
  FOREIGN: array[0..4] of string = ('Posix.', 'Macapi.', 'Androidapi.', 'iOSapi.', 'Linuxapi.');
var
  UsesVcl: Boolean;
  UsesFmx: Boolean;
begin
  UsesVcl:= False;
  UsesFmx:= False;
  for var U: string in AUsed do
  begin
    if StartsText('Vcl.', U) then UsesVcl:= True;
    if StartsText('FMX.', U) then UsesFmx:= True;
  end;
  Result:= nil;
  for var C: string in ACands do
  begin
    var Drop: Boolean:= False;
    for var F: string in FOREIGN do
      if StartsText(F, C) then
      begin
        Drop:= True;
        for var U: string in AUsed do
          if StartsText(F, U) then Drop:= False;
      end;
    if UsesVcl and (not UsesFmx) and StartsText('FMX.', C) then Drop:= True;
    if UsesFmx and (not UsesVcl) and StartsText('Vcl.', C) then Drop:= True;
    if not Drop then Result:= Result + [C];
  end;
end;

{ True when the line still holds AName at 1-based column ACol. }
function NameAt(const ALines: TArray<string>; ALine, ACol: Integer; const AName: string): Boolean;
begin
  Result:= InRange(ALine, 1, Length(ALines)) and (ACol >= 1) and
    SameText(Copy(ALines[ALine - 1], ACol, Length(AName)), AName);
end;

{ True when type arguments stand at (ALine, ACol), directly behind a name: Integer, string between angle brackets. }
function TakesTypeArguments(const ALines: TArray<string>; ALine, ACol: Integer): Boolean;
begin
  Result:= InRange(ALine, 1, Length(ALines)) and TRegEx.IsMatch(Copy(ALines[ALine - 1], ACol, MaxInt), '^<\s*[A-Za-z_][\w., <]*>');
end;

{ True when the first non-blank character before (ALine, ACol) -- across line
  breaks, past an `&` escape -- is a single dot: the name is a member after a receiver.
  The index cannot say so for every site: the parser records no receiver text
  past RECEIVER_TEXT_MAX (T-11), so the 13th link of a long `.Replace(..)` chain
  carries ReceiverText = '' exactly like a bare name
  (INBOX-lint-unit-missing-from-uses-chained-replace). }
{ The code part of a PREVIOUS line: the text left of a `//` that neither a string
  literal nor a brace / paren-star comment holds -- a copy of CallResolver's
  CodeOfLine (REV-159 S4: `// Load the rows.` above a bare call read as "after a
  dot" and silenced the rule). Pinned by DLTester DLT.T4ds5.UnitMissingLongReceiver PC. }
function CodeOfLine(const ALine: string): string;  // dl:ok duplicate-code@e6eb -- REVIEWED 2026-11-29 REVFIX: deliberate copy of CallResolver.CodeOfLine -- CallResolver is in the hashed extraction surface (DLT.T4fs1.ExtractorVersionGuard), so sharing it would tie this lint rule to the extractor fingerprint; both copies are pinned by their own positive controls (run_chain_continued_bind PC2/PC5, run_unit_missing_long_receiver PC)
var
  I      : Integer;
  InStr  : Boolean;
  Closer : string;
begin
  InStr:= False;
  Closer:= '';
  I:= 1;
  while I < Length(ALine) do
  begin
    if Closer <> '' then
    begin
      if Copy(ALine, I, Length(Closer)) = Closer then
      begin
        Inc(I, Length(Closer) - 1);
        Closer:= '';
      end;
    end
    else if ALine[I] = '''' then InStr:= not InStr
    else if not InStr then
    begin
      if (ALine[I] = '/') and (ALine[I + 1] = '/') then Exit(Copy(ALine, 1, I - 1));
      if ALine[I] = '{' then Closer:= '}'
      else if (ALine[I] = '(') and (ALine[I + 1] = '*') then
      begin
        Closer:= '*)';
        Inc(I);
      end;
    end;
    Inc(I);
  end;
  Result:= ALine;
end;

function AfterDot(const ALines: TArray<string>; ALine, ACol: Integer): Boolean;
begin
  Result:= False;
  var Ln: Integer:= ALine;
  var C: Integer:= ACol - 1;
  if InRange(Ln, 1, Length(ALines)) and (C >= 1) and (C <= Length(ALines[Ln - 1])) and
    (ALines[Ln - 1][C] = '&') then
    Dec(C);
  var S: string:= '';
  if InRange(Ln, 1, Length(ALines)) then S:= ALines[Ln - 1];
  while InRange(Ln, 1, Length(ALines)) do
  begin
    if C > Length(S) then C:= Length(S);
    while (C >= 1) and CharInSet(S[C], [' ', #9]) do
      Dec(C);
    if C >= 1 then { .. is a range, not a member access }
      Exit((S[C] = '.') and not ((C > 1) and (S[C - 1] = '.')));
    Dec(Ln);
    if Ln >= 1 then
    begin
      S:= CodeOfLine(ALines[Ln - 1]);
      C:= Length(S);
    end;
  end;
end;
{ 2.17: True when a `with` stands above a line of the initialization or finalization part, which belongs to no routine; False when no such part begins
  above the line. }
function PartHasWith(const ALines: TArray<string>; ALine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer:= Min(ALine, Length(ALines)) downto 1 do
  begin
    var Word: string:= (CodeOfLine(ALines[L - 1]).Trim + ';').Split([' ', ';'])[0];
    if MatchText(Word, ['initialization', 'finalization']) then Exit;
    if SameText(Word, 'with') then Result:= True;
  end;
  Result:= False;
end;

class function TMissingUsesChecker.CyclePath(const AStore: ISymbolStore; AFromFid: Int64;
  const AFromUnit, AToUnit: string; AInterfaceOnly: Boolean): string;
var
  FidOf  : TDictionary<string, Int64>;
  NameOf : TDictionary<Int64, string>;
  Parent : TDictionary<Int64, Int64>;
  Queue  : TQueue<Int64>;

  function UnitFid(const AUnit: string): Int64;
  begin
    if FidOf.TryGetValue(LowerCase(AUnit), Result) then Exit;
    Result:= 0;
    { any letter case: the exact lookup never sees `uAlpha` for the entry `UALPHA` when another symbol is spelled so }
    for var S: TSymbol in AStore.FindSymbolsByNameOfKinds(AUnit, [skUnit]) do
      if SameText(S.Name, AUnit) then
      begin
        Result:= S.FileId;
        Break;
      end;
    FidOf.Add(LowerCase(AUnit), Result);
    if Result > 0 then NameOf.AddOrSetValue(Result, AUnit);
  end;

begin
  Result:= '';
  if (AStore = nil) or (AFromFid <= 0) or (AToUnit = '') then Exit;
  FidOf := TDictionary<string, Int64>.Create;
  NameOf:= TDictionary<Int64, string>.Create;
  Parent:= TDictionary<Int64, Int64>.Create;
  Queue := TQueue<Int64>.Create;
  try
    var Start: Int64:= UnitFid(AToUnit);
    if (Start <= 0) or (Start = AFromFid) then Exit;
    Parent.Add(Start, 0);
    Queue.Enqueue(Start);
    while Queue.Count > 0 do
    begin
      if Parent.Count > MAX_CYCLE_VISITS then Exit;
      var Cur: Int64:= Queue.Dequeue;
      for var U: TUnitUse in AStore.GetUnitUsesForFile(Cur) do
      begin
        if AInterfaceOnly and (U.Section <> uusInterface) then Continue;
        var Nxt: Int64:= UnitFid(U.UnitName);
        if (Nxt <= 0) or Parent.ContainsKey(Nxt) then Continue;
        Parent.Add(Nxt, Cur);
        if Nxt = AFromFid then
        begin
          { walk back: AFromFid <- ... <- Start }
          var Chain: TArray<string>:= [AFromUnit];
          var P: Int64:= Cur;
          while P <> 0 do
          begin
            var Nm: string;
            if not NameOf.TryGetValue(P, Nm) then Nm:= '?';
            Chain:= [Nm] + Chain;
            P:= Parent[P];
          end;
          Result:= AFromUnit + ' -> ' + string.Join(' -> ', Chain);
          Exit;
        end;
        Queue.Enqueue(Nxt);
      end;
    end;
  finally
    Queue.Free;
    Parent.Free;
    NameOf.Free;
    FidOf.Free;
  end;
end;

class function TMissingUsesChecker.Analyze(const AFile: string;  // dl:ok cyclomatic-complexity@2403 -- REVIEWED 2026-12-31 FALSE317: now 60, two more guards; REVIEWED 2026-12-27 INT29: now cyclomatic-complexity 57, more branches of the same kind, the reason stands; REVIEWED 2026-11-29 (39 with the AfterDot guard): the body is the rule's ordered list of precision guards, one Continue each; splitting it scatters the contract the unit header states
  const AFileStore: ISymbolStore; AFileId: Int64;
  const ALookup: TArray<ISymbolStore>; AMemo: TMissingUsesMemo): TArray<TMissingUsesFinding>;
var
  Lines    : TArray<string>;
  Stores   : TArray<ISymbolStore>;
  OwnNames : TDictionary<string, Boolean>;
  Infos    : TDictionary<string, TNameInfo>;
  Parents  : TDictionary<string, TSymbol>;    { 'storeIdx|id' -> symbol }
  Occs     : TDictionary<string, TArray<TOccurrence>>;
  Order    : TList<string>;
  WithCache: TDictionary<Int64, Boolean>;
  Orphans  : TDictionary<Int64, Boolean>;     { class id -> HasUnknownAncestor }
  Used     : TArray<string>;
  UsedInAny: TArray<string>;                  { the uses clauses of every build }
  ThisUnit : string;
  ImplLine : Integer;
  GuardState: Integer; { 0 not asked, 1 every used unit is indexed, 2 not }
  OwnStore : Integer; { AFileStore's index in Stores: a ref's symbol id is an id of that store }
  BoundOk  : TDictionary<Int64, Boolean>;
  HiddenExports: TDictionary<string, Boolean>; { nil until a name is about to be reported }

  function ParentOf(AStoreIdx: Integer; AId: Int64): TSymbol;
  begin
    var Key: string:= IntToStr(AStoreIdx) + '|' + IntToStr(AId);
    if Parents.TryGetValue(Key, Result) then Exit;
    Result:= if AId > 0 then Stores[AStoreIdx].GetSymbolById(AId) else Default(TSymbol);
    Parents.Add(Key, Result);
  end;

  function IsUsed(const AUnit: string): Boolean;
  begin
    if SameText(AUnit, 'System') or SameText(AUnit, 'SysInit') or SameText(AUnit, ThisUnit) then Exit(True);
    for var U: string in Used + UsedInAny do
      if TUsesText.SameUnit(U, AUnit) then Exit(True);
    Result:= False;
  end;

  { The unit whose interface makes S visible to other units, or ''. }
  function DeclaringUnit(AStoreIdx: Integer; const S: TSymbol): string;
  begin
    Result:= '';
    if not SameText(S.Section, 'interface') then Exit;
    var P: TSymbol:= ParentOf(AStoreIdx, S.ParentId);
    if IsTopLevelKind(S.Kind) and (P.Kind = skUnit) then Exit(P.Name);
    if (S.Kind = skEnumValue) and (P.Kind = skEnum) and SameText(P.Section, 'interface')
      and not ContainsText(P.Directives, 'scopedenums') then
    begin
      var PP: TSymbol:= ParentOf(AStoreIdx, P.ParentId);
      if PP.Kind = skUnit then Exit(PP.Name);
    end;
  end;

  { True when the symbol a ref is bound to explains the name: anything but a
    unit-level declaration of a unit the text does not use. A dangling id, a local
    or a member answers True -- the binding alone never makes a candidate.
    The declaring unit is store-wide (AMemo, shared by the run); IsUsed is this
    text's, so BoundOk stays per call. }
  function BindingExplains(ASymbolId: Int64): Boolean;
  begin
    if BoundOk.TryGetValue(ASymbolId, Result) then Exit;
    var U: string;
    if (AMemo = nil) or not AMemo.TryGet(AFileStore, ASymbolId, U) then
    begin
      U:= DeclaringUnit(OwnStore, AFileStore.GetSymbolById(ASymbolId));
      if AMemo <> nil then AMemo.Put(AFileStore, ASymbolId, U);
    end;
    Result:= (U = '') or IsUsed(U);
    BoundOk.Add(ASymbolId, Result);
  end;

  { True when some lookup store indexes a unit AEntry names, trying the
    default VCL unit scope names for an unscoped entry (SysUtils). }
  function KnownUnit(const AEntry: string): Boolean;
  const
    SCOPES: array[0..9] of string = ('', 'System.', 'Winapi.', 'Vcl.', 'Data.', 'Xml.', 'Datasnap.',
      'Soap.', 'Web.', 'System.Win.');
  begin
    for var Pfx: string in SCOPES do
      for var St: ISymbolStore in Stores do
        for var S: TSymbol in St.FindSymbolsByNameOfKinds(Pfx + AEntry, [skUnit]) do { any letter case, as InfoOf }
          if SameText(S.Name, Pfx + AEntry) then Exit(True);
    Result:= False;
  end;

  { 2.17: a value of an enumeration that is declared inside a class (TButton.TStyle) is known by its bare name wherever the unit of the class is used,
    unless the unit says SCOPEDENUMS. }
  function InScopeThroughAClass(AStoreIdx: Integer; const S: TSymbol): Boolean;
  begin
    if S.Kind <> skEnumValue then Exit(False);
    var P: TSymbol:= ParentOf(AStoreIdx, S.ParentId);
    if ContainsText(P.Directives, 'scopedenums') then Exit(False);
    while (P.Id > 0) and (P.Kind <> skUnit) do
    begin
      if IsTypeKind(P.Kind) and not SameText(P.Section, 'interface') then Exit(False);
      P:= ParentOf(AStoreIdx, P.ParentId);
    end;
    Result:= (P.Kind = skUnit) and IsUsed(P.Name);
  end;

  { Where AName is declared, in ANY letter case: the exact-case lookup answers the
    other spellings only when nothing has this one, so ApfPdEng.DWord hid
    Winapi.Windows.DWORD and a file using Winapi.Windows was reported. }
  function InfoOf(const AName: string): TNameInfo;
  begin
    if Infos.TryGetValue(LowerCase(AName), Result) then Exit;
    Result:= Default(TNameInfo);
    for var Si: Integer:= 0 to High(Stores) do
      for var S: TSymbol in Stores[Si].FindSymbolsByNameOfKinds(AName, NAME_INFO_KINDS) do  // dl:ok multiple-loop-jumps@6eef -- REVIEWED 2026-12-23 XFP26-2: each Continue sets one class of declaration aside (member, not visible, already in scope); one test for all three would hide the order the contract states
      begin
        if not SameText(S.Name, AName) then Continue;
        if IsMemberKind(S.Kind) then
        begin
          Result.HasAnyMember:= True;
          if ParentOf(Si, S.ParentId).Kind = skClass then Result.HasClassMember:= True;
          Continue;
        end;
        var U: string:= DeclaringUnit(Si, S);
        if (U = '') and InScopeThroughAClass(Si, S) then
        begin
          Result.InScope:= True;
          Continue;
        end;
        { 2.9: a type inside a class is known by its bare name in that class and its descendants, nowhere else }
        if (U = '') and (ParentOf(Si, S.ParentId).Kind = skClass) then Result.NestedIn:= Result.NestedIn + [ParentOf(Si, S.ParentId).Name];
        if U = '' then Continue;
        if IsUsed(U) then
        begin
          Result.InScope:= True;
          Continue;
        end;
        if S.GenericParams <> '' then Result.AnyGeneric:= True;
        if S.Kind not in [skClass, skInterface, skRecord, skEnum, skTypeAlias, skClassRef] then Result.HasNoType:= True;
        if not MatchText(U, Result.Candidates) then Result.Candidates:= Result.Candidates + [U];
      end;
    Result.Candidates:= PlatformFiltered(Result.Candidates, Used);
    { top-ranked: a re-declaration in a framework (Spring's TBytes alias) loses to the one RTL unit }
    if Length(Result.Candidates) > 1 then
    begin
      var Rtl: TArray<string>:= nil;
      for var C: string in Result.Candidates do
        if StartsText('System.', C) then Rtl:= Rtl + [C];
      if Length(Rtl) = 1 then Result.Candidates:= Rtl;
    end;
    Infos.Add(LowerCase(AName), Result);
  end;

  { The routine whose body holds the ref, walking out of nested routines to
    the outermost one; Default when the ref is outside any routine. }
  function OuterRoutine(AId: Int64; out AIsMethod: Boolean): TSymbol;
  begin
    AIsMethod:= False;
    Result   := Default(TSymbol);
    var Cur: TSymbol:= if AId > 0 then AFileStore.GetSymbolById(AId) else Default(TSymbol);
    var Guard: Integer:= 0;
    while (Cur.Id > 0) and (Guard < MAX_NESTING) do
    begin
      Inc(Guard);
      if Cur.Kind in [skMethod, skConstructor, skDestructor] then
      begin
        AIsMethod:= True;
        Exit(Cur);
      end;
      if Cur.Kind in [skProcedure, skFunction] then Result:= Cur else Exit;
      var P: TSymbol:= if Cur.ParentId > 0 then AFileStore.GetSymbolById(Cur.ParentId) else Default(TSymbol);
      if IsTypeKind(P.Kind) then
      begin
        AIsMethod:= True;
        Exit;
      end;
      Cur:= P;
    end;
  end;

  { True when the class of AMethod, a class around it or an ancestor of one of them is named in AOwners. In the
    index of the file they are followed by id; the chain ends where the library begins, and goes on there by name. }
  function InheritsFromAny(const AMethod: TSymbol; const AOwners: TArray<string>): Boolean;
  const
    MAX_CLASSES = 200;
  var
    Names: TArray<string>;

    procedure AddAncestors(const AStore: ISymbolStore; AClassId: Int64);
    begin
      for var A: TTypeAncestor in AStore.GetTransitiveAncestors(AClassId) do
      begin
        var Bare: string:= Copy(A.Name, LastDelimiter('.', A.Name) + 1, MaxInt);
        if not MatchText(Bare, Names) then Names:= Names + [Bare];
      end;
    end;

  begin
    Names:= nil;
    var Up: TSymbol:= if AMethod.ParentId > 0 then AFileStore.GetSymbolById(AMethod.ParentId) else Default(TSymbol);
    while (Up.Id > 0) and IsTypeKind(Up.Kind) do
    begin
      Names:= Names + [Up.Name];
      AddAncestors(AFileStore, Up.Id);
      Up:= if Up.ParentId > 0 then AFileStore.GetSymbolById(Up.ParentId) else Default(TSymbol);
    end;
    var I: Integer:= 0;
    while (I < Length(Names)) and (I < MAX_CLASSES) do
    begin
      if MatchText(Names[I], AOwners) then Exit(True);
      for var St: ISymbolStore in Stores do
        if St <> AFileStore then
          for var S: TSymbol in St.FindSymbolsByNameOfKinds(Names[I], [skClass]) do AddAncestors(St, S.Id);
      Inc(I);
    end;
    Result:= False;
  end;

  { 2.9 W52: a class above the one of AMethod is known to no index: what stands bare in the method may be a member of it. The
    name of a type (TTable.Create) is not asked: classes seldom declare types, and the unit of TTable is still missing. }
  function HasUnknownAncestor(const AMethod: TSymbol): Boolean;
  begin
    if AMethod.ParentId <= 0 then Exit(False);
    if Orphans.TryGetValue(AMethod.ParentId, Result) then Exit;
    Result:= False;
    for var Up: TTypeAncestor in AFileStore.GetTransitiveAncestors(AMethod.ParentId) do
    begin
      if Up.Resolved then Continue;
      var Known: Boolean:= False;
      for var St: ISymbolStore in Stores do
        if Length(St.FindSymbolsByNameOfKinds(Copy(Up.Name, LastDelimiter('.', Up.Name) + 1, MaxInt), [skClass, skInterface, skRecord, skTypeAlias])) > 0 then Known:= True;
      if not Known then Result:= True;
    end;
    Orphans.Add(AMethod.ParentId, Result);
  end;

  { 2.9 W52: function IFoo.GetName = GetFooName; names a method, own or inherited }
  function InResolutionClause(ALine, ACol: Integer): Boolean;
  begin
    Result:= InRange(ALine, 1, Length(Lines)) and Copy(Lines[ALine - 1], 1, ACol - 1).TrimRight.EndsWith('=')
      and TRegEx.IsMatch(Copy(Lines[ALine - 1], 1, ACol - 1), '^\s*(?:function|procedure)\s+[\w.]+(?:<[^>]*>)?\.\w+\s*=\s*$', [roIgnoreCase]);
  end;

  function RoutineHasWith(const ARoutine: TSymbol): Boolean;
  begin
    if ARoutine.Id <= 0 then Exit(False);
    if WithCache.TryGetValue(ARoutine.Id, Result) then Exit;
    Result:= False;
    var A: Integer:= if ARoutine.ImplStartLine > 0 then ARoutine.ImplStartLine else ARoutine.StartLine;
    var B: Integer:= if ARoutine.ImplEndLine > 0 then ARoutine.ImplEndLine else ARoutine.EndLine;
    for var L: Integer:= A to B do
      if InRange(L, 1, Length(Lines)) then
      begin
        var T: string:= Lines[L - 1];
        var C: Integer:= Pos('//', T);
        if C > 0 then T:= Copy(T, 1, C - 1);
        if TRegEx.IsMatch(T, '(^|[^A-Za-z0-9_&])with\s', [roIgnoreCase]) then
        begin
          Result:= True;
          Break;
        end;
      end;
    WithCache.Add(ARoutine.Id, Result);
  end;


  { A used unit of the project declares AKey under $IF DECLARED. Asked for the few names that are about to be reported. }
  function IsHiddenInUsedUnit(const AKey: string): Boolean;
  begin
    if HiddenExports = nil then
    begin
      HiddenExports:= TDictionary<string, Boolean>.Create;
      for var U: string in Used do
        for var S: TSymbol in AFileStore.FindSymbolsByNameOfKinds(U, [skUnit]) do
          AddHiddenExports(AFileStore.GetFilePath(S.FileId), HiddenExports);
    end;
    Result:= HiddenExports.ContainsKey(AKey);
  end;

  procedure CollectOwnNames;
  begin
    for var S: TSymbol in AFileStore.FindSymbolsByFile(AFileStore.GetFilePath(AFileId)) do
    begin
      if S.Kind = skUnit then ThisUnit:= S.Name;
      if S.Name <> '' then OwnNames.AddOrSetValue(LowerCase(S.Name), True);
      if S.GenericParams <> '' then
        for var M: TMatch in TRegEx.Matches(S.GenericParams, '[A-Za-z_][A-Za-z0-9_]*') do
          OwnNames.AddOrSetValue(LowerCase(M.Value), True);
    end;
  end;

  function BuildFinding(const AName: string; const AOccs: TArray<TOccurrence>; const AOcc: TOccurrence;
    const AInfo: TNameInfo): TMissingUsesFinding;
  begin
    Result:= Default(TMissingUsesFinding);
    var F: TLintFinding:= Default(TLintFinding);
    F.RuleId    := MISSING_USES_RULE;
    F.FilePath  := AFile;
    F.Severity  := 'warning';
    F.StartLine := AOcc.Ref.StartLine;
    F.StartCol  := AOcc.Ref.StartCol;
    F.EndLine   := AOcc.Ref.StartLine;
    F.EndCol    := AOcc.Ref.StartCol + Length(AOcc.Ref.NameText);
    F.SymbolName:= AName;
    var NeedIntf: Boolean:= False;
    for var O: TOccurrence in AOccs do
      if O.Interface_ then NeedIntf:= True;
    if Length(AInfo.Candidates) > 1 then
    begin
      var Listed: TArray<string>:= Copy(AInfo.Candidates, 0, MAX_LISTED_CANDIDATES);
      var More: string:= if Length(AInfo.Candidates) > MAX_LISTED_CANDIDATES then
        Format(' (+%d more)', [Length(AInfo.Candidates) - MAX_LISTED_CANDIDATES]) else '';
      F.Message:= Format('''%s'' is declared in units %s%s -- add one of them to the uses clause',
        [AName, string.Join(', ', Listed), More]);
      Result.Finding:= F;
      Result.Section:= if NeedIntf then usInterface else usImplementation;
      Exit;
    end;
    var U: string:= AInfo.Candidates[0];
    Result.UnitName:= U;
    var Suffix: string:= '';
    var Offer: TUsesSection:= if NeedIntf then usInterface else usImplementation;
    var ImplTitle: string:= Format('Add %s to the implementation uses clause', [U]);
    var IntfTitle: string:= Format('Add %s to the interface uses clause', [U]);
    var AnyPath: string:= CyclePath(AFileStore, AFileId, ThisUnit, U, False);
    var OfferIntfToo: Boolean:= False;
    if NeedIntf then
    begin
      var IntfPath: string:= CyclePath(AFileStore, AFileId, ThisUnit, U, True);
      if IntfPath <> '' then
      begin
        Offer       := usImplementation;
        OfferIntfToo:= True;
        Suffix      := Format('and move its interface use there (the interface uses clause would create a circular unit reference: %s)', [IntfPath]);
        IntfTitle   := IntfTitle + Format(' (warning: circular unit reference %s -- E2047)', [IntfPath]);
        ImplTitle   := ImplTitle + ' (avoids the interface cycle; move the interface use of ''' + AName + ''' too)';
        if AnyPath <> '' then ImplTitle:= ImplTitle + Format(' (warning: uses cycle %s)', [AnyPath]);
      end
      else if AnyPath <> '' then
      begin
        Suffix   := Format('(warning: this creates a uses cycle: %s)', [AnyPath]);
        IntfTitle:= IntfTitle + Format(' (warning: uses cycle %s)', [AnyPath]);
      end;
    end
    else if AnyPath <> '' then
    begin
      Suffix   := Format('(warning: this creates a uses cycle: %s)', [AnyPath]);
      ImplTitle:= ImplTitle + Format(' (warning: uses cycle %s)', [AnyPath]);
    end;
    F.Message     := TUsesText.FormatMessage(AName, U, Offer, Suffix);
    Result.Finding:= F;
    Result.Section:= Offer;
    var Fx: TMissingUsesFix;
    Fx:= Default(TMissingUsesFix);
    if TUsesText.BuildInsertion(Lines, [U], Offer, Fx.Insertion) then
    begin
      Fx.Section  := Offer;
      Fx.Title    := if Offer = usInterface then IntfTitle else ImplTitle;
      Fx.Preferred:= True;
      Result.Fixes:= Result.Fixes + [Fx];
    end;
    if OfferIntfToo and TUsesText.BuildInsertion(Lines, [U], usInterface, Fx.Insertion) then
    begin
      Fx.Section  := usInterface;
      Fx.Title    := IntfTitle;
      Fx.Preferred:= False;
      Result.Fixes:= Result.Fixes + [Fx];
    end;
  end;

begin
  Result:= nil;
  if (AFileStore = nil) or (AFileId <= 0) then Exit;
  Lines:= TLiveDocuments.ReadLines(AFile);
  if not TUsesText.IsUnitText(Lines) then Exit;
  ImplLine:= TUsesText.ImplementationLine(Lines);
  if ImplLine <= 0 then Exit;
  { 2.9: an include file inside a uses clause names units this text does not show }
  if TRegEx.IsMatch(string.Join(#10, Lines), '^\s*uses\b[^;]*\{\$i(?:nclude)?\s+[^}]+\}', [roIgnoreCase, roMultiLine]) then Exit;
  Used     := TUsesText.UsesEntries(Lines);
  UsedInAny:= nil;
  Stores:= nil;
  for var St: ISymbolStore in ALookup do
    if St <> nil then
    begin
      var Dup: Boolean:= False;
      for var Have: ISymbolStore in Stores do
        if Have = St then Dup:= True;
      if not Dup then Stores:= Stores + [St];
    end;
  var HaveOwn: Boolean:= False;
  for var Have: ISymbolStore in Stores do
    if Have = AFileStore then HaveOwn:= True;
  if not HaveOwn then Stores:= [AFileStore] + Stores;
  OwnStore:= 0;
  for var Si: Integer:= 0 to High(Stores) do
    if Stores[Si] = AFileStore then OwnStore:= Si;

  OwnNames := TDictionary<string, Boolean>.Create;
  Infos    := TDictionary<string, TNameInfo>.Create;
  Parents  := TDictionary<string, TSymbol>.Create;
  Occs     := TDictionary<string, TArray<TOccurrence>>.Create;
  Order    := TList<string>.Create;
  WithCache:= TDictionary<Int64, Boolean>.Create;
  Orphans  := TDictionary<Int64, Boolean>.Create;
  BoundOk  := TDictionary<Int64, Boolean>.Create;
  HiddenExports:= nil;
  try
    ThisUnit  := '';
    GuardState:= 0;
    CollectOwnNames;
    AddTextDeclaredNames(Lines, OwnNames);
    if ThisUnit = '' then Exit;
    for var R: TReference in AFileStore.GetReferencesFromFile(AFileId) do
    begin
      if (R.ReceiverText <> '') or not IsRefKindOfInterest(R.Kind) then Continue;
      var N: string:= R.NameText;
      if (N = '') or N.Contains('.') or IsIntrinsicName(N) then Continue;
      if OwnNames.ContainsKey(LowerCase(N)) or IsUsed(N) then Continue;
      if (R.SymbolId > 0) and BindingExplains(R.SymbolId) then Continue;
      if not NameAt(Lines, R.StartLine, R.StartCol, N) then Continue; { stale index: say nothing }
      if InResolutionClause(R.StartLine, R.StartCol) then Continue;
      if AfterDot(Lines, R.StartLine, R.StartCol) then Continue; { a member whose receiver the index did not record }
      var Info: TNameInfo:= InfoOf(N);
      if Info.InScope or (Length(Info.Candidates) = 0) then Continue;
      if not Info.AnyGeneric and TakesTypeArguments(Lines, R.StartLine, R.StartCol + Length(N)) then Continue; { TAction<T> is not the TAction of Vcl.ActnList }
      { An unindexed used unit -- or no System at all, i.e. no platform library --
        could declare any name: judging scope without it is guessing. Asked
        once, and only when a candidate appears (most files never get here). }
      if GuardState = 0 then
      begin
        GuardState:= 1;
        for var E: string in Used + ['System'] do
          if not KnownUnit(E) then GuardState:= 2;
        if GuardState = 2 then Exit;
        { what other builds use and declare: read for the few files that get here, then this name is asked again }
        UsedInAny:= UsesOfEveryBuild(Lines);
        if not AddHiddenNames(AFile, Lines, OwnNames) then Exit;
        Infos.Clear;
        BoundOk.Clear;
        if OwnNames.ContainsKey(LowerCase(N)) or IsUsed(N) or (R.SymbolId > 0) and BindingExplains(R.SymbolId) then Continue;
        Info:= InfoOf(N);
        if Info.InScope or (Length(Info.Candidates) = 0) then Continue;
      end;
      if Info.HasNoType and not MatchText(R.Kind, ['type_use']) then
      begin
        var InMethod: Boolean;
        var Holder: TSymbol:= OuterRoutine(R.EnclosingSymbolId, InMethod);
        if InMethod and HasUnknownAncestor(Holder) then Continue;
      end;
      if Info.HasAnyMember or Info.HasClassMember or (Info.NestedIn <> nil) then
      begin
        var IsMethod: Boolean;
        var Outer: TSymbol:= OuterRoutine(R.EnclosingSymbolId, IsMethod);
        if IsMethod and (Info.HasClassMember or ((Info.NestedIn <> nil) and InheritsFromAny(Outer, Info.NestedIn))) then Continue;
        if Info.HasAnyMember and (RoutineHasWith(Outer) or (Outer.Id <= 0) and PartHasWith(Lines, R.StartLine)) then Continue;
      end;
      var O: TOccurrence;
      O.Ref       := R;
      O.Interface_:= R.StartLine < ImplLine;
      var Key: string:= LowerCase(N);
      var Arr: TArray<TOccurrence>;
      if not Occs.TryGetValue(Key, Arr) then
      begin
        Arr:= nil;
        Order.Add(Key);
      end;
      { one occurrence per position: a call ref and a read ref can share it }
      var Dup: Boolean:= False;
      for var Prev: TOccurrence in Arr do
        if (Prev.Ref.StartLine = R.StartLine) and (Prev.Ref.StartCol = R.StartCol) then Dup:= True;
      if not Dup then Occs.AddOrSetValue(Key, Arr + [O]);
    end;
    for var Key: string in Order do
    begin
      if IsHiddenInUsedUnit(Key) then Continue;
      var Arr: TArray<TOccurrence>:= Occs[Key];
      var Info: TNameInfo:= Infos[Key];
      var Base: TMissingUsesFinding:= BuildFinding(Arr[0].Ref.NameText, Arr, Arr[0], Info);
      for var O: TOccurrence in Arr do
      begin
        var MF: TMissingUsesFinding:= Base;
        MF.Finding.StartLine:= O.Ref.StartLine;
        MF.Finding.StartCol := O.Ref.StartCol;
        MF.Finding.EndLine  := O.Ref.StartLine;
        MF.Finding.EndCol   := O.Ref.StartCol + Length(O.Ref.NameText);
        Result:= Result + [MF];
      end;
    end;
  finally
    HiddenExports.Free;
    BoundOk.Free;
    WithCache.Free;
    Orphans.Free;
    Order.Free;
    Occs.Free;
    Parents.Free;
    Infos.Free;
    OwnNames.Free;
  end;
end;

class function TMissingUsesChecker.Check(const AFile: string; const AFileStore: ISymbolStore; AFileId: Int64;
  const ALookup: TArray<ISymbolStore>; AMemo: TMissingUsesMemo): TArray<TLintFinding>;
begin
  Result:= nil;
  for var MF: TMissingUsesFinding in Analyze(AFile, AFileStore, AFileId, ALookup, AMemo) do
    Result:= Result + [MF.Finding];
end;

{ TMissingUsesMemo }

constructor TMissingUsesMemo.Create;
begin
  inherited Create;
  FUnits:= TDictionary<Int64, string>.Create;
end;

destructor TMissingUsesMemo.Destroy;
begin
  FUnits.Free;
  inherited Destroy;
end;

function TMissingUsesMemo.TryGet(const AStore: ISymbolStore; ASymbolId: Int64; out AUnit: string): Boolean;
begin
  AUnit:= '';
  if FStore = nil then FStore:= AStore;
  if FStore <> AStore then Exit(False);
  Inc(FLookups);
  Result:= FUnits.TryGetValue(ASymbolId, AUnit);
  if not Result then Inc(FStoreReads);
end;

procedure TMissingUsesMemo.Put(const AStore: ISymbolStore; ASymbolId: Int64; const AUnit: string);
begin
  if FStore = AStore then FUnits.AddOrSetValue(ASymbolId, AUnit);
end;

{ `lint --fix`: every finding of the rule in one file, its units grouped per
  section from the messages (the section the checker decided, cycle-checked),
  added with ONE insertion per clause. The message is the contract, read back
  by TUsesText.ParseMessage -- the same reader the IDE quick-fix uses. }
function FixMissingUses(const APath: string; const AFindings: TArray<TLintFinding>; out AFixed: Integer): TArray<TTextEdit>;
var
  Lines: TArray<string>;
  Units: array[TUsesSection] of TArray<string>;
  Cnt  : array[TUsesSection] of Integer;
begin
  Result:= nil;
  AFixed:= 0;
  Units[usInterface]     := nil;
  Units[usImplementation]:= nil;
  Cnt[usInterface]       := 0;
  Cnt[usImplementation]  := 0;
  for var F: TLintFinding in AFindings do
  begin
    if not SameText(F.RuleId, MISSING_USES_RULE) or not SameText(F.FilePath, APath) then Continue;
    var U: string;
    var Sec: TUsesSection;
    if not TUsesText.ParseMessage(F.Message, U, Sec) then Continue;
    if not MatchText(U, Units[Sec]) then Units[Sec]:= Units[Sec] + [U];
    Inc(Cnt[Sec]);
  end;
  { a unit the interface gains must not be listed twice (E2004) }
  var ImplOnly: TArray<string>:= nil;
  for var U: string in Units[usImplementation] do
    if not MatchText(U, Units[usInterface]) then ImplOnly:= ImplOnly + [U];
  Units[usImplementation]:= ImplOnly;
  if (Length(Units[usInterface]) = 0) and (Length(Units[usImplementation]) = 0) then Exit;
  Lines:= TLiveDocuments.ReadLines(APath);
  for var Sec: TUsesSection:= Low(TUsesSection) to High(TUsesSection) do
  begin
    var Ins: TUsesInsertion;
    if (Length(Units[Sec]) = 0) or not TUsesText.BuildInsertion(Lines, Units[Sec], Sec, Ins) then Continue;
    var E: TTextEdit:= Default(TTextEdit);
    E.FilePath  := APath;
    E.Kind      := tekReplaceLines;
    E.Line      := Ins.Line;
    E.EndLine   := Ins.Line;
    E.Text      := TUsesText.ApplyToLine(Lines, Ins);
    E.ExpectText:= Lines[Ins.Line - 1];
    Result:= Result + [E];
    Inc(AFixed, Cnt[Sec]);
  end;
end;

initialization
  RegisterFileFixer(MISSING_USES_RULE, FixMissingUses);

end.
