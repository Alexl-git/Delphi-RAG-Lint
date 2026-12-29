unit DRagLint.V210.Ast;

{ Wave 2.1 -- what the 2.1 rule units (DRagLint.V210.*) share: node helpers over one parsed unit, the certain call
  target at an identifier, and the declared type of a local or parameter. Private to those units. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Node type of `Lhs := Rhs`.</summary>
  V210_ASSIGN = 'assignment';
  /// <summary>Node type of `F(..)`.</summary>
  V210_CALL = 'exprCall';
  /// <summary>Node type of `X.Y`.</summary>
  V210_DOT = 'exprDot';
  /// <summary>Node type of a plain name.</summary>
  V210_IDENT = 'identifier';
  /// <summary>Node type of `A op B`.</summary>
  V210_BINARY = 'exprBinary';
  /// <summary>Node type of `op A`.</summary>
  V210_UNARY = 'exprUnary';
  /// <summary>Node type of an expression statement.</summary>
  V210_STATEMENT = 'statement';
  /// <summary>Node type of a routine body with its header.</summary>
  V210_ROUTINE = 'defProc';
  /// <summary>Node type of an anonymous method.</summary>
  V210_LAMBDA = 'lambda';
  /// <summary>Field name: left operand.</summary>
  V210_F_LHS = 'lhs';
  /// <summary>Field name: right operand.</summary>
  V210_F_RHS = 'rhs';
  /// <summary>Field name: what a call or subscript applies to.</summary>
  V210_F_ENTITY = 'entity';
  /// <summary>Field name: condition of if / while / repeat.</summary>
  V210_F_CONDITION = 'condition';
  /// <summary>Field name: body of a routine or loop.</summary>
  V210_F_BODY = 'body';
  /// <summary>Severity name.</summary>
  V210_WARNING = 'warning';
  /// <summary>Severity name.</summary>
  V210_HINT = 'hint';
  /// <summary>Catalogue category.</summary>
  V210_BUG = 'bug-patterns';

type
  /// <summary>How a routine takes one argument, as its stored signature says.</summary>
  TV210ParamMode = (pmUnknown, pmValue, pmConst, pmByRef);

  /// <summary>One parsed unit with the index answers the 2.1 rules ask for.</summary>
  /// <remarks>
  /// Create once per file and free it; the tree stays owned by the parse cache. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V210.Ast.pas) ?, declaration (DRagLint.V210.DroppedFresh.pas) ?, DRagLint.V210.Ast.V210Implementation (DRagLint.V210.Ast.pas), DRagLint.V210.Ast.V210Run (DRagLint.V210.Ast.pas), DRagLint.V300.StyleCode.TV300StyleCodeRules.StatementsOf (DRagLint.V300.StyleCode.pas) (+69 more)</para>
  /// <para>Used in units: DRagLint.V210.Ast, DRagLint.V210.DroppedFresh, DRagLint.V210.EvalOrder, DRagLint.V210.HResult, DRagLint.V210.LastError, DRagLint.V210.NotImplemented, DRagLint.V210.RegexInLoop, DRagLint.V210.RootDelete, DRagLint.V300.StyleCode, DRagLint.V311.CallFacts, DRagLint.V311.FileAndRegistry, DRagLint.V311.ProcessHandles, DRagLint.V311.ResultTests, DRagLint.V312.TypedSql</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210Unit = class
  strict private
    type
      TSpan = record
        Id: Int64;
        LineFrom: Integer;
        LineTo: Integer;
      end;
    var
      FCtx: TV151FileCtx;
      FSrc: TBytes;
      FRoot: TTSNode;
      FEdges: TDictionary<string, Int64>;
      FSymbols: TDictionary<Int64, TSymbol>;
      FFacts: TDictionary<Int64, TSymbolFacts>;
      FSpans: TList<TSpan>;
      FLocals: TDictionary<string, string>;
      FAround: TDictionary<Integer, TArray<TSpan>>; // per line, filled on demand
      FIndexLoaded: Boolean;
    procedure LoadEdges;
    procedure LoadSymbols;
    procedure LoadIndex;
    function SpansAround(ALine: Integer): TArray<TSpan>;
  public
    /// <summary>Wraps the parsed file of ACtx; reads the index only when first asked.</summary>
    /// <param name="ACtx">The file being linted; Store may be nil (every index question then answers "unknown").</param>
    /// <param name="ASrc">UTF-8 bytes the tree was parsed from.</param>
    /// <param name="ARoot">Root node of the tree.</param>
    constructor Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode);
    /// <summary>Frees the lookups.</summary>
    destructor Destroy; override;
    /// <summary>Source text of a node, '' for a null node.</summary>
    /// <param name="ANode">Any node of this unit.</param>
    /// <returns>The text as written.</returns>
    function Text(const ANode: TTSNode): string;
    /// <summary>Lower-case source text of a node.</summary>
    /// <param name="ANode">Any node of this unit.</param>
    /// <returns>The text, lower case.</returns>
    function Low(const ANode: TTSNode): string;
    /// <summary>Lower-case name when the node (parentheses removed) is a plain identifier.</summary>
    /// <param name="ANode">Any node of this unit.</param>
    /// <returns>The name, or '' for every other expression.</returns>
    function Name(const ANode: TTSNode): string;
    /// <summary>The one certain routine an identifier calls or reads through.</summary>
    /// <param name="AIdent">The identifier that names the routine or property.</param>
    /// <param name="ASymbol">The target; Default when the result is False.</param>
    /// <returns>False without an index, without a certain edge, or with more than one target.</returns>
    function Target(const AIdent: TTSNode; out ASymbol: TSymbol): Boolean;
    /// <summary>Stored facts of a routine (effects, ownership of the result).</summary>
    /// <param name="ASymbolId">Symbol id in the project index.</param>
    /// <returns>The facts; Present is False when none are stored.</returns>
    function Facts(ASymbolId: Int64): TSymbolFacts;
    /// <summary>Declared type of a local variable or parameter visible at a node.</summary>
    /// <param name="AName">The variable's name, any case.</param>
    /// <param name="AAt">The place of use.</param>
    /// <returns>Lower-case type text without blanks; '' when the name is no local or parameter there.</returns>
    function LocalType(const AName: string; const AAt: TTSNode): string;
    /// <summary>Builds a finding that covers one node.</summary>
    /// <param name="ARule">Rule id.</param>
    /// <param name="ASeverity">Severity name.</param>
    /// <param name="AMessage">Message text.</param>
    /// <param name="ANode">The node to underline.</param>
    /// <returns>The finding.</returns>
    function Finding(const ARule, ASeverity, AMessage: string; const ANode: TTSNode): TLintFinding;
    /// <summary>The tree's root node.</summary>
    property Root: TTSNode read FRoot;
    /// <summary>The context the unit was created with.</summary>
    property Ctx: TV151FileCtx read FCtx;
  end;

  /// <summary>One rule's scan over a parsed unit.</summary>
  /// <param name="AUnit">The unit; owned by the caller.</param>
  /// <param name="AOut">Findings are appended here.</param>
  TV210Scan = reference to procedure(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);

/// <summary>Removes parentheses around an expression.</summary>
/// <param name="ANode">Any node.</param>
/// <returns>The inner expression.</returns>
function V210Unwrap(const ANode: TTSNode): TTSNode;
/// <summary>The identifier naming what an expression calls or reads: F, X.F, F(..), X.F(..).</summary>
/// <param name="ANode">Any expression.</param>
/// <returns>The identifier, or a null node.</returns>
function V210Leaf(const ANode: TTSNode): TTSNode;
/// <summary>The arguments of a call or subscript.</summary>
/// <param name="ANode">An exprCall / exprSubscript node.</param>
/// <returns>The argument nodes, comments removed; nil when there are none.</returns>
function V210Args(const ANode: TTSNode): TArray<TTSNode>;
/// <summary>The meaningful children of a node: no comments and no keyword tokens.</summary>
/// <param name="ANode">Any node.</param>
/// <returns>The child nodes in source order.</returns>
function V210Children(const ANode: TTSNode): TArray<TTSNode>;
/// <summary>True when two nodes cover the same bytes with the same type.</summary>
/// <param name="ALeft">One node.</param>
/// <param name="ARight">The other node.</param>
/// <returns>False when either is null.</returns>
function V210Same(const ALeft, ARight: TTSNode): Boolean;
/// <summary>The nearest routine or anonymous method around a node.</summary>
/// <param name="ANode">Any node.</param>
/// <returns>The defProc / lambda node, or a null node at unit level.</returns>
function V210Routine(const ANode: TTSNode): TTSNode;
/// <summary>Appends every node of one type at or below a node, in source order.</summary>
/// <param name="ANode">Where to start.</param>
/// <param name="AType">Node type wanted.</param>
/// <param name="AOut">Receives the nodes.</param>
procedure V210Collect(const ANode: TTSNode; const AType: string; const AOut: TList<TTSNode>);
/// <summary>How a stored signature takes the argument at a position.</summary>
/// <param name="ASignature">Signature text as the index stores it, `(var A, B: T; C: T): R`.</param>
/// <param name="AOrdinal">0-based argument position.</param>
/// <returns>pmUnknown when the signature has no such parameter.</returns>
function V210ParamMode(const ASignature: string; AOrdinal: Integer): TV210ParamMode;
/// <summary>Result type in a stored signature.</summary>
/// <param name="ASignature">Signature text as the index stores it.</param>
/// <returns>Lower-case type name without blanks; '' for a procedure.</returns>
function V210ReturnType(const ASignature: string): string;
/// <summary>The implementation of a routine of the project, wherever its file is.</summary>
/// <param name="AUnit">The unit being linted; its store names the file.</param>
/// <param name="ARoutine">The routine, from the project index.</param>
/// <param name="AFile">The parsed file of the routine; the caller frees it. nil when the result is a null node. Only its text
/// functions may be used: its index answers belong to the linted file.</param>
/// <returns>The defProc node; a null node when the file cannot be read or the routine has no body.</returns>
function V210Implementation(const AUnit: TV210Unit; const ARoutine: TSymbol; out AFile: TV210Unit): TTSNode;
/// <summary>Runs one rule's scan when the rule is on and the file holds one of its words.</summary>
/// <param name="ACtx">The file being linted.</param>
/// <param name="ARule">Rule id; the scan is skipped when the run does not want it.</param>
/// <param name="ANeedles">Lower-case words; the scan is skipped when the source holds none. Empty = always run.</param>
/// <param name="AScan">The scan.</param>
/// <returns>The findings; nil when skipped.</returns>
function V210Run(const ACtx: TV151FileCtx; const ARule: string; const ANeedles: array of string; const AScan: TV210Scan): TArray<TLintFinding>;

implementation

uses
  System.StrUtils
  , FireDAC.Stan.Param // dl:unit FireDAC.Stan.Param accepted -- TFDParam.AsLargeInt is inline: dcc expands it only with the declaring unit in uses (H2443)
  , FireDAC.Comp.Client
  , DRagLint.Storage.SQLite
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  ;

const
  N_PARENS = 'exprParens';
  N_SUBSCRIPT = 'exprSubscript';
  N_COMMENT = 'comment';
  KEYWORD_MARK = 'k';
  VALUE_TOKENS: array[0..2] of string = ('kNil', 'kTrue', 'kFalse');
  F_ARGS = 'args';
  KEY_SEP = ':';
  NO_TARGET = 0;
  MODE_VAR = 'var ';
  MODE_OUT = 'out ';
  MODE_CONST = 'const ';
  PARAM_FILE = 'f';
  SQL_EDGES = 'SELECT r.start_line, r.start_col, e.target_symbol_id FROM refs r JOIN call_edges e ON e.ref_id = r.id ' +
    'WHERE r.file_id = :f AND e.confidence = ''certain'' AND ';

function V210Unwrap(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.IsNull) and (Result.NodeType = N_PARENS) and (Result.NamedChildCount = 1) do
    Result:= Result.NamedChild(0);
end;

function V210Leaf(const ANode: TTSNode): TTSNode;
begin
  Result:= V210Unwrap(ANode);
  if Result.IsNull or (Result.NodeType = V210_IDENT) then Exit;
  if Result.NodeType = V210_DOT then
    Exit(V210Leaf(Result.ChildByField(V210_F_RHS)));
  if Result.NodeType = V210_CALL then
    Exit(V210Leaf(Result.ChildByField(V210_F_ENTITY)));
  Result:= Default(TTSNode);
end;

{ True for a comment and for a keyword token (kThen, kEnd); nil, True and False are values. }
function IsToken(const AType: string): Boolean;
begin
  if MatchStr(AType, VALUE_TOKENS) then Exit(False);
  var LIsKeyword: Boolean:= (Length(AType) > 1) and (AType[1] = KEYWORD_MARK) and CharInSet(AType[2], ['A'..'Z']);
  Result:= LIsKeyword or (AType = N_COMMENT);
end;

function V210Children(const ANode: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  if ANode.IsNull then Exit;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    if not IsToken(LChild.NodeType) then Result:= Result + [LChild];
  end;
end;

function V210Args(const ANode: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  if ANode.IsNull or not MatchStr(ANode.NodeType, [V210_CALL, N_SUBSCRIPT]) then Exit;
  Result:= V210Children(ANode.ChildByField(F_ARGS));
end;

function V210Same(const ALeft, ARight: TTSNode): Boolean;
begin
  Result:= (not ALeft.IsNull) and (not ARight.IsNull) and (ALeft.StartByte = ARight.StartByte) and
    (ALeft.EndByte = ARight.EndByte) and (ALeft.NodeType = ARight.NodeType);
end;

function V210Routine(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode.Parent;
  while (not Result.IsNull) and (Result.NodeType <> V210_ROUTINE) and (Result.NodeType <> V210_LAMBDA) do
    Result:= Result.Parent;
end;

procedure V210Collect(const ANode: TTSNode; const AType: string; const AOut: TList<TTSNode>);
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = AType then AOut.Add(ANode);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do V210Collect(ANode.NamedChild(I), AType, AOut);
end;

{ The parameter groups of `(A, B: T; var C: T): R`, split at the `;` of the outermost list. }
function ParamGroups(const ASignature: string): TArray<string>;
begin
  Result:= nil;
  var LText: string:= TrimLeft(ASignature);
  if not LText.StartsWith('(') then Exit;
  var LDepth: Integer:= 0;
  var LStart: Integer:= 2;
  for var I: Integer:= 2 to Length(LText) do
  begin
    var LChar: Char:= LText[I];
    if CharInSet(LChar, ['(', '[', '<']) then Inc(LDepth)
    else if (LDepth > 0) and CharInSet(LChar, [')', ']', '>']) then Dec(LDepth)
    else if (LDepth = 0) and CharInSet(LChar, [';', ')']) then
    begin
      Result:= Result + [Trim(Copy(LText, LStart, I - LStart))];
      LStart:= I + 1;
      if LChar = ')' then Exit;
    end;
  end;
end;

function V210ParamMode(const ASignature: string; AOrdinal: Integer): TV210ParamMode;
begin
  Result:= pmUnknown;
  var LIndex: Integer:= 0;
  for var LGroup: string in ParamGroups(ASignature) do
  begin
    var LColon: Integer:= Pos(':', LGroup);
    var LNames: string:= if LColon > 0 then Copy(LGroup, 1, LColon - 1) else LGroup;
    Inc(LIndex, Length(LNames.Split([','])));
    if AOrdinal >= LIndex then Continue;
    if StartsText(MODE_VAR, LGroup) or StartsText(MODE_OUT, LGroup) then Exit(pmByRef);
    if StartsText(MODE_CONST, LGroup) then Exit(pmConst);
    Exit(pmValue);
  end;
end;

function V210ReturnType(const ASignature: string): string;
begin
  var LText: string:= Trim(ASignature);
  if LText.EndsWith(';') then LText:= Trim(Copy(LText, 1, Length(LText) - 1));
  var LCut: Integer:= LastDelimiter(':)', LText);
  if (LCut = 0) or (LText[LCut] <> ':') then Exit('');
  Result:= LowerCase(Trim(Copy(LText, LCut + 1, MaxInt)));
end;

function V210Implementation(const AUnit: TV210Unit; const ARoutine: TSymbol; out AFile: TV210Unit): TTSNode;
begin
  Result:= Default(TTSNode);
  AFile:= nil;
  if (AUnit.Ctx.Store = nil) or (ARoutine.ImplStartLine <= 0) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(AUnit.Ctx.Store.GetFilePath(ARoutine.FileId));
  if LParsed.Tree = nil then Exit;
  var LRoutines: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(LParsed.Tree.RootNode, V210_ROUTINE, LRoutines);
    for var LRoutine: TTSNode in LRoutines do
      if Integer(LRoutine.StartPoint.Row) + 1 = ARoutine.ImplStartLine then Result:= LRoutine;
  finally
    LRoutines.Free;
  end;
  if not Result.IsNull then AFile:= TV210Unit.Create(AUnit.Ctx, LParsed.Src, LParsed.Tree.RootNode);
end;

function V210Run(const ACtx: TV151FileCtx; const ARule: string; const ANeedles: array of string; const AScan: TV210Scan): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ((SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule)) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LFound: Boolean:= Length(ANeedles) = 0;
  if not LFound then
  begin
    var LText: string:= LowerCase(TEncoding.UTF8.GetString(LParsed.Src));
    for var LNeedle: string in ANeedles do
      LFound:= LFound or ContainsStr(LText, LNeedle);
  end;
  if not LFound then Exit;
  var LUnit: TV210Unit:= TV210Unit.Create(ACtx, LParsed.Src, LParsed.Tree.RootNode);
  try
    var LOut: TList<TLintFinding>:= TList<TLintFinding>.Create;
    try
      AScan(LUnit, LOut);
      Result:= LOut.ToArray;
    finally
      LOut.Free;
    end;
  finally
    LUnit.Free;
  end;
end;

{ ---------- TV210Unit ---------- }

constructor TV210Unit.Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode);
begin
  inherited Create;
  FCtx:= ACtx;
  FSrc:= ASrc;
  FRoot:= ARoot;
  FEdges:= TDictionary<string, Int64>.Create;
  FSymbols:= TDictionary<Int64, TSymbol>.Create;
  FFacts:= TDictionary<Int64, TSymbolFacts>.Create;
  FSpans:= TList<TSpan>.Create;
  FLocals:= TDictionary<string, string>.Create;
  FAround:= TDictionary<Integer, TArray<TSpan>>.Create;
end;

destructor TV210Unit.Destroy;
begin
  FAround.Free;
  FLocals.Free;
  FSpans.Free;
  FFacts.Free;
  FSymbols.Free;
  FEdges.Free;
  inherited Destroy;
end;

function TV210Unit.Text(const ANode: TTSNode): string;
begin
  Result:= if ANode.IsNull then '' else CmpText(FSrc, ANode);
end;

function TV210Unit.Low(const ANode: TTSNode): string;
begin
  Result:= LowerCase(Text(ANode));
end;

function TV210Unit.Name(const ANode: TTSNode): string;
begin
  var LNode: TTSNode:= V210Unwrap(ANode);
  Result:= if (not LNode.IsNull) and (LNode.NodeType = V210_IDENT) then Low(LNode) else '';
end;

procedure TV210Unit.LoadEdges;
begin
  if FCtx.Store is not TSQLiteSymbolStore then Exit;
  var LStore: TSQLiteSymbolStore:= TSQLiteSymbolStore(FCtx.Store);
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= LStore.GetConnection;
    LQuery.SQL.Text:= SQL_EDGES + CallsOnlyEdgeSql('e', LStore.HasCallEdgeKind);
    LQuery.ParamByName(PARAM_FILE).AsLargeInt:= FCtx.FileId;
    LQuery.Open;
    while not LQuery.Eof do
    begin
      var LKey: string:= LQuery.Fields[0].AsString + KEY_SEP + LQuery.Fields[1].AsString;
      var LTarget: Int64:= LQuery.Fields[2].AsLargeInt;
      var LOld: Int64;
      { two different targets at one place: not certain }
      if FEdges.TryGetValue(LKey, LOld) and (LOld <> LTarget) then LTarget:= NO_TARGET;
      FEdges.AddOrSetValue(LKey, LTarget);
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
end;

procedure TV210Unit.LoadSymbols;
begin
  for var LSym: TSymbol in FCtx.Store.FindSymbolsByFile(FCtx.Path) do
    case LSym.Kind of
      skProcedure, skFunction, skMethod, skConstructor, skDestructor:
        begin
          var LSpan: TSpan;
          LSpan.Id:= LSym.Id;
          LSpan.LineFrom:= if LSym.ImplStartLine > 0 then LSym.ImplStartLine else LSym.StartLine;
          LSpan.LineTo:= if LSym.ImplEndLine > 0 then LSym.ImplEndLine else LSym.EndLine;
          FSpans.Add(LSpan);
        end;
      skLocalVar, skParam:
        FLocals.AddOrSetValue(IntToStr(LSym.ParentId) + KEY_SEP + LowerCase(LSym.Name),
          LowerCase(StringReplace(LSym.Signature, ' ', '', [rfReplaceAll])));
    end;
end;

procedure TV210Unit.LoadIndex;
begin
  if FIndexLoaded then Exit;
  FIndexLoaded:= True;
  if (FCtx.Store = nil) or (FCtx.FileId <= 0) then Exit;
  LoadEdges;
  LoadSymbols;
end;

function TV210Unit.Target(const AIdent: TTSNode; out ASymbol: TSymbol): Boolean;
begin
  ASymbol:= Default(TSymbol);
  if AIdent.IsNull then Exit(False);
  LoadIndex;
  var LId: Int64;
  if not FEdges.TryGetValue(IntToStr(Integer(AIdent.StartPoint.Row) + 1) + KEY_SEP +
    IntToStr(Integer(AIdent.StartPoint.Column) + 1), LId) or (LId = NO_TARGET) then Exit(False);
  if not FSymbols.TryGetValue(LId, ASymbol) then
  begin
    ASymbol:= FCtx.Store.GetSymbolById(LId);
    FSymbols.Add(LId, ASymbol);
  end;
  Result:= ASymbol.Id = LId;
end;

function TV210Unit.Facts(ASymbolId: Int64): TSymbolFacts;
begin
  if FFacts.TryGetValue(ASymbolId, Result) then Exit;
  Result:= FCtx.Store.GetSymbolFacts(ASymbolId);
  FFacts.Add(ASymbolId, Result);
end;

{ The routines a line lies in, innermost first. }
function TV210Unit.SpansAround(ALine: Integer): TArray<TSpan>;
begin
  Result:= nil;
  for var LSpan: TSpan in FSpans do
  begin
    if (ALine < LSpan.LineFrom) or (ALine > LSpan.LineTo) then Continue;
    var LAt: Integer:= 0;
    while (LAt < Length(Result)) and (Result[LAt].LineTo - Result[LAt].LineFrom <= LSpan.LineTo - LSpan.LineFrom) do Inc(LAt);
    Insert(LSpan, Result, LAt);
  end;
end;

function TV210Unit.LocalType(const AName: string; const AAt: TTSNode): string;
begin
  Result:= '';
  LoadIndex;
  var LLine: Integer:= Integer(AAt.StartPoint.Row) + 1;
  var LAround: TArray<TSpan>;
  if not FAround.TryGetValue(LLine, LAround) then
  begin
    LAround:= SpansAround(LLine);
    FAround.Add(LLine, LAround);
  end;
  { the innermost routine that declares the name }
  for var LSpan: TSpan in LAround do
    if FLocals.TryGetValue(IntToStr(LSpan.Id) + KEY_SEP + LowerCase(AName), Result) then Exit;
end;

function TV210Unit.Finding(const ARule, ASeverity, AMessage: string; const ANode: TTSNode): TLintFinding;
begin
  Result:= CmpFinding(FCtx.Path, ARule, ASeverity, AMessage, ANode, ANode);
end;

end.
