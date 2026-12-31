unit DRagLint.Index.LibraryOracle.Lookup;

{ ORACLESPLIT24 (2.4): the candidate store, caches and scope lookups of the library oracle, moved out of
  DRagLint.Index.LibraryOracle unchanged (a pure move). TLibraryOracle descends from TLibraryOracleLookup
  and adds the binding rules (Bind, BindHead, BindBare, helpers, default properties, result texts);
  nothing in this unit binds a site or counts an outcome. No reference to the resolver. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces;

type
  /// <summary>A set of symbol kinds the oracle accepts at one step.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.LibraryOracle.Lookup.pas), declaration (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect (DRagLint.Index.LibraryOracle.Lookup.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOracleKindSet = TSymbolKindFilter;

  /// <summary>The library oracle's lookup layer: the extra (library) stores, the per-name candidate caches
  /// (types, values, routines, aliases, helpers), ancestor / member chains and the uses-clause scope picks.</summary>
  /// <remarks>
  /// Pure reader: owns no store, writes nothing, caches per name. Not thread-safe; one instance per resolve
  /// pass or reader, and the caches assume the stores do not change while it lives. Only TLibraryOracle
  /// (DRagLint.Index.LibraryOracle) derives from it; callers construct TLibraryOracle.
  /// </remarks>
  TLibraryOracleLookup = class  // dl:ok speculative-generality@9ef6 -- REVIEWED 2026-12-23 ORACLESPLIT24: the lookup layer is split out of TLibraryOracle by concern; one descendant by design
  strict protected type
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect.Add (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyCand (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LastUsedOfSite (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Pick (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType (DRagLint.Index.LibraryOracle.Lookup.pas) (+59 more)</para>
    /// <para>Used in units: DRagLint.Index.LibraryOracle, DRagLint.Index.LibraryOracle.Lookup</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyCand"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TLibCand = record
      Store   : Integer;        // index into FStores
      Ids     : TArray<Int64>;  // every row of ONE qualified name (forward declaration + body)
      QName   : string;
      Name    : string;
      UnitStem: string;         // lower-cased declaring unit (file stem)
      FileId  : Int64;
      Kind    : TSymbolKind;
      Sig     : string;
      { 1.67 STORE-CASE: the name of the row the lookup MATCHED, as declared -- Name itself
        for a direct hit, the alias's name for a target reached through an alias. SpelledAs
        compares this, so the exact-spelling tier is the set the exact-case lookup returned. }
      Spelling: string;
      HelpsId : Int64;          // 2.3 XRES23H: a HELPER's helped type as its store resolved it (0 = known by name only)
      Helps   : string;         // 2.3 XRES23J: a HELPER's helped type name, lower case as looked up ('' = not a helper)
      ImplOnly: Boolean;        // 2.3 XRESHELP23: a HELPER declared in its unit's implementation section
      ClassRef: Boolean;        // 2.11: reached through `class of`: right for a member, not for the name of the type
      SeenIn  : TArray<string>; // 2.11: the units that declare the name looked up; with an alias not UnitStem, the unit of its target
    end;
    { 1.67 COND-ORACLE: one type row of a member lookup chain -- a row of FStores[Store]. A chain can
      cross stores only through a project copy (the overlay store, SetShadow). }
    /// <summary><!-- drag-lint:auto sum -->1.67 COND-ORACLE: one type row of a member
    /// lookup chain -- a row of FStores[Store]. A chain can cross stores only through a
    /// project copy (the overlay store, SetShadow).</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: declaration (DRagLint.Index.LibraryOracle.Lookup.pas), declaration (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/4 (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks.AddLink (DRagLint.Index.LibraryOracle.Lookup.pas) (+1 more)</para>
    /// <para>Used in units: DRagLint.Index.LibraryOracle, DRagLint.Index.LibraryOracle.Lookup</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyCand"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TOracleLink = record
      Store: Integer;
      Id   : Int64;
    end;
  strict protected
    FStores   : TArray<ISymbolStore>;
    FOverlay  : Integer;                       // 1.67 COND-ORACLE: index of the project store in FStores, -1 = none
    FShadow   : TDictionary<string, Boolean>;  // lower-cased paths of the project's copies (SetShadow)
    FAdmits   : TDictionary<string, Boolean>;  // Key(store, file id) -> Admits
    FCopies   : TDictionary<string, TArray<TSymbol>>; // Key(store, library type id) -> CopyRows
    FLastLocalId: Int64;
    FLastHit  : TSymbol;                       // 2.8: the member or routine behind the last bound answer; only Id is set for a routine of a unit
    FLastHitStore: Integer;                    // its store, an index into FStores
    FLastHitIds: TArray<Int64>;                // the overloads, when it is a routine of a unit
    FTypes    : TDictionary<string, TArray<TLibCand>>;
    FValues   : TDictionary<string, TArray<TLibCand>>;
    FRoutines : TDictionary<string, TArray<TLibCand>>;
    FKids     : TDictionary<string, TArray<TSymbol>>;
    FAncestors: TDictionary<string, TArray<TTypeAncestor>>;
    FStems    : TDictionary<string, string>;
    FFileUses : TDictionary<string, TArray<string>>;
    FHelperMembers: TDictionary<string, string>;
    FHelperTypes  : TDictionary<string, TArray<TLibCand>>;
    FAliases      : TDictionary<string, TArray<TLibCand>>;
    FOwnUses      : TArray<string>;
    FDeclUses     : TArray<string>;
    FSiteUses     : TArray<string>;
    FWideTypes    : TDictionary<string, TArray<TLibCand>>; { 1.69: WIDE_TYPE_KINDS candidates by lower-cased name }
    FUnitNames    : TDictionary<string, Boolean>; { 1.69 PERF-INDEX: every library unit stem + each dot-suffix; nil until NamesLibraryUnit }
    FGenMemo      : TDictionary<string, string>;  { 1.69 PERF-INDEX: GenericMemberText answers by full input key; 'I'/'-' + text }
    FNamespaces   : TArray<string>;
  strict private
    /// <param name="AStore"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: IntToStr(AStore) + '#' +
    /// IntToStr(AId).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyRows (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Kids (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LibraryUses (DRagLint.Index.LibraryOracle.Lookup.pas) (+1 more)</para>
    /// <para>Calls: System.SysUtils.IntToStr/1</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.IntToStr"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Key(AStore: Integer; AId: Int64): string; static;
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AKinds"><!-- drag-lint:auto type -->TOracleKindSet</param>
    /// <param name="AFollowAlias"><!-- drag-lint:auto type -->Boolean</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TLibCand&gt; -- Observed: [].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached (DRagLint.Index.LibraryOracle.Lookup.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByNameOfKinds, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect.Add, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyRows, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsScopedValue, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.UnitLevelEnumValue, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.UnitStemOf, LowerCase, MatchStr, System.Generics.Collections.TDictionary.Create/0, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 19 (cyclomatic, outer body), 78 lines (full implementation)</para>
    /// <para>Reads: FStores, FOverlay</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByNameOfKinds"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Collect(const AName: string; AKinds: TOracleKindSet; AFollowAlias: Boolean): TArray<TLibCand>;
    /// <summary>1.69 149-RB2 (b): True when AValue (an enum value row) belongs to an enum declared at
    /// unit level of AStem -- `stem.TEnum.Value`, one segment between unit and value.</summary>
    /// <param name="AStem">The declaring file's unit stem, lower-cased.</param>
    /// <param name="AValue">The enum value symbol.</param>
    /// <returns>False for a value of an enum nested in a type or routine.</returns>
    class function UnitLevelEnumValue(const AStem: string; const AValue: TSymbol): Boolean; static;
    /// <summary>2.10: True when AValue is a value of an enum declared under SCOPEDENUMS ON; it is reached as Enum.Value only.</summary>
    /// <param name="AStore">Index of the store that holds AValue.</param>
    /// <param name="AValue">A symbol row; any other kind than an enum value answers False.</param>
    /// <returns>True when a bare name cannot mean AValue.</returns>
    function IsScopedValue(AStore: Integer; const AValue: TSymbol): Boolean;
    { 1.67 COND-ORACLE: the overlay rows (the project's copy) of the type FStores[AStore] row ALibId declares --
      same qualified name, in a copied file; [] when the project build of the unit does not declare it. }
    /// <summary><!-- drag-lint:auto sum -->1.67 COND-ORACLE: the overlay rows (the
    /// project's copy) of the type FStores[AStore] row ALibId declares -- same qualified
    /// name, in a copied file; [] when the project build of the unit does not declare it.</summary>
    /// <param name="AStore"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ALibId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSymbol&gt;</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks (DRagLint.Index.LibraryOracle.Lookup.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByNameOfKinds, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Key, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 12 lines (full implementation)</para>
    /// <para>Reads: FOverlay, FStores, FCopies</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByNameOfKinds"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Key"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CopyRows(AStore: Integer; ALibId: Int64): TArray<TSymbol>;
    { 1.67 COND-ORACLE: ACand as a candidate of the overlay store, built from CopyRows. }
    /// <summary><!-- drag-lint:auto sum -->1.67 COND-ORACLE: ACand as a candidate of the
    /// overlay store, built from CopyRows.</summary>
    /// <param name="ARows"><!-- drag-lint:auto type -->const TArray&lt;TSymbol&gt;</param>
    /// <returns><!-- drag-lint:auto -->TLibCand -- Observed: Default(TLibCand).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks (DRagLint.Index.LibraryOracle.Lookup.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.UnitStemOf</para>
    /// <para>Reads: FOverlay</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.UnitStemOf"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CopyCand(const ARows: TArray<TSymbol>): TLibCand;
    /// <param name="ACand"><!-- drag-lint:auto type -->const TLibCand</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AHit"><!-- drag-lint:auto type -->out TSymbol</param>
    /// <param name="AHitStore"><!-- drag-lint:auto type -->out Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/4 (DRagLint.Index.LibraryOracle.Lookup.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.LibraryOracle.Lookup.IsRootAncestorName, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Kids, System.SysUtils.SameText/2</para>
    /// <para>Reads: FTypes</para>
    /// <para>Mutates: AHit (out), AHitStore (out)</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.IsRootAncestorName"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Kids"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ImplicitRootMember(const ACand: TLibCand; const AName: string; out AHit: TSymbol;
      out AHitStore: Integer): Boolean;
  strict protected
    /// <param name="ATypeText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="ADepth"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsDynArrayType (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindHead (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindIntrinsic (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.IsForInIntrinsicType (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: DRagLint.Index.LibraryOracle.Lookup.NormalizeTypeLeaf, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.InQualifier, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsDynArrayType, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LibraryUses, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NamesVisibleType, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisibleOf, System.SysUtils.Trim, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.ToLower/0</para>
    /// <para>Reads: FAliases</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.NormalizeTypeLeaf"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.InQualifier"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LibraryUses"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NamesVisibleType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsDynArrayType(const ATypeText: string; const AUses: TArray<string>; ADepth: Integer): Boolean;
    /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ALeaf"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsDynArrayType (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.IsForInIntrinsicType (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisibleOf, System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Reads: FTypes, FStores</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisibleOf"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NamesVisibleType(const AText, ALeaf: string; const AUses: TArray<string>): Boolean;
    /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ACands"><!-- drag-lint:auto type -->const TArray&lt;TLibCand&gt;</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TLibCand&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsDynArrayType (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.IsForInIntrinsicType (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.MemberResultText (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.PickTypeOrHelper (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.InUnit, Pos, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.LastIndexOf/1</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.InUnit"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="System.SysUtils.TStringHelper.LastIndexOf"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function InQualifier(const AText: string; const ACands: TArray<TLibCand>): TArray<TLibCand>; static;
    /// <param name="AStore"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed:
    /// LowerCase(ChangeFileExt(ExtractFileName(FStores[AStore].GetFilePath(AFileId)),
    /// '')).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect.Add (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyCand (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LibraryUses (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.HelperCands (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Key, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.ChangeFileExt, System.SysUtils.ExtractFileName, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FStems, FStores</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Key"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.ChangeFileExt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitStemOf(AStore: Integer; AFileId: Int64): string;
    /// <param name="AStore"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;string&gt;</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsDynArrayType (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindHead (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.FindTypeRow (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.GenericMemberTextCore (DRagLint.Index.LibraryOracle.pas) (+3 more)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Key, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.UnitStemOf, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FFileUses, FStores</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Key"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.UnitStemOf"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LibraryUses(AStore: Integer; AFileId: Int64): TArray<string>;
    /// <param name="ACache"><!-- drag-lint:auto type -->TDictionary&lt;string, TArray&lt;TLibCand&gt;&gt;</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AKinds"><!-- drag-lint:auto type -->TOracleKindSet</param>
    /// <param name="AFollowAlias"><!-- drag-lint:auto type -->Boolean</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TLibCand&gt; -- Observed: Collect(AName,
    /// AKinds, AFollowAlias).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.EnumMember (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.ImplicitRootMember (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsDynArrayType (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NamesVisibleType (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType (DRagLint.Index.LibraryOracle.Lookup.pas) (+16 more)</para>
    /// <para>Calls: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Cached(ACache: TDictionary<string, TArray<TLibCand>>; const AName: string;
      AKinds: TOracleKindSet; AFollowAlias: Boolean): TArray<TLibCand>;
    /// <param name="ACands"><!-- drag-lint:auto type -->const TArray&lt;TLibCand&gt;</param>
    /// <param name="AUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="ACand"><!-- drag-lint:auto type -->out TLibCand</param>
    /// <param name="AReason"><!-- drag-lint:auto type -->out string</param>
    /// <param name="ADeclUses">150-RS1 (5): the uses visible at the declaration that wrote the type text (see
    /// DeclUses); nil = not known.</param>
    /// <param name="ASpelling">1.67 STORE-CASE: the name as the site spells it ('' = no
    /// preference). The candidates are case-insensitive; when they leave no single answer, the
    /// ones spelled exactly so are picked among alone -- the answer the exact-case lookup gave.</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True; Hits = 1.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.EnumMember (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Pick (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindHead (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.PickTypeName (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Pick, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Seen, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.SpelledAs</para>
    /// <para>Complexity: 20 (cyclomatic, outer body), 72 lines (full implementation)</para>
    /// <para>Reads: FOwnUses</para>
    /// <para>Recursive</para>
    /// <para>Mutates: AReason (out), ACand (out)</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Seen"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.SpelledAs"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Pick(const ACands: TArray<TLibCand>; const AUses: TArray<string>; out ACand: TLibCand;
      out AReason: string; const ADeclUses: TArray<string> = nil; const ASpelling: string = ''): Boolean;  // dl:ok default-parameter@d7ed -- REVIEWED 2026-12-23 ORACLESPLIT24: defaults carried unchanged; strict protected only so the one descendant can call it
    { 1.67 STORE-CASE: the candidates whose declared name is spelled exactly as ASpelling --
      the set the exact-case lookup returned whenever it returned any. }
    /// <summary><!-- drag-lint:auto sum -->1.67 STORE-CASE: the candidates whose declared
    /// name is spelled exactly as ASpelling -- the set the exact-case lookup returned
    /// whenever it returned any.</summary>
    /// <param name="ACands"><!-- drag-lint:auto type -->const TArray&lt;TLibCand&gt;</param>
    /// <param name="ASpelling"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TLibCand&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Pick (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BareUnitLevel (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindBare (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyCand"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function SpelledAs(const ACands: TArray<TLibCand>; const ASpelling: string): TArray<TLibCand>; static;
    /// <summary>1.69 150-RB2-c: the candidate whose unit comes LAST in SiteUses (the compiler's
    /// rule for a name several used units declare).</summary>
    /// <param name="ACands">Every candidate of the name, all spellings.</param>
    /// <param name="AHit">The winner when the result is 1, else Default.</param>
    /// <returns>0 when SiteUses is nil or lists none of the candidates' units; 1 when one candidate
    /// is the last used; 2+ when several share that last unit (not decidable here).</returns>
    function LastUsedOfSite(const ACands: TArray<TLibCand>; out AHit: TLibCand): Integer;
    /// <summary>1.69 149-RB2 (b): the enum value AMember of the library ENUM AChain names --
    /// `TAlignK.akTop` (a visible enum) or `LibEnum.TAlignK.akNone` (the enum of exactly that unit).</summary>
    /// <param name="AChain">The receiver text: the enum's name, optionally unit-qualified.</param>
    /// <param name="AMember">The value name.</param>
    /// <param name="AVisible">The units the site sees (with System / SysInit).</param>
    /// <returns>The value's qualified name; '' when no single visible enum declares it.</returns>
    function EnumMember(const AChain, AMember: string; const AVisible: TArray<string>): string;
    /// <param name="ATypeText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="ACand"><!-- drag-lint:auto type -->out TLibCand</param>
    /// <param name="AReason"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; Pick(Cands, AUses,
    /// ACand, AReason, Decl, Leaf).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindBare (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindBareRead (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindHead (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.GenericMemberTextCore (DRagLint.Index.LibraryOracle.pas) (+4 more)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Index.LibraryOracle.Lookup.GenericArity, DRagLint.Index.LibraryOracle.Lookup.NormalizeTypeLeaf, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Pick, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 34 lines (full implementation)</para>
    /// <para>Reads: FTypes, FDeclUses, FStores   Writes: FDeclUses</para>
    /// <para>Mutates: ACand (out), AReason (out)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.GenericArity"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.NormalizeTypeLeaf"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Pick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function PickType(const ATypeText: string; const AUses: TArray<string>; out ACand: TLibCand;
      out AReason: string): Boolean;
    /// <param name="AStore"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TSymbol&gt; -- Observed:
    /// FStores[AStore].FindAllChildSymbols(AId).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/4 (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.ImplicitRootMember (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BoundRoutineForms (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.DefaultProperties (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.FindTypeRow (DRagLint.Index.LibraryOracle.pas) (+5 more)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Key, DRagLint.Index.LibraryOracle.Lookup.WithPlainNames, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FKids, FStores</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Key"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.WithPlainNames"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Kids(AStore: Integer; AId: Int64): TArray<TSymbol>;
    /// <param name="AStore"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TTypeAncestor&gt; -- Observed:
    /// FStores[AStore].GetTransitiveAncestors(AId).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.ImplicitRootMember (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.AncestorRows (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.CandProvesAbsent (DRagLint.Index.LibraryOracle.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Key, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FAncestors, FStores</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Key"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Ancestors(AStore: Integer; AId: Int64): TArray<TTypeAncestor>;
    /// <param name="ACand"><!-- drag-lint:auto type -->const TLibCand</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AHit"><!-- drag-lint:auto type -->out TSymbol</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: DeclaringMember(ACand, AName,
    /// AHit, HitStore).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.CandProvesAbsent (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.IndexDefaultTarget (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.RoutineResultText (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/4</para>
    /// <para>Overload 1 of 2</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DeclaringMember(const ACand: TLibCand; const AName: string; out AHit: TSymbol): Boolean; overload;
    { 1.67 COND-ORACLE: DeclaringMember that also says WHICH store AHit is a row of (AHitStore) -- the chain
      crosses into the overlay store at a project copy, so ACand.Store no longer names the hit's store. }
    /// <summary><!-- drag-lint:auto sum -->1.67 COND-ORACLE: DeclaringMember that also
    /// says WHICH store AHit is a row of (AHitStore) -- the chain crosses into the
    /// overlay store at a project copy, so ACand.Store no longer names the hit's store.</summary>
    /// <param name="ACand"><!-- drag-lint:auto type -->const TLibCand</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AHit"><!-- drag-lint:auto type -->out TSymbol</param>
    /// <param name="AHitStore"><!-- drag-lint:auto type -->out Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True;
    /// ImplicitRootMember(ACand, AName, AHit, AHitStore).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/3 (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindBare (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindBareRead (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindHead (DRagLint.Index.LibraryOracle.pas) (+5 more)</para>
    /// <para>Calls: Default, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.ImplicitRootMember, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Kids, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks, System.StrUtils.ContainsText, System.SysUtils.SameText/2</para>
    /// <para>Overload 2 of 2</para>
    /// <para>Reads: FSiteUses, FOverlay</para>
    /// <para>Mutates: AHit (out), AHitStore (out)</para>
    /// <para>Directives: overload</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.ImplicitRootMember"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Kids"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks"/>
    /// <seealso cref="System.StrUtils.ContainsText"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DeclaringMember(const ACand: TLibCand; const AName: string; out AHit: TSymbol;
      out AHitStore: Integer): Boolean; overload;
    { 1.67 COND-ORACLE: False for a row of a library file the project holds as a copy (the copy answers
      instead), and for an overlay row of any file that is not a copy; True for everything when no copy exists. }
    /// <summary><!-- drag-lint:auto sum -->1.67 COND-ORACLE: False for a row of a library
    /// file the project holds as a copy (the copy answers instead), and for an overlay
    /// row of any file that is not a copy; True for everything when no copy exists.</summary>
    /// <param name="AStore"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
    /// FShadow.ContainsKey(LowerCase(FStores[AStore].GetFilePath(AFileId))) = (AStore =
    /// FOverlay).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyRows (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.HelperCands (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Key, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FOverlay, FStores, FAdmits, FShadow</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Key"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Admits(AStore: Integer; AFileId: Int64): Boolean;
    { 1.67 COND-ORACLE: records AHit as the last answer's project symbol when AStore is the overlay. }
    /// <summary><!-- drag-lint:auto sum -->1.67 COND-ORACLE: records AHit as the last
    /// answer's project symbol when AStore is the overlay.</summary>
    /// <param name="AStore"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AHit"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindBare (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindBareRead (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.IndexDefaultTarget (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.MemberOf (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Reads: FOverlay   Writes: FLastHit, FLastHitStore, FLastHitIds, FLastLocalId</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyCand"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure NoteLocal(AStore: Integer; const AHit: TSymbol);
    /// <param name="ACands"><!-- drag-lint:auto type -->const TArray&lt;TLibCand&gt;</param>
    /// <param name="AUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TLibCand&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsDynArrayType (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NamesVisibleType (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.UnitRoutine (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.UnitValue (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember (DRagLint.Index.LibraryOracle.pas) (+6 more)</para>
    /// <para>Calls: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Seen</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Seen"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function VisibleOf(const ACands: TArray<TLibCand>; const AUses: TArray<string>): TArray<TLibCand>;
    /// <summary>How many qualified routines named AMember live
    /// in a unit the file uses whose name is AChain, written whole (`System.SysUtils`) or
    /// as the suffix InUses accepts (`SysUtils`).</summary>
    /// <param name="AChain"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AMember"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AUses"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="AQName"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto type -->Integer</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.TLibraryOracle.BindHead (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisibleOf, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.EndsWith/1</para>
    /// <para>Reads: FRoutines, FLastHit   Writes: FLastHit, FLastHitIds, FLastHitStore</para>
    /// <para>Mutates: AQName (out)</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisibleOf"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.TStringHelper.EndsWith"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitRoutine(const AChain, AMember: string; const AUses: TArray<string>; out AQName: string): Integer;
    /// <summary>1.69 149-RB2 (b): UnitRoutine's twin for values -- the visible unit-level var, const or
    /// enum value AMember of exactly the unit AChain names (`LibEnum.LIB_MAX`, `LibEnum.akTop`).</summary>
    /// <param name="AChain">The unit name as written (dotted or not).</param>
    /// <param name="AMember">The value name.</param>
    /// <param name="AUses">The units the site sees.</param>
    /// <param name="AQName">The value's qualified name when the result is 1.</param>
    /// <returns>How many such values (0, 1, or 2+ = ambiguous).</returns>
    function UnitValue(const AChain, AMember: string; const AUses: TArray<string>; out AQName: string): Integer;
    { 1.63 FOLD-RES F5: ACand's rows, then every resolved ancestor -- the order a member is looked up in.
      1.67 COND-ORACLE: with a project copy (SetShadow), an ancestor in a copied library file is replaced by
      the copy's rows and the copy's OWN chain (other copies; a parent the project does not hold is looked up
      in the library by name) -- what the library reaches through the shadowed ancestor is its build, not the
      project's, and is dropped. ADepth bounds that recursion. }
    /// <summary><!-- drag-lint:auto sum -->1.63 FOLD-RES F5: ACand's rows, then every
    /// resolved ancestor -- the order a member is looked up in. 1.67 COND-ORACLE: with a
    /// project copy (SetShadow), an ancestor in a copied library file is replaced by the
    /// copy's rows and the copy's OWN chain (other copies; a parent the project does not
    /// hold is looked up in the library by name) -- what the library reaches through the
    /// shadowed ancestor is its build, not the project's, and is dropped. ADepth bounds
    /// that recursion.</summary>
    /// <param name="ACand"><!-- drag-lint:auto type -->const TLibCand</param>
    /// <param name="ADepth"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TOracleLink&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/4 (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.DefaultProperties (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: DRagLint.Index.LibraryOracle.Lookup.IsRootAncestorName, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyCand, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyRows, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LibraryUses, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.PickType, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks, DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks.AddLink, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>Complexity: 20 (cyclomatic, outer body), 73 lines (full implementation)</para>
    /// <para>Reads: FOverlay, FDeclUses   Writes: FDeclUses</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.IsRootAncestorName"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyCand"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyRows"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function VisitLinks(const ACand: TLibCand; ADepth: Integer): TArray<TOracleLink>;
  public
    /// <summary>2.3 XRES23H: True when the library unit AUnit (as a uses clause names it) declares a UNIT-LEVEL type
    /// named ALeaf -- a nested type of the same name does not count (it is not in scope by its bare name).</summary>
    /// <param name="AUnit">A uses-clause entry, lower case or not (`system.generics.collections`).</param>
    /// <param name="ALeaf">The bare type name (`TArray`).</param>
    /// <returns>True when a unit-level class, interface, record, enum or alias of the name is in that unit.</returns>
    /// <remarks>The resolver walks a site's uses backwards with it to learn which unit's type a name the project also
    /// declares names at the site (Delphi: the unit used last wins).</remarks>
    function UnitDeclaresType(const AUnit, ALeaf: string): Boolean;
    /// <param name="AStores">The open extra stores; the oracle does not own them.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.OtherVerbs.DoContext (DRagLint.CLI.OtherVerbs.pas), DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas), DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.Create (DRagLint.Lint.OpaqueToAnalysis.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FStores, FTypes, FValues, FRoutines, FKids, FAncestors, FStems, FFileUses (+9 more)</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AStores: TArray<ISymbolStore>);
    /// <summary>Frees the caches; the stores are the caller's.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FGenMemo, FUnitNames, FWideTypes, FCopies, FAdmits, FShadow, FAliases, FHelperTypes (+8 more)</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Cached"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyCand"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>1.67 COND-ORACLE (SPEC-COND-INDEX section 3, resolve pass): makes the library units
    /// AProjectStore holds as COPIES (its project_copies rows: a library unit indexed with the
    /// project's own defines) shadow the library's rows of the same files.</summary>
    /// <param name="AProjectStore">The project index the resolve pass writes; the oracle does not
    /// own it. nil, an index without the table or with no row: nothing changes.</param>
    /// <remarks>
    /// After it, no answer comes from a library file whose path (case-insensitive) is a copy:
    /// a type, routine, value or helper of that file is replaced by the copy's row of the same
    /// qualified name, and a library chain that reaches a copied ancestor continues with the
    /// copy's own chain (LastLocalId names the project symbol that answered). A member only the
    /// project build declares is found; one only the library build declares is not. The project
    /// store joins FStores as an extra store that admits copied files only.
    /// Call once, right after Create and before the first bind; a second call is ignored, and so
    /// is a call on an oracle with no library store (Length(stores) = 0 stays "no-store").
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.OtherVerbs.DoContext (DRagLint.CLI.OtherVerbs.pas), DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas), DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.Create (DRagLint.Lint.OpaqueToAnalysis.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetProjectCopies, DRagLint.Core.Interfaces.ISymbolStore.HasProjectCopies, System.Generics.Collections.TDictionary.AddOrSetValue, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FOverlay, FStores, FShadow   Writes: FOverlay, FStores</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetProjectCopies"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.HasProjectCopies"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetShadow(const AProjectStore: ISymbolStore);
    /// <summary>1.69 PERF-INDEX: True when some library unit is named AUnit -- its stem (file name without
    /// extension, as UnitStemOf) equals AUnit or ends with '.' + AUnit, case-insensitive.</summary>
    /// <param name="AUnit">A unit qualifier as written ('LibTy' in 'LibTy.TLibCls').</param>
    /// <returns>False proves BindTypeName(.., AUnit) answers '' (its Admissible keeps only candidates of such a
    /// unit), so a caller may skip it.</returns>
    /// <remarks>The name set is built from every store's files on the first call and kept.</remarks>
    function NamesLibraryUnit(const AUnit: string): Boolean;
    /// <summary>2.3 XRES23F: True when the library unit AUnit declares a unit-level routine or value named AName
    /// in its INTERFACE section -- a name a unit that uses AUnit can see.</summary>
    /// <param name="AUnit">A unit name as written in a uses clause ('Winapi.Windows', or a partly qualified
    /// 'Windows'), matched against the declaring unit's stem as InUses does.</param>
    /// <param name="AName">The bare name, any case.</param>
    /// <param name="AAllOverload">Set True when every such declaration carries the `overload` directive (an
    /// overload set that may merge with another unit's, rather than hide it); False otherwise.</param>
    /// <returns>True when at least one interface declaration of AName is in AUnit.</returns>
    /// <remarks>Reads the cached routine / value candidate lists (Cached); no store write.</remarks>
    function UnitDeclaresName(const AUnit, AName: string; out AAllOverload: Boolean): Boolean;
    /// <summary>150-RS1 (4): False when AStem is reached from AUses ONLY through a bare entry
    /// under a prefix Namespaces does not list; True otherwise (and always when Namespaces is nil).</summary>
    /// <param name="AStem">A candidate's lower-cased declaring unit.</param>
    /// <param name="AUses">The lower-cased uses the candidate is looked up in.</param>
    /// <returns>Whether the compiler can reach AStem from AUses.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Reaches (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Seen (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.HelpersInScope (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.PickTypeName.Admissible (DRagLint.Index.LibraryOracle.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.LibraryOracle.Lookup.EndsWithUnit, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Returns: False</para>
    /// <para>Reads: FNamespaces</para>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.EndsWithUnit"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
    /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Admits"/>
    /// <seealso cref="DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ScopeVisible(const AStem: string; const AUses: TArray<string>): Boolean;
    /// <summary>2.11: whether one entry of a uses list names a library unit, by its full name or through a unit scope.</summary>
    /// <param name="AStem">The unit, lower case.</param>
    /// <param name="AUses">The uses, lower case.</param>
    /// <returns>InUses, and for a unit of FMX also ScopeVisible.</returns>
    /// <remarks>`Forms` means Vcl.Forms and not FMX.Forms where the project names no scope FMX. The other scopes are not asked: a folder
    /// index knows the scopes of some of its projects only.</remarks>
    function Reaches(const AStem: string; const AUses: TArray<string>): Boolean;
    /// <summary>2.11: whether a uses list reaches a candidate by the name that was looked up.</summary>
    /// <param name="ACand">The candidate; an alias counts for the unit that declares the alias.</param>
    /// <param name="AUses">The uses, lower case.</param>
    /// <param name="AStrict">True: InUses and ScopeVisible for every unit; False: Reaches.</param>
    /// <returns>True when one of its SeenIn is reached.</returns>
    function Seen(const ACand: TLibCand; const AUses: TArray<string>; AStrict: Boolean = False): Boolean;
    /// <summary>2.11: whether a qualifier names a unit that declares the name looked up.</summary>
    /// <param name="ACand">The candidate.</param>
    /// <param name="AQualifier">The text before the last dot, lower case.</param>
    /// <param name="AWhole">True: only the full unit name; False: also its end behind a dot.</param>
    /// <returns>True when one of its SeenIn matches.</returns>
    class function InUnit(const ACand: TLibCand; const AQualifier: string; AWhole: Boolean = False): Boolean; static;
  end;

/// <summary>A declared type text reduced to the name the oracle and refs.receiver_type_text
/// carry: generic arguments and unit qualifier stripped, a leading '^' kept.</summary>
/// <param name="ATypeText">A declaration's type text, e.g. 'System.Classes.TStream', 'TList&lt;T&gt;'.</param>
/// <returns>The leaf (`TStream`, `TList`, `^TRec`), or '' when the text is not a plain type
/// name (`array of T`, `class of T`, a set, a procedural type).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LibraryFunctionResultText (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.SharedResultOverload (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TargetStaticType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfCallChain (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.TypeOfCallChain.ChainStep (DRagLint.Index.CallResolver.pas) (+13 more)</para>
/// <para>Calls: Copy, DRagLint.Index.LibraryOracle.IsIdent, Pos, System.SysUtils.Trim, System.SysUtils.TStringHelper.LastDelimiter/1, System.SysUtils.TStringHelper.Split/1, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <seealso cref="DRagLint.Index.LibraryOracle.IsIdent"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.LastDelimiter"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
/// <summary>2.11: the declarations of a level, and each one whose name is escaped (`&For`) a second time under the plain
/// name, since `TParallel.For(..)` and `TParallel.&For(..)` name the same member.</summary>
/// <param name="ASymbols">Declarations as an index stores them.</param>
/// <returns>ASymbols, then the added rows (the same Id, another Name).</returns>
function WithPlainNames(const ASymbols: TArray<TSymbol>): TArray<TSymbol>;

/// <summary>2.16: tells whether the compiler alone runs a routine: a class constructor or class destructor. No code can name
/// one, so `TFoo.Create` beside a class constructor Create means the inherited constructor.</summary>
/// <param name="ASymbol">A row of the index.</param>
/// <returns>True for a class constructor or class destructor.</returns>
function RunsByItself(const ASymbol: TSymbol): Boolean;
function NormalizeTypeLeaf(const ATypeText: string): string;  // dl:ok duplicate-global-decl@8a7f -- REVIEWED 2026-12-23 ORACLESPLIT24: DRagLint.Index.LibraryOracle keeps a forwarder / re-export so its public surface is unchanged (CallResolver uses it)

/// <summary>True for an ancestor every class or interface has whether or not it is indexed.</summary>
/// <param name="AName">The ancestor's name as written, possibly unit-qualified.</param>
/// <returns>True for TObject, IInterface and IUnknown, whose members the caller answers from
/// its own floor list.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.IsDataField (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.LibraryProvesAbsent (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.LibraryOracle.IsRootAncestorName (DRagLint.Index.LibraryOracle.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.ImplicitRootMember (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks (DRagLint.Index.LibraryOracle.Lookup.pas) (+2 more)</para>
/// <para>Calls: Copy, System.SysUtils.LastDelimiter, System.SysUtils.LowerCase/1</para>
/// <para>Returns: (N = 'tobject') or (N = 'iinterface') or (N = 'iunknown')</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.SysUtils.LastDelimiter"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRootAncestorName(const AName: string): Boolean;  // dl:ok duplicate-global-decl@9186 -- REVIEWED 2026-12-23 ORACLESPLIT24: DRagLint.Index.LibraryOracle keeps a forwarder / re-export so its public surface is unchanged (CallResolver uses it)

/// <summary>True when S is a plain Pascal identifier: a letter or underscore, then letters, digits or underscores.</summary>
/// <param name="S">The text to test; '' is not an identifier.</param>
/// <returns>True for `TStream`, `_X1`; False for '', `1A`, `A.B`, `A<T>`.</returns>
function IsIdent(const S: string): Boolean;

/// <summary>True when the unit stem AStem is named by the uses-clause entry list AUses: an entry equal to the stem
/// or one AStem ends with after a dot (`sysutils` names `system.sysutils`).</summary>
/// <param name="AStem">A lower-cased declaring unit (file stem).</param>
/// <param name="AUses">Lower-cased uses-clause entries.</param>
/// <returns>True when one entry names AStem.</returns>
function InUses(const AStem: string; const AUses: TArray<string>): Boolean;

const
  /// <summary>The class every class with no written parent descends from.</summary>
  IMPLICIT_ROOT_CLASS = 'TObject';  // dl:ok duplicate-global-decl@1746 -- REVIEWED 2026-12-23 ORACLESPLIT24: DRagLint.Index.LibraryOracle keeps a forwarder / re-export so its public surface is unchanged (CallResolver uses it)
  /// <summary>The unit stem every unit uses implicitly (System).</summary>
  IMPLICIT_ROOT_UNIT = 'system';
  /// <summary>The kinds a type lookup accepts: class, interface, record.</summary>
  TYPE_KINDS: TOracleKindSet = [skClass, skInterface, skRecord];
  /// <summary>The kinds a value lookup accepts: var, const and (1.69) a unit-level enum value.</summary>
  VALUE_KINDS: TOracleKindSet = [skVarDecl, skConstDecl, skEnumValue]; { 1.69 149-RB2 (b): + a unit-level enum's values }
  /// <summary>1.69 B1018-B-31: what a type_use may name besides TYPE_KINDS -- an enum, and a `type` row (set,
  /// subrange, `type string`, plain alias), taken as itself (not followed); 2.11: a class reference (TClass).</summary>
  WIDE_TYPE_KINDS: TOracleKindSet = [skEnum, skTypeAlias, skClassRef];
  /// <summary>The kinds a unit-level routine lookup accepts.</summary>
  ROUTINE_KINDS: TOracleKindSet = [skProcedure, skFunction];
  /// <summary>2.11: the unit scope a project must name before a short unit name means one of its units.</summary>
  FMX_SCOPE = 'fmx.';
  /// <summary>Decline reason: the type name means more than one library type.</summary>
  R_AMBIGUOUS = 'ambiguous-type';
  /// <summary>Decline reason: no library type of the name.</summary>
  R_NO_TYPE   = 'no-type';

implementation

uses
  System.StrUtils,
  DRagLint.Core.Encoding;

const
  { How deep IsDynArrayType follows an alias chain (`TBytes = TArray<Byte>` -> `array of T`). }
  MAX_ALIAS_HOPS = 3;
  { 1.67 COND-ORACLE: how many library <-> copy store crossings VisitLinks follows in one chain. }
  MAX_COPY_HOPS = 8;

function RunsByItself(const ASymbol: TSymbol): Boolean;
begin
  Result:= (ASymbol.Kind in [skConstructor, skDestructor]) and ASymbol.IsClassMethod;
end;

function WithPlainNames(const ASymbols: TArray<TSymbol>): TArray<TSymbol>;
const
  ESCAPE = '&';
begin
  Result:= ASymbols;
  for var S: TSymbol in ASymbols do
    if S.Name.StartsWith(ESCAPE) and (S.Name.LastIndexOf(ESCAPE) = 0) then { `&&op_Equality` has no plain name }
    begin
      var Plain: TSymbol:= S;
      Plain.Name:= S.Name.Substring(1);
      Result:= Result + [Plain];
    end;
end;

function IsIdent(const S: string): Boolean;
begin
  Result:= S <> '';
  for var i:= 1 to Length(S) do
    if not (CharInSet(S[i], ['A'..'Z', 'a'..'z', '_']) or IsNameCharOutsideAscii(S[i]) or ((i > 1) and CharInSet(S[i], ['0'..'9']))) then Exit(False);
end;

function NormalizeTypeLeaf(const ATypeText: string): string;
var
  Ptr: string;
begin
  Result:= Trim(ATypeText);
  Ptr   := '';
  if Result.StartsWith('^') then
  begin
    Ptr   := '^';
    Result:= Trim(Copy(Result, 2, MaxInt));
  end;
  var Eq: Integer:= Pos('=', Result);
  if Eq > 0 then Result:= Trim(Copy(Result, 1, Eq - 1));
  var Lt: Integer:= Pos('<', Result);
  if Lt > 0 then Result:= Trim(Copy(Result, 1, Lt - 1));
  for var Seg: string in Result.Split(['.']) do
    if not IsIdent(Trim(Seg)) then Exit('');
  var Dot: Integer:= Result.LastDelimiter('.');
  if Dot >= 0 then Result:= Trim(Copy(Result, Dot + 2, MaxInt));
  Result:= if Result = '' then '' else Ptr + Result;
end;
function IsRootAncestorName(const AName: string): Boolean;
begin
  var N: string:= LowerCase(AName);
  if LastDelimiter('.', N) > 0 then N:= Copy(N, LastDelimiter('.', N) + 1, MaxInt);
  Result:= (N = 'tobject') or (N = 'iinterface') or (N = 'iunknown');
end;

{ AStem ends with '.' + AUse. 1.69 PERF-INDEX3: compared in place -- a bind tests every candidate against
  the program-wide uses list (hundreds of names), and the concatenation was one heap string per test. }
function EndsWithUnit(const AStem, AUse: string): Boolean;
begin
  var Head: Integer:= Length(AStem) - Length(AUse);
  Result:= (Head > 0) and (AStem[Head] = '.')
    and CompareMem(PChar(AStem) + Head, PChar(AUse), Length(AUse) * SizeOf(Char));
end;

function NamesUnit(const AStem, AUse: string): Boolean;
begin
  Result:= (AUse = AStem) or EndsWithUnit(AStem, AUse);
end;

function InUses(const AStem: string; const AUses: TArray<string>): Boolean;
begin
  for var I: Integer:= 0 to High(AUses) do
    if NamesUnit(AStem, AUses[I]) then Exit(True);
  Result:= False;
end;

constructor TLibraryOracleLookup.Create(const AStores: TArray<ISymbolStore>);
begin
  inherited Create;
  FStores   := AStores;
  FTypes    := TDictionary<string, TArray<TLibCand>>.Create;
  FValues   := TDictionary<string, TArray<TLibCand>>.Create;
  FRoutines := TDictionary<string, TArray<TLibCand>>.Create;
  FKids     := TDictionary<string, TArray<TSymbol>>.Create;
  FAncestors:= TDictionary<string, TArray<TTypeAncestor>>.Create;
  FStems    := TDictionary<string, string>.Create;
  FFileUses := TDictionary<string, TArray<string>>.Create;
  FHelperMembers:= TDictionary<string, string>.Create;
  FHelperTypes  := TDictionary<string, TArray<TLibCand>>.Create;
  FAliases      := TDictionary<string, TArray<TLibCand>>.Create;
  FOverlay      := -1;
  FShadow       := TDictionary<string, Boolean>.Create;
  FAdmits       := TDictionary<string, Boolean>.Create;
  FCopies       := TDictionary<string, TArray<TSymbol>>.Create;
  FWideTypes    := TDictionary<string, TArray<TLibCand>>.Create;
  FGenMemo      := TDictionary<string, string>.Create;
end;

destructor TLibraryOracleLookup.Destroy;
begin
  FGenMemo.Free;
  FUnitNames.Free;
  FWideTypes.Free;
  FCopies.Free;
  FAdmits.Free;
  FShadow.Free;
  FAliases.Free;
  FHelperTypes.Free;
  FHelperMembers.Free;
  FFileUses.Free;
  FStems.Free;
  FAncestors.Free;
  FKids.Free;
  FRoutines.Free;
  FValues.Free;
  FTypes.Free;
  inherited Destroy;
end;

class function TLibraryOracleLookup.Key(AStore: Integer; AId: Int64): string;  // dl:ok method-order@1b89 -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: carried from 1.66 (the line was only touched by LOOPZERO-DL); moving method bodies is a move-only refactor with a merge-conflict cost, out of scope for a lint pass; re-hashed 2026-12-23 by ORACLESPLIT24 (class renamed by the split)
begin
  Result:= IntToStr(AStore) + '#' + IntToStr(AId);
end;

procedure TLibraryOracleLookup.SetShadow(const AProjectStore: ISymbolStore);
begin
  if (AProjectStore = nil) or (FOverlay >= 0) or (Length(FStores) = 0) or not AProjectStore.HasProjectCopies then Exit;
  for var R: TProjectCopyRow in AProjectStore.GetProjectCopies do
    if R.Path <> '' then FShadow.AddOrSetValue(LowerCase(R.Path), True);
  if FShadow.Count = 0 then Exit;
  FOverlay:= Length(FStores);
  FStores := FStores + [AProjectStore];
end;

function TLibraryOracleLookup.Admits(AStore: Integer; AFileId: Int64): Boolean;
begin
  if FOverlay < 0 then Exit(True);
  if (AStore < 0) or (AStore > High(FStores)) then Exit(False);
  var K: string:= Key(AStore, AFileId);
  if FAdmits.TryGetValue(K, Result) then Exit;
  { a copy is the overlay's to answer and never the library's; the overlay answers nothing else }
  Result:= FShadow.ContainsKey(LowerCase(FStores[AStore].GetFilePath(AFileId))) = (AStore = FOverlay);
  FAdmits.Add(K, Result);
end;

function TLibraryOracleLookup.CopyRows(AStore: Integer; ALibId: Int64): TArray<TSymbol>;
begin
  Result:= [];
  if (FOverlay < 0) or (AStore = FOverlay) or (AStore < 0) or (AStore > High(FStores)) then Exit;
  var K: string:= Key(AStore, ALibId);
  if FCopies.TryGetValue(K, Result) then Exit;
  var S: TSymbol:= FStores[AStore].GetSymbolById(ALibId);
  if S.Id > 0 then
    for var P: TSymbol in FStores[FOverlay].FindSymbolsByNameOfKinds(S.Name, TYPE_KINDS) do { 1.67 STORE-CASE }
      if (P.Kind in TYPE_KINDS) and SameText(P.QualifiedName, S.QualifiedName) and Admits(FOverlay, P.FileId) then
        Result:= Result + [P];
  FCopies.Add(K, Result);
end;

function TLibraryOracleLookup.CopyCand(const ARows: TArray<TSymbol>): TLibCand;
begin
  Result:= Default(TLibCand);
  if Length(ARows) = 0 then Exit;
  Result.Store   := FOverlay;
  Result.QName   := ARows[0].QualifiedName;
  Result.Name    := ARows[0].Name;
  Result.UnitStem:= UnitStemOf(FOverlay, ARows[0].FileId);
  Result.FileId  := ARows[0].FileId;
  Result.Kind    := ARows[0].Kind;
  Result.Sig     := ARows[0].Signature;
  Result.Spelling:= ARows[0].Name;
  Result.SeenIn  := [Result.UnitStem];
  for var P: TSymbol in ARows do Result.Ids:= Result.Ids + [P.Id];
end;

procedure TLibraryOracleLookup.NoteLocal(AStore: Integer; const AHit: TSymbol);
begin
  FLastHit     := AHit;
  FLastHitStore:= AStore;
  FLastHitIds  := nil;
  if (FOverlay >= 0) and (AStore = FOverlay) then FLastLocalId:= AHit.Id;
end;

function TLibraryOracleLookup.UnitStemOf(AStore: Integer; AFileId: Int64): string;
begin
  var K: string:= Key(AStore, AFileId);
  if FStems.TryGetValue(K, Result) then Exit;
  Result:= LowerCase(ChangeFileExt(ExtractFileName(FStores[AStore].GetFilePath(AFileId)), ''));
  FStems.Add(K, Result);
end;

function TLibraryOracleLookup.LibraryUses(AStore: Integer; AFileId: Int64): TArray<string>;
begin
  var K: string:= Key(AStore, AFileId);
  if FFileUses.TryGetValue(K, Result) then Exit;
  Result:= [UnitStemOf(AStore, AFileId), 'system', 'sysinit'];
  for var U: TUnitUse in FStores[AStore].GetUnitUsesForFile(AFileId) do
    Result:= Result + [LowerCase(U.UnitName)];
  FFileUses.Add(K, Result);
end;

function TLibraryOracleLookup.Collect(const AName: string; AKinds: TOracleKindSet;
  AFollowAlias: Boolean): TArray<TLibCand>;
var
  ByQName: TDictionary<string, Integer>;

  { ASeen: the unit that declares the name looked up }
  procedure Add(AStore: Integer; const S: TSymbol; const ASpelling, ASeen: string; AClassRef: Boolean = False);
  var
    Ix: Integer;
  begin
    if ByQName.TryGetValue(LowerCase(S.QualifiedName), Ix) then
    begin
      if not MatchStr(ASeen, Result[Ix].SeenIn) then Result[Ix].SeenIn:= Result[Ix].SeenIn + [ASeen];
      Result[Ix].ClassRef:= Result[Ix].ClassRef and AClassRef;
      if Result[Ix].Store = AStore then Result[Ix].Ids:= Result[Ix].Ids + [S.Id];
      Exit;
    end;
    var C: TLibCand:= Default(TLibCand);
    C.Store   := AStore;
    C.Ids     := [S.Id];
    C.QName   := S.QualifiedName;
    C.Name    := S.Name;
    C.UnitStem:= UnitStemOf(AStore, S.FileId);
    C.FileId  := S.FileId;
    C.Kind    := S.Kind;
    C.Sig     := S.Signature;
    C.Spelling:= ASpelling;
    C.ClassRef:= AClassRef;
    C.SeenIn  := [ASeen];
    ByQName.Add(LowerCase(S.QualifiedName), Length(Result));
    Result:= Result + [C];
  end;

begin
  Result := [];
  var Wanted: TSymbolKindFilter:= AKinds;
  if AFollowAlias then Wanted:= Wanted + [skTypeAlias, skClassRef]; { 2.11: `class of T` has the class members of T }
  ByQName:= TDictionary<string, Integer>.Create;
  try
    for var Si:= 0 to High(FStores) do
    begin
      if FStores[Si] = nil then Continue;
      { 1.67 STORE-CASE: every spelling. The exact lookup retried NOCASE only on
        zero rows, so a parameter `power` hid System.Math.Power from `power(...)`,
        and the lower-cased cache key (Cached) then served that answer to every
        other spelling in the run. }
      for var S: TSymbol in FStores[Si].FindSymbolsByNameOfKinds(AName, Wanted) do
      begin
        if not SameText(S.Name, AName) then Continue;
        { 1.67 COND-ORACLE: a copied file answers from the overlay only (SetShadow). }
        if not Admits(Si, S.FileId) then Continue;
        { Unit level only: a nested `TOuter.TDataSet` is not what `TDataSet` names. 1.69 149-RB2 (b): an
          enum VALUE of a unit-level enum is unit level too (`akTop` of `LibEnum.TAlignK`). }
        if not SameText(S.QualifiedName, UnitStemOf(Si, S.FileId) + '.' + S.Name)
           and not ((S.Kind = skEnumValue) and (skEnumValue in AKinds) and UnitLevelEnumValue(UnitStemOf(Si, S.FileId), S)) then
          Continue;
        if IsScopedValue(Si, S) then Continue;
        if S.Kind in AKinds then Add(Si, S, S.Name, UnitStemOf(Si, S.FileId))
        else if AFollowAlias and (S.Kind in [skTypeAlias, skClassRef]) then
          for var A: TTypeAncestor in Ancestors(Si, S.Id) do
          begin
            { Followed ONCE, through the alias's own ordinal-0 edge; an alias
              whose target is not a class / record / interface is ignored. }
            if (A.Ordinal = 0) and A.Resolved and (A.SymbolId > 0) then
            begin
              var T: TSymbol:= FStores[Si].GetSymbolById(A.SymbolId);
              if T.Kind not in AKinds then Break;
              if Admits(Si, T.FileId) then Add(Si, T, S.Name, UnitStemOf(Si, S.FileId), S.Kind = skClassRef) { spelled as the alias }
              else
                for var P: TSymbol in CopyRows(Si, T.Id) do Add(FOverlay, P, S.Name, UnitStemOf(Si, S.FileId), S.Kind = skClassRef); { the target's copy }
            end;
            Break;
          end;
      end;
    end;
  finally
    ByQName.Free;
  end;
end;

function TLibraryOracleLookup.Cached(ACache: TDictionary<string, TArray<TLibCand>>; const AName: string;
  AKinds: TOracleKindSet; AFollowAlias: Boolean): TArray<TLibCand>;
begin
  var K: string:= LowerCase(AName);
  if ACache.TryGetValue(K, Result) then Exit;
  Result:= Collect(AName, AKinds, AFollowAlias);
  ACache.Add(K, Result);
end;

class function TLibraryOracleLookup.SpelledAs(const ACands: TArray<TLibCand>; const ASpelling: string): TArray<TLibCand>;
begin
  Result:= [];
  for var C: TLibCand in ACands do
    if C.Spelling = ASpelling then Result:= Result + [C];
end;

function TLibraryOracleLookup.LastUsedOfSite(const ACands: TArray<TLibCand>; out AHit: TLibCand): Integer;
begin
  Result:= 0;
  AHit  := Default(TLibCand);
  var Best: Integer:= -1;
  for var C: TLibCand in ACands do
    for var U:= High(FSiteUses) downto 0 do
      if NamesUnit(C.UnitStem, FSiteUses[U]) then
      begin
        if U > Best then
        begin
          Best  := U;
          Result:= 1;
          AHit  := C;
        end
        else if U = Best then Inc(Result);
        Break;
      end;
  if Result <> 1 then AHit:= Default(TLibCand);
end;

{ 2.10: the values of an enum declared under SCOPEDENUMS ON have no bare name. }
function TLibraryOracleLookup.IsScopedValue(AStore: Integer; const AValue: TSymbol): Boolean;
begin
  Result:= (AValue.Kind = skEnumValue) and (AValue.ParentId > 0) and
    ContainsText(FStores[AStore].GetSymbolById(AValue.ParentId).Directives, 'scopedenums');
end;

class function TLibraryOracleLookup.UnitLevelEnumValue(const AStem: string; const AValue: TSymbol): Boolean;
begin
  var Q  : string:= LowerCase(AValue.QualifiedName);
  var Pre: string:= AStem + '.';
  Result:= Q.StartsWith(Pre) and Q.EndsWith('.' + LowerCase(AValue.Name))
           and (Copy(Q, Length(Pre) + 1, MaxInt).CountChar('.') = 1);
end;

function TLibraryOracleLookup.EnumMember(const AChain, AMember: string; const AVisible: TArray<string>): string;
var
  E  : TLibCand;
  Why: string  ;
begin
  Result:= '';
  var Segs  : TArray<string>:= AChain.Split(['.']);
  var Leaf  : string:= Trim(Segs[High(Segs)]);
  var Prefix: string:= LowerCase(string.Join('.', Segs, 0, High(Segs)));
  var Cands : TArray<TLibCand>:= [];
  for var C: TLibCand in Cached(FWideTypes, Leaf, WIDE_TYPE_KINDS, False) do
    if (C.Kind = skEnum)
       and (if Prefix = '' then Reaches(C.UnitStem, AVisible) else (C.UnitStem = Prefix) or C.UnitStem.EndsWith('.' + Prefix)) then
      Cands:= Cands + [C];
  if not Pick(Cands, AVisible, E, Why, nil, Leaf) then Exit;
  for var S: TSymbol in FStores[E.Store].FindSymbolsByNameOfKinds(AMember, [skEnumValue]) do
    if (S.Kind = skEnumValue) and SameText(S.QualifiedName, E.QName + '.' + S.Name) then Exit(S.QualifiedName);
end;

function TLibraryOracleLookup.Pick(const ACands: TArray<TLibCand>; const AUses: TArray<string>;
  out ACand: TLibCand; out AReason: string; const ADeclUses: TArray<string>; const ASpelling: string): Boolean;
var
  Hits: Integer;
begin
  { 1.67 STORE-CASE: ACands holds every spelling of the name. The ones spelled as the site
    spells it decide first -- the set, and so the answer, the exact-case lookup gave -- and the
    other spellings take part only when those give none. }
  if ASpelling <> '' then
  begin
    var Exact: TArray<TLibCand>:= SpelledAs(ACands, ASpelling);
    if (Length(Exact) > 0) and (Length(Exact) < Length(ACands))
       and Pick(Exact, AUses, ACand, AReason, ADeclUses) then Exit(True);
  end;
  Result := False;
  AReason:= '';
  ACand  := Default(TLibCand);
  if Length(ACands) = 0 then
  begin
    AReason:= R_NO_TYPE;
    Exit;
  end;
  if Length(ACands) = 1 then
  begin
    ACand:= ACands[0];
    Exit(True);
  end;
  Hits:= 0;
  for var C: TLibCand in ACands do
    if Seen(C, AUses, True) then
    begin
      Inc(Hits);
      ACand:= C;
    end;
  { 149 RB2 item 3: a tie among the program-wide visible set is re-decided on the file's own uses. }
  if (Hits > 1) and (FOwnUses <> nil) then
  begin
    Hits:= 0;
    for var C: TLibCand in ACands do
      if Seen(C, FOwnUses + ['system', 'sysinit']) then
      begin
        Inc(Hits);
        ACand:= C;
      end;
    if Hits = 0 then Hits:= 2; // none of the tie is in the own uses: stays ambiguous
  end;
  { 150-RS1 (5): a tie left is decided at the declaration -- the unit used LAST wins. }
  if (Hits > 1) and (ADeclUses <> nil) then
  begin
    var Best: Integer:= -1;
    Hits:= 0;
    for var C: TLibCand in ACands do
      for var U:= High(ADeclUses) downto 0 do
        if Seen(C, [ADeclUses[U]]) then
        begin
          if U > Best then
          begin
            Best := U;
            Hits := 1;
            ACand:= C;
          end
          else if U = Best then Inc(Hits);
          Break;
        end;
    if Hits = 0 then Hits:= 2;
  end;
  Result:= Hits = 1;
  if not Result then
  begin
    AReason:= R_AMBIGUOUS;
    ACand  := Default(TLibCand);
  end;
end;

function TLibraryOracleLookup.Reaches(const AStem: string; const AUses: TArray<string>): Boolean;
begin
  Result:= InUses(AStem, AUses) and (not AStem.StartsWith(FMX_SCOPE) or ScopeVisible(AStem, AUses));
end;

function TLibraryOracleLookup.ScopeVisible(const AStem: string; const AUses: TArray<string>): Boolean;
begin
  if (FNamespaces = nil) and not AStem.StartsWith(FMX_SCOPE) then Exit(True);
  for var U: string in AUses do
  begin
    if U = AStem then Exit(True);
    if EndsWithUnit(AStem, U) then
    begin
      var Prefix: string:= Copy(AStem, 1, Length(AStem) - Length(U) - 1);
      if U.Contains('.') then Exit(True);
      for var N: string in FNamespaces do
        if N = Prefix then Exit(True);
    end;
  end;
  Result:= False;
end;

{ 150-RS1 (2): the number of top-level generic arguments of the first `<..>` group in ATypeText --
  `TList<TBinder>` 1, `TDictionary<string, TList<X>>` 2, `TList` and `<>` 0. }
function GenericArity(const ATypeText: string): Integer;
begin
  Result:= 0;
  var Lt: Integer:= Pos('<', ATypeText);
  if Lt = 0 then Exit;
  var Depth: Integer:= 0;
  var Empty: Boolean:= True;
  for var I: Integer:= Lt to Length(ATypeText) do
  begin
    case ATypeText[I] of
      '<': Inc(Depth);
      '>':
        begin
          Dec(Depth);
          if Depth = 0 then Break;
        end;
      ',': if Depth = 1 then Inc(Result);
    else
      Empty:= Empty and (ATypeText[I] = ' ');
    end;
  end;
  Result:= if Empty then 0 else Result + 1;
end;

function TLibraryOracleLookup.PickType(const ATypeText: string; const AUses: TArray<string>;
  out ACand: TLibCand; out AReason: string): Boolean;
begin
  var Leaf: string:= NormalizeTypeLeaf(ATypeText);
  if (Leaf = '') or Leaf.StartsWith('^') then
  begin
    ACand  := Default(TLibCand);
    AReason:= R_NO_TYPE;
    Exit(False);
  end;
  var Cands: TArray<TLibCand>:= Cached(FTypes, Leaf, TYPE_KINDS, True);
  { 150-RS1 (2): a text WITH generic arguments (`TList<TBinder>`) names only a generic declaration of
    that arity -- System.Classes' plain TList is not a candidate. No declaration of the arity: unchanged. }
  { 150-RS1 (5): DeclUses describes the receiver's OWN declaration, so it is consumed by this first pick --
    a pending member step after it reads a library declaration's text, not the project's. }
  var Decl: TArray<string>:= FDeclUses;
  FDeclUses:= nil;
  var Arity: Integer:= GenericArity(ATypeText);
  if (Arity = 0) and (Decl <> nil) then
  begin
    var Plain: TArray<TLibCand>:= [];
    for var C: TLibCand in Cands do
      if FStores[C.Store].GetSymbolById(C.Ids[0]).GenericParams = '' then Plain:= Plain + [C];
    if Length(Plain) > 0 then Cands:= Plain;
  end
  else if Arity > 0 then
  begin
    var Generic: TArray<TLibCand>:= [];
    for var C: TLibCand in Cands do
      if GenericArity('<' + FStores[C.Store].GetSymbolById(C.Ids[0]).GenericParams + '>') = Arity then
        Generic:= Generic + [C];
    if Length(Generic) > 0 then Cands:= Generic;
  end;
  Result:= Pick(Cands, AUses, ACand, AReason, Decl, Leaf);
end;

{ E-RECV-UNDECIDABLE D08: True when ATypeText names a dynamic array type: `TArray<X>` (the
  generic arguments do not matter) or a library alias whose every visible declaration is
  `array of ..`, directly or through at most MAX_ALIAS_HOPS further aliases
  (`TBytes = TArray<Byte>`). A name that is also a visible class / record / interface, or that
  no visible alias declares, is not one. }
{ A visible class / record / interface the type text can name: a text WITH generic arguments
  (`TArray<Integer>`) names only a generic declaration, so System.Generics.Collections' plain
  `TArray` class does not hide System's `TArray<T> = array of T`. }
function TLibraryOracleLookup.NamesVisibleType(const AText, ALeaf: string; const AUses: TArray<string>): Boolean;
begin
  Result:= False;
  var Generic: Boolean:= AText.Contains('<');
  for var C: TLibCand in VisibleOf(Cached(FTypes, ALeaf, TYPE_KINDS, True), AUses) do
    if not Generic or (FStores[C.Store].GetSymbolById(C.Ids[0]).GenericParams <> '') then Exit(True);
end;

{ The candidates a UNIT-QUALIFIED text can mean (`SysUtils.TBytes` -> System.SysUtils's, as
  Spring writes it): declared in a unit whose name is the qualifier or ends with `.qualifier`.
  An unqualified text keeps every candidate. }
class function TLibraryOracleLookup.InQualifier(const AText: string; const ACands: TArray<TLibCand>): TArray<TLibCand>;
begin
  var Plain: string:= AText;
  var Lt: Integer:= Pos('<', Plain);
  if Lt > 0 then Plain:= Copy(Plain, 1, Lt - 1);
  var Dot: Integer:= Plain.LastIndexOf('.');
  if Dot < 0 then Exit(ACands);
  var Q: string:= LowerCase(Trim(Copy(Plain, 1, Dot)));
  Result:= [];
  for var C: TLibCand in ACands do
    if InUnit(C, Q) then Result:= Result + [C];
end;

function TLibraryOracleLookup.IsDynArrayType(const ATypeText: string; const AUses: TArray<string>;
  ADepth: Integer): Boolean;
begin
  var Text: string:= Trim(ATypeText);
  if Text.ToLower.StartsWith('array of') then Exit(True);
  var Leaf: string:= NormalizeTypeLeaf(Text);
  { Too deep, not a plain name, or a visible class / record / interface the text can name. }
  if (ADepth > MAX_ALIAS_HOPS) or (Leaf = '') or Leaf.StartsWith('^') or NamesVisibleType(Text, Leaf, AUses) then
    Exit(False);
  var Seen: TArray<TLibCand>:= InQualifier(Text, VisibleOf(Cached(FAliases, Leaf, [skTypeAlias], False), AUses));
  Result:= Length(Seen) > 0;
  for var C: TLibCand in Seen do
    Result:= Result and IsDynArrayType(C.Sig, LibraryUses(C.Store, C.FileId) + [IMPLICIT_ROOT_UNIT], ADepth + 1);
end;

function TLibraryOracleLookup.Kids(AStore: Integer; AId: Int64): TArray<TSymbol>;
begin
  var K: string:= Key(AStore, AId);
  if FKids.TryGetValue(K, Result) then Exit;
  Result:= [];
  var Rows: TArray<TSymbol>:= WithPlainNames(FStores[AStore].FindAllChildSymbols(AId));
  var Hidden: Integer:= 0;
  for var I: Integer:= 0 to High(Rows) do
    if RunsByItself(Rows[I]) then Inc(Hidden) else if Hidden > 0 then Rows[I - Hidden]:= Rows[I];
  SetLength(Rows, Length(Rows) - Hidden); { 2.16: no code names a class constructor }
  Result:= Rows;
  FKids.Add(K, Result);
end;

function TLibraryOracleLookup.Ancestors(AStore: Integer; AId: Int64): TArray<TTypeAncestor>;
begin
  var K: string:= Key(AStore, AId);
  if FAncestors.TryGetValue(K, Result) then Exit;
  Result:= FStores[AStore].GetTransitiveAncestors(AId);
  FAncestors.Add(K, Result);
end;

function TLibraryOracleLookup.VisitLinks(const ACand: TLibCand; ADepth: Integer): TArray<TOracleLink>;

  procedure AddLink(AStore: Integer; AId: Int64);
  var
    L: TOracleLink;
  begin
    L.Store:= AStore;
    L.Id   := AId;
    Result := Result + [L];
  end;

var
  Beyond: TDictionary<Int64, Boolean>;
begin
  Result:= [];
  for var Id: Int64 in ACand.Ids do AddLink(ACand.Store, Id);
  if FOverlay < 0 then
  begin
    { No project copy: the store's own transitive chain, as before 1.67. }
    for var Id: Int64 in ACand.Ids do
      for var A: TTypeAncestor in Ancestors(ACand.Store, Id) do
        if A.Resolved and (A.SymbolId > 0) then AddLink(ACand.Store, A.SymbolId);
    Exit;
  end;
  if ADepth > MAX_COPY_HOPS then Exit;
  if ACand.Store = FOverlay then
  begin
    { The copy's own chain: its resolved ancestors that are copies too, then a parent the project does
      not hold, named from the copy's uses, looked up in the library (a root name is ImplicitRootMember's). }
    for var Id: Int64 in ACand.Ids do
      for var A: TTypeAncestor in Ancestors(FOverlay, Id) do
        if A.Resolved and (A.SymbolId > 0) then
        begin
          if Admits(FOverlay, A.FileId) then AddLink(FOverlay, A.SymbolId);
        end
        else if not IsRootAncestorName(A.Name) then
        begin
          var Parent: TLibCand;
          var Why   : string;
          var Decl  : TArray<string>:= FDeclUses; { PickType consumes DeclUses: it belongs to the receiver's pick }
          FDeclUses:= nil;
          try
            if PickType(A.Name, LibraryUses(FOverlay, ACand.FileId) + [IMPLICIT_ROOT_UNIT, 'sysinit'], Parent, Why) then
              Result:= Result + VisitLinks(Parent, ADepth + 1);
          finally
            FDeclUses:= Decl;
          end;
        end;
    Exit;
  end;
  { A library type: its chain up to an ancestor in a copied file, which the copy (and the copy's chain)
    replaces; what the library reaches THROUGH that ancestor is the library build's chain, dropped. }
  Beyond:= TDictionary<Int64, Boolean>.Create;
  try
    for var Id: Int64 in ACand.Ids do
      for var A: TTypeAncestor in Ancestors(ACand.Store, Id) do
        if A.Resolved and (A.SymbolId > 0) and not Admits(ACand.Store, A.FileId) then
          for var B: TTypeAncestor in Ancestors(ACand.Store, A.SymbolId) do
            if B.SymbolId > 0 then Beyond.AddOrSetValue(B.SymbolId, True);
    for var Id: Int64 in ACand.Ids do
      for var A: TTypeAncestor in Ancestors(ACand.Store, Id) do
      begin
        if not A.Resolved or (A.SymbolId <= 0) or Beyond.ContainsKey(A.SymbolId) then Continue;
        if Admits(ACand.Store, A.FileId) then AddLink(ACand.Store, A.SymbolId)
        else
        begin
          var Rows: TArray<TSymbol>:= CopyRows(ACand.Store, A.SymbolId);
          if Length(Rows) > 0 then Result:= Result + VisitLinks(CopyCand(Rows), ADepth + 1);
        end;
      end;
  finally
    Beyond.Free;
  end;
end;

function TLibraryOracleLookup.DeclaringMember(const ACand: TLibCand; const AName: string; out AHit: TSymbol): Boolean;
var
  HitStore: Integer;
begin
  Result:= DeclaringMember(ACand, AName, AHit, HitStore);
end;

function TLibraryOracleLookup.DeclaringMember(const ACand: TLibCand; const AName: string; out AHit: TSymbol;
  out AHitStore: Integer): Boolean;
begin
  AHit     := Default(TSymbol);
  AHitStore:= ACand.Store;
  for var L: TOracleLink in VisitLinks(ACand, 0) do
    for var S: TSymbol in Kids(L.Store, L.Id) do
      if SameText(S.Name, AName) and (S.Kind <> skParam)
         { a bare name (SiteUses is set around those alone) never means the private member of a library class }
         and ((FSiteUses = nil) or (L.Store = FOverlay) or not ContainsText(S.Modifiers, 'private')) then
      begin
        AHit     := S;
        AHitStore:= L.Store;
        Exit(True);
      end;
  Result:= ImplicitRootMember(ACand, AName, AHit, AHitStore);
end;

{ The last step of a class's chain, which no ancestor row records when the class has no
  written parent: TObject. Only for a class (an interface or record has no such root) and
  only when every written ancestor resolved: an unknown parent may redeclare the member. }
function TLibraryOracleLookup.ImplicitRootMember(const ACand: TLibCand; const AName: string; out AHit: TSymbol;
  out AHitStore: Integer): Boolean;
begin
  Result   := False;
  AHit     := Default(TSymbol);
  AHitStore:= ACand.Store;
  if ACand.Kind <> skClass then Exit;
  for var Id: Int64 in ACand.Ids do
    for var A: TTypeAncestor in Ancestors(ACand.Store, Id) do
      if not A.Resolved and not IsRootAncestorName(A.Name) then Exit;
  for var T: TLibCand in Cached(FTypes, IMPLICIT_ROOT_CLASS, TYPE_KINDS, True) do
    if T.UnitStem = IMPLICIT_ROOT_UNIT then
      for var Id: Int64 in T.Ids do
        for var S: TSymbol in Kids(T.Store, Id) do
          if SameText(S.Name, AName) and (S.Kind <> skParam) then
          begin
            AHit     := S;
            AHitStore:= T.Store;
            Exit(True);
          end;
end;

function TLibraryOracleLookup.Seen(const ACand: TLibCand; const AUses: TArray<string>; AStrict: Boolean): Boolean;
begin
  Result:= False;
  for var Stem: string in ACand.SeenIn do
  begin
    Result:= if AStrict then InUses(Stem, AUses) and ScopeVisible(Stem, AUses) else Reaches(Stem, AUses);
    if Result then Exit;
  end;
end;

class function TLibraryOracleLookup.InUnit(const ACand: TLibCand; const AQualifier: string; AWhole: Boolean): Boolean;
begin
  Result:= False;
  for var Stem: string in ACand.SeenIn do
    if (Stem = AQualifier) or (not AWhole and Stem.EndsWith('.' + AQualifier)) then Exit(True);
end;

function TLibraryOracleLookup.VisibleOf(const ACands: TArray<TLibCand>; const AUses: TArray<string>): TArray<TLibCand>;
begin
  Result:= [];
  for var C: TLibCand in ACands do
    if Seen(C, AUses) then Result:= Result + [C];
end;

{ How many qualified routines named AMember live in a unit the file uses whose name is AChain,
  written whole (`System.SysUtils`) or as the suffix InUses accepts (`SysUtils`). }
function TLibraryOracleLookup.UnitRoutine(const AChain, AMember: string; const AUses: TArray<string>;
  out AQName: string): Integer;
begin
  Result:= 0;
  AQName:= '';
  var Lc: string:= LowerCase(AChain);
  for var R: TLibCand in VisibleOf(Cached(FRoutines, AMember, ROUTINE_KINDS, False), AUses) do
    if (R.UnitStem = Lc) or R.UnitStem.EndsWith('.' + Lc) then
    begin
      Inc(Result);
      AQName:= R.QName;
      { the id only: most routines bound here are never asked about }
      FLastHit     := Default(TSymbol);
      FLastHit.Id  := R.Ids[0];
      FLastHitIds  := R.Ids;
      FLastHitStore:= R.Store;
    end;
end;

function TLibraryOracleLookup.UnitValue(const AChain, AMember: string; const AUses: TArray<string>;
  out AQName: string): Integer;
begin
  Result:= 0;
  AQName:= '';
  var Lc: string:= LowerCase(AChain);
  for var V: TLibCand in VisibleOf(Cached(FValues, AMember, VALUE_KINDS, False), AUses) do
    if (V.UnitStem = Lc) or V.UnitStem.EndsWith('.' + Lc) then
    begin
      Inc(Result);
      AQName:= V.QName;
    end;
end;

function TLibraryOracleLookup.UnitDeclaresType(const AUnit, ALeaf: string): Boolean;
begin
  Result:= False;
  if (AUnit = '') or (ALeaf = '') then Exit;
  for var C: TLibCand in Cached(FTypes, ALeaf, TYPE_KINDS, True) + Cached(FWideTypes, ALeaf, WIDE_TYPE_KINDS, False) do
    if NamesUnit(C.UnitStem, LowerCase(AUnit)) and SameText(C.QName, C.UnitStem + '.' + C.Name) then Exit(True);
end;

function TLibraryOracleLookup.NamesLibraryUnit(const AUnit: string): Boolean;
begin
  if FUnitNames = nil then
  begin
    FUnitNames:= TDictionary<string, Boolean>.Create;
    for var Store: ISymbolStore in FStores do
      for var Id: Int64 in Store.GetUnitFileIds do
      begin
        var Stem: string:= LowerCase(ChangeFileExt(ExtractFileName(Store.GetFilePath(Id)), ''));
        FUnitNames.AddOrSetValue(Stem, True);
        for var I: Integer:= 1 to Length(Stem) do
          if Stem[I] = '.' then FUnitNames.AddOrSetValue(Copy(Stem, I + 1, MaxInt), True);
      end;
  end;
  Result:= FUnitNames.ContainsKey(LowerCase(AUnit));
end;

function TLibraryOracleLookup.UnitDeclaresName(const AUnit, AName: string; out AAllOverload: Boolean): Boolean;
begin
  Result      := False;
  AAllOverload:= True;
  if (Length(FStores) = 0) or (AUnit = '') or (AName = '') then Exit;
  var Lc: string:= LowerCase(AUnit);
  for var C: TLibCand in Cached(FRoutines, AName, ROUTINE_KINDS, False) + Cached(FValues, AName, VALUE_KINDS, False) do
  begin
    if not NamesUnit(C.UnitStem, Lc) then Continue;
    for var Id: Int64 in C.Ids do
    begin
      var S: TSymbol:= FStores[C.Store].GetSymbolById(Id);
      if SameText(S.Section, 'implementation') then Continue;
      Result      := True;
      AAllOverload:= AAllOverload and ContainsText(' ' + S.Directives + ' ', ' overload ');
    end;
  end;
  if not Result then AAllOverload:= False;
end;

end.
