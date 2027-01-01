unit DRagLint.Diagnostics.ExprChecks;

{ Clippy-parity wave (plan 2026-10-27-clippy-rules-plan.md), lane L6.
  Pure AST rules, except double-dictionary-lookup: it asks the type oracle (index
  fact F1, then the ancestry, through ALibStore) whether the receiver is another
  class. With no store the rules answer from the tree alone.
  Rules:
    bad-bit-mask            : (X and M) = V with V holding a bit outside M (never true),
                              (X or M) = V with M holding a bit outside V (never true);
                              both literals, either side of the comparison, = and <>.
    invalid-regex-literal   : TRegEx.Create / IsMatch / Match / Matches / Replace / Split
                              given a PURE string-literal pattern that System.RegularExpressions
                              refuses to compile (checked by compiling it).
    regex-class-suspicious-range : a character class range [A-z], [a-Z], [0-z] (mixed kinds) or [+-.] (punctuation to
                              punctuation) in a pure string-literal pattern of the same calls; it silently takes
                              the punctuation between the endpoints. [!-~], escaped endpoints and a leading or
                              trailing - are not ranges.
    epsilon-too-small       : Abs(A - B) < E (or <=, or the mirrored > / >=) where E is MinDouble, MinSingle,
                              MinExtended or a literal at or below 1E-300: the difference is never that small.
    double-dictionary-lookup: if D.ContainsKey(K) [and ...] then ... D[K] / D.Items[K] read ...
                              -- two hash lookups, TryGetValue does one. Only reads count;
                              key expressions containing a call are skipped.
    case-same-branches      : two arms of one case statement with the same non-empty body
                              (whitespace-insensitive); reported on the later arm.
    misleading-indentation  : if / while / for / foreach / with whose body is ONE simple
                              statement, followed by a statement on its own line indented
                              deeper than the construct: it reads as guarded but is not.
                              Indentation is compared tabs-vs-tabs or spaces-vs-spaces; MIXED indentation is skipped. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Config
  ;

type
  /// <summary>Checker for the bad-bit-mask, invalid-regex-literal, double-dictionary-lookup, case-same-branches and misleading-indentation rules.</summary>
  /// <remarks>
  /// Stateless; thread-safe. Called from DoLint and DoLintAll behind
  /// LintRuleWants(rule, LINT_GATE_EXPR). Parses through TAstParseCache, so the
  /// preprocessed (dead-branch-blanked) text is what is analysed.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TExprChecker = class
  public
    /// <summary>Runs the ExprChecks rules against one source file.</summary>
    /// <param name="AFile">Absolute path to the .pas/.inc source file.</param>
    /// <param name="ACfg">Effective lint configuration (unused by these rules; no thresholds).</param>
    /// <param name="AStore">Optional symbol store; nil when the run has no index. Not consulted.</param>
    /// <param name="AFileId">File id within AStore (ignored when AStore is nil).</param>
    /// <param name="ALibStore"><!-- drag-lint:auto type -->const ISymbolStore = nil</param>
    /// <returns>One finding per violation; empty when clean or unparsable. The CLI filters by --rule.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: ArgsKey, BitMaskPieces, CharInSet, CheckBitMask, CheckCase, CheckDoubleLookup, CheckEpsilon, CheckIndent, CheckRegex, CheckSameValueEpsilon (+31 more)</para>
    /// <para>Returns: nil; Findings.ToArray</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ExprChecks.TExprChecker.Check.Visit"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ACfg: TLintConfig;
      const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore = nil): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Analysis.Cfg,
  DRagLint.Core.Encoding,
  System.SysUtils
  , System.StrUtils
  , System.Classes
  , System.Generics.Collections
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.QueryRules { ITypeOracle -- the index's static types (1.45 lj) }
  ;

const
  SIMPLE_BODY_BLOCKERS = 'block;if;ifElse;while;for;foreach;with;repeat;case;try;';
  BYTE_LF              = 10;
  BYTE_SPACE           = 32;
  BYTE_TAB             = 9;
  FOLLOW_STATEMENTS    = 'assignment;statement;if;ifElse;while;for;foreach;repeat;case;try;with;raise;block;';

function NodeText(const N: TTSNode; const ASrc: TBytes): string;
var
  S, E: Integer;
begin
  Result:= '';
  if N.IsNull then Exit;
  S:= Integer(N.StartByte);
  E:= Integer(N.EndByte);
  if (E <= S) or (S < 0) or (E > Length(ASrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(ASrc, S, E - S);
end;

{ Collapse every whitespace run to one blank and trim. }
function Squash(const S: string): string;
var
  I: Integer;
  B: TStringBuilder;
  InBlank: Boolean;
begin
  B:= TStringBuilder.Create;
  try
    InBlank:= True;
    for I:= 1 to Length(S) do
      if CharInSet(S[I], [' ', #9, #10, #13]) then
      begin
        if not InBlank then B.Append(' ');
        InBlank:= True;
      end
      else
      begin
        B.Append(S[I]);
        InBlank:= False;
      end;
    Result:= Trim(B.ToString);
  finally
    B.Free;
  end;
end;

{ First named child that is not a comment; a null node when there is none. }
function FirstReal(const N: TTSNode): TTSNode;
var
  I: Integer;
begin
  Result:= Default(TTSNode);
  for I:= 0 to N.NamedChildCount - 1 do
    if N.NamedChild(I).NodeType <> 'comment' then
      Exit(N.NamedChild(I));
end;

{ Strips redundant parentheses: (((E))) -> E. }
function Unparen(const N: TTSNode): TTSNode;
begin
  Result:= N;
  while (not Result.IsNull) and (Result.NodeType = 'exprParens') and (Result.NamedChildCount >= 1) do
    Result:= FirstReal(Result);
end;

{ Integer value of a literalNumber (decimal, $hex, %binary). False when it is not a plain integer. }
function LiteralValue(const N: TTSNode; const ASrc: TBytes; out AValue: Int64): Boolean;
var
  T: string;
begin
  Result:= False;
  AValue:= 0;
  if N.IsNull or (N.NodeType <> 'literalNumber') then Exit;
  T:= Trim(NodeText(N, ASrc));
  if T = '' then Exit;
  Result:= if T[1] = '%' then TryStrToInt64('0b' + Copy(T, 2, MaxInt), AValue) else TryStrToInt64(T, AValue);
  if (not Result) and (T[1] = '%') then
  begin
    // TryStrToInt64 has no 0b prefix on every RTL; parse by hand.
    var I: Integer;
    AValue:= 0;
    Result:= Length(T) > 1;
    for I:= 2 to Length(T) do
      if CharInSet(T[I], ['0', '1']) then AValue:= AValue * 2 + (Ord(T[I]) - Ord('0'))
      else Result:= False;
  end;
end;

{ Decodes a Pascal string literal that is ONE quoted run ('..' with '' escapes).
  False for #nn pieces, concatenations or anything else that is not a pure literal. }
function PureStringLiteral(const N: TTSNode; const ASrc: TBytes; out AText: string): Boolean;
var
  T: string;
  I: Integer;
  B: TStringBuilder;
begin
  Result:= False;
  AText:= '';
  if N.IsNull or (N.NodeType <> 'literalString') then Exit;
  T:= Trim(NodeText(N, ASrc));
  if (Length(T) < 2) or (T[1] <> '''') or (T[Length(T)] <> '''') then Exit;
  B:= TStringBuilder.Create;
  try
    I:= 2;
    while I < Length(T) do
    begin
      if T[I] = '''' then
      begin
        if (I + 1 < Length(T)) and (T[I + 1] = '''') then
        begin
          B.Append('''');
          Inc(I, 2);
          Continue;
        end;
        Exit;
      end;
      B.Append(T[I]);
      Inc(I);
    end;
    AText:= B.ToString;
    Result:= True;
  finally
    B.Free;
  end;
end;

{ Text between the outer brackets/parens of an exprArgs node, squashed and lower-cased. '' when absent. }
function ArgsKey(const AArgs: TTSNode; const ASrc: TBytes): string;
begin
  Result:= Squash(NodeText(AArgs, ASrc));
  if (Length(Result) >= 2) and CharInSet(Result[1], ['(', '[']) then
    Result:= Trim(Copy(Result, 2, Length(Result) - 2));
  Result:= LowerCase(Result);
end;

{ Indentation of the line holding AByte: the blank count, with AKind = space or tab. -1 when AByte is
  not the first non-blank on its line, or the run MIXES tabs and spaces. }
function LeadingIndent(const ASrc: TBytes; AByte: Integer; out AKind: Char): Integer;
var
  LineStart, P: Integer;
begin
  LineStart:= AByte;
  while (LineStart > 0) and (ASrc[LineStart - 1] <> BYTE_LF) do Dec(LineStart);
  Result:= 0;
  AKind:= ' ';
  P:= LineStart;
  while (P < AByte) and (Result >= 0) do
  begin
    if (ASrc[P] <> BYTE_SPACE) and (ASrc[P] <> BYTE_TAB) then Result:= -1
    else
    begin
      if Result = 0 then AKind:= Chr(ASrc[P]);
      if Chr(ASrc[P]) = AKind then Inc(Result) else Result:= -1;
    end;
    Inc(P);
  end;
end;

{ True when the indents are comparable (same kind, or one is empty) and AInner is deeper than AOuter. }
function IndentDeeper(AOuter: Integer; AOuterKind: Char; AInner: Integer; AInnerKind: Char): Boolean;
begin
  { 2.8 PREC28-B: one space is a slip of the hand, nobody reads it as a level }
  Result:= (AOuter >= 0) and (AInner > AOuter + (if AInnerKind = ' ' then 1 else 0))
    and ((AOuterKind = AInnerKind) or (AOuter = 0));
end;

{ Operands of a constant bit-mask comparison: ((X and|or Mask) =|<> V) with both literals. }
function BitMaskPieces(const N: TTSNode; const ASrc: TBytes; out AV, AM: Int64; out AIsAnd: Boolean): Boolean;
var
  Op, L, R, Inner, Inside, A, B: TTSNode;
  OpTxt: string;
begin
  Result:= False;
  AV:= 0;
  AM:= 0;
  AIsAnd:= False;
  Op:= N.ChildByField('operator');
  OpTxt:= Trim(NodeText(Op, ASrc));
  L:= Unparen(N.ChildByField('lhs'));
  R:= Unparen(N.ChildByField('rhs'));
  if (not Op.IsNull) and ((OpTxt = '=') or (OpTxt = '<>')) and (not L.IsNull) and (not R.IsNull) then
  begin
    if L.NodeType = 'literalNumber' then
    begin
      Inner:= R;
      Inside:= L;
    end
    else
    begin
      Inner:= L;
      Inside:= R;
    end;
    Op:= Inner.ChildByField('operator');
    if (Inner.NodeType = 'exprBinary') and LiteralValue(Inside, ASrc, AV) and (not Op.IsNull) then
    begin
      OpTxt:= LowerCase(Trim(NodeText(Op, ASrc)));
      A:= Unparen(Inner.ChildByField('lhs'));
      B:= Unparen(Inner.ChildByField('rhs'));
      AIsAnd:= OpTxt = 'and';
      Result:= ((OpTxt = 'and') or (OpTxt = 'or'))
        and (LiteralValue(A, ASrc, AM) or LiteralValue(B, ASrc, AM));
    end;
  end;
end;

const
  KIND_NONE  = 0;
  KIND_DIGIT = 1;
  KIND_UPPER = 2;
  KIND_LOWER = 3;
  KIND_PUNCT = 4;

{ Kind of a plain range endpoint: digit, upper, lower, punctuation, or none. }
function RangeEndKind(C: Char): Integer;
begin
  Result:= KIND_NONE;
  if CharInSet(C, ['0'..'9']) then Result:= KIND_DIGIT
  else if CharInSet(C, ['A'..'Z']) then Result:= KIND_UPPER
  else if CharInSet(C, ['a'..'z']) then Result:= KIND_LOWER
  else if CharInSet(C, [#33..#126]) then Result:= KIND_PUNCT;
end;

{ True when a character-class range lo-hi spans characters the author did not mean: endpoints of
  two different kinds (letter case, digit to letter), or punctuation to punctuation (not !-~). }
function RangeIsSuspicious(ALo, AHi: Char): Boolean;
var
  KLo, KHi: Integer;
begin
  KLo:= RangeEndKind(ALo);
  KHi:= RangeEndKind(AHi);
  if (KLo = KIND_NONE) or (KHi = KIND_NONE) then Exit(False);
  if (KLo = KIND_PUNCT) and (KHi = KIND_PUNCT) then Exit(not ((ALo = '!') and (AHi = '~')));
  Result:= KLo <> KHi;
end;

{ True when a regular-expression pattern holds a character class with a suspicious range. }
function RegexHasSuspiciousRange(const APat: string): Boolean;
var
  I, N: Integer;
  Lo: Char;
  LoOk: Boolean;
begin
  Result:= False;
  N:= Length(APat);
  I:= 1;
  while I <= N do
  begin
    if APat[I] = '\' then Inc(I, 2)
    else if APat[I] <> '[' then Inc(I)
    else
    begin
      Inc(I);
      if (I <= N) and (APat[I] = '^') then Inc(I);
      if (I <= N) and (APat[I] = ']') then Inc(I);
      LoOk:= False;
      Lo:= #0;
      while (I <= N) and (APat[I] <> ']') do
      begin
        if APat[I] = '\' then
        begin
          LoOk:= False;
          Inc(I, 2);
        end
        else if (APat[I] = '[') and (I < N) and (APat[I + 1] = ':') then
        begin
          LoOk:= False;
          I:= PosEx(':]', APat, I + 2);
          if I = 0 then Exit;
          Inc(I, 2);
        end
        else if LoOk and (APat[I] = '-') and (I < N) and (not CharInSet(APat[I + 1], [']', '\', '['])) then
        begin
          if RangeIsSuspicious(Lo, APat[I + 1]) then Exit(True);
          LoOk:= False;
          Inc(I, 2);
        end
        else
        begin
          Lo:= APat[I];
          LoOk:= True;
          Inc(I);
        end;
      end;
      Inc(I);
    end;
  end;
end;

{ True when N is MinDouble / MinSingle / MinExtended or a number literal in (0, 1E-300]. }
function IsTinyEpsilon(const N: TTSNode; const ASrc: TBytes): Boolean;
var
  T: string;
  V: Extended;
begin
  Result:= False;
  if N.IsNull then Exit;
  T:= Trim(NodeText(N, ASrc));
  if N.NodeType = 'literalNumber' then
  begin
    var FS: TFormatSettings:= TFormatSettings.Invariant;
    Result:= TryStrToFloat(T, V, FS) and (V > 0) and (V <= 1E-300);
  end
  else
    Result:= SameText(T, 'MinDouble') or SameText(T, 'MinSingle') or SameText(T, 'MinExtended')
      or SameText(T, 'System.MinDouble');
end;

{ True when N is Abs(X - Y). }
function IsAbsOfDifference(const N: TTSNode; const ASrc: TBytes): Boolean;
var
  Ent, Args, Arg, Op: TTSNode;
begin
  Result:= False;
  if N.IsNull or (N.NodeType <> 'exprCall') then Exit;
  Ent:= N.ChildByField('entity');
  Args:= N.ChildByField('args');
  if Ent.IsNull or Args.IsNull then Exit;
  if not SameText(Trim(NodeText(Ent, ASrc)), 'Abs') then Exit;
  if Args.NamedChildCount <> 1 then Exit;
  Arg:= Unparen(Args.NamedChild(0));
  if Arg.IsNull or (Arg.NodeType <> 'exprBinary') then Exit;
  Op:= Arg.ChildByField('operator');
  Result:= (not Op.IsNull) and (Trim(NodeText(Op, ASrc)) = '-');
end;
class function TExprChecker.Check(const AFile: string; const ACfg: TLintConfig;  // dl:ok unused-parameter@ae41 -- REVIEWED 2026-10-27: gate-fixed checker signature shared by all LINT_GATE_* checkers; these rules need no config
  const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore): TArray<TLintFinding>;
var
  PF      : TParsedFile;
  Src     : TBytes;
  Findings: TList<TLintFinding>;
  Oracle  : ITypeOracle;
  OldHead : TRegEx;           { misleading-indentation: a block head in a comment }
  HaveOldHead: Boolean;
  OracleTried: Boolean;

  procedure EmitAt(const ANode: TTSNode; const ARuleId, AMessage, ASeverity: string);
  var
    P: TTSPoint;
    F: TLintFinding;
  begin
    P:= ANode.StartPoint;
    F:= Default(TLintFinding);
    F.RuleId   := ARuleId;
    F.Severity := ASeverity;
    F.Message  := AMessage;
    F.FilePath := AFile;
    F.StartLine:= Integer(P.Row) + 1;
    F.StartCol := TAstParseCache.CharCol(F.FilePath, P); { 1.52 BK-COLS2: character column }
    F.EndLine  := Integer(ANode.EndPoint.Row) + 1;
    F.EndCol   := TAstParseCache.CharCol(F.FilePath, ANode.EndPoint); { 1.52 BK-COLS2: character column }
    Findings.Add(F);
  end;

  { ---- bad-bit-mask ---- }
  procedure CheckBitMask(const N: TTSNode);
  var
    V, M: Int64;
    IsAnd, Bad: Boolean;
  begin
    if not BitMaskPieces(N, Src, V, M, IsAnd) then Exit;
    Bad:= if IsAnd then (V and (not M)) <> 0 else (M and (not V)) <> 0;
    if Bad then
      EmitAt(N, 'bad-bit-mask',
        'Bit-mask comparison is constant: the compared value has bits the mask can never produce',
        'warning');
  end;

  { The pattern argument of a TRegEx.Create / IsMatch / Match / Matches / Replace / Split call when it is a
    non-empty pure string literal. }
  function RegexPatternArg(const N: TTSNode; out AArg: TTSNode; out APat: string): Boolean;
  var
    Ent, Args: TTSNode;
    EntTxt: string;
    PatIdx, I, K: Integer;
  begin
    Result:= False;
    AArg:= Default(TTSNode);
    APat:= '';
    Ent:= N.ChildByField('entity');
    Args:= N.ChildByField('args');
    if Ent.IsNull or Args.IsNull then Exit;
    EntTxt:= LowerCase(StringReplace(Squash(NodeText(Ent, Src)), ' ', '', [rfReplaceAll]));
    if EntTxt.EndsWith('tregex.create') then PatIdx:= 0
    else if EntTxt.EndsWith('tregex.ismatch') or EntTxt.EndsWith('tregex.match')
         or EntTxt.EndsWith('tregex.matches') or EntTxt.EndsWith('tregex.replace')
         or EntTxt.EndsWith('tregex.split') then PatIdx:= 1
    else Exit;
    K:= 0;
    AArg:= Default(TTSNode);
    for I:= 0 to Args.NamedChildCount - 1 do
      if Args.NamedChild(I).NodeType <> 'comment' then
      begin
        if K = PatIdx then
        begin
          AArg:= Args.NamedChild(I);
          Break;
        end;
        Inc(K);
      end;
    Result:= PureStringLiteral(AArg, Src, APat) and (APat <> '');
  end;

  { ---- invalid-regex-literal, regex-class-suspicious-range ---- }
  procedure CheckRegex(const N: TTSNode);
  var
    Arg: TTSNode;
    Pat: string;
    Bad: Boolean;
  begin
    if not RegexPatternArg(N, Arg, Pat) then Exit;
    Bad:= False;
    try
      // TRegEx.Create is lazy; the pattern compiles on first use, so force it.
      TRegEx.Create(Pat).IsMatch('');
    except
      on Exception do Bad:= True;
    end;
    if Bad then
      EmitAt(Arg, 'invalid-regex-literal',
        'Regular-expression literal does not compile; the call raises at run time', 'warning');
    if RegexHasSuspiciousRange(Pat) then
      EmitAt(Arg, 'regex-class-suspicious-range',
        'Character-class range spans characters of different kinds (for example [A-z] also matches [ \ ] ^ _ and the backtick); write the ranges apart', 'warning');
  end;

  { ---- epsilon-too-small ---- }
  procedure CheckEpsilon(const N: TTSNode);
  var
    Op, L, R: TTSNode;
    OpTxt: string;
    Hit: Boolean;
  begin
    Op:= N.ChildByField('operator');
    if Op.IsNull then Exit;
    OpTxt:= Trim(NodeText(Op, Src));
    L:= Unparen(N.ChildByField('lhs'));
    R:= Unparen(N.ChildByField('rhs'));
    Hit:= False;
    if (OpTxt = '<') or (OpTxt = '<=') then Hit:= IsAbsOfDifference(L, Src) and IsTinyEpsilon(R, Src)
    else if (OpTxt = '>') or (OpTxt = '>=') then Hit:= IsAbsOfDifference(R, Src) and IsTinyEpsilon(L, Src);
    if Hit then
      EmitAt(N, 'epsilon-too-small',
        'Comparison epsilon is smaller than any real difference, so the test is never true; use a tolerance such as 1E-9 (SameValue)', 'warning');
  end;

  { SameValue(A, B, MinDouble): the limit of the call is as useless as in the comparison. }
  procedure CheckSameValueEpsilon(const N: TTSNode);
  const
    EPSILON_ARG = 2;  { SameValue(A, B, Epsilon) }
  begin
    if not MatchText(Trim(NodeText(N.ChildByField('entity'), Src)), ['SameValue', 'Math.SameValue', 'System.Math.SameValue']) then Exit;
    var LArgs: TTSNode:= N.ChildByField('args');
    if (not LArgs.IsNull) and (LArgs.NamedChildCount = EPSILON_ARG + 1) and IsTinyEpsilon(Unparen(LArgs.NamedChild(EPSILON_ARG)), Src) then
      EmitAt(N, 'epsilon-too-small', 'The limit of SameValue is smaller than any real difference, so only equal values pass; ' +
        'leave it out or use a tolerance such as 1E-9', 'warning');
  end;

  { ---- double-dictionary-lookup ---- }
  { Collect the ContainsKey calls that must hold for ACond to be true (the condition itself,
    or any operand of an `and` chain). }
  procedure CollectContainsKey(const ACond: TTSNode; const AOut: TList<TTSNode>);
  var
    C, Op: TTSNode;
  begin
    C:= Unparen(ACond);
    if C.IsNull then Exit;
    if C.NodeType = 'exprCall' then
      AOut.Add(C)
    else if C.NodeType = 'exprBinary' then
    begin
      Op:= C.ChildByField('operator');
      if (not Op.IsNull) and SameText(Trim(NodeText(Op, Src)), 'and') then
      begin
        CollectContainsKey(C.ChildByField('lhs'), AOut);
        CollectContainsKey(C.ChildByField('rhs'), AOut);
      end;
    end;
  end;

  function ReadsSubscript(const ABody: TTSNode; const ARecv, AKey: string): Boolean;
  var
    I: Integer;
    Ent, Par, Lhs: TTSNode;
    EntTxt: string;
  begin
    Result:= False;
    if ABody.IsNull then Exit;
    if ABody.NodeType = 'exprSubscript' then
    begin
      Ent:= ABody.ChildByField('entity');
      EntTxt:= LowerCase(Squash(NodeText(Ent, Src)));
      if ((EntTxt = ARecv) or (EntTxt = ARecv + '.items')) and (ArgsKey(ABody.ChildByField('args'), Src) = AKey) then
      begin
        Par:= ABody.Parent;
        Lhs:= Default(TTSNode);
        if (not Par.IsNull) and (Par.NodeType = 'assignment') then Lhs:= Par.ChildByField('lhs');
        // a write (the node IS the assignment target) is not a read
        if Lhs.IsNull or (Lhs.StartByte <> ABody.StartByte) or (Lhs.EndByte <> ABody.EndByte) then
          Exit(True);
      end;
    end;
    for I:= 0 to ABody.NamedChildCount - 1 do
      if ReadsSubscript(ABody.NamedChild(I), ARecv, AKey) then Exit(True);
  end;

  procedure CheckDoubleLookup(const N: TTSNode);
  var
    Calls: TList<TTSNode>;
    Call, Ent, Args, ThenN: TTSNode;
    EntTxt, Recv, Key: string;
  begin
    if (Oracle = nil) and not OracleTried then
    begin
      OracleTried:= True;
      Oracle:= CreateStoreTypeOracle(AStore, AFileId, ALibStore);
    end;
    ThenN:= N.ChildByField('then');
    if ThenN.IsNull then Exit;
    Calls:= TList<TTSNode>.Create;
    try
      CollectContainsKey(N.ChildByField('condition'), Calls);
      for var LItem in Calls do
      begin
        Call:= LItem;
        Ent:= Call.ChildByField('entity');
        Args:= Call.ChildByField('args');
        if Ent.IsNull or Args.IsNull then Continue;
        EntTxt:= LowerCase(Squash(NodeText(Ent, Src)));
        if not EntTxt.EndsWith('.containskey') then Continue;
        Recv:= Trim(Copy(EntTxt, 1, Length(EntTxt) - Length('.containskey')));
        Key := ArgsKey(Args, Src);
        if (Recv = '') or (Key = '') or (Key.Contains('(')) or (Key.Contains(',')) then Continue;
        { 1.45 lj (row 10): a receiver the index proves is some other class has no TryGetValue to advise. }
        if ReceiverProvenOtherClass(Oracle, Ent.ChildByField('lhs'), Src, ['TDictionary', 'IDictionary']) then Continue;
        if ReadsSubscript(ThenN, Recv, Key) then
        begin
          EmitAt(N, 'double-dictionary-lookup',
            'ContainsKey followed by an indexed read looks the key up twice; use TryGetValue', 'info');
          Exit;
        end;
      end;
    finally
      Calls.Free;
    end;
  end;

  { ---- case-same-branches ---- }

  { 2.18: True for a body of one simple statement on one or two lines, with or without `begin .. end` around it: the row of a table;
    and for a block that holds comments only. An if, a case or a loop is no row unless it stands on one line. }
  function IsRow(const ABody: TTSNode): Boolean;
  begin
    Result:= False;
    var Block: TTSNode:= if (ABody.NodeType = 'statement') and (ABody.NamedChildCount = 1) then ABody.NamedChild(0) else ABody;
    if Block.NodeType <> 'block' then Exit((Block.EndPoint.Row - Block.StartPoint.Row <= 1) and not SIMPLE_BODY_BLOCKERS.Contains(Block.NodeType + ';'));
    var Only: TTSNode:= Default(TTSNode);
    for var I: Integer:= 0 to Block.NamedChildCount - 1 do
    begin
      var Child: TTSNode:= Block.NamedChild(I);
      if MatchStr(Child.NodeType, ['kBegin', 'kEnd', 'comment']) then Continue;
      if not Only.IsNull then Exit; { a second statement }
      Only:= Child;
    end;
    Result:= Only.IsNull or (Only.StartPoint.Row = Only.EndPoint.Row)
      or ((Only.EndPoint.Row - Only.StartPoint.Row = 1) and not SIMPLE_BODY_BLOCKERS.Contains(Only.NodeType + ';'));
  end;

  { 2.18: 'TOOMANYLISTS' of the label ERR_TOOMANYLISTS, 'Roff' of kiRoff; '' for a short or a compound label. }
  function LabelTail(const AArm: TTSNode): string;
  const
    TELLS_SOMETHING = 4;
  begin
    Result:= Squash(NodeText(AArm.ChildByField('label'), Src)).TrimRight([':', ' ']);
    if not TRegEx.IsMatch(Result, '^\w+$') then Exit('');
    Result:= TRegEx.Replace(Result, '^([a-z]+(?=[A-Z])|[A-Za-z0-9]+_)', '');
    if Length(Result) < TELLS_SOMETHING then Result:= '';
  end;

  { 2.18: True when the row AText is the only one that repeats another while at least three other rows of the case are the same
    statement with a text of their own ('gdfA', 'ndfA', 'odfA') or with the name of their label (ERR_NOLIST: Fail(SNOLIST)): a copy
    that was not changed. }
  function IsOddRowOut(const N: TTSNode; const AText: string): Boolean;
  const
    OTHER_ROWS = 3;
  begin
    var Words: TRegEx:= TRegEx.Create(if AText.Contains('''') then '''[^'']*''' else '\w+');
    var Mask: string:= Words.Replace(AText, '_');
    var Rows: Integer:= 0;
    var Named: Integer:= 0;
    var Texts: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var I: Integer:= 0 to N.NamedChildCount - 1 do
      begin
        if N.NamedChild(I).NodeType <> 'caseCase' then Continue;
        var Row: string:= Squash(NodeText(N.NamedChild(I).ChildByField('body'), Src)).TrimRight([';', ' ']);
        if Words.Replace(Row, '_') <> Mask then Continue;
        Inc(Rows);
        Texts.AddOrSetValue(Row, True);
        var Tail: string:= LabelTail(N.NamedChild(I));
        if (Tail <> '') and ContainsText(Row, Tail) then Inc(Named);
      end;
      Result:= (Rows - Texts.Count = 1) and (Texts.Count > OTHER_ROWS) and (AText.Contains('''') or (Named = Rows - 1));
    finally
      Texts.Free;
    end;
  end;

  procedure CheckCase(const N: TTSNode);
  var
    I: Integer;
    Arm, Body: TTSNode;
    Txt: string;
    Seen: TDictionary<string, Integer>;
    FirstLine: Integer;
    ElseTxt: string;
    InElse: Boolean;
  begin
    { The else part is a run of bare siblings between kElse and kEnd, not a node (Analysis.Cfg). An arm whose body equals
      it is a listed member of an exhaustive enumeration, not a duplicate to merge (FPFIX25-2). }
    ElseTxt:= '';
    InElse:= False;
    for I:= 0 to N.NamedChildCount - 1 do
    begin
      Arm:= N.NamedChild(I);
      if Arm.NodeType = 'kElse' then InElse:= True
      else if InElse and (Arm.NodeType <> 'kEnd') and (Arm.NodeType <> 'comment') then
        ElseTxt:= ElseTxt + ' ' + NodeText(Arm, Src);  // dl:ok concat-in-loop@c0b1 -- REVIEWED 2026-12-23 SELFLZ25: the else part of one case: a handful of short statements, joined once per case
    end;
    ElseTxt:= Squash(ElseTxt);
    while (ElseTxt <> '') and (ElseTxt[Length(ElseTxt)] = ';') do ElseTxt:= Trim(Copy(ElseTxt, 1, Length(ElseTxt) - 1));
    Seen:= TDictionary<string, Integer>.Create;
    try
      for I:= 0 to N.NamedChildCount - 1 do
      begin
        Arm:= N.NamedChild(I);
        if Arm.NodeType <> 'caseCase' then Continue;
        Body:= Arm.ChildByField('body');
        if Body.IsNull then Continue;
        Txt:= Squash(NodeText(Body, Src));
        while (Txt <> '') and (Txt[Length(Txt)] = ';') do Txt:= Trim(Copy(Txt, 1, Length(Txt) - 1));
        if (Txt = '') or (Txt = ElseTxt) then Continue;
        { 2.11: arms of one short statement are the rows of a table; which rows agree says nothing }
        if (Body.StartPoint.Row = Body.EndPoint.Row) and not StartsText('begin', Txt) then Continue;
        { 2.8: branches that do nothing are a list of the known values, and a branch between two directives may be left out }
        if SameText(StringReplace(Txt, ' ', '', [rfReplaceAll]), 'beginend')
          or (OpenDirectives(PF.RawSrc, Integer(N.StartByte), Integer(Arm.StartByte)) > 0) then Continue;
        { 2.18: the same row written with begin .. end, or over two lines }
        if IsRow(Body) and not IsOddRowOut(N, Txt) then Continue;
        { 2.18: two branches that differ in a part this build leaves out (a line of a debug build) are not the same }
        Txt:= Squash(TSourcePage.ByteText(PF.RawSrc, Integer(Body.StartByte), Integer(Body.EndByte) - Integer(Body.StartByte))).TrimRight([';', ' ']);
        if Seen.TryGetValue(Txt, FirstLine) then
          EmitAt(Arm, 'case-same-branches',
            Format('Case branch has the same body as the branch at line %d; merge the labels', [FirstLine]),
            'info')
        else
          Seen.Add(Txt, Integer(Arm.StartPoint.Row) + 1);
      end;
    finally
      Seen.Free;
    end;
  end;

  { ---- misleading-indentation ---- }
  procedure CheckIndent(const AParent: TTSNode);
  var
    I, J, Indent, NextIndent: Integer;
    IKind, NKind, PKind: Char;
    Stmt, Body, Nxt, Prv, Fst: TTSNode;
    T: string;
  begin
    { 2.9: a block head that was commented out left its body where it stood }
    if not HaveOldHead then OldHead:= TRegEx.Create('^\s*(?://|\{)\s*(?:begin|else|(?:if|while|for|with)\b.*\b(?:then|do))\s*\}?\s*$', [roIgnoreCase, roMultiLine]);
    HaveOldHead:= True; { once for the file: this routine runs for every node of the tree }
    for I:= 0 to AParent.NamedChildCount - 1 do
    begin
      Stmt:= AParent.NamedChild(I);
      T:= Stmt.NodeType;
      if not MatchText(T, ['if', 'ifElse', 'while', 'for', 'foreach', 'with']) then Continue;
      { if..else: the controlled single statement a reader tends to extend is the ELSE branch }
      Body:= if T = 'if' then Stmt.ChildByField('then')
        else if T = 'ifElse' then OwnElse(Stmt)
        else Stmt.ChildByField('body');
      if Body.IsNull or (SIMPLE_BODY_BLOCKERS.Contains(Body.NodeType + ';')) then Continue;
      Nxt:= Default(TTSNode);
      for J:= I + 1 to AParent.NamedChildCount - 1 do
        if AParent.NamedChild(J).NodeType <> 'comment' then
        begin
          Nxt:= AParent.NamedChild(J);
          Break;
        end;
      if Nxt.IsNull or (not FOLLOW_STATEMENTS.Contains(Nxt.NodeType + ';')) then Continue;
      if Nxt.StartPoint.Row <= Stmt.EndPoint.Row then Continue;
      Indent    := LeadingIndent(PF.RawSrc, Integer(Stmt.StartByte), IKind);
      NextIndent:= LeadingIndent(PF.RawSrc, Integer(Nxt.StartByte), NKind);
      if (Indent < 0) or (NextIndent < 0) then Continue;
      { 2.8 PREC28-B: a block below an IFDEF line is often indented by one level more }
      var Between: string:= TSourcePage.ByteText(PF.RawSrc, Integer(Stmt.EndByte), Integer(Nxt.StartByte) - Integer(Stmt.EndByte));
      if Between.Contains('{$') then Continue;
      if OldHead.IsMatch(Between) then Continue;
      if IndentDeeper(Indent, IKind, NextIndent, NKind) then
      begin
        { The statement before the if and the block's first statement both sit where Nxt sits, so the if is the mis-indented one: blame it, not its aligned sibling. }
        Prv:= Default(TTSNode);
        for J:= I - 1 downto 0 do
          if AParent.NamedChild(J).NodeType <> 'comment' then
          begin
            Prv:= AParent.NamedChild(J);
            Break;
          end;
        Fst:= Default(TTSNode);
        for J:= 0 to I - 1 do
          if (AParent.NamedChild(J).NodeType <> 'comment') and (not ((Length(AParent.NamedChild(J).NodeType) > 1)
             and (AParent.NamedChild(J).NodeType[1] = 'k') and CharInSet(AParent.NamedChild(J).NodeType[2], ['A'..'Z']))) then
          begin
            Fst:= AParent.NamedChild(J);
            Break;
          end;
        if (not Prv.IsNull) and (not Fst.IsNull) and (Prv.EndPoint.Row < Stmt.StartPoint.Row)  // dl:ok boolean-expression-complexity@6182 -- REVIEWED 2026-12-23 SELFLZ25: two neighbour tests of the same shape; LeadingIndent sets PKind, so each kind test must follow its own call
          and (LeadingIndent(PF.RawSrc, Integer(Prv.StartByte), PKind) = NextIndent) and (PKind = NKind)
          and (LeadingIndent(PF.RawSrc, Integer(Fst.StartByte), PKind) = NextIndent) and (PKind = NKind) then
        begin
          EmitAt(Stmt, 'misleading-indentation', 'Statement is indented less than the statements around it', 'warning');
          Continue;
        end;
      end;
      if IndentDeeper(Indent, IKind, NextIndent, NKind) then
        EmitAt(Nxt, 'misleading-indentation',
          Format('Statement is indented as if controlled by the %s at line %d, but it is not',
            [if T = 'ifElse' then 'if' else T, Integer(Stmt.StartPoint.Row) + 1]), 'warning');
    end;
  end;

  procedure Visit(const N: TTSNode);
  var
    I: Integer;
    T: string;
  begin
    T:= N.NodeType;
    if T = 'exprBinary' then
    begin
      CheckBitMask(N);
      CheckEpsilon(N);
    end
    else if T = 'exprCall' then
    begin
      CheckRegex(N);
      CheckSameValueEpsilon(N);
    end
    else if (T = 'if') or (T = 'ifElse') then CheckDoubleLookup(N)
    else if T = 'case' then CheckCase(N);
    CheckIndent(N);
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end;

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  OracleTried:= False;
  HaveOldHead:= False;
  Findings:= TList<TLintFinding>.Create;
  try
    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end;

end.
