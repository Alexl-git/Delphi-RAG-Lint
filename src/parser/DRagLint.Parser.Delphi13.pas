unit DRagLint.Parser.Delphi13;

interface

uses
  System.SysUtils
  , System.StrUtils
  , System.Classes
  , System.Generics.Collections
  , TreeSitter
  , TreeSitterLib
  , DRagLint.Core  .Model
  , DRagLint.Core  .Interfaces
  , DRagLint.Parser.SpringDI
  , DRagLint.Preprocess.Types { NormalizeLoneCR -- ONE definition, in the hash surface }
  ;

type
  /// <summary>1.71: one parse's syntax tree with the bytes its nodes index, as TParseResult.SourceTree hands it out.</summary>
  /// <remarks>Owns the tree: it is freed with the last reference, and every node read from it is invalid
  /// from then on. Read only; not thread-safe (one thread at a time).</remarks>
  ISourceTree = interface
    ['{6E0F3C52-9B7A-4E0E-A6C1-5D1C2B7F4A71}']
    /// <summary>The parsed tree.</summary>
    /// <returns>Never nil; owned by this object, the caller must not free it.</returns>
    function Tree: TTSTree;
    /// <summary>The exact bytes the parser saw (lone CRs normalised).</summary>
    /// <returns>The buffer the node offsets index; must not be modified.</returns>
    function Src: TBytes;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.Charts.FieldEvents.CallsOfEventCode (DRagLint.Charts.FieldEvents.pas), [drag-lint]DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoDumpParseUses (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoLintTree (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.OutlineFreshParse (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.Convert.UsesReconcile.ReindexText (DRagLint.Convert.UsesReconcile.pas), [drag-lint]DRagLint.Core.Indexer.ParseInHost (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Format.Yadf.TYadfFormatter.SymbolFingerprint (DRagLint.Format.Yadf.pas), [drag-lint]DRagLint.LSP.Server.TLSPServer.BuildEphemeralStore (DRagLint.LSP.Server.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.Charts.FieldEvents, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Convert.UsesReconcile, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Format.Yadf, [drag-lint]DRagLint.LSP.Server</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDelphi13Parser = class(TInterfacedObject, IParser)
    strict private
      FLanguage: PTSLanguage;
    public
      { v0.42: deep scan -> emit identifier usage refs (read/write/attribute).
      Set by the indexer from the --deep/--shallow flag before parsing. }
      EmitUsageRefs: Boolean;
      /// <summary><!-- drag-lint:auto sum -->TDelphi13Parser</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.DoDumpParseUses (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.DoLintTree (DRagLint.CLI.OtherVerbs.pas) (+5 more)</para>
      /// <para>Calls: DRagLint.Parser.Delphi13.tree_sitter_delphi13</para>
      /// <para>constructor</para>
      /// <para>Writes: FLanguage</para>
      /// <seealso cref="DRagLint.Parser.Delphi13.tree_sitter_delphi13"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.FileExtensions"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.LanguageName"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.Parse"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.ParseAsInclude"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create;
      /// <returns><!-- drag-lint:auto -->string -- Observed: 'delphi13'.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Implements: DRagLint.Core.Interfaces.IParser.LanguageName</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.Create"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.FileExtensions"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.Parse"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.ParseAsInclude"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function LanguageName: string                                               ;
      /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: ['.pas',
      /// '.dpr', '.dpk', '.inc'].</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Implements: DRagLint.Core.Interfaces.IParser.FileExtensions</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.Create"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.LanguageName"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.Parse"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.ParseAsInclude"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FileExtensions: TArray<string>                                     ;
      /// <param name="ASource"><!-- drag-lint:auto type -->const TBytes</param>
      /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TParseResult -- Observed:
      /// ParseAsInclude(ASource, AFilePath, '', '').</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Parser.Delphi13.TDelphi13Parser.ParseAsInclude</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IParser.Parse</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.ParseAsInclude"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.Create"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.FileExtensions"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.TDelphi13Parser.LanguageName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Parse(const ASource: TBytes; const AFilePath: string): TParseResult;
      /// <summary>1.69 INC-QNAME (parser half): parses an include file (.inc) as the text it is
      /// inside its host unit -- every declaration it holds is qualified under the host
      /// (uInc.IncProc, uInc.IncConst, not IncProc / IncConst) and stamped with the host's section.</summary>
      /// <param name="ASource">The include's bytes, as for Parse.</param>
      /// <param name="AFilePath">The include's own path (rows stay on this file).</param>
      /// <param name="AHostUnit">The host unit's name as its `unit` line gives it; '' = Parse exactly.</param>
      /// <param name="AHostSection">'interface' or 'implementation': the section of the host the
      /// {$I} stands in; '' leaves the section unset, as Parse does.</param>
      /// <param name="ADeclSection">2.16: type, const, var or resourcestring when that word stands in the host and ASource
      /// begins with a bare declaration behind it (TPPIncludeSite.Section). The text is parsed with a line of that word before
      /// it, and the line is cut from the tree again, so every position is one of ASource.</param>
      /// <returns>The same shapes Parse returns, qualified under AHostUnit.</returns>
      /// <exception cref="ETreeSitterException">As Parse.</exception>
      /// <remarks>
      /// Thread-safe like Parse (no field written; the host travels per call). The
      /// host-unit symbol is NOT emitted and top-level rows keep ParentIdx -1: parenting them to the
      /// host's skUnit row, pairing an interface half in one include with an implementation half in
      /// another, and choosing the host of an .inc included by several units are the caller's
      /// (Core.Indexer, EXT169-STORE). An .inc that is a whole unit (has its own `unit` line) keeps
      /// that unit's name.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.Indexer.ParseInHost (DRagLint.Core.Indexer.pas), DRagLint.Parser.Delphi13.TDelphi13Parser.Parse (DRagLint.Parser.Delphi13.pas)</para>
      /// <para>Calls: Default, DRagLint.Doc.SymbolFacts.HarvestJoinedSqlTexts, DRagLint.Doc.SymbolFacts.HarvestNameRefArgs, DRagLint.Parser.Delphi13.CollectParseErrors, DRagLint.Parser.Delphi13.EmitNoReturnExtras, DRagLint.Parser.Delphi13.FilterConstCandidates, DRagLint.Parser.Delphi13.HarvestAttributes, DRagLint.Parser.Delphi13.HarvestStringLiterals, DRagLint.Parser.Delphi13.TSourceTree.Create, DRagLint.Parser.Delphi13.TV163Collector.Create (+15 more)</para>
      /// <para>Reads: FLanguage, EmitUsageRefs</para>
      /// <seealso cref="DRagLint.Doc.SymbolFacts.HarvestJoinedSqlTexts"/>
      /// <seealso cref="DRagLint.Doc.SymbolFacts.HarvestNameRefArgs"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.CollectParseErrors"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.EmitNoReturnExtras"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.FilterConstCandidates"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ParseAsInclude(const ASource: TBytes; const AFilePath, AHostUnit, AHostSection: string;
        const ADeclSection: string = ''): TParseResult;
  end;

/// <returns><!-- drag-lint:auto type -->PTSLanguage</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.OtherVerbs.DoInfo (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.Lint.Linter.TLinter.Create (DRagLint.Lint.Linter.pas), [drag-lint]DRagLint.LSP.SyntaxTree.ParseDelphiUtf8 (DRagLint.LSP.SyntaxTree.pas), [drag-lint]DRagLint.Parser.Delphi13.TDelphi13Parser.Create (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Query.ScmFind.CompileScm (DRagLint.Query.ScmFind.pas), [drag-lint]DRagLint.V151.DFMA.Support.LoadPasSummary (DRagLint.V151.DFMA.Support.pas)</para>
/// <para>Directives: cdecl; external</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function tree_sitter_delphi13: PTSLanguage; cdecl;
external 'tree-sitter-delphi13' delayed;

type
  /// <summary>X4: one SCOPEDENUMS switch met in a scanned text.</summary>
  /// <remarks>
  /// Offset is the byte offset of the directive's opening bracket;
  /// IsOn is the state it sets. E14 exported it so the indexer can carry a
  /// switch written inside an include file into the host.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Parser.Delphi13.pas), DRagLint.Index.IncludeUses.ApplyIncludeScopedEnums (DRagLint.Index.IncludeUses.pas), DRagLint.Index.IncludeUses.IncludeEffect (DRagLint.Index.IncludeUses.pas), DRagLint.Parser.Delphi13.ScanScopedEnumSwitches (DRagLint.Parser.Delphi13.pas), DRagLint.Parser.Delphi13.ScanScopedEnumSwitches.ConsiderDirective (DRagLint.Parser.Delphi13.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.Index.IncludeUses, DRagLint.Parser.Delphi13</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TScopedEnumSwitch = record
    /// <summary>Byte offset of the directive's opening bracket.</summary>
    Offset: Integer;
    /// <summary>True for ON, False for OFF.</summary>
    IsOn  : Boolean;
  end;

/// <summary>Every SCOPEDENUMS ON/OFF switch in ASource, in source order.</summary>
/// <param name="ASource">Preprocessed bytes (an inactive branch is already
/// blanked); a host file or an include's TPPIncludeSite.Resolved.</param>
/// <returns>The switches; empty when none. String literals and comments that
/// are not directives are skipped.</returns>
/// <remarks>
/// Pure; thread-safe. X4, exported for E14.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.IncludeUses.ApplyIncludeScopedEnums (DRagLint.Index.IncludeUses.pas), DRagLint.Index.IncludeUses.IncludeEffect (DRagLint.Index.IncludeUses.pas), DRagLint.Parser.Delphi13.TWalkState.Create (DRagLint.Parser.Delphi13.pas)</para>
/// <para>Calls: DRagLint.Parser.Delphi13.ScanScopedEnumSwitches.ConsiderDirective, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, Trim, UpperCase</para>
/// <para>Returns: nil; Found.ToArray</para>
/// <para>Complexity: 25 (cyclomatic, outer body), 79 lines (full implementation)</para>
/// <seealso cref="DRagLint.Parser.Delphi13.ScanScopedEnumSwitches.ConsiderDirective"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ScanScopedEnumSwitches(const ASource: TBytes): TArray<TScopedEnumSwitch>;

implementation

uses
  DRagLint.Core.Encoding  { 1.52 EXTGAPS2: Utf8ByteColToCharCol -- index columns are character columns }
  , DRagLint.Parser.TreeErrors
  , DRagLint.Parser.ValueUses
  , DRagLint.Doc.SymbolFacts; { 1.67 L6-SQLJOIN: HarvestJoinedSqlTexts -- shares the D18 SQL.Add run rule; 1.69 HarvestNameRefArgs }

{ 1.52 EXTGAPS2: the 1-based CHARACTER column of ANode's start / end. tree-sitter reports byte columns, so
  every non-ASCII character earlier on the line moved each column the index stored. }
function NodeStartCharCol(const ANode: TTSNode; const ASource: TBytes): Integer;
begin
  Result:= Utf8ByteColToCharCol(ASource, ANode.StartByte, ANode.StartPoint.column) + 1;
end;

function NodeEndCharCol(const ANode: TTSNode; const ASource: TBytes): Integer;
begin
  Result:= Utf8ByteColToCharCol(ASource, ANode.EndByte, ANode.EndPoint.column) + 1;
end;

function NodeText(const ANode: TTSNode; const ASource: TBytes): string;
var
  StartIdx: Integer;
  EndIdx  : Integer;
  Len     : Integer;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  StartIdx:= Integer(ANode.StartByte);
  EndIdx  := Integer(ANode.EndByte  );
  Len:= EndIdx - StartIdx;
  if (Len <= 0) or (StartIdx < 0) or (EndIdx > Length(ASource)) then Exit;
  Result:= TEncoding.UTF8.GetString(ASource, StartIdx, Len);
end;

// EXT-E1 (1.37.0): the text of ANode with every `comment` descendant replaced
// by ONE space. Comments are tree-sitter extras, so a line comment carrying a
// review marker after a parameter line, or a brace / paren-star block between
// parameters, is a child of declArgs and NodeText carried it into
// symbols.signature (and hover split it into a fake parameter name). The space
// keeps the tokens on either side apart; callers collapse whitespace anyway.
// Byte ranges are concatenated BEFORE the UTF-8 decode, so a multi-byte
// character is never split.
function NodeTextSansComments(const ANode: TTSNode; const ASource: TBytes): string;
var
  Buf : TBytes ;
  Used: Integer;

  procedure Append(AFrom, ATo: Integer);
  begin
    if ATo <= AFrom then Exit;
    Move(ASource[AFrom], Buf[Used], ATo - AFrom);
    Inc(Used, ATo - AFrom);
  end;

  { Appends ANode's bytes from APos to its end, skipping comment subtrees;
    returns the byte offset reached. }
  function Walk(const AN: TTSNode; APos: Integer): Integer;
  var
    i    : Integer;
    Child: TTSNode;
  begin
    Result:= APos;
    for i:= 0 to AN.NamedChildCount - 1 do
    begin
      Child:= AN.NamedChild(i);
      if Child.NodeType = 'comment' then
      begin
        Append(Result, Integer(Child.StartByte));
        Buf[Used]:= Ord(' ');
        Inc(Used);
        Result:= Integer(Child.EndByte);
      end
      else if Child.NamedChildCount > 0 then
        Result:= Walk(Child, Result);
    end;
  end;

var
  StartIdx: Integer;
  EndIdx  : Integer;
  Reached : Integer;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  StartIdx:= Integer(ANode.StartByte);
  EndIdx  := Integer(ANode.EndByte  );
  if (EndIdx - StartIdx <= 0) or (StartIdx < 0) or (EndIdx > Length(ASource)) then Exit;
  { A comment is never shorter than the one space that replaces it, so the
    output fits in the input's length. }
  SetLength(Buf, EndIdx - StartIdx);
  Used   := 0;
  Reached:= Walk(ANode, StartIdx);
  Append(Reached, EndIdx);
  Result:= TEncoding.UTF8.GetString(Buf, 0, Used);
end;

// METHCMT (2.3): a routine header's dotted name as the compiler reads it -- every comment (brace, paren-star or
// line, before or after a dot) and every blank dropped, so a brace comment between TFoo. and TBar.Baz reads
// TFoo.TBar.Baz.
function DottedNameText(const ANode: TTSNode; const ASource: TBytes): string;
begin
  Result:= NodeTextSansComments(ANode, ASource).Replace(' ', '').Replace(#9, '').Replace(#13, '').Replace(#10, '');
end;

{ 2.11: the name of a declaration with its type parameters on one line, without comments: 'TPair<K, V: record>'. }
function GenericNameText(const AName: TTSNode; const ASource: TBytes): string;
begin
  Result:= string.Join(' ', NodeTextSansComments(AName, ASource).Split([' ', #9, #13, #10], TStringSplitOptions.ExcludeEmpty));
end;

function FindNamedChildOfType(const AParent: TTSNode; const AType: string): TTSNode;
var
  i    : Integer;
  Child: TTSNode;
begin
  // Default(TTSNode) is the null sentinel - ts_node_is_null() returns true
  // for a zero-filled record. Avoid AParent.Child(-1) which casts -1 to
  // UInt32 and trips ERangeError under {$R+}.
  Result:= Default(TTSNode);
  for i:= 0 to AParent.NamedChildCount - 1 do
  begin
    Child:= AParent.NamedChild(i);
    if Child.NodeType = AType then Exit(Child);
  end;
end;

{ 1.63 X6-5: the argument nodes of an exprCall / exprSubscript, in source order: the named children
  of its exprArgs without extras (comments) and Write-style `:4:2` formats -- the same list
  EmitCallLiteralArgs numbers, so call_arg_counts.arg_count = call_literal_args.arg_count. }
function CallArgNodes(const ACall: TTSNode): TArray<TTSNode>;
var
  Args: TTSNode;
  Arg : TTSNode;
  I   : Integer;
begin
  Result:= nil;
  Args:= FindNamedChildOfType(ACall, 'exprArgs');
  if Args.IsNull then Exit;
  for I:= 0 to Args.NamedChildCount - 1 do
  begin
    Arg:= Args.NamedChild(I);
    if Arg.IsExtra or (Arg.NodeType = 'legacyFormat') then Continue;
    Result:= Result + [Arg];
  end;
end;

{ X4 (INBOX-new-rules A3): every SCOPEDENUMS ON/OFF switch in ASource, in
  source order. ASource is the text the parser sees -- the PREPROCESSED bytes
  when the indexer preprocesses, where an unknown dollar-directive in an
  ACTIVE branch survives verbatim and one in an inactive branch is blanked, so
  only switches the compiler would honour are found. String literals, line
  comments and brace / paren-star comments that are not directives are
  skipped, so commented-out text never counts. A switch inside an INCLUDE file
  is not seen HERE (the include body is not in ASource); since E14 the indexer
  scans each active include's own bytes with this same function and re-derives
  the fact (DRagLint.Index.IncludeUses.ApplyIncludeScopedEnums).
  Directive bytes are named constants; this comment deliberately writes no
  bare bracket so the directive lexer never mistakes it for one. }
function ScanScopedEnumSwitches(const ASource: TBytes): TArray<TScopedEnumSwitch>;
const
  B_LF     = 10 ;
  B_QUOTE  = 39 ;
  B_LPAREN = 40 ;
  B_RPAREN = 41 ;
  B_STAR   = 42 ;
  B_SLASH  = 47 ;
  B_DOLLAR = 36 ;
  B_LBRACE = 123;
  B_RBRACE = 125;
  SWITCH_NAME = 'SCOPEDENUMS';
var
  Len : Integer;
  I   : Integer;
  Body: Integer;
  Stop: Integer;
  Found: TList<TScopedEnumSwitch>;

  { The directive body [ABody, AStop) names SCOPEDENUMS followed by ON or OFF:
    record the switch at AAt. Anything else is ignored. }
  procedure ConsiderDirective(AAt, ABody, AStop: Integer);
  var
    Text : string;
    Words: TArray<string>;
    Sw   : TScopedEnumSwitch;
  begin
    if AStop <= ABody then Exit;
    Text:= UpperCase(Trim(TEncoding.ASCII.GetString(ASource, ABody, AStop - ABody)));
    Words:= Text.Split([' ', #9, #13, #10], TStringSplitOptions.ExcludeEmpty);
    if (Length(Words) < 2) or (Words[0] <> SWITCH_NAME) then Exit;
    if (Words[1] <> 'ON') and (Words[1] <> 'OFF') then Exit;
    Sw.Offset:= AAt;
    Sw.IsOn  := Words[1] = 'ON';
    Found.Add(Sw);
  end;

begin
  Result:= nil;
  Len:= Length(ASource);
  Found:= TList<TScopedEnumSwitch>.Create;
  try
    I:= 0;
    while I < Len do
    begin
      if ASource[I] = B_QUOTE then
      begin
        Inc(I);
        while (I < Len) and (ASource[I] <> B_QUOTE) and (ASource[I] <> B_LF) do Inc(I);
        Inc(I);
      end
      else if (ASource[I] = B_SLASH) and (I + 1 < Len) and (ASource[I + 1] = B_SLASH) then
      begin
        while (I < Len) and (ASource[I] <> B_LF) do Inc(I);
      end
      else if ASource[I] = B_LBRACE then
      begin
        Body:= I + 1;
        Stop:= Body;
        while (Stop < Len) and (ASource[Stop] <> B_RBRACE) do Inc(Stop);
        if (Body < Len) and (ASource[Body] = B_DOLLAR) then ConsiderDirective(I, Body + 1, Stop);
        I:= Stop + 1;
      end
      else if (ASource[I] = B_LPAREN) and (I + 1 < Len) and (ASource[I + 1] = B_STAR) then
      begin
        Body:= I + 2;
        Stop:= Body;
        while (Stop + 1 < Len) and not ((ASource[Stop] = B_STAR) and (ASource[Stop + 1] = B_RPAREN)) do Inc(Stop);
        if Stop + 1 >= Len then Stop:= Len;
        if (Body < Len) and (ASource[Body] = B_DOLLAR) then ConsiderDirective(I, Body + 1, Stop);
        I:= Stop + 2;
      end
      else
        Inc(I);
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
  end;
end; // function

type
  { b5 (spec 2026-11-06-raise-handle-type-facts, sec. 3.1): one open `except` context, by byte
    range. TypeName is '' for a bare `except` body and an `else` part: a raise there re-raises
    an unknown type, and must not inherit the type of an outer handler. }
  THandlerFrame = record
    StartByte: Cardinal;
    EndByte  : Cardinal;
    VarName  : string  ;
    TypeName : string  ;
  end;

  TWalkState = class
    Source     : TBytes              ;
    { b5: the except contexts Walk has entered; see EnclosingHandlerFrame. }
    HandlerFrames: TArray<THandlerFrame>;
    { X4: the SCOPEDENUMS switches of Source, in source order (see
      ScanScopedEnumSwitches); read by ScopedEnumsAt. }
    ScopedEnumSwitches: TArray<TScopedEnumSwitch>;
    Symbols    : TList<TSymbol>      ;
    References : TList<TReference>   ;
    UsesEntries: TList<TUnitUse>     ; { v0.40.4 }
    DiBindings : TList<TDiBindingRow>; { v8: Spring4D DI registrations }
    { Current member visibility while walking a class/record body -- set by the
      declSection handler ('public'/'private'/'protected'/'published', with a
      'strict ' prefix when applicable) and stamped into each member's
      Modifiers.  Drives the UML visibility glyphs (+/-/#/~) in the graph. }
    CurrentVisibility: string;
    { v22: was a visibility keyword actually written for the section the walk is
      currently inside? True outside any class body, where the question does not
      arise -- see VisibilityOfSection. }
    CurrentVisExplicit: Boolean;
    { 'interface' | 'implementation' | '' -- which unit section the current
      symbol lives in; stamped into TSymbol.Section by Emit (agent gap #3:
      tells whether a symbol is usable from another unit). }
    CurrentSection: string;
    { N-06: 1-based line of the unit's implementation keyword; 0 = none. }
    ImplementationLine: Integer;
    { 150 EX3: the parsed file's name without folder or extension; names the
      program symbol of a headerless .dpr (no `program X;` line). }
    FileStem: string;
    { v0.42: when True (deep scan), emit read/write/attribute usage references
      for identifiers in expression position, so Find-Usages works for
      variables/components/properties -- not just calls. Off = today's
      call/type_use-only behaviour (shallow scan, e.g. libraries). }
    EmitUsageRefs: Boolean;
    { v0.48: nesting depth while walking routine bodies. 0 = top-level (unit /
      implementation section). Lets us emit a symbol only for TOP-LEVEL
      implementation-only free routines, never for nested local procedures. }
    RoutineDepth: Integer;
    { 1.26.0 (item 4): index into Symbols of the named routine whose body is being
      walked (nested routines set their own); -1 outside any routine body. The
      on E: T do handler variable is emitted as a local_var parented to it. }
    CurrentRoutineIdx: Integer;
    { 1.56 EXT-A1: the symbol_extras rows of the file (B1 noreturn, B2 variant part, B8 parameter
      mode); SymbolIdx indexes Symbols. Sparse: see AddExtra. }
    Extras     : TList<TSymbolExtraRow>;
    { 1.56 EXT-A1 (SPEC-SEARCH C-1): "this literal is argument k of that call", in source order.
      CLA_KIND_CONST rows are CANDIDATES until FilterConstCandidates has run (it drops them,
      keeps them or turns them into CLA_KIND_IDENT). }
    LiteralArgs: TList<TCallLiteralArgRow>;
    { 1.63 X6-5: "the call ref at (CallLine, CallCol) has ArgCount arguments", one row per call ref
      whose argument list the walk saw (AddArgCount). }
    ArgCounts: TList<TCallArgCountRow>;
    { 1.63 F3: routine symbols (skProcedure..skDestructor) by LowerCase(Name) -> their Symbols
      indices, ascending. Filled lazily by RoutineCandidates up to RoutinesIndexed. Exact because
      Symbols is append-only during the walk and Emit's Kind / Name are never rewritten. }
    RoutinesByLeaf: TObjectDictionary<string, TList<Integer>>;
    RoutinesIndexed: Integer;
    { 1.65 EXT165-W2: class / record symbols by LowerCase(QualifiedName) -> their HIGHEST Symbols
      index. Filled lazily by ClassOrRecordIndex up to ClassesIndexed; exact for the reason above
      (Kind and QualifiedName are never rewritten after Emit). }
    ClassesByQName: TDictionary<string, Integer>;
    ClassesIndexed: Integer;
    constructor Create(const ASource: TBytes);
    destructor Destroy; override;
    { 1.63 F3: the Symbols indices (ascending) of the routine symbols whose Name equals ALeaf
      (SameText); nil when there is none. The list is owned by the state -- do not free or keep
      it across an Emit. Replaces the whole-list scans that made one big unit's parse quadratic. }
    function RoutineCandidates(const ALeaf: string): TList<Integer>;
    { 1.65 EXT165-W2: the highest Symbols index of a class or record symbol whose QualifiedName
      equals AQualifiedName (SameText), or -1. Same answer as a backward scan of Symbols, without
      the scan (ClassBodyOrphanOwner ran it once per orphan class body: quadratic). }
    function ClassOrRecordIndex(const AQualifiedName: string): Integer;
    { 1.56 EXT-A1: one symbol_extras row for Symbols[ASymbolIdx]. A second call for the same
      symbol adds a second row (the store keeps the last), so each emit site calls it once.
      1.63 FOLD-VREC: AVariantPath = TSymbolExtraRow.VariantPath ('' for every non-field row). }
    procedure AddExtra(ASymbolIdx, ANoReturn, AVariantPart: Integer; AVariantTag: Boolean; const AParamMode: string; AParamIndex: Integer;
      const AVariantPath: string = '');
    { X4: True when the last SCOPEDENUMS switch before byte AOffset is ON;
      False with no switch before it (the compiler default is OFF). }
    function ScopedEnumsAt(AOffset: Integer): Boolean;
    { v22: ADirectives and AVisExplicit are DEFAULTED so the other Emit call
      sites -- types, fields, consts, params -- are untouched by this change.
      AVisExplicit defaults to True ("a keyword was written"), which is the
      conservative reading for every non-member symbol, where the question does
      not apply at all. }
    function Emit(
      AKind: TSymbolKind; const AName, AQualifiedName: string; AParentSymbolIdx: Integer; const ARangeNode: TTSNode; const ASignature: string = ''; const AModifiers: string = '';
      const AHeritage: string = ''; AIsVirtual: Boolean = False; AIsHelper: Boolean = False; const APropAccess: string = '';
      const ADirectives: string = ''; AVisExplicit: Boolean = True; const AGenericParams: string = ''
    ): Integer;
    { AReceiver is persisted as refs.receiver_text at insert time (N-05: the
      member of `Self.X`; T-11: the receiver of every qualified call and
      member-access, see ReceiverTextOf). '' keeps the column NULL -- a bare
      call, and every read/write ref -- until the call stream writes one. }
    procedure EmitRef(const AKind, ANameText: string; const ARangeNode: TTSNode; const AReceiver: string = '');
    procedure EmitUnitUse(const AUnitName, AInPath: string; ASection: TUnitUseSection; const ARangeNode: TTSNode);
    { 1.63 X6-5: one call_arg_counts row for the LAST emitted ref when it is a 'call' ref emitted after
      ARefCountBefore refs existed; nothing otherwise (no ref, or another kind). }
    procedure AddArgCount(ARefCountBefore, AArgCount, AHasParens: Integer);
  end;

constructor TWalkState.Create(const ASource: TBytes);
begin
  inherited Create;
  Source:= ASource;
  CurrentRoutineIdx:= -1;
  ScopedEnumSwitches:= ScanScopedEnumSwitches(ASource);
  Symbols    := TList<TSymbol      >.Create;
  References := TList<TReference   >.Create;
  UsesEntries:= TList<TUnitUse     >.Create;
  DiBindings := TList<TDiBindingRow>.Create;
  Extras     := TList<TSymbolExtraRow   >.Create;
  LiteralArgs:= TList<TCallLiteralArgRow>.Create;
  ArgCounts  := TList<TCallArgCountRow  >.Create;
  RoutinesByLeaf:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  ClassesByQName:= TDictionary<string, Integer>.Create;
end;

function TWalkState.ClassOrRecordIndex(const AQualifiedName: string): Integer;
begin
  while ClassesIndexed < Symbols.Count do
  begin
    if Symbols.List[ClassesIndexed].Kind in [skClass, skRecord] then
      ClassesByQName.AddOrSetValue(LowerCase(Symbols.List[ClassesIndexed].QualifiedName), ClassesIndexed);
    Inc(ClassesIndexed);
  end;
  if not ClassesByQName.TryGetValue(LowerCase(AQualifiedName), Result) then Result:= -1;
end;

function TWalkState.RoutineCandidates(const ALeaf: string): TList<Integer>;
var
  Key: string;
  L  : TList<Integer>;
begin
  while RoutinesIndexed < Symbols.Count do
  begin
    if Symbols.List[RoutinesIndexed].Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor] then
    begin
      Key:= LowerCase(Symbols.List[RoutinesIndexed].Name);
      if not RoutinesByLeaf.TryGetValue(Key, L) then
      begin
        L:= TList<Integer>.Create;
        RoutinesByLeaf.Add(Key, L);
      end;
      L.Add(RoutinesIndexed);
    end;
    Inc(RoutinesIndexed);
  end;
  if not RoutinesByLeaf.TryGetValue(LowerCase(ALeaf), Result) then Result:= nil;
end;

procedure TWalkState.AddArgCount(ARefCountBefore, AArgCount, AHasParens: Integer);
var
  Row: TCallArgCountRow;
begin
  if References.Count <= ARefCountBefore then Exit;
  if References.Last.Kind <> REF_KIND_CALL then Exit;
  Row:= Default(TCallArgCountRow);
  Row.CallLine := References.Last.StartLine;
  Row.CallCol  := References.Last.StartCol;
  Row.ArgCount := AArgCount;
  Row.HasParens:= AHasParens;
  ArgCounts.Add(Row);
end;

procedure TWalkState.AddExtra(ASymbolIdx, ANoReturn, AVariantPart: Integer; AVariantTag: Boolean; const AParamMode: string; AParamIndex: Integer;
  const AVariantPath: string);
var
  Row: TSymbolExtraRow;
begin
  if (ASymbolIdx < 0) or (ASymbolIdx >= Symbols.Count) then Exit;
  Row:= Default(TSymbolExtraRow);
  Row.SymbolIdx  := ASymbolIdx;
  Row.NoReturn   := ANoReturn;
  Row.VariantPart:= AVariantPart;
  Row.VariantTag := AVariantTag;
  Row.ParamMode  := AParamMode;
  Row.ParamIndex := AParamIndex;
  Row.VariantPath:= AVariantPath;
  Extras.Add(Row);
end;

destructor TWalkState.Destroy;
begin
  Extras.Free;
  LiteralArgs.Free;
  ArgCounts.Free;
  Symbols.Free;
  References.Free;
  UsesEntries.Free;
  DiBindings.Free;
  ClassesByQName.Free;
  RoutinesByLeaf.Free;
  inherited;
end;

function TWalkState.ScopedEnumsAt(AOffset: Integer): Boolean;
begin
  Result:= False;
  for var Sw: TScopedEnumSwitch in ScopedEnumSwitches do
  begin
    if Sw.Offset >= AOffset then Break;
    Result:= Sw.IsOn;
  end;
end;

procedure TWalkState.EmitUnitUse(const AUnitName, AInPath: string; ASection: TUnitUseSection; const ARangeNode: TTSNode);
var
  U: TUnitUse;
begin
  if AUnitName = '' then Exit;
  U:= Default(TUnitUse); { N-06: OriginPath '' / IncludeLine 0 = inline }
  U.FileId:= -1; { indexer will fill in from files table }
  U.UnitName:= AUnitName;
  U.Section := ASection;
  U.InPath  := AInPath;
  U.StartLine:= Integer(ARangeNode.StartPoint.row   ) + 1;
  U.StartCol := NodeStartCharCol(ARangeNode, Source);
  U.EndLine  := Integer(ARangeNode.EndPoint  .row   ) + 1;
  U.EndCol   := NodeEndCharCol(ARangeNode, Source);
  UsesEntries.Add(U);
end; // procedure

procedure TWalkState.EmitRef(const AKind, ANameText: string; const ARangeNode: TTSNode; const AReceiver: string);
var
  Ref: TReference;
begin
  if ARangeNode.IsNull or (ANameText = '') then Exit;
  Ref:= Default(TReference);
  Ref.Kind    := AKind;
  Ref.NameText:= ANameText;
  Ref.ReceiverText:= AReceiver;
  Ref.SymbolId:= 0; // unresolved at parse time
  Ref.StartLine:= Integer(ARangeNode.StartPoint.row   ) + 1;
  Ref.StartCol := NodeStartCharCol(ARangeNode, Source);
  Ref.EndLine  := Integer(ARangeNode.EndPoint  .row   ) + 1;
  Ref.EndCol   := NodeEndCharCol(ARangeNode, Source);
  References.Add(Ref);
end;

const
  /// <summary>Kinds of type declaration that can be nested in a class, record or interface (MISSINGDOCALIAS25).</summary>
  NESTABLE_TYPE_KINDS = [skClass, skRecord, skInterface, skEnum, skTypeAlias, skClassRef];

function TWalkState.Emit(AKind: TSymbolKind; const AName, AQualifiedName: string; AParentSymbolIdx: Integer; const ARangeNode: TTSNode; const ASignature,
  AModifiers, AHeritage: string; AIsVirtual: Boolean; AIsHelper: Boolean; const APropAccess: string;
  const ADirectives: string; AVisExplicit: Boolean; const AGenericParams: string): Integer;
var
  Sym: TSymbol;
begin
  Sym:= Default(TSymbol);
  Sym.Kind         := AKind;
  Sym.Name         := AName;
  Sym.QualifiedName:= AQualifiedName;
  Sym.Signature    := ASignature;
  Sym.Modifiers    := AModifiers;
  { 2.5 MISSINGDOCALIAS25: a type nested in a class/record/interface carries its section's visibility, as a field
    or method does; unstamped, missing-doc's public-only SQL could not tell a strict private alias from a public one. }
  if (AModifiers = '') and (AKind in NESTABLE_TYPE_KINDS) and (AParentSymbolIdx >= 0) and (AParentSymbolIdx < Symbols.Count) and
     (Symbols[AParentSymbolIdx].Kind in [skClass, skRecord, skInterface]) then
    Sym.Modifiers:= CurrentVisibility;
  Sym.Section      := CurrentSection;
  Sym.PropAccess   := APropAccess; { v17 (Task 6/R1): ro/rw/wo for a property; '' otherwise }
  Sym.Heritage     := AHeritage; { v11 (M1): class/interface ancestor list text; v15: helper target when IsHelper }
  Sym.IsVirtual    := AIsVirtual; { v12 (M1): method virtual dispatch flag }
  Sym.IsHelper     := AIsHelper;  { v15: record/class helper declaration flag }
  Sym.Directives   := ADirectives;  { v22: every routine directive, canonical, declaration order; '' = none }
  Sym.VisExplicit  := AVisExplicit; { v22: False only for a member in an UNLABELLED class section }
  Sym.GenericParams:= AGenericParams; { v23: 'T: class' / 'K, V' as written, brackets stripped; '' = not generic }
  Sym.ParentId:= if AParentSymbolIdx >= 0 then AParentSymbolIdx else -1;
  if not ARangeNode.IsNull then
  begin
    Sym.StartLine:= Integer(ARangeNode.StartPoint.row   ) + 1;
    Sym.StartCol := NodeStartCharCol(ARangeNode, Source);
    Sym.EndLine  := Integer(ARangeNode.EndPoint  .row   ) + 1;
    Sym.EndCol   := NodeEndCharCol(ARangeNode, Source);
  end;
  Symbols.Add(Sym);
  Result:= Symbols.Count - 1;
end; // function

// Ref-gap G2 support: is this node a pure dotted chain of plain identifiers --
// `A`, `A.B`, `A.B.C` -- with nothing but identifiers at every level?
//
// WHY IT EXISTS. Ref-gap G (below, in Walk's exprDot case) requires the lhs to
// be a plain `identifier`, so it emits a member-access for the rhs of `A.Member`
// and for NOTHING deeper. Its own comment says chained receivers are excluded
// because "each exprDot LEVEL with a plain-identifier lhs emits its own
// member-access via the recursion" -- true for the levels BELOW, and it is
// exactly why the OUTERMOST rhs is lost: for `A.B.C.Proc` the recursion emits
// `read A` and `member-access B`, and `C` and `Proc` are never referenced at
// all. A UNIT-QUALIFIED call, `DRagLint.Plugin.DbResolver.GetActiveProjectFilePath`,
// is precisely that shape -- so `find-callers` under-reported it and
// `unused-public-symbol` fired on live code.
//
// This deliberately answers False for a CALL or INDEXED receiver (`f().X`,
// `arr[i].X`): those are the future expression stage's problem, and admitting
// them here would emit a ref whose name does not identify a declared symbol.
function IsDottedIdentChain(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'identifier' then Exit(True);
  if ANode.NodeType <> 'exprDot' then Exit;
  var R:= ANode.ChildByField('rhs');
  if R.IsNull or (R.NodeType <> 'identifier') then Exit;
  Result:= IsDottedIdentChain(ANode.ChildByField('lhs'));
end;

{ Ref-gap G3 support (B-13, 2026-10-19): is this node an INDEXED receiver --
  `S[i]`, `A[i].B`, `A[i].B.C` -- i.e. an exprSubscript, or a dotted chain of
  identifier members whose root is one?

  WHY IT EXISTS. Ref-gap G / G2 emit the member of `obj.M` and `A.B.C.M` only;
  an indexed receiver was left to "the future expression stage". So
  `S[First].IsWhiteSpace` in a condition emitted NO ref, and unused-unit-in-uses
  -- which name-matches type-helper members against the file's ref names --
  reported System.Character (TCharHelper) as a dead import whose removal fails
  E2671. The member NAME is what the rule and find-callers need; the receiver
  text (`S[First]`) is recovered from the source by the resolve pass, exactly as
  for `A[i].Method;`, which EmitStatementCall already emitted as a call.

  A CALL receiver (`F(x).M`) answers False here: see IsHardCastRootedReceiver and
  IsCallRootedReceiver.

  X1 (2026-10-25): a POSTFIX DEREFERENCE of such a receiver -- `P^`, `A[i]^`,
  `R.P^` (an exprUnary whose operator follows its operand) -- answers True as
  well, so `P^.K` emits its member-access like `P.K` does. A PREFIX unary
  (`@X`, `not X`, `-X`) still answers False. }
function IsIndexedMemberReceiver(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'exprSubscript' then Exit(True);
  if ANode.NodeType = 'exprUnary' then
  begin
    var Op     := ANode.ChildByField('operator');
    var Operand:= ANode.ChildByField('operand');
    if Op.IsNull or Operand.IsNull or (Op.StartByte < Operand.EndByte) then Exit; // prefix operator
    Exit(IsDottedIdentChain(Operand) or IsIndexedMemberReceiver(Operand));
  end;
  if ANode.NodeType <> 'exprDot' then Exit;
  var R:= ANode.ChildByField('rhs');
  if R.IsNull or (R.NodeType <> 'identifier') then Exit;
  Result:= IsIndexedMemberReceiver(ANode.ChildByField('lhs'));
end;

/// <summary>Is ANode a POSTFIX unary -- `X^` -- rather than a prefix one (`@X`, `not X`, `-X`)?</summary>
/// <param name="ANode">Any node; a null node or a non-unary answers False.</param>
/// <returns>True when ANode is an exprUnary whose operator follows its operand.</returns>
/// <remarks>Same test as IsIndexedMemberReceiver's X1 arm: the grammar gives both forms one node type, so the
/// operator's position is what tells them apart.</remarks>
function IsPostfixDeref(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  if ANode.IsNull or (ANode.NodeType <> 'exprUnary') then Exit;
  var Op     := ANode.ChildByField('operator');
  var Operand:= ANode.ChildByField('operand');
  Result:= (not Op.IsNull) and (not Operand.IsNull) and (Op.StartByte >= Operand.EndByte);
end;

{ Ref-gap G4 support (T-11 R5, INBOX-member-access-after-paren-cast): is this
  node a PARENTHESISED receiver -- `(pShape as TBfShape)` -- or a dotted chain
  of identifier members rooted in one, `(X as T).A.B`? G / G2 / G3 all answer
  False for it, so `Writeln((pShape as TBfShape).Name)` recorded no ref for
  Name at all and `cycles --plan` could not see the member. }
function IsParenRootedReceiver(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'exprParens' then Exit(True);
  if ANode.NodeType <> 'exprDot' then Exit;
  var R:= ANode.ChildByField('rhs');
  if R.IsNull or (R.NodeType <> 'identifier') then Exit;
  Result:= IsParenRootedReceiver(ANode.ChildByField('lhs'));
end;

{ Ref-gap G5 support (1.37.0 B-FLOW item 2b): is this node a HARD-CAST shaped
  receiver -- `TBfShape(pShape)`, a bare identifier called with exactly ONE
  argument -- or a dotted chain of identifier members rooted in one,
  `T(X).A.B`? G..G4 all answer False for it, so `Writeln(TBfShape(pShape).Name)`
  recorded no ref for Name (the as-cast twin was fixed by G4).
  The parse cannot tell a cast from a one-argument FUNCTION call (`Twin(O).L`)
  and does not try: it records the receiver text, and the resolver decides --
  kind 6 types `T(X)` as the cast target when T names a type, kind 11 types
  `F(X)` by F's declared result, and an unknown head binds nothing. Only a
  BARE identifier head with one argument qualifies: every other call receiver
  is IsCallRootedReceiver's.

  149 EX1 (145 gaps e): a POSTFIX DEREFERENCE of such a receiver -- `PRec(P)^`,
  `T(X).A^` -- answers True as well, so `PRec(P)^.K` emits its member-access like
  `PRec(P).K` does (the X1 rule of IsIndexedMemberReceiver, applied to this rung). }
function IsHardCastRootedReceiver(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  if IsPostfixDeref(ANode) then Exit(IsHardCastRootedReceiver(ANode.ChildByField('operand')));
  if ANode.NodeType = 'exprCall' then
  begin
    var E:= ANode.ChildByField('entity');
    var A:= ANode.ChildByField('args');
    Exit((not E.IsNull) and (E.NodeType = 'identifier') and (not A.IsNull) and (A.NamedChildCount = 1));
  end;
  if ANode.NodeType <> 'exprDot' then Exit;
  var R:= ANode.ChildByField('rhs');
  if R.IsNull or (R.NodeType <> 'identifier') then Exit;
  Result:= IsHardCastRootedReceiver(ANode.ChildByField('lhs'));
end;

{ Ref-gap G6 support (lane 145): is this node a CALL receiver that G5 does not
  take -- `O.Mk(x)`, `F()`, `F(a, b)` -- or a dotted chain of identifier members
  rooted in one, `O.Mk(x).A.B`? The call stream records a member that is itself
  CALLED (`H.Names().Make(2)`) and nothing records one that is only read:
  `M:= H.Names().FLeaf` had no ref for FLeaf at all, so ref_types, find-callers
  and unused-public-symbol could not see it. Exactly the complement of G5 among
  call-rooted receivers, so one member never gets two rows from these rungs.

  149 EX1 (145 gaps e): a POSTFIX DEREFERENCE of such a receiver -- `F()^`,
  `G(1, 2)^`, `O.Mk(x).P^` -- answers True as well: `X:= F()^.M` had no ref
  for M. The deref keeps the rungs disjoint, since it only looks through to the
  operand, which still answers to exactly one of G5 / G6. }
function IsCallRootedReceiver(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  if IsPostfixDeref(ANode) then Exit(IsCallRootedReceiver(ANode.ChildByField('operand')));
  if ANode.NodeType = 'exprCall' then Exit(not IsHardCastRootedReceiver(ANode));
  if ANode.NodeType <> 'exprDot' then Exit;
  var R:= ANode.ChildByField('rhs');
  if R.IsNull or (R.NodeType <> 'identifier') then Exit;
  Result:= IsCallRootedReceiver(ANode.ChildByField('lhs'));
end;

const
  { T-11: the longest receiver recorded as text. 1.61 EXT item 10: was 512, and a
    longer receiver was stored as '' -- which every reader (MissingUses,
    InitSections, the call resolver, purity) takes for "no receiver", so the
    13th link of a fluent chain read as a BARE name. Now 4096 (a hand-written
    chain fits; the per-ref cost of a pathological generated chain stays
    bounded), and a longer receiver is REF_RECEIVER_TOO_LONG, never ''. }
  RECEIVER_TEXT_MAX = 4096;

{ 1.61 EXT item 10: ARcv as it is recorded -- REF_RECEIVER_TOO_LONG when it is
  longer than RECEIVER_TEXT_MAX, else unchanged ('' stays ''). }
function CappedReceiverText(const ARcv: string): string;
begin
  Result:= if Length(ARcv) > RECEIVER_TEXT_MAX then REF_RECEIVER_TOO_LONG else ARcv;
end;

{ T-11: ARaw (a receiver's source slice) with comments dropped, every run of
  whitespace / comments folded to ONE blank, and no blank kept before
  . ( ) [ ] , ^ or after . ( [ , -- so `O.Mk('a')<NL>    .Mk('b')` reads `O.Mk('a').Mk('b')`
  and a single-line tight receiver is returned byte-identical. String literals
  are copied verbatim. A blank AFTER ) ] ^ stays: (A[0] as T) and
  (F(x) + Y) must keep it, or the cast rung no longer sees ' as '. }
function NormaliseReceiverText(const ARaw: string): string;
const
  TIGHT_BEFORE = ['.', '(', ')', '[', ']', ',', '^'];
  TIGHT_AFTER  = ['.', '(', '[', ','];
var
  SB : TStringBuilder;
  I  : Integer;
  N  : Integer;
  Gap: Boolean;

  procedure Put(C: Char);
  begin
    if Gap and (SB.Length > 0) and not CharInSet(SB.Chars[SB.Length - 1], TIGHT_AFTER)
       and not CharInSet(C, TIGHT_BEFORE) then
      SB.Append(' ');
    Gap:= False;
    SB.Append(C);
  end;

begin
  N  := Length(ARaw);
  I  := 1;
  Gap:= False;
  SB := TStringBuilder.Create;
  try
    while I <= N do
    begin
      if ARaw[I] = '''' then
      begin
        Put('''');
        Inc(I);
        while (I <= N) and (ARaw[I] <> '''') do
        begin
          SB.Append(ARaw[I]);
          Inc(I);
        end;
        if I <= N then SB.Append('''');
      end
      else if ARaw[I] = '{' then
      begin
        while (I <= N) and (ARaw[I] <> '}') do Inc(I);
        Gap:= True;
      end
      else if (ARaw[I] = '(') and (I < N) and (ARaw[I + 1] = '*') then
      begin
        Inc(I, 2);
        while (I < N) and not ((ARaw[I] = '*') and (ARaw[I + 1] = ')')) do Inc(I);
        Inc(I);
        Gap:= True;
      end
      else if (ARaw[I] = '/') and (I < N) and (ARaw[I + 1] = '/') then
      begin
        while (I <= N) and not CharInSet(ARaw[I], [#10, #13]) do Inc(I);
        Gap:= True;
      end
      else if ARaw[I] <= ' ' then Gap:= True
      else Put(ARaw[I]);
      Inc(I);
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ T-11 (extractor 1.25.0): the RECEIVER of a qualified call / member access as
  a PARSE fact -- the lhs of the exprDot ADot, normalised by
  NormaliseReceiverText. Recorded in refs.receiver_text, so the resolver no
  longer re-reads one source line (which lost a fluent chain continued on the
  next line, a dot at line end, and every receiver of a file edited since).
  '' -- the column stays NULL and the resolver's line scan runs as before --
  when ADot is not an exprDot, its lhs is missing, is or holds an ERROR node
  (never a partial slice). A text longer than RECEIVER_TEXT_MAX is
  REF_RECEIVER_TOO_LONG (1.61 EXT item 10; was ''). }
function ReceiverTextOf(const ADot: TTSNode; const ASource: TBytes): string;
begin
  Result:= '';
  if ADot.IsNull or (ADot.NodeType <> 'exprDot') then Exit;
  var L:= ADot.ChildByField('lhs');
  if L.IsNull or L.IsError or L.HasError then Exit;
  Result:= CappedReceiverText(NormaliseReceiverText(NodeText(L, ASource)));
end;

{ 1.52 EXTP: REF_KIND_WRITE_THROUGH lives in DRagLint.Core.Model beside the other REF_KIND_* constants. }

{ 1.52 EXTP (ORM3 batch 3 item 2, Blueprint4.pas:1016): `edtF1.DataBinding.DataField := X` changes the
  object edtF1 holds, yet edtF1 carried only a read and DataBinding only a member-access, so
  `usages --name edtF1` answered writes: 0. Every identifier of the RECEIVER chain of a written member
  -- the root and each intermediate member, never the written member itself and never a leading Self
  -- gets one extra ref of kind write-through beside the row it already has (read / member-access).
  An intermediate carries the same receiver text as its member-access row. Only a pure dotted chain
  of identifiers (IsDottedIdentChain); a call or indexed receiver is left alone. Guard:
  DLTester DLT.T4bs5.ExtpRefs (W1-W3). }
procedure EmitWriteThroughRefs(const ALhs: TTSNode; const AState: TWalkState);
begin
  if ALhs.IsNull or (ALhs.NodeType <> 'exprDot') then Exit;
  var Recv:= ALhs.ChildByField('lhs');
  if not IsDottedIdentChain(Recv) then Exit;
  while (not Recv.IsNull) and (Recv.NodeType = 'exprDot') do
  begin
    var Member:= Recv.ChildByField('rhs');
    AState.EmitRef(REF_KIND_WRITE_THROUGH, NodeText(Member, AState.Source), Member, ReceiverTextOf(Recv, AState.Source));
    Recv:= Recv.ChildByField('lhs');
  end;
  if (not Recv.IsNull) and not SameText(Trim(NodeText(Recv, AState.Source)), 'Self') then
    AState.EmitRef(REF_KIND_WRITE_THROUGH, NodeText(Recv, AState.Source), Recv);
end;

{ E-RENAME-RESIDUE (1.52, lane RENFACT): the subscript ASub `X[...]` as one REF_KIND_INDEX_ACCESS ref --
  name '[]', receiver = the entity X normalised like ReceiverTextOf, span from the bracket group (the
  'args' field; the whole node when the grammar gives none) to the subscript's end. `Bag[0]` reaches
  TBag.Items without naming it, so before this the site had no ref at all; the resolver decides which
  subscripts reach a default property. Nothing when the entity is missing, is or holds an ERROR node;
  an entity past RECEIVER_TEXT_MAX gets REF_RECEIVER_TOO_LONG as receiver (1.61 EXT item 10; was no
  ref). Pinned by DLTester DLT.T170n.V152Renfact and tests\callresolve\run_receiver_text_long.ps1. }
procedure EmitIndexAccessRef(const ASub: TTSNode; const AState: TWalkState);
begin
  var Entity:= ASub.ChildByField('entity');
  if Entity.IsNull or Entity.IsError or Entity.HasError then Exit;
  var Rcv: string:= CappedReceiverText(NormaliseReceiverText(NodeText(Entity, AState.Source)));
  if Rcv = '' then Exit;
  var Args:= ASub.ChildByField('args');
  if Args.IsNull then Args:= ASub;
  AState.EmitRef(REF_KIND_INDEX_ACCESS, REF_NAME_INDEX_ACCESS, ASub, Rcv);
  var R: TReference:= AState.References.Last;
  R.StartLine:= Integer(Args.StartPoint.row   ) + 1;
  R.StartCol := NodeStartCharCol(Args, AState.Source);
  AState.References[AState.References.Count - 1]:= R;
end;

{ E-PARSER-NOREFS: is this node inherited X, or a dotted chain of identifier
  members rooted in one, inherited X.Y? inherited X(a).Y is IsCallRootedReceiver's. }
function IsInheritedRootedReceiver(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'inherited' then Exit(True);
  if ANode.NodeType <> 'exprDot' then Exit;
  var R:= ANode.ChildByField('rhs');
  if R.IsNull or (R.NodeType <> 'identifier') then Exit;
  Result:= IsInheritedRootedReceiver(ANode.ChildByField('lhs'));
end;

const
  { 1.51.1 EXT: how deep a property specifier path is followed; real ones have 2-3 parts. }
  MAX_SPEC_PATH_DEPTH = 16;
  { E-PARSER-NOREFS: the receiver of inherited X. The resolver starts X's lookup at the
    PARENT of the enclosing class, so a nearer X (a nested routine, the class's own) never
    answers. A bare inherited; names the enclosing method (EnclosingMethodLeaf). }
  RECEIVER_INHERITED = 'inherited';

{ 1.69 INHERITED-EDGE: the leaf name of the method whose body holds ANode -- 'Bar' for the
  body of `procedure TIeDerived.Bar` -- read from the header of the NEAREST defProc. '' when
  that routine is not a method (no dot: a free or a nested routine) or an anonymous method
  comes first: a bare inherited there names nothing this pass can vouch for. }
function EnclosingMethodLeaf(const ANode: TTSNode; const AState: TWalkState): string;
begin
  Result:= '';
  var Up:= ANode.Parent;
  while not Up.IsNull and (Up.NodeType <> 'defProc') and (Up.NodeType <> 'lambda') do Up:= Up.Parent;
  if Up.IsNull or (Up.NodeType <> 'defProc') then Exit;
  var Hdr:= Up.ChildByField('header');
  if Hdr.IsNull then Exit;
  var NameNode:= Hdr.ChildByField('name');
  if NameNode.IsNull then Exit;
  var Full:= NodeText(NameNode, AState.Source);
  var Dot:= Full.LastDelimiter('.');
  if Dot < 0 then Exit;
  Result:= Full.Substring(Dot + 1).Trim;
end;

{ E-PARSER-NOREFS: the ref of inherited X. A call in statement position or with
  arguments; in an expression the tree cannot tell a method from a property, so a
  member-access, the kind Obj.X gets there. Parent is asked only on this node.
  1.69 INHERITED-EDGE: a BARE inherited; (statement position, no name) is a call of the
  enclosing method's own name on the parent class: one call ref, name = that method's leaf,
  receiver 'inherited', at the inherited keyword. No call_arg_counts row: a bare inherited
  forwards the method's own parameters, so a 0 would be a wrong arity, and an absent row is
  the "unknown" every arity reader already accepts. }
procedure EmitInheritedReference(const ANode: TTSNode; const AState: TWalkState);
begin
  var NameNode:= FindNamedChildOfType(ANode, 'identifier');
  if NameNode.IsNull then
  begin
    var Up:= ANode.Parent;
    if Up.IsNull or (Up.NodeType <> 'statement') then Exit;
    var Leaf:= EnclosingMethodLeaf(ANode, AState);
    if Leaf <> '' then AState.EmitRef(REF_KIND_CALL, Leaf, ANode, RECEIVER_INHERITED);
    Exit;
  end;
  var Up:= ANode.Parent;
  var IsCall:= (not Up.IsNull) and ((Up.NodeType = 'statement') or ((Up.NodeType = 'exprCall') and (Up.ChildByField('entity').StartByte = ANode.StartByte)));
  if IsCall then
  begin
    var Before:= AState.References.Count;
    AState.EmitRef(REF_KIND_CALL, NodeText(NameNode, AState.Source), NameNode, RECEIVER_INHERITED);
    { 1.63 X6-5: `inherited X;` has no argument list, `inherited X(a, b)` the exprCall's }
    if Up.NodeType = 'statement' then AState.AddArgCount(Before, 0, 0)
    else AState.AddArgCount(Before, Length(CallArgNodes(Up)), 1);
  end
  else if AState.EmitUsageRefs then AState.EmitRef('member-access', NodeText(NameNode, AState.Source), NameNode, RECEIVER_INHERITED);
end;

{ E-PARSER-NOREFS: the names a property declaration gives, each on what it is. The
  shapes (tools\dumpnode): read/write/stored name a member of the owner, index /
  default / dispid a value, implements a type. A dotted or indexed specifier
  (read FRec.X, read FArr[0]) already emits through Walk: only a bare identifier was
  lost. True / False are not members. }
procedure EmitPropertySpecRefs(const ANode: TTSNode; const AState: TWalkState; const AOwnerQName: string);

  procedure Named(const AField, AKind, AReceiver: string);
  begin
    var N:= ANode.ChildByField(AField);
    if N.IsNull or (N.NodeType <> 'identifier') then Exit;
    var S:= NodeText(N, AState.Source);
    if not (SameText(S, 'True') or SameText(S, 'False')) then AState.EmitRef(AKind, S, N, AReceiver);
  end;

begin
  if not AState.EmitUsageRefs then Exit;
  Named('getter', REF_KIND_PROP_SPEC, AOwnerQName);
  Named('setter', REF_KIND_PROP_SPEC, AOwnerQName);
  Named('stored', REF_KIND_PROP_SPEC, AOwnerQName);
  Named('index', 'read', '');
  Named('dispid', 'read', '');
  Named('defaultValue', 'read', '');
  var Seen:= False;
  for var i:= 0 to ANode.ChildCount - 1 do
  begin
    var C:= ANode.Child(i);
    if not Seen then Seen:= C.NodeType = 'kImplements'
    else if C.NodeType = 'identifier' then AState.EmitRef('type_use', NodeText(C, AState.Source), C)
    else if C.NodeType = 'exprDot' then
    begin
      var R:= C.ChildByField('rhs');
      if not R.IsNull then AState.EmitRef('type_use', NodeText(R, AState.Source), R);
    end
    else if C.NodeType <> ',' then Break;
  end;
end;

{ 1.51.1 EXT (B26): a dotted or indexed property specifier -- `read FRec.X`,
  `write FRec.Sub.Y`, `read FArr[0].X`. Walk emits its names as it does inside a
  routine: the root a 'read', each member a 'member-access' whose receiver is the
  text before the dot. A class body has no enclosing routine, so the resolver's
  ladder never ran and every one of them stayed unbound. Re-tag them as the
  declaration names they are, on the refs Walk added since AMark:
    the root          -> REF_KIND_PROP_SPEC, receiver = the owner's qualified name
                         (what a bare `read FCount` gets);
    Root.A, Root.A.B  -> REF_KIND_REC_FIELD, receiver = OwnerLeaf.Root[.A]: the
                         field path the resolver walks for a record constant.
  A path that is not identifiers and dots all the way (a subscript, a call) keeps
  the members as Walk emitted them; its root is still re-tagged.
  Every ref on the token is re-tagged except a second one of the same new kind,
  which cannot happen today (one 'read' per root, one 'member-access' per member). }
procedure RetagPropertySpecPaths(const ANode: TTSNode; const AState: TWalkState; const AOwnerQName: string; AMark: Integer);
var
  OwnerLeaf: string;

  procedure Retag(const AIdent: TTSNode; const AKind, AReceiver: string);
  begin
    var Line:= Integer(AIdent.StartPoint.row) + 1;
    var Col := NodeStartCharCol(AIdent, AState.Source);
    for var i:= AMark to AState.References.Count - 1 do
    begin
      var R:= AState.References[i];
      if (R.StartLine <> Line) or (R.StartCol <> Col) then Continue;
      R.Kind        := AKind;
      R.ReceiverText:= AReceiver;
      AState.References[i]:= R;
    end;
  end;

  { Is AExpr Ident or Ident.Ident...? Re-tags it on the way; APath = OwnerLeaf.Ident... }
  function PureChain(const AExpr: TTSNode; ADepth: Integer; out APath: string): Boolean;
  begin
    APath := '';
    Result:= False;
    if AExpr.IsNull or (ADepth > MAX_SPEC_PATH_DEPTH) then Exit;
    if AExpr.NodeType = 'identifier' then
    begin
      Retag(AExpr, REF_KIND_PROP_SPEC, AOwnerQName);
      APath:= OwnerLeaf + '.' + NodeText(AExpr, AState.Source);
      Exit(True);
    end;
    if AExpr.NodeType <> 'exprDot' then Exit;
    var R:= AExpr.ChildByField('rhs');
    if R.IsNull or (R.NodeType <> 'identifier') then Exit;
    var LhsPath: string;
    if not PureChain(AExpr.ChildByField('lhs'), ADepth + 1, LhsPath) then Exit;
    Retag(R, REF_KIND_REC_FIELD, LhsPath);
    APath:= LhsPath + '.' + NodeText(R, AState.Source);
    Result:= True;
  end;

  { The leftmost identifier of a path with a subscript, a call or a dereference in it. }
  function RootOf(const AExpr: TTSNode): TTSNode;
  begin
    Result:= AExpr;
    for var Depth:= 0 to MAX_SPEC_PATH_DEPTH do
    begin
      if Result.IsNull or (Result.NodeType = 'identifier') then Exit;
      var NT:= Result.NodeType;
      if NT = 'exprDot' then Result:= Result.ChildByField('lhs')
      else if (NT = 'exprSubscript') or (NT = 'exprCall') then Result:= Result.ChildByField('entity')
      else if NT = 'exprDeref' then Result:= Result.ChildByField('operand')
      else Break;
    end;
    Result:= Default(TTSNode);
  end;

  procedure Spec(const AField: string);
  begin
    var N:= ANode.ChildByField(AField);
    if N.IsNull or (N.NodeType = 'identifier') or N.HasError then Exit; { a bare name is EmitPropertySpecRefs' }
    var Path: string;
    if PureChain(N, 0, Path) then Exit;
    var Root:= RootOf(N);
    if (not Root.IsNull) and (Root.NodeType = 'identifier') then Retag(Root, REF_KIND_PROP_SPEC, AOwnerQName);
  end;

begin
  if (AOwnerQName = '') or (AMark >= AState.References.Count) then Exit;
  OwnerLeaf:= AOwnerQName.Substring(AOwnerQName.LastIndexOf('.') + 1);
  Spec('getter');
  Spec('setter');
  Spec('stored');
end;

{ E-PARSER-NOREFS: the record a field of a record constant belongs to, as text the
  resolver reads: the declared type's leaf, then one .Field per enclosing named field,
  with [] per array level. CBox: TBox = (Pts: ((Alpha: 1), ...)) -> TBox.Pts[];
  C: array[0..1] of TP = ((A: 1), ...) -> TP (the array is written here, so it needs no
  marker); C: TPairs = ((A: 1), ...) -> TPairs[].
  '' when the climb meets anything else. The shapes (tools\dumpnode): the fields sit in a
  recInitializer; an array level is an arrInitializer, or a recInitializerField with no name
  (the grammar cannot tell ((A: 1), (A: 2)) from a record until the second paren). }
function RecordFieldReceiver(const AField: TTSNode; const ASource: TBytes): string;
const
  COf = ' of ';
var
  Path: string;
  Arr : Integer;

  function Marks: string;
  begin
    Result:= '';
    for var i:= 1 to Arr do Result:= Result + '[]'; // dl:ok concat-in-loop@0831 -- one per array level of one initializer: single digits
  end;

begin
  Result:= '';
  Path  := '';
  Arr   := 0;
  var N:= AField.Parent; { recInitializer }
  while not N.IsNull do
  begin
    var Up:= N.Parent;
    if Up.IsNull then Exit;
    var UpType:= Up.NodeType;
    if UpType = 'arrInitializer' then
    begin
      Inc(Arr);
      N:= Up;
    end
    else if UpType = 'recInitializerField' then
    begin
      var Nm:= Up.ChildByField('name');
      if Nm.IsNull then Inc(Arr)
      else
      begin
        Path:= '.' + NodeText(Nm, ASource) + Marks + Path;
        Arr := 0;
      end;
      N:= Up.Parent;
    end
    else if UpType = 'recInitializer' then N:= Up
    else if UpType = 'defaultValue' then
    begin
      var TypeNode:= Up.Parent.ChildByField('type');
      if TypeNode.IsNull then Exit;
      var T:= NormaliseReceiverText(NodeText(TypeNode, ASource));
      var OfPos:= T.ToLower.LastIndexOf(COf);
      if T.StartsWith('array', True) and (OfPos > 0) then
      begin
        var Dims:= 1 + T.CountChar(',');
        Arr:= if Arr > Dims then Arr - Dims else 0;
        T := Copy(T, OfPos + 1 + Length(COf), MaxInt);
      end;
      var Dot:= T.LastDelimiter('.');
      if (Dot >= 0) and not T.Contains('<') then T:= T.Substring(Dot + 1);
      Result:= T + Marks + Path;
      if Length(Result) > RECEIVER_TEXT_MAX then Result:= '';
      Exit;
    end
    else Exit;
  end;
end;

procedure Walk(const ANode: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string); forward;

// v0.8: every `typeref` node that appears in a parameter type, field type,
// inheritance clause, etc. emits a kind='type_use' reference. This lets
// `find-callers` / LSP references answer "where is type X used?" not just
// "where is method X called?".
{ Emit type_use refs for ONE node of the type-expression family, recursing
  through a generic instantiation so both the base type name and every type
  ARGUMENT are recorded.

  The shapes below are taken from the real tree-sitter tree (AstDump over a
  generics fixture), not assumed. The previous comment here guessed
  `(typeref (identifier) (declTypeArgs ...))` for generics; the grammar has no
  such node, so the whole generic typeref fell to the `else Exit` and emitted
  NOTHING -- not the base name and not the arguments. Measured before the fix:
  3,878 generic instantiation sites in this repo's own src\ produced 16 refs.

    (identifier)                                       TFoo
    (genericDot lhs: .. operator: (kDot) rhs: id)      Unit.TFoo
    (typerefDot lhs: .. operator: (kDot) rhs: id)      A.B.C.TFoo
    (typerefTpl entity: <any of the above>
                (kLt) args: (typerefArgs <any of the above>...) (kGt))
    (typerefPtr operator: (kHat) operand: <any of the above>)   ^TFoo

  DELIBERATELY NOT HANDLED: genericTpl / genericArgs / genericArg. That family
  is the type-PARAMETER DECLARATION (`TBox<T> = class`, `function F<T>`) -- those
  identifiers declare T, they do not use it, and reaching them would put a bogus
  type_use row on every generic class in the corpus.
  run_generic_typeref_refs.ps1 asserts that negative directly. }
procedure EmitTypeExprRefs(const ANode: TTSNode; const AState: TWalkState; ADepth: Integer);
var
  NT : string ;
  Rhs: TTSNode;
  i  : Integer;
begin
  if ANode.IsNull then Exit;
  { Nested generics are legal to any depth (TDictionary<string, TArray<string>>);
    real code stays in single digits, so this only bounds a pathological or
    malformed tree. }
  if ADepth > 16 then Exit;
  NT:= ANode.NodeType;

  if NT = 'identifier' then
  begin
    if NodeText(ANode, AState.Source) <> '' then
      AState.EmitRef('type_use', NodeText(ANode, AState.Source), ANode);
    Exit;
  end;

  if (NT = 'genericDot') or (NT = 'typerefDot') then
  begin
    // qualified: take rhs, exactly as before
    Rhs:= ANode.ChildByField('rhs');
    if (not Rhs.IsNull) and (NodeText(Rhs, AState.Source) <> '') then
      AState.EmitRef('type_use', NodeText(Rhs, AState.Source), Rhs);
    { 1.51.1 EXT (B26): `TBox<TItem>.TInner` -- a lhs that is a generic instantiation is a
      type and so are its arguments. A plain lhs stays unread: `Unit.TFoo` and `TOuter.TInner`
      are the same tree, and a unit name is no type. }
    if ANode.ChildByField('lhs').NodeType = 'typerefTpl' then EmitTypeExprRefs(ANode.ChildByField('lhs'), AState, ADepth + 1);
    Exit;
  end;

  if NT = 'typerefTpl' then
  begin
    EmitTypeExprRefs(ANode.ChildByField('entity'), AState, ADepth + 1);
    for i:= 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(i).NodeType = 'typerefArgs' then
        EmitTypeExprRefs(ANode.NamedChild(i), AState, ADepth + 1);
    Exit;
  end;

  if NT = 'typerefArgs' then
  begin
    for i:= 0 to ANode.NamedChildCount - 1 do
      EmitTypeExprRefs(ANode.NamedChild(i), AState, ADepth + 1);
    Exit;
  end;

  { 1.51.1 EXT (B26): `^TFoo` is (typerefPtr operator: (kHat) operand: <type>). The base
    type is used as much as in `array of TFoo`; without this arm a rename of TFoo missed
    every `PFoo = ^TFoo` and the type read as used nowhere when only its pointer was. }
  if NT = 'typerefPtr' then EmitTypeExprRefs(ANode.ChildByField('operand'), AState, ADepth + 1);
  // anything else: silently ignored, matching the original `else Exit`
end; // procedure

// v0.8: every `typeref` node that appears in a parameter type, field type,
// inheritance clause, etc. emits a kind='type_use' reference. This lets
// `find-callers` / LSP references answer "where is type X used?" not just
// "where is method X called?".
procedure EmitTypeUseReference(const ANode: TTSNode; const AState: TWalkState);
begin
  { Still only the FIRST named child, as before -- a typeref carries exactly one
    type expression, and widening this to every child would start emitting for
    whatever else a typeref can hold (array bounds and the like). The generic
    support is entirely inside EmitTypeExprRefs. }
  if ANode.NamedChildCount = 0 then Exit;
  EmitTypeExprRefs(ANode.NamedChild(0), AState, 0);
end; // procedure

{ 1.51.1 EXT (B26): the constraint types of a generic declaration's name --
  `TBox<T: TBase; K: IFoo, constructor> = class`. The genericArg family DECLARES T and K,
  which is why EmitTypeExprRefs leaves it alone; a constraint is a typeref inside it and
  a use like any other. Without this a rename of TBase missed every `<T: TBase>`. }
procedure EmitGenericConstraintRefs(const AName: TTSNode; const AState: TWalkState; ADepth: Integer);
begin
  if AName.IsNull or (ADepth > MAX_SPEC_PATH_DEPTH) then Exit;
  for var i:= 0 to AName.NamedChildCount - 1 do
  begin
    var C:= AName.NamedChild(i);
    if C.NodeType = 'typeref' then EmitTypeUseReference(C, AState)
    else EmitGenericConstraintRefs(C, AState, ADepth + 1);
  end;
end;

{ 1.51.1 EXT (B26): the class a method implementation header is qualified by, as a type_use:
  `TFoo.Run` (the only shape read until now), `TFoo<T>.Run`, and the OUTERMOST class of
  `TOuter.TInner.Run`. An inner segment gets no row: a nested class is not found by its
  bare name, and a row bound to another unit's TInner is worse than none. <T> declares. }
procedure EmitHeaderQualifierRef(const AQualifier: TTSNode; const AState: TWalkState);
begin
  var N:= AQualifier;
  for var Depth:= 0 to MAX_SPEC_PATH_DEPTH do
  begin
    if N.IsNull then Exit;
    var NT:= N.NodeType;
    if NT = 'identifier' then
    begin
      AState.EmitRef('type_use', NodeText(N, AState.Source), N);
      Exit;
    end;
    if NT = 'genericTpl' then N:= N.ChildByField('entity')
    else if NT = 'genericDot' then N:= N.ChildByField('lhs')
    else Exit;
  end;
end;

procedure EmitCallReference(const ANode: TTSNode; const AState: TWalkState);
var
  EntityNode: TTSNode;
  NameNode  : TTSNode;
  CalleeName: string ;
begin
  EntityNode:= ANode.ChildByField('entity');
  if EntityNode.IsNull then Exit;
  if EntityNode.NodeType      = 'identifier' then NameNode:= EntityNode
  else if EntityNode.NodeType = 'exprDot' then
  begin
    NameNode:= EntityNode.ChildByField('rhs');
    if NameNode.IsNull then Exit;
  end
  else Exit;
  CalleeName:= NodeText(NameNode, AState.Source);
  if CalleeName = '' then Exit;
  // v(ADP3 T3i): REF_KIND_CALL, not a literal. This kind IS the universe the
  // call resolver walks and the two unresolved-call queries take their
  // complement against, so producer and consumers read one declaration -- see
  // the block comment above REF_KIND_CALL in DRagLint.Core.Model (register E1).
  // T-11: a qualified callee carries its receiver text from the CST.
  AState.EmitRef(REF_KIND_CALL, CalleeName, NameNode, ReceiverTextOf(EntityNode, AState.Source));
end; // procedure

{ XT-RAISE (spec 2026-10-26-extract-raise-handle-facts): one syntactic fact per
  raise / handler site, as ADDED refs rows -- the read / type_use / call rows the
  same site already gets are untouched, so none of these routines Exits Walk.
  Shapes, dumped from tree_sitter_delphi13 (field names, not guessed):
    (raise kRaise exception: <expr> [kAtWord address: <expr>] ;)   -- `raise;` has no exception
    (exceptionHandler kOn [variable: identifier :] exception: (typeref ..) kDo body: ..)
    (try kTry try: .. except: kExcept except: exceptionHandler* except: exceptionElse? kEnd)
    (exceptionElse kElse <statement>)
  Pinned by DLTester DLT.T4bs2.RaiseHandleRefs. }

{ The leftmost identifier of an expression: `E` -> E, `FErrors.Pop` -> FErrors,
  `Make(..).X` -> Make. Null when the root is not an identifier (a literal, a
  parenthesised cast). }
function RootIdentifierOf(const AExpr: TTSNode): TTSNode;
const
  { a bound on a malformed tree only: real receiver chains stay in single digits }
  MAX_ROOT_DEPTH = 32;
var
  N    : TTSNode;
  Guard: Integer;
begin
  N:= AExpr;
  for Guard:= 1 to MAX_ROOT_DEPTH do
  begin
    if N.IsNull or (N.NodeType = 'identifier') then Exit(N);
    if N.NodeType = 'exprDot' then N:= N.ChildByField('lhs')
    else if (N.NodeType = 'exprCall') or (N.NodeType = 'exprTpl') or (N.NodeType = 'exprSubscript') then
      N:= N.ChildByField('entity')
    else Break;
  end;
  Result:= Default(TTSNode);
end; // function

{ b5: record an except context. A frame may open after the current node (a try
  pushes its bare-except frame before its try part is walked), which is why the
  lookup tests containment and does not simply take the top of the stack. }
procedure PushHandlerFrame(const ANode: TTSNode; const AVarName, ATypeName: string; const AState: TWalkState);
var
  Frame: THandlerFrame;
begin
  Frame.StartByte:= ANode.StartByte;
  Frame.EndByte  := ANode.EndByte;
  Frame.VarName  := AVarName;
  Frame.TypeName := ATypeName;
  AState.HandlerFrames:= AState.HandlerFrames + [Frame];
end; // procedure

{ b5: the innermost except context holding ANode; a zeroed frame outside any.
  Walk visits in source order, so a top frame that ended before ANode is closed
  for good and is dropped here: no restore, no change to Walk's Exit paths.
  LIMIT (spec 3.1): an anonymous method inside a handler counts as inside it. }
function EnclosingHandlerFrame(const ANode: TTSNode; const AState: TWalkState): THandlerFrame;
var
  i, Count: Integer;
  At: Cardinal;
begin
  Result:= Default(THandlerFrame);
  At:= ANode.StartByte;
  Count:= Length(AState.HandlerFrames);
  while (Count > 0) and (AState.HandlerFrames[Count - 1].EndByte <= At) do Dec(Count);
  SetLength(AState.HandlerFrames, Count);
  for i:= Count - 1 downto 0 do
    if (AState.HandlerFrames[i].StartByte <= At) and (At < AState.HandlerFrames[i].EndByte) then
      Exit(AState.HandlerFrames[i]);
end; // function

{ 1.56 EXT-ATTR: the `attribute` ref of one attribute NAME node -- an `identifier`
  (`[Inject]`) or an `exprDot` (`[Spring.Container.Common.Inject]`, whose rhs is the
  attribute's own name). A dotted name whose rightmost segment is not a plain
  identifier (a broken parse) emits nothing: no name, no ref. Any other node keeps
  the pre-1.56 row (its whole text). }
procedure EmitAttributeNameRef(const ANameNode: TTSNode; const AState: TWalkState);
var
  Own: TTSNode;
begin
  Own:= ANameNode;
  if Own.NodeType = 'exprDot' then
  begin
    Own:= Own.ChildByField('rhs');
    if Own.IsNull or (Own.NodeType <> 'identifier') then Exit;
  end;
  AState.EmitRef('attribute', NodeText(Own, AState.Source), Own);
end;

procedure EmitRaiseReference(const ANode: TTSNode; const AState: TWalkState);
var
  Expr, Callee, Ctor, TypeNode, Root: TTSNode;
  Receiver: string;
  Frame: THandlerFrame;
begin
  Expr:= ANode.ChildByField('exception');
  Frame:= EnclosingHandlerFrame(ANode, AState);
  if Expr.IsNull then
  begin
    AState.EmitRef(REF_KIND_RERAISE, 'raise', ANode, Frame.TypeName);
    Exit;
  end;
  { `raise T.Create*(..)` and the paren-less `raise T.Create;` (an exprDot with
    no exprCall around it) are the same fact: a construction of T. }
  Callee:= Expr;
  if Callee.NodeType = 'exprCall' then Callee:= Callee.ChildByField('entity');
  if (not Callee.IsNull) and (Callee.NodeType = 'exprDot') then
  begin
    Ctor:= Callee.ChildByField('rhs');
    TypeNode:= Callee.ChildByField('lhs');
    Receiver:= '';
    if (not TypeNode.IsNull) and (TypeNode.NodeType = 'exprDot') then
    begin
      Receiver:= NodeText(TypeNode.ChildByField('lhs'), AState.Source);
      TypeNode:= TypeNode.ChildByField('rhs');
    end;
    if (not Ctor.IsNull) and (Ctor.NodeType = 'identifier')
       and StartsText('Create', NodeText(Ctor, AState.Source))
       and (not TypeNode.IsNull) and (TypeNode.NodeType = 'identifier') then
    begin
      AState.EmitRef(REF_KIND_RAISE, NodeText(TypeNode, AState.Source), TypeNode, Receiver);
      Exit;
    end;
  end;
  Root:= RootIdentifierOf(Expr);
  if Root.IsNull then Exit;
  { b5: `raise E` naming the handler variable raises the handler's type. Only the
    bare identifier: `raise E.Inner` raises something else. }
  Receiver:= '';
  if (Expr.NodeType = 'identifier') and (Frame.VarName <> '')
     and SameText(Frame.VarName, NodeText(Root, AState.Source)) then Receiver:= Frame.TypeName;
  AState.EmitRef(REF_KIND_RAISE_EXPR, NodeText(Root, AState.Source), Root, Receiver);
end; // procedure

{ Item 4: on E: T do declares E for the handler clause. Emitted as a local_var
  (Signature = the type text as written) parented to the enclosing named routine,
  range = the handler clause, so E.Message can be typed from it. on T do has no
  variable and emits nothing. Guard: DLTester DLT.T4as1.HandlerVarSymbol. }
procedure EmitHandlerVarSymbol(const ANode: TTSNode; const AState: TWalkState);
var
  VarNode, TypeRef: TTSNode;
  VarName, RoutineQN: string;
begin
  if AState.CurrentRoutineIdx < 0 then Exit;
  VarNode:= ANode.ChildByField('variable');
  TypeRef:= ANode.ChildByField('exception');
  if VarNode.IsNull or TypeRef.IsNull then Exit;
  VarName:= NodeText(VarNode, AState.Source);
  if VarName = '' then Exit;
  RoutineQN:= AState.Symbols[AState.CurrentRoutineIdx].QualifiedName;
  AState.Emit(skLocalVar, VarName, RoutineQN + '.' + VarName, AState.CurrentRoutineIdx, ANode, NodeText(TypeRef, AState.Source));
  { 1.52 EXTP: the E token itself is a write of E (the handler assigns it the exception object). The
    symbol's range is the whole clause, so without this ref the token had no occurrence and a rename of
    any other E refused with no-ref-occurrence (YADF TXTok.E). Guard: DLTester DLT.T4bs5.ExtpRefs E1/E2. }
  AState.EmitRef('write', VarName, VarNode);
end; // procedure

procedure EmitHandlerReference(const ANode: TTSNode; const AState: TWalkState);
var
  TypeRef, TypeExpr, NameNode, VarNode: TTSNode;
  Receiver, VarName: string;
begin
  { b5: the frame goes up first, typeless. If the type cannot be read below, a raise
    in this handler must still not inherit the type of an outer one. }
  VarNode:= ANode.ChildByField('variable');
  VarName:= if VarNode.IsNull then '' else NodeText(VarNode, AState.Source);
  PushHandlerFrame(ANode, VarName, '', AState);
  TypeRef:= ANode.ChildByField('exception');
  if TypeRef.IsNull or (TypeRef.NamedChildCount = 0) then Exit;
  TypeExpr:= TypeRef.NamedChild(0);
  Receiver:= '';
  if TypeExpr.NodeType = 'typerefTpl' then TypeExpr:= TypeExpr.ChildByField('entity');
  if TypeExpr.IsNull then Exit;
  if (TypeExpr.NodeType = 'typerefDot') or (TypeExpr.NodeType = 'genericDot') then
  begin
    Receiver:= NodeText(TypeExpr.ChildByField('lhs'), AState.Source);
    NameNode:= TypeExpr.ChildByField('rhs');
  end
  else NameNode:= TypeExpr;
  if NameNode.IsNull or (NameNode.NodeType <> 'identifier') then Exit;
  AState.HandlerFrames[High(AState.HandlerFrames)].TypeName:= NodeText(NameNode, AState.Source);
  AState.EmitRef(REF_KIND_HANDLE, NodeText(NameNode, AState.Source), NameNode, Receiver);
end; // procedure

{ handle-all: `except <stmts> end` / `except end` (a kExcept with no
  exceptionHandler sibling) on the kExcept token, and the `else` after handlers
  on its kElse token. try..finally has no kExcept and emits nothing. }
procedure EmitBareExceptReference(const ANode: TTSNode; const AState: TWalkState);
var
  i: Integer;
  C, ExceptTok, ElseNode: TTSNode;
  HasHandler: Boolean;
begin
  ExceptTok:= Default(TTSNode);
  ElseNode:= Default(TTSNode);
  HasHandler:= False;
  for i:= 0 to ANode.NamedChildCount - 1 do
  begin
    C:= ANode.NamedChild(i);
    if C.NodeType = 'kExcept' then ExceptTok:= C
    else if C.NodeType = 'exceptionHandler' then HasHandler:= True
    else if C.NodeType = 'exceptionElse' then ElseNode:= C;
  end;
  if ExceptTok.IsNull then Exit;
  { b5: a bare except body and an else part are typeless contexts (see THandlerFrame).
    Both frames open after the try part, which EnclosingHandlerFrame allows for. A bare
    except runs from its token to the end of the try. }
  if not HasHandler then
  begin
    PushHandlerFrame(ANode, '', '', AState);
    AState.HandlerFrames[High(AState.HandlerFrames)].StartByte:= ExceptTok.StartByte;
  end
  else if not ElseNode.IsNull then PushHandlerFrame(ElseNode, '', '', AState);
  if not HasHandler then AState.EmitRef(REF_KIND_HANDLE_ALL, 'except', ExceptTok)
  else if (not ElseNode.IsNull) and (ElseNode.NamedChildCount > 0) then
  begin
    C:= ElseNode.NamedChild(0);
    if (not C.IsNull) and (C.NodeType = 'kElse') then AState.EmitRef(REF_KIND_HANDLE_ALL, 'else', C);
  end;
end; // procedure

{ PHASE B item B3 -- a bare parameterless call in EXPRESSION position.

  Delphi invokes a parameterless routine by NAME ALONE, so `if not
  LoopsBackIntoScan then`, `while KeepGoing do` and `N:= ItemLimit * 2` are
  calls. None of them is an exprCall node, and none of them was reached by any
  of the v0.42 usage-ref handlers either -- those cover exactly `obj.Member`,
  an assignment's bare-identifier RHS, and a bare argument. So the routine got
  NO ref row of any kind and showed ZERO references, and `unused-public-symbol`
  reported live, called code as dead public API. That is the same harm as the
  nested-routine gap, arriving through a different hole; both are pinned by a
  runner (tests/autotest/run_expr_bare_call_refs.ps1 and run_nested_routine_refs.ps1).

  WHY 'read' AND NOT REF_KIND_CALL. In expression position the tree cannot tell
  a parameterless call from a variable read -- `KeepGoing` is spelled the same
  either way, and only symbol resolution across units could decide. Emitting a
  call ref would therefore put every variable read into the universe
  ResolveCallTargets resolves and that BOTH unresolved-call queries take their
  complement against; that widening is precisely the defect T3i closed (see the
  block comment above REF_KIND_CALL in DRagLint.Core.Model). 'read' is what the
  identical ambiguity already gets in `Result:= MaxItems;` and `Foo(Bar)`, and it
  is sufficient for the harm being fixed: FindCallersByName -- which is what
  unused-public-symbol and `query find-callers` consult -- matches ANY ref kind.
  A caller that needs certainty still has call_edges, which is unchanged.

  Scope is deliberately "an identifier sitting DIRECTLY in an expression or
  condition slot", not "every identifier anywhere": declaration names, type
  names and field names are reached through their own decl/typeref cases, which
  this never sees, so broadening by node type cannot turn a declaration into a
  usage. Nested expressions need no entry here -- each level is its own node and
  Walk recurses into all of them. }
{ 1.61 EXT item 11 (option B): `for X in L do` makes the compiler call
  L.GetEnumerator, then MoveNext and Current on what it returned -- three member
  uses no source text names, so before this an enumerator class's MoveNext /
  GetCurrent and a collection's GetEnumerator read as never used (find-deadcode,
  unused-public-symbol) and find-callers listed no for-in site. Emitted here,
  beside the iterable's read:
      call          GetEnumerator  receiver = the iterable text
      call          MoveNext       receiver = <iterable>FORIN_ENUMERATOR_SUFFIX
      member-access Current        receiver = <iterable>FORIN_ENUMERATOR_SUFFIX
  all three spanned on the ITERABLE. The for-in marker is that span: it holds the
  iterable, never the member's name (IsForInImplicitSite), so rename refuses such a
  site instead of editing the iterable. Nothing when the iterable is missing, is or
  holds an ERROR node; when <iterable>FORIN_ENUMERATOR_SUFFIX passes RECEIVER_TEXT_MAX all three receivers are
  REF_RECEIVER_TOO_LONG (REVFIX-161: one cap -- an iterable that fit alone kept its text on GetEnumerator only).
  Pinned by tests\callresolve\DLTester DLT.CR.ForinEnumeratorRefs. }
procedure EmitForInEnumeratorRefs(const AForEach: TTSNode; const AState: TWalkState);

  { `[1, 2]`, `'text'`, with or without parentheses. }
  function IsLiteralIterable(ANode: TTSNode): Boolean;
  begin
    while (ANode.NodeType = 'exprParens') and (ANode.NamedChildCount = 1) do ANode:= ANode.NamedChild(0);
    Result:= (ANode.NodeType = 'exprBrackets') or (ANode.NodeType = 'literalString');
  end;

begin
  var Iter:= AForEach.ChildByField('iterable');
  if Iter.IsNull or Iter.IsError or Iter.HasError then Exit;
  { 2.13: over a literal the compiler walks the elements itself; no class has a part in it. }
  if IsLiteralIterable(Iter) then Exit;
  var Raw: string:= NormaliseReceiverText(NodeText(Iter, AState.Source));
  if Raw = '' then Exit;
  var Enum: string:= CappedReceiverText(Raw + FORIN_ENUMERATOR_SUFFIX);
  var Recv: string:= if Enum = REF_RECEIVER_TOO_LONG then REF_RECEIVER_TOO_LONG else CappedReceiverText(Raw);
  AState.EmitRef(REF_KIND_CALL, FORIN_GET_ENUMERATOR, Iter, Recv);
  AState.EmitRef(REF_KIND_CALL, FORIN_MOVE_NEXT, Iter, Enum);
  AState.EmitRef('member-access', FORIN_CURRENT, Iter, Enum);
end;

{ 2.6 ATASSIGN26: is AName a parameter, a local or Result of the routine being walked, or of one it is nested in?
  EmitRoutineLocals ran before the body walk, so their symbols are there. Only asked for an `@X := v`. }
function IsRoutineOwnName(const AName: string; const AState: TWalkState): Boolean;
begin
  if SameText(AName, 'Result') then Exit(True);
  var Rows: TArray<TSymbol>:= AState.Symbols.List; { no record copy per row }
  var Routine: Integer:= AState.CurrentRoutineIdx;
  while (Routine >= 0) and (Rows[Routine].Kind in [skProcedure..skDestructor]) do
  begin
    for var I: Integer:= AState.Symbols.Count - 1 downto Routine + 1 do
      if (Rows[I].ParentId = Routine) and (Rows[I].Kind in [skParam, skLocalVar]) and SameText(Rows[I].Name, AName) then Exit(True);
    Routine:= Integer(Rows[Routine].ParentId);
  end;
  Result:= False;
end;

{ 2.6 ATASSIGN26: `@G := @X`, `@FMethod := GetProcAddress(..)`, `@Self.FMethod := v` store INTO the procedural variable:
  the operand is the assignment's target, as in `G := X`. Its bare or Self-qualified operand node; the null node for any other
  left side, and for a name of the routine's own (IsRoutineOwnName), whose row stays the read of an address. }
function ProcVarStoreTarget(const ALhs: TTSNode; const AState: TWalkState): TTSNode;
begin
  Result:= Default(TTSNode);
  if ALhs.IsNull or (ALhs.NodeType <> 'exprUnary') or (ALhs.ChildByField('operator').NodeType <> 'kAt') then Exit;
  var Target: TTSNode:= ALhs.ChildByField('operand');
  if Target.IsNull then Exit;
  if Target.NodeType = 'identifier' then
  begin
    if IsRoutineOwnName(Trim(NodeText(Target, AState.Source)), AState) then Exit;
    Exit(Target);
  end;
  if Target.NodeType <> 'exprDot' then Exit;
  var Base: TTSNode:= Target.ChildByField('lhs');
  if (not Base.IsNull) and (Base.NodeType = 'identifier') and SameText(Trim(NodeText(Base, AState.Source)), 'Self') then Result:= Target;
end;

procedure EmitExpressionIdentReads(const ANode: TTSNode; const AState: TWalkState);

  procedure ReadField(const AField: string);
  var
    N: TTSNode;
  begin
    N:= ANode.ChildByField(AField);
    if (not N.IsNull) and (N.NodeType = 'identifier') then AState.EmitRef('read', NodeText(N, AState.Source), N);
  end;

  { `with A, B do` is ONE node carrying REPEATED `entity:` fields, and
    ChildByField returns the FIRST match only -- so entities 2..n were dropped.
    Measured on a fixture against the 1.8.0-alpha build: `with A, B do` emitted
    a ref for A and none for B.

    WHY NOT ASK FOR THE FIELD NAME PER CHILD: the Delphi wrapper does not bind
    ts_node_field_name_for_child (it appears only inside a comment in
    TreeSitterLib.pas), so the repeated fields are not addressable by name. Ask
    the grammar's SHAPE instead. Every entity precedes `kDo`, and the body after
    it is always wrapped in a node of its own -- even a bare parameterless call
    is `body: (statement (identifier))`, never a direct identifier child -- so
    stopping at `kDo` cannot reach anything but entities.

    ONLY A BARE IDENTIFIER WAS EVER LOST. A non-identifier entity such as
    `with A, TFoo(FList[0]) do` is its own node and ordinary Walk recursion
    already reaches it; that is pinned as a GREEN control in
    tests\autotest\run_with_and_external_refs.ps1, so a "helpful" widening here
    that emitted it a second time would fail there rather than pass quietly. }
  procedure ReadWithEntities;
  var
    i: Integer;
    C: TTSNode;
  begin
    for i:= 0 to ANode.ChildCount - 1 do
    begin
      C:= ANode.Child(i);
      if C.NodeType = 'kDo' then Break;
      if C.NodeType = 'identifier' then AState.EmitRef('read', NodeText(C, AState.Source), C);
    end;
  end;

  { For the slots the grammar leaves UNNAMED -- a case selector, a parenthesised
    or bracketed expression, a case label -- where there is no field to ask for. }
  procedure ReadAllDirectIdents;
  var
    i: Integer;
    C: TTSNode;
  begin
    for i:= 0 to ANode.NamedChildCount - 1 do
    begin
      C:= ANode.NamedChild(i);
      if C.NodeType = 'identifier' then AState.EmitRef('read', NodeText(C, AState.Source), C);
    end;
  end;

  { const C: T = V; / const C = V; as a STATEMENT is a constInline (dumpnode):
        (constInline (kConst) (identifier) ":" (typeref) "=" (identifier))
    The constant's own name is a direct identifier child too, so only the one after = is
    read. A value that is its own node (CPt + 1, [A, B], Unit.CPt) reads through its own arm. }
  procedure ReadInlineConstValue;
  begin
    var Seen: Boolean:= False;
    for var I: Integer:= 0 to ANode.ChildCount - 1 do
    begin
      var C: TTSNode:= ANode.Child(I);
      if C.NodeType = '=' then Seen:= True
      else if Seen and (C.NodeType = 'identifier') then AState.EmitRef('read', NodeText(C, AState.Source), C);
    end;
  end;

var
  NT: string ;
  Op: TTSNode;
begin
  NT:= ANode.NodeType;
  if NT      = 'exprUnary' then ReadField('operand')   // not X, -X, @X, X^
  else if NT = 'exprBinary' then
  begin
    ReadField('lhs');
    { The RHS of `X is TFoo` / `X as TFoo` is a TYPE name and the exprBinary
      handler in Walk already emits a type_use for it. Emitting a read as well
      would give one identifier two ref rows of different kinds at the identical
      span -- the co-located-duplicate shape that made every resolved call also
      look unverified (register E1). }
    Op:= ANode.ChildByField('operator');
    if Op.IsNull or ((Op.NodeType <> 'kIs') and (Op.NodeType <> 'kAs')) then ReadField('rhs');
  end
  else if NT = 'exprSubscript' then ReadField('entity')    // A[i]  -- args recurse as exprArgs
  else if (NT = 'if') or (NT = 'ifElse') or (NT = 'while') or (NT = 'repeat') then ReadField('condition')
  { An if-EXPRESSION in expression position (`N:= if C then A else B`): all
    three slots are expressions. A STATEMENT-position exprIf never reaches
    here -- Walk's statement arm routes it to WalkStatementExprIf, whose
    branches are calls, not reads. }
  else if NT = 'exprIf' then
  begin
    ReadField('condition');
    ReadField('then');
    ReadField('else');
  end
  else if NT = 'with'    then ReadWithEntities            // ALL entity slots, not just the first
  else if NT = 'foreach' then
  begin
    ReadField('iterable');
    { E-PARSER-NOREFS: the iterator is WRITTEN each pass, the twin of for X:= ...'s
      assignment. for var X in is a varAssignDef: a declaration, no row. }
    Op:= ANode.ChildByField('iterator');
    if (not Op.IsNull) and (Op.NodeType = 'identifier') then AState.EmitRef('write', NodeText(Op, AState.Source), Op);
    EmitForInEnumeratorRefs(ANode, AState);
  end
  else if NT = 'raise'   then ReadField('exception')
  else if NT = 'for'     then ReadField('end')             // the bound; `start` is an assignment
  { `procExternal` is the `external <libexpr> [name <expr>]` directive, and its
    shape is (dumptree) `(procExternal (kExternal) (identifier) (kName)
    (identifier))` -- BOTH expressions are UNNAMED POSITIONAL children, so there
    is no field to ask for and ReadAllDirectIdents is exactly the right tool: it
    keeps identifiers and skips the kExternal/kName keyword nodes. The string
    form `(procExternal (kExternal) (literalString))` correctly yields nothing.
    Live case this was costing: CLIENT\BASICSF.pas:65 `external user32` had zero
    ref rows while the lines around it carried type_use refs, which made
    BASICSF -> BASICS look like a globals-only uses edge. }
  { TYPE POSITIONS (member B1). A const used in a type position emitted NOTHING,
    so `usages` reported reads: 0 for a const that is very much in use. Measured
    cost, once: Z14_MAXLotGroups was deleted from ORM3's Z19b5.pas on a clean
    refs pre-check and the build broke E2003 plus two cascades. An index
    answering "no rows" is not "no uses", and a DELETION gate is exactly where
    that difference bites. Shapes, dumped before coding:
        array bound / subrange via range   (range (literalNumber) (identifier))
        string [N]                         (declString (kString) (identifier))
        subrange type decl                 (subrangeType (identifier))
    A subrangeType is FLAT (grammar v1.4.15): the terms of BOTH bounds are its direct
    children, with named kAnd / kOr / kXor / kShl / kShr / kDiv / kMod between them, so one
    direct-identifier pass reads every name of either bound. To tell the bounds apart, split
    on the anonymous `..` child -- never first / last named child.
    An EXPRESSION bound -- `array [1..CA*CB]` -- is (range .. (exprBinary ..)),
    which needs nothing here: the exprBinary arm above already reads lhs/rhs once
    Walk reaches it, which is what member B2's recursion arranges. }
  { INITIALIZER POSITIONS (lane REFTYPE, 2026-10-27). A name used ONLY as an
    initializer emitted NOTHING: `VERSION = DRAGLINT_VERSION;` (CLI.pas:69) had
    zero refs, so uses-audit called DRagLint.Core.Model movable to the
    implementation -- and its autofix would have broken the build. Shapes, from
    tools\dumpnode, not assumed:
        const / typed const / var init /    (defaultValue (kEq) (identifier))
          param default VALUE / enum ordinal
        array const                         (arrInitializer (identifier) ...)
        record const                        (recInitializerField (identifier) (identifier))
    In a recInitializerField the FIRST identifier is the field NAME being
    initialised, not a usage, so only the value (the last named child) is read.
    An EXPRESSION initializer (`= A + 1`, `= SizeOf(T)`, `= [a, b]`) needs
    nothing: its own node already reads through the arms above. }
  else if (NT = 'exprParens') or (NT = 'exprBrackets') or (NT = 'case') or (NT = 'caseLabel')
       or (NT = 'procExternal')
       or (NT = 'procAttribute') { 1.51.1 EXT (B26): `message WM_X`, `dispid cId` -- the constant is a direct identifier }
       or (NT = 'range') or (NT = 'declString') or (NT = 'subrangeType')
       or (NT = 'defaultValue') or (NT = 'arrInitializer') then
    ReadAllDirectIdents
  else if NT = 'constInline' then ReadInlineConstValue
  else if (NT = 'recInitializerField') and (ANode.NamedChildCount >= 2) then
  begin
    Op:= ANode.NamedChild(ANode.NamedChildCount - 1);
    if Op.NodeType = 'identifier' then AState.EmitRef('read', NodeText(Op, AState.Source), Op);
    { E-PARSER-NOREFS: the field NAME is a use of the field, on the constant's own type. }
    Op:= ANode.ChildByField('name');
    if not Op.IsNull then AState.EmitRef(REF_KIND_REC_FIELD, NodeText(Op, AState.Source), Op, RecordFieldReceiver(ANode, AState.Source));
  end;
end; // procedure

// v0.40.4: extract the literal string body from a `kIn literalString` pair
// inside a declUsesUnit. Strips the surrounding single quotes.
function ExtractInPath(const ALitNode: TTSNode; const ASource: TBytes): string;
begin
  Result:= NodeText(ALitNode, ASource);
  if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then Result:= Copy(Result, 2, Length(Result) - 2);
end;

// v(ADP3 T4e, register K43): remove EVERY whitespace byte from a dotted module
// name, not just the ones on the ends. (The counts below were independently
// re-derived on main by tools/measure/phase1_verify.py, read-only, and agreed.)
//
// A `moduleName` node spans the WHOLE dotted name, so its source text carries
// whatever the author wrote between the tokens -- and this repo aligns its own
// `uses` clauses (`Alpha  .Config`). `Trim` only removes the ENDS, so that
// interior padding was being stored verbatim in `unit_uses.unit_name`, where
// `ResolveUnitUseTargets`' pass 1 -- `LOWER(unit_name) = :un`, see
// DRagLint.Storage.SQLite.pas:3716 -- can never match it, leaving the edge
// unresolved. Pass 2 keys on `unit_name_norm` (the dotted TAIL, which the
// padding does not reach) and so MASKED this whenever the tail happened to be
// unique; where two units share a tail it is refused as ambiguous and the edge
// was simply lost. Measured before the fix: 147 of 1836 such rows in this
// repo's own index (137 unresolved), 286 of 14223 in ORM3 (285 unresolved), and
// 0 in library-Win64 / M2022 -- zero in third-party code, because the alignment
// is our house style.
//
// Stripping ALL whitespace is exactly equivalent to re-joining the tokens: a
// moduleName is `ident ('.' ident)*`, so whitespace can only ever be
// inter-token padding here and cannot be part of a legal name. Fixed at the
// STORE, not at the lookup -- normalizing inside the resolver's WHERE clause
// would hide the bad value rather than stop it being written, and every other
// consumer of `unit_name` would still see the padded string.
//
// NOT handled: a comment written inside the dotted name (`Alpha.{x}Config`),
// which is still stored verbatim. Rarer than this was, and no worse than
// before. Guarded by tests\autotest\run_uses_padded_name.ps1.
//
// "EVERY whitespace byte" is meant literally, so the test is `C <= ' '` and not
// a four-way match on #32/#9/#13/#10 (register K57). Pascal's whitespace class
// also contains #11 (VT) and #12 (FF), and those two would have survived a
// four-way match and produced exactly the unresolved edge this function exists
// to prevent -- invisibly, since neither renders. Not hypothetical: MEASURED at
// the T4e fix round, `unit Delta<VT>.Config;` indexes with 0 errors through this
// grammar and emits a moduleName node. Nothing legal in a `moduleName` sorts
// below #32: the node's grammar is `ident ('.' ident)*`, so every retained byte
// is an identifier character or a dot.
function StripModuleNameWhitespace(const AName: string): string;
var
  I: Integer;
  N: Integer;
  C: Char  ;
begin
  SetLength(Result, Length(AName));
  N:= 0;
  for I:= 1 to Length(AName) do
  begin
    C:= AName[I];
    if C <= ' ' then Continue;
    Inc(N);
    Result[N]:= C;
  end;
  SetLength(Result, N);
end;

// v0.40.4: walk a declUses node, emitting one TUnitUse per declUsesUnit child.
procedure WalkUsesClause(const ANode: TTSNode; const AState: TWalkState; ASection: TUnitUseSection);
var
  i       : Integer;
  J       : Integer;
  Child   : TTSNode;
  Sub     : TTSNode;
  ModNode : TTSNode;
  LitNode : TTSNode;
  UnitName: string ;
  InPath  : string ;
begin
  for i:= 0 to ANode.NamedChildCount - 1 do
  begin
    Child:= ANode.NamedChild(i);
    if Child.NodeType <> 'declUsesUnit' then Continue;
    ModNode:= Default(TTSNode);
    LitNode:= Default(TTSNode);
    for J:= 0 to Child.NamedChildCount - 1 do
    begin
      Sub:= Child.NamedChild(J);
      if Sub.NodeType      = 'moduleName' then ModNode:= Sub
      else if Sub.NodeType = 'literalString' then LitNode:= Sub;
    end;
    if ModNode.IsNull then Continue;
    UnitName:= StripModuleNameWhitespace(NodeText(ModNode, AState.Source));
    if UnitName = '' then Continue;
    InPath:= '';
    if not LitNode.IsNull then InPath:= ExtractInPath(LitNode, AState.Source);
    AState.EmitUnitUse(UnitName, InPath, ASection, Child);
  end; // for
end; // procedure

// v0.40.4: walk a unit's interface or implementation section, looking for a
// declUses child and emitting its entries under the appropriate section.
procedure WalkSectionBody(const ANode: TTSNode; const AState: TWalkState; AOwnerIdx, AParentIdx: Integer; const AParentQName: string); forward;

procedure WalkSection(const ASectionNode: TTSNode; const AState: TWalkState; ASection: TUnitUseSection);
var
  i    : Integer;
  Child: TTSNode;
begin
  for i:= 0 to ASectionNode.NamedChildCount - 1 do
  begin
    Child:= ASectionNode.NamedChild(i);
    if Child.NodeType = 'declUses' then WalkUsesClause(Child, AState, ASection);
  end;
end;

procedure WalkUnit(const ANode: TTSNode; const AState: TWalkState);
var
  ModNode : TTSNode;
  UnitName: string ;
  UnitIdx : Integer;
  i       : Integer;
  Child   : TTSNode;
begin
  ModNode:= FindNamedChildOfType(ANode, 'moduleName');
  if ModNode.IsNull then Exit;
  // Take the full text of moduleName so multi-segment unit names like
  // DRagLint.Core.Interfaces are preserved verbatim. Earlier impl grabbed
  // only the first identifier and lost everything after the dot.
  //
  // v(ADP3 T4e fix round 1, register K43): the SAME strip as WalkUsesClause
  // above, for the same reason -- a `moduleName` node spans the whole dotted
  // name, so `unit Alpha  .Config;` hands back the padding too and `Trim` only
  // removes the ends. This site is the more expensive one to get wrong: this
  // value becomes the skUnit symbol's own name AND the qualified-name prefix of
  // every symbol the unit declares (see AState.Emit below and the `UnitName +
  // '.initialization'` forms), so one padded declaration would mis-key a whole
  // unit's worth of rows, not one edge. Latent when fixed -- 0 of 7098 `unit`
  // symbols across Delphi-RAG-lint / ORM3 / library-Win64 / M2022 carried
  // embedded whitespace -- because we align `uses` clauses, not the `unit` line.
  // Applied anyway: the strip is the same one-call cost, and a site reading the
  // same node with the same hazard should not be left reading it differently.
  // Being latent is also exactly why it is pinned by a FIXTURE rather than by a
  // live query -- there is no real-world row for a live query to find.
  UnitName:= StripModuleNameWhitespace(NodeText(ModNode, AState.Source));
  if UnitName = '' then Exit;
  AState.CurrentSection:= ''; { the unit symbol itself is section-less }
  UnitIdx:= AState.Emit(skUnit, UnitName, UnitName, -1, ANode);

  // v0.40.4: explicitly walk interface/implementation children to extract
  // their `declUses` entries under the correct section.
  for i:= 0 to ANode.NamedChildCount - 1 do
  begin
    Child:= ANode.NamedChild(i);
    if Child.NodeType      = 'interface' then WalkSection(Child, AState, uusInterface)
    else if Child.NodeType = 'implementation' then
    begin
      AState.ImplementationLine:= Integer(Child.StartPoint.row) + 1; { N-06 }
      WalkSection(Child, AState, uusImplementation);
    end;
  end;

  { Stamp each symbol with the unit section it is declared in (gap #3): set
    CurrentSection as we descend into the interface vs implementation child. }
  for i:= 0 to ANode.NamedChildCount - 1 do
  begin
    Child:= ANode.NamedChild(i);
    if Child.NodeType      = 'interface' then AState.CurrentSection:= 'interface'
    else if Child.NodeType = 'implementation' then AState.CurrentSection:= 'implementation';
    { v0.41: the initialization / finalization sections are named unit-child markers (they carry no identifier of their
      own), placed in the implementation section conceptually -- they run after it. 2.11: emitted before their body is
      walked, because they own its variables. }
    var IsInit: Boolean:= Child.NodeType = 'initialization';
    if IsInit or (Child.NodeType = 'finalization') then
    begin
      AState.CurrentSection:= 'implementation';
      WalkSectionBody(Child, AState, AState.Emit(if IsInit then skInitialization else skFinalization, Child.NodeType,
        UnitName + '.' + Child.NodeType, UnitIdx, Child), UnitIdx, UnitName);
    end
    else Walk(Child, AState, UnitIdx, UnitName);
  end;

  AState.CurrentSection:= '';
end; // procedure

// Determines whether a declClass node is actually a record (first token is
// kRecord) versus a regular class (kClass). The grammar reuses declClass for
// both shapes; the kind is carried by the leading token child.
function ClassNodeIsRecord(const AClassNode: TTSNode): Boolean;
var
  i: Integer;
  C: TTSNode;
  T: string ;
begin
  Result:= False;
  for i:= 0 to AClassNode.ChildCount - 1 do
  begin
    C:= AClassNode.Child(i);
    T:= C.NodeType;
    if T = 'kClass'  then Exit(False);
    if T = 'kRecord' then Exit(True );
  end;
end;

// Read the visibility of a declSection node ('private'/'protected'/'public'/
// 'published', prefixed 'strict ' when applicable).  Defaults to 'public'.
//
// v22: AExplicit reports whether a visibility keyword was actually WRITTEN.
// The default-'public' fall-through is not the same fact as a written `public`:
// in a {$M+} class -- every TPersistent descendant -- the unlabelled leading
// section is PUBLISHED, and until now the index could not tell the two apart.
// The returned STRING is unchanged in both cases, deliberately: 'public' is what
// four consumers equality-match as THE visibility word, and encoding the new
// fact into it (spec's "e.g. modifiers = 'default'") would make CLI's
// IsValidTarget -- `Vis in ('published','public')` -- silently drop every
// default-section member from proptree. The fact travels in its own column.
function VisibilityOfSection(const ANode: TTSNode; out AExplicit: Boolean): string;
var
  i       : Integer;
  C       : TTSNode;
  NT      : string ;
  Vis     : string ;
  IsStrict: Boolean;
begin
  IsStrict:= False;
  Vis     := '';
  AExplicit:= False;
  for i:= 0 to ANode.NamedChildCount - 1 do
  begin
    C:= ANode.NamedChild(i);
    NT:= C.NodeType;
    if NT      = 'kStrict' then IsStrict:= True
    else if NT = 'kPrivate'   then Vis:= 'private'
    else if NT = 'kProtected' then Vis:= 'protected'
    else if NT = 'kPublic'    then Vis:= 'public'
    else if NT = 'kPublished' then Vis:= 'published'
    else if Vis <> '' then Break; // past the keyword(s), into members
  end;
  { `strict` alone is not a visibility, so AExplicit tracks Vis, not IsStrict --
    and the grammar never produces `strict` without one of the four keywords. }
  AExplicit:= Vis <> '';
  if Vis = '' then Vis:= 'public';
  Result:= if IsStrict and ((Vis = 'private') or (Vis = 'protected')) then 'strict ' + Vis else Vis;
end; // function

// v11 (M1): collapse a class/interface node's ancestor list to raw source text,
// e.g. 'TBar, IBaz'. The ancestors are the bare `typeref` named children of the
// declClass/declIntf node -- verified that member field/property/method types
// are nested inside declField/declProp/declSection (never direct typeref
// children) and that records with no parent yield ''. Names are kept verbatim
// (qualified/generic intact); the resolve pass normalizes + links them later.
function HeritageTextOf(const ATypeNode: TTSNode; const ASource: TBytes): string;
var
  i    : Integer;
  Child: TTSNode;
  Raw  : string ;
  Clean: string ;
  k    : Integer;
  Ch   : Char   ;
  Prev : Boolean; // previous char was whitespace
begin
  Result:= '';
  for i:= 0 to ATypeNode.NamedChildCount - 1 do
  begin
    Child:= ATypeNode.NamedChild(i);
    if Child.NodeType <> 'typeref' then Continue;
    Raw:= NodeTextSansComments(Child, ASource);
    { collapse any internal whitespace (a wrapped generic arg list) to single
      spaces so the stored heritage is one clean line. }
    Clean:= '';
    Prev := False;
    for k:= 1 to Length(Raw) do
    begin
      Ch:= Raw[k];
      if (Ch = #9) or (Ch = #10) or (Ch = #13) or (Ch = ' ') then
      begin
        if not Prev then Clean:= Clean + ' ';
        Prev:= True;
      end
      else
      begin
        Clean:= Clean + Ch;
        Prev := False;
      end;
    end;
    Clean:= Trim(Clean);
    if Clean = '' then Continue;
    Result:= if Result = '' then Clean else Result + ', ' + Clean;
  end;
end; // function

// v15: does a declHelper node describe a `record helper` (True) or `class
// helper` (False)? Grammar rule: declHelper := choice(kClass, kRecord, kType),
// kHelper, ... -- the FIRST of {kClass, kRecord, kType} child carries the
// helper's own shape (distinct from the target after kFor). `type helper for
// X` (kType) is rare/legacy; treated as a class helper (kind='class') since
// it has no value-type storage semantics of its own.
function HelperNodeIsRecord(const AHelperNode: TTSNode): Boolean;
var
  i: Integer;
  C: TTSNode;
  T: string ;
begin
  Result:= False;
  for i:= 0 to AHelperNode.ChildCount - 1 do
  begin
    C:= AHelperNode.Child(i);
    T:= C.NodeType;
    if T = 'kRecord' then Exit(True );
    if (T = 'kClass') or (T = 'kType') then Exit(False);
    if T = 'kHelper' then Break; // past the shape token with no match - bail
  end;
end;

// v15: extract the helper's TARGET type (the `for TX` in `record helper for
// TX`). Grammar: declHelper := shape, kHelper, field('parent', optional('('
// typeref,... ')')), kFor, typeref, _declClass(members...). The optional
// parenthesized `parent` field is a DIFFERENT thing (a helper-of-helper
// ancestor list, e.g. `record helper for TX (TBaseHelper)`) -- so the target
// is NOT simply "the first typeref child"; it is the first typeref that
// appears AFTER the kFor token. Scan children in order and take the first
// typeref seen once kFor has been passed.
function HelperTargetOf(const AHelperNode: TTSNode; const ASource: TBytes): string;
var
  i       : Integer;
  C       : TTSNode;
  PastFor : Boolean;
begin
  Result := '';
  PastFor:= False;
  for i:= 0 to AHelperNode.NamedChildCount - 1 do
  begin
    C:= AHelperNode.NamedChild(i);
    if C.NodeType = 'kFor' then
    begin
      PastFor:= True;
      Continue;
    end;
    if PastFor and (C.NodeType = 'typeref') then
    begin
      Result:= Trim(NodeText(C, ASource));
      Exit;
    end;
  end;
end;

{ 2.9 W3-3: symbols.heritage of a helper: the parent helpers of `class helper (TBase) for TX`, then its target, which
  is always the LAST entry (HelpedTypeText): 'TBase, TX', or 'TX' alone. }
function HelperHeritageOf(const AHelperNode: TTSNode; const ASource: TBytes): string;
begin
  Result:= '';
  for var i: Integer:= 0 to AHelperNode.NamedChildCount - 1 do
  begin
    var C: TTSNode:= AHelperNode.NamedChild(i);
    if C.NodeType = 'kFor' then Break;
    if C.NodeType = 'typeref' then Result:= Result + Trim(NodeText(C, ASource)) + ', ';  // dl:ok concat-in-loop@f62e -- REVIEWED 2026-12-26 W33: the names of one heritage list
  end;
  var Target: string:= HelperTargetOf(AHelperNode, ASource);
  Result:= if Target = '' then '' else Result + Target;
end;

// v15: `record helper for TX` / `class helper for TX`. A DISTINCT grammar node
// (declHelper) from declClass -- confirmed via the tree-sitter-delphi13
// node-types.json grammar (declHelper := {kClass|kRecord|kType}, kHelper,
// optional parent-helper-list, kFor, typeref-TARGET, member decls). Before this
// function existed, a declHelper fell through TryWalkClassOrRecord (which only
// recognizes declClass) and was mis-picked-up by TryWalkAlias's direct-typeref
// scan -- emitting the whole helper as a flat skTypeAlias leaf with the target
// in Signature and NEVER walking its members (e.g. a helper method like ToByte
// was silently dropped from the index). This function fixes both: it emits a
// proper skRecord/skClass symbol (so members are indexed) with IsHelper=True
// and the target name in Heritage (reusing the ancestor-list slot, which is
// otherwise always empty for a real record/class helper -- helpers cannot
// have ordinary ancestors). ResolveHelpers reads IsHelper/Heritage to populate
// type_helpers; consumers never need to string-scan for 'helper' themselves.
function TryWalkHelper(const ADeclTypeNode: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string): Boolean;
var
  TypeWrapNode: TTSNode    ;
  HelperNode  : TTSNode    ;
  NameNode    : TTSNode    ;
  TypeName    : string     ;
  QName       : string     ;
  Target      : string     ;
  OldVis      : string     ;
  TypeIdx     : Integer    ;
  i           : Integer    ;
  Kind        : TSymbolKind;
begin
  Result:= False;
  TypeWrapNode:= ADeclTypeNode.ChildByField('type');
  if TypeWrapNode.IsNull then Exit;
  { Confirmed via `tree-sitter parse` on the Task 0 probe fixture: unlike
    declClass (always wrapped one level deep in an intermediate `type` node --
    type: (type (declClass ...))), declHelper is the direct `type` field child
    itself -- type: (declHelper ...), no wrapper. Mirrors how TryWalkAlias
    special-cases TypeWrapNode.NodeType = 'typeref' directly below. }
  HelperNode:= if TypeWrapNode.NodeType = 'declHelper' then TypeWrapNode else FindNamedChildOfType(TypeWrapNode, 'declHelper');
  if HelperNode.IsNull then Exit;
  NameNode:= ADeclTypeNode.ChildByField('name');
  if NameNode.IsNull then Exit;
  TypeName:= NodeText(NameNode, AState.Source);
  if TypeName = '' then Exit;
  QName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + TypeName else TypeName;
  Kind:= if HelperNodeIsRecord(HelperNode) then skRecord else skClass;
  Target:= HelperHeritageOf(HelperNode, AState.Source);
  TypeIdx:= AState.Emit(Kind, TypeName, QName, AParentSymbolIdx, ADeclTypeNode, '', '', Target, False, True);
  { Same member-walk convention as TryWalkClassOrRecord: default visibility
    'public', save/restore so a nested type doesn't leak sections outward. }
  OldVis:= AState.CurrentVisibility;
  var OldVisExp: Boolean:= AState.CurrentVisExplicit;
  AState.CurrentVisibility := 'public';
  AState.CurrentVisExplicit:= False; { v22: members before any keyword are the DEFAULT section }
  for i:= 0 to HelperNode.NamedChildCount - 1 do Walk(HelperNode.NamedChild(i), AState, TypeIdx, QName);
  AState.CurrentVisibility := OldVis;
  AState.CurrentVisExplicit:= OldVisExp;
  Result:= True;
end; // function

const
  /// <summary>1.68 EXT168-CLSABSTRACT: symbols.directives of a class declared `class abstract`,
  /// the twin of CLASS_DIRECTIVE_SEALED.</summary>
  CLASS_DIRECTIVE_ABSTRACT = 'abstract';

function TryWalkClassOrRecord(const ADeclTypeNode: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string): Boolean;
var
  TypeWrapNode: TTSNode    ;
  ClassNode   : TTSNode    ;
  NameNode    : TTSNode    ;
  TypeName    : string     ;
  QName       : string     ;
  OldVis      : string     ;
  TypeIdx     : Integer    ;
  i           : Integer    ;
  Kind        : TSymbolKind;
begin
  Result:= False;
  TypeWrapNode:= ADeclTypeNode.ChildByField('type');
  if TypeWrapNode.IsNull then Exit;
  ClassNode:= FindNamedChildOfType(TypeWrapNode, 'declClass');
  if ClassNode.IsNull then Exit;
  NameNode:= ADeclTypeNode.ChildByField('name');
  if NameNode.IsNull then Exit;
  { v23: a generic header's name node is the WHOLE 'TBase<T: class>'; emit the
    BARE name and carry the parameter list separately (GenericParams). }
  var GenParams: string;
  SplitGenericName(GenericNameText(NameNode, AState.Source), TypeName, GenParams);
  if TypeName = '' then Exit;
  QName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + TypeName else TypeName;
  Kind:= if ClassNodeIsRecord(ClassNode) then skRecord else skClass;
  { E-IS-NEVER-TRUE: a class has directives too. 1.68 EXT168-CLSABSTRACT: 'class abstract' stores
    'abstract' the same way (the grammar allows one of the two, never both). }
  var ClassDirective: string:= '';
  if not FindNamedChildOfType(ClassNode, 'kSealed').IsNull then ClassDirective:= CLASS_DIRECTIVE_SEALED
  else if not FindNamedChildOfType(ClassNode, 'kAbstract').IsNull then ClassDirective:= CLASS_DIRECTIVE_ABSTRACT;
  TypeIdx:= AState.Emit(Kind, TypeName, QName, AParentSymbolIdx, ADeclTypeNode, '', '', HeritageTextOf(ClassNode, AState.Source), False, False, '',
    ClassDirective, True, GenParams);
  { Members before any visibility keyword default to 'public'; declSection
    handlers update it as they are walked.  Save/restore so a nested type does
    not leak its sections to the enclosing one. }
  OldVis:= AState.CurrentVisibility;
  var OldVisExp: Boolean:= AState.CurrentVisExplicit;
  AState.CurrentVisibility := 'public';
  // v22: THIS is the case the vis_explicit column exists for. Under $M+ --
  // every TPersistent descendant -- these members are PUBLISHED, not public,
  // and the 'public' above is a fall-through, not a written keyword.
  // (Line comments on purpose: a $M+ written with its braces inside a BRACE
  // comment ends that comment at the directive's own closing brace, and the
  // rest of the prose becomes code. This repo has recorded that four times.)
  AState.CurrentVisExplicit:= False;
  for i:= 0 to ClassNode.NamedChildCount - 1 do Walk(ClassNode.NamedChild(i), AState, TypeIdx, QName);
  AState.CurrentVisibility := OldVis;
  AState.CurrentVisExplicit:= OldVisExp;
  Result:= True;
end; // function

function TryWalkInterface(const ADeclTypeNode: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string): Boolean;
var
  TypeNode: TTSNode;
  NameNode: TTSNode;
  TypeName: string ;
  QName   : string ;
  OldVis  : string ;
  Idx     : Integer;
  i       : Integer;
begin
  Result:= False;
  TypeNode:= ADeclTypeNode.ChildByField('type');
  // declIntf is the `type:` child directly - not wrapped in (type).
  if TypeNode.IsNull or (TypeNode.NodeType <> 'declIntf') then Exit;
  NameNode:= ADeclTypeNode.ChildByField('name');
  if NameNode.IsNull then Exit;
  var GenParams: string;
  SplitGenericName(GenericNameText(NameNode, AState.Source), TypeName, GenParams);
  if TypeName = '' then Exit;
  QName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + TypeName else TypeName;
  { v151 EXT: the GUID clause, verbatim between its brackets (a quoted literal or a constant's
    name), is the interface's signature -- the fact a cross-unit duplicate-GUID rule reads.
    '' when the interface has none. }
  var GuidNode:= TypeNode.ChildByField('guid');
  var GuidText:= if GuidNode.IsNull then '' else NodeText(GuidNode, AState.Source).Trim(['[', ']', ' ', #9, #13, #10]);
  Idx:= AState.Emit(skInterface, TypeName, QName, AParentSymbolIdx, ADeclTypeNode, GuidText, '', HeritageTextOf(TypeNode, AState.Source), False, False, '', '', True, GenParams);
  { All interface members are public. }
  OldVis:= AState.CurrentVisibility;
  var OldVisExp: Boolean:= AState.CurrentVisExplicit;
  AState.CurrentVisibility := 'public';
  // v22: TRUE here, unlike a class body, and the difference is not an oversight.
  // vis_explicit answers "might this member actually be PUBLISHED under $M+?".
  // An interface has no visibility sections and is never $M+ published, so its
  // members are public by a language rule, not by a fall-through. Recording them
  // as False would invite exactly the wrong inference.
  AState.CurrentVisExplicit:= True;
  for i:= 0 to TypeNode.NamedChildCount - 1 do Walk(TypeNode.NamedChild(i), AState, Idx, QName);
  AState.CurrentVisibility := OldVis;
  AState.CurrentVisExplicit:= OldVisExp;
  Result:= True;
end; // function

{ The values of one enumeration as children of AOwnerIdx: the enum type, or for an enumeration written inside another
  type the declaration that holds it (EmitInlineEnums). }
procedure EmitEnumValues(const AEnumNode: TTSNode; const AState: TWalkState; AOwnerIdx: Integer; const AOwnerQName: string);
begin
  // Emit each enum value as a child symbol, carrying its ORDINAL VALUE in the
  // signature (like the IDE's "= 128"). The ordinal runs by declaration position
  // (0-based) and is RESET by an explicit `name = N` initializer, matching Pascal
  // enum semantics. A non-integer initializer (rare: `= SomeConst`) leaves the
  // running counter (best-effort; absence-over-wrong is not possible for a bare
  // number, so we keep the positional value).
  // Int64, NOT Integer, and this is load-bearing. The counter holds "last ordinal
  // + 1", whose range is Low(Integer)..High(Integer)+1 -- one value wider than an
  // Integer. The `= $7FFFFFFF` FORCE_DWORD idiom (which pins an enum to 32 bits)
  // hits exactly that value, and the Inc below then raised EIntOverflow under the
  // Debug build's DCC_IntegerOverflowCheck. That threw out of Parse BEFORE
  // OpenFileTx, so the FILE got no row at all: nine units (Winapi.D3D10,
  // D3DCommon, D3DCompiler, D3DX10, DXGI1_2, WinAPI.Media, WinAPI.UI.Core,
  // dxFontFile x2) were absent from every index from 2026-07-26 to 2026-09-09,
  // with only a SKIP line and exit code 0 to show for it.
  // THE GENERAL RULE: a value read from SOURCE TEXT must not be incremented in a
  // type it can saturate. Guarded by tests\autotest\run_enum_ordinal_overflow.ps1.
  var EnumOrd: Int64:= 0;
  for var i: Integer:= 0 to AEnumNode.NamedChildCount - 1 do
  begin
    var ValNode: TTSNode:= AEnumNode.NamedChild(i);
    if ValNode.NodeType <> 'declEnumValue' then Continue;
    var ValNameNode: TTSNode:= ValNode.ChildByField('name');
    if ValNameNode.IsNull then Continue;
    var ValName: string:= NodeText(ValNameNode, AState.Source);
    if ValName = '' then Continue;
    var ValText: string := NodeText(ValNode, AState.Source); // 'ptObject' or 'foo = 5'
    var EqP    : Integer:= Pos('=', ValText);
    var ExplicitVal: Integer;
    if (EqP > 0) and TryStrToInt(Trim(Copy(ValText, EqP + 1, MaxInt)), ExplicitVal) then EnumOrd:= ExplicitVal;
    AState.Emit(skEnumValue, ValName, AOwnerQName + '.' + ValName, AOwnerIdx, ValNode, IntToStr(EnumOrd));
    Inc(EnumOrd);
  end;
end;

{ 2.9 W3-3: the values of an enumeration without a name of its own: `set of (flOne, flTwo)`, `array [(aOne, aTwo)] of T`,
  `FMode: (moOne, moTwo)`. They hang under the declaration that holds the type, as the members of an inline record do, so
  their scope is that declaration's. Under SCOPEDENUMS no name reaches them. }
procedure EmitInlineEnums(const ATypeNode: TTSNode; const AState: TWalkState; AOwnerIdx: Integer; const AOwnerQName: string);
begin
  if ATypeNode.IsNull or (AOwnerIdx < 0) then Exit;
  if ATypeNode.NodeType = 'declEnum' then
  begin
    if not AState.ScopedEnumsAt(Integer(ATypeNode.StartByte)) then EmitEnumValues(ATypeNode, AState, AOwnerIdx, AOwnerQName);
  end
  else if (ATypeNode.NodeType = 'type') or (ATypeNode.NodeType = 'declSet') or (ATypeNode.NodeType = 'declArray') then
    for var i: Integer:= 0 to ATypeNode.NamedChildCount - 1 do
      EmitInlineEnums(ATypeNode.NamedChild(i), AState, AOwnerIdx, AOwnerQName);
end;
function TryWalkEnum(const ADeclTypeNode: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string): Boolean;
var
  TypeWrapNode: TTSNode;
  EnumNode    : TTSNode;
  NameNode    : TTSNode;
  TypeName    : string ;
  QName       : string ;
  EnumIdx     : Integer;
  i           : Integer;
begin
  Result:= False;
  TypeWrapNode:= ADeclTypeNode.ChildByField('type');
  if TypeWrapNode.IsNull then Exit;
  EnumNode:= FindNamedChildOfType(TypeWrapNode, 'declEnum');
  if EnumNode.IsNull then Exit;
  NameNode:= ADeclTypeNode.ChildByField('name');
  if NameNode.IsNull then Exit;
  TypeName:= NodeText(NameNode, AState.Source);
  if TypeName = '' then Exit;
  QName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + TypeName else TypeName;
  // X4 (INBOX-new-rules A3): the SCOPEDENUMS state in force at the declaration
  // travels as directives = 'scopedenums' on the enum TYPE (never on its
  // values); '' when unscoped. enum-bare-read-scoped reads it.
  EnumIdx:= AState.Emit(skEnum, TypeName, QName, AParentSymbolIdx, ADeclTypeNode, '', '', '', False, False, '',
    (if AState.ScopedEnumsAt(Integer(ADeclTypeNode.StartByte)) then 'scopedenums' else ''));
  EmitEnumValues(EnumNode, AState, EnumIdx, QName);
  { Lane REFTYPE: `roA = RiH` -- the explicit ordinal is a usage of RiH.
    This walker Exits the dispatch, so walk the defaultValue here. }
  for i:= 0 to EnumNode.NamedChildCount - 1 do
  begin
    var EnumDefNode:= FindNamedChildOfType(EnumNode.NamedChild(i), 'defaultValue');
    if not EnumDefNode.IsNull then Walk(EnumDefNode, AState, AParentSymbolIdx, AParentQualifiedName);
  end;
  Result:= True;
end; // function

// Collapses runs of whitespace to single spaces and trims. A type declaration
// can wrap across source lines; the stored signature should still read as one
// line. Shared by the two type-target walkers below.
function CollapseWhitespace(const AText: string): string;
var
  i        : Integer;
  C        : Char   ;
  PrevSpace: Boolean;
begin
  Result   := '';
  PrevSpace:= False;
  for i:= 1 to Length(AText) do
  begin
    C:= AText[i];
    if (C = #9) or (C = #10) or (C = #13) or (C = ' ') then
    begin
      if not PrevSpace then Result:= Result + ' ';
      PrevSpace:= True;
    end
    else
    begin
      Result   := Result + C;
      PrevSpace:= False;
    end;
  end;
  Result:= Trim(Result);
end; // function

{ v151 GR11 (grammar v1.4.11, code-page string types). `TAnsi1252 = type AnsiString(1252);`
  is kType + ONE node declStringCodePage(base: identifier, codePage: literalNumber | identifier);
  before v1.4.11 the same text was kType + loose siblings. Either way no handler claimed the base:
  TryWalkOtherTypeDecl took the kType keyword as the `type` field and stored the signature 'type',
  and the base and a constant code page emitted no ref at all.
  Emits skTypeAlias with the BASE type as its signature -- the same signature `type AnsiString`
  without a code page gets, so alias chasing reaches the string intrinsic -- a type_use ref for
  the base, and a read ref for a code page given by a constant (`AnsiString(CP_UTF8)`), gated
  like every other usage ref. The code page itself is not stored. Always returns True once a
  base was found: nothing else claims this shape. }
function TryWalkCodePageString(const ADeclTypeNode, ACodePageNode: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string): Boolean;
begin
  Result:= False;
  var BaseNode:= ACodePageNode.ChildByField('base');
  var NameNode:= ADeclTypeNode.ChildByField('name');
  if BaseNode.IsNull or NameNode.IsNull then Exit;
  var TypeName:= NodeText(NameNode, AState.Source);
  var BaseName:= NodeText(BaseNode, AState.Source);
  if (TypeName = '') or (BaseName = '') then Exit;
  var QName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + TypeName else TypeName;
  AState.Emit(skTypeAlias, TypeName, QName, AParentSymbolIdx, ADeclTypeNode, BaseName);
  AState.EmitRef('type_use', BaseName, BaseNode);
  var CodePage:= ACodePageNode.ChildByField('codePage');
  if AState.EmitUsageRefs and (not CodePage.IsNull) and (CodePage.NodeType = 'identifier') then
    AState.EmitRef('read', NodeText(CodePage, AState.Source), CodePage);
  Result:= True;
end; // function

// v151 GR11 (grammar v1.4.11, issue 4). With the THEN branch of a conditional class header
// active -- IFDEF X: `TFoo = class(TOther);`, ELSE: `TFoo = class(TBase)`, then after the
// ENDIF `protected ... end;` -- the members follow a complete short class and the grammar
// parses them as a classBodyOrphan SIBLING of that declType. (Line comments on purpose: a
// directive written with its braces inside a brace comment ends the comment early.)
// Their class is the one declared just before them: the closest preceding declType sibling
// (directive and comment nodes skipped), if the walk already emitted it as a class or record.
// Returns its index in AState.Symbols, or -1 (no declType before it, or that one is not a
// class / record) -- the caller then walks the members as before.
function ClassBodyOrphanOwner(const AOrphanNode: TTSNode; const AState: TWalkState; const AParentQualifiedName: string): Integer;
begin
  Result:= -1;
  var Prev:= AOrphanNode.PrevNamedSibling;
  while (not Prev.IsNull) and (Prev.NodeType <> 'declType') and (Prev.NodeType <> 'classBodyOrphan') do Prev:= Prev.PrevNamedSibling;
  if Prev.IsNull or (Prev.NodeType <> 'declType') then Exit;
  var NameNode:= Prev.ChildByField('name');
  if NameNode.IsNull then Exit;
  var TypeName, GenParams: string;
  SplitGenericName(GenericNameText(NameNode, AState.Source), TypeName, GenParams);
  if TypeName = '' then Exit;
  var QName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + TypeName else TypeName;
  Result:= AState.ClassOrRecordIndex(QName); { 1.65 EXT165-W2: was a backward scan of every symbol }
end; // function

// INBOX 2.11 (converter-editor team, 2026-08-02): a STRONG / distinct type alias
// -- `TFileName = type string;`, `TDate = type TDateTime;` -- was never indexed.
// Same defect class as 2.1: parsed cleanly, claimed by no handler, no row written.
//
// The cause is that the strong form carries TWO `type:` fields, and
// ChildByField returns the FIRST:
//
//   (declType name: (identifier) (kEq)
//     type: (kType)                                <- the `type` KEYWORD
//     type: (type (typeref (identifier))))         <- the actual target
//
// TryWalkAlias reads that first field, finds `kType` (which is not a typeref and
// has no typeref child), and exits -- so every strong alias fell through. The
// plain form has only the second field, which is why plain aliases, subranges and
// enums all index correctly and only this shape is blind.
//
// `type string` compounds it: its target is `(declString (kString))`, not a
// typeref at all, so even reading the correct field would not have helped a
// typeref-only rule. This walker therefore takes the LAST `type:` wrapper and
// stores its TEXT, whatever node kind it holds.
//
// Gated on the `kType` keyword being present, so it fires ONLY on the strong
// form. That matters: everything it claims is currently emitted by nobody, so it
// cannot change any existing row -- it can only add the missing ones.
//
// Why it matters: `Bde.DBTables.TTable.TableName` is `TFileName` and
// `FireDAC.Comp.Client.TFDTable.TableName` is `String`. The assignment is legal
// Delphi -- TFileName IS a string -- but with no declaration row the converter
// cannot prove the cast and declines an otherwise-obvious Auto-Match. That is
// every RTL/VCL `type string` / `type Integer` alias, for every type-aware
// consumer.
function TryWalkStrongAlias(const ADeclTypeNode: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string): Boolean;
var
  i             : Integer;
  Child         : TTSNode;
  WrapNode      : TTSNode;
  NameNode      : TTSNode;
  HasTypeKeyword: Boolean;
  TypeName      : string ;
  QName         : string ;
  Target        : string ;
begin
  Result        := False;
  HasTypeKeyword:= False;
  WrapNode      := Default(TTSNode);
  for i:= 0 to ADeclTypeNode.NamedChildCount - 1 do
  begin
    Child:= ADeclTypeNode.NamedChild(i);
    { The section keyword of `type ... = ...` is a child of declTypes, not of
      declType, so a kType HERE only ever means the strong-alias form. }
    if Child.NodeType = 'kType' then HasTypeKeyword:= True
    else if Child.NodeType = 'type' then WrapNode:= Child { keep the LAST }
    else if Child.NodeType = 'declStringCodePage' then Exit(TryWalkCodePageString(ADeclTypeNode, Child, AState, AParentSymbolIdx, AParentQualifiedName));
  end;
  if not HasTypeKeyword then Exit;
  if WrapNode.IsNull then Exit;
  NameNode:= ADeclTypeNode.ChildByField('name');
  if NameNode.IsNull then Exit;
  TypeName:= NodeText(NameNode, AState.Source);
  if TypeName = '' then Exit;
  Target:= CollapseWhitespace(NodeText(WrapNode, AState.Source));
  if Target = '' then Exit;
  QName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + TypeName else TypeName;
  AState.Emit(skTypeAlias, TypeName, QName, AParentSymbolIdx, ADeclTypeNode, Target);
  { W5-ext: walk the target so `= type TBase` records a type_use for TBase, as
    the plain alias now does (run_alias_rhs_refs.ps1). }
  Walk(WrapNode, AState, AParentSymbolIdx, AParentQualifiedName);
  Result:= True;
end; // function

// INBOX 2.1 (converter-editor team, 2026-08-02): a method-pointer / procedural
// type -- `X = procedure(...) [of object];` / `X = function(...): T [of object];`
// -- was PARSED and then silently dropped. The grammar produces it cleanly:
//
//   (declType name: (identifier) (kEq)
//     type: (type (declProcRef (kProcedure) args: (declArgs ...) (kOf) (kObject))))
//
// but no TryWalk* handler claimed `declProcRef`, and TryWalkAlias only accepts a
// direct `typeref` target, so every one of these fell through the dispatch and
// was never emitted. `TNotifyEvent`, `TMouseEvent`, `TKeyPressEvent`,
// `TThreadMethod` and `TGetStrProc` all returned ZERO rows while plain aliases in
// the SAME already-indexed file resolved -- so this is an emitter gap, not a
// grammar gap and not a coverage gap.
//
// It matters well beyond the RTL: EVERY VCL event property is typed with one of
// these, which is what made "go to definition" on `OnClick` impossible in
// ConvRulesEditor. Worse, because `query --name` is a SUBSTRING match, the
// absence did not read as empty -- the query returned unrelated locals called
// `ANotifyEvent`, so a consumer taking the first hit navigated somewhere wrong.
//
// Emitted as skTypeAlias (kind `type`), which is what a plain alias reports and
// what the reporter expected, carrying the WHOLE procedural signature as the
// target text so hover/context show `procedure(Sender: TObject) of object` rather
// than a bare name. A distinct symbol kind was considered and rejected: it would
// need a new kind string plus an update to every consumer's type-category logic,
// for nothing the signature text does not already convey.
function TryWalkProcType(const ADeclTypeNode: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string): Boolean;
var
  TypeWrapNode: TTSNode;
  RefNode     : TTSNode;
  NameNode    : TTSNode;
  TypeName    : string ;
  QName       : string ;
  Target      : string ;
begin
  Result:= False;
  TypeWrapNode:= ADeclTypeNode.ChildByField('type');
  if TypeWrapNode.IsNull then Exit;
  RefNode:= if TypeWrapNode.NodeType = 'declProcRef' then TypeWrapNode else FindNamedChildOfType(TypeWrapNode, 'declProcRef');
  if RefNode.IsNull then Exit;
  NameNode:= ADeclTypeNode.ChildByField('name');
  if NameNode.IsNull then Exit;
  var GenParams: string;
  SplitGenericName(GenericNameText(NameNode, AState.Source), TypeName, GenParams);
  if TypeName = '' then Exit;
  { A parameter list can wrap across lines; collapse runs of whitespace so the
    stored signature is one readable line, as TypeTextOf already does for fields. }
  Target:= CollapseWhitespace(NodeTextSansComments(RefNode, AState.Source));
  QName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + TypeName else TypeName;
  AState.Emit(skTypeAlias, TypeName, QName, AParentSymbolIdx, ADeclTypeNode, Target, '', '', False, False, '', '', True, GenParams);
  { Lane REFTYPE (2026-10-27): the SIGNATURE is a type use. This handler Exits
    the dispatch, so nothing else visits the declProcRef -- the parameter and
    result types of `TStoreOpener = reference to function(..): ISymbolStore`
    emitted no type_use, and uses-audit called DRagLint.Core.Interfaces movable
    to the implementation. Walk the children (args, result type) exactly as a
    method-impl header does; no other walker reaches them, so this cannot
    double-emit (run_reftype_refs.ps1 asserts one row per name). }
  for var ci:= 0 to RefNode.NamedChildCount - 1 do
    Walk(RefNode.NamedChild(ci), AState, AParentSymbolIdx, AParentQualifiedName);
  Result:= True;
end; // function

// `System.SysUtils        .EHeapException` -> `System.SysUtils.EHeapException`: the blanks a
// skipped $IFDEF arm leaves inside a qualified name. Any other text comes back as it is.
function WithoutBlanksAtDots(const AText: string): string;
begin
  Result:= AText;
  if not AText.Contains('.') then Exit;
  var Parts: TArray<string>:= AText.Split(['.']);
  for var I: Integer:= 0 to High(Parts) do Parts[I]:= Trim(Parts[I]);
  var Joined: string:= string.Join('.', Parts);
  if IsValidIdent(Joined, True) then Result:= Joined;
end; // function

// v11 (M1): simple type-reference alias `type X = SomeType;` -> emit skTypeAlias
// with the target type text in Signature, so ResolveTypeCategory can chase
// `type TMyFloat = Double;` to its intrinsic. ONLY a direct `typeref` target
// qualifies; sets/subranges/proc-types/classes/interfaces/enums are handled by
// the earlier TryWalk* dispatch (or left unemitted) and are skipped here.
function TryWalkAlias(const ADeclTypeNode: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string): Boolean;
var
  TypeWrapNode: TTSNode;
  RefNode     : TTSNode;
  NameNode    : TTSNode;
  TypeName    : string ;
  QName       : string ;
  Target      : string ;
  Her         : string ;
begin
  Result:= False;
  TypeWrapNode:= ADeclTypeNode.ChildByField('type');
  if TypeWrapNode.IsNull then Exit;
  RefNode:= if TypeWrapNode.NodeType = 'typeref' then TypeWrapNode else FindNamedChildOfType(TypeWrapNode, 'typeref');
  if RefNode.IsNull then Exit;
  NameNode:= ADeclTypeNode.ChildByField('name');
  if NameNode.IsNull then Exit;
  TypeName:= NodeText(NameNode, AState.Source);
  if TypeName = '' then Exit;
  Target:= WithoutBlanksAtDots(Trim(NodeText(RefNode, AState.Source)));
  QName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + TypeName else TypeName;
  { MEMBER C. Also carry the target into HERITAGE, so ResolveAncestry can build
    the ordinal-0 type_ancestors row that lets CallResolver climb from an
    alias-typed receiver to the real method. Measured before: `TAliased = TBase;
    X: TAliased; X.Ping` produced ZERO call edges, so find-callers on Ping
    omitted the site -- and absence reads as "nothing calls this", the dangerous
    answer.

    THE PARSER HALF ALONE DOES NOTHING, and the originating note is wrong to
    imply otherwise: ResolveAncestry's SOURCE select filtered
    kind IN ('class','interface'), so an alias's heritage was never split into
    rows. Both halves ship together (Storage.SQLite.pas, the same commit).

    SCOPE: a bare or a qualified name (2.9: `EMemoryError = System.SysUtils.EHeapException`,
    also with the unit name written per compiler in an $IFDEF). A generic
    instantiation (`TFoo = TBar<Integer>`) and a strong alias (`= type TBase`,
    which TryWalkStrongAlias claims before this) are left with empty heritage
    rather than guessed at: a wrong ancestor row is worse than none, it would
    bind calls to the wrong method silently. The signature still carries the
    full target text, so ResolveTypeCategory keeps chasing
    `type TMyFloat = Double;` exactly as before. }
  Her:= if IsValidIdent(Target, True) then Target else '';
  AState.Emit(skTypeAlias, TypeName, QName, AParentSymbolIdx, ADeclTypeNode, Target, '', Her);
  { W5-ext: the TARGET is a type USE. This handler Exits the dispatch, so nothing
    else visits the typeref -- `TTokList = TList<TTok>` emitted no ref for TList
    or TTok, and lint-all called System.Generics.Collections unused. One call,
    no other walker reaches this node, so it cannot double-emit
    (run_alias_rhs_refs.ps1 asserts exactly one row per target name). }
  EmitTypeUseReference(RefNode, AState);
  Result:= True;
end; // function

// v(post-merge, INBOX type-alias-shapes): LAST-CHANCE walker for a named type
// declaration that no earlier TryWalk* claimed. Emits skTypeAlias with the
// target's text, exactly as TryWalkAlias and TryWalkStrongAlias do.
//
// WHAT WAS MISSING. TryWalkAlias accepts ONLY a direct `typeref` target, and its
// own comment said the rest were "handled by the earlier TryWalk* dispatch (or
// left unemitted)". The parenthesis was carrying the whole truth: measured on a
// ten-declaration fixture, FOUR shapes produced NO declaration row at all --
//
//   TAliasStr = string;             a plain alias whose target is a KEYWORD
//   TRange    = 1..10;              subrange
//   TArr      = array[0..3] of Byte;
//   TSetOf    = set of Byte;
//
// -- while TAliasIdent = Integer, both `type X` strong forms and the enum all
// indexed fine. So `query --name TRange` answered "does not exist" about a type
// declared in the file it had just indexed. That is the SAME false-negative
// class as INBOX 2.10's case-sensitivity bug: a confident, indistinguishable
// "no such symbol".
//
// The plain/strong asymmetry is the tell, and it corrects a claim in
// TryWalkStrongAlias's header: `TStrongStr = type string` IS indexed while
// `TAliasStr = string` is NOT -- same target, differing only by the keyword.
// INBOX 2.11 closed the strong form of this hole because that was the shape the
// converter reported; nobody measured the plain one.
//
// SAFE BY CONSTRUCTION, the same argument TryWalkStrongAlias made: this runs
// LAST in the dispatch, so every shape another walker recognises has already
// Exit'ed. It can only ADD rows for declarations that currently produce none --
// it cannot alter or displace an existing one.
//
// Alias CHASING is unaffected in kind: ResolveTypeNameToClass's PickCandidate
// already accepts skTypeAlias and calls ParseFirstTypeToken on the signature.
// For `1..10` or `array[0..3] of Byte` that yields a token naming no symbol, the
// lookup misses and the chase Breaks -- the same dead end as today, reached one
// step later. For `TAliasStr = string` it is a strict improvement:
// ResolveTypeCategory can now chase it to its intrinsic, which it previously
// could not do at all.
const
  CLASSREF_PREFIX = 'class of ';

// E1: the class named by a whitespace-collapsed `class of X` type text when X
// is a BARE identifier, else ''. Bare only, the same v1 bound TryWalkAlias
// puts on alias heritage: ResolveAncestry's name lookup was never exercised on
// a qualified or generic target, and a wrong heritage becomes a wrong ancestor
// row. A dotted target still yields kind classref, with empty heritage.
function ClassRefTargetOf(const ATarget: string): string;
begin
  Result:= '';
  if not StartsText(CLASSREF_PREFIX, ATarget) then Exit;
  Result:= Trim(Copy(ATarget, Length(CLASSREF_PREFIX) + 1, MaxInt));
  if (Result = '') or not CharInSet(Result[1], ['A'..'Z', 'a'..'z', '_']) then Exit('');
  for var ci:= 2 to Length(Result) do
    if not CharInSet(Result[ci], ['A'..'Z', 'a'..'z', '0'..'9', '_']) then Exit('');
end; // function

function TryWalkOtherTypeDecl(const ADeclTypeNode: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string): Boolean;
var
  i           : Integer;
  Child       : TTSNode;
  TypeWrapNode: TTSNode;
  NameNode    : TTSNode;
  TypeName    : string ;
  QName       : string ;
  Target      : string ;
begin
  Result:= False;
  { Take the LAST `type:` wrapper, matching TryWalkStrongAlias. ChildByField
    returns the FIRST, which is what made the strong form blind (see its
    header); a last-chance walker must not reintroduce that bug. }
  TypeWrapNode:= Default(TTSNode);
  for i:= 0 to ADeclTypeNode.NamedChildCount - 1 do
  begin
    Child:= ADeclTypeNode.NamedChild(i);
    if Child.NodeType = 'type' then TypeWrapNode:= Child;
  end;
  if TypeWrapNode.IsNull then TypeWrapNode:= ADeclTypeNode.ChildByField('type');
  if TypeWrapNode.IsNull then Exit;
  NameNode:= ADeclTypeNode.ChildByField('name');
  if NameNode.IsNull then Exit;
  var GenParams: string;
  SplitGenericName(GenericNameText(NameNode, AState.Source), TypeName, GenParams);
  if TypeName = '' then Exit;
  Target:= CollapseWhitespace(NodeText(TypeWrapNode, AState.Source));
  if Target = '' then Exit;
  QName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + TypeName else TypeName;
  { E1 (1.25.0 extractor, spec 2026-10-26-extract-polymorphic-form-launches):
    `TFormClass = class of TForm` reaches THIS walker (no earlier one claims a
    class reference) and used to be emitted as a plain alias with no heritage,
    so nothing could tell a class-reference parameter from any other type
    without re-parsing the signature text. It is now kind 'classref' with the
    target class in HERITAGE, which ResolveAncestry turns into one ordinal-0
    type_ancestors row. Signature keeps the full 'class of X' text. }
  if StartsText(CLASSREF_PREFIX, Target) then
    AState.Emit(skClassRef, TypeName, QName, AParentSymbolIdx, ADeclTypeNode, Target, '', ClassRefTargetOf(Target), False, False, '', '', True, GenParams)
  else
    EmitInlineEnums(TypeWrapNode, AState, AState.Emit(skTypeAlias, TypeName, QName, AParentSymbolIdx, ADeclTypeNode, Target, '', '', False, False, '', '', True, GenParams), QName);
  Result:= True;
end; // function

// Text of a node's `type:` field (field/property/const type, or a proc's
// return type), whitespace-collapsed. Empty when there is no type child.
function TypeTextOf(const ANode: TTSNode; const ASource: TBytes): string;
var
  T        : TTSNode;
  i        : Integer;
  Raw      : string ;
  C        : Char   ;
  PrevSpace: Boolean;
begin
  Result:= '';
  T:= ANode.ChildByField('type');
  if T.IsNull then Exit;
  Raw:= NodeTextSansComments(T, ASource);
  { collapse runs of whitespace to single spaces so multi-line types read well }
  PrevSpace:= False;
  for i:= 1 to Length(Raw) do
  begin
    C:= Raw[i];
    if (C = #9) or (C = #10) or (C = #13) or (C = ' ') then
    begin
      if not PrevSpace then Result:= Result + ' ';
      PrevSpace:= True;
    end
    else
    begin
      Result:= Result + C;
      PrevSpace:= False;
    end;
  end;
  Result:= Trim(Result);
end; // function

// v0.42: whitespace-collapse any node text to a single readable line.
function CollapseWs(const ARaw: string): string;
var
  i        : Integer;
  C        : Char   ;
  PrevSpace: Boolean;
begin
  Result   := '';
  PrevSpace:= False;
  for i:= 1 to Length(ARaw) do
  begin
    C:= ARaw[i];
    if (C = #9) or (C = #10) or (C = #13) or (C = ' ') then
    begin
      if not PrevSpace then Result:= Result + ' ';
      PrevSpace:= True;
    end
    else
    begin
      Result:= Result + C;
      PrevSpace:= False;
    end;
  end;
  Result:= Trim(Result);
end; // function

{ v(2026-08-19): a const's TYPE and VALUE, for the slot the completion popup and
  the hover both read out of Signature. Until now a declConst emitted NOTHING
  there -- measured empty for all 106 consts in this repo's own index -- so the
  popup described `const MaxItems` with no hint of what it is or what it holds.

  WHY BOTH, rather than one or the other. Measured over 801 consts (drag-lint's
  own src, ORM3 CLIENT/COMMON, YADF) before choosing:

    typed           `Ratio: Double = 1.5`     24%   declared type, exact
    untyped literal `= 100` / `= 'abc'`       66%   type follows the literal
    untyped expr    `= A * 2` / `= Foo(x)`    10%   not inferable here

  Emitting only the type would leave that last 10% blank -- which is the very
  state being fixed. Emitting only the value would throw away the 24% that
  DECLARE a type. Carrying both costs nothing and is the only option with no
  blind spot: when the type is unknown the row still renders
  `const Derived = MaxItems * 2`, which is what the source says.

  THE ONE GENEROUS CALL, stated rather than buried: a single-character string
  constant is reported `string`, though Delphi will also take it where a Char is
  wanted. That is tolerable here precisely BECAUSE the value travels with it --
  a reader sees `string = ','` and can tell. It would not have been tolerable if
  the type were reported alone.

  Deliberately NOT evaluated: an expression is never folded to a value. Folding
  `MaxItems * 2` to `200` would make the index assert something the source does
  not say, and the constant it depends on can change in another file. }
{ Classifies a NUMERIC LITERAL's text. Shared so the plain-literal path and the
  signed-literal path in ConstSignatureOf cannot disagree about what a hex or an
  exponent literal is -- they were one branch until signed numbers were handled,
  and two copies would drift on the next edge case. }
function InferNumericType(const AText: string): string;
begin
  { A hex literal is an integer even though it can contain 'E'; test for the
    '$' prefix FIRST or $1E5 reads as an exponent and types as Extended. }
  if (AText <> '') and (AText[Low(string)] = '$') then Result:= 'Integer'
  else if (AText.Contains('.')) or (LowerCase(AText).Contains('e')) then Result:= 'Extended'
  else Result:= 'Integer';
end;

{ The value node of a constInline statement: the first child after `=` that is no comment; null without one. }
function InlineConstValueOf(const ANode: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var Seen: Boolean:= False;
  for var I: Integer:= 0 to ANode.ChildCount - 1 do
  begin
    var C: TTSNode:= ANode.Child(I);
    if C.NodeType = '=' then Seen:= True
    else if Seen and (C.NodeType <> 'comment') then Exit(C);
  end;
end;

function ConstSignatureOf(const ANode: TTSNode; const ASource: TBytes): string;
const
  { A value is a popup slot, not a source listing. A 200-entry array initializer
    would push the type off the row it belongs to. }
  MAX_VALUE_TEXT = 60;
var
  DeclType: string ;
  DefNode : TTSNode;
  ValNode : TTSNode;
  ValText : string ;
  Inferred: string ;
  i       : Integer;
begin
  Result  := '';
  DeclType:= TypeTextOf(ANode, ASource); { '' for an untyped const }

  { defaultValue is a grammar FIELD: `defaultValue: (defaultValue (kEq) <expr>)`.
    kEq is a NAMED node in this grammar -- four separate bugs in this file came
    from assuming keyword tokens are anonymous -- so the value is the first
    named child that is not it (and not a comment extra, which a trailing //  after
    the =  makes the FIRST child), not simply child 0. }
  ValNode:= Default(TTSNode);
  DefNode:= ANode.ChildByField('defaultValue');
  if not DefNode.IsNull then
    for i:= 0 to DefNode.NamedChildCount - 1 do
      if (DefNode.NamedChild(i).NodeType <> 'kEq') and (DefNode.NamedChild(i).NodeType <> 'comment') then
      begin
        ValNode:= DefNode.NamedChild(i);
        Break;
      end;
  { An inline constant has no defaultValue node: its value is the child after the `=`. }
  if ANode.NodeType = 'constInline' then ValNode:= InlineConstValueOf(ANode);

  if not ValNode.IsNull then
  begin
    ValText:= CollapseWs(NodeTextSansComments(ValNode, ASource));
    if Length(ValText) > MAX_VALUE_TEXT then ValText:= Copy(ValText, 1, MAX_VALUE_TEXT) + '...';

    { Infer only from a literal, where the node type IS the answer. Anything
      built out of an expression (exprBinary, exprCall, a bare identifier) is
      left untyped on purpose -- with ONE exception, a signed number, below. }
    Inferred:= '';
    if ValNode.NodeType = 'literalNumber' then Inferred:= InferNumericType(ValText)
    else if ValNode.NodeType = 'exprUnary' then
    begin
      { A SIGNED NUMBER IS STILL A NUMBER. `X = -1` may parse as a literalNumber
        with the sign folded in, but `X = - 1` -- a space after the sign, which
        is what ORM3's iFOLDERS.PAS literally contains -- parses as exprUnary,
        and the whole declaration was left untyped. Integer is not a guess there;
        it is the only thing it can be.

        NARROW ON PURPOSE. Only + and - over a NUMERIC LITERAL qualify. `not X`
        is Boolean, `@X` is a Pointer and `X^` is a dereference -- each is a
        different inference with its own rules, and lumping them in here would
        be inventing types rather than reading them. The operator is matched on
        its TEXT rather than a token node name so this does not depend on which
        of kMinus/kSub the grammar happens to call it.

        The operand's OWN text is what gets classified, never ValText: ValText
        is '- 1', whose first character is not '$', so the hex test below would
        misfire on `= - $1E5`. }
      var OpNode : TTSNode:= ValNode.ChildByField('operator');
      var ArgNode: TTSNode:= ValNode.ChildByField('operand' );
      if (not OpNode.IsNull) and (not ArgNode.IsNull) and (ArgNode.NodeType = 'literalNumber') then
      begin
        var OpText: string:= Trim(NodeText(OpNode, ASource));
        if (OpText = '-') or (OpText = '+') then
          Inferred:= InferNumericType(CollapseWs(NodeText(ArgNode, ASource)));
      end;
    end
    else if ValNode.NodeType = 'literalString' then Inferred:= 'string'
    else if (ValNode.NodeType = 'kTrue') or (ValNode.NodeType = 'kFalse') then Inferred:= 'Boolean'
    else if ValNode.NodeType = 'kNil' then Inferred:= 'Pointer';
  end
  else
  begin
    ValText := '';
    Inferred:= '';
  end;

  { The DECLARED type always wins over the inferred one -- it is the source's
    own word, and for `Scaled: Double = 2.5` the literal would have said
    Extended, which is a different type. }
  Result:= if DeclType <> '' then DeclType else Inferred;

  if ValText <> '' then
    Result:= if Result <> '' then Result + ' = ' + ValText else '= ' + ValText;
end; // function

// v0.42: full Pascal signature for a declProc node = the parameter list
// (declArgs, including its parentheses) plus the return type, so hover and
// completion can show "(const A: Integer; B: string): Boolean" rather than
// just the return type. Paramless procedures yield ''; paramless functions
// yield ': <ReturnType>'. Whitespace is collapsed so multi-line param lists
// read on one line.
function ProcSignatureOf(const ANode: TTSNode; const ASource: TBytes): string;
var
  ArgsNode: TTSNode;
  ArgsText: string ;
  RetType : string ;
begin
  ArgsText:= '';
  ArgsNode:= ANode.ChildByField('args');
  if not ArgsNode.IsNull then ArgsText:= CollapseWs(NodeTextSansComments(ArgsNode, ASource));
  RetType:= TypeTextOf(ANode, ASource);
  if RetType <> '' then
  begin
    Result:= if ArgsText <> '' then ArgsText + ': ' + RetType else ': ' + RetType;
  end
  else Result:= ArgsText;
end; // function

// v12 (M1): a declProc is virtually dispatched if it carries a virtual/dynamic/
// override directive -- exposed as `attribute: (procAttribute (kVirtual|kDynamic|
// kOverride))` children of the declProc node.
function ProcIsVirtual(const ANode: TTSNode): Boolean;
var
  i, j : Integer;
  Attr : TTSNode;
  K    : string ;
begin
  Result:= False;
  for i:= 0 to ANode.NamedChildCount - 1 do
  begin
    Attr:= ANode.NamedChild(i);
    if Attr.NodeType <> 'procAttribute' then Continue;
    for j:= 0 to Attr.NamedChildCount - 1 do
    begin
      K:= Attr.NamedChild(j).NodeType;
      if (K = 'kVirtual') or (K = 'kDynamic') or (K = 'kOverride') then Exit(True);
    end;
  end;
end; // function

// v22 (PLAN-routine-directives-in-index.md): EVERY routine directive, canonical
// lowercase, in DECLARATION ORDER, space-joined; '' when the routine carries
// none. This generalises the walk ProcIsVirtual already does.
//
// GRAMMAR FACTS, MEASURED with tools\dumpnode over a 24-routine fixture
// (2026-09-09) rather than assumed:
//   * each directive is its OWN procAttribute node -- `virtual; abstract;` is
//     TWO nodes, not one node with two keyword children. So the outer loop
//     appends at most one token per node, and order falls out of child order.
//   * the keyword is ALWAYS the FIRST NAMED CHILD, spelled k<Directive> in
//     PascalCase. 28 procAttribute nodes across 22 distinct kinds, zero
//     exceptions. Strip the leading 'k', lowercase, done.
//   * `external` is NOT a procAttribute at all: it is a sibling procExternal
//     node whose child[0] is kExternal. Missing that is how `external` would
//     silently never appear.
//   * payloads seen: kDeprecated(literalString), kMessage(literalNumber). Only
//     the BARE keyword is stored here -- the deprecation message stays on
//     DetectDeprecated's regex, and `message` stays mirrored into modifiers.
//
// An UNKNOWN k* kind passes through the same rule rather than being dropped, so
// a grammar that later exposes `forward` or `delayed` as a procAttribute starts
// recording it without a code change. Nothing is silently discarded.
function ProcDirectivesOf(const ANode: TTSNode): string;
var
  i    : Integer;
  Child: TTSNode;
  Kind : string ;
  Sb   : TStringBuilder;

  procedure AppendToken(const AToken: string);
  begin
    if AToken = '' then Exit;
    if Sb.Length > 0 then Sb.Append(' ');
    Sb.Append(AToken);
  end;

begin
  Sb:= TStringBuilder.Create;
  try
    for i:= 0 to ANode.NamedChildCount - 1 do
    begin
      Child:= ANode.NamedChild(i);
      if Child.NodeType = 'procAttribute' then
      begin
        if Child.NamedChildCount = 0 then Continue;
        Kind:= Child.NamedChild(0).NodeType;
        { The 'k' prefix is the grammar's marker for a keyword node. Guard it
          rather than blindly Copy(2, ...): a payload node reaching child 0
          would otherwise contribute a mangled token like 'iteralString'. }
        if (Length(Kind) > 1) and (Kind[1] = 'k') then
          AppendToken(LowerCase(Copy(Kind, 2, MaxInt)));
      end
      else if Child.NodeType = 'procExternal' then
        AppendToken('external');
    end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end; // function

// A `message`/`resident` handler -- `procedure WMSize(var M: TWMSize); message
// WM_SIZE;` -- is dispatched by the VCL through the message table, never called
// by name. Recorded in Modifiers so consumers can tell it apart from ordinary
// dead code (unused-private-member reported every one of them as unreferenced,
// which is their normal state, not a defect). Same `procAttribute` shape as
// ProcIsVirtual above.
function ProcIsMessageHandler(const ANode: TTSNode): Boolean;
var
  i, j : Integer;
  Attr : TTSNode;
begin
  Result:= False;
  for i:= 0 to ANode.NamedChildCount - 1 do
  begin
    Attr:= ANode.NamedChild(i);
    if Attr.NodeType <> 'procAttribute' then Continue;
    for j:= 0 to Attr.NamedChildCount - 1 do
      if Attr.NamedChild(j).NodeType = 'kMessage' then Exit(True);
  end;
end; // function

// v14 (D5, Task 2): emit each formal parameter of a routine as an skParam
// symbol carrying its declared type, parented to the routine. Enables Task 5
// to type a call-site receiver that is a parameter (AFoo.M where AFoo: TFoo).
//
// Grammar shape (discovered by dumping the S-expression of the 'args' field):
//   (declArgs
//     (declArg name: (identifier) name: (identifier)                 // grouped A, B
//              type: (type (typeref (identifier))))                  //   share one type
//     (declArg (kConst) name: (identifier) type: (type ...))         // const/var/out
//     (declArg (kVar) name: (identifier)))                           // untyped -> no type
// So one declArg may carry MULTIPLE name: identifiers (grouped params) that
// share a single type: field; const/var/out appear as leading token children
// (kConst/kVar/kOut), NOT inside the type field; an untyped param (var E) has
// no type: field at all. TypeTextOf reads the type: field and collapses
// whitespace -- it therefore excludes the modifier tokens automatically and
// returns '' for an untyped param.
//
// AParentQualifiedName is the routine's own qualified name (e.g.
// 'params.TThing.Handle'); ARoutineIdx is the routine symbol's index in
// AState.Symbols (its parent).
{ 1.56 EXT-A1 (B8): the passing mode of one declArg, as a PARAM_MODE_* value. The mode keyword is
  a direct named child (kConst / kVar / kOut / kConstref); `[Ref] const X` and `const [Ref] X`
  carry the attribute as an rttiAttributes child and read as PARAM_MODE_CONSTREF. A `[Ref]`
  with no `const` stays by value: the attribute alone does not name a mode. }
function ParamModeOf(const ADeclArg: TTSNode; const ASource: TBytes): string;
const
  REF_ATTRIBUTE = '[ref]';
var
  I     : Integer;
  Child : TTSNode;
  Kind  : string ;
  HasRef: Boolean;
begin
  Result:= PARAM_MODE_VALUE;
  HasRef:= False;
  for I:= 0 to ADeclArg.NamedChildCount - 1 do
  begin
    Child:= ADeclArg.NamedChild(I);
    Kind := Child.NodeType;
    if Kind = 'kConst' then Result:= PARAM_MODE_CONST
    else if Kind = 'kVar' then Result:= PARAM_MODE_VAR
    else if Kind = 'kOut' then Result:= PARAM_MODE_OUT
    else if Kind = 'kConstref' then Result:= PARAM_MODE_CONSTREF
    else if Kind = 'rttiAttributes' then
      HasRef:= HasRef or SameText(StringReplace(NodeText(Child, ASource), ' ', '', [rfReplaceAll]), REF_ATTRIBUTE);
  end;
  if HasRef and (Result = PARAM_MODE_CONST) then Result:= PARAM_MODE_CONSTREF;
end;

procedure EmitRoutineParams(const ARoutineNode: TTSNode; const AState: TWalkState; ARoutineIdx: Integer; const ARoutineQualifiedName: string);
var
  ArgsNode : TTSNode;
  DeclArg  : TTSNode;
  Child    : TTSNode;
  TypeText : string ;
  ParamName: string ;
  ParamQN  : string ;
  ParamMode: string ;
  ParamPos : Integer;
  i, j     : Integer;
begin
  if ARoutineIdx < 0 then Exit;
  ArgsNode:= ARoutineNode.ChildByField('args');
  if ArgsNode.IsNull then Exit;
  ParamPos:= 0;
  for i:= 0 to ArgsNode.NamedChildCount - 1 do
  begin
    DeclArg:= ArgsNode.NamedChild(i);
    if DeclArg.NodeType <> 'declArg' then Continue;
    ParamMode:= ParamModeOf(DeclArg, AState.Source);
    // One shared type for every name in this declArg (grouped params). Empty
    // when the param is untyped (e.g. an untyped 'var').
    TypeText:= TypeTextOf(DeclArg, AState.Source);
    // Emit one skParam per direct 'identifier' child (the param names). The
    // modifier tokens are kConst/kVar/kOut and the type lives nested under a
    // 'type' child, so only the param-name identifiers match here.
    for j:= 0 to DeclArg.NamedChildCount - 1 do
    begin
      Child:= DeclArg.NamedChild(j);
      if Child.NodeType <> 'identifier' then Continue;
      ParamName:= NodeText(Child, AState.Source);
      if ParamName = '' then Continue;
      ParamQN:= if ARoutineQualifiedName <> '' then ARoutineQualifiedName + '.' + ParamName else ParamName;
      // Range = the param-name identifier; parent = the routine; Signature =
      // the declared type text (empty when untyped).
      { 1.56 EXT-A1 (B8): every parameter gets its mode and 0-based declared position. }
      AState.AddExtra(AState.Emit(skParam, ParamName, ParamQN, ARoutineIdx, Child, TypeText), NORETURN_NONE, 0, False, ParamMode, ParamPos);
      Inc(ParamPos);
    end;
  end;
end; // procedure

// v23: LastTopLevelSegment and StripGenericSegments (the header-name helpers
// WalkDeclProc and the impl-range stamp use) live in DRagLint.Core.Model since
// the query side needs the same per-segment strip -- SetRoutineImplRange /
// FindRoutineSymbolIndex compare the DOTTED name against QualifiedName (exact
// or suffix) and its last segment against Name; both are bare since the
// declarations emit bare names, so the header must be too.

{ v(PHASE C): returns the index of the routine symbol it emitted, or -1 when it
  emitted nothing (no name node / empty name). Callers that only want the side
  effect may still invoke it as a statement -- the three pre-existing call sites
  do. The result exists for NESTED routines: a nested routine's own children must
  be parented to IT, not to the enclosing class/unit, and that needs its index. }
{ Interface report D2 (1.40): a delegating property `property Job: IJob read
  FJob implements IJob, IOther;` records the directive 'implements IJob,IOther'
  (the token, one space, the names as written, comma-joined, whitespace
  dropped); '' for every other property. The grammar puts the names as the
  expressions after kImplements up to the next keyword child or `;`.
  DispatchResolver turns it into `delegates` edges. Pinned by
  tests\callresolve\DLTester DLT.CR.ImplementsDelegation. }
function PropImplementsDirective(const ANode: TTSNode; const ASource: TBytes): string;
var
  i    : Integer;
  Child: TTSNode;
  Names: string;
  Seen : Boolean;
begin
  Result:= '';
  if ANode.ChildByField('implements').IsNull then Exit;
  Names:= '';
  Seen := False;
  for i:= 0 to ANode.ChildCount - 1 do
  begin
    Child:= ANode.Child(i);
    if not Seen then
    begin
      Seen:= Child.NodeType = 'kImplements';
      Continue;
    end;
    if (Child.NodeType = ';') or Child.NodeType.StartsWith('k') then Break;
    if Child.NodeType = ',' then Continue;
    var N:= StringReplace(StringReplace(StringReplace(NodeText(Child, ASource), ' ', '', [rfReplaceAll]), #13, '', [rfReplaceAll]), #10, '', [rfReplaceAll]);
    if N = '' then Continue;
    Names:= if Names = '' then N else Names + ',' + N;
  end;
  if Names <> '' then Result:= IMPLEMENTS_DIRECTIVE + ' ' + Names;
end;

{ E-RENAME-RESIDUE (1.47): an indexed property `property Items[I: Integer]: T ...;`
  records 'indexed', the default one (`...; default;`) 'indexed default'; '' for
  every other property. The `default` of an array property is a procAttribute
  after the `;` (ProcDirectivesOf reads it); `default <value>` of a scalar one is
  the defaultValue field and is not this. The resolver types `A.Items[0]` and
  `A[0]` from it. Pinned by tests\autotest\run_rename_residue.ps1. }
function PropIndexDirectives(const ANode: TTSNode): string;
begin
  Result:= '';
  if ANode.ChildByField('args').IsNull then Exit;
  Result:= PROPERTY_INDEXED_DIRECTIVE;
  if ContainsText(' ' + ProcDirectivesOf(ANode) + ' ', ' ' + PROPERTY_DEFAULT_DIRECTIVE + ' ') then
    Result:= Result + ' ' + PROPERTY_DEFAULT_DIRECTIVE;
end;

function WalkDeclProc(const ANode: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string; AAsMethod: Boolean): Integer;
var
  NameNode : TTSNode    ;
  FirstTok : TTSNode    ;
  MethName : string     ;
  QName    : string     ;
  Modifiers: string     ;
  Kind     : TSymbolKind;
  RoutineIdx: Integer   ;
  IsClassRoutine: Boolean;
begin
  Result:= -1;   { emitted nothing, unless we reach the Emit below }
  NameNode:= ANode.ChildByField('name');
  if NameNode.IsNull then Exit;
  var RawName: string:= GenericNameText(NameNode, AState.Source);
  // A free implementation header is 'TFoo.DoBar' or 'TFoo<T>.DoBar<U>'. Take the
  // LAST dotted segment at depth 0 first, THEN split that segment's own list
  // (v23: a generic method is emitted under its BARE name + GenericParams).
  var Seg: string:= LastTopLevelSegment(RawName);
  var GenParams: string;
  SplitGenericName(Seg, MethName, GenParams);
  if MethName = '' then Exit;
  { METHRES-DISPATCH (1.40): a METHOD-RESOLUTION CLAUSE inside a class,
    `procedure IJob.Execute = RunJob;`, parses as a declProc whose name is
    dotted and whose `assign` field holds `= RunJob`. It declares NO member: it
    routes the interface method to RunJob. Taking the last segment emitted a
    phantom TJob.Execute that a by-name dispatch join then matched. The clause
    row keeps the dotted name (`IJob.Execute`), carries `= RunJob` as its
    signature and the directive `resolution`; DispatchResolver reads those.
    Pinned by tests\callresolve\DLTester DLT.CR.MethodResolutionDispatch. }
  var ResAssign:= ANode.ChildByField('assign');
  var IsResolution:= AAsMethod and (not ResAssign.IsNull) and (Seg <> RawName);
  if IsResolution then
  begin
    MethName := StringReplace(StringReplace(StringReplace(RawName, ' ', '', [rfReplaceAll]), #13, '', [rfReplaceAll]), #10, '', [rfReplaceAll]);
    GenParams:= '';
  end;
  { v1.7: A CLASS MEMBER'S KIND WAS ALWAYS skMethod. The kConstructor /
    kDestructor token was inspected only for FREE routines, so every
    constructor and destructor declared inside a class -- which is to say
    essentially all of them -- was stored as a plain method.

    Measured on library-Win64 before the fix: of 18,630 symbols named `Create`,
    18,616 said `method` and 2 said `constructor`, and those 2 were unit-level.
    `destructor` did not occur at all. The IDE's own Help Insight calls these
    constructors and colours them as keywords; hover said `method` in plain
    text, and it was faithfully rendering a wrong stored fact.

    CLASS PROCEDURES AND FUNCTIONS DELIBERATELY STAY skMethod. Rules, queries
    and the structure view across the product test class members for skMethod;
    splitting those into skProcedure/skFunction is a far wider change with no
    reported symptom behind it. Only the two genuinely missing kinds are added. }
  { 1.40 (CLASSCTOR-KIND): a class routine's FIRST child is the `class`
    keyword, and the kind token follows it. Reading Child(0) alone stored every
    `class constructor` / `class destructor` as a plain method, with nothing
    to tell it from `procedure Create`. Step over kClass, and say so in
    IsClassMethod (set on the emitted row below). }
  { 1.65 EXT-CTOR: an attribute list (`[Inject]`, `[Test]`) is child 0 of the declProc, before
    `class` and the kind token. Reading Child(0) as the kind stored every attributed constructor as
    a method and every attributed class routine without IsClassMethod. Step over the leading
    rttiAttributes children first. The symbol's range (start_line) still starts at the attribute
    list: doc-comment attribution and the attributes table read that span. Guard:
    DLTester DLT.T3s9.V165ExtCtor N1-N5. }
  Kind:= skProcedure;
  IsClassRoutine:= False;
  var TokIdx:= 0;
  while (TokIdx < ANode.ChildCount) and (ANode.Child(TokIdx).NodeType = 'rttiAttributes') do Inc(TokIdx);
  if TokIdx < ANode.ChildCount then
  begin
    FirstTok:= ANode.Child(TokIdx);
    if (FirstTok.NodeType = 'kClass') and (ANode.ChildCount > TokIdx + 1) then
    begin
      IsClassRoutine:= True;
      FirstTok:= ANode.Child(TokIdx + 1);
    end;
    if FirstTok.NodeType      = 'kFunction'    then Kind:= skFunction
    else if FirstTok.NodeType = 'kConstructor' then Kind:= skConstructor
    else if FirstTok.NodeType = 'kDestructor'  then Kind:= skDestructor;
  end;
  if AAsMethod and (Kind not in [skConstructor, skDestructor]) then Kind:= skMethod;
  QName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + MethName else MethName;
  { Methods carry their class visibility (UML glyphs); free procs do not. }
  Modifiers:= if AAsMethod then AState.CurrentVisibility else '';
  { Record the message directive alongside the visibility so dead-code rules can
    exempt VCL-dispatched handlers (see ProcIsMessageHandler). }
  if ProcIsMessageHandler(ANode) then
    Modifiers:= Trim(Modifiers + ' message');
  { v0.42: Signature = full parameter list + return type (Code-Insight style),
    e.g. '(const A: Integer): Boolean'. Was return-type-only before. }
  { v22: directives are collected for FREE routines too, not only methods --
    `external`, `stdcall`, `inline`, `deprecated` and `varargs` are all
    overwhelmingly free-routine directives, and an is_virtual-shaped
    `AAsMethod and ...` gate here would have silently excluded every one of
    them. AAsMethod still gates is_virtual, whose v12 meaning is unchanged. }
  if IsResolution then
  begin
    var ResTarget:= Trim(NodeText(ResAssign, AState.Source));
    if ResTarget.StartsWith('=') then ResTarget:= Trim(Copy(ResTarget, 2, MaxInt));
    RoutineIdx:= AState.Emit(Kind, MethName, QName, AParentSymbolIdx, ANode, '= ' + ResTarget, Modifiers, '', False,
                             False, '', Trim(ProcDirectivesOf(ANode) + ' ' + RESOLUTION_DIRECTIVE), AState.CurrentVisExplicit, '');
    Exit(RoutineIdx);
  end;
  RoutineIdx:= AState.Emit(Kind, MethName, QName, AParentSymbolIdx, ANode, ProcSignatureOf(ANode, AState.Source), Modifiers, '', AAsMethod and ProcIsVirtual(ANode),
                           False, '', ProcDirectivesOf(ANode), (not AAsMethod) or AState.CurrentVisExplicit, GenParams);
  if IsClassRoutine then
  begin
    var ClassSym: TSymbol:= AState.Symbols[RoutineIdx];
    ClassSym.IsClassMethod:= True;
    AState.Symbols[RoutineIdx]:= ClassSym;
  end;
  Result:= RoutineIdx;
  // v14 (D5, Task 2): emit each formal parameter as an skParam symbol parented
  // to this routine (RoutineIdx). Nested procs never reach WalkDeclProc (their
  // defProc is skipped at RoutineDepth > 0), so their params cannot leak here.
  EmitRoutineParams(ANode, AState, RoutineIdx, QName);
end; // procedure

{ v0.48: does the in-memory symbol list already hold a free routine (proc/func) by
  this name? Used to dedup an implementation-only free routine against a prior
  interface or forward declaration so we never emit a duplicate symbol.
  150 Y3: only a declaration still WAITING for its body counts (ImplStartLine = 0).
  A same-name routine that already has a body is not this body's declaration: an
  implementation-only overload twin (every overload pair in a .dpr) or an earlier
  NESTED routine of that name. Name-only matching collapsed both into one symbol,
  so redundant-cast's HasOverloads saw no overload (DLTester DLT.T4cs4.RedcastDpr). }
function FreeRoutineSymbolExists(const AState: TWalkState; const AName: string): Boolean;
var
  Cands: TList<Integer>;
begin
  Result:= False;
  Cands := AState.RoutineCandidates(AName); { 1.63 F3: same-leaf routines only (existence: order free) }
  if Cands = nil then Exit;
  for var LItem in Cands do
    if (AState.Symbols.List[LItem].Kind in [skProcedure, skFunction]) and (AState.Symbols.List[LItem].ImplStartLine = 0) then Exit(True);
end;

{ v9: stamp a routine's implementation body span onto its symbol so "which routine
  contains line N" / context bundles don't need a text-scan. The defProc name is
  'TClass.Method' or 'Foo'; the decl symbol is unit-qualified ('Unit.TClass.Method'),
  so match on the leaf name + a qualified-name suffix. Sets the first not-yet-
  stamped match (overloads in source order).
  v(ADP1 Bug B): name-only matching mis-attaches OVERLOADED methods when the impl
  bodies are ordered differently than the decls -- the scan just grabs whichever
  unstamped same-name candidate it meets first, with no regard for which impl
  actually belongs to which decl, so a wrong body (and its mined <returns>) can
  land on the wrong overload. ASignature (built by the SAME ProcSignatureOf that
  produced the decl's stored Signature) disambiguates: PREFER an unstamped
  candidate whose Name AND Signature both match; FALL BACK to today's exact
  name-only "first unstamped, downto 0" behavior when no signature match exists
  (ASignature = '', a signature-extraction edge case, or a non-overloaded /
  impl-only free routine) -- so the fix is never worse than before. There cannot
  be two unstamped decls sharing both name and signature (that would be a
  duplicate-overload compile error), so a signature match is always unique. }
{ #37 (2026-10-08): the overload a body belongs to, by parameter SHAPE. An
  implementation header may leave out the default values the declaration gives
  (Delphi only allows them once) and may wrap its parameters differently, so
  its signature text differs from the declaration's and the exact comparison in
  SetRoutineImplRange never matched -- every such overload pair fell back to
  name order, which swaps them (UConfig.SaveResult on ProjectA: the TConfig overload
  carried the TStringList body). The key keeps what tells overloads apart --
  one 'modifier type' entry per parameter, in order, plus the return type --
  and drops what may differ between the two headers: names, grouping, default
  values, spacing, case. A quote, a parenthesis or a bracket is skipped as a
  unit, so a default like 'a;b' or [1, 2] cannot split a parameter. }
function ParamShapeKey(const ASignature: string): string;

  // Index of the first AChar at nesting depth 0 and outside a quoted string
  // in AText, or 0 when there is none.
  function TopLevelPos(const AText: string; AChar: Char): Integer;
  var
    i, Depth: Integer;
    InQuote : Boolean;
  begin
    Result := 0;
    Depth  := 0;
    InQuote:= False;
    for i:= 1 to Length(AText) do
    begin
      if AText[i] = '''' then InQuote:= not InQuote
      else if InQuote then Continue
      else if CharInSet(AText[i], ['(', '[']) then Inc(Depth)
      else if CharInSet(AText[i], [')', ']']) then Dec(Depth)
      else if (Depth = 0) and (AText[i] = AChar) then Exit(i);
    end;
  end;

var
  Args, Rest, Segment, NamesPart, TypePart, Modifier, FirstWord: string;
  CloseAt, Cut, Depth, i, NameCount: Integer;
  InQuote: Boolean;
begin
  Result:= '';
  Args  := '';
  Rest  := Trim(ASignature);
  if (Rest <> '') and (Rest[1] = '(') then
  begin
    // The matching ')' of the opening '(' ends the parameter list.
    CloseAt:= 0;
    Depth  := 0;
    InQuote:= False;
    for i:= 1 to Length(Rest) do
    begin
      if Rest[i] = '''' then InQuote:= not InQuote
      else if InQuote then Continue
      else if CharInSet(Rest[i], ['(', '[']) then Inc(Depth)
      else if CharInSet(Rest[i], [')', ']']) then
      begin
        Dec(Depth);
        if Depth = 0 then
        begin
          CloseAt:= i;
          Break;
        end;
      end;
    end;
    if CloseAt = 0 then Exit; // unbalanced: no key, the caller falls back
    Args:= Copy(Rest, 2, CloseAt - 2);
    Rest:= Trim(Copy(Rest, CloseAt + 1, MaxInt));
  end;
  while Args <> '' do
  begin
    Cut:= TopLevelPos(Args, ';');
    if Cut = 0 then Cut:= Length(Args) + 1;
    Segment:= Trim(Copy(Args, 1, Cut - 1));
    Args   := Copy(Args, Cut + 1, MaxInt);
    if Segment = '' then Continue;
    Cut:= TopLevelPos(Segment, ':');
    if Cut = 0 then
    begin
      NamesPart:= Segment; // an untyped parameter (var X)
      TypePart := '';
    end
    else
    begin
      NamesPart:= Trim(Copy(Segment, 1, Cut - 1));
      TypePart := Copy(Segment, Cut + 1, MaxInt);
      Cut:= TopLevelPos(TypePart, '=');
      if Cut > 0 then TypePart:= Copy(TypePart, 1, Cut - 1);
      TypePart:= LowerCase(Trim(TypePart));
    end;
    Modifier:= '';
    Cut     := Pos(' ', NamesPart);
    if Cut > 0 then
    begin
      FirstWord:= LowerCase(Copy(NamesPart, 1, Cut - 1));
      if (FirstWord = 'const') or (FirstWord = 'var') or (FirstWord = 'out') or (FirstWord = 'constref') then
        Modifier:= FirstWord;
    end;
    NameCount:= 1;
    for i:= 1 to Length(NamesPart) do
      if NamesPart[i] = ',' then Inc(NameCount);
    for i:= 1 to NameCount do
      Result:= Result + Modifier + ' ' + TypePart + ';';
  end;
  Result:= Result + '|' + LowerCase(Rest);
end; // function

{ v151 INC: True when a routine declaration named ADottedName (as SetRoutineImplRange
  matches it: same last segment, qualified name equal or ending in '.' + the name) still
  waits for its body. False means a body here would have no symbol. }
function PendingRoutineDeclExists(const AState: TWalkState; const ADottedName: string): Boolean;
var
  LastSeg: string;
begin
  Result := False;
  LastSeg:= Copy(ADottedName, LastDelimiter('.', ADottedName) + 1, MaxInt);
  var Cands:= AState.RoutineCandidates(LastSeg); { 1.63 F3: same-leaf routines only (existence: order free) }
  if Cands = nil then Exit;
  for var LItem in Cands do
  begin
    var Sym:= AState.Symbols[LItem];
    if (Sym.Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor]) and (Sym.ImplStartLine = 0)
       and SameText(Sym.Name, LastSeg)
       and (SameText(Sym.QualifiedName, ADottedName) or Sym.QualifiedName.EndsWith('.' + ADottedName, True)) then Exit(True);
  end;
end;

{ The number of names in a type parameter list, brackets stripped: 'T: class' 1, 'K, V' 2, 'K; V: class, constructor' 2. }
function GenericParamCount(const AParams: string): Integer;
var
  InConstraint: Boolean;
begin
  Result:= Ord(Trim(AParams) <> '');
  InConstraint:= False;
  for var C: Char in AParams do
    case C of
      ':': InConstraint:= True;
      ';':
        begin
          InConstraint:= False;
          Inc(Result);
        end;
      ',': if not InConstraint then Inc(Result);
    end;
end;

{ 2.9 W3-3: True when the segments of an implementation header, as written ('TBox<K, V>.Put'), have the numbers of type
  parameters that ASym and its owners declare: TBox and TBox<T> are two types with one bare name. }
function SameTypeParamCounts(const AState: TWalkState; const ASym: TSymbol; const AWritten: string): Boolean;
var
  Sym  : TSymbol;
  Bare : string ;
  Given: string ;
begin
  Sym:= ASym;
  var Header: string:= '.' + AWritten; { every segment follows a dot }
  var Stop: Integer:= Length(Header);
  var Depth: Integer:= 0;
  for var P: Integer:= Length(Header) downto 1 do
  begin
    if Header[P] = '>' then Inc(Depth)
    else if Header[P] = '<' then Dec(Depth)
    else if (Header[P] = '.') and (Depth = 0) then
    begin
      SplitGenericName(Copy(Header, P + 1, Stop - P), Bare, Given);
      if GenericParamCount(Given) <> GenericParamCount(Sym.GenericParams) then Exit(False);
      if (Sym.ParentId < 0) or (Sym.ParentId >= AState.Symbols.Count) then Exit(True);
      Sym := AState.Symbols[Sym.ParentId];
      Stop:= P - 1;
    end;
  end;
  Result:= True;
end;

{ 1.52 EXTP: AIsClass = the implementation header starts with `class`. A declaration of the same
  class-ness is preferred over the name order: `class constructor Create;` and
  `constructor Create(pA: Integer)` (or `class destructor Destroy` and `destructor Destroy; override`)
  share a name, and the empty / equal signature sent the class constructor's body to the instance
  constructor and back (impl ranges swapped, locals parented to the wrong routine). Only when no
  candidate of that class-ness waits does the old name-order match run. Guard: DLTester DLT.T4bs5.ExtpRefs C1. }
procedure SetRoutineImplRange(const AState: TWalkState; const AName: string; AStartLine, AEndLine: Integer; const ASignature: string; AIsClass: Boolean;
  const AWritten: string);
var
  i          : Integer;
  Sym        : TSymbol;
  LastSeg    : string ;
  ShapeKey   : string ;
  ShapeIdx   : Integer;
  FallbackIdx: Integer;
  SameClass  : Boolean;
  SameParams : Boolean; { a waiting declaration has the header's numbers of type parameters }
  Cands      : TList<Integer>;
  c          : Integer;

  { A routine declaration named AName (same last segment, qualified name equal or ending in '.' + AName)
    that still waits for its body. }
  function Waiting(const ASym: TSymbol): Boolean;
  begin
    Result:= (ASym.Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor]) and (ASym.ImplStartLine = 0)
      and SameText(ASym.Name, LastSeg);
    if Result then Result:= SameText(ASym.QualifiedName, AName) or ASym.QualifiedName.EndsWith('.' + AName, True);
    { METHBODY23 (2.3): an undotted body (`procedure Unhook;`) is a free routine's. The suffix match also
      took a same-name METHOD ('U.THooks.Unhook' ends in '.Unhook'), so the method got the free body's range
      and its own `THooks.Unhook` body none (EurekaLog EHook). Guard: DLTester area v230methbody. }
    if Result and not AName.Contains('.') then Result:= ASym.Kind in [skProcedure, skFunction];
  end;

begin
  if AName = '' then Exit;
  LastSeg:= AName;
  if LastSeg.Contains('.') then LastSeg:= Copy(LastSeg, LastDelimiter('.', LastSeg) + 1, MaxInt);
  ShapeKey   := '';
  if ASignature <> '' then ShapeKey:= ParamShapeKey(ASignature);
  ShapeIdx   := -1;
  FallbackIdx:= -1;
  SameClass  := False;
  SameParams := False;
  { 1.63 F3: only the same-leaf routines can pass Waiting -- walk those, highest index first, as
    the whole-list scans did. }
  Cands:= AState.RoutineCandidates(LastSeg);
  if Cands = nil then Exit;
  for c:= Cands.Count - 1 downto 0 do
  begin
    if not Waiting(AState.Symbols.List[Cands[c]]) then Continue; { in the list, no copy of the record: a unit can have thousands of one name }
    Sym:= AState.Symbols[Cands[c]];
    var Same: Boolean:= SameTypeParamCounts(AState, Sym, AWritten);
    if Same and not SameParams then
    begin
      SameParams:= True;
      SameClass := False; { only the declarations with the same numbers count from here on }
    end;
    if (Same = SameParams) and (Sym.IsClassMethod = AIsClass) then SameClass:= True;
  end;
  for c:= Cands.Count - 1 downto 0 do
  begin
    i:= Cands[c];
    if not Waiting(AState.Symbols.List[i]) then Continue;
    Sym:= AState.Symbols[i];
    if ((not SameClass) or (Sym.IsClassMethod = AIsClass))
       and ((not SameParams) or SameTypeParamCounts(AState, Sym, AWritten)) then
    begin
      if (ASignature <> '') and SameText(Sym.Signature, ASignature) then
      begin
        Sym.ImplStartLine:= AStartLine;
        Sym.ImplEndLine  := AEndLine;
        AState.Symbols[i]:= Sym;
        Exit;
      end;
      // #37: same parameter shape -- the header only left out defaults or
      // wrapped differently. Preferred over name order, after the exact text.
      if (ShapeIdx < 0) and (ShapeKey <> '') and (ParamShapeKey(Sym.Signature) = ShapeKey) then ShapeIdx:= i;
      { 1.65 EXT-CTOR: a header with no parameter list (`constructor TFoo.Create;`) is the
        parameterless overload -- an overloaded body must repeat its list. Name order alone gave
        it the LAST waiting overload and swapped both bodies. Guard: DLTester DLT.T3s9.V165ExtCtor N6-N9. }
      if (ShapeIdx < 0) and (ASignature = '') and ((not Sym.Signature.StartsWith('(')) or (Sym.Signature.Replace(' ', '') = '()')) then ShapeIdx:= i;
      if FallbackIdx < 0 then FallbackIdx:= i;
    end;
  end;
  if ShapeIdx >= 0 then FallbackIdx:= ShapeIdx;
  if FallbackIdx >= 0 then
  begin
    Sym:= AState.Symbols[FallbackIdx];
    Sym.ImplStartLine:= AStartLine;
    Sym.ImplEndLine  := AEndLine;
    AState.Symbols[FallbackIdx]:= Sym;
  end;
end; // procedure

{ v14 (D5, Task 3): find the index of the routine symbol that a defProc's header
  names, so its local vars can be parented to it. The routine symbol was already
  emitted (by WalkDeclProc from the class/interface decl, or as an impl-only free
  routine); this locates it by the same leaf-name + qualified-name-suffix match
  SetRoutineImplRange uses. AImplStartLine (the defProc's start line, already
  stamped onto the symbol by SetRoutineImplRange) disambiguates overloads: prefer
  the symbol whose ImplStartLine matches this body. Returns -1 if none found. }
function FindRoutineSymbolIndex(const AState: TWalkState; const AName: string; AImplStartLine: Integer): Integer;
var
  i      : Integer;
  LastSeg: string ;
  Cands  : TList<Integer>;
  c      : Integer;
  Kinds  : TSymbolKindFilter;

  function Names(const ASym: TSymbol): Boolean;
  begin
    Result:= (ASym.Kind in Kinds) and SameText(ASym.Name, LastSeg)
      and (SameText(ASym.QualifiedName, AName) or ASym.QualifiedName.EndsWith('.' + AName, True));
  end;

begin
  Result:= -1;
  if AName = '' then Exit;
  LastSeg:= AName;
  if LastSeg.Contains('.') then LastSeg:= Copy(LastSeg, LastDelimiter('.', LastSeg) + 1, MaxInt);
  Cands:= AState.RoutineCandidates(LastSeg); { 1.63 F3: same-leaf routines only, highest index first }
  if Cands = nil then Exit;
  { METHBODY23 (2.3): an undotted body names a free routine, never a same-name method (see SetRoutineImplRange). }
  Kinds:= if AName.Contains('.') then [skProcedure, skFunction, skMethod, skConstructor, skDestructor]
    else [skProcedure, skFunction];
  for c:= Cands.Count - 1 downto 0 do
  begin
    i:= Cands[c];
    if Names(AState.Symbols.List[i]) then
    begin
      // Exact-overload match: this defProc's start line was stamped onto its
      // symbol by SetRoutineImplRange. Prefer it; fall back to the first
      // name/qname match (records the candidate) if no line matches.
      if (AImplStartLine > 0) and (AState.Symbols.List[i].ImplStartLine = AImplStartLine) then Exit(i);
      if Result < 0 then Result:= i;
    end;
  end;
end; // function

const
  // v23 (spec N2): node types that DECLARE a routine-scoped local inside the
  // body block. Confirmed against the real tree on 2026-09-17 (Task 0 dump):
  //   varAssignDef -- `var X: T := v;` as a statement is an `assignment` whose
  //                   lhs: field is (varAssignDef (kVar) (identifier) type: ...);
  //                   the untyped `var X := v;` is the same minus type:. The
  //                   `for var I := ...` start and the `foreach` iterator: are the
  //                   SAME node (the foreach one with no assignment wrapper), so
  //                   one recursive walk reaches all three -- no per-loop path.
  //   varDef       -- `var X: T;` inline with NO initializer, directly under
  //                   the block: (varDef (kVar) (identifier) type: ...).
  // In both, the name is a NAMED `identifier` child with NO field name (there is
  // no name: field), and type: when present is a `type` node exactly like the
  // classic declVar's -- so EmitDeclVar's identifier loop and TypeTextOf read
  // them unchanged. A `declVar` inside a `declVars` section is the classic form
  // and is handled by the same visitor.
  InlineDeclNodeTypes: array[0..1] of string = ('varAssignDef', 'varDef');
  // Bounds WalkBodyForInlineDecls. Real routine bodies nest statements a dozen
  // deep at most; this only stops a pathological or malformed tree.
  MaxInlineDeclWalkDepth = 64;

{ E-IS-NEVER-TRUE: the bare name after a declVar's `absolute`, at named child AIndex: a read of
  that variable, never a declaration. A dotted target already emits through Walk. }
procedure EmitAbsoluteTarget(const ADeclVar: TTSNode; AIndex: Integer; const AState: TWalkState);
begin
  if (not AState.EmitUsageRefs) or (AIndex + 1 >= ADeclVar.NamedChildCount) then Exit;
  var T:= ADeclVar.NamedChild(AIndex + 1);
  if T.NodeType = 'identifier' then AState.EmitRef('read', NodeText(T, AState.Source), T);
end;

procedure WalkAnonRecordMembers(const ADeclClass: TTSNode; const AState: TWalkState; AOwnerIdx: Integer; const AOwnerQName: string); forward;

{ 2.20: a type that other types can stand in: `array[0..1] of`, `file of`, `set of`. }
function HoldsTypes(const ANodeType: string): Boolean;
begin
  Result:= MatchStr(ANodeType, ['type', 'declArray', 'declFile', 'declSet']);
end;

{ The record (class, object) written in place in a type: `record LA: Integer; end`, and since 2.20 also the elements of
  `array[0..1] of record LA: Integer; end`, `file of record .. end`. A null node for any other type. }
function InlineRecordIn(const AType: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if AType.IsNull or not HoldsTypes(AType.NodeType) then Exit;
  Result:= FindNamedChildOfType(AType, 'declClass');
  for var i: Integer:= 0 to AType.NamedChildCount - 1 do
    if Result.IsNull then Result:= InlineRecordIn(AType.NamedChild(i));
end;

{ 2.20: what stands around the record InlineRecordIn finds: the bounds and index types of its arrays. The members of the record
  are left out; WalkAnonRecordMembers hangs them under the declaration. }
procedure WalkAroundInlineRecord(const AType: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string);
begin
  for var i: Integer:= 0 to AType.NamedChildCount - 1 do
  begin
    var Kid: TTSNode:= AType.NamedChild(i);
    if Kid.NodeType = 'declClass' then Continue;
    if HoldsTypes(Kid.NodeType) then WalkAroundInlineRecord(Kid, AState, AParentSymbolIdx, AParentQualifiedName)
    else if Kid.NodeType = 'identifier' then EmitTypeExprRefs(Kid, AState, 0) { `array[TEnum] of` }
    else Walk(Kid, AState, AParentSymbolIdx, AParentQualifiedName);
  end;
end;

{ v14 (D5, Task 3) / v23: emit a routine's locals as skLocalVar symbols parented
  to the routine (ARoutineIdx), Signature = declared type text, so the call
  resolver (Task 5) can type a receiver that is a local. Two sources:
    - the classic `var` section(s): THIS defProc's DIRECT `declVars` children;
    - inline declarations inside the body block (`var X: T := ...;`, `for var I`,
      `for var X in`) -- spec N2 -- found by WalkBodyForInlineDecls.
  Neither descends into a nested defProc: the nested routine's own `declVars`
  are its DIRECT children (not this node's), and the body walk stops at any
  defProc it meets, so a nested routine's locals cannot leak into the outer
  routine (spec N3). Grouped `X, Y: T` emits one symbol per name identifier, all
  sharing the one `type` child (parallel to params). }
procedure EmitRoutineLocals(const ADefProcNode: TTSNode; const AState: TWalkState; ARoutineIdx: Integer; const ARoutineQualifiedName: string);

  { 1.53 GRAMMAR: the refs of a CLASSIC local's structured type -- `array[0..CMax] of TFoo`,
    `set of 1 .. CMax * 2`, `0..CMax`, `string[CMax]`. Nothing walks a routine's declVars, so the
    const in a bound and the element type had no ref (member B2, the routine-local half).
    Only these shapes: an inline record, enum or routine type declares names, and walking it here
    would emit them as symbols. Inline `var` statements are reached by the body walk.
    Guard: run_v153_GRAMMAR_subrange.ps1. }
  procedure WalkLocalTypeRefs(const AType: TTSNode);
  var
    k : Integer;
    NT: string ;
  begin
    NT:= AType.NodeType;
    if (NT = 'typeref') or (NT = 'range') or (NT = 'subrangeType') or (NT = 'declString') then
      Walk(AType, AState, ARoutineIdx, ARoutineQualifiedName)
    else if (NT = 'type') or (NT = 'declSet') or (NT = 'declArray') then
      for k:= 0 to AType.NamedChildCount - 1 do
        if AType.NamedChild(k).NodeType = 'identifier' then EmitTypeExprRefs(AType.NamedChild(k), AState, 0) // `array[TEnum]`
        else WalkLocalTypeRefs(AType.NamedChild(k));
  end;

  procedure EmitDeclVar(const ADeclVar: TTSNode; AClassic: Boolean);
  var
    TypeText: string ;
    VarName : string ;
    VarQN   : string ;
    Child   : TTSNode;
    k       : Integer;
  begin
    // One shared type for every name in this declVar (grouped locals).
    TypeText:= TypeTextOf(ADeclVar, AState.Source);
    // Ref-gap E: emit a type_use for a local var's declared type
    // (Local: Widget) so a type rename reaches it. EmitTypeUseReference
    // takes the typeref node inside the declaration's 'type' field.
    var LTypeField:= ADeclVar.ChildByField('type');
    if not LTypeField.IsNull then
    begin
      var LTyperef:= FindNamedChildOfType(LTypeField, 'typeref');
      if not LTyperef.IsNull then EmitTypeUseReference(LTyperef, AState)
      else if AClassic then WalkLocalTypeRefs(LTypeField);
    end;
    // One skLocalVar per direct 'identifier' child (the var names). The type
    // lives under a 'type' child, so only the name identifiers match.
    var FirstIdx: Integer:= -1;
    var FirstQN : string := '';
    for k:= 0 to ADeclVar.NamedChildCount - 1 do
    begin
      Child:= ADeclVar.NamedChild(k);
      { E-IS-NEVER-TRUE: `L: TList absolute O` -- O is a USE. It was emitted as a second local
        named O of type TList, which then answered every static-type question about O. }
      if Child.NodeType = 'kAbsolute' then
      begin
        EmitAbsoluteTarget(ADeclVar, k, AState);
        Break;
      end;
      if Child.NodeType <> 'identifier' then Continue;
      VarName:= NodeText(Child, AState.Source);
      if VarName = '' then Continue;
      VarQN:= if ARoutineQualifiedName <> '' then ARoutineQualifiedName + '.' + VarName else VarName;
      // Range = the var-name identifier; parent = the routine; Signature =
      // the declared type text.
      var VarIdx:= AState.Emit(skLocalVar, VarName, VarQN, ARoutineIdx, Child, TypeText);
      if FirstIdx < 0 then
      begin
        FirstIdx:= VarIdx;
        FirstQN := VarQN;
      end;
    end;
    { 1.68 EXT168-PARSE2 (P2-1): `vLoc: packed record LA: Integer; end;` -- the record's members hang
      under the (first) local, Unit.Routine.vLoc.LA, the routine-local twin of EXT168-ANONREC's
      unit-level and class-field rows (WalkAnonRecordMembers; a grouped `vP, vQ: record` hangs the one
      member set under vP). Before, a classic local's members were never walked, and an inline `var`
      statement's -- or an anonymous method's own `var` section's -- were emitted under the UNIT by the
      body walk (Walk now skips them there). }
    EmitInlineEnums(LTypeField, AState, FirstIdx, FirstQN);
    if FirstIdx >= 0 then
    begin
      var InlineRec:= InlineRecordIn(LTypeField);
      if not InlineRec.IsNull then WalkAnonRecordMembers(InlineRec, AState, FirstIdx, FirstQN);
    end;
  end;

  { 1.71: an inline constant statement -- dumpnode:
        (constInline (kConst) (identifier) ":" (typeref) "=" <value>)
    Same row as a const section's constant, with two differences. The range is the NAME, as for an
    inline var, so a call in the value stays the routine's. The modifier says inline: the value may
    be computed at run time and the scope is a block, which no reader may take for a section constant. }
  procedure EmitInlineConst(const AConst: TTSNode);
  begin
    var NameNode: TTSNode:= FindNamedChildOfType(AConst, 'identifier');
    if NameNode.IsNull then Exit;
    var ConstName: string:= NodeText(NameNode, AState.Source);
    if ConstName = '' then Exit;
    var ConstQN: string:= if ARoutineQualifiedName <> '' then ARoutineQualifiedName + '.' + ConstName else ConstName;
    var ConstMods: string:= if AConst.ChildByField('type').IsNull then CONST_MOD_INLINE else 'typed ' + CONST_MOD_INLINE;
    AState.Emit(skConstDecl, ConstName, ConstQN, ARoutineIdx, NameNode, ConstSignatureOf(AConst, AState.Source), ConstMods);
  end;

  function IsInlineDecl(const ANodeType: string): Boolean;
  var
    s: string;
  begin
    for s in InlineDeclNodeTypes do
      if ANodeType = s then Exit(True);
    Result:= False;
  end;

  // v23 (spec N2/N3): descend the body for inline declarations. STOP at a
  // nested defProc -- it emits its own locals when the walk reaches it, and
  // descending here would parent its inline vars to the OUTER routine (the
  // leak N3 pins). Depth-capped like every other recursive walk in this unit.
  // An anonymous method is a `lambda` node, NOT a defProc, so the walk does
  // descend into it and its inline/classic locals are parented to the
  // enclosing NAMED routine -- within spec N2 (a lambda has no symbol of its
  // own to parent them to), not a leak.
  procedure WalkBodyForInlineDecls(const ANode: TTSNode; ADepth: Integer);
  var
    i: Integer;
  begin
    if ANode.IsNull or (ADepth > MaxInlineDeclWalkDepth) then Exit;
    if ANode.NodeType = 'defProc' then Exit;
    { 1.52 EXTP (Q-EXT1): an anonymous method's parameters are skParam symbols of the enclosing named
      routine, like its locals above, so `O.Field` inside the lambda has a typed receiver and a rename
      of pA reaches it. Guard: DLTester DLT.T4bs5.ExtpRefs A1/A2. }
    if ANode.NodeType = 'lambda' then EmitRoutineParams(ANode, AState, ARoutineIdx, ARoutineQualifiedName);
    if (ANode.NodeType = 'constInline') and (AState.Symbols[ARoutineIdx].Kind <> skProgram) then
      EmitInlineConst(ANode); // no Exit: its value can hold an anonymous method with declarations of its own
    if IsInlineDecl(ANode.NodeType) or (ANode.NodeType = 'declVar') then
    begin
      EmitDeclVar(ANode, False); // the body walk emits the type refs
      Exit;
    end;
    for i:= 0 to ANode.NamedChildCount - 1 do
      WalkBodyForInlineDecls(ANode.NamedChild(i), ADepth + 1);
  end;

var
  Section: TTSNode;
  i, j   : Integer;
begin
  if ARoutineIdx < 0 then Exit;
  // Direct children of the defProc: declProc (header), zero+ declVars sections,
  // nested defProc(s), and the block. The declVars sections are the classic
  // `var` block; the block is walked for inline declarations.
  for i:= 0 to ADefProcNode.NamedChildCount - 1 do
  begin
    Section:= ADefProcNode.NamedChild(i);
    if Section.NodeType <> 'declVars' then Continue;
    // Each declVars holds a `kVar` token plus one+ declVar entries.
    for j:= 0 to Section.NamedChildCount - 1 do
      if Section.NamedChild(j).NodeType = 'declVar' then EmitDeclVar(Section.NamedChild(j), True);
  end;
  if ADefProcNode.NodeType <> 'defProc' then
  begin
    WalkBodyForInlineDecls(ADefProcNode, 0); // 2.11: a section or a main block (WalkSectionBody) is its own body
    Exit;
  end;
  var Body:= ADefProcNode.ChildByField('body');
  if not Body.IsNull then WalkBodyForInlineDecls(Body, 0);
end; // procedure

{ 2.11: walks an initialization or finalization section or a program's main block. Its inline variables, handler variables
  and the parameters and locals of its anonymous methods become symbols of AOwnerIdx (the section, the program), as a
  routine's do; before, they had none, so nothing called on them was resolved. A program's inline constant stays without
  one: it would be read as a constant of the whole program. The storage gives the references of a main block the program
  as scope (ScopeMainBlock); their enclosing_symbol_id stays empty. }
procedure WalkSectionBody(const ANode: TTSNode; const AState: TWalkState; AOwnerIdx, AParentIdx: Integer; const AParentQName: string);
begin
  EmitRoutineLocals(ANode, AState, AOwnerIdx, AState.Symbols[AOwnerIdx].QualifiedName);
  var SavedRoutineIdx: Integer:= AState.CurrentRoutineIdx;
  AState.CurrentRoutineIdx:= AOwnerIdx;
  Inc(AState.RoutineDepth);
  try
    Walk(ANode, AState, AParentIdx, AParentQName);
  finally
    Dec(AState.RoutineDepth);
    AState.CurrentRoutineIdx:= SavedRoutineIdx;
  end;
end;

function IsResolveVerb(const AName: string): Boolean;
begin
  Result:= SameText(AName, 'Resolve') or SameText(AName, 'TryResolve');
end;

// v8: walk a Spring4D fluent method-access chain (descend the lhs/entity spine of
// exprDot / exprTpl / exprCall nodes), collect (method, type-arg) links, classify
// via SpringDI, and emit DI facts. Type-arg text is the verbatim typeref source,
// so nested generics ('IDataService<ImcCAUSFAIL>') are preserved. Link order does
// not matter to ClassifyDiChain. Registrations are added to AState.DiBindings
// (persisted to di_bindings); resolutions/unresolved emit di-resolve/di-unresolved
// refs.
// 1.69 EXT-TWORESOLVE: one chain can hold several Resolve<I> / TryResolve<I> links
// (`A.Resolve<I>.B.Resolve<J>`). The classified one keeps the whole chain as its span;
// each other one is a di-resolve ref spanning its own call. Pinned by DLTester area
// v169tworesolve.
procedure TryEmitSpringDI(const AExpr: TTSNode; const AState: TWalkState);
var
  Links: TArray<TDiChainLink>;
  Sites: TArray<TTSNode>     ; // the call node of each link, parallel to Links

  procedure AddLink(const AMethod, ATypeArg: string; const ASite: TTSNode);
  var
    Lnk: TDiChainLink;
  begin
    Lnk.MethodName:= AMethod;
    Lnk.TypeArg:= Trim(ATypeArg);
    Links:= Links + [Lnk];
    Sites:= Sites + [ASite];
  end;

  { The text between the angle brackets of a template node. Every argument is a node of its own: pFirst is the first one only. }
  function TypeArgsOf(const pTpl, pEntity, pFirst: TTSNode): string;
  begin
    Result:= Trim(Copy(NodeText(pTpl, AState.Source), Length(NodeText(pEntity, AState.Source)) + 1, MaxInt));
    if (Pos(',', Result) > 0) and Result.StartsWith('<') and Result.EndsWith('>') then Result:= Trim(Copy(Result, 2, Length(Result) - 2))  // dl:ok pos-for-contains@2e84, ifthen-to-if-expression@2e84 -- a change of form only would build every index again
    else Result:= NodeText(pFirst, AState.Source);
  end;

  // The link ClassifyDiChain took for dioResolve: the first Resolve, else the first TryResolve.
  function ClassifiedResolve: Integer;
  begin
    for var i: Integer:= 0 to High(Links) do
      if SameText(Links[i].MethodName, 'Resolve') then Exit(i);
    for var i: Integer:= 0 to High(Links) do
      if SameText(Links[i].MethodName, 'TryResolve') then Exit(i);
    Result:= -1;
  end;

  procedure EmitOtherResolves(ARecorded: Integer);
  begin
    for var i: Integer:= High(Links) downto 0 do
      if (i <> ARecorded) and (Links[i].TypeArg <> '') and IsResolveVerb(Links[i].MethodName) then
        AState.EmitRef('di-resolve', Links[i].TypeArg, Sites[i]);
  end;

var
  Cur        : TTSNode      ;
  Site       : TTSNode      ;
  Entity     : TTSNode      ;
  ArgsNode   : TTSNode      ;
  RhsNode    : TTSNode      ;
  Outcome    : TDiOutcome   ;
  Binding    : TDiBinding   ;
  row        : TDiBindingRow;
  ResIntf    : string       ;
  UnresMethod: string       ;
  Guard      : Integer      ;
begin
  Links:= nil;
  Sites:= nil;
  Cur  := AExpr;
  Guard:= 0;
  while (not Cur.IsNull) and (Guard < 64) do
  begin
    Inc(Guard);
    if Cur.NodeType = 'exprCall' then
    begin
      Site:= Cur; // the argument list belongs to the link below it
      Cur := Cur.ChildByField('entity');
      if Cur.IsNull or ((Cur.NodeType <> 'exprTpl') and (Cur.NodeType <> 'exprDot')) then Continue;
    end
    else Site:= Cur;
    if Cur.NodeType = 'exprTpl' then
    begin
      Entity  := Cur.ChildByField('entity');
      ArgsNode:= Cur.ChildByField('args'  );
      if (not Entity.IsNull) and (Entity.NodeType = 'exprDot') then
      begin
        RhsNode:= Entity.ChildByField('rhs');
        AddLink(NodeText(RhsNode, AState.Source), TypeArgsOf(Cur, Entity, ArgsNode), Site);
        Cur:= Entity.ChildByField('lhs');
      end
      else if (not Entity.IsNull) and (Entity.NodeType = 'identifier') then
      begin
        AddLink(NodeText(Entity, AState.Source), TypeArgsOf(Cur, Entity, ArgsNode), Site);
        Break;
      end
      else Cur:= Entity;
    end // if
    else if Cur.NodeType = 'exprDot' then
    begin
      RhsNode:= Cur.ChildByField('rhs');
      AddLink(NodeText(RhsNode, AState.Source), '', Site);
      Cur:= Cur.ChildByField('lhs');
    end
    else Break;
  end; // while

  if Length(Links) = 0 then Exit;
  { v151 EXT: the chain's root receiver (`GlobalContainer`, `FContainer`, `LookupCache`) tells a
    container call from any other method that happens to be named Register. }
  var Receiver: string:= if (not Cur.IsNull) and (Cur.NodeType = 'identifier') then NodeText(Cur, AState.Source) else '';
  Outcome:= ClassifyDiChain(Links, Binding, ResIntf, UnresMethod, Receiver);
  case Outcome of
    dioRegister:
    begin
      row:= Default(TDiBindingRow);
      row.InterfaceName:= Binding.InterfaceName;
      row.ImplName     := Binding.ImplName;
      row.Lifetime     := Binding.Lifetime;
      row.StartLine:= Integer(AExpr.StartPoint.row   ) + 1;
      row.StartCol := NodeStartCharCol(AExpr, AState.Source);
      row.EndLine  := Integer(AExpr.EndPoint  .row   ) + 1;
      row.EndCol   := NodeEndCharCol(AExpr, AState.Source);
      AState.DiBindings.Add(row);
    end;
    dioResolve   : AState.EmitRef('di-resolve', ResIntf, AExpr)       ;
    dioUnresolved: AState.EmitRef('di-unresolved', UnresMethod, AExpr);
  end; // case
  EmitOtherResolves(if Outcome = dioResolve then ClassifiedResolve else -1);
end; // begin

{ 1.69 EXT-RESOLVE-EXPR: a container Resolve<I> / TryResolve<I> in EXPRESSION position -- an if /
  while condition, an argument, a comparison, the receiver of a member access, an assignment
  target. Walk's statement and assignment-rhs arms classify only the chain that IS the statement
  or the rhs, so every other site went unrecorded and the di-* rules, container-map and thread-map
  never saw it. ATpl is an exprTpl; when it is a Resolve / TryResolve, the call itself
  (`X.Resolve<I>`, or `X.TryResolve<I>(V)` with its argument list) gets the same di-resolve ref as
  the assigned form, named by ATpl's OWN type argument -- each Resolve of a longer chain arrives
  here as its own exprTpl (1.69 EXT-TWORESOLVE). A chain that IS a statement or an assignment rhs
  stays with those arms, which record every Resolve in it: one ref per site. Pinned by DLTester
  areas v169extresolve and v169tworesolve. }
procedure TryEmitResolveInExpression(const ATpl: TTSNode; const AState: TWalkState);

  function SameSpan(const A, B: TTSNode): Boolean;
  begin
    Result:= (not A.IsNull) and (A.StartByte = B.StartByte) and (A.EndByte = B.EndByte);
  end;

  // Up continues the chain Cur starts: Cur is its lhs (exprDot) or its entity (exprCall / exprTpl).
  function ExtendsChain(const AUp, ACur: TTSNode): Boolean;
  begin
    Result:= False;
    if AUp.IsNull then Exit;
    if AUp.NodeType = 'exprDot' then Result:= SameSpan(AUp.ChildByField('lhs'), ACur)
    else if (AUp.NodeType = 'exprCall') or (AUp.NodeType = 'exprTpl') then Result:= SameSpan(AUp.ChildByField('entity'), ACur);
  end;

var
  Entity: TTSNode;
  Method: TTSNode;
  Site  : TTSNode;
  Chain : TTSNode;
  Up    : TTSNode;
begin
  Entity:= ATpl.ChildByField('entity');
  if Entity.IsNull then Exit;
  if Entity.NodeType = 'exprDot' then Method:= Entity.ChildByField('rhs')
  else if Entity.NodeType = 'identifier' then Method:= Entity
  else Exit;
  if Method.IsNull or (not IsResolveVerb(NodeText(Method, AState.Source))) then Exit;
  var Intf: string:= Trim(NodeText(ATpl.ChildByField('args'), AState.Source));
  if Intf = '' then Exit;
  Site:= ATpl;
  Up  := Site.Parent;
  if (not Up.IsNull) and (Up.NodeType = 'exprCall') and SameSpan(Up.ChildByField('entity'), Site) then Site:= Up;
  Chain:= Site;
  Up   := Chain.Parent;
  while ExtendsChain(Up, Chain) do
  begin
    Chain:= Up;
    Up   := Chain.Parent;
  end;
  if (not Up.IsNull) and (((Up.NodeType = 'statement') and SameSpan(Up.NamedChild(0), Chain)) or
     ((Up.NodeType = 'assignment') and SameSpan(Up.ChildByField('rhs'), Chain))) then Exit;
  AState.EmitRef('di-resolve', Intf, Site);
end;

{ 1.56 EXT-A1 (B2): the number of variant BRANCHES (declVariantClause) under ANode that start at
  or before byte AStopByte, nested variant parts included. A nested branch starts after the
  branch holding it, so this count is the 1-based source-order ordinal of the branch that
  starts at AStopByte. }
function VariantClauseCount(const ANode: TTSNode; AStopByte: UInt32): Integer;
var
  I    : Integer;
  Child: TTSNode;
begin
  Result:= 0;
  for I:= 0 to ANode.NamedChildCount - 1 do
  begin
    Child:= ANode.NamedChild(I);
    if Child.NodeType = 'declVariant' then Inc(Result, VariantClauseCount(Child, AStopByte))
    else if (Child.NodeType = 'declVariantClause') and (Child.StartByte <= AStopByte) then
      Inc(Result, 1 + VariantClauseCount(Child, AStopByte));
  end;
end;

{ 1.56 EXT-A1 (B2): symbol_extras.variant_part of a field (or nested tag) node: 0 when its parent
  is not a variant branch, else the 1-based ordinal of that branch over the whole record --
  counted from the OUTERMOST variant part, so two fields with different non-zero values may
  share storage. Grammar: (declVariant kCase [name: identifier] type: typeref kOf
  (declVariantClause caseLabel (declField ..)* [declVariant])*); a variant field arrives as
  declField (alias of declVariantField). Pinned by DLTester DLT.T2j1.ExtA. }
function VariantBranchOf(const ANode: TTSNode): Integer;
var
  Clause: TTSNode;
  Top   : TTSNode;
  Up    : TTSNode;
begin
  Result:= 0;
  Clause:= ANode.Parent;
  if Clause.IsNull or (Clause.NodeType <> 'declVariantClause') then Exit;
  Top:= Clause.Parent;
  if Top.IsNull then Exit;
  Up:= Top.Parent;
  while (not Up.IsNull) and (Up.NodeType = 'declVariantClause') and (not Up.Parent.IsNull) do
  begin
    Top:= Up.Parent;
    Up := Top.Parent;
  end;
  Result:= VariantClauseCount(Top, Clause.StartByte);
end;

{ 1.63 FOLD-VREC (F8, G-39): symbol_extras.variant_path of a field (or nested tag) node -- where
  its storage sits inside the record that owns its symbol, outermost first, '/'-joined. A NUMBER
  step is a variant branch, numbered as VariantBranchOf numbers it (over the record scope holding
  the branch); a NAME step is the field whose ANONYMOUS record type holds the node (`Pair: record
  .. end`; its first name). '' when no step is a branch. Two fields of one record overlap iff their
  paths first differ at two NUMBER steps. The walk stops at the named type / var / const / routine
  declaration. Pinned by DLTester DLT.T3s2.VrecVariantPath. }
function VariantPathOf(const ANode: TTSNode; const AState: TWalkState): string;
var
  Node     : TTSNode;
  Top      : TTSNode;
  Child    : TTSNode;
  T        : string ;
  Step     : string ;
  HasBranch: Boolean;
  I        : Integer;
begin
  Result   := '';
  HasBranch:= False;
  Node     := ANode.Parent;
  while not Node.IsNull do
  begin
    T:= Node.NodeType;
    if (T = 'declType') or (T = 'declVar') or (T = 'declConst') or (T = 'declProc') or (T = 'defProc') then Break;
    Step:= '';
    if T = 'declVariantClause' then
    begin
      Top:= Node.Parent;
      while (not Top.IsNull) and (not Top.Parent.IsNull) and (Top.Parent.NodeType = 'declVariantClause')
        and (not Top.Parent.Parent.IsNull) do Top:= Top.Parent.Parent;
      if not Top.IsNull then
      begin
        Step     := IntToStr(VariantClauseCount(Top, Node.StartByte));
        HasBranch:= True;
      end;
    end
    else if (T = 'declField') or (T = 'declFieldNoSemi') then
      for I:= 0 to Node.NamedChildCount - 1 do
      begin
        Child:= Node.NamedChild(I);
        if Child.NodeType <> 'identifier' then Continue;
        Step:= NodeText(Child, AState.Source);
        Break;
      end;
    if Step <> '' then Result:= if Result = '' then Step else Step + '/' + Result;
    Node:= Node.Parent;
  end;
  if not HasBranch then Result:= '';
end;

{ 2.6 ATTRCOL26: moves the start column of the field / property symbol ASymIdx past the attribute lists (and
  comments) in front of it: `[Mapped] Tag: Integer` starts at Tag and `[Mapped] property P` at `property`, the token
  a member without an attribute starts at. Rename and the naming fixes look for the name from there. Only the COLUMN
  moves: when the attribute has a line of its own the symbol keeps the declaration's start, line and column, because
  doc-comment attribution reads that line. Guard: DLTester DLT.V260attrcol26.StartCol. }
procedure StartPastAttributes(const ANode: TTSNode; const AState: TWalkState; ASymIdx: Integer);
var
  I    : Integer;
  Child: TTSNode;
  Sym  : TSymbol;
begin
  for I:= 0 to ANode.ChildCount - 1 do
  begin
    Child:= ANode.Child(I);
    if (Child.NodeType = 'rttiAttributes') or (Child.NodeType = 'comment') then Continue;
    if (I = 0) or (Child.StartPoint.row <> ANode.StartPoint.row) then Exit;
    Sym:= AState.Symbols[ASymIdx];
    Sym.StartCol:= NodeStartCharCol(Child, AState.Source);
    AState.Symbols[ASymIdx]:= Sym;
    Exit;
  end;
end;

{ 1.56 EXT-A1 (B2): the tag of `case Tag: T of` is a real field of the record and had no symbol
  row. Emits it as skField (range = the tag identifier, signature = the tag type) with
  variant_tag = 1; a tagless part (`case Integer of`) emits nothing. The caller still recurses,
  so the refs of the subtree are what they were. }
procedure EmitVariantTag(const ANode: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string);
var
  TagNode: TTSNode;
  TagName: string ;
  TagQN  : string ;
begin
  TagNode:= ANode.ChildByField('name');
  if TagNode.IsNull or (TagNode.NodeType <> 'identifier') then Exit;
  TagName:= NodeText(TagNode, AState.Source);
  if TagName = '' then Exit;
  TagQN:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + TagName else TagName;
  AState.AddExtra(
    AState.Emit(skField, TagName, TagQN, AParentSymbolIdx, TagNode, TypeTextOf(ANode, AState.Source), AState.CurrentVisibility,
                '', False, False, '', '', AState.CurrentVisExplicit),
    NORETURN_NONE, VariantBranchOf(ANode), True, PARAM_MODE_VALUE, -1, VariantPathOf(ANode, AState));
end;

const
  LIT_QUOTE = '''';

{ The pre-NITS-X decode of a literalString node, kept as the fallback of DecodeStringLiteral for a
  text it cannot read: outer quotes off, doubled quotes single. }
function DecodeQuotedText(const ARaw: string): string;
const
  DOUBLED_QUOTE= '''''';
  QUOTE_COUNT  = 2;
begin
  Result:= ARaw;
  if (Length(Result) >= QUOTE_COUNT) and (Result[1] = LIT_QUOTE) and (Result[Length(Result)] = LIT_QUOTE) then
    Result:= Copy(Result, QUOTE_COUNT, Length(Result) - QUOTE_COUNT);
  Result:= StringReplace(Result, DOUBLED_QUOTE, LIT_QUOTE, [rfReplaceAll]);
end;

{ 1.56 NITS-X (REV-1 nit 9): a triple-quoted multi-line string (Delphi 12+) that starts at
  ARaw[APos]: an odd run of 3 or more quotes followed at once by a line break, closed by the
  same run alone on its line. True = AText is its value -- the lines between the two delimiter
  lines, each without the closing delimiter's indentation, joined with CR LF (the compiler's
  default on Windows) -- and APos is moved past the closing run. A quote INSIDE the body is
  already a space here: Preprocess.Tolerance NeutralizeMultilineStrings blanks it before the parse.
  False = not a multi-line string here; APos is untouched. }
function TryDecodeMultiLine(const ARaw: string; var APos: Integer; out AText: string): Boolean;
const
  MIN_QUOTES = 3;
  CR         = #13;
  LF         = #10;
  LINE_JOIN  = CR + LF;
var
  Quotes   : Integer;
  BodyFrom : Integer;
  CloseAt  : Integer;
  LineStart: Integer;
  Delim    : string ;
  Indent   : string ;
  Body     : string ;
  Lines    : TArray<string>;
  I        : Integer;
begin
  Result:= False;
  AText := '';
  Quotes:= 0;
  while (APos + Quotes <= Length(ARaw)) and (ARaw[APos + Quotes] = LIT_QUOTE) do Inc(Quotes);
  if (Quotes < MIN_QUOTES) or not Odd(Quotes) then Exit;
  BodyFrom:= APos + Quotes;
  if (BodyFrom > Length(ARaw)) or not CharInSet(ARaw[BodyFrom], [CR, LF]) then Exit;
  Delim  := StringOfChar(LIT_QUOTE, Quotes);
  CloseAt:= BodyFrom;
  repeat
    CloseAt:= Pos(Delim, ARaw, CloseAt + 1);
    if CloseAt = 0 then Exit;
    LineStart:= CloseAt;
    while (LineStart > BodyFrom) and not CharInSet(ARaw[LineStart - 1], [CR, LF]) do Dec(LineStart);
    Indent:= Copy(ARaw, LineStart, CloseAt - LineStart);
  until (LineStart > BodyFrom) and (Trim(Indent) = '');
  Body:= Copy(ARaw, BodyFrom, LineStart - BodyFrom).Replace(LINE_JOIN, LF).Replace(CR, LF);
  Body:= Copy(Body, Length(LF) + 1, Length(Body) - Length(LF));
  if Body.EndsWith(LF) then SetLength(Body, Length(Body) - Length(LF));
  Lines:= Body.Split([LF]);
  for I:= 0 to High(Lines) do
    if (Indent <> '') and Lines[I].StartsWith(Indent) then Lines[I]:= Copy(Lines[I], Length(Indent) + 1, MaxInt);
  AText := string.Join(LINE_JOIN, Lines);
  APos  := CloseAt + Quotes;
  Result:= True;
end;

{ 1.56 NITS-X (REV-1 nit 9): the VALUE of a literalString node. The grammar's literalString is
  repeat1 of quoted part / char literal / multi-line string, so ONE node is `'A'#13'B'`, and
  taking the outer quotes off the whole node gave `A'#13'B`. Part by part instead:
    'it''s'        the text, a doubled quote single
    #13  #$0D      the character of that code (`_` digit separators allowed)
    ^M             the control character (letter code xor 64)
    ''' ... '''    TryDecodeMultiLine
  the parts joined; white space between parts is skipped. A text this cannot read (unterminated
  quote, a code that is not a number or above $FFFF, anything else) falls back to
  DecodeQuotedText, the pre-NITS-X result. Pinned by tests\autotest\run_v156_NITSX.ps1 (N9). }
function DecodeStringLiteral(const ARaw: string): string;
const
  HASH          = '#';
  CARET         = '^';
  DIGIT_SEP     = '_';
  CODE_CHARS    = ['0'..'9', 'a'..'f', 'A'..'F', '$', DIGIT_SEP];
  CTRL_MASK     = $40;
  MAX_CHAR_CODE = $FFFF;
  QUOTE_PAIR    = 2;
var
  SB  : TStringBuilder;
  I   : Integer;
  J   : Integer;
  N   : Integer;
  Code: Integer;
  Part: string ;
begin
  SB:= TStringBuilder.Create;
  try
    I:= 1;
    N:= Length(ARaw);
    while I <= N do
    begin
      if ARaw[I] <= ' ' then Inc(I)
      else if (ARaw[I] = LIT_QUOTE) and TryDecodeMultiLine(ARaw, I, Part) then SB.Append(Part)
      else if ARaw[I] = LIT_QUOTE then
      begin
        Inc(I);
        while (I <= N) and ((ARaw[I] <> LIT_QUOTE) or ((I < N) and (ARaw[I + 1] = LIT_QUOTE))) do
        begin
          SB.Append(ARaw[I]);
          Inc(I, if ARaw[I] = LIT_QUOTE then QUOTE_PAIR else 1);
        end;
        if I > N then Exit(DecodeQuotedText(ARaw));
        Inc(I);
      end
      else if ARaw[I] = HASH then
      begin
        J:= I + 1;
        while (J <= N) and CharInSet(ARaw[J], CODE_CHARS) do Inc(J);
        if not TryStrToInt(StringReplace(Copy(ARaw, I + 1, J - I - 1), DIGIT_SEP, '', [rfReplaceAll]), Code)
           or (Code < 0) or (Code > MAX_CHAR_CODE) then Exit(DecodeQuotedText(ARaw));
        SB.Append(Char(Code));
        I:= J;
      end
      else if (ARaw[I] = CARET) and (I < N) then
      begin
        SB.Append(Char(Ord(UpCase(ARaw[I + 1])) xor CTRL_MASK));
        Inc(I, QUOTE_PAIR);
      end
      else Exit(DecodeQuotedText(ARaw));
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ 1.56 EXT-A1 (SPEC-SEARCH C-1): the kind and value of one call argument when it is a literal.
    'TEXT'            -> CLA_KIND_STRING, decoded by DecodeStringLiteral (1.56 NITS-X: part by
                         part, so `'A'#13'B'` is A CR B; string_literals.text still takes the
                         outer quotes off the whole node)
    12 / $FF / 1.5    -> CLA_KIND_NUMBER, as written; a leading sign is kept (`-1`)
    Name / A.B.Name   -> CLA_KIND_CONST CANDIDATE, whitespace removed; FilterConstCandidates
                         drops the ones this file declares as something else and re-kinds
                         the ones it does not declare a constant to CLA_KIND_IDENT
  False for every other expression. The value is cut at CLA_VALUE_MAX. }
function LiteralArgValue(const AArg: TTSNode; const ASource: TBytes; out AKind, AValue: string): Boolean;
var
  Raw: string;
begin
  Result:= True;
  AKind := '';
  AValue:= '';
  if AArg.NodeType = 'literalString' then
  begin
    AKind := CLA_KIND_STRING;
    AValue:= DecodeStringLiteral(NodeText(AArg, ASource));
  end
  else if AArg.NodeType = 'literalNumber' then
  begin
    AKind := CLA_KIND_NUMBER;
    AValue:= NodeText(AArg, ASource);
  end
  else if (AArg.NodeType = 'exprUnary') and (AArg.NamedChildCount > 0)
          and (AArg.NamedChild(AArg.NamedChildCount - 1).NodeType = 'literalNumber') then
  begin
    Raw:= StringReplace(Trim(NodeText(AArg, ASource)), ' ', '', [rfReplaceAll]);
    if (Raw = '') or not CharInSet(Raw[1], ['-', '+']) then Exit(False);
    AKind := CLA_KIND_NUMBER;
    AValue:= Raw;
  end
  else if IsDottedIdentChain(AArg) then
  begin
    AKind := CLA_KIND_CONST;
    AValue:= NormaliseReceiverText(NodeText(AArg, ASource));
  end
  else Exit(False);
  if Length(AValue) > CLA_VALUE_MAX then AValue:= Copy(AValue, 1, CLA_VALUE_MAX);
end;

{ 1.56 EXT-A1 (SPEC-SEARCH C-1): one call_literal_args row per literal argument of the call or
  subscript ANode. ARef is the ref the caller JUST emitted for it (the `call` ref of an exprCall,
  the `index-access` ref of an exprSubscript): its start is the row's call_line / call_col, so
  a reader joins refs on (file_id, call_line, call_col) and always finds the ref. arg_count
  counts every argument, literal or not. A subscript gets string and constant rows only (a
  numeric index, `A[0]`, names nothing). Entities that are neither `Name` nor `X.Name` are
  skipped, like EmitCallReference. Pinned by DLTester DLT.T2j1.ExtA. }
procedure EmitCallLiteralArgs(const ANode: TTSNode; const AState: TWalkState; const ARef: TReference; AIsSubscript: Boolean);
var
  Entity  : TTSNode;
  NameNode: TTSNode;
  Args    : TTSNode;
  Arg     : TTSNode;
  ArgNodes: TArray<TTSNode>;
  Receiver: string ;
  Kind    : string ;
  Value   : string ;
  I       : Integer;

  { one row for literal node ALit, argument AArgIndex }
  procedure AddRow(const ALit: TTSNode; AArgIndex: Integer; const AKind, AValue: string);
  var
    Row: TCallLiteralArgRow;
  begin
    Row:= Default(TCallLiteralArgRow);
    Row.CallLine    := ARef.StartLine;
    Row.CallCol     := ARef.StartCol;
    Row.CalleeName  := NodeText(NameNode, AState.Source);
    Row.ReceiverText:= Receiver;
    Row.ArgIndex    := AArgIndex;
    Row.ArgCount    := Length(ArgNodes);
    Row.LitLine     := Integer(ALit.StartPoint.row) + 1;
    Row.LitCol      := NodeStartCharCol(ALit, AState.Source);
    Row.LitKind     := AKind;
    Row.Value       := AValue;
    AState.LiteralArgs.Add(Row);
  end;

begin
  Entity:= ANode.ChildByField('entity');
  if Entity.IsNull then Exit;
  Receiver:= '';
  if Entity.NodeType = 'identifier' then NameNode:= Entity
  else if Entity.NodeType = 'exprDot' then
  begin
    NameNode:= Entity.ChildByField('rhs');
    if NameNode.IsNull then Exit;
    Receiver:= ReceiverTextOf(Entity, AState.Source);
  end
  else Exit;
  Args:= FindNamedChildOfType(ANode, 'exprArgs');
  if Args.IsNull then Exit;
  ArgNodes:= nil;
  for I:= 0 to Args.NamedChildCount - 1 do
  begin
    Arg:= Args.NamedChild(I);
    if Arg.IsExtra or (Arg.NodeType = 'legacyFormat') then Continue;
    ArgNodes:= ArgNodes + [Arg];
  end;
  for I:= 0 to High(ArgNodes) do
  begin
    { 1.69 STORE-REQ (R2): the class list of RegisterClasses / UnRegisterClasses([TA, TB]) gets one
      constant-candidate row per element, all at that argument's index, each positioned on its element
      -- the class registry is then complete in call_literal_args. Any other array / set constructor
      stays unrecorded. }
    if (ArgNodes[I].NodeType = 'exprBrackets') and not AIsSubscript
       and MatchText(NodeText(NameNode, AState.Source), CLA_CLASS_LIST_CALLEES) then
    begin
      for var J: Integer:= 0 to ArgNodes[I].NamedChildCount - 1 do
      begin
        var Elem:= ArgNodes[I].NamedChild(J);
        if (not Elem.IsExtra) and IsDottedIdentChain(Elem) then
          AddRow(Elem, I, CLA_KIND_CONST, Copy(NormaliseReceiverText(NodeText(Elem, AState.Source)), 1, CLA_VALUE_MAX));
      end;
      Continue;
    end;
    if not LiteralArgValue(ArgNodes[I], AState.Source, Kind, Value) then Continue;
    if AIsSubscript and (Kind = CLA_KIND_NUMBER) then Continue;
    AddRow(ArgNodes[I], I, Kind, Value);
  end;
end;

{ 1.56 EXT-A1 (SPEC-SEARCH C-1): the parser cannot know that an identifier argument names a
  constant declared in ANOTHER unit, so LiteralArgValue takes every `Name` / `A.B.Name` argument
  as a candidate and this pass, run once after the walk, sorts them by the ROOT name:
    dropped          declared in THIS file as a parameter, local, variable, field, property,
                     component or routine (by name, any scope -- the conservative direction is
                     to drop), or Self / Result / nil
    CLA_KIND_CONST   else declared in THIS file as a constant, an enum member or an enum type
                     (`TKind.kB`): the file itself says it is a constant
    CLA_KIND_IDENT   else (1.56 NITS-X, REV-1 nit 8): the file does not declare it --
                     `Application`, an inherited field, a global or a constant of another unit.
                     The row no longer claims a constant; a reader that needs to know resolves
                     the read ref at (lit_line, lit_col).
  Pinned by tests\autotest\run_v156_NITSX.ps1 (N8). }
function FilterConstCandidates(const AState: TWalkState): TArray<TCallLiteralArgRow>;
const
  NOT_CONSTANT_KINDS = [skParam, skLocalVar, skVarDecl, skField, skProperty, skComponent, skForm,
                        skProcedure, skFunction, skMethod, skConstructor, skDestructor];
  CONSTANT_KINDS     = [skConstDecl, skEnumValue, skEnum];
  NOT_CONSTANT_WORDS: array[0..2] of string = ('self', 'result', 'nil');
var
  Declared: TDictionary<string, Boolean>;
  Constant: TDictionary<string, Boolean>;
  Sym     : TSymbol;
  Row     : TCallLiteralArgRow;
  Fixed   : TCallLiteralArgRow;
  Root    : string ;
  Word    : string ;
  Kept    : TList<TCallLiteralArgRow>;
begin
  Declared:= TDictionary<string, Boolean>.Create;
  Constant:= TDictionary<string, Boolean>.Create;
  Kept    := TList<TCallLiteralArgRow>.Create;
  try
    for Word in NOT_CONSTANT_WORDS do Declared.AddOrSetValue(Word, True);
    for Sym in AState.Symbols do
      if Sym.Kind in NOT_CONSTANT_KINDS then Declared.AddOrSetValue(LowerCase(Sym.Name), True)
      else if (Sym.Kind in CONSTANT_KINDS) and not IsInlineConst(Sym) then Constant.AddOrSetValue(LowerCase(Sym.Name), True);
    for Row in AState.LiteralArgs do
    begin
      Fixed:= Row;
      if Row.LitKind = CLA_KIND_CONST then
      begin
        Root:= LowerCase(Row.Value);
        if Root.Contains('.') then Root:= Copy(Root, 1, Root.IndexOf('.'));
        if Declared.ContainsKey(Root) then Continue;
        if not Constant.ContainsKey(Root) then Fixed.LitKind:= CLA_KIND_IDENT;
      end;
      Kept.Add(Fixed);
    end;
    Result:= Kept.ToArray;
  finally
    Kept.Free;
    Constant.Free;
    Declared.Free;
  end;
end;

{ 1.68 EXT168-NORETFWD (R5 X-R5-1): a routine whose declaration (a `forward` one, or the interface
  header) lacks `noreturn` while its implementation header carries it -- System.RunErrorAt,
  System.pas forward without, body with -- gets the token appended to the declaration's
  Directives, so EmitNoReturnExtras (run after the walk) writes symbol_extras.noreturn for it
  and cross-unit readers see the fact. Only `noreturn` is merged: the other body-header directives
  keep their old (declaration-only) behaviour. AHdrNode = the defProc's header node; AImplStartLine =
  the defProc's first line: the symbol must carry it as ImplStartLine (stamped by SetRoutineImplRange),
  so FindRoutineSymbolIndex's name-only fallback can never hand the token to another overload. }
procedure MergeImplHeaderNoReturn(const AState: TWalkState; ARoutineIdx, AImplStartLine: Integer; const AHdrNode: TTSNode);
const
  NO_RETURN_TOKEN = 'noreturn';
var
  Sym: TSymbol;
begin
  if (ARoutineIdx < 0) or AHdrNode.IsNull then Exit;
  if not MatchText(NO_RETURN_TOKEN, SplitString(ProcDirectivesOf(AHdrNode), ' ')) then Exit;
  Sym:= AState.Symbols[ARoutineIdx];
  if Sym.ImplStartLine <> AImplStartLine then Exit;
  if MatchText(NO_RETURN_TOKEN, SplitString(Sym.Directives, ' ')) then Exit;
  Sym.Directives:= if Sym.Directives = '' then NO_RETURN_TOKEN else Sym.Directives + ' ' + NO_RETURN_TOKEN;
  AState.Symbols[ARoutineIdx]:= Sym;
end;

{ 1.68 EXT168-ANONREC: the anonymous record / class / object of `var GVar: record ... end;` (or of a
  class field `FData: record ... end;`) has no type symbol, so its members hang under the variable
  or field that declares it: qualified '<owner qname>.<member>', parent = the owner, the way
  TryWalkClassOrRecord hangs a named record's members under the type (visibility 'public' until a
  section says otherwise, saved and restored around the walk). Before, the members were walked with
  the ENCLOSING parent and looked like unit-level (or class-level) fields. ADeclClass = the
  declClass node under the declaration's `type` field; AOwnerIdx / AOwnerQName = the first name the
  declaration emits (a grouped `A, B: record ... end` hangs the one member set under A). }
procedure WalkAnonRecordMembers(const ADeclClass: TTSNode; const AState: TWalkState; AOwnerIdx: Integer; const AOwnerQName: string);
begin
  var OldVis   := AState.CurrentVisibility;
  var OldVisExp:= AState.CurrentVisExplicit;
  AState.CurrentVisibility := 'public';
  AState.CurrentVisExplicit:= False;
  for var i:= 0 to ADeclClass.NamedChildCount - 1 do Walk(ADeclClass.NamedChild(i), AState, AOwnerIdx, AOwnerQName);
  AState.CurrentVisibility := OldVis;
  AState.CurrentVisExplicit:= OldVisExp;
end;

{ 1.56 EXT-A1 (B1): symbol_extras.noreturn for the routines of the file, run once after the walk.
    NORETURN_DIRECTIVE  the declaration carries `noreturn` (Directives already holds the token:
                        the grammar's kNoreturn procAttribute)
    NORETURN_KNOWN      no directive, but a FREE routine the RTL documents as never returning,
                        matched by its unit-qualified name -- the library-DB fact: the row lands
                        when the library DB indexes System / SysUtils / Windows. `Halt` and
                        `RunError` are compiler intrinsics with no declaration to carry a row;
                        their System._Halt / _Halt0 / _RunError workers are listed instead.
  Methods are never NORETURN_KNOWN (a same-named method of another class may return). }
procedure EmitNoReturnExtras(const AState: TWalkState);
const
  NO_RETURN_TOKEN = 'noreturn';
  KNOWN_NORETURN: array[0..15] of string = (
    'system.halt', 'system.runerror', 'system._halt', 'system._halt0', 'system._runerror', 'system.error',
    'system.sysutils.abort', 'sysutils.abort',
    'system.sysutils.raiselastoserror', 'sysutils.raiselastoserror',
    'system.sysutils.raiselastwin32error', 'sysutils.raiselastwin32error',
    'system.sysutils.outofmemoryerror', 'sysutils.outofmemoryerror',
    'winapi.windows.exitprocess', 'windows.exitprocess');
var
  I  : Integer;
  Sym: TSymbol;
begin
  for I:= 0 to AState.Symbols.Count - 1 do
  begin
    Sym:= AState.Symbols[I];
    if Sym.Kind not in [skProcedure, skFunction, skMethod] then Continue;
    if MatchText(NO_RETURN_TOKEN, SplitString(Sym.Directives, ' ')) then
      AState.AddExtra(I, NORETURN_DIRECTIVE, 0, False, PARAM_MODE_VALUE, -1)
    else if (Sym.Kind <> skMethod) and MatchStr(LowerCase(Sym.QualifiedName), KNOWN_NORETURN) then
      AState.AddExtra(I, NORETURN_KNOWN, 0, False, PARAM_MODE_VALUE, -1);
  end;
end;

procedure Walk(const ANode: TTSNode; const AState: TWalkState; AParentSymbolIdx: Integer; const AParentQualifiedName: string);
var
  NodeType : string ;
  i        : Integer;
  IsInClass: Boolean;

  // A paren-less call in STATEMENT position: `Foo;` (identifier) or
  // `Obj.Foo;` (exprDot -- the rhs is the callee). Anything else (an exprCall
  // emits its own ref when Walk reaches it) contributes nothing here.
  // REF_KIND_CALL (T3i): see EmitCallReference's note -- one declaration.
  procedure EmitStatementCall(const AExpr: TTSNode);
  var
    RhsNode: TTSNode;
    Before : Integer;
  begin
    Before:= AState.References.Count;
    if AExpr.NodeType = 'identifier' then AState.EmitRef(REF_KIND_CALL, NodeText(AExpr, AState.Source), AExpr)
    else if AExpr.NodeType = 'exprDot' then
    begin
      RhsNode:= AExpr.ChildByField('rhs');
      if not RhsNode.IsNull then
        AState.EmitRef(REF_KIND_CALL, NodeText(RhsNode, AState.Source), RhsNode, ReceiverTextOf(AExpr, AState.Source)); { T-11 }
    end;
    AState.AddArgCount(Before, 0, 0); { 1.63 X6-5: `Foo;` / `Obj.Foo;` -- no argument list }
  end;

  { An if-EXPRESSION sitting in STATEMENT position. Delphi 13's inline
    `if C then A else B` conflicts with the if-statement in the grammar
    ([$.exprIf, $.statementTr]), and when BOTH branches are expressions GLR
    keeps the expression reading. Dumped against tree_sitter_delphi13:
        `if A = B then Foo else Bar;`
        -> (statement (exprIf condition: (exprBinary ..)
                              then: (identifier) else: (identifier)))
    while `if F then Foo;` is (if .. then: (statement (identifier))). An
    expression statement can only be a call, so each branch IS a statement and
    gets the statement-call treatment -- recursively, since `else if` nests
    another exprIf in the else slot. The condition is an ordinary expression:
    a bare identifier there is a 'read' (the B3 ambiguity, under the same
    EmitUsageRefs gate), anything else is
    reached by Walk. The branches are NOT handed to Walk's exprIf arm in
    EmitExpressionIdentReads, which would add a 'read' at the same span as
    the call (the co-located duplicate shape, register E1).
    Pinned by tests\autotest\run_bare_call_in_exprif_refs.ps1. }
  procedure WalkStatementExprIf(const AExprIf: TTSNode);
  var
    Cond  : TTSNode;
    Branch: TTSNode;
  begin
    Cond:= AExprIf.ChildByField('condition');
    if (not Cond.IsNull) and (Cond.NodeType = 'identifier') then
    begin
      if AState.EmitUsageRefs then AState.EmitRef('read', NodeText(Cond, AState.Source), Cond); // same gate as B3
    end
    else Walk(Cond, AState, AParentSymbolIdx, AParentQualifiedName);
    for var Slot in ['then', 'else'] do
    begin
      Branch:= AExprIf.ChildByField(Slot);
      if Branch.IsNull then Continue;
      if Branch.NodeType = 'exprIf' then WalkStatementExprIf(Branch)
      else
      begin
        EmitStatementCall(Branch);
        Walk(Branch, AState, AParentSymbolIdx, AParentQualifiedName);
      end;
    end;
  end;

begin
  if ANode.IsNull then Exit;
  NodeType:= ANode.NodeType;

  // v8: Spring4D DI edges. Registrations appear as a `statement` (no-paren fluent
  // chain) or `exprCall` (RegisterInstance<T>(...)); resolutions appear as the rhs
  // of an `assignment` or as a `statement`. Extract+classify the chain here;
  // normal recursion below still emits type_use refs for the type arguments.
  if (NodeType = 'statement') and (ANode.NamedChildCount >= 1) then TryEmitSpringDI(ANode.NamedChild(0), AState)
  else if NodeType = 'assignment' then TryEmitSpringDI(ANode.ChildByField('rhs'), AState)
  else if NodeType = 'exprTpl' then TryEmitResolveInExpression(ANode, AState) { 1.69 EXT-RESOLVE-EXPR }
  else if NodeType = 'inherited' then EmitInheritedReference(ANode, AState); { E-PARSER-NOREFS; recursion below finds nothing more in it }

  { 1.68 EXT168-PARSE2 (P2-1): an inline `var vI: record XA: Integer; end;` statement -- or a declVar of
    an anonymous method's own `var` section, the only declVar the body walk meets (RoutineDepth > 0) --
    inside a routine whose locals were emitted (CurrentRoutineIdx >= 0): EmitRoutineLocals already hung
    the record's members under the local (EmitDeclVar), so walking the `type` child here would emit them
    a second time, under the unit (the old orphan Unit.XA). Every other child is walked as before. }
  var LocalDeclNode: Boolean:= (NodeType = 'varDef') or (NodeType = 'varAssignDef') or ((NodeType = 'declVar') and (AState.RoutineDepth > 0));
  if LocalDeclNode and (AState.CurrentRoutineIdx >= 0) and not InlineRecordIn(ANode.ChildByField('type')).IsNull then
  begin
    for i:= 0 to ANode.NamedChildCount - 1 do
      if InlineRecordIn(ANode.NamedChild(i)).IsNull then Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName)
      else WalkAroundInlineRecord(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName);
    Exit;
  end;

  // 150 X1: each entry of an `exports` clause (`exports Foo, Bar name 'x', U.Baz index 2;`,
  // legal in a library .dpr and in a unit) is a reference to the exported routine: emit it
  // so the resolver binds it and the unused rules stop calling an exported routine dead. Before,
  // the clause emitted NO ref at all (T2 FOUND). 1.52 EXTGAPS2 (HB6): kind REF_KIND_EXPORT, not
  // 'call' -- an export names the routine, it does not call it, so it gets no call edge.
  // A dotted entry names the routine by its LAST segment, receiver = the qualifier (the same
  // shape as a qualified call). Recursion below still walks the name/index expressions.
  if NodeType = 'declExport' then
  begin
    var ExpName:= ANode.NamedChild(0);
    if (not ExpName.IsNull) and (ExpName.NodeType = 'identifier') then
      AState.EmitRef(REF_KIND_EXPORT, NodeText(ExpName, AState.Source), ExpName)
    else if (not ExpName.IsNull) and (ExpName.NodeType = 'genericDot') and (ExpName.NamedChildCount >= 2) then
    begin
      var ExpLeaf:= ExpName.NamedChild(ExpName.NamedChildCount - 1);
      if ExpLeaf.NodeType = 'identifier' then
        AState.EmitRef(REF_KIND_EXPORT, NodeText(ExpLeaf, AState.Source), ExpLeaf,
          NodeText(ExpName.NamedChild(0), AState.Source));
    end;
  end;

  if NodeType = 'unit' then
  begin
    WalkUnit(ANode, AState);
    Exit;
  end;

  // v0.40.4: .dpr and .dpk roots also carry a top-level declUses.
  // Section is uusProgram or uusPackage respectively.
  // 150 EX3: the root also emits its own symbol (kind program / package), named by
  // its moduleName or, for a headerless .dpr (`begin end.` is a whole program to
  // dcc), by the file name; every top-level declaration is parented to it and
  // qualified by it (`Ex3App.COne`), the way WalkUnit parents a unit's. Before,
  // program-level const / var / routines had parent_id NULL and the resolver's
  // unit-level value table (parent kind unit) never held them (RB1 P1/P2).
  // 150 T2 (G3): a `library X;` .dpr (a DLL project) is the same root to dcc: it gets a
  // skProgram symbol (no skLibrary kind exists; every reader that accepts a program root
  // then accepts it) and its uses clause is walked as uusProgram. Before, a library root had
  // no symbol, parent_id NULL decls and NO unit_uses rows.
  if (NodeType = 'program') or (NodeType = 'package') or (NodeType = 'library') then
  begin
    var ProgName: string:= '';
    var ProgQName: string:= AParentQualifiedName;
    var ProgMod:= FindNamedChildOfType(ANode, 'moduleName');
    if not ProgMod.IsNull then ProgName:= StripModuleNameWhitespace(NodeText(ProgMod, AState.Source));
    if ProgName = '' then ProgName:= AState.FileStem;
    if ProgName <> '' then
    begin
      AState.CurrentSection:= '';
      AParentSymbolIdx:= AState.Emit(if NodeType = 'package' then skPackage else skProgram, ProgName, ProgName, -1, ANode);
      ProgQName:= ProgName;
    end;
    for i:= 0 to ANode.NamedChildCount - 1 do
    begin
      var SectChild:= ANode.NamedChild(i);
      if SectChild.NodeType = 'declUses' then
      begin
        if NodeType = 'package' then WalkUsesClause(SectChild, AState, uusPackage)
        else WalkUsesClause(SectChild, AState, uusProgram);
      end
      { 1.68 EXT168-GH28DPK (GitHub #28): a package's `contains` list is its member units, walked like
        a .dpr uses clause (declUsesUnit children, `in '<path>'` kept) under section uusPackage.
        `requires` names packages, not units, and stays out. }
      else if (NodeType = 'package') and (SectChild.NodeType = 'declContains') then WalkUsesClause(SectChild, AState, uusPackage);
    end;
    for i:= 0 to ANode.NamedChildCount - 1 do
      if (ANode.NamedChild(i).NodeType = 'block') and (AParentSymbolIdx >= 0) then
        WalkSectionBody(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentSymbolIdx, ProgQName)
      else Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, ProgQName);
    Exit;
  end; // if

  // v151 GR11: members after a complete short class (classBodyOrphan, grammar v1.4.11) belong
  // to that class: walked under it, its declaration span widened to their `end;`, visibility
  // saved and restored exactly as TryWalkClassOrRecord does. Without an owner they fall
  // through to the default recurse, as before.
  if NodeType = 'classBodyOrphan' then
  begin
    var OrphanOwner:= ClassBodyOrphanOwner(ANode, AState, AParentQualifiedName);
    if OrphanOwner >= 0 then
    begin
      var OwnerSym:= AState.Symbols[OrphanOwner];
      OwnerSym.EndLine:= Integer(ANode.EndPoint.row   ) + 1;
      OwnerSym.EndCol := NodeEndCharCol(ANode, AState.Source);
      AState.Symbols[OrphanOwner]:= OwnerSym;
      var OrphanOldVis:= AState.CurrentVisibility;
      var OrphanOldVisExp:= AState.CurrentVisExplicit;
      AState.CurrentVisibility := 'public';
      AState.CurrentVisExplicit:= False;
      for i:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(i), AState, OrphanOwner, OwnerSym.QualifiedName);
      AState.CurrentVisibility := OrphanOldVis;
      AState.CurrentVisExplicit:= OrphanOldVisExp;
      Exit;
    end;
  end;

  // declType wrapping a class/record/interface/enum declaration. Try each
  // shape in order; the first matching handler returns true and we're done.
  if NodeType = 'declType' then
  begin
    { A CLASS/RECORD attribute (`[TestFixture]`, `[Entity]`) hangs off the
      declType as child 0, and EVERY Try* handler below Exits without walking
      it -- each claims the shape it recognises and returns. So the rttiAttributes
      subtree is visited here, before the dispatch, or not at all.

      Measured: with only the rttiAttributes branch added, a DUnitX fixture
      emitted attribute refs for the three METHOD attributes and none for the
      `[TestFixture]` on the class -- a partial fix that would have looked
      complete, since "no rows" and "no attributes" are indistinguishable from
      the outside. That is the same shape as the dead branch this replaces. }
    for i:= 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(i).NodeType = 'rttiAttributes' then
        Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName);
    { 1.51.1 EXT (B26): same reason, the name's generic constraints -- no Try* handler walks the name. }
    var TypeNameNode:= ANode.ChildByField('name');
    if (not TypeNameNode.IsNull) and (TypeNameNode.NodeType = 'genericTpl') then EmitGenericConstraintRefs(TypeNameNode, AState, 0);

    if TryWalkInterface    (ANode, AState, AParentSymbolIdx, AParentQualifiedName) then Exit;
    if TryWalkHelper       (ANode, AState, AParentSymbolIdx, AParentQualifiedName) then Exit; { v15: declHelper is distinct from declClass -- must be tried first or its target typeref gets grabbed by TryWalkAlias }
    if TryWalkClassOrRecord(ANode, AState, AParentSymbolIdx, AParentQualifiedName) then Exit;
    if TryWalkEnum         (ANode, AState, AParentSymbolIdx, AParentQualifiedName) then Exit;
    if TryWalkStrongAlias  (ANode, AState, AParentSymbolIdx, AParentQualifiedName) then Exit; { INBOX 2.11: gated on the `type` KEYWORD, so it claims only the strong form -- shapes nothing else emits }
    if TryWalkProcType     (ANode, AState, AParentSymbolIdx, AParentQualifiedName) then Exit; { INBOX 2.1: before TryWalkAlias -- a declProcRef's ARGUMENTS contain typerefs that TryWalkAlias would otherwise grab as the alias target }
    if TryWalkAlias        (ANode, AState, AParentSymbolIdx, AParentQualifiedName) then Exit; { v11 (M1) }
    { LAST. Everything above has declined, so this claims only shapes that
      produced NO row at all -- measured: a plain alias to a KEYWORD target
      (`= string`), a subrange, an array type and a set type. See its header. }
    var AliasIdx: Integer:= AState.Symbols.Count; { the row TryWalkOtherTypeDecl writes first }
    if TryWalkOtherTypeDecl(ANode, AState, AParentSymbolIdx, AParentQualifiedName) then
    begin
      { MEMBER B2. Every handler above Exits, and this one did too, so the type
        SUBTREE was never walked -- which is why `TArr = array [0..C] of TElem`
        emitted neither a read for C nor a type_use for TElem, while the SAME
        array written as a record/class FIELD emitted the element type (declField
        recurses on purpose, see its own comment below).

        WHY RECURSING HERE CANNOT DOUBLE-EMIT, and why it must stay scoped to
        THIS handler: TryWalkOtherTypeDecl is the last-chance walker and claims,
        by its own header, only "shapes that produced NO row at all" -- a plain
        alias to a keyword target, a subrange, an array type, a set type. There
        is nothing already emitted for it to duplicate. Recursing after
        TryWalkClassOrRecord / TryWalkEnum / TryWalkAlias instead WOULD duplicate
        what they emitted, at an identical span, which is the register-E1 shape
        that once made every resolved call also look unverified. The runner's
        TElemField assertion (exactly 1, not >= 1) is the guard on that. }
      for i:= 0 to ANode.NamedChildCount - 1 do
      begin
        var AliasPart: TTSNode:= ANode.NamedChild(i);
        if AliasPart.NodeType = 'identifier' then Continue; // skip the alias NAME
        { 2.20: `TTab = array[0..1] of record A: Integer; end`: the members hang under TTab }
        var AliasRec: TTSNode:= InlineRecordIn(AliasPart);
        if AliasRec.IsNull then Walk(AliasPart, AState, AParentSymbolIdx, AParentQualifiedName)
        else
        begin
          WalkAroundInlineRecord(AliasPart, AState, AParentSymbolIdx, AParentQualifiedName);
          WalkAnonRecordMembers(AliasRec, AState, AliasIdx, AState.Symbols[AliasIdx].QualifiedName);
        end;
      end;
      Exit;
    end;
    // Nothing claimed it and it has no `type:` wrapper at all -- fall through
    // to the default recurse.
  end;

  // declProc: emit a method (when inside class/record/interface) or a free
  // proc/func otherwise. Then walk children so typerefs in args + return
  // type emit type_use refs.

  if NodeType = 'declProc' then
  begin
    IsInClass:= (AParentSymbolIdx >= 0) and (AParentSymbolIdx < AState.Symbols.Count) and (AState.Symbols[AParentSymbolIdx].Kind in [skClass, skRecord, skInterface]);
    WalkDeclProc(ANode, AState, AParentSymbolIdx, AParentQualifiedName, IsInClass);
    for i:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName);
    Exit;
  end;

  { declField: emit a field symbol per NAME (always inside a class/record/
    interface). declFieldNoSemi is the same list as the LAST field of a section
    written without its `;` (`N3, N4: string end`) and gets the same treatment.

    Lane gaps/multiname: the grammar's `name` field is delimited1, so
    `A1, A2, A3: string;` carries three identifier children under one field
    name, and ChildByField('name') returns only the first -- names 2..n had no
    row, and declFieldNoSemi was never matched at all. Every name before the
    `type` child is a field. The FIRST name keeps the whole-declaration span it
    always had (single-name fields are byte-identical); names 2..n start at
    their own identifier and share the declaration's end and type text.
    Pinned by DLTester DLT.T2g1.MultinameFields. }
  { 1.56 EXT-A1 (B2): the tag field of a variant part; no Exit, the default recursion below
    still walks the part. }
  if NodeType = 'declVariant' then EmitVariantTag(ANode, AState, AParentSymbolIdx, AParentQualifiedName);

  if (NodeType = 'declField') or (NodeType = 'declFieldNoSemi') then
  begin
    var FVariantPart:= VariantBranchOf(ANode); { 1.56 EXT-A1 (B2): 0 outside a variant part }
    var FVariantPath:= VariantPathOf(ANode, AState); { 1.63 FOLD-VREC (F8): '' when no branch holds it }
    var FTypeNode:= ANode.ChildByField('type');
    var FTypeText:= TypeTextOf(ANode, AState.Source);
    var FFirst:= True;
    { 1.68 EXT168-ANONREC: `FData: record ... end;` -- its members hang under the field (the first
      name), see WalkAnonRecordMembers; every other child is walked as before. }
    var FAnonRec:= Default(TTSNode);
    if (not FTypeNode.IsNull) and (FTypeNode.NodeType = 'type') then FAnonRec:= InlineRecordIn(FTypeNode);
    var FFirstIdx  : Integer:= -1;
    var FFirstQName: string := '';
    for i:= 0 to ANode.NamedChildCount - 1 do
    begin
      var FNameNode:= ANode.NamedChild(i);
      if FNameNode.NodeType <> 'identifier' then Continue;
      if (not FTypeNode.IsNull) and
         ((FNameNode.StartPoint.row > FTypeNode.StartPoint.row) or
          ((FNameNode.StartPoint.row = FTypeNode.StartPoint.row) and (FNameNode.StartPoint.column >= FTypeNode.StartPoint.column))) then Break;
      var FName:= NodeText(FNameNode, AState.Source);
      if FName = '' then Continue;
      var FQName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + FName else FName;
      { v22: a FIELD carries vis_explicit too. Wiring only the routine emit
        site left every field in an unlabelled section reading True -- which is
        the wrong answer for exactly the population the column exists to
        describe, since a published component field is the commonest case of
        all. Caught by DLTester DLT.D2b1.DefaultSectionVisibility: DefaultMethod said
        False while FDefaultField, three lines above it in the same section,
        said True. }
      var FIdx:= AState.Emit(skField, FName, FQName, AParentSymbolIdx, ANode, FTypeText, AState.CurrentVisibility,
                             '', False, False, '', '', AState.CurrentVisExplicit);
      if (FVariantPart > 0) or (FVariantPath <> '') then
        AState.AddExtra(FIdx, NORETURN_NONE, FVariantPart, False, PARAM_MODE_VALUE, -1, FVariantPath);
      if not FFirst then
      begin
        var FSym:= AState.Symbols[FIdx];
        FSym.StartLine:= Integer(FNameNode.StartPoint.row   ) + 1;
        FSym.StartCol := NodeStartCharCol(FNameNode, AState.Source);
        AState.Symbols[FIdx]:= FSym;
      end
      else
      begin
        FFirstIdx  := FIdx;
        FFirstQName:= FQName;
        StartPastAttributes(ANode, AState, FIdx);
      end;
      FFirst:= False;
    end;
    EmitInlineEnums(ANode.ChildByField('type'), AState, FFirstIdx, FFirstQName);
    // Walk children so the field's type is visited and emits a type_use ref.
    for i:= 0 to ANode.NamedChildCount - 1 do
    begin
      var FChild:= ANode.NamedChild(i);
      if (not FAnonRec.IsNull) and (FFirstIdx >= 0) and (FChild.NodeType = 'type') then
      begin
        WalkAroundInlineRecord(FChild, AState, AParentSymbolIdx, AParentQualifiedName);
        WalkAnonRecordMembers(FAnonRec, AState, FFirstIdx, FFirstQName);
      end
      else Walk(FChild, AState, AParentSymbolIdx, AParentQualifiedName);
    end;
    Exit;
  end; // if

  // declProp: emit a property symbol.
  if NodeType = 'declProp' then
  begin
    var PNameNode:= ANode.ChildByField('name');
    if not PNameNode.IsNull then
    begin
      var PName:= NodeText(PNameNode, AState.Source);
      if PName <> '' then
      begin
        var PQName: string;
        PQName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + PName else PName;
        { v17 (Task 6/R1): derive the read/write accessor shape from the declProp
          grammar's 'getter' (read) / 'setter' (write) fields
          (tree-sitter-delphi13 grammar.js: seq($.kRead, field('getter', $._ref)) /
          seq($.kWrite, field('setter', $._ref))). read only -> 'ro';
          read+write -> 'rw'; write only -> 'wo'; NEITHER (a bare
          'property Color;' redeclaration) -> '' so it inherits the ancestor's
          accessors at proptree time. Presence alone matters here -- the accessor
          identifier itself is irrelevant to writability. }
        var PHasGet:= not ANode.ChildByField('getter').IsNull;
        var PHasSet:= not ANode.ChildByField('setter').IsNull;
        var PAccess: string;
        if PHasGet and PHasSet then PAccess:= 'rw'
        else if PHasGet then PAccess:= 'ro'
        else if PHasSet then PAccess:= 'wo'
        else PAccess:= ''; // bare redeclaration -> NULL -> inherits ancestor's accessors
        var PDirs:= PropImplementsDirective(ANode, AState.Source);
        if PDirs = '' then PDirs:= PropIndexDirectives(ANode); { E-RENAME-RESIDUE }
        var PIdx: Integer:= AState.Emit(skProperty, PName, PQName, AParentSymbolIdx, ANode, TypeTextOf(ANode, AState.Source), AState.CurrentVisibility, '', False,
                               False, PAccess, PDirs, AState.CurrentVisExplicit); { v22: same reasoning as the field emit above }
        StartPastAttributes(ANode, AState, PIdx);
      end;
    end;
    EmitPropertySpecRefs(ANode, AState, AParentQualifiedName); { E-PARSER-NOREFS }
    var SpecMark:= AState.References.Count;
    // Walk children so the property's type emits a type_use ref.
    for i:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName);
    RetagPropertySpecPaths(ANode, AState, AParentQualifiedName, SpecMark); { 1.51.1 EXT }
    Exit;
  end; // if

  { 2.9 W3-3: the `const` and `type` sections of an anonymous method: their names belong to the enclosing named routine,
    as its variables do (EmitRoutineLocals), not to the unit. }
  if ((NodeType = 'declConsts') or (NodeType = 'declTypes')) and (AState.CurrentRoutineIdx >= 0)
     and (AParentSymbolIdx <> AState.CurrentRoutineIdx) and (ANode.Parent.NodeType = 'lambda') then
  begin
    for i:= 0 to ANode.NamedChildCount - 1 do
      Walk(ANode.NamedChild(i), AState, AState.CurrentRoutineIdx, AState.Symbols[AState.CurrentRoutineIdx].QualifiedName);
    Exit;
  end;

  // declSection: a visibility section inside a class/record/interface body.
  // Record the visibility so the members it contains carry it (UML glyphs),
  // then recurse into those members.
  if NodeType = 'declSection' then
  begin
    var SecExplicit: Boolean;
    AState.CurrentVisibility := VisibilityOfSection(ANode, SecExplicit);
    AState.CurrentVisExplicit:= SecExplicit;
    for i:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName);
    Exit;
  end;

  // declConst: emit a constant symbol.  Covers unit-level const sections,
  // class consts, and resourcestrings (all are `declConst` items under a
  // `declConsts` section).  Without this, "where is this const defined?" could
  // never be answered from the index (resolve-uses).
  if NodeType = 'declConst' then
  begin
    var KIdx  : Integer:= -1; // the constant, and its qualified name, for its inline record's members
    var KOwner: string := '';
    var KNameNode:= ANode.ChildByField('name');
    if not KNameNode.IsNull then
    begin
      var KName:= NodeText(KNameNode, AState.Source);
      if KName <> '' then
      begin
        var KQName: string;
        KQName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + KName else KName;
        { EXT-E4: a TYPED constant (a `type` field) carries the 'typed' modifier;
          the signature text stays as it was, so no consumer re-pins. }
        var KMods: string:= if ANode.ChildByField('type').IsNull then '' else 'typed';
        { 2.5 CLASSCONSTVIS25: a class constant carries its section's visibility, as a field does, BEFORE the typed
          marker ('strict private typed'); readers that took modifiers whole read it through VisibilityOfModifiers. }
        var KInType: Boolean:= (AParentSymbolIdx >= 0) and (AParentSymbolIdx < AState.Symbols.Count) and
          (AState.Symbols[AParentSymbolIdx].Kind in [skClass, skRecord, skInterface]);
        if KInType and (AState.CurrentVisibility <> '') then
          KMods:= if KMods = '' then AState.CurrentVisibility else AState.CurrentVisibility + ' ' + KMods;
        KIdx  := AState.Emit(skConstDecl, KName, KQName, AParentSymbolIdx, ANode, ConstSignatureOf(ANode, AState.Source), KMods,
                             '', False, False, '', '', if KInType then AState.CurrentVisExplicit else True);
        KOwner:= KQName;
      end;
    end;
    EmitInlineEnums(ANode.ChildByField('type'), AState, KIdx, KOwner);
    // Walk children so a typed const's type emits a type_use ref. 1.71: the members of an inline
    // `CA: record ... end = (..)` hang under the constant, as a variable's do (WalkAnonRecordMembers).
    for i:= 0 to ANode.NamedChildCount - 1 do
    begin
      var KChild:= ANode.NamedChild(i);
      var KAnonRec:= Default(TTSNode);
      if (KIdx >= 0) and (KChild.NodeType = 'type') then KAnonRec:= InlineRecordIn(KChild);
      if KAnonRec.IsNull then Walk(KChild, AState, AParentSymbolIdx, AParentQualifiedName)
      else
      begin
        WalkAroundInlineRecord(KChild, AState, AParentSymbolIdx, AParentQualifiedName);
        WalkAnonRecordMembers(KAnonRec, AState, KIdx, KOwner);
      end;
    end;
    Exit;
  end; // if

  // declVar at UNIT level: emit a variable symbol. The sibling of declConst
  // above, and missing until now -- skVarDecl was consumed by the hover/LSP
  // renderers but emitted by nothing, so NO unit-level global was ever a
  // symbol. A "globals unit" (uGlobals: HeaderFields, TagList, EXEDir, ...) was
  // therefore invisible: `query --name` and `find-callers` returned nothing for
  // any of them, and unused-unit-in-uses declared the unit a dead import in
  // every file that used only its globals.
  // Routine locals are NOT reached here -- defProc walks only its `body` child
  // and hands its declVars to EmitRoutineLocals (skLocalVar). The RoutineDepth
  // guard covers the one remaining overlap: Delphi 13 inline body vars
  // (`var X := 1;`), which are locals and must not be emitted as globals.
  if (NodeType = 'declVar') and (AState.RoutineDepth = 0) then
  begin
    // One shared type for every name in this declVar (grouped `X, Y: T`).
    var VTypeText:= TypeTextOf(ANode, AState.Source);
    // Ref-gap E parity with locals: a global's declared type gets a type_use
    // ref so a type rename reaches the declaration site.
    var VTypeField:= ANode.ChildByField('type');
    { 1.68 EXT168-ANONREC: `GVar: record ... end;` -- the members are walked AFTER the names are
      emitted, under the first one (WalkAnonRecordMembers), not here under the unit. }
    var VAnonRec: TTSNode:= InlineRecordIn(VTypeField);
    if not VTypeField.IsNull then
    begin
      var VTyperef:= FindNamedChildOfType(VTypeField, 'typeref');
      if not VTyperef.IsNull then EmitTypeUseReference(VTyperef, AState)
      else if VAnonRec.IsNull then
        { MEMBER B2, the declVar half. FindNamedChildOfType looks only at DIRECT
          named children, so for `GArr: array [0..C] of TElem` it saw declArray,
          found no typeref, and stopped -- leaving the element type AND the const
          in the bound with no ref at all. Walk the subtree instead, which
          reaches the nested typeref (type_use) and the range/declString/
          subrangeType handlers (read).

          The `else` is load-bearing: for a plain `X: TFoo` the branch above
          already emitted, and walking as well would emit a SECOND type_use at
          the identical span. The FIELD is walked, not its children: in
          `G: 0..CMax` the field itself is the subrangeType (no `type` wrapper),
          and its handler is what reads the bounds (1.53 GRAMMAR). }
        Walk(VTypeField, AState, AParentSymbolIdx, AParentQualifiedName);
    end;
    var VFirstIdx  : Integer:= -1;
    var VFirstQName: string := '';
    { 2.5 THREADVARFLAG25: a variable of a `threadvar` block is marked from the tree (the declVars keyword), not
      from the source text, so a conditional or commented-out keyword cannot mislead a reader. }
    var VDirs  : string := '';
    var VClass : Boolean:= False;
    var VBlock : TTSNode:= ANode.Parent;
    if (not VBlock.IsNull) and (VBlock.NodeType = 'declVars') then
      for i:= 0 to VBlock.NamedChildCount - 1 do
        if VBlock.NamedChild(i).NodeType = 'kThreadvar' then VDirs:= VAR_DIRECTIVE_THREADVAR
        else if VBlock.NamedChild(i).NodeType = 'kClass' then VClass:= True;
    for i:= 0 to ANode.NamedChildCount - 1 do
    begin
      var VChild:= ANode.NamedChild(i);
      if VChild.NodeType = 'kAbsolute' then { E-IS-NEVER-TRUE: see EmitAbsoluteTarget }
      begin
        EmitAbsoluteTarget(ANode, i, AState);
        Break;
      end;
      if VChild.NodeType <> 'identifier' then Continue; // the type lives under 'type'
      var VName:= NodeText(VChild, AState.Source);
      if VName = '' then Continue;
      var VQName: string;
      VQName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + VName else VName;
      { 2.5 CLASSCONSTVIS25: a class var carries its section's visibility, as a field does (modifiers stayed ''). }
      var VInType: Boolean:= (AParentSymbolIdx >= 0) and (AParentSymbolIdx < AState.Symbols.Count) and
        (AState.Symbols[AParentSymbolIdx].Kind in [skClass, skRecord, skInterface]);
      { 2.16: `private var FOne: Integer;` is a field; only `class var` is a variable of the type }
      var VIdx: Integer:= AState.Emit(if VInType and not VClass then skField else skVarDecl, VName, VQName, AParentSymbolIdx, VChild, VTypeText, if VInType then AState.CurrentVisibility else '',
                             '', False, False, '', VDirs, if VInType then AState.CurrentVisExplicit else True);
      if VFirstIdx < 0 then
      begin
        VFirstIdx  := VIdx;
        VFirstQName:= VQName;
      end;
    end;
    EmitInlineEnums(VTypeField, AState, VFirstIdx, VFirstQName);
    if not VAnonRec.IsNull then
    begin
      if VFirstIdx >= 0 then
      begin
        WalkAroundInlineRecord(VTypeField, AState, AParentSymbolIdx, AParentQualifiedName);
        WalkAnonRecordMembers(VAnonRec, AState, VFirstIdx, VFirstQName);
      end
      else Walk(VTypeField, AState, AParentSymbolIdx, AParentQualifiedName); { no name: as before }
    end;
    { Lane REFTYPE: `GInit: Integer = RiJ;` -- the initializer is a usage. Only
      the type was walked above, so a global's initial value emitted nothing. }
    for i:= 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(i).NodeType = 'defaultValue' then
        Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName);
    Exit;
  end; // if

  // Implementation bodies. A routine declared in the interface (or class) is the
  // source of truth -- its `header:` defProc must NOT emit a duplicate. BUT a
  // TOP-LEVEL free routine defined ONLY in the implementation section has no such
  // declaration, so without this it would never be a symbol at all (query /
  // find-callers returned nothing). v0.48: emit those implementation-only free
  // routines. Nested locals (RoutineDepth > 0) and method bodies (qualified
  // 'TClass.Method' name) are still skipped -- their decl is the source.
  if NodeType = 'defProc' then
  begin
    { v(PHASE C): THIS routine's own symbol index + qualified name, so the nested
      routines walked at the tail can be parented to IT rather than to the
      enclosing class/unit. -1 while unknown. }
    var SelfIdx  : Integer := -1;
    var SelfQName: string  := '';
    if AState.RoutineDepth = 0 then
    begin
      var HdrNode:= ANode.ChildByField('header');
      if not HdrNode.IsNull then
      begin
        var HdrNameNode:= HdrNode.ChildByField('name');
        if not HdrNameNode.IsNull then
        begin
          // v23: 'TFoo<T>.Bar<U>' -> 'TFoo.Bar'. The declarations are emitted
          // under BARE names, and SetRoutineImplRange / FindRoutineSymbolIndex
          // below match this DOTTED text against QualifiedName, so the dots stay
          // and only each segment's own <...> list is dropped.
          // METHCMT (2.3): read across comments -- `TExceptionManager.{ IDLLExceptionManagerV1 }NotifyModuleLoad`
          // (EurekaLog) named no symbol, so its body had no enclosing routine.
          var HdrName:= StripGenericSegments(DottedNameText(HdrNameNode, AState.Source));
          // Ref-gap E: emit type_use refs for the type sites on a METHOD-impl
          // header (constructor/procedure/function Widget.Use(pParam: Widget): Widget).
          // A method impl header (name is a genericDot, i.e. Class.Method) is
          // NEVER routed through WalkDeclProc below -- that path is gated to free
          // routines (Pos('.')=0) -- so its qualifier, param types, and return
          // type would otherwise go unindexed, and a type-name-prefix rename
          // would leave them on the old name. We handle three sub-sites here:
          //   1. the class QUALIFIER (the 'Widget' before '.Use') -- genericDot lhs;
          //   2. the PARAM types -- walk the 'args' subtree so its typerefs emit;
          //   3. the RETURN type -- walk the 'type' field's typeref.
          // Walk() already emits type_use for every typeref it reaches (and
          // recurses into generics), so routing args/return through it is the
          // DRY way to cover grouped/generic param types too.
          { 1.51.1 EXT: a generic method's name may be a genericTpl around the dotted name. }
          var HdrDotted:= HdrNameNode;
          if HdrDotted.NodeType = 'genericTpl' then HdrDotted:= HdrDotted.ChildByField('entity');
          if (not HdrDotted.IsNull) and (HdrDotted.NodeType = 'genericDot') then EmitHeaderQualifierRef(HdrDotted.ChildByField('lhs'), AState);
          { MERGE 2026-10-15: upstream's Ref-gap F (extractor 1.21.0 / 1.21.1) added the
            same emission for implementation-only free routines and for nested
            routines, after WalkDeclProc. This walk subsumes both, so theirs was
            dropped: two emitters would write each type_use row twice. Pinned by
            DLTester DLT.T4cs2.ImplOnlySignatureTypeUses and run_impl_header_type_refs.ps1. }
          { #39 (2026-10-08): the param and return types of EVERY implementation
            header, not only a method's. A free routine's header -- declared in
            the interface or implementation-only -- emitted no type_use for
            them, so `usages` / rename missed `procedure Foo(A: TBar)` in the
            implementation (ULabelReport.PrintLabel's TConfig on ProjectA). }
          var ArgsNode:= HdrNode.ChildByField('args');
          if not ArgsNode.IsNull then Walk(ArgsNode, AState, AParentSymbolIdx, AParentQualifiedName);
          var RetTypeNode:= HdrNode.ChildByField('type');
          if not RetTypeNode.IsNull then Walk(RetTypeNode, AState, AParentSymbolIdx, AParentQualifiedName);
          if (HdrName <> '') and (Pos('.', HdrName) = 0) and not FreeRoutineSymbolExists(AState, HdrName) then
            WalkDeclProc(HdrNode, AState, AParentSymbolIdx, AParentQualifiedName, False);
          { v151 INC: a METHOD body in an include fragment (`procedure THost.Run;` in a .inc
            whose class lives in the host unit) has no declaration in this file, so it had no
            symbol: no locals, no enclosing routine for the refs of its body. Emit it as a
            parentless method named by its full dotted header; the resolver hangs it under
            the host's class. Fragment top level only (AParentSymbolIdx < 0). }
          if (AParentSymbolIdx < 0) and HdrName.Contains('.') and not PendingRoutineDeclExists(AState, HdrName) then
            WalkDeclProc(HdrNode, AState, -1, Copy(HdrName, 1, LastDelimiter('.', HdrName) - 1), True);
          { v9: record this routine's body span on its symbol (decl or the
            impl-only one just emitted above). v(ADP1 Bug B): pass the impl
            header's own signature (built by the same ProcSignatureOf that
            produced the decl's stored Signature) so overloads disambiguate
            by signature, not just name -- see SetRoutineImplRange. }
          if HdrName <> '' then
            SetRoutineImplRange(AState, HdrName, Integer(ANode.StartPoint.row) + 1, Integer(ANode.EndPoint.row) + 1, ProcSignatureOf(HdrNode, AState.Source),
              (HdrNode.ChildCount > 0) and (HdrNode.Child(0).NodeType = 'kClass'), DottedNameText(HdrNameNode, AState.Source));
          { v14 (D5, Task 3) / v23: emit this routine's locals as skLocalVar
            symbols, parented to its (already-emitted) routine symbol, with the
            routine symbol's own unit-qualified name so the local's
            QualifiedName is 'Unit.TClass.Method.VarName'. The classic `var`
            block AND inline declarations (`var X: T := ...;`, `for var I`)
            are both emitted -- see EmitRoutineLocals. The nested arm below
            makes the SAME call for a nested routine (spec N1); the walk stops
            at a nested defProc so nothing leaks upward (spec N3). The earlier
            comment here claimed "a nested proc is never walked here, so its
            locals do not leak" -- that was written before Phase C made nested
            routines symbols in their own right, and it became the bug's own
            documentation: 738 nested routines, 0 with a local. }
          if HdrName <> '' then
          begin
            var RoutineIdx:= FindRoutineSymbolIndex(AState, HdrName, Integer(ANode.StartPoint.row) + 1);
            if RoutineIdx >= 0 then
            begin
              MergeImplHeaderNoReturn(AState, RoutineIdx, Integer(ANode.StartPoint.row) + 1, HdrNode);
              EmitRoutineLocals(ANode, AState, RoutineIdx, AState.Symbols[RoutineIdx].QualifiedName);
              SelfIdx  := RoutineIdx;
              SelfQName:= AState.Symbols[RoutineIdx].QualifiedName;
            end;
          end;
        end;
      end;
    end // if RoutineDepth = 0
    else
    begin
      { v(PHASE C): a NESTED routine now emits a symbol of its own.
        `query --name EmitTagged` returned 0 matches for a real function at
        src\doc\DRagLint.Doc.Regions.pas:1882 purely because it is declared
        inside another routine, and on YADF 4,005 unresolved call refs name no
        symbol anywhere -- StartsWordCI (93 refs) and EndsWordCI (62) among them,
        both nested.

        PARENTED TO THE ENCLOSING ROUTINE, which is what AParentSymbolIdx already
        is here: the nested-walk loop at the tail of this arm passes SelfIdx
        down. So the qualified name comes out as Unit.Outer.Nested, and THAT is
        the whole point -- YADF.Layout.pas declares StartsWordCI three times
        (1925, 2351, 2900), each local to a different routine. They are three
        distinct routines sharing a name, exactly as the compiler sees them:
        an unqualified identifier resolves innermost-first, so each call site
        sees only its own. A flat name-keyed symbol cannot represent that.

        NO FreeRoutineSymbolExists DEDUP, deliberately -- that guard exists to
        stop an implementation-only free routine duplicating its own interface
        declaration, and applying it here would collapse the twins above into
        one symbol.

        The impl range is stamped DIRECTLY on the returned index rather than
        through SetRoutineImplRange, which matches by NAME across the whole
        symbol list: with nested routines now present, a name match is no longer
        unique and could stamp the wrong symbol.

        Section comes from AState and is 'implementation' here, which is what
        keeps these out of `document --unit/--project` -- DRagLint.Doc.Batch
        gates the public surface on Section='interface'. `document --qname` still
        reaches them, so documenting one on purpose remains possible. }
      var NHdr:= ANode.ChildByField('header');
      if not NHdr.IsNull then
      begin
        var NNameNode:= NHdr.ChildByField('name');
        if not NNameNode.IsNull then
        begin
          var NName:= NodeText(NNameNode, AState.Source);
          if (NName <> '') and (Pos('.', NName) = 0) then
          begin
            SelfIdx:= WalkDeclProc(NHdr, AState, AParentSymbolIdx, AParentQualifiedName, False);
            if SelfIdx >= 0 then
            begin
              SelfQName:= AState.Symbols[SelfIdx].QualifiedName;
              var NSym:= AState.Symbols[SelfIdx];
              NSym.ImplStartLine:= Integer(ANode.StartPoint.row) + 1;
              NSym.ImplEndLine  := Integer(ANode.EndPoint.row) + 1;
              AState.Symbols[SelfIdx]:= NSym;
              EmitRoutineLocals(ANode, AState, SelfIdx, SelfQName);   // v23 (spec N1/N2)
            end;
            // #39: a nested routine's param and return types, as on a top-level header.
            var NArgs:= NHdr.ChildByField('args');
            if not NArgs.IsNull then Walk(NArgs, AState, AParentSymbolIdx, AParentQualifiedName);
            var NRet:= NHdr.ChildByField('type');
            if not NRet.IsNull then Walk(NRet, AState, AParentSymbolIdx, AParentQualifiedName);
          end;
        end;
      end;
    end; // else (nested)
    { W5-ext (N-04): a routine's own `type` and `const` sections are siblings of
      its declVars, like nested routines -- and nothing walked them. A local
      enum's values, a local record, a local const: no symbol, and every typeref
      and const expression inside them lost its ref. Walked here with THIS
      routine as the parent, so the names qualify as Unit.Routine.TLocal(.value),
      the shape EmitRoutineLocals gives local vars. A nested routine's sections
      are its own defProc's children and are reached by the nested walk below,
      parented to it. No routine symbol (SelfIdx < 0) -> skipped: a parent of the
      class or unit would publish a local name at the wrong scope.
      Guard: DLTester DLT.T4gs1.RoutineLocalDecls. }
    if SelfIdx >= 0 then
      for i:= 0 to ANode.NamedChildCount - 1 do
        if (ANode.NamedChild(i).NodeType = 'declTypes') or (ANode.NamedChild(i).NodeType = 'declConsts') then
          Walk(ANode.NamedChild(i), AState, SelfIdx, SelfQName);
    var BodyNode:= ANode.ChildByField('body');
    if not BodyNode.IsNull then
    begin
      Inc(AState.RoutineDepth);
      var SavedRoutineIdx:= AState.CurrentRoutineIdx;
      AState.CurrentRoutineIdx:= SelfIdx;
      try
        Walk(BodyNode, AState, AParentSymbolIdx, AParentQualifiedName);
      finally
        AState.CurrentRoutineIdx:= SavedRoutineIdx;
        Dec(AState.RoutineDepth);
      end;
    end;
    { NESTED ROUTINES. In Pascal a local procedure/function lives in the
      DECLARATION part -- before `begin` -- so it is a sibling of declVars, NOT a
      child of `body`. Walking only `body` therefore never entered a nested
      routine, and every call made inside one was invisible to the reference
      index: `SamePathFolder`, called once from inside a local function, had ZERO
      ref rows, so unused-public-symbol called live code dead public API and
      find-callers / impact / the call graph under-reported for any unit using
      local functions -- an idiomatic Delphi pattern, and commonest in exactly
      the large routines people most want a call graph for.

      Walked at RoutineDepth > 0. Originally that depth only collected the
      nested routine's REFERENCES (what the reference-derived rules were
      missing); since Phase C a nested routine IS a symbol of its own,
      qualified by its enclosing routine (Unit.Outer.Nested -- see the Walk
      call below), and its locals are emitted by EmitRoutineLocals from the
      nested arm, parented to the nested symbol so they never leak into the
      enclosing routine. }
    for i:= 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(i).NodeType = 'defProc' then
      begin
        Inc(AState.RoutineDepth);
        try
          { v(PHASE C): pass THIS routine down as the parent, so the nested
            routine's symbol is qualified by it (Unit.Outer.Nested) instead of by
            the enclosing class/unit. Falls back to the old parent when this
            routine emitted no symbol of its own, which keeps a nested routine
            reachable even inside a method body whose decl lives elsewhere. }
          if SelfIdx >= 0 then
            Walk(ANode.NamedChild(i), AState, SelfIdx, SelfQName)
          else
            Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName);
        finally
          Dec(AState.RoutineDepth);
        end;
      end;
    Exit;
  end; // if

  // Call expression: emit a reference for the callee name. Walk into args for
  // nested calls.
  if NodeType = 'exprCall' then
  begin
    var CallRefCount:= AState.References.Count;
    EmitCallReference(ANode, AState);
    { 1.56 EXT-A1 (C-1): literal arguments, keyed by the call ref just emitted. }
    if AState.References.Count > CallRefCount then EmitCallLiteralArgs(ANode, AState, AState.References.Last, False);
    AState.AddArgCount(CallRefCount, Length(CallArgNodes(ANode)), 1); { 1.63 X6-5 }
    for i:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName);
    Exit;
  end;

  // v0.40.5: bare statement-level procedure call (no parens). Pascal accepts
  //   foo;
  //   self.foo;
  //   obj.method;
  // The grammar parses these as `statement -> identifier|exprDot`. Without
  // emitting a ref here, find-callers misses every paren-less call -- the
  // common idiom for stateful procedures (RepointJobHeaderToFolder; etc).
  if NodeType = 'statement' then
  begin
    if (ANode.NamedChildCount >= 1) and (ANode.NamedChild(0).NodeType = 'exprIf') then
      WalkStatementExprIf(ANode.NamedChild(0))
    else
    begin
      if ANode.NamedChildCount >= 1 then EmitStatementCall(ANode.NamedChild(0));
      for i:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName);
    end;
    Exit;
  end; // if

  // Type reference: emits a kind='type_use' reference and keeps walking
  // (typerefs can be nested in generic args).
  { `array [TSomeEnum] of X` -- the INDEX type is a BARE identifier child of
    declArray, not a typeref (dumped: `(declArray (kArray) (identifier) (kOf)
    (type (typeref (identifier))))`), so no handler ever saw it. It names a TYPE,
    so the kind is type_use and the emitter is EmitTypeExprRefs, NOT the 'read'
    path B1 uses. `set of X` needs nothing -- its element already is a typeref.
    Deliberately does NOT Exit: the range and the element type below it still
    need the default recursion. }
  if NodeType = 'declArray' then
    for i:= 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(i).NodeType = 'identifier' then
        EmitTypeExprRefs(ANode.NamedChild(i), AState, 0);

  if NodeType = 'typeref' then
  begin
    EmitTypeUseReference(ANode, AState);
    for i:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName);
    Exit;
  end;

  // Ref-gap E: emit a type_use for the RHS type of an is/as test
  // (X is Widget). Gated to operator kIs/kAs so it does NOT fire on
  // arithmetic/comparison exprBinary nodes; RHS must be a bare identifier
  // (a type name), not a nested expression. No Exit -- the default recursion
  // below still walks lhs + children.
  // 149 GA E1: since grammar v1.4.5 the right of `is` is a TYPE node for a
  // generic type (typerefTpl): `X is TList<Integer>` emits its type uses through
  // EmitTypeExprRefs. The DOTTED form (typerefDot, `X is Unit.TFoo`) is left out on
  // purpose: it never emitted a ref, and a bare type_use there turns the cycle
  // planner's qualified-ref refusal into class-ref (run_cyclefix_r2 f8) -- 150 row.
  // 150 EX3 (INT-E1b, parser half): the dotted form now emits too, in the SAME shape
  // as every other dotted type use (`var X: Unit.TFoo`): name_text = the type's own
  // name, span = that name, so the unit qualifier is the source text left of the span
  // (char before start_col is '.'). The cycle planner's half (check qualified-ref before
  // class-ref) is lane CY1's; until it lands run_cyclefix_r2 f8 is expected RED.
  if NodeType = 'exprBinary' then
  begin
    var OpNode:= ANode.ChildByField('operator');
    if (not OpNode.IsNull) and ((OpNode.NodeType = 'kIs') or (OpNode.NodeType = 'kAs')) then
    begin
      var RhsNode:= ANode.ChildByField('rhs');
      if (not RhsNode.IsNull) and (RhsNode.NodeType = 'identifier') then
        AState.EmitRef('type_use', NodeText(RhsNode, AState.Source), RhsNode)
      else if (not RhsNode.IsNull) and (OpNode.NodeType = 'kIs') and
        ((RhsNode.NodeType = 'typerefTpl') or (RhsNode.NodeType = 'typerefDot')) then
        EmitTypeExprRefs(RhsNode, AState, 0);
    end;
  end;

  { XT-RAISE: raise / handler facts (deep scan only, the same gate as the
    'read' the raise already gets). Additive arms, no Exit: the default
    recursion and every existing handler still see these nodes. }
  if NodeType = 'exceptionHandler' then EmitHandlerVarSymbol(ANode, AState);
  if AState.EmitUsageRefs then
  begin
    if NodeType = 'raise' then EmitRaiseReference(ANode, AState)
    else if NodeType = 'exceptionHandler' then EmitHandlerReference(ANode, AState)
    else if NodeType = 'try' then EmitBareExceptReference(ANode, AState);
  end;

  // v0.42: identifier usage references (deep scan only). Captures variable /
  // component / property usages so Find-Usages works beyond calls. Each handler
  // still recurses, so nested expressions are fully covered.
  if AState.EmitUsageRefs then
  begin
    { E-RENAME-RESIDUE (1.52): every subscript gets its index-access ref; no Exit, the arms below and the
      default recursion still see the node. }
    if NodeType = 'exprSubscript' then
    begin
      var SubRefCount:= AState.References.Count;
      EmitIndexAccessRef(ANode, AState);
      { 1.56 EXT-A1 (C-1): `DS.FieldValues['X']` -- keyed by the index-access ref just emitted. }
      if AState.References.Count > SubRefCount then EmitCallLiteralArgs(ANode, AState, AState.References.Last, True);
    end;
    // Member access `obj.Member` -> the BASE identifier is a usage of `obj`
    // (the dxDBGrid1 case). The member itself is captured as call/type_use
    // elsewhere; we don't re-emit it here.
    if NodeType = 'exprDot' then
    begin
      var L:= ANode.ChildByField('lhs');
      { A GENERIC receiver -- `TList<Integer>.Create` -- arrives as an exprTpl,
        never an identifier, and all three gates below test for 'identifier'.
        So both the receiver read AND the member-access were dropped for every
        construction of a generic type, while the non-generic
        `TStringList.Create` on the next line emitted both.

        Shape, from the real tree:
          (exprDot lhs: (exprTpl entity: (identifier) | (exprDot .. rhs: id)
                                 (kLt) args: (typeref ..) (kGt))
                   operator: (kDot) rhs: (identifier))

        Reduce the exprTpl to its base type identifier and let the EXISTING
        gates run on that. The type ARGUMENTS are deliberately not emitted here:
        in the expression form they are plain `typeref` children, which Walk's
        own recursion below already reaches -- emitting them here too would
        double-count them. }
      if (not L.IsNull) and (L.NodeType = 'exprTpl') then
      begin
        var TplEnt:= L.ChildByField('entity');
        if not TplEnt.IsNull then
        begin
          if TplEnt.NodeType = 'identifier' then L:= TplEnt
          else if TplEnt.NodeType = 'exprDot' then
          begin
            var TplRhs:= TplEnt.ChildByField('rhs');
            if (not TplRhs.IsNull) and (TplRhs.NodeType = 'identifier') then L:= TplRhs;
          end;
        end;
      end;
      if (not L.IsNull) and (L.NodeType = 'identifier') then AState.EmitRef('read', NodeText(L, AState.Source), L);
      // Ref-gap D: capture the MEMBER of a Self.-qualified access (Self.field) as a
      // read of the field. Gated to lhs = Self so we do NOT flood refs with every
      // obj.Method / obj.Prop member access.
      if (not L.IsNull) and (L.NodeType = 'identifier') and SameText(Trim(NodeText(L, AState.Source)), 'Self') then
      begin
        var R:= ANode.ChildByField('rhs');
        { N-05: record the receiver. Inside `with P do ... Self.X`, a bare X binds
          to P while Self.X is the routine's own member; without receiver_text the
          two rows were indistinguishable and consumers re-read the source text. }
        if (not R.IsNull) and (R.NodeType = 'identifier') then AState.EmitRef('read', NodeText(R, AState.Source), R, 'Self');
      end;
      // Ref-gap G: capture the MEMBER of a NON-Self dotted access (obj.Member) as a
      // 'member-access' ref, so the component-conversion applier can find instance-
      // scoped property/event access sites to rewrite. Complement of ref-gap D's
      // Self. gate: lhs must be a plain identifier and NOT Self (Self is D's 'read'),
      // and rhs must be a plain identifier. Chained (a.b.Member), call (f().Member),
      // and indexed (arr[i].Member) receivers are excluded -- each exprDot LEVEL with
      // a plain-identifier lhs emits its own member-access via the recursion below;
      // complex receivers are the future expression stage's problem (chained: G2
      // below; indexed: G3 below, B-13 2026-10-19). A DISTINCT kind
      // ('member-access') keeps existing read/write/type_use consumers untouched.
      if (not L.IsNull) and (L.NodeType = 'identifier')
         and (not SameText(Trim(NodeText(L, AState.Source)), 'Self')) then
      begin
        var RG:= ANode.ChildByField('rhs');
        if (not RG.IsNull) and (RG.NodeType = 'identifier') then
          AState.EmitRef('member-access', NodeText(RG, AState.Source), RG, ReceiverTextOf(ANode, AState.Source));
      end;
      // Ref-gap G2 (2026-09-10): the same capture when the receiver is itself a
      // dotted chain of identifiers -- `A.B.C.Proc`. G above handles only a
      // plain-identifier lhs, and its comment argues the deeper levels are
      // covered "via the recursion below". They are not: the recursion emits a
      // ref for each level's OWN rhs, so `A.B.C.Proc` yields `read A` and
      // `member-access B` and loses `C` and `Proc` entirely.
      //
      // A UNIT-QUALIFIED reference is exactly that shape. MEASURED on the
      // plugin index: `GAfterSaveFanOutHook:= NotifyFanOutSave` recorded a
      // caller, while the adjacent
      // `AddWrappedItem(..., DragLint.Plugin.FanOut.InvokeCompileDependents)`
      // recorded NONE -- so `find-callers` answered 0 for a routine that is
      // used, and `unused-public-symbol` fired on it.
      //
      // 'member-access', NOT a call kind, and that is load-bearing:
      // FindCallersByName (behind `find-callers` and, via IsReferenced, behind
      // unused-public-symbol) is KIND-BLIND, so member-access is enough to fix
      // both. Emitting a 'call' would widen the resolver's universe of call
      // edges for a construct that is often not a call at all.
      if (not L.IsNull) and (L.NodeType = 'exprDot') and IsDottedIdentChain(L) then
      begin
        var RG2:= ANode.ChildByField('rhs');
        if (not RG2.IsNull) and (RG2.NodeType = 'identifier') then
          AState.EmitRef('member-access', NodeText(RG2, AState.Source), RG2, ReceiverTextOf(ANode, AState.Source));
      end;
      // Ref-gap G3 (B-13): the same capture when the receiver is INDEXED --
      // `S[First].IsWhiteSpace`, `A[I].Field:= 1`, `A[I].Sub.Leaf`. See
      // IsIndexedMemberReceiver for why; 'member-access' for the reasons G2 gives.
      if IsIndexedMemberReceiver(L) then
      begin
        var RG3:= ANode.ChildByField('rhs');
        if (not RG3.IsNull) and (RG3.NodeType = 'identifier') then
          AState.EmitRef('member-access', NodeText(RG3, AState.Source), RG3, ReceiverTextOf(ANode, AState.Source));
      end;
      // Ref-gap G4 (T-11 R5): the same capture when the receiver is
      // PARENTHESISED -- `(pShape as TBfShape).Name`, `(X as T).A.B`. See
      // IsParenRootedReceiver; 'member-access' for the reasons G2 gives.
      if IsParenRootedReceiver(L) then
      begin
        var RG4:= ANode.ChildByField('rhs');
        if (not RG4.IsNull) and (RG4.NodeType = 'identifier') then
          AState.EmitRef('member-access', NodeText(RG4, AState.Source), RG4, ReceiverTextOf(ANode, AState.Source));
      end;
      // Ref-gap G5 (1.37.0 item 2b): the same capture when the receiver is a
      // HARD CAST -- `TBfShape(pShape).Name`, `T(X).A.B`. See
      // IsHardCastRootedReceiver; the resolver tells a cast from a call.
      if IsHardCastRootedReceiver(L) then
      begin
        var RG5:= ANode.ChildByField('rhs');
        if (not RG5.IsNull) and (RG5.NodeType = 'identifier') then
          AState.EmitRef('member-access', NodeText(RG5, AState.Source), RG5, ReceiverTextOf(ANode, AState.Source));
      end;
      // E-PARSER-NOREFS: the same capture when the receiver is inherited X.
      if IsInheritedRootedReceiver(L) then
      begin
        var RInh:= ANode.ChildByField('rhs');
        if (not RInh.IsNull) and (RInh.NodeType = 'identifier') then
          AState.EmitRef('member-access', NodeText(RInh, AState.Source), RInh, ReceiverTextOf(ANode, AState.Source));
      end;
      // Ref-gap G6 (lane 145): the same capture when the receiver is any other
      // CALL -- `H.Names().FLeaf`, `F().L`, `O.Mk(x).A.B`. See
      // IsCallRootedReceiver; the resolver types the receiver text (call chain).
      if IsCallRootedReceiver(L) then
      begin
        var RG6:= ANode.ChildByField('rhs');
        if (not RG6.IsNull) and (RG6.NodeType = 'identifier') then
          AState.EmitRef('member-access', NodeText(RG6, AState.Source), RG6, ReceiverTextOf(ANode, AState.Source));
      end;
      for i:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName);
      Exit;
    end;

    // Assignment `X := ...` -> X is written; the RHS recurses as reads.
    if NodeType = 'assignment' then
    begin
      var Lhs:= ANode.ChildByField('lhs');
      { 2.6 ATASSIGN26: `@G := v` writes G. The target takes the place of the whole left side, which is then not walked:
        its walk would add the read of an address back. }
      var StoreTarget: TTSNode:= ProcVarStoreTarget(Lhs, AState);
      var WholeLhs: TTSNode:= Lhs;
      if not StoreTarget.IsNull then Lhs:= StoreTarget;
      { `Self.X := v` WRITES X (2026-09-28, INBOX-self-qualified-field-write-
        indexed-as-read). The exprDot case's ref-gap D branch emits the member of
        every `Self.X` as a READ, whichever side of `:=` it is on, so this left
        side used to index as a read. Emit it here instead -- the `Self` read the
        exprDot case would have emitted, then the member as a write -- and do NOT
        walk the left side below, or ref-gap D would add the read back. Only the
        plain `Self.<identifier>` shape: `Self.FItems[0] := v` is an exprIndex
        left side and keeps whatever the bare `FItems[0] := v` form gets. }
      var SelfMemberLhs:= False;
      if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') then AState.EmitRef('write', NodeText(Lhs, AState.Source), Lhs)
      else if (not Lhs.IsNull) and (Lhs.NodeType = 'exprDot') then
      begin
        var DotBase:= Lhs.ChildByField('lhs');
        var DotMember:= Lhs.ChildByField('rhs');
        if (not DotBase.IsNull) and (DotBase.NodeType = 'identifier')
           and SameText(Trim(NodeText(DotBase, AState.Source)), 'Self')
           and (not DotMember.IsNull) and (DotMember.NodeType = 'identifier') then
        begin
          AState.EmitRef('read', NodeText(DotBase, AState.Source), DotBase);
          AState.EmitRef('write', NodeText(DotMember, AState.Source), DotMember, 'Self');   { N-05 }
          SelfMemberLhs:= True;
        end;
      end;
      EmitWriteThroughRefs(Lhs, AState); { 1.52 EXTP: `edtF1.DataBinding.DataField := v` }
      // Bug B fix: a bare-identifier RHS (`Result := maxItems;`) is a READ of
      // that symbol, but a lone identifier that IS the whole RHS hits no case
      // in the generic recurse below (it is neither exprDot/exprArgs/etc.), so
      // it previously fell through with NO ref emitted. Handle it here, gated
      // strictly to the assignment's own 'rhs' field (confirmed on this same
      // grammar at line ~1114's `TryEmitSpringDI(ANode.ChildByField('rhs'),
      // ...)` for NodeType='assignment') -- this does NOT touch declaration-
      // name or type-name identifiers, which are never reached through this
      // case (Walk visits them via declVar/declProc/declType/typeref cases,
      // not via 'assignment'.rhs).
      var Rhs:= ANode.ChildByField('rhs');
      if (not Rhs.IsNull) and (Rhs.NodeType = 'identifier') then AState.EmitRef('read', NodeText(Rhs, AState.Source), Rhs);
      for i:= 0 to ANode.NamedChildCount - 1 do
      begin
        var Child:= ANode.NamedChild(i);
        { the Self.X left side was fully emitted above, and so was the target of `@X := v` }
        if (SelfMemberLhs or not StoreTarget.IsNull) and (Child.StartByte = WholeLhs.StartByte) and (Child.EndByte = WholeLhs.EndByte) then Continue;
        Walk(Child, AState, AParentSymbolIdx, AParentQualifiedName);
      end;
      Exit;
    end;

    // A bare identifier passed as a call argument is a usage (`Foo(dxDBGrid1)`).
    if NodeType = 'exprArgs' then
    begin
      for i:= 0 to ANode.NamedChildCount - 1 do
      begin
        var Arg:= ANode.NamedChild(i);
        if Arg.NodeType = 'identifier' then AState.EmitRef('read', NodeText(Arg, AState.Source), Arg)
        { Automation named argument Foo(Name := Value) (grammar v1.4.9): the NAME is a label, no ref;
          a bare-identifier VALUE is a read exactly like a positional argument (RG2, wave 150). }
        else if Arg.NodeType = 'exprArgNamed' then
        begin
          var NamedValue:= Arg.ChildByField('value');
          if (not NamedValue.IsNull) and (NamedValue.NodeType = 'identifier') then
            AState.EmitRef('read', NodeText(NamedValue, AState.Source), NamedValue);
        end;
      end;
      for i:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName);
      Exit;
    end;

    { Custom RTTI attribute usage: `[Test]`, `[TestCase('a','1,2')]`, `[Inject]`.

      THE NODE IS `rttiAttributes` -- PLURAL. This branch previously tested
      `NodeType = 'attribute'`, a node type that DOES NOT EXIST in a parsed
      unit: `tools\dumpnode` on a DUnitX fixture reports none, and no index
      anywhere held a single `attribute` row. So the branch was dead from the
      day it was written, and nothing failed, because a ref that is never
      emitted looks exactly like a construct that has none.

      Verified shape (tools\dumpnode, not assumed -- the guessed version of this
      cost a shipped no-op earlier the same day):

        declProc: child[0] rttiAttributes | [Test]
        rttiAttributes: child[1] identifier | Test
        rttiAttributes: child[1] identifier | Test
                        child[4] exprCall   | TestCase('a','1,2')

      One `rttiAttributes` node holds EVERY attribute on the declaration, a bare
      attribute arrives as `identifier`, and a parameterised one as `exprCall`.

      THIS ALSO FIXES A WRONG REF, not just a missing one. Falling through to the
      generic walk made `[TestCase('a','1,2')]` emit a **call** ref, so the index
      recorded the test method as CALLING a routine named `TestCase` -- a
      fabricated edge that `find-callers` would answer with. Measured on a DUnitX
      fixture before this change: `('call', 'TestCase', 11)`.

      ARGUMENTS ARE STILL WALKED, and only the arguments. `[Category(SomeConst)]`
      contains a genuine read of `SomeConst`, so the args subtree keeps its
      ordinary treatment; the ENTITY does not, because it is an attribute name
      rather than a callee. }
    if NodeType = 'rttiAttributes' then
    begin
      for i:= 0 to ANode.NamedChildCount - 1 do
      begin
        var Item:= ANode.NamedChild(i);
        if Item.IsNull then Continue;
        { 1.56 EXT-ATTR: the unit-qualified forms. `[Unit.Scope.Inject]` arrives as an
          `exprDot` item, which no arm took (NO ref at all), and `[Unit.Scope.Named('x')]`
          as an exprCall whose entity is that exprDot, which emitted the whole dotted text
          as the name (a name no declaration has). Both now emit the SAME row as the bare
          form: name_text = the attribute's own name, span = that name, the qualifier is
          the source text left of the span -- the shape of every dotted type use. }
        if (Item.NodeType = 'identifier') or (Item.NodeType = 'exprDot') then
          EmitAttributeNameRef(Item, AState)
        else if Item.NodeType = 'exprCall' then
        begin
          var Ent:= Item.ChildByField('entity');
          if not Ent.IsNull then EmitAttributeNameRef(Ent, AState);
          var Args:= Item.ChildByField('args');
          if not Args.IsNull then
            Walk(Args, AState, AParentSymbolIdx, AParentQualifiedName);
        end;
      end;
      Exit;
    end;

    { B3: an identifier sitting directly in an expression or condition slot --
      which in Pascal is how a parameterless routine is CALLED. See the block
      comment on EmitExpressionIdentReads for why the kind is 'read'. Last in
      this block and it does NOT Exit: every node type it answers to either has
      no other handler at all, or (exprBinary) has one above that deliberately
      falls through to the default recursion. }
    EmitExpressionIdentReads(ANode, AState);
  end; // if

  // Default: recurse into named children
  for i:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(i), AState, AParentSymbolIdx, AParentQualifiedName);
end; // procedure

{ TDelphi13Parser }

constructor TDelphi13Parser.Create;
begin
  inherited Create;
  FLanguage:= tree_sitter_delphi13;
end;

function TDelphi13Parser.LanguageName: string;
begin
  Result:= 'delphi13';
end;

function TDelphi13Parser.FileExtensions: TArray<string>;
begin
  // v0.42: .inc include files are parsed too. They are fragments (no unit
  // header), so symbols defined in them -- e.g. csmRed in CodeSiteMsgTypes.inc,
  // and many RTL/VCL platform consts -- would otherwise be invisible, because
  // tree-sitter does not expand the $INCLUDE directive into the including
  // unit. Walk() recurses into a fragment root and still fires the decl
  // handlers.
  Result:= ['.pas', '.dpr', '.dpk', '.inc'];
end;

// v10: collect every non-empty string literal for the text index.
// kind: 'resourcestring' if under a resourcestring section; 'const' if under a const section;
// 'format' if it carries a % specifier; else 'literal'. SymbolId left 0 (indexer resolves enclosing symbol).
function HarvestStringLiterals(const ARoot: TTSNode; const ASource: TBytes): TArray<TStringLiteral>;
var
  Acc: TList<TStringLiteral>;

  function DecodeLiteral(const ARaw: string): string;
  begin // strip outer quotes, unescape doubled quotes; leave #nn out of scope here
    Result:= ARaw;
    if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then
      Result:= Copy(Result, 2, Length(Result) - 2);
    Result:= StringReplace(Result, '''''', '''', [rfReplaceAll]);
  end;

  { The kind the literals below a declConsts have. const items are 'declConst' under a 'declConsts' section; the section's
    leading text is the 'const' or 'resourcestring' keyword. Asked once per section: 2.10 R6, a climb from every literal
    cost depth * depth parent steps, and a chain of 2000 concatenations took more than ten minutes. }
  function SectionKind(const ASection: TTSNode): string;
  begin
    Result:= if StartsText('resourcestring', TrimLeft(NodeText(ASection, ASource))) then 'resourcestring' else 'const';
  end;

  { AKind: the SectionKind of the nearest section, '' outside of one. }
  function ClassifyKind(const AKind, ADecoded: string): string;
  begin
    Result:= if AKind <> '' then AKind else if ADecoded.Contains('%') then 'format' else 'literal';
  end;
  (* M1b: strip a comment's DELIMITERS, leaving the prose.

     Handles the four Delphi forms, and reports which one it was so the caller
     can tag a triple-slash doc comment differently from the rest:

       /// doc      -> 'doc'
       // line      -> 'comment'
       { block }    -> 'comment'
       paren-star   -> 'comment'

     NOTE THE DELIMITERS ON THIS VERY COMMENT. It is a paren-star comment, not a
     brace one, because it must SHOW a closing brace -- and a closing brace
     inside a brace comment ends it, Delphi having no nested comments. Written
     with braces, this block terminated at the third table row and the rest of it
     was compiled as code (E2029/E1019/E2003 in this unit and in
     Storage.SQLite.pas, caught by the battery). The repo has hit this shape
     before; it is on the scar list.

     A {$...} compiler directive never reaches here: PROBED, not assumed --
     dumpnode over a fixture holding {$R *.dfm}, {$WARN ...} and an
     {$IFDEF}/{$ENDIF} pair reports NO comment node for any of them, only for the
     real comments. The grammar gives directives their own shape, so there is no
     directive noise to filter out and no filter here pretending to do it. *)
  function StripCommentMarkers(const ARaw: string; out AKind: string): string;
  var
    S: string;
  begin
    S    := Trim(ARaw);
    AKind:= 'comment';
    if StartsStr('///', S) then
    begin
      AKind:= 'doc';
      Result:= Trim(Copy(S, 4, MaxInt));
    end
    else if StartsStr('//', S) then Result:= Trim(Copy(S, 3, MaxInt))
    else if StartsStr('(*', S) then
    begin
      Result:= Copy(S, 3, MaxInt);
      if EndsStr('*)', Result) then Result:= Copy(Result, 1, Length(Result) - 2);
      Result:= Trim(Result);
    end
    else if StartsStr('{', S) then
    begin
      Result:= Copy(S, 2, MaxInt);
      if EndsStr('}', Result) then Result:= Copy(Result, 1, Length(Result) - 1);
      Result:= Trim(Result);
    end
    else Result:= S;
  end;

  procedure Visit(const N: TTSNode; const AKind: string);
  var I: Integer; Lit: TStringLiteral; Raw, Dec: string;
  begin
    if N.IsNull then Exit;
    { M1b: body-inline comment prose, so `query --text` can find an error
      message, a TODO or a stale product name that lives in a COMMENT rather
      than in a string. Before this, `query --text "Mahr program"` returned only
      the string-literal hits and every comment occurrence was invisible -- the
      gap the DataCopy marposs audit filed.

      They are rows in string_literals rather than a parallel corpus, which is
      the whole reason this is cheap: the existing string_literals_ai trigger
      already mirrors every insert into BOTH string_fts (unicode61) and
      string_fts_tri (trigram), so comments become searchable by phrase, any-order
      AND substring with no new table, no new trigger and NO SCHEMA_VERSION bump.

      `kind` separates them: 'doc' for `///`, 'comment' for the rest. `query
      --text --kind` filters on it, so a caller who wants only literals can still
      have exactly what they had before. }
    if N.NodeType = 'comment' then
    begin
      Raw:= NodeText(N, ASource);
      Dec:= StripCommentMarkers(Raw, Lit.Kind);
      { An empty or delimiter-only comment carries no prose and would only pad
        the FTS index -- a bare `//` separator line is extremely common. }
      if Trim(Dec) <> '' then
      begin
        Lit.Source   := 'pas';
        Lit.OwnerName:= '';
        Lit.Text     := Dec;
        Lit.Id       := 0;
        Lit.FileId   := 0;
        Lit.SymbolId := 0;
        Lit.StartLine:= Integer(N.StartPoint.Row) + 1;
        Lit.StartCol := NodeStartCharCol(N, ASource);
        Lit.EndLine  := Integer(N.EndPoint.Row) + 1;
        Lit.EndCol   := NodeEndCharCol(N, ASource);
        Acc.Add(Lit);
      end;
      { A comment is a leaf (ChildCount=0 for all four forms, probed), so there
        is nothing below it to walk. }
      Exit;
    end;
    if N.NodeType = 'literalString' then
    begin
      Raw:= NodeText(N, ASource);            // existing helper in this unit
      Dec:= DecodeLiteral(Raw);
      if Dec <> '' then
      begin
        Lit:= Default(TStringLiteral);
        Lit.Source:= 'pas';
        Lit.Kind  := ClassifyKind(AKind, Dec);
        Lit.Text  := Dec;
        Lit.StartLine:= Integer(N.StartPoint.Row) + 1;
        Lit.StartCol := NodeStartCharCol(N, ASource);
        Lit.EndLine  := Integer(N.EndPoint.Row) + 1;
        Lit.EndCol   := NodeEndCharCol(N, ASource);
        Acc.Add(Lit);
      end;
    end;
    var Below: string:= if N.NodeType = 'declConsts' then SectionKind(N) else AKind;
    for I:= 0 to N.ChildCount - 1 do Visit(N.Child(I), Below);
  end;

begin
  Acc:= TList<TStringLiteral>.Create;
  try
    Visit(ARoot, '');
    Result:= Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

{ 1.52 BK-EXTRA (B09, owner ruling 2026-11-18): the attributes table. Every `rttiAttributes`
  list (one node per `[...]`; the items are `identifier` for a bare attribute and `exprCall`
  for one with arguments, see the rttiAttributes branch of Walk) gives one row per item.

  WHICH SYMBOL IT DECORATES. The list hangs off the declaration node it decorates (declType,
  declProc, declField, declArg, declProp ...). The target is the EARLIEST symbol that starts
  inside that declaration, at or after the list -- or exactly at the declaration's own start,
  which is where a routine / type symbol, and a field / property whose attribute has a line of
  its own, begins (so a second stacked list `[A] [B]` still reaches it; a field / property on
  the attribute's line starts past the lists, see StartPastAttributes). Members of a decorated class start later
  than the class, so the class wins. Further names of the same declaration (`[Weak] A, B:
  TObject`, `const [Ref] A, B`) share the target's parent, kind and line and get a row each.
  No symbol (a local variable, an implementation-header parameter) = SymbolIdx -1.

  A SEPARATE pass, not the Walk branch: that branch runs only on a deep scan (EmitUsageRefs),
  and the fact must reach library indexes too. }
function HarvestAttributes(const ARoot: TTSNode; const ASource: TBytes; const ASymbols: TArray<TSymbol>): TArray<TAttributeRow>;
var
  Acc: TList<TAttributeRow>;

  function PosLE(AL1, AC1, AL2, AC2: Integer): Boolean;
  begin
    Result:= (AL1 < AL2) or ((AL1 = AL2) and (AC1 <= AC2));
  end;

  { A further name of the same declaration as ABest: same parent, kind and line, not before it. }
  function IsSameDeclName(const ASym, ABest: TSymbol): Boolean;
  begin
    Result:= (ASym.ParentId = ABest.ParentId) and (ASym.Kind = ABest.Kind) and (ASym.StartLine = ABest.StartLine)
      and (ASym.StartCol >= ABest.StartCol);
  end;

  function TargetsOf(const AList: TTSNode): TArray<Integer>;
  var
    Decl          : TTSNode;
    P             : TTSPoint;
    LL, LC, DL, DC: Integer;
    EL, EC        : Integer;
    I, Best       : Integer;
  begin
    Result:= nil;
    Decl:= AList.Parent;
    if Decl.IsNull then Exit;
    { CHARACTER columns, as the symbols carry: `[A('<non-ASCII>')] [B] X` puts [B] further right in bytes than X in characters. }
    P := AList.StartPoint;
    LL:= Integer(P.Row) + 1;
    LC:= NodeStartCharCol(AList, ASource);
    P := Decl.StartPoint;
    DL:= Integer(P.Row) + 1;
    DC:= NodeStartCharCol(Decl, ASource);
    P := Decl.EndPoint;
    EL:= Integer(P.Row) + 1;
    EC:= NodeEndCharCol(Decl, ASource);
    Best:= -1;
    for I:= 0 to High(ASymbols) do
    begin
      var SL: Integer:= ASymbols[I].StartLine;
      var SC: Integer:= ASymbols[I].StartCol;
      if not (PosLE(LL, LC, SL, SC) or ((SL = DL) and (SC = DC))) then Continue;
      if not PosLE(SL, SC, EL, EC) then Continue;
      if (Best < 0) or not PosLE(ASymbols[Best].StartLine, ASymbols[Best].StartCol, SL, SC) then Best:= I;
    end;
    if Best < 0 then Exit;
    Result:= [Best];
    for I:= 0 to High(ASymbols) do
      if (I <> Best) and IsSameDeclName(ASymbols[I], ASymbols[Best]) and PosLE(ASymbols[I].StartLine, ASymbols[I].StartCol, EL, EC) then
        Result:= Result + [I];
  end;

  procedure AddList(const AList: TTSNode);
  var
    I     : Integer;
    Item  : TTSNode;
    NameN : TTSNode;
    Args  : string;
    Row   : TAttributeRow;
    P     : TTSPoint;
    Target: TArray<Integer>;
  begin
    Target:= TargetsOf(AList);
    if Target = nil then Target:= [-1];
    for I:= 0 to AList.NamedChildCount - 1 do
    begin
      Item:= AList.NamedChild(I);
      if Item.IsNull or (Item.NodeType = 'comment') then Continue;
      NameN:= Item;
      Args := '';
      if Item.NodeType = 'exprCall' then
      begin
        NameN:= Item.ChildByField('entity');
        if NameN.IsNull then NameN:= Item;
        var ArgsN:= Item.ChildByField('args');
        if not ArgsN.IsNull then
        begin
          Args:= Trim(NodeText(ArgsN, ASource));
          if Args.StartsWith('(') and Args.EndsWith(')') then Args:= Trim(Copy(Args, 2, Length(Args) - 2));
        end;
      end;
      Row:= Default(TAttributeRow);
      Row.Name   := NodeText(NameN, ASource);
      Row.ArgText:= Args;
      P      := NameN.StartPoint;
      Row.Line:= Integer(P.Row) + 1;
      Row.Col := Integer(P.Column) + 1;
      if Row.Name = '' then Continue;
      for var T: Integer in Target do
      begin
        Row.SymbolIdx:= T;
        Acc.Add(Row);
      end;
    end;
  end;

  procedure Visit(const N: TTSNode);
  var
    I: Integer;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'rttiAttributes' then
    begin
      AddList(N);
      Exit;
    end;
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end;

begin
  Acc:= TList<TAttributeRow>.Create;
  try
    Visit(ARoot);
    Result:= Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

/// <summary>Appends one diagnostic per ERROR / MISSING node of the tree to ADiags (at most AMaxErrors of them).</summary>
/// <remarks>The nodes come from CollectErrorNodes: any depth, none inside another ERROR node.</remarks>
procedure CollectParseErrors(const ARoot: TTSNode; const AFilePath: string; var ADiags: TArray<string>; AMaxErrors: Integer);
begin
  for var Node: TTSNode in CollectErrorNodes(ARoot, AMaxErrors) do
  begin
    var Pt: TTSPoint:= Node.StartPoint;
    ADiags:= ADiags + [Format('%s(%d,%d): parse error [%s]', [AFilePath, Integer(Pt.row) + 1, Integer(Pt.column) + 1, Node.NodeType])];
  end;
end;

{ ---------------------------------------------------------------------------------------------
  1.63 EXT163-FACTS (CONTRACTS-163 C1): the post-walk pass of X6-1 / X6-2 / X6-3. It reads the
  finished CST once, after Walk, so no Walk branch changes:
    X6-1  refs.access_mode of every 'member-access' ref (REF_ACCESS_*), see V163SetMode callers;
          1.65 X18: also of a 'read' / 'write' ref to a field / property of the method's own class,
          bare or through Self (SetFieldMode / DefaultFieldMode; DLTester DLT.T3s11.V165X18BareFieldMode);
    X6-2  string_exprs: a `+` chain with >= 1 string literal operand, a Format( / FormatSQL( call
          whose format argument is a literal or a constant this file declares;
    X6-3  member_string_writes: `X.Member := <string>`.
  Pinned by DLTester DLT.T3s3.X61MemberMode, DLTester DLT.T3s3.X62Concat,
  DLTester DLT.T3s3.X63SqlText. --------------------------------------------------------------------- }
const
  { X6-1: callees that take every argument by value -- a member path handed to one is READ. Any other
    callee may declare a var / out parameter the parser cannot see: such an argument is
    REF_ACCESS_VAR (a doubt for a reader that needs "read"). Lower case. }
  V163_BY_VALUE_CALLEES: array[0..14] of string = ('assigned', 'ord', 'chr', 'length', 'high', 'low',
    'sizeof', 'inttostr', 'trim', 'sametext', 'copy', 'pos', 'uppercase', 'lowercase', 'exit');
  { X6-1: callees that read AND write their first argument. }
  V163_READWRITE_CALLEES: array[0..3] of string = ('inc', 'dec', 'include', 'exclude');
  { X6-2: callees whose first argument is a format string. }
  V163_FORMAT_CALLEES: array[0..1] of string = ('format', 'formatsql');
  { X6-3: member names recorded even when the right side shows no string (`Q.SQL.Text := F()`):
    the row then says complete = 0, a doubt, instead of "no SQL set here". }
  V163_TEXT_MEMBERS: array[0..3] of string = ('text', 'sql', 'commandtext', 'selectsql');
  { X6-3: (StartByte shl V163_KEY_SHIFT) or EndByte names one CST node. }
  V163_KEY_SHIFT = 32;

type
  { REVFIX B2: one name of a routine scope -- a local constant whose value folds (Foldable, Value), or a
    parameter / local variable / local constant that does not fold and so hides an outer constant. }
  TV163Local = record
    Foldable: Boolean;
    Value   : string ;
    { 1.65 X18: a field or property of a class scope (PushClassScope) -- a bare access to it in a method
      body gets refs.access_mode. False for locals, parameters, methods and constants. }
    IsField : Boolean;
  end;

  TV163Collector = class  // dl:ok high-response@d122 -- REVIEWED 2026-12-01 EXT163-FACTS: one post-walk pass over the CST for three facts (X6-1/2/3) that share the visit, the constant map and the parameter scope; splitting it would duplicate the walk
  private
    FState   : TWalkState;
    FModeIdx : TDictionary<Int64, TArray<Integer>>; { position -> References indexes ('member-access') }
    FBareIdx : TDictionary<Int64, TArray<Integer>>; { 1.65 X18: position -> 'read' / 'write' refs, receiver '' or Self }
    FConsts  : TDictionary<string, string>;         { lower name -> folded string value }
    FConstNm : TDictionary<string, Boolean>;        { lower names this file declares as a constant }
    FConstBad: TDictionary<string, Boolean>;        { REVFIX B2: unit-level names declared twice, values differ }
    FScopes  : TObjectList<TDictionary<string, TV163Local>>; { REVFIX B2: routine scopes, innermost last }
    FClasses : TObjectDictionary<string, TDictionary<string, TV163Local>>; { 1.65 X7: lower class name -> its members }
    FClassBase: TDictionary<string, string>;        { 1.65 X7: lower class name -> lower first heritage name }
    FSeByNode: TDictionary<Int64, Integer>;         { node key -> string_exprs ordinal }
    FNextOrd : Integer;
    FStringExprs : TList<TStringExprPartRow>;
    FMemberWrites: TList<TMemberStringWriteRow>;
    function PosKey(const ANode: TTSNode): Int64;
    class function NodeKey(const ANode: TTSNode): Int64; static;
    class function Unparen(const ANode: TTSNode): TTSNode; static;
    class function IsPlus(const ANode: TTSNode): Boolean; static;
    class function MemberNameOf(const ANode: TTSNode): TTSNode; static;
    function CalleeNameOf(const ACall: TTSNode): string;
    function ParamsOf(const AHeader: TTSNode): TArray<string>;
    function FoldStr(const ANode: TTSNode; const AParams: TArray<string>; out AText: string): Boolean;
    procedure Flatten(const ANode: TTSNode; var AParts: TArray<TTSNode>);
    procedure SetMode(const ANameNode: TTSNode; const AMode: string);
    function IsOwnField(const ANameNode: TTSNode): Boolean;
    function FieldNameOf(const ANode: TTSNode): TTSNode;
    procedure SetFieldMode(const ANode: TTSNode; const AMode: string);
    procedure DefaultFieldMode(const AIdent: TTSNode);
    procedure GatherConsts(const ANode: TTSNode);
    procedure AddUnitConst(const AName: string; AFoldable: Boolean; const AValue: string);
    procedure GatherLocals(const ANode: TTSNode; AScope: TDictionary<string, TV163Local>);
    procedure PushRoutineScope(const ADefProc: TTSNode; const AParams: TArray<string>);
    procedure GatherClasses(const ANode: TTSNode);
    procedure GatherMembers(const ANode: TTSNode; AScope: TDictionary<string, TV163Local>);
    function PushClassScope(const ADefProc: TTSNode): Boolean;
    procedure AddPart(AOrdinal, AIndex: Integer; const ATop, APart: TTSNode; const AShape: string;
      const AParams: TArray<string>; AFmtArg: Integer);
    procedure EmitConcat(const ATop: TTSNode; const AParts: TArray<TTSNode>; const AParams: TArray<string>);
    procedure EmitFormat(const ACall: TTSNode; const AArgs: TArray<TTSNode>; const AParams: TArray<string>);
    procedure VisitAssignment(const ANode: TTSNode; const AParams: TArray<string>);
    procedure Visit(const ANode: TTSNode; const AParams: TArray<string>);
  public
    constructor Create(AState: TWalkState);
    destructor Destroy; override;
    procedure Run(const ARoot: TTSNode);
    { the X6-2 rows, in ordinal / part order; owned by the collector }
    property StringExprs: TList<TStringExprPartRow> read FStringExprs;
    { the X6-3 rows, in source order; owned by the collector }
    property MemberWrites: TList<TMemberStringWriteRow> read FMemberWrites;
  end;

constructor TV163Collector.Create(AState: TWalkState);
const
  CONSTANT_KINDS = [skConstDecl, skEnumValue, skEnum];
begin
  inherited Create;
  FState      := AState;
  FModeIdx    := TDictionary<Int64, TArray<Integer>>.Create;
  FBareIdx    := TDictionary<Int64, TArray<Integer>>.Create;
  FConsts    := TDictionary<string, string>.Create;
  FConstNm    := TDictionary<string, Boolean>.Create;
  FConstBad   := TDictionary<string, Boolean>.Create;
  FScopes     := TObjectList<TDictionary<string, TV163Local>>.Create(True);
  FClasses    := TObjectDictionary<string, TDictionary<string, TV163Local>>.Create([doOwnsValues]);
  FClassBase  := TDictionary<string, string>.Create;
  FSeByNode   := TDictionary<Int64, Integer>.Create;
  FStringExprs := TList<TStringExprPartRow>.Create;
  FMemberWrites:= TList<TMemberStringWriteRow>.Create;
  for var Sym: TSymbol in FState.Symbols do
    if (Sym.Kind in CONSTANT_KINDS) and not IsInlineConst(Sym) then FConstNm.AddOrSetValue(LowerCase(Sym.Name), True);
end;

destructor TV163Collector.Destroy;
begin
  FMemberWrites.Free;
  FStringExprs.Free;
  FSeByNode.Free;
  FClassBase.Free;
  FClasses.Free;
  FScopes.Free;
  FConstBad.Free;
  FConstNm.Free;
  FConsts.Free;
  FBareIdx.Free;
  FModeIdx.Free;
  inherited;
end;

function TV163Collector.PosKey(const ANode: TTSNode): Int64;
begin
  Result:= (Int64(ANode.StartPoint.row + 1) shl V163_KEY_SHIFT) or NodeStartCharCol(ANode, FState.Source);
end;

class function TV163Collector.NodeKey(const ANode: TTSNode): Int64;
begin
  Result:= (Int64(ANode.StartByte) shl V163_KEY_SHIFT) or ANode.EndByte;
end;

class function TV163Collector.Unparen(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.IsNull) and (Result.NodeType = 'exprParens') and (Result.NamedChildCount > 0) do
    Result:= Result.NamedChild(0);
end;

class function TV163Collector.IsPlus(const ANode: TTSNode): Boolean;
begin
  Result:= (not ANode.IsNull) and (ANode.NodeType = 'exprBinary') and (ANode.ChildByField('operator').NodeType = 'kAdd');
end;

{ The member name node of a member path `X.Y` (Y), or the null node for anything else. }
class function TV163Collector.MemberNameOf(const ANode: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if ANode.IsNull or (ANode.NodeType <> 'exprDot') then Exit;
  Result:= ANode.ChildByField('rhs');
  if (not Result.IsNull) and (Result.NodeType <> 'identifier') then Result:= Default(TTSNode);
end;

function TV163Collector.CalleeNameOf(const ACall: TTSNode): string;
begin
  Result:= '';
  var Entity:= ACall.ChildByField('entity');
  if Entity.IsNull then Exit;
  if Entity.NodeType = 'identifier' then Result:= NodeText(Entity, FState.Source)
  else if not MemberNameOf(Entity).IsNull then Result:= NodeText(MemberNameOf(Entity), FState.Source);
  Result:= LowerCase(Trim(Result));
end;

{ The parameter names of a routine header, lower case, in declared order (EmitRoutineParams' order). }
function TV163Collector.ParamsOf(const AHeader: TTSNode): TArray<string>;
begin
  Result:= nil;
  if AHeader.IsNull then Exit;
  var Args:= AHeader.ChildByField('args');
  if Args.IsNull then Exit;
  for var I:= 0 to Args.NamedChildCount - 1 do
  begin
    var DeclArg:= Args.NamedChild(I);
    if DeclArg.NodeType <> 'declArg' then Continue;
    for var J:= 0 to DeclArg.NamedChildCount - 1 do
      if DeclArg.NamedChild(J).NodeType = 'identifier' then
        Result:= Result + [LowerCase(Trim(NodeText(DeclArg.NamedChild(J), FState.Source)))];
  end;
end;

{ X6-3: the string value of ANode when every part is a literal or a constant of THIS file whose own
  value folds (cross-unit constants, parameters, calls: False). }
function TV163Collector.FoldStr(const ANode: TTSNode; const AParams: TArray<string>; out AText: string): Boolean;
var
  L, R: string;
begin
  AText := '';
  Result:= False;
  var N:= Unparen(ANode);
  if N.IsNull then Exit;
  if N.NodeType = 'literalString' then
  begin
    AText:= DecodeStringLiteral(NodeText(N, FState.Source));
    Exit(True);
  end;
  if N.NodeType = 'identifier' then
  begin
    var Nm:= LowerCase(Trim(NodeText(N, FState.Source)));
    if MatchStr(Nm, AParams) then Exit;
    { REVFIX B2: the innermost routine scope that declares the name decides, then the unit level }
    var Loc: TV163Local;
    for var S:= FScopes.Count - 1 downto 0 do
      if FScopes[S].TryGetValue(Nm, Loc) then
      begin
        if Loc.Foldable then AText:= Loc.Value;
        Exit(Loc.Foldable);
      end;
    if FConstBad.ContainsKey(Nm) then Exit;
    Exit(FConsts.TryGetValue(Nm, AText));
  end;
  if IsPlus(N) and FoldStr(N.ChildByField('lhs'), AParams, L) and FoldStr(N.ChildByField('rhs'), AParams, R) then
  begin
    AText:= L + R;
    Result:= True;
  end;
end;

procedure TV163Collector.Flatten(const ANode: TTSNode; var AParts: TArray<TTSNode>);
begin
  var N:= Unparen(ANode);
  if N.IsNull then Exit;
  if IsPlus(N) then
  begin
    Flatten(N.ChildByField('lhs'), AParts);
    Flatten(N.ChildByField('rhs'), AParts);
  end
  else AParts:= AParts + [N];
end;

procedure TV163Collector.SetMode(const ANameNode: TTSNode; const AMode: string);
var
  Idx: TArray<Integer>;
begin
  if ANameNode.IsNull or not FModeIdx.TryGetValue(PosKey(ANameNode), Idx) then Exit;
  for var I in Idx do
  begin
    var R:= FState.References[I];
    R.AccessMode:= AMode;
    FState.References[I]:= R;
  end;
end;

{ 1.65 X18: True when the innermost scope that declares the identifier's name is a class scope that
  declares it as a field or property (a parameter or local of the same name hides it). }
function TV163Collector.IsOwnField(const ANameNode: TTSNode): Boolean;
var
  Loc: TV163Local;
begin
  var Nm:= LowerCase(Trim(NodeText(ANameNode, FState.Source)));
  for var S:= FScopes.Count - 1 downto 0 do
    if FScopes[S].TryGetValue(Nm, Loc) then Exit(Loc.IsField);
  Result:= False;
end;

{ 1.65 X18: the identifier node naming a field / property of the method's own class in `F` or
  `Self.F`, or the null node for anything else. }
function TV163Collector.FieldNameOf(const ANode: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var N:= Unparen(ANode);
  if N.IsNull then Exit;
  if N.NodeType = 'exprDot' then
  begin
    var Lhs:= N.ChildByField('lhs');
    if Lhs.IsNull or (Lhs.NodeType <> 'identifier') or not SameText(Trim(NodeText(Lhs, FState.Source)), 'Self') then Exit;
    N:= MemberNameOf(N);
    if N.IsNull then Exit;
  end;
  if (N.NodeType = 'identifier') and IsOwnField(N) then Result:= N;
end;

{ 1.65 X18: SetMode for a bare / Self-qualified own field (the 'read' / 'write' refs at its position). }
procedure TV163Collector.SetFieldMode(const ANode: TTSNode; const AMode: string);
var
  Idx: TArray<Integer>;
begin
  var N:= FieldNameOf(ANode);
  if N.IsNull or not FBareIdx.TryGetValue(PosKey(N), Idx) then Exit;
  for var I in Idx do
  begin
    var R:= FState.References[I];
    R.AccessMode:= AMode;
    FState.References[I]:= R;
  end;
end;

{ 1.65 X18: an own-field identifier no assignment / call / @ claimed (Visit runs those first) is a read;
  a 'write' ref the walk emitted outside those shapes keeps its direction. }
procedure TV163Collector.DefaultFieldMode(const AIdent: TTSNode);
var
  Idx: TArray<Integer>;
begin
  if not FBareIdx.TryGetValue(PosKey(AIdent), Idx) then Exit;
  if not IsOwnField(AIdent) then Exit;
  for var I in Idx do
  begin
    var R:= FState.References[I];
    if R.AccessMode <> '' then Continue;
    R.AccessMode:= if R.Kind = 'write' then REF_ACCESS_WRITE else REF_ACCESS_READ;
    FState.References[I]:= R;
  end;
end;

{ Every UNIT-LEVEL `Name = <string>` constant of the file, in source order, so a constant built from
  an earlier one folds too. REVFIX B2: a routine's own constants are not gathered here -- Visit pushes
  them as that routine's scope (PushRoutineScope), so routine A never folds routine B's constant. }
procedure TV163Collector.GatherConsts(const ANode: TTSNode);
var
  S: string;
begin
  if ANode.IsNull or (ANode.NodeType = 'defProc') then Exit;
  if ANode.NodeType = 'declConst' then
  begin
    var NameNode:= ANode.ChildByField('name');
    var Dv:= ANode.ChildByField('defaultValue');
    if (not NameNode.IsNull) and (not Dv.IsNull) and (Dv.NamedChildCount > 0) then
    begin
      var Nm:= LowerCase(Trim(NodeText(NameNode, FState.Source)));
      FConstNm.AddOrSetValue(Nm, True);
      var Ok:= FoldStr(Dv.NamedChild(Dv.NamedChildCount - 1), nil, S);
      AddUnitConst(Nm, Ok, S);
    end;
    Exit;
  end;
  for var I:= 0 to ANode.NamedChildCount - 1 do GatherConsts(ANode.NamedChild(I));
end;

{ REVFIX B2: a unit-level name seen twice (two class-scoped constants, an $IFDEF pair) folds only while
  every declaration folds to the same value; otherwise it is never folded -- whichever declaration
  comes first (REV-163c: a non-foldable first one marks the name bad as well). }
procedure TV163Collector.AddUnitConst(const AName: string; AFoldable: Boolean; const AValue: string);
var
  Old: string;
begin
  if FConstBad.ContainsKey(AName) then Exit;
  if FConsts.TryGetValue(AName, Old) then
  begin
    if (not AFoldable) or (Old <> AValue) then
    begin
      FConsts.Remove(AName);
      FConstBad.AddOrSetValue(AName, True);
    end;
  end
  else if AFoldable then FConsts.AddOrSetValue(AName, AValue)
  else FConstBad.AddOrSetValue(AName, True); { REV-163c: a non-foldable FIRST declaration blocks a later fold too }
end;

{ REVFIX B2: the names one routine declares, in source order -- `var` / inline `var` names (never
  foldable: they hide an outer constant) and local constants (foldable when their value folds, seen by
  the constants after them). Nested routines keep their own names; 1.65 X6: so does an anonymous
  method (`lambda`) -- Visit pushes its parameters and names as its own scope, so they neither leak
  into the enclosing routine (was: flattened, last wins) nor go missing inside it. }
procedure TV163Collector.GatherLocals(const ANode: TTSNode; AScope: TDictionary<string, TV163Local>);
var
  Loc: TV163Local;
begin
  if ANode.IsNull then Exit;
  var NT:= ANode.NodeType;
  if (NT = 'defProc') or (NT = 'lambda') then Exit;
  if NT = 'declConst' then
  begin
    var NameNode:= ANode.ChildByField('name');
    var Dv:= ANode.ChildByField('defaultValue');
    if NameNode.IsNull then Exit;
    Loc:= Default(TV163Local);
    if (not Dv.IsNull) and (Dv.NamedChildCount > 0) then
      Loc.Foldable:= FoldStr(Dv.NamedChild(Dv.NamedChildCount - 1), nil, Loc.Value);
    AScope.AddOrSetValue(LowerCase(Trim(NodeText(NameNode, FState.Source))), Loc);
    Exit;
  end;
  if (NT = 'declVar') or (NT = 'varDef') or (NT = 'varAssignDef') then
  begin
    Loc:= Default(TV163Local);
    for var I:= 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(I).NodeType = 'identifier' then
        AScope.AddOrSetValue(LowerCase(Trim(NodeText(ANode.NamedChild(I), FState.Source))), Loc);
    Exit;
  end;
  for var I:= 0 to ANode.NamedChildCount - 1 do GatherLocals(ANode.NamedChild(I), AScope);
end;

{ REVFIX B2: opens the scope of one routine -- its parameters (never foldable) then its own
  declarations -- as the innermost scope FoldStr consults. Visit pops it after the routine. }
procedure TV163Collector.PushRoutineScope(const ADefProc: TTSNode; const AParams: TArray<string>);
begin
  var Scope:= TDictionary<string, TV163Local>.Create;
  FScopes.Add(Scope);
  for var P in AParams do Scope.AddOrSetValue(P, Default(TV163Local));
  for var I:= 0 to ADefProc.NamedChildCount - 1 do
    if ADefProc.NamedChild(I).NodeType <> 'declProc' then GatherLocals(ADefProc.NamedChild(I), Scope);
end;

{ 1.65 X7: records every class / record type of the file with its members (GatherMembers) and the
  first name of its heritage list, so a method body can see the names its class declares. Nested
  types are recorded under their own bare name. Runs after GatherConsts (a class constant folds
  through the unit-level constants). }
procedure TV163Collector.GatherClasses(const ANode: TTSNode);
var
  Members: TDictionary<string, TV163Local>;
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'declType' then
  begin
    var Wrap:= ANode.ChildByField('type');
    var NameNode:= ANode.ChildByField('name');
    if (not Wrap.IsNull) and (not NameNode.IsNull) then
    begin
      var ClassNode:= FindNamedChildOfType(Wrap, 'declClass');
      if not ClassNode.IsNull then
      begin
        var Key:= LowerCase(Trim(StripGenericSegments(NodeText(NameNode, FState.Source))));
        if not FClasses.TryGetValue(Key, Members) then
        begin
          Members:= TDictionary<string, TV163Local>.Create;
          FClasses.Add(Key, Members);
        end;
        GatherMembers(ClassNode, Members);
        var Base:= FindNamedChildOfType(ClassNode, 'typeref');
        if not Base.IsNull then
        begin
          var BaseName:= StripGenericSegments(NodeText(Base, FState.Source));
          var Dot:= LastDelimiter('.', BaseName);
          FClassBase.AddOrSetValue(Key, LowerCase(Trim(Copy(BaseName, Dot + 1, MaxInt))));
        end;
      end;
    end;
  end;
  for var I:= 0 to ANode.NamedChildCount - 1 do GatherClasses(ANode.NamedChild(I));
end;

{ 1.65 X7: the names one class body declares -- fields, properties and methods (never foldable: they
  hide a unit constant of the same name) and class constants (foldable when their value folds).
  Stops at a nested type: GatherClasses records it as a class of its own. }
procedure TV163Collector.GatherMembers(const ANode: TTSNode; AScope: TDictionary<string, TV163Local>);
var
  Loc: TV163Local;
begin
  if ANode.IsNull or (ANode.NodeType = 'declType') then Exit;
  var NT:= ANode.NodeType;
  Loc:= Default(TV163Local);
  if (NT = 'declField') or (NT = 'declFieldNoSemi') then
  begin
    Loc.IsField:= True; { 1.65 X18 }
    var TypeNode:= ANode.ChildByField('type');
    for var I:= 0 to ANode.NamedChildCount - 1 do
    begin
      var C:= ANode.NamedChild(I);
      if (not TypeNode.IsNull) and (C.StartByte >= TypeNode.StartByte) then Break;
      if C.NodeType = 'identifier' then AScope.AddOrSetValue(LowerCase(Trim(NodeText(C, FState.Source))), Loc);
    end;
  end
  else if (NT = 'declProp') or (NT = 'declProc') then
  begin
    var NameNode:= ANode.ChildByField('name');
    Loc.IsField:= NT = 'declProp'; { 1.65 X18: a property is accessed like a field, a method is not }
    if not NameNode.IsNull then
      AScope.AddOrSetValue(LowerCase(Trim(StripGenericSegments(NodeText(NameNode, FState.Source)))), Loc);
  end
  else if NT = 'declConst' then
  begin
    var NameNode:= ANode.ChildByField('name');
    var Dv:= ANode.ChildByField('defaultValue');
    if NameNode.IsNull then Exit;
    if (not Dv.IsNull) and (Dv.NamedChildCount > 0) then
      Loc.Foldable:= FoldStr(Dv.NamedChild(Dv.NamedChildCount - 1), nil, Loc.Value);
    AScope.AddOrSetValue(LowerCase(Trim(NodeText(NameNode, FState.Source))), Loc);
  end
  else
    for var I:= 0 to ANode.NamedChildCount - 1 do GatherMembers(ANode.NamedChild(I), AScope);
end;

{ 1.65 X7: for a method body (`TFoo.Bar`, `TOuter.TFoo.Bar`), pushes one scope with the members of
  TFoo and of its same-file ancestors (the class's own member wins). Returns False and pushes nothing
  for a free routine or a class this file does not declare. A member of an ancestor in ANOTHER unit is
  not seen (that unit's constant table is not read here either). }
function TV163Collector.PushClassScope(const ADefProc: TTSNode): Boolean;
const
  MaxBaseDepth = 32;
var
  Members: TDictionary<string, TV163Local>;
  Chain  : TArray<string>;
  Base   : string;
begin
  Result:= False;
  var Header:= ADefProc.ChildByField('header');
  if Header.IsNull then Exit;
  var NameNode:= Header.ChildByField('name');
  if NameNode.IsNull then Exit;
  var Segs:= StripGenericSegments(NodeText(NameNode, FState.Source)).Split(['.']);
  if Length(Segs) < 2 then Exit;
  var Key:= LowerCase(Trim(Segs[High(Segs) - 1]));
  Chain:= nil;
  while FClasses.ContainsKey(Key) and (not MatchStr(Key, Chain)) and (Length(Chain) < MaxBaseDepth) do
  begin
    Chain:= Chain + [Key];
    if not FClassBase.TryGetValue(Key, Base) then Break;
    Key:= Base;
  end;
  if Chain = nil then Exit;
  var Scope:= TDictionary<string, TV163Local>.Create;
  FScopes.Add(Scope);
  for var I:= High(Chain) downto 0 do
    if FClasses.TryGetValue(Chain[I], Members) then
      for var Pair in Members do Scope.AddOrSetValue(Pair.Key, Pair.Value);
  Result:= True;
end;

procedure TV163Collector.AddPart(AOrdinal, AIndex: Integer; const ATop, APart: TTSNode; const AShape: string;
  const AParams: TArray<string>; AFmtArg: Integer);
var
  Row: TStringExprPartRow;
begin
  Row:= Default(TStringExprPartRow);
  Row.Ordinal    := AOrdinal;
  Row.PartIndex  := AIndex;
  Row.Line       := Integer(ATop.StartPoint.row) + 1;
  Row.Col        := NodeStartCharCol(ATop, FState.Source);
  Row.Shape      := AShape;
  Row.PartLine   := Integer(APart.StartPoint.row) + 1;
  Row.PartCol    := NodeStartCharCol(APart, FState.Source);
  Row.ParamIndex := -1;
  Row.FmtArgIndex:= AFmtArg;
  var NT:= APart.NodeType;
  var Txt:= NormaliseReceiverText(NodeText(APart, FState.Source));
  if NT = 'literalString' then
  begin
    Row.PartKind:= SE_PART_LIT;
    Txt:= DecodeStringLiteral(NodeText(APart, FState.Source));
  end
  else if NT = 'identifier' then
  begin
    var Nm:= LowerCase(Txt);
    var PIdx:= IndexStr(Nm, AParams);
    if PIdx >= 0 then
    begin
      Row.PartKind  := SE_PART_PARAM;
      Row.ParamIndex:= PIdx;
    end
    else if FConstNm.ContainsKey(Nm) then Row.PartKind:= SE_PART_CONST
    else Row.PartKind:= SE_PART_IDENT;
  end
  else if IsDottedIdentChain(APart) then Row.PartKind:= SE_PART_IDENT
  else if NT = 'exprCall' then Row.PartKind:= SE_PART_CALL
  else Row.PartKind:= SE_PART_EXPR;
  Row.PartText:= Txt;
  StringExprs.Add(Row);
end;

procedure TV163Collector.EmitConcat(const ATop: TTSNode; const AParts: TArray<TTSNode>; const AParams: TArray<string>);
begin
  var SeOrd:= FNextOrd;
  Inc(FNextOrd);
  FSeByNode.AddOrSetValue(NodeKey(ATop), SeOrd);
  for var I:= 0 to High(AParts) do
  begin
    if (I = SE_MAX_PARTS - 1) and (Length(AParts) > SE_MAX_PARTS) then
    begin
      { the tail past SE_MAX_PARTS: one 'expr' part, a doubt }
      AddPart(SeOrd, I, ATop, AParts[I], SE_SHAPE_CONCAT, AParams, -1);
      var Last:= StringExprs.Last;
      Last.PartKind:= SE_PART_EXPR;
      Last.PartText:= REF_RECEIVER_TOO_LONG;
      Last.ParamIndex:= -1;
      StringExprs[StringExprs.Count - 1]:= Last;
      Break;
    end;
    AddPart(SeOrd, I, ATop, AParts[I], SE_SHAPE_CONCAT, AParams, -1);
  end;
end;

procedure TV163Collector.EmitFormat(const ACall: TTSNode; const AArgs: TArray<TTSNode>; const AParams: TArray<string>);
begin
  var SeOrd:= FNextOrd;
  Inc(FNextOrd);
  FSeByNode.AddOrSetValue(NodeKey(ACall), SeOrd);
  AddPart(SeOrd, 0, ACall, AArgs[0], SE_SHAPE_FORMAT, AParams, -1);
  if Length(AArgs) < 2 then Exit;
  var Arr:= AArgs[1];
  if Arr.NodeType <> 'exprBrackets' then
  begin
    AddPart(SeOrd, 1, ACall, Arr, SE_SHAPE_FORMAT, AParams, 0);
    Exit;
  end;
  var K:= 0;
  for var I:= 0 to Arr.NamedChildCount - 1 do
  begin
    var Item:= Arr.NamedChild(I);
    if Item.IsExtra then Continue;
    if K + 1 >= SE_MAX_PARTS then Break;
    AddPart(SeOrd, K + 1, ACall, Item, SE_SHAPE_FORMAT, AParams, K);
    Inc(K);
  end;
end;

procedure TV163Collector.VisitAssignment(const ANode: TTSNode; const AParams: TArray<string>);
var
  Folded: string;
begin
  var Lhs := ANode.ChildByField('lhs');
  var Rhs := ANode.ChildByField('rhs');
  var Op  := ANode.ChildByField('operator');
  var Name:= MemberNameOf(Lhs);
  var Mode: string:= REF_ACCESS_WRITE;
  if (not Op.IsNull) and (Op.NodeType <> 'kAssign') then Mode:= REF_ACCESS_READWRITE; { += -= *= /= }
  if not Name.IsNull then SetMode(Name, Mode)
  else if (not Lhs.IsNull) and (Lhs.NodeType = 'exprSubscript') then
  begin
    SetMode(MemberNameOf(Lhs.ChildByField('entity')), REF_ACCESS_UNKNOWN); { `X.Items[i] := v` }
    SetFieldMode(Lhs.ChildByField('entity'), REF_ACCESS_UNKNOWN);        { 1.65 X18: `FArr[i] := v` }
  end;
  SetFieldMode(Lhs, Mode); { 1.65 X18: `FX := v`, `Self.FX := v` }
  for var I:= 0 to ANode.NamedChildCount - 1 do Visit(ANode.NamedChild(I), AParams);
  { 2.6 ATASSIGN26: `@FX := v` stores into FX; Visit has just marked its operand as an address taken }
  var StoreTarget: TTSNode:= ProcVarStoreTarget(Lhs, FState);
  if not StoreTarget.IsNull then SetFieldMode(StoreTarget, Mode);
  { X6-3 }
  if Name.IsNull or Rhs.IsNull then Exit;
  var R:= Unparen(Rhs);
  var IsFolded:= FoldStr(Rhs, AParams, Folded);
  var SeOrd: Integer;
  if not FSeByNode.TryGetValue(NodeKey(R), SeOrd) then SeOrd:= -1;
  var NameText:= Trim(NodeText(Name, FState.Source));
  if not (IsFolded or (SeOrd >= 0) or MatchText(NameText, V163_TEXT_MEMBERS)) then Exit;
  var Row:= Default(TMemberStringWriteRow);
  Row.Line        := Integer(Lhs.StartPoint.row) + 1;
  Row.Col         := NodeStartCharCol(Lhs, FState.Source);
  Row.TargetText  := NormaliseReceiverText(NodeText(Lhs, FState.Source));
  Row.NameText    := NameText;
  Row.ReceiverText:= ReceiverTextOf(Lhs, FState.Source);
  Row.ExprOrdinal := SeOrd;
  { R6: a folded value past CLA_VALUE_MAX is cut by the store -- not the whole value, so a doubt }
  if IsFolded and (Length(Folded) <= CLA_VALUE_MAX) then
  begin
    Row.Value   := Folded;
    Row.Complete:= 1;
  end;
  MemberWrites.Add(Row);
end;

procedure TV163Collector.Visit(const ANode: TTSNode; const AParams: TArray<string>);
var
  Parts: TArray<TTSNode>;
begin
  if ANode.IsNull then Exit;
  var NT:= ANode.NodeType;
  if NT = 'defProc' then
  begin
    var P:= ParamsOf(ANode.ChildByField('header'));
    var HasClass:= PushClassScope(ANode); { 1.65 X7: the class's members, outside the routine's own scope }
    try
      PushRoutineScope(ANode, P);
      try
        for var I:= 0 to ANode.NamedChildCount - 1 do Visit(ANode.NamedChild(I), P);
      finally
        FScopes.Delete(FScopes.Count - 1);
      end;
    finally
      if HasClass then FScopes.Delete(FScopes.Count - 1);
    end;
    Exit;
  end;
  if NT = 'lambda' then
  begin
    { 1.65 X6: an anonymous method is a scope of its own -- its parameters (header-less: `args` hangs
      off the lambda) and its const / var names. AParams stays the enclosing routine's: the
      string_exprs param ordinals keep naming the named routine's parameters. }
    PushRoutineScope(ANode, ParamsOf(ANode));
    try
      for var I:= 0 to ANode.NamedChildCount - 1 do Visit(ANode.NamedChild(I), AParams);
    finally
      FScopes.Delete(FScopes.Count - 1);
    end;
    Exit;
  end;
  if NT = 'assignment' then
  begin
    VisitAssignment(ANode, AParams);
    Exit;
  end;
  if NT = 'exprCall' then
  begin
    var Callee:= CalleeNameOf(ANode);
    var Args:= CallArgNodes(ANode);
    if MatchStr(Callee, V163_READWRITE_CALLEES) then
    begin
      if Length(Args) > 0 then
      begin
        SetMode(MemberNameOf(Args[0]), REF_ACCESS_READWRITE);
        SetFieldMode(Args[0], REF_ACCESS_READWRITE); { 1.65 X18 }
      end;
    end
    else if not MatchStr(Callee, V163_BY_VALUE_CALLEES) then
      for var A in Args do
      begin
        SetMode(MemberNameOf(A), REF_ACCESS_VAR);
        SetFieldMode(A, REF_ACCESS_VAR); { 1.65 X18 }
      end;
    if MatchStr(Callee, V163_FORMAT_CALLEES) and (Length(Args) > 0)
       and ((Args[0].NodeType = 'literalString')
            or ((Args[0].NodeType = 'identifier') and FConstNm.ContainsKey(LowerCase(Trim(NodeText(Args[0], FState.Source)))))) then
      EmitFormat(ANode, Args, AParams);
  end
  else if (NT = 'exprUnary') and (ANode.ChildByField('operator').NodeType = 'kAt') then
  begin
    SetMode(MemberNameOf(Unparen(ANode.ChildByField('operand'))), REF_ACCESS_ADDR);
    SetFieldMode(ANode.ChildByField('operand'), REF_ACCESS_ADDR); { 1.65 X18 }
  end
  else if NT = 'identifier' then
    DefaultFieldMode(ANode) { 1.65 X18: an unclaimed own-field identifier is a read }
  else if IsPlus(ANode) then
  begin
    Parts:= nil;
    Flatten(ANode, Parts);
    var HasLit:= False;
    for var P in Parts do HasLit:= HasLit or (P.NodeType = 'literalString');
    if HasLit then EmitConcat(ANode, Parts, AParams);
    for var P in Parts do Visit(P, AParams);
    Exit;
  end;
  for var I:= 0 to ANode.NamedChildCount - 1 do Visit(ANode.NamedChild(I), AParams);
end;

procedure TV163Collector.Run(const ARoot: TTSNode);
var
  Idx: TArray<Integer>;
begin
  { X6-1: every member-access ref starts as a read; Visit moves the written ones }
  for var I:= 0 to FState.References.Count - 1 do
  begin
    var Rk:= FState.References[I].Kind;
    if ((Rk = 'read') or (Rk = 'write'))
       and ((FState.References[I].ReceiverText = '') or SameText(FState.References[I].ReceiverText, 'Self')) then
    begin
      { 1.65 X18: candidates only -- the mode is set when Visit sees an own-class field there }
      var Kb:= (Int64(FState.References[I].StartLine) shl V163_KEY_SHIFT) or FState.References[I].StartCol;
      if not FBareIdx.TryGetValue(Kb, Idx) then Idx:= nil;
      FBareIdx.AddOrSetValue(Kb, Idx + [I]);
      Continue;
    end;
    if Rk <> 'member-access' then Continue;
    var R:= FState.References[I];
    R.AccessMode:= REF_ACCESS_READ;
    FState.References[I]:= R;
    var K:= (Int64(R.StartLine) shl V163_KEY_SHIFT) or R.StartCol;
    if not FModeIdx.TryGetValue(K, Idx) then Idx:= nil;
    FModeIdx.AddOrSetValue(K, Idx + [I]);
  end;
  GatherConsts(ARoot);
  GatherClasses(ARoot); { 1.65 X7 }
  Visit(ARoot, nil);
end;

type
  TSourceTree = class(TInterfacedObject, ISourceTree)
  strict private
    FTree: TTSTree;
    FSrc : TBytes ;
  public
    { Takes ownership of ATree. }
    constructor Create(ATree: TTSTree; const ASrc: TBytes);
    destructor Destroy; override;
    function Tree: TTSTree;
    function Src: TBytes;
  end;

constructor TSourceTree.Create(ATree: TTSTree; const ASrc: TBytes);
begin
  inherited Create;
  FTree:= ATree;
  FSrc := ASrc;
end;

destructor TSourceTree.Destroy;
begin
  FTree.Free;
  inherited Destroy;
end;

function TSourceTree.Tree: TTSTree;
begin
  Result:= FTree;
end;

function TSourceTree.Src: TBytes;
begin
  Result:= FSrc;
end;

function TDelphi13Parser.Parse(const ASource: TBytes; const AFilePath: string): TParseResult;
begin
  Result:= ParseAsInclude(ASource, AFilePath, '', '');
end;

function TDelphi13Parser.ParseAsInclude(const ASource: TBytes; const AFilePath, AHostUnit, AHostSection: string;
  const ADeclSection: string): TParseResult;
var
  Parser: TTSParser ;
  Tree  : TTSTree   ;
  Source: TBytes    ;
  State : TWalkState;
  Root  : TTSNode   ;
begin
  Result:= Default(TParseResult);
  { A lone CR does not advance tree-sitter's row counter, so without this every
    line this parser reports for such a file is one lower than the editor shows.
    See NormalizeLoneCR for the measurement and the accepted edge cases.

    Normalised ONCE, here, so the parse, the TWalkState spans and the string
    literal harvest below all read the SAME bytes. Normalising only the buffer
    fed to tree-sitter would leave the walk indexing a different one.

    THIS IS ONLY THE INDEXER'S COPY, and on its own it fixes almost nothing a
    user sees. There are THREE parse entry points -- this one, TLinter (which
    builds its own TTSParser) and TAstParseCache.GetOrParse -- and every harm the
    defect note lists (`allow --fix-line` writing to the wrong line, gutter icons,
    the Problems panel, review-marker-stale) comes from the other two. They get it
    in TAstParseCache.ApplyPreprocess, which is outside the extractor hash surface
    and therefore ships without a reindex. Established by building this fix alone
    and watching the note's own reproducer still report the wrong line. }
  Source:= NormalizeLoneCR(ASource);
  Tree  := nil;
  Parser:= nil;
  State := nil;
  try
    Parser:= TTSParser.Create;
    Parser.Language:= FLanguage;
    var Text: TBytes:= if ADeclSection = '' then Source else BytesOf(ADeclSection + #10) + Source;
    Tree:= Parser.Parse(
      function (AByteIndex: UInt32; APosition: TTSPoint; var ABytesRead: UInt32): TBytes
      begin
        Result:= Copy(Text, Integer(AByteIndex), Length(Text) - Integer(AByteIndex));
        ABytesRead:= Length(Result);
      end, TTSInputEncoding.TSInputEncodingUTF8);
    if ADeclSection <> '' then Tree.CutFirstLine(Length(Text) - Length(Source));

    State:= TWalkState.Create(Source);
    State.EmitUsageRefs:= EmitUsageRefs; { v0.42: deep scan }
    Result.Deep:= EmitUsageRefs;
    State.FileStem:= ChangeFileExt(ExtractFileName(AFilePath), ''); { 150 EX3: headerless program name }
    Root:= Tree.RootNode;
    if Root.HasError then CollectParseErrors(Root, AFilePath, Result.Diagnostics, 10);
    { 1.69 INC-QNAME: an include walked as part of its host -- the host's name is the parent
      qualified name of every top-level declaration, and its section the one they sit in. A
      unit-headed file ignores the host (WalkUnit qualifies under its own unit line). }
    if AHostSection <> '' then State.CurrentSection:= AHostSection;
    Walk(Root, State, -1, AHostUnit);
    { 1.56 EXT-A1: B1 rows and the C-1 constant filter read the finished symbol list. }
    EmitNoReturnExtras(State);
    Result.SymbolExtras   := State.Extras.ToArray;
    Result.CallLiteralArgs:= FilterConstCandidates(State);
    { 1.63 X6-1 / X6-2 / X6-3: modes on State.References, string expressions, member string writes }
    var V163:= TV163Collector.Create(State);
    try
      V163.Run(Root);
      Result.StringExprs       := V163.StringExprs .ToArray;
      Result.MemberStringWrites:= V163.MemberWrites.ToArray;
    finally
      V163.Free;
    end;
    Result.CallArgCounts:= State.ArgCounts.ToArray; { 1.63 X6-5 }
    if EmitUsageRefs then Result.ValueUses:= HarvestValueUses(Root, Source); { 2.8: a shallow scan has no read references to explain }
    Result.Symbols    := State.Symbols    .ToArray;
    Result.References := State.References .ToArray;
    Result.UsesEntries:= State.UsesEntries.ToArray;
    Result.DiBindings := State.DiBindings .ToArray;
    Result.Literals   := HarvestStringLiterals(Root, Source);
    { 1.67 L6-SQLJOIN: plus the JOINED text of each multi-statement / concatenated SQL build (kind 'sql-joined'),
      so query --text finds a phrase spanning several SQL.Add lines; single literals keep their own rows. }
    Result.Literals   := Result.Literals + HarvestJoinedSqlTexts(Root, Source);
    { 1.69 EXT-PARAMBYNAME: plus one 'name-ref' row per ParamByName / FieldByName (..) whose argument is an
      identifier, so query --text on a constant's value also answers the call sites naming it. }
    Result.Literals   := Result.Literals + HarvestNameRefArgs(Root, Source);
    Result.Attributes := HarvestAttributes(Root, Source, Result.Symbols); { 1.52 BK-EXTRA (B09) }
    Result.ImplementationLine:= State.ImplementationLine; { N-06 }
    Result.SourceTree:= TSourceTree.Create(Tree, Source) as ISourceTree; { 1.71: owns the tree from here on }
    Tree:= nil;
  finally
    State.Free;
    Tree.Free;
    Parser.Free;
  end; // try
end; // function

end.
