unit DRagLint.V154.FLOW.Support;

{ Wave v154 lane FLOW -- helpers of DRagLint.V154.FLOW (private to the lane): one run over one parsed unit.
    managed-result-read-first    -- Result of a managed type read before it is set on every path (CFG, definite assignment)
    same-variable-two-var-params -- one variable passed to two parameters that can change or clear it (exact callee)
    address-of-nested-routine    -- @Nested / Addr(Nested)
    var-param-never-written      -- a var parameter that is only read (index)
    value-param-assigned         -- a by-value parameter used as a local variable
    constant-return              -- every way out of a function sets the same literal (index)
    redundant-field-init         -- a constructor sets a field of its class to the value it already has
    absolute-overlay             -- a variable declared absolute over another
  A question the source and the index do not answer completely is answered "no finding". }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.V151.Api
  , DRagLint.V154.ParamModes
  , DRagLint.Analysis.Cfg
  ;

const
  RULE_RESULT_FIRST = 'managed-result-read-first';
  RULE_SAME_VAR = 'same-variable-two-var-params';
  RULE_NESTED_ADDR = 'address-of-nested-routine';
  RULE_VAR_UNWRITTEN = 'var-param-never-written';
  RULE_VALUE_SET = 'value-param-assigned';
  RULE_CONST_RETURN = 'constant-return';
  RULE_FIELD_INIT = 'redundant-field-init';
  RULE_OVERLAY = 'absolute-overlay';

type
  /// <summary>What one class declaration of the unit says, as redundant-field-init needs it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V154.FLOW.Support.pas) ?, DRagLint.V154.FLOW.Support.TFlowRun.AddClass (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckConstructor (DRagLint.V154.FLOW.Support.pas) ?, DRagLint.V154.FLOW.Support.TFlowRun.CheckFieldInits (DRagLint.V154.FLOW.Support.pas) ?, DRagLint.V154.FLOW.Support.TFlowRun.ReadMembers (DRagLint.V154.FLOW.Support.pas) ?</para>
  /// <para>Used in units: DRagLint.V154.FLOW.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFlowClass = class
  strict private
    FFields   : TDictionary<string, string>;
    FHooked   : Boolean;
    FOwnMemory: Boolean;
  public
    /// <summary><!-- drag-lint:auto sum -->---- TFlowClass ----</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.AddClass (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FFields</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowClass.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FFields</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowClass.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Instance fields: lower-case name to lower-case type text without blanks.</summary>
    property Fields: TDictionary<string, string> read FFields;
    /// <summary>The class has virtual routines or message handlers, or lists an interface: its code can run inside a call the constructor makes.</summary>
    property Hooked: Boolean read FHooked write FHooked;
    /// <summary>The class replaces NewInstance, so a new object need not be zero.</summary>
    property OwnMemory: Boolean read FOwnMemory write FOwnMemory;
  end;

  /// <summary>One run of the lane over one parsed unit.</summary>
  /// <remarks>
  /// Create, call the Check methods, Free. Not thread-safe. The node lists are collected once, in Create.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V154.FLOW.TV154FLOWRules.CheckFile (DRagLint.V154.FLOW.pas) ?, DRagLint.V154.FLOW.TV154FLOWRules.CheckFile.Wanted (DRagLint.V154.FLOW.pas)</para>
  /// <para>Used in units: DRagLint.V154.FLOW</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFlowRun = class  // dl:ok high-response@2180 -- REVIEWED 2026-11-24 v154 FLOW: one walker per file run; the rules share its node lists and tree helpers
  strict private
    FCtx      : TV151FileCtx;
    FNamesOf  : Int64;                 { the file that writes the type name asked about }
    FSrc      : TBytes;
    FRoutines : TList<TTSNode>;
    FCalls    : TList<TTSNode>;
    FAddresses: TList<TTSNode>;
    FOverlays : TList<TTSNode>;
    FTypes    : TDictionary<string, TTSNode>;
    FClasses  : TObjectDictionary<string, TFlowClass>;
    FManaged  : TDictionary<string, Boolean>;
    FEdges    : TDictionary<string, Int64>;
    FParams   : TDictionary<Int64, TV154ParamList>;
    FNoReturn : TDictionary<string, Boolean>;
    FFindings : TList<TLintFinding>;
    /// <summary><!-- drag-lint:auto sum -->One cursor walk that compares node symbols,
    /// not node names: every unit of a project passes here.</summary>
    /// <param name="ARoot"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.Create (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.TFlowRun.Collect.Next, DRagLint.V154.FLOW.Support.TFlowRun.Collect.Symbol, DRagLint.V154.FLOW.Support.TFlowRun.Lower, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TList.Add, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.Parent, TreeSitter.TTSNodeHelper.Symbol, TreeSitter.TTSTreeCursor.Create/1, TreeSitter.TTSTreeCursor.GetCurrentNode</para>
    /// <para>Reads: FRoutines, FCalls, FTypes, FAddresses, FOverlays</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Collect.Next"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Collect.Symbol"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Collect(const ARoot: TTSNode);
    /// <param name="ARule"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ASeverity"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AMessage"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckCallArgs (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckConstant (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckConstructor (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckNestedAddresses (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckOverlays (DRagLint.V154.FLOW.Support.pas) (+3 more)</para>
    /// <para>Calls: Default, DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol, Integer, System.Generics.Collections.TList.Add, TreeSitter.TTSNodeHelper.EndPoint, TreeSitter.TTSNodeHelper.StartPoint</para>
    /// <para>Reads: FCtx, FFindings</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.EndPoint"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.StartPoint"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Emit(const ARule, ASeverity, AMessage: string; const ANode: TTSNode);
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: NodeText(ANode, FSrc).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.AddConstants (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckCallArgs (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckConstructor (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckNestedAddresses (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckOverlays (DRagLint.V154.FLOW.Support.pas) (+13 more)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.NodeText</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.NodeText"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddConstants"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddResultReads"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.ArgumentOnlyRead"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Text(const ANode: TTSNode): string;
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: LowerCase(Trim(Text(ANode))).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.AddConstants (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.AddResultReads (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.ArgumentOnlyRead (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CalledName (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckConstant (DRagLint.V154.FLOW.Support.pas) (+16 more)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.TFlowRun.Text, System.SysUtils.LowerCase/1, System.SysUtils.Trim</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Text"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddConstants"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Lower(const ANode: TTSNode): string;
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: FlatText(Text(ANode)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.AddClass (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.AddConstants (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CalledName (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckConstructor (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckResult.StringAccumulates (DRagLint.V154.FLOW.Support.pas) (+7 more)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.FlatText, DRagLint.V154.FLOW.Support.TFlowRun.Text</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.FlatText"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Text"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddConstants"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddResultReads"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Flat(const ANode: TTSNode): string;
    /// <summary><!-- drag-lint:auto sum -->AType is flat text.</summary>
    /// <param name="AType"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ADepth"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ManagedName(Name, ADepth +
    /// 1).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckResults (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.Conflict.Clears (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.ManagedAlias (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.ManagedDecl (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: Copy, DRagLint.V154.FLOW.Support.TFlowRun.ManagedName, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, System.StrUtils.MatchStr, System.StrUtils.StartsStr, System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 13 lines (full implementation)</para>
    /// <para>Reads: FManaged</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.ManagedName"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="System.StrUtils.StartsStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ManagedText(const AType: string; ADepth: Integer): Boolean;
    /// <summary><!-- drag-lint:auto sum -->A declared type name: this unit first, then
    /// the index, then the library; every row of the name must agree.</summary>
    /// <param name="AType"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ADepth"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; (Symbol.Kind =
    /// skInterface) or ((Symbol.Kind = skTypeAlias) and
    /// ManagedText(FlatText(Symbol.Signature), ADepth)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.ManagedText (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.TFlowRun.InSight, DRagLint.V154.FLOW.Support.TFlowRun.ManagedAlias, DRagLint.V154.FLOW.Support.TFlowRun.ManagedDecl, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FTypes, FCtx, FNamesOf</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.InSight"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.ManagedAlias"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.ManagedDecl"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ManagedName(const AType: string; ADepth: Integer): Boolean;
    function InSight(const AStore: ISymbolStore; AFileId: Int64; const AName: string): TArray<TSymbol>;
    function ManagedAlias(const AStore: ISymbolStore; const AAlias: TSymbol; ADepth: Integer): Boolean;
    /// <param name="ADecl"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ADepth"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: HasChild(ADecl,
    /// ['declIntf']); HasChild(Body, ['declIntf']) or ManagedText(Flat(Body), ADepth).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.ManagedName (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.HasChild, DRagLint.V154.FLOW.Support.TFlowRun.Flat, DRagLint.V154.FLOW.Support.TFlowRun.ManagedText, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasChild"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Flat"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.ManagedText"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ManagedDecl(const ADecl: TTSNode; ADepth: Integer): Boolean;
    /// <summary><!-- drag-lint:auto sum -->ANode is an identifier Result whose value is
    /// used: not a target, not @Result, not an argument the callee may fill.</summary>
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (not Callee.IsNull) and
    /// MatchStr(Lower(Callee), READ_CALLS).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.AddResultReads (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.FilledEarlier (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.IsFreshSet (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.CalleeName, DRagLint.V154.FLOW.Support.CallOfArgument, DRagLint.V154.FLOW.Support.IsAddressOf, DRagLint.V154.FLOW.Support.IsAssignTarget, DRagLint.V154.FLOW.Support.PathOf, DRagLint.V154.FLOW.Support.TFlowRun.Lower, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.Parent</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CalleeName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CallOfArgument"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.IsAddressOf"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.IsAssignTarget"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.PathOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsResultRead(const ANode: TTSNode): Boolean;
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AList"><!-- drag-lint:auto type -->TList&lt;TTSNode&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.AddResultReads (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.ResultReads (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.IsMemberName, DRagLint.V154.FLOW.Support.TFlowRun.AddResultReads, DRagLint.V154.FLOW.Support.TFlowRun.IsResultRead, DRagLint.V154.FLOW.Support.TFlowRun.Lower, System.Generics.Collections.TList.Add, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.IsMemberName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.IsResultRead"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddResultReads(const ANode: TTSNode; AList: TList<TTSNode>);
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TTSNode&gt; -- Observed: List.ToArray.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckResult.Judge (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckResults (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.IsFreshSet (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.TFlowRun.AddResultReads, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddResultReads"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddConstants"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResultReads(const ANode: TTSNode): TArray<TTSNode>;
    /// <summary><!-- drag-lint:auto sum -->The first statement of the body that names
    /// Result sets it: no graph needed.</summary>
    /// <param name="ABody"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; (Sites.Count = 1) and
    /// (Node.NodeType = 'assignment') and (Node.ChildByField('lhs') = Sites[0]).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckResults (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.AddUses, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetItem, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.AddUses"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SetAtOnce(const ABody: TTSNode): Boolean;
    /// <summary><!-- drag-lint:auto sum -->ANode sets the whole Result to something that
    /// does not come from Result itself, or hands it to a routine that can.</summary>
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: Call.IsNull or
    /// (Length(ResultReads(Call)) = 0).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.FreshSets (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.CallOfArgument, DRagLint.V154.FLOW.Support.IsAssignTarget, DRagLint.V154.FLOW.Support.PathOf, DRagLint.V154.FLOW.Support.TFlowRun.IsResultRead, DRagLint.V154.FLOW.Support.TFlowRun.Lower, DRagLint.V154.FLOW.Support.TFlowRun.ResultReads, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.Parent</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CallOfArgument"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.IsAssignTarget"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.PathOf"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.IsResultRead"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsFreshSet(const ANode: TTSNode): Boolean;
    /// <summary><!-- drag-lint:auto sum -->The fresh sets that can come before ARead:
    /// earlier in the text, or in a loop around both.</summary>
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARead"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TTSNode&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.ReachedUnset (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.AddUses, DRagLint.V154.FLOW.Support.Header, DRagLint.V154.FLOW.Support.LastName, DRagLint.V154.FLOW.Support.TFlowRun.IsFreshSet, DRagLint.V154.FLOW.Support.TFlowRun.Lower, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.StrUtils.MatchStr (+6 more)</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.AddUses"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Header"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.LastName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.IsFreshSet"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FreshSets(const ARoutine, ARead: TTSNode): TArray<TTSNode>;
    /// <summary><!-- drag-lint:auto sum -->Some entries of the routine pass ANode by: it
    /// is not evaluated whenever control comes to its outermost statement.</summary>
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; IsBehind(Up, Child,
    /// 'kThen'); Up.ChildByField('condition').StartByte &lt;&gt; Child.StartByte; True;
    /// IsBehind(Up, Child, 'kOf'); IsBehind(Up, Child, 'kExcept'); Up.ChildByField('rhs')
    /// = Child.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.ReachedUnset (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.HasChild, DRagLint.V154.FLOW.Support.IsBehind, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 18 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasChild"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.IsBehind"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsConditional(const ARoutine, ANode: TTSNode): Boolean; static;
    /// <summary><!-- drag-lint:auto sum -->A label of ACase names a value of an
    /// enumeration, or True / False: the branches can be all the values there are.</summary>
    /// <param name="ACase"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.IsBlind (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.TFlowRun.HasEnumLabels.NamesValue, HasNode, InSight, IsEnumValue, Lower, MatchStr, Text, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.EndByte, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.HasEnumLabels.NamesValue"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.EndByte"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasEnumLabels(const ACase: TTSNode): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Nothing says that a path passes a set inside
    /// ANode by: a loop, a try with a handler, a case over an enumeration.</summary>
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: MatchStr(ANode.NodeType,
    /// LOOP_NODES) or MatchStr(ANode.NodeType, ROUTINE_NODES).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.BranchOf (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.HasChild, DRagLint.V154.FLOW.Support.TFlowRun.HasEnumLabels, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasChild"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.HasEnumLabels"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsBlind(const ANode: TTSNode): Boolean;
    /// <summary><!-- drag-lint:auto sum -->The outermost if or case ASet stands in. False
    /// when there is none, or a node that is blind.</summary>
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ASet"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ABranch"><!-- drag-lint:auto type -->out TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: not ABranch.IsNull.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.OneBranch (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.V154.FLOW.Support.TFlowRun.IsBlind, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
    /// <para>Mutates: ABranch (out)</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.IsBlind"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.Parent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BranchOf(const ARoutine, ASet: TTSNode; out ABranch: TTSNode): Boolean;
    /// <summary><!-- drag-lint:auto sum -->All of ASets stand in one if (on one side of
    /// its else) or one case before ARead.</summary>
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARead"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ASets"><!-- drag-lint:auto type -->const TArray&lt;TTSNode&gt;</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: First.IsNull or
    /// (First.EndByte &lt;= ARead.StartByte).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.ReachedUnset (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.V154.FLOW.Support.IsBehind, DRagLint.V154.FLOW.Support.TFlowRun.BranchOf, TreeSitter.TTSNodeHelper.EndByte, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.IsBehind"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.BranchOf"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.EndByte"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function OneBranch(const ARoutine, ARead: TTSNode; const ASets: TArray<TTSNode>): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Something before AByte can leave the routine.</summary>
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AByte"><!-- drag-lint:auto type -->UInt32</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (ANode.NodeType = 'raise') or
    /// ((ANode.NamedChildCount = 0) and MatchStr(Lower(ANode), LEAVE_NAMES));
    /// LeavesBefore(ANode.NamedChild(I), AByte).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.LeavesBefore (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.ReachedUnset (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.TFlowRun.LeavesBefore, DRagLint.V154.FLOW.Support.TFlowRun.Lower, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LeavesBefore(const ANode: TTSNode; AByte: UInt32): Boolean;
    /// <summary><!-- drag-lint:auto sum -->ARead, which a set can precede, is certainly
    /// reached without one: no fresh set can come before it at all, or ARead is evaluated
    /// on every run and one if or case before it holds all of them. A read under a
    /// condition of its own can go with the set.</summary>
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARead"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckResult.Judge (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.TFlowRun.FreshSets, DRagLint.V154.FLOW.Support.TFlowRun.IsConditional, DRagLint.V154.FLOW.Support.TFlowRun.LeavesBefore, DRagLint.V154.FLOW.Support.TFlowRun.OneBranch, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.FreshSets"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.IsConditional"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.LeavesBefore"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.OneBranch"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ReachedUnset(const ARoutine, ARead: TTSNode): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Every way through the body ends in a raise,
    /// Halt, Abort or a routine that never returns.</summary>
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.NeverReturns (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Cfg.TCfgBuilder.Build, DRagLint.V154.FLOW.Support.TFlowRun.CutRaising, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBuilder.Build"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.CutRaising"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Contains"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BodyNeverReturns(const ARoutine: TTSNode): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Every routine row of the index with the name
    /// carries the noreturn directive.</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False;
    /// MatchText(NO_RETURN_DIRECTIVE, SplitString(Symbol.Directives, ' ')).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.NeverReturns (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.Lint.InReach.NamedInReach, System.StrUtils.MatchText, System.StrUtils.SplitString</para>
    /// <para>Reads: FCtx</para>
    /// <seealso cref="DRagLint.Lint.InReach.NamedInReach"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.StrUtils.SplitString"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddConstants"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IndexedNeverReturns(const AName: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->A call of AName never comes back: the routines
    /// of that name in this unit, else the RTL's, else the index's.</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True;
    /// BodyNeverReturns(Routine); MatchStr(AName, RAISE_CALLS) or
    /// IndexedNeverReturns(AName).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.SetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CutRaising (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.Header, DRagLint.V154.FLOW.Support.LastName, DRagLint.V154.FLOW.Support.TFlowRun.BodyNeverReturns, DRagLint.V154.FLOW.Support.TFlowRun.IndexedNeverReturns, DRagLint.V154.FLOW.Support.TFlowRun.Lower, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.SetItem, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.ChildByField/1</para>
    /// <para>Reads: FNoReturn, FRoutines   Writes: FNoReturn</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Header"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.LastName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.BodyNeverReturns"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.IndexedNeverReturns"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NeverReturns(const AName: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->The routine a call statement names, lower
    /// case; '' for a call through an object or a unit that is not the RTL's.</summary>
    /// <param name="AStatement"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Lower(Node);
    /// Lower(Node.ChildByField('rhs')).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CutRaising (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.TFlowRun.Flat, DRagLint.V154.FLOW.Support.TFlowRun.Lower, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Flat"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CalledName(const AStatement: TTSNode): string;
    /// <summary><!-- drag-lint:auto sum -->Nothing follows a call that never comes back.</summary>
    /// <param name="ACfg"><!-- drag-lint:auto type -->TCfg</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.BodyNeverReturns (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckResult (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.Analysis.Cfg.TCfg.ComputePreds, DRagLint.V154.FLOW.Support.TFlowRun.CalledName, DRagLint.V154.FLOW.Support.TFlowRun.NeverReturns, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.SetCount, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfg.ComputePreds"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.CalledName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.NeverReturns"/>
    /// <seealso cref="System.Generics.Collections.TList.Clear"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CutRaising(ACfg: TCfg);
    /// <summary><!-- drag-lint:auto sum -->---- managed-result-read-first: the routine
    /// ---- The same item fills Result before it reads it: Fill(Result) and (Result
    /// &lt;&gt; '').</summary>
    /// <param name="AItem"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARead"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False;
    /// CallOfArgument(PathOf(Node)).IsNull or (CallOfArgument(PathOf(Node)).EndByte &lt;=
    /// ARead.StartByte).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckResult.Judge (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.AddUses, DRagLint.V154.FLOW.Support.CallOfArgument, DRagLint.V154.FLOW.Support.IsAssignTarget, DRagLint.V154.FLOW.Support.PathOf, DRagLint.V154.FLOW.Support.TFlowRun.IsResultRead, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, TreeSitter.TTSNodeHelper.EndByte, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.AddUses"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CallOfArgument"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.IsAssignTarget"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.PathOf"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.IsResultRead"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FilledEarlier(const AItem, ARead: TTSNode): Boolean;
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckResults (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.Analysis.Cfg.TCfgBuilder.Build, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get, DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOf, DRagLint.V154.FLOW.Support.Header, DRagLint.V154.FLOW.Support.TFlowRun.CheckResult.JudgeAll, DRagLint.V154.FLOW.Support.TFlowRun.CutRaising, DRagLint.V154.FLOW.Support.TFlowRun.Emit, DRagLint.V154.FLOW.Support.TFlowRun.Text (+12 more)</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="DRagLint.Analysis.Cfg.TCfgBuilder.Build"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Get"/>
    /// <seealso cref="DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.IndexOf"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Header"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckResult(const ARoutine: TTSNode);
    /// <summary><!-- drag-lint:auto sum -->The certain call edges of the file, read once.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CalleeParams (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Model.CallsOnlyEdgeSql, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection, DRagLint.Storage.SQLite.TSQLiteSymbolStore.HasCallEdgeKind, DRagLint.V154.FLOW.Support.SiteKey, System.Classes.TStrings.SetTextStr, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>Reads: FEdges, FCtx   Writes: FEdges</para>
    /// <para>SQL: reads CALL_EDGES, REFS</para>
    /// <seealso cref="DRagLint.Core.Model.CallsOnlyEdgeSql"/>
    /// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection"/>
    /// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.HasCallEdgeKind"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.SiteKey"/>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadEdges;
    /// <summary><!-- drag-lint:auto sum -->The parameters of the exact callee; Known =
    /// False when the index does not name it or the call has more arguments.</summary>
    /// <param name="ACall"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->TV154ParamList -- Observed:
    /// Default(TV154ParamList); V154RoutineParams(FCtx.Store,
    /// FCtx.Store.GetSymbolById(Id)).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.ArgumentOnlyRead (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckCallArgs (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.SetsParam (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol, DRagLint.V154.FLOW.Support.CallArguments, DRagLint.V154.FLOW.Support.CalleeName, DRagLint.V154.FLOW.Support.SiteKey, DRagLint.V154.FLOW.Support.TFlowRun.LoadEdges, DRagLint.V154.ParamModes.V154RoutineParams, Integer, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.StartPoint</para>
    /// <para>Reads: FCtx, FEdges, FParams</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CallArguments"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CalleeName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.SiteKey"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CalleeParams(const ACall: TTSNode): TV154ParamList;
    /// <summary><!-- drag-lint:auto sum -->One of the two can change or clear the
    /// variable while the other still stands for it.</summary>
    /// <param name="A"><!-- drag-lint:auto type -->const TV154Param</param>
    /// <param name="B"><!-- drag-lint:auto type -->const TV154Param</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (A.ByReference and
    /// B.ByReference) or Clears(A, B) or Clears(B, A).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckCallArgs (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.TFlowRun.Conflict.Clears, DRagLint.V154.ParamModes.TV154Param.ByReference, DRagLint.V154.ParamModes.TV154Param.IsUntyped, FlatText, ManagedText</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Conflict.Clears"/>
    /// <seealso cref="DRagLint.V154.ParamModes.TV154Param.ByReference"/>
    /// <seealso cref="DRagLint.V154.ParamModes.TV154Param.IsUntyped"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddConstants"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Conflict(const A, B: TV154Param): Boolean;
    /// <summary><!-- drag-lint:auto sum -->The variable an argument names, '' when it is
    /// something else.</summary>
    /// <param name="AArg"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Flat(AArg).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckCallArgs (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: Delete, DRagLint.V154.FLOW.Support.HasNode, DRagLint.V154.FLOW.Support.TFlowRun.Flat, System.StrUtils.EndsText, System.StrUtils.MatchStr, System.StrUtils.StartsStr, System.SysUtils.SameText/2, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasNode"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Flat"/>
    /// <seealso cref="System.StrUtils.EndsText"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="System.StrUtils.StartsStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function VariableText(const AArg: TTSNode): string;
    /// <param name="ACall"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckArguments (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.CallArguments, DRagLint.V154.FLOW.Support.CalleeName, DRagLint.V154.FLOW.Support.TFlowRun.CalleeParams, DRagLint.V154.FLOW.Support.TFlowRun.Conflict, DRagLint.V154.FLOW.Support.TFlowRun.Emit, DRagLint.V154.FLOW.Support.TFlowRun.Text, DRagLint.V154.FLOW.Support.TFlowRun.VariableText, System.SysUtils.Format/2</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CallArguments"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CalleeName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.CalleeParams"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Conflict"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Emit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckCallArgs(const ACall: TTSNode);
    /// <summary><!-- drag-lint:auto sum -->The routine that contains the nested routine
    /// AName visible at ANode; null when the name means something else.</summary>
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TTSNode</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckNestedAddresses (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.V154.FLOW.Support.Declares, DRagLint.V154.FLOW.Support.Enclosing, DRagLint.V154.FLOW.Support.Header, DRagLint.V154.FLOW.Support.TFlowRun.Lower, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Declares"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Enclosing"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Header"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NestedOwner(const ANode: TTSNode; const AName: string): TTSNode;
    /// <summary><!-- drag-lint:auto sum -->The address AExpr is handed to a routine of
    /// the unit that calls it from asm, with the frame pushed by hand
    /// (Vcl.Menus.IterateMenus).</summary>
    /// <param name="AExpr"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckNestedAddresses (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.CallOfArgument, DRagLint.V154.FLOW.Support.HasNode, DRagLint.V154.FLOW.Support.Header, DRagLint.V154.FLOW.Support.LastName, DRagLint.V154.FLOW.Support.TFlowRun.Lower, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull</para>
    /// <para>Reads: FRoutines</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CallOfArgument"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasNode"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Header"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.LastName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ThroughAsm(const AExpr: TTSNode): Boolean;
    /// <summary><!-- drag-lint:auto sum -->---- what the index knows of a routine ----</summary>
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ASymbol"><!-- drag-lint:auto type -->out TSymbol</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (ASymbol.Id &gt; 0) and
    /// SameText(LastName(Lower(Header(ARoutine).ChildByField('name'))), ASymbol.Name).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckConstant (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckVarParam (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindEnclosingRoutineByImpl, DRagLint.V154.FLOW.Support.Header, DRagLint.V154.FLOW.Support.LastName, DRagLint.V154.FLOW.Support.TFlowRun.Lower, Integer, System.SysUtils.SameText/2, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.StartPoint</para>
    /// <para>Reads: FCtx</para>
    /// <para>Mutates: ASymbol (out)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindEnclosingRoutineByImpl"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Header"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.LastName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RoutineSymbol(const ARoutine: TTSNode; out ASymbol: TSymbol): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Somebody else dictates the signature: a
    /// directive, an event, an interface, or the routine is used as a value.</summary>
    /// <param name="ASymbol"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckConstant (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckVarParam (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Model.CallsOnlyEdgeSql, DRagLint.Storage.SQLite.TSQLiteSymbolStore.HasCallEdgeKind, DRagLint.V154.FLOW.Support.FlatText, DRagLint.V154.FLOW.Support.TFlowRun.HasRows, DRagLint.V154.FLOW.Support.TFlowRun.MethodFixed, System.StrUtils.MatchStr, System.StrUtils.SplitString, System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Reads: FCtx</para>
    /// <para>SQL: reads REFS</para>
    /// <seealso cref="DRagLint.Core.Model.CallsOnlyEdgeSql"/>
    /// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.HasCallEdgeKind"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.FlatText"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.HasRows"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.MethodFixed"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SignatureFixed(const ASymbol: TSymbol): Boolean;
    /// <summary><!-- drag-lint:auto sum -->A method a form file, an interface or a class
    /// with interfaces may dictate.</summary>
    /// <param name="ASymbol"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.SignatureFixed (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.V154.FLOW.Support.TFlowRun.HasRows, DRagLint.V154.FLOW.Support.TFlowRun.HeirHasInterfaces, System.StrUtils.MatchStr, System.SysUtils.Trim, System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Reads: FCtx</para>
    /// <para>SQL: reads SYMBOLS</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.HasRows"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.HeirHasInterfaces"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MethodFixed(const ASymbol: TSymbol): Boolean;
    function HeirHasInterfaces(AClassId: Int64): Boolean;
    /// <param name="ASql"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: not Query.Eof.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.MethodFixed (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.SignatureFixed (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.Sql.WideBind.BindText, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection, System.Classes.TStrings.SetTextStr</para>
    /// <para>Reads: FCtx</para>
    /// <seealso cref="DRagLint.Sql.WideBind.BindText"/>
    /// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection"/>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddConstants"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasRows(const ASql, AName: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->The callee, or the index, only reads the
    /// argument APath.</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AArgs"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; (Params.ModeAt(I) in
    /// [pmValue, pmConst]) and (not Params.Params[I].IsUntyped).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.UseOnlyReads (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.CallArguments, DRagLint.V154.FLOW.Support.LastName, DRagLint.V154.FLOW.Support.TFlowRun.CalleeParams, DRagLint.V154.FLOW.Support.TFlowRun.Lower, DRagLint.V154.ParamModes.TV154Param.IsUntyped, DRagLint.V154.ParamModes.TV154ParamList.ModeAt, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CallArguments"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.LastName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.CalleeParams"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <seealso cref="DRagLint.V154.ParamModes.TV154Param.IsUntyped"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ArgumentOnlyRead(const APath, AArgs: TTSNode): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Naming AName of AType cannot change the
    /// variable: a class reference, or a field of a record (a method could change it).</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AType"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True; (Symbol.Id &gt; 0) and
    /// (FCtx.Store.FindChildSymbolByName(Symbol.Id, AName).Kind = skField); False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.UseOnlyReads (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName, DRagLint.Lint.InReach.CategoryInReach, DRagLint.Lint.InReach.ClassInReach</para>
    /// <para>Reads: FCtx</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
    /// <seealso cref="DRagLint.Lint.InReach.CategoryInReach"/>
    /// <seealso cref="DRagLint.Lint.InReach.ClassInReach"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddConstants"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MemberOnlyRead(const AName, AType: string): Boolean;
    /// <param name="AUse"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AType"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (Up.NodeType &lt;&gt;
    /// 'exprArgs') or ArgumentOnlyRead(Path, Up).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckVarParam (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.IsAddressOf, DRagLint.V154.FLOW.Support.IsAssignTarget, DRagLint.V154.FLOW.Support.PathOf, DRagLint.V154.FLOW.Support.TFlowRun.ArgumentOnlyRead, DRagLint.V154.FLOW.Support.TFlowRun.MemberOnlyRead, DRagLint.V154.FLOW.Support.TFlowRun.Text, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 13 lines (full implementation)</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.IsAddressOf"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.IsAssignTarget"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.PathOf"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.ArgumentOnlyRead"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.MemberOnlyRead"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UseOnlyReads(const AUse: TTSNode; const AType: string): Boolean;
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AType"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckVarParams (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.V154.FLOW.Support.AddUses, DRagLint.V154.FLOW.Support.TFlowRun.Emit, DRagLint.V154.FLOW.Support.TFlowRun.RoutineSymbol, DRagLint.V154.FLOW.Support.TFlowRun.SignatureFixed, DRagLint.V154.FLOW.Support.TFlowRun.Text, DRagLint.V154.FLOW.Support.TFlowRun.UseOnlyReads, DRagLint.V154.FLOW.Support.WatchedInLoop, DRagLint.V154.ParamModes.TV154ParamList.IndexOf, DRagLint.V154.ParamModes.V154RoutineParams, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2</para>
    /// <para>Reads: FSrc, FCtx</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.AddUses"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Emit"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.RoutineSymbol"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.SignatureFixed"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckVarParam(const ARoutine, AName: TTSNode; const AType: string);
    /// <summary><!-- drag-lint:auto sum -->A record type: declared in this unit, else
    /// every row of the name in the index / library is a record. A record param is a
    /// COPY, so a write to one of its fields is as lost to the caller as an assignment to
    /// the whole.</summary>
    /// <param name="AType"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; Symbol.Kind =
    /// skRecord.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckValueParams (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.HasNode, DRagLint.V154.FLOW.Support.LastName, DRagLint.V154.FLOW.Support.TFlowRun.InSight, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FTypes, FCtx</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasNode"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.LastName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.InSight"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RecordType(const AType: string): Boolean;
    /// <param name="AUse"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARecord"><!-- drag-lint:auto type -->Boolean</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (not Call.IsNull) and
    /// MatchStr(Lower(Call.ChildByField('entity')), INC_CALLS) and
    /// (CallArguments(Call)[0] = AUse).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckValueParam (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.CallArguments, DRagLint.V154.FLOW.Support.CallOfArgument, DRagLint.V154.FLOW.Support.IsAssignTarget, DRagLint.V154.FLOW.Support.PathOf, DRagLint.V154.FLOW.Support.TFlowRun.CalleeParams, DRagLint.V154.FLOW.Support.TFlowRun.Lower, DRagLint.V154.ParamModes.TV154ParamList.ModeAt, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 18 lines (full implementation)</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CallArguments"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CallOfArgument"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.IsAssignTarget"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.PathOf"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.CalleeParams"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SetsParam(const AUse: TTSNode; ARecord: Boolean; APointer: Boolean = False): Boolean;
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARecord"><!-- drag-lint:auto type -->Boolean</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckValueParams (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.AddUses, DRagLint.V154.FLOW.Support.EntryNormalise, DRagLint.V154.FLOW.Support.TFlowRun.Emit, DRagLint.V154.FLOW.Support.TFlowRun.SetsParam, DRagLint.V154.FLOW.Support.TFlowRun.Text, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.AddUses"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.EntryNormalise"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Emit"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.SetsParam"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Text"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckValueParam(const ARoutine, AName: TTSNode; ARecord: Boolean; APointer: Boolean = False);
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AOwnName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TTSNode -- Observed: Default(TTSNode);
    /// ANode.ChildByField('rhs'); CallArguments(ANode)[0].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.AddConstants (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.V154.FLOW.Support.CallArguments, DRagLint.V154.FLOW.Support.TFlowRun.Lower, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CallArguments"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ReturnedValue(const ANode: TTSNode; const AOwnName: string): TTSNode;
    /// <summary><!-- drag-lint:auto sum -->Every value the function can return; ABad when
    /// one is not a literal, it raises, or Result is used in any other way.</summary>
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AOwnName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AValues"><!-- drag-lint:auto type -->TList&lt;string&gt;</param>
    /// <param name="ABad"><!-- drag-lint:auto type -->var Boolean</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.AddConstants (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.CheckConstant (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.IsMemberName, DRagLint.V154.FLOW.Support.TFlowRun.AddConstants, DRagLint.V154.FLOW.Support.TFlowRun.Flat, DRagLint.V154.FLOW.Support.TFlowRun.Lower, DRagLint.V154.FLOW.Support.TFlowRun.ReturnedValue, DRagLint.V154.FLOW.Support.TFlowRun.Text, System.Generics.Collections.TList.Add, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Recursive</para>
    /// <para>Mutates: ABad (var)</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.IsMemberName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Flat"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.ReturnedValue"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Text"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddConstants(const ANode: TTSNode; const AOwnName: string; AValues: TList<string>; var ABad: Boolean);
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckConstants (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.HasNode, DRagLint.V154.FLOW.Support.Header, DRagLint.V154.FLOW.Support.LastName, DRagLint.V154.FLOW.Support.TFlowRun.AddConstants, DRagLint.V154.FLOW.Support.TFlowRun.Emit, DRagLint.V154.FLOW.Support.TFlowRun.Lower, DRagLint.V154.FLOW.Support.TFlowRun.RoutineSymbol, DRagLint.V154.FLOW.Support.TFlowRun.SignatureFixed, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator (+8 more)</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasNode"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Header"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.LastName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddConstants"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Emit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckConstant(const ARoutine: TTSNode);
    /// <summary><!-- drag-lint:auto sum -->---- redundant-field-init ----</summary>
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AInfo"><!-- drag-lint:auto type -->TFlowClass</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.AddClass (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.ReadMembers (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.DeclaredNames, DRagLint.V154.FLOW.Support.HasChild, DRagLint.V154.FLOW.Support.HasNode, DRagLint.V154.FLOW.Support.IsInterfaceName, DRagLint.V154.FLOW.Support.TFlowRun.Flat, DRagLint.V154.FLOW.Support.TFlowRun.Lower, DRagLint.V154.FLOW.Support.TFlowRun.ReadMembers, DRagLint.V154.FLOW.Support.TFlowRun.Text, System.Generics.Collections.TDictionary.AddOrSetValue, System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 20 lines (full implementation)</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.DeclaredNames"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasChild"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasNode"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.IsInterfaceName"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Flat"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ReadMembers(const ANode: TTSNode; AInfo: TFlowClass);
    /// <summary><!-- drag-lint:auto sum -->ADecl is a declType; a nested class is keyed
    /// touter.tinner.</summary>
    /// <param name="ADecl"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckFieldInits (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.HasChild, DRagLint.V154.FLOW.Support.TFlowClass.Create, DRagLint.V154.FLOW.Support.TFlowRun.Flat, DRagLint.V154.FLOW.Support.TFlowRun.ReadMembers, DRagLint.V154.FLOW.Support.WithoutGenerics, System.Generics.Collections.TDictionary.AddOrSetValue, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
    /// <para>Reads: FClasses</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasChild"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowClass.Create"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Flat"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.ReadMembers"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.WithoutGenerics"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddClass(const ADecl: TTSNode);
    /// <summary><!-- drag-lint:auto sum -->A routine of the class other than its
    /// constructors and destructor names AField.</summary>
    /// <param name="AClass"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AField"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: List.Count &gt; 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckConstructor (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.AddUses, DRagLint.V154.FLOW.Support.HasChild, DRagLint.V154.FLOW.Support.Header, DRagLint.V154.FLOW.Support.TFlowRun.Flat, DRagLint.V154.FLOW.Support.WithoutGenerics, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.StrUtils.StartsStr, TreeSitter.TTSNodeHelper.ChildByField/1</para>
    /// <para>Reads: FRoutines, FSrc</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.AddUses"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasChild"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Header"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Flat"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.WithoutGenerics"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NamedElsewhere(const AClass, AField: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->ANode runs no routine of the class by itself.
    /// AOutside = it runs other code, which may call back.</summary>
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AOutside"><!-- drag-lint:auto type -->var Boolean</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckConstructor (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.PlainInherited (DRagLint.V154.FLOW.Support.pas), DRagLint.V154.FLOW.Support.TFlowRun.PlainValue (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.CallArguments, DRagLint.V154.FLOW.Support.Declares, DRagLint.V154.FLOW.Support.TFlowRun.Lower, DRagLint.V154.FLOW.Support.TFlowRun.PlainValue, DRagLint.V154.FLOW.Support.TFlowRun.Text, System.StrUtils.MatchStr, System.SysUtils.SameText/2, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Reads: FSrc</para>
    /// <para>Recursive</para>
    /// <para>Mutates: AOutside (var)</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CallArguments"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Declares"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Text"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function PlainValue(const ANode, ARoutine: TTSNode; var AOutside: Boolean): Boolean;
    /// <summary><!-- drag-lint:auto sum -->inherited, inherited Create(plain values)</summary>
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AOutside"><!-- drag-lint:auto type -->var Boolean</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckConstructor (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.CallArguments, DRagLint.V154.FLOW.Support.TFlowRun.PlainValue, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Mutates: AOutside (out)</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CallArguments"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.PlainValue"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function PlainInherited(const ANode, ARoutine: TTSNode; out AOutside: Boolean): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Reads the first statements of the constructor,
    /// as long as each is an inherited call or a plain assignment.</summary>
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckFieldInits (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: Copy, Delete, DRagLint.V154.FLOW.Support.Declares, DRagLint.V154.FLOW.Support.HasNode, DRagLint.V154.FLOW.Support.Header, DRagLint.V154.FLOW.Support.TFlowRun.Emit, DRagLint.V154.FLOW.Support.TFlowRun.Flat, DRagLint.V154.FLOW.Support.TFlowRun.NamedElsewhere, DRagLint.V154.FLOW.Support.TFlowRun.PlainInherited, DRagLint.V154.FLOW.Support.TFlowRun.PlainValue (+12 more)</para>
    /// <para>Complexity: 20 (cyclomatic, outer body), 40 lines (full implementation)</para>
    /// <para>Reads: FClasses, FSrc, FCtx</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Declares"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasNode"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Header"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Emit"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Flat"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckConstructor(const ARoutine: TTSNode);
    /// <summary><!-- drag-lint:auto sum -->The declaration of the parameter or local
    /// variable an overlay names; null when it is something else.</summary>
    /// <param name="AOverlay"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ATarget"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->TTSNode -- Observed: Default(TTSNode).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.OverlayExpected (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.V154.FLOW.Support.Declares, DRagLint.V154.FLOW.Support.Enclosing, DRagLint.V154.FLOW.Support.TFlowRun.Text, TreeSitter.TTSNodeHelper.IsNull</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Declares"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Enclosing"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Text"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TargetDecl(const AOverlay, ATarget: TTSNode): TTSNode;
    /// <summary><!-- drag-lint:auto sum -->A class type, or a type name nobody knows.
    /// AType is flat text, '' = not known.</summary>
    /// <param name="AType"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.OverlayExpected (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.V154.FLOW.Support.HasNode, DRagLint.V154.FLOW.Support.TFlowRun.InSight, System.Generics.Collections.TDictionary.TryGetValue, System.StrUtils.MatchStr</para>
    /// <para>Reads: FTypes, FCtx</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasNode"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.InSight"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ClassLike(const AType: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->An untyped parameter (the overlay is the way
    /// to give it a type), or one object reference over another (an unchecked cast, same
    /// size).</summary>
    /// <param name="AOverlay"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ATarget"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
    /// ClassLike(Flat(AOverlay.ChildByField('type'))) and (Decl.IsNull or
    /// ClassLike(Flat(Decl.ChildByField('type')))).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.Support.TFlowRun.CheckOverlays (DRagLint.V154.FLOW.Support.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.EqualSizeNumeric, DRagLint.V154.FLOW.Support.TFlowRun.ClassLike, DRagLint.V154.FLOW.Support.TFlowRun.Flat, DRagLint.V154.FLOW.Support.TFlowRun.TargetDecl, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.EqualSizeNumeric"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.ClassLike"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Flat"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.TargetDecl"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function OverlayExpected(const AOverlay, ATarget: TTSNode): Boolean;
  public
    /// <summary>Collects the routines, calls, addresses, overlays and types of the unit.</summary>
    /// <param name="ACtx">The file; Store may be nil.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.TV154FLOWRules.CheckFile.Wanted (DRagLint.V154.FLOW.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V154.FLOW.Support.TFlowRun.Collect, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0, TreeSitter.TTSTree.RootNode</para>
    /// <para>constructor</para>
    /// <para>Writes: FCtx, FNamesOf, FRoutines, FCalls, FAddresses, FOverlays, FTypes, FManaged (+4 more)</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Collect"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const ACtx: TV151FileCtx);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FFindings, FNoReturn, FParams, FEdges, FManaged, FClasses, FTypes, FOverlays (+3 more)</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddConstants"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddResultReads"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.ArgumentOnlyRead"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.BodyNeverReturns"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>managed-result-read-first.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.TV154FLOWRules.CheckFile (DRagLint.V154.FLOW.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.Header, DRagLint.V154.FLOW.Support.TFlowRun.CheckResult, DRagLint.V154.FLOW.Support.TFlowRun.Flat, DRagLint.V154.FLOW.Support.TFlowRun.ManagedText, DRagLint.V154.FLOW.Support.TFlowRun.ResultReads, DRagLint.V154.FLOW.Support.TFlowRun.SetAtOnce, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Reads: FRoutines</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Header"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.CheckResult"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Flat"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.ManagedText"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.ResultReads"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckResults;
    /// <summary>same-variable-two-var-params; nothing without an index.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.TV154FLOWRules.CheckFile (DRagLint.V154.FLOW.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.TFlowRun.CheckCallArgs, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <para>Reads: FCtx, FCalls</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.CheckCallArgs"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckArguments;
    /// <summary>address-of-nested-routine.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.TV154FLOWRules.CheckFile (DRagLint.V154.FLOW.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.CallArguments, DRagLint.V154.FLOW.Support.Header, DRagLint.V154.FLOW.Support.IsAddressOf, DRagLint.V154.FLOW.Support.TFlowRun.Emit, DRagLint.V154.FLOW.Support.TFlowRun.Lower, DRagLint.V154.FLOW.Support.TFlowRun.NestedOwner, DRagLint.V154.FLOW.Support.TFlowRun.Text, DRagLint.V154.FLOW.Support.TFlowRun.ThroughAsm, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0 (+9 more)</para>
    /// <para>Reads: FAddresses, FCalls</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.CallArguments"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Header"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.IsAddressOf"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Emit"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Lower"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckNestedAddresses;
    /// <summary>var-param-never-written; nothing without an index.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.TV154FLOWRules.CheckFile (DRagLint.V154.FLOW.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.Arguments, DRagLint.V154.FLOW.Support.DeclaredNames, DRagLint.V154.FLOW.Support.HasChild, DRagLint.V154.FLOW.Support.HasNode, DRagLint.V154.FLOW.Support.TFlowRun.CheckVarParam, DRagLint.V154.FLOW.Support.TFlowRun.Lower, DRagLint.V154.FLOW.Support.TFlowRun.Text, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.StrUtils.MatchStr, System.SysUtils.Trim, System.SysUtils.TStringHelper.Trim/0, TreeSitter.TTSNodeHelper.ChildByField/1</para>
    /// <para>Reads: FCtx, FRoutines</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Arguments"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.DeclaredNames"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasChild"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasNode"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.CheckVarParam"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckVarParams;
    /// <summary>value-param-assigned.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.TV154FLOWRules.CheckFile (DRagLint.V154.FLOW.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.Arguments, DRagLint.V154.FLOW.Support.DeclaredNames, DRagLint.V154.FLOW.Support.HasChild, DRagLint.V154.FLOW.Support.PointerType, DRagLint.V154.FLOW.Support.TFlowRun.CheckValueParam, DRagLint.V154.FLOW.Support.TFlowRun.Flat, DRagLint.V154.FLOW.Support.TFlowRun.RecordType, DRagLint.V154.FLOW.Support.TFlowRun.Text, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.LowerCase/1, TreeSitter.TTSNodeHelper.ChildByField/1</para>
    /// <para>Reads: FRoutines</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Arguments"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.DeclaredNames"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasChild"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.PointerType"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.CheckValueParam"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckValueParams;
    /// <summary>constant-return; nothing without an index.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.TV154FLOWRules.CheckFile (DRagLint.V154.FLOW.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.HasChild, DRagLint.V154.FLOW.Support.Header, DRagLint.V154.FLOW.Support.TFlowRun.CheckConstant, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, TreeSitter.TTSNodeHelper.ChildByField/1</para>
    /// <para>Reads: FCtx, FRoutines</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasChild"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Header"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.CheckConstant"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckConstants;
    /// <summary>redundant-field-init.</summary>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.TV154FLOWRules.CheckFile (DRagLint.V154.FLOW.pas)</para>
    /// <para>Calls: DRagLint.V154.FLOW.Support.HasChild, DRagLint.V154.FLOW.Support.Header, DRagLint.V154.FLOW.Support.TFlowRun.AddClass, DRagLint.V154.FLOW.Support.TFlowRun.CheckConstructor, System.Generics.Collections.TDictionary.GetValues, System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator, System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TValueEnumerator.MoveNext, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.Generics.Collections.TObjectDictionary.Create/2, System.SysUtils.FreeAndNil</para>
    /// <para>Reads: FClasses, FTypes, FRoutines   Writes: FClasses</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.HasChild"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.Header"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.CheckConstructor"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetValues"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckFieldInits;
    /// <summary>absolute-overlay.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.TV154FLOWRules.CheckFile (DRagLint.V154.FLOW.pas)</para>
    /// <para>Calls: Default, DRagLint.V154.FLOW.Support.DeclaredNames, DRagLint.V154.FLOW.Support.TFlowRun.Emit, DRagLint.V154.FLOW.Support.TFlowRun.OverlayExpected, DRagLint.V154.FLOW.Support.TFlowRun.Text, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Reads: FOverlays</para>
    /// <seealso cref="DRagLint.V154.FLOW.Support.DeclaredNames"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Emit"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.OverlayExpected"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.Text"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckOverlays;
    /// <summary>The findings so far.</summary>
    /// <returns>Findings in the order they were made; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V154.FLOW.TV154FLOWRules.CheckFile (DRagLint.V154.FLOW.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: FFindings.ToArray</para>
    /// <para>Reads: FFindings</para>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddClass"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddConstants"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.AddResultReads"/>
    /// <seealso cref="DRagLint.V154.FLOW.Support.TFlowRun.ArgumentOnlyRead"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Findings: TArray<TLintFinding>;
  end;

implementation

uses
  DRagLint.Sql.WideBind,
  DRagLint.Lint.InReach,
  System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , FireDAC.Comp.Client
  , FireDAC.Stan.Param
  , TreeSitterLib
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Storage.SQLite
  , DRagLint.Analysis.DataFlow
  , DRagLint.Analysis.Flow.Lattices
  ;

const
  SEVERITY_WARNING = 'warning';
  SEVERITY_HINT = 'hint';
  RESULT_NAME = 'result';
  SELF_NAME = 'self';
  SELF_PREFIX = SELF_NAME + '.';
  SYSTEM_PREFIX = 'system.';
  ROUTINE_NODES: array[0..1] of string = ('defProc', 'lambda');
  IF_NODES: array[0..2] of string = ('if', 'ifElse', 'exprIf');
  COUNTED_LOOPS: array[0..1] of string = ('for', 'foreach');
  LOOP_NODES: array[0..3] of string = ('while', 'for', 'foreach', 'repeat');
  SHORT_CIRCUITS: array[0..1] of string = ('kAnd', 'kOr');
  { words that leave a routine }
  LEAVE_NAMES: array[0..3] of string = ('exit', 'halt', 'abort', 'runerror');
  { RTL routines that always raise }
  RAISE_CALLS: array[0..1] of string = ('raiselastoserror', 'raiselastwin32error');
  CALL_STATEMENTS: array[0..3] of string = ('statement', 'exprCall', 'exprDot', 'identifier');
  OWN_PREFIXES: array[0..2] of string = ('self', 'sysutils', 'system.sysutils');
  NO_RETURN_DIRECTIVE = 'noreturn';
  MANAGED_TYPES: array[0..10] of string = ('string', 'unicodestring', 'ansistring', 'widestring', 'rawbytestring', 'utf8string', 'variant',
    'olevariant', 'iinterface', 'iunknown', 'tbytes');
  PLAIN_TYPES: array[0..26] of string = ('integer', 'cardinal', 'byte', 'word', 'smallint', 'shortint', 'int64', 'uint64', 'longint', 'longword', 'nativeint',
    'nativeuint', 'single', 'double', 'real', 'extended', 'currency', 'comp', 'boolean', 'bytebool', 'wordbool', 'longbool', 'char', 'ansichar',
    'widechar', 'pointer', 'shortstring');
  { calls that take a variable by value although its name alone stands in the argument list }
  { 2.7 CLAIMS27-A: the compiler accepts a text file as a var parameter only, so there is nothing to improve. }
  FILE_TYPES: array[0..4] of string = ('textfile', 'text', 'file', 'system.textfile', 'system.text');
  READ_CALLS: array[0..19] of string = ('length', 'high', 'low', 'copy', 'pos', 'trim', 'uppercase', 'lowercase', 'sametext', 'assigned',
    'ord', 'sizeof', 'inttostr', 'writeln', 'abs', 'chr', 'succ', 'pred', 'odd', 'quotedstr');
  INC_CALLS: array[0..1] of string = ('inc', 'dec');
  MAX_DEPTH = 8;
  EVENT_PARAM = 'sender:';
  { a routine with one of these directives has a signature somebody else dictates }
  FIXED_DIRECTIVES: array[0..8] of string = ('virtual', 'dynamic', 'override', 'abstract', 'message', 'external', 'stdcall', 'cdecl', 'safecall');
  { published and default-visibility methods can be bound in a form file }
  CODE_VISIBILITY: array[0..4] of string = ('public', 'private', 'protected', 'strict private', 'strict protected');
  LITERAL_NODES: array[0..5] of string = ('literalNumber', 'literalString', 'literalChar', 'kTrue', 'kFalse', 'kNil');
  ZERO_VALUES: array[0..6] of string = ('0', '0.0', '$0', '$00', 'nil', 'false', '''''');
  ASM_NODES: array[0..0] of string = ('asm');

{ ---- tree ---- }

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

function HasChild(const ANode: TTSNode; const AKinds: array of string): Boolean;
var
  I: Integer;
begin
  Result:= False;
  for I:= 0 to ANode.NamedChildCount - 1 do
    if MatchStr(ANode.NamedChild(I).NodeType, AKinds) then Exit(True);
end;

function HasNode(const ANode: TTSNode; const AKinds: array of string): Boolean;
var
  I: Integer;
begin
  Result:= MatchStr(ANode.NodeType, AKinds);
  I     := 0;
  while (not Result) and (I < ANode.NamedChildCount) do
  begin
    Result:= HasNode(ANode.NamedChild(I), AKinds);
    Inc(I);
  end;
end;

{ The routine or anonymous method ANode stands in; null at unit level. }
function Enclosing(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode.Parent;
  while (not Result.IsNull) and (not MatchStr(Result.NodeType, ROUTINE_NODES)) do Result:= Result.Parent;
end;

function IsMemberName(const ANode: TTSNode): Boolean;
var
  Rhs: TTSNode;
begin
  if ANode.Parent.NodeType <> 'exprDot' then Exit(False);
  Rhs   := ANode.Parent.ChildByField('rhs');
  Result:= (not Rhs.IsNull) and (Rhs.StartByte = ANode.StartByte);
end;

{ X, X.F, X[I], X^: the largest path whose base is ANode. }
function PathOf(const ANode: TTSNode): TTSNode;
var
  Up: TTSNode;
begin
  Result:= ANode;
  Up    := Result.Parent;
  while (not Up.IsNull) and (Up.NamedChild(0) = Result) and
    (MatchStr(Up.NodeType, ['exprDot', 'exprSubscript']) or ((Up.NodeType = 'exprUnary') and HasChild(Up, ['kHat']))) do
  begin
    Result:= Up;
    Up    := Result.Parent;
  end;
end;

{ The exprCall whose argument list holds ANode as a whole argument; null when there is none. }
function CallOfArgument(const ANode: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if (ANode.Parent.NodeType = 'exprArgs') and (ANode.Parent.Parent.NodeType = 'exprCall') then Result:= ANode.Parent.Parent;
end;

function CallArguments(const ACall: TTSNode): TArray<TTSNode>;
var
  Args: TTSNode;
  I   : Integer;
begin
  Result:= nil;
  Args  := ACall.ChildByField('args');
  if Args.IsNull then Exit;
  for I:= 0 to Args.NamedChildCount - 1 do
    if Args.NamedChild(I).NodeType <> 'comment' then Result:= Result + [Args.NamedChild(I)];
end;

{ The called name: Foo(..), A.Foo(..). }
function CalleeName(const ACall: TTSNode): TTSNode;
begin
  Result:= ACall.ChildByField('entity');
  if (not Result.IsNull) and (Result.NodeType = 'exprDot') then Result:= Result.ChildByField('rhs');
end;

{ The declared names of a declArg / declVar / declField: the identifiers before its type. }
function DeclaredNames(const ADecl: TTSNode): TArray<TTSNode>;
var
  I: Integer;
begin
  Result:= nil;
  for I:= 0 to ADecl.NamedChildCount - 1 do
  begin
    if MatchStr(ADecl.NamedChild(I).NodeType, ['type', 'kAbsolute', 'defaultValue']) then Break;
    if ADecl.NamedChild(I).NodeType = 'identifier' then Result:= Result + [ADecl.NamedChild(I)];
  end;
end;

function Header(const ARoutine: TTSNode): TTSNode;
begin
  Result:= ARoutine.ChildByField('header');
end;

{ The declArg nodes of a routine or an anonymous method. }
function Arguments(const ARoutine: TTSNode): TArray<TTSNode>;
var
  Args: TTSNode;
  I   : Integer;
begin
  Result:= nil;
  Args  := Header(ARoutine);
  if Args.IsNull then Args:= ARoutine;
  Args:= Args.ChildByField('args');
  if Args.IsNull then Exit;
  for I:= 0 to Args.NamedChildCount - 1 do
    if Args.NamedChild(I).NodeType = 'declArg' then Result:= Result + [Args.NamedChild(I)];
end;

{ ARoutine's parameter or local variable AName (any case). }
function Declares(const ARoutine: TTSNode; const AName: string; const ASrc: TBytes; out ADecl: TTSNode): Boolean;

  function Names(const ADeclaration: TTSNode): Boolean;
  var
    Name: TTSNode;
  begin
    Result:= False;
    for Name in DeclaredNames(ADeclaration) do
      if SameText(NodeText(Name, ASrc), AName) then
      begin
        ADecl:= ADeclaration;
        Exit(True);
      end;
  end;

var
  I, J: Integer;
  Arg, Vars: TTSNode;
begin
  Result:= False;
  ADecl := Default(TTSNode);
  for Arg in Arguments(ARoutine) do
    if Names(Arg) then Exit(True);
  for I:= 0 to ARoutine.NamedChildCount - 1 do
  begin
    Vars:= ARoutine.NamedChild(I);
    if Vars.NodeType <> 'declVars' then Continue;
    for J:= 0 to Vars.NamedChildCount - 1 do
      if Names(Vars.NamedChild(J)) then Exit(True);
  end;
end;

{ Uses of AName under ANode, nested routines that declare the name again left out. }
procedure AddUses(const ANode: TTSNode; const AName: string; const ASrc: TBytes; AList: TList<TTSNode>);
var
  I: Integer;
  Decl, Child: TTSNode;
begin
  if (ANode.NodeType = 'identifier') and SameText(NodeText(ANode, ASrc), AName) and (not IsMemberName(ANode)) then AList.Add(ANode);
  for I:= 0 to ANode.NamedChildCount - 1 do
  begin
    Child:= ANode.NamedChild(I);
    if MatchStr(Child.NodeType, ['declProc', 'type', 'typeref']) then Continue;
    if MatchStr(Child.NodeType, ROUTINE_NODES) and Declares(Child, AName, ASrc, Decl) then Continue;
    AddUses(Child, AName, ASrc, AList);
  end;
end;

function IsAssignTarget(const APath: TTSNode): Boolean;
begin
  Result:= (APath.Parent.NodeType = 'assignment') and (APath.Parent.ChildByField('lhs') = APath);
end;

function IsAddressOf(const ANode: TTSNode): Boolean;
begin
  Result:= (ANode.NodeType = 'exprUnary') and HasChild(ANode, ['kAt']);
end;

{ AName is the name of a parameter of ARoutine. }
function IsParamName(const ARoutine: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
begin
  Result:= False;
  for var LArg: TTSNode in Arguments(ARoutine) do
    for var LName: TTSNode in DeclaredNames(LArg) do
      if SameText(NodeText(LName, ASrc), AName) then Exit(True);
end;

{ Every assignment under ANode writes a parameter of ARoutine (or a member / element of one). }
function OnlyParamAssigns(const ANode, ARoutine: TTSNode; const ASrc: TBytes): Boolean;
begin
  Result:= True;
  if ANode.NodeType = 'assignment' then
  begin
    var LBase: TTSNode:= ANode.ChildByField('lhs');
    while MatchStr(LBase.NodeType, ['exprDot', 'exprSubscript']) and (LBase.NamedChildCount > 0) do LBase:= LBase.NamedChild(0);
    Exit((LBase.NodeType = 'identifier') and IsParamName(ARoutine, NodeText(LBase, ASrc), ASrc));
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if not OnlyParamAssigns(ANode.NamedChild(I), ARoutine, ASrc) then Exit(False);
end;

{ ANode is an assignment, or a block that holds nothing but assignments (a clamp branch does nothing else). }
function PureAssign(const ANode: TTSNode): Boolean;
begin
  if ANode.IsNull then Exit(False);
  if MatchStr(ANode.NodeType, ['assignment', 'kBegin', 'kEnd', 'comment']) then Exit(True);
  Result:= ANode.NamedChildCount > 0;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    Result:= Result and PureAssign(ANode.NamedChild(I));
end;

{ AUse sits in the leading run of the body that only normalises parameters: `if P < 0 then P := 0;`, `P := Trim(P);`,
  clamp and default of the incoming value. Such a statement is the routine's way to accept its input, not a local use (FPFIX25-2).
  A bare assignment counts only when it transforms the value by a call (P:= Trim(P)): N:= 0 and N:= N + 1 use N as a local. }
function EntryNormalise(const ARoutine, AUse: TTSNode; const ASrc: TBytes): Boolean;
var
  LBody, LNode: TTSNode;
  LShape: Boolean;
begin
  Result:= False;
  LBody:= ARoutine.ChildByField('body');
  if LBody.IsNull then Exit;
  for var I: Integer:= 0 to LBody.NamedChildCount - 1 do
  begin
    LNode:= LBody.NamedChild(I);
    if MatchStr(LNode.NodeType, ['kBegin', 'kEnd', 'comment']) then Continue;
    while (LNode.NodeType = 'statement') and (LNode.NamedChildCount = 1) do LNode:= LNode.NamedChild(0);
    LShape:= MatchStr(LNode.NodeType, ['assignment', 'if', 'ifElse']) and OnlyParamAssigns(LNode, ARoutine, ASrc);
    if LShape and (LNode.NodeType = 'assignment') then LShape:= LNode.ChildByField('rhs').NodeType = 'exprCall'
    else if LShape then LShape:= PureAssign(LNode.ChildByField('then')) and (LNode.ChildByField('else').IsNull or PureAssign(LNode.ChildByField('else')));
    if (LNode.StartByte <= AUse.StartByte) and (AUse.EndByte <= LNode.EndByte) then Exit(LShape);
    if not LShape then Exit;
  end;
end;

{ Two numeric types of one size (Single / Cardinal, Double / UInt64 / TDateTime): an absolute over one is a bit
  reinterpretation, no size mismatch. AType is any case. }
function EqualSizeNumeric(const AType, AOther: string): Boolean;
const
  SIZE_2: array[0..3] of string = ('word', 'smallint', 'int16', 'uint16');
  SIZE_4: array[0..8] of string = ('single', 'cardinal', 'longword', 'integer', 'longint', 'uint32', 'int32', 'fixedint', 'fixeduint');
  SIZE_8: array[0..5] of string = ('double', 'uint64', 'int64', 'tdatetime', 'currency', 'qword');
  function SizeOfType(const AName: string): Integer;
  begin
    Result:= 0;
    if MatchText(AName, SIZE_2) then Result:= 2
    else if MatchText(AName, SIZE_4) then Result:= 4
    else if MatchText(AName, SIZE_8) then Result:= 8;
  end;
begin
  Result:= (SizeOfType(AType) > 0) and (SizeOfType(AType) = SizeOfType(AOther)) and (not SameText(AType, AOther));
end;

function LastName(const AName: string): string;
begin
  Result:= Copy(AName, LastDelimiter('.', AName) + 1, MaxInt);
end;

{ TFoo<T>.TBar.Create -> TFoo.TBar.Create }
function WithoutGenerics(const AName: string): string;
begin
  Result:= if AName.Contains('<') then TRegEx.Replace(AName, '<[^<>]*>', '') else AName;
end;

function IsInterfaceName(const AName: string): Boolean;
begin
  Result:= (Length(AName) > 1) and (AName[1] = 'I') and CharInSet(AName[2], ['A'..'Z']);
end;

{ ---- TFlowClass ---- }

constructor TFlowClass.Create;
begin
  inherited Create;
  FFields:= TDictionary<string, string>.Create;
end;

destructor TFlowClass.Destroy;
begin
  FFields.Free;
  inherited;
end;

{ ---- TFlowRun ---- }

constructor TFlowRun.Create(const ACtx: TV151FileCtx);
var
  Parsed: TParsedFile;
begin
  inherited Create;
  FCtx      := ACtx;
  FNamesOf  := ACtx.FileId;
  FRoutines := TList<TTSNode>.Create;
  FCalls    := TList<TTSNode>.Create;
  FAddresses:= TList<TTSNode>.Create;
  FOverlays := TList<TTSNode>.Create;
  FTypes    := TDictionary<string, TTSNode>.Create;
  FManaged  := TDictionary<string, Boolean>.Create;
  FParams   := TDictionary<Int64, TV154ParamList>.Create;
  FNoReturn := TDictionary<string, Boolean>.Create;
  FFindings := TList<TLintFinding>.Create;
  Parsed    := TAstParseCache.Get(ACtx.Path);
  if Parsed.Tree = nil then Exit;
  FSrc:= Parsed.Src;
  Collect(Parsed.Tree.RootNode);
end;

destructor TFlowRun.Destroy;
begin
  FFindings.Free;
  FNoReturn.Free;
  FParams.Free;
  FEdges.Free;
  FManaged.Free;
  FClasses.Free;
  FTypes.Free;
  FOverlays.Free;
  FAddresses.Free;
  FCalls.Free;
  FRoutines.Free;
  inherited;
end;

function TFlowRun.Findings: TArray<TLintFinding>;
begin
  Result:= FFindings.ToArray;
end;

{ One cursor walk that compares node symbols, not node names: every unit of a project passes here. }
procedure TFlowRun.Collect(const ARoot: TTSNode);
var
  Cursor: TTSTreeCursor;
  Node  : TTSNode;
  DefProc, ExprCall, DeclType, At, Overlay: TSSymbol;

  function Symbol(const AName: string): TSSymbol;
  begin
    Result:= ARoot.Language.SymbolForName[AName, True];
  end;

  function Next: Boolean;
  begin
    Result:= Cursor.GotoFirstChild or Cursor.GotoNextSibling;
    while not Result do
    begin
      if not Cursor.GotoParent then Exit;
      Result:= Cursor.GotoNextSibling;
    end;
  end;

begin
  DefProc := Symbol('defProc');
  ExprCall:= Symbol('exprCall');
  DeclType:= Symbol('declType');
  At      := Symbol('kAt');
  Overlay := Symbol('kAbsolute');
  Cursor  := TTSTreeCursor.Create(ARoot);
  try
    repeat
      Node:= Cursor.CurrentNode;
      if Node.Symbol = DefProc then FRoutines.Add(Node)
      else if Node.Symbol = ExprCall then FCalls.Add(Node)
      else if Node.Symbol = DeclType then FTypes.AddOrSetValue(Lower(Node.ChildByField('name')), Node)
      else if Node.Symbol = At then FAddresses.Add(Node.Parent)
      else if Node.Symbol = Overlay then FOverlays.Add(Node.Parent);
    until not Next;
  finally
    Cursor.Free;
  end;
end;

procedure TFlowRun.Emit(const ARule, ASeverity, AMessage: string; const ANode: TTSNode);
var
  Finding: TLintFinding;
begin
  Finding:= Default(TLintFinding);
  Finding.RuleId   := ARule;
  Finding.Severity := ASeverity;
  Finding.Message  := AMessage;
  Finding.FilePath := FCtx.Path;
  Finding.StartLine:= Integer(ANode.StartPoint.Row) + 1;
  Finding.StartCol := TAstParseCache.CharCol(FCtx.Path, ANode.StartPoint);
  Finding.EndLine  := Integer(ANode.EndPoint.Row) + 1;
  Finding.EndCol   := TAstParseCache.CharCol(FCtx.Path, ANode.EndPoint);
  FFindings.Add(Finding);
end;

function TFlowRun.Text(const ANode: TTSNode): string;
begin
  Result:= NodeText(ANode, FSrc);
end;

function TFlowRun.Lower(const ANode: TTSNode): string;
begin
  Result:= LowerCase(Trim(Text(ANode)));
end;

function TFlowRun.Flat(const ANode: TTSNode): string;
begin
  Result:= FlatText(Text(ANode));
end;

{ ---- managed-result-read-first ---- }

{ AType is flat text. }
function TFlowRun.ManagedText(const AType: string; ADepth: Integer): Boolean;
var
  Name: string;
begin
  Name:= if StartsStr(SYSTEM_PREFIX, AType) then Copy(AType, Length(SYSTEM_PREFIX) + 1, MaxInt) else AType;
  if (Name = '') or (ADepth > MAX_DEPTH) then Exit(False);
  if MatchStr(Name, MANAGED_TYPES) or StartsStr('tarray<', Name) or StartsStr('arrayof', Name) or StartsStr('ansistring(', Name) then Exit(True);
  if (Name = 'shortstring') or Name.Contains('[') or Name.Contains('^') or Name.Contains('<') then Exit(False);
  if not FManaged.TryGetValue(Name, Result) then
  begin
    Result:= ManagedName(Name, ADepth + 1);
    FManaged.AddOrSetValue(Name, Result);
  end;
end;

{ The symbols of a name that the file AFileId can mean; the library has no such file, there it is every symbol. }
function TFlowRun.InSight(const AStore: ISymbolStore; AFileId: Int64; const AName: string): TArray<TSymbol>;
begin
  Result:= AStore.FindSymbolsByExactName(AName);
  if AStore = FCtx.Store then Result:= InReach(AStore, AFileId, Result);
end;

{ The target of an alias is a name of the unit that declares the alias. }
function TFlowRun.ManagedAlias(const AStore: ISymbolStore; const AAlias: TSymbol; ADepth: Integer): Boolean;
begin
  var Before: Int64:= FNamesOf;
  if AStore = FCtx.Store then FNamesOf:= AAlias.FileId;
  try
    Result:= ManagedText(FlatText(AAlias.Signature), ADepth);
  finally
    FNamesOf:= Before;
  end;
end;

{ A declared type name: this unit first, then the types of the project in sight, then the library; every row must agree. }
function TFlowRun.ManagedName(const AType: string; ADepth: Integer): Boolean;
var
  Decl  : TTSNode;
  Symbol: TSymbol;
  Store : ISymbolStore;
begin
  Result:= False;
  if FTypes.TryGetValue(AType, Decl) then Exit(ManagedDecl(Decl, ADepth));
  for Store in [FCtx.Store, FCtx.LibStore] do
  begin
    if Store = nil then Continue;
    for Symbol in InSight(Store, FNamesOf, AType) do
    begin
      if Symbol.Kind not in [skInterface, skTypeAlias, skClass, skRecord, skEnum, skClassRef] then Continue;
      Result:= (Symbol.Kind = skInterface) or ((Symbol.Kind = skTypeAlias) and ManagedAlias(Store, Symbol, ADepth));
      if not Result then Exit;
    end;
    if Result then Exit;
  end;
end;

function TFlowRun.ManagedDecl(const ADecl: TTSNode; ADepth: Integer): Boolean;
var
  I: Integer;
  Body: TTSNode;
begin
  Result:= HasChild(ADecl, ['declIntf']);
  for I:= 0 to ADecl.NamedChildCount - 1 do
  begin
    Body:= ADecl.NamedChild(I);
    if (Body.NodeType = 'type') and not HasChild(Body, ['declClass', 'declEnum', 'declSet', 'declProcRef', 'declMetaClass']) then
      Result:= HasChild(Body, ['declIntf']) or ManagedText(Flat(Body), ADepth);
  end;
end;

{ ANode is an identifier Result whose value is used: not a target, not @Result, not an argument the callee may fill. }
function TFlowRun.IsResultRead(const ANode: TTSNode): Boolean;
var
  Path, Call, Callee: TTSNode;
begin
  Path:= PathOf(ANode);
  if IsAssignTarget(Path) or IsAddressOf(Path.Parent) then Exit(False);
  Call:= CallOfArgument(Path);
  if Call.IsNull then Exit(True);
  Callee:= CalleeName(Call);
  Result:= (not Callee.IsNull) and MatchStr(Lower(Callee), READ_CALLS);
end;

procedure TFlowRun.AddResultReads(const ANode: TTSNode; AList: TList<TTSNode>);
var
  I: Integer;
begin
  if MatchStr(ANode.NodeType, ['defProc', 'lambda', 'type', 'typeref']) then Exit;
  if (ANode.NodeType = 'identifier') and (Lower(ANode) = RESULT_NAME) and (not IsMemberName(ANode)) and IsResultRead(ANode) then AList.Add(ANode);
  for I:= 0 to ANode.NamedChildCount - 1 do AddResultReads(ANode.NamedChild(I), AList);
end;

function TFlowRun.ResultReads(const ANode: TTSNode): TArray<TTSNode>;
var
  List: TList<TTSNode>;
begin
  List:= TList<TTSNode>.Create;
  try
    AddResultReads(ANode, List);
    Result:= List.ToArray;
  finally
    List.Free;
  end;
end;

{ The first statement of the body that names Result sets it: no graph needed. }
function TFlowRun.SetAtOnce(const ABody: TTSNode): Boolean;
var
  I: Integer;
  Node: TTSNode;
  Sites: TList<TTSNode>;
begin
  Result:= False;
  Sites := TList<TTSNode>.Create;
  try
    I:= 0;
    while (Sites.Count = 0) and (I < ABody.NamedChildCount) do
    begin
      Node:= ABody.NamedChild(I);
      AddUses(Node, RESULT_NAME, FSrc, Sites);
      Result:= (Sites.Count = 1) and (Node.NodeType = 'assignment') and (Node.ChildByField('lhs') = Sites[0]);
      Inc(I);
    end;
  finally
    Sites.Free;
  end;
end;

{ ANode sets the whole Result to something that does not come from Result itself, or hands it to a routine that can. }
function TFlowRun.IsFreshSet(const ANode: TTSNode): Boolean;
var
  Path, Call: TTSNode;
begin
  Path:= PathOf(ANode);
  if IsAssignTarget(Path) then Exit((Path = ANode) and (Length(ResultReads(Path.Parent)) = 0));
  if (Lower(ANode) <> RESULT_NAME) or IsResultRead(ANode) then Exit(False);
  Call  := CallOfArgument(Path);
  Result:= Call.IsNull or (Length(ResultReads(Call)) = 0);   // SetLength(Result, Length(Result) + 1) keeps what is there
end;

{ The fresh sets that can come before ARead: earlier in the text, or in a loop around both. }
function TFlowRun.FreshSets(const ARoutine, ARead: TTSNode): TArray<TTSNode>;
var
  List: TList<TTSNode>;
  Node, Up: TTSNode;
  Loop: Cardinal;   // end of the outermost loop around ARead; 0 = none
begin
  Result:= nil;
  Loop  := 0;
  Up    := ARead.Parent;
  while not (Up.IsNull or (Up = ARoutine)) do
  begin
    if MatchStr(Up.NodeType, LOOP_NODES) then Loop:= Up.EndByte;
    Up:= Up.Parent;
  end;
  List:= TList<TTSNode>.Create;
  try
    AddUses(ARoutine.ChildByField('body'), RESULT_NAME, FSrc, List);
    AddUses(ARoutine.ChildByField('body'), LastName(Lower(Header(ARoutine).ChildByField('name'))), FSrc, List);
    for Node in List do
      if ((Node.StartByte < ARead.StartByte) or (Node.StartByte < Loop)) and IsFreshSet(Node) then Result:= Result + [Node];
  finally
    List.Free;
  end;
end;

{ AChild of AParent stands behind a child of the kind AKind. }
function IsBehind(const AParent, AChild: TTSNode; const AKind: string): Boolean;
var
  I: Integer;
begin
  Result:= False;
  for I:= 0 to AParent.NamedChildCount - 1 do
    if (AParent.NamedChild(I).NodeType = AKind) and (AParent.NamedChild(I).EndByte <= AChild.StartByte) then Exit(True);
end;

{ Some entries of the routine pass ANode by: it is not evaluated whenever control comes to its outermost statement. }
class function TFlowRun.IsConditional(const ARoutine, ANode: TTSNode): Boolean;
var
  Child, Up: TTSNode;
begin
  Result:= False;
  Child := ANode;
  Up    := Child.Parent;
  while not (Result or Up.IsNull or (Up = ARoutine)) do
  begin
    if MatchStr(Up.NodeType, IF_NODES) then Result:= IsBehind(Up, Child, 'kThen')
    else if Up.NodeType = 'while' then Result:= Up.ChildByField('condition').StartByte <> Child.StartByte
    else if MatchStr(Up.NodeType, COUNTED_LOOPS) or MatchStr(Up.NodeType, ROUTINE_NODES) then Result:= True
    else if Up.NodeType = 'case' then Result:= IsBehind(Up, Child, 'kOf')
    else if Up.NodeType = 'try' then Result:= IsBehind(Up, Child, 'kExcept')
    else if (Up.NodeType = 'exprBinary') and HasChild(Up, SHORT_CIRCUITS) then Result:= Up.ChildByField('rhs') = Child;
    Child:= Up;
    Up   := Child.Parent;
  end;
end;

{ A label of ACase names a value of an enumeration, or True / False: the branches can be all the values there are. }
function TFlowRun.HasEnumLabels(const ACase: TTSNode): Boolean;

  function IsEnumValue(const AName: string): Boolean;
  var
    Decl  : TTSNode;
    Store : ISymbolStore;
    Symbol: TSymbol;
  begin
    Result:= False;
    for Decl in FTypes.Values do
      if HasNode(Decl, ['declEnum']) and TRegEx.IsMatch(Text(Decl), '\b' + TRegEx.Escape(AName) + '\b', [roIgnoreCase]) then Exit(True);
    for Store in [FCtx.Store, FCtx.LibStore] do
      if Store <> nil then
        for Symbol in InSight(Store, FCtx.FileId, AName) do
          if Symbol.Kind = skEnumValue then Exit(True);
  end;

  function NamesValue(const ANode: TTSNode): Boolean;
  var
    I: Integer;
  begin
    Result:= MatchStr(Lower(ANode), ['true', 'false']) or ((ANode.NodeType = 'identifier') and IsEnumValue(Text(ANode)));
    I     := 0;
    while (not Result) and (I < ANode.NamedChildCount) do
    begin
      Result:= NamesValue(ANode.NamedChild(I));
      Inc(I);
    end;
  end;

var
  I, J: Integer;
  Arm, Body: TTSNode;
begin
  Result:= False;
  for I:= 0 to ACase.NamedChildCount - 1 do
  begin
    Arm:= ACase.NamedChild(I);
    if Arm.NodeType <> 'caseCase' then Continue;
    Body:= Arm.ChildByField('body');
    for J:= 0 to Arm.NamedChildCount - 1 do
      if (Body.IsNull or (Arm.NamedChild(J).EndByte <= Body.StartByte)) and NamesValue(Arm.NamedChild(J)) then Exit(True);
  end;
end;

{ Nothing says that a path passes a set inside ANode by: a loop, a try with a handler, a case over an enumeration. }
function TFlowRun.IsBlind(const ANode: TTSNode): Boolean;
begin
  if ANode.NodeType = 'try' then Exit(HasChild(ANode, ['kExcept']));
  if ANode.NodeType = 'case' then Exit(HasEnumLabels(ANode));
  Result:= MatchStr(ANode.NodeType, LOOP_NODES) or MatchStr(ANode.NodeType, ROUTINE_NODES);
end;

{ The outermost if or case ASet stands in. False when there is none, or a node that is blind. }
function TFlowRun.BranchOf(const ARoutine, ASet: TTSNode; out ABranch: TTSNode): Boolean;
var
  Up: TTSNode;
begin
  ABranch:= Default(TTSNode);
  Up     := ASet.Parent;
  while not (Up.IsNull or (Up = ARoutine)) do
  begin
    if IsBlind(Up) then Exit(False);
    if MatchStr(Up.NodeType, IF_NODES) or (Up.NodeType = 'case') then ABranch:= Up;
    Up:= Up.Parent;
  end;
  Result:= not ABranch.IsNull;
end;

{ All of ASets stand in one if (on one side of its else) or one case before ARead. }
function TFlowRun.OneBranch(const ARoutine, ARead: TTSNode; const ASets: TArray<TTSNode>): Boolean;
var
  Node, Branch, First: TTSNode;
  InElse: Boolean;
begin
  First := Default(TTSNode);
  InElse:= False;
  for Node in ASets do
  begin
    if not BranchOf(ARoutine, Node, Branch) then Exit(False);
    if First.IsNull then
    begin
      First := Branch;
      InElse:= IsBehind(First, Node, 'kElse');
    end;
    if (Branch.StartByte <> First.StartByte) or ((First.NodeType <> 'case') and (IsBehind(First, Node, 'kElse') <> InElse)) then Exit(False);
  end;
  Result:= First.IsNull or (First.EndByte <= ARead.StartByte);
end;

{ Something before AByte can leave the routine. }
function TFlowRun.LeavesBefore(const ANode: TTSNode; AByte: UInt32): Boolean;
var
  I: Integer;
begin
  if (ANode.StartByte >= AByte) or MatchStr(ANode.NodeType, ROUTINE_NODES) then Exit(False);
  Result:= (ANode.NodeType = 'raise') or ((ANode.NamedChildCount = 0) and MatchStr(Lower(ANode), LEAVE_NAMES));
  I     := 0;
  while (not Result) and (I < ANode.NamedChildCount) do
  begin
    Result:= LeavesBefore(ANode.NamedChild(I), AByte);
    Inc(I);
  end;
end;

{ ARead, which a set can precede, is certainly reached without one: no fresh set can come before it at all, or ARead is
  evaluated on every run and one if or case before it holds all of them. A read under a condition of its own can go with the set. }
function TFlowRun.ReachedUnset(const ARoutine, ARead: TTSNode): Boolean;
var
  Sets, Before: TArray<TTSNode>;
  Node: TTSNode;
begin
  Sets:= FreshSets(ARoutine, ARead);
  if Length(Sets) = 0 then Exit(True);
  if IsConditional(ARoutine, ARead) then Exit(False);
  Before:= nil;
  for Node in Sets do
    if Node.StartByte < ARead.StartByte then Before:= Before + [Node];
  Result:= (Length(Before) = 0) or
    (OneBranch(ARoutine, ARead, Before) and (not LeavesBefore(ARoutine.ChildByField('body'), ARead.StartByte)));
end;

{ ---- routines that never return ---- }

{ The routine a call statement names, lower case; '' for a call through an object or a unit that is not the RTL's. }
function TFlowRun.CalledName(const AStatement: TTSNode): string;
var
  Node: TTSNode;
begin
  Node:= AStatement;
  if (Node.NodeType = 'statement') and (Node.NamedChildCount > 0) then Node:= Node.NamedChild(0);
  if Node.NodeType = 'exprCall' then Node:= Node.ChildByField('entity');
  Result:= '';
  if Node.IsNull then Exit;
  if Node.NodeType = 'identifier' then Result:= Lower(Node)
  else if (Node.NodeType = 'exprDot') and MatchStr(Flat(Node.ChildByField('lhs')), OWN_PREFIXES) then Result:= Lower(Node.ChildByField('rhs'));
end;

{ Every routine of the index that the name can mean here carries the noreturn directive. }
function TFlowRun.IndexedNeverReturns(const AName: string): Boolean;
var
  Symbol: TSymbol;
begin
  Result:= False;
  if FCtx.Store = nil then Exit;
  for Symbol in NamedInReach(FCtx.Store, FCtx.FileId, AName) do
  begin
    if Symbol.Kind not in [skProcedure, skFunction, skMethod] then Continue;
    Result:= MatchText(NO_RETURN_DIRECTIVE, SplitString(Symbol.Directives, ' '));
    if not Result then Exit;
  end;
end;

{ Every way through the body ends in a raise, Halt, Abort or a routine that never returns. }
function TFlowRun.BodyNeverReturns(const ARoutine: TTSNode): Boolean;
var
  Cfg : TCfg;
  Seen: TList<Integer>;
  I, Next: Integer;
begin
  Cfg := TCfgBuilder.Build(ARoutine, FSrc, True);
  Seen:= TList<Integer>.Create;
  try
    if Cfg.Skipped or (Cfg.Blocks.Count = 0) then Exit(False);
    CutRaising(Cfg);
    Seen.Add(Cfg.EntryIdx);
    I:= 0;
    while I < Seen.Count do
    begin
      for Next in Cfg.Blocks[Seen[I]].Succ do
        if Next = Cfg.ExitIdx then
        begin
          if not Cfg.Blocks[Seen[I]].NoReturn then Exit(False);
        end
        else if not Seen.Contains(Next) then Seen.Add(Next);
      Inc(I);
    end;
    Result:= True;
  finally
    Seen.Free;
    Cfg.Free;
  end;
end;

{ A call of AName never comes back: the routines of that name in this unit, else the RTL's, else the index's. }
function TFlowRun.NeverReturns(const AName: string): Boolean;
var
  Routine: TTSNode;
  Found  : Boolean;
begin
  if AName = '' then Exit(False);
  if FNoReturn.TryGetValue(AName, Result) then Exit;
  FNoReturn.Add(AName, False);   // a routine that calls itself
  Found := False;
  Result:= True;
  for Routine in FRoutines do
    if Result and (LastName(Lower(Header(Routine).ChildByField('name'))) = AName) then
    begin
      Found := True;
      Result:= BodyNeverReturns(Routine);
    end;
  if not Found then Result:= MatchStr(AName, RAISE_CALLS) or IndexedNeverReturns(AName);
  FNoReturn[AName]:= Result;
end;

{ Nothing follows a call that never comes back. }
procedure TFlowRun.CutRaising(ACfg: TCfg);
var
  Block: TCfgBlock;
  I    : Integer;
begin
  for Block in ACfg.Blocks do
    for I:= 0 to Block.Items.Count - 1 do
      if MatchStr(Block.Items[I].Node.NodeType, CALL_STATEMENTS) and NeverReturns(CalledName(Block.Items[I].Node)) then
      begin
        Block.Succ.Clear;
        Block.Items.Count:= I + 1;
        Break;
      end;
  ACfg.ComputePreds;
end;

{ ---- managed-result-read-first: the routine ---- }
{ The same item fills Result before it reads it: Fill(Result) and (Result <> ''). }
function TFlowRun.FilledEarlier(const AItem, ARead: TTSNode): Boolean;
var
  List: TList<TTSNode>;
  Node: TTSNode;
begin
  Result:= False;
  List  := TList<TTSNode>.Create;
  try
    AddUses(AItem, RESULT_NAME, FSrc, List);
    for Node in List do
      if (Node.StartByte < ARead.StartByte) and (not IsResultRead(Node)) and (not IsAssignTarget(PathOf(Node))) then
        Result:= CallOfArgument(PathOf(Node)).IsNull or (CallOfArgument(PathOf(Node)).EndByte <= ARead.StartByte);
  finally
    List.Free;
  end;
end;

procedure TFlowRun.CheckResult(const ARoutine: TTSNode);
var
  Cfg  : TCfg;
  Vars : TRoutineVarTable;
  StateIn, StateOut: TArray<TDefAsgnVal>;
  Item : TCfgItem;
  State: TDefAsgnVal;
  First: TTSNode;
  Slot : Integer;
  May  : Boolean;

  { What Item does on top of State: the transfer of a block of that single item. }
  procedure Step;
  var
    One: TCfgBlock;
    Lone: IDataFlowAnalysis<TDefAsgnVal>;
  begin
    One:= TCfgBlock.Create(0);
    try
      One.Items.Add(Item);
      Lone := TDefiniteAssignment.Create(Vars, FSrc);
      State:= Lone.Transfer(One, State);
    finally
      One.Free;
    end;
  end;

  { The first statement of the body. }
  function FirstStatement(const AStmt: TTSNode): Boolean;
  var
    LBody, LFirst: TTSNode;
  begin
    LBody:= ARoutine.ChildByField('body');
    Result:= False;
    if LBody.IsNull then Exit;
    for var K: Integer:= 0 to LBody.NamedChildCount - 1 do
    begin
      LFirst:= LBody.NamedChild(K);
      if MatchStr(LFirst.NodeType, ['kBegin', 'comment']) then Continue;
      while (LFirst.NodeType = 'statement') and (LFirst.NamedChildCount = 1) do LFirst:= LFirst.NamedChild(0);
      Exit((LFirst.StartByte = AStmt.StartByte) and (LFirst.EndByte = AStmt.EndByte));
    end;
  end;

  { Result := Result + ... as the first statement of a string function: it builds the value from the empty string (FPFIX25-2). }
  function StringAccumulates(const ANode: TTSNode): Boolean;
  var
    Up: TTSNode;
  begin
    Result:= False;
    if not MatchText(Flat(Header(ARoutine).ChildByField('type')), ['string', 'unicodestring', 'ansistring', 'widestring']) then Exit;
    Up:= ANode.Parent;
    while (not Up.IsNull) and (Up.NodeType <> 'assignment') and MatchStr(Up.NodeType, ['exprBinary', 'exprParens', 'exprCall', 'exprArgs', 'exprDot', 'exprSubscript']) do Up:= Up.Parent;
    Result:= (not Up.IsNull) and (Up.NodeType = 'assignment') and SameText(Flat(Up.ChildByField('lhs')), RESULT_NAME) and FirstStatement(Up);
  end;

  procedure Judge;
  var
    Node: TTSNode;
  begin
    for Node in ResultReads(Item.Node) do
    begin
      if (not First.IsNull) and (First.StartByte <= Node.StartByte) then Continue;
      if StringAccumulates(Node) then Continue;
      if FilledEarlier(Item.Node, Node) or (State.May[Slot] and (not ReachedUnset(ARoutine, Node))) then Continue;
      First:= Node;
      May  := State.May[Slot];
    end;
  end;

  procedure JudgeAll;
  var
    Block: TCfgBlock;
  begin
    First:= Default(TTSNode);
    May  := False;
    if not TDataFlowSolver<TDefAsgnVal>.Solve(Cfg, TDefiniteAssignment.Create(Vars, FSrc), StateIn, StateOut) then Exit;
    for Block in Cfg.Blocks do
    begin
      State:= StateIn[Block.Index];
      for var LItem in Block.Items do
      begin
        if State.Must[Slot] then Break;
        Item:= LItem;
        if not Item.Opaque then Judge;
        Step;
      end;
    end;
  end;

begin
  Cfg := TCfgBuilder.Build(ARoutine, FSrc, True);
  Vars:= TRoutineVarTable.Build(ARoutine, FSrc, True);
  try
    Slot:= Vars.IndexOf(RESULT_NAME);
    if Cfg.Skipped or (Slot < 0) or Vars.Get(Slot).Captured or (Vars.Get(Slot).Kind <> vkResult) then Exit;
    JudgeAll;
    if First.IsNull then Exit;
    { only a candidate pays for the question which calls never come back }
    CutRaising(Cfg);
    JudgeAll;
    if First.IsNull then Exit;
    Emit(RULE_RESULT_FIRST, SEVERITY_WARNING, Format('Result (%s) is read before it is set%s: it is the caller''s variable and can hold an old value',
      [Text(Header(ARoutine).ChildByField('type')), if May then ' on every path' else '']), First);
  finally
    Vars.Free;
    Cfg.Free;
  end;
end;

procedure TFlowRun.CheckResults;
var
  Routine, Return, Body: TTSNode;
begin
  for Routine in FRoutines do
  begin
    Return:= Header(Routine).ChildByField('type');
    Body  := Routine.ChildByField('body');
    if Return.IsNull or Body.IsNull or (Body.NodeType <> 'block') then Continue;
    if SetAtOnce(Body) or (Length(ResultReads(Body)) = 0) or (not ManagedText(Flat(Return), 0)) then Continue;
    CheckResult(Routine);
  end;
end;

{ ---- same-variable-two-var-params ---- }

function SiteKey(ALine, ACol: Integer): string;
begin
  Result:= Format('%d:%d', [ALine, ACol]);
end;

{ The certain call edges of the file, read once. }
procedure TFlowRun.LoadEdges;
var
  Query: TFDQuery;
begin
  if FEdges <> nil then Exit;
  FEdges:= TDictionary<string, Int64>.Create;
  if (FCtx.Store is not TSQLiteSymbolStore) or (FCtx.FileId = 0) then Exit;
  Query:= TFDQuery.Create(nil);
  try
    Query.Connection:= (FCtx.Store as TSQLiteSymbolStore).GetConnection;
    Query.SQL.Text  := 'SELECT r.start_line, r.start_col, e.target_symbol_id FROM refs r JOIN call_edges e ON e.ref_id = r.id ' +
      'AND e.confidence = ''certain'' WHERE r.file_id = :f AND e.target_symbol_id IS NOT NULL AND ' + CallsOnlyEdgeSql('e', (FCtx.Store as TSQLiteSymbolStore).HasCallEdgeKind); { 1.68: calls only }
    Query.ParamByName('f').AsLargeInt:= FCtx.FileId;
    Query.Open;
    while not Query.Eof do
    begin
      FEdges.AddOrSetValue(SiteKey(Query.Fields[0].AsInteger, Query.Fields[1].AsInteger), Query.Fields[2].AsLargeInt);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ The parameters of the exact callee; Known = False when the index does not name it or the call has more arguments. }
function TFlowRun.CalleeParams(const ACall: TTSNode): TV154ParamList;
var
  Name: TTSNode;
  Id  : Int64;
begin
  Result:= Default(TV154ParamList);
  LoadEdges;
  Name:= CalleeName(ACall);
  if Name.IsNull or not FEdges.TryGetValue(SiteKey(Integer(Name.StartPoint.Row) + 1, TAstParseCache.CharCol(FCtx.Path, Name.StartPoint)), Id) then Exit;
  if not FParams.TryGetValue(Id, Result) then
  begin
    Result:= V154RoutineParams(FCtx.Store, FCtx.Store.GetSymbolById(Id));
    FParams.Add(Id, Result);
  end;
  if Length(CallArguments(ACall)) > Length(Result.Params) then Result:= Default(TV154ParamList);
end;

{ One of the two can change or clear the variable while the other still stands for it. }
function TFlowRun.Conflict(const A, B: TV154Param): Boolean;

  function Clears(const AOut, AOther: TV154Param): Boolean;
  begin
    Result:= (AOut.Mode = pmOut) and (AOther.Mode = pmConst) and ManagedText(FlatText(AOut.TypeText), 0);
  end;

begin
  if A.IsUntyped or B.IsUntyped then Exit(False);
  Result:= (A.ByReference and B.ByReference) or Clears(A, B) or Clears(B, A);
end;

{ The variable an argument names, '' when it is something else. }
function TFlowRun.VariableText(const AArg: TTSNode): string;
const
  OMITTED_ARG = 'EmptyParam';
begin
  Result:= '';
  if (not MatchStr(AArg.NodeType, ['identifier', 'exprDot', 'exprSubscript'])) or HasNode(AArg, ['exprCall', 'lambda']) then Exit;
  Result:= Flat(AArg);
  if StartsStr(SELF_PREFIX, Result) then Delete(Result, 1, Length(SELF_PREFIX));
  { stands for an argument that is left out, one for every place }
  if SameText(Result, OMITTED_ARG) or EndsText('.' + OMITTED_ARG, Result) then Result:= '';
end;

procedure TFlowRun.CheckCallArgs(const ACall: TTSNode);
var
  Args : TArray<TTSNode>;
  Names: TArray<string>;
  Params: TV154ParamList;
  I, J : Integer;
begin
  Args := CallArguments(ACall);
  Names:= nil;
  if Length(Args) < 2 then Exit;
  for I:= 0 to High(Args) do Names:= Names + [VariableText(Args[I])];
  for I:= 1 to High(Args) do
    for J:= 0 to I - 1 do
    begin
      if (Names[I] = '') or (Names[I] <> Names[J]) then Continue;
      Params:= CalleeParams(ACall);
      if not Params.Known then Exit;
      if not Conflict(Params.Params[J], Params.Params[I]) then Continue;
      Emit(RULE_SAME_VAR, SEVERITY_WARNING, Format('%s is passed to both "%s" and "%s" of %s: a write through one changes the other', [Text(Args[I]),
        Params.Params[J].Name, Params.Params[I].Name, Text(CalleeName(ACall))]), Args[I]);
      Exit;
    end;
end;

procedure TFlowRun.CheckArguments;
var
  Call: TTSNode;
begin
  if (FCtx.Store is not TSQLiteSymbolStore) or (FCtx.FileId = 0) then Exit;
  for Call in FCalls do CheckCallArgs(Call);
end;

{ ---- address-of-nested-routine ---- }

{ The routine that contains the nested routine AName visible at ANode; null when the name means something else. }
function TFlowRun.NestedOwner(const ANode: TTSNode; const AName: string): TTSNode;
var
  I: Integer;
  Decl, Child: TTSNode;
begin
  Result:= Enclosing(ANode);
  while not Result.IsNull do
  begin
    if Declares(Result, AName, FSrc, Decl) then Exit(Default(TTSNode));
    for I:= 0 to Result.NamedChildCount - 1 do
    begin
      Child:= Result.NamedChild(I);
      if (Child.NodeType = 'defProc') and (Lower(Header(Child).ChildByField('name')) = AName) then Exit;
    end;
    Result:= Enclosing(Result);
  end;
end;

{ The address AExpr is handed to a routine of the unit that calls it from asm, with the frame pushed by hand (Vcl.Menus.IterateMenus). }
function TFlowRun.ThroughAsm(const AExpr: TTSNode): Boolean;
var
  Call, Routine: TTSNode;
  Name: string;
begin
  Result:= False;
  Call  := CallOfArgument(AExpr);
  if Call.IsNull then Exit;
  Name:= Lower(Call.ChildByField('entity'));
  for Routine in FRoutines do
    if (LastName(Lower(Header(Routine).ChildByField('name'))) = Name) and HasNode(Routine, ASM_NODES) then Exit(True);
end;

procedure TFlowRun.CheckNestedAddresses;
var
  Node, Name, Owner: TTSNode;
  Sites: TList<TTSNode>;   // the address expressions: @X, Addr(X)
  OwnerName: string;
begin
  Sites:= TList<TTSNode>.Create;
  try
    for Node in FAddresses do
      if IsAddressOf(Node) then Sites.Add(Node);
    for Node in FCalls do
      if (Lower(Node.ChildByField('entity')) = 'addr') and (Length(CallArguments(Node)) = 1) then Sites.Add(Node);
    for Node in Sites do
    begin
      Name:= if Node.NodeType = 'exprCall' then CallArguments(Node)[0] else Node.NamedChild(Node.NamedChildCount - 1);
      if (Name.NodeType <> 'identifier') or ThroughAsm(Node) then Continue;
      Owner:= NestedOwner(Name, Lower(Name));
      if Owner.IsNull then Continue;
      OwnerName:= if Header(Owner).IsNull then 'the anonymous method' else Text(Header(Owner).ChildByField('name'));
      Emit(RULE_NESTED_ADDR, SEVERITY_WARNING, Format('Address of the nested routine %s: a call through the pointer lacks the hidden frame of %s ' +
        '(Win64 shifts the arguments; reading an outer local fails)', [Text(Name), OwnerName]), Name);
    end;
  finally
    Sites.Free;
  end;
end;

{ ---- what the index knows of a routine ---- }

function TFlowRun.RoutineSymbol(const ARoutine: TTSNode; out ASymbol: TSymbol): Boolean;
begin
  ASymbol:= Default(TSymbol);
  if (FCtx.Store is not TSQLiteSymbolStore) or (FCtx.FileId = 0) then Exit(False);
  ASymbol:= FCtx.Store.FindEnclosingRoutineByImpl(FCtx.FileId, Integer(ARoutine.StartPoint.Row) + 1);
  Result := (ASymbol.Id > 0) and SameText(LastName(Lower(Header(ARoutine).ChildByField('name'))), ASymbol.Name);
end;

function TFlowRun.HasRows(const ASql, AName: string): Boolean;
var
  Query: TFDQuery;
begin
  Query:= TFDQuery.Create(nil);
  try
    Query.Connection:= (FCtx.Store as TSQLiteSymbolStore).GetConnection;
    Query.SQL.Text  := ASql;
    BindText(Query.ParamByName('n'), AName);
    Query.Open;
    Result:= not Query.Eof;
  finally
    Query.Free;
  end;
end;

{ Some descendant of the class lists an interface: it may take the method for one of that interface. }
function TFlowRun.HeirHasInterfaces(AClassId: Int64): Boolean;
begin
  Result:= False;
  for var Heir: string in FCtx.Store.FindDescendantNames(FCtx.Store.GetSymbolById(AClassId).Name) do
    for var Symbol: TSymbol in FCtx.Store.FindSymbolsByNameOfKinds(Heir, [skClass]) do
      if Symbol.Heritage.Contains(',') then Exit(True);
end;

{ A method a form file, an interface or a class with interfaces may dictate. 2.9: a method of that name in an interface that
  has nothing to do with the class dictates nothing. }
function TFlowRun.MethodFixed(const ASymbol: TSymbol): Boolean;
begin
  if (ASymbol.Kind <> skMethod) or (not MatchStr(Trim(ASymbol.Modifiers), CODE_VISIBILITY)) then Exit(True);
  Result:= FCtx.Store.GetSymbolById(ASymbol.ParentId).Heritage.Contains(',') or
    (HasRows('SELECT 1 FROM symbols m JOIN symbols i ON i.id = m.parent_id AND i.kind = ''interface'' WHERE m.name = :n COLLATE NOCASE LIMIT 1', ASymbol.Name)
      and HeirHasInterfaces(ASymbol.ParentId));
end;

{ Somebody else dictates the signature: a directive, an event, an interface, or the routine is used as a value. }
function TFlowRun.SignatureFixed(const ASymbol: TSymbol): Boolean;
var
  Directive: string;
begin
  Result:= True;
  if ASymbol.IsVirtual or FlatText(ASymbol.Signature).Contains(EVENT_PARAM) then Exit;
  for Directive in SplitString(ASymbol.Directives, ' ') do
    if MatchStr(Directive, FIXED_DIRECTIVES) then Exit;
  if (ASymbol.Kind not in [skProcedure, skFunction]) and MethodFixed(ASymbol) then Exit;
  Result:= HasRows('SELECT 1 FROM refs r WHERE r.name_text = :n COLLATE NOCASE AND r.kind <> ''call'' ' +
    'AND NOT EXISTS (SELECT 1 FROM call_edges e WHERE e.ref_id = r.id AND ' + CallsOnlyEdgeSql('e', (FCtx.Store as TSQLiteSymbolStore).HasCallEdgeKind) + ') LIMIT 1', ASymbol.Name); { 1.68: an ADDRESS edge proves the value use }
end;

{ ---- var-param-never-written ---- }

{ The callee, or the index, only reads the argument APath. }
function TFlowRun.ArgumentOnlyRead(const APath, AArgs: TTSNode): Boolean;
var
  Call : TTSNode;
  Args : TArray<TTSNode>;
  Params: TV154ParamList;
  I    : Integer;
begin
  Call:= AArgs.Parent;
  if Call.NodeType <> 'exprCall' then Exit(Call.NodeType = 'exprSubscript');
  var Callee:= Lower(Call.ChildByField('entity'));
  if MatchStr(Callee, READ_CALLS) then Exit(True);
  if MatchStr(LastName(Callee), ['freeandnil']) then Exit(False); { declared const [ref], and it sets the variable to nil }
  Params:= CalleeParams(Call);
  Result:= False;
  if not Params.Known then Exit;
  Args:= CallArguments(Call);
  for I:= 0 to High(Args) do
    if Args[I] = APath then Result:= (Params.ModeAt(I) in [pmValue, pmConst]) and (not Params.Params[I].IsUntyped);
end;

{ Naming AName of AType cannot change the variable: a class reference, or a field of a record (a method could change it). }
function TFlowRun.MemberOnlyRead(const AName, AType: string): Boolean;
var
  Symbol: TSymbol;
begin
  case CategoryInReach(FCtx.Store, AType, FCtx.FileId) of
    tcClass, tcInterface: Result:= True;
    tcRecord:
      begin
        Symbol:= ClassInReach(FCtx.Store, AType, FCtx.FileId);
        Result:= (Symbol.Id > 0) and (FCtx.Store.FindChildSymbolByName(Symbol.Id, AName).Kind = skField);
      end;
  else
    Result:= False;
  end;
end;

function TFlowRun.UseOnlyReads(const AUse: TTSNode; const AType: string): Boolean;
var
  Path, Up: TTSNode;
begin
  Path:= PathOf(AUse);
  Up  := Path.Parent;
  if IsAssignTarget(Path) or IsAddressOf(Up) or MatchStr(Up.NodeType, ['with', 'inherited', 'exprParens']) then Exit(False);
  if (Up.NodeType = 'foreach') and (Up.ChildByField('iterable') = Path) then Exit(False);
  { C.Sb.Append(..): a call on a member of a member runs on whatever reference the field holds and may change it (FPFIX25-2) }
  if (Up.NodeType = 'exprCall') and (Up.ChildByField('entity') = Path) and (Path.NodeType = 'exprDot')
     and (Path.NamedChildCount > 0) and (Path.NamedChild(0).NodeType = 'exprDot') then Exit(False);
  if (AUse.Parent.NodeType = 'exprDot') and (not MemberOnlyRead(Text(AUse.Parent.ChildByField('rhs')), AType)) then Exit(False);
  Result:= (Up.NodeType <> 'exprArgs') or ArgumentOnlyRead(Path, Up);
end;

{ 2.8 PREC28-B: while Value <> Expected do ..: another thread or an event changes the variable, a copy of it would never. }
function WatchedInLoop(const AUse: TTSNode): Boolean;
begin
  Result:= False;
  if AUse.Parent.NodeType = 'exprDot' then Exit;
  var Below: TTSNode:= AUse;
  var Up: TTSNode:= AUse.Parent;
  while (not Up.IsNull) and (Up.NodeType <> 'defProc') do
  begin
    if (Up.NodeType = 'while') or (Up.NodeType = 'repeat') then Exit(Up.ChildByField('condition') = Below);
    Below:= Up;
    Up:= Up.Parent;
  end;
end;

procedure TFlowRun.CheckVarParam(const ARoutine, AName: TTSNode; const AType: string);
var
  List: TList<TTSNode>;
  Use : TTSNode;
  Symbol: TSymbol;
  Params: TV154ParamList;
  Index : Integer;
begin
  { 2.12: the compiler prescribes the var of class operator Initialize / Finalize / Assign }
  if TRegEx.IsMatch(Text(ARoutine), '^\s*class\s+operator\b', [roIgnoreCase]) then Exit;
  List:= TList<TTSNode>.Create;
  try
    AddUses(ARoutine, Text(AName), FSrc, List);
    if List.Count = 0 then Exit;
    for Use in List do
      if not UseOnlyReads(Use, AType) or WatchedInLoop(Use) then Exit;
  finally
    List.Free;
  end;
  if not RoutineSymbol(ARoutine, Symbol) then Exit;
  Params:= V154RoutineParams(FCtx.Store, Symbol);
  Index := Params.IndexOf(Text(AName));
  if (Index < 0) or (Params.Params[Index].Mutated = vmListed) or SignatureFixed(Symbol) then Exit;
  Emit(RULE_VAR_UNWRITTEN, SEVERITY_HINT, Format('The var parameter "%s" of %s is never written: pass it by value or const',
    [Text(AName), Symbol.Name]), AName);
end;

procedure TFlowRun.CheckVarParams;
var
  Routine, Arg, Name: TTSNode;
begin
  if (FCtx.Store is not TSQLiteSymbolStore) or (FCtx.FileId = 0) then Exit;
  for Routine in FRoutines do
    for Arg in Arguments(Routine) do
    begin
      if Arg.ChildByField('type').IsNull or (not HasChild(Arg, ['kVar'])) or HasNode(Routine, ASM_NODES) then Continue;
      if MatchStr(Lower(Arg.ChildByField('type')).Trim, FILE_TYPES) then Continue;
      for Name in DeclaredNames(Arg) do CheckVarParam(Routine, Name, Trim(Text(Arg.ChildByField('type'))));
    end;
end;

{ ---- value-param-assigned ---- }

{ A record type: declared in this unit, else every row of the name in the index / library is a record. A record
  param is a COPY, so a write to one of its fields is as lost to the caller as an assignment to the whole. }
function TFlowRun.RecordType(const AType: string): Boolean;
var
  Decl  : TTSNode;
  Symbol: TSymbol;
  Store : ISymbolStore;
  Name  : string;
begin
  Result:= False;
  Name  := LastName(AType);
  if Name = '' then Exit;
  if FTypes.TryGetValue(Name, Decl) then Exit(HasNode(Decl, ['kRecord']) and (not HasNode(Decl, ['kHelper'])));
  for Store in [FCtx.Store, FCtx.LibStore] do
  begin
    if Store = nil then Continue;
    for Symbol in InSight(Store, FCtx.FileId, Name) do
    begin
      if Symbol.Kind not in [skInterface, skTypeAlias, skClass, skRecord, skEnum, skClassRef] then Continue;
      Result:= Symbol.Kind = skRecord;
      if not Result then Exit;
    end;
    if Result then Exit;
  end;
end;

{ A pointer type spelling: ^T, Pointer, or a P-prefixed type (PDouble, PByte). }
function PointerType(const AType: string): Boolean;
begin
  Result:= (AType <> '') and ((AType[1] = '^') or SameText(AType, 'pointer'));
  if Result or (Length(AType) < 2) then Exit;
  Result:= CharInSet(AType[1], ['P', 'p']) and CharInSet(AType[2], ['A'..'Z']);
end;

{ AUse sets the parameter: assigned, Inc / Dec'd, or -- for a record -- a field of it Inc / Dec'd or handed to a
  var / out parameter. A plain field assignment (R.X := 1) stays silent on purpose: FlowParams.pas ValueField pins it. }
function TFlowRun.SetsParam(const AUse: TTSNode; ARecord: Boolean; APointer: Boolean): Boolean;
var
  Call, Path: TTSNode;
  Args      : TArray<TTSNode>;
  I         : Integer;
begin
  if IsAssignTarget(AUse) then Exit(True);
  Call  := CallOfArgument(AUse);
  { 2.3 PTRWALK23: Inc / Dec walks a by-value pointer parameter by design (ALGLIB) }
  Result:= (not APointer) and (not Call.IsNull) and MatchStr(Lower(Call.ChildByField('entity')), INC_CALLS) and (CallArguments(Call)[0] = AUse);
  if Result or not ARecord then Exit;
  Path:= PathOf(AUse);
  Call:= CallOfArgument(Path);
  if Call.IsNull then Exit;
  Args:= CallArguments(Call);
  if MatchStr(Lower(Call.ChildByField('entity')), INC_CALLS) then Exit((Length(Args) > 0) and (Args[0] = Path));
  for I:= 0 to High(Args) do
    if Args[I] = Path then Exit(CalleeParams(Call).ModeAt(I) in [pmVar, pmOut]);
end;

procedure TFlowRun.CheckValueParam(const ARoutine, AName: TTSNode; ARecord: Boolean; APointer: Boolean);
var
  List: TList<TTSNode>;
  Use : TTSNode;
begin
  List:= TList<TTSNode>.Create;
  try
    AddUses(ARoutine, Text(AName), FSrc, List);
    for Use in List do
    begin
      if (not SetsParam(Use, ARecord, APointer)) or EntryNormalise(ARoutine, Use, FSrc) then Continue;
      Emit(RULE_VALUE_SET, SEVERITY_HINT, Format('The by-value parameter "%s" is used as a local variable: the caller does not see the new value',
        [Text(AName)]), Use);
      Exit;
    end;
  finally
    List.Free;
  end;
end;
procedure TFlowRun.CheckValueParams;
var
  Routine, Arg, Name: TTSNode;
begin
  for Routine in FRoutines do
    for Arg in Arguments(Routine) do
      if not HasChild(Arg, ['kVar', 'kOut', 'kConst', 'kConstref']) then
        for Name in DeclaredNames(Arg) do CheckValueParam(Routine, Name, RecordType(LowerCase(Flat(Arg.ChildByField('type')))), PointerType(Text(Arg.ChildByField('type'))));
end;

{ ---- constant-return ---- }

{ The value ANode makes the function return: Exit(V), Result := V, Name := V; null for any other node. }
function TFlowRun.ReturnedValue(const ANode: TTSNode; const AOwnName: string): TTSNode;
begin
  Result:= Default(TTSNode);
  if ANode.NodeType = 'assignment' then
  begin
    if MatchStr(Lower(ANode.ChildByField('lhs')), [RESULT_NAME, AOwnName]) then Result:= ANode.ChildByField('rhs');
  end
  else if (ANode.NodeType = 'exprCall') and (Lower(ANode.ChildByField('entity')) = 'exit') and (Length(CallArguments(ANode)) = 1) then
    Result:= CallArguments(ANode)[0];
end;

{ Every value the function can return; ABad when one is not a literal, it raises, or Result is used in any other way. }
procedure TFlowRun.AddConstants(const ANode: TTSNode; const AOwnName: string; AValues: TList<string>; var ABad: Boolean);
var
  I: Integer;
  Value: TTSNode;
begin
  Value:= ReturnedValue(ANode, AOwnName);
  if not Value.IsNull then
  begin
    ABad:= ABad or (not MatchStr(Value.NodeType, LITERAL_NODES));
    AValues.Add(if Value.NodeType = 'literalString' then Text(Value) else Flat(Value));
    Exit;
  end;
  if (ANode.NodeType = 'raise') or ((ANode.NodeType = 'identifier') and (Lower(ANode) = RESULT_NAME) and (not IsMemberName(ANode))) then ABad:= True;
  for I:= 0 to ANode.NamedChildCount - 1 do AddConstants(ANode.NamedChild(I), AOwnName, AValues, ABad);
end;

procedure TFlowRun.CheckConstant(const ARoutine: TTSNode);
var
  Values: TList<string>;
  Symbol: TSymbol;
  Name, Value: string;
  Bad   : Boolean;
  I     : Integer;
begin
  Name  := LastName(Lower(Header(ARoutine).ChildByField('name')));
  Bad   := HasNode(ARoutine, ASM_NODES);
  Values:= TList<string>.Create;
  try
    for I:= 0 to ARoutine.NamedChildCount - 1 do
      if ARoutine.NamedChild(I).NodeType <> 'declProc' then AddConstants(ARoutine.NamedChild(I), Name, Values, Bad);
    if Bad or (Values.Count <= 1) then Exit;
    for Value in Values do
      if Value <> Values[0] then Exit;
    if (not RoutineSymbol(ARoutine, Symbol)) or SignatureFixed(Symbol) then Exit;
    Emit(RULE_CONST_RETURN, SEVERITY_HINT, Format('%s returns %s at each of its %d places: a branch does not do what it says, or the function needs no result',
      [Symbol.Name, Values[0], Values.Count]), Header(ARoutine).ChildByField('name'));
  finally
    Values.Free;
  end;
end;

procedure TFlowRun.CheckConstants;
var
  Routine: TTSNode;
begin
  if (FCtx.Store is not TSQLiteSymbolStore) or (FCtx.FileId = 0) then Exit;
  for Routine in FRoutines do
    if (not Header(Routine).ChildByField('type').IsNull) and (not Routine.ChildByField('body').IsNull) and
       (not HasChild(Header(Routine), ['kOperator'])) then
      CheckConstant(Routine);
end;

{ ---- redundant-field-init ---- }

procedure TFlowRun.ReadMembers(const ANode: TTSNode; AInfo: TFlowClass);
var
  I: Integer;
  Child, Name: TTSNode;
begin
  for I:= 0 to ANode.NamedChildCount - 1 do
  begin
    Child:= ANode.NamedChild(I);
    if (Child.NodeType = 'declSection') or ((Child.NodeType = 'declVars') and (not HasChild(Child, ['kClass']))) then ReadMembers(Child, AInfo)
    else if MatchStr(Child.NodeType, ['declField', 'declFieldNoSemi', 'declVar']) then
    begin
      for Name in DeclaredNames(Child) do AInfo.Fields.AddOrSetValue(Lower(Name), Flat(Child.ChildByField('type')));
    end
    else if Child.NodeType = 'declProc' then
    begin
      if Lower(Child.ChildByField('name')) = 'newinstance' then AInfo.OwnMemory:= True;
      if HasNode(Child, ['kOverride', 'kMessage', 'kVirtual', 'kDynamic']) and (not HasChild(Child, ['kConstructor', 'kDestructor'])) then AInfo.Hooked:= True;
    end
    else if (Child.NodeType = 'typeref') and IsInterfaceName(Text(Child)) then AInfo.Hooked:= True;
  end;
end;

{ ADecl is a declType; a nested class is keyed touter.tinner. }
procedure TFlowRun.AddClass(const ADecl: TTSNode);
var
  Body, Outer: TTSNode;
  Info: TFlowClass;
  Name: string;
begin
  Body:= ADecl.ChildByField('type');
  if (not Body.IsNull) and (Body.NodeType = 'type') and (Body.NamedChildCount > 0) then Body:= Body.NamedChild(0);
  if Body.IsNull or (Body.NodeType <> 'declClass') or HasChild(Body, ['kRecord', 'kObject']) then Exit;
  Name := Flat(ADecl.ChildByField('name'));
  Outer:= ADecl.Parent;
  while not Outer.IsNull do
  begin
    if Outer.NodeType = 'declType' then Name:= Flat(Outer.ChildByField('name')) + '.' + Name;
    Outer:= Outer.Parent;
  end;
  Info:= TFlowClass.Create;
  FClasses.AddOrSetValue(WithoutGenerics(Name), Info);
  ReadMembers(Body, Info);
end;

{ A routine of the class other than its constructors and destructor names AField. }
function TFlowRun.NamedElsewhere(const AClass, AField: string): Boolean;
var
  Routine: TTSNode;
  List: TList<TTSNode>;
begin
  List:= TList<TTSNode>.Create;
  try
    for Routine in FRoutines do
      if StartsStr(AClass + '.', WithoutGenerics(Flat(Header(Routine).ChildByField('name')))) and
         (not HasChild(Header(Routine), ['kConstructor', 'kDestructor'])) then
        AddUses(Routine, AField, FSrc, List);
    Result:= List.Count > 0;
  finally
    List.Free;
  end;
end;

{ ANode runs no routine of the class by itself. AOutside = it runs other code, which may call back. }
function TFlowRun.PlainValue(const ANode, ARoutine: TTSNode; var AOutside: Boolean): Boolean;
var
  Arg, Decl: TTSNode;
begin
  if MatchStr(ANode.NodeType, LITERAL_NODES) then Exit(True);
  if ANode.NodeType = 'identifier' then Exit((Lower(ANode) = SELF_NAME) or Declares(ARoutine, Text(ANode), FSrc, Decl));
  AOutside:= True;
  if ANode.NodeType = 'exprDot' then Exit(SameText(Text(ANode.ChildByField('rhs')), 'Create'));
  Result:= (ANode.NodeType = 'exprCall') and PlainValue(ANode.ChildByField('entity'), ARoutine, AOutside);
  if Result then
    for Arg in CallArguments(ANode) do Result:= Result and PlainValue(Arg, ARoutine, AOutside);
end;

{ inherited, inherited Create(plain values) }
function TFlowRun.PlainInherited(const ANode, ARoutine: TTSNode; out AOutside: Boolean): Boolean;
var
  Arg, Call: TTSNode;
begin
  Result  := True;
  AOutside:= True;
  Call    := ANode.NamedChild(0);
  if Call.NodeType = 'exprCall' then
    for Arg in CallArguments(Call) do Result:= Result and PlainValue(Arg, ARoutine, AOutside);
end;

{ Reads the first statements of the constructor, as long as each is an inherited call or a plain assignment. }
procedure TFlowRun.CheckConstructor(const ARoutine: TTSNode);
var
  Info : TFlowClass;
  Body, Node, Target, Value, Decl: TTSNode;
  Name, Field, FieldType: string;
  I    : Integer;
  Plain, Outside, Fresh: Boolean;
  Seen : TArray<string>;
begin
  Name:= WithoutGenerics(Flat(Header(ARoutine).ChildByField('name')));
  Name:= Copy(Name, 1, LastDelimiter('.', Name) - 1);
  Body:= ARoutine.ChildByField('body');
  if Body.IsNull or (not FClasses.TryGetValue(Name, Info)) or Info.OwnMemory then Exit;
  Outside:= False;
  Plain  := True;
  Seen   := nil;
  I      := 0;
  while Plain and (I < Body.NamedChildCount) do
  begin
    Node:= Body.NamedChild(I);
    Inc(I);
    if MatchStr(Node.NodeType, ['kBegin', 'kEnd', 'comment']) then Continue;
    if (Node.NodeType = 'statement') and HasNode(Node, ['inherited']) then
    begin
      Plain:= PlainInherited(Node, ARoutine, Outside);
      Continue;
    end;
    if Node.NodeType <> 'assignment' then Exit;
    Target:= Node.ChildByField('lhs');
    Value := Node.ChildByField('rhs');
    Field := Flat(Target);
    if StartsStr(SELF_PREFIX, Field) then Delete(Field, 1, Length(SELF_PREFIX))
    else if Declares(ARoutine, Field, FSrc, Decl) then Continue;
    if not Info.Fields.TryGetValue(Field, FieldType) then Exit;
    Fresh:= (not MatchStr(Field, Seen)) and not (Outside and (Info.Hooked or (FCtx.DfmPath <> '')) and NamedElsewhere(Name, Field));
    if Fresh and MatchStr(Flat(Value), ZERO_VALUES) and (FieldType <> 'variant') then
      Emit(RULE_FIELD_INIT, SEVERITY_HINT, Format('%s of a new object is already %s: the constructor need not set it', [Text(Target), Text(Value)]), Target);
    Seen := Seen + [Field];
    Plain:= PlainValue(Value, ARoutine, Outside);
  end;
end;

procedure TFlowRun.CheckFieldInits;
var
  Decl, Routine: TTSNode;
begin
  FreeAndNil(FClasses);
  FClasses:= TObjectDictionary<string, TFlowClass>.Create([doOwnsValues]);
  for Decl in FTypes.Values do AddClass(Decl);
  if FClasses.Count = 0 then Exit;
  for Routine in FRoutines do
    if HasChild(Header(Routine), ['kConstructor']) and (not HasChild(Header(Routine), ['kClass'])) then CheckConstructor(Routine);
end;

{ ---- absolute-overlay ---- }

{ The declaration of the parameter or local variable an overlay names; null when it is something else. }
function TFlowRun.TargetDecl(const AOverlay, ATarget: TTSNode): TTSNode;
var
  Routine: TTSNode;
begin
  Result := Default(TTSNode);
  Routine:= Enclosing(AOverlay);
  while (not Routine.IsNull) and (not Declares(Routine, Text(ATarget), FSrc, Result)) do Routine:= Enclosing(Routine);
end;

{ A class type, or a type name nobody knows. AType is flat text, '' = not known. }
function TFlowRun.ClassLike(const AType: string): Boolean;
var
  Decl  : TTSNode;
  Symbol: TSymbol;
  Store : ISymbolStore;
begin
  if MatchStr(AType, PLAIN_TYPES) or MatchStr(AType, MANAGED_TYPES) or TRegEx.IsMatch(AType, '[\[^(]|^(array|set)of') then Exit(False);
  if FTypes.TryGetValue(AType, Decl) then Exit(HasNode(Decl, ['declClass']) and (not HasNode(Decl, ['kRecord', 'kObject'])));
  for Store in [FCtx.Store, FCtx.LibStore] do
  begin
    if Store = nil then Continue;
    for Symbol in InSight(Store, FCtx.FileId, AType) do
      if Symbol.Kind in [skClass, skInterface, skRecord, skEnum, skTypeAlias, skClassRef] then Exit(Symbol.Kind = skClass);
  end;
  Result:= True;
end;

{ An untyped parameter (the overlay is the way to give it a type), or one object reference over another (an unchecked cast, same size). }
function TFlowRun.OverlayExpected(const AOverlay, ATarget: TTSNode): Boolean;
var
  Decl: TTSNode;
begin
  Decl:= TargetDecl(AOverlay, ATarget);
  if (not Decl.IsNull) and (Decl.NodeType = 'declArg') and Decl.ChildByField('type').IsNull then Exit(True);
  if (not Decl.IsNull) and EqualSizeNumeric(Flat(AOverlay.ChildByField('type')), Flat(Decl.ChildByField('type'))) then Exit(True);
  Result:= ClassLike(Flat(AOverlay.ChildByField('type'))) and (Decl.IsNull or ClassLike(Flat(Decl.ChildByField('type'))));
end;

procedure TFlowRun.CheckOverlays;
var
  Overlay, Target, Name: TTSNode;
  I: Integer;
begin
  for Overlay in FOverlays do
  begin
    Target:= Default(TTSNode);
    for I:= 0 to Overlay.NamedChildCount - 2 do
      if Overlay.NamedChild(I).NodeType = 'kAbsolute' then Target:= Overlay.NamedChild(I + 1);
    if Target.IsNull or OverlayExpected(Overlay, Target) then Continue;
    for Name in DeclaredNames(Overlay) do
      Emit(RULE_OVERLAY, SEVERITY_HINT, Format('%s (%s) shares the memory of %s through absolute: no conversion and no size check', [Text(Name),
        Text(Overlay.ChildByField('type')), Text(Target)]), Name);
  end;
end;

end.
