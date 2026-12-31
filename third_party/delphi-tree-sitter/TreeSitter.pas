unit TreeSitter;

interface

uses
  SysUtils
  , System.Generics.Collections
  , TreeSitterLib
  ;

const
  /// <summary>The deepest syntax tree a parse returns, in levels; a deeper one raises ETreeTooDeep.</summary>
  /// <remarks>The deepest tree of about 30000 real units has 818 levels (a chain of 810 concatenations).</remarks>
  MAX_TREE_DEPTH = 4000;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: TreeSitter.TTSParser.ParseString (TreeSitter.pas), TreeSitter.TTSParser.SetLanguage (TreeSitter.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ETreeSitterException = Exception;

  /// <summary>The source is nested deeper than MAX_TREE_DEPTH; the message gives the line where the limit is passed.</summary>
  ETreeTooDeep = class(Exception);

  //some aliases, so TreeSitterLib is not needed in uses clause
  /// <remarks>
  /// <!-- drag-lint:auto -->some aliases, so TreeSitterLib is not needed in uses clause
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.pas), declaration (DRagLint.Diagnostics.AstChecks.pas), declaration (DRagLint.Diagnostics.ParseCache.pas), declaration (DRagLint.Index.CallResolver.pas), DRagLint.CLI.TreeSitterGrammarVersion (DRagLint.CLI.pas) (+13 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  PTSLanguage = TreeSitterLib.PTSLanguage;
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (TreeSitter.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTSLanguage = TSLanguage;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (TreeSitter.pas), TreeSitter.TTSLanguageHelper.GetFieldId (TreeSitter.pas), TreeSitter.TTSLanguageHelper.GetFieldName (TreeSitter.pas), TreeSitter.TTSTreeCursor.GetCurrentFieldId (TreeSitter.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSFieldId    = TreeSitterLib.TSFieldId;
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (TreeSitter.pas), TreeSitter.TTSLanguageHelper.GetSymbolForName (TreeSitter.pas), TreeSitter.TTSLanguageHelper.GetSymbolName (TreeSitter.pas), TreeSitter.TTSNodeHelper.GrammarSymbol (TreeSitter.pas), TreeSitter.TTSNodeHelper.Symbol (TreeSitter.pas) (+2 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSSymbol     = TreeSitterLib.TSSymbol;
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (TreeSitter.pas), TreeSitter.TTSLanguageHelper.GetSymbolType (TreeSitter.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSSymbolType = TreeSitterLib.TSSymbolType;

  PTSGetLanguageFunc = ^TTSGetLanguageFunc;
  /// <returns><!-- drag-lint:auto type -->PTSLanguage</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.TreeSitterGrammarVersion (DRagLint.CLI.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTSGetLanguageFunc = function(): PTSLanguage; cdecl;

  TTSLanguageHelper = record helper for TTSLanguage
    private
      /// <param name="AFieldId"><!-- drag-lint:auto type -->TSFieldId</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed:
      /// string(AnsiString(ts_language_field_name_for_id(@Self, AFieldId))).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: AnsiString, TreeSitterLib.ts_language_field_name_for_id</para>
      /// <seealso cref="TreeSitterLib.ts_language_field_name_for_id"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.FieldCount"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldId"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetSymbolForName"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetSymbolName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function GetFieldName(AFieldId: TSFieldId): string                               ;
      /// <param name="AFieldName"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TSFieldId -- Observed:
      /// ts_language_field_id_for_name(@Self, PAnsiChar(ansiFieldName),
      /// Length(ansiFieldName)).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: AnsiString, PAnsiChar, TreeSitterLib.ts_language_field_id_for_name</para>
      /// <seealso cref="TreeSitterLib.ts_language_field_id_for_name"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.FieldCount"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldName"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetSymbolForName"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetSymbolName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function GetFieldId(const AFieldName: string): TSFieldId                         ;
      /// <param name="ASymbol"><!-- drag-lint:auto type -->TSSymbol</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed:
      /// string(AnsiString(ts_language_symbol_name(@Self, ASymbol))).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: AnsiString, TreeSitterLib.ts_language_symbol_name</para>
      /// <seealso cref="TreeSitterLib.ts_language_symbol_name"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.FieldCount"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldId"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldName"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetSymbolForName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function GetSymbolName(ASymbol: TSSymbol): string                                ;
      /// <param name="ASymbolName"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AIsNamed"><!-- drag-lint:auto type -->Boolean</param>
      /// <returns><!-- drag-lint:auto -->TSSymbol -- Observed:
      /// ts_language_symbol_for_name(@Self, PAnsiChar(ansiSymbolName),
      /// Length(ansiSymbolName), AIsNamed).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: AnsiString, PAnsiChar, TreeSitterLib.ts_language_symbol_for_name</para>
      /// <seealso cref="TreeSitterLib.ts_language_symbol_for_name"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.FieldCount"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldId"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldName"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetSymbolName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function GetSymbolForName(const ASymbolName: string; AIsNamed: Boolean): TSSymbol;
      /// <param name="ASymbol"><!-- drag-lint:auto type -->TSSymbol</param>
      /// <returns><!-- drag-lint:auto -->TSSymbolType -- Observed:
      /// ts_language_symbol_type(@Self, ASymbol).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_language_symbol_type</para>
      /// <seealso cref="TreeSitterLib.ts_language_symbol_type"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.FieldCount"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldId"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldName"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetSymbolForName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function GetSymbolType(ASymbol: TSSymbol): TSSymbolType                          ;
    public
      /// <returns><!-- drag-lint:auto -->UInt32 -- Observed: ts_language_version(@Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_language_version</para>
      /// <seealso cref="TreeSitterLib.ts_language_version"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.FieldCount"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldId"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldName"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetSymbolForName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Version    : UInt32;
      /// <summary><!-- drag-lint:auto sum -->TTSLanguageHelper</summary>
      /// <returns><!-- drag-lint:auto -->UInt32 -- Observed:
      /// ts_language_field_count(@Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_language_field_count</para>
      /// <seealso cref="TreeSitterLib.ts_language_field_count"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldId"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldName"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetSymbolForName"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetSymbolName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FieldCount : UInt32;
      /// <returns><!-- drag-lint:auto -->UInt32 -- Observed:
      /// ts_language_symbol_count(@Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_language_symbol_count</para>
      /// <seealso cref="TreeSitterLib.ts_language_symbol_count"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.FieldCount"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldId"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldName"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetSymbolForName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function SymbolCount: UInt32;

      /// <param name="AState"><!-- drag-lint:auto type -->TSStateId</param>
      /// <param name="ASymbol"><!-- drag-lint:auto type -->TSSymbol</param>
      /// <returns><!-- drag-lint:auto -->TSStateId -- Observed:
      /// ts_language_next_state(@Self, AState, ASymbol).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_language_next_state</para>
      /// <seealso cref="TreeSitterLib.ts_language_next_state"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.FieldCount"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldId"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetFieldName"/>
      /// <seealso cref="TreeSitter.TTSLanguageHelper.GetSymbolForName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function NextState(AState: TSStateId; ASymbol: TSSymbol): TSStateId;

      property FieldName[AFieldId: TSFieldId]                             : string read GetFieldName       ;
      property FieldId[const AFieldName: string]                          : TSFieldId read GetFieldId      ;
      property SymbolName[ASymbol: TSSymbol]                              : string read GetSymbolName      ;
      property SymbolForName[const ASymbolName: string; AIsNamed: Boolean]: TSSymbol read GetSymbolForName ;
      property SymbolType[ASymbol: TSSymbol]                              : TSSymbolType read GetSymbolType;
  end; // record

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Diagnostics.ParseCache.pas) ?, DRagLint.Index.CallResolver.TCallResolver.WithStatementsOf (DRagLint.Index.CallResolver.pas) ?, TreeSitter.TTSParser.Parse (TreeSitter.pas), TreeSitter.TTSParser.ParseString (TreeSitter.pas), TreeSitter.TTSTree.Clone (TreeSitter.pas) (+14 more)</para>
  /// <para>Used in units: DRagLint.Convert.DfmReemit, DRagLint.Diagnostics.ParseCache, DRagLint.Index.CallResolver, DRagLint.Lint.Linter, DRagLint.LSP.Feature.FoldingRange, DRagLint.LSP.Feature.InlayHint, DRagLint.LSP.Feature.SemanticTokens, DRagLint.LSP.Server, DRagLint.LSP.SyntaxTree, DRagLint.Parser.Delphi13, DRagLint.Parser.DFM, TreeSitter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTSTree    = class;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: DRagLint.Analysis.Cfg.FindClassDecl (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.ForLoopAlwaysExecutes (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.TBuilderState.EmitStmt (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Flow.Lattices.FirstIdentChild (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.FirstOperandChild (DRagLint.Analysis.Flow.Lattices.pas) (+1154 more)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TTSNode  = TSNode;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit.CheckList (DRagLint.Diagnostics.AstChecks.pas) ?, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRaiseInFinally.SearchForRaise (DRagLint.Diagnostics.AstChecks.pas) ?, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSwallowedExcept.Visit (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors.Visit (DRagLint.Diagnostics.AstChecks.pas) ?, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnusedLocals.CheckProc (DRagLint.Diagnostics.AstChecks.pas) ? (+72 more)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TTSPoint = TSPoint;

    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: DRagLint.Convert.DfmReemit.ParseDfmBlock (DRagLint.Convert.DfmReemit.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.Get (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Index.CallResolver.TCallResolver.WithStatementsOf (DRagLint.Index.CallResolver.pas), DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas), DRagLint.LSP.SyntaxTree.ParseDelphiUtf8 (DRagLint.LSP.SyntaxTree.pas) (+5 more)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TTSInputEncoding = TreeSitterLib.TSInputEncoding;

    /// <param name="AByteIndex"><!-- drag-lint:auto type -->UInt32</param>
    /// <param name="APosition"><!-- drag-lint:auto type -->TTSPoint</param>
    /// <param name="ABytesRead"><!-- drag-lint:auto type -->var UInt32</param>
    /// <returns><!-- drag-lint:auto type -->TBytes</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: declaration (TreeSitter.pas), TreeSitter.TTSParser.Parse (TreeSitter.pas)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TTSParseReadFunction = reference to function (AByteIndex: UInt32; APosition: TTSPoint; var ABytesRead: UInt32): TBytes;

    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: DRagLint.Convert.DfmReemit.ParseDfmBlock (DRagLint.Convert.DfmReemit.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.Get (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Index.CallResolver.TCallResolver.WithStatementsOf (DRagLint.Index.CallResolver.pas), DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas), DRagLint.LSP.SyntaxTree.ParseDelphiUtf8 (DRagLint.LSP.SyntaxTree.pas) (+5 more)</para>
    /// <para>Used in units: DRagLint.Convert.DfmReemit, DRagLint.Diagnostics.ParseCache, DRagLint.Index.CallResolver, DRagLint.Lint.Linter, DRagLint.LSP.SyntaxTree, DRagLint.Parser.Delphi13, DRagLint.Parser.DFM</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TTSParser = class
      strict private
        FParser: PTSParser               ;
        /// <returns><!-- drag-lint:auto -->PTSLanguage -- Observed:
        /// ts_parser_language(FParser).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitterLib.ts_parser_language</para>
        /// <para>Reads: FParser</para>
        /// <seealso cref="TreeSitterLib.ts_parser_language"/>
        /// <seealso cref="TreeSitter.TTSParser.Create"/>
        /// <seealso cref="TreeSitter.TTSParser.Destroy"/>
        /// <seealso cref="TreeSitter.TTSParser.Parse"/>
        /// <seealso cref="TreeSitter.TTSParser.ParseString"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GetLanguage: PTSLanguage;
        /// <param name="Value"><!-- drag-lint:auto type -->const PTSLanguage</param>
        /// <exception cref="ETreeSitterException"><!-- drag-lint:auto exc -->Failed to set parser language to 0x%p</exception>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Called from: DRagLint.Convert.DfmReemit.ParseDfmBlock (DRagLint.Convert.DfmReemit.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.Get (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Index.CallResolver.TCallResolver.WithStatementsOf (DRagLint.Index.CallResolver.pas), DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas), DRagLint.LSP.SyntaxTree.ParseDelphiUtf8 (DRagLint.LSP.SyntaxTree.pas) (+4 more)</para>
        /// <para>Used in (via property Language): DRagLint.Convert.DfmReemit.ParseDfmBlock (DRagLint.Convert.DfmReemit.pas) [w], DRagLint.Diagnostics.ParseCache.TAstParseCache.Get (DRagLint.Diagnostics.ParseCache.pas) [w], DRagLint.Index.CallResolver.TCallResolver.WithStatementsOf (DRagLint.Index.CallResolver.pas) [w], DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas) [w], DRagLint.LSP.SyntaxTree.ParseDelphiUtf8 (DRagLint.LSP.SyntaxTree.pas) [w] (+4 more)</para>
        /// <para>Calls: TreeSitterLib.ts_parser_set_language</para>
        /// <para>Reads: FParser</para>
        /// <seealso cref="TreeSitterLib.ts_parser_set_language"/>
        /// <seealso cref="TreeSitter.TTSParser.Create"/>
        /// <seealso cref="TreeSitter.TTSParser.Destroy"/>
        /// <seealso cref="TreeSitter.TTSParser.GetLanguage"/>
        /// <seealso cref="TreeSitter.TTSParser.Parse"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        procedure SetLanguage(const Value: PTSLanguage);
      public
        /// <summary><!-- drag-lint:auto sum -->TTSParser</summary>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Called from: [drag-lint]DRagLint.Convert.DfmReemit.ParseDfmBlock (DRagLint.Convert.DfmReemit.pas), [drag-lint]DRagLint.Diagnostics.ParseCache.TAstParseCache.Get (DRagLint.Diagnostics.ParseCache.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WithStatementsOf (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas), [drag-lint]DRagLint.Lint.Linter.TLinter.HarvestFile (DRagLint.Lint.Linter.pas), [drag-lint]DRagLint.LSP.SyntaxTree.ParseDelphiUtf8 (DRagLint.LSP.SyntaxTree.pas), [drag-lint]DRagLint.Parser.Delphi13.TDelphi13Parser.Parse (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Parser.DFM.ExtractDfmEventBindings (DRagLint.Parser.DFM.pas), [drag-lint]DRagLint.Parser.DFM.TDFMParser.Parse (DRagLint.Parser.DFM.pas)</para>
        /// <para>Calls: TreeSitterLib.ts_parser_new</para>
        /// <para>virtual</para>
        /// <para>constructor</para>
        /// <para>Writes: FParser</para>
        /// <para>Directives: virtual</para>
        /// <seealso cref="TreeSitterLib.ts_parser_new"/>
        /// <seealso cref="TreeSitter.TTSParser.Destroy"/>
        /// <seealso cref="TreeSitter.TTSParser.GetLanguage"/>
        /// <seealso cref="TreeSitter.TTSParser.Parse"/>
        /// <seealso cref="TreeSitter.TTSParser.ParseString"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        constructor Create; virtual;
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitterLib.ts_parser_delete</para>
        /// <para>Reads: FParser</para>
        /// <para>Directives: override</para>
        /// <seealso cref="TreeSitterLib.ts_parser_delete"/>
        /// <seealso cref="TreeSitter.TTSParser.Create"/>
        /// <seealso cref="TreeSitter.TTSParser.GetLanguage"/>
        /// <seealso cref="TreeSitter.TTSParser.Parse"/>
        /// <seealso cref="TreeSitter.TTSParser.ParseString"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        destructor Destroy; override;

        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitterLib.ts_parser_reset</para>
        /// <para>Reads: FParser</para>
        /// <seealso cref="TreeSitterLib.ts_parser_reset"/>
        /// <seealso cref="TreeSitter.TTSParser.Create"/>
        /// <seealso cref="TreeSitter.TTSParser.Destroy"/>
        /// <seealso cref="TreeSitter.TTSParser.GetLanguage"/>
        /// <seealso cref="TreeSitter.TTSParser.Parse"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        procedure Reset;

        /// <param name="AString"><!-- drag-lint:auto type -->const string</param>
        /// <param name="AOldTree"><!-- drag-lint:auto type -->const TTSTree = nil</param>
        /// <returns><!-- drag-lint:auto -->TTSTree -- Observed: TTSTree.Create(Tree).</returns>
        /// <exception cref="ETreeSitterException"><!-- drag-lint:auto exc -->Cannot parse empty string; Faild to parse string</exception>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitter.TTSTree.Create, TreeSitter.TTSTree.TreeNilSafe, TreeSitterLib.ts_parser_parse_string_encoding</para>
        /// <para>Reads: FParser</para>
        /// <para>Owns returned: new (caller owns)</para>
        /// <seealso cref="TreeSitter.TTSTree.Create"/>
        /// <seealso cref="TreeSitter.TTSTree.TreeNilSafe"/>
        /// <seealso cref="TreeSitterLib.ts_parser_parse_string_encoding"/>
        /// <seealso cref="TreeSitter.TTSParser.Create"/>
        /// <seealso cref="TreeSitter.TTSParser.Destroy"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function ParseString(const AString: string; const AOldTree: TTSTree = nil): TTSTree                                          ;
        /// <param name="AParseReadFunction"><!-- drag-lint:auto type -->TTSParseReadFunction</param>
        /// <param name="AEncoding"><!-- drag-lint:auto type -->TTSInputEncoding</param>
        /// <param name="AOldTree"><!-- drag-lint:auto type -->const TTSTree = nil</param>
        /// <returns><!-- drag-lint:auto -->TTSTree -- Observed:
        /// TTSTree.Create(ts_parser_parse(FParser, AOldTree.TreeNilSafe, tsi)).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Called from: DRagLint.Convert.DfmReemit.ParseDfmBlock (DRagLint.Convert.DfmReemit.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.Get (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Index.CallResolver.TCallResolver.WithStatementsOf (DRagLint.Index.CallResolver.pas), DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas), DRagLint.LSP.SyntaxTree.ParseDelphiUtf8 (DRagLint.LSP.SyntaxTree.pas) (+3 more)</para>
        /// <para>Calls: TreeSitter.TTSTree.Create, TreeSitter.TTSTree.TreeNilSafe, TreeSitterLib.ts_parser_parse</para>
        /// <para>Reads: FParser</para>
        /// <para>Owns returned: new (caller owns)</para>
        /// <seealso cref="TreeSitter.TTSTree.Create"/>
        /// <seealso cref="TreeSitter.TTSTree.TreeNilSafe"/>
        /// <seealso cref="TreeSitterLib.ts_parser_parse"/>
        /// <seealso cref="TreeSitter.TTSParser.Create"/>
        /// <seealso cref="TreeSitter.TTSParser.Destroy"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function Parse(AParseReadFunction: TTSParseReadFunction; AEncoding: TTSInputEncoding; const AOldTree: TTSTree = nil): TTSTree;

        property Parser  : PTSParser read FParser;
        property Language: PTSLanguage read GetLanguage write SetLanguage;
    end;

    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: declaration (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Index.CallResolver.TCallResolver.WithStatementsOf (DRagLint.Index.CallResolver.pas), DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas), DRagLint.Lint.Linter.TLinter.HarvestFile (DRagLint.Lint.Linter.pas), DRagLint.LSP.Feature.FoldingRange.TLspFoldingRangeFeature.Handle (DRagLint.LSP.Feature.FoldingRange.pas) (+13 more)</para>
    /// <para>Used in units: DRagLint.Convert.DfmReemit, DRagLint.Diagnostics.ParseCache, DRagLint.Index.CallResolver, DRagLint.Lint.Linter, DRagLint.LSP.Feature.FoldingRange, DRagLint.LSP.Feature.InlayHint, DRagLint.LSP.Feature.SemanticTokens, DRagLint.LSP.Server, DRagLint.LSP.SyntaxTree, DRagLint.Parser.Delphi13, DRagLint.Parser.DFM, TreeSitter</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TTSTree = class
      strict private
        FTree: PTSTree;
      public
        /// <param name="ATree"><!-- drag-lint:auto type -->PTSTree</param>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Called from: TreeSitter.TTSParser.Parse (TreeSitter.pas), TreeSitter.TTSParser.ParseString (TreeSitter.pas), TreeSitter.TTSTree.Clone (TreeSitter.pas)</para>
        /// <para>virtual</para>
        /// <para>constructor</para>
        /// <para>Writes: FTree</para>
        /// <para>Directives: virtual</para>
        /// <seealso cref="TreeSitter.TTSTree.Clone"/>
        /// <seealso cref="TreeSitter.TTSTree.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTree.Language"/>
        /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
        /// <seealso cref="TreeSitter.TTSTree.TreeNilSafe"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        constructor Create(ATree: PTSTree); virtual;
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitterLib.ts_tree_delete</para>
        /// <para>Reads: FTree</para>
        /// <para>Directives: override</para>
        /// <seealso cref="TreeSitterLib.ts_tree_delete"/>
        /// <seealso cref="TreeSitter.TTSTree.Clone"/>
        /// <seealso cref="TreeSitter.TTSTree.Create"/>
        /// <seealso cref="TreeSitter.TTSTree.Language"/>
        /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        destructor Destroy; override;

        /// <returns><!-- drag-lint:auto -->PTSLanguage -- Observed:
        /// ts_tree_language(FTree).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitterLib.ts_tree_language</para>
        /// <para>Reads: FTree</para>
        /// <seealso cref="TreeSitterLib.ts_tree_language"/>
        /// <seealso cref="TreeSitter.TTSTree.Clone"/>
        /// <seealso cref="TreeSitter.TTSTree.Create"/>
        /// <seealso cref="TreeSitter.TTSTree.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function Language   : PTSLanguage;
        /// <returns><!-- drag-lint:auto -->TTSNode -- Observed: ts_tree_root_node(FTree).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Called from: DRagLint.Convert.DfmReemit.ParseDfmBlock (DRagLint.Convert.DfmReemit.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity/2 (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckControlFlowInFinally (DRagLint.Diagnostics.AstChecks.pas) (+87 more)</para>
        /// <para>Calls: TreeSitterLib.ts_tree_root_node</para>
        /// <para>Reads: FTree</para>
        /// <seealso cref="TreeSitterLib.ts_tree_root_node"/>
        /// <seealso cref="TreeSitter.TTSTree.Clone"/>
        /// <seealso cref="TreeSitter.TTSTree.Create"/>
        /// <seealso cref="TreeSitter.TTSTree.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTree.Language"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function RootNode   : TTSNode;
        /// <returns><!-- drag-lint:auto -->PTSTree -- Observed: FTree.</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Called from: TreeSitter.TTSParser.Parse (TreeSitter.pas), TreeSitter.TTSParser.ParseString (TreeSitter.pas)</para>
        /// <para>Reads: FTree</para>
        /// <para>Effect-free (proven)</para>
        /// <seealso cref="TreeSitter.TTSTree.Clone"/>
        /// <seealso cref="TreeSitter.TTSTree.Create"/>
        /// <seealso cref="TreeSitter.TTSTree.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTree.Language"/>
        /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function TreeNilSafe: PTSTree;
        /// <summary><!-- drag-lint:auto sum -->TTSTree</summary>
        /// <returns><!-- drag-lint:auto -->TTSTree -- Observed:
        /// TTSTree.Create(ts_tree_copy(FTree)).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitter.TTSTree.Create, TreeSitterLib.ts_tree_copy</para>
        /// <para>Reads: FTree</para>
        /// <para>Owns returned: new (caller owns)</para>
        /// <seealso cref="TreeSitter.TTSTree.Create"/>
        /// <seealso cref="TreeSitterLib.ts_tree_copy"/>
        /// <seealso cref="TreeSitter.TTSTree.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTree.Language"/>
        /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function Clone      : TTSTree;
        /// <summary>2.16: takes the first line out of the tree, as an editor that deletes it would: every node behind it stands
        /// where it stands in the text without that line. The nodes of the line itself keep no length.</summary>
        /// <param name="ALength">The bytes of the line with its line end, which is one line feed.</param>
        /// <remarks>Call it before the first node is asked for: a node read before keeps its old place.</remarks>
        procedure CutFirstLine(ALength: Integer);

        property Tree: PTSTree read FTree;
    end;

    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: DRagLint.Lint.QueryRules.NamedChildrenOf (DRagLint.Lint.QueryRules.pas), DRagLint.LSP.Feature.FoldingRange.WalkFolds (DRagLint.LSP.Feature.FoldingRange.pas), DRagLint.LSP.Feature.InlayHint.THintWalker.Walk (DRagLint.LSP.Feature.InlayHint.pas), DRagLint.LSP.Feature.SemanticTokens.WalkSyntax (DRagLint.LSP.Feature.SemanticTokens.pas), DRagLint.Query.SyntaxCount.CountTreeFeatures (DRagLint.Query.SyntaxCount.pas) (+1 more)</para>
    /// <para>Used in units: DRagLint.Lint.QueryRules, DRagLint.LSP.Feature.FoldingRange, DRagLint.LSP.Feature.InlayHint, DRagLint.LSP.Feature.SemanticTokens, DRagLint.Query.SyntaxCount, TreeSitter</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TTSTreeCursor = class
      strict private
        FTreeCursor: TSTreeCursor                 ;
        /// <returns><!-- drag-lint:auto -->PTSTreeCursor -- Observed: @FTreeCursor.</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Called from: TreeSitter.TTSTreeCursor.Create/1 (TreeSitter.pas), TreeSitter.TTSTreeCursor.Reset/1 (TreeSitter.pas)</para>
        /// <para>Used in (via property TreeCursor): TreeSitter.TTSTreeCursor.Create/1 (TreeSitter.pas) [r], TreeSitter.TTSTreeCursor.Reset/1 (TreeSitter.pas) [r]</para>
        /// <para>Reads: FTreeCursor</para>
        /// <para>Effect-free (proven)</para>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentFieldId"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GetTreeCursor : PTSTreeCursor;
        /// <returns><!-- drag-lint:auto -->TTSNode -- Observed:
        /// ts_tree_cursor_current_node(@FTreeCursor).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Called from: DRagLint.Lint.QueryRules.NamedChildrenOf (DRagLint.Lint.QueryRules.pas), DRagLint.LSP.Feature.FoldingRange.WalkFolds (DRagLint.LSP.Feature.FoldingRange.pas), DRagLint.LSP.Feature.InlayHint.THintWalker.Walk (DRagLint.LSP.Feature.InlayHint.pas), DRagLint.LSP.Feature.SemanticTokens.WalkSyntax (DRagLint.LSP.Feature.SemanticTokens.pas), DRagLint.Query.SyntaxCount.CountTreeFeatures (DRagLint.Query.SyntaxCount.pas)</para>
        /// <para>Used in (via property CurrentNode): DRagLint.Lint.QueryRules.NamedChildrenOf (DRagLint.Lint.QueryRules.pas) [r], DRagLint.LSP.Feature.FoldingRange.WalkFolds (DRagLint.LSP.Feature.FoldingRange.pas) [r], DRagLint.LSP.Feature.InlayHint.THintWalker.Walk (DRagLint.LSP.Feature.InlayHint.pas) [r], DRagLint.LSP.Feature.SemanticTokens.WalkSyntax (DRagLint.LSP.Feature.SemanticTokens.pas) [r], DRagLint.Query.SyntaxCount.CountTreeFeatures (DRagLint.Query.SyntaxCount.pas) [r]</para>
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_current_node</para>
        /// <para>Reads: FTreeCursor</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_current_node"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GetCurrentNode: TTSNode;
        /// <returns><!-- drag-lint:auto -->string -- Observed:
        /// string(AnsiString(ts_tree_cursor_current_field_name(@FTreeCursor))).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: AnsiString, TreeSitterLib.ts_tree_cursor_current_field_name</para>
        /// <para>Reads: FTreeCursor</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_current_field_name"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GetCurrentFieldName: string      ;
        /// <returns><!-- drag-lint:auto -->TSFieldId -- Observed:
        /// ts_tree_cursor_current_field_id(@FTreeCursor).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_current_field_id</para>
        /// <para>Reads: FTreeCursor</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_current_field_id"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GetCurrentFieldId        : TSFieldId;
        /// <returns><!-- drag-lint:auto -->UInt32 -- Observed:
        /// ts_tree_cursor_current_depth(@FTreeCursor).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Called from: DRagLint.Query.SyntaxCount.CountTreeFeatures (DRagLint.Query.SyntaxCount.pas)</para>
        /// <para>Used in (via property CurrentDepth): DRagLint.Query.SyntaxCount.CountTreeFeatures (DRagLint.Query.SyntaxCount.pas) [r]</para>
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_current_depth</para>
        /// <para>Reads: FTreeCursor</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_current_depth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentFieldId"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GetCurrentDepth          : UInt32;
        /// <returns><!-- drag-lint:auto -->UInt32 -- Observed:
        /// ts_tree_cursor_current_descendant_index(@FTreeCursor).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_current_descendant_index</para>
        /// <para>Reads: FTreeCursor</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_current_descendant_index"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentFieldId"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GetCurrentDescendantIndex: UInt32;
      public
        /// <summary><!-- drag-lint:auto sum -->TTSTreeCursor</summary>
        /// <param name="ANode"><!-- drag-lint:auto type -->TTSNode</param>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Called from: DRagLint.Lint.QueryRules.NamedChildrenOf (DRagLint.Lint.QueryRules.pas), DRagLint.LSP.Feature.FoldingRange.WalkFolds (DRagLint.LSP.Feature.FoldingRange.pas), DRagLint.LSP.Feature.InlayHint.THintWalker.Walk (DRagLint.LSP.Feature.InlayHint.pas), DRagLint.LSP.Feature.SemanticTokens.WalkSyntax (DRagLint.LSP.Feature.SemanticTokens.pas), DRagLint.Query.SyntaxCount.CountTreeFeatures (DRagLint.Query.SyntaxCount.pas)</para>
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_new</para>
        /// <para>Overload 1 of 2</para>
        /// <para>virtual</para>
        /// <para>constructor</para>
        /// <para>Writes: FTreeCursor</para>
        /// <para>Directives: overload; virtual</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_new"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        constructor Create(ANode        : TTSNode      ); overload; virtual;
        /// <summary>TTSTreeCursor</summary>
        /// <param name="ACursorToCopy"><!-- drag-lint:auto type -->TTSTreeCursor</param>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitter.TTSTreeCursor.GetTreeCursor, TreeSitterLib.ts_tree_cursor_copy</para>
        /// <para>Overload 2 of 2</para>
        /// <para>virtual</para>
        /// <para>constructor</para>
        /// <para>Writes: FTreeCursor</para>
        /// <para>Directives: overload; virtual</para>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetTreeCursor"/>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_copy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        constructor Create(ACursorToCopy: TTSTreeCursor); overload; virtual;
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: FillChar, TreeSitterLib.ts_tree_cursor_delete</para>
        /// <para>Reads: FTreeCursor</para>
        /// <para>Directives: override</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_delete"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentFieldId"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        destructor Destroy; override;

        /// <param name="ANode"><!-- drag-lint:auto type -->TTSNode</param>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_reset</para>
        /// <para>Overload 1 of 2</para>
        /// <para>Reads: FTreeCursor</para>
        /// <para>Directives: overload</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_reset"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        procedure Reset(ANode  : TTSNode      ); overload;
        /// <param name="ACursor"><!-- drag-lint:auto type -->TTSTreeCursor</param>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitter.TTSTreeCursor.GetTreeCursor, TreeSitterLib.ts_tree_cursor_reset_to</para>
        /// <para>Overload 2 of 2</para>
        /// <para>Reads: FTreeCursor</para>
        /// <para>Directives: overload</para>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetTreeCursor"/>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_reset_to"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        procedure Reset(ACursor: TTSTreeCursor); overload;

        /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
        /// ts_tree_cursor_goto_parent(@FTreeCursor).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Called from: DRagLint.LSP.Feature.FoldingRange.WalkFolds (DRagLint.LSP.Feature.FoldingRange.pas), DRagLint.LSP.Feature.InlayHint.THintWalker.Walk (DRagLint.LSP.Feature.InlayHint.pas), DRagLint.LSP.Feature.SemanticTokens.WalkSyntax (DRagLint.LSP.Feature.SemanticTokens.pas), DRagLint.Query.SyntaxCount.CountTreeFeatures (DRagLint.Query.SyntaxCount.pas)</para>
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_goto_parent</para>
        /// <para>Reads: FTreeCursor</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_goto_parent"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GotoParent     : Boolean;
        /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
        /// ts_tree_cursor_goto_next_sibling(@FTreeCursor).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Called from: DRagLint.Lint.QueryRules.NamedChildrenOf (DRagLint.Lint.QueryRules.pas), DRagLint.LSP.Feature.FoldingRange.WalkFolds (DRagLint.LSP.Feature.FoldingRange.pas), DRagLint.LSP.Feature.InlayHint.THintWalker.Walk (DRagLint.LSP.Feature.InlayHint.pas), DRagLint.LSP.Feature.SemanticTokens.WalkSyntax (DRagLint.LSP.Feature.SemanticTokens.pas), DRagLint.Query.SyntaxCount.CountTreeFeatures (DRagLint.Query.SyntaxCount.pas)</para>
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_goto_next_sibling</para>
        /// <para>Reads: FTreeCursor</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_goto_next_sibling"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GotoNextSibling: Boolean;
        /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
        /// ts_tree_cursor_goto_previous_sibling(@FTreeCursor).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_goto_previous_sibling</para>
        /// <para>Reads: FTreeCursor</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_goto_previous_sibling"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GotoPrevSibling: Boolean;
        /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
        /// ts_tree_cursor_goto_first_child(@FTreeCursor).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Called from: DRagLint.Lint.QueryRules.NamedChildrenOf (DRagLint.Lint.QueryRules.pas), DRagLint.LSP.Feature.FoldingRange.WalkFolds (DRagLint.LSP.Feature.FoldingRange.pas), DRagLint.LSP.Feature.InlayHint.THintWalker.Walk (DRagLint.LSP.Feature.InlayHint.pas), DRagLint.LSP.Feature.SemanticTokens.WalkSyntax (DRagLint.LSP.Feature.SemanticTokens.pas), DRagLint.Query.SyntaxCount.CountTreeFeatures (DRagLint.Query.SyntaxCount.pas)</para>
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_goto_first_child</para>
        /// <para>Reads: FTreeCursor</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_goto_first_child"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GotoFirstChild : Boolean;
        /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
        /// ts_tree_cursor_goto_last_child(@FTreeCursor).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_goto_last_child</para>
        /// <para>Reads: FTreeCursor</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_goto_last_child"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GotoLastChild  : Boolean;
        /// <param name="AGoalDescendantIndex"><!-- drag-lint:auto type -->UInt32</param>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_goto_descendant</para>
        /// <para>Reads: FTreeCursor</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_goto_descendant"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        procedure GotoDescendant(AGoalDescendantIndex: UInt32);
        /// <param name="AGoalByte"><!-- drag-lint:auto type -->UInt32</param>
        /// <returns><!-- drag-lint:auto -->Int64 -- Observed:
        /// ts_tree_cursor_goto_first_child_for_byte(@FTreeCursor, AGoalByte).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_goto_first_child_for_byte</para>
        /// <para>Overload 1 of 2</para>
        /// <para>Reads: FTreeCursor</para>
        /// <para>Directives: overload</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_goto_first_child_for_byte"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GotoFirstChildForGoal(AGoalByte : UInt32  ): Int64; overload;
        /// <param name="AGoalPoint"><!-- drag-lint:auto type -->TTSPoint</param>
        /// <returns><!-- drag-lint:auto -->Int64 -- Observed:
        /// ts_tree_cursor_goto_first_child_for_point(@FTreeCursor, AGoalPoint).</returns>
        /// <remarks>
        /// <!-- drag-lint:auto BEGIN -->
        /// <para>Calls: TreeSitterLib.ts_tree_cursor_goto_first_child_for_point</para>
        /// <para>Overload 2 of 2</para>
        /// <para>Reads: FTreeCursor</para>
        /// <para>Directives: overload</para>
        /// <seealso cref="TreeSitterLib.ts_tree_cursor_goto_first_child_for_point"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Create"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.Destroy"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDepth"/>
        /// <seealso cref="TreeSitter.TTSTreeCursor.GetCurrentDescendantIndex"/>
        /// <!-- drag-lint:auto END -->
        /// </remarks>
        function GotoFirstChildForGoal(AGoalPoint: TTSPoint): Int64; overload;

        property TreeCursor  : PTSTreeCursor read GetTreeCursor;
        property CurrentNode : TTSNode read GetCurrentNode;
        property CurrentFieldName      : string read GetCurrentFieldName      ;
        property CurrentFieldId        : TSFieldId read GetCurrentFieldId;
        property CurrentDescendantIndex: UInt32 read GetCurrentDescendantIndex;
        property CurrentDepth          : UInt32 read GetCurrentDepth;
    end;

    TTSNodeHelper = record helper for TTSNode
      /// <returns><!-- drag-lint:auto -->PTSLanguage -- Observed: ts_node_language(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_node_language</para>
      /// <seealso cref="TreeSitterLib.ts_node_language"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Language: PTSLanguage;

      /// <returns><!-- drag-lint:auto -->string -- Observed:
      /// string(AnsiString(ts_node_type(Self))).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Analysis.Cfg.CfgFindProcs.Walk (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.ClassChainLacks (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.DeclaredTypeOfVar.TyperefNameOf (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.DeclaredTypeOfVar.Visit (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.DottedCalleeText (DRagLint.Analysis.Cfg.pas) (+731 more)</para>
      /// <para>Calls: AnsiString, TreeSitterLib.ts_node_type</para>
      /// <seealso cref="TreeSitterLib.ts_node_type"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function NodeType: string       ;
      /// <returns><!-- drag-lint:auto -->TSSymbol -- Observed: ts_node_symbol(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_node_symbol</para>
      /// <seealso cref="TreeSitterLib.ts_node_symbol"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Symbol: TSSymbol       ;
      /// <returns><!-- drag-lint:auto -->string -- Observed:
      /// string(AnsiString(ts_node_grammar_type(Self))).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: AnsiString, TreeSitterLib.ts_node_grammar_type</para>
      /// <seealso cref="TreeSitterLib.ts_node_grammar_type"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function GrammarType: string    ;
      /// <returns><!-- drag-lint:auto -->TSSymbol -- Observed:
      /// ts_node_grammar_symbol(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_node_grammar_symbol</para>
      /// <seealso cref="TreeSitterLib.ts_node_grammar_symbol"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function GrammarSymbol: TSSymbol;

      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ts_node_is_null(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Analysis.Cfg.CfgFindProcs.Walk (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.ClassChainLacks (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.DeclaredTypeOfVar.TyperefNameOf (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.DeclaredTypeOfVar.Visit (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.DottedCalleeText (DRagLint.Analysis.Cfg.pas) (+794 more)</para>
      /// <para>Calls: TreeSitterLib.ts_node_is_null</para>
      /// <seealso cref="TreeSitterLib.ts_node_is_null"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IsNull    : Boolean;
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ts_node_is_error(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors.Visit (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Lint.Linter.CollectDfmParseErrors.Visit (DRagLint.Lint.Linter.pas), DRagLint.Parser.Delphi13.CollectParseErrors (DRagLint.Parser.Delphi13.pas), DRagLint.Parser.DFM.CollectParseErrors (DRagLint.Parser.DFM.pas)</para>
      /// <para>Calls: TreeSitterLib.ts_node_is_error</para>
      /// <seealso cref="TreeSitterLib.ts_node_is_error"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IsError   : Boolean;
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ts_node_has_error(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors.Visit (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Lint.Linter.CollectDfmParseErrors.Visit (DRagLint.Lint.Linter.pas), DRagLint.Parser.Delphi13.CollectParseErrors (DRagLint.Parser.Delphi13.pas), DRagLint.Parser.DFM.CollectParseErrors (DRagLint.Parser.DFM.pas), DRagLint.Parser.DFM.TDFMParser.Parse (DRagLint.Parser.DFM.pas) (+3 more)</para>
      /// <para>Calls: TreeSitterLib.ts_node_has_error</para>
      /// <seealso cref="TreeSitterLib.ts_node_has_error"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function HasError  : Boolean;
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ts_node_has_changes(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_node_has_changes</para>
      /// <seealso cref="TreeSitterLib.ts_node_has_changes"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function HasChanges: Boolean;
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ts_node_is_extra(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.CloneChecks.RunEngine.CollectLeaves (DRagLint.Diagnostics.CloneChecks.pas)</para>
      /// <para>Calls: TreeSitterLib.ts_node_is_extra</para>
      /// <seealso cref="TreeSitterLib.ts_node_is_extra"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IsExtra   : Boolean;
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ts_node_is_missing(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors.Visit (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Lint.Linter.CollectDfmParseErrors.Visit (DRagLint.Lint.Linter.pas), DRagLint.Parser.Delphi13.CollectParseErrors (DRagLint.Parser.Delphi13.pas), DRagLint.Parser.DFM.CollectParseErrors (DRagLint.Parser.DFM.pas)</para>
      /// <para>Calls: TreeSitterLib.ts_node_is_missing</para>
      /// <seealso cref="TreeSitterLib.ts_node_is_missing"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IsMissing : Boolean;
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ts_node_is_named(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSwallowedExcept.Visit (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check.ScanRaise (DRagLint.Diagnostics.ExceptionThreadChecks.pas), DRagLint.Lint.QueryRules.NamedChildrenOf (DRagLint.Lint.QueryRules.pas), DRagLint.LSP.Feature.SemanticTokens.IsKeywordType (DRagLint.LSP.Feature.SemanticTokens.pas), DRagLint.Query.SyntaxCount.CountTreeFeatures (DRagLint.Query.SyntaxCount.pas)</para>
      /// <para>Calls: TreeSitterLib.ts_node_is_named</para>
      /// <seealso cref="TreeSitterLib.ts_node_is_named"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IsNamed   : Boolean;
      /// <returns><!-- drag-lint:auto -->TTSNode -- Observed: ts_node_parent(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Analysis.Cfg.TBuilderState.BareIsRtl (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.EnclosingListEnd (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen.IsWholeStatement (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath.IsConditionalAsgn (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSwallowedExcept.EnclosingDefProc (DRagLint.Diagnostics.AstChecks.pas) (+76 more)</para>
      /// <para>Calls: TreeSitterLib.ts_node_parent</para>
      /// <seealso cref="TreeSitterLib.ts_node_parent"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Parent    : TTSNode;
      /// <returns><!-- drag-lint:auto -->string -- Observed: string(AnsiString(pach)).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: AnsiString, FreeMem, TreeSitterLib.ts_node_string</para>
      /// <seealso cref="TreeSitterLib.ts_node_string"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ToString: string   ;

      /// <returns><!-- drag-lint:auto -->Integer -- Observed: ts_node_child_count(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Analysis.Cfg.FindClassDecl (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AbsoluteTargetIdx (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddArgs (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.AstChecks.CyclomaticCountDecisions (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit.Visit (DRagLint.Diagnostics.AstChecks.pas) (+118 more)</para>
      /// <para>Calls: TreeSitterLib.ts_node_child_count</para>
      /// <seealso cref="TreeSitterLib.ts_node_child_count"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.EndByte"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ChildCount: Integer            ;
      /// <summary><!-- drag-lint:auto sum -->TTSNodeHelper</summary>
      /// <param name="AIndex"><!-- drag-lint:auto type -->Integer</param>
      /// <returns><!-- drag-lint:auto -->TTSNode -- Observed: ts_node_child(Self,
      /// AIndex).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Analysis.Cfg.FindClassDecl (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AbsoluteTargetIdx (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddArgs (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.AstChecks.CyclomaticCountDecisions (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit.Visit (DRagLint.Diagnostics.AstChecks.pas) (+118 more)</para>
      /// <para>Calls: TreeSitterLib.ts_node_child</para>
      /// <seealso cref="TreeSitterLib.ts_node_child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.EndByte"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Child(AIndex: Integer): TTSNode;
      /// <returns><!-- drag-lint:auto -->TTSNode -- Observed: ts_node_next_sibling(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_node_next_sibling</para>
      /// <seealso cref="TreeSitterLib.ts_node_next_sibling"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function NextSibling: TTSNode;
      /// <returns><!-- drag-lint:auto -->TTSNode -- Observed: ts_node_prev_sibling(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_node_prev_sibling</para>
      /// <seealso cref="TreeSitterLib.ts_node_prev_sibling"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function PrevSibling: TTSNode;

      /// <returns><!-- drag-lint:auto -->Integer -- Observed:
      /// ts_node_named_child_count(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Analysis.Cfg.CfgFindProcs.Walk (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.ClassChainLacks (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.DeclaredTypeOfVar.TyperefNameOf (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.DeclaredTypeOfVar.Visit (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.DottedCalleeText (DRagLint.Analysis.Cfg.pas) (+445 more)</para>
      /// <para>Calls: TreeSitterLib.ts_node_named_child_count</para>
      /// <seealso cref="TreeSitterLib.ts_node_named_child_count"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function NamedChildCount: Integer            ;
      /// <param name="AIndex"><!-- drag-lint:auto type -->Integer</param>
      /// <returns><!-- drag-lint:auto -->TTSNode -- Observed: ts_node_named_child(Self,
      /// AIndex).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Analysis.Cfg.CfgFindProcs.Walk (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.ClassChainLacks (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.DeclaredTypeOfVar.TyperefNameOf (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.DeclaredTypeOfVar.Visit (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.DottedCalleeText (DRagLint.Analysis.Cfg.pas) (+450 more)</para>
      /// <para>Calls: TreeSitterLib.ts_node_named_child</para>
      /// <seealso cref="TreeSitterLib.ts_node_named_child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function NamedChild(AIndex: Integer): TTSNode;
      /// <summary>Adds this node and every named node below it that has a type, in the order of a walk (a node before its children).</summary>
      /// <param name="AType">The type, e.g. exprCall; letter case counts.</param>
      /// <param name="AInto">List to add to; must not be nil. The caller owns it.</param>
      /// <remarks>The same as a recursive walk over NamedChild that compares NodeType, in a fraction of the time once the tree has
      /// its table of nodes (2.16). A null node adds nothing.</remarks>
      procedure AddNamedOfType(const AType: string; const AInto: TList<TTSNode>);
      /// <returns><!-- drag-lint:auto -->TTSNode -- Observed:
      /// ts_node_next_named_sibling(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.FlowChecks.OverwrittenInsideFollowingTry (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.ProtectedByFollowingTry (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Fix.Stmt.FixBareExcept (DRagLint.Fix.Stmt.pas), DRagLint.Fix.Stmt.FixCreateInsideTry (DRagLint.Fix.Stmt.pas)</para>
      /// <para>Calls: TreeSitterLib.ts_node_next_named_sibling</para>
      /// <seealso cref="TreeSitterLib.ts_node_next_named_sibling"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function NextNamedSibling: TTSNode;
      /// <returns><!-- drag-lint:auto -->TTSNode -- Observed:
      /// ts_node_prev_named_sibling(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_node_prev_named_sibling</para>
      /// <seealso cref="TreeSitterLib.ts_node_prev_named_sibling"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function PrevNamedSibling: TTSNode;

      /// <returns><!-- drag-lint:auto -->UInt32 -- Observed: ts_node_start_byte(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Analysis.Cfg.NodeStr (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Flow.Lattices.ApplyWithRecordEntity (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.AssignmentTargetIndex (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.CollectReadsAndCallDefs.Walk (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.FreedOperandVar (DRagLint.Analysis.Flow.Lattices.pas) (+199 more)</para>
      /// <para>Calls: TreeSitterLib.ts_node_start_byte</para>
      /// <seealso cref="TreeSitterLib.ts_node_start_byte"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function StartByte : UInt32;
      /// <returns><!-- drag-lint:auto -->TTSPoint -- Observed:
      /// TTSPoint(ts_node_start_point(Self)); ts_node_start_point(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddArgs (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddDeclVars (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddInline (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.HandleProc (DRagLint.Diagnostics.AstChecks.pas) (+148 more)</para>
      /// <para>Calls: TreeSitterLib.ts_node_start_point, TTSPoint</para>
      /// <seealso cref="TreeSitterLib.ts_node_start_point"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function StartPoint: TTSPoint;
      /// <returns><!-- drag-lint:auto -->UInt32 -- Observed: ts_node_end_byte(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Analysis.Cfg.NodeStr (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Flow.Lattices.NodeStr (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.AddInlineVars (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Analysis.Flow.Lattices.TRoutineVarTable.Build.EnclosingListEnd (DRagLint.Analysis.Flow.Lattices.pas), DRagLint.Convert.DfmReemit.NodeText (DRagLint.Convert.DfmReemit.pas) (+113 more)</para>
      /// <para>Calls: TreeSitterLib.ts_node_end_byte</para>
      /// <seealso cref="TreeSitterLib.ts_node_end_byte"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function EndByte   : UInt32;
      /// <returns><!-- drag-lint:auto -->TTSPoint -- Observed:
      /// TTSPoint(ts_node_end_point(Self)); ts_node_end_point(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.HandleProc (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath.FindDefProcNamed.Walk (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRoutineMetrics.CheckProc (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors.Visit (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check (DRagLint.Diagnostics.DeadCodeChecks.pas) (+48 more)</para>
      /// <para>Calls: TreeSitterLib.ts_node_end_point, TTSPoint</para>
      /// <seealso cref="TreeSitterLib.ts_node_end_point"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function EndPoint  : TTSPoint;

      /// <param name="AFieldName"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TTSNode -- Observed:
      /// ts_node_child_by_field_name(Self, PAnsiChar(ansiFieldName),
      /// Length(ansiFieldName)).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Analysis.Cfg.DeclaredTypeOfVar.Visit (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.DottedCalleeText (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.FindClassDecl (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.ForLoopAlwaysExecutes (DRagLint.Analysis.Cfg.pas), DRagLint.Analysis.Cfg.IsValuedExit (DRagLint.Analysis.Cfg.pas) (+507 more)</para>
      /// <para>Calls: AnsiString, PAnsiChar, TreeSitterLib.ts_node_child_by_field_name</para>
      /// <para>Overload 1 of 2</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="TreeSitterLib.ts_node_child_by_field_name"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ChildByField(const AFieldName: string): TTSNode; overload;
      /// <param name="AFieldId"><!-- drag-lint:auto type -->const UInt32</param>
      /// <returns><!-- drag-lint:auto -->TTSNode -- Observed:
      /// ts_node_child_by_field_id(Self, AFieldId).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_node_child_by_field_id</para>
      /// <para>Overload 2 of 2</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="TreeSitterLib.ts_node_child_by_field_id"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ChildByField(const AFieldId: UInt32): TTSNode; overload  ;

      /// <returns><!-- drag-lint:auto -->UInt32 -- Observed:
      /// ts_node_descendant_count(Self).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_node_descendant_count</para>
      /// <seealso cref="TreeSitterLib.ts_node_descendant_count"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.EndByte"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function DescendantCount: UInt32;

      /// <param name="A"><!-- drag-lint:auto type -->TTSNode</param>
      /// <param name="B"><!-- drag-lint:auto type -->TTSNode</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ts_node_eq(A, B).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TreeSitterLib.ts_node_eq</para>
      /// <seealso cref="TreeSitterLib.ts_node_eq"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Child"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.ChildCount"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.DescendantCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class operator Equal(A: TTSNode; B: TTSNode): Boolean;
    end; // record

    TTSPointHelper = record helper for TTSPoint
      /// <summary><!-- drag-lint:auto sum -->TTSPointHelper</summary>
      /// <returns><!-- drag-lint:auto -->string -- Observed: Format('(%d, %d)', [row,
      /// column]).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: Format</para>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ToString: string;
    end;

/// <summary>Gives the parser library a heap of its own. A syntax tree is millions of small blocks; in the pools of the Delphi memory
/// manager a few blocks of other owners keep nearly every pool alive after the trees are gone, in a heap of their own the memory goes back
/// to Windows.</summary>
/// <returns>False, and nothing changed, when the library has already been given a block: it would be freed on the wrong side.
/// False too when Windows makes no heap. True again for a later call.</returns>
/// <remarks>Call it once, before the first parse of the process. The heap is locked, so any thread may parse and free.</remarks>
function UseOwnHeapForTrees: Boolean;

/// <summary>How many named nodes stand in the table that NamedChild reads for a tree.</summary>
/// <param name="ATree">The tree; nil is allowed.</param>
/// <returns>0 as long as the tree has no table: it was asked for fewer named children than it has nodes, or two other trees had a
/// table made after it.</returns>
/// <remarks>For tests and measurements. Ask in the thread that walks the tree.</remarks>
function NodeTableSize(ATree: TTSTree): Integer;

implementation

uses
  Winapi.Windows;

{ 1.69 PERF-INDEX3: node-type names by address. ts_node_type returns a pointer into the grammar's static
  name table, so one address always means one name; converting it on every NodeType call cost two heap
  allocations and a codepage conversion. Open addressing; a slot is written once (name first, key last)
  under GTypeLock and never changed, so readers need no lock. A full table only stops caching. }
const
  TYPE_SLOTS      = 4096; { a power of two }
  TYPE_SLOT_MASK  = TYPE_SLOTS - 1;
  TYPE_SLOTS_USED = TYPE_SLOTS div 2; { insertion stops here: a probe always meets a free slot }
  TYPE_HASH_SHIFT = 12;

var
  GTypeKeys : array[0..TYPE_SLOT_MASK] of PAnsiChar;
  GTypeNames: array[0..TYPE_SLOT_MASK] of string;
  GTypeCount: Integer;
  GTypeLock : TObject;

function GetCurrentThreadId: Cardinal; stdcall; external 'kernel32.dll'; { declared here: this wrapper does not use the Windows unit }

{ The slot holding AName, or the free slot where its probe ends. }
function TypeSlot(AName: PAnsiChar): Integer;
begin
  Result:= Integer((NativeUInt(AName) xor (NativeUInt(AName) shr TYPE_HASH_SHIFT)) and TYPE_SLOT_MASK);
  while (GTypeKeys[Result] <> nil) and (GTypeKeys[Result] <> AName) do Result:= (Result + 1) and TYPE_SLOT_MASK;
end;

function TypeName(AName: PAnsiChar): string;
begin
  if AName = nil then Exit('');
  var Slot: Integer:= TypeSlot(AName);
  if GTypeKeys[Slot] = AName then Exit(GTypeNames[Slot]);
  Result:= string(AnsiString(AName));
  TMonitor.Enter(GTypeLock);
  try
    Slot:= TypeSlot(AName); { another thread may have filled it }
    if (GTypeKeys[Slot] = nil) and (GTypeCount < TYPE_SLOTS_USED) then
    begin
      GTypeNames[Slot]:= Result;
      GTypeKeys[Slot] := AName;
      Inc(GTypeCount);
    end;
  finally
    TMonitor.Exit(GTypeLock);
  end;
end;

{ 2.0 LINTSPEED: what one tree keeps about its own nodes.
  * Child lists of wide nodes. ts_node_child / ts_node_named_child walk the sibling list from its first entry
    on EVERY call, so `for I:= 0 to N.NamedChildCount - 1 do N.NamedChild(I)` costs O(n^2) on a node with n
    children -- the implementation section of a unit with thousands of routines, a long block. From index
    DIRECT_CHILDREN on, the node's whole list is read with one cursor walk and kept.
  * Parents. ts_node_parent descends from the ROOT on every call, scanning the children of each level.
  * 2.16 SPEED316: the named nodes of the whole tree, once it was asked for as many named children as it has nodes.
    Close to a hundred lint rules walk the tree of a file one after the other; one walk fills this table and NamedChild
    reads it for all of them. A tree that is walked once (the indexer) never gets one. At most TREE_TABLES trees of a
    thread have a table at a time, so a run that holds many trees does not hold many tables.

  PER TREE: every TTSTree owns one TNodeLists and frees it with itself, so a list can never outlive its tree or
  answer for another one. Only the thread that asks a tree first may use its lists (Owner); any other thread
  takes the native call, so no list is ever read and filled at once. A node knows its PTSTree, not its
  TTSTree: GLists maps one to the other under GListsLock, and each thread remembers the tree it asked last.
  That memory holds until any tree is freed (GTreeEpoch), because a freed address may be handed out again. }
const
  DIRECT_CHILDREN = 8;    { below this index the native walk is as cheap as a lookup }
  CHILD_SLOTS     = 256;  { direct-mapped tables, a power of two each, made on first use }
  PARENT_SLOTS    = 1024;
  PARENT_MISSES   = 4096; { 2.10 R6: after so many misses every answer is kept (a long else-if or + chain) }
  ID_ALIGN_SHIFT  = 3;    { node ids are pointer-aligned }
  ID_HIGH_SHIFT   = 20;   { brings the memory page of a node id into its place in the table }
  TREE_TABLES     = 2;    { a rule compares two units at most, the others read one }

type
  { A named node without its tree. The nodes stand in the order of a walk: a node, then all that is below it. }
  PTableNode = ^TTableNode;
  TTableNode = record
    Context: array[1..4] of UInt32; { as in TTSNode }
    Id     : Pointer;
    First  : Integer; { place of the first named child in FKids }
    Count  : Integer; { named children }
    Last   : Integer; { index of the last node below this one; its own when there is none }
    Kind   : Integer; { place of the type name in GTypeNames, -1 = not kept there }
  end;

  PChildSlot = ^TChildSlot;
  TChildSlot = record
    Id  : Pointer        ; { nil = empty }
    Kids: TArray<TTSNode>;
  end;

  PParentSlot = ^TParentSlot;
  TParentSlot = record
    Id    : Pointer ;
    Parent: TTSNode ;
  end;

  TNodeLists = class
  strict private
    FChildren: array[Boolean] of TArray<TChildSlot>; { [named only?] }
    FParents : TArray<TParentSlot>;
    FMisses  : Integer;
    { Every parent asked for after PARENT_MISSES misses, so no node is asked twice. The slots alone lose a node to any other
      with the same place, and who shares a place depends on the addresses: one source took 16 s in one run, 45 s in the next. }
    FAsked   : TDictionary<Pointer, TTSNode>;
    FNodes   : TArray<TTableNode>; { nil = no table }
    FKids    : TArray<Integer>;    { the named children of each node, as indexes in FNodes }
    FOfType  : TDictionary<string, TArray<Integer>>; { the nodes of a type in the order of a walk, read at the first question }
    FPlaces  : TArray<Integer>;    { index in FNodes + 1 by node id, open addressing; 0 = free }
    FCalls   : Int64;              { named children asked for without a table }
    FTableAt : Int64;              { that many calls make the table; 0 = not looked up yet }
    FParent  : PTableNode;         { the node whose child was asked for last, nil = none }
    function PlaceOf(AId: Pointer): Integer;
    function NodeAt(AIndex: Integer; ATree: PTSTree): TTSNode;
    function OfType(const AType: string; ATree: PTSTree): TArray<Integer>;
    function Find(const ANode: TTSNode): PTableNode;
    procedure MakeTable(const ARoot: TTSNode);
  public
    Owner: Cardinal; { the thread that may use this object; 0 = nobody asked yet }
    { The node NamedChild answered last, nil = none. A walk asks it for its type and its number of children next; both stand here,
      and the node of the tree itself, which is seldom in the processor cache, is not touched. }
    Answered: PTableNode;
    destructor Destroy; override;
    procedure DropTable;
    { Adds what a walk from ANode finds of the type; False when there is no table to read it from. }
    function AddOfType(const ANode: TTSNode; const AType: string; const AInto: TList<TTSNode>): Boolean;
    function TableSize: Integer;
    function NamedChild(const ANode: TTSNode; AIndex: Integer): TTSNode;
    function Child(const ANode: TTSNode; AIndex: Integer; ANamed: Boolean): TTSNode;
    function Parent(const ANode: TTSNode): TTSNode;
  end;

var
  GLists    : TDictionary<PTSTree, TNodeLists>;
  GListsLock: TObject;
  GTreeEpoch: Integer = 1; { never 0: an unset thread memory is not valid }

threadvar
  { plain values only: nothing to release when a thread ends }
  TLastTree : PTSTree   ;
  TLastLists: Pointer   ; { TNodeLists of TLastTree, nil = this thread uses the native calls on it }
  TLastEpoch: Integer   ;
  TTables   : array[0..TREE_TABLES - 1] of PTSTree; { the trees of this thread with a table, the newest first; one may be freed by now }

{ ANode's children (named ones only with ANamed) in order, from one cursor walk. }
function ReadChildren(const ANode: TTSNode; ANamed: Boolean): TArray<TTSNode>;
var
  Cursor: TTSTreeCursor;
  Count : Integer      ;
begin
  SetLength(Result, if ANamed then ANode.NamedChildCount else ANode.ChildCount);
  Count:= 0;
  Cursor:= TTSTreeCursor.Create(ANode);
  try
    if Cursor.GotoFirstChild then
      repeat
        var Kid: TTSNode:= Cursor.CurrentNode;
        if ANamed and not Kid.IsNamed then Continue;
        if Count < Length(Result) then Result[Count]:= Kid;
        Inc(Count);
      until not Cursor.GotoNextSibling;
  finally
    Cursor.Free;
  end;
  if Count < Length(Result) then SetLength(Result, Count);
end;

{ Child AIndex of ANode through the kept list; a null node past the end. }
function TNodeLists.Child(const ANode: TTSNode; AIndex: Integer; ANamed: Boolean): TTSNode;
begin
  if FChildren[ANamed] = nil then SetLength(FChildren[ANamed], CHILD_SLOTS);
  var S: PChildSlot:= @FChildren[ANamed][(NativeUInt(ANode.id) shr ID_ALIGN_SHIFT) and (CHILD_SLOTS - 1)];
  if S.Id <> ANode.id then
  begin
    S.Id:= nil; { not valid while it is being refilled }
    S.Kids:= ReadChildren(ANode, ANamed);
    S.Id:= ANode.id;
  end;
  Result:= if AIndex < Length(S.Kids) then S.Kids[AIndex] else Default(TTSNode);
end;

destructor TNodeLists.Destroy;
begin
  FOfType.Free;
  FAsked.Free;
  inherited;
end;

procedure TNodeLists.DropTable;
begin
  FNodes  := nil;
  FPlaces := nil;
  FKids   := nil;
  FreeAndNil(FOfType);
  FParent := nil;
  Answered:= nil;
  FCalls := 0; { it is made again when the tree is asked as often again }
end;

{ Notes that ATree got a table and takes the table of the tree that had its turn longest ago. A tree of another thread, or
  one freed meanwhile, is not in GLists with this thread as its owner and is left alone. }
procedure NoteTable(ATree: PTSTree);
begin
  var Oldest: PTSTree:= TTables[TREE_TABLES - 1];
  for var I: Integer:= TREE_TABLES - 1 downto 1 do TTables[I]:= TTables[I - 1];
  TTables[0]:= ATree;
  if (Oldest = nil) or (Oldest = ATree) then Exit;
  TMonitor.Enter(GListsLock);
  try
    var Lists: TNodeLists;
    if GLists.TryGetValue(Oldest, Lists) and (Lists.Owner = GetCurrentThreadId) then Lists.DropTable;
  finally
    TMonitor.Exit(GListsLock);
  end;
end;

{ The place of a node in FPlaces, or the free place where its search ends. }
function TNodeLists.PlaceOf(AId: Pointer): Integer;
begin
  var Mask: Integer:= High(FPlaces);
  Result:= Integer((NativeUInt(AId) shr ID_ALIGN_SHIFT) xor (NativeUInt(AId) shr ID_HIGH_SHIFT)) and Mask;
  while (FPlaces[Result] <> 0) and (FNodes[FPlaces[Result] - 1].Id <> AId) do Result:= (Result + 1) and Mask;
end;

{ Every named node that is reached from the root by named children, from one walk. }
procedure TNodeLists.MakeTable(const ARoot: TTSNode);
var
  Cursor: TTSTreeCursor;
  Count : Integer; { nodes so far }
  Kids  : Integer; { places given away in FKids }

  function Put(const ANode: TTSNode): Integer;
  begin
    if Count = Length(FNodes) then SetLength(FNodes, Count + Count div 2);
    Result:= Count;
    Inc(Count);
    var P: PTableNode:= @FNodes[Result];
    Move(ANode.context, P.Context, SizeOf(P.Context));
    P.Id:= ANode.id;
    var Name: PAnsiChar:= ts_node_type(ANode);
    TypeName(Name); { keeps it when it is new }
    P.Kind:= TypeSlot(Name);
    if GTypeKeys[P.Kind] <> Name then P.Kind:= -1;
    P.First:= Kids;
    P.Count:= ts_node_named_child_count(ANode);
    P.Last := Result;
    Inc(Kids, P.Count);
    while Kids > Length(FKids) do SetLength(FKids, Kids + Kids div 2);
  end;

  { The named nodes below FNodes[AIndex], where the cursor stands; it stands there again at the end. As deep as the tree, which CheckNesting
    keeps in bounds for the walks of the rules. }
  procedure ReadBelow(AIndex: Integer);
  begin
    if (FNodes[AIndex].Count = 0) or not Cursor.GotoFirstChild then Exit;
    var Place: Integer:= FNodes[AIndex].First;
    repeat
      var Kid: TTSNode:= Cursor.CurrentNode;
      if not ts_node_is_named(Kid) then Continue;
      var Index: Integer:= Put(Kid);
      FKids[Place]:= Index;
      Inc(Place);
      ReadBelow(Index);
    until not Cursor.GotoNextSibling;
    Cursor.GotoParent;
    FNodes[AIndex].Last:= Count - 1;
  end;

const
  LEAST_NODES = 64;
begin
  SetLength(FNodes, LEAST_NODES + ts_node_descendant_count(ARoot) div 2); { about every second node is a named one }
  SetLength(FKids, Length(FNodes));
  Count:= 0;
  Kids := 0;
  Cursor:= TTSTreeCursor.Create(ARoot);
  try
    ReadBelow(Put(ARoot));
  finally
    Cursor.Free;
  end;
  SetLength(FNodes, Count);
  SetLength(FKids, Kids);
  var Places: Integer:= LEAST_NODES;
  while Places < Count * 2 do Places:= Places * 2;
  SetLength(FPlaces, Places);
  for var I: Integer:= 0 to Count - 1 do FPlaces[PlaceOf(FNodes[I].Id)]:= I + 1;
end;

function TNodeLists.NodeAt(AIndex: Integer; ATree: PTSTree): TTSNode;
begin
  var P: PTableNode:= @FNodes[AIndex];
  Move(P.Context, Result.context, SizeOf(Result.context));
  Result.id  := P.Id;
  Result.tree:= ATree;
end;

function TNodeLists.OfType(const AType: string; ATree: PTSTree): TArray<Integer>;
begin
  if FOfType = nil then FOfType:= TDictionary<string, TArray<Integer>>.Create;
  if FOfType.TryGetValue(AType, Result) then Exit;
  Result:= nil;
  var Found: Integer:= 0;
  for var I: Integer:= 0 to High(FNodes) do
  begin
    var Kind: Integer:= FNodes[I].Kind;
    if Kind >= 0 then
    begin
      if GTypeNames[Kind] <> AType then Continue;
    end
    else if TypeName(ts_node_type(NodeAt(I, ATree))) <> AType then Continue;
    if Found = Length(Result) then SetLength(Result, Found * 2 + DIRECT_CHILDREN);
    Result[Found]:= I;
    Inc(Found);
  end;
  SetLength(Result, Found);
  FOfType.Add(AType, Result);
end;

function TNodeLists.AddOfType(const ANode: TTSNode; const AType: string; const AInto: TList<TTSNode>): Boolean;
begin
  if FNodes = nil then Exit(False);
  var Top: PTableNode:= Find(ANode);
  if Top = nil then Exit(False);
  Result:= True;
  var From: Integer:= FPlaces[PlaceOf(ANode.id)] - 1;
  var List: TArray<Integer>:= OfType(AType, ANode.tree);
  var I: Integer;
  TArray.BinarySearch<Integer>(List, From, I); { the first one at or behind the node }
  while (I < Length(List)) and (List[I] <= Top.Last) do
  begin
    AInto.Add(NodeAt(List[I], ANode.tree));
    Inc(I);
  end;
end;

{ ANode in the table; nil for an unnamed node and what stands below one. }
function TNodeLists.Find(const ANode: TTSNode): PTableNode;
begin
  if (Answered <> nil) and (Answered.Id = ANode.id) then Exit(Answered); { a walk goes on with the child it got }
  var Index: Integer:= FPlaces[PlaceOf(ANode.id)];
  if Index = 0 then Result:= nil else Result:= @FNodes[Index - 1];
end;

{ Named child AIndex of ANode: from the table, or by the native call as long as there is none. }
function TNodeLists.NamedChild(const ANode: TTSNode; AIndex: Integer): TTSNode;
begin
  if FNodes = nil then
  begin
    if FTableAt = 0 then FTableAt:= Int64(ts_node_descendant_count(ts_tree_root_node(ANode.tree))) + 1;
    Inc(FCalls);
    if FCalls > FTableAt then
    begin
      MakeTable(ts_tree_root_node(ANode.tree));
      NoteTable(ANode.tree);
    end;
  end;
  if FNodes <> nil then
  begin
    if (FParent = nil) or (FParent.Id <> ANode.id) then FParent:= Find(ANode);
    if FParent <> nil then
    begin
      if Cardinal(AIndex) >= Cardinal(FParent.Count) then Exit(Default(TTSNode));
      Answered:= @FNodes[FKids[FParent.First + AIndex]];
      Move(Answered.Context, Result.context, SizeOf(Result.context));
      Result.id  := Answered.Id;
      Result.tree:= ANode.tree;
      Exit;
    end;
  end;
  Result:= if AIndex >= DIRECT_CHILDREN then Child(ANode, AIndex, {ANamed=}True) else ts_node_named_child(ANode, AIndex);
end;

function TNodeLists.Parent(const ANode: TTSNode): TTSNode;
begin
  if FParents = nil then SetLength(FParents, PARENT_SLOTS);
  var S: PParentSlot:= @FParents[(NativeUInt(ANode.id) shr ID_ALIGN_SHIFT) and (PARENT_SLOTS - 1)];
  if S.Id <> ANode.id then
  begin
    Inc(FMisses);
    if FMisses = PARENT_MISSES then FAsked:= TDictionary<Pointer, TTSNode>.Create;
    if (FAsked = nil) or not FAsked.TryGetValue(ANode.id, S.Parent) then
    begin
      S.Parent:= ts_node_parent(ANode);
      if FAsked <> nil then FAsked.Add(ANode.id, S.Parent);
    end;
    S.Id:= ANode.id;
  end;
  Result:= S.Parent;
end;

{ The lists of ATree when this thread may use them, else nil. }
function ListsOf(ATree: PTSTree): TNodeLists;
begin
  if (TLastTree = ATree) and (TLastEpoch = GTreeEpoch) then Exit(TNodeLists(TLastLists));
  if ATree = nil then Exit(nil);
  var Epoch: Integer:= GTreeEpoch; { read first: a tree freed meanwhile makes this memory invalid again }
  var Me: Cardinal:= GetCurrentThreadId;
  TMonitor.Enter(GListsLock);
  try
    if not GLists.TryGetValue(ATree, Result) then Result:= nil
    else if Result.Owner = 0 then Result.Owner:= Me
    else if Result.Owner <> Me then Result:= nil;
  finally
    TMonitor.Exit(GListsLock);
  end;
  TLastTree := ATree;
  TLastLists:= Result;
  TLastEpoch:= Epoch;
end;

{ ANode when it is the node this thread got from NamedChild last, else nil. Makes no thread the owner of a tree. }
function JustAnswered(const ANode: TTSNode): PTableNode; inline;
begin
  Result:= nil;
  if (TLastTree <> ANode.tree) or (TLastLists = nil) or (TLastEpoch <> GTreeEpoch) then Exit;
  Result:= TNodeLists(TLastLists).Answered;
  if (Result <> nil) and (Result.Id <> ANode.id) then Result:= nil;
end;

function TNodeLists.TableSize: Integer;
begin
  Result:= Length(FNodes);
end;

function NodeTableSize(ATree: TTSTree): Integer;
begin
  Result:= 0;
  var Lists: TNodeLists:= ListsOf(ATree.TreeNilSafe);
  if Lists <> nil then Result:= Lists.TableSize;
end;

{ Called by TTSTree for the tree it was given and, before that tree is deleted, for the tree it frees. }
procedure AddLists(ATree: PTSTree);
begin
  if (ATree = nil) or (GLists = nil) then Exit;
  TMonitor.Enter(GListsLock);
  try
    GLists.AddOrSetValue(ATree, TNodeLists.Create);
  finally
    TMonitor.Exit(GListsLock);
  end;
end;

procedure DropLists(ATree: PTSTree);
begin
  if GLists = nil then Exit;
  var Lists: TNodeLists:= nil;
  TMonitor.Enter(GListsLock);
  try
    if GLists.TryGetValue(ATree, Lists) then GLists.Remove(ATree);
    AtomicIncrement(GTreeEpoch);
  finally
    TMonitor.Exit(GListsLock);
  end;
  Lists.Free;
end;
{ TTSParser }

constructor TTSParser.Create;
begin
  FParser:= ts_parser_new;
end;

destructor TTSParser.Destroy;
begin
  ts_parser_delete(FParser);
  inherited;
end;

function TTSParser.GetLanguage: PTSLanguage;
begin
  Result:= ts_parser_language(FParser);
end;

type
  PTSInputReadPayLoad = ^TSInputReadPayLoad;
  TSInputReadPayLoad  = record
    ParseReadFunction: TTSParseReadFunction;
    Buffer           : TBytes              ;
  end;

function TSInputRead(payload: Pointer; byte_index: UInt32; position: TSPoint; var bytes_read: UInt32): PAnsiChar; cdecl;
begin
  PTSInputReadPayLoad(payload)^.Buffer:= PTSInputReadPayLoad(payload)^.ParseReadFunction(byte_index, position, bytes_read);
  if Length(PTSInputReadPayLoad(payload)^.Buffer) = 0 then Result:= nil else Result:= PAnsiChar(@PTSInputReadPayLoad(payload)^.Buffer[0]);
end;

{ 2.10 R6: every walk over a tree recurses, and the query cursor of tree-sitter counts levels in 16 bits: 30000 nested begin..end
  ended a lint run with a stack overflow and no message, 150000 levels with a failed C assert. A stack overflow cannot be survived
  reliably, so a tree that deep is refused here, where every caller already handles a failed parse of one file. }
procedure CheckNesting(ATree: PTSTree);
begin
  var Cursor: TSTreeCursor:= ts_tree_cursor_new(ts_tree_root_node(ATree));
  try
    var Depth: Integer:= 0;
    repeat
      if ts_tree_cursor_goto_first_child(@Cursor) then
      begin
        Inc(Depth);
        if Depth <= MAX_TREE_DEPTH then Continue;
        var Line: Cardinal:= TSPoint(ts_node_start_point(ts_tree_cursor_current_node(@Cursor))).row + 1;
        raise ETreeTooDeep.CreateFmt('nesting too deep: more than %d levels at line %d, the file is not read', [MAX_TREE_DEPTH, Line]);
      end;
      while (Depth > 0) and not ts_tree_cursor_goto_next_sibling(@Cursor) do
      begin
        ts_tree_cursor_goto_parent(@Cursor);
        Dec(Depth);
      end;
    until Depth = 0;
  finally
    ts_tree_cursor_delete(@Cursor);
  end;
end;

{ The tree object of a finished parse; raises (and frees the tree) when it is nested too deep. }
function CheckedTree(ATree: PTSTree): TTSTree;
begin
  Result:= TTSTree.Create(ATree);
  if ATree = nil then Exit;
  try
    CheckNesting(ATree);
  except
    Result.Free;
    raise;
  end;
end;

function TTSParser.Parse(AParseReadFunction: TTSParseReadFunction; AEncoding: TTSInputEncoding; const AOldTree: TTSTree): TTSTree;
var
  tsi    : TSInput           ;
  payload: TSInputReadPayLoad;
begin
  payload.ParseReadFunction:= AParseReadFunction;
  tsi.payload:= @payload;
  tsi.read    := TSInputRead;
  tsi.encoding:= AEncoding;
  Result:= CheckedTree(ts_parser_parse(FParser, AOldTree.TreeNilSafe, tsi));
end;

function TTSParser.ParseString(const AString: string; const AOldTree: TTSTree): TTSTree;
var
  bytes: TBytes ;
  Tree : PTSTree;
  len  : Integer;
begin
  bytes:= TEncoding.Unicode.GetBytes(AString);
  len:= Length(bytes);
  if len > 0 then Tree:= ts_parser_parse_string_encoding(FParser, AOldTree.TreeNilSafe, @bytes[0], len, TSInputEncodingUTF16) else
    raise ETreeSitterException.Create('Cannot parse empty string');
  if Tree = nil then raise ETreeSitterException.Create('Faild to parse string');
  Result:= CheckedTree(Tree);
end;

procedure TTSParser.Reset;
begin
  ts_parser_reset(FParser);
end;

procedure TTSParser.SetLanguage(const Value: PTSLanguage);
begin
  if not ts_parser_set_language(FParser, Value) then raise ETreeSitterException.CreateFmt('Failed to set parser language to 0x%p', [Value]);
end;

{ TTSTree }

function TTSTree.Clone: TTSTree;
begin
  Result:= TTSTree.Create(ts_tree_copy(FTree));
end;

procedure TTSTree.CutFirstLine(ALength: Integer);
begin
  var Edit: TSInputEdit:= Default(TSInputEdit);
  Edit.OldEndByte     := ALength;
  Edit.OldEndPoint.row:= 1;
  ts_tree_edit(FTree, Edit);
end;

constructor TTSTree.Create(ATree: PTSTree);
begin
  FTree:= ATree;
  AddLists(FTree);
end;

destructor TTSTree.Destroy;
begin
  if FTree <> nil then
  begin
    DropLists(FTree); { before the memory can be reused }
    ts_tree_delete(FTree);
  end;
  inherited;
end;

function TTSTree.Language: PTSLanguage;
begin
  Result:= ts_tree_language(FTree);
end;

function TTSTree.RootNode: TTSNode;
begin
  Result:= ts_tree_root_node(FTree);
end;

function TTSTree.TreeNilSafe: PTSTree;
begin
  if Self <> nil then Result:= FTree else Result:= nil;
end;

{ TTSNodeHelper }

function TTSNodeHelper.Child(AIndex: Integer): TTSNode;
begin
  if not Assigned(Self.id) then Exit(Default(TTSNode)); { 2.4 RAWBYTESAV24: null node in, null answer out (the DLL would read nil^) }
  if AIndex >= DIRECT_CHILDREN then
  begin
    var Lists: TNodeLists:= ListsOf(Self.tree);
    if Lists <> nil then Exit(Lists.Child(Self, AIndex, {ANamed=}False));
  end;
  Result:= ts_node_child(Self, AIndex);
end;

function TTSNodeHelper.ChildByField(const AFieldId: UInt32): TTSNode;
begin
  { 2.4 RAWBYTESAV24: a null node answers a null node. ts_node_child_by_field_* read Self.tree^.language
    first, so a null node (tree = nil) was a read of address 8 inside tree-sitter.dll. }
  if not Assigned(Self.id) then Exit(Default(TTSNode));
  Result:= ts_node_child_by_field_id(Self, AFieldId);
end;

function TTSNodeHelper.ChildByField(const AFieldName: string): TTSNode;
const
  ASCII_MAX = #$7F;
var
  ansiFieldName: AnsiString;
  Buf: array[0..63] of AnsiChar;
begin
  if not Assigned(Self.id) then Exit(Default(TTSNode)); { 2.4 RAWBYTESAV24: see the field-id overload }
  { 1.69 PERF-INDEX3: a short ASCII name (every grammar field) is narrowed on the stack, no heap string }
  var L: Integer:= Length(AFieldName);
  if L <= Length(Buf) then
  begin
    var I: Integer:= 1;
    while (I <= L) and (AFieldName[I] <= ASCII_MAX) do
    begin
      Buf[I - 1]:= AnsiChar(AFieldName[I]);
      Inc(I);
    end;
    if I > L then Exit(ts_node_child_by_field_name(Self, @Buf[0], L));
  end;
  ansiFieldName:= AnsiString(AFieldName);
  Result:= ts_node_child_by_field_name(Self, PAnsiChar(ansiFieldName), Length(ansiFieldName));
end;

function TTSNodeHelper.ChildCount: Integer;
begin
  Result:= ts_node_child_count(Self);
end;

function TTSNodeHelper.DescendantCount: UInt32;
begin
  Result:= ts_node_descendant_count(Self);
end;

function TTSNodeHelper.EndByte: UInt32;
begin
  Result:= ts_node_end_byte(Self);
end;

function TTSNodeHelper.EndPoint: TTSPoint;
begin
  {$IFDEF WIN32}
  Result:= TTSPoint(ts_node_end_point(Self));
  {$ELSE}
  Result:= ts_node_end_point(Self);
  {$ENDIF}
end;

class operator TTSNodeHelper.Equal(A, B: TTSNode): Boolean;
begin
  Result:= ts_node_eq(A, B);
end;

function TTSNodeHelper.GrammarSymbol: TSSymbol;
begin
  Result:= ts_node_grammar_symbol(Self);
end;

function TTSNodeHelper.GrammarType: string;
begin
  Result:= string(AnsiString(ts_node_grammar_type(Self)));
end;

function TTSNodeHelper.HasChanges: Boolean;
begin
  Result:= ts_node_has_changes(Self);
end;

function TTSNodeHelper.HasError: Boolean;
begin
  Result:= ts_node_has_error(Self);
end;

function TTSNodeHelper.IsError: Boolean;
begin
  Result:= ts_node_is_error(Self);
end;

function TTSNodeHelper.IsExtra: Boolean;
begin
  Result:= ts_node_is_extra(Self);
end;

function TTSNodeHelper.IsMissing: Boolean;
begin
  Result:= ts_node_is_missing(Self);
end;

function TTSNodeHelper.IsNamed: Boolean;
begin
  Result:= ts_node_is_named(Self);
end;

function TTSNodeHelper.IsNull: Boolean;
begin
  Result:= ts_node_is_null(Self);
end;

function TTSNodeHelper.Language: PTSLanguage;
begin
  Result:= ts_node_language(Self);
end;

function TTSNodeHelper.NamedChild(AIndex: Integer): TTSNode;
begin
  if not Assigned(Self.id) then Exit(Default(TTSNode)); { 2.4 RAWBYTESAV24: null node in, null answer out (the DLL would read nil^) }
  var Lists: TNodeLists:= ListsOf(Self.tree);
  if Lists <> nil then Exit(Lists.NamedChild(Self, AIndex));
  Result:= ts_node_named_child(Self, AIndex);
end;

function TTSNodeHelper.NamedChildCount: Integer;
begin
  var Here: PTableNode:= JustAnswered(Self);
  Result:= if Here <> nil then Here.Count else Integer(ts_node_named_child_count(Self));
end;

procedure TTSNodeHelper.AddNamedOfType(const AType: string; const AInto: TList<TTSNode>);
begin
  if not Assigned(Self.id) then Exit;
  var Lists: TNodeLists:= ListsOf(Self.tree);
  if (Lists <> nil) and Lists.AddOfType(Self, AType, AInto) then Exit;
  if NodeType = AType then AInto.Add(Self);
  for var I: Integer:= 0 to NamedChildCount - 1 do NamedChild(I).AddNamedOfType(AType, AInto);
end;

function TTSNodeHelper.NextNamedSibling: TTSNode;
begin
  Result:= ts_node_next_named_sibling(Self);
end;

function TTSNodeHelper.NextSibling: TTSNode;
begin
  Result:= ts_node_next_sibling(Self);
end;

function TTSNodeHelper.NodeType: string;
begin
  if not Assigned(Self.id) then Exit(''); { 2.4 RAWBYTESAV24: null node in, null answer out (the DLL would read nil^) }
  var Here: PTableNode:= JustAnswered(Self);
  if (Here <> nil) and (Here.Kind >= 0) then Exit(GTypeNames[Here.Kind]);
  Result:= TypeName(ts_node_type(Self));
end;

function TTSNodeHelper.Parent: TTSNode;
begin
  if not Assigned(Self.id) then Exit(Default(TTSNode)); { 2.4 RAWBYTESAV24: null node in, null answer out (the DLL would read nil^) }
  var Lists: TNodeLists:= ListsOf(Self.tree);
  if Lists <> nil then Exit(Lists.Parent(Self));
  Result:= ts_node_parent(Self);
end;

function TTSNodeHelper.PrevNamedSibling: TTSNode;
begin
  Result:= ts_node_prev_named_sibling(Self);
end;

function TTSNodeHelper.PrevSibling: TTSNode;
begin
  Result:= ts_node_prev_sibling(Self);
end;

function TTSNodeHelper.StartByte: UInt32;
begin
  Result:= ts_node_start_byte(Self);
end;

function TTSNodeHelper.StartPoint: TTSPoint;
begin
  {$IFDEF WIN32}
  Result:= TTSPoint(ts_node_start_point(Self));
  {$ELSE}
  Result:= ts_node_start_point(Self);
  {$ENDIF}
end;

function TTSNodeHelper.Symbol: TSSymbol;
begin
  Result:= ts_node_symbol(Self);
end;

{ TTSPointHelper }

function TTSPointHelper.ToString: string;
begin
  Result:= Format('(%d, %d)', [row, column]);
end;

{ TTSLanguageHelper }

function TTSLanguageHelper.FieldCount: UInt32;
begin
  Result:= ts_language_field_count(@Self);
end;

function TTSLanguageHelper.GetFieldId(const AFieldName: string): TSFieldId;
var
  ansiFieldName: AnsiString;
begin
  ansiFieldName:= AnsiString(AFieldName);
  Result:= ts_language_field_id_for_name(@Self, PAnsiChar(ansiFieldName), Length(ansiFieldName));
end;

function TTSLanguageHelper.GetFieldName(AFieldId: TSFieldId): string;
begin
  Result:= string(AnsiString(ts_language_field_name_for_id(@Self, AFieldId)));
end;

function TTSLanguageHelper.GetSymbolForName(const ASymbolName: string; AIsNamed: Boolean): TSSymbol;
var
  ansiSymbolName: AnsiString;
begin
  ansiSymbolName:= AnsiString(ASymbolName);
  Result:= ts_language_symbol_for_name(@Self, PAnsiChar(ansiSymbolName), Length(ansiSymbolName), AIsNamed);
end;

function TTSLanguageHelper.GetSymbolName(ASymbol: TSSymbol): string;
begin
  Result:= string(AnsiString(ts_language_symbol_name(@Self, ASymbol)));
end;

function TTSLanguageHelper.GetSymbolType(ASymbol: TSSymbol): TSSymbolType;
begin
  Result:= ts_language_symbol_type(@Self, ASymbol);
end;

function TTSLanguageHelper.NextState(AState: TSStateId; ASymbol: TSSymbol): TSStateId;
begin
  Result:= ts_language_next_state(@Self, AState, ASymbol);
end;

function TTSLanguageHelper.SymbolCount: UInt32;
begin
  Result:= ts_language_symbol_count(@Self);
end;

function TTSLanguageHelper.Version: UInt32;
begin
  Result:= ts_language_version(@Self);
end;

{ TTSTreeCursor }

constructor TTSTreeCursor.Create(ANode: TTSNode);
begin
  FTreeCursor:= ts_tree_cursor_new(ANode);
end;

constructor TTSTreeCursor.Create(ACursorToCopy: TTSTreeCursor);
begin
  FTreeCursor:= ts_tree_cursor_copy(ACursorToCopy.TreeCursor);
end;

destructor TTSTreeCursor.Destroy;
begin
  ts_tree_cursor_delete(@FTreeCursor);
  FillChar(FTreeCursor, SizeOf(FTreeCursor), 0);
  inherited;
end;

function TTSTreeCursor.GetCurrentDepth: UInt32;
begin
  Result:= ts_tree_cursor_current_depth(@FTreeCursor);
end;

function TTSTreeCursor.GetCurrentDescendantIndex: UInt32;
begin
  Result:= ts_tree_cursor_current_descendant_index(@FTreeCursor);
end;

function TTSTreeCursor.GetCurrentFieldId: TSFieldId;
begin
  Result:= ts_tree_cursor_current_field_id(@FTreeCursor);
end;

function TTSTreeCursor.GetCurrentFieldName: string;
begin
  Result:= string(AnsiString(ts_tree_cursor_current_field_name(@FTreeCursor)));
end;

function TTSTreeCursor.GetCurrentNode: TTSNode;
begin
  Result:= ts_tree_cursor_current_node(@FTreeCursor);
end;

function TTSTreeCursor.GetTreeCursor: PTSTreeCursor;
begin
  Result:= @FTreeCursor;
end;

procedure TTSTreeCursor.GotoDescendant(AGoalDescendantIndex: UInt32);
begin
  ts_tree_cursor_goto_descendant(@FTreeCursor, AGoalDescendantIndex);
end;

function TTSTreeCursor.GotoFirstChild: Boolean;
begin
  Result:= ts_tree_cursor_goto_first_child(@FTreeCursor);
end;

function TTSTreeCursor.GotoFirstChildForGoal(AGoalPoint: TTSPoint): Int64;
begin
  Result:= ts_tree_cursor_goto_first_child_for_point(@FTreeCursor, AGoalPoint);
end;

function TTSTreeCursor.GotoFirstChildForGoal(AGoalByte: UInt32): Int64;
begin
  Result:= ts_tree_cursor_goto_first_child_for_byte(@FTreeCursor, AGoalByte);
end;

function TTSTreeCursor.GotoLastChild: Boolean;
begin
  Result:= ts_tree_cursor_goto_last_child(@FTreeCursor);
end;

function TTSTreeCursor.GotoNextSibling: Boolean;
begin
  Result:= ts_tree_cursor_goto_next_sibling(@FTreeCursor);
end;

function TTSTreeCursor.GotoParent: Boolean;
begin
  Result:= ts_tree_cursor_goto_parent(@FTreeCursor);
end;

function TTSTreeCursor.GotoPrevSibling: Boolean;
begin
  Result:= ts_tree_cursor_goto_previous_sibling(@FTreeCursor);
end;

procedure TTSTreeCursor.Reset(ACursor: TTSTreeCursor);
begin
  ts_tree_cursor_reset_to(@FTreeCursor, ACursor.TreeCursor);
end;

procedure TTSTreeCursor.Reset(ANode: TTSNode);
begin
  ts_tree_cursor_reset(@FTreeCursor, ANode);
end;

{ memory management functions }

var
  GTsHeap: THandle; { of the parser library alone; 0 = its blocks come from the Delphi memory manager }
  GTsUsed: Boolean; { the library has been given a block }

{ What GetMem does when there is no memory: the library does not look at the answer. }
function TsBlock(ABlock: Pointer): Pointer; inline;
begin
  if ABlock = nil then System.Error(reOutOfMemory);
  Result:= ABlock;
end;

function ts_malloc_func(SizeOf: NativeUInt): Pointer; cdecl;
begin
  GTsUsed:= True;
  if GTsHeap <> 0 then Exit(TsBlock(HeapAlloc(GTsHeap, 0, SizeOf)));
  GetMem(Result, SizeOf);
end;

function ts_calloc_func(nitems: NativeUInt; size: NativeUInt): Pointer; cdecl;
begin
  GTsUsed:= True;
  if GTsHeap <> 0 then Exit(TsBlock(HeapAlloc(GTsHeap, HEAP_ZERO_MEMORY, nitems * size)));
  GetMem(Result, nitems * size);
  FillChar(Result^, nitems * size, 0);
end;

procedure ts_free_func(ptr: Pointer); cdecl;
begin
  if GTsHeap = 0 then FreeMem(ptr)
  else if ptr <> nil then HeapFree(GTsHeap, 0, ptr);
end;

function ts_realloc_func(ptr: Pointer; SizeOf: NativeUInt): Pointer; cdecl;
begin
  GTsUsed:= True;
  if GTsHeap <> 0 then
    Exit(TsBlock(if ptr = nil then HeapAlloc(GTsHeap, 0, SizeOf) else HeapReAlloc(GTsHeap, 0, ptr, SizeOf)));
  Result:= ptr;
  ReallocMem(Result, SizeOf);
end;

function UseOwnHeapForTrees: Boolean;
begin
  if (GTsHeap = 0) and not GTsUsed then GTsHeap:= HeapCreate(0, 0, 0);
  Result:= GTsHeap <> 0;
end;

function TTSNodeHelper.ToString: string;
var
  pach: PAnsiChar;
begin
  pach:= ts_node_string(Self);
  Result:= string(AnsiString(pach));
  ts_free_func(pach);
end;

{ 2.10 R6: tree-sitter.dll is built with its C asserts. The C runtime does not know what a Delphi host is, so a failing assert
  opened a modal "Assertion failed!" window and the process waited until somebody clicked, also under an editor, a test or a
  script. In a console host the text goes to stderr and the process ends with 0xC0000409; no window of the system for a crash
  either. A window program keeps both. }
procedure SilenceCrashWindows;
const
  CRT_RUNTIME   = 'api-ms-win-crt-runtime-l1-1-0.dll'; { the module the parser DLLs import, so the same runtime state }
  OUT_TO_STDERR = 1;
type
  TSetCrtErrorMode = function(AMode: Integer): Integer; cdecl;
begin
  if not IsConsole then Exit;
  SetErrorMode(GetErrorMode or SEM_FAILCRITICALERRORS or SEM_NOGPFAULTERRORBOX);
  var SetCrtMode: TSetCrtErrorMode:= GetProcAddress(LoadLibrary(CRT_RUNTIME), '_set_error_mode');
  if Assigned(SetCrtMode) then SetCrtMode(OUT_TO_STDERR);
end;

{ The import is delayed, so a DLL that is missing or damaged is an exception of the first call; here, before the program runs, nobody could
  catch it. Left out, the program begins and can say what is wrong (DRagLint.Core.EngineDlls); nothing else works without the DLL. }
function HasAllocatorCall: Boolean;
begin
  var Module: HMODULE:= LoadLibrary(ModuleName + '.dll');
  Result:= (Module <> 0) and (GetProcAddress(Module, 'ts_set_allocator') <> nil);
end;

initialization
SilenceCrashWindows;
//provide our own MM functions so we can free data allocated by TS with our FreeMem
if HasAllocatorCall then ts_set_allocator(@ts_malloc_func, @ts_calloc_func, @ts_realloc_func, @ts_free_func);
GTypeLock:= TObject.Create;
GListsLock:= TObject.Create;
GLists:= TDictionary<PTSTree, TNodeLists>.Create;
finalization
FreeAndNil(GLists); { a tree freed after this unit finds no table and only deletes itself }
GListsLock.Free;
GTypeLock.Free;
end.
