unit DRagLint.Resolver.TypeAt;  // dl:ok unit-too-large@1b2f -- v171 TYPEATGUESS: 8 routines of one lookup added; splitting the resolver unit is its own change

interface

uses
  System.SysUtils
  , System.StrUtils
  , System.IOUtils
  , System.Classes
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.LSP.Server.pas), [drag-lint]declaration (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.CLI.QueryVerbs.DoTypeAt (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildSignatureHelp (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.Resolver.TypeAt.BindFromIndexedRef (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.TTypeAtResolver.RenderJson (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.TTypeAtResolver.RenderText (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.TTypeAtResolver.Resolve/4 (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.TTypeAtResolver.ResolveMemberScope (DRagLint.Resolver.TypeAt.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.Resolver.TypeAt</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTypeAtResult = record
    FileName   : string    ;
    Line       : Integer   ;
    Col        : Integer   ;
    Token      : string    ;
    Containing : TSymbol   ;
    HasContain : Boolean   ;
    Resolved   : TSymbol   ;
    HasResolved: Boolean   ;
    Doc        : TParsedDoc;
    HasDoc     : Boolean   ;
    Note       : string    ;
    OwnerTypeFallback : Boolean;   // True only when the LHS type resolved but the member was NOT found on it or any base
    ResolvedStoreIndex: Integer;   // index into the AStores array the Resolved symbol came from; -1 if none
    /// <summary>Resolved was found by its name alone: the only symbol of that name within reach, but neither the index
    /// nor the language's scope rules say that this use means it. Show it as a guess, never as a fact.</summary>
    ByNameOnly: Boolean;
    /// <summary>Several unrelated symbols carry the name and nothing decides between them: HasResolved is False and Note
    /// names two of them.</summary>
    Ambiguous : Boolean;
    /// <summary>Resolved is a name the compiler supplies through System (`Length`, `MaxInt`); it has no indexed row (Id 0).</summary>
    IsIntrinsic: Boolean;
  end;

  /// <summary>What Rename may act on at a file position: one certain symbol, or why there is none.</summary>
  /// <remarks>
  /// Never a type standing in for a parameter or a member, unlike TTypeAtResult.Resolved.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Resolver.TypeAt.pas) ?, DRagLint.CLI.QueryVerbs.DoTypeAt (DRagLint.CLI.QueryVerbs.pas) ?, DRagLint.LSP.Feature.Rename.ResolveTarget (DRagLint.LSP.Feature.Rename.pas) ?, DRagLint.Resolver.TypeAt.TTypeAtResolver.ResolveRenameTarget (DRagLint.Resolver.TypeAt.pas)</para>
  /// <para>Used in units: DRagLint.CLI.QueryVerbs, DRagLint.LSP.Feature.Rename, DRagLint.Resolver.TypeAt</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRenameTargetAt = record
    /// <summary>The identifier at the position; '' when there is none.</summary>
    Token : string ;
    /// <summary>The symbol to rename; Id = 0 when no symbol is certain.</summary>
    Target: TSymbol;
    /// <summary>Why there is no target, in words a user can act on; '' with a target.</summary>
    Reason: string ;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.QueryVerbs.DoTypeAt (DRagLint.CLI.QueryVerbs.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems/4 (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildSignatureHelp (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.LSP.Feature.Rename.ResolveTarget (DRagLint.LSP.Feature.Rename.pas), [drag-lint]DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.LSP.Server.TLSPServer.SelectSymbolAt (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), [drag-lint]DRagLint.Query.CallView.CallViewSubjectAt (DRagLint.Query.CallView.pas), [drag-lint]DRagLint.Query.UsageScope.IdentifierAtFilePosition (DRagLint.Query.UsageScope.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.LSP.Feature.Rename, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.Query.CallView, [drag-lint]DRagLint.Query.UsageScope</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTypeAtResolver = class
    public
      /// <summary>Resolves the symbol referenced at a file position, searching
      /// every supplied store so a type or member declared in a different DB
      /// (e.g. a generic base in a platform-library index) can be resolved.
      /// A parameter or local answers only inside its own routine's body (an
      /// outer routine's ones inside a nested routine) or on that routine's
      /// declaration line, and shadows a same-named unit-level symbol there.</summary>
      /// <param name="AStores">All open stores. The store that OWNS AFile is the
      /// primary (file-scoped lookups use it); the rest are searched only for
      /// type / member resolution. Must not be empty.</param>
      /// <param name="AFile">Absolute path of the hovered source file.</param>
      /// <param name="ALine">1-based line.</param>
      /// <param name="ACol">1-based column.</param>
      /// <returns>The resolution result. OwnerTypeFallback is True when the LHS
      /// type resolved but the member could not be found on it or any base;
      /// ResolvedStoreIndex names the store the resolved symbol came from.</returns>
      /// <remarks>
      /// <para>Order for a bare name: the routine's own parameters and locals, the index's binding of the reference, the
      /// declaration at the position, Result, the members of the enclosing type, unit-level names of the own unit and of
      /// the used units, the names System supplies. Only then a search by name: one candidate is answered with
      /// ByNameOnly, several give no answer (Ambiguous).</para>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.QueryVerbs.DoTypeAt (DRagLint.CLI.QueryVerbs.pas), DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.SelectSymbolAt (DRagLint.LSP.Server.pas), DRagLint.Query.CallView.CallViewSubjectAt (DRagLint.Query.CallView.pas), DRagLint.Resolver.TypeAt.TTypeAtResolver.ResolveMemberScope (DRagLint.Resolver.TypeAt.pas) (+1 more)</para>
      /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName, DRagLint.Core.Interfaces.ISymbolStore.FindContainingSymbol, DRagLint.Core.Interfaces.ISymbolStore.FindEnclosingRoutineByImpl, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.FindReferenceAt, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolDoc, DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile, DRagLint.Core.Interfaces.ISymbolStore.GuiFrameworkInUse (+27 more)</para>
      /// <para>Returns: Default(TTypeAtResult)</para>
      /// <para>Overload 1 of 2</para>
      /// <para>Complexity: 88 (cyclomatic, outer body), 369 lines (full implementation)</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindContainingSymbol"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindEnclosingRoutineByImpl"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindReferenceAt"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Resolve(const AStores: TArray<ISymbolStore>; const AFile: string; ALine, ACol: Integer)         : TTypeAtResult; overload;
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ACol"><!-- drag-lint:auto type -->Integer</param>
      /// <returns><!-- drag-lint:auto -->TTypeAtResult -- Observed:
      /// Resolve(TArray&lt;ISymbolStore&gt;.Create(AStore), AFile, ALine, ACol).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.BuildSignatureHelp (DRagLint.LSP.Completion.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Resolver.TypeAt.TTypeAtResolver.Resolve/4</para>
      /// <para>Overload 2 of 2</para>
      /// <para>Pure</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.Resolve"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.CollectMembers"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.ExtractTokenAt"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.RenderJson"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.RenderText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Resolve(const AStore: ISymbolStore; const AFile: string; ALine, ACol: Integer)                  : TTypeAtResult; overload;
      /// <summary>The one symbol Rename may act on at a file position. Answers only from facts about THIS position:
      /// the binding the index holds for the token, the declaration whose name the token is, or the parameter an
      /// implementation header repeats. Never a lookup by name alone.</summary>
      /// <param name="AStores">The open stores; the first that holds AFile answers alone.</param>
      /// <param name="AFile">Absolute path of the source file.</param>
      /// <param name="ALine">1-based line.</param>
      /// <param name="ACol">1-based column; the column just after the identifier counts as on it.</param>
      /// <returns>Target.Id > 0 and Reason = '' for a certain target; else Target.Id = 0 and Reason says why.</returns>
      /// <remarks>
      /// Refuses (Reason) when the file is not indexed, the token is unbound or a library symbol, or its
      /// qualified name also names another parameter / local (an overload's) or a symbol of another source file: the
      /// rename verb takes a qualified name, so those would be renamed too. Read-only.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.QueryVerbs.DoTypeAt (DRagLint.CLI.QueryVerbs.pas), DRagLint.LSP.Feature.Rename.ResolveTarget (DRagLint.LSP.Feature.Rename.pas)</para>
      /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName, DRagLint.Core.Interfaces.ISymbolStore.FindEnclosingRoutineByImpl, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.FindReferenceAt, DRagLint.Core.LiveDocs.TLiveDocuments.Readable, DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines, DRagLint.Resolver.TypeAt.IsInParamList, DRagLint.Resolver.TypeAt.SharedQNameReason, DRagLint.Resolver.TypeAt.SymbolsBoundAt (+8 more)</para>
      /// <para>Returns: Default(TRenameTargetAt)</para>
      /// <para>Complexity: 26 (cyclomatic, outer body), 72 lines (full implementation)</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindEnclosingRoutineByImpl"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindReferenceAt"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Readable"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ResolveRenameTarget(const AStores: TArray<ISymbolStore>; const AFile: string; ALine, ACol: Integer): TRenameTargetAt;
      /// <param name="ALine"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ACol"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="APrecedingDot"><!-- drag-lint:auto type -->out Boolean</param>
      /// <param name="ALhs"><!-- drag-lint:auto type -->out string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Copy(ALine, Start,
      /// EndIdx - Start).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Query.UsageScope.IdentifierAtFilePosition (DRagLint.Query.UsageScope.pas), DRagLint.Resolver.TypeAt.TTypeAtResolver.Resolve/4 (DRagLint.Resolver.TypeAt.pas), DRagLint.Resolver.TypeAt.TTypeAtResolver.ResolveMemberScope (DRagLint.Resolver.TypeAt.pas), DRagLint.Resolver.TypeAt.TTypeAtResolver.ResolveRenameTarget (DRagLint.Resolver.TypeAt.pas)</para>
      /// <para>Calls: Copy, System.SysUtils.CharInSet/2</para>
      /// <para>Complexity: 12 (cyclomatic, outer body), 30 lines (full implementation)</para>
      /// <para>Mutates: APrecedingDot (out), ALhs (out)</para>
      /// <seealso cref="System.SysUtils.CharInSet"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.CollectMembers"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.RenderJson"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.RenderText"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.Resolve"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ExtractTokenAt(const ALine: string; ACol: Integer; out APrecedingDot: Boolean; out ALhs: string): string       ;
      /// <param name="AResult"><!-- drag-lint:auto type -->const TTypeAtResult</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: SB.ToString.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.QueryVerbs.DoTypeAt (DRagLint.CLI.QueryVerbs.pas)</para>
      /// <para>Calls: DRagLint.Doc.Regions.TDocRegions.StripForDisplay, System.SysUtils.Format/2, System.SysUtils.TStringBuilder.AppendLine/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.StripForDisplay"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.AppendLine"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function RenderText(const AResult: TTypeAtResult)                                                        : string       ;
      /// <param name="AResult"><!-- drag-lint:auto type -->const TTypeAtResult</param>
      /// <returns><!-- drag-lint:auto type -->string</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.QueryVerbs.DoTypeAt (DRagLint.CLI.QueryVerbs.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Resolver.TypeAt.TTypeAtResolver.RenderJson.Q, System.SysUtils.Format/2, System.SysUtils.StringReplace</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.RenderJson.Q"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="System.SysUtils.StringReplace"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.CollectMembers"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.ExtractTokenAt"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function RenderJson(const AResult: TTypeAtResult)                                                        : string       ;

      /// <summary>The TYPE whose members belong after a '.' at this position.</summary>
      /// <param name="AStores">Every open index, in priority order (the file's own
      /// project index first). The declaring type is frequently in a DIFFERENT
      /// database from the variable -- a project-local var of an RTL/VCL class is
      /// the common case -- so this must be the full set, never one store.</param>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ALhsEndCol">1-based column of the LAST character of the LHS
      /// expression, i.e. the character immediately before the dot.</param>
      /// <param name="AStore">out: the store the returned type came from. Symbol
      /// ids are per-database, so every follow-up child/ancestor lookup MUST use
      /// this store and not AStores[0].</param>
      /// <returns>The class/record/interface to list members of, or a zeroed
      /// symbol (Id = 0) when the LHS type could not be established.</returns>
      /// <remarks>
      /// Split out of Resolve so completion stops at the TYPE instead of
      /// continuing to a named member. Resolve answers "what is the symbol at this
      /// position" -- for `AExceptionInfo.` that is the PARAMETER (skParam), which
      /// is why a caller testing Resolved.Kind for a class kind always got nothing.
      /// The cascade here is the one Resolve already applies internally: direct
      /// type, else the declared type from Signature, else source-scan inference
      /// for a local, else generic-base unwrap.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems/4 (DRagLint.LSP.Completion.pas)</para>
      /// <para>Calls: Default, DRagLint.Core.LiveDocs.TLiveDocuments.Readable, DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines, DRagLint.Resolver.TypeAt.FindGenericBaseAnywhere, DRagLint.Resolver.TypeAt.FindTypeWithMembersAnywhere, DRagLint.Resolver.TypeAt.InferLocalVarType, DRagLint.Resolver.TypeAt.ParseGenericBase, DRagLint.Resolver.TypeAt.TTypeAtResolver.ExtractTokenAt, DRagLint.Resolver.TypeAt.TTypeAtResolver.Resolve/4, DRagLint.Resolver.TypeAt.TypeIdentOfSignature, System.Math.InRange/3</para>
      /// <para>Returns: Default(TSymbol); Res.Resolved; FindTypeWithMembersAnywhere(AStores, VT, AStore); BaseSym</para>
      /// <para>Complexity: 17 (cyclomatic, outer body), 65 lines (full implementation)</para>
      /// <para>Mutates: AStore (out)</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Readable"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.FindGenericBaseAnywhere"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.FindTypeWithMembersAnywhere"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.InferLocalVarType"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ResolveMemberScope(const AStores: TArray<ISymbolStore>; const AFile: string;
        ALine, ALhsEndCol: Integer; out AStore: ISymbolStore): TSymbol;

      /// <summary>Every member of a type that a completion list should offer:
      /// its own children plus those of each transitive ancestor.</summary>
      /// <param name="AStore">The store the type came from; ids are per-database.</param>
      /// <param name="ATypeId"><!-- drag-lint:auto type -->Int64</param>
      /// <returns>Members, nearest declaration first, de-duplicated by name so an
      /// override is offered once rather than once per level of the hierarchy.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems/4 (DRagLint.LSP.Completion.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols, DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors, DRagLint.Resolver.TypeAt.TTypeAtResolver.CollectMembers.AddUnique, SameText</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.CollectMembers.AddUnique"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.ExtractTokenAt"/>
      /// <seealso cref="DRagLint.Resolver.TypeAt.TTypeAtResolver.RenderJson"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CollectMembers(const AStore: ISymbolStore; ATypeId: Int64): TArray<TSymbol>;
  end;

implementation

uses
  DRagLint.Doc.Regions
  , DRagLint.Core.LiveDocs  { v(live-buffer): unsaved editor text, consulted before disk }
  , System.Math
  , System.JSON
  ;

class function TTypeAtResolver.ExtractTokenAt(const ALine: string; ACol: Integer; out APrecedingDot: Boolean; out ALhs: string): string;
var
  I     : Integer;
  Start : Integer;
  EndIdx: Integer;
begin
  Result       := '';
  APrecedingDot:= False;
  ALhs         := '';
  if (ACol < 1) or (ACol > Length(ALine)) then Exit;

  // Walk left to find token start
  Start:= ACol;
  while (Start > 1) and CharInSet(ALine[Start - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Dec(Start);

  // Walk right to find token end
  EndIdx:= ACol;
  while (EndIdx <= Length(ALine)) and CharInSet(ALine[EndIdx], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Inc(EndIdx);

  if EndIdx > Start then Result:= Copy(ALine, Start, EndIdx - Start);

  // Check char immediately before token start
  if (Start > 1) and (ALine[Start - 1] = '.') then
  begin
    APrecedingDot:= True;
    // Walk further left to extract LHS (allow dots so Foo.Bar.Baz works)
    I:= Start - 2;
    while (I >= 1) and CharInSet(ALine[I], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) do Dec(I);
    ALhs:= Copy(ALine, I + 1, Start - 2 - I);
  end;
end; // function

function WholeWordPresent(const AText, AWord: string): Boolean;
{ True if AWord appears in AText as a whole identifier (case-insensitive). }
var
  LowerT  : string ;
  LowerW  : string ;
  P       : Integer;
  AfterIdx: Integer;
  BeforeOk: Boolean;
  AfterOk : Boolean;
begin
  Result:= False;
  if AWord = '' then Exit;
  LowerT:= LowerCase(AText);
  LowerW:= LowerCase(AWord);
  P:= Pos(LowerW, LowerT);
  while P > 0 do
  begin
    BeforeOk:= (P = 1) or not CharInSet(LowerT[P - 1], ['a'..'z', '0'..'9', '_']);
    AfterIdx:= P + Length(LowerW);
    AfterOk:= (AfterIdx > Length(LowerT)) or not CharInSet(LowerT[AfterIdx], ['a'..'z', '0'..'9', '_']);
    if BeforeOk and AfterOk then Exit(True);
    P:= Pos(LowerW, LowerT, P + 1);
  end;
end; // function

function ExtractDeclType(const ALine, AVarName: string): string;
{ If ALine declares AVarName ("<names>: <Type>" or a param "(...AVarName: Type")
  return <Type>'s first identifier; '' otherwise. Skips ':=' assignments. }
var
  P    : Integer;
  Q    : Integer;
  Left : string ;
  Right: string ;
begin
  Result:= '';
  P:= Pos(':', ALine);
  if P = 0 then Exit;
  if (P < Length(ALine)) and (ALine[P + 1] = '=') then Exit; { ':=' assignment }
  Left:= Copy(ALine, 1, P - 1);
  if not WholeWordPresent(Left, AVarName) then Exit;
  Right:= TrimLeft(Copy(ALine, P + 1, MaxInt));
  Q:= 1;
  while (Q <= Length(Right)) and CharInSet(Right[Q], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Inc(Q);
  if Q > 1 then Result:= Copy(Right, 1, Q - 1);
end;

function InferLocalVarType(const ALines: TArray<string>; ACursorIdx0: Integer; const AVarName: string): string;
{ v0.46: resolve a LOCAL variable / parameter's declared type by scanning UP
  from the cursor for "AVarName: Type" within the enclosing routine. Stops at
  the routine header (also checking its parameter list). The v0.19 resolver did
  not infer locals -- this is what lets hover narrow member access on a local
  (e.g. AButton.GroupIndex with AButton: TdxBarButton). }
var
  I    : Integer;
  Lower: string ;
begin
  Result:= '';
  I     := ACursorIdx0;
  if (I < 0) or (I > High(ALines)) then Exit;
  while I >= 0 do
  begin
    Lower:= LowerCase(TrimLeft(ALines[I]));
    if (Lower.StartsWith('procedure ')) or (Lower.StartsWith('function ')) or (Lower.StartsWith('constructor ')) or (Lower.StartsWith('destructor ')) then
    begin
      { routine header -- params may declare it; then stop (boundary). }
      Result:= ExtractDeclType(ALines[I], AVarName);
      Exit;
    end;
    Result:= ExtractDeclType(ALines[I], AVarName);
    if Result <> '' then Exit;
    Dec(I);
    if ACursorIdx0 - I > 400 then Break; { safety }
  end;
end; // function

function StoreIndexOf(const AStores: TArray<ISymbolStore>; const AStore: ISymbolStore): Integer;
{ Index of AStore within AStores by reference; -1 if not present or nil. }
var
  I: Integer;
begin
  Result:= -1;
  if AStore = nil then Exit;
  for I:= 0 to High(AStores) do
    if AStores[I] = AStore then Exit(I);
end;

function TypeIdentOfSignature(const ASig: string): string;
{ The leading type identifier of a VALUE symbol's signature (a var/param/field's
  declared type). Strips a leading ':', trims, then takes the run of identifier
  chars (keeps dots so 'System.TObject' stays whole; stops at space, ';', '<').
  'TThingList' -> 'TThingList'; ': TFoo;' -> 'TFoo'; 'TMyList<TThing>' -> 'TMyList'. }
var
  S: string ;
  I: Integer;
begin
  Result:= '';
  S:= Trim(ASig);
  if (S <> '') and (S[1] = ':') then S:= TrimLeft(Copy(S, 2, MaxInt));
  I:= 1;
  while (I <= Length(S)) and CharInSet(S[I], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) do Inc(I);
  if I > 1 then Result:= Copy(S, 1, I - 1);
end;

{ The declaring unit of a qualified symbol name: 'Vcl.ExtCtrls.TTimer' ->
  'Vcl.ExtCtrls'. Empty when the name carries no unit prefix. }
function UnitOfQName(const AQName: string): string;
var
  DotPos: Integer;
begin
  Result:= '';
  DotPos:= LastDelimiter('.', AQName);
  if DotPos > 1 then Result:= Copy(AQName, 1, DotPos - 1);
end;

{ Does AQName's declaring unit appear in AUsedUnits? }
function DeclaredInAUsedUnit(const AQName: string; const AUsedUnits: TArray<string>): Boolean;
var
  U, Used: string;
begin
  Result:= False;
  U:= UnitOfQName(AQName);
  if U = '' then Exit;
  for Used in AUsedUnits do
    if SameText(Used, U) then Exit(True);
end;

{ Is AQName declared UNDER one of AUsedUnits, at any nesting depth?

  DeclaredInAUsedUnit above compares against UnitOfQName, which strips to the
  LAST dot. That is right for a TYPE ('Vcl.ExtCtrls.TTimer' -> 'Vcl.ExtCtrls')
  and WRONG for a MEMBER: 'Vcl.Forms.TCustomForm.WindowState' yields
  'Vcl.Forms.TCustomForm', which matches no used unit and would reject the very
  candidate the file can see. A prefix test handles both shapes. }
function DeclaredUnderAUsedUnit(const AQName: string; const AUsedUnits: TArray<string>): Boolean;
var
  Used: string;
begin
  Result:= False;
  if AQName = '' then Exit;
  for Used in AUsedUnits do
    if (Used <> '') and StartsText(Used + '.', AQName) then Exit(True);
end;

{ PARAMETERS AND LOCALS (1.67 TAILS167 R5). A parameter or local is visible only
  inside its own routine, but a lookup by name meets same-named rows in
  qualified-name order: `Item.BetaField` inside Second answered First's
  parameter Item (TAlpha) because HijackFixture.First.Item sorts first, and a
  routine's own parameter lost to a unit variable that sorts before it. With a
  scope given (AScopeStore, AScopeRoutineIds: see RoutineScopeChain), the
  position's own parameters and locals are tried FIRST, innermost routine first,
  and every later step skips a parameter or local of any other routine. That
  can leave a name unresolved whose only rows are other routines' parameters --
  the honest answer, which hands the caller to its source-scan inference. Values
  stay candidates (the member-access LHS is a value), so this is no kind filter. }
const
  RESULT_NAME = 'Result';
  { The kinds FindEnclosingRoutineByImpl answers: the routines a scope is made of. }
  RoutineScopeKinds = [skProcedure, skFunction, skMethod, skConstructor, skDestructor];
  { A nesting depth no source reaches; ends the walk on a corrupt parent_id cycle. }
  MaxRoutineNesting = 32;

{ 1.67 TAILS167 R5: the routines whose parameters and locals are visible at
  ALine of file AFileId, innermost first: the routine whose BODY spans the line
  and each routine it is nested in. On a line no body spans, the routine
  DECLARED there (AContaining is that routine or one of its parameters), so a
  parameter hovered on its own interface declaration still answers itself. Empty
  at unit level, where no parameter or local is visible. }
function RoutineScopeChain(const AStore: ISymbolStore; AFileId: Int64; ALine: Integer;
  const AContaining: TSymbol): TArray<Int64>;
var
  Routine: TSymbol;
begin
  Result := nil;
  Routine:= AStore.FindEnclosingRoutineByImpl(AFileId, ALine);
  if (Routine.Id <= 0) and (AContaining.Id > 0) then
  begin
    if AContaining.Kind in RoutineScopeKinds then Routine:= AContaining
    else if (AContaining.Kind in [skParam, skLocalVar]) and (AContaining.ParentId > 0) then
      Routine:= AStore.GetSymbolById(AContaining.ParentId);
  end;
  while (Routine.Id > 0) and (Routine.Kind in RoutineScopeKinds) and (Length(Result) < MaxRoutineNesting) do
  begin
    Result:= Result + [Routine.Id];
    if Routine.ParentId <= 0 then Break;
    Routine:= AStore.GetSymbolById(Routine.ParentId);
  end;
end;

{ 1.67 TAILS167 R5: may ASym, a row of AStore, answer a lookup made where the
  routine scope is AScopeRoutineIds of AScopeStore? Any symbol but a parameter
  or local may; a parameter or local only when its routine is in that scope.
  With no AScopeStore (the hovered file is in no index) every row may, as
  before: there is no position to scope by. }
function VisibleFromScope(const AStore: ISymbolStore; const ASym: TSymbol;
  const AScopeStore: ISymbolStore; const AScopeRoutineIds: TArray<Int64>): Boolean;
var
  Id: Int64;
begin
  if (AScopeStore = nil) or (ASym.Kind not in [skParam, skLocalVar]) then Exit(True);
  Result:= False;
  if AStore <> AScopeStore then Exit;   { ids are per database }
  for Id in AScopeRoutineIds do
    if Id = ASym.ParentId then Exit(True);
end;

{ The GUI framework a qualified name belongs to -- 'Vcl', 'FMX', or '' for
  everything else. Only these two matter: they are the pair that declares the
  same control names twice. }
function GuiNamespaceOf(const AQName: string): string;
var
  DotPos: Integer;
  Seg   : string ;
begin
  Result:= '';
  DotPos:= Pos('.', AQName);
  if DotPos <= 1 then Exit;
  Seg:= Copy(AQName, 1, DotPos - 1);
  if SameText(Seg, 'Vcl') or SameText(Seg, 'FMX') then Result:= Seg;
end;

{ A candidate from the framework the project does NOT use is not a worse
  answer -- it is not an answer at all, because a Delphi project is VCL or FMX,
  not both. AFramework is '' when the project genuinely does not say, and then
  nothing is excluded. }
function IsWrongFramework(const AQName, AFramework: string): Boolean;
var
  Ns: string;
begin
  Result:= False;
  if AFramework = '' then Exit;
  Ns:= GuiNamespaceOf(AQName);
  Result:= (Ns <> '') and not SameText(Ns, AFramework);
end;

function ParseGenericBase(const ASig: string; out ABaseName: string; out AArity: Integer): Boolean;
{ 'TList<TToken>' -> ('TList', 1); 'TDictionary<TKey, TList<T>>' -> ('TDictionary', 2).
  AArity = 1 + count of TOP-LEVEL commas inside the OUTERMOST <...>. False when no '<'. }
var
  I, Depth, Lt: Integer;
begin
  Result:= False;
  ABaseName:= '';
  AArity:= 0;
  Lt:= System.Pos('<', ASig);
  if Lt <= 1 then Exit;
  ABaseName:= Trim(Copy(ASig, 1, Lt - 1));
  if ABaseName = '' then Exit;
  AArity:= 1;
  Depth:= 0;
  for I:= Lt to Length(ASig) do
  begin
    case ASig[I] of
      '<': Inc(Depth);
      '>': begin
             Dec(Depth);
             if Depth = 0 then Break;
           end;
      ',': if Depth = 1 then Inc(AArity);
    end;
  end;
  Result:= True;
end;

type
  { What a position can see, read once per Resolve. }
  TNameScope = record
    Stores    : TArray<ISymbolStore>;
    UsedUnits : TArray<string>;   { the file's uses clause }
    OwnUnit   : string;
    Framework : string;           { 'Vcl', 'FMX' or '' }
    RoutineIds: TArray<Int64>;    { RoutineScopeChain, ids of RoutineStore }
    RoutineStore: ISymbolStore;   { nil when the file is in no index }
  end;

const
  SYSTEM_UNIT = 'System';
  ANY_ARITY = -1;

function FindTypeWithMembers(const AScope: TNameScope; const AName: string;
  out AStore: ISymbolStore; out AByNameOnly: Boolean;
  AArity: Integer = ANY_ARITY; ADepth: Integer = 0): TSymbol;
{ Looks a type name up across the stores, but does not settle for the FIRST symbol
  carrying the name -- it prefers one that actually has members.

  WHY THIS EXISTS. A type name is rarely unique across a large index. The case
  that exposed it: 'TEurekaExceptionInfo' matches THIRTEEN symbols in the
  library index -- EAppCGI, EAppDataSnap, EAppISAPI, EDialogCGI ... all
  member-less re-declarations -- plus two aliases, plus the one real class,
  EException.TEurekaExceptionInfo, which is the only one with members. Taking
  the first match returned a member-less shell, so member completion produced
  an EMPTY list while looking, from the outside, exactly like "the type could
  not be resolved".

  An alias is followed once to its target before being judged, so
  'TFoo = Other.TFoo' resolves to the real declaration rather than being
  discarded for having no children of its own.

  v1.7: AScope.UsedUnits NARROWS THE HEURISTIC WITH THE ONE FACT THAT DECIDES IT.

  Reported 2026-08-19: hovering `FRetryTimer.Enabled` in a VCL unit answered
  `FMX.Types.TTimer.Enabled`. Both frameworks declare TTimer, both have
  members, and FMX sorts first -- so "the first candidate with members" picked
  the framework the file does not use, and said so confidently. Following the
  declaration was correct (`FRetryTimer: TTimer` reported VCL); only the member
  lookup went wrong, which is the worst shape: the answer looks authoritative
  and names a real type.

  So when the caller can say which units the hovering FILE actually uses, a
  candidate declared in one of them wins outright. That is not full Delphi
  scope resolution -- it does not follow the uses graph transitively, and it
  cannot rank two used units that both declare the name -- but it settles the
  VCL/FMX case, which is the one that occurs, from a fact already in the index.

  LIMITATION, STILL STATED PLAINLY: with no AScope.UsedUnits, or when no candidate is
  declared in a used unit, this falls back to the old rule -- the first
  candidate with members, in store priority order. Right for
  project-before-library, wrong for a genuine cross-unit name clash -- so
  AByNameOnly is True when that fallback chose between several types.

  AArity: the number of type parameters the type must have; System.Classes.TList
  (0) and System.Generics.Collections.TList (1) share a name. ADepth counts the
  aliases followed so far. }
const
  MAX_ALIAS_DEPTH = 8;
var
  Cands    : TArray<TSymbol>;
  Sym      : TSymbol      ;
  Best     : TSymbol      ;
  BestStore: ISymbolStore ;
  Target   : string       ;
  Alias    : TSymbol      ;
  AliasStore: ISymbolStore;
  WithMembers     : TSymbol     ;
  WithMembersStore: ISymbolStore;
begin
  Result     := Default(TSymbol);
  Best       := Default(TSymbol);
  WithMembers:= Default(TSymbol);
  AStore:= nil;
  BestStore:= nil;
  WithMembersStore:= nil;
  AByNameOnly:= False;
  var FirstQName: string:= '';
  var Units: TArray<string>:= [AScope.OwnUnit] + AScope.UsedUnits + [SYSTEM_UNIT];
  var Several: Boolean:= False;
  if AName = '' then Exit;

  for var Store: ISymbolStore in AScope.Stores do
  begin
    if Store = nil then Continue;
    Cands:= Store.FindSymbolsByNameAnyCase(AName); { 1.67 STORE-CASE: a same-spelled parameter never hides the type }
    for Sym in Cands do
    begin
      if (Sym.Kind not in [skClass, skRecord, skInterface, skTypeAlias]) then Continue;
      if (AArity <> ANY_ARITY) and (GenericArity(Sym.GenericParams) <> AArity) then Continue;

      { The project's framework excludes the other one OUTRIGHT. Delphi does not
        mix VCL and FMX in one project, so an FMX.* candidate in a VCL project
        is not a lower-ranked answer -- it is not a candidate. Dropping it here
        also fixes the cases the uses-clause rule cannot see, where the type
        arrives through a form or an ancestor rather than a direct `uses`. }
      if IsWrongFramework(Sym.QualifiedName, AScope.Framework) then Continue;
      if FirstQName = '' then FirstQName:= Sym.QualifiedName
      else if not SameText(FirstQName, Sym.QualifiedName) then Several:= True;

      { Follow an alias to its target once -- the alias itself has no members. }
      if (Sym.Kind = skTypeAlias) and (Sym.Signature <> '') then
      begin
        Target:= TypeIdentOfSignature(Sym.Signature);
        { Strip a unit qualifier: 'EException.TEurekaExceptionInfo' -> the last
          dotted part is the type name the flat lookup indexes. }
        if Target <> '' then
        begin
          var DotPos: Integer:= LastDelimiter('.', Target);
          if DotPos > 0 then Target:= Copy(Target, DotPos + 1, MaxInt);
        end;
        var AliasGuess: Boolean:= False;
        if (Target <> '') and not SameText(Target, AName) and (ADepth < MAX_ALIAS_DEPTH) then
        begin
          var GBase: string;
          var GArity: Integer:= 0;
          if not ParseGenericBase(Sym.Signature, GBase, GArity) then GArity:= 0;
          Alias:= FindTypeWithMembers(AScope, Target, AliasStore, AliasGuess, GArity, ADepth + 1);
          if (Alias.Id > 0) and (AliasStore <> nil) and (Length(AliasStore.FindAllChildSymbols(Alias.Id)) > 0) then
          begin
            { An alias of a unit this file does not use must not hide the type it does use: `Exception` is an alias in
              ELowLevelExceptions and a class in System.SysUtils. }
            if DeclaredInAUsedUnit(Sym.QualifiedName, Units) then
            begin
              AByNameOnly:= AliasGuess;
              AStore:= AliasStore;
              Exit(Alias);
            end;
            if WithMembers.Id <= 0 then
            begin
              WithMembers     := Alias;
              WithMembersStore:= AliasStore;
              Several         := Several or AliasGuess;
            end;
            Continue;
          end;
        end;
      end;

      if Best.Id <= 0 then
      begin
        Best     := Sym;
        BestStore:= Store;
      end;
      if Length(Store.FindAllChildSymbols(Sym.Id)) > 0 then
      begin
        { Declared in a unit this file actually uses -> decided, stop looking. }
        if DeclaredInAUsedUnit(Sym.QualifiedName, Units) then
        begin
          AStore:= Store;
          Exit(Sym);
        end;
        { Otherwise remember the first with members and keep scanning, in case a
          later candidate IS in a used unit. Without this second pass the
          FMX/VCL case cannot be fixed at all: FMX is found first and would
          return immediately. }
        if WithMembers.Id <= 0 then
        begin
          WithMembers     := Sym;
          WithMembersStore:= Store;
        end;
      end;
    end;
  end;

  { No candidate sat in a used unit. Fall back to the old rule -- first with
    members -- then to any plausible candidate, so callers can still report the
    type name rather than nothing at all. }
  AByNameOnly:= Several;
  if WithMembers.Id > 0 then
  begin
    Result:= WithMembers;
    AStore:= WithMembersStore;
    Exit;
  end;
  Result:= Best;
  AStore:= BestStore;
end;

{ FindTypeWithMembers for a caller that has no use for the verdict. }
function FindTypeWithMembersAnywhere(const AStores: TArray<ISymbolStore>; const AName: string; out AStore: ISymbolStore): TSymbol;
var
  ByNameOnly: Boolean;
begin
  var Scope: TNameScope:= Default(TNameScope);
  Scope.Stores:= AStores;
  Result:= FindTypeWithMembers(Scope, AName, AStore, ByNameOnly);
end;

const
  { 1.52.3 HOVER-OVL: how many lines an argument list may span before its
    count is given up as unknown. }
  CALL_ARGS_MAX_LINES = 64;

{ 1.52.3 HOVER-OVL: steps over comment text at S[AI]. AInCom is #0 in code, a
  brace or a star while inside that kind of comment (it may span lines). True
  when S[AI] was comment text (AI then points at its last character); a line
  comment moves AI past the end of S. }
function SkipCommentAt(const S: string; var AI: Integer; var AInCom: Char): Boolean;
var
  C: Char;
begin
  C:= S[AI];
  Result:= True;
  if AInCom = '{' then
  begin
    if C = '}' then AInCom:= #0;
  end
  else if AInCom = '*' then
  begin
    if (C = '*') and (AI < Length(S)) and (S[AI + 1] = ')') then
    begin
      AInCom:= #0;
      Inc(AI);
    end;
  end
  else if C = '{' then AInCom:= '{'
  else if (C = '(') and (AI < Length(S)) and (S[AI + 1] = '*') then
  begin
    AInCom:= '*';
    Inc(AI);
  end
  else if (C = '/') and (AI < Length(S)) and (S[AI + 1] = '/') then AI:= Length(S)
  else Result:= False;
end;

{ 1.52.2 HOVER: the number of arguments of the call whose member name covers
  1-based column ACol of line ALines[ALineIdx0]: 0 for `X.M` / `X.M()`, n for
  `X.M(a, b)` (top-level commas + 1; strings, comments and nested brackets
  skipped). -1 when unknown: the list does not close within
  CALL_ARGS_MAX_LINES lines.
  1.52.3 HOVER-OVL: the argument list may span lines (it used to stop at the
  end of the caret's line and answer -1, so a multi-line call fell back to
  the nearest member by name); a line end counts as a blank and a brace or
  paren-star comment may span lines too. }
function CallArgCountAt(const ALines: TArray<string>; ALineIdx0, ACol: Integer): Integer;
var
  Li    : Integer;
  Last  : Integer;
  I     : Integer;
  Depth : Integer;
  Empty : Boolean;
  Open  : Boolean;
  InCom : Char;
  C     : Char;
  S     : string;
begin
  Result:= -1;
  if (ALineIdx0 < 0) or (ALineIdx0 > High(ALines)) then Exit;
  S:= ALines[ALineIdx0];
  I:= ACol;
  if (I < 1) or (I > Length(S)) then Exit;
  while (I <= Length(S)) and CharInSet(S[I], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Inc(I);
  Depth:= 0;
  Empty:= True;
  Open := False;
  InCom:= #0;
  Result:= 1;
  Last:= if High(ALines) < ALineIdx0 + CALL_ARGS_MAX_LINES - 1 then High(ALines) else ALineIdx0 + CALL_ARGS_MAX_LINES - 1;
  for Li:= ALineIdx0 to Last do
  begin
    S:= ALines[Li];
    if Li > ALineIdx0 then I:= 1;
    while I <= Length(S) do
    begin
      C:= S[I];
      if SkipCommentAt(S, I, InCom) then { comment text }
      else if not Open then
      begin
        { between the member name and its '(' only blanks may stand }
        if C = '(' then
        begin
          Open := True;
          Depth:= 1;
        end
        else if not CharInSet(C, [' ', #9]) then Exit(0);
      end
      else if C = '''' then
      begin
        Empty:= False;
        Inc(I);
        while (I <= Length(S)) and (S[I] <> '''') do Inc(I);
      end
      else if CharInSet(C, ['(', '[']) then
      begin
        Empty:= False;
        Inc(Depth);
      end
      else if CharInSet(C, [')', ']']) then
      begin
        Dec(Depth);
        if Depth = 0 then Exit(if Empty then 0 else Result);
      end
      else if (C = ',') and (Depth = 1) then Inc(Result)
      else if not CharInSet(C, [' ', #9]) then Empty:= False;
      Inc(I);
    end;
  end;
  Result:= if Open then -1 else 0;   { -1: the list did not close in range; 0: no '(' anywhere }
end;{ 1.52.2 HOVER: the parameter-count range of a routine signature
  `procedure M(A, B: T; C: U = 1)` -> AMin 2, AMax 3; no parentheses -> 0, 0. }
procedure SignatureParamRange(const ASig: string; out AMin, AMax: Integer);
var
  Open : Integer;
  Close: Integer;
  Depth: Integer;
  I    : Integer;
  Group: string;
  Names: string;
  N    : Integer;
begin
  AMin:= 0;
  AMax:= 0;
  Open:= Pos('(', ASig);
  if Open = 0 then Exit;
  Depth:= 0;
  Close:= 0;
  for I:= Open to Length(ASig) do
  begin
    if ASig[I] = '(' then Inc(Depth)
    else if ASig[I] = ')' then
    begin
      Dec(Depth);
      if Depth = 0 then
      begin
        Close:= I;
        Break;
      end;
    end;
  end;
  if Close = 0 then Close:= Length(ASig) + 1;
  for Group in Copy(ASig, Open + 1, Close - Open - 1).Split([';']) do
  begin
    if Trim(Group) = '' then Continue;
    Names:= if Group.Contains(':') then Copy(Group, 1, Pos(':', Group) - 1) else Group;
    N:= Length(Names.Split([',']));
    Inc(AMax, N);
    if not Group.Contains('=') then Inc(AMin, N);
  end;
end;

{ 1.52.2 HOVER: True when AModifiers (the visibility word) hides a member from
  a caller outside the class: private / protected, strict or not. }
function IsHiddenVisibility(const AModifiers: string): Boolean;
begin
  Result:= ContainsText(AModifiers, 'private') or ContainsText(AModifiers, 'protected');
end;

function ResolveMemberOnType(const AStore: ISymbolStore; ATypeId: Int64; const AMember: string;
  AArgCount: Integer): TSymbol;
{ The member AMember on the type ATypeId: a direct child first, then each
  transitive ancestor (same store -- ids are per-DB). Id=0 if not found.
  1.52.2 HOVER: with a known call-site argument count (AArgCount >= 0) every
  same-named member on the type and its ancestors is a candidate, and the
  nearest one whose parameter range admits AArgCount wins, a visible
  (non-private/protected) one before a hidden one -- `Doc.Format(2)` on a
  TJSONArray means TJSONAncestor.Format(Indentation = 4), not TJSONArray's
  protected 3-parameter Format. No candidate fits (or the count is unknown):
  the nearest by name, as before. }
var
  Anc   : TArray<TTypeAncestor>;
  I     : Integer;
  Owners: TArray<Int64>;
  Kids  : TArray<TSymbol>;
  Lo    : Integer;
  Hi    : Integer;
  Hidden: TSymbol;
begin
  Result:= AStore.FindChildSymbolByName(ATypeId, AMember);
  Anc:= AStore.GetTransitiveAncestors(ATypeId);
  if AArgCount >= 0 then
  begin
    Hidden:= Default(TSymbol);
    Owners:= [ATypeId];
    for I:= 0 to High(Anc) do
      if Anc[I].SymbolId > 0 then Owners:= Owners + [Anc[I].SymbolId];
    for var Owner in Owners do
    begin
      Kids:= AStore.FindAllChildSymbols(Owner);
      for var K in Kids do
      begin
        if not SameText(K.Name, AMember) or (K.Kind in [skParam, skLocalVar]) then Continue;
        SignatureParamRange(K.Signature, Lo, Hi);
        if (AArgCount < Lo) or (AArgCount > Hi) then Continue;
        if not IsHiddenVisibility(K.Modifiers) then Exit(K);
        if Hidden.Id <= 0 then Hidden:= K;
      end;
    end;
    if Hidden.Id > 0 then Exit(Hidden);
  end;
  if Result.Id > 0 then Exit;
  for var Item in Anc do
  begin
    if Item.SymbolId <= 0 then Continue;   // unresolved ancestor edge (e.g. an unindexed alias)
    Result:= AStore.FindChildSymbolByName(Item.SymbolId, AMember);
    if Result.Id > 0 then Exit;
  end;
  Result:= Default(TSymbol);
end;

function FindGenericBaseAnywhere(const AStores: TArray<ISymbolStore>; const ABaseName: string; AArity: Integer; out AStore: ISymbolStore): TSymbol;
{ The generic type named ABaseName with AArity type parameters, searched across all stores; a System.* (RTL) one
  before others of that name, else first in store order. Id=0 if none. The stored name is bare: the parameters are in
  GenericParams. }
begin
  Result:= Default(TSymbol);
  AStore:= nil;
  for var Store: ISymbolStore in AStores do
    for var S: TSymbol in Store.FindSymbolsByNameAnyCase(ABaseName) do
    begin
      if (S.Kind not in [skClass, skRecord, skInterface]) or (GenericArity(S.GenericParams) <> AArity) then Continue;
      if (Result.Id > 0) and (StartsText('System.', Result.QualifiedName) or not StartsText('System.', S.QualifiedName)) then Continue;
      Result:= S;
      AStore:= Store;
    end;
end;

function IsIdentChar(AChar: Char): Boolean;
begin
  Result:= CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

{ The 1-based column where the identifier at (or ending just before) ACol starts. }
function TokenStartCol(const ALine: string; ACol: Integer): Integer;
begin
  Result:= ACol;
  while (Result > 1) and IsIdentChar(ALine[Result - 1]) do Dec(Result);
end;

type
  { One answer of a lookup. Sym.Id = 0 with a qualified name is a System intrinsic. }
  TNameHit = record
    Sym       : TSymbol;
    Store     : ISymbolStore;
    ByNameOnly: Boolean;          { found, but not decided by a scope rule }
    OpenEnded : Boolean;          { not found, but an ancestor is in no index: it may still exist }
    Loose     : Boolean;          { found by a search over names alone (implies ByNameOnly) }
    Candidates: TArray<string>;   { the distinct qualified names the search could not choose between }
  end;

const
  { Names System supplies without a row in a library index, beyond those IntrinsicSignature describes. }
  SYSTEM_NAMES: array[0..66] of string = (
    'Copy', 'Insert', 'Delete', 'Include', 'Exclude', 'New', 'Dispose', 'Default', 'Odd', 'Hi', 'Lo', 'Swap', 'Ptr', 'Addr',
    'Str', 'Val', 'Concat', 'Slice', 'Initialize', 'Finalize', 'GetTypeKind', 'IsManagedType', 'HasWeakRef', 'IsConstValue',
    'TypeOf', 'TypeHandle', 'Write', 'Writeln', 'Read', 'Readln', 'ReturnAddress', 'True', 'False', 'MaxInt', 'MaxLongint',
    'Pointer', 'Extended', 'Double', 'Single', 'Real', 'Currency', 'Comp', 'LongWord', 'LongInt', 'Cardinal', 'Integer',
    'Int64', 'UInt64', 'Byte', 'Word', 'ShortInt', 'SmallInt', 'NativeInt', 'NativeUInt', 'Boolean', 'ByteBool', 'WordBool',
    'LongBool', 'Char', 'AnsiChar', 'WideChar', 'string', 'AnsiString', 'WideString', 'UnicodeString', 'ShortString', 'Variant');

function IsSystemName(const AName: string): Boolean;
begin
  Result:= IsCompilerIntrinsic(AName) or MatchText(AName, SYSTEM_NAMES);
end;

{ Do the types named AName differ in their number of type parameters (`TList` and `TList<T>`)? }
function HasSeveralArities(const AStores: TArray<ISymbolStore>; const AName: string): Boolean;
begin
  var Seen: Integer:= ANY_ARITY;
  for var Store: ISymbolStore in AStores do
    for var S: TSymbol in Store.FindSymbolsByNameAnyCase(AName) do
    begin
      if S.Kind not in [skClass, skRecord, skInterface, skTypeAlias] then Continue;
      var Arity: Integer:= GenericArity(S.GenericParams);
      if (Seen <> ANY_ARITY) and (Seen <> Arity) then Exit(True);
      Seen:= Arity;
    end;
  Result:= False;
end;

{ The type a declaration text names: `TFoo`, `: TFoo;`, `TList<string>`. A type with another number of type
  parameters is only a guess. AArityKnown = False: the text comes from the index, which stores a bare `TList` for a
  `TList<string>` too. }
function FindTypeByText(const AScope: TNameScope; const AText: string; out AStore: ISymbolStore; out AByNameOnly: Boolean;
  AArityKnown: Boolean = True): TSymbol;
var
  Base : string ;
  Arity: Integer;
begin
  AByNameOnly:= False;
  AStore:= nil;
  var Text: string:= Trim(AText);
  if StartsText(':', Text) then Text:= TrimLeft(Copy(Text, 2, MaxInt));
  var Ident: string:= TypeIdentOfSignature(Text);
  if Ident = '' then Exit(Default(TSymbol));
  if not StartsText(Ident + '<', Text) or not ParseGenericBase(Text, Base, Arity) then Arity:= 0;
  if AArityKnown or (Arity > 0) then
  begin
    Result:= FindTypeWithMembers(AScope, Ident, AStore, AByNameOnly, Arity);
    if Result.Id > 0 then Exit;
  end;
  Result:= FindTypeWithMembers(AScope, Ident, AStore, AByNameOnly);
  AByNameOnly:= AByNameOnly or AArityKnown or (Arity > 0) or HasSeveralArities(AScope.Stores, Ident);
end;

{ ResolveMemberOnType, followed into the other indexes: a form class lives in the project, its ancestor in the library,
  and the stored ancestor edge stops there. AInheritedOnly skips the type's own members (`inherited Create`).
  Sym.Id = 0 when there is none; OpenEnded then says that an ancestor is in no index. }
function FindMemberAcrossStores(const AScope: TNameScope; const AStore: ISymbolStore; ATypeId: Int64; const AMember: string;
  AArgCount: Integer = -1; AInheritedOnly: Boolean = False; ADepth: Integer = 0): TNameHit;
const
  ROOT_TYPES: array[0..2] of string = ('TObject', 'IInterface', 'IUnknown');
  ROOT_CLASS = 'System.TObject';
  MAX_DEPTH = 16;
begin
  Result:= Default(TNameHit);
  Result.Store:= AStore;
  if not AInheritedOnly then Result.Sym:= ResolveMemberOnType(AStore, ATypeId, AMember, AArgCount);
  if Result.Sym.Id > 0 then Exit;
  var OpenEnded: Boolean:= False;
  for var Anc: TTypeAncestor in AStore.GetTransitiveAncestors(ATypeId) do
  begin
    if Anc.SymbolId > 0 then
    begin
      if AInheritedOnly then Result.Sym:= ResolveMemberOnType(AStore, Anc.SymbolId, AMember, AArgCount);
    end
    else
    begin
      var TypeGuess: Boolean;
      var AncStore: ISymbolStore;
      var AncSym: TSymbol:= FindTypeByText(AScope, if Anc.TypeArgs = '' then Anc.Name else Anc.Name + '<' + Anc.TypeArgs + '>', AncStore, TypeGuess);
      if (AncSym.Id > 0) and not TypeGuess and (ADepth < MAX_DEPTH) and ((AncStore <> AStore) or (AncSym.Id <> ATypeId)) then
      begin
        var Above: TNameHit:= FindMemberAcrossStores(AScope, AncStore, AncSym.Id, AMember, AArgCount, False, ADepth + 1);
        if Above.Sym.Id > 0 then Exit(Above);
        OpenEnded:= OpenEnded or Above.OpenEnded;
      end
      else OpenEnded:= OpenEnded or not MatchText(Anc.Name, ROOT_TYPES);
    end;
    if Result.Sym.Id > 0 then Exit;
  end;
  Result.Store    := nil;
  Result.OpenEnded:= OpenEnded;
  if OpenEnded or (ADepth > 0) or (AStore.GetSymbolById(ATypeId).Kind <> skClass) then Exit;
  { every class ends at TObject, whether its heritage says so or not }
  for var Store: ISymbolStore in AScope.Stores do
    for var Root: TSymbol in Store.FindSymbolsByQualifiedName(ROOT_CLASS) do
    begin
      Result.Sym:= ResolveMemberOnType(Store, Root.Id, AMember, AArgCount);
      if Result.Sym.Id <= 0 then Continue;
      Result.Store:= Store;
      Exit;
    end;
end; // function

{ The result type in a routine's signature: `(const S: string): TFoo` and `: TFoo` give `TFoo`, a procedure gives ''. }
function ResultTypeOfSignature(const ASig: string): string;
begin
  var Tail: string:= Trim(ASig);
  if StartsText('(', Tail) then
  begin
    var Depth: Integer:= 0;
    var I: Integer:= 1;
    while I <= Length(Tail) do
    begin
      if Tail[I] = '(' then Inc(Depth);
      if Tail[I] = ')' then Dec(Depth);
      if Depth = 0 then Break;
      Inc(I);
    end;
    Tail:= TrimLeft(Copy(Tail, I + 1, MaxInt));
    if not StartsText(':', Tail) then Exit('');
  end;
  if StartsText(':', Tail) then Tail:= TrimLeft(Copy(Tail, 2, MaxInt));
  var Stop: Integer:= Pos(';', Tail);
  if Stop > 0 then Tail:= Copy(Tail, 1, Stop - 1);
  Result:= Trim(Tail);
end;

{ The property `X[I]` means on ATypeId: its `default` indexed one, or the nearest ancestor's of the same store. }
function DefaultPropertyOf(const AStore: ISymbolStore; ATypeId: Int64): TSymbol;
const
  DEFAULT_INDEXED = 'indexed default';
begin
  var Owners: TArray<Int64>:= [ATypeId];
  for var Anc: TTypeAncestor in AStore.GetTransitiveAncestors(ATypeId) do
    if Anc.SymbolId > 0 then Owners:= Owners + [Anc.SymbolId];
  for var Owner: Int64 in Owners do
    for var Kid: TSymbol in AStore.FindAllChildSymbols(Owner) do
      if (Kid.Kind = skProperty) and ContainsText(Kid.Directives, DEFAULT_INDEXED) then Exit(Kid);
  Result:= Default(TSymbol);
end;

{ The type of a receiver as the index records it: a type (`TStream`) or a path from one, where `[]` is an element
  access: `TStringBuilder.Append`, `TMatch.Groups[]`, `TMatchCollection.[]`. Id 0 when a step has no known type. }
function FindReceiverType(const AScope: TNameScope; const AText: string; out AStore: ISymbolStore; out AByNameOnly: Boolean): TSymbol;
const
  ELEMENT_ACCESS = '[]';
var
  StepGuess: Boolean;
  Cur: TSymbol;

  function TypeOfMember(const AMember: TSymbol): TSymbol;
  begin
    var Text: string:= if AMember.Kind in RoutineScopeKinds then ResultTypeOfSignature(AMember.Signature) else AMember.Signature;
    { `T` of a TList<T>: the index does not say what it stands for here }
    if MatchText(TypeIdentOfSignature(Text), SplitString(Cur.GenericParams, ' ,;:')) then Exit(Default(TSymbol));
    Result:= FindTypeByText(AScope, Text, AStore, StepGuess);
    AByNameOnly:= AByNameOnly or StepGuess;
  end;

begin
  Result:= FindTypeByText(AScope, AText, AStore, AByNameOnly, False);
  if (Result.Id > 0) or (not ContainsText(AText, '.') and not ContainsText(AText, ELEMENT_ACCESS)) then Exit;
  Cur:= Default(TSymbol);
  AByNameOnly:= False;
  for var Segment: string in SplitString(AText, '.') do
  begin
    var Indexed: Boolean:= EndsText(ELEMENT_ACCESS, Segment);
    var Name: string:= if Indexed then Copy(Segment, 1, Length(Segment) - Length(ELEMENT_ACCESS)) else Segment;
    if Cur.Id <= 0 then
    begin
      Cur:= FindTypeByText(AScope, Name, AStore, StepGuess, False);
      AByNameOnly:= StepGuess;
    end
    else if Name <> '' then
    begin
      var Member: TSymbol:= FindMemberAcrossStores(AScope, AStore, Cur.Id, Name).Sym;
      if Member.Id <= 0 then Exit;
      { `Strings[I]`: the index belongs to the property itself }
      if ContainsText(Member.Directives, 'indexed') then Indexed:= False;
      if Member.Kind <> skConstructor then Cur:= TypeOfMember(Member);
    end;
    if (Cur.Id > 0) and Indexed then
    begin
      var Element: TSymbol:= DefaultPropertyOf(AStore, Cur.Id);
      if Element.Id <= 0 then Exit;
      Cur:= TypeOfMember(Element);
    end;
    if Cur.Id <= 0 then Exit;
  end;
  Result:= Cur;
end; // function

{ The class, record or interface the routine at the position belongs to; Id 0 outside a method. }
function EnclosingType(const AScope: TNameScope): TSymbol;
begin
  Result:= Default(TSymbol);
  if (AScope.RoutineStore = nil) or (Length(AScope.RoutineIds) = 0) then Exit;
  { the outermost routine is the method }
  var Method: TSymbol:= AScope.RoutineStore.GetSymbolById(AScope.RoutineIds[High(AScope.RoutineIds)]);
  if Method.ParentId > 0 then Result:= AScope.RoutineStore.GetSymbolById(Method.ParentId);
  if Result.Kind not in [skClass, skRecord, skInterface] then Result:= Default(TSymbol);
end;

{ Is ASym visible by its bare name in a file that uses AUnit: declared at AUnit's own level, a value of an enumeration
  declared there, or the unit itself? }
function IsUnitLevelName(const ASym: TSymbol; const AUnit: string): Boolean;
begin
  if ASym.Kind in [skUnit, skProgram, skPackage] then Exit(SameText(ASym.QualifiedName, AUnit));
  var Owner: string:= UnitOfQName(ASym.QualifiedName);
  Result:= SameText(Owner, AUnit) or ((ASym.Kind = skEnumValue) and SameText(UnitOfQName(Owner), AUnit));
end;

{ What the bare name AName means at the position, by Delphi's scope order: parameters and locals, members of the
  enclosing type, the own unit, the used units, System. Only when none of them has the name does it search by name alone
  (Loose): the own unit's and the used units' members at any depth, then every index. One candidate is returned as a
  guess, several as Candidates.
  The used units are not ranked: when two of them declare the name, the first is a guess too. }
function ResolveBareName(const AScope: TNameScope; const AName: string): TNameHit;  // dl:ok too-many-exit-points@1417 -- v171 TYPEATGUESS: one exit per step of the scope order, first hit wins; nesting them would hide the order
type
  TRow = record
    Sym  : TSymbol;
    Store: ISymbolStore;
  end;
var
  Rows: TArray<TRow>;
  Hit : TNameHit;

  { The first row the filter takes; with a second qualified name among the taken rows, Several. }
  function Take(const AFilter: TFunc<TSymbol, Boolean>; out ANames: TArray<string>): Boolean;
  begin
    ANames:= nil;
    for var R: TRow in Rows do
    begin
      if not AFilter(R.Sym) or MatchText(R.Sym.QualifiedName, ANames) then Continue;
      if Length(ANames) = 0 then
      begin
        Hit.Sym  := R.Sym;
        Hit.Store:= R.Store;
      end;
      ANames:= ANames + [R.Sym.QualifiedName];
    end;
    Result:= Length(ANames) > 0;
  end;

var
  Names    : TArray<string>;
  OpenEnded: Boolean;
begin
  Hit:= Default(TNameHit);
  OpenEnded:= False;
  for var Id: Int64 in AScope.RoutineIds do
  begin
    Hit.Sym:= AScope.RoutineStore.FindChildSymbolByName(Id, AName);
    Hit.Store:= AScope.RoutineStore;
    if (Hit.Sym.Id > 0) and (Hit.Sym.Kind in [skParam, skLocalVar]) then Exit(Hit);
  end;
  var Owner: TSymbol:= EnclosingType(AScope);
  if Owner.Id > 0 then
  begin
    Hit:= FindMemberAcrossStores(AScope, AScope.RoutineStore, Owner.Id, AName);
    if Hit.Sym.Id > 0 then Exit(Hit);
    OpenEnded:= Hit.OpenEnded;
  end;
  Hit:= Default(TNameHit);

  for var Store: ISymbolStore in AScope.Stores do
    for var S: TSymbol in Store.FindSymbolsByNameAnyCase(AName) do { 1.67 STORE-CASE }
      if VisibleFromScope(Store, S, AScope.RoutineStore, AScope.RoutineIds) then
      begin
        var Row: TRow;
        Row.Sym  := S;
        Row.Store:= Store;
        Rows:= Rows + [Row];
      end;

  { an ancestor that is in no index may have a member of this name, which would win over everything below }
  Hit.ByNameOnly:= OpenEnded;
  var Scope: TNameScope:= AScope;
  if Take(function(ASym: TSymbol): Boolean begin Result:= IsUnitLevelName(ASym, Scope.OwnUnit); end, Names) then Exit(Hit);
  if Take(function(ASym: TSymbol): Boolean
          begin
            Result:= False;
            for var U: string in Scope.UsedUnits do
              if IsUnitLevelName(ASym, U) then Exit(True);
          end, Names) then
  begin
    Hit.ByNameOnly:= Hit.ByNameOnly or (Length(Names) > 1);
    Exit(Hit);
  end;
  if IsSystemName(AName) then
  begin
    Hit.ByNameOnly       := False;
    Hit.Sym.Name         := AName;
    Hit.Sym.QualifiedName:= SYSTEM_UNIT + '.' + AName;
    Hit.Sym.Signature    := IntrinsicSignature(AName);
    Hit.Sym.Kind         := skFunction;
    Exit(Hit);
  end;
  if Take(function(ASym: TSymbol): Boolean begin Result:= IsUnitLevelName(ASym, SYSTEM_UNIT); end, Names) then Exit(Hit);

  Hit.ByNameOnly:= True;
  Hit.Loose     := True;
  if not Take(function(ASym: TSymbol): Boolean begin Result:= DeclaredUnderAUsedUnit(ASym.QualifiedName, [Scope.OwnUnit]); end, Names)
    and not Take(function(ASym: TSymbol): Boolean begin Result:= DeclaredUnderAUsedUnit(ASym.QualifiedName, Scope.UsedUnits); end, Names) then
    Take(function(ASym: TSymbol): Boolean begin Result:= True; end, Names);
  if Length(Names) > 1 then
  begin
    Hit.Sym       := Default(TSymbol);
    Hit.Store     := nil;
    Hit.Candidates:= Names;
  end;
  Result:= Hit;
end; // function

{ Is the word before the token at ACol `inherited`? }
function AfterInherited(const ALine: string; ACol: Integer): Boolean;
const
  INHERITED_WORD = 'inherited';
begin
  var Before: string:= TrimRight(Copy(ALine, 1, TokenStartCol(ALine, ACol) - 1));
  Result:= EndsText(INHERITED_WORD, Before)
    and ((Length(Before) = Length(INHERITED_WORD)) or not IsIdentChar(Before[Length(Before) - Length(INHERITED_WORD)]));
end;

class function TTypeAtResolver.Resolve(const AStore: ISymbolStore; const AFile: string; ALine, ACol: Integer): TTypeAtResult;
begin
  Result:= Resolve(TArray<ISymbolStore>.Create(AStore), AFile, ALine, ACol);
end;

{ 1.52 EXTGAPS (D7b): the resolver already bound the site under the cursor at index time -- ask
  that ref before any by-NAME lookup. The by-name lookup accepts a symbol declared under a used
  unit at ANY depth, so `Application` in a .dpr answered a class PROPERTY of a used unit
  (iTOOLASSG.ImcTOOLASSG.APPLICATION) although the ref row says Vcl.Forms.Application. A bound
  symbol_id answers with that symbol; an external_target with the library symbol of that name,
  or -- no library store attached -- the name itself (Id 0: no doc is read for it). Leaves
  AResult untouched when no ref named AResult.Token covers the position. }
procedure BindFromIndexedRef(const AStores: TArray<ISymbolStore>; const APrimary: ISymbolStore;
  AFileId: Int64; ALine, ACol: Integer; var AResult: TTypeAtResult);
var
  Ref: TReference;
  StoreIdx: Integer;
begin
  Ref:= APrimary.FindReferenceAt(AFileId, ALine, ACol);
  if (Ref.Id <= 0) or not SameText(Ref.NameText, AResult.Token) then Exit;
  if Ref.SymbolId > 0 then
  begin
    var Bound: TSymbol:= APrimary.GetSymbolById(Ref.SymbolId);
    if Bound.Id <= 0 then Exit;
    AResult.Resolved          := Bound;
    AResult.HasResolved       := True;
    AResult.ResolvedStoreIndex:= StoreIndexOf(AStores, APrimary);
    Exit;
  end;
  if Ref.ExternalTarget = '' then Exit;
  if SameText(Ref.ExternalKind, EXTERNAL_KIND_INTRINSIC) then
  begin
    { 2.2 EXTRNREAD: a compiler intrinsic has no declaration in any index; the synthetic target is no symbol name. }
    AResult.Resolved.QualifiedName:= AResult.Token;
    AResult.Resolved.Name         := AResult.Token;
    AResult.HasResolved           := True;
    AResult.Note                  := 'compiler intrinsic (no declaration)';
    Exit;
  end;
  for StoreIdx:= 0 to High(AStores) do
  begin
    var Hits: TArray<TSymbol>:= AStores[StoreIdx].FindSymbolsByQualifiedName(Ref.ExternalTarget);
    if Length(Hits) > 0 then
    begin
      AResult.Resolved          := Hits[0];
      AResult.HasResolved       := True;
      AResult.ResolvedStoreIndex:= StoreIdx;
      Exit;
    end;
  end;
  AResult.Resolved.QualifiedName:= Ref.ExternalTarget;
  AResult.Resolved.Name         := AResult.Token;
  AResult.HasResolved           := True;
  AResult.Note                  := if SameText(Ref.ExternalKind, EXTERNAL_KIND_NAMESPACE) then 'namespace of a unit name (no library index attached)'
                                   else 'library symbol (no library index attached)';
end;

{ The 1-based column of the first whole-word AWord in ALine at or after AFrom; 0 when there is none. }
function WholeWordCol(const ALine, AWord: string; AFrom: Integer): Integer;
begin
  var P: Integer:= AFrom;
  while P + Length(AWord) - 1 <= Length(ALine) do
  begin
    if SameText(Copy(ALine, P, Length(AWord)), AWord)
      and ((P = 1) or not IsIdentChar(ALine[P - 1]))
      and ((P + Length(AWord) > Length(ALine)) or not IsIdentChar(ALine[P + Length(AWord)])) then Exit(P);
    Inc(P);
  end;
  Result:= 0;
end;

{ Is (ALine, ACol) the FIRST whole-word AWord from (AFromLine, AFromCol) on, up to AToLine? A declaration's name is
  the first place its span spells it, so this tells the name from a later use inside the same span. }
function IsFirstWordAt(const ALines: TArray<string>; const AWord: string; AFromLine, AFromCol, AToLine, ALine, ACol: Integer): Boolean;
begin
  Result:= False;
  if (AFromLine < 1) or (ALine < AFromLine) or (ALine > Max(AFromLine, AToLine)) or (ALine > Length(ALines)) then Exit;
  for var L: Integer:= AFromLine to ALine do
  begin
    var Found: Integer:= WholeWordCol(ALines[L - 1], AWord, if L = AFromLine then Max(1, AFromCol) else 1);
    if Found > 0 then Exit((L = ALine) and (Found = ACol));
  end;
end;

{ 1.69 RENAME-FIX: the symbols of AFile whose own NAME stands at (ALine, ACol): in the declaration, or in the header of
  the implementation. The index holds no ref for such a token, so only its position tells `TB.DoIt` from `TA.DoIt`.
  A forward stub answers the row the by-name readers fold it into. Normally 0 or 1. }
function SymbolsNamedAt(const AStore: ISymbolStore; const AFile: string; const ALines: TArray<string>;
  const AToken: string; ALine, ACol: Integer): TArray<TSymbol>;
begin
  Result:= nil;
  for var S in AStore.FindSymbolsByFile(AFile) do
  begin
    if not SameText(S.Name, AToken) then Continue;
    if not IsFirstWordAt(ALines, AToken, S.StartLine, S.StartCol, S.EndLine, ALine, ACol)
      and not IsFirstWordAt(ALines, AToken, S.ImplStartLine, 1, S.ImplEndLine, ALine, ACol) then Continue;
    var Row: TSymbol:= S;
    for var Folded in AStore.FindSymbolsByQualifiedName(S.QualifiedName) do
      if (Folded.Id = S.Id) or ((Folded.FileId = S.FileId) and (Folded.ForwardLine = S.StartLine)) then
      begin
        Row:= Folded;
        Break;
      end;
    Result:= Result + [Row];
  end;
end;

{ Is (ALine, ACol) inside the parameter list that follows the header starting on AHeaderLine? Comments are skipped;
  a string default value may not hold a parenthesis. }
function IsInParamList(const ALines: TArray<string>; AHeaderLine, ALine, ACol: Integer): Boolean;
begin
  Result:= False;
  var Depth: Integer:= 0;
  var InCom: Char:= #0;
  for var L: Integer:= Max(1, AHeaderLine) to Min(ALine, Length(ALines)) do
  begin
    var Text: string:= ALines[L - 1];
    var I: Integer:= 1;
    while I <= Length(Text) do
    begin
      if (L = ALine) and (I >= ACol) then Exit((Depth > 0) and (InCom = #0));
      if not SkipCommentAt(Text, I, InCom) then
        case Text[I] of
          '(': Inc(Depth);
          ')': begin
                 Dec(Depth);
                 if Depth = 0 then Exit;
               end;
          ';': if Depth = 0 then Exit;
        end;
      Inc(I);
    end;
  end;
end;

{ The distinct symbols the refs of the token at (ALine, ACol) are bound to. One token can have several refs (a call and
  its member access); an unbound one does not contradict a bound one. }
function SymbolsBoundAt(const AStore: ISymbolStore; AFileId: Int64; const AToken: string; ALine, ACol: Integer): TArray<TSymbol>;
begin
  Result:= nil;
  var TokenEnd: Integer:= ACol + Length(AToken);
  for var R in AStore.GetReferencesFromFile(AFileId) do
  begin
    if (R.SymbolId <= 0) or (R.StartLine <> ALine) or (R.EndLine <> ALine) then Continue;
    { a qualified type use (`Unit.TFoo`) is one ref over both words; its last word is the symbol }
    var Whole: Boolean:= (R.StartCol = ACol) and SameText(R.NameText, AToken);
    var Tail : Boolean:= (R.StartCol < ACol) and (R.EndCol = TokenEnd) and EndsText('.' + AToken, R.NameText);
    if not Whole and not Tail then Continue;
    var Known: Boolean:= False;
    for var Have in Result do Known:= Known or (Have.Id = R.SymbolId);
    if Known then Continue;
    var Sym: TSymbol:= AStore.GetSymbolById(R.SymbolId);
    if Sym.Id > 0 then Result:= Result + [Sym];
  end;
end;

{ '' when ASym's qualified name means ASym alone to the rename verb, else why it does not. Overloads of a routine share a
  name and rename together by design; parameters and locals that share one are different symbols. }
function SharedQNameReason(const AStore: ISymbolStore; const ASym: TSymbol): string;
begin
  Result:= '';
  var Locals: Integer:= 0;
  for var Row in AStore.FindSymbolsByQualifiedName(ASym.QualifiedName) do
  begin
    if Row.Kind in [skParam, skLocalVar] then Inc(Locals);
    if (Row.FileId <> ASym.FileId) and not SameText(ExtractFileExt(AStore.GetFilePath(Row.FileId)), '.dfm') then
      Exit(Format('%s is declared in more than one file, so its name does not say which one to rename', [ASym.QualifiedName]));
  end;
  if (ASym.Kind in [skParam, skLocalVar]) and (Locals > 1) then
    Result:= Format('%s names %d different parameters or locals (overloads, or blocks of one routine); renaming by that name would change them all', [ASym.QualifiedName, Locals]);
end;

class function TTypeAtResolver.ResolveRenameTarget(const AStores: TArray<ISymbolStore>; const AFile: string; ALine, ACol: Integer): TRenameTargetAt;
var
  Dot: Boolean;
  Lhs: string ;
begin
  Result:= Default(TRenameTargetAt);
  if not TLiveDocuments.Readable(AFile) then
  begin
    Result.Reason:= 'the file cannot be read';
    Exit;
  end;
  var Lines: TArray<string>:= TLiveDocuments.ReadLines(AFile);
  if InRange(ALine, 1, Length(Lines)) then
  begin
    var Text: string:= Lines[ALine - 1];
    { the caret at the end of the line belongs to a name that ends there, not to one before a semicolon }
    if (ACol > 1) and (ACol = Length(Text) + 1) and CharInSet(Text[ACol - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
      Dec(ACol);
    Result.Token:= ExtractTokenAt(Text, ACol, Dot, Lhs);
    if Result.Token <> '' then ACol:= TokenStartCol(Text, ACol);
  end;
  if Result.Token = '' then
  begin
    Result.Reason:= 'there is no identifier at this position';
    Exit;
  end;

  var Store : ISymbolStore:= nil;
  var FileId: Int64:= 0;
  for var S in AStores do
  begin
    FileId:= S.FindFileIdByPath(AFile);
    if FileId <= 0 then Continue;
    Store:= S;
    Break;
  end;
  if Store = nil then
  begin
    Result.Reason:= 'the file is not in the project index';
    Exit;
  end;

  var Hits: TArray<TSymbol>:= SymbolsBoundAt(Store, FileId, Result.Token, ALine, ACol);
  var Ref: TReference:= Default(TReference);
  if Length(Hits) = 0 then Ref:= Store.FindReferenceAt(FileId, ALine, ACol);
  if (Length(Hits) = 0) and (Ref.Id <= 0) then
  begin
    Hits:= SymbolsNamedAt(Store, AFile, Lines, Result.Token, ALine, ACol);
    if Length(Hits) = 0 then
    begin
      { the implementation header repeats the parameters; the index keeps the declaration's rows only }
      var Routine: TSymbol:= Store.FindEnclosingRoutineByImpl(FileId, ALine);
      if (Routine.Id > 0) and IsInParamList(Lines, Routine.ImplStartLine, ALine, ACol) then
      begin
        var Param: TSymbol:= Store.FindChildSymbolByName(Routine.Id, Result.Token);
        if (Param.Id > 0) and (Param.Kind = skParam) then Hits:= [Param];
      end;
    end;
  end;

  if Length(Hits) = 0 then
    Result.Reason:= if SameText(Ref.ExternalKind, EXTERNAL_KIND_INTRINSIC) then Format('%s is a compiler intrinsic', [Result.Token])
                    else if SameText(Ref.ExternalKind, EXTERNAL_KIND_NAMESPACE) then Format('%s is a namespace segment of %s', [Result.Token, Ref.ExternalTarget])
                    else if Ref.ExternalTarget <> '' then Format('%s is a library symbol', [Ref.ExternalTarget])
                    else Format('the index does not say which "%s" this is; put the caret on its declaration, or reindex', [Result.Token])
  else if Length(Hits) > 1 then
    Result.Reason:= Format('"%s" is ambiguous here: %s or %s', [Result.Token, Hits[0].QualifiedName, Hits[1].QualifiedName])
  else if not SameText(Hits[0].Name, Result.Token) and not StartsText(Result.Token + '<', Hits[0].Name) then
    Result.Reason:= Format('"%s" here stands for %s', [Result.Token, Hits[0].QualifiedName])
  else
    Result.Reason:= SharedQNameReason(Store, Hits[0]);
  if Result.Reason = '' then Result.Target:= Hits[0];
end; // function

class function TTypeAtResolver.Resolve(const AStores: TArray<ISymbolStore>; const AFile: string; ALine, ACol: Integer): TTypeAtResult;
var
  Lines       : TArray<string>;
  LineText    : string        ;
  PrecedingDot: Boolean       ;
  LhsText     : string        ;
  FileId      : Int64         ;
  LhsSym      : TSymbol       ;
  ResolvedSym : TSymbol       ;
  Primary     : ISymbolStore  ;
  LhsStore    : ISymbolStore  ;
  Scope       : TNameScope    ;
  Hit         : TNameHit      ;
  MemberRef   : TReference    ;
  TypeGuess   : Boolean       ;

  { A value the lookup found by name, or a type chosen between same-named ones, taints the member found on it. }
  procedure MarkGuess;
  begin
    Result.ByNameOnly:= True;
    if Result.Note = '' then Result.Note:= 'by name only: the index does not bind this use';
  end;

  { The member-access LHS is often a VALUE (local/param/field/var), not a type: `ATokens.Count` where ATokens is a
    TThingList. Replaces it with its declared TYPE, read from its signature, so the member lookup runs against the type.
    FindTypeByText, not a bare first match: for a widely re-declared name that is usually a member-less shell, which
    makes every member lookup fall through to the owner-type floor. An inline `var X := ...` has no declared type: LhsSym
    becomes empty and the later sources (the receiver type the index recorded, the source scan) take over. }
  procedure LhsValueToType;
  begin
    if (LhsSym.Id <= 0) or (LhsSym.Kind in [skClass, skRecord, skInterface, skTypeAlias]) then Exit;
    LhsSym:= FindTypeByText(Scope, LhsSym.Signature, LhsStore, TypeGuess);
    if (LhsSym.Id > 0) and TypeGuess then MarkGuess;
  end;

begin
  Result:= Default(TTypeAtResult);
  Result.FileName        := AFile;
  Result.Line            := ALine;
  Result.Col             := ACol;
  Result.Note            := '';
  Result.ResolvedStoreIndex:= -1;

  if Length(AStores) = 0 then
  begin
    Result.Note:= 'no store.';
    Exit;
  end;
  { Primary = the store that OWNS the hovered file (its file-scoped lookups --
    containing symbol, local-var inference -- must use that DB); default AStores[0]. }
  Primary:= AStores[0];
  for var Item in AStores do
    if Item.FindFileIdByPath(AFile) > 0 then
    begin
      Primary:= Item;
      Break;
    end;

  { v(live-buffer): resolve against the client's buffer when it has one. The
    declaration this scans for (`var Foo: TBar;`) is frequently typed in the
    same edit as the member access being resolved. }
  if not TLiveDocuments.Readable(AFile) then
  begin
    Result.Note:= 'File not found.';
    Exit;
  end;
  Lines:= TLiveDocuments.ReadLines(AFile);
  if (ALine < 1) or (ALine > Length(Lines)) then
  begin
    Result.Note:= 'Line out of range.';
    Exit;
  end;
  LineText:= Lines[ALine - 1];
  Result.Token:= ExtractTokenAt(LineText, ACol, PrecedingDot, LhsText);

  FileId:= Primary.FindFileIdByPath(AFile);

  { v1.7: the units this file actually USES -- the fact that decides VCL vs FMX
    when both declare the same type name. Read once here rather than per
    candidate; empty when the file is not indexed, in which case the type
    lookup falls back to its old behaviour. }
  Scope:= Default(TNameScope);
  Scope.Stores:= AStores;
  if FileId > 0 then
    for var UU in Primary.GetUnitUsesForFile(FileId) do
      if UU.UnitName <> '' then Scope.UsedUnits:= Scope.UsedUnits + [UU.UnitName];

  { The hovering file's OWN unit -- the one scope AUsedUnits can never contain,
    because a unit does not use itself. Taken from the file name rather than the
    index so it is available even for a file no DB covers; Delphi requires the
    two to match, and a dotted unit name is the file's base name verbatim
    (System.IOUtils.pas -> System.IOUtils). }
  Scope.OwnUnit:= TPath.GetFileNameWithoutExtension(AFile);

  { v1.7: the PROJECT's framework, asked of the project store only. A library
    index carries Vcl.* and FMX.* alike by construction, so its answer describes
    the RTL rather than any consumer -- GuiFrameworkInUse says so itself, and
    returns '' on a tie rather than inventing a winner. Primary is the store
    that owns the hovered file, which is the project index whenever the file is
    indexed at all. }
  { 151 CF (LX-5 hover cost): asked LAZILY, in the member-access branch below (whose receiver
    type must be looked up). GuiFrameworkInUse is a GROUP BY over the whole
    unit_uses table, not cached by the store: asked eagerly it cost ~8 ms on a CLIENT copy
    for every hover, while a bare identifier never reads the answer. }

  { 1.67 TAILS167 R5: the routine scope of the position, so neither by-name
    lookup below answers with another routine's parameter or local. No scope
    (nil store) when the file is in no index: the lookups then run unscoped. }
  if FileId > 0 then
  begin
    Result.Containing:= Primary.FindContainingSymbol(FileId, ALine);
    Result.HasContain:= Result.Containing.Id > 0;
    Scope.RoutineStore:= Primary;
    Scope.RoutineIds  := RoutineScopeChain(Primary, FileId, ALine, Result.Containing);
  end;

  if Result.Token = '' then
  begin
    Result.Note:= 'No identifier at position.';
    Exit;
  end;

  { 1.71 TYPEATGUESS: the index's own binding of this use comes first, for a member as for a bare name. }
  if PrecedingDot and (FileId > 0) then BindFromIndexedRef(AStores, Primary, FileId, ALine, ACol, Result);

  var MemberBound: Boolean:= PrecedingDot and Result.HasResolved;
  if PrecedingDot and not MemberBound then
  begin
    LhsSym:= Default(TSymbol);
    Hit   := Default(TNameHit);
    MemberRef:= Default(TReference);
    if FileId > 0 then
    begin
      try
        Scope.Framework:= Primary.GuiFrameworkInUse;
      except
        on E: Exception do Scope.Framework:= '';   { never let a preference query break hover }
      end;
      MemberRef:= Primary.FindReferenceAt(FileId, ALine, ACol);
      if not SameText(MemberRef.NameText, Result.Token) then MemberRef:= Default(TReference);
      { 1.69 RENAME-FIX: the index's own binding of the LHS word first. Two classes of a unit can both have a field
        FLink of different types; by name the first class answered for either. }
      var LhsRef: TReference:= Primary.FindReferenceAt(FileId, ALine, Max(1, TokenStartCol(LineText, ACol) - 2));
      if (LhsRef.SymbolId > 0) and (SameText(LhsRef.NameText, LhsText) or EndsText('.' + LhsRef.NameText, LhsText)) then
      begin
        LhsSym:= Primary.GetSymbolById(LhsRef.SymbolId);
        { a routine's result type is not its signature's first word }
        if LhsSym.Kind in RoutineScopeKinds then LhsSym:= Default(TSymbol);
        LhsStore:= Primary;
      end;
    end;
    { v(dotted-lhs uses scope): the LHS gets the SAME scoping as a bare identifier. Reported:
      `TPath.GetDirectoryName(Fnm)` hovered TPath as System.IOUtils.TPath and GetDirectoryName as FMX.Objects.TPath --
      two hovers on ONE expression disagreeing. A LHS of '' is an expression (`TFoo(X).Bar`, `TList<T>.Create`): only
      the receiver type the index recorded can answer it. }
    if (LhsSym.Id <= 0) and (LhsText <> '') then
    begin
      Hit:= ResolveBareName(Scope, LhsText);
      if not Hit.ByNameOnly and (Hit.Sym.Id > 0) then
      begin
        LhsSym  := Hit.Sym;
        LhsStore:= Hit.Store;
      end;
    end;
    LhsValueToType;
    if (LhsSym.Id <= 0) and (MemberRef.ReceiverTypeText <> '') then
    begin
      { the recorded type is bare (`TList`); the receiver `TList<string>` still says which TList }
      var Recorded: string:= MemberRef.ReceiverTypeText;
      var Written : string:= if StartsText(Recorded + '<', MemberRef.ReceiverText) then MemberRef.ReceiverText else Recorded;
      LhsSym:= FindReceiverType(Scope, Written, LhsStore, TypeGuess);
      if (LhsSym.Id > 0) and TypeGuess then MarkGuess;
    end;
    if (LhsSym.Id <= 0) and (LhsText <> '') and (Hit.Sym.Id > 0) and (InferLocalVarType(Lines, ALine - 1, LhsText) = '') then
    begin
      LhsSym  := Hit.Sym;
      LhsStore:= Hit.Store;
      MarkGuess;
      LhsValueToType;
    end;
    { v0.46: LHS not a global symbol -> infer it as a local var/param and
      resolve its declared TYPE, so member access on a local narrows. }
    if (LhsSym.Id <= 0) and (LhsText <> '') then
    begin
      var InferredType: string:= InferLocalVarType(Lines, ALine - 1, LhsText);
      if InferredType <> '' then
      begin
        LhsSym:= FindTypeByText(Scope, InferredType, LhsStore, TypeGuess);
        if (LhsSym.Id > 0) and TypeGuess then MarkGuess;
        if LhsSym.Id <= 0 then Result.Note:= Format('inferred %s: %s (type not indexed)', [LhsText, InferredType]);
      end;
    end;
    if LhsSym.Id > 0 then
    begin
      { Direct child, else a member inherited from an ancestor of any store. }
      Hit:= FindMemberAcrossStores(Scope, LhsStore, LhsSym.Id, Result.Token, CallArgCountAt(Lines, ALine - 1, ACol));
      ResolvedSym:= Hit.Sym;
      if ResolvedSym.Id > 0 then
      begin
        Result.Resolved          := ResolvedSym;
        Result.HasResolved       := True;
        Result.ResolvedStoreIndex:= StoreIndexOf(AStores, Hit.Store);
      end
      else if LhsSym.Kind in [skClass, skRecord, skInterface, skTypeAlias] then
      begin
        { Not on the type or any same-store ancestor. If the LHS is an alias to a
          generic instantiation (TThingList = TMyList<TThing>), unwrap it: match
          the generic base by (name, arity) across ALL stores and resolve the
          member there (incl. that base's own ancestry). This is the cross-DB path
          -- the generic base typically lives in a separate library index. }
        var GBase : string      ;
        var GArity: Integer     ;
        var GenStore: ISymbolStore;
        if (LhsSym.Kind = skTypeAlias) and ParseGenericBase(LhsSym.Signature, GBase, GArity) then
        begin
          var BaseSym: TSymbol:= FindGenericBaseAnywhere(AStores, GBase, GArity, GenStore);
          if BaseSym.Id > 0 then
          begin
            var Mem: TSymbol:= ResolveMemberOnType(GenStore, BaseSym.Id, Result.Token, CallArgCountAt(Lines, ALine - 1, ACol));
            if Mem.Id > 0 then
            begin
              Result.Resolved          := Mem;
              Result.HasResolved       := True;
              Result.OwnerTypeFallback := False;
              Result.ResolvedStoreIndex:= StoreIndexOf(AStores, GenStore);
              Result.Note:= Format('resolved via generic base %s', [BaseSym.QualifiedName]);
            end;
          end;
        end;
        { Owner-type floor -- only if the generic step did not resolve. }
        if not Result.HasResolved then
        begin
          Result.Resolved          := LhsSym;
          Result.HasResolved       := True;
          Result.OwnerTypeFallback := True;
          Result.ResolvedStoreIndex:= StoreIndexOf(AStores, LhsStore);
          Result.Note:= Format('owner type %s (member may be inherited)', [LhsSym.QualifiedName]);
        end;
      end
      else Result.Note:= 'Member ' + Result.Token + ' not found on ' + LhsSym.QualifiedName + '.';
    end // if
    else if Result.Note = '' then
      Result.Note:= if LhsText = '' then 'unresolved: the index has no type for the expression before the dot'
                    else 'LHS ' + LhsText + ' unresolved.';
  end // if
  else if not MemberBound and AfterInherited(LineText, ACol) then
  begin
    { `inherited Create`: never the own class's member, which the scope order of a bare name would find first }
    var Own: TSymbol:= EnclosingType(Scope);
    if FileId > 0 then BindFromIndexedRef(AStores, Primary, FileId, ALine, ACol, Result);
    if not Result.HasResolved then
    begin
      Hit:= Default(TNameHit);
      var ArgCount: Integer:= CallArgCountAt(Lines, ALine - 1, ACol);
      if Own.Id > 0 then Hit:= FindMemberAcrossStores(Scope, Primary, Own.Id, Result.Token, ArgCount, True);
      if (Hit.Sym.Id <= 0) and (FileId > 0) then
      begin
        MemberRef:= Primary.FindReferenceAt(FileId, ALine, ACol);
        var Base: TSymbol:= FindReceiverType(Scope, MemberRef.ReceiverTypeText, LhsStore, TypeGuess);
        if (Base.Id > 0) and not TypeGuess then
          Hit:= FindMemberAcrossStores(Scope, LhsStore, Base.Id, Result.Token, ArgCount);
      end;
      Result.HasResolved:= Hit.Sym.Id > 0;
      if Result.HasResolved then
      begin
        Result.Resolved          := Hit.Sym;
        Result.ResolvedStoreIndex:= StoreIndexOf(AStores, Hit.Store);
      end
      else Result.Note:= 'unresolved: inherited from a type the index does not have';
    end;
  end
  else if not MemberBound then
  begin
    { v0.94 (hover scope fix): a bare identifier inside a routine body most
      often means THAT routine's own param/local, not some unrelated
      same-named global. Scope-first: find the routine whose IMPLEMENTATION
      BODY span contains the cursor line, and check whether Token is one of
      its direct children (param/local). Only fall through to the flat
      whole-DB name lookup when no such scoped match exists. }
    if FileId > 0 then
    begin
      var EnclRoutine: TSymbol:= Primary.FindEnclosingRoutineByImpl(FileId, ALine);
      if EnclRoutine.Id > 0 then
      begin
        var Local: TSymbol:= Primary.FindChildSymbolByName(EnclRoutine.Id, Result.Token);
        if (Local.Id > 0) and (Local.Kind in [skParam, skLocalVar]) then
        begin
          Result.Resolved          := Local;
          Result.HasResolved       := True;
          Result.ResolvedStoreIndex:= StoreIndexOf(AStores, Primary);
        end;
      end;
    end;

    { 1.52 EXTGAPS (D7b): the indexed binding first -- see BindFromIndexedRef. }
    if (not Result.HasResolved) and (FileId > 0) then BindFromIndexedRef(AStores, Primary, FileId, ALine, ACol, Result);

    { 1.69 RENAME-FIX: no ref covers a declaration's own name, so ask which symbol is declared HERE before any lookup
      by name: the first `DoIt` of the unit used to answer for every class's DoIt. }
    if (not Result.HasResolved) and (FileId > 0) and (Primary.FindReferenceAt(FileId, ALine, ACol).Id <= 0) then
    begin
      var Here: TArray<TSymbol>:= SymbolsNamedAt(Primary, AFile, Lines, Result.Token, ALine, TokenStartCol(LineText, ACol));
      if Length(Here) > 0 then
      begin
        Result.Resolved          := Here[0];
        Result.HasResolved       := True;
        Result.ResolvedStoreIndex:= StoreIndexOf(AStores, Primary);
      end;
    end;

    if (not Result.HasResolved) and SameText(Result.Token, RESULT_NAME) and (Length(Scope.RoutineIds) > 0) then
    begin
      { Result has no symbol of its own; the index may hold a member of that name (TMatch.Result) }
      var Func: TSymbol:= Primary.GetSymbolById(Scope.RoutineIds[0]);
      var ResultType: string:= ResultTypeOfSignature(Func.Signature);
      if ResultType <> '' then
      begin
        Result.Resolved.Name         := RESULT_NAME;
        Result.Resolved.QualifiedName:= Func.QualifiedName + '.' + RESULT_NAME;
        Result.Resolved.Signature    := ResultType;
        Result.Resolved.Kind         := skLocalVar;
        Result.HasResolved           := True;
      end;
    end;

    if not Result.HasResolved then
    begin
      Hit:= ResolveBareName(Scope, Result.Token);
      { v0.46: a declaration in the source above says more than a search by name }
      var InferredType: string:= if Hit.Loose then InferLocalVarType(Lines, ALine - 1, Result.Token) else '';
      if InferredType <> '' then
      begin
        ResolvedSym:= FindTypeByText(Scope, InferredType, Hit.Store, TypeGuess);
        Result.Note:= Format('%s: %s', [Result.Token, InferredType]) + (if ResolvedSym.Id > 0 then '' else ' (type not indexed)');
        if ResolvedSym.Id > 0 then
        begin
          Result.Resolved          := ResolvedSym;
          Result.HasResolved       := True;
          Result.ByNameOnly        := TypeGuess;
          Result.ResolvedStoreIndex:= StoreIndexOf(AStores, Hit.Store);
        end;
      end
      else if Hit.Sym.QualifiedName <> '' then
      begin
        Result.Resolved          := Hit.Sym;
        Result.HasResolved       := True;
        Result.IsIntrinsic       := Hit.Sym.Id <= 0;
        Result.ResolvedStoreIndex:= StoreIndexOf(AStores, Hit.Store);
        if Hit.ByNameOnly then MarkGuess;
      end
      else if Length(Hit.Candidates) > 1 then
      begin
        Result.Ambiguous:= True;
        Result.Note:= Format('unresolved: the index does not bind this use, and by name it could be any of %d symbols (%s, %s%s)',
          [Length(Hit.Candidates), Hit.Candidates[0], Hit.Candidates[1], if Length(Hit.Candidates) > 2 then ', ...' else '']);
      end
      else Result.Note:= 'unresolved (local type not inferred)';
    end; // if not Result.HasResolved
  end; // else

  if Result.HasResolved and (Result.Resolved.Id > 0) then
  begin
    { Doc lives in the SAME store the symbol came from (ids are per-DB). }
    var DocStore: ISymbolStore:= Primary;
    if (Result.ResolvedStoreIndex >= 0) and (Result.ResolvedStoreIndex <= High(AStores)) then
      DocStore:= AStores[Result.ResolvedStoreIndex];
    Result.Doc:= DocStore.GetSymbolDoc(Result.Resolved.Id);
    Result.HasDoc:= Result.Doc.HasContent;
  end;
end; // function

class function TTypeAtResolver.ResolveMemberScope(const AStores: TArray<ISymbolStore>; const AFile: string;
  ALine, ALhsEndCol: Integer; out AStore: ISymbolStore): TSymbol;
var
  Res     : TTypeAtResult ;
  Lines   : TArray<string>;
  VT      : string        ;
  LhsTok  : string        ;
  Dot     : Boolean       ;
  Ignored : string        ;
  GBase   : string        ;
  GArity  : Integer       ;
  GenStore: ISymbolStore  ;
  BaseSym : TSymbol       ;
begin
  Result:= Default(TSymbol);
  AStore:= nil;
  if Length(AStores) = 0 then Exit;

  Res:= Resolve(AStores, AFile, ALine, ALhsEndCol);

  { 1. The LHS already IS a type -- `TFoo.`. }
  if Res.HasResolved and (Res.Resolved.Kind in [skClass, skRecord, skInterface, skTypeAlias]) then
  begin
    Result:= Res.Resolved;
    AStore:= if InRange(Res.ResolvedStoreIndex, 0, High(AStores)) then AStores[Res.ResolvedStoreIndex] else AStores[0];
  end
  { 2. The LHS is a VALUE -- param, local, field, var. THIS is the step that was
       missing: Resolved.Kind is skParam/skLocalVar/skField here and never a class
       kind, while the declared type name sits in Signature. }
  else if Res.HasResolved then
  begin
    VT:= TypeIdentOfSignature(Res.Resolved.Signature);
    if VT <> '' then Result:= FindTypeWithMembersAnywhere(AStores, VT, AStore);
  end;

  { 3. Nothing indexed under that name -- infer the declaration by scanning the
       source above the cursor, the same fallback Resolve uses for locals. }
  if (Result.Id <= 0) and TLiveDocuments.Readable(AFile) then
  begin
    Lines:= TLiveDocuments.ReadLines(AFile);
    if InRange(ALine, 1, Length(Lines)) then
    begin
      LhsTok:= ExtractTokenAt(Lines[ALine - 1], ALhsEndCol, Dot, Ignored);
      if LhsTok <> '' then
      begin
        VT:= InferLocalVarType(Lines, ALine - 1, LhsTok);
        if VT <> '' then Result:= FindTypeWithMembersAnywhere(AStores, VT, AStore);
      end;
    end;
  end;

  { 4. An alias to a generic instantiation (TThingList = TMyList<TThing>) has no
       members of its own -- unwrap to the generic base, which usually lives in a
       different index than the alias. }
  if (Result.Id > 0) and (Result.Kind = skTypeAlias) and ParseGenericBase(Result.Signature, GBase, GArity) then
  begin
    BaseSym:= FindGenericBaseAnywhere(AStores, GBase, GArity, GenStore);
    if BaseSym.Id > 0 then
    begin
      Result:= BaseSym;
      AStore:= GenStore;
    end;
  end;

  if Result.Id <= 0 then AStore:= nil;
end; // function

class function TTypeAtResolver.CollectMembers(const AStore: ISymbolStore; ATypeId: Int64): TArray<TSymbol>;
var
  Anc  : TArray<TTypeAncestor>;
  Kids : TArray<TSymbol>      ;
  I    : Integer              ;
  Count: Integer              ;

  procedure AddUnique(const ASym: TSymbol);
  var
    K  : Integer;   { LOCAL on purpose -- sharing the outer J would corrupt the
                      ancestor loop that calls this. }
    Dup: Boolean;
  begin
    { Linear scan rather than a dictionary: a type's member list is tens of
      entries, and this avoids pulling Generics.Collections into the resolver. }
    if ASym.Name = '' then Exit;
    Dup:= False;
    for K:= 0 to Count - 1 do
      if SameText(Result[K].Name, ASym.Name) then
      begin
        Dup:= True;
        Break;
      end;
    if Dup then Exit;
    if Count = Length(Result) then SetLength(Result, (Count + 1) * 2);
    Result[Count]:= ASym;
    Inc(Count);
  end;

begin
  SetLength(Result, 0);
  Count:= 0;
  if (AStore = nil) or (ATypeId <= 0) then Exit;

  { Own members first, so an override shadows the ancestor's declaration -- the
    nearest one is the one the editor should describe. }
  Kids:= AStore.FindAllChildSymbols(ATypeId);
  for I:= 0 to High(Kids) do AddUnique(Kids[I]);

  Anc:= AStore.GetTransitiveAncestors(ATypeId);
  for var Elem in Anc do
  begin
    if Elem.SymbolId <= 0 then Continue;   // unresolved ancestor edge (unindexed alias)
    Kids:= AStore.FindAllChildSymbols(Elem.SymbolId);
    for var Item in Kids do AddUnique(Item);
  end;

  SetLength(Result, Count);
end; // function

class function TTypeAtResolver.RenderText( const AResult: TTypeAtResult): string;
var
  SB: TStringBuilder;
begin
  SB:= TStringBuilder.Create;
  try
    SB.AppendLine('File:         ' + AResult.FileName);
    SB.AppendLine(Format('Position:     line %d, col %d', [AResult.Line, AResult.Col]));
    if AResult.HasContain then SB.AppendLine('Containing:   ' + AResult.Containing.QualifiedName);
    if AResult.Token <> '' then SB.AppendLine('Token:        ' + AResult.Token);
    if AResult.HasResolved then
    begin
      SB.AppendLine('Resolved:     ' + AResult.Resolved.QualifiedName);
      if AResult.Resolved.Signature <> '' then SB.AppendLine('Signature:    ' + AResult.Resolved.Signature);
      if AResult.ByNameOnly then SB.AppendLine('Guess:        ' + AResult.Note);
    end
    else if AResult.Note <> '' then SB.AppendLine('Resolved:     ' + AResult.Note);
    // v(ADP3 T1) review fix (finding 1): strip the ownership marker before it
    // reaches this plain-text render -- see TDocRegions.StripForDisplay's own
    // comment; the read path (AResult.Doc.Summary itself) must keep it. Test
    // the CLEANED summary for emptiness, not the raw one.
    var CleanTypeAtSummary: string:= TDocRegions.StripForDisplay(AResult.Doc.Summary);
    if AResult.HasDoc and (CleanTypeAtSummary <> '') then SB.AppendLine('Doc:          ' + CleanTypeAtSummary);
    Result:= SB.ToString;
  finally
    SB.Free;
  end; // try
end; // function

{ 1.69 PLUGIN-LIBDB: every string field goes through TJSONString, so a double quote or a backslash in the
  signature (a default value such as 'say "hi"') or in the note cannot break the document. }
class function TTypeAtResolver.RenderJson( const AResult: TTypeAtResult): string;

  function Q(const AText: string): string;
  begin
    var J: TJSONString:= TJSONString.Create(AText);
    try
      Result:= J.ToJSON;
    finally
      J.Free;
    end;
  end;

const
  JSON_BOOL: array[Boolean] of string = ('false', 'true');
begin
  Result:= Format(
    '{"file":%s,"line":%d,"col":%d,"token":%s,' + '"containing":%s,"resolved":%s,"signature":%s,"note":%s,' + '"owner_type_fallback":%s,"by_name_only":%s}', [
      Q(StringReplace(AResult.FileName, '\', '/', [rfReplaceAll])), AResult.Line, AResult.Col, Q(AResult.Token), Q(AResult.Containing.QualifiedName), Q(AResult.Resolved.QualifiedName),
      Q(AResult.Resolved.Signature), Q(AResult.Note), JSON_BOOL[AResult.OwnerTypeFallback], JSON_BOOL[AResult.ByNameOnly]]);
end;

end.
