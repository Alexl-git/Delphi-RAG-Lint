unit DRagLint.V167.RCF2;

{ Wave v167 (1.67) lane RC-F2 -- the three text / token rules of PLAN-RULES-167 P1.2, every one OFF by default (K2),
  each with a coded fixer in DRagLint.Fix.V167.RCF2. No index, no library, no extractor fact.
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the RuleCatalog row and HelpText).

  superfluous-semicolon (F2.1, structure, hint): CheckFile, from the parse tree. In every block, statements, case (only
    after its else), initialization and finalization node, an anonymous ';' child is an EMPTY statement when the token
    before it (comments skipped) is another ';', one of begin / try / repeat / except / finally / else / initialization /
    finalization, nothing at all (the first token of a statements list), or a named node whose text already ends in ';'
    (a call statement, a nested begin..end;, an if whose branch ends in ';'). A ';' that is the direct child of if /
    for / while / with (an empty body) is never examined: empty-conditional and empty-loop-body own it. Silent when the
    container has a parse error, when the token before is a preprocessor node, or when the raw bytes between that token
    and the ';' differ from the preprocessed ones (a directive or a dead branch sits between them: the ';' may be the
    separator in another configuration).
  tab-character (F2.2, structure, hint): CheckRawBytes of a .pas / .dpr / .dpk. One finding per line that holds a TAB
    byte, at the first TAB. Param tab_width (config thresholds."tab-character.tab-width", default 8) is named in the
    message so the fixer can read it.
  trailing-whitespace (F2.3, structure, hint): CheckRawBytes of a .pas / .dpr / .dpk. One finding per line whose last
    character before the line break is a space or a TAB, at the first trailing blank. Silent on the content lines of a
    Delphi 12+ ''' multi-line string (those blanks are data). }
interface

uses
  System.SysUtils
  , System.Classes
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a ';' that forms an empty statement.</summary>
  RULE_SUPERFLUOUS_SEMICOLON = 'superfluous-semicolon';
  /// <summary>Rule id: a line of a Delphi source that holds a TAB byte.</summary>
  RULE_TAB_CHARACTER = 'tab-character';
  /// <summary>Rule id: a line of a Delphi source that ends in a space or a TAB.</summary>
  RULE_TRAILING_WHITESPACE = 'trailing-whitespace';
  /// <summary>Config threshold key of tab-character's tab_width param.</summary>
  THRESHOLD_TAB_WIDTH = 'tab-character.tab-width';
  /// <summary>tab_width when the config sets none: the IDE's tab stops at columns 9, 17, ...</summary>
  DEFAULT_TAB_WIDTH = 8;

type
  /// <summary>What the RC-F2 lexer knows about one source line.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Fix.V167.RCF2.pas) ?, declaration (DRagLint.V167.RCF2.pas) ?, DRagLint.Fix.V167.RCF2.FixTabs (DRagLint.Fix.V167.RCF2.pas) ?, DRagLint.Fix.V167.RCF2.LineInfo (DRagLint.Fix.V167.RCF2.pas), DRagLint.V167.RCF2.TRcf2Checks.ScanLines (DRagLint.V167.RCF2.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Fix.V167.RCF2, DRagLint.V167.RCF2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcf2LineInfo = record
    /// <summary>The line is a content line of a ''' multi-line string (strictly between its opener and closer).</summary>
    MlContent: Boolean;
    /// <summary>The line opens or closes a ''' multi-line string.</summary>
    MlEdge: Boolean;
    /// <summary>A TAB sits inside a string literal on this line ('...' text or ''' content).</summary>
    TabInString: Boolean;
  end;

  /// <summary>The RC-F2 checks, shared by the rules and by the fixers.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Fix.V167.RCF2.LineInfo (DRagLint.Fix.V167.RCF2.pas), DRagLint.V167.RCF2.TRcf2Checks.TextLines (DRagLint.V167.RCF2.pas), DRagLint.V167.RCF2.TV167RCF2Rules.CheckFile (DRagLint.V167.RCF2.pas), DRagLint.V167.RCF2.TV167RCF2Rules.CheckRawBytes (DRagLint.V167.RCF2.pas)</para>
  /// <para>Used in units: DRagLint.Fix.V167.RCF2, DRagLint.V167.RCF2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcf2Checks = class
  public
    /// <summary>Lexes Delphi source lines (comments, '...' strings, ''' multi-line strings) and reports per line
    /// whether it belongs to a multi-line string and whether a TAB sits inside a string literal.</summary>
    /// <param name="ALines">The source lines, without line breaks.</param>
    /// <returns>One entry per line of ALines.</returns>
    /// <remarks>
    /// Pure. A multi-line string opens with an odd run of 3 or more quotes that ends the line and closes on
    /// the first line whose text, after leading blanks, starts with the same run.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Fix.V167.RCF2.LineInfo (DRagLint.Fix.V167.RCF2.pas), DRagLint.V167.RCF2.TRcf2Checks.TextLines (DRagLint.V167.RCF2.pas)</para>
    /// <para>Calls: Default, DRagLint.V167.RCF2.IsBlank, DRagLint.V167.RCF2.LexCode, DRagLint.V167.RCF2.QuoteRun, Pos, System.SysUtils.TStringHelper.Contains/1</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 42 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCF2.IsBlank"/>
    /// <seealso cref="DRagLint.V167.RCF2.LexCode"/>
    /// <seealso cref="DRagLint.V167.RCF2.QuoteRun"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
    /// <seealso cref="DRagLint.V167.RCF2.TRcf2Checks.Semicolons"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ScanLines(const ALines: TArray<string>): TArray<TRcf2LineInfo>; static;
    /// <summary>The superfluous-semicolon findings of one parsed unit.</summary>
    /// <param name="AFile">Path reported in the findings (TAstParseCache key).</param>
    /// <param name="ASrc">The preprocessed bytes the tree was parsed from.</param>
    /// <param name="ARawSrc">The bytes on disk (same offsets as ASrc); nil = no preprocessing happened.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>Findings in tree order; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCF2.TV167RCF2Rules.CheckFile (DRagLint.V167.RCF2.pas)</para>
    /// <para>Calls: DRagLint.V167.RCF2.TSemiRun.Create, DRagLint.V167.RCF2.TSemiRun.Run</para>
    /// <para>Returns: LRun.Run(ARoot)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCF2.TSemiRun.Create"/>
    /// <seealso cref="DRagLint.V167.RCF2.TSemiRun.Run"/>
    /// <seealso cref="DRagLint.V167.RCF2.TRcf2Checks.ScanLines"/>
    /// <seealso cref="DRagLint.V167.RCF2.TRcf2Checks.TextLines"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Semicolons(const AFile: string; const ASrc, ARawSrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
    /// <summary>The tab-character and / or trailing-whitespace findings of one file's bytes.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ABytes">The file content as on disk.</param>
    /// <param name="ATabs">Report tab-character.</param>
    /// <param name="ATrailing">Report trailing-whitespace.</param>
    /// <param name="ATabWidth">The tab width named in the tab-character message.</param>
    /// <returns>Findings in line order; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCF2.TV167RCF2Rules.CheckRawBytes (DRagLint.V167.RCF2.pas)</para>
    /// <para>Calls: Copy, DRagLint.Refactor.TextEdit.TTextFileFormat.Decode, DRagLint.V167.RCF2.Finding, DRagLint.V167.RCF2.IsBlank, DRagLint.V167.RCF2.TRcf2Checks.ScanLines, Pos, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.EndsWith/1, System.SysUtils.TStringHelper.Split/1</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 24 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Refactor.TextEdit.TTextFileFormat.Decode"/>
    /// <seealso cref="DRagLint.V167.RCF2.Finding"/>
    /// <seealso cref="DRagLint.V167.RCF2.IsBlank"/>
    /// <seealso cref="DRagLint.V167.RCF2.TRcf2Checks.ScanLines"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function TextLines(const AFile: string; const ABytes: TBytes; ATabs, ATrailing: Boolean;
      ATabWidth: Integer): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v167 lane RC-F2; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV167RCF2Rules = class
  public
    /// <summary>Declares the three rule ids of the lane, all structure hints, all OFF by default.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, DRagLint.V167.RCF2.TabWidthParam, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="DRagLint.V167.RCF2.TabWidthParam"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V167.RCF2.TV167RCF2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCF2.TV167RCF2Rules.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one unit: superfluous-semicolon when this run enabled it, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when the rule is not enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V167.RCF2.Enabled, DRagLint.V167.RCF2.TRcf2Checks.Semicolons, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; TRcf2Checks.Semicolons(ACtx.Path, LParsed.Src, LParsed.RawSrc, LParsed.Tree.RootNode)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V167.RCF2.Enabled"/>
    /// <seealso cref="DRagLint.V167.RCF2.TRcf2Checks.Semicolons"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <seealso cref="DRagLint.V167.RCF2.TV167RCF2Rules.Catalog"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCF2.TV167RCF2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCF2.TV167RCF2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCF2.TV167RCF2Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V167.RCF2.TV167RCF2Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check: tab-character and trailing-whitespace on a .pas / .dpr / .dpk (never a .dfm).</summary>
    /// <param name="ACtx">The file being linted (config, narrow rule).</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Findings; nil when none or when neither rule is enabled.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.ThresholdFor, DRagLint.V167.RCF2.Enabled, DRagLint.V167.RCF2.TRcf2Checks.TextLines, System.StrUtils.MatchText, System.SysUtils.ExtractFileExt</para>
    /// <para>Returns: nil; TRcf2Checks.TextLines(AFilePath, ABytes, LTabs, LTrailing, LWidth)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ThresholdFor"/>
    /// <seealso cref="DRagLint.V167.RCF2.Enabled"/>
    /// <seealso cref="DRagLint.V167.RCF2.TRcf2Checks.TextLines"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.ExtractFileExt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCF2.TV167RCF2Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCF2.TV167RCF2Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCF2.TV167RCF2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCF2.TV167RCF2Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.StrUtils
  , System.Generics.Defaults
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.RuleCatalog
  , DRagLint.Refactor.TextEdit
  ;

const
  CATEGORY = 'structure';
  SEVERITY = 'hint';
  QUOTE = '''';
  TAB = #9;
  MIN_ML_QUOTES = 3;
  N_COMMENT = 'comment';
  N_CASE = 'case';
  T_SEMI = ';';
  MSG_SEMI = 'Superfluous semicolon: this '';'' is an empty statement -- remove it';
  MSG_TAB = 'TAB character in the source -- expand it to spaces (tab width %d)';
  MSG_TRAIL = 'Trailing whitespace at the end of the line -- remove it';
  CONTAINERS: array[0..4] of string = ('block', 'statements', 'case', 'initialization', 'finalization');
  OPENERS: array[0..7] of string = ('kBegin', 'kTry', 'kRepeat', 'kExcept', 'kFinally', 'kElse', 'kInitialization',
    'kFinalization');

type
  TLexState = (lsCode, lsBrace, lsParen, lsMlString);

function IsBlank(C: Char): Boolean;
begin
  Result:= (C = ' ') or (C = TAB);
end;

function QuoteRun(const S: string; AFrom: Integer): Integer;
begin
  Result:= 0;
  while (AFrom + Result <= Length(S)) and (S[AFrom + Result] = QUOTE) do Inc(Result);
end;

{ Lexes one line in lsCode from AFrom on; returns the state at the end of the line. }
function LexCode(const S: string; AFrom: Integer; var AInfo: TRcf2LineInfo; out AMlQuotes: Integer): TLexState;
var
  I, Q: Integer;
begin
  AMlQuotes:= 0;
  I:= AFrom;
  while I <= Length(S) do
  begin
    if (S[I] = '/') and (I < Length(S)) and (S[I + 1] = '/') then Exit(lsCode);
    if S[I] = '{' then
    begin
      I:= PosEx('}', S, I + 1);
      if I = 0 then Exit(lsBrace);
    end
    else if (S[I] = '(') and (I < Length(S)) and (S[I + 1] = '*') then
    begin
      I:= PosEx('*)', S, I + 2);
      if I = 0 then Exit(lsParen);
      Inc(I);
    end
    else if S[I] = QUOTE then
    begin
      Q:= QuoteRun(S, I);
      if (Q >= MIN_ML_QUOTES) and Odd(Q) and (I + Q > Length(S)) then
      begin
        AInfo.MlEdge:= True;
        AMlQuotes:= Q;
        Exit(lsMlString);
      end;
      { a '...' literal: '' is an escaped quote, a single ' ends it, the line end ends an unterminated one }
      Inc(I);
      while I <= Length(S) do
      begin
        if S[I] = QUOTE then
        begin
          if (I < Length(S)) and (S[I + 1] = QUOTE) then Inc(I)
          else Break;
        end
        else if S[I] = TAB then AInfo.TabInString:= True;
        Inc(I);
      end;
    end;
    Inc(I);
  end;
  Result:= lsCode;
end;

class function TRcf2Checks.ScanLines(const ALines: TArray<string>): TArray<TRcf2LineInfo>;
var
  LState: TLexState;
  LMlQuotes, LFrom, LEnd: Integer;
begin
  SetLength(Result, Length(ALines));
  LState:= lsCode;
  LMlQuotes:= 0;
  for var N: Integer:= 0 to High(ALines) do
  begin
    var S: string:= ALines[N];
    Result[N]:= Default(TRcf2LineInfo);
    LFrom:= 1;
    case LState of
      lsBrace:
        begin
          LEnd:= Pos('}', S);
          if LEnd = 0 then Continue;
          LFrom:= LEnd + 1;
        end;
      lsParen:
        begin
          LEnd:= Pos('*)', S);
          if LEnd = 0 then Continue;
          LFrom:= LEnd + 2;
        end;
      lsMlString:
        begin
          var LLead: Integer:= 1;
          while (LLead <= Length(S)) and IsBlank(S[LLead]) do Inc(LLead);
          if QuoteRun(S, LLead) <> LMlQuotes then
          begin
            Result[N].MlContent:= True;
            Result[N].TabInString:= S.Contains(TAB);
            Continue;
          end;
          Result[N].MlEdge:= True;
          LFrom:= LLead + LMlQuotes;
        end;
    end;
    LState:= LexCode(S, LFrom, Result[N], LMlQuotes);
  end;
end;

function Finding(const AFile, ARule, AMsg: string; ALine, ACol: Integer): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId:= ARule;
  Result.Severity:= SEVERITY;
  Result.Message:= AMsg;
  Result.FilePath:= AFile;
  Result.StartLine:= ALine;
  Result.StartCol:= ACol;
  Result.EndLine:= ALine;
  Result.EndCol:= ACol + 1;
end;

{ ---- superfluous-semicolon ---- }

type
  TSemiRun = class
  private
    FFile: string;
    FSrc: TBytes;
    FRaw: TBytes;
    FOut: TList<TLintFinding>;
    class function PrevSignificant(const ANode: TTSNode): TTSNode; static;
    function EndsInSemicolon(const ANode: TTSNode): Boolean;
    function GapDiffers(AFrom, ATo: UInt32): Boolean;
    procedure Examine(const AContainer: TTSNode);
    procedure Visit(const ANode: TTSNode);
  public
    constructor Create(const AFile: string; const ASrc, ARaw: TBytes);
    destructor Destroy; override;
    function Run(const ARoot: TTSNode): TArray<TLintFinding>;
  end;

constructor TSemiRun.Create(const AFile: string; const ASrc, ARaw: TBytes);
begin
  inherited Create;
  FFile:= AFile;
  FSrc:= ASrc;
  FRaw:= ARaw;
  FOut:= TList<TLintFinding>.Create;
end;

destructor TSemiRun.Destroy;
begin
  FOut.Free;
  inherited Destroy;
end;

class function TSemiRun.PrevSignificant(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode.PrevSibling;
  while (not Result.IsNull) and (Result.NodeType = N_COMMENT) do Result:= Result.PrevSibling;
end;

function TSemiRun.EndsInSemicolon(const ANode: TTSNode): Boolean;
begin
  Result:= ANode.IsNamed and (not ANode.IsMissing) and (ANode.EndByte > ANode.StartByte)
    and (ANode.EndByte <= UInt32(Length(FSrc))) and (FSrc[ANode.EndByte - 1] = Ord(T_SEMI));
end;

{ True when the bytes on disk between two tokens differ from the parsed ones: the preprocessor blanked a directive or
  a dead branch there. }
function TSemiRun.GapDiffers(AFrom, ATo: UInt32): Boolean;
begin
  Result:= False;
  if (FRaw = nil) or (ATo <= AFrom) then Exit;
  for var I: Integer:= Integer(AFrom) to Integer(ATo) - 1 do
    if (I < Length(FRaw)) and (I < Length(FSrc)) and (FRaw[I] <> FSrc[I]) then Exit(True);
end;

procedure TSemiRun.Examine(const AContainer: TTSNode);
begin
  if AContainer.HasError then Exit;
  var LIsCase: Boolean:= AContainer.NodeType = N_CASE;
  var LLive: Boolean:= not LIsCase;  { in a case, only the else part is a statement list }
  for var I: Integer:= 0 to AContainer.ChildCount - 1 do
  begin
    var K: TTSNode:= AContainer.Child(I);
    if LIsCase and (K.NodeType = 'kElse') then LLive:= True;
    if (not LLive) or K.IsNamed or K.IsMissing or (K.NodeType <> T_SEMI) then Continue;
    var P: TTSNode:= PrevSignificant(K);
    var LGapFrom: UInt32;
    var LEmpty: Boolean;
    if P.IsNull then
    begin
      { the first token of a statements list (try / except / finally / repeat body) }
      var Q: TTSNode:= PrevSignificant(AContainer);
      LGapFrom:= if Q.IsNull then AContainer.StartByte else Q.EndByte;
      LEmpty:= True;
    end
    else
    begin
      if P.NodeType.StartsWith('pp') then Continue;
      LGapFrom:= P.EndByte;
      LEmpty:= ((not P.IsNamed) and (P.NodeType = T_SEMI)) or MatchStr(P.NodeType, OPENERS) or EndsInSemicolon(P);
    end;
    if (not LEmpty) or GapDiffers(LGapFrom, K.StartByte) then Continue;
    FOut.Add(Finding(FFile, RULE_SUPERFLUOUS_SEMICOLON, MSG_SEMI, Integer(K.StartPoint.Row) + 1,
      TAstParseCache.CharCol(FFile, K.StartPoint)));
  end;
end;

procedure TSemiRun.Visit(const ANode: TTSNode);
begin
  if MatchStr(ANode.NodeType, CONTAINERS) then Examine(ANode);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Visit(ANode.NamedChild(I));
end;

function TSemiRun.Run(const ARoot: TTSNode): TArray<TLintFinding>;
begin
  Visit(ARoot);
  { containers are visited outer-first: report in source order }
  FOut.Sort(TComparer<TLintFinding>.Construct(
    function(const A, B: TLintFinding): Integer
    begin
      Result:= if A.StartLine <> B.StartLine then A.StartLine - B.StartLine else A.StartCol - B.StartCol;
    end));
  Result:= FOut.ToArray;
end;

class function TRcf2Checks.Semicolons(const AFile: string; const ASrc, ARawSrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
begin
  var LRun: TSemiRun:= TSemiRun.Create(AFile, ASrc, ARawSrc);
  try
    Result:= LRun.Run(ARoot);
  finally
    LRun.Free;
  end;
end;

{ ---- tab-character / trailing-whitespace ---- }

class function TRcf2Checks.TextLines(const AFile: string; const ABytes: TBytes; ATabs, ATrailing: Boolean;
  ATabWidth: Integer): TArray<TLintFinding>;
var
  LText: string;
begin
  Result:= nil;
  TTextFileFormat.Decode(ABytes, LText, AFile);
  var LLines: TArray<string>:= LText.Split([#10]);
  for var N: Integer:= 0 to High(LLines) do
    if LLines[N].EndsWith(#13) then LLines[N]:= Copy(LLines[N], 1, Length(LLines[N]) - 1);
  var LInfo: TArray<TRcf2LineInfo>:= nil;
  if ATrailing then LInfo:= TRcf2Checks.ScanLines(LLines);
  for var N: Integer:= 0 to High(LLines) do
  begin
    var S: string:= LLines[N];
    if ATabs and S.Contains(TAB) then
      Result:= Result + [Finding(AFile, RULE_TAB_CHARACTER, Format(MSG_TAB, [ATabWidth]), N + 1, Pos(TAB, S))];
    if ATrailing and (S <> '') and IsBlank(S[Length(S)]) and not LInfo[N].MlContent then
    begin
      var C: Integer:= Length(S);
      while (C > 1) and IsBlank(S[C - 1]) do Dec(C);
      Result:= Result + [Finding(AFile, RULE_TRAILING_WHITESPACE, MSG_TRAIL, N + 1, C)];
    end;
  end;
end;

{ ---- the provider ---- }

function TabWidthParam: TRuleParam;
begin
  Result.Name:= 'tab_width';
  Result.ParamType:= 'int';
  Result.DefaultVal:= IntToStr(DEFAULT_TAB_WIDTH);
end;

class procedure TV167RCF2Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_SUPERFLUOUS_SEMICOLON, CATEGORY, SEVERITY, 'A '';'' that forms an empty statement: ' +
    'after another '';'', after a statement that already ends in '';'', or right after begin / try / repeat / except / ' +
    'finally / else / initialization. The empty body of if / for / while / with is left to empty-conditional / ' +
    'empty-loop-body', True));
  ADecls.Add(V151Rule(RULE_TAB_CHARACTER, CATEGORY, SEVERITY, 'A source line holds a TAB character: one finding ' +
    'per line, at the first TAB. tab_width (thresholds."tab-character.tab-width", default 8) sets the stops the fix ' +
    'expands to', False, [TabWidthParam]));
  ADecls.Add(V151Rule(RULE_TRAILING_WHITESPACE, CATEGORY, SEVERITY, 'A source line ends in a space or a TAB. The ' +
    'content lines of a ''''''multi-line string are data and are not reported', False));
end;

function Enabled(const ACtx: TV151FileCtx; const ARule: string): Boolean;
begin
  Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
end;

class function TV167RCF2Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not Enabled(ACtx, RULE_SUPERFLUOUS_SEMICOLON) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result:= TRcf2Checks.Semicolons(ACtx.Path, LParsed.Src, LParsed.RawSrc, LParsed.Tree.RootNode);
end;

class function TV167RCF2Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@3bec -- REVIEWED 2026-12-05 v167 RC-F2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV167RCF2Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;
begin
  Result:= nil;
  if not MatchText(ExtractFileExt(AFilePath), ['.pas', '.dpr', '.dpk']) then Exit;
  var LTabs: Boolean:= Enabled(ACtx, RULE_TAB_CHARACTER);
  var LTrailing: Boolean:= Enabled(ACtx, RULE_TRAILING_WHITESPACE);
  if not (LTabs or LTrailing) then Exit;
  var LWidth: Integer:= ACtx.Cfg.ThresholdFor(THRESHOLD_TAB_WIDTH, DEFAULT_TAB_WIDTH);
  if LWidth < 1 then LWidth:= DEFAULT_TAB_WIDTH;
  Result:= TRcf2Checks.TextLines(AFilePath, ABytes, LTabs, LTrailing, LWidth);
end;

class function TV167RCF2Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@b8be -- REVIEWED 2026-12-05 v167 RC-F2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
