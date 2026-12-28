unit DRagLint.V156.MEMA.Support;

{ Wave v156 lane MEM-A -- helpers of DRagLint.V156.MEMA (private to the lane).

  container-items-leak (G-01): a LOCAL container that does not own its items (TList<T>, TStack<T>,
  TQueue<T>, TThreadList<T>, TDictionary<K, V>, the non-generic TList, and TObjectList / TObjectStack /
  TObjectQueue created with Create(False)) receives a FRESH instance of a class -- X.Add(TFoo.Create), or a
  local that only ever holds a TFoo.Create -- and nothing in the routine frees an item, hands an item on,
  or hands the container on. Only the container is released then, so every item leaks.

  Silent (each one is a fixture control):
    the container owns its items (TObjectList<T>.Create, OwnsObjects touched anywhere in the routine);
    an item is freed anywhere in the routine -- a loop over the container, X[I].Free, a cast of it;
    the container is returned, assigned to anything, passed to a routine, captured by "with";
    an item is passed to a routine or assigned to something that is not a local;
    the element type is an interface or a record, or the created type is not KNOWN to be a class
    (the file, then the project index, then the library index: an unknown type never reports);
    the constructor gets an owner (Self, Owner, AOwner, Application, ..);
    the added value is not fresh (a parameter, a field, a function result). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>What the lane knows about a type name.</summary>
  /// <remarks>
  /// mtkUnknown = declared nowhere the run can see, or declared with two different kinds.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.CollectTypeDecls (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.Create (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.DeclKind (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.StoreKind (DRagLint.V156.MEMA.Support.pas) (+1 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMemaTypeKind = (mtkUnknown, mtkClass, mtkInterface, mtkRecord, mtkOther);

  /// <summary>One run of container-items-leak over one parsed file.</summary>
  /// <remarks>
  /// Create, Run once, Free. Not thread-safe; the owner is TV156MEMARules.CheckFile.
  /// The stores may be nil: a type the file does not declare is unknown then, and an unknown type
  /// never reports.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V156.MEMA.TV156MEMARules.CheckFile (DRagLint.V156.MEMA.pas)</para>
  /// <para>Used in units: DRagLint.V156.MEMA</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMemaRun = class  // dl:ok god-class@e76b, high-response@e76b -- REVIEWED 2026-11-26 v156 MEM-A: one walker per file run; the classifiers share its tree helpers and the per-candidate state, splitting it would only pass that state around
  strict private
    FFile     : string;
    FSrc      : TBytes;
    FStore    : ISymbolStore;
    FLib      : ISymbolStore;
    FFindings : TList<TLintFinding>;
    FTypeDecls: TDictionary<string, TMemaTypeKind>;   // lower type name -> kind, file declarations
    FKindCache: TDictionary<string, TMemaTypeKind>;   // lower type name -> kind, store answers
    { state of the routine / candidate being judged }
    FLocals   : TDictionary<string, Boolean>;         // lower names of the routine's locals
    FAliases  : TDictionary<string, Boolean>;         // lower names of locals that hold an item
    FRoutine  : TTSNode;
    FName     : string;                               // lower name of the candidate container
    FAssigns  : Integer;
    FEscaped  : Boolean;
    FChanged  : Boolean;
    FHasAdd   : Boolean;
    FFirstAdd : TTSNode;
    FItemText : string;
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: '';
    /// TEncoding.UTF8.GetString(FSrc, S, L).</returns>
    /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyLoop (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.CollectCandidates (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.CollectLocals (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.FreshItem (DRagLint.V156.MEMA.Support.pas) (+4 more)</para>
    /// <para>Calls: Integer, System.SysUtils.TEncoding.GetString/3, System.SysUtils.TEncoding.GetUTF8, TreeSitter.TTSNodeHelper.EndByte, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="System.SysUtils.TEncoding.GetString"/>
    /// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.EndByte"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.StartByte"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NodeStr(const N: TTSNode): string;
    /// <summary><!-- drag-lint:auto sum -->The node's text without white space, case
    /// kept.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: B.ToString.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyMember (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.CollectCandidates (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.FreshItem (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.FreshLocal.Scan (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.LowerText (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.NodeStr, System.SysUtils.CharInSet/2, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.NodeStr"/>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Squeezed(const N: TTSNode): string;
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: LowerCase(Squeezed(N)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyAlias (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyMember (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyValue (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.CollectTypeDecls (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.Squeezed, System.SysUtils.LowerCase/1</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.Squeezed"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AssignTarget"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LowerText(const N: TTSNode): string;
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (not N.IsNull) and
    /// (N.NodeType = 'identifier').</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.AssignTarget (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyLoop (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.CollectCandidates (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.CollectLocals (DRagLint.V156.MEMA.Support.pas) (+4 more)</para>
    /// <para>Calls: TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Directives: static</para>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AssignTarget"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsIdent(const N: TTSNode): Boolean; static;
    /// <summary><!-- drag-lint:auto sum -->The first identifier at or under N, in source
    /// order; null when there is none.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->TTSNode -- Observed: N;
    /// FirstIdent(N.NamedChild(I)); Default(TTSNode).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyLoop (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.FirstIdent (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.V156.MEMA.Support.TMemaRun.FirstIdent, DRagLint.V156.MEMA.Support.TMemaRun.IsIdent, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.IsIdent"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FirstIdent(const N: TTSNode): TTSNode;
    /// <param name="A"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="B"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyAlias (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyContainer (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyLoop (DRagLint.V156.MEMA.Support.pas) (+2 more)</para>
    /// <para>Calls: TreeSitter.TTSNodeHelper.EndByte, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <para>Directives: static</para>
    /// <seealso cref="TreeSitter.TTSNodeHelper.EndByte"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.StartByte"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function SameNode(const A, B: TTSNode): Boolean; static;
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: MatchStr(N.NodeType,
    /// ROUTINE_NODES).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.CollectCandidates (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.CollectLocals (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AssignTarget"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsRoutineNode(const N: TTSNode): Boolean; static;
    /// <param name="ACall"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TTSNode&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyMember (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsExtra, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount</para>
    /// <para>Directives: static</para>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsExtra"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CallArgs(const ACall: TTSNode): TArray<TTSNode>; static;
    /// <param name="AAssign"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->TTSNode -- Observed: L; Default(TTSNode);
    /// L.NamedChild(I).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.CollectCandidates (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.FreshLocal.Scan (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.V156.MEMA.Support.TMemaRun.IsIdent, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.IsIdent"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AssignTarget(const AAssign: TTSNode): TTSNode;
    /// <summary><!-- drag-lint:auto sum -->type knowledge</summary>
    /// <param name="ADecl"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->TMemaTypeKind -- Observed: mtkOther; mtkInterface;
    /// mtkRecord; mtkClass.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.CollectTypeDecls (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: TreeSitter.TTSNodeHelper.Child, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.ChildCount, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 19 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function DeclKind(const ADecl: TTSNode): TMemaTypeKind; static;
    /// <summary><!-- drag-lint:auto sum -->The kind every type row of that name agrees
    /// on; mtkUnknown when there is none or they disagree.</summary>
    /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <param name="AFileId">The file that must see the type; 0 = every type.</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TMemaTypeKind -- Observed: mtkUnknown; One.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.KindOf (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.Lint.InReach.NamedInReach</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.InReach.NamedInReach"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AssignTarget"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.CallArgs"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function StoreKind(const AStore: ISymbolStore; AFileId: Int64; const AName: string): TMemaTypeKind; static;
    /// <summary><!-- drag-lint:auto sum -->ATypeName: a type as written, white space
    /// removed; a unit prefix and generic arguments are dropped.</summary>
    /// <param name="ATypeName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TMemaTypeKind -- Observed: StoreKind(FStore,
    /// Name); StoreKind(FLib, Name).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ElementMayLeak (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.FreshClassCreate (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: Copy, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.V156.MEMA.Support.TMemaRun.StoreKind, Pos, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LastDelimiter, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FTypeDecls, FKindCache, FStore, FFile, FLib</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.StoreKind"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.LastDelimiter"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function KindOf(const ATypeName: string): TMemaTypeKind;
    /// <summary><!-- drag-lint:auto sum -->AText = &lt;head&gt;.Create or
    /// &lt;head&gt;.Create(&lt;args&gt;), the .Create outside every bracket.</summary>
    /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AHead"><!-- drag-lint:auto type -->out string</param>
    /// <param name="AArgs"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; AHead &lt;&gt; ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ContainerElement (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.FreshClassCreate (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: Copy, System.StrUtils.EndsStr, System.StrUtils.StartsStr, System.SysUtils.CharInSet/2, System.SysUtils.LowerCase/1</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 26 lines (full implementation)</para>
    /// <para>Mutates: AHead (out), AArgs (out)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.StrUtils.EndsStr"/>
    /// <seealso cref="System.StrUtils.StartsStr"/>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function SplitCreate(const AText: string; out AHead, AArgs: string): Boolean; static;
    /// <summary><!-- drag-lint:auto sum -->ACreateText creates a container that does not
    /// own its items; AElem = its element type as written ('' for a non-generic
    /// container).</summary>
    /// <param name="ACreateText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AElem"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.CollectCandidates (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: Copy, DRagLint.V156.MEMA.Support.TMemaRun.SplitCreate, Pos, System.StrUtils.EndsStr, System.StrUtils.MatchStr, System.SysUtils.LastDelimiter, System.SysUtils.LowerCase/1</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 35 lines (full implementation)</para>
    /// <para>Mutates: AElem (out)</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.SplitCreate"/>
    /// <seealso cref="System.StrUtils.EndsStr"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="System.SysUtils.LastDelimiter"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ContainerElement(const ACreateText: string; out AElem: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->AText = TFoo.Create / TFoo.Create(..) of a
    /// type KNOWN to be a class, with no owner argument.</summary>
    /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; not (MatchStr(First,
    /// OWNER_ARGS) or EndsStr(OWNER_SUFFIX, First)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.FreshItem (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.FreshLocal.Scan (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: Copy, DRagLint.V156.MEMA.Support.TMemaRun.KindOf, DRagLint.V156.MEMA.Support.TMemaRun.SplitCreate, Pos, System.StrUtils.EndsStr, System.StrUtils.MatchStr, System.SysUtils.LowerCase/1</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.KindOf"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.SplitCreate"/>
    /// <seealso cref="System.StrUtils.EndsStr"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FreshClassCreate(const AText: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->A local of the routine that is assigned at
    /// least once and only ever a fresh class instance.</summary>
    /// <param name="ALowerName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: Seen and not Other.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.FreshItem (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: AssignTarget, DRagLint.V156.MEMA.Support.TMemaRun.FreshLocal.Scan, FreshClassCreate, IsIdent, LowerCase, NodeStr, Squeezed</para>
    /// <para>Reads: FRoutine</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.FreshLocal.Scan"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AssignTarget"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.CallArgs"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FreshLocal(const ALowerName: string): Boolean;
    /// <param name="AArg"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (Name &lt;&gt; FName) and
    /// FLocals.ContainsKey(Name) and FreshLocal(Name); FreshClassCreate(Squeezed(AArg)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyMember (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.AddAlias, DRagLint.V156.MEMA.Support.TMemaRun.FreshClassCreate, DRagLint.V156.MEMA.Support.TMemaRun.FreshLocal, DRagLint.V156.MEMA.Support.TMemaRun.IsIdent, DRagLint.V156.MEMA.Support.TMemaRun.NodeStr, DRagLint.V156.MEMA.Support.TMemaRun.Squeezed, System.Generics.Collections.TDictionary.ContainsKey, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FName, FLocals</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.FreshClassCreate"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.FreshLocal"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.IsIdent"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.NodeStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FreshItem(const AArg: TTSNode): Boolean;
    /// <summary><!-- drag-lint:auto sum -->False when the element type cannot leak: an
    /// interface (counted), a record, or -- undeclared anywhere the run sees -- a name
    /// that follows the interface convention (I + capital).</summary>
    /// <param name="AElem"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True; False; not
    /// ((Length(Name) &gt; 1) and (Name[1] = 'I') and CharInSet(Name[2], ['A'..'Z'])).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.CollectCandidates (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: Copy, DRagLint.V156.MEMA.Support.TMemaRun.KindOf, System.SysUtils.CharInSet/2, System.SysUtils.LastDelimiter</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.KindOf"/>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="System.SysUtils.LastDelimiter"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ElementMayLeak(const AElem: string): Boolean;
    /// <param name="ALowerName"><!-- drag-lint:auto type -->const string</param>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyLoop (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.FreshItem (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey</para>
    /// <para>Reads: FName, FAliases   Writes: FChanged</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AssignTarget"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.CallArgs"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddAlias(const ALowerName: string);
    /// <summary><!-- drag-lint:auto sum -->Every type declaration of the file, any scope;
    /// a name declared twice with two kinds is unknown.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.CollectTypeDecls (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.Run (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: Copy, DRagLint.V156.MEMA.Support.TMemaRun.CollectTypeDecls, DRagLint.V156.MEMA.Support.TMemaRun.DeclKind, DRagLint.V156.MEMA.Support.TMemaRun.LowerText, Pos, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Reads: FTypeDecls</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.DeclKind"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.LowerText"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CollectTypeDecls(const N: TTSNode);
    /// <summary><!-- drag-lint:auto sum -->per routine</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ATop"><!-- drag-lint:auto type -->Boolean</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.CheckRoutine (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.CollectLocals (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.CollectLocals, DRagLint.V156.MEMA.Support.TMemaRun.IsIdent, DRagLint.V156.MEMA.Support.TMemaRun.IsRoutineNode, DRagLint.V156.MEMA.Support.TMemaRun.NodeStr, System.Generics.Collections.TDictionary.AddOrSetValue, System.StrUtils.MatchStr, System.SysUtils.LowerCase/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Reads: FLocals</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.IsIdent"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.IsRoutineNode"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.NodeStr"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CollectLocals(const N: TTSNode; ATop: Boolean);
    /// <summary><!-- drag-lint:auto sum -->Locals of the routine that are assigned a
    /// non-owning container, in source order.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ATop"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="ANames"><!-- drag-lint:auto type -->const TList&lt;string&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.CheckRoutine (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.CollectCandidates (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.AssignTarget, DRagLint.V156.MEMA.Support.TMemaRun.CollectCandidates, DRagLint.V156.MEMA.Support.TMemaRun.ContainerElement, DRagLint.V156.MEMA.Support.TMemaRun.ElementMayLeak, DRagLint.V156.MEMA.Support.TMemaRun.IsIdent, DRagLint.V156.MEMA.Support.TMemaRun.IsRoutineNode, DRagLint.V156.MEMA.Support.TMemaRun.NodeStr, DRagLint.V156.MEMA.Support.TMemaRun.Squeezed, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TList.Add (+7 more)</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 22 lines (full implementation)</para>
    /// <para>Reads: FLocals</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AssignTarget"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ContainerElement"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ElementMayLeak"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.IsIdent"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.IsRoutineNode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CollectCandidates(const N: TTSNode; ATop: Boolean; const ANames: TList<string>);
    /// <summary><!-- drag-lint:auto sum -->AExpr is an item of the container (X[I],
    /// X.First, a local that holds one, a cast of one): decide from where it stands
    /// whether the routine frees it or hands it on.</summary>
    /// <param name="AExpr"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyAlias (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyContainer (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyMember (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.AddAlias, DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall, DRagLint.V156.MEMA.Support.TMemaRun.AssignTarget, DRagLint.V156.MEMA.Support.TMemaRun.IsIdent, DRagLint.V156.MEMA.Support.TMemaRun.KindOf, DRagLint.V156.MEMA.Support.TMemaRun.LowerText, DRagLint.V156.MEMA.Support.TMemaRun.NodeStr, DRagLint.V156.MEMA.Support.TMemaRun.SameNode, System.Generics.Collections.TDictionary.ContainsKey, System.StrUtils.MatchStr (+7 more)</para>
    /// <para>Complexity: 25 (cyclomatic, outer body), 56 lines (full implementation)</para>
    /// <para>Reads: FName, FLocals   Writes: FEscaped</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AssignTarget"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.IsIdent"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.KindOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ClassifyItem(const AExpr: TTSNode);
    /// <summary><!-- drag-lint:auto sum -->N = one use of the container's name.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.WalkUses (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem, DRagLint.V156.MEMA.Support.TMemaRun.ClassifyLoop, DRagLint.V156.MEMA.Support.TMemaRun.ClassifyMember, DRagLint.V156.MEMA.Support.TMemaRun.ClassifyValue, DRagLint.V156.MEMA.Support.TMemaRun.SameNode, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 21 lines (full implementation)</para>
    /// <para>Writes: FAssigns</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ClassifyLoop"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ClassifyMember"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ClassifyValue"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.SameNode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ClassifyContainer(const N: TTSNode);
    /// <summary>ALoop walks ASource, the container itself or a view of its items (`for V in D.Values do`): its loop
    /// variable holds an item from then on.</summary>
    /// <param name="ALoop">The `foreach` node.</param>
    /// <param name="ASource">The walked expression.</param>
    /// <remarks>A loop without a plain loop variable counts as handing the items on (2.6 FPFIX26-2).</remarks>
    procedure ClassifyLoop(const ALoop, ASource: TTSNode);
    /// <summary><!-- drag-lint:auto sum -->N = the container's name used as a value:
    /// assigned, passed, returned, captured by "with".</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyContainer (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall, DRagLint.V156.MEMA.Support.TMemaRun.LowerText, System.StrUtils.MatchStr, System.StrUtils.StartsStr, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
    /// <para>Writes: FEscaped</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.LowerText"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="System.StrUtils.StartsStr"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ClassifyValue(const N: TTSNode);
    /// <summary><!-- drag-lint:auto sum -->ADot = X.Member with the container X as the
    /// receiver.</summary>
    /// <param name="ADot"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyContainer (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.CallArgs, DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem, DRagLint.V156.MEMA.Support.TMemaRun.ClassifyLoop, DRagLint.V156.MEMA.Support.TMemaRun.FreshItem, DRagLint.V156.MEMA.Support.TMemaRun.LowerText, DRagLint.V156.MEMA.Support.TMemaRun.SameNode, DRagLint.V156.MEMA.Support.TMemaRun.Squeezed, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
    /// <para>Complexity: 23 (cyclomatic, outer body), 43 lines (full implementation)</para>
    /// <para>Reads: FHasAdd   Writes: FHasAdd, FFirstAdd, FItemText, FEscaped</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.CallArgs"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ClassifyLoop"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.FreshItem"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.LowerText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ClassifyMember(const ADot: TTSNode);
    /// <summary><!-- drag-lint:auto sum -->AArgs is the argument list of a call; ACall =
    /// that call.</summary>
    /// <param name="AArgs"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ACall"><!-- drag-lint:auto type -->out TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (not ACall.IsNull) and
    /// (ACall.NodeType = NODE_CALL) and SameNode(ACall.ChildByField(FIELD_ARGS), AArgs).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.ClassifyValue (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.SameNode, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
    /// <para>Mutates: ACall (out)</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.SameNode"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.Parent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ArgsOfCall(const AArgs: TTSNode; out ACall: TTSNode): Boolean;
    /// <summary><!-- drag-lint:auto sum -->N = one use of a local that holds an item.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.WalkUses (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem, DRagLint.V156.MEMA.Support.TMemaRun.LowerText, DRagLint.V156.MEMA.Support.TMemaRun.SameNode, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ClassifyItem"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.LowerText"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.SameNode"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ClassifyAlias(const N: TTSNode);
    /// <summary><!-- drag-lint:auto sum -->Every use of the container and of the item
    /// locals in the routine, nested routines included.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.JudgeCandidate (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.WalkUses (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.ClassifyAlias, DRagLint.V156.MEMA.Support.TMemaRun.ClassifyContainer, DRagLint.V156.MEMA.Support.TMemaRun.IsIdent, DRagLint.V156.MEMA.Support.TMemaRun.NodeStr, DRagLint.V156.MEMA.Support.TMemaRun.SameNode, DRagLint.V156.MEMA.Support.TMemaRun.WalkUses, System.Generics.Collections.TDictionary.ContainsKey, System.SysUtils.LowerCase/1, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 21 lines (full implementation)</para>
    /// <para>Reads: FEscaped, FName, FAliases</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ClassifyAlias"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ClassifyContainer"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.IsIdent"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.NodeStr"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.SameNode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure WalkUses(const N: TTSNode);
    /// <param name="ALowerName"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.CheckRoutine (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.Emit, DRagLint.V156.MEMA.Support.TMemaRun.NodeStr, DRagLint.V156.MEMA.Support.TMemaRun.WalkUses, System.Generics.Collections.TDictionary.Clear, System.SysUtils.Format/2, TreeSitter.TTSNodeHelper.ChildByField/1</para>
    /// <para>Reads: FAliases, FRoutine, FEscaped, FChanged, FHasAdd, FAssigns, FFirstAdd, FItemText   Writes: FName, FChanged, FEscaped, FHasAdd, FAssigns</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.Emit"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.NodeStr"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.WalkUses"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure JudgeCandidate(const ALowerName: string);
    /// <param name="ADef"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.Visit (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.CollectCandidates, DRagLint.V156.MEMA.Support.TMemaRun.CollectLocals, DRagLint.V156.MEMA.Support.TMemaRun.JudgeCandidate, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <para>Reads: FLocals   Writes: FRoutine</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.CollectCandidates"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.CollectLocals"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.JudgeCandidate"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckRoutine(const ADef: TTSNode);
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.Run (DRagLint.V156.MEMA.Support.pas), DRagLint.V156.MEMA.Support.TMemaRun.Visit (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.CheckRoutine, DRagLint.V156.MEMA.Support.TMemaRun.Visit, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.CheckRoutine"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Visit(const N: TTSNode);
    /// <param name="ASite"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AMsg"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.Support.TMemaRun.JudgeCandidate (DRagLint.V156.MEMA.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol, Integer, System.Generics.Collections.TList.Add, TreeSitter.TTSNodeHelper.EndPoint, TreeSitter.TTSNodeHelper.StartPoint</para>
    /// <para>Reads: FFile, FFindings</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.EndPoint"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.StartPoint"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Emit(const ASite: TTSNode; const AMsg: string);
  public
    /// <summary>Binds the run to one file.</summary>
    /// <param name="AFile">Path of the .pas, as findings report it.</param>
    /// <param name="ASrc">The file's bytes, the ones the tree was parsed from.</param>
    /// <param name="AStore">Project index or nil.</param>
    /// <param name="ALib">Library index or nil.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.MEMA.TV156MEMARules.CheckFile (DRagLint.V156.MEMA.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FFile, FSrc, FStore, FLib, FFindings, FTypeDecls, FKindCache, FLocals (+1 more)</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AssignTarget"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AFile: string; const ASrc: TBytes; const AStore, ALib: ISymbolStore);
    /// <summary>Frees the run's lists.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FAliases, FLocals, FKindCache, FTypeDecls, FFindings</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AssignTarget"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.CallArgs"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.CheckRoutine"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Checks every routine of the tree.</summary>
    /// <param name="ARoot">Root node of the file's parse tree.</param>
    /// <returns>One finding per leaking container, at its first fresh addition; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, DRagLint.V156.MEMA.TV156MEMARules.CheckFile (DRagLint.V156.MEMA.pas)</para>
    /// <para>Calls: DRagLint.V156.MEMA.Support.TMemaRun.CollectTypeDecls, DRagLint.V156.MEMA.Support.TMemaRun.Visit, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: FFindings.ToArray</para>
    /// <para>Reads: FFindings</para>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.CollectTypeDecls"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.Visit"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.AddAlias"/>
    /// <seealso cref="DRagLint.V156.MEMA.Support.TMemaRun.ArgsOfCall"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Run(const ARoot: TTSNode): TArray<TLintFinding>;
  end;

implementation

uses
  DRagLint.Lint.InReach,
  System.StrUtils
  , DRagLint.Diagnostics.ParseCache
  ;

const
  RULE_ID     = 'container-items-leak';
  SEV_WARNING = 'warning';
  NODE_TYPE   = 'type';
  NODE_INTF   = 'declIntf';
  NODE_CLASS  = 'declClass';
  CAST_ANY: array[0..1] of string = ('tobject', 'pointer');
  MAX_PASSES  = 6;
  CREATE_WORD = '.create';
  NODE_ASSIGN = 'assignment';
  NODE_CALL   = 'exprCall';
  NODE_DOT    = 'exprDot';
  NODE_SUB    = 'exprSubscript';
  NODE_EACH   = 'foreach';
  PAIR_VALUE  = 'value';
  NODE_WITH   = 'with';
  EXPR_PREFIX = 'expr';
  { a parent that takes the container itself: an assignment, a with, a call or a member of a wrapped value }
  VALUE_TAKERS: array[0..4] of string = ('assignment', 'with', 'exprCall', 'exprSubscript', 'exprDot');
  FIELD_LHS   = 'lhs';
  FIELD_RHS   = 'rhs';
  FIELD_ENTITY= 'entity';
  FIELD_ARGS  = 'args';
  FIELD_NAME  = 'name';
  FIELD_TYPE  = 'type';
  FIELD_ITERATOR = 'iterator';
  ROUTINE_NODES: array[0..1] of string = ('defProc', 'lambda');
  DECL_NODES   : array[0..2] of string = ('declVar', 'varDef', 'varAssignDef');
  { containers that never own their items }
  PLAIN_CONTAINERS: array[0..4] of string = ('tlist', 'tstack', 'tqueue', 'tthreadlist', 'tdictionary');
  { containers that own their items unless created with Create(False) }
  OWNING_CONTAINERS: array[0..2] of string = ('tobjectlist', 'tobjectstack', 'tobjectqueue');
  ADD_MEMBERS: array[0..5] of string = ('add', 'insert', 'push', 'enqueue', 'addorsetvalue', 'tryadd');
  FREE_MEMBERS: array[0..2] of string = ('free', 'disposeof', 'destroy');
  { members of the container that neither read an item nor change who owns one }
  QUIET_MEMBERS: array[0..17] of string = ('count', 'clear', 'sort', 'capacity', 'delete', 'remove', 'trimexcess',
    'pack', 'reverse', 'indexof', 'lastindexof', 'contains', 'containskey', 'containsvalue', 'isempty',
    'binarysearch', 'exchange', 'move');
  { calls that take the container or an item without taking it over }
  QUIET_CALLS: array[0..0] of string = ('assigned');
  CONTAINER_FREE_CALL = 'freeandnil';
  OWNS_MEMBER = 'ownsobjects';
  KEYS_MEMBER = 'keys';
  TO_ARRAY    = 'toarray';
  { first constructor argument that names an owner: the owner frees the instance }
  OWNER_ARGS: array[0..4] of string = ('self', 'owner', 'aowner', 'application', 'parent');
  OWNER_SUFFIX = 'owner';
  NOT_OWNING_ARG = 'false';
  DICTIONARY = 'tdictionary';

{ plumbing }

constructor TMemaRun.Create(const AFile: string; const ASrc: TBytes; const AStore, ALib: ISymbolStore);
begin
  inherited Create;
  FFile     := AFile;
  FSrc      := ASrc;
  FStore    := AStore;
  FLib      := ALib;
  FFindings := TList<TLintFinding>.Create;
  FTypeDecls:= TDictionary<string, TMemaTypeKind>.Create;
  FKindCache:= TDictionary<string, TMemaTypeKind>.Create;
  FLocals   := TDictionary<string, Boolean>.Create;
  FAliases  := TDictionary<string, Boolean>.Create;
end;

destructor TMemaRun.Destroy;
begin
  FAliases.Free;
  FLocals.Free;
  FKindCache.Free;
  FTypeDecls.Free;
  FFindings.Free;
  inherited Destroy;
end;

function TMemaRun.NodeStr(const N: TTSNode): string;
var
  S, L: Integer;
begin
  Result:= '';
  if N.IsNull then Exit;
  S:= Integer(N.StartByte);
  L:= Integer(N.EndByte) - S;
  if (L > 0) and (S >= 0) and (S + L <= Length(FSrc)) then
    Result:= TEncoding.UTF8.GetString(FSrc, S, L);
end;

{ The node's text without white space, case kept. }
function TMemaRun.Squeezed(const N: TTSNode): string;
var
  B: TStringBuilder;
  C: Char;
begin
  B:= TStringBuilder.Create;
  try
    for C in NodeStr(N) do
      if not CharInSet(C, [' ', #9, #10, #13]) then
        B.Append(C);
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

function TMemaRun.LowerText(const N: TTSNode): string;
begin
  Result:= LowerCase(Squeezed(N));
end;

class function TMemaRun.IsIdent(const N: TTSNode): Boolean;
begin
  Result:= (not N.IsNull) and (N.NodeType = 'identifier');
end;

{ The first identifier at or under N, in source order; null when there is none. }
function TMemaRun.FirstIdent(const N: TTSNode): TTSNode;
var
  I: Integer;
begin
  Result:= N;
  if N.IsNull or IsIdent(N) then Exit;
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    Result:= FirstIdent(N.NamedChild(I));
    if not Result.IsNull then Exit;
  end;
  Result:= Default(TTSNode);
end;

class function TMemaRun.SameNode(const A, B: TTSNode): Boolean;
begin
  Result:= (not A.IsNull) and (not B.IsNull) and (A.StartByte = B.StartByte) and (A.EndByte = B.EndByte) and
    (A.NodeType = B.NodeType);
end;

class function TMemaRun.IsRoutineNode(const N: TTSNode): Boolean;
begin
  Result:= MatchStr(N.NodeType, ROUTINE_NODES);
end;

class function TMemaRun.CallArgs(const ACall: TTSNode): TArray<TTSNode>;
var
  A: TTSNode;
  I: Integer;
begin
  Result:= nil;
  A:= ACall.ChildByField(FIELD_ARGS);
  if A.IsNull then Exit;
  for I:= 0 to A.NamedChildCount - 1 do
    if not A.NamedChild(I).IsExtra then
      Result:= Result + [A.NamedChild(I)];
end;

{ The identifier an assignment writes: X := .. and var X := .. ; null for any other target. }
function TMemaRun.AssignTarget(const AAssign: TTSNode): TTSNode;
var
  I: Integer;
  L: TTSNode;
begin
  L:= AAssign.ChildByField(FIELD_LHS);
  Result:= L;
  if L.IsNull or IsIdent(L) then Exit;
  Result:= Default(TTSNode);
  if not MatchStr(L.NodeType, DECL_NODES) then Exit;
  for I:= 0 to L.NamedChildCount - 1 do
    if IsIdent(L.NamedChild(I)) then
      Exit(L.NamedChild(I));
end;

procedure TMemaRun.Emit(const ASite: TTSNode; const AMsg: string);
var
  P, Q: TTSPoint;
  F   : TLintFinding;
begin
  P:= ASite.StartPoint;
  Q:= ASite.EndPoint;
  F:= Default(TLintFinding);
  F.RuleId   := RULE_ID;
  F.Severity := SEV_WARNING;
  F.Message  := AMsg;
  F.FilePath := FFile;
  F.StartLine:= Integer(P.Row) + 1;
  F.StartCol := TAstParseCache.CharCol(F.FilePath, P);
  F.EndLine  := Integer(Q.Row) + 1;
  F.EndCol   := TAstParseCache.CharCol(F.FilePath, Q);
  FFindings.Add(F);
end;

{ type knowledge }

class function TMemaRun.DeclKind(const ADecl: TTSNode): TMemaTypeKind;
var
  T, Inner: TTSNode;
  I       : Integer;
begin
  Result:= mtkOther;
  T:= ADecl.ChildByField(FIELD_TYPE);
  if T.IsNull then Exit(mtkUnknown);
  Inner:= T;
  if (T.NodeType = NODE_TYPE) and (T.NamedChildCount = 1) then
    Inner:= T.NamedChild(0);
  if Inner.NodeType = NODE_INTF then
    Result:= mtkInterface
  else if Inner.NodeType = NODE_CLASS then
    for I:= 0 to Inner.ChildCount - 1 do
      if Inner.Child(I).NodeType = 'kRecord' then
        Result:= mtkRecord
      else if (Inner.Child(I).NodeType = 'kClass') and (Result = mtkOther) then
        Result:= mtkClass;
end;

{ Every type declaration of the file, any scope; a name declared twice with two kinds is unknown. }
procedure TMemaRun.CollectTypeDecls(const N: TTSNode);
var
  I   : Integer;
  Nm  : TTSNode;
  K, O: TMemaTypeKind;
  Key : string;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'declType' then
  begin
    Nm:= N.ChildByField(FIELD_NAME);
    if not Nm.IsNull then
    begin
      Key:= LowerText(Nm);
      I:= Pos('<', Key);
      if I > 0 then
        Key:= Copy(Key, 1, I - 1);
      K:= DeclKind(N);
      if FTypeDecls.TryGetValue(Key, O) and (O <> K) then
        K:= mtkUnknown;
      FTypeDecls.AddOrSetValue(Key, K);
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do
    CollectTypeDecls(N.NamedChild(I));
end;

{ The kind every type of that name that the file AFileId can see (0: every type) agrees on; mtkUnknown when there is none or they disagree. }
class function TMemaRun.StoreKind(const AStore: ISymbolStore; AFileId: Int64; const AName: string): TMemaTypeKind;
var
  S   : TSymbol;
  One : TMemaTypeKind;
  Seen: Boolean;
begin
  Result:= mtkUnknown;
  if AStore = nil then Exit;
  Seen:= False;
  for S in NamedInReach(AStore, AFileId, AName) do
  begin
    case S.Kind of
      skClass    : One:= mtkClass;
      skInterface: One:= mtkInterface;
      skRecord   : One:= mtkRecord;
      skEnum, skTypeAlias: One:= mtkOther;
    else
      Continue;
    end;
    if Seen and (One <> Result) then Exit(mtkUnknown);
    Seen:= True;
    Result:= One;
  end;
end;

{ ATypeName: a type as written, white space removed; a unit prefix and generic arguments are dropped. }
function TMemaRun.KindOf(const ATypeName: string): TMemaTypeKind;
var
  Name, Key: string;
  P        : Integer;
begin
  Name:= ATypeName;
  P:= Pos('<', Name);
  if P > 0 then
    Name:= Copy(Name, 1, P - 1);
  P:= LastDelimiter('.', Name);
  if P > 0 then
    Name:= Copy(Name, P + 1, MaxInt);
  Key:= LowerCase(Name);
  if Key = '' then Exit(mtkUnknown);
  if FTypeDecls.TryGetValue(Key, Result) then Exit;
  if FKindCache.TryGetValue(Key, Result) then Exit;
  Result:= StoreKind(FStore, if FStore = nil then 0 else FStore.FindFileIdByPath(FFile), Name);
  if Result = mtkUnknown then
    Result:= StoreKind(FLib, 0, Name);
  FKindCache.AddOrSetValue(Key, Result);
end;

{ text shapes }

{ AText = <head>.Create or <head>.Create(<args>), the .Create outside every bracket. }
class function TMemaRun.SplitCreate(const AText: string; out AHead, AArgs: string): Boolean;
var
  I, Depth: Integer;
  Low, Tail: string;
begin
  AHead:= '';
  AArgs:= '';
  Result:= False;
  Low:= LowerCase(AText);
  Depth:= 0;
  for I:= 1 to Length(Low) do
  begin
    if CharInSet(Low[I], ['(', '<', '[']) then
      Inc(Depth)
    else if CharInSet(Low[I], [')', '>', ']']) then
      Dec(Depth)
    else if (Depth = 0) and (Low[I] = '.') and (Copy(Low, I, Length(CREATE_WORD)) = CREATE_WORD) then
    begin
      Tail:= Copy(AText, I + Length(CREATE_WORD), MaxInt);
      if (Tail <> '') and not (StartsStr('(', Tail) and EndsStr(')', Tail)) then Exit;
      AHead:= Copy(AText, 1, I - 1);
      if Tail <> '' then
        AArgs:= Copy(Tail, 2, Length(Tail) - 2);
      Exit(AHead <> '');
    end;
  end;
end;

{ ACreateText creates a container that does not own its items; AElem = its element type as written
  ('' for a non-generic container). }
function TMemaRun.ContainerElement(const ACreateText: string; out AElem: string): Boolean;
var
  Head, Args, Base, TypeArgs: string;
  P, I, Depth               : Integer;
begin
  AElem:= '';
  Result:= False;
  if not SplitCreate(ACreateText, Head, Args) then Exit;
  TypeArgs:= '';
  P:= Pos('<', Head);
  if P > 0 then
  begin
    if not EndsStr('>', Head) then Exit;
    TypeArgs:= Copy(Head, P + 1, Length(Head) - P - 1);
    Head:= Copy(Head, 1, P - 1);
  end;
  Base:= LowerCase(Copy(Head, LastDelimiter('.', Head) + 1, MaxInt));
  if MatchStr(Base, OWNING_CONTAINERS) then
  begin
    if LowerCase(Args) <> NOT_OWNING_ARG then Exit;
  end
  else if not MatchStr(Base, PLAIN_CONTAINERS) then
    Exit;
  if (Base = DICTIONARY) and (TypeArgs = '') then Exit;
  { the element is the last type argument: the value type of a dictionary }
  AElem:= TypeArgs;
  Depth:= 0;
  for I:= 1 to Length(TypeArgs) do
    if TypeArgs[I] = '<' then
      Inc(Depth)
    else if TypeArgs[I] = '>' then
      Dec(Depth)
    else if (Depth = 0) and (TypeArgs[I] = ',') then
      AElem:= Copy(TypeArgs, I + 1, MaxInt);
  Result:= True;
end;

{ AText = TFoo.Create / TFoo.Create(..) of a type KNOWN to be a class, with no owner argument. }
function TMemaRun.FreshClassCreate(const AText: string): Boolean;
var
  Head, Args, First: string;
  P                : Integer;
begin
  Result:= False;
  if not SplitCreate(AText, Head, Args) then Exit;
  if KindOf(Head) <> mtkClass then Exit;
  First:= LowerCase(Args);
  P:= Pos(',', First);
  if P > 0 then
    First:= Copy(First, 1, P - 1);
  Result:= not (MatchStr(First, OWNER_ARGS) or EndsStr(OWNER_SUFFIX, First));
end;

{ A local of the routine that is assigned at least once and only ever a fresh class instance. }
function TMemaRun.FreshLocal(const ALowerName: string): Boolean;
var
  Seen, Other: Boolean;

  procedure Scan(const N: TTSNode);
  var
    I: Integer;
    T: TTSNode;
  begin
    if N.IsNull or Other then Exit;
    if N.NodeType = NODE_ASSIGN then
    begin
      T:= AssignTarget(N);
      if IsIdent(T) and (LowerCase(NodeStr(T)) = ALowerName) then
      begin
        if FreshClassCreate(Squeezed(N.ChildByField(FIELD_RHS))) then
          Seen:= True
        else
          Other:= True;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do
      Scan(N.NamedChild(I));
  end;

begin
  Seen:= False;
  Other:= False;
  Scan(FRoutine);
  Result:= Seen and not Other;
end;

function TMemaRun.FreshItem(const AArg: TTSNode): Boolean;
var
  Name: string;
begin
  if IsIdent(AArg) then
  begin
    Name:= LowerCase(NodeStr(AArg));
    Result:= (Name <> FName) and FLocals.ContainsKey(Name) and FreshLocal(Name);
    if Result then
      AddAlias(Name);
  end
  else
    Result:= FreshClassCreate(Squeezed(AArg));
end;

{ False when the element type cannot leak: an interface (counted), a record, or -- undeclared anywhere the
  run sees -- a name that follows the interface convention (I + capital). }
function TMemaRun.ElementMayLeak(const AElem: string): Boolean;
var
  Name: string;
begin
  Result:= True;
  if AElem = '' then Exit;
  case KindOf(AElem) of
    mtkInterface, mtkRecord, mtkOther: Result:= False;
    mtkUnknown:
      begin
        Name:= Copy(AElem, LastDelimiter('.', AElem) + 1, MaxInt);
        Result:= not ((Length(Name) > 1) and (Name[1] = 'I') and CharInSet(Name[2], ['A'..'Z']));
      end;
  end;
end;

procedure TMemaRun.AddAlias(const ALowerName: string);
begin
  if (ALowerName = FName) or FAliases.ContainsKey(ALowerName) then Exit;
  FAliases.Add(ALowerName, True);
  FChanged:= True;
end;

{ per routine }

procedure TMemaRun.CollectLocals(const N: TTSNode; ATop: Boolean);
var
  I: Integer;
  C: TTSNode;
begin
  if N.IsNull then Exit;
  if (not ATop) and IsRoutineNode(N) then Exit;
  if MatchStr(N.NodeType, DECL_NODES) then
    for I:= 0 to N.NamedChildCount - 1 do
    begin
      C:= N.NamedChild(I);
      if IsIdent(C) then
        FLocals.AddOrSetValue(LowerCase(NodeStr(C)), True);
    end;
  if N.NodeType = DECL_NODES[0] then Exit;
  for I:= 0 to N.NamedChildCount - 1 do
    CollectLocals(N.NamedChild(I), False);
end;

{ Locals of the routine that are assigned a non-owning container, in source order. }
procedure TMemaRun.CollectCandidates(const N: TTSNode; ATop: Boolean; const ANames: TList<string>);
var
  I   : Integer;
  T   : TTSNode;
  Name: string;
  Elem: string;
begin
  if N.IsNull then Exit;
  if (not ATop) and IsRoutineNode(N) then Exit;
  if N.NodeType = NODE_ASSIGN then
  begin
    T:= AssignTarget(N);
    if IsIdent(T) then
    begin
      Name:= LowerCase(NodeStr(T));
      if FLocals.ContainsKey(Name) and (not ANames.Contains(Name)) and
         ContainerElement(Squeezed(N.ChildByField(FIELD_RHS)), Elem) and ElementMayLeak(Elem) then
        ANames.Add(Name);
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do
    CollectCandidates(N.NamedChild(I), False, ANames);
end;

{ AArgs is the argument list of a call; ACall = that call. }
function TMemaRun.ArgsOfCall(const AArgs: TTSNode; out ACall: TTSNode): Boolean;
begin
  ACall:= AArgs.Parent;
  Result:= (not ACall.IsNull) and (ACall.NodeType = NODE_CALL) and SameNode(ACall.ChildByField(FIELD_ARGS), AArgs);
end;

{ AExpr is an item of the container (X[I], X.First, a local that holds one, a cast of one): decide from
  where it stands whether the routine frees it or hands it on. }
procedure TMemaRun.ClassifyItem(const AExpr: TTSNode);
var
  E, P, Call, T: TTSNode;
  Name         : string;
  Done         : Boolean;
begin
  E:= AExpr;
  Done:= False;
  while not Done do
  begin
    Done:= True;
    P:= E.Parent;
    if P.IsNull then Exit;
    if P.NodeType = NODE_DOT then
    begin
      { a member of the item: only a destructor call changes who owns it }
      if SameNode(P.ChildByField(FIELD_LHS), E) and MatchStr(LowerText(P.ChildByField(FIELD_RHS)), FREE_MEMBERS) then
        FEscaped:= True;
    end
    else if ArgsOfCall(P, Call) then
    begin
      T:= Call.ChildByField(FIELD_ENTITY);
      Name:= LowerText(T);
      if (T.NodeType = NODE_DOT) and (LowerText(T.ChildByField(FIELD_LHS)) = FName) and
         MatchStr(LowerText(T.ChildByField(FIELD_RHS)), ADD_MEMBERS) then
        { the addition itself }
      else if IsIdent(T) and (P.NamedChildCount = 1) and ((KindOf(NodeStr(T)) <> mtkUnknown) or MatchStr(Name, CAST_ANY)) then
      begin
        { a cast: judge the cast expression instead }
        E:= Call;
        Done:= False;
      end
      else if not MatchStr(Name, QUIET_CALLS) then
        FEscaped:= True;
    end
    else if P.NodeType = NODE_ASSIGN then
    begin
      if SameNode(P.ChildByField(FIELD_RHS), E) then
      begin
        T:= AssignTarget(P);
        Name:= if IsIdent(T) then LowerCase(NodeStr(T)) else '';
        if (Name <> '') and (Name <> FName) and FLocals.ContainsKey(Name) then
          AddAlias(Name)
        else
          FEscaped:= True;
      end;
    end
    else if P.NodeType = NODE_WITH then
      FEscaped:= True
    else if StartsStr(EXPR_PREFIX, P.NodeType) and (P.NodeType <> NODE_CALL) and (P.NodeType <> NODE_SUB) then
    begin
      { parentheses, "as", an operator: the value is still the item }
      E:= P;
      Done:= False;
    end;
  end;
end;

{ ADot = X.Member with the container X as the receiver. }
procedure TMemaRun.ClassifyMember(const ADot: TTSNode);
var
  Member: string;
  Up, E : TTSNode;
  Args  : TArray<TTSNode>;
begin
  Member:= LowerText(ADot.ChildByField(FIELD_RHS));
  Up:= ADot.Parent;
  if MatchStr(Member, ADD_MEMBERS) then
  begin
    if (not Up.IsNull) and (Up.NodeType = NODE_CALL) and SameNode(Up.ChildByField(FIELD_ENTITY), ADot) then
    begin
      Args:= CallArgs(Up);
      if (Length(Args) > 0) and FreshItem(Args[High(Args)]) and not FHasAdd then
      begin
        FHasAdd:= True;
        FFirstAdd:= Up;
        FItemText:= Squeezed(Args[High(Args)]);
      end;
    end;
  end
  else if Member = OWNS_MEMBER then
    FEscaped:= True
  else if not (MatchStr(Member, QUIET_MEMBERS) or MatchStr(Member, FREE_MEMBERS)) then
  begin
    { Items, First, Last, Pop, Values, ToArray, .. : an item, or all of them }
    E:= ADot;
    if (not Up.IsNull) and (Up.NodeType = NODE_CALL) and SameNode(Up.ChildByField(FIELD_ENTITY), E) then
      E:= Up;
    Up:= E.Parent;
    if (not Up.IsNull) and (Up.NodeType = NODE_SUB) and SameNode(Up.ChildByField(FIELD_ENTITY), E) then
      E:= Up;
    { D.Values.ToArray: still all the items }
    if (not Up.IsNull) and (Up.NodeType = NODE_DOT) and (LowerText(Up.ChildByField(FIELD_RHS)) = TO_ARRAY) then
    begin
      E:= Up;
      Up:= E.Parent;
    end;
    if (Member <> KEYS_MEMBER) and (not Up.IsNull) and (Up.NodeType = NODE_EACH) then
      ClassifyLoop(Up, E) { for V in D.Values do }
    else
      ClassifyItem(E);
  end;
end;

{ N = one use of the container's name. }
procedure TMemaRun.ClassifyContainer(const N: TTSNode);
var
  P: TTSNode;
begin
  P:= N.Parent;
  if P.IsNull then Exit;
  if MatchStr(P.NodeType, DECL_NODES) then
  begin
    if (not P.Parent.IsNull) and (P.Parent.NodeType = NODE_ASSIGN) then
      Inc(FAssigns);
  end
  else if (P.NodeType = NODE_ASSIGN) and SameNode(P.ChildByField(FIELD_LHS), N) then
    Inc(FAssigns)
  else if (P.NodeType = NODE_DOT) and SameNode(P.ChildByField(FIELD_LHS), N) then
    ClassifyMember(P)
  else if (P.NodeType = NODE_SUB) and SameNode(P.ChildByField(FIELD_ENTITY), N) then
    ClassifyItem(P)
  else if P.NodeType = NODE_EACH then
    ClassifyLoop(P, N)
  else
    ClassifyValue(N);
end;

{ ALoop walks ASource, the container or a view of its items (for V in X do): V holds an item. }
procedure TMemaRun.ClassifyLoop(const ALoop, ASource: TTSNode);
var
  V: TTSNode;
begin
  V:= FirstIdent(ALoop.ChildByField(FIELD_ITERATOR));
  if IsIdent(V) and not SameNode(V, ASource) then
    AddAlias(LowerCase(NodeStr(V)))
  else
    FEscaped:= True;
end;

{ N = the container's name used as a value: assigned, passed, returned, captured by "with". }
procedure TMemaRun.ClassifyValue(const N: TTSNode);
var
  P, E, Call: TTSNode;
  Name      : string;
  Done      : Boolean;
begin
  E:= N;
  Done:= False;
  while not Done do
  begin
    Done:= True;
    P:= E.Parent;
    if P.IsNull then
      { top of the tree }
    else if ArgsOfCall(P, Call) then
    begin
      Name:= LowerText(Call.ChildByField(FIELD_ENTITY));
      if (Name <> CONTAINER_FREE_CALL) and not MatchStr(Name, QUIET_CALLS) then
        FEscaped:= True;
    end
    else if MatchStr(P.NodeType, VALUE_TAKERS) then
      FEscaped:= True
    else if StartsStr(EXPR_PREFIX, P.NodeType) then
    begin
      E:= P;
      Done:= False;
    end;
  end;
end;

{ N = one use of a local that holds an item. }
procedure TMemaRun.ClassifyAlias(const N: TTSNode);
var
  P: TTSNode;
begin
  P:= N.Parent;
  if P.IsNull or MatchStr(P.NodeType, DECL_NODES) or (P.NodeType = NODE_EACH) then Exit;
  if (P.NodeType = NODE_ASSIGN) and SameNode(P.ChildByField(FIELD_LHS), N) then Exit;
  { 2.8: for Pair in Dictionary do Pair.Value.Free: the item is Pair.Value }
  if (P.NodeType = NODE_DOT) and SameNode(P.ChildByField(FIELD_LHS), N) and (LowerText(P.ChildByField(FIELD_RHS)) = PAIR_VALUE) then
    ClassifyItem(P)
  else
    ClassifyItem(N);
end;

{ Every use of the container and of the item locals in the routine, nested routines included. }
procedure TMemaRun.WalkUses(const N: TTSNode);
var
  I   : Integer;
  P   : TTSNode;
  Name: string;
begin
  if N.IsNull or FEscaped then Exit;
  if IsIdent(N) then
  begin
    P:= N.Parent;
    { the member name of X.Member and the name of a named argument are not uses of a local }
    if (not P.IsNull) and (P.NodeType = NODE_DOT) and SameNode(P.ChildByField(FIELD_RHS), N) then Exit;
    Name:= LowerCase(NodeStr(N));
    if Name = FName then
      ClassifyContainer(N)
    else if FAliases.ContainsKey(Name) then
      ClassifyAlias(N);
    Exit;
  end;
  for I:= 0 to N.NamedChildCount - 1 do
    WalkUses(N.NamedChild(I));
end;

procedure TMemaRun.JudgeCandidate(const ALowerName: string);
var
  Pass: Integer;
begin
  FName:= ALowerName;
  FAliases.Clear;
  Pass:= 0;
  repeat
    Inc(Pass);
    FChanged:= False;
    FEscaped:= False;
    FHasAdd := False;
    FAssigns:= 0;
    WalkUses(FRoutine);
  until FEscaped or (not FChanged) or (Pass >= MAX_PASSES);
  if FEscaped or FChanged or (not FHasAdd) or (FAssigns <> 1) then Exit;
  Emit(FFirstAdd, Format('Items of ''%s'' are never freed: the container does not own them, and the routine ' +
    'frees only the container (%s is added here). Free the items in a loop before the container, or use a ' +
    'container that owns them (TObjectList<T>, TObjectDictionary with doOwnsValues).',
    [NodeStr(FFirstAdd.ChildByField(FIELD_ENTITY).ChildByField(FIELD_LHS)), FItemText]));
end;

procedure TMemaRun.CheckRoutine(const ADef: TTSNode);
var
  Names: TList<string>;
  Name : string;
begin
  FRoutine:= ADef;
  FLocals.Clear;
  CollectLocals(ADef, True);
  if FLocals.Count = 0 then Exit;
  Names:= TList<string>.Create;
  try
    CollectCandidates(ADef, True, Names);
    for Name in Names do
      JudgeCandidate(Name);
  finally
    Names.Free;
  end;
end;

procedure TMemaRun.Visit(const N: TTSNode);
var
  I: Integer;
begin
  if N.IsNull then Exit;
  if N.NodeType = ROUTINE_NODES[0] then
    CheckRoutine(N);
  for I:= 0 to N.NamedChildCount - 1 do
    Visit(N.NamedChild(I));
end;

function TMemaRun.Run(const ARoot: TTSNode): TArray<TLintFinding>;
begin
  CollectTypeDecls(ARoot);
  Visit(ARoot);
  Result:= FFindings.ToArray;
end;

end.
