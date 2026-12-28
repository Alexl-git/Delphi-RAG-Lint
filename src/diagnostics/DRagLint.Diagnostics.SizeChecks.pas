unit DRagLint.Diagnostics.SizeChecks;

{ Clippy-parity wave (plan 2026-10-27-clippy-rules-plan.md), lane L8.
  L0 shipped this unit as a STUB: Check returns nil. The lane replaces the body
  and adds the emitted ids to LINT_GATE_SIZE's checker (the ids are already
  in the gate list and in TRuleCatalog.BuiltinRegistry -- a lane registers
  nothing new in CLI.pas or RuleCatalog.pas).
  Rules: large-stack-local, too-many-bool-fields, inline-on-large-routine. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Config
  ;

type
  /// <summary>Checker for the large-stack-local, too-many-bool-fields, inline-on-large-routine rules. Thresholds come from the rule params.</summary>
  /// <remarks>
  /// Stateless; thread-safe. Called from DoLint and DoLintAll behind
  /// LintRuleWants(rule, LINT_GATE_SIZE).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSizeChecker = class
  public
    /// <summary>Runs the SizeChecks rules against one source file.</summary>
    /// <param name="AFile">Absolute path to the .pas/.inc source file.</param>
    /// <param name="ACfg">Effective lint configuration (thresholds via ThresholdFor).</param>
    /// <param name="AStore">Optional symbol store; nil when the run has no index.</param>
    /// <param name="AFileId">File id within AStore (ignored when AStore is nil).</param>
    /// <returns>One finding per violation; empty when clean or unparsable. The CLI filters by --rule.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: BareName, BoolNames, CharInSet, CheckBoolClass, CheckInlineProc, CheckVar, CompactType, Copy, Default, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get (+19 more)</para>
    /// <para>Returns: nil; Findings.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.Diagnostics.SizeChecks.TSizeChecker.Check.CollectConsts"/>
    /// <seealso cref="DRagLint.Diagnostics.SizeChecks.TSizeChecker.Check.CollectInline"/>
    /// <seealso cref="DRagLint.Diagnostics.SizeChecks.TSizeChecker.Check.Visit"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ThresholdFor"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ACfg: TLintConfig;
      const AStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  ;

const
  RULE_STACK  = 'large-stack-local';
  RULE_BOOLS  = 'too-many-bool-fields';
  RULE_INLINE = 'inline-on-large-routine';
  DEFAULT_STACK_BYTES      = 65536;
  DEFAULT_MAX_BOOLS        = 5;
  DEFAULT_MAX_INLINE_LINES = 20;
  SHORTSTRING_BYTES        = 256;
  BYTES_UNKNOWN            = 1;
  SIZE_1                   = 1;
  SIZE_2                   = 2;
  SIZE_4                   = 4;
  SIZE_6                   = 6;
  SIZE_8                   = 8;
  SIZE_16                  = 16;
  SIZE_24                  = 24;
  STRING_OPEN              = 'string[';
  BYTES_MAX                = High(Int64) div 4;
  MAX_CONST_DEPTH          = 16;

{ Byte size of a scalar element type by lower-cased name; BYTES_UNKNOWN for a
  name the checker does not know (records, classes, aliases) -- under-reporting
  is the safe direction. The sizes are what SizeOf says on Win64 (Win32: Extended 10, pointers 4, Variant 16). }
function ScalarBytes(const ALow: string): Int64;
begin
  if MatchStr(ALow, ['byte', 'shortint', 'boolean', 'bytebool', 'ansichar', 'utf8char', 'uint8', 'int8']) then
    Result:= SIZE_1
  else if MatchStr(ALow, ['char', 'widechar', 'ucs2char', 'word', 'smallint', 'wordbool', 'uint16', 'int16']) then
    Result:= SIZE_2
  else if MatchStr(ALow, ['integer', 'cardinal', 'longint', 'longword', 'single', 'longbool', 'bool', 'ucs4char',
    'uint32', 'int32', 'dword', 'uint', 'ulong', 'fixedint', 'fixeduint']) then
    Result:= SIZE_4
  else if ALow = 'real48' then
    Result:= SIZE_6
  else if MatchStr(ALow, ['int64', 'uint64', 'double', 'real', 'extended', 'currency', 'comp', 'tdatetime', 'tdate', 'ttime',
    'pointer', 'pchar', 'pansichar', 'pwidechar', 'pbyte', 'string', 'ansistring', 'unicodestring', 'widestring', 'utf8string',
    'rawbytestring', 'nativeint', 'nativeuint', 'thandle', 'hwnd', 'tobject', 'tclass', 'iinterface', 'iunknown', 'tbytes', 'tpoint']) then
    Result:= SIZE_8
  else if MatchStr(ALow, ['tguid', 'trect']) then
    Result:= SIZE_16
  else if MatchStr(ALow, ['variant', 'olevariant']) then
    Result:= SIZE_24
  else
    Result:= BYTES_UNKNOWN;
end;

{ Position of the last `+` / `-` (ASum) or `*` between two operands of AText outside brackets; 0 when there is none. }
function LastOperator(const AText: string; ASum: Boolean): Integer;
var
  I, Depth: Integer;
begin
  Depth:= 0;
  for I:= Length(AText) downto 2 do
    case AText[I] of
      ')': Inc(Depth);
      '(': Dec(Depth);
      '+', '-': if ASum and (Depth = 0) and not CharInSet(AText[I - 1], ['+', '-', '*', '(']) then Exit(I);
      '*': if (not ASum) and (Depth = 0) then Exit(I);
    end;
  Result:= 0;
end;

{ Value of an array bound (whitespace removed, lower-cased): a literal in any spelling (1_000, $FF), a constant of
  this unit, and sums, differences and products of them. AConsts maps a constant's name to the text of its value.
  False for everything else, and for a value outside the Integer range. ADepth ends a constant that names itself. }
function BoundValue(const AText: string; AConsts: TDictionary<string, string>; ADepth: Integer; out AValue: Int64): Boolean;
var
  Left, Right: Int64;
  P: Integer;
  Named: string;
begin
  AValue:= 0;
  if (AText = '') or (ADepth <= 0) then Exit(False);
  P:= LastOperator(AText, True);
  if P = 0 then P:= LastOperator(AText, False);
  if P > 0 then
  begin
    Result:= BoundValue(Copy(AText, 1, P - 1), AConsts, ADepth - 1, Left) and BoundValue(Copy(AText, P + 1, MaxInt), AConsts, ADepth - 1, Right);
    if not Result then Exit;
    AValue:= if AText[P] = '+' then Left + Right else if AText[P] = '-' then Left - Right else Left * Right;
  end
  else if (AText[1] = '(') and EndsStr(')', AText) then
    Result:= BoundValue(Copy(AText, 2, Length(AText) - 2), AConsts, ADepth - 1, AValue)
  else if CharInSet(AText[1], ['0'..'9', '$', '%', '-', '+']) then
    Result:= TryStrToInt64(StringReplace(AText, '_', '', [rfReplaceAll]), AValue)
  else
    Result:= AConsts.TryGetValue(AText, Named) and BoundValue(Named, AConsts, ADepth - 1, AValue);
  Result:= Result and (AValue >= Low(Integer)) and (AValue < High(Integer));
end;

{ Element count of a dimension list `lo..hi,lo..hi` (whitespace removed); -1 when
  the value of a bound is not known, BYTES_MAX on overflow. }
function DimCount(const ADims: string; AConsts: TDictionary<string, string>): Int64;
var
  D: string;
  P: Integer;
  Lo, Hi: Int64;
  Q: Int64;  { -1..2147483646 holds more than an Integer counts }
begin
  Result:= 1;
  for D in SplitString(ADims, ',') do
  begin
    P:= Pos('..', D);
    if (P = 0) or not BoundValue(Copy(D, 1, P - 1), AConsts, MAX_CONST_DEPTH, Lo)
      or not BoundValue(Copy(D, P + 2, MaxInt), AConsts, MAX_CONST_DEPTH, Hi) or (Hi < Lo) then Exit(-1);
    Q:= Hi - Lo + 1;
    if Result > BYTES_MAX div Q then Exit(BYTES_MAX);
    Result:= Result * Q;
  end;
end;

{ Static byte size of a type text (whitespace already removed, lower-cased):
  `string[N]`, `shortstring`, `array[lo..hi,...]of Elem` (nested allowed) or a
  scalar. Returns -1 when the value of a bound is not known. }
function TypeBytes(const AText: string; AConsts: TDictionary<string, string>): Int64;
var
  Dims: string;
  P: Integer;
  Count, ElemBytes: Int64;
begin
  if StartsStr(STRING_OPEN, AText) and EndsStr(']', AText) then
    Result:= if BoundValue(Copy(AText, Length(STRING_OPEN) + 1, Length(AText) - Length(STRING_OPEN) - 1), AConsts, MAX_CONST_DEPTH, Count)
      and (Count >= 0) then Count + 1 else -1
  else if AText = 'shortstring' then
    Result:= SHORTSTRING_BYTES
  else if StartsStr('array[', AText) or StartsStr('packedarray[', AText) then
  begin
    Dims:= Copy(AText, Pos('[', AText) + 1, MaxInt);
    P:= Pos(']of', Dims);
    Count:= -1;
    ElemBytes:= -1;
    if P > 0 then
    begin
      Count:= DimCount(Copy(Dims, 1, P - 1), AConsts);
      ElemBytes:= TypeBytes(Copy(Dims, P + Length(']of'), MaxInt), AConsts);
    end;
    if (Count < 0) or (ElemBytes < 0) then
      Result:= -1
    else if (ElemBytes > 0) and (Count > BYTES_MAX div ElemBytes) then
      Result:= BYTES_MAX
    else
      Result:= Count * ElemBytes;
  end
  else
    Result:= ScalarBytes(AText);
end;
class function TSizeChecker.Check(const AFile: string; const ACfg: TLintConfig;
  const AStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>; // dl:ok unused-parameter@255c -- AStore and AFileId are fixed by the shared checker-gate signature; this AST-only checker needs no index
var
  PF         : TParsedFile                 ;
  Findings   : TList<TLintFinding>         ;
  InlineNames: TDictionary<string, Boolean>;
  DefCounts  : TDictionary<string, Integer>;
  ConstTexts : TDictionary<string, string> ;
  StackMax   : Int64                       ;
  BoolMax    : Integer                     ;
  InlineMax  : Integer                     ;

  function NodeStr(const N: TTSNode): string;
  var
    S, L: Integer;
  begin
    Result:= '';
    if N.IsNull then Exit;
    S:= Integer(N.StartByte);
    L:= Integer(N.EndByte) - S;
    if (L <= 0) or (S < 0) or (S + L > Length(PF.Src)) then Exit;
    Result:= TEncoding.UTF8.GetString(PF.Src, S, L);
  end;

  procedure EmitAt(const ANode: TTSNode; const ARuleId, AMessage, ASeverity: string);
  var
    P: TTSPoint    ;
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
    F.EndLine  := F.StartLine;
    F.EndCol   := F.StartCol + Length(Trim(NodeStr(ANode)));
    Findings.Add(F);
  end;

  { Lower-cased type text with all whitespace removed. }
  function CompactType(const N: TTSNode): string;
  var
    SB: TStringBuilder;
    C : Char          ;
  begin
    SB:= TStringBuilder.Create;
    try
      for C in LowerCase(NodeStr(N)) do
        if not CharInSet(C, [' ', #9, #10, #13]) then SB.Append(C);
      Result:= SB.ToString;
    finally
      SB.Free;
    end;
  end;

  function HasKind(const N: TTSNode; const AKind: string): Boolean;
  var
    I: Integer;
  begin
    Result:= False;
    if N.IsNull then Exit;
    if N.NodeType = AKind then Exit(True);
    for I:= 0 to Integer(N.ChildCount) - 1 do
      if HasKind(N.Child(I), AKind) then Exit(True);
  end;

  { Bare lower-cased routine name of a declProc/defProc-header name node. }
  function BareName(const ANameNode: TTSNode): string;
  var
    T: string;
  begin
    T:= LowerCase(Trim(NodeStr(ANameNode)));
    Result:= Copy(T, LastDelimiter('.', T) + 1, MaxInt);
  end;

  { Pass 1: bare names of routines carrying the `inline` directive on a declProc
    (interface/class declaration) or on a defProc header / trailing attribute. }
  procedure CollectInline(const N: TTSNode);
  var
    I, Cnt: Integer;
    H: TTSNode;
    Key: string;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'declProc' then
    begin
      if HasKind(N, 'kInline') then InlineNames.AddOrSetValue(BareName(N.ChildByField('name')), True);
    end
    else if N.NodeType = 'defProc' then
    begin
      H:= N.ChildByField('header');
      Key:= BareName(H.ChildByField('name'));
      DefCounts.TryGetValue(Key, Cnt);
      DefCounts.AddOrSetValue(Key, Cnt + 1);
      if HasKind(H, 'kInline') or HasKind(N.ChildByField('trailingAttr'), 'kInline') then
        InlineNames.AddOrSetValue(BareName(H.ChildByField('name')), True);
    end;
    for I:= 0 to Integer(N.NamedChildCount) - 1 do CollectInline(N.NamedChild(I));
  end;

  { The value text of every constant of the unit; '' for a name that is declared twice. }
  procedure CollectConsts(const N: TTSNode);
  var
    I  : Integer;
    Key: string;
    V  : TTSNode;
  begin
    if N.NodeType = 'declConst' then
    begin
      Key:= CompactType(N.NamedChild(0));
      V:= N.NamedChild(N.NamedChildCount - 1);
      if ConstTexts.ContainsKey(Key) or (V.NodeType <> 'defaultValue') then ConstTexts.AddOrSetValue(Key, '')
      else ConstTexts.Add(Key, CompactType(V).TrimLeft(['=']));
    end;
    for I:= 0 to Integer(N.NamedChildCount) - 1 do CollectConsts(N.NamedChild(I));
  end;

  procedure CheckVar(const N: TTSNode);
  var
    TypeN, IdN: TTSNode;
    I         : Integer;
    Bytes     : Int64;
  begin
    TypeN:= N.ChildByField('type');
    if TypeN.IsNull then Exit;
    Bytes:= TypeBytes(CompactType(TypeN), ConstTexts);
    if Bytes <= StackMax then Exit;
    for I:= 0 to Integer(N.NamedChildCount) - 1 do
    begin
      IdN:= N.NamedChild(I);
      if IdN.NodeType <> 'identifier' then Continue;
      if IdN.StartByte >= TypeN.StartByte then Break;
      EmitAt(IdN, RULE_STACK, Format('Local variable "%s" occupies about %d bytes of stack (threshold %d); allocate it on the heap',
        [Trim(NodeStr(IdN)), Bytes, StackMax]), 'info');
    end;
  end;

  { Number of Boolean-typed names declared by one declField (0 when not Boolean). }
  function BoolNames(const F: TTSNode): Integer;
  var
    K: Integer;
    IdN, TypeN: TTSNode;
  begin
    Result:= 0;
    TypeN:= F.ChildByField('type');
    if TypeN.IsNull then Exit;
    if not MatchStr(CompactType(TypeN), ['boolean', 'bytebool', 'wordbool', 'longbool']) then Exit;
    for K:= 0 to Integer(F.NamedChildCount) - 1 do
    begin
      IdN:= F.NamedChild(K);
      if IdN.NodeType <> 'identifier' then Continue;
      if IdN.StartByte >= TypeN.StartByte then Break;
      Inc(Result);
    end;
  end;

  procedure CheckBoolClass(const AClass: TTSNode);
  var
    Count, I, J: Integer;
    Sec, Anchor: TTSNode;
  begin
    for I:= 0 to Integer(AClass.ChildCount) - 1 do
      if AClass.Child(I).NodeType = 'kRecord' then Exit;
    Count:= 0;
    for I:= 0 to Integer(AClass.NamedChildCount) - 1 do
    begin
      Sec:= AClass.NamedChild(I);
      if Sec.NodeType = 'declField' then
        Inc(Count, BoolNames(Sec))
      else if Sec.NodeType = 'declSection' then
        for J:= 0 to Integer(Sec.NamedChildCount) - 1 do
          if Sec.NamedChild(J).NodeType = 'declField' then Inc(Count, BoolNames(Sec.NamedChild(J)));
    end;
    if Count <= BoolMax then Exit;
    Anchor:= AClass.Parent;
    Anchor:= if (not Anchor.IsNull) and (Anchor.NodeType = 'declType') then Anchor.ChildByField('name') else AClass;
    EmitAt(Anchor, RULE_BOOLS, Format('Class has %d Boolean fields (threshold %d) -- consider a set of flags or a state enum',
      [Count, BoolMax]), 'info');
  end;

  procedure CheckInlineProc(const N: TTSNode);
  var
    NameN : TTSNode;
    Lines : Integer;
    HasTry: Boolean;
  begin
    NameN:= N.ChildByField('header').ChildByField('name');
    if NameN.IsNull or not InlineNames.ContainsKey(BareName(NameN)) then Exit;
    { overloaded name: the declProc/defProc pairing is ambiguous -- stay silent }
    if DefCounts[BareName(NameN)] > 1 then Exit;
    { measure the begin..end body: local type / const / var declarations above it emit no code to copy
      (INBOX-orm3-server-153 Lane C, MStreams.pas Memory2Int16: 23 lines, 12 of them body) }
    var Body: TTSNode:= N.ChildByField('body');
    if Body.IsNull then
      Body:= N;
    Lines:= Integer(Body.EndPoint.Row) - Integer(Body.StartPoint.Row) + 1;
    HasTry:= HasKind(N, 'try');
    if (Lines <= InlineMax) and not HasTry then Exit;
    EmitAt(NameN, RULE_INLINE, Format('inline routine "%s" has a %d-line body%s -- the compiler will not inline it or code bloat outweighs the gain',
      [Trim(NodeStr(NameN)), Lines, IfThen(HasTry, ' and contains try', '')]), 'hint');
  end;

  procedure Visit(const N: TTSNode; AInProc: Boolean);
  var
    I   : Integer;
    Kind: string;
  begin
    if N.IsNull then Exit;
    Kind:= N.NodeType;
    if Kind = 'defProc' then
    begin
      CheckInlineProc(N);
      AInProc:= True;
    end
    else if ((Kind = 'declVar') or (Kind = 'varDef') or (Kind = 'varAssignDef')) and AInProc then
      CheckVar(N)
    else if Kind = 'declClass' then
      CheckBoolClass(N);
    for I:= 0 to Integer(N.NamedChildCount) - 1 do Visit(N.NamedChild(I), AInProc);
  end;

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  StackMax := ACfg.ThresholdFor(RULE_STACK, DEFAULT_STACK_BYTES);
  BoolMax  := ACfg.ThresholdFor(RULE_BOOLS, DEFAULT_MAX_BOOLS);
  InlineMax:= ACfg.ThresholdFor(RULE_INLINE, DEFAULT_MAX_INLINE_LINES);
  Findings:= TList<TLintFinding>.Create;
  InlineNames:= TDictionary<string, Boolean>.Create;
  DefCounts:= TDictionary<string, Integer>.Create;
  ConstTexts:= TDictionary<string, string>.Create;
  try
    CollectConsts(PF.Tree.RootNode);
    CollectInline(PF.Tree.RootNode);
    Visit(PF.Tree.RootNode, False);
    Result:= Findings.ToArray;
  finally
    ConstTexts.Free;
    DefCounts.Free;
    InlineNames.Free;
    Findings.Free;
  end;
end;

end.
