unit DRagLint.Wiring;

/// <summary>
///   Shared builder for the "wiring" view (Spring4D DI + DFM event edges), used by
///   BOTH the CLI `wiring` command and the MCP `get_wiring` tool so the two
///   surfaces always return identical data.
/// </summary>
interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces;

/// <summary>Drops the UNBOUND DFM event bindings that belong to a form class unrelated to AOwnerClass.</summary>
/// <param name="AStore">Open symbol store (GetDfmObjects, FindSymbolsByExactName, IsDescendantOf).</param>
/// <param name="ARefs">Reference rows; only rows with SymbolId = 0 and Kind 'event-binding' are tested, all others pass through.</param>
/// <param name="AOwnerClass">The class whose handler is queried (bare name, e.g. TFormA); '' keeps every row.</param>
/// <returns>ARefs without the bindings of foreign forms.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// GitHub #15 / #21: an unbound binding (`OnShow = FormShow`) names the handler only; the method it reaches
/// belongs to the DFM's ROOT object class. A binding is kept when that root class is AOwnerClass or descends from it,
/// or when the index cannot tell (no root row, root class not indexed); it is dropped when the root class is a known
/// class that is not a descendant. Shared by `context` (Context.Bundler) and `wiring` / get_wiring so the verbs stay
/// in step. Pinned by run_v152_GH15.ps1 and DLTester DLT.T4fs7.V1523Gh21. A descendant that redeclares the handler is kept.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas), DRagLint.Wiring.FormEventHandlers (DRagLint.Wiring.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.GetDfmObjects, DRagLint.Core.Interfaces.ISymbolStore.IsDescendantOf, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.SameText/2</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 41 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetDfmObjects"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.IsDescendantOf"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DropForeignFormBindings(const AStore: ISymbolStore; const ARefs: TArray<TReference>;
  const AOwnerClass: string): TArray<TReference>;

/// <summary>The DFM event bindings of the handlers of one form class, owner-filtered.</summary>
/// <param name="AStore">Open symbol store.</param>
/// <param name="AQName">Qualified or bare form class name (Unit.TForm).</param>
/// <returns>FindEventHandlersForForm(AQName) passed through DropForeignFormBindings with the class's leaf name.</returns>
/// <remarks>
/// GitHub #21. Used by BuildWiringJson and the CLI text `wiring`.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Wiring.DoWiring (DRagLint.CLI.Wiring.pas), DRagLint.Site.Model.TSiteLoader.ReadWiring (DRagLint.Site.Model.pas), DRagLint.Wiring.BuildWiringJson (DRagLint.Wiring.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.Interfaces.ISymbolStore.FindEventHandlersForForm, DRagLint.Wiring.DropForeignFormBindings, System.SysUtils.LastDelimiter</para>
/// <para>Returns: DropForeignFormBindings(AStore, AStore.FindEventHandlersForForm(AQName), Leaf)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindEventHandlersForForm"/>
/// <seealso cref="DRagLint.Wiring.DropForeignFormBindings"/>
/// <seealso cref="System.SysUtils.LastDelimiter"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FormEventHandlers(const AStore: ISymbolStore; const AQName: string): TArray<TReference>;

/// <summary>The transitive callers of ASyms over the RESOLVED caller rows, level by level.</summary>
/// <param name="AStore">Open symbol store (FindResolvedCallers).</param>
/// <param name="ASyms">The symbols the qname resolved to; routines, properties and fields seed the walk.</param>
/// <param name="ADepth">Maximum depth.</param>
/// <param name="ALevels">One TImpactLevel per depth that found callers; empty for a member nobody reaches.</param>
/// <returns>False when ASyms holds no routine, property or field (the caller keeps the by-name walk for a type
/// or variable).</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// GitHub #14 / #20: the rows `find-callers --resolved` prints; a caller counts once, at the first level
/// that reaches it; a site with no enclosing routine counts per file and is not walked on. Shared by the CLI
/// `impact` and the MCP get_impact. GitHub #23: a property / field seeds the walk with its bound member
/// accesses, so a same-named member reached through an unresolved type is not a caller (pinned by
/// DLTester DLT.T4as5.V166Gh23).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Wiring.ResolvedImpactLevels (DRagLint.CLI.Wiring.pas), DRagLint.Wiring.ImpactLevelsForQName (DRagLint.Wiring.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.SysUtils.FreeAndNil, System.SysUtils.IntToStr/1, System.SysUtils.LowerCase/1</para>
/// <para>Returns: Length(Frontier) &gt; 0</para>
/// <para>Mutates: ALevels (out)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindResolvedCallers"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function WalkResolvedImpact(const AStore: ISymbolStore; const ASyms: TArray<TSymbol>; ADepth: Integer;
  out ALevels: TArray<TImpactLevel>): Boolean;

/// <summary>The impact levels of a qualified name, as the CLI `impact` computes them.</summary>
/// <param name="AStore">Open symbol store.</param>
/// <param name="AQName">Qualified name (Unit.TClass.Method).</param>
/// <param name="ADepth">Maximum depth.</param>
/// <param name="ALevels">The levels.</param>
/// <returns>False when AQName names no symbol in the database (the caller reports an error).</returns>
/// <remarks>
/// GitHub #20 / #23: resolved walk for routines, properties and fields, by-name walk (FindTransitiveCallers) for a type or variable.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Core.Interfaces.ISymbolStore.FindTransitiveCallers, DRagLint.Wiring.WalkResolvedImpact, System.SysUtils.LastDelimiter</para>
/// <para>Returns: Length(Syms) &gt; 0</para>
/// <para>Mutates: ALevels (out)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindTransitiveCallers"/>
/// <seealso cref="DRagLint.Wiring.WalkResolvedImpact"/>
/// <seealso cref="System.SysUtils.LastDelimiter"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ImpactLevelsForQName(const AStore: ISymbolStore; const AQName: string; ADepth: Integer;
  out ALevels: TArray<TImpactLevel>): Boolean;

/// <summary>Builds the wiring JSON object for a qualified name: DI
/// implementations (+lifetime), DI resolve-sites, and DFM event handlers.</summary>
/// <param name="AQName">Interface name (DI) or form/class name (DFM handlers).</param>
/// <param name="AStore">Open symbol store to query.</param>
/// <returns>A new TJSONObject { qname, implementations[], resolved_at[],
/// event_handlers[] }. The caller owns and must free it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Wiring.DoWiring (DRagLint.CLI.Wiring.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindDiResolveSites, DRagLint.Core.Interfaces.ISymbolStore.FindImplementationsOf, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Wiring.FormEventHandlers, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
/// <para>Returns: TJSONObject.Create</para>
/// <para>Catches: Exception (re-raise)</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindDiResolveSites"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindImplementationsOf"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
/// <seealso cref="DRagLint.Wiring.FormEventHandlers"/>
/// <seealso cref="System.JSON.TJSONArray.AddElement"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildWiringJson(const AQName: string;
  const AStore: ISymbolStore): TJSONObject;

implementation

function DropForeignFormBindings(const AStore: ISymbolStore; const ARefs: TArray<TReference>;
  const AOwnerClass: string): TArray<TReference>;
var
  KeepByFile: TDictionary<Int64, Boolean>;
  Keep      : Boolean;
begin
  if AOwnerClass = '' then Exit(ARefs);
  Result:= [];
  KeepByFile:= TDictionary<Int64, Boolean>.Create;
  try
    for var R in ARefs do
    begin
      if (R.SymbolId <> 0) or not SameText(R.Kind, 'event-binding') then
      begin
        Result:= Result + [R];
        Continue;
      end;
      if not KeepByFile.TryGetValue(R.FileId, Keep) then
      begin
        Keep:= True;
        var Root:= '';
        for var O in AStore.GetDfmObjects(R.FileId) do
          if O.Depth = 0 then
          begin
            Root:= O.ClassName;
            Break;
          end;
        if (Root <> '') and not SameText(Root, AOwnerClass) then
        begin
          var Known:= False;
          for var S in AStore.FindSymbolsByExactName(Root) do
            if S.Kind = skClass then Known:= True;
          if Known then Keep:= AStore.IsDescendantOf(Root, AOwnerClass, 0);
        end;
        KeepByFile.Add(R.FileId, Keep);
      end;
      if Keep then Result:= Result + [R];
    end;
  finally
    KeepByFile.Free;
  end; // try
end; // function

function FormEventHandlers(const AStore: ISymbolStore; const AQName: string): TArray<TReference>;
begin
  var Leaf:= AQName;
  var Dot := LastDelimiter('.', Leaf);
  if Dot > 0 then Leaf:= Copy(Leaf, Dot + 1, MaxInt);
  Result:= DropForeignFormBindings(AStore, AStore.FindEventHandlersForForm(AQName), Leaf);
end; // function

function WalkResolvedImpact(const AStore: ISymbolStore; const ASyms: TArray<TSymbol>; ADepth: Integer;
  out ALevels: TArray<TImpactLevel>): Boolean;
begin
  ALevels:= nil;
  var Frontier: TArray<Int64>:= [];
  { GitHub #23: a property or field seeds the walk too. Its resolved rows are the bound member accesses
    find-callers --resolved prints; the by-name fallback counted a write through an unresolved receiver
    type (a homonym in a library outside the index) as a caller. }
  for var S in ASyms do
    if S.Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor, skProperty, skField] then
      Frontier:= Frontier + [S.Id];
  Result:= Length(Frontier) > 0;
  if not Result then Exit;
  var Seen := TDictionary<string, Boolean>.Create;
  var Units: TDictionary<string, Boolean>:= nil;
  try
    for var Id in Frontier do Seen.AddOrSetValue(IntToStr(Id), True);
    for var Lvl:= 1 to ADepth do
    begin
      var Next : TArray<Int64>:= [];
      var Count: Integer:= 0;
      { 2.2 LSPS7P: caller key -> reached at this level by lsp edges only (a DL edge to it clears the mark) }
      var LspOnly: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
      try
      FreeAndNil(Units);
      Units:= TDictionary<string, Boolean>.Create;
      for var Id in Frontier do
        for var C in AStore.FindResolvedCallers(Id) do
        begin
          var Key:= if C.EnclosingSymbolId > 0 then IntToStr(C.EnclosingSymbolId) else 'file:' + LowerCase(C.FullPath);
          if Seen.ContainsKey(Key) then
          begin
            if (C.ResolvedBy <> RESOLVED_BY_LSP) and LspOnly.ContainsKey(Key) then LspOnly[Key]:= False;  // dl:ok missing-begin-end@62ad -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
            Continue;
          end;
          Seen.Add(Key, True);
          Inc(Count);
          LspOnly.Add(Key, C.ResolvedBy = RESOLVED_BY_LSP);  // dl:ok string-equality-comparison@fc72 -- REVIEWED 2026-12-21: RESOLVED_BY_* tags are exact lower-case literals: case-sensitive compare is intended
          Units.AddOrSetValue(LowerCase(C.FullPath), True);
          if C.EnclosingSymbolId > 0 then Next:= Next + [C.EnclosingSymbolId];
        end;
      if Count = 0 then Break;
      var L:= Default(TImpactLevel);
      L.Depth      := Lvl;
      L.CallerCount:= Count;
      L.UnitCount  := Units.Count;
      for var IsLsp: Boolean in LspOnly.Values do
        if IsLsp then Inc(L.LspCallerCount);  // dl:ok missing-begin-end@a40b -- REVIEWED 2026-12-21: house style: single-statement guard, reviewed 2026-12-21
      ALevels:= ALevels + [L];
      Frontier:= Next;
      finally
        LspOnly.Free;
      end;
    end;
  finally
    Units.Free;
    Seen.Free;
  end; // try
end; // function

function ImpactLevelsForQName(const AStore: ISymbolStore; const AQName: string; ADepth: Integer;
  out ALevels: TArray<TImpactLevel>): Boolean;
begin
  var Syms:= AStore.FindSymbolsByQualifiedName(AQName);
  if Length(Syms) = 0 then Syms:= AStore.FindSymbolsByExactName(AQName);
  Result:= Length(Syms) > 0;
  if not Result then
  begin
    ALevels:= nil;
    Exit;
  end;
  if not WalkResolvedImpact(AStore, Syms, ADepth, ALevels) then
  begin
    var Dot:= LastDelimiter('.', AQName);
    ALevels:= AStore.FindTransitiveCallers(if Dot > 0 then Copy(AQName, Dot + 1, MaxInt) else AQName, ADepth);
  end;
end; // function

function BuildWiringJson(const AQName: string;
  const AStore: ISymbolStore): TJSONObject;
var
  Impls: TArray<TDiBindingRow>;
  Sites, Handlers: TArray<TReference>;
  B: TDiBindingRow;
  R: TReference;
  JImpls, JSites, JHandlers: TJSONArray;
  JO: TJSONObject;
begin
  Impls := AStore.FindImplementationsOf(AQName);
  Sites := AStore.FindDiResolveSites(AQName);
  Handlers := FormEventHandlers(AStore, AQName);

  Result := TJSONObject.Create;
  try
    // Adopt the arrays into Result up front, and each JO into its array BEFORE
    // calling GetFilePath (a live DB query that can raise). That way any
    // mid-build exception leaves the whole tree owned by Result, which the
    // except clause frees -- no orphaned arrays/objects (review fix).
    JImpls := TJSONArray.Create;
    JSites := TJSONArray.Create;
    JHandlers := TJSONArray.Create;
    Result.AddPair('qname', AQName);
    Result.AddPair('implementations', JImpls);
    Result.AddPair('resolved_at', JSites);
    Result.AddPair('event_handlers', JHandlers);

    for B in Impls do
    begin
      JO := TJSONObject.Create;
      JImpls.AddElement(JO);
      JO.AddPair('impl', B.ImplName);
      JO.AddPair('lifetime', B.Lifetime);
      JO.AddPair('file', AStore.GetFilePath(B.FileId));
      JO.AddPair('line', TJSONNumber.Create(B.StartLine));
    end;
    for R in Sites do
    begin
      JO := TJSONObject.Create;
      JSites.AddElement(JO);
      JO.AddPair('file', AStore.GetFilePath(R.FileId));
      JO.AddPair('line', TJSONNumber.Create(R.StartLine));
    end;
    for R in Handlers do
    begin
      JO := TJSONObject.Create;
      JHandlers.AddElement(JO);
      JO.AddPair('handler', R.NameText);
      JO.AddPair('file', AStore.GetFilePath(R.FileId));
      JO.AddPair('line', TJSONNumber.Create(R.StartLine));
    end;
  except
    Result.Free;
    raise;
  end;
end;

end.
