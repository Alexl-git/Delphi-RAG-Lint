unit DRagLint.V156.FACTA.Support;

{ Wave v156 lane FA-1 -- helpers of DRagLint.V156.FACTA (noreturn-contract, G-13).
    TNoReturnFacts -- the stored noreturn fact (symbol_extras.noreturn, 1.56 B1) as the flow graph
                      asks for it: "does this call statement never return". It is the oracle of
                      TCfgBuilder.Build; any caller of the builder that has the index may use it.
    TNoReturnRun   -- one run of the rule over one parsed unit:
                      code after a call to a noreturn routine (warning), and a routine that never
                      returns on any path and is not declared noreturn (hint).
  What the rule leaves to the compiler (measured with dcc64 37.0 on
  tests\fixtures\v156-fa1\compiler-probe): a noreturn routine that can return is W1080 in every
  shape tried; an override or an interface implementation that drops the directive is E2037 / E2211.
  A question the source and the index do not answer completely is answered "no finding". }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model  // dl:ok uses-global-census@64a5 -- the named constants are the whole contract this unit draws; the unit pair travels together
  , DRagLint.Core.Interfaces
  , DRagLint.V151.Api
  , DRagLint.Analysis.Cfg
  ;

const
  /// <summary>Rule id of G-13.</summary>
  RULE_NORETURN_CONTRACT = 'noreturn-contract';

type
  /// <summary>The stored noreturn fact of the index, asked per call statement of one file.</summary>
  /// <remarks>
  /// Create once per parsed file, hand <see cref="Oracle"/> to TCfgBuilder.Build, Free
  /// after the last graph is built: the oracle holds this object, it does not own it. Not
  /// thread-safe. Answers False whenever the callee is not known for certain: with no store, for a
  /// callee the index did not resolve whose name is not exclusively a noreturn routine, and for
  /// anything but a plain or dotted call statement.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V156.FACTA.Support.pas) ?, DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check (DRagLint.Diagnostics.FlowChecks.pas) ?, DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.V156.FACTA.Support.TNoReturnRun.Create (DRagLint.V156.FACTA.Support.pas), DRagLint.V166.VariantPunning.TVrpRun.Analyse (DRagLint.V166.VariantPunning.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.Diagnostics.FlowChecks, DRagLint.V156.FACTA.Support, DRagLint.V166.VariantPunning</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TNoReturnFacts = class
  strict private
    FStore   : ISymbolStore;
    FLibStore: ISymbolStore;
    FFileId  : Int64;
    FPath    : string;
    FSrc     : TBytes;
    FEdges   : TDictionary<string, Int64>;
    FExternal: TDictionary<string, string>; { call site -> the library routine it is bound to }
    FByBody  : Boolean;
    FById    : TDictionary<Int64, Boolean>;
    FByName  : TDictionary<string, Boolean>;
    FHits    : TList<TTSNode>;
    FImplNoRet: TDictionary<Int64, Boolean>;
    FProcs   : TArray<TTSNode>;
    FProcsRead: Boolean;
    /// <summary><!-- drag-lint:auto sum -->The certain call edges of the file, read once:
    /// call site -&gt; callee.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnFacts.CallNeverReturns (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Model.CallsOnlyEdgeSql, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection, DRagLint.Storage.SQLite.TSQLiteSymbolStore.HasCallEdgeKind, DRagLint.V156.FACTA.Support.SiteKey, System.Classes.TStrings.SetTextStr, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>Reads: FEdges, FStore, FFileId, FLibStore, FExternal   Writes: FEdges, FExternal</para>
    /// <seealso cref="DRagLint.Core.Model.CallsOnlyEdgeSql"/>
    /// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection"/>
    /// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.HasCallEdgeKind"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.SiteKey"/>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadEdges;
    /// <summary><!-- drag-lint:auto sum -->The name node of the callee and, for a dotted
    /// call, what stands before the last dot.</summary>
    /// <param name="AStatement"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AName"><!-- drag-lint:auto type -->out TTSNode</param>
    /// <param name="AOwner"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: Node.NodeType =
    /// NODE_IDENTIFIER.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnFacts.CalleeText (DRagLint.V156.FACTA.Support.pas), DRagLint.V156.FACTA.Support.TNoReturnFacts.CallNeverReturns (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.FACTA.Support.FlatText, DRagLint.V156.FACTA.Support.NodeText, DRagLint.V156.FACTA.Support.Unwrapped, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Reads: FSrc</para>
    /// <para>Mutates: AOwner (out), AName (out)</para>
    /// <seealso cref="DRagLint.V156.FACTA.Support.FlatText"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.NodeText"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.Unwrapped"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Callee(const AStatement: TTSNode; out AName: TTSNode; out AOwner: string): Boolean;
    /// <param name="AId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
    /// FStore.GetSymbolExtra(AId).NoReturn &lt;&gt; NORETURN_NONE.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnFacts.CallNeverReturns (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetSymbolExtra, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FById, FStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolExtra"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.AddHit"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.Callee"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SymbolNeverReturns(AId: Int64): Boolean;
    /// <summary><!-- drag-lint:auto sum -->1.66 R5: the callee is a routine of THIS file
    /// declared apart from its body (forward or interface), the call comes after the
    /// body's header, and that header carries noreturn. The index stores the directives
    /// of the declaration only (an extractor fact for 1.68); the parse tree has the
    /// header.</summary>
    /// <param name="AId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ACallLine"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False;
    /// HeaderHasNoReturn(Proc.ChildByField(FIELD_HEADER)).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnFacts.CallNeverReturns (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Cfg.CfgFindProcs, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V156.FACTA.Support.HeaderHasNoReturn, Integer, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSTree.RootNode</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 25 lines (full implementation)</para>
    /// <para>Reads: FFileId, FStore, FImplNoRet, FProcsRead, FPath, FSrc, FProcs   Writes: FProcsRead, FProcs</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.CfgFindProcs"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.HeaderHasNoReturn"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ImplHeaderNoReturn(AId: Int64; ACallLine: Integer): Boolean;
    /// <summary>1.67 NRFIX: the callee is a routine of THIS file declared apart from its body
    /// (forward or interface) and the call comes BEFORE the body's header, where the compiler
    /// knows only the declaration (W1080 fires unless the declaration says noreturn).</summary>
    /// <param name="AId">Callee symbol id from a certain call edge.</param>
    /// <param name="ACallLine">1-based line of the call.</param>
    /// <param name="ANoReturn">When the result is True: the declaration header, as written,
    /// carries noreturn.</param>
    /// <returns>True when the case applies and the parse tree answered; False leaves the
    /// answer to the index.</returns>
    /// <remarks>
    /// The index cannot answer: EXT168-NORETFWD (1.67 extractor) merges a body
    /// header's noreturn onto the declaration's directives.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnFacts.CallNeverReturns (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V156.FACTA.Support.DeclHeaderAt, DRagLint.V156.FACTA.Support.HeaderHasNoReturn, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: False; True</para>
    /// <para>Reads: FFileId, FStore, FPath, FSrc</para>
    /// <para>Mutates: ANoReturn (out)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.DeclHeaderAt"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.HeaderHasNoReturn"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DeclOnlyNoReturn(AId: Int64; ACallLine: Integer; out ANoReturn: Boolean): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Every symbol of the name, in both indexes, is
    /// a routine that carries the fact: a variable, a field or a routine that returns
    /// under the same name makes the answer False.</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnFacts.CallNeverReturns (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolExtra, DRagLint.Lint.InReach.BareInReach, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FByName, FStore, FLibStore, FFileId</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolExtra"/>
    /// <seealso cref="DRagLint.Lint.InReach.BareInReach"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NameNeverReturns(const AName: string): Boolean;
    /// <summary>2.9 W3-3: the library's own facts of a routine by its qualified name: the noreturn directive (as on
    /// Exception.RaiseOuterException) or, with ByBody, a body that always raises or halts.</summary>
    /// <param name="AQName">What the call is bound to in the library.</param>
    /// <returns>True when every overload of the name never returns; a virtual one may be overridden, so its body proves nothing.</returns>
    function LibraryNeverReturns(const AQName: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->A finally body is emitted once per way out of
    /// its try, so one statement can be asked about twice.</summary>
    /// <param name="AStatement"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnFacts.CallNeverReturns (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <para>Reads: FHits</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.StartByte"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddHit(const AStatement: TTSNode);
  public
    /// <summary>Binds the facts to one file.</summary>
    /// <param name="AStore">Project index; nil = every answer is False.</param>
    /// <param name="ALibStore">Platform library index, or nil.</param>
    /// <param name="AFileId">files.id of APath in AStore; 0 = the file is not indexed (callees are then matched by name only).</param>
    /// <param name="APath">The .pas the nodes come from (for character columns).</param>
    /// <param name="ASrc">The parsed bytes of APath (TParsedFile.Src).</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.V156.FACTA.Support.TNoReturnRun.Create (DRagLint.V156.FACTA.Support.pas), DRagLint.V166.VariantPunning.TVrpRun.Analyse (DRagLint.V166.VariantPunning.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FStore, FLibStore, FFileId, FPath, FSrc, FById, FByName, FHits (+1 more)</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.AddHit"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.Callee"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.CalleeText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AStore, ALibStore: ISymbolStore; AFileId: Int64; const APath: string; const ASrc: TBytes);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FExternal, FImplNoRet, FHits, FByName, FById, FEdges</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.AddHit"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.Callee"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.CalleeText"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.CallNeverReturns"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>True when the call statement never returns to its caller.</summary>
    /// <param name="AStatement">A statement / exprCall / exprDot / identifier node in statement position.</param>
    /// <returns>True when the exact callee (a certain call edge) carries the noreturn fact, or --
    /// with no certain edge, for a bare or RTL-unit-qualified name -- when every symbol of that name
    /// in both stores is a routine carrying it. A True answer is also recorded in <see cref="Hits"/>.</returns>
    /// <remarks>
    /// 1.66 R5: a certain callee of THIS file whose declaration (forward or interface) lacks
    /// the directive but whose implementation header carries it -- System.RunErrorAt has this shape,
    /// and the index keeps the directives of the declaration only -- never returns once the call
    /// comes after that header, as for dcc64 37.0 (W1080 before it, none after).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnFacts.Oracle (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol, DRagLint.V156.FACTA.Support.NodeText, DRagLint.V156.FACTA.Support.SiteKey, DRagLint.V156.FACTA.Support.TNoReturnFacts.AddHit, DRagLint.V156.FACTA.Support.TNoReturnFacts.Callee, DRagLint.V156.FACTA.Support.TNoReturnFacts.DeclOnlyNoReturn, DRagLint.V156.FACTA.Support.TNoReturnFacts.ImplHeaderNoReturn, DRagLint.V156.FACTA.Support.TNoReturnFacts.LibraryNeverReturns, DRagLint.V156.FACTA.Support.TNoReturnFacts.LoadEdges, DRagLint.V156.FACTA.Support.TNoReturnFacts.NameNeverReturns, DRagLint.V156.FACTA.Support.TNoReturnFacts.SymbolNeverReturns, Integer, System.Generics.Collections.TDictionary.TryGetValue, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.StartPoint</para>
    /// <para>Returns: False; SymbolNeverReturns(Id) or ImplHeaderNoReturn(Id, Line); LibraryNeverReturns(Bound); NameNeverReturns(NodeText(Name, FSrc))</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 22 lines (full implementation)</para>
    /// <para>Reads: FStore, FPath, FEdges, FExternal, FSrc</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.NodeText"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.SiteKey"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.AddHit"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.Callee"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CallNeverReturns(const AStatement: TTSNode): Boolean;
    /// <summary>CallNeverReturns as the oracle TCfgBuilder.Build takes.</summary>
    /// <returns>A reference that is valid until this object is freed.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine (DRagLint.V156.FACTA.Support.pas), DRagLint.V166.VariantPunning.TVrpRun.Analyse (DRagLint.V166.VariantPunning.pas)</para>
    /// <para>Calls: DRagLint.V156.FACTA.Support.TNoReturnFacts.CallNeverReturns</para>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.CallNeverReturns"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.AddHit"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.Callee"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.CalleeText"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Oracle: TCfgNoReturnCall;
    /// <summary>Whether a library routine without the directive counts when its body always raises or halts. False by
    /// default: the noreturn contract is about the directive the compiler reads.</summary>
    property ByBody: Boolean read FByBody write FByBody;
    /// <summary>The callee of a call statement as written, '' when it is not a plain or dotted call.</summary>
    /// <param name="AStatement">As for CallNeverReturns.</param>
    /// <returns>The last name of the callee, e.g. 'Fail' for <c>UOther.Fail('x');</c>.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.FACTA.Support.NodeText, DRagLint.V156.FACTA.Support.TNoReturnFacts.Callee</para>
    /// <para>Returns: if Callee(AStatement, Name, Owner) then NodeText(Name, FSrc)</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="DRagLint.V156.FACTA.Support.NodeText"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.Callee"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.AddHit"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.CallNeverReturns"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CalleeText(const AStatement: TTSNode): string;
    /// <summary>Every statement CallNeverReturns answered True for since the list was last cleared, once each, in asking order.</summary>
    /// <remarks>Owned by this object; the caller may Clear it between routines.</remarks>
    property Hits: TList<TTSNode> read FHits;
  end;

  /// <summary>One run of noreturn-contract over one parsed unit.</summary>
  /// <remarks>
  /// Create, Check, read Findings, Free. Not thread-safe. Silent without a project index.
  /// 1.66 R5: "declared noreturn but falls off" follows dcc64 37.0's W1080 -- silent where the
  /// warning is switched off ({$WARN INVALID_NORETURN OFF}, {$WARNINGS OFF}, restored by
  /// {$POPOPT}), silent when the only way on is the finally of a try whose body never completes,
  /// and the directive on an implementation header counts as declared.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V156.FACTA.TV156FACTARules.CheckFile (DRagLint.V156.FACTA.pas)</para>
  /// <para>Used in units: DRagLint.V156.FACTA</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TNoReturnRun = class
  strict private
    FCtx     : TV151FileCtx;
    FSrc     : TBytes;
    FRawSrc  : TBytes;
    FRoot    : TTSNode;
    FParsed  : Boolean;
    FFacts   : TNoReturnFacts;
    FFindings: TList<TLintFinding>;
    FDirectiveKnown: Integer;
    /// <param name="ASeverity"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AMessage"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ASymbolName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol, Integer, System.Generics.Collections.TList.Add, TreeSitter.TTSNodeHelper.EndPoint, TreeSitter.TTSNodeHelper.StartPoint</para>
    /// <para>Reads: FCtx, FFindings</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.EndPoint"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.StartPoint"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Check"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Emit(const ASeverity, AMessage, ASymbolName: string; const ANode: TTSNode);
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: NodeText(ANode, FSrc).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine (DRagLint.V156.FACTA.Support.pas), DRagLint.V156.FACTA.Support.TNoReturnRun.IsDeclaredNoReturn (DRagLint.V156.FACTA.Support.pas), DRagLint.V156.FACTA.Support.TNoReturnRun.KeepsCompilerQuiet (DRagLint.V156.FACTA.Support.pas), DRagLint.V156.FACTA.Support.TNoReturnRun.MayBeMarked (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.FACTA.Support.NodeText</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="DRagLint.V156.FACTA.Support.NodeText"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Check"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.CompilerKnowsDirective"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Text(const ANode: TTSNode): string;
    /// <summary><!-- drag-lint:auto sum -->The statement that follows AStatement in the
    /// same statement list.</summary>
    /// <param name="AStatement"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ANext"><!-- drag-lint:auto type -->out TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.FACTA.Support.IsNoCode, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <para>Mutates: ANext (out)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V156.FACTA.Support.IsNoCode"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function NextStatement(const AStatement: TTSNode; out ANext: TTSNode): Boolean; static;
    /// <param name="ANext"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARoutineName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (Target = RESULT_NAME) or
    /// (Target = LowerCase(ARoutineName)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Cfg.StatementKeyword, DRagLint.V156.FACTA.Support.FlatText, DRagLint.V156.FACTA.Support.TNoReturnRun.Text, DRagLint.V156.FACTA.Support.Unwrapped, System.SysUtils.LowerCase/1, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.StatementKeyword"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.FlatText"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Text"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.Unwrapped"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function KeepsCompilerQuiet(const ANext: TTSNode; const ARoutineName: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Something reachable leaves the routine, and
    /// everything that does is a raise, Halt, Abort or a call that never returns. A
    /// routine that only loops forever has no way out at all: False.</summary>
    /// <param name="ACfg"><!-- drag-lint:auto type -->TCfg</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Contains"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function NeverReturns(ACfg: TCfg): Boolean; static;
    /// <summary><!-- drag-lint:auto sum -->The mirror of NeverReturns: some reachable
    /// block reaches the routine's end without a raise, Halt, Abort or noreturn call (a
    /// plain Exit counts: it returns). Reuses the CFG's NoReturn mark. 1.66 R5: the
    /// builder's edge into a finally body from a try body that never completes is not
    /// followed (IsFinallyEntryEdge): that finally runs on the way OUT of the routine,
    /// under the exception, and dcc64 37.0 gives no W1080 for `try Fail; finally .. end`
    /// at the end.</summary>
    /// <param name="ACfg"><!-- drag-lint:auto type -->TCfg</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.FACTA.Support.TNoReturnRun.IsFinallyEntryEdge, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.IsFinallyEntryEdge"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Contains"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FallsOffEnd(ACfg: TCfg): Boolean;
    /// <param name="ACfg"><!-- drag-lint:auto type -->TCfg</param>
    /// <param name="AFrom"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ATo"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (Source.Items.Count = 0) or
    /// not NodeWithin(Source.Items[Source.Items.Count - 1].Node, Body).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto -->1.66 R5: AFrom -&gt; ATo enters a finally body from OUTSIDE it, and
    /// AFrom does not complete the try body normally: AFrom never returns, or its own flow goes on
    /// elsewhere too (a try body that always diverts gets this edge from its region entry only "to
    /// keep the finally reachable", see TCfgBuilder; the normal-completion edge comes from the
    /// body's single last block). An edge that stays inside one finally, or a finally whose first
    /// statement is compound (an entry block with no item of its own), is followed as before.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.FallsOffEnd (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.FACTA.Support.FinallyBodyOf, DRagLint.V156.FACTA.Support.NodeWithin, System.Generics.Collections.TList.GetItem, TreeSitter.TTSNodeHelper.IsNull</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V156.FACTA.Support.FinallyBodyOf"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.NodeWithin"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Check"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsFinallyEntryEdge(ACfg: TCfg; AFrom, ATo: Integer): Boolean; static;
    /// <summary><!-- drag-lint:auto sum -->1.66 R5: W1080 is switched off at AOffset of
    /// the file: the last $WARN INVALID_NORETURN switch before it says OFF, or $WARNINGS
    /// OFF holds; $PUSHOPT / $POPOPT save and restore both. Reads the bytes on disk (the
    /// preprocessor blanks directives in Src). A switch in an inactive $IFDEF branch or
    /// in an include file is not told apart -- the first makes the rule silent, the
    /// second is not seen.</summary>
    /// <param name="AOffset"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: NoRetOff or WarnOff.</returns>
    /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: Odd, System.Generics.Collections.TStack.Create/0, System.Generics.Collections.TStack.Pop, System.Generics.Collections.TStack.Push, System.Math.Min/2, System.StrUtils.StartsStr, System.SysUtils.TEncoding.GetASCII, System.SysUtils.TEncoding.GetString/3, System.SysUtils.TStringHelper.Join/2, System.SysUtils.TStringHelper.Split/2, System.SysUtils.UpperCase/1</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 38 lines (full implementation)</para>
    /// <para>Reads: FRawSrc</para>
    /// <seealso cref="System.Generics.Collections.TStack.Create"/>
    /// <seealso cref="System.Generics.Collections.TStack.Pop"/>
    /// <seealso cref="System.Generics.Collections.TStack.Push"/>
    /// <seealso cref="System.Math.Min"/>
    /// <seealso cref="System.StrUtils.StartsStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NoReturnWarningOff(AOffset: Integer): Boolean;
    /// <summary><!-- drag-lint:auto sum -->The index knows the routine and it carries the
    /// noreturn directive (as written or as stored).</summary>
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False;
    /// MatchStr(NO_RETURN_DIRECTIVE, SplitString(LowerCase(Symbol.Directives), ' ')).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindEnclosingRoutineByImpl, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolExtra, DRagLint.V156.FACTA.Support.HeaderHasNoReturn, DRagLint.V156.FACTA.Support.LastName, DRagLint.V156.FACTA.Support.TNoReturnRun.Text, Integer, System.StrUtils.MatchStr, System.StrUtils.SplitString, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.StartPoint</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 15 lines (full implementation)</para>
    /// <para>Reads: FCtx</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindEnclosingRoutineByImpl"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolExtra"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.HeaderHasNoReturn"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.LastName"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Text"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsDeclaredNoReturn(const ARoutine: TTSNode): Boolean;
    /// <summary><!-- drag-lint:auto sum -->The indexed RTL declares Abort with the
    /// directive: the code base is compiled by a compiler that has it (Delphi 13). Asked
    /// once per run.</summary>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: FDirectiveKnown = KNOWN_YES.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolExtra</para>
    /// <para>Reads: FDirectiveKnown, FCtx   Writes: FDirectiveKnown</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolExtra"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Check"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CompilerKnowsDirective: Boolean;
    /// <summary><!-- drag-lint:auto sum -->The class, or one of its ancestors, lists an
    /// interface: a method may implement an interface method, and then the interface
    /// dictates its directives (E2211).</summary>
    /// <param name="AClassId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.MayBeMarked (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors, DRagLint.V156.FACTA.Support.IsInterfaceName, DRagLint.V156.FACTA.Support.LastName, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/1</para>
    /// <para>Reads: FCtx</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.IsInterfaceName"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.LastName"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasInterfaces(AClassId: Int64): Boolean;
    /// <summary><!-- drag-lint:auto sum -->The routine is one whose declaration its
    /// author is free to change: the index knows it, it does not carry the directive yet,
    /// and no ancestor, interface, form file or event type dictates it.</summary>
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AName"><!-- drag-lint:auto type -->out TTSNode</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindEnclosingRoutineByImpl, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolExtra, DRagLint.V156.FACTA.Support.AnyFixed, DRagLint.V156.FACTA.Support.FlatText, DRagLint.V156.FACTA.Support.HeaderHasNoReturn, DRagLint.V156.FACTA.Support.LastName, DRagLint.V156.FACTA.Support.TNoReturnRun.HasInterfaces, DRagLint.V156.FACTA.Support.TNoReturnRun.Text, Integer, System.StrUtils.ContainsStr (+7 more)</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 19 lines (full implementation)</para>
    /// <para>Reads: FCtx</para>
    /// <para>Mutates: AName (out)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindEnclosingRoutineByImpl"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolExtra"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.AnyFixed"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.FlatText"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.HeaderHasNoReturn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MayBeMarked(const ARoutine: TTSNode; out AName: TTSNode): Boolean;
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.Support.TNoReturnRun.Check (DRagLint.V156.FACTA.Support.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Cfg.TCfgBuilder.Build, DRagLint.V156.FACTA.Support.LastName, DRagLint.V156.FACTA.Support.TNoReturnFacts.CalleeText, DRagLint.V156.FACTA.Support.TNoReturnFacts.Oracle, DRagLint.V156.FACTA.Support.TNoReturnRun.CompilerKnowsDirective, DRagLint.V156.FACTA.Support.TNoReturnRun.Emit, DRagLint.V156.FACTA.Support.TNoReturnRun.FallsOffEnd, DRagLint.V156.FACTA.Support.TNoReturnRun.IsDeclaredNoReturn, DRagLint.V156.FACTA.Support.TNoReturnRun.KeepsCompilerQuiet, DRagLint.V156.FACTA.Support.TNoReturnRun.MayBeMarked (+10 more)</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 27 lines (full implementation)</para>
    /// <para>Reads: FFacts, FSrc</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBuilder.Build"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.LastName"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.CalleeText"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.Oracle"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.CompilerKnowsDirective"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckRoutine(const ARoutine: TTSNode);
  public
    /// <summary>Parses nothing itself: takes the tree of ACtx.Path from the parse cache.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.TV156FACTARules.CheckFile (DRagLint.V156.FACTA.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V156.FACTA.Support.TNoReturnFacts.Create, System.Generics.Collections.TList.Create/0, TreeSitter.TTSTree.RootNode</para>
    /// <para>constructor</para>
    /// <para>Reads: FParsed, FSrc   Writes: FCtx, FFindings, FParsed, FSrc, FRawSrc, FRoot, FFacts</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnFacts.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Check"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const ACtx: TV151FileCtx);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FFacts, FFindings</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Check"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.CompilerKnowsDirective"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Create"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Emit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Checks every routine of the unit.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.TV156FACTARules.CheckFile (DRagLint.V156.FACTA.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Cfg.CfgFindProcs, DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine, TreeSitter.TTSNodeHelper.ChildByField/1</para>
    /// <para>Reads: FParsed, FCtx, FRoot</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.CfgFindProcs"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.CompilerKnowsDirective"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Check;
    /// <summary>The findings of Check.</summary>
    /// <returns>Empty when there are none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.FACTA.TV156FACTARules.CheckFile (DRagLint.V156.FACTA.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: FFindings.ToArray</para>
    /// <para>Reads: FFindings</para>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Check"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.CheckRoutine"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.CompilerKnowsDirective"/>
    /// <seealso cref="DRagLint.V156.FACTA.Support.TNoReturnRun.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Findings: TArray<TLintFinding>;
  end;

implementation

uses
  DRagLint.Lint.InReach,
  System.StrUtils
  , System.Math
  , FireDAC.Comp.Client
  , FireDAC.Stan.Param
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Index.IndexFacts
  , DRagLint.Storage.SQLite
  ;

const
  SEVERITY_WARNING = 'warning';
  SEVERITY_HINT = 'hint';
  NODE_STATEMENT = 'statement';
  NODE_CALL = 'exprCall';
  NODE_DOT = 'exprDot';
  NODE_IDENTIFIER = 'identifier';
  NODE_ASSIGNMENT = 'assignment';
  NODE_COMMENT = 'comment';
  NODE_PREFIX_PP = 'pp';
  LIST_NODES: array[0..1] of string = ('block', 'statements');
  FIELD_ENTITY = 'entity';
  FIELD_LHS = 'lhs';
  FIELD_RHS = 'rhs';
  FIELD_HEADER = 'header';
  FIELD_NAME = 'name';
  RESULT_NAME = 'result';
  EXIT_NAME = 'exit';
  { a call qualified by one of these is the RTL routine of that name }
  RTL_OWNERS: array[0..3] of string = ('system', 'sysutils', 'system.sysutils', 'winapi.windows');
  { a routine with one of these directives has a signature somebody else dictates }
  FIXED_DIRECTIVES: array[0..5] of string = ('virtual', 'dynamic', 'override', 'abstract', 'message', 'external');
  NO_RETURN_DIRECTIVE = 'noreturn';
  { the RTL routine whose declaration tells whether the indexed compiler has the directive }
  PROBE_ROUTINE = 'Abort';
  EVENT_PARAM = '(sender:';
  KNOWN_NO = 1;
  KNOWN_YES = 2;
  EXTERNAL_SQL = 'SELECT start_line, start_col, external_target FROM refs WHERE file_id = :f AND external_target IS NOT NULL ' +
    'AND kind IN (''call'', ''member-access'')';
  EDGE_SQL = 'SELECT r.start_line, r.start_col, e.target_symbol_id FROM refs r JOIN call_edges e ON e.ref_id = r.id ' +
    'AND e.confidence = ''certain'' WHERE r.file_id = :f';
  MSG_AFTER = 'Code after the call to "%s" is never reached: "%s" is a noreturn routine';
  MSG_FALLS = 'Routine "%s" is declared noreturn but a path falls off its end (or leaves by Exit): every path must end in raise, Halt, Abort or a call to a noreturn routine';
  MSG_UNMARKED = 'Routine "%s" never returns (every path ends in raise, Halt, Abort or a call to a noreturn routine) ' +
    'but is not declared noreturn; add the noreturn directive to its declaration';
  { 1.66 R5: tree-sitter node types the W1080 alignment reads }
  NODE_PROC_ATTRIBUTE = 'procAttribute';
  NODE_NORETURN_TOKEN = 'kNoreturn';
  NODE_DECL_PROC = 'declProc';
  NODE_TRY = 'try';
  NODE_FINALLY_TOKEN = 'kFinally';
  NODE_STATEMENTS = 'statements';
  { compiler switches that silence W1080 (upper case, blanks removed) }
  SW_PREFIX = '{$';
  SW_NORETURN = 'WARNINVALID_NORETURN';
  SW_WARNINGS = 'WARNINGS';
  SW_OFF = 'OFF';
  SW_PUSH = 'PUSHOPT';
  SW_POP = 'POPOPT';
  DIRECTIVE_CLOSE = Ord('}');

function NodeText(const ANode: TTSNode; const ASrc: TBytes): string;
var
  First, Last: Integer;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  First:= Integer(ANode.StartByte);
  Last := Integer(ANode.EndByte);
  if (Last > First) and (Last <= Length(ASrc)) then Result:= TEncoding.UTF8.GetString(ASrc, First, Last - First);
end;

{ Lower case without any blank. }
function FlatText(const AText: string): string;
begin
  Result:= string.Join('', LowerCase(AText).Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty));
end;

{ TFoo<T>.Bar -> Bar }
function LastName(const AName: string): string;
begin
  Result:= Copy(AName, LastDelimiter('.', AName) + 1, MaxInt);
end;

function IsInterfaceName(const AName: string): Boolean;
begin
  Result:= (Length(AName) > 1) and (AName[1] = 'I') and CharInSet(AName[2], ['A'..'Z']);
end;

function SiteKey(ALine, ACol: Integer): string;
begin
  Result:= Format('%d:%d', [ALine, ACol]);
end;

{ A named node of a statement list that is not a statement: a comment, a directive, or a keyword
  such as the list's own kEnd. }
function IsNoCode(const ANodeType: string): Boolean;
begin
  Result:= (ANodeType = NODE_COMMENT) or StartsStr(NODE_PREFIX_PP, ANodeType) or
    ((Length(ANodeType) > 1) and (ANodeType[1] = 'k') and CharInSet(ANodeType[2], ['A'..'Z']));
end;

{ One of the directives is one somebody else dictates. }
function AnyFixed(const ADirectives: TArray<string>): Boolean;
var
  Directive: string;
begin
  Result:= False;
  for Directive in ADirectives do
    Result:= Result or MatchStr(Directive, FIXED_DIRECTIVES);
end;

{ The statement itself, without the wrapper that carries its semicolon. }
function Unwrapped(const AStatement: TTSNode): TTSNode;
begin
  Result:= AStatement;
  if (Result.NodeType = NODE_STATEMENT) and (Result.NamedChildCount > 0) then Result:= Result.NamedChild(0);
end;

{ 1.66 R5: the routine header (a declProc node) carries the noreturn directive as written. }
function HeaderHasNoReturn(const AHeader: TTSNode): Boolean;
var
  I, J: Integer;
  Attr: TTSNode;
begin
  Result:= False;
  if AHeader.IsNull then Exit;
  for I:= 0 to AHeader.NamedChildCount - 1 do
  begin
    Attr:= AHeader.NamedChild(I);
    if Attr.NodeType = NODE_PROC_ATTRIBUTE then
      for J:= 0 to Attr.NamedChildCount - 1 do
        if Attr.NamedChild(J).NodeType = NODE_NORETURN_TOKEN then Exit(True);
  end;
end;

{ 1.67 NRFIX: the routine header (declProc) that starts on ARow (0-based) under ANode; a null node
  when there is none. Descends only into children whose rows span ARow. }
function DeclHeaderAt(const ANode: TTSNode; ARow: Integer): TTSNode;
var
  I    : Integer;
  Child: TTSNode;
begin
  if (ANode.NodeType = NODE_DECL_PROC) and (Integer(ANode.StartPoint.Row) = ARow) then Exit(ANode);
  for I:= 0 to ANode.NamedChildCount - 1 do
  begin
    Child:= ANode.NamedChild(I);
    if (Integer(Child.StartPoint.Row) <= ARow) and (Integer(Child.EndPoint.Row) >= ARow) then
    begin
      Result:= DeclHeaderAt(Child, ARow);
      if not Result.IsNull then Exit;
    end;
  end;
  Result:= Default(TTSNode);
end;

{ 1.66 R5: the finally body (the statements after kFinally of a try) that holds ANode, innermost
  first; a null node when ANode is in no finally body. }
function FinallyBodyOf(const ANode: TTSNode): TTSNode;
var
  Node, Owner: TTSNode;
  I: Integer;
  SeenFinally: Boolean;
begin
  Node:= ANode;
  while not Node.IsNull do
  begin
    Owner:= Node.Parent;
    if Owner.IsNull then Break;
    if (Owner.NodeType = NODE_TRY) and (Node.NodeType = NODE_STATEMENTS) then
    begin
      SeenFinally:= False;
      for I:= 0 to Owner.NamedChildCount - 1 do
        if Owner.NamedChild(I).NodeType = NODE_FINALLY_TOKEN then SeenFinally:= True
        else if SeenFinally and (Owner.NamedChild(I).StartByte = Node.StartByte) then Exit(Node);
    end;
    Node:= Owner;
  end;
  Result:= Default(TTSNode);
end;

{ True when AInner lies inside AOuter (byte ranges). }
function NodeWithin(const AInner, AOuter: TTSNode): Boolean;
begin
  Result:= (AInner.StartByte >= AOuter.StartByte) and (AInner.EndByte <= AOuter.EndByte);
end;

{ TNoReturnFacts }

constructor TNoReturnFacts.Create(const AStore, ALibStore: ISymbolStore; AFileId: Int64; const APath: string; const ASrc: TBytes);
begin
  inherited Create;
  FStore   := AStore;
  FLibStore:= ALibStore;
  FFileId  := if AStore <> nil then AFileId else 0;
  FPath    := APath;
  FSrc     := ASrc;
  FById    := TDictionary<Int64, Boolean>.Create;
  FByName  := TDictionary<string, Boolean>.Create;
  FHits    := TList<TTSNode>.Create;
  FImplNoRet:= TDictionary<Int64, Boolean>.Create;
end;

destructor TNoReturnFacts.Destroy;
begin
  FExternal.Free;
  FImplNoRet.Free;
  FHits.Free;
  FByName.Free;
  FById.Free;
  FEdges.Free;
  inherited;
end;

{ The certain call edges of the file, read once: call site -> callee. }
procedure TNoReturnFacts.LoadEdges;
var
  Query: TFDQuery;
begin
  if FEdges <> nil then Exit;
  FEdges:= TDictionary<string, Int64>.Create;
  FExternal:= TDictionary<string, string>.Create;
  if (FStore is not TSQLiteSymbolStore) or (FFileId = 0) then Exit;
  Query:= TFDQuery.Create(nil);
  try
    Query.Connection:= (FStore as TSQLiteSymbolStore).GetConnection;
    Query.SQL.Text  := EDGE_SQL + ' AND ' + CallsOnlyEdgeSql('e', (FStore as TSQLiteSymbolStore).HasCallEdgeKind); { 1.68: calls only }
    Query.ParamByName('f').AsLargeInt:= FFileId;
    Query.Open;
    while not Query.Eof do
    begin
      FEdges.AddOrSetValue(SiteKey(Query.Fields[0].AsInteger, Query.Fields[1].AsInteger), Query.Fields[2].AsLargeInt);
      Query.Next;
    end;
    if FLibStore = nil then Exit;
    Query.Close;
    Query.SQL.Text:= EXTERNAL_SQL;
    Query.ParamByName('f').AsLargeInt:= FFileId;
    Query.Open;
    while not Query.Eof do
    begin
      FExternal.AddOrSetValue(SiteKey(Query.Fields[0].AsInteger, Query.Fields[1].AsInteger), Query.Fields[2].AsString);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ The name node of the callee and, for a dotted call, what stands before the last dot. }
function TNoReturnFacts.Callee(const AStatement: TTSNode; out AName: TTSNode; out AOwner: string): Boolean;
var
  Node: TTSNode;
begin
  AOwner:= '';
  AName := AStatement;
  if AStatement.IsNull then Exit(False);
  Node:= Unwrapped(AStatement);
  if Node.NodeType = NODE_CALL then Node:= Node.ChildByField(FIELD_ENTITY);
  if Node.IsNull then Exit(False);
  if Node.NodeType = NODE_DOT then
  begin
    AOwner:= FlatText(NodeText(Node.ChildByField(FIELD_LHS), FSrc));
    Node  := Node.ChildByField(FIELD_RHS);
    if Node.IsNull or (AOwner = '') then Exit(False);
  end;
  AName := Node;
  Result:= Node.NodeType = NODE_IDENTIFIER;
end;

function TNoReturnFacts.SymbolNeverReturns(AId: Int64): Boolean;
begin
  if FById.TryGetValue(AId, Result) then Exit;
  Result:= FStore.GetSymbolExtra(AId).NoReturn <> NORETURN_NONE;
  FById.Add(AId, Result);
end;

{ 1.66 R5: the callee is a routine of THIS file declared apart from its body (forward or interface),
  the call comes after the body's header, and that header carries noreturn. The index stores the
  directives of the declaration only (an extractor fact for 1.68); the parse tree has the header. }
function TNoReturnFacts.ImplHeaderNoReturn(AId: Int64; ACallLine: Integer): Boolean;
var
  Symbol: TSymbol;
  Parsed: TParsedFile;
  Proc  : TTSNode;
begin
  Result:= False;
  if FFileId = 0 then Exit;
  Symbol:= FStore.GetSymbolById(AId);
  if (Symbol.Id <= 0) or (Symbol.FileId <> FFileId) or (Symbol.ImplStartLine <= 0) or
     (Symbol.ImplStartLine = Symbol.StartLine) or (Symbol.ImplStartLine >= ACallLine) then Exit;
  if FImplNoRet.TryGetValue(AId, Result) then Exit;
  if not FProcsRead then
  begin
    FProcsRead:= True;
    Parsed:= TAstParseCache.Get(FPath);
    if (Parsed.Tree <> nil) and (Length(Parsed.Src) = Length(FSrc)) then FProcs:= CfgFindProcs(Parsed.Tree.RootNode);
  end;
  for Proc in FProcs do
    if Integer(Proc.ChildByField(FIELD_HEADER).StartPoint.Row) + 1 = Symbol.ImplStartLine then
    begin
      Result:= HeaderHasNoReturn(Proc.ChildByField(FIELD_HEADER));
      Break;
    end;
  FImplNoRet.Add(AId, Result);
end;

{ 1.67 NRFIX: before the body's header the compiler has seen only the declaration, so only a
  noreturn written there counts. EXT168-NORETFWD merges the body header's noreturn onto the
  declaration in the index, so the parse tree answers; without a tree the index answers. }
function TNoReturnFacts.DeclOnlyNoReturn(AId: Int64; ACallLine: Integer; out ANoReturn: Boolean): Boolean;
var
  Symbol: TSymbol;
  Parsed: TParsedFile;
begin
  ANoReturn:= False;
  Result   := False;
  if FFileId = 0 then Exit;
  Symbol:= FStore.GetSymbolById(AId);
  if (Symbol.Id <= 0) or (Symbol.FileId <> FFileId) or (Symbol.ImplStartLine <= 0) or
     (Symbol.ImplStartLine = Symbol.StartLine) or (Symbol.ImplStartLine <= ACallLine) then Exit;
  Parsed:= TAstParseCache.Get(FPath);
  if (Parsed.Tree = nil) or (Length(Parsed.Src) <> Length(FSrc)) then Exit;
  ANoReturn:= HeaderHasNoReturn(DeclHeaderAt(Parsed.Tree.RootNode, Symbol.StartLine - 1));
  Result   := True;
end;

{ Every symbol the name can mean here, in both indexes, is a routine that carries the fact: a variable, a
  field or a routine that returns under the same name makes the answer False. }
function TNoReturnFacts.NameNeverReturns(const AName: string): Boolean;
var
  Stores: TArray<ISymbolStore>;
  Store : ISymbolStore;
  Symbol: TSymbol;
  Found : Boolean;
begin
  if FByName.TryGetValue(LowerCase(AName), Result) then Exit;
  Found := False;
  Result:= True;
  Stores:= [FStore, FLibStore];
  for Store in Stores do
    if Result and (Store <> nil) then
      for Symbol in BareInReach(Store, if Store = FStore then FFileId else 0, Store.FindSymbolsByExactName(AName)) do
      begin
        Found := True;
        Result:= (Symbol.Kind in [skProcedure, skFunction, skMethod]) and (Store.GetSymbolExtra(Symbol.Id).NoReturn <> NORETURN_NONE);
        if not Result then Break;
      end;
  Result:= Result and Found;
  FByName.Add(LowerCase(AName), Result);
end;

function TNoReturnFacts.LibraryNeverReturns(const AQName: string): Boolean;
begin
  if FByName.TryGetValue(LowerCase(AQName), Result) then Exit;
  var Routines: TArray<TSymbol>:= FLibStore.FindSymbolsByQualifiedName(AQName);
  Result:= Routines <> nil;
  for var Symbol: TSymbol in Routines do
  begin
    var Never: Boolean:= (Symbol.Kind in [skProcedure, skFunction, skMethod]) and (FLibStore.GetSymbolExtra(Symbol.Id).NoReturn <> NORETURN_NONE);
    if not Never and FByBody and not MatchStr('virtual', Symbol.Directives.Split([' '])) and not MatchStr('dynamic', Symbol.Directives.Split([' ']))
       and not MatchStr('override', Symbol.Directives.Split([' '])) then
      Never:= TIndexFactText.NoReturn(FLibStore.GetSymbolFacts(Symbol.Id).IndexFacts);
    Result:= Result and Never;
  end;
  FByName.Add(LowerCase(AQName), Result);
end;

{ A finally body is emitted once per way out of its try, so one statement can be asked about twice. }
procedure TNoReturnFacts.AddHit(const AStatement: TTSNode);
var
  Seen: TTSNode;
begin
  for Seen in FHits do
    if Seen.StartByte = AStatement.StartByte then Exit;
  FHits.Add(AStatement);
end;

function TNoReturnFacts.CallNeverReturns(const AStatement: TTSNode): Boolean;
var
  Name : TTSNode;
  Owner: string;
  Id   : Int64;
  Line : Integer;
  Bound: string;
begin
  Result:= False;
  if (FStore = nil) or not Callee(AStatement, Name, Owner) then Exit;
  LoadEdges;
  Line:= Integer(Name.StartPoint.Row) + 1;
  if FEdges.TryGetValue(SiteKey(Line, TAstParseCache.CharCol(FPath, Name.StartPoint)), Id) then
  begin
    if not DeclOnlyNoReturn(Id, Line, Result) then
      Result:= SymbolNeverReturns(Id) or ImplHeaderNoReturn(Id, Line);
  end
  else if FExternal.TryGetValue(SiteKey(Line, TAstParseCache.CharCol(FPath, Name.StartPoint)), Bound) then
    Result:= LibraryNeverReturns(Bound)
  else if (Owner = '') or MatchStr(Owner, RTL_OWNERS) then
    Result:= NameNeverReturns(NodeText(Name, FSrc));
  if Result then AddHit(AStatement);
end;

function TNoReturnFacts.Oracle: TCfgNoReturnCall;
begin
  Result:= function(const AStatement: TTSNode): Boolean
    begin
      Result:= CallNeverReturns(AStatement);
    end;
end;

function TNoReturnFacts.CalleeText(const AStatement: TTSNode): string;
var
  Name : TTSNode;
  Owner: string;
begin
  Result:= if Callee(AStatement, Name, Owner) then NodeText(Name, FSrc) else '';
end;

{ TNoReturnRun }

constructor TNoReturnRun.Create(const ACtx: TV151FileCtx);
var
  Parsed: TParsedFile;
begin
  inherited Create;
  FCtx     := ACtx;
  FFindings:= TList<TLintFinding>.Create;
  Parsed   := TAstParseCache.Get(ACtx.Path);
  FParsed  := Parsed.Tree <> nil;
  if not FParsed then Exit;
  FSrc  := Parsed.Src;
  FRawSrc:= Parsed.RawSrc;
  FRoot := Parsed.Tree.RootNode;
  FFacts:= TNoReturnFacts.Create(ACtx.Store, ACtx.LibStore, ACtx.FileId, ACtx.Path, FSrc);
end;

destructor TNoReturnRun.Destroy;
begin
  FFacts.Free;
  FFindings.Free;
  inherited;
end;

function TNoReturnRun.Findings: TArray<TLintFinding>;
begin
  Result:= FFindings.ToArray;
end;

procedure TNoReturnRun.Emit(const ASeverity, AMessage, ASymbolName: string; const ANode: TTSNode);
var
  Finding: TLintFinding;
begin
  Finding:= Default(TLintFinding);
  Finding.RuleId    := RULE_NORETURN_CONTRACT;
  Finding.Severity  := ASeverity;
  Finding.Message   := AMessage;
  Finding.FilePath  := FCtx.Path;
  Finding.StartLine := Integer(ANode.StartPoint.Row) + 1;
  Finding.StartCol  := TAstParseCache.CharCol(FCtx.Path, ANode.StartPoint);
  Finding.EndLine   := Integer(ANode.EndPoint.Row) + 1;
  Finding.EndCol    := TAstParseCache.CharCol(FCtx.Path, ANode.EndPoint);
  Finding.SymbolName:= ASymbolName;
  FFindings.Add(Finding);
end;

function TNoReturnRun.Text(const ANode: TTSNode): string;
begin
  Result:= NodeText(ANode, FSrc);
end;

{ The statement that follows AStatement in the same statement list. }
class function TNoReturnRun.NextStatement(const AStatement: TTSNode; out ANext: TTSNode): Boolean;
var
  List: TTSNode;
  I   : Integer;
  Past: Boolean;
begin
  ANext:= AStatement;
  List := AStatement.Parent;
  if List.IsNull or not MatchStr(List.NodeType, LIST_NODES) then Exit(False);
  Past:= False;
  for I:= 0 to List.NamedChildCount - 1 do
  begin
    ANext:= List.NamedChild(I);
    if Past and not IsNoCode(ANext.NodeType) then Exit(True);
    Past:= Past or (ANext.StartByte = AStatement.StartByte);
  end;
  Result:= False;
end;

{ `Result := X`, `<function name> := X` and `Exit` after a call that never returns are written to
  keep a compiler quiet that does not know the callee; the Delphi 13 compiler reports the
  assignment itself (H2077). }
function TNoReturnRun.KeepsCompilerQuiet(const ANext: TTSNode; const ARoutineName: string): Boolean;
var
  Node  : TTSNode;
  Target: string;
begin
  Node:= Unwrapped(ANext);
  if Node.NodeType <> NODE_ASSIGNMENT then Exit(StatementKeyword(ANext, FSrc) = EXIT_NAME);
  Target:= FlatText(Text(Node.ChildByField(FIELD_LHS)));
  Result:= (Target = RESULT_NAME) or (Target = LowerCase(ARoutineName));
end;

{ Something reachable leaves the routine, and everything that does is a raise, Halt, Abort or a
  call that never returns. A routine that only loops forever has no way out at all: False. }
class function TNoReturnRun.NeverReturns(ACfg: TCfg): Boolean;
var
  Seen: TList<Integer>;
  I, Next: Integer;
begin
  Result:= False;
  Seen  := TList<Integer>.Create;
  try
    Seen.Add(ACfg.EntryIdx);
    I:= 0;
    while I < Seen.Count do
    begin
      for Next in ACfg.Blocks[Seen[I]].Succ do
        if Next = ACfg.ExitIdx then
        begin
          if not ACfg.Blocks[Seen[I]].NoReturn then Exit(False);
          Result:= True;
        end
        else if not Seen.Contains(Next) then Seen.Add(Next);
      Inc(I);
    end;
  finally
    Seen.Free;
  end;
end;

{ The mirror of NeverReturns: some reachable block reaches the routine's end without a raise,
  Halt, Abort or noreturn call (a plain Exit counts: it returns). Reuses the CFG's NoReturn mark.
  1.66 R5: the builder's edge into a finally body from a try body that never completes is not
  followed (IsFinallyEntryEdge): that finally runs on the way OUT of the routine, under the
  exception, and dcc64 37.0 gives no W1080 for `try Fail; finally .. end` at the end. }
function TNoReturnRun.FallsOffEnd(ACfg: TCfg): Boolean;
var
  Seen: TList<Integer>;
  I, Next: Integer;
begin
  Result:= False;
  Seen  := TList<Integer>.Create;
  try
    Seen.Add(ACfg.EntryIdx);
    I:= 0;
    while (I < Seen.Count) and not Result do
    begin
      for Next in ACfg.Blocks[Seen[I]].Succ do
        if Next = ACfg.ExitIdx then
          Result:= Result or not ACfg.Blocks[Seen[I]].NoReturn
        else if not Seen.Contains(Next) and not IsFinallyEntryEdge(ACfg, Seen[I], Next) then Seen.Add(Next);
      Inc(I);
    end;
  finally
    Seen.Free;
  end;
end;

{ 1.66 R5: AFrom -> ATo enters a finally body from OUTSIDE it, and AFrom does not complete the try
  body normally: AFrom never returns, or its own flow goes on elsewhere too (a try body that always
  diverts gets this edge from its region entry only "to keep the finally reachable", see
  TCfgBuilder; the normal-completion edge comes from the body's single last block). An edge that
  stays inside one finally, or a finally whose first statement is compound (an entry block with no
  item of its own), is followed as before. }
class function TNoReturnRun.IsFinallyEntryEdge(ACfg: TCfg; AFrom, ATo: Integer): Boolean;
var
  Source, Target: TCfgBlock;
  Body: TTSNode;
begin
  Source:= ACfg.Blocks[AFrom];
  Target:= ACfg.Blocks[ATo];
  if not (Source.NoReturn or (Source.Succ.Count > 1)) or (Target.Items.Count = 0) then Exit(False);
  Body:= FinallyBodyOf(Target.Items[0].Node);
  if Body.IsNull then Exit(False);
  Result:= (Source.Items.Count = 0) or not NodeWithin(Source.Items[Source.Items.Count - 1].Node, Body);
end;

// 1.66 R5: W1080 is switched off at AOffset of the file: the last $WARN INVALID_NORETURN switch
// before it says OFF, or $WARNINGS OFF holds; $PUSHOPT / $POPOPT save and restore both. Reads the
// bytes on disk (the preprocessor blanks directives in Src). A switch in an inactive $IFDEF branch
// or in an include file is not told apart -- the first makes the rule silent, the second is not seen.
function TNoReturnRun.NoReturnWarningOff(AOffset: Integer): Boolean;
var
  Stack: TStack<Integer>;
  I, J, Last, Saved: Integer;
  Body: string;
  NoRetOff, WarnOff: Boolean;
begin
  NoRetOff:= False;
  WarnOff := False;
  Last    := Min(AOffset, Length(FRawSrc)) - 1;
  Stack   := TStack<Integer>.Create;
  try
    I:= 0;
    while I < Last do
    begin
      if (FRawSrc[I] = Ord(SW_PREFIX[1])) and (FRawSrc[I + 1] = Ord(SW_PREFIX[2])) then
      begin
        J:= I + 2;
        while (J <= Last) and (FRawSrc[J] <> DIRECTIVE_CLOSE) do Inc(J);
        Body:= UpperCase(string.Join('', TEncoding.ASCII.GetString(FRawSrc, I + 2, J - I - 2).Split([' ', #9, #10, #13],
          TStringSplitOptions.ExcludeEmpty)));
        if StartsStr(SW_NORETURN, Body) then NoRetOff:= Body = SW_NORETURN + SW_OFF
        else if StartsStr(SW_WARNINGS, Body) then WarnOff:= Body = SW_WARNINGS + SW_OFF
        else if Body = SW_PUSH then Stack.Push(Ord(NoRetOff) + 2 * Ord(WarnOff))
        else if (Body = SW_POP) and (Stack.Count > 0) then
        begin
          Saved   := Stack.Pop;
          NoRetOff:= Odd(Saved);
          WarnOff := Saved >= 2;
        end;
        I:= J;
      end;
      Inc(I);
    end;
  finally
    Stack.Free;
  end;
  Result:= NoRetOff or WarnOff;
end;

{ The index knows the routine and it carries the noreturn directive (as written or as stored). }
function TNoReturnRun.IsDeclaredNoReturn(const ARoutine: TTSNode): Boolean;
var
  Header, AName: TTSNode;
  Symbol: TSymbol;
begin
  Result:= False;
  Header:= ARoutine.ChildByField(FIELD_HEADER);
  if Header.IsNull or (FCtx.Store = nil) or (FCtx.FileId = 0) then Exit;
  AName:= Header.ChildByField(FIELD_NAME);
  if AName.IsNull then Exit;
  Symbol:= FCtx.Store.FindEnclosingRoutineByImpl(FCtx.FileId, Integer(ARoutine.StartPoint.Row) + 1);
  if (Symbol.Id <= 0) or (not SameText(LastName(Text(AName)), Symbol.Name)) or (Symbol.Kind not in [skProcedure, skFunction, skMethod]) then Exit;
  Result:= MatchStr(NO_RETURN_DIRECTIVE, SplitString(LowerCase(Symbol.Directives), ' '))
    or (FCtx.Store.GetSymbolExtra(Symbol.Id).NoReturn <> NORETURN_NONE)
    or HeaderHasNoReturn(Header);
end;
{ The indexed RTL declares Abort with the directive: the code base is compiled by a compiler
  that has it (Delphi 13). Asked once per run. }
function TNoReturnRun.CompilerKnowsDirective: Boolean;
var
  Stores: TArray<ISymbolStore>;
  Store : ISymbolStore;
  Symbol: TSymbol;
begin
  if FDirectiveKnown = 0 then
  begin
    FDirectiveKnown:= KNOWN_NO;
    Stores:= [FCtx.LibStore, FCtx.Store];
    for Store in Stores do
      if Store <> nil then
        for Symbol in Store.FindSymbolsByExactName(PROBE_ROUTINE) do
          if (Symbol.Kind = skProcedure) and (Store.GetSymbolExtra(Symbol.Id).NoReturn = NORETURN_DIRECTIVE) then
            FDirectiveKnown:= KNOWN_YES;
  end;
  Result:= FDirectiveKnown = KNOWN_YES;
end;

{ The class, or one of its ancestors, lists an interface: a method may implement an interface
  method, and then the interface dictates its directives (E2211). }
function TNoReturnRun.HasInterfaces(AClassId: Int64): Boolean;
var
  Ancestor: TTypeAncestor;
  Part    : string;
begin
  Result:= False;
  for Part in FCtx.Store.GetSymbolById(AClassId).Heritage.Split([',']) do
    if IsInterfaceName(LastName(Trim(Part))) then Exit(True);
  for Ancestor in FCtx.Store.GetTransitiveAncestors(AClassId) do
    if IsInterfaceName(LastName(Ancestor.Name)) or not Ancestor.Resolved then Exit(True);
end;

{ The routine is one whose declaration its author is free to change: the index knows it, it does
  not carry the directive yet, and no ancestor, interface, form file or event type dictates it. }
function TNoReturnRun.MayBeMarked(const ARoutine: TTSNode; out AName: TTSNode): Boolean;
var
  Header: TTSNode;
  Symbol: TSymbol;
  Words : TArray<string>;
begin
  Result:= False;
  Header:= ARoutine.ChildByField(FIELD_HEADER);
  AName := ARoutine;
  if Header.IsNull or (FCtx.Store = nil) or (FCtx.FileId = 0) then Exit;
  AName:= Header.ChildByField(FIELD_NAME);
  if AName.IsNull then Exit;
  Symbol:= FCtx.Store.FindEnclosingRoutineByImpl(FCtx.FileId, Integer(ARoutine.StartPoint.Row) + 1);
  if (Symbol.Id <= 0) or (not SameText(LastName(Text(AName)), Symbol.Name)) or (Symbol.Kind not in [skProcedure, skFunction, skMethod]) then Exit;
  Words := SplitString(LowerCase(Symbol.Directives), ' ');
  Result:= not (Symbol.IsVirtual or MatchStr(NO_RETURN_DIRECTIVE, Words) or AnyFixed(Words) or ContainsStr(FlatText(Text(Header)), EVENT_PARAM)
    or HeaderHasNoReturn(Header));
  Result:= Result and (FCtx.Store.GetSymbolExtra(Symbol.Id).NoReturn = NORETURN_NONE);
  Result:= Result and ((Symbol.Kind <> skMethod) or (Symbol.ParentId <= 0) or not HasInterfaces(Symbol.ParentId));
end;

procedure TNoReturnRun.CheckRoutine(const ARoutine: TTSNode);
var
  Cfg : TCfg;
  Hit, Next, Name: TTSNode;
  Own, Called: string;
begin
  FFacts.Hits.Clear;
  Cfg:= TCfgBuilder.Build(ARoutine, FSrc, True, FFacts.Oracle());
  try
    if Cfg.Skipped or (Cfg.Blocks.Count = 0) then Exit;
    Own:= LastName(Text(ARoutine.ChildByField(FIELD_HEADER).ChildByField(FIELD_NAME)));
    for Hit in FFacts.Hits.ToArray do
      if NextStatement(Hit, Next) and not KeepsCompilerQuiet(Next, Own) then
      begin
        Called:= FFacts.CalleeText(Hit);
        Emit(SEVERITY_WARNING, Format(MSG_AFTER, [Called, Called]), '', Next);
      end;
    if IsDeclaredNoReturn(ARoutine) and FallsOffEnd(Cfg) and not NoReturnWarningOff(Integer(ARoutine.EndByte)) then
    begin
      Name:= ARoutine.ChildByField(FIELD_HEADER).ChildByField(FIELD_NAME);
      Emit(SEVERITY_WARNING, Format(MSG_FALLS, [Text(Name)]), LastName(Text(Name)), Name);
    end;
    if NeverReturns(Cfg) and CompilerKnowsDirective and MayBeMarked(ARoutine, Name) then
      Emit(SEVERITY_HINT, Format(MSG_UNMARKED, [Text(Name)]), LastName(Text(Name)), Name);
  finally
    Cfg.Free;
  end;
end;

procedure TNoReturnRun.Check;
var
  Routine: TTSNode;
begin
  if (not FParsed) or (FCtx.Store = nil) then Exit;
  for Routine in CfgFindProcs(FRoot) do
    if not Routine.ChildByField(FIELD_HEADER).IsNull then CheckRoutine(Routine);
end;

end.
