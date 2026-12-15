unit DRagLint.V156.TAINTEXC.Support;

{ Wave v156 lane FA-2 -- helpers of DRagLint.V156.TAINTEXC (private to the lane): the join of a
  raise row (data_flows dst_kind 'raise') to a handler source (src_kind 'except'). The extractor
  (DRagLint.Index.DataFlowExc) writes the two sides and does NOT join them; this unit joins them
  by exception class (name or ancestry) and by reachability over the resolved call edges.
  All .pas source: strict 7-bit ASCII, CRLF line endings, no BOM. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model  // dl:ok uses-global-census@64a5 -- the named constants are the whole contract this unit draws; the unit pair travels together
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>Call-edge hops followed from a handler's routine when looking for the routines whose
  /// raise can reach it.</summary>
  TAINTEXC_MAX_DEPTH = 12;
  /// <summary>Routines visited per handler routine before the search stops (the answer is then
  /// short, never wrong).</summary>
  TAINTEXC_MAX_NODES = 4000;
  /// <summary>The root exception class: a handler of it catches every raised class.</summary>
  TAINTEXC_ROOT_CLASS = 'Exception';

type
  /// <summary>Joins raise rows to handler sources: which raised class a handler catches, which
  /// routines a handler's routine can reach, and which ordinary argument row a raise row mirrors.</summary>
  /// <remarks>
  /// Owns two caches for one check run; holds the stores by reference. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V156.TAINTEXC.pas) ?, DRagLint.V156.TAINTEXC.TExcRun.CollectLinks (DRagLint.V156.TAINTEXC.pas), DRagLint.V156.TAINTEXC.TExcRun.Create (DRagLint.V156.TAINTEXC.pas)</para>
  /// <para>Used in units: DRagLint.V156.TAINTEXC</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTaintExcJoin = class
  private
    FStore   : ISymbolStore;
    FLibStore: ISymbolStore;
    FCallees : TDictionary<Int64, TArray<Int64>>;
    FCatches : TDictionary<string, Boolean>;
    /// <param name="ARoutineId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;Int64&gt;</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.Reachable (DRagLint.V156.TAINTEXC.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetCallEdgesFromSymbol, DRagLint.Core.Model.CallEdgesOnly, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FCallees, FStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetCallEdgesFromSymbol"/>
    /// <seealso cref="DRagLint.Core.Model.CallEdgesOnly"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.Catches"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CalleesOf(ARoutineId: Int64): TArray<Int64>;
  public
    /// <summary>Creates the join over one project store and an optional library store.</summary>
    /// <param name="AStore">The project index; not nil.</param>
    /// <param name="ALibStore">The library index (ancestry of library exception classes); may be nil.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.TAINTEXC.TExcRun.Create (DRagLint.V156.TAINTEXC.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FStore, FLibStore, FCallees, FCatches</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.CalleesOf"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.Catches"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.CtorArgRow"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AStore, ALibStore: ISymbolStore);
    /// <summary>Frees the caches.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FCatches, FCallees</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.CalleesOf"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.Catches"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.Create"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.CtorArgRow"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.LeafOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>The last dot-separated segment of a class name ('uX.EProbe' gives 'EProbe').</summary>
    /// <param name="AName">A class name, bare or unit-qualified.</param>
    /// <returns>The leaf name; AName itself when it has no dot.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.Catches (DRagLint.V156.TAINTEXC.Support.pas)</para>
    /// <para>Calls: Copy, System.SysUtils.LastDelimiter</para>
    /// <para>Returns: if P &gt; 0 then Copy(AName, P + 1)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.LastDelimiter"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.CalleesOf"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.Catches"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.Create"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.CtorArgRow"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function LeafOf(const AName: string): string; static;
    /// <summary>True when a handler of class AHandled catches a raise of class ARaised.</summary>
    /// <param name="AHandled">The on-clause class; '' = a bare except / ExceptObject (catches all).</param>
    /// <param name="ARaised">The raised class (raise row dst_name); '' = a re-raise, never joined.</param>
    /// <param name="ARaiseFileId">files.id of the raise site (scope of the ancestry lookup).</param>
    /// <returns>True for the same leaf name (case-insensitive), a handler of the root class, or
    /// ARaised descending from AHandled in the project or the library index.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.TAINTEXC.TExcRun.CollectLinks (DRagLint.V156.TAINTEXC.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.IsDescendantOf, DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.LeafOf, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.IntToStr/1, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Returns: FStore.IsDescendantOf(R, H, ARaiseFileId); FLibStore.IsDescendantOf(R, H, 0)</para>
    /// <para>Reads: FCatches, FStore, FLibStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.IsDescendantOf"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.LeafOf"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.IntToStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Catches(const AHandled, ARaised: string; ARaiseFileId: Int64): Boolean;
    /// <summary>The routines whose raise can reach a handler inside routine AFrom: AFrom itself and
    /// every routine it calls, transitively, over the resolved call edges.</summary>
    /// <param name="AFrom">symbols.id of the handler's routine.</param>
    /// <returns>AFrom first, then the callees breadth-first; at most TAINTEXC_MAX_NODES ids and
    /// TAINTEXC_MAX_DEPTH hops. Unresolved and run-time dispatched calls are not followed.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.TAINTEXC.TExcRun.CollectLinks (DRagLint.V156.TAINTEXC.pas)</para>
    /// <para>Calls: DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.CalleesOf, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0</para>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.CalleesOf"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.Catches"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Reachable(AFrom: Int64): TArray<Int64>;
    /// <summary>Finds the ordinary argument row a raise row mirrors: the same source flowing into
    /// the same argument position of the exception constructor call of that raise statement.</summary>
    /// <param name="ARaise">A dst_kind 'raise' row with dst_index >= 0.</param>
    /// <param name="ARows">Every data_flows row of the raising routine.</param>
    /// <param name="AArg">The matching dst_kind 'arg' row; a zeroed row when none.</param>
    /// <returns>True when a row was found.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V156.TAINTEXC.TExcRun.CollectLinks (DRagLint.V156.TAINTEXC.pas)</para>
    /// <para>Calls: Default, System.StrUtils.EndsText, System.SysUtils.SameText/2</para>
    /// <para>Returns: False; True</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 18 lines (full implementation)</para>
    /// <para>Mutates: AArg (out)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.StrUtils.EndsText"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.CalleesOf"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.Catches"/>
    /// <seealso cref="DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CtorArgRow(const ARaise: TDataFlowRow; const ARows: TArray<TDataFlowRow>;
                              out AArg: TDataFlowRow): Boolean; static;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  ;

constructor TTaintExcJoin.Create(const AStore, ALibStore: ISymbolStore);
begin
  inherited Create;
  FStore   := AStore;
  FLibStore:= ALibStore;
  FCallees := TDictionary<Int64, TArray<Int64>>.Create;
  FCatches := TDictionary<string, Boolean>.Create;
end;

destructor TTaintExcJoin.Destroy;
begin
  FCatches.Free;
  FCallees.Free;
  inherited;
end;

class function TTaintExcJoin.LeafOf(const AName: string): string;
var
  P: Integer;
begin
  P:= LastDelimiter('.', AName);
  Result:= if P > 0 then Copy(AName, P + 1) else AName;
end;

function TTaintExcJoin.Catches(const AHandled, ARaised: string; ARaiseFileId: Int64): Boolean;
var
  H, R, Key: string;
begin
  H:= LeafOf(AHandled);
  R:= LeafOf(ARaised);
  if R = '' then Exit(False);
  if (H = '') or SameText(H, TAINTEXC_ROOT_CLASS) or SameText(H, R) then Exit(True);
  Key:= LowerCase(H + '|' + R) + '|' + IntToStr(ARaiseFileId);
  if FCatches.TryGetValue(Key, Result) then Exit;
  Result:= FStore.IsDescendantOf(R, H, ARaiseFileId);
  if not Result and (FLibStore <> nil) then Result:= FLibStore.IsDescendantOf(R, H, 0);
  FCatches.Add(Key, Result);
end;

function TTaintExcJoin.CalleesOf(ARoutineId: Int64): TArray<Int64>;
var
  Edge: TCallEdge;
begin
  if FCallees.TryGetValue(ARoutineId, Result) then Exit;
  Result:= nil;
  for Edge in CallEdgesOnly(FStore.GetCallEdgesFromSymbol(ARoutineId)) do
    if Edge.TargetSymbolId > 0 then Result:= Result + [Edge.TargetSymbolId];
  FCallees.Add(ARoutineId, Result);
end;

function TTaintExcJoin.Reachable(AFrom: Int64): TArray<Int64>;
var
  Seen    : TDictionary<Int64, Boolean>;
  Level   : TArray<Int64>;
  Next    : TArray<Int64>;
  Id, Tgt : Int64;
  Depth   : Integer;
begin
  Result:= [AFrom];
  Seen:= TDictionary<Int64, Boolean>.Create;
  try
    Seen.Add(AFrom, True);
    Level:= [AFrom];
    Depth:= 0;
    while (Level <> nil) and (Depth < TAINTEXC_MAX_DEPTH) do
    begin
      Next:= nil;
      for Id in Level do
        for Tgt in CalleesOf(Id) do
        begin
          if Seen.ContainsKey(Tgt) or (Seen.Count >= TAINTEXC_MAX_NODES) then Continue;
          Seen.Add(Tgt, True);
          Next:= Next + [Tgt];
        end;
      Result:= Result + Next;
      Level := Next;
      Inc(Depth);
    end;
  finally
    Seen.Free;
  end;
end;

class function TTaintExcJoin.CtorArgRow(const ARaise: TDataFlowRow; const ARows: TArray<TDataFlowRow>;
                                        out AArg: TDataFlowRow): Boolean;
var
  Row: TDataFlowRow;
begin
  Result:= False;
  AArg  := Default(TDataFlowRow);
  for Row in ARows do
  begin
    if (Row.DstKind <> DF_DST_ARG) or (Row.DstIndex <> ARaise.DstIndex) or (Row.DstLine < ARaise.DstLine) then Continue;
    if (Row.SrcKind <> ARaise.SrcKind) or (Row.SrcLine <> ARaise.SrcLine) or (Row.SrcCol <> ARaise.SrcCol) then Continue;
    if (Row.SrcIndex <> ARaise.SrcIndex) or not SameText(Row.SrcName, ARaise.SrcName) then Continue;
    if not EndsText(ARaise.DstName, Row.DstReceiver) then Continue;
    { the nearest constructor call after the raise keyword is the raised one }
    if Result and ((Row.DstLine > AArg.DstLine) or ((Row.DstLine = AArg.DstLine) and (Row.DstCol >= AArg.DstCol))) then Continue;
    AArg  := Row;
    Result:= True;
  end;
end;

end.
