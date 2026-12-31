unit DRagLint.Parser.DFM;

interface

uses
  System.SysUtils
  , System.Classes
  , System.Generics.Collections
  , TreeSitter
  , TreeSitterLib
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.IndexRun.AddPeerFiles (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.OtherVerbs.OutlineFreshParse (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.Convert.UsesReconcile.ReindexText (DRagLint.Convert.UsesReconcile.pas), [drag-lint]DRagLint.FieldRepo.DfmRead.LoadRows (DRagLint.FieldRepo.DfmRead.pas), [drag-lint]DRagLint.FieldRepo.Handlers.DfmRows (DRagLint.FieldRepo.Handlers.pas), [drag-lint]DRagLint.Query.Flow.Forms.ReadForm (DRagLint.Query.Flow.Forms.pas), [drag-lint]DRagLint.Report.Components.TFormFileReader.ReadBlocks (DRagLint.Report.Components.pas), [drag-lint]DRagLint.Report.FormSource.TFormSource.Read (DRagLint.Report.FormSource.pas),
  /// [drag-lint]DRagLint.V154.SCHEMA.Support.ReadForm (DRagLint.V154.SCHEMA.Support.pas), [drag-lint]DRagLint.V154.SqlText.ReadDfm (DRagLint.V154.SqlText.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Convert.UsesReconcile, [drag-lint]DRagLint.FieldRepo.DfmRead, [drag-lint]DRagLint.FieldRepo.Handlers, [drag-lint]DRagLint.Query.Flow.Forms, [drag-lint]DRagLint.Report.Components, [drag-lint]DRagLint.Report.FormSource, [drag-lint]DRagLint.V154.SCHEMA.Support, [drag-lint]DRagLint.V154.SqlText</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDFMParser = class(TInterfacedObject, IParser)
    strict private
      FLanguage: PTSLanguage;
    public
      /// <summary><!-- drag-lint:auto sum -->TDFMParser</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.IndexRun.AddPeerFiles (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.OutlineFreshParse (DRagLint.CLI.OtherVerbs.pas) (+8 more)</para>
      /// <para>Calls: DRagLint.Parser.DFM.tree_sitter_dfm</para>
      /// <para>constructor</para>
      /// <para>Writes: FLanguage</para>
      /// <seealso cref="DRagLint.Parser.DFM.tree_sitter_dfm"/>
      /// <seealso cref="DRagLint.Parser.DFM.TDFMParser.FileExtensions"/>
      /// <seealso cref="DRagLint.Parser.DFM.TDFMParser.LanguageName"/>
      /// <seealso cref="DRagLint.Parser.DFM.TDFMParser.Parse"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create;
      /// <returns><!-- drag-lint:auto -->string -- Observed: 'dfm'.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Implements: DRagLint.Core.Interfaces.IParser.LanguageName</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Parser.DFM.TDFMParser.Create"/>
      /// <seealso cref="DRagLint.Parser.DFM.TDFMParser.FileExtensions"/>
      /// <seealso cref="DRagLint.Parser.DFM.TDFMParser.Parse"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function LanguageName: string                                               ;
      /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: ['.dfm'].</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Implements: DRagLint.Core.Interfaces.IParser.FileExtensions</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.Parser.DFM.TDFMParser.Create"/>
      /// <seealso cref="DRagLint.Parser.DFM.TDFMParser.LanguageName"/>
      /// <seealso cref="DRagLint.Parser.DFM.TDFMParser.Parse"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FileExtensions: TArray<string>                                     ;
      /// <summary>Extracts the form / component symbols, event-binding references
      /// and dfm-prop / dfm-type literals of ONE text .dfm with tree-sitter-dfm.</summary>
      /// <param name="ASource">The .dfm bytes as UTF-8 WITHOUT a BOM, or the RAW bytes
      /// of a binary (TPF0 / FF 0A 00) .dfm. The caller transcodes: TIndexer.IndexFileBody
      /// runs EnsureUtf8Bytes (UTF-8 BOM stripped, UTF-16 BOM and BOM-less ANSI =
      /// Windows-1252 re-encoded) before this call, so a Windows-1252 `object
      /// btn&#xDC;ber: TButton` reaches the grammar as valid UTF-8 and the
      /// identifier rule (tree-sitter-dfm 1.2.0: Unicode letters, wave 149 DF) keeps the
      /// WHOLE name. Up to 1.48 the grammar was ASCII-only and the symbol was stored as
      /// its ASCII prefix (`btn`); invalid UTF-8 handed in raw still truncates there,
      /// because tree-sitter decodes it as U+FFFD, not a letter.</param>
      /// <param name="AFilePath">The .dfm's path, for diagnostics and (1.68 EXT168-GH22DFMEV) its sibling
      /// unit ChangeFileExt(AFilePath, '.pas'): an `event-binding` ref is written for an event-named
      /// property (last dotted segment On* / Before* / After*) and for any other property whose bare
      /// identifier value names a method the root class (or a same-unit ancestor) implements in that
      /// unit (`Tick = tmrTick`); never for `DataSet = cds` / `Color = clBtnFace`. The unit is read as
      /// text when the .dfm is parsed, so a handler renamed later binds again only on the .dfm's next
      /// re-parse.</param>
      /// <returns>Symbol names / qualified names / signatures are the identifier text
      /// decoded from the UTF-8 node span (NodeText); columns are CHARACTER (UTF-16) columns since 1.52 BK-COLS2.</returns>
      /// <exception cref="ETreeSitterException"><!-- drag-lint:auto exc -->via TreeSitter.TTSParser.SetLanguage: Failed to set parser language to 0x%p</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.FieldRepo.DfmRead.LoadRows (DRagLint.FieldRepo.DfmRead.pas), DRagLint.FieldRepo.Handlers.DfmRows (DRagLint.FieldRepo.Handlers.pas), DRagLint.Report.Components.TFormFileReader.ReadBlocks (DRagLint.Report.Components.pas), DRagLint.Report.FormSource.TFormSource.Read (DRagLint.Report.FormSource.pas), DRagLint.V154.SCHEMA.Support.ReadForm (DRagLint.V154.SCHEMA.Support.pas) (+1 more)</para>
      /// <para>Calls: Default, DRagLint.Parser.DFM.CheckObjectNesting, DRagLint.Parser.DFM.CollectParseErrors, DRagLint.Parser.DFM.IsBinaryDfmBytes, DRagLint.Parser.DFM.ParseDfmSource, DRagLint.Parser.DFM.TDfmState.Create, DRagLint.Parser.DFM.WalkObject, DRagLint.Parser.DfmNav.DfmNavLinesFromBytes, DRagLint.Parser.DfmNav.ScanDfmNav, System.Generics.Collections.TList.ToArray (+8 more)</para>
      /// <para>Returns: Default(TParseResult)</para>
      /// <para>Implements: DRagLint.Core.Interfaces.IParser.Parse</para>
      /// <para>Reads: FLanguage</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Parser.DFM.CheckObjectNesting"/>
      /// <seealso cref="DRagLint.Parser.DFM.CollectParseErrors"/>
      /// <seealso cref="DRagLint.Parser.DFM.IsBinaryDfmBytes"/>
      /// <seealso cref="DRagLint.Parser.DFM.ParseDfmSource"/>
      /// <seealso cref="DRagLint.Parser.DFM.TDfmState.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Parse(const ASource: TBytes; const AFilePath: string): TParseResult;
  end;

  /// <summary>One DFM event-handler wiring: the object named ObjectName has
  /// its EventProp event property (e.g. 'OnClick') bound to the method named
  /// HandlerName -- e.g. `object Button1: TButton ... OnClick = Button1Click`
  /// yields (ObjectName='Button1', EventProp='OnClick',
  /// HandlerName='Button1Click'). Produced by ExtractDfmEventBindings.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Parser.DFM.pas) ?, DRagLint.Doc.SymbolFacts.TSymbolFactsScope.LoadDfm (DRagLint.Doc.SymbolFacts.pas) ?, DRagLint.Parser.DFM.ExtractDfmEventBindings (DRagLint.Parser.DFM.pas) ?, DRagLint.Parser.DFM.TDfmState.Create (DRagLint.Parser.DFM.pas) ?, DRagLint.Parser.DFM.WalkProperty (DRagLint.Parser.DFM.pas)</para>
  /// <para>Used in units: DRagLint.Doc.SymbolFacts, DRagLint.Parser.DFM</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmEventBinding = record
    ObjectName : string;
    EventProp  : string;
    HandlerName: string;
    /// <summary>EXT-DFMEV (1.65): the class of the DFM's ROOT object (`object frmMain: TfrmMain` /
    /// `inherited` / `inline` -> 'TfrmMain'); every handler in a DFM, child components' included, is a
    /// method of this class or of one of its ancestors. '' when the root block has no class.</summary>
    RootClass  : string;
    /// <summary>1.68 EXT168-GH22DFMEV (GitHub #22): False = the property's LAST dotted segment starts with
    /// On / Before / After (`OnClick`, `BeforeOpen`, `Properties.OnChange`), a binding by its name alone.
    /// True = any other property whose value is a bare identifier (`Tick = tmrTick`, but also
    /// `DataSet = cds`, `Color = clBtnFace`): a binding ONLY when HandlerName names a method of the DFM
    /// root class or of a same-unit ancestor, which the consumer must confirm (Doc.SymbolFacts
    /// AnalyzeDfmEvent: a routine of the file named HandlerName whose class DfmHandlerClass picks).</summary>
    ByValue    : Boolean;
  end;

/// <returns><!-- drag-lint:auto type -->PTSLanguage</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.DfmReemit.ParseDfmBlock (DRagLint.Convert.DfmReemit.pas), DRagLint.Parser.DFM.ExtractDfmEventBindings (DRagLint.Parser.DFM.pas), DRagLint.Parser.DFM.ExtractDfmPropertyRowsFromBytes (DRagLint.Parser.DFM.pas), DRagLint.Parser.DFM.TDFMParser.Create (DRagLint.Parser.DFM.pas)</para>
/// <para>Directives: cdecl; external</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function tree_sitter_dfm: PTSLanguage; cdecl;
external 'tree-sitter-dfm' delayed;

/// <summary>Extracts every (object, event-property, handler) triple from a
/// text DFM source -- e.g. `object Button1: TButton ... OnClick =
/// Button1Click end` yields (ObjectName='Button1', EventProp='OnClick',
/// HandlerName='Button1Click'). Reuses the SAME tree-sitter-dfm grammar walk
/// TDFMParser.Parse uses (WalkObject/WalkProperty), which now also threads
/// the enclosing object's own name down to the property scan; TDFMParser.
/// Parse itself is UNCHANGED (its TParseResult never surfaced this triple,
/// only the bare handler name via the 'event-binding' reference kind, which
/// is not enough to render 'Button1.OnClick' -- see DRagLint.Doc.SymbolFacts'
/// DFM event-wiring fact for why a second, focused extractor is needed).</summary>
/// <param name="ASource">Raw DFM file bytes, as read from disk, in ANY encoding the
/// indexer accepts: UTF-8 (with or without BOM), UTF-16 (BOM) or BOM-less ANSI
/// (Windows-1252). The function transcodes to UTF-8 itself (EnsureUtf8Bytes, the
/// rule the indexer applies before TDFMParser.Parse), so a non-ASCII identifier in
/// a BOM-less ANSI .dfm is no longer truncated (150 DF2). Already-UTF-8 input is
/// an identity passthrough. The binary-DFM guard below checks the FIRST BYTE of
/// exactly what it is given, BEFORE any transcoding.</param>
/// <param name="APath">The form file: it decides the code page of the bytes (TSourcePage).</param>
/// <returns>One TDfmEventBinding per property bound to an identifier, in document order:
/// an event-named property (last dotted segment On* / Before* / After*, ByValue False) with any
/// identifier value, and (1.68 EXT168-GH22DFMEV) every other property whose value is a BARE
/// identifier, ByValue True -- a candidate the caller confirms against the root class's methods. Empty for a binary DFM (first
/// byte $FF -- the text-DFM grammar cannot parse it; mirrors TDFMParser.
/// Parse's own guard) or a DFM with no event bindings at all.</returns>
/// <exception cref="ETreeSitterException"><!-- drag-lint:auto exc -->via TreeSitter.TTSParser.SetLanguage: Failed to set parser language to 0x%p</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.SymbolFacts.TSymbolFactsScope.LoadDfm (DRagLint.Doc.SymbolFacts.pas)</para>
/// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Parser.DFM.IsBinaryDfmBytes, DRagLint.Parser.DFM.ParseDfmSource, DRagLint.Parser.DFM.TDfmState.Create, DRagLint.Parser.DFM.tree_sitter_dfm, DRagLint.Parser.DFM.WalkObject, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.ToArray, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSParser.Create, TreeSitter.TTSParser.SetLanguage, TreeSitter.TTSTree.RootNode</para>
/// <para>Pure</para>
/// <para>Returns: nil; State.EventBindings.ToArray</para>
/// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
/// <seealso cref="DRagLint.Parser.DFM.IsBinaryDfmBytes"/>
/// <seealso cref="DRagLint.Parser.DFM.ParseDfmSource"/>
/// <seealso cref="DRagLint.Parser.DFM.TDfmState.Create"/>
/// <seealso cref="DRagLint.Parser.DFM.tree_sitter_dfm"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExtractDfmEventBindings(const ASource: TBytes; const APath: string): TArray<TDfmEventBinding>;

/// <summary>151 Y2: every property assignment of ONE text .dfm as dfm_properties
/// rows, from the SAME tree-sitter-dfm walk (WalkObject / WalkProperty) that
/// writes dfm_objects, so TDfmPropertyRow.ObjectOrdinal is the index of the
/// owning block in TParseResult.DfmObjects of the same bytes.</summary>
/// <param name="ASource">The .dfm bytes in any encoding the indexer accepts
/// (UTF-8 with or without BOM, UTF-16 BOM, BOM-less Windows-1252); transcoded with
/// EnsureUtf8Bytes exactly as ExtractDfmEventBindings does, so a CP1252 or
/// UTF-8-BOM caption decodes to the same Unicode text. Already-UTF-8 input (the
/// indexer's SourceText) is an identity passthrough.</param>
/// <returns>Rows in source order (array index = ordinal). Object-level
/// properties have Depth 0 and Parent -1. A collection (`&lt; item .. end &gt;`)
/// gets one row of kind 'collection', then per item one row named 'item' of kind
/// 'item' (range = the `item` keyword to its `end`), whose properties follow with
/// Parent = that item row. A list (`( .. )`) gets one row of kind 'list', then
/// one row per element (Name '', Parent = the list row). Depth = the length of
/// the Parent chain. ValueText: a string DECODED (doubled quotes, #nnn as the
/// character, '+' continuations joined); 'list', 'collection', 'item' and
/// 'binary' rows carry '' (their content is in the child rows, a blob is never
/// copied); any other kind its source text with CR LF / CR as #10. Positions are
/// 1-based, columns in characters (UTF-16 units; 1.52 BK-COLS2 -- UTF-8 bytes before). Empty for a binary .dfm.</returns>
/// <exception cref="ETreeSitterException">via TreeSitter.TTSParser.SetLanguage when the grammar DLL cannot be bound.</exception>
/// <remarks>
/// Objects nested INSIDE a collection item are not dfm_objects rows
/// (WalkObject never descends into a property value) and get no rows. Pure; one
/// parse per call.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Parser.DFMProps.ExtractDfmPropertyRows (DRagLint.Parser.DFMProps.pas), DRagLint.Query.Flow.Forms.ReadForm (DRagLint.Query.Flow.Forms.pas), DRagLint.Report.Components.TFormFileReader.ReadBlocks (DRagLint.Report.Components.pas), DRagLint.Report.FormSource.TFormSource.Read (DRagLint.Report.FormSource.pas), DRagLint.V200.SqlSource.ReadDfmSqlTexts (DRagLint.V200.SqlSource.pas)</para>
/// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Parser.DFM.IsBinaryDfmBytes, DRagLint.Parser.DFM.ParseDfmSource, DRagLint.Parser.DFM.TDfmState.Create, DRagLint.Parser.DFM.tree_sitter_dfm, DRagLint.Parser.DFM.WalkObject, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSParser.Create, TreeSitter.TTSParser.SetLanguage, TreeSitter.TTSTree.RootNode</para>
/// <para>Returns: nil; State.DfmProps.ToArray</para>
/// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
/// <seealso cref="DRagLint.Parser.DFM.IsBinaryDfmBytes"/>
/// <seealso cref="DRagLint.Parser.DFM.ParseDfmSource"/>
/// <seealso cref="DRagLint.Parser.DFM.TDfmState.Create"/>
/// <seealso cref="DRagLint.Parser.DFM.tree_sitter_dfm"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExtractDfmPropertyRowsFromBytes(const ASource: TBytes): TArray<TDfmPropertyRow>;

implementation

uses
  System.IOUtils           { 1.68 EXT168-GH22DFMEV: TFile in DfmRootMethodNames }
  , System.RegularExpressions { 1.68 EXT168-GH22DFMEV: the sibling unit's implementation headers }
  , DRagLint.Core.Encoding { 150 DF2: EnsureUtf8Bytes in ExtractDfmEventBindings }
  , DRagLint.Parser.TreeErrors
  , DRagLint.Parser.DfmNav { 150 Y2: ScanDfmNav in TDFMParser.Parse }
  ;

const
  MaxDfmLiteralText   = 256; { stored literal text cap (the property-value backstop in WalkProperty) }
  MaxParseDiagnostics = 10;  { diagnostics kept per file by TDFMParser.Parse }

{ v22: collapse every run of whitespace to ONE space and trim.
  A local copy rather than a use of the identically-named helper in
  DRagLint.Parser.Delphi13: that one is implementation-only, and widening a
  parser unit's interface to share a four-line string routine would couple the
  DFM extractor to the Delphi extractor for no benefit. A `set` value spans
  lines in real .dfm files -- `Anchors = [akLeft,\r\n    akTop]` -- so without
  this the stored text would carry the file's own line breaks and indentation
  into the FTS index and no phrase search would ever match it. }
function CollapseDfmWs(const ARaw: string): string;
var
  i   : Integer;
  Prev: Boolean;
  Sb  : TStringBuilder;
begin
  Sb:= TStringBuilder.Create;
  try
    Prev:= False;
    for i:= 1 to Length(ARaw) do
      if CharInSet(ARaw[i], [#9, #10, #13, ' ']) then
      begin
        if not Prev then Sb.Append(' ');
        Prev:= True;
      end
      else
      begin
        Sb.Append(ARaw[i]);
        Prev:= False;
      end;
    Result:= Trim(Sb.ToString);
  finally
    Sb.Free;
  end;
end;

{ True for a binary DFM: first byte $FF (resource header FF 0A 00), or a bare
  stream starting with the 4-byte signature 'TPF0'. A text DFM starts with
  object / inherited / inline, so neither can be misread. }
function IsBinaryDfmBytes(const ASource: TBytes): Boolean;
const
  Tpf0Sig: array[0..3] of Byte = ($54, $50, $46, $30);  { 'TPF0' }
  ResHdr1 = $FF;  { first byte of the FF 0A 00 resource header }
begin
  if Length(ASource) = 0 then Exit(False);
  if ASource[0] = ResHdr1 then Exit(True);
  Result:= (Length(ASource) >= Length(Tpf0Sig)) and CompareMem(@ASource[0], @Tpf0Sig[0], Length(Tpf0Sig));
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

type
  TDfmState = class
    Source       : TBytes                    ;
    Symbols      : TList<TSymbol>            ;
    References   : TList<TReference>         ;
    Literals     : TList<TStringLiteral>     ;
    // ADP2 T6: (object, event-property, handler) triples collected by
    // WalkProperty's existing event-binding detection, alongside (not
    // instead of) the 'event-binding' Reference it already emits -- see
    // ExtractDfmEventBindings' header comment. Always collected (even by
    // the ordinary TDFMParser.Parse path, which does not read this field) --
    // mirrors Literals' own always-collect discipline; the cost of a few
    // TList.Add calls per DFM is negligible.
    EventBindings: TList<TDfmEventBinding>   ;
    // 149 EX2 (F5): one dfm_objects row per object block, source order.
    DfmObjects   : TList<TDfmObjectRow>      ;
    // 151 Y2: dfm_properties rows; nil (not collected) unless
    // ExtractDfmPropertyRowsFromBytes creates it, so TDFMParser.Parse costs nothing more.
    DfmProps     : TList<TDfmPropertyRow>    ;
    // 1.68 EXT168-GH22DFMEV layer 2: the sibling .pas TDFMParser.Parse reads the root class's
    // method names from ('' = none: ExtractDfmEventBindings, whose caller confirms ByValue
    // bindings itself), the root object's class, and those names (lowercased; nil until the
    // first ByValue candidate asks -- RootMethodsHas).
    PasPath      : string                    ;
    RootClass    : string                    ;
    RootMethods  : THashSet<string>          ;
    constructor Create(const ASource: TBytes);
    destructor Destroy; override;
    function Emit(AKind: TSymbolKind; const AName, AQualifiedName, ASignature: string; AParentSymbolIdx: Integer; const ARangeNode: TTSNode): Integer;
    procedure EmitRef(const AKind, ANameText: string; const ARangeNode: TTSNode);
  end;

constructor TDfmState.Create(const ASource: TBytes);
begin
  inherited Create;
  Source:= ASource;
  Symbols      := TList<TSymbol         >.Create;
  References   := TList<TReference      >.Create;
  Literals     := TList<TStringLiteral  >.Create;
  EventBindings:= TList<TDfmEventBinding>.Create;
  DfmObjects   := TList<TDfmObjectRow    >.Create;
end;

destructor TDfmState.Destroy;
begin
  Symbols.Free;
  References.Free;
  Literals.Free;
  EventBindings.Free;
  DfmObjects.Free;
  DfmProps.Free;
  RootMethods.Free;
  inherited;
end;

function TDfmState.Emit(AKind: TSymbolKind; const AName, AQualifiedName, ASignature: string; AParentSymbolIdx: Integer; const ARangeNode: TTSNode): Integer;
var
  Sym: TSymbol;
begin
  Sym:= Default(TSymbol);
  Sym.Kind         := AKind;
  Sym.Name         := AName;
  Sym.QualifiedName:= AQualifiedName;
  Sym.Signature    := ASignature;
  Sym.ParentId:= if AParentSymbolIdx >= 0 then AParentSymbolIdx else -1;
  if not ARangeNode.IsNull then
  begin
    Sym.StartLine:= Integer(ARangeNode.StartPoint.row   ) + 1;
    Sym.StartCol := Utf8ByteColToCharCol(Source, ARangeNode.StartByte, ARangeNode.StartPoint.column) + 1; { 1.52 BK-COLS2: character columns }
    Sym.EndLine  := Integer(ARangeNode.EndPoint  .row   ) + 1;
    Sym.EndCol   := Utf8ByteColToCharCol(Source, ARangeNode.EndByte, ARangeNode.EndPoint.column) + 1;
  end;
  Symbols.Add(Sym);
  Result:= Symbols.Count - 1;
end; // function

procedure TDfmState.EmitRef(const AKind, ANameText: string; const ARangeNode: TTSNode);
var
  Ref: TReference;
begin
  if ARangeNode.IsNull or (ANameText = '') then Exit;
  Ref:= Default(TReference);
  Ref.Kind    := AKind;
  Ref.NameText:= ANameText;
  Ref.SymbolId:= 0;
  Ref.StartLine:= Integer(ARangeNode.StartPoint.row   ) + 1;
  Ref.StartCol := Utf8ByteColToCharCol(Source, ARangeNode.StartByte, ARangeNode.StartPoint.column) + 1; { 1.52 BK-COLS2: character columns }
  Ref.EndLine  := Integer(ARangeNode.EndPoint  .row   ) + 1;
  Ref.EndCol   := Utf8ByteColToCharCol(Source, ARangeNode.EndByte, ARangeNode.EndPoint.column) + 1;
  References.Add(Ref);
end;

{ 149 EX2 (F5): one dfm_objects row for the object block ANode. AName / AClass are
  the strings its symbol was emitted with (contract with lane DF); the parent's name
  is the last segment of AParentQName ('' for the root), the depth the number of
  segments above it. }
procedure EmitDfmObject(const AState: TDfmState; const ANode: TTSNode; const AName, AClass, AParentQName, AQName: string;
  ASymbolIdx: Integer);
var
  Row     : TDfmObjectRow;
  KindNode: TTSNode;
  K       : Integer;
begin
  Row:= Default(TDfmObjectRow);
  Row.Name      := AName;
  Row.ClassName := AClass;
  K:= LastDelimiter('.', AParentQName);
  Row.ParentName:= Copy(AParentQName, K + 1, MaxInt);
  Row.Depth     := 0;
  for K:= 1 to Length(AQName) do
    if AQName[K] = '.' then Inc(Row.Depth);
  KindNode:= ANode.ChildByField('kind');
  Row.ObjKind   := if KindNode.IsNull then 'object' else LowerCase(NodeText(KindNode, AState.Source));
  Row.SymbolIdx := ASymbolIdx;
  Row.StartLine := Integer(ANode.StartPoint.row   ) + 1;
  Row.StartCol  := Utf8ByteColToCharCol(AState.Source, ANode.StartByte, ANode.StartPoint.column) + 1; { 1.52 BK-COLS2: character columns }
  Row.EndLine   := Integer(ANode.EndPoint  .row   ) + 1;
  Row.EndCol    := Utf8ByteColToCharCol(AState.Source, ANode.EndByte, ANode.EndPoint.column) + 1;
  AState.DfmObjects.Add(Row);
end;

const
  DfmBmpMax        = $FFFF;   { last code point that is one UTF-16 unit }
  DfmCodePointMax  = $10FFFF; { last Unicode code point }
  DfmSuppBase      = $10000;  { first supplementary code point }
  DfmHiSurrogate   = $D800;
  DfmLoSurrogate   = $DC00;
  DfmSurrogateBits = 10;
  DfmSurrogateMask = $3FF;

/// <summary>Decodes a DFM `string` value node to its logical text: joins
/// quoted_string atoms (unescaping '' -> '), and renders char_code (#nn)
/// atoms as a single space (search-friendly). A number with a leading zero is a letter
/// of a form in a declared code page (CodesToCharacters, 2.14): only such forms are parsed again for it.</summary>
function DfmDecodeString(const ANode: TTSNode; const ASource: TBytes): string;
var
  i   : Integer;
  Atom: TTSNode;
  Raw : string ;
  Code: Integer;
begin
  Result:= '';
  for i:= 0 to ANode.NamedChildCount - 1 do
  begin
    Atom:= ANode.NamedChild(i);
    if Atom.NodeType = 'quoted_string' then
    begin
      Raw:= NodeText(Atom, ASource);
      if (Length(Raw) >= 2) and (Raw[1] = '''') and (Raw[Length(Raw)] = '''') then
        Raw:= Copy(Raw, 2, Length(Raw) - 2);
      Result:= Result + StringReplace(Raw, '''''', '''', [rfReplaceAll]);  // dl:ok concat-in-loop@e758 -- one DFM string atom per iteration, a handful of short pieces, never a hot path
    end
    else if (Atom.NodeType = 'char_code') and NodeText(Atom, ASource).StartsWith('#0') and TryStrToInt(NodeText(Atom, ASource).Substring(1), Code)
            and (Code > Ord(' ')) and (Code <= DfmBmpMax) then
      Result:= Result + Char(Code)  // dl:ok concat-in-loop@fc61 -- one char_code atom per iteration, same bounded loop
    else if Atom.NodeType = 'char_code' then
      Result:= Result + ' ';  // dl:ok concat-in-loop@9c4f -- one char_code atom per iteration, same bounded loop
  end;
end;

{ 151 Y2: TDfmPropertyRow.ValueKind of a value node. }
function DfmPropValueKind(const AValue: TTSNode): string;
var
  T: string;
begin
  if AValue.IsNull then Exit('other');
  T:= AValue.NodeType;
  if T = 'number' then
  begin
    if AValue.NamedChildCount > 0 then T:= AValue.NamedChild(0).NodeType;
    Exit(if (T = 'float') or (T = 'datetime_literal') then 'float' else 'integer');
  end;
  Result:= if T = 'string' then 'string'
           else if (T = 'boolean') or (T = 'identifier_value') then 'ident'
           else if T = 'set'         then 'set'
           else if T = 'list'        then 'list'
           else if T = 'items'       then 'collection'
           else if T = 'binary_blob' then 'binary'
           else 'other';
end;

{ 151 Y2: a DFM string value as the STORED value: quoted atoms unescaped
  ('' -> '), a #nnn atom as the character nnn (the IDE writes UTF-16 units; a
  value above $FFFF becomes a surrogate pair), '+' continuations joined. Unlike
  DfmDecodeString (the FTS literal, #nnn as a space). }
function DfmPropDecodeString(const ANode: TTSNode; const ASource: TBytes): string;
var
  i   : Integer;
  Atom: TTSNode;
  Raw : string ;
  Code: Integer;
  Sb  : TStringBuilder;
begin
  Sb:= TStringBuilder.Create;
  try
    for i:= 0 to ANode.NamedChildCount - 1 do
    begin
      Atom:= ANode.NamedChild(i);
      Raw := NodeText(Atom, ASource);
      if Atom.NodeType = 'quoted_string' then
      begin
        if (Length(Raw) >= 2) and (Raw[1] = '''') and (Raw[Length(Raw)] = '''') then Raw:= Copy(Raw, 2, Length(Raw) - 2);
        Sb.Append(StringReplace(Raw, '''''', '''', [rfReplaceAll]));
      end
      else if (Atom.NodeType = 'char_code') and TryStrToInt(Copy(Raw, 2, MaxInt), Code)
              and (Code >= 0) and (Code <= DfmCodePointMax) then
      begin
        if Code <= DfmBmpMax then Sb.Append(Char(Code))
        else
        begin
          Dec(Code, DfmSuppBase);
          Sb.Append(Char(DfmHiSurrogate + (Code shr DfmSurrogateBits)));
          Sb.Append(Char(DfmLoSurrogate + (Code and DfmSurrogateMask)));
        end;
      end;
    end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ 151 Y2: a dfm_properties row without its position (AddDfmPropRow sets that). }
function DfmPropRow(AObjOrd, AParent, ADepth: Integer; const AName, AKind, AText: string): TDfmPropertyRow;
begin
  Result:= Default(TDfmPropertyRow);
  Result.ObjectOrdinal:= AObjOrd;
  Result.Parent       := AParent;
  Result.Depth        := ADepth;
  Result.Name         := AName;
  Result.ValueKind    := AKind;
  Result.ValueText    := AText;
end;

{ 151 Y2: appends ARow spanning AFirst's start to ALast's end; returns its index
  (= ordinal). }
function AddDfmPropRow(const AState: TDfmState; const AFirst, ALast: TTSNode; ARow: TDfmPropertyRow): Integer;
var
  Row: TDfmPropertyRow;
begin
  Row:= ARow;
  Row.StartLine    := Integer(AFirst.StartPoint.row   ) + 1;
  Row.StartCol     := Utf8ByteColToCharCol(AState.Source, AFirst.StartByte, AFirst.StartPoint.column) + 1; { 1.52 BK-COLS2: character columns }
  Row.EndLine      := Integer(ALast .EndPoint  .row   ) + 1;
  Row.EndCol       := Utf8ByteColToCharCol(AState.Source, ALast.EndByte, ALast.EndPoint.column) + 1;
  AState.DfmProps.Add(Row);
  Result:= AState.DfmProps.Count - 1;
end;

procedure EmitDfmPropValue(const AState: TDfmState; const ARange: TTSNode; const AName: string; const AValue: TTSNode;
  AObjOrd, AParent, ADepth: Integer); forward;

{ 151 Y2: the item rows of a collection value (`< item .. end item .. end >`). The
  grammar's _item is hidden, so an item is the span from its anonymous `item`
  token to its `end` token; its properties are the named children in between. }
procedure EmitDfmItems(const AState: TDfmState; const AItems: TTSNode; AObjOrd, AParent, ADepth: Integer);
var
  i       : Integer;
  ItemIdx : Integer;
  C       : TTSNode;
  NameNode: TTSNode;
  Row     : TDfmPropertyRow;
begin
  ItemIdx:= -1;
  for i:= 0 to AItems.ChildCount - 1 do
  begin
    C:= AItems.Child(i);
    if C.IsNamed then
    begin
      if (C.NodeType = 'property') and (ItemIdx >= 0) then
      begin
        NameNode:= C.ChildByField('name');
        if not NameNode.IsNull then
          EmitDfmPropValue(AState, C, NodeText(NameNode, AState.Source), C.ChildByField('value'), AObjOrd, ItemIdx, ADepth + 1);
      end;
    end
    else if SameText(C.NodeType, 'item') then
      ItemIdx:= AddDfmPropRow(AState, C, C, DfmPropRow(AObjOrd, AParent, ADepth, 'item', 'item', ''))
    else if SameText(C.NodeType, 'end') and (ItemIdx >= 0) then
    begin
      Row:= AState.DfmProps[ItemIdx];
      Row.EndLine:= Integer(C.EndPoint.row   ) + 1;
      Row.EndCol := Utf8ByteColToCharCol(AState.Source, C.EndByte, C.EndPoint.column) + 1; { 1.52 BK-COLS2: character columns }
      AState.DfmProps[ItemIdx]:= Row;
      ItemIdx:= -1;
    end;
  end;
end;

{ 2.15: the rows of a list. Delphi reads strings and #nn codes that touch ('CODE'#9'10') as ONE string; the grammar
  gives a node for each part. So string nodes with nothing between them are one element. }
procedure EmitDfmListItems(const AState: TDfmState; const AList: TTSNode; AObjOrd, AParent, ADepth: Integer);
var
  I    : Integer;
  First: TTSNode;
  Last : TTSNode;
begin
  I:= 0;
  while I < AList.NamedChildCount do
  begin
    First:= AList.NamedChild(I);
    Inc(I);
    if First.NodeType = 'comment' then Continue;
    if DfmPropValueKind(First) <> 'string' then
    begin
      EmitDfmPropValue(AState, First, '', First, AObjOrd, AParent, ADepth);
      Continue;
    end;
    Last:= First;
    var Parts: TArray<string>:= [DfmPropDecodeString(First, AState.Source)];
    while (I < AList.NamedChildCount) and (AList.NamedChild(I).StartByte = Last.EndByte) and (AList.NamedChild(I).NodeType = 'string') do
    begin
      Last:= AList.NamedChild(I);
      Parts:= Parts + [DfmPropDecodeString(Last, AState.Source)];
      Inc(I);
    end;
    AddDfmPropRow(AState, First, Last, DfmPropRow(AObjOrd, AParent, ADepth, '', 'string', string.Join('', Parts)));
  end;
end;

{ 151 Y2: one row for the value AValue (a property when ARange is the property
  node, a list element when ARange = AValue), then its children: list elements
  (Name '') or collection items. Comments inside a list are not elements. }
procedure EmitDfmPropValue(const AState: TDfmState; const ARange: TTSNode; const AName: string; const AValue: TTSNode;
  AObjOrd, AParent, ADepth: Integer);
var
  Kind: string ;
  Txt : string ;
  Idx : Integer;
begin
  Kind:= DfmPropValueKind(AValue);
  Txt := if Kind = 'string' then DfmPropDecodeString(AValue, AState.Source)
         else if AValue.IsNull or (Kind = 'list') or (Kind = 'collection') or (Kind = 'binary') then ''
         else StringReplace(StringReplace(NodeText(AValue, AState.Source), #13#10, #10, [rfReplaceAll]), #13, #10, [rfReplaceAll]);
  Idx:= AddDfmPropRow(AState, ARange, ARange, DfmPropRow(AObjOrd, AParent, ADepth, AName, Kind, Txt));
  if Kind = 'list' then
    EmitDfmListItems(AState, AValue, AObjOrd, Idx, ADepth + 1)
  else if Kind = 'collection' then
    EmitDfmItems(AState, AValue, AObjOrd, Idx, ADepth + 1);
end;

{ 1.68 EXT168-GH22DFMEV layer 1 (GitHub #22): an event-named DFM property -- its LAST dotted segment
  starts with On, Before or After (`OnClick`, `BeforeOpen`, `AfterScroll`, `Properties.OnChange`):
  the TControl / TDataSet / TField / TApplicationEvents shapes. Case-sensitive, as the `On` test it
  replaces (which looked at the first two characters of the WHOLE dotted name, so every
  `Properties.OnChange` of a cx editor was missed). }
function IsDfmEventPropName(const APropName: string): Boolean;
const
  EVENT_PREFIXES: array[0..2] of string = ('On', 'Before', 'After');
begin
  var Last:= Copy(APropName, LastDelimiter('.', APropName) + 1, MaxInt);
  for var P in EVENT_PREFIXES do
    if Last.StartsWith(P) then Exit(True);
  Result:= False;
end;

{ 1.68 EXT168-GH22DFMEV layer 2: the lowercased names of the methods the DFM root class ARootClass,
  or an ancestor of it declared in the same unit, IMPLEMENTS in the sibling unit APasPath -- a text
  scan of the implementation headers (`procedure TForm1.tmrTick(`), not a parse: the .dfm is parsed
  on its own and the unit's symbols are not available here. The ancestor chain follows
  `TX = class(TY` headers of the same file and stops at the first class the file does not declare.
  Empty when the unit is missing or unreadable (absence over a wrong binding). Caller owns the set. }
function DfmRootMethodNames(const APasPath, ARootClass: string): THashSet<string>;
const
  MAX_CHAIN  = 64; { cycle guard for a malformed heritage loop }
  RX_HERITAGE = '(?im)\b([A-Za-z_]\w*)[ \t]*=[ \t]*class[ \t]*\([ \t]*([A-Za-z_][\w.]*)';
  RX_IMPL     = '(?im)^[ \t]*(?:class[ \t]+)?(?:procedure|function|constructor|destructor)[ \t]+([A-Za-z_]\w*)[ \t]*\.[ \t]*([A-Za-z_]\w*)';
var
  Text : string;
  Anc  : TDictionary<string, string>;
  Chain: THashSet<string>;
  M    : TMatch;
  C    : string;
begin
  Result:= THashSet<string>.Create;
  if (APasPath = '') or (ARootClass = '') or not FileExists(APasPath) then Exit;
  try
    Text:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(TFile.ReadAllBytes(APasPath), APasPath));
  except  // an unreadable sibling unit (locked / vanished between FileExists and the read) means no layer-2 bindings for this .dfm -- absence over a wrong fact; raising would drop the whole .dfm from the index
    on EInOutError do Exit;
    on EFileStreamError do Exit;
  end;
  Anc  := TDictionary<string, string>.Create;
  Chain:= THashSet<string>.Create;
  try
    for M in TRegEx.Matches(Text, RX_HERITAGE) do
    begin
      C:= LowerCase(M.Groups[1].Value);
      if not Anc.ContainsKey(C) then Anc.Add(C, LowerCase(Copy(M.Groups[2].Value, LastDelimiter('.', M.Groups[2].Value) + 1, MaxInt)));
    end;
    C:= LowerCase(ARootClass);
    while (C <> '') and not Chain.Contains(C) and (Chain.Count < MAX_CHAIN) do
    begin
      Chain.Add(C);
      if not Anc.TryGetValue(C, C) then Break;
    end;
    for M in TRegEx.Matches(Text, RX_IMPL) do
      if Chain.Contains(LowerCase(M.Groups[1].Value)) then Result.Add(LowerCase(M.Groups[2].Value));
  finally
    Chain.Free;
    Anc.Free;
  end;
end;

{ 1.68 EXT168-GH22DFMEV layer 2: True when AName (a bare identifier value) names a method of the root
  class -- see DfmRootMethodNames; the set is read once per .dfm, on the first ByValue candidate.
  Always False without a sibling unit (AState.PasPath = ''). }
function DfmRootMethodsHas(const AState: TDfmState; const AName: string): Boolean;
begin
  if AState.PasPath = '' then Exit(False);
  if AState.RootMethods = nil then AState.RootMethods:= DfmRootMethodNames(AState.PasPath, AState.RootClass);
  Result:= AState.RootMethods.Contains(LowerCase(AName));
end;

procedure WalkProperty(const ANode: TTSNode; const AState: TDfmState; const AObjectName: string; AObjOrd: Integer);
var
  NameNode   : TTSNode;
  ValueNode  : TTSNode;
  NameInner  : TTSNode;
  PropName   : string ;
  HandlerName: string ;
  i          : Integer;
begin
  NameNode := ANode.ChildByField('name' );
  ValueNode:= ANode.ChildByField('value');
  if NameNode.IsNull then Exit;
  // qualified_identifier wraps an identifier (or chain). Take whole text.
  PropName:= NodeText(NameNode, AState.Source);
  if PropName = '' then Exit;
  if AState.DfmProps <> nil then EmitDfmPropValue(AState, ANode, PropName, ValueNode, AObjOrd, -1, 0); { 151 Y2 }
  // Event bindings: an identifier_value (a method name) on an event-named property
  // (1.68 EXT168-GH22DFMEV layer 1: last dotted segment On* / Before* / After*), or on
  // any other property when the value names a method of the root class (layer 2: the
  // event-binding ref only when the sibling unit confirms it; the EventBindings triple
  // as a ByValue candidate, which its consumer confirms -- see TDfmEventBinding.ByValue).
  var IsEventName:= IsDfmEventPropName(PropName);
  if not ValueNode.IsNull and (ValueNode.NodeType = 'identifier_value') then
  begin
    HandlerName:= '';
    for i:= 0 to ValueNode.NamedChildCount - 1 do
    begin
      NameInner:= ValueNode.NamedChild(i);
      if NameInner.NodeType = 'qualified_identifier' then
      begin
        HandlerName:= NodeText(NameInner, AState.Source);
        Break;
      end;
    end;
    var ByValue:= not IsEventName;
    if ByValue and HandlerName.Contains('.') then HandlerName:= ''; { `DataSource = DM.ds1`: never a method of the root }
    if HandlerName <> '' then
    begin
      if (not ByValue) or DfmRootMethodsHas(AState, HandlerName) then AState.EmitRef('event-binding', HandlerName, ValueNode);
      // ADP2 T6: also record the full (object, event-property, handler)
      // triple -- the EmitRef call above stores ONLY the handler name (the
      // pre-existing 'event-binding' reference, kept as-is for its existing
      // consumers, e.g. FindEventHandlersForForm/DRagLint.Wiring), which
      // cannot answer "which control/property is THIS handler wired to".
      // See ExtractDfmEventBindings' header comment.
      var EB:= Default(TDfmEventBinding);
      EB.ObjectName := AObjectName;
      EB.EventProp  := PropName;
      EB.HandlerName:= HandlerName;
      EB.ByValue    := ByValue;
      AState.EventBindings.Add(EB);
    end;
  end;
  // v10: harvest string property text for the text index.
  // v22: ...and EVERY other value kind, not only strings. Until now a DFM
  // property was searchable only when its value happened to be quoted, so
  // `query --text clBtnFace --source dfm` and `--text akLeft` returned NOTHING
  // while `Caption = 'x'` was found -- a gap that reads as "the text index is
  // broken" rather than "this value kind was never emitted".
  //
  // VALUE NODE TYPES, MEASURED with tools\dumpdfm (2026-09-09) rather than
  // guessed -- the plan listed them as UNMEASURED and they had to be dumped:
  //   Left = 8            -> number      (child: integer)
  //   Visible = False     -> boolean     (child: false/true)
  //   Color = clBtnFace   -> identifier_value
  //   Anchors = [akLeft]  -> set
  //   Caption = 'Hello'   -> string      (already handled, above)
  //   Picture.Data = {..} -> binary_blob  <- SKIPPED, see below
  //
  // binary_blob IS ITS OWN NODE TYPE, which is what makes the blob skip exact
  // instead of a size heuristic. Emitting those would put every glyph and
  // embedded image in the corpus into string_literals and hand the FTS index
  // pages of hex to tokenise, for content no one will ever search by name.
  if (not ValueNode.IsNull) and (ValueNode.NodeType <> 'string')
     and (ValueNode.NodeType <> 'binary_blob') then
  begin
    var Lit: TStringLiteral; Lit:= Default(TStringLiteral);
    Lit.Source   := 'dfm';
    Lit.Kind     := 'dfm-prop';
    Lit.OwnerName:= PropName;
    Lit.Text     := CollapseDfmWs(NodeText(ValueNode, AState.Source));
    { A cap, because a `set` or an identifier list has no natural bound and one
      pathological property must not be able to bloat the text index. 256 is the
      plan's figure; every value kind measured above is far below it, so the cap
      is a backstop rather than a routine truncation. Truncated rather than
      dropped: a searchable prefix beats an absent row. }
    if Length(Lit.Text) > MaxDfmLiteralText then Lit.Text:= Copy(Lit.Text, 1, MaxDfmLiteralText);
    if Lit.Text <> '' then
    begin
      Lit.StartLine:= Integer(ValueNode.StartPoint.row   ) + 1;
      Lit.StartCol := Utf8ByteColToCharCol(AState.Source, ValueNode.StartByte, ValueNode.StartPoint.column) + 1; { 1.52 BK-COLS2: character columns }
      Lit.EndLine  := Integer(ValueNode.EndPoint  .row   ) + 1;
      Lit.EndCol   := Utf8ByteColToCharCol(AState.Source, ValueNode.EndByte, ValueNode.EndPoint.column) + 1;
      AState.Literals.Add(Lit);
    end;
  end
  else if (not ValueNode.IsNull) and (ValueNode.NodeType = 'string') then
  begin
    var Lit: TStringLiteral; Lit:= Default(TStringLiteral);
    Lit.Source   := 'dfm';
    Lit.Kind     := 'dfm-prop';
    Lit.OwnerName:= PropName;
    Lit.Text     := DfmDecodeString(ValueNode, AState.Source);
    if Lit.Text <> '' then
    begin
      Lit.StartLine:= Integer(ValueNode.StartPoint.row   ) + 1;
      Lit.StartCol := Utf8ByteColToCharCol(AState.Source, ValueNode.StartByte, ValueNode.StartPoint.column) + 1; { 1.52 BK-COLS2: character columns }
      Lit.EndLine  := Integer(ValueNode.EndPoint  .row   ) + 1;
      Lit.EndCol   := Utf8ByteColToCharCol(AState.Source, ValueNode.EndByte, ValueNode.EndPoint.column) + 1;
      AState.Literals.Add(Lit);
    end;
  end;
end; // procedure

procedure WalkObject(const ANode: TTSNode; const AState: TDfmState; AParentSymbolIdx: Integer; const AParentQualifiedName: string; AIsRoot: Boolean);
var
  NameNode : TTSNode    ;
  ClassNode: TTSNode    ;
  ChildNode: TTSNode    ;
  ObjName  : string     ;
  ObjClass : string     ;
  QName    : string     ;
  Signature: string     ;
  Kind     : TSymbolKind;
  Idx      : Integer    ;
  ObjOrd   : Integer    ;
  i        : Integer    ;
begin
  NameNode := ANode.ChildByField('name' );
  ClassNode:= ANode.ChildByField('class');
  if NameNode.IsNull then Exit;
  ObjName:= NodeText(NameNode, AState.Source);
  if ObjName = '' then Exit;
  ObjClass:= '';
  if not ClassNode.IsNull then ObjClass:= NodeText(ClassNode, AState.Source);
  QName:= if AParentQualifiedName <> '' then AParentQualifiedName + '.' + ObjName else ObjName;
  Signature:= ObjClass;
  Kind:= if AIsRoot then skForm else skComponent;
  if AIsRoot and (AState.RootClass = '') then AState.RootClass:= ObjClass; { 1.68 EXT168-GH22DFMEV layer 2 }
  Idx:= AState.Emit(Kind, ObjName, QName, Signature, AParentSymbolIdx, ANode);
  EmitDfmObject(AState, ANode, ObjName, ObjClass, AParentQualifiedName, QName, Idx); { 149 EX2 (F5) }
  ObjOrd:= AState.DfmObjects.Count - 1; { 151 Y2: this block's dfm_objects ordinal, before the children add theirs }

  { THE TYPE ON THE `object` LINE IS ITS OWN TOKEN CLASS, so `query --text
    "TOvcTable" --source dfm` can answer "which forms hold a component of this
    type, and how many". Until 2026-09-08 the DFM text index carried property
    VALUES only (`dfm-prop`), so that question returned 0 against a form holding
    28 such blocks -- and the only way to answer it was to read the .dfm as
    text, which is what the index exists to replace. It is the FIRST question
    asked before a component conversion.

    Emitted as `dfm-type` rather than folded into `dfm-prop` so the two stay
    separable: a caller can ask for types alone instead of substring-matching a
    property value that happens to contain a class name. The class name is
    already captured as the symbol's Signature above; this makes it SEARCHABLE
    rather than only reachable once you know which symbol to ask about. }
  if (not ClassNode.IsNull) and (ObjClass <> '') then
  begin
    var TypeLit: TStringLiteral; TypeLit:= Default(TStringLiteral);
    TypeLit.Source   := 'dfm';
    TypeLit.Kind     := 'dfm-type';
    TypeLit.OwnerName:= ObjName;
    TypeLit.Text     := ObjClass;
    TypeLit.StartLine:= Integer(ClassNode.StartPoint.row   ) + 1;
    TypeLit.StartCol := Utf8ByteColToCharCol(AState.Source, ClassNode.StartByte, ClassNode.StartPoint.column) + 1; { 1.52 BK-COLS2: character columns }
    TypeLit.EndLine  := Integer(ClassNode.EndPoint  .row   ) + 1;
    TypeLit.EndCol   := Utf8ByteColToCharCol(AState.Source, ClassNode.EndByte, ClassNode.EndPoint.column) + 1;
    AState.Literals.Add(TypeLit);
  end;

  for i:= 0 to ANode.NamedChildCount - 1 do
  begin
    ChildNode:= ANode.NamedChild(i);
    if ChildNode.NodeType      = 'object' then WalkObject(ChildNode, AState, Idx, QName, False)
    else if ChildNode.NodeType = 'property' then WalkProperty(ChildNode, AState, ObjName, ObjOrd);
  end;
end; // procedure

{ Parses ASource (UTF-8, already transcoded) with AParser, whose Language the
  caller has set. The ONE copy of the tree-sitter read callback, shared by
  ExtractDfmEventBindings and TDFMParser.Parse (150 DF2: was duplicated, lint
  duplicate-code). Returns the tree; the caller owns and frees it. }
function ParseDfmSource(const AParser: TTSParser; const ASource: TBytes): TTSTree;
var
  Source: TBytes;
begin
  Source:= ASource;
  Result:= AParser.Parse(
    function (AByteIndex: UInt32; APosition: TTSPoint; var ABytesRead: UInt32): TBytes
    var Remaining: Integer;
    begin
      Remaining:= Length(Source) - Integer(AByteIndex);
      if Remaining <= 0 then
      begin
        ABytesRead:= 0;
        SetLength(Result, 0);
        Exit;
      end;
      SetLength(Result, Remaining);
      Move(Source[AByteIndex], Result[0], Remaining);
      ABytesRead:= Remaining;
    end, TTSInputEncoding.TSInputEncodingUTF8);
end;
function ExtractDfmEventBindings(const ASource: TBytes; const APath: string): TArray<TDfmEventBinding>;
var
  Source: TBytes   ;
  Parser: TTSParser;
  Tree  : TTSTree  ;
  State : TDfmState;
  Root  : TTSNode  ;
  Child : TTSNode  ;
  i     : Integer  ;
begin
  Result:= nil;
  { Binary DFM files start with $FF; the text-DFM grammar cannot handle them --
    mirrors TDFMParser.Parse's own guard (see that function's comment). Checked
    on ASource exactly as given (no transcoding here -- see this function's
    <param> comment), so a genuine binary DFM is never misread as text. }
  if IsBinaryDfmBytes(ASource) then Exit;
  Source:= EnsureUtf8Bytes(ASource, APath);

  Parser:= TTSParser.Create;
  try
    Parser.Language:= tree_sitter_dfm;
    Tree:= ParseDfmSource(Parser, Source);
    try
      State:= TDfmState.Create(Source);
      try
        Root:= Tree.RootNode;
        for i:= 0 to Root.NamedChildCount - 1 do
        begin
          Child:= Root.NamedChild(i);
          if Child.NodeType = 'object' then WalkObject(Child, State, -1, '', True);
        end;
        Result:= State.EventBindings.ToArray;
        { EXT-DFMEV: stamp the root object's class on every binding (DfmObjects[0] is the root block). }
        if State.DfmObjects.Count > 0 then
          for var B:= 0 to High(Result) do Result[B].RootClass:= State.DfmObjects[0].ClassName;
      finally
        State.Free;
      end;
    finally
      Tree.Free;
    end;
  finally
    Parser.Free;
  end;
end; // function

function ExtractDfmPropertyRowsFromBytes(const ASource: TBytes): TArray<TDfmPropertyRow>;
var
  Source: TBytes   ;
  Parser: TTSParser;
  Tree  : TTSTree  ;
  State : TDfmState;
  Root  : TTSNode  ;
  i     : Integer  ;
begin
  Result:= nil;
  if IsBinaryDfmBytes(ASource) then Exit; { the text grammar cannot read a binary .dfm (no dfm_objects either) }
  Source:= EnsureUtf8Bytes(ASource);
  Parser:= TTSParser.Create;
  try
    Parser.Language:= tree_sitter_dfm;
    Tree:= ParseDfmSource(Parser, Source);
    try
      State:= TDfmState.Create(Source);
      try
        State.DfmProps:= TList<TDfmPropertyRow>.Create;
        Root:= Tree.RootNode;
        for i:= 0 to Root.NamedChildCount - 1 do
          if Root.NamedChild(i).NodeType = 'object' then WalkObject(Root.NamedChild(i), State, -1, '', True);
        Result:= State.DfmProps.ToArray;
      finally
        State.Free;
      end;
    finally
      Tree.Free;
    end;
  finally
    Parser.Free;
  end;
end; // function

/// <summary>Appends one diagnostic per ERROR / MISSING node of the tree to ADiags (at most AMaxErrors of them).</summary>
/// <remarks>The nodes come from CollectErrorNodes: any depth, none inside another ERROR node.
/// The column is a CHARACTER (UTF-16) column, like every other .dfm column since 1.52 BK-COLS2
/// (BK-TAILS-ENG: this message still printed the tree-sitter byte column).</remarks>
procedure CollectParseErrors(const ARoot: TTSNode; const ASource: TBytes; const AFilePath: string; var ADiags: TArray<string>; AMaxErrors: Integer);
begin
  for var Node: TTSNode in CollectErrorNodes(ARoot, AMaxErrors) do
  begin
    var Pt: TTSPoint:= Node.StartPoint;
    ADiags:= ADiags + [Format('%s(%d,%d): parse error [%s]', [AFilePath, Integer(Pt.row) + 1, Utf8ByteColToCharCol(ASource, Node.StartByte, Pt.column) + 1, Node.NodeType])];
  end;
end;

{ TDFMParser }

constructor TDFMParser.Create;
begin
  inherited Create;
  FLanguage:= tree_sitter_dfm;
end;

function TDFMParser.LanguageName: string;
begin
  Result:= 'dfm';
end;

{ 1.69 FWREC-3 (.fmx half): a FireMonkey form file is the same object/end text (or TPF0 binary)
  as a VCL .dfm, so the one parser serves both; before, a .fmx got no files row, no dfm_objects and
  its handlers no dfm_event. Which unit a form file pairs with (files.form_file_id) and the
  .dfm-only store branches are EXT169-STORE's (Core.Indexer). }
function TDFMParser.FileExtensions: TArray<string>;
begin
  Result:= ['.dfm', '.fmx'];
end;

{ 2.10 R6: Windows nests 50 windows at most, so a deeper file is damaged. Every object keeps the names of all objects around it: the store
  took 4 GB for 1500 levels and 35 GB for 3000. }
procedure CheckObjectNesting(const AObjects: TList<TDfmObjectRow>);
const
  MAX_OBJECT_DEPTH = 500;
begin
  for var Obj: TDfmObjectRow in AObjects do
    if Obj.Depth > MAX_OBJECT_DEPTH then
      raise ETreeTooDeep.CreateFmt('nesting too deep: more than %d objects inside each other at line %d, the file is not read', [MAX_OBJECT_DEPTH, Obj.StartLine]);
end;

function TDFMParser.Parse(const ASource: TBytes; const AFilePath: string): TParseResult;
var
  Parser: TTSParser;
  Tree  : TTSTree  ;
  Source: TBytes   ;
  State : TDfmState;
  Root  : TTSNode  ;
  Child : TTSNode  ;
  i     : Integer  ;
begin
  Result:= Default(TParseResult);
  { Binary DFM files start with $FF; the text-DFM parser cannot handle them. }
  if IsBinaryDfmBytes(ASource) then
  begin
    Result.Diagnostics:= [AFilePath + ': binary DFM (TPF0) -- save as Text DFM in the IDE to index this file'];
    Exit;
  end;
  Source:= ASource;
  Tree  := nil;
  State := nil;
  Parser:= TTSParser.Create;
  try
    Parser.Language:= FLanguage;
    Tree:= ParseDfmSource(Parser, Source);
    State:= TDfmState.Create(Source);
    if AFilePath <> '' then State.PasPath:= ChangeFileExt(AFilePath, '.pas'); { 1.68 EXT168-GH22DFMEV layer 2 }
    Root:= Tree.RootNode;
    if Root.HasError then CollectParseErrors(Root, Source, AFilePath, Result.Diagnostics, MaxParseDiagnostics);
    // source_file -> [object ...]. Top-level objects are forms.
    for i:= 0 to Root.NamedChildCount - 1 do
    begin
      Child:= Root.NamedChild(i);
      if Child.NodeType = 'object' then WalkObject(Child, State, -1, '', True);
    end;
    CheckObjectNesting(State.DfmObjects);
    Result.Symbols   := State.Symbols   .ToArray;
    Result.References:= State.References.ToArray;
    Result.Literals  := State.Literals  .ToArray;
    Result.DfmObjects:= State.DfmObjects.ToArray; { 149 EX2 (F5) }
    { 150 Y2: the navigation tree forms-csv / menu-tree read (dfm_nav_nodes / dfm_nav_props). }
    ScanDfmNav(DfmNavLinesFromBytes(Source), Result.DfmNavNodes, Result.DfmNavProps);
  finally
    State.Free;
    Tree.Free;
    Parser.Free;
  end; // try
end; // function

end.
