unit DRagLint.Index.DispatchResolver;

/// <summary>R1 of docs\superpowers\specs\2026-10-26-extract-polymorphic-form-launches.md:
/// derives the two polymorphism tables the calls stage cannot express --
/// dispatch_edges (base method -> override / implementing method) and
/// classref_args (call site -> class passed to a `class of` parameter).</summary>
/// <remarks>
/// Both are DERIVED from rows the parse already wrote (symbols, type_ancestors,
/// call_edges, refs) plus the call-site source text for classref_args. The
/// resolver only READS; TSQLiteSymbolStore.ResolveDispatch wipes and writes.
/// </remarks>

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  DRagLint.Core.Interfaces;

const
  /// <summary>dispatch_edges.kind of a class-chain override.</summary>
  DISPATCH_KIND_OVERRIDE   = 'override';
  /// <summary>dispatch_edges.kind of an interface method -> its implementing class method.</summary>
  DISPATCH_KIND_IMPLEMENTS = 'implements';
  /// <summary>dispatch_edges.kind of an interface -> the class PROPERTY that
  /// delegates it (`property Job: IJob read FJob implements IJob;`). Base is the
  /// INTERFACE symbol, impl the property; its parent is the delegating class.</summary>
  DISPATCH_KIND_DELEGATES  = 'delegates';
  /// <summary>Confidence of a row with exactly one candidate.</summary>
  DISPATCH_CONF_CERTAIN    = 'certain';
  /// <summary>Confidence of a row whose name matched more than one candidate (all are written).</summary>
  DISPATCH_CONF_AMBIGUOUS  = 'ambiguous';

type
  /// <summary>One dispatch_edges row.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.AddEdge (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.Create (DRagLint.Index.DispatchResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveDispatch (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.Index.DispatchResolver, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDispatchEdge = record
    BaseId    : Int64;
    ImplId    : Int64;
    Kind      : string;
    Confidence: string;
  end;

  /// <summary>One classref_args row.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.DispatchResolver.pas) ?, declaration (DRagLint.Storage.SQLite.pas) ?, DRagLint.Index.DispatchResolver.TDispatchResolver.Create (DRagLint.Index.DispatchResolver.pas) ?, DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveClassRefArgs (DRagLint.Index.DispatchResolver.pas) ?, DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveLibraryCalleeClassRefArgs (DRagLint.Index.DispatchResolver.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.Index.DispatchResolver, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TClassRefArg = record
    RefId     : Int64;
    ArgIndex  : Integer;
    ParamId   : Int64;
    ClassId   : Int64;
    Confidence: string;
    { 1.69 CLASSREF-LIB: the names, for a class or a callee parameter that lives in a LIBRARY store
      (its id is then 0 and the row is stored by name). '' = take the name of the id from symbols. }
    ClassQName: string;
    ParamQName: string;
  end;

  /// <summary>Rows written and every decline, by reason, for the ResolveLog line.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.DispatchResolver.pas) ?, DRagLint.Index.DispatchResolver.TDispatchResolver.Run (DRagLint.Index.DispatchResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveDispatch (DRagLint.Storage.SQLite.pas) ?</para>
  /// <para>Used in units: DRagLint.Index.DispatchResolver, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDispatchCounters = record
    Overrides   : Integer; // dispatch_edges rows of kind override
    Implements  : Integer; // dispatch_edges rows of kind implements
    ClassRefArgs: Integer; // classref_args rows
    Delegates   : Integer; // dispatch_edges rows of kind delegates
    NoBase      : Integer; // an override whose chain ends without a virtual of that name
    External    : Integer; // the chain reaches an ancestor with no local id (library) first
    NoImpl      : Integer; // an interface method no method of the implementing chain answers
    Generic     : Integer; // (class, generic interface) pairs resolved by bare name (skipped before resolver 1.17.0-alpha)
    Indirect    : Integer; // a classref argument that is not a bare class name (variable, call, ClassType)
    Stale       : Integer; // a call site in a file changed since it was indexed
    Unread      : Integer; // a call site whose argument list could not be read
  end;

  /// <summary>Builds dispatch_edges and classref_args in memory from one index.</summary>
  /// <remarks>
  /// Maps are built once per Run. Not thread-safe. Owns nothing it
  /// is given; AConn and AStore must outlive the instance.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveDispatch (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDispatchResolver = class
  strict private
    type
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Used by: declaration (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.CollectByName (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.Create (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.LoadTypes (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveOverrides (DRagLint.Index.DispatchResolver.pas) (+1 more)</para>
      /// <para>Used in units: DRagLint.Index.DispatchResolver</para>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddClause"/>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddEdge"/>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ArityMatches"/>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ClassByName"/>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ClauseTarget"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      TMeth = record
        Id       : Int64;
        Name     : string; // lower-case
        Signature: string;
        IsVirtual: Boolean;
        Override_: Boolean;
      end;
      { A method-resolution clause `procedure IJob.Execute = RunJob;` of one
        class (METHRES-DISPATCH). All three names lower-case and bare. }
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Used by: declaration (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.AddClause (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.ClauseTarget (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.Create (DRagLint.Index.DispatchResolver.pas)</para>
      /// <para>Used in units: DRagLint.Index.DispatchResolver</para>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddClause"/>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddEdge"/>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ArityMatches"/>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ClassByName"/>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ClauseTarget"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      TClause = record
        IntfName: string;
        MethName: string;
        Target  : string;
      end;
      { A delegating property's `implements` name (lower-case, bare) and its id. }
      /// <summary><!-- drag-lint:auto sum -->A delegating property's `implements` name
      /// (lower-case, bare) and its id.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Used by: declaration (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.Create (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.DelegatedInterfaces (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.LoadDelegates (DRagLint.Index.DispatchResolver.pas)</para>
      /// <para>Used in units: DRagLint.Index.DispatchResolver</para>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddClause"/>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddEdge"/>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ArityMatches"/>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ClassByName"/>
      /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ClauseTarget"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      TDelegate = record
        IntfName: string;
        PropId  : Int64;
      end;
    var
      FConn       : TFDConnection;
      FStore      : ISymbolStore;
      FExtraStores: TArray<ISymbolStore>;
      FKindOf     : TDictionary<Int64, string>;                    // class/interface id -> kind
      FGenericOf  : TDictionary<Int64, Boolean>;                   // interface id -> generic
      FIntfName   : TDictionary<Int64, string>;                    // interface id -> lower-case bare name
      FClauses    : TObjectDictionary<Int64, TList<TClause>>;      // class id -> its method-resolution clauses
      FDelegates  : TObjectDictionary<Int64, TList<TDelegate>>;    // class id -> its delegating properties
      FMethods    : TObjectDictionary<Int64, TList<TMeth>>;        // type id -> its methods
      FParentOf   : TDictionary<Int64, Int64>;                     // class id -> ordinal-0 ancestor id (0 = unresolved row)
      FIntfsOf    : TObjectDictionary<Int64, TList<Int64>>;        // type id -> resolved interface ancestors
      FUsedFiles  : TObjectDictionary<Int64, TDictionary<Int64, Boolean>>;
      FLines      : TDictionary<Int64, TArray<string>>;
      FStaleFiles : TDictionary<Int64, Boolean>;
      FEdges      : TList<TDispatchEdge>;
      FArgs       : TList<TClassRefArg>;
      FEdgeKeys   : TDictionary<string, Boolean>;
      FCounters   : TDispatchCounters;
      FNameQueries: Integer;                                       // symbols reads for class / class-ref names in this Run
      { 2.1 FACTSPEED3: every class by lower-cased name, (id, file id) in the order ClassByName's query
        answered one name (path NOCASE, start_line, id); nil until the first ClassByName of a Run. }
      FClassesByName: TObjectDictionary<string, TList<TPair<Int64, Int64>>>;
      { 2.2 PERF22B: IsClassRefTypeName's one probe, prepared on its first use and reopened per distinct name. }
      FClassRefQ: TFDQuery;
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.Run (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.DispatchResolver.TDispatchResolver.AddClause, DRagLint.Storage.FastRows.TFastRows.Create, DRagLint.Storage.FastRows.TFastRows.Int, DRagLint.Storage.FastRows.TFastRows.IsNull, DRagLint.Storage.FastRows.TFastRows.Next, DRagLint.Storage.FastRows.TFastRows.Text, Int64, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue (+6 more)</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 92 lines (full implementation)</para>
    /// <para>SQL: reads SYMBOLS, TYPE_ANCESTORS</para>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddClause"/>
    /// <seealso cref="DRagLint.Storage.FastRows.TFastRows.Create"/>
    /// <seealso cref="DRagLint.Storage.FastRows.TFastRows.Int"/>
    /// <seealso cref="DRagLint.Storage.FastRows.TFastRows.IsNull"/>
    /// <seealso cref="DRagLint.Storage.FastRows.TFastRows.Next"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadTypes;
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.Run (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: System.Classes.TStrings.SetTextStr, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>SQL: reads UNIT_USES</para>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadUses;
    /// <param name="ABaseSig"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AImplSig"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: not (BKnown and IKnown) or
    /// ((BMin = IMin) and (BMax = IMax)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.CollectByName (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveOverrides (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.SignatureArityRange, System.SysUtils.Trim</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Index.CallResolver.SignatureArityRange"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddClause"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ClassByName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function  ArityMatches(const ABaseSig, AImplSig: string): Boolean; static;
    /// <param name="ABaseSig"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AHits"><!-- drag-lint:auto type -->TList&lt;Int64&gt;</param>
    /// <param name="AHitSigs"><!-- drag-lint:auto type -->TList&lt;string&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveImplements (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.CallResolver.ParamTypeKey, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.GetItem</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Index.CallResolver.ParamTypeKey"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Clear"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddClause"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure NarrowByParamTypes(const ABaseSig: string; AHits: TList<Int64>; AHitSigs: TList<string>); static;
    /// <param name="ABase"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AImpl"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AKind"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AConf"><!-- drag-lint:auto type -->const string</param>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.DelegatedInterfaces (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveImplements (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveOverrides (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TList.Add, System.SysUtils.IntToStr/1</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.SysUtils.IntToStr"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddClause"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddEdge(ABase, AImpl: Int64; const AKind, AConf: string);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.Run (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.DispatchResolver.TDispatchResolver.AddEdge, DRagLint.Index.DispatchResolver.TDispatchResolver.ArityMatches, System.Generics.Collections.TDictionary.GetEnumerator, System.Generics.Collections.TDictionary.TPairEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TPairEnumerator.MoveNext, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 48 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ArityMatches"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TPairEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TPairEnumerator.MoveNext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ResolveOverrides;
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.Run (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.DispatchResolver.TDispatchResolver.AddEdge, DRagLint.Index.DispatchResolver.TDispatchResolver.ClauseTarget, DRagLint.Index.DispatchResolver.TDispatchResolver.CollectByName, DRagLint.Index.DispatchResolver.TDispatchResolver.DelegatedInterfaces, DRagLint.Index.DispatchResolver.TDispatchResolver.NarrowByParamTypes, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetEnumerator (+15 more)</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 76 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ClauseTarget"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.CollectByName"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.DelegatedInterfaces"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.NarrowByParamTypes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ResolveImplements;
    /// <param name="AClassId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ADottedName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ASig"><!-- drag-lint:auto type -->const string</param>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto -->METHRES-DISPATCH: ADottedName is the clause row's lower-cased name
    /// (`ijob.execute`, `ifoo&lt;t&gt;.bar`, `unit.ijob.execute`), ASig its signature (`= RunJob`).
    /// Records (ijob, execute, runjob) for AClassId.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.LoadTypes (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.DispatchResolver.LastSegment, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.SysUtils.LastDelimiter, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.IndexOf/1, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <seealso cref="DRagLint.Index.DispatchResolver.LastSegment"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddClause(AClassId: Int64; const ADottedName, ASig: string);
    /// <summary><!-- drag-lint:auto sum -->D2: every property whose directives read
    /// `implements IA,IB`, by class.</summary>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.Run (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.DispatchResolver.LastSegment, System.Classes.TStrings.SetTextStr, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.IndexOf/1, System.SysUtils.TStringHelper.Split/2</para>
    /// <para>SQL: reads SYMBOLS</para>
    /// <seealso cref="DRagLint.Index.DispatchResolver.LastSegment"/>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadDelegates;
    /// <summary><!-- drag-lint:auto sum -->D2: writes one `delegates` edge per (listed
    /// interface, delegating property) of AClassId and returns the interfaces those
    /// cover, closed over interface ancestry. A name the class does not LIST is ignored
    /// (no edge, nothing covered). The caller owns the result.</summary>
    /// <param name="AClassId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ADirect"><!-- drag-lint:auto type -->const TList&lt;Int64&gt;</param>
    /// <returns><!-- drag-lint:auto -->TDictionary&lt;Int64, Boolean&gt; -- Observed:
    /// TDictionary&lt;Int64, Boolean&gt;.Create.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveImplements (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.DispatchResolver.TDispatchResolver.AddEdge, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.AddRange/1, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.Delete, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.Last, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <para>Owns returned: new (caller owns)</para>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddEdge"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function  DelegatedInterfaces(AClassId: Int64; const ADirect: TList<Int64>): TDictionary<Int64, Boolean>;
    /// <summary><!-- drag-lint:auto sum -->Does class AClassId itself (not an ancestor)
    /// remap AIntfId's AMethName?</summary>
    /// <param name="AClassId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AIntfId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AMethName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ATarget"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveImplements (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <para>Mutates: ATarget (out)</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddClause"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function  ClauseTarget(AClassId, AIntfId: Int64; const AMethName: string; out ATarget: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->The nearest methods named AName (lower-case)
    /// with ASig's arity on the class chain starting at AFromClass; stops at the first
    /// class that declares one.</summary>
    /// <param name="AFromClass"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ASig"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AHits"><!-- drag-lint:auto type -->TList&lt;Int64&gt;</param>
    /// <param name="AHitSigs"><!-- drag-lint:auto type -->TList&lt;string&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveImplements (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: DRagLint.Index.DispatchResolver.TDispatchResolver.ArityMatches, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ArityMatches"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CollectByName(AFromClass: Int64; const AName, ASig: string; AHits: TList<Int64>; AHitSigs: TList<string>);
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.Run (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Purity.LexCallArguments, DRagLint.Index.DispatchResolver.IsBareName, DRagLint.Index.DispatchResolver.LastSegment, DRagLint.Index.DispatchResolver.TDispatchResolver.ClassByName, DRagLint.Index.DispatchResolver.TDispatchResolver.IsClassRefTypeName, DRagLint.Index.DispatchResolver.TDispatchResolver.LibraryClassByName, DRagLint.Index.DispatchResolver.TDispatchResolver.LinesOf, DRagLint.Storage.FastRows.TFastRows.Create, DRagLint.Storage.FastRows.TFastRows.Int, DRagLint.Storage.FastRows.TFastRows.Next (+15 more)</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 120 lines (full implementation)</para>
    /// <para>SQL: reads CALL_EDGES, REFS, SYMBOLS</para>
    /// <seealso cref="DRagLint.Analysis.Purity.LexCallArguments"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.IsBareName"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.LastSegment"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ClassByName"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.IsClassRefTypeName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ResolveClassRefArgs;
    /// <param name="ATypeText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ACache"><!-- drag-lint:auto type -->TDictionary&lt;string, Boolean&gt;</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; not Q.IsEmpty; True.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveClassRefArgs (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveLibraryCalleeClassRefArgs.ParamsOf (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByNameOfKinds, DRagLint.Index.DispatchResolver.IsBareName, DRagLint.Index.DispatchResolver.LastSegment, System.Classes.TStrings.SetTextStr, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.StrUtils.StartsText, System.SysUtils.LowerCase/1, System.SysUtils.Trim</para>
    /// <para>SQL: reads SYMBOLS</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByNameOfKinds"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.IsBareName"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.LastSegment"/>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function  IsClassRefTypeName(const ATypeText: string; ACache: TDictionary<string, Boolean>): Boolean;
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: [];
    /// SL.ToStringArray.</returns>
    /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
    /// <exception cref="EFileNotFoundException"><!-- drag-lint:auto exc -->via DRagLint.Core.FileTime.FileMTimeUnix: Cannot read the last-write time of %s</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveClassRefArgs (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveLibraryCalleeClassRefArgs (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.ParsedText, DRagLint.Core.FileTime.FileMTimeUnix, DRagLint.Core.FileTime.SourceSha256, DRagLint.Core.FileTime.SourceStampOf, DRagLint.Core.Interfaces.ISymbolStore.FileIsUpToDate, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, System.Classes.TStringList.Create/0, System.Classes.TStrings.SetTextStr, System.Classes.TStrings.ToStringArray, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.TEncoding.GetANSI, System.SysUtils.TEncoding.GetString/1</para>
    /// <para>Catches: EFOpenError (swallowed); EInOutError (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Encoding.ParsedText"/>
    /// <seealso cref="DRagLint.Core.FileTime.FileMTimeUnix"/>
    /// <seealso cref="DRagLint.Core.FileTime.SourceSha256"/>
    /// <seealso cref="DRagLint.Core.FileTime.SourceStampOf"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FileIsUpToDate"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function  LinesOf(AFileId: Int64): TArray<string>;
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ASiteFile"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AConf"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: 0; InScope[0]; Ids[0]; if
    /// InScope.Count &gt; 0 then InScope[0].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveClassRefArgs (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveLibraryCalleeClassRefArgs (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: System.Classes.TStrings.SetTextStr, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.Generics.Collections.TObjectDictionary.Create/2, System.Generics.Collections.TPair.Create, System.SysUtils.LowerCase/1</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 77 lines (full implementation)</para>
    /// <para>SQL: reads FILES, SYMBOLS</para>
    /// <para>Mutates: AConf (out)</para>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function  ClassByName(const AName: string; ASiteFile: Int64; out AConf: string): Int64;
    /// <summary>1.69 CLASSREF-LIB: the LIBRARY class a bare class-reference argument names, when the
    /// project declares no class of that name -- a class of the name in a library store whose unit the
    /// site file uses (or System).</summary>
    /// <param name="AName">The bare class name of the argument.</param>
    /// <param name="ASiteFile">The file of the call site; its unit_uses rows decide visibility.</param>
    /// <param name="ASiteLine">The call's line: only a uses clause ABOVE it is visible (an interface-section
    /// site does not see the implementation uses), as for the library-read stream (SiteUsesInOrder).</param>
    /// <param name="AConf">Out: DISPATCH_CONF_CERTAIN for one visible class; DISPATCH_CONF_AMBIGUOUS
    /// when several used units declare one (the unit used LAST wins, as Delphi's scope rule does).</param>
    /// <returns>The library class's qualified name; '' when no library store is open or no used unit
    /// declares a class of that name.</returns>
    /// <remarks>
    /// Read only; no row is written here (ResolveClassRefArgs stores it by name).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveClassRefArgs (DRagLint.Index.DispatchResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveLibraryCalleeClassRefArgs (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: Copy, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByNameOfKinds, System.Classes.TStrings.SetTextStr, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.LastIndexOf, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Returns: ''; S.QualifiedName</para>
    /// <para>SQL: reads UNIT_USES</para>
    /// <para>Mutates: AConf (out)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByNameOfKinds"/>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.LastIndexOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function  LibraryClassByName(const AName: string; ASiteFile: Int64; ASiteLine: Integer; out AConf: string): string;
    /// <summary>1.69 CLASSREF-LIB (contract X3): class-reference arguments of calls to a LIBRARY routine
    /// (refs.external_target, no call edge) -- one row per class-ref parameter whose argument is a bare
    /// class name, stored by name (ParamId 0, ParamQName the library parameter).</summary>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// The callee must be ONE routine in the library stores (every row of the qualified name
    /// has the same signature: an overloaded callee is skipped, its argument cannot be matched to a
    /// parameter here). The class binds like ResolveClassRefArgs: the project's class by id, else
    /// LibraryClassByName. Counters as ResolveClassRefArgs (ClassRefArgs / Stale / Unread / Indirect).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.DispatchResolver.TDispatchResolver.Run (DRagLint.Index.DispatchResolver.pas)</para>
    /// <para>Calls: Default, DRagLint.Analysis.Purity.LexCallArguments, DRagLint.Index.DispatchResolver.IsBareName, DRagLint.Index.DispatchResolver.LastSegment, DRagLint.Index.DispatchResolver.TDispatchResolver.ClassByName, DRagLint.Index.DispatchResolver.TDispatchResolver.LibraryClassByName, DRagLint.Index.DispatchResolver.TDispatchResolver.LinesOf, DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveLibraryCalleeClassRefArgs.ParamsOf, IsClassRefTypeName, SameText (+8 more)</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 123 lines (full implementation)</para>
    /// <para>SQL: reads REFS</para>
    /// <seealso cref="DRagLint.Analysis.Purity.LexCallArguments"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.IsBareName"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.LastSegment"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ClassByName"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.LibraryClassByName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ResolveLibraryCalleeClassRefArgs;
  public
    /// <summary>Prepares a resolver over one index.</summary>
    /// <param name="AStore">The store being resolved; used for file paths and the staleness probe.</param>
    /// <param name="AConn">An open connection to the same database; only SELECTs run on it.</param>
    /// <param name="AExtraStores">Library stores consulted ONLY to recognise a library
    /// `class of` type (Vcl.Forms.TFormClass) as a parameter type; may be nil.</param>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveDispatch (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TObjectDictionary.Create/2</para>
    /// <para>constructor</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TObjectDictionary.Create"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddClause"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AStore: ISymbolStore; AConn: TFDConnection; const AExtraStores: TArray<ISymbolStore>);
    /// <summary>Frees the maps and the row lists.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddClause"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ArityMatches"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ClassByName"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ClauseTarget"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Computes every row. Call once.</summary>
    /// <remarks>
    /// Overrides: each `override` method -> the nearest class-chain
    /// ancestor's virtual of that name and arity. Implements: each interface a
    /// class LISTS (transitively through interface ancestors) -> the nearest
    /// method of that name and arity on the class's chain; subclasses are
    /// reached through the override edges, never directly. A GENERIC interface
    /// (IStore&lt;T&gt;, listed as IStore&lt;Integer&gt; or IStore&lt;T&gt;) is
    /// resolved like any other: its ancestor row already names the bare
    /// interface, and arity does not depend on the type arguments. Several
    /// same-arity candidates are narrowed to the one whose parameter type list
    /// equals the interface method's; when that does not leave exactly one,
    /// every arity hit is written 'ambiguous'. A METHOD-RESOLUTION CLAUSE in
    /// the listing class (`procedure IJob.Execute = RunJob;`, a symbols row with
    /// directive `resolution`) overrides the by-name rule: IJob.Execute -&gt; the
    /// nearest RunJob on that class's chain, never a same-named Execute, and the
    /// clause row itself is never an implementor. A DELEGATING property
    /// (`property Job: IJob read FJob implements IJob;`, directives
    /// `implements IJob`) writes one `delegates` edge IJob -&gt; that property for
    /// each named interface the class lists; that interface and its ancestors
    /// then get no by-name `implements` edges on this class. ClassRefArgs: a bare
    /// class name passed to a parameter whose type is a class reference.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveDispatch (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.DispatchResolver.TDispatchResolver.LoadDelegates, DRagLint.Index.DispatchResolver.TDispatchResolver.LoadTypes, DRagLint.Index.DispatchResolver.TDispatchResolver.LoadUses, DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveClassRefArgs, DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveImplements, DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveLibraryCalleeClassRefArgs, DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveOverrides, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TList.Clear, System.SysUtils.FreeAndNil</para>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.LoadDelegates"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.LoadTypes"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.LoadUses"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveClassRefArgs"/>
    /// <seealso cref="DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveImplements"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Run;
    /// <summary>dispatch_edges rows, unique on (BaseId, ImplId).</summary>
    property Edges: TList<TDispatchEdge> read FEdges;
    /// <summary>classref_args rows, unique on (RefId, ArgIndex).</summary>
    property Args: TList<TClassRefArg> read FArgs;
    /// <summary>Row and decline counts of the last Run.</summary>
    property Counters: TDispatchCounters read FCounters;
    /// <summary>symbols queries the last Run issued to look up a class name (classref argument) or a
    /// class-reference type name (parameter). 2.1 FACTSPEED3: the classes are read once per Run into a
    /// map (one query, whatever the number of call sites); a class-reference name is probed once per
    /// distinct name.</summary>
    property NameQueries: Integer read FNameQueries;
  end;

implementation

uses
  System.Generics.Defaults, { 1.69 CLASSREF-LIB: TComparer -- library params in declaration order }
  DRagLint.Core.FileTime,
  System.IOUtils,
  System.StrUtils,
  Data.DB,
  FireDAC.Stan.Param,
  DRagLint.Core.Model,          // dl:unit DRagLint.Core.Model accepted -- RESOLUTION_DIRECTIVE / IMPLEMENTS_DIRECTIVE: the directive tokens the parser writes travel with the model
  DRagLint.Analysis.Purity,     { LexCallArguments -- the shared argument lexer }
  DRagLint.Index.CallResolver,  { SignatureArityRange, ParamTypeKey -- read-only reuse }
  DRagLint.Storage.FastRows,
  DRagLint.Core.Encoding;    { 2.2 PERF22B: TFastRows -- LoadTypes' whole-library reads }

const
  CHAIN_MAX_DEPTH    = 64; // a deeper class chain is a cycle in bad data
  LOAD_ROWSET        = 1000; // rows per fetch of a whole-index read (FireDAC default 50)

function IsIdentChar(C: Char): Boolean;
begin
  Result:= CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_']) or IsNameCharOutsideAscii(C);
end;

function IsBareName(const S: string): Boolean;
begin
  Result:= (S <> '') and (CharInSet(S[1], ['A'..'Z', 'a'..'z', '_']) or IsNameCharOutsideAscii(S[1]));
  if not Result then Exit;
  for var i:= 2 to Length(S) do
    if not (IsIdentChar(S[i]) or (S[i] = '.')) then Exit(False);
end;

function LastSegment(const S: string): string;
var
  P: Integer;
begin
  P:= LastDelimiter('.', S);
  Result:= if P > 0 then Copy(S, P + 1, MaxInt) else S;
end;

{ TDispatchResolver }

constructor TDispatchResolver.Create(const AStore: ISymbolStore; AConn: TFDConnection; const AExtraStores: TArray<ISymbolStore>);
begin
  inherited Create;
  FStore      := AStore;
  FConn       := AConn;
  FExtraStores:= AExtraStores;
  FKindOf     := TDictionary<Int64, string>.Create;
  FGenericOf  := TDictionary<Int64, Boolean>.Create;
  FIntfName   := TDictionary<Int64, string>.Create;
  FClauses    := TObjectDictionary<Int64, TList<TClause>>.Create([doOwnsValues]);
  FDelegates  := TObjectDictionary<Int64, TList<TDelegate>>.Create([doOwnsValues]);
  FMethods    := TObjectDictionary<Int64, TList<TMeth>>.Create([doOwnsValues]);
  FParentOf   := TDictionary<Int64, Int64>.Create;
  FIntfsOf    := TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  FUsedFiles  := TObjectDictionary<Int64, TDictionary<Int64, Boolean>>.Create([doOwnsValues]);
  FLines      := TDictionary<Int64, TArray<string>>.Create;
  FStaleFiles := TDictionary<Int64, Boolean>.Create;
  FEdges      := TList<TDispatchEdge>.Create;
  FArgs       := TList<TClassRefArg>.Create;
  FEdgeKeys   := TDictionary<string, Boolean>.Create;
end;

destructor TDispatchResolver.Destroy;
begin
  FClassRefQ.Free;
  FClassesByName.Free;
  FEdgeKeys.Free;
  FArgs.Free;
  FEdges.Free;
  FStaleFiles.Free;
  FLines.Free;
  FUsedFiles.Free;
  FIntfsOf.Free;
  FParentOf.Free;
  FMethods.Free;
  FDelegates.Free;
  FClauses.Free;
  FIntfName.Free;
  FGenericOf.Free;
  FKindOf.Free;
  inherited Destroy;
end;

procedure TDispatchResolver.LoadTypes;
const
  { column positions of the three SELECT lists below }
  CT_ID = 0; CT_KIND = 1; CT_NAME = 2; CT_GENERIC = 3;
  CM_ID = 0; CM_PARENT = 1; CM_NAME = 2; CM_SIGNATURE = 3; CM_VIRTUAL = 4; CM_DIRECTIVES = 5;
  CA_SYMBOL = 0; CA_ORDINAL = 1; CA_ANCESTOR = 2;
var
  R   : TFastRows;
  M   : TMeth;
  List: TList<TMeth>;
begin
  { 2.2 PERF22B: three front-to-back reads of a whole-library row set (half a million method rows), stepped raw on
    the connection's sqlite3 handle (TFastRows; was a forward-only TFDQuery: FACTSPEED3). Columns by position. }
  R:= TFastRows.Create(FConn, 'SELECT id, kind, name, generic_params FROM symbols WHERE kind IN (''class'', ''interface'')');
  try
    while R.Next do
    begin
      var Id  : Int64 := R.Int(CT_ID);
      var Kind: string:= R.Text(CT_KIND);
      FKindOf.AddOrSetValue(Id, Kind);
      if Kind = 'interface' then
      begin
        FGenericOf.AddOrSetValue(Id, Trim(R.Text(CT_GENERIC)) <> '');
        FIntfName.AddOrSetValue(Id, LowerCase(R.Text(CT_NAME)));
      end;
    end;
  finally
    R.Free;
  end;
  R:= TFastRows.Create(FConn,
    'SELECT s.id, s.parent_id, s.name, s.signature, s.is_virtual, s.directives FROM symbols s ' +
    'JOIN symbols p ON p.id = s.parent_id ' +
    'WHERE p.kind IN (''class'', ''interface'') ' +
    'AND s.kind IN (''method'', ''procedure'', ''function'', ''constructor'', ''destructor'') ORDER BY s.id');
  try
    while R.Next do
    begin
      var Parent: Int64 := R.Int(CM_PARENT);
      var Dirs  : string:= ' ' + R.Text(CM_DIRECTIVES) + ' ';
      M.Id       := R.Int(CM_ID);
      M.Name     := LowerCase(R.Text(CM_NAME));
      M.Signature:= R.Text(CM_SIGNATURE);
      M.IsVirtual:= R.Int(CM_VIRTUAL) = 1;
      M.Override_:= ContainsText(Dirs, ' override ');
      { A method-resolution clause row is not a member: keep it out of the
        by-name pool and record the mapping it declares instead. }
      if ContainsText(Dirs, ' ' + RESOLUTION_DIRECTIVE + ' ') and M.Name.Contains('.') then
      begin
        AddClause(Parent, M.Name, M.Signature);
        Continue;
      end;
      if not FMethods.TryGetValue(Parent, List) then
      begin
        List:= TList<TMeth>.Create;
        FMethods.Add(Parent, List);
      end;
      List.Add(M);
    end;
  finally
    R.Free;
  end;
  { Ancestors: ordinal 0 of a CLASS is its parent class (an unresolved row is
    recorded as 0 so the walk can tell "library ancestor" from "no ancestor");
    every resolved row naming an INTERFACE is an implemented / inherited
    interface, whatever its ordinal. }
  R:= TFastRows.Create(FConn, 'SELECT symbol_id, ordinal, ancestor_symbol_id FROM type_ancestors ORDER BY symbol_id, ordinal');
  try
    while R.Next do
    begin
      var Sym:= R.Int(CA_SYMBOL);
      var Anc:= if R.IsNull(CA_ANCESTOR) then Int64(0) else R.Int(CA_ANCESTOR);
      var SymKind, AncKind: string;
      if FKindOf.TryGetValue(Sym, SymKind) then
      begin
        if not FKindOf.TryGetValue(Anc, AncKind) then AncKind:= '';
        if (R.Int(CA_ORDINAL) = 0) and (SymKind = 'class') and (AncKind <> 'interface') then
          FParentOf.AddOrSetValue(Sym, Anc);
        if AncKind = 'interface' then
        begin
          var IL: TList<Int64>;
          if not FIntfsOf.TryGetValue(Sym, IL) then
          begin
            IL:= TList<Int64>.Create;
            FIntfsOf.Add(Sym, IL);
          end;
          IL.Add(Anc);
        end;
      end;
    end;
  finally
    R.Free;
  end;
end;

procedure TDispatchResolver.LoadUses;
var
  Q    : TFDQuery;
  D    : TDictionary<Int64, Boolean>;
  FldFile: TField;
  FldTgt : TField;
begin
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text  := 'SELECT DISTINCT file_id, target_file_id FROM unit_uses WHERE target_file_id IS NOT NULL';
    Q.Open;
    FldFile:= Q.FieldByName('file_id');
    FldTgt := Q.FieldByName('target_file_id');
    while not Q.Eof do
    begin
      if not FUsedFiles.TryGetValue(FldFile.AsLargeInt, D) then
      begin
        D:= TDictionary<Int64, Boolean>.Create;
        FUsedFiles.Add(FldFile.AsLargeInt, D);
      end;
      D.AddOrSetValue(FldTgt.AsLargeInt, True);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

class function TDispatchResolver.ArityMatches(const ABaseSig, AImplSig: string): Boolean;
var
  BMin, BMax, IMin, IMax: Integer;
  BKnown, IKnown        : Boolean;
begin
  { An empty signature is a parameterless routine: arity 0..0. A signature
    SignatureArityRange cannot shape does not filter (same rule as CallResolver). }
  BKnown:= (Trim(ABaseSig) = '') or SignatureArityRange(ABaseSig, BMin, BMax);
  if Trim(ABaseSig) = '' then
  begin
    BMin:= 0;
    BMax:= 0;
  end;
  IKnown:= (Trim(AImplSig) = '') or SignatureArityRange(AImplSig, IMin, IMax);
  if Trim(AImplSig) = '' then
  begin
    IMin:= 0;
    IMax:= 0;
  end;
  Result:= not (BKnown and IKnown) or ((BMin = IMin) and (BMax = IMax));
end;

class procedure TDispatchResolver.NarrowByParamTypes(const ABaseSig: string; AHits: TList<Int64>; AHitSigs: TList<string>);
var
  Key : string;
  Keep: Int64;
  N   : Integer;
begin
  { Same-arity overloads (IABZMemoryStream.Read x20 on ORM3 CLIENT) tie on
    arity; the implementing method repeats the interface method's parameter
    types, so an exact type-list match picks it. Narrowing only: unless exactly
    ONE hit matches (a generic T against Integer matches none), the hits stay. }
  if AHits.Count < 2 then Exit;
  Key := ParamTypeKey(ABaseSig);
  Keep:= 0;
  N   := 0;
  for var i:= 0 to AHits.Count - 1 do
    if ParamTypeKey(AHitSigs[i]) = Key then
    begin
      Inc(N);
      Keep:= AHits[i];
    end;
  if N <> 1 then Exit;
  AHits.Clear;
  AHits.Add(Keep);
end;

procedure TDispatchResolver.AddEdge(ABase, AImpl: Int64; const AKind, AConf: string);
var
  E: TDispatchEdge;
begin
  if ABase = AImpl then Exit;
  var Key:= IntToStr(ABase) + ':' + IntToStr(AImpl);
  if FEdgeKeys.ContainsKey(Key) then Exit;
  FEdgeKeys.Add(Key, True);
  E.BaseId    := ABase;
  E.ImplId    := AImpl;
  E.Kind      := AKind;
  E.Confidence:= AConf;
  FEdges.Add(E);
  if AKind = DISPATCH_KIND_OVERRIDE then Inc(FCounters.Overrides)
  else if AKind = DISPATCH_KIND_DELEGATES then Inc(FCounters.Delegates)
  else Inc(FCounters.Implements);
end;

procedure TDispatchResolver.ResolveOverrides;
var
  Pair : TPair<Int64, TList<TMeth>>;
  M, B : TMeth;
  Cur  : Int64;
  Anc  : Int64;
  Hits : TList<Int64>;
  Kind : string;
  Ms   : TList<TMeth>;
begin
  Hits:= TList<Int64>.Create;
  try
    for Pair in FMethods do
    begin
      if not (FKindOf.TryGetValue(Pair.Key, Kind) and (Kind = 'class')) then Continue;
      for M in Pair.Value do
      begin
        if not M.Override_ then Continue;
        Cur:= Pair.Key;
        Hits.Clear;
        for var Depth:= 1 to CHAIN_MAX_DEPTH do
        begin
          if not FParentOf.TryGetValue(Cur, Anc) then
          begin
            Inc(FCounters.NoBase);
            Break;
          end;
          if Anc = 0 then
          begin
            Inc(FCounters.External);
            Break;
          end;
          if FMethods.TryGetValue(Anc, Ms) then
            for B in Ms do
              if (B.Name = M.Name) and B.IsVirtual and ArityMatches(B.Signature, M.Signature) then Hits.Add(B.Id);
          if Hits.Count > 0 then
          begin
            for var H in Hits do
              AddEdge(H, M.Id, DISPATCH_KIND_OVERRIDE, if Hits.Count = 1 then DISPATCH_CONF_CERTAIN else DISPATCH_CONF_AMBIGUOUS);
            Break;
          end;
          Cur:= Anc;
        end; // for Depth
      end; // for M
    end; // for Pair
  finally
    Hits.Free;
  end;
end;

{ METHRES-DISPATCH: ADottedName is the clause row's lower-cased name
  (`ijob.execute`, `ifoo<t>.bar`, `unit.ijob.execute`), ASig its signature
  (`= RunJob`). Records (ijob, execute, runjob) for AClassId. }
procedure TDispatchResolver.AddClause(AClassId: Int64; const ADottedName, ASig: string);
var
  C   : TClause;
  L   : TList<TClause>;
  Cut : Integer;
  Intf: string;
begin
  Cut:= LastDelimiter('.', ADottedName);
  if Cut <= 1 then Exit;
  C.MethName:= Copy(ADottedName, Cut + 1, MaxInt);
  Intf:= Copy(ADottedName, 1, Cut - 1);
  if Intf.Contains('<') then Intf:= Copy(Intf, 1, Intf.IndexOf('<'));
  C.IntfName:= LastSegment(Intf);
  C.Target  := Trim(ASig);
  if C.Target.StartsWith('=') then C.Target:= Trim(Copy(C.Target, 2, MaxInt));
  if C.Target.Contains('<') then C.Target:= Copy(C.Target, 1, C.Target.IndexOf('<'));
  C.Target:= LowerCase(LastSegment(C.Target));
  if (C.MethName = '') or (C.IntfName = '') or (C.Target = '') then Exit;
  if not FClauses.TryGetValue(AClassId, L) then
  begin
    L:= TList<TClause>.Create;
    FClauses.Add(AClassId, L);
  end;
  L.Add(C);
end;

{ D2: every property whose directives read `implements IA,IB`, by class. }
procedure TDispatchResolver.LoadDelegates;
var
  Q  : TFDQuery;
  D  : TDelegate;
  L  : TList<TDelegate>;
  Dir: string;
  FldId, FldPar, FldDir: TField;
begin
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text  := 'SELECT id, parent_id, directives FROM symbols WHERE kind = ''property'' AND parent_id IS NOT NULL ' +
                   'AND directives LIKE ''' + IMPLEMENTS_DIRECTIVE + ' %''';
    Q.Open;
    FldId := Q.FieldByName('id');
    FldPar:= Q.FieldByName('parent_id');
    FldDir:= Q.FieldByName('directives');
    while not Q.Eof do
    begin
      Dir:= Trim(Copy(FldDir.AsString, Length(IMPLEMENTS_DIRECTIVE) + 1, MaxInt));
      for var N in Dir.Split([','], TStringSplitOptions.ExcludeEmpty) do
      begin
        var Bare:= Trim(N);
        if Bare.Contains('<') then Bare:= Copy(Bare, 1, Bare.IndexOf('<'));
        D.IntfName:= LowerCase(LastSegment(Bare));
        D.PropId  := FldId.AsLargeInt;
        if D.IntfName = '' then Continue;
        var Cls:= FldPar.AsLargeInt;
        if not FDelegates.TryGetValue(Cls, L) then
        begin
          L:= TList<TDelegate>.Create;
          FDelegates.Add(Cls, L);
        end;
        L.Add(D);
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ D2: writes one `delegates` edge per (listed interface, delegating property)
  of AClassId and returns the interfaces those cover, closed over interface
  ancestry. A name the class does not LIST is ignored (no edge, nothing
  covered). The caller owns the result. }
function TDispatchResolver.DelegatedInterfaces(AClassId: Int64; const ADirect: TList<Int64>): TDictionary<Int64, Boolean>;
var
  L    : TList<TDelegate>;
  D    : TDelegate;
  Todo : TList<Int64>;
  IName: string;
  Up   : TList<Int64>;
begin
  Result:= TDictionary<Int64, Boolean>.Create;
  if not FDelegates.TryGetValue(AClassId, L) then Exit;
  Todo:= TList<Int64>.Create;
  try
    for D in L do
      for var Intf in ADirect do
        if FIntfName.TryGetValue(Intf, IName) and (IName = D.IntfName) then
        begin
          AddEdge(Intf, D.PropId, DISPATCH_KIND_DELEGATES, DISPATCH_CONF_CERTAIN);
          Todo.Add(Intf);
        end;
    while Todo.Count > 0 do
    begin
      var Cur:= Todo.Last;
      Todo.Delete(Todo.Count - 1);
      if Result.ContainsKey(Cur) then Continue;
      Result.Add(Cur, True);
      if FIntfsOf.TryGetValue(Cur, Up) then Todo.AddRange(Up);
    end;
  finally
    Todo.Free;
  end;
end;

{ Does class AClassId itself (not an ancestor) remap AIntfId's AMethName? }
function TDispatchResolver.ClauseTarget(AClassId, AIntfId: Int64; const AMethName: string; out ATarget: string): Boolean;
var
  L    : TList<TClause>;
  C    : TClause;
  IName: string;
begin
  Result := False;
  ATarget:= '';
  if not FClauses.TryGetValue(AClassId, L) then Exit;
  if not FIntfName.TryGetValue(AIntfId, IName) then Exit;
  for C in L do
    if (C.IntfName = IName) and (C.MethName = AMethName) then
    begin
      ATarget:= C.Target;
      Exit(True);
    end;
end;

{ The nearest methods named AName (lower-case) with ASig's arity on the class
  chain starting at AFromClass; stops at the first class that declares one. }
procedure TDispatchResolver.CollectByName(AFromClass: Int64; const AName, ASig: string; AHits: TList<Int64>; AHitSigs: TList<string>);
var
  Ms : TList<TMeth>;
  B  : TMeth;
  Cur: Int64;
  Anc: Int64;
begin
  Cur:= AFromClass;
  for var Depth:= 1 to CHAIN_MAX_DEPTH do
  begin
    if FMethods.TryGetValue(Cur, Ms) then
      for B in Ms do
        if (B.Name = AName) and ArityMatches(ASig, B.Signature) then
        begin
          AHits.Add(B.Id);
          AHitSigs.Add(B.Signature);
        end;
    if AHits.Count > 0 then Exit;
    if not FParentOf.TryGetValue(Cur, Anc) then
    begin
      Inc(FCounters.NoImpl);
      Exit;
    end;
    if Anc = 0 then
    begin
      Inc(FCounters.External);
      Exit;
    end;
    Cur:= Anc;
  end; // for Depth
end;

procedure TDispatchResolver.ResolveImplements;
var
  Pair   : TPair<Int64, string>;
  Todo   : TList<Int64>;
  Seen   : TDictionary<Int64, Boolean>;
  Direct : TList<Int64>;
  Up     : TList<Int64>;
  Intf   : Int64;
  IMeths : TList<TMeth>;
  IM     : TMeth;
  Hits   : TList<Int64>;
  IsGen  : Boolean;
  HitSigs: TList<string>;
  Target : string;
  Deleg  : TDictionary<Int64, Boolean>;
begin
  Todo   := TList<Int64>.Create;
  Seen   := TDictionary<Int64, Boolean>.Create;
  Hits   := TList<Int64>.Create;
  HitSigs:= TList<string>.Create;
  try
    for Pair in FKindOf do
    begin
      if Pair.Value <> 'class' then Continue;
      if not FIntfsOf.TryGetValue(Pair.Key, Direct) then Continue;
      { The interfaces this class LISTS, closed over interface ancestry. }
      Todo.Clear;
      Seen.Clear;
      Todo.AddRange(Direct);
      while Todo.Count > 0 do
      begin
        Intf:= Todo.Last;
        Todo.Delete(Todo.Count - 1);
        if Seen.ContainsKey(Intf) then Continue;
        Seen.Add(Intf, True);
        if FIntfsOf.TryGetValue(Intf, Up) then Todo.AddRange(Up);
      end;
      { D2: an interface a property DELEGATES (`implements IJob`), and every
        interface it inherits, is implemented by the delegate object, not by
        this class's same-named methods -- the `delegates` edge is the answer. }
      Deleg:= DelegatedInterfaces(Pair.Key, Direct);
      try
      for Intf in Seen.Keys do
      begin
        if Deleg.ContainsKey(Intf) then Continue;
        { Resolver 1.17.0-alpha (RB-5 P2): generic interfaces are no longer
          skipped -- the ancestor row of `IStore<Integer>` already resolves to
          the bare IStore, and name + arity do not depend on the type arguments. }
        if FGenericOf.TryGetValue(Intf, IsGen) and IsGen then Inc(FCounters.Generic);
        if not FMethods.TryGetValue(Intf, IMeths) then Continue;
        for IM in IMeths do
        begin
          Hits.Clear;
          HitSigs.Clear;
          { METHRES-DISPATCH: a clause in the class that LISTS the interface
            (`procedure IJob.Execute = RunJob;`) names the implementor; the
            target may be inherited. Otherwise the same name implements it. }
          if ClauseTarget(Pair.Key, Intf, IM.Name, Target) then
            CollectByName(Pair.Key, Target, IM.Signature, Hits, HitSigs)
          else
            CollectByName(Pair.Key, IM.Name, IM.Signature, Hits, HitSigs);
          NarrowByParamTypes(IM.Signature, Hits, HitSigs);
          for var H in Hits do
            AddEdge(IM.Id, H, DISPATCH_KIND_IMPLEMENTS, if Hits.Count = 1 then DISPATCH_CONF_CERTAIN else DISPATCH_CONF_AMBIGUOUS);
        end; // for IM
      end; // for Intf
      finally
        Deleg.Free;
      end;
    end; // for Pair
  finally
    HitSigs.Free;
    Hits.Free;
    Seen.Free;
    Todo.Free;
  end;
end;

function TDispatchResolver.IsClassRefTypeName(const ATypeText: string; ACache: TDictionary<string, Boolean>): Boolean;
var
  Name: string;
begin
  Name:= LowerCase(LastSegment(Trim(ATypeText)));
  if not IsBareName(Name) then Exit(False);
  if ACache.TryGetValue(Name, Result) then Exit;
  Result:= False;
  { One probe per distinct name (ACache): it rides idx_symbols_name_nocase, which a whole-table read
    of the class-reference kinds cannot (symbols has no kind index; measured slower, FACTSPEED3). }
  if FClassRefQ = nil then
  begin
    FClassRefQ:= TFDQuery.Create(nil);
    FClassRefQ.Connection:= FConn;
    { 'classref' after the 1.25.0 re-parse; a pre-E1 row is a 'type' whose
      signature is the class-of text. Both mean the same declaration. }
    FClassRefQ.SQL.Text:= 'SELECT 1 FROM symbols WHERE name = :n COLLATE NOCASE AND (kind = ''classref'' ' +
                          'OR (kind = ''type'' AND signature LIKE ''class of %'')) LIMIT 1';
  end;
  FClassRefQ.Close;
  FClassRefQ.ParamByName('n').AsWideString:= Name;
  Inc(FNameQueries);
  FClassRefQ.Open;
  Result:= not FClassRefQ.IsEmpty;
  FClassRefQ.Close;
  { 1.67 TAILS167 R6: any case, like the project query above -- the answer is
    cached under the LOWER-CASED name, so it must not depend on the spelling met
    first. The exact lookup retried NOCASE only when no row at all was spelled
    exactly (never under --case-sensitive): a library row of another kind spelled
    `tfooclass` made every later `TFooClass` parameter read as no class-ref. }
  if not Result then
    for var X in FExtraStores do
    begin
      for var S in X.FindSymbolsByNameOfKinds(LastSegment(Trim(ATypeText)), [skClassRef, skTypeAlias]) do
        if (S.Kind = skClassRef) or ((S.Kind = skTypeAlias) and StartsText('class of ', S.Signature)) then
        begin
          Result:= True;
          Break;
        end;
      if Result then Break;
    end;
  ACache.Add(Name, Result);
end;

function TDispatchResolver.LinesOf(AFileId: Int64): TArray<string>;
var
  Path : string;
  Txt  : string;
  SL   : TStringList;
  Stamp: TSourceStamp;
begin
  if FLines.TryGetValue(AFileId, Result) then Exit;
  Result:= [];
  FLines.Add(AFileId, Result);
  Path:= FStore.GetFilePath(AFileId);
  try
    if (Path = '') or not TFile.Exists(Path) then
    begin
      FStaleFiles.AddOrSetValue(AFileId, True);
      Exit;
    end;
    { Same probe as TCallResolver.LinesOf: the index's line/col are only valid
      for the bytes it parsed. ANSI, as the indexer hashed them. }
    Stamp:= SourceStampOf(Path);
    var Bytes: TBytes:= TFile.ReadAllBytes(Path);
    Txt:= TEncoding.ANSI.GetString(Bytes);
    if FStore.FileIsUpToDate(Path, FileMTimeUnix(Path), SourceSha256(Path, Stamp, Txt)) then
    begin
      SL:= TStringList.Create;
      try
        SL.Text:= ParsedText(Bytes, Txt); { the columns of the index count characters }
        Result := SL.ToStringArray;
      finally
        SL.Free;
      end;
      FLines.AddOrSetValue(AFileId, Result);
    end
    else
      FStaleFiles.AddOrSetValue(AFileId, True);
  except // dl:ok try-except-swallowed@c7b1 -- not swallowed: the file is RECORDED stale and every site in it is counted (Stale)
    on E: EInOutError do FStaleFiles.AddOrSetValue(AFileId, True);
    on E: EFOpenError do FStaleFiles.AddOrSetValue(AFileId, True);
  end;
end;

function TDispatchResolver.LibraryClassByName(const AName: string; ASiteFile: Int64; ASiteLine: Integer;
  out AConf: string): string;
var
  Q      : TFDQuery;
  SiteUses  : TList<string>;
  BestPos: NativeInt;
  Hits   : Integer;
begin
  Result := '';
  AConf  := '';
  if Length(FExtraStores) = 0 then Exit;
  SiteUses:= TList<string>.Create;
  Q    := TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    { REV-EXT: the uses clauses above the site (a uses line from an include counts at its include line) }
    Q.SQL.Text  := 'SELECT unit_name FROM unit_uses WHERE file_id = :f AND COALESCE(include_line, start_line) < :l ORDER BY id';
    Q.ParamByName('f').AsLargeInt:= ASiteFile;
    Q.ParamByName('l').AsInteger := ASiteLine;
    Q.Open;
    SiteUses.Add('system');
    SiteUses.Add('sysinit');
    while not Q.Eof do
    begin
      SiteUses.Add(LowerCase(Q.Fields[0].AsString));
      Q.Next;
    end;
    BestPos:= -1;
    Hits   := 0;
    for var X in FExtraStores do
      for var S in X.FindSymbolsByNameOfKinds(AName, [skClass]) do
      begin
        if (S.Kind <> skClass) or not SameText(S.Name, AName) then Continue;
        var UnitName:= LowerCase(Copy(S.QualifiedName, 1, Length(S.QualifiedName) - Length(S.Name) - 1));
        var Pos_:= SiteUses.LastIndexOf(UnitName);
        if Pos_ < 0 then Continue;
        Inc(Hits);
        if Pos_ > BestPos then
        begin
          BestPos:= Pos_;
          Result := S.QualifiedName;
        end;
      end;
    if Result <> '' then
      AConf:= if Hits = 1 then DISPATCH_CONF_CERTAIN else DISPATCH_CONF_AMBIGUOUS;
  finally
    Q.Free;
    SiteUses.Free;
  end;
end;

function TDispatchResolver.ClassByName(const AName: string; ASiteFile: Int64; out AConf: string): Int64;
var
  Q      : TFDQuery;
  Ids    : TList<Int64>;
  InScope: TList<Int64>;
  Used   : TDictionary<Int64, Boolean>;
  Named  : TList<TPair<Int64, Int64>>;
  FldId    : TField;
  FldFile  : TField;
  FldName  : TField;
begin
  Result:= 0;
  AConf := '';
  if FClassesByName = nil then
  begin
    { 2.1 FACTSPEED3: every class read once per Run, grouped by lower-cased name in query order: a
      group is exactly what the per-name `s.name = :n COLLATE NOCASE` query answered (ASCII case fold
      both ways), in the same order. }
    FClassesByName:= TObjectDictionary<string, TList<TPair<Int64, Int64>>>.Create([doOwnsValues]);
    Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= FConn;
      Q.FetchOptions.Unidirectional:= True;
      Q.FetchOptions.RowsetSize    := LOAD_ROWSET;
      { 1.71 IDORDER: by path -- an ambiguous name answers its first class, and id order is the order the files were stored in }
      Q.SQL.Text  := 'SELECT s.id, s.file_id, s.name FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind = ''class'' ' +
                     'ORDER BY f.path COLLATE NOCASE, s.start_line, s.id';
      Inc(FNameQueries);
      Q.Open;
      FldId  := Q.FieldByName('id');
      FldFile:= Q.FieldByName('file_id');
      FldName:= Q.FieldByName('name');
      while not Q.Eof do
      begin
        var Key:= LowerCase(FldName.AsString);
        if not FClassesByName.TryGetValue(Key, Named) then
        begin
          Named:= TList<TPair<Int64, Int64>>.Create;
          FClassesByName.Add(Key, Named);
        end;
        Named.Add(TPair<Int64, Int64>.Create(FldId.AsLargeInt, FldFile.AsLargeInt));
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;
  if not FClassesByName.TryGetValue(LowerCase(AName), Named) then Exit;
  Ids:= TList<Int64>.Create;
  InScope:= TList<Int64>.Create;
  try
    if not FUsedFiles.TryGetValue(ASiteFile, Used) then Used:= nil;
    for var C in Named do
    begin
      Ids.Add(C.Key);
      if (C.Value = ASiteFile) or ((Used <> nil) and Used.ContainsKey(C.Value)) then
        InScope.Add(C.Key);
    end;
    if InScope.Count = 1 then
    begin
      Result:= InScope[0];
      AConf := DISPATCH_CONF_CERTAIN;
    end
    else if (InScope.Count = 0) and (Ids.Count = 1) then
    begin
      Result:= Ids[0];
      AConf := DISPATCH_CONF_CERTAIN;
    end
    else if Ids.Count > 1 then
    begin
      Result:= if InScope.Count > 0 then InScope[0] else Ids[0];
      AConf := DISPATCH_CONF_AMBIGUOUS;
    end;
  finally
    InScope.Free;
    Ids.Free;
  end;
end;

procedure TDispatchResolver.ResolveClassRefArgs;
type
  TParamAt = record Id: Int64; Index: Integer; end;
var
  Q       : TFDQuery;
  Cache   : TDictionary<string, Boolean>;
  ByRoutine: TObjectDictionary<Int64, TList<TParamAt>>;
  PA      : TParamAt;
  PL      : TList<TParamAt>;
  LastPar : Int64;
  Idx     : Integer;
  Known   : Boolean;
  Texts   : TArray<string>;
  A       : TClassRefArg;
  Conf    : string;
  FldRef, FldFile, FldLine, FldCol, FldName: TField;
begin
  Cache    := TDictionary<string, Boolean>.Create;
  ByRoutine:= TObjectDictionary<Int64, TList<TParamAt>>.Create([doOwnsValues]);
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    { 2.2 PERF22B: forward-only, as LoadTypes' reads -- the per-routine call-site read below goes front to back. }
    Q.FetchOptions.Unidirectional:= True;
    Q.FetchOptions.RowsetSize    := LOAD_ROWSET;
    { Params of every routine some call edge targets, in declaration order: the
      parser emits one param row per name at its own position. Never id order: an
      in-place re-parse keeps old ids (1.70 K1). }
    { 2.2 PERF22C: stepped raw (TFastRows): about a million param rows on a library, a TDataSet row each was
      ~2 s of a one-file update. Columns: 0 id, 1 parent_id, 2 signature. }
    var Params: TFastRows:= TFastRows.Create(FConn,
      'SELECT p.id, p.parent_id, p.signature FROM symbols p ' +
      'WHERE p.kind = ''param'' AND p.parent_id IN (SELECT DISTINCT target_symbol_id FROM call_edges) ' +
      'ORDER BY p.parent_id, p.start_line, p.start_col, p.id');
    try
      LastPar:= -1;
      Idx    := 0;
      while Params.Next do
      begin
        var Par: Int64:= Params.Int(1);
        if Par <> LastPar then
        begin
          LastPar:= Par;
          Idx    := 0;
        end;
        if IsClassRefTypeName(Params.Text(2), Cache) then
        begin
          if not ByRoutine.TryGetValue(LastPar, PL) then
          begin
            PL:= TList<TParamAt>.Create;
            ByRoutine.Add(LastPar, PL);
          end;
          PA.Id   := Params.Int(0);
          PA.Index:= Idx;
          PL.Add(PA);
        end;
        Inc(Idx);
      end;
    finally
      Params.Free;
    end;
    if ByRoutine.Count = 0 then Exit;
    Q.SQL.Text:=
      'SELECT ce.ref_id, r.file_id, r.start_line, r.start_col, r.name_text FROM call_edges ce ' +
      'JOIN refs r ON r.id = ce.ref_id WHERE ce.target_symbol_id = :t ORDER BY ce.ref_id';
    for var R in ByRoutine do
    begin
      Q.ParamByName('t').AsLargeInt:= R.Key;
      Q.Open;
      FldRef := Q.FieldByName('ref_id');
      FldFile:= Q.FieldByName('file_id');
      FldLine:= Q.FieldByName('start_line');
      FldCol := Q.FieldByName('start_col');
      FldName:= Q.FieldByName('name_text');
      while not Q.Eof do
      begin
        var RefId := FldRef.AsLargeInt;
        var FileId:= FldFile.AsLargeInt;
        var Lines := LinesOf(FileId);
        if FStaleFiles.ContainsKey(FileId) then
          Inc(FCounters.Stale)
        else
        begin
          Known:= LexCallArguments(Lines, FldLine.AsInteger, FldCol.AsInteger + Length(FldName.AsString), Texts);
          if not Known then Inc(FCounters.Unread)
          else
            for PA in R.Value do
            begin
              if PA.Index >= Length(Texts) then Continue; // a defaulted argument left out
              var ArgText:= Texts[PA.Index];
              var ClsId: Int64:= 0;
              var ClsQName: string:= '';
              if IsBareName(ArgText) then ClsId:= ClassByName(LastSegment(ArgText), FileId, Conf);
              { 1.69 CLASSREF-LIB: no project class of the name -> the library's, stored by name }
              if (ClsId = 0) and IsBareName(ArgText) then
                ClsQName:= LibraryClassByName(LastSegment(ArgText), FileId, FldLine.AsInteger, Conf); // dl:ok query-in-loop@7279 -- REVIEWED 2026-12-13 EXT169-PIN: miss path only (no project class of the name), one indexed unit_uses read per such argument
              if (ClsId = 0) and (ClsQName = '') then
              begin
                Inc(FCounters.Indirect);
                Continue;
              end;
              A.RefId     := RefId;
              A.ArgIndex  := PA.Index;
              A.ParamId   := PA.Id;
              A.ClassId   := ClsId;
              A.ClassQName:= ClsQName;
              A.Confidence:= Conf;
              FArgs.Add(A);
              Inc(FCounters.ClassRefArgs);
            end;
        end;
        Q.Next;
      end;
      Q.Close;
    end;
  finally
    Q.Free;
    ByRoutine.Free;
    Cache.Free;
  end;
end;

procedure TDispatchResolver.ResolveLibraryCalleeClassRefArgs;
type
  TLibParam = record QName: string; Index: Integer; end;
var
  Q        : TFDQuery;
  Cache    : TDictionary<string, Boolean>;
  ByTarget : TDictionary<string, TArray<TLibParam>>;
  Params   : TArray<TLibParam>;
  Texts    : TArray<string>;
  A        : TClassRefArg;
  Conf     : string;
  FldRef, FldFile, FldLine, FldCol, FldName, FldTgt: TField;

  { The class-ref parameters of the ONE library routine AQName, in argument order; [] when the name
    is not a routine of the library stores or its rows disagree on the signature (overloads). }
  function ParamsOf(const AQName: string): TArray<TLibParam>;
  var
    Sig  : string;
    Found: Boolean;
  begin
    Result:= [];
    Found := False;
    for var X in FExtraStores do
      for var S in X.FindSymbolsByQualifiedName(AQName) do
      begin
        if S.Kind not in [skProcedure, skFunction, skMethod, skConstructor] then Continue;
        var Norm:= StringReplace(S.Signature, ' ', '', [rfReplaceAll]);
        if Found and not SameText(Norm, Sig) then Exit(nil);
        if not Found then
        begin
          Found:= True;
          Sig  := Norm;
          var Kids:= X.FindAllChildSymbols(S.Id);
          TArray.Sort<TSymbol>(Kids, TComparer<TSymbol>.Construct(
            function(const L, R: TSymbol): Integer
            begin
              Result:= if L.StartLine <> R.StartLine then L.StartLine - R.StartLine else L.StartCol - R.StartCol;
            end));
          var Idx:= 0;
          for var K in Kids do
            if K.Kind = skParam then
            begin
              if IsClassRefTypeName(K.Signature, Cache) then
              begin
                var P: TLibParam;
                P.QName:= K.QualifiedName;
                P.Index:= Idx;
                Result := Result + [P];
              end;
              Inc(Idx);
            end;
        end;
      end;
  end;

begin
  if Length(FExtraStores) = 0 then Exit;
  Cache   := TDictionary<string, Boolean>.Create;
  ByTarget:= TDictionary<string, TArray<TLibParam>>.Create;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text  := 'SELECT r.id, r.file_id, r.start_line, r.start_col, r.name_text, r.external_target FROM refs r ' +
                   'WHERE r.kind = ''call'' AND r.symbol_id IS NULL AND r.external_target IS NOT NULL ' +
                   'AND NOT EXISTS (SELECT 1 FROM call_edges ce WHERE ce.ref_id = r.id) ORDER BY r.id';
    Q.Open;
    FldRef := Q.FieldByName('id');
    FldFile:= Q.FieldByName('file_id');
    FldLine:= Q.FieldByName('start_line');
    FldCol := Q.FieldByName('start_col');
    FldName:= Q.FieldByName('name_text');
    FldTgt := Q.FieldByName('external_target');
    while not Q.Eof do
    begin
      var Tgt:= FldTgt.AsString;
      if not ByTarget.TryGetValue(LowerCase(Tgt), Params) then
      begin
        Params:= ParamsOf(Tgt);
        ByTarget.Add(LowerCase(Tgt), Params);
      end;
      if Length(Params) > 0 then
      begin
        var FileId:= FldFile.AsLargeInt;
        var Lines := LinesOf(FileId);
        if FStaleFiles.ContainsKey(FileId) then
          Inc(FCounters.Stale)
        else if not LexCallArguments(Lines, FldLine.AsInteger, FldCol.AsInteger + Length(FldName.AsString), Texts) then
          Inc(FCounters.Unread)
        else
          for var P in Params do
          begin
            if P.Index >= Length(Texts) then Continue; // a defaulted argument left out
            var ArgText:= Texts[P.Index];
            var ClsId: Int64:= 0;
            var ClsQName: string:= '';
            if IsBareName(ArgText) then
            begin
              ClsId:= ClassByName(LastSegment(ArgText), FileId, Conf);
              if ClsId = 0 then ClsQName:= LibraryClassByName(LastSegment(ArgText), FileId, FldLine.AsInteger, Conf); // dl:ok query-in-loop@fa42 -- REVIEWED 2026-12-13 EXT169-PIN: miss path only (no project class of the name), one indexed unit_uses read per such argument
            end;
            if (ClsId = 0) and (ClsQName = '') then
            begin
              Inc(FCounters.Indirect);
              Continue;
            end;
            A           := Default(TClassRefArg);
            A.RefId     := FldRef.AsLargeInt;
            A.ArgIndex  := P.Index;
            A.ClassId   := ClsId;
            A.ClassQName:= ClsQName;
            A.ParamQName:= P.QName;
            A.Confidence:= Conf;
            FArgs.Add(A);
            Inc(FCounters.ClassRefArgs);
          end;
      end;
      Q.Next;
    end;
  finally
    Q.Free;
    ByTarget.Free;
    Cache.Free;
  end;
end;

procedure TDispatchResolver.Run;
begin
  FCounters:= Default(TDispatchCounters);
  FNameQueries:= 0;
  FreeAndNil(FClassesByName);
  FEdges.Clear;
  FArgs.Clear;
  FEdgeKeys.Clear;
  LoadTypes;
  LoadDelegates;
  LoadUses;
  ResolveOverrides;
  ResolveImplements;
  ResolveClassRefArgs;
  ResolveLibraryCalleeClassRefArgs;
end;

end.
