unit DRagLint.Index.IndirectCalls;

/// <summary>1.56 B5 (lane EXT-C2): derives indirect_edges -- "this call through a method pointer /
/// event CAN run that routine" -- the edges the calls stage cannot express, because the callee of
/// `FOnChange(Self)` is a VALUE, not a name.</summary>
/// <remarks>
/// DERIVED from rows the parse and the calls stage already wrote (refs, symbols, member_accesses,
/// call_edges, type_ancestors, unit_uses, dfm_objects, dfm_properties) plus the source line of each
/// binding site. The pass only READS; ISymbolStore.ReplaceIndirectEdges replaces the table with
/// the rows it returns. It is installed through TIndexPassHooks.RegisterIndirectEdges from this
/// unit's initialization and run by TSQLiteSymbolStore.ResolveDispatch after dispatch_edges and
/// classref_args are committed.
///
/// A BINDING is one of
///   `Slot:= Routine` / `Slot:= @Routine`   (field, variable, parameter: IE_KIND_METHOD_POINTER;
///                                           property: IE_KIND_EVENT),
///   `Callee(.., Routine, ..)`               (the slot is the callee's parameter at that position:
///                                           IE_KIND_CALLBACK_ARG),
///   `OnClick = Button1Click` in a .dfm      (IE_KIND_DFM_EVENT; the target is the method of the
///                                           form class, the slot the event property of the
///                                           component's class when that class is in the index),
/// and every binding of a slot is paired with every CALL through that slot (`Slot(..)`): the fact
/// is flow- and instance-INSENSITIVE ("can run", never "does run"). A binding whose slot has no
/// call in this index (a library event such as TButton.OnClick, a slot that is only stored) still
/// yields ONE row with RefId = 0 and CallerId = 0, so "is this routine reachable through a
/// pointer" has an answer.
///
/// A slot COPIED into another slot (`FOnX:= AParam`, `GHook:= FCallback`, a slot handed on as an
/// argument) is followed: the bindings of the source slot also meet the calls through every slot
/// it flows into (transitively, FLOW_MAX_DEPTH hops). via_text and the bind position stay those of
/// the ORIGINAL binding site; the call ref (RefId) names the slot that is finally called.
///
/// Not followed (declined, never guessed): a setter method behind an event property, anonymous
/// methods, `with` scopes, an assignment or argument list that spans more than one line.
/// </remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  DRagLint.Core.Model,  // dl:ok uses-global-census@744f -- the named constants are the whole contract this unit draws; the unit pair travels together
  DRagLint.Core.Interfaces;

type
  /// <summary>Rows written, by kind, and every decline, by reason.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.IndirectCalls.pas) ?, DRagLint.Index.IndirectCalls.CollectIndirectEdges (DRagLint.Index.IndirectCalls.pas) ?, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Run (DRagLint.Index.IndirectCalls.pas)</para>
  /// <para>Used in units: DRagLint.Index.IndirectCalls</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIndirectCounters = record
    /// <summary>indirect_edges rows of kind IE_KIND_METHOD_POINTER.</summary>
    MethodPointer: Integer;
    /// <summary>indirect_edges rows of kind IE_KIND_EVENT.</summary>
    Event        : Integer;
    /// <summary>indirect_edges rows of kind IE_KIND_DFM_EVENT.</summary>
    DfmEvent     : Integer;
    /// <summary>indirect_edges rows of kind IE_KIND_CALLBACK_ARG.</summary>
    CallbackArg  : Integer;
    /// <summary>Binding sites accepted (one site can yield several rows).</summary>
    Binds        : Integer;
    /// <summary>Accepted bindings whose slot is never called in this index (a RefId = 0 row).</summary>
    NoSite       : Integer;
    /// <summary>A routine name on the right-hand side that could be a paren-less CALL: the routine
    /// returns a value, there is no `@`, and the slot's type is not known to be procedural.</summary>
    Unproven     : Integer;
    /// <summary>A site whose left-hand side or argument list could not be read on its line.</summary>
    Unread       : Integer;
    /// <summary>A site in a file changed since it was indexed.</summary>
    Stale        : Integer;
  end;

  /// <summary>Builds the indirect_edges rows of one index in memory.</summary>
  /// <remarks>
  /// Maps are built once per Run. Not thread-safe. Owns nothing it is given: AStore,
  /// AConn and the connections of AExtraConns must outlive the instance. AConn must be the
  /// connection of AStore.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Index.IndirectCalls.CollectIndirectEdges (DRagLint.Index.IndirectCalls.pas)</para>
  /// <para>Used in units: DRagLint.Index.IndirectCalls</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIndirectCallResolver = class  // dl:ok high-response@738b -- the response set is the FireDAC / dictionary calls of one pass sharing its symbol, line and call-site caches
  strict private
    type
      { One symbols row, the columns the pass reads. }
      /// <summary><!-- drag-lint:auto sum -->One symbols row, the columns the pass reads.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Used by: [drag-lint]declaration (DRagLint.Index.IndirectCalls.pas) ?, [drag-lint]DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindAssignment (DRagLint.Index.IndirectCalls.pas) ?, [drag-lint]DRagLint.Index.IndirectCalls.TIndirectCallResolver.CanonicalSlot (DRagLint.Index.IndirectCalls.pas) ?, [drag-lint]DRagLint.Index.IndirectCalls.TIndirectCallResolver.Create (DRagLint.Index.IndirectCalls.pas) ?, [drag-lint]DRagLint.Index.IndirectCalls.TIndirectCallResolver.FieldOfProperty (DRagLint.Index.IndirectCalls.pas) ?, [drag-lint]DRagLint.Index.IndirectCalls.TIndirectCallResolver.ResolveName (DRagLint.Index.IndirectCalls.pas) ?, [drag-lint]DRagLint.Index.IndirectCalls.TIndirectCallResolver.RoutineHasResult (DRagLint.Index.IndirectCalls.pas) ?, [drag-lint]DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotAliases (DRagLint.Index.IndirectCalls.pas) ?,
      /// [drag-lint]DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotOfComponentEventUncached (DRagLint.Index.IndirectCalls.pas) ?, [drag-lint]DRagLint.Index.IndirectCalls.TIndirectCallResolver.Sym (DRagLint.Index.IndirectCalls.pas)</para>
      /// <para>Used in units: DRagLint.Index.IndirectCalls, EDbgHelp, EMSParser</para>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      TSymInfo = record
        Id       : Int64;
        FileId   : Int64;
        ParentId : Int64;
        Kind     : string;
        Name     : string;
        Signature: string;
        Section  : string;
        Line     : Integer;
        EndLine  : Integer;
      end;
      { One ref of the file being read, by position. }
      /// <summary><!-- drag-lint:auto sum -->One ref of the file being read, by position.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Used by: declaration (DRagLint.Index.IndirectCalls.pas) ?, DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindAssignment (DRagLint.Index.IndirectCalls.pas) ?, DRagLint.Index.IndirectCalls.TIndirectCallResolver.CanonicalSlot (DRagLint.Index.IndirectCalls.pas) ?, DRagLint.Index.IndirectCalls.TIndirectCallResolver.FileRefAt (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.ParamOfArgument (DRagLint.Index.IndirectCalls.pas) ? (+1 more)</para>
      /// <para>Used in units: DRagLint.Index.IndirectCalls</para>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      TFileRef = record
        Id        : Int64;
        Kind      : string;
        SymbolId  : Int64;
        MemberId  : Int64; // member_accesses.member_symbol_id
        AccessorId: Int64; // member_accesses.accessor_symbol_id
      end;
      { A routine name read WITHOUT being called: the candidates of the pass. }
      /// <summary><!-- drag-lint:auto sum -->A routine name read WITHOUT being called:
      /// the candidates of the pass.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Used by: declaration (DRagLint.Index.IndirectCalls.pas) ?, DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindAssignment (DRagLint.Index.IndirectCalls.pas) ?, DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectDfmBinds (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.FlowsOf (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.LoadCandidates (DRagLint.Index.IndirectCalls.pas) ? (+2 more)</para>
      /// <para>Used in units: DRagLint.Doc.ExampleCheck, DRagLint.Index.IndirectCalls, DRagLint.Report.CyclePlan</para>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      TCandidate = record
        FileId  : Int64;
        Line    : Integer;
        Col     : Integer;
        Name    : string;
        TargetId: Int64;
      end;
      { An accepted binding site. }
      /// <summary><!-- drag-lint:auto sum -->An accepted binding site.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Used by: declaration (DRagLint.Index.IndirectCalls.pas) ?, DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindAssignment (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectDfmBinds (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.Create (DRagLint.Index.IndirectCalls.pas) ? (+3 more)</para>
      /// <para>Used in units: DRagLint.Index.IndirectCalls, DRagLint.V151.CMP</para>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      TBind = record
        SlotId  : Int64;  // the slot called through; 0 = not a symbol of this index
        TargetId: Int64;
        Kind    : string;
        Via     : string;
        FileId  : Int64;
        Line    : Integer;
        Col     : Integer;
        ByName  : Boolean;
        { EVENTFIX24: the slot (not the target) was found by name -- weakens only the rows paired
          with a call through the slot, never the bare binding row (RefId = 0) }
        SlotByName: Boolean;
      end;
      { How the argument list around a name could be read. }
      /// <summary><!-- drag-lint:auto sum -->How the argument list around a name could be
      /// read.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Used by: declaration (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.ParamOfArgument (DRagLint.Index.IndirectCalls.pas)</para>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      TArgumentRead = (arUnread, arNotACall, arCall);
      { A call ref `Name(..)` whose name is a slot, with the symbol the name means there. }
      /// <summary><!-- drag-lint:auto sum -->A call ref `Name(..)` whose name is a slot,
      /// with the symbol the name means there.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Used by: declaration (DRagLint.Index.IndirectCalls.pas) ?, DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge (DRagLint.Index.IndirectCalls.pas) ?, DRagLint.Index.IndirectCalls.TIndirectCallResolver.CallsNamed (DRagLint.Index.IndirectCalls.pas) ?, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Create (DRagLint.Index.IndirectCalls.pas) ?, DRagLint.Index.IndirectCalls.TIndirectCallResolver.EmitBinds (DRagLint.Index.IndirectCalls.pas)</para>
      /// <para>Used in units: DRagLint.Index.IndirectCalls, DRagLint.Query.HappensBefore, DRagLint.Refactor.ChangeSignature</para>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf"/>
      /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      TCallSite = record
        RefId   : Int64;
        CallerId: Int64;
        SlotId  : Int64;   // 0 = the name does not resolve to a symbol of this index
        ByName  : Boolean; // resolved across units by name only
      end;
    var
      FStore     : ISymbolStore;
      FConn      : TFDConnection;
      FExtraConns: TArray<TFDConnection>;
      FQueries   : TObjectDictionary<string, TFDQuery>;
      FSyms      : TDictionary<Int64, TSymInfo>;
      { 2.2 PERF22C: memos of AncestorOf and of the .dfm chain walks (RoutineInChain 'r', SlotOfComponentEvent
        's'). The resolver only reads the index, so a walk answers the same every time it is asked. }
      FAncestors : TDictionary<Int64, Int64>;
      FChainMemo : TDictionary<string, Int64>;
      FLines     : TDictionary<Int64, TArray<string>>;
      FStaleFiles: TDictionary<Int64, Boolean>;
      FProcTypes : TDictionary<string, Boolean>;
      FCallsByName: TObjectDictionary<string, TList<TCallSite>>;
      FFlows     : TObjectDictionary<Int64, TList<Int64>>;
      FBinds     : TList<TBind>;
      FEdges     : TList<TIndirectEdgeRow>;
      FEdgeKeys  : TDictionary<string, Boolean>;
      FCounters  : TIndirectCounters;
      FHasMemberAccesses: Boolean;
      FHasDfmProperties : Boolean;
    /// <summary><!-- drag-lint:auto sum -->One prepared query per statement text, closed
    /// and ready for new parameters. Never hand the same statement to two loops that are
    /// open at once.</summary>
    /// <param name="ASql"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TFDQuery -- Observed: TFDQuery.Create(nil).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.CallsNamed (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.ClassNamed (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectDfmBinds (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.FieldOfProperty (DRagLint.Index.IndirectCalls.pas) (+12 more)</para>
    /// <para>Calls: System.Classes.TStrings.SetTextStr, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Owns returned: new (caller owns)</para>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Query(const ASql: string): TFDQuery;
    /// <summary><!-- drag-lint:auto sum -->Opens a prepared query and returns column 0 of
    /// its first row; 0 when it has none.</summary>
    /// <param name="AQuery"><!-- drag-lint:auto type -->TFDQuery</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: 0; AQuery.Fields[0].AsLargeInt.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.FieldOfProperty (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.LocalNamed (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.MemberNamed (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.ParamOfArgument (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.ResolveName (DRagLint.Index.IndirectCalls.pas) (+2 more)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FirstId(AQuery: TFDQuery): Int64; static;
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: FirstId(Q) &lt;&gt; 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.Run (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TableExists(const AName: string): Boolean;
    /// <param name="AId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->TSymInfo -- Observed: Default(TSymInfo).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindAssignment (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.CanonicalSlot (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.ResolveName (DRagLint.Index.IndirectCalls.pas) (+2 more)</para>
    /// <para>Calls: Default, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Sym(AId: Int64): TSymInfo;
    /// <summary><!-- drag-lint:auto sum -->The lines of an indexed file, or [] with the
    /// file recorded stale. Same probe as TDispatchResolver.LinesOf: line / col of the
    /// index are only valid for the bytes it parsed.</summary>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: [];
    /// SL.ToStringArray.</returns>
    /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
    /// <exception cref="EFileNotFoundException"><!-- drag-lint:auto exc -->via DRagLint.Core.FileTime.FileMTimeUnix: Cannot read the last-write time of %s</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectBinds (DRagLint.Index.IndirectCalls.pas)</para>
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
    function LinesOf(AFileId: Int64): TArray<string>;
    /// <summary><!-- drag-lint:auto sum -->True when ATypeText is, or names, a procedural
    /// type: its own text, a type symbol of this index, or a type symbol of a library
    /// index. An unknown name is NOT procedural (the caller declines).</summary>
    /// <param name="ATypeText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ADepth"><!-- drag-lint:auto type -->Integer = 0</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ProceduralInConn(FConn, Name,
    /// ADepth, Found); ProceduralInConn(C, Name, ADepth, Found).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindAssignment (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.ProceduralInConn (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.BareTypeName, DRagLint.Index.IndirectCalls.IsProceduralText, DRagLint.Index.IndirectCalls.TIndirectCallResolver.ProceduralInConn, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.BareTypeName"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.IsProceduralText"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.ProceduralInConn"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsProceduralType(const ATypeText: string; ADepth: Integer = 0): Boolean;
    /// <summary><!-- drag-lint:auto sum -->AFound = a type of that name exists in AConn;
    /// Result = one of them is procedural.</summary>
    /// <param name="AConn"><!-- drag-lint:auto type -->TFDConnection</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ADepth"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AFound"><!-- drag-lint:auto type -->out Boolean</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.IsProceduralType (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.IsProceduralText, DRagLint.Index.IndirectCalls.TIndirectCallResolver.IsProceduralType, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query, System.Classes.TStrings.SetTextStr, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <para>Mutates: AFound (out)</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.IsProceduralText"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.IsProceduralType"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ProceduralInConn(AConn: TFDConnection; const AName: string; ADepth: Integer; out AFound: Boolean): Boolean;
    /// <summary><!-- drag-lint:auto sum -->A routine whose bare name can be an
    /// expression: a function. The index stores the signature as `(params): TResult` -- a
    /// result type is the ':' after the parameter list.</summary>
    /// <param name="ARoutine"><!-- drag-lint:auto type -->const TSymInfo</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (I &lt;= Length(S)) and (S[I]
    /// = ':').</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindAssignment (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.IsBlank, System.SysUtils.Trim</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 27 lines (full implementation)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.IsBlank"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RoutineHasResult(const ARoutine: TSymInfo): Boolean; static;
    /// <summary><!-- drag-lint:auto sum -->The write / member-access / call ref that
    /// starts at a position of AFileId. Asked per POSITION (idx_refs_file_line), never by
    /// loading every ref of the file: a pass reads a handful of positions in each of
    /// hundreds of files, and the slot copies of AddFlowAt jump between files (lane
    /// FIXR-C).</summary>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ACol"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ARef"><!-- drag-lint:auto type -->out TFileRef</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindAssignment (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.ParamOfArgument (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query</para>
    /// <para>Mutates: ARef (out)</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileRefAt(AFileId: Int64; ALine, ACol: Integer; out ARef: TFileRef): Boolean;
    /// <summary><!-- drag-lint:auto sum -->The field a property reads / writes directly
    /// (its `read F` / `write F` specifier); 0 when the property has accessor methods
    /// only.</summary>
    /// <param name="AProp"><!-- drag-lint:auto type -->const TSymInfo</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: FirstId(Q).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.CanonicalSlot (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotOfComponentEventUncached (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FieldOfProperty(const AProp: TSymInfo): Int64;
    /// <summary><!-- drag-lint:auto sum -->The slot a left-hand side stands for: the
    /// field behind a property when there is one (so the binding meets the calls of
    /// `FOnX(..)`), else the symbol itself; 0 = not a symbol of this index.</summary>
    /// <param name="ALhs"><!-- drag-lint:auto type -->const TFileRef</param>
    /// <param name="AIsProperty"><!-- drag-lint:auto type -->out Boolean</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: if ALhs.SymbolId &lt;&gt; 0
    /// then ALhs.SymbolId; FieldId.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindAssignment (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.TIndirectCallResolver.FieldOfProperty, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Sym</para>
    /// <para>Mutates: AIsProperty (out)</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.FieldOfProperty"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Sym"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CanonicalSlot(const ALhs: TFileRef; out AIsProperty: Boolean): Int64;
    /// <param name="ARoutineId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: FirstId(Q).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.ResolveName (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LocalNamed(ARoutineId: Int64; const AName: string): Int64;
    /// <param name="AClassId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: FirstId(Q).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.ResolveName (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotOfComponentEventUncached (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MemberNamed(AClassId: Int64; const AName: string): Int64;
    /// <summary><!-- drag-lint:auto sum -->The first ancestor of a class that is a symbol
    /// of this index; 0 at the end of the local chain.</summary>
    /// <param name="AClassId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: 0; Q.Fields[0].AsLargeInt.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.ResolveName (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.RoutineInChain (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotOfComponentEventUncached (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Sym, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Sym"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AncestorOf(AClassId: Int64): Int64;
    /// <summary><!-- drag-lint:auto sum -->What the bare name AName means inside routine
    /// AEnclosingId of file AFileId, by Delphi scope order: parameters and locals of the
    /// routine and of the routines it is nested in, members of its class and of the
    /// class's ancestors in this index, unit-level symbols of the file, then an interface
    /// variable of a used unit (AByName: matched across units by name; 0 when two fit).</summary>
    /// <param name="AEnclosingId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AByName"><!-- drag-lint:auto type -->out Boolean</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: LocalNamed(Cur.Id, AName);
    /// MemberNamed(Cur.Id, AName); FirstId(Q); Q.Fields[0].AsLargeInt; 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.CallsNamed (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.IsRoutineKind, DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf, DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId, DRagLint.Index.IndirectCalls.TIndirectCallResolver.LocalNamed, DRagLint.Index.IndirectCalls.TIndirectCallResolver.MemberNamed, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Sym</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 47 lines (full implementation)</para>
    /// <para>Mutates: AByName (out)</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.IsRoutineKind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.LocalNamed"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.MemberNamed"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveName(AEnclosingId, AFileId: Int64; const AName: string; out AByName: Boolean): Int64;
    /// <summary><!-- drag-lint:auto sum -->Every call ref `AName(..)` of the index with
    /// the symbol the name means at that site. Cached.</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TList&lt;TCallSite&gt; -- Observed:
    /// TList&lt;TCallSite&gt;.Create.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.EmitBinds (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query, DRagLint.Index.IndirectCalls.TIndirectCallResolver.ResolveName, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.SetItem, System.SysUtils.LowerCase/1</para>
    /// <para>Owns returned: new (caller owns)</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.ResolveName"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CallsNamed(const AName: string): TList<TCallSite>;
    /// <summary><!-- drag-lint:auto sum -->The symbols a call can name to reach slot
    /// ASlotId: the slot, and -- for a field -- every property of its class that reads or
    /// writes it directly.</summary>
    /// <param name="ASlotId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AIds"><!-- drag-lint:auto type -->TList&lt;Int64&gt;</param>
    /// <param name="ANames"><!-- drag-lint:auto type -->TList&lt;string&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.EmitBinds (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.FlowsOf (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Sym, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.Generics.Collections.TList.IndexOf</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Sym"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Contains"/>
    /// <seealso cref="System.Generics.Collections.TList.IndexOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SlotAliases(ASlotId: Int64; AIds: TList<Int64>; ANames: TList<string>);
    /// <param name="ACands"><!-- drag-lint:auto type -->TList&lt;TCandidate&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectBinds (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query, System.Generics.Collections.TList.Add</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadCandidates(ACands: TList<TCandidate>);
    /// <param name="ACand"><!-- drag-lint:auto type -->const TCandidate</param>
    /// <param name="ALine"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AAssignAt"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AHasAt"><!-- drag-lint:auto type -->Boolean</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectBinds (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: Copy, Default, Delete, DRagLint.Index.IndirectCalls.IsIdentChar, DRagLint.Index.IndirectCalls.SkipBlanksBack, DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind, DRagLint.Index.IndirectCalls.TIndirectCallResolver.CanonicalSlot, DRagLint.Index.IndirectCalls.TIndirectCallResolver.FileRefAt, DRagLint.Index.IndirectCalls.TIndirectCallResolver.IsProceduralType, DRagLint.Index.IndirectCalls.TIndirectCallResolver.RoutineHasResult, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Sym, System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Complexity: 24 (cyclomatic, outer body), 54 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.IsIdentChar"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.SkipBlanksBack"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.CanonicalSlot"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.FileRefAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BindAssignment(const ACand: TCandidate; const ALine: string; AAssignAt: Integer; AHasAt: Boolean);
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ALineNo"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ALine"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AArgAt"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ACallee"><!-- drag-lint:auto type -->out string</param>
    /// <param name="AParamId"><!-- drag-lint:auto type -->out Int64</param>
    /// <returns><!-- drag-lint:auto -->TArgumentRead -- Observed: arNotACall; arCall.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.IndirectCalls.IsIdentChar, DRagLint.Index.IndirectCalls.SkipBlanksBack, DRagLint.Index.IndirectCalls.TIndirectCallResolver.FileRefAt, DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 22 (cyclomatic, outer body), 51 lines (full implementation)</para>
    /// <para>Mutates: ACallee (out), AParamId (out)</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.IsIdentChar"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.SkipBlanksBack"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.FileRefAt"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ParamOfArgument(AFileId: Int64; ALineNo: Integer; const ALine: string; AArgAt: Integer;
      out ACallee: string; out AParamId: Int64): TArgumentRead;
    /// <summary><!-- drag-lint:auto sum -->`Callee(.., [@]Routine, ..)`: AArgAt = index
    /// of the '(' or ',' before the argument on ALine.</summary>
    /// <param name="ACand"><!-- drag-lint:auto type -->const TCandidate</param>
    /// <param name="ALine"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AArgAt"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AHasAt"><!-- drag-lint:auto type -->Boolean</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectBinds (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind, DRagLint.Index.IndirectCalls.TIndirectCallResolver.IsProceduralType, DRagLint.Index.IndirectCalls.TIndirectCallResolver.ParamOfArgument, DRagLint.Index.IndirectCalls.TIndirectCallResolver.RoutineHasResult, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Sym</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.IsProceduralType"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.ParamOfArgument"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.RoutineHasResult"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Sym"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BindArgument(const ACand: TCandidate; const ALine: string; AArgAt: Integer; AHasAt: Boolean);
    /// <param name="AFromSlot"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ALineNo"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ACol"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AInto"><!-- drag-lint:auto type -->TList&lt;Int64&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.FlowsOf (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.IndirectCalls.ClassifySite, DRagLint.Index.IndirectCalls.IsIdentChar, DRagLint.Index.IndirectCalls.SkipBlanksBack, DRagLint.Index.IndirectCalls.TIndirectCallResolver.CanonicalSlot, DRagLint.Index.IndirectCalls.TIndirectCallResolver.FileRefAt, DRagLint.Index.IndirectCalls.TIndirectCallResolver.LinesOf, DRagLint.Index.IndirectCalls.TIndirectCallResolver.ParamOfArgument, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 28 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.ClassifySite"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.IsIdentChar"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.SkipBlanksBack"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.CanonicalSlot"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.FileRefAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddFlowAt(AFromSlot, AFileId: Int64; ALineNo, ACol: Integer; const AName: string; AInto: TList<Int64>);
    /// <summary><!-- drag-lint:auto sum -->The slots the value of ASlotId is copied into
    /// directly. Cached; the list is owned by FFlows.</summary>
    /// <param name="ASlotId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto -->TList&lt;Int64&gt; -- Observed:
    /// TList&lt;Int64&gt;.Create.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotClosure (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query, DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotAliases, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <para>Owns returned: new (caller owns)</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotAliases"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FlowsOf(ASlotId: Int64): TList<Int64>;
    /// <summary><!-- drag-lint:auto sum -->ASlotId and every slot its value flows into,
    /// nearest first, each once.</summary>
    /// <param name="ASlotId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AInto"><!-- drag-lint:auto type -->TList&lt;Int64&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.EmitBinds (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.TIndirectCallResolver.FlowsOf, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.FlowsOf"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Contains"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SlotClosure(ASlotId: Int64; AInto: TList<Int64>);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.Run (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: Copy, DRagLint.Index.IndirectCalls.ClassifySite, DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument, DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindAssignment, DRagLint.Index.IndirectCalls.TIndirectCallResolver.LinesOf, DRagLint.Index.IndirectCalls.TIndirectCallResolver.LoadCandidates, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.SameText/2</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.ClassifySite"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindAssignment"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.LinesOf"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.LoadCandidates"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CollectBinds;
    /// <summary><!-- drag-lint:auto sum -->The class symbol named AName: the one declared
    /// in APreferPath when there is one, else the only one of the index (AByName); 0 when
    /// there is none or several.</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="APreferPath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AByName"><!-- drag-lint:auto type -->out Boolean</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: 0; Only.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectDfmBinds (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotOfComponentEventUncached (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query, System.SysUtils.SameText/2</para>
    /// <para>Mutates: AByName (out)</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ClassNamed(const AName, APreferPath: string; out AByName: Boolean): Int64;
    /// <summary><!-- drag-lint:auto sum -->The routine AName of class AClassId or of its
    /// nearest ancestor in this index that declares it.</summary>
    /// <param name="AClassId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: 0; FirstId(Q).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectDfmBinds (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf, DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.IntToStr/1</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.FirstId"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RoutineInChain(AClassId: Int64; const AName: string): Int64;
    /// <summary><!-- drag-lint:auto sum -->The slot behind event property APropName of
    /// the component class AClassName, when that class is the only class of that name in
    /// this index: the field the property reads / writes, else the property; 0 for a
    /// library component.</summary>
    /// <param name="AClassName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="APropName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Int64 -- Observed: 0; FieldOfProperty(Member);
    /// MemberId.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectDfmBinds (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotOfComponentEventUncached, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotOfComponentEventUncached"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SlotOfComponentEvent(const AClassName, APropName: string): Int64;
    /// <summary>2.2 PERF22C: SlotOfComponentEvent's walk, unmemoized (SlotOfComponentEvent keeps its answer per
    /// class and property name).</summary>
    /// <param name="AClassName">The component class name the .dfm object names.</param>
    /// <param name="APropName">The event property; not empty.</param>
    /// <returns>The slot id; 0 for none.</returns>
    function SlotOfComponentEventUncached(const AClassName, APropName: string): Int64;
    /// <summary><!-- drag-lint:auto sum -->`OnClick = Button1Click` in a .dfm: the
    /// handler is the method of the form class (the class the root object names, declared
    /// in the .pas beside the .dfm). The framework fires the event, so the row has no
    /// call site -- unless the component's class is in this index and calls the field
    /// behind that event property itself.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.Run (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind, DRagLint.Index.IndirectCalls.TIndirectCallResolver.ClassNamed, DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query, DRagLint.Index.IndirectCalls.TIndirectCallResolver.RoutineInChain, DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotOfComponentEvent, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.ClassNamed"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.Query"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.RoutineInChain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CollectDfmBinds;
    /// <param name="ABind"><!-- drag-lint:auto type -->const TBind</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindAssignment (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectDfmBinds (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddBind(const ABind: TBind);
    /// <param name="ABind"><!-- drag-lint:auto type -->const TBind</param>
    /// <param name="ASite"><!-- drag-lint:auto type -->const TCallSite</param>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.EmitBinds (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: Default, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TList.Add, System.SysUtils.Format/2</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 24 lines (full implementation)</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddEdge(const ABind: TBind; const ASite: TCallSite);
    /// <summary><!-- drag-lint:auto sum -->Pairs every binding with every call through
    /// its slot and through the slots that slot is copied into; a binding without any
    /// yields the RefId = 0 row.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.TIndirectCallResolver.Run (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge, DRagLint.Index.IndirectCalls.TIndirectCallResolver.CallsNamed, DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotAliases, DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotClosure, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.Contains, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.CallsNamed"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotAliases"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.SlotClosure"/>
    /// <seealso cref="System.Generics.Collections.TList.Clear"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure EmitBinds;
    /// <returns><!-- drag-lint:auto -->TArray&lt;TIndirectEdgeRow&gt; -- Observed:
    /// FEdges.ToArray.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.CollectIndirectEdges (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Used in (via property Edges): DRagLint.Index.IndirectCalls.CollectIndirectEdges (DRagLint.Index.IndirectCalls.pas) [r]</para>
    /// <para>Calls: System.Generics.Collections.TList.ToArray</para>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetEdges: TArray<TIndirectEdgeRow>;
  public
    /// <summary>Binds the pass to one index.</summary>
    /// <param name="AStore">The project store; used for file paths and the staleness probe.</param>
    /// <param name="AConn">The connection of AStore; read only by this class.</param>
    /// <param name="AExtraConns">Connections of the library indexes of the run (procedural TYPE
    /// names declared outside the project are looked up there); may be nil.</param>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.CollectIndirectEdges (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TObjectDictionary.Create/2</para>
    /// <para>constructor</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TObjectDictionary.Create"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AStore: ISymbolStore; AConn: TFDConnection; const AExtraConns: TArray<TFDConnection>);
    /// <summary>Frees the caches; the store and the connections are not owned.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddBind"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddFlowAt"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.AncestorOf"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.BindArgument"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Computes every row. Re-runnable: each call starts from empty results.</summary>
    /// <remarks>
    /// A failed read of the index lets the FireDAC exception propagate to the caller.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.IndirectCalls.CollectIndirectEdges (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Calls: Default, DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectBinds, DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectDfmBinds, DRagLint.Index.IndirectCalls.TIndirectCallResolver.EmitBinds, DRagLint.Index.IndirectCalls.TIndirectCallResolver.TableExists, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TList.Clear</para>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectBinds"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.CollectDfmBinds"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.EmitBinds"/>
    /// <seealso cref="DRagLint.Index.IndirectCalls.TIndirectCallResolver.TableExists"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Run;
    /// <summary>The rows of the last Run, in the order they were derived (binding site order).</summary>
    property Edges: TArray<TIndirectEdgeRow> read GetEdges;
    /// <summary>Row and decline counts of the last Run.</summary>
    property Counters: TIndirectCounters read FCounters;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Data.DB,
  FireDAC.Stan.Param,
  DRagLint.Core.FileTime,
  DRagLint.Storage.SQLite,
  DRagLint.Core.Encoding; { TSQLiteSymbolStore.GetConnection -- the hook is handed the store only }

const
  CHAIN_MAX_DEPTH    = 64; // a deeper class / alias chain is a cycle in bad data
  ALIAS_MAX_DEPTH    = 4;  // `TMyEvent = TNotifyEvent` hops followed when typing a slot
  FLOW_MAX_DEPTH     = 8;  // slot -> slot copies followed from one binding
  INDIRECT_LOG_ENV   = 'DRAGLINT_INDIRECT_LOG';
  KIND_FIELD         = 'field';
  KIND_PROPERTY      = 'property';
  KIND_VAR           = 'var';
  KIND_LOCAL         = 'local_var';
  KIND_PARAM         = 'param';
  KIND_METHOD        = 'method';
  KIND_PROCEDURE     = 'procedure';
  KIND_FUNCTION      = 'function';
  KIND_CLASS         = 'class';
  KIND_CONSTRUCTOR   = 'constructor';
  KIND_DESTRUCTOR    = 'destructor';
  REF_MEMBER_ACCESS  = 'member-access';
  TABLE_MEMBER_ACCESSES = 'member_accesses';
  TABLE_DFM_PROPERTIES  = 'dfm_properties';
  TABLE_DFM_OBJECTS     = 'dfm_objects';
  PAS_EXT               = '.pas';
  QUOTE                 = '''';
  KIND_RECORD        = 'record';
  EVENT_PREFIX       = 'On'; // an unresolved bare left-hand side named On* is taken as an event
  SQL_SYMBOL =
    'SELECT file_id, parent_id, kind, name, signature, section, start_line, end_line FROM symbols WHERE id = :i';
  { Every routine name that is READ, not called: an address-of, or a paren-less call. }
  SQL_CANDIDATES =
    'SELECT r.file_id, r.start_line, r.start_col, r.name_text, s.id AS target_id FROM symbols s ' +
    'JOIN refs r ON r.symbol_id = s.id ' +
    'WHERE s.kind IN (''method'', ''procedure'', ''function'') AND r.kind = ''read'' ' +
    'ORDER BY r.file_id, r.start_line, r.start_col';
  SQL_FILE_REFS_MA =
    'SELECT r.id, r.kind, r.symbol_id, r.start_line, r.start_col, m.member_symbol_id, m.accessor_symbol_id ' +
    'FROM refs r LEFT JOIN member_accesses m ON m.ref_id = r.id ' +
    'WHERE r.file_id = :f AND r.start_line = :l AND r.start_col = :c ' +
    'AND r.kind IN (''write'', ''member-access'', ''call'') ORDER BY r.id';
  SQL_FILE_REFS =
    'SELECT r.id, r.kind, r.symbol_id, r.start_line, r.start_col, NULL AS member_symbol_id, NULL AS accessor_symbol_id ' +
    'FROM refs r WHERE r.file_id = :f AND r.start_line = :l AND r.start_col = :c ' +
    'AND r.kind IN (''write'', ''member-access'', ''call'') ORDER BY r.id';
  SQL_PROP_FIELD =
    'SELECT r.symbol_id FROM refs r JOIN symbols f ON f.id = r.symbol_id ' +
    'WHERE r.file_id = :f AND r.kind = ''property-spec'' AND r.start_line BETWEEN :a AND :b AND f.kind = ''field'' ' +
    'ORDER BY r.id';
  SQL_FIELD_PROPS =
    'SELECT p.id, p.name FROM refs r JOIN symbols p ON p.file_id = r.file_id AND p.kind = ''property'' ' +
    'AND r.start_line BETWEEN p.start_line AND p.end_line ' +
    'WHERE r.symbol_id = :s AND r.kind = ''property-spec'' AND p.parent_id = :c ORDER BY p.id';
  SQL_LOCAL_NAMED =
    'SELECT id FROM symbols WHERE parent_id = :p AND name = :n COLLATE NOCASE AND kind IN (''param'', ''local_var'') ' +
    'ORDER BY start_line, start_col, id';
  SQL_MEMBER_NAMED =
    'SELECT id FROM symbols WHERE parent_id = :p AND name = :n COLLATE NOCASE ORDER BY start_line, start_col, id';
  SQL_ANCESTOR =
    'SELECT ancestor_symbol_id FROM type_ancestors WHERE symbol_id = :s AND ancestor_symbol_id IS NOT NULL ORDER BY ordinal';
  SQL_UNIT_LEVEL =
    'SELECT s.id FROM symbols s JOIN symbols u ON u.id = s.parent_id ' +
    'WHERE s.file_id = :f AND s.name = :n COLLATE NOCASE AND u.parent_id IS NULL ORDER BY s.start_line, s.start_col, s.id';
  SQL_USED_VARS =
    'SELECT s.id FROM symbols s JOIN symbols u ON u.id = s.parent_id ' +
    'WHERE s.name = :n COLLATE NOCASE AND s.kind = ''var'' AND s.section = ''interface'' AND u.parent_id IS NULL ' +
    'AND s.file_id IN (SELECT target_file_id FROM unit_uses WHERE file_id = :f AND target_file_id IS NOT NULL) ' +
    'ORDER BY s.id';
  SQL_CALLS_NAMED =
    'SELECT id, file_id, symbol_id, enclosing_symbol_id FROM refs ' +
    'WHERE name_text = :n COLLATE NOCASE AND kind = ''call'' ORDER BY id';
  SQL_TYPE_NAMED =
    'SELECT signature FROM symbols WHERE name = :n COLLATE NOCASE AND kind = ''type'' ORDER BY id';
  SQL_CALL_TARGET =
    'SELECT target_symbol_id FROM call_edges WHERE ref_id = :r';
  { By position, never by id: an in-place re-parse keeps the ids of unchanged parameters, so a re-issued one is
    behind its later siblings (1.70 K1). }
  SQL_PARAM_AT =
    'SELECT id FROM symbols WHERE parent_id = :p AND kind = ''param'' ORDER BY start_line, start_col, id LIMIT 1 OFFSET :o';
  { Every handler a .dfm names: the parser's event-binding refs. }
  SQL_DFM_EVENTS =
    'SELECT r.file_id, r.start_line, r.start_col, r.name_text FROM files f JOIN refs r ON r.file_id = f.id ' +
    'WHERE f.language = ''dfm'' AND r.kind = ''event-binding'' ORDER BY r.file_id, r.start_line, r.start_col';
  { The root object of a .dfm: its symbol carries the form class name as signature. }
  SQL_DFM_ROOT =
    'SELECT signature FROM symbols WHERE file_id = :f AND parent_id IS NULL ORDER BY id';
  SQL_DFM_PROPERTY =
    'SELECT o.name, p.name, o.class_name FROM dfm_properties p ' +
    'LEFT JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal ' +
    'WHERE p.file_id = :f AND p.start_line = :l AND p.value_text = :v COLLATE NOCASE ORDER BY p.ordinal';
  { A forward declaration `TFoo = class;` is a second class row of the same name in the same file:
    one line, no members, no heritage (DRagLint.Core.ForwardStub). It is not the class, so it is
    left out here; otherwise the stub (lower id) wins and its empty chain drops every binding. }
  SQL_CLASS_NAMED =
    'SELECT s.id, f.path FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'WHERE s.name = :n COLLATE NOCASE AND s.kind = ''class'' ' +
    'AND NOT (s.end_line <= s.start_line ' +
    'AND NOT EXISTS (SELECT 1 FROM symbols c WHERE c.parent_id = s.id) ' +
    'AND NOT EXISTS (SELECT 1 FROM type_ancestors a WHERE a.symbol_id = s.id) ' +
    'AND EXISTS (SELECT 1 FROM symbols o WHERE o.file_id = s.file_id AND o.kind = ''class'' ' +
    'AND o.name = s.name COLLATE NOCASE AND o.id <> s.id)) ' +
    'ORDER BY s.id';
  SQL_ROUTINE_NAMED =
    'SELECT id FROM symbols WHERE parent_id = :p AND name = :n COLLATE NOCASE ' +
    'AND kind IN (''method'', ''procedure'', ''function'') ORDER BY start_line, start_col, id';
  { Where a slot's VALUE is read: the copies `Other:= Slot` and `Callee(.., Slot, ..)` start here. }
  SQL_READS_OF =
    'SELECT file_id, start_line, start_col, name_text FROM refs WHERE symbol_id = :s AND kind = ''read'' ORDER BY id';
  SQL_MEMBER_READS_OF =
    'SELECT r.file_id, r.start_line, r.start_col, r.name_text FROM member_accesses m JOIN refs r ON r.id = m.ref_id ' +
    'WHERE m.member_symbol_id = :s AND m.mode = ''read'' ORDER BY r.id';
  SQL_TABLE =
    'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = :n';

  { Callees whose argument is an address being TESTED or converted, never a callback handed over. }
  NOT_A_CALLBACK_TAKER: array[0..5] of string = ('assigned', 'addr', 'pointer', 'tmethod', 'sizeof', 'typeinfo');

type
  { What stands around a routine name that is read without being called. }
  TSiteShape = (ssNone, ssAssign, ssArgument);

function IsIdentChar(C: Char): Boolean;
begin
  Result:= CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_']) or IsNameCharOutsideAscii(C);
end;

function IsBlank(C: Char): Boolean;
begin
  Result:= CharInSet(C, [' ', #9]);
end;

{ True for the symbol kinds that own parameters and locals. }
function IsRoutineKind(const AKind: string): Boolean;
begin
  Result:= (AKind = KIND_METHOD) or (AKind = KIND_PROCEDURE) or (AKind = KIND_FUNCTION) or
           (AKind = KIND_CONSTRUCTOR) or (AKind = KIND_DESTRUCTOR);
end;

{ The index of the last non-blank character at or before AFrom; 0 when there is none. }
function SkipBlanksBack(const S: string; AFrom: Integer): Integer;
begin
  Result:= AFrom;
  while (Result >= 1) and IsBlank(S[Result]) do Dec(Result);
  if Result < 0 then Result:= 0;
end;

{ True when the text from AFrom on is the word AWord followed by a non-identifier character. }
function WordAt(const S: string; AFrom: Integer; const AWord: string): Boolean;
var
  After: Integer;
begin
  After:= AFrom + Length(AWord);
  Result:= SameText(Copy(S, AFrom, Length(AWord)), AWord) and ((After > Length(S)) or not IsIdentChar(S[After]));
end;

{ True when nothing of the statement follows position AFrom: end of line, `;`, a comment, or the
  keyword that closes the statement. }
function StatementEndsAt(const S: string; AFrom: Integer): Boolean;
var
  I: Integer;
begin
  I:= AFrom;
  while (I <= Length(S)) and IsBlank(S[I]) do Inc(I);
  if I > Length(S) then Exit(True);
  if (S[I] = ';') or (S[I] = '{') then Exit(True);
  if (I < Length(S)) and (((S[I] = '/') and (S[I + 1] = '/')) or ((S[I] = '(') and (S[I + 1] = '*'))) then Exit(True);
  Result:= WordAt(S, I, 'else') or WordAt(S, I, 'end') or WordAt(S, I, 'until');
end;

{ Classifies the surroundings of the routine name at [ACol, ACol + ANameLen) on line S.
  ssAssign: `<lhs> := [@][Qual.]Name <end of statement>`, AAt = index of the ':' of `:=`.
  ssArgument: `( | , [@][Qual.]Name ) | ,`, AAt = index of that opening '(' or ','. }
function ClassifySite(const S: string; ACol, ANameLen: Integer; out AHasAt: Boolean; out AAt: Integer): TSiteShape;
var
  J, After: Integer;
  Qualified: Boolean;
begin
  Result:= ssNone;
  AHasAt:= False;
  AAt   := 0;
  J:= SkipBlanksBack(S, ACol - 1);
  { the qualifier chain: Self.Name, Obj.Name, Unit.TType.Name }
  Qualified:= True;
  while Qualified and (J >= 1) and (S[J] = '.') do
  begin
    J:= SkipBlanksBack(S, J - 1);
    Qualified:= (J >= 1) and IsIdentChar(S[J]);
    while (J >= 1) and IsIdentChar(S[J]) do Dec(J);
    J:= SkipBlanksBack(S, J);
  end;
  if not Qualified then Exit; // a qualifier that is not a name: Foo(X).Handler
  if (J >= 1) and (S[J] = '@') then
  begin
    AHasAt:= True;
    J:= SkipBlanksBack(S, J - 1);
  end;
  After:= ACol + ANameLen;
  if (J >= 2) and (S[J] = '=') and (S[J - 1] = ':') then
  begin
    if StatementEndsAt(S, After) then
    begin
      AAt:= J - 1;
      Result:= ssAssign;
    end;
  end
  else if (J >= 1) and ((S[J] = '(') or (S[J] = ',')) then
  begin
    while (After <= Length(S)) and IsBlank(S[After]) do Inc(After);
    if (After <= Length(S)) and ((S[After] = ')') or (S[After] = ',')) then
    begin
      AAt:= J;
      Result:= ssArgument;
    end;
  end;
end;

{ The base name of a type text: generic arguments and a unit qualifier removed. }
function BareTypeName(const ATypeText: string): string;
var
  P: Integer;
begin
  Result:= Trim(ATypeText);
  P:= Pos('<', Result);
  if P > 0 then Result:= Trim(Copy(Result, 1, P - 1));
  P:= LastDelimiter('.', Result);
  if P > 0 then Result:= Copy(Result, P + 1, MaxInt);
end;

{ True for the text of a procedural type: `procedure(..)`, `function(..): T`, `reference to ..`. }
function IsProceduralText(const ATypeText: string): Boolean;
var
  T: string;
begin
  T:= TrimLeft(ATypeText);
  Result:= WordAt(T, 1, 'procedure') or WordAt(T, 1, 'function') or WordAt(T, 1, 'reference');
end;

{ TIndirectCallResolver }

constructor TIndirectCallResolver.Create(const AStore: ISymbolStore; AConn: TFDConnection;
  const AExtraConns: TArray<TFDConnection>);
begin
  inherited Create;
  FStore      := AStore;
  FConn       := AConn;
  FExtraConns := AExtraConns;
  FQueries    := TObjectDictionary<string, TFDQuery>.Create([doOwnsValues]);
  FSyms       := TDictionary<Int64, TSymInfo>.Create;
  FAncestors  := TDictionary<Int64, Int64>.Create;
  FChainMemo  := TDictionary<string, Int64>.Create;
  FLines      := TDictionary<Int64, TArray<string>>.Create;
  FStaleFiles := TDictionary<Int64, Boolean>.Create;
  FProcTypes  := TDictionary<string, Boolean>.Create;
  FCallsByName:= TObjectDictionary<string, TList<TCallSite>>.Create([doOwnsValues]);
  FFlows      := TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  FBinds      := TList<TBind>.Create;
  FEdges      := TList<TIndirectEdgeRow>.Create;
  FEdgeKeys   := TDictionary<string, Boolean>.Create;
end;

destructor TIndirectCallResolver.Destroy;
begin
  FEdgeKeys.Free;
  FEdges.Free;
  FBinds.Free;
  FFlows.Free;
  FCallsByName.Free;
  FProcTypes.Free;
  FStaleFiles.Free;
  FLines.Free;
  FChainMemo.Free;
  FAncestors.Free;
  FSyms.Free;
  FQueries.Free;
  inherited Destroy;
end;

function TIndirectCallResolver.GetEdges: TArray<TIndirectEdgeRow>;
begin
  Result:= FEdges.ToArray;
end;

{ One prepared query per statement text, closed and ready for new parameters. Never hand the same
  statement to two loops that are open at once. }
function TIndirectCallResolver.Query(const ASql: string): TFDQuery;
begin
  if FQueries.TryGetValue(ASql, Result) then
  begin
    Result.Close;
    Exit;
  end;
  Result:= TFDQuery.Create(nil);
  FQueries.Add(ASql, Result);
  Result.Connection:= FConn;
  Result.SQL.Text  := ASql;
end;

{ Opens a prepared query and returns column 0 of its first row; 0 when it has none. }
class function TIndirectCallResolver.FirstId(AQuery: TFDQuery): Int64;
begin
  Result:= 0;
  AQuery.Open;
  try
    if not AQuery.Eof then Result:= AQuery.Fields[0].AsLargeInt;
  finally
    AQuery.Close;
  end;
end;

function TIndirectCallResolver.TableExists(const AName: string): Boolean;
var
  Q: TFDQuery;
begin
  Q:= Query(SQL_TABLE);
  Q.ParamByName('n').AsWideString:= AName;
  Result:= FirstId(Q) <> 0;
end;

function TIndirectCallResolver.Sym(AId: Int64): TSymInfo;
var
  Q: TFDQuery;
begin
  if FSyms.TryGetValue(AId, Result) then Exit;
  Result:= Default(TSymInfo);
  if AId <> 0 then
  begin
    Q:= Query(SQL_SYMBOL);
    Q.ParamByName('i').AsLargeInt:= AId;
    Q.Open;
    try
      if not Q.Eof then
      begin
        Result.Id       := AId;
        Result.FileId   := Q.Fields[0].AsLargeInt;
        Result.ParentId := Q.Fields[1].AsLargeInt;
        Result.Kind     := Q.Fields[2].AsString;
        Result.Name     := Q.Fields[3].AsString;
        Result.Signature:= Q.Fields[4].AsString;
        Result.Section  := Q.Fields[5].AsString;
        Result.Line     := Q.Fields[6].AsInteger;
        Result.EndLine  := Q.Fields[7].AsInteger;
      end;
    finally
      Q.Close;
    end;
  end;
  FSyms.Add(AId, Result);
end;

{ The lines of an indexed file, or [] with the file recorded stale. Same probe as
  TDispatchResolver.LinesOf: line / col of the index are only valid for the bytes it parsed. }
function TIndirectCallResolver.LinesOf(AFileId: Int64): TArray<string>;  // dl:ok duplicate-code@fcfd -- same shape over different fields or sources; a shared helper would need more parameters than it saves, and this lane must not change extraction or checker structure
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

{ AFound = a type of that name exists in AConn; Result = one of them is procedural. }
function TIndirectCallResolver.ProceduralInConn(AConn: TFDConnection; const AName: string; ADepth: Integer;
  out AFound: Boolean): Boolean;
var
  Q   : TFDQuery;
  Sigs: TList<string>;
  S   : string;
begin
  Result:= False;
  AFound:= False;
  Sigs:= TList<string>.Create;
  try
    if AConn = FConn then Q:= Query(SQL_TYPE_NAMED)
    else
    begin
      Q:= TFDQuery.Create(nil);
      Q.Connection:= AConn;
      Q.SQL.Text  := SQL_TYPE_NAMED;
    end;
    try
      Q.ParamByName('n').AsWideString:= AName;
      Q.Open;
      try
        while not Q.Eof do
        begin
          Sigs.Add(Q.Fields[0].AsString);
          Q.Next;
        end;
      finally
        Q.Close;
      end;
    finally
      if AConn <> FConn then Q.Free;
    end;
    AFound:= Sigs.Count > 0;
    for S in Sigs do
      if IsProceduralText(S) or ((S <> '') and (ADepth < ALIAS_MAX_DEPTH) and IsProceduralType(S, ADepth + 1)) then
        Exit(True);
  finally
    Sigs.Free;
  end;
end;

{ True when ATypeText is, or names, a procedural type: its own text, a type symbol of this index,
  or a type symbol of a library index. An unknown name is NOT procedural (the caller declines). }
function TIndirectCallResolver.IsProceduralType(const ATypeText: string; ADepth: Integer): Boolean;
var
  Name, Key: string;
  Found    : Boolean;
  C        : TFDConnection;
begin
  if IsProceduralText(ATypeText) then Exit(True);
  Name:= BareTypeName(ATypeText);
  if Name = '' then Exit(False);
  Key:= LowerCase(Name);
  if FProcTypes.TryGetValue(Key, Result) then Exit;
  FProcTypes.Add(Key, False); // an alias cycle ends here
  Result:= ProceduralInConn(FConn, Name, ADepth, Found);
  if not Found then
    for C in FExtraConns do
    begin
      Result:= ProceduralInConn(C, Name, ADepth, Found);
      if Found then Break;
    end;
  FProcTypes.AddOrSetValue(Key, Result);
end;

{ A routine whose bare name can be an expression: a function. The index stores the signature as
  `(params): TResult` -- a result type is the ':' after the parameter list. }
class function TIndirectCallResolver.RoutineHasResult(const ARoutine: TSymInfo): Boolean;
var
  S    : string;
  I    : Integer;
  Depth: Integer;
begin
  if ARoutine.Kind = KIND_FUNCTION then Exit(True);
  if ARoutine.Kind = KIND_PROCEDURE then Exit(False);
  S:= Trim(ARoutine.Signature);
  I:= 1;
  if (S <> '') and (S[1] = '(') then
  begin
    Depth:= 0;
    while I <= Length(S) do
    begin
      if S[I] = '(' then Inc(Depth)
      else if S[I] = ')' then
      begin
        Dec(Depth);
        if Depth = 0 then Break;
      end;
      Inc(I);
    end;
    Inc(I);
  end;
  while (I <= Length(S)) and IsBlank(S[I]) do Inc(I);
  Result:= (I <= Length(S)) and (S[I] = ':');
end;

{ The write / member-access / call ref that starts at a position of AFileId. Asked per POSITION
  (idx_refs_file_line), never by loading every ref of the file: a pass reads a handful of positions
  in each of hundreds of files, and the slot copies of AddFlowAt jump between files (lane FIXR-C). }
function TIndirectCallResolver.FileRefAt(AFileId: Int64; ALine, ACol: Integer; out ARef: TFileRef): Boolean;
var
  Q: TFDQuery;
  R: TFileRef;
begin
  Result:= False;
  ARef  := Default(TFileRef);
  Q:= Query(if FHasMemberAccesses then SQL_FILE_REFS_MA else SQL_FILE_REFS);
  Q.ParamByName('f').AsLargeInt:= AFileId;
  Q.ParamByName('l').AsInteger := ALine;
  Q.ParamByName('c').AsInteger := ACol;
  Q.Open;
  try
    while not Q.Eof do
    begin
      R.Id        := Q.Fields[0].AsLargeInt;
      R.Kind      := Q.Fields[1].AsString;
      R.SymbolId  := Q.Fields[2].AsLargeInt;
      R.MemberId  := Q.Fields[5].AsLargeInt;
      R.AccessorId:= Q.Fields[6].AsLargeInt;
      { two refs at one position: keep the one that names a symbol }
      if (not Result) or ((ARef.SymbolId = 0) and (ARef.MemberId = 0)) then ARef:= R;
      Result:= True;
      Q.Next;
    end;
  finally
    Q.Close;
  end;
end;

{ The field a property reads / writes directly (its `read F` / `write F` specifier); 0 when the
  property has accessor methods only. }
function TIndirectCallResolver.FieldOfProperty(const AProp: TSymInfo): Int64;
var
  Q: TFDQuery;
begin
  Q:= Query(SQL_PROP_FIELD);
  Q.ParamByName('f').AsLargeInt:= AProp.FileId;
  Q.ParamByName('a').AsInteger := AProp.Line;
  Q.ParamByName('b').AsInteger := if AProp.EndLine >= AProp.Line then AProp.EndLine else AProp.Line;
  Result:= FirstId(Q);
end;

{ The slot a left-hand side stands for: the field behind a property when there is one (so the
  binding meets the calls of `FOnX(..)`), else the symbol itself; 0 = not a symbol of this index. }
function TIndirectCallResolver.CanonicalSlot(const ALhs: TFileRef; out AIsProperty: Boolean): Int64;
var
  S: TSymInfo;
begin
  AIsProperty:= False;
  Result:= if ALhs.SymbolId <> 0 then ALhs.SymbolId else ALhs.MemberId;
  if Result = 0 then Exit;
  S:= Sym(Result);
  if S.Kind <> KIND_PROPERTY then Exit;
  AIsProperty:= True;
  if (ALhs.AccessorId <> 0) and (Sym(ALhs.AccessorId).Kind = KIND_FIELD) then Exit(ALhs.AccessorId);
  var FieldId:= FieldOfProperty(S);
  if FieldId <> 0 then Result:= FieldId;
end;

function TIndirectCallResolver.LocalNamed(ARoutineId: Int64; const AName: string): Int64;
var
  Q: TFDQuery;
begin
  Q:= Query(SQL_LOCAL_NAMED);
  Q.ParamByName('p').AsLargeInt  := ARoutineId;
  Q.ParamByName('n').AsWideString:= AName;
  Result:= FirstId(Q);
end;

function TIndirectCallResolver.MemberNamed(AClassId: Int64; const AName: string): Int64;
var
  Q: TFDQuery;
begin
  Q:= Query(SQL_MEMBER_NAMED);
  Q.ParamByName('p').AsLargeInt  := AClassId;
  Q.ParamByName('n').AsWideString:= AName;
  Result:= FirstId(Q);
end;

{ The first ancestor of a class that is a symbol of this index; 0 at the end of the local chain. }
function TIndirectCallResolver.AncestorOf(AClassId: Int64): Int64;
var
  Q: TFDQuery;
begin
  if FAncestors.TryGetValue(AClassId, Result) then Exit;
  Result:= 0;
  Q:= Query(SQL_ANCESTOR);
  Q.ParamByName('s').AsLargeInt:= AClassId;
  Q.Open;
  try
    while (Result = 0) and not Q.Eof do
    begin
      if Sym(Q.Fields[0].AsLargeInt).Kind = KIND_CLASS then Result:= Q.Fields[0].AsLargeInt;
      Q.Next;
    end;
  finally
    Q.Close;
  end;
  FAncestors.Add(AClassId, Result);
end;

{ What the bare name AName means inside routine AEnclosingId of file AFileId, by Delphi scope
  order: parameters and locals of the routine and of the routines it is nested in, members of its
  class and of the class's ancestors in this index, unit-level symbols of the file, then an
  interface variable of a used unit (AByName: matched across units by name; 0 when two fit). }
function TIndirectCallResolver.ResolveName(AEnclosingId, AFileId: Int64; const AName: string;
  out AByName: Boolean): Int64;
var
  Q    : TFDQuery;
  Cur  : TSymInfo;
  Depth: Integer;
  Hits : Integer;
begin
  AByName:= False;
  Cur:= Sym(AEnclosingId);
  Depth:= 0;
  while (Cur.Id <> 0) and (Depth < CHAIN_MAX_DEPTH) and IsRoutineKind(Cur.Kind) do
  begin
    Result:= LocalNamed(Cur.Id, AName);
    if Result <> 0 then Exit;
    Cur:= Sym(Cur.ParentId);
    Inc(Depth);
  end;
  while (Cur.Id <> 0) and (Depth < CHAIN_MAX_DEPTH) and ((Cur.Kind = KIND_CLASS) or (Cur.Kind = KIND_RECORD)) do
  begin
    Result:= MemberNamed(Cur.Id, AName);
    if Result <> 0 then Exit;
    Cur:= Sym(AncestorOf(Cur.Id));
    Inc(Depth);
  end;
  Q:= Query(SQL_UNIT_LEVEL);
  Q.ParamByName('f').AsLargeInt  := AFileId;
  Q.ParamByName('n').AsWideString:= AName;
  Result:= FirstId(Q);
  if Result <> 0 then Exit;
  Q:= Query(SQL_USED_VARS);
  Q.ParamByName('f').AsLargeInt  := AFileId;
  Q.ParamByName('n').AsWideString:= AName;
  Q.Open;
  try
    Hits:= 0;
    while not Q.Eof do
    begin
      Result:= Q.Fields[0].AsLargeInt;
      Inc(Hits);
      Q.Next;
    end;
  finally
    Q.Close;
  end;
  if Hits = 1 then AByName:= True
  else Result:= 0;
end;

{ Every call ref `AName(..)` of the index with the symbol the name means at that site. Cached. }
function TIndirectCallResolver.CallsNamed(const AName: string): TList<TCallSite>;
var
  Q    : TFDQuery;
  Site : TCallSite;
  Files: TList<Int64>;
  I    : Integer;
begin
  if FCallsByName.TryGetValue(LowerCase(AName), Result) then Exit;
  Result:= TList<TCallSite>.Create;
  FCallsByName.Add(LowerCase(AName), Result);
  Files:= TList<Int64>.Create;
  try
    Q:= Query(SQL_CALLS_NAMED);
    Q.ParamByName('n').AsWideString:= AName;
    Q.Open;
    try
      while not Q.Eof do
      begin
        Site.RefId   := Q.Fields[0].AsLargeInt;
        Site.SlotId  := Q.Fields[2].AsLargeInt;
        Site.CallerId:= Q.Fields[3].AsLargeInt;
        Site.ByName  := False;
        Result.Add(Site);
        Files.Add(Q.Fields[1].AsLargeInt);
        Q.Next;
      end;
    finally
      Q.Close;
    end;
    for I:= 0 to Result.Count - 1 do
    begin
      Site:= Result[I];
      if Site.SlotId <> 0 then Continue; // the calls stage already bound the name
      Site.SlotId:= ResolveName(Site.CallerId, Files[I], AName, Site.ByName);
      Result[I]:= Site;
    end;
  finally
    Files.Free;
  end;
end;

{ The symbols a call can name to reach slot ASlotId: the slot, and -- for a field -- every
  property of its class that reads or writes it directly. }
procedure TIndirectCallResolver.SlotAliases(ASlotId: Int64; AIds: TList<Int64>; ANames: TList<string>);
var
  Q: TFDQuery;
  S: TSymInfo;
begin
  S:= Sym(ASlotId);
  AIds.Add(ASlotId);
  ANames.Add(S.Name);
  if S.Kind <> KIND_FIELD then Exit;
  Q:= Query(SQL_FIELD_PROPS);
  Q.ParamByName('s').AsLargeInt:= ASlotId;
  Q.ParamByName('c').AsLargeInt:= S.ParentId;
  Q.Open;
  try
    while not Q.Eof do
    begin
      if not AIds.Contains(Q.Fields[0].AsLargeInt) then
      begin
        AIds.Add(Q.Fields[0].AsLargeInt);
        if ANames.IndexOf(Q.Fields[1].AsString) < 0 then ANames.Add(Q.Fields[1].AsString);
      end;
      Q.Next;
    end;
  finally
    Q.Close;
  end;
end;

procedure TIndirectCallResolver.LoadCandidates(ACands: TList<TCandidate>);
var
  Q: TFDQuery;
  C: TCandidate;
begin
  Q:= Query(SQL_CANDIDATES);
  Q.Open;
  try
    while not Q.Eof do
    begin
      C.FileId  := Q.Fields[0].AsLargeInt;
      C.Line    := Q.Fields[1].AsInteger;
      C.Col     := Q.Fields[2].AsInteger;
      C.Name    := Q.Fields[3].AsString;
      C.TargetId:= Q.Fields[4].AsLargeInt;
      ACands.Add(C);
      Q.Next;
    end;
  finally
    Q.Close;
  end;
end;

procedure TIndirectCallResolver.AddBind(const ABind: TBind);
begin
  FBinds.Add(ABind);
  Inc(FCounters.Binds);
end;

{ `<lhs> := [@]Routine`: AAssignAt = index of the ':' on ALine. }
procedure TIndirectCallResolver.BindAssignment(const ACand: TCandidate; const ALine: string; AAssignAt: Integer;
  AHasAt: Boolean);
var
  E, K, V   : Integer;
  Lhs       : TFileRef;
  B         : TBind;
  IsProperty: Boolean;
  Slot      : TSymInfo;
  Proven    : Boolean;
begin
  E:= SkipBlanksBack(ALine, AAssignAt - 1);
  if (E < 1) or not IsIdentChar(ALine[E]) then
  begin
    Inc(FCounters.Unread); // an indexed or dereferenced target: Items[I]:= Handler
    Exit;
  end;
  K:= E;
  while (K >= 1) and IsIdentChar(ALine[K]) do Dec(K);
  V:= K;
  while (V >= 1) and (IsIdentChar(ALine[V]) or (ALine[V] = '.')) do Dec(V);
  B:= Default(TBind);
  B.Via:= Copy(ALine, V + 1, E - V);
  while (B.Via <> '') and (B.Via[1] = '.') do Delete(B.Via, 1, 1);
  B.TargetId:= ACand.TargetId;
  B.FileId  := ACand.FileId;
  B.Line    := ACand.Line;
  B.Col     := ACand.Col;
  FileRefAt(ACand.FileId, ACand.Line, K + 1, Lhs);
  B.SlotId:= CanonicalSlot(Lhs, IsProperty);
  Slot:= Sym(B.SlotId);
  if B.SlotId = 0 then
  begin
    { not a symbol of this index: a member of a library class, or an inherited / with-scoped name }
    B.Kind:= if (Lhs.Kind = REF_MEMBER_ACCESS) or B.Via.Contains('.') or
                (Copy(B.Via, 1, Length(EVENT_PREFIX)) = EVENT_PREFIX) then IE_KIND_EVENT else IE_KIND_METHOD_POINTER;
  end
  else if IsProperty then B.Kind:= IE_KIND_EVENT
  else if (Slot.Kind = KIND_FIELD) or (Slot.Kind = KIND_VAR) or (Slot.Kind = KIND_LOCAL) or (Slot.Kind = KIND_PARAM) then
    B.Kind:= IE_KIND_METHOD_POINTER
  else
  begin
    Inc(FCounters.Unread); // `FuncName:= Handler` and other targets that are not a slot
    Exit;
  end;
  Proven:= AHasAt or not RoutineHasResult(Sym(ACand.TargetId));
  if (not Proven) and (B.SlotId <> 0) then
    { the type as declared on the symbol that was written: a property carries it like a field }
    Proven:= IsProceduralType(Sym(if Lhs.SymbolId <> 0 then Lhs.SymbolId else Lhs.MemberId).Signature);
  if not Proven then
  begin
    Inc(FCounters.Unproven);
    Exit;
  end;
  AddBind(B);
end;

{ Reads the argument list around position AArgAt (the '(' or ',' before an argument) of ALine:
  the callee name, and the callee's parameter the argument is passed to (0 when the callee is not
  a routine of this index or has no parameter at that position).
  arUnread: the list opens on another line or is not a call ([A, B], Foo<T>(..));
  arNotACall: a cast, a keyword, or a callee that only tests an address (Assigned). }
function TIndirectCallResolver.ParamOfArgument(AFileId: Int64; ALineNo: Integer; const ALine: string;
  AArgAt: Integer; out ACallee: string; out AParamId: Int64): TArgumentRead;
var
  I, E, K : Integer;
  Depth   : Integer;
  ArgIndex: Integer;
  Skip    : string;
  CallRef : TFileRef;
  Q       : TFDQuery;
  Routine : Int64;
begin
  ACallee := '';
  AParamId:= 0;
  { back to the '(' that opens the argument list, counting the arguments before this one }
  I:= AArgAt;
  Depth:= 0;
  ArgIndex:= 0;
  while I >= 1 do
  begin
    if ALine[I] = QUOTE then
    begin
      Dec(I);
      while (I >= 1) and (ALine[I] <> QUOTE) do Dec(I);
    end
    else if (ALine[I] = ')') or (ALine[I] = ']') then Inc(Depth)
    else if (ALine[I] = '(') or (ALine[I] = '[') then
    begin
      if Depth = 0 then Break;
      Dec(Depth);
    end
    else if (ALine[I] = ',') and (Depth = 0) then Inc(ArgIndex);
    Dec(I);
  end;
  E:= if I >= 1 then SkipBlanksBack(ALine, I - 1) else 0;
  if (I < 1) or (ALine[I] <> '(') or (E < 1) or not IsIdentChar(ALine[E]) then Exit(arUnread);
  K:= E;
  while (K >= 1) and IsIdentChar(ALine[K]) do Dec(K);
  ACallee:= Copy(ALine, K + 1, E - K);
  Result:= arNotACall;
  for Skip in NOT_A_CALLBACK_TAKER do
    if SameText(ACallee, Skip) then Exit;
  if not FileRefAt(AFileId, ALineNo, K + 1, CallRef) then Exit;
  Result:= arCall;
  Q:= Query(SQL_CALL_TARGET);
  Q.ParamByName('r').AsLargeInt:= CallRef.Id;
  Routine:= FirstId(Q);
  if Routine = 0 then Exit;
  Q:= Query(SQL_PARAM_AT);
  Q.ParamByName('p').AsLargeInt:= Routine;
  Q.ParamByName('o').AsInteger := ArgIndex;
  AParamId:= FirstId(Q);
end;

{ `Callee(.., [@]Routine, ..)`: AArgAt = index of the '(' or ',' before the argument on ALine. }
procedure TIndirectCallResolver.BindArgument(const ACand: TCandidate; const ALine: string; AArgAt: Integer;
  AHasAt: Boolean);
var
  Callee : string;
  ParamId: Int64;
  B      : TBind;
  Proven : Boolean;
begin
  case ParamOfArgument(ACand.FileId, ACand.Line, ALine, AArgAt, Callee, ParamId) of
    arUnread:
      begin
        Inc(FCounters.Unread);
        Exit;
      end;
    arNotACall: Exit;
  end;
  B:= Default(TBind);
  B.Kind    := IE_KIND_CALLBACK_ARG;
  B.Via     := Callee;
  B.TargetId:= ACand.TargetId;
  B.FileId  := ACand.FileId;
  B.Line    := ACand.Line;
  B.Col     := ACand.Col;
  Proven:= AHasAt or not RoutineHasResult(Sym(ACand.TargetId));
  if ParamId <> 0 then
  begin
    { the parameter is the slot: its calls inside the callee are the call sites }
    B.SlotId:= ParamId;
    B.Via   := Sym(ParamId).Name;
    if not Proven then Proven:= IsProceduralType(Sym(ParamId).Signature);
  end;
  if not Proven then
  begin
    Inc(FCounters.Unproven);
    Exit;
  end;
  AddBind(B);
end;

{ One read of slot AFromSlot at a position: `Other:= Slot` adds Other's slot to AInto,
  `Callee(.., Slot, ..)` the callee's parameter. Anything else (a call, a test) adds nothing. }
procedure TIndirectCallResolver.AddFlowAt(AFromSlot, AFileId: Int64; ALineNo, ACol: Integer; const AName: string;
  AInto: TList<Int64>);
var
  Lines : TArray<string>;
  Line  : string;
  HasAt : Boolean;
  At, E, K: Integer;
  Lhs   : TFileRef;
  IsProp: Boolean;
  Callee: string;
  Slot  : Int64;
begin
  Lines:= LinesOf(AFileId);
  if FStaleFiles.ContainsKey(AFileId) or (ALineNo < 1) or (ALineNo > Length(Lines)) then Exit;
  Line:= Lines[ALineNo - 1];
  if not SameText(Copy(Line, ACol, Length(AName)), AName) then Exit;
  Slot:= 0;
  case ClassifySite(Line, ACol, Length(AName), HasAt, At) of
    ssAssign:
      begin
        E:= SkipBlanksBack(Line, At - 1);
        K:= E;
        while (K >= 1) and IsIdentChar(Line[K]) do Dec(K);
        if (E >= 1) and (K < E) and FileRefAt(AFileId, ALineNo, K + 1, Lhs) then Slot:= CanonicalSlot(Lhs, IsProp);
      end;
    ssArgument: ParamOfArgument(AFileId, ALineNo, Line, At, Callee, Slot);
  end;
  if (Slot <> 0) and (Slot <> AFromSlot) and not AInto.Contains(Slot) then AInto.Add(Slot);
end;

{ The slots the value of ASlotId is copied into directly. Cached; the list is owned by FFlows. }
function TIndirectCallResolver.FlowsOf(ASlotId: Int64): TList<Int64>;
var
  Ids  : TList<Int64>;
  Names: TList<string>;
  Reads: TList<TCandidate>;
  C    : TCandidate;
  Id   : Int64;
  Pass : Integer;
  Q    : TFDQuery;
begin
  if FFlows.TryGetValue(ASlotId, Result) then Exit;
  Result:= TList<Int64>.Create;
  FFlows.Add(ASlotId, Result);
  Ids  := TList<Int64>.Create;
  Names:= TList<string>.Create;
  Reads:= TList<TCandidate>.Create;
  try
    SlotAliases(ASlotId, Ids, Names);
    for Id in Ids do
      for Pass:= 0 to 1 do
      begin
        if (Pass = 1) and not FHasMemberAccesses then Continue;
        Q:= Query(if Pass = 0 then SQL_READS_OF else SQL_MEMBER_READS_OF);
        Q.ParamByName('s').AsLargeInt:= Id;
        Q.Open;
        try
          while not Q.Eof do
          begin
            C:= Default(TCandidate);
            C.FileId:= Q.Fields[0].AsLargeInt;
            C.Line  := Q.Fields[1].AsInteger;
            C.Col   := Q.Fields[2].AsInteger;
            C.Name  := Q.Fields[3].AsString;
            Reads.Add(C);
            Q.Next;
          end;
        finally
          Q.Close;
        end;
      end;
    for C in Reads do AddFlowAt(ASlotId, C.FileId, C.Line, C.Col, C.Name, Result);
  finally
    Reads.Free;
    Names.Free;
    Ids.Free;
  end;
end;

{ ASlotId and every slot its value flows into, nearest first, each once. }
procedure TIndirectCallResolver.SlotClosure(ASlotId: Int64; AInto: TList<Int64>);
var
  Head, LevelEnd, Depth: Integer;
  Next: Int64;
begin
  AInto.Add(ASlotId);
  Head:= 0;
  Depth:= 0;
  while (Head < AInto.Count) and (Depth < FLOW_MAX_DEPTH) do
  begin
    LevelEnd:= AInto.Count;
    while Head < LevelEnd do
    begin
      for Next in FlowsOf(AInto[Head]) do
        if not AInto.Contains(Next) then AInto.Add(Next);
      Inc(Head);
    end;
    Inc(Depth);
  end;
end;

{ The class symbol named AName: the one declared in APreferPath when there is one, else the only
  one of the index (AByName); 0 when there is none or several. A forward declaration's stub row is
  not a class (SQL_CLASS_NAMED), so a forward-declared class counts once, by its body. }
function TIndirectCallResolver.ClassNamed(const AName, APreferPath: string; out AByName: Boolean): Int64;
var
  Q   : TFDQuery;
  Hits: Integer;
  Only: Int64;
begin
  Result := 0;
  AByName:= False;
  if AName = '' then Exit;
  Hits:= 0;
  Only:= 0;
  Q:= Query(SQL_CLASS_NAMED);
  Q.ParamByName('n').AsWideString:= AName;
  Q.Open;
  try
    while (Result = 0) and not Q.Eof do
    begin
      Inc(Hits);
      Only:= Q.Fields[0].AsLargeInt;
      if (APreferPath <> '') and SameText(Q.Fields[1].AsString, APreferPath) then Result:= Only;
      Q.Next;
    end;
  finally
    Q.Close;
  end;
  if (Result = 0) and (Hits = 1) then
  begin
    Result := Only;
    AByName:= True;
  end;
end;

{ The routine AName of class AClassId or of its nearest ancestor in this index that declares it. }
function TIndirectCallResolver.RoutineInChain(AClassId: Int64; const AName: string): Int64;
var
  Q    : TFDQuery;
  Cls  : Int64;
  Depth: Integer;
begin
  var Key: string:= 'r' + IntToStr(AClassId) + #1 + AName;
  if FChainMemo.TryGetValue(Key, Result) then Exit;
  Result:= 0;
  Cls   := AClassId;
  Depth := 0;
  while (Result = 0) and (Cls <> 0) and (Depth < CHAIN_MAX_DEPTH) do
  begin
    Q:= Query(SQL_ROUTINE_NAMED);
    Q.ParamByName('p').AsLargeInt  := Cls;
    Q.ParamByName('n').AsWideString:= AName;
    Result:= FirstId(Q);
    Cls:= AncestorOf(Cls);
    Inc(Depth);
  end;
  FChainMemo.Add(Key, Result);
end;

{ The slot behind event property APropName of the component class AClassName, when that class is
  the only class of that name in this index: the field the property reads / writes, else the
  property; 0 for a library component. }
function TIndirectCallResolver.SlotOfComponentEvent(const AClassName, APropName: string): Int64;
begin
  Result:= 0;
  if APropName = '' then Exit;
  var Key: string:= 's' + AClassName + #1 + APropName;
  if FChainMemo.TryGetValue(Key, Result) then Exit;
  Result:= SlotOfComponentEventUncached(AClassName, APropName);
  FChainMemo.Add(Key, Result);
end;

function TIndirectCallResolver.SlotOfComponentEventUncached(const AClassName, APropName: string): Int64;
var
  Cls     : Int64;
  MemberId: Int64;
  Depth   : Integer;
  ByName  : Boolean;
  Member  : TSymInfo;
begin
  Result:= 0;
  Cls:= ClassNamed(AClassName, '', ByName);
  MemberId:= 0;
  Depth:= 0;
  while (MemberId = 0) and (Cls <> 0) and (Depth < CHAIN_MAX_DEPTH) do
  begin
    MemberId:= MemberNamed(Cls, APropName);
    Cls:= AncestorOf(Cls);
    Inc(Depth);
  end;
  Member:= Sym(MemberId);
  if Member.Kind <> KIND_PROPERTY then Exit;
  Result:= FieldOfProperty(Member);
  if Result = 0 then Result:= MemberId;
end;

{ `OnClick = Button1Click` in a .dfm: the handler is the method of the form class (the class the
  root object names, declared in the .pas beside the .dfm). The framework fires the event, so the
  row has no call site -- unless the component's class is in this index and calls the field behind
  that event property itself. }
procedure TIndirectCallResolver.CollectDfmBinds;
var
  Q         : TFDQuery;
  Cands     : TList<TCandidate>;
  C         : TCandidate;
  B         : TBind;
  FormFile  : Int64;
  FormClass : Int64;
  FormByName: Boolean;
  ObjName   : string;
  PropName  : string;
  OwnerClass: string;
begin
  Cands:= TList<TCandidate>.Create;
  try
    Q:= Query(SQL_DFM_EVENTS);
    Q.Open;
    try
      while not Q.Eof do
      begin
        C:= Default(TCandidate);
        C.FileId:= Q.Fields[0].AsLargeInt;
        C.Line  := Q.Fields[1].AsInteger;
        C.Col   := Q.Fields[2].AsInteger;
        C.Name  := Q.Fields[3].AsString;
        Cands.Add(C);
        Q.Next;
      end;
    finally
      Q.Close;
    end;
    FormFile  := 0;
    FormClass := 0;
    FormByName:= False;
    for C in Cands do
    begin
      if C.FileId <> FormFile then
      begin
        FormFile:= C.FileId;
        Q:= Query(SQL_DFM_ROOT);
        Q.ParamByName('f').AsLargeInt:= C.FileId;
        Q.Open;
        try
          OwnerClass:= if Q.Eof then '' else Q.Fields[0].AsString;
        finally
          Q.Close;
        end;
        FormClass:= ClassNamed(OwnerClass, TPath.ChangeExtension(FStore.GetFilePath(C.FileId), PAS_EXT), FormByName);
      end;
      B:= Default(TBind);
      B.TargetId:= RoutineInChain(FormClass, C.Name);
      if B.TargetId = 0 then
      begin
        Inc(FCounters.Unread); // no form class in this index, or the handler is inherited from a library class
        Continue;
      end;
      B.Kind  := IE_KIND_DFM_EVENT;
      B.FileId:= C.FileId;
      B.Line  := C.Line;
      B.Col   := C.Col;
      B.ByName:= FormByName;
      ObjName   := '';
      PropName  := '';
      OwnerClass:= '';
      if FHasDfmProperties then
      begin
        Q:= Query(SQL_DFM_PROPERTY);
        Q.ParamByName('f').AsLargeInt  := C.FileId;
        Q.ParamByName('l').AsInteger   := C.Line;
        Q.ParamByName('v').AsWideString:= C.Name;
        Q.Open;
        try
          if not Q.Eof then
          begin
            ObjName   := Q.Fields[0].AsString;
            PropName  := Q.Fields[1].AsString;
            OwnerClass:= Q.Fields[2].AsString;
          end;
        finally
          Q.Close;
        end;
      end;
      B.Via:= if ObjName <> '' then ObjName + '.' + PropName else PropName;
      { a component class of this index: the event property's field is a slot with call sites }
      B.SlotId:= SlotOfComponentEvent(OwnerClass, PropName);
      B.SlotByName:= B.SlotId <> 0; // the component class was found by its name
      AddBind(B);
    end;
  finally
    Cands.Free;
  end;
end;

procedure TIndirectCallResolver.CollectBinds;
var
  Cands: TList<TCandidate>;
  C    : TCandidate;
  Lines: TArray<string>;
  Line : string;
  HasAt: Boolean;
  At   : Integer;
begin
  Cands:= TList<TCandidate>.Create;
  try
    LoadCandidates(Cands);
    for C in Cands do
    begin
      Lines:= LinesOf(C.FileId);
      if FStaleFiles.ContainsKey(C.FileId) then
      begin
        Inc(FCounters.Stale);
        Continue;
      end;
      if (C.Line < 1) or (C.Line > Length(Lines)) then Continue;
      Line:= Lines[C.Line - 1];
      if not SameText(Copy(Line, C.Col, Length(C.Name)), C.Name) then Continue; // not the bytes that were indexed
      case ClassifySite(Line, C.Col, Length(C.Name), HasAt, At) of
        ssAssign  : BindAssignment(C, Line, At, HasAt);
        ssArgument: BindArgument(C, Line, At, HasAt);
      end;
    end;
  finally
    Cands.Free;
  end;
end;

procedure TIndirectCallResolver.AddEdge(const ABind: TBind; const ASite: TCallSite);
var
  E  : TIndirectEdgeRow;
  Key: string;
begin
  Key:= Format('%d|%d|%s|%d|%d|%d', [ASite.RefId, ABind.TargetId, ABind.Kind, ABind.FileId, ABind.Line, ABind.Col]);
  if FEdgeKeys.ContainsKey(Key) then Exit;
  FEdgeKeys.Add(Key, True);
  E:= Default(TIndirectEdgeRow);
  E.RefId     := ASite.RefId;
  E.CallerId  := ASite.CallerId;
  E.TargetId  := ABind.TargetId;
  E.Kind      := ABind.Kind;
  E.ViaText   := ABind.Via;
  E.BindFileId:= ABind.FileId;
  E.BindLine  := ABind.Line;
  E.BindCol   := ABind.Col;
  E.Confidence:= if ABind.ByName or ASite.ByName or (ABind.SlotByName and (ASite.RefId <> 0)) then IE_CONF_BY_NAME
    else IE_CONF_RESOLVED;
  FEdges.Add(E);
  if      ABind.Kind = IE_KIND_METHOD_POINTER then Inc(FCounters.MethodPointer)
  else if ABind.Kind = IE_KIND_EVENT          then Inc(FCounters.Event)
  else if ABind.Kind = IE_KIND_DFM_EVENT      then Inc(FCounters.DfmEvent)
  else if ABind.Kind = IE_KIND_CALLBACK_ARG   then Inc(FCounters.CallbackArg);
end;

{ Pairs every binding with every call through its slot and through the slots that slot is copied
  into; a binding without any yields the RefId = 0 row. }
procedure TIndirectCallResolver.EmitBinds;
var
  B     : TBind;
  Slots : TList<Int64>;
  Ids   : TList<Int64>;
  Names : TList<string>;
  Slot  : Int64;
  Name  : string;
  Site  : TCallSite;
  NoSite: TCallSite;
  Before: Integer;
begin
  NoSite:= Default(TCallSite);
  Slots:= TList<Int64>.Create;
  Ids  := TList<Int64>.Create;
  Names:= TList<string>.Create;
  try
    for B in FBinds do
    begin
      Before:= FEdges.Count;
      Slots.Clear;
      if B.SlotId <> 0 then SlotClosure(B.SlotId, Slots);
      for Slot in Slots do
      begin
        Ids.Clear;
        Names.Clear;
        SlotAliases(Slot, Ids, Names);
        for Name in Names do
          for Site in CallsNamed(Name) do
            if (Site.SlotId <> 0) and Ids.Contains(Site.SlotId) then AddEdge(B, Site);
      end;
      if FEdges.Count = Before then
      begin
        Inc(FCounters.NoSite);
        AddEdge(B, NoSite);
      end;
    end;
  finally
    Names.Free;
    Ids.Free;
    Slots.Free;
  end;
end;

procedure TIndirectCallResolver.Run;
begin
  FCounters:= Default(TIndirectCounters);
  FBinds.Clear;
  FEdges.Clear;
  FEdgeKeys.Clear;
  FFlows.Clear;
  FHasMemberAccesses:= TableExists(TABLE_MEMBER_ACCESSES);
  FHasDfmProperties := TableExists(TABLE_DFM_PROPERTIES) and TableExists(TABLE_DFM_OBJECTS);
  CollectBinds;
  CollectDfmBinds;
  EmitBinds;
end;

/// <summary>The TIndirectEdgesHook of this unit: runs TIndirectCallResolver over AStore.</summary>
/// <param name="AStore">The project store. Must be the SQLite store (TSQLiteSymbolStore); any other
/// implementation yields no rows.</param>
/// <param name="AExtraStores">The library stores of the run; may be nil. Non-SQLite entries are skipped.</param>
/// <returns>Every indirect edge of the index; empty when AStore is not a SQLite store.</returns>
/// <remarks>Registered with TIndexPassHooks.RegisterIndirectEdges by this unit's initialization.
/// Set the environment variable DRAGLINT_INDIRECT_LOG=1 to print the counters line to stdout.</remarks>
function CollectIndirectEdges(const AStore: ISymbolStore; const AExtraStores: TArray<ISymbolStore>): TArray<TIndirectEdgeRow>;
var
  Res  : TIndirectCallResolver;
  Extra: TList<TFDConnection>;
  St   : ISymbolStore;
  C    : TIndirectCounters;
begin
  Result:= nil;
  if (AStore as TObject) is not TSQLiteSymbolStore then Exit;
  Extra:= TList<TFDConnection>.Create;
  try
    for St in AExtraStores do
      if (St <> nil) and ((St as TObject) is TSQLiteSymbolStore) then
        Extra.Add(TSQLiteSymbolStore(St as TObject).GetConnection);
    Res:= TIndirectCallResolver.Create(AStore, TSQLiteSymbolStore(AStore as TObject).GetConnection, Extra.ToArray);
    try
      Res.Run;
      Result:= Res.Edges;
      if GetEnvironmentVariable(INDIRECT_LOG_ENV) = '1' then
      begin
        C:= Res.Counters;
        Writeln(Format('indirect: method-pointer=%d event=%d dfm-event=%d callback-arg=%d binds=%d ' +
          'declined: no-site=%d unproven=%d unread=%d stale=%d',
          [C.MethodPointer, C.Event, C.DfmEvent, C.CallbackArg, C.Binds, C.NoSite, C.Unproven, C.Unread, C.Stale]));
      end;
    finally
      Res.Free;
    end;
  finally
    Extra.Free;
  end;
end;

initialization
  TIndexPassHooks.RegisterIndirectEdges(CollectIndirectEdges);

end.
