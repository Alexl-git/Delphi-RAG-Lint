unit DRagLint.V168.SCA;

{ Wave v168 (1.68) lane SCAGAPS -- four rules found missing by comparing drag-lint with StaticCodeAnalyser
  (docs\INBOX-2026-12-09-sca-gap-rules.md). Reads the raw bytes or ONE unit's parse tree: no index, no library, no
  extractor fact. Called only by DRagLint.V151.Dispatch.

  source-utf8-without-bom (bug, ON): a .pas with valid UTF-8 non-ASCII text in code or a string literal, no byte order
    mark and no CODEPAGE UTF8 / CODEPAGE 65001 directive (Free Pascal has it; dcc 37
    refuses it, E1030). dcc reads a BOM-less file in the system ANSI code page, so the
    literal compiles garbled. Non-ASCII text only inside comments is harmless and silent. One finding per file, at the
    first offending character. A project built with the -codepage:65001 switch is not seen (lint config disable).
  source-non-ascii (policy, OFF): a .pas / .dfm byte that is not 7-bit ASCII, for shops that keep sources ASCII. One
    finding per line (first character), and one at 1:1 for a byte order mark.
  param-name-mismatch (documentation, ON): an implementation header names a parameter differently from the declaration
    it implements. dcc accepts it; Help Insight and the <param name> doc comments show the declared name. Paired by the
    qualified routine name, parameter count and parameter types; a header that omits its parameter list, and a
    difference in letter case only, are silent. Fix: DRagLint.Fix.V168.SCA renames the implementation parameter.
  inherited-called-twice (bug, ON): one method calls the same inherited routine twice as a statement on one path.
    Silent when the two calls sit in different arms of an if / case / try..except, when either sits in a loop, a
    nested routine or an anonymous method, when the earlier call's conditional branch leaves the routine (Exit,
    raise, Break, Continue, Abort), and for an inherited call inside an expression (a read of an inherited function). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a BOM-less UTF-8 unit with non-ASCII text the compiler reads as ANSI.</summary>
  RULE_UTF8_NO_BOM = 'source-utf8-without-bom';
  /// <summary>Rule id: a source byte that is not 7-bit ASCII (policy).</summary>
  RULE_NON_ASCII = 'source-non-ascii';
  /// <summary>Rule id: an implementation parameter named differently from its declaration.</summary>
  RULE_PARAM_NAME_MISMATCH = 'param-name-mismatch';
  /// <summary>Rule id: the same inherited routine called twice on one path of a method.</summary>
  RULE_INHERITED_TWICE = 'inherited-called-twice';

type
  /// <summary>Checker entry points of v168 lane SCAGAPS; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV168SCARules = class
  public
    /// <summary>Declares the four rule ids of the lane (source-non-ascii OFF, the others ON).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V168.SCA.TV168SCARules.CheckDfm"/>
    /// <seealso cref="DRagLint.V168.SCA.TV168SCARules.CheckFile"/>
    /// <seealso cref="DRagLint.V168.SCA.TV168SCARules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas from its parse tree: param-name-mismatch and inherited-called-twice.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when neither rule is enabled or the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the lane has none (the .dfm bytes go to CheckRawBytes).</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check of the .pas and its sibling .dfm: source-utf8-without-bom (.pas only) and
    /// source-non-ascii.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from (ACtx.Path or ACtx.DfmPath).</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Findings; nil when none.</returns>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

/// <summary>The parameter-name identifiers of a declArgs node, in order (one entry per declared name).</summary>
/// <param name="AArgs">A declArgs node; may be null.</param>
/// <returns>The identifier nodes; empty for a null node or no parameters.</returns>
/// <remarks>
/// Shared with the fixer.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Fix.V168.SCA.ParamAt (DRagLint.Fix.V168.SCA.pas), DRagLint.V168.SCA.TScaRun.CheckParamNames (DRagLint.V168.SCA.pas)</para>
/// <para>Calls: TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
/// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ScaParamNames(const AArgs: TTSNode): TArray<TTSNode>;

implementation

uses
  System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.StrUtils
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Core.Encoding
  , DRagLint.V151.CMP.Support
  , DRagLint.V165.RCA
  , DRagLint.Core.FormText  { 2.7: a binary form as its text }
  ;

const
  CAT_BUG = 'bug-patterns';
  CAT_POLICY = 'policy';
  CAT_DOC = 'documentation';
  SEV_WARNING = 'warning';
  SEV_HINT = 'hint';
  MAX_PER_FILE = 100;  { findings of one rule in one file, as the TXT lane caps them }
  ASCII_LIMIT = $80;
  LF = 10;
  UTF8_CONT_MASK = $C0;  { the top two bits of a byte ... }
  UTF8_CONT_MARK = $80;  { ... are 10 in a UTF-8 continuation byte (RFC 3629) }
  UTF8_LEN_3 = 3;
  UTF8_LEN_4 = 4;
  BOM_CODE_POINT = $FEFF;
  BOM_UTF8: array[0..2] of Byte = ($EF, $BB, $BF);
  BOM_UTF16LE: array[0..1] of Byte = ($FF, $FE);
  BOM_UTF16BE: array[0..1] of Byte = ($FE, $FF);
  RX_CODEPAGE_UTF8 = '\{\$CODEPAGE\s+(?:UTF-?8|65001)\s*\}';
  RX_LEAVES = '\b(?:exit|break|continue|abort|raise)\b';
  RX_INHERITED_NAME = '^inherited\s+([A-Za-z_]\w*)';

{ ---------------------------------------------------------------- raw bytes }

function IsUtf8Continuation(AByte: Byte): Boolean;
begin
  Result:= (AByte and UTF8_CONT_MASK) = UTF8_CONT_MARK;
end;

{ Length of the UTF-8 sequence led by AByte; 0 for a byte that cannot lead one. }
function Utf8SeqLen(AByte: Byte): Integer;
begin
  case AByte of
    $00..$7F: Result:= 1;
    $C2..$DF: Result:= 2;
    $E0..$EF: Result:= UTF8_LEN_3;
    $F0..$F4: Result:= UTF8_LEN_4;
  else
    Result:= 0;
  end;
end;

{ True when every multi-byte lead in ABytes is followed by its continuation bytes. Overlong forms are not
  re-checked: a cp1252 text practically never forms a well-shaped sequence by accident. }
function IsWellFormedUtf8(const ABytes: TBytes): Boolean;
begin
  var I: Integer:= 0;
  while I < Length(ABytes) do
  begin
    var LLen: Integer:= Utf8SeqLen(ABytes[I]);
    if (LLen = 0) or (I + LLen > Length(ABytes)) then Exit(False);
    for var J: Integer:= 1 to LLen - 1 do
      if not IsUtf8Continuation(ABytes[I + J]) then Exit(False);
    Inc(I, LLen);
  end;
  Result:= True;
end;

function NewFinding(const ARule, APath, ASeverity, AMessage: string; ALine, ACol: Integer): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId   := ARule;
  Result.Severity := ASeverity;
  Result.Message  := AMessage;
  Result.FilePath := APath;
  Result.StartLine:= ALine;
  Result.StartCol := ACol;
  Result.EndLine  := ALine;
  Result.EndCol   := ACol + 1;
end;

type
  TLexState = (lsCode, lsString, lsBrace, lsParenStar, lsLine);
  TNodePath = TArray<TTSNode>;
  TScaRule = (srParams, srInherited);
  TScaRules = set of TScaRule;

{ The first non-ASCII byte of a BOM-less UTF-8 unit that sits in code or a string literal (not in a comment or a
  directive). Line / column are 1-based; the column counts characters (a continuation byte starts none). }
function FirstNonAsciiInCode(const ABytes: TBytes; out ALine, ACol: Integer): Boolean;
begin
  Result:= False;
  var LState: TLexState:= lsCode;
  ALine:= 1;
  ACol:= 1;
  var I: Integer:= 0;
  var N: Integer:= Length(ABytes);
  while I < N do
  begin
    var B: Byte:= ABytes[I];
    var LNext: Byte:= if I + 1 < N then ABytes[I + 1] else 0;
    if (B >= ASCII_LIMIT) and (LState in [lsCode, lsString]) then Exit(True);
    case LState of
      lsCode:
        if B = Ord('''') then LState:= lsString
        else if B = Ord('{') then LState:= lsBrace
        else if (B = Ord('(')) and (LNext = Ord('*')) then LState:= lsParenStar
        else if (B = Ord('/')) and (LNext = Ord('/')) then LState:= lsLine;
      lsString:
        if (B = Ord('''')) or (B = LF) then LState:= lsCode;  { '' re-enters at once; a broken literal ends at the line }
      lsBrace:
        if B = Ord('}') then LState:= lsCode;
      lsParenStar:
        if (B = Ord('*')) and (LNext = Ord(')')) then
        begin
          LState:= lsCode;
          Inc(I);
          Inc(ACol);
        end;
      lsLine:
        if B = LF then LState:= lsCode;
    end;
    if B = LF then
    begin
      Inc(ALine);
      ACol:= 1;
    end
    else if not IsUtf8Continuation(B) then
      Inc(ACol);
    Inc(I);
  end;
end;

function StartsWithBytes(const ABytes: TBytes; const APrefix: array of Byte): Boolean;
begin
  Result:= (Length(APrefix) > 0) and (Length(ABytes) >= Length(APrefix))
    and CompareMem(@ABytes[0], @APrefix[0], Length(APrefix));
end;

function HasUtf8Bom(const ABytes: TBytes): Boolean;
begin
  Result:= StartsWithBytes(ABytes, BOM_UTF8);
end;

function HasUtf16Bom(const ABytes: TBytes): Boolean;
begin
  Result:= StartsWithBytes(ABytes, BOM_UTF16LE) or StartsWithBytes(ABytes, BOM_UTF16BE);
end;

function CheckUtf8WithoutBom(const APath: string; const ABytes: TBytes): TArray<TLintFinding>;
begin
  Result:= nil;
  if HasUtf8Bom(ABytes) or HasUtf16Bom(ABytes) then Exit;
  var LLine, LCol: Integer;
  if not FirstNonAsciiInCode(ABytes, LLine, LCol) then Exit;
  if not IsWellFormedUtf8(ABytes) then Exit;  { a cp1252 file: the compiler reads it as written }
  if TRegEx.IsMatch(TEncoding.ASCII.GetString(ABytes), RX_CODEPAGE_UTF8, [roIgnoreCase]) then Exit;
  Result:= [NewFinding(RULE_UTF8_NO_BOM, APath, SEV_WARNING,
    'UTF-8 text in a file without a byte order mark: dcc reads the file in the ANSI code page, so this text ' +
    'compiles garbled. Save the file as UTF-8 with BOM, or compile the project with --codepage:65001 ' +
    '(DCC_CodePage in the .dproj)', LLine, LCol)];
end;

function CheckNonAscii(const APath: string; const ABytes: TBytes): TArray<TLintFinding>;
begin
  Result:= nil;
  var LList: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    var LBody: TBytes:= ABytes;
    if HasUtf8Bom(ABytes) or HasUtf16Bom(ABytes) then
    begin
      LList.Add(NewFinding(RULE_NON_ASCII, APath, SEV_HINT, 'The file starts with a byte order mark: it is not 7-bit ASCII', 1, 1));
      LBody:= EnsureUtf8Bytes(ABytes, APath);
      if HasUtf8Bom(LBody) then LBody:= Copy(LBody, Length(BOM_UTF8), MaxInt);
    end;
    { the text as UTF-16, as the column of every finding counts }
    var LText: string:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(LBody, APath));
    var LLine: Integer:= 1;
    var LCol: Integer:= 1;
    var LReported: Integer:= -1;
    for var Ch: Char in LText do
    begin
      if Ch = Chr(LF) then
      begin
        Inc(LLine);
        LCol:= 1;
        Continue;
      end;
      if (Ord(Ch) >= ASCII_LIMIT) and (Ord(Ch) <> BOM_CODE_POINT) and (LReported <> LLine) and (LList.Count < MAX_PER_FILE) then
      begin
        LList.Add(NewFinding(RULE_NON_ASCII, APath, SEV_HINT,
          Format('Character U+%.4X is not 7-bit ASCII', [Ord(Ch)]), LLine, LCol));
        LReported:= LLine;
      end;
      Inc(LCol);
    end;
    Result:= LList.ToArray;
  finally
    LList.Free;
  end;
end;

{ ---------------------------------------------------------------- parse tree }

function StripGenerics(const AText: string): string;
begin
  if not AText.Contains('<') then Exit(AText);
  Result:= TRegEx.Replace(AText, '<[^<>]*>', '');
  Result:= TRegEx.Replace(Result, '<[^<>]*>', '');  { one nested level: TA<TB<C>> }
end;

{ The lower-case qualified name of the routine a defProc implements, generic arguments and blanks removed
  (TList<T>.Add -> tlist.add); '' when the header has no name. }
function ScaImplKey(const ASrc: TBytes; const ADef: TTSNode): string;
begin
  Result:= '';
  var LHeader: TTSNode:= ADef.ChildByField('header');
  if LHeader.IsNull then Exit;
  var LName: TTSNode:= LHeader.ChildByField('name');
  if LName.IsNull then Exit;
  Result:= StripGenerics(CmpLow(ASrc, LName));
end;

function ScaParamNames(const AArgs: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  if AArgs.IsNull then Exit;
  for var I: Integer:= 0 to AArgs.NamedChildCount - 1 do
  begin
    var LArg: TTSNode:= AArgs.NamedChild(I);
    if LArg.NodeType <> 'declArg' then Continue;
    for var J: Integer:= 0 to LArg.NamedChildCount - 1 do
      if LArg.NamedChild(J).NodeType = 'identifier' then Result:= Result + [LArg.NamedChild(J)];
  end;
end;

{ True when AStmt is a statement of its own, not a value inside an expression or a condition. }
function IsStatement(const AStmt: TTSNode): Boolean;
begin
  var LUp: TTSNode:= AStmt.Parent;
  if LUp.IsNull then Exit(False);
  var LKind: string:= LUp.NodeType;
  if (LKind = 'assignment') or LKind.StartsWith('expr') or (LKind = 'varAssignDef') then Exit(False);
  if MatchStr(LKind, ['if', 'ifElse', 'while', 'repeat', 'case']) and (LUp.ChildByField('condition') = AStmt) then Exit(False);
  Result:= True;
end;

type
  { One declared routine: its header node and parameter list. }
  TScaDecl = record
    Header: TTSNode;
    Args: TTSNode;
  end;

  { One run of the two tree rules over one unit. }
  TScaRun = class
  strict private
    FFile: string;
    FSrc: TBytes;
    FOut: TList<TLintFinding>;
    FDecls: TDictionary<string, TList<TScaDecl>>;
    FImpls: TList<TTSNode>;
    procedure Collect(const ANode: TTSNode; const AOwner: string);
    function ParamSignature(const AArgs: TTSNode): string;
    procedure CheckParamNames(const ADef: TTSNode);
    function InheritedTarget(const ANode: TTSNode; const AOwnName: string; out AStmt: TTSNode): string;
    procedure CollectInherited(const ANode: TTSNode; APath: TList<TTSNode>; ACalls: TList<TNodePath>);
    function Exclusive(const APathA, APathB: TArray<TTSNode>): Boolean;
    function SameArguments(const AHeader, ACallA, ACallB: TTSNode): Boolean;
    function GuardOf(const APath: TArray<TTSNode>; AFrom: Integer): string;
    procedure CheckInherited(const ADef: TTSNode);
  public
    constructor Create(const AFile: string; const ASrc: TBytes);
    destructor Destroy; override;
    function Run(const ARoot: TTSNode; ARules: TScaRules): TArray<TLintFinding>;
  end;

constructor TScaRun.Create(const AFile: string; const ASrc: TBytes);
begin
  inherited Create;
  FFile:= AFile;
  FSrc:= ASrc;
  FOut:= TList<TLintFinding>.Create;
  FDecls:= TObjectDictionary<string, TList<TScaDecl>>.Create([doOwnsValues]);
  FImpls:= TList<TTSNode>.Create;
end;

destructor TScaRun.Destroy;
begin
  FImpls.Free;
  FDecls.Free;
  FOut.Free;
  inherited Destroy;
end;

{ Files every declProc outside a routine under owner path + name, and every top-level defProc. A routine body is not
  entered: its nested routines and local types are not declarations of the unit's surface. }
procedure TScaRun.Collect(const ANode: TTSNode; const AOwner: string);
begin
  if ANode.IsNull then Exit;
  var LKind: string:= ANode.NodeType;
  if LKind = 'defProc' then
  begin
    FImpls.Add(ANode);
    Exit;
  end;
  if LKind = 'declProc' then
  begin
    var LName: TTSNode:= ANode.ChildByField('name');
    if LName.IsNull then Exit;
    var LKey: string:= AOwner + StripGenerics(CmpLow(FSrc, LName));
    var LList: TList<TScaDecl>;
    if not FDecls.TryGetValue(LKey, LList) then
    begin
      LList:= TList<TScaDecl>.Create;
      FDecls.Add(LKey, LList);
    end;
    var LDecl: TScaDecl;
    LDecl.Header:= ANode;
    LDecl.Args:= ANode.ChildByField('args');
    LList.Add(LDecl);
    Exit;
  end;
  var LOwner: string:= AOwner;
  if LKind = 'declType' then
  begin
    var LName: TTSNode:= ANode.ChildByField('name');
    if not LName.IsNull then LOwner:= AOwner + StripGenerics(CmpLow(FSrc, LName)) + '.';
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Collect(ANode.NamedChild(I), LOwner);
end;

{ Per declared name: modifier and type, blanks removed, lower case. }
function TScaRun.ParamSignature(const AArgs: TTSNode): string;
begin
  Result:= '';
  if AArgs.IsNull then Exit;
  for var I: Integer:= 0 to AArgs.NamedChildCount - 1 do
  begin
    var LArg: TTSNode:= AArgs.NamedChild(I);
    if LArg.NodeType <> 'declArg' then Continue;
    var LMod: string:= '';
    for var J: Integer:= 0 to LArg.ChildCount - 1 do
      if (LArg.Child(J).NodeType = 'kVar') or (LArg.Child(J).NodeType = 'kConst') or (LArg.Child(J).NodeType = 'kOut') then
        LMod:= LArg.Child(J).NodeType;
    var LType: string:= CmpLow(FSrc, LArg.ChildByField('type'));
    for var J: Integer:= 0 to LArg.NamedChildCount - 1 do
      if LArg.NamedChild(J).NodeType = 'identifier' then Result:= Result + LMod + ':' + LType + ';';
  end;
end;

procedure TScaRun.CheckParamNames(const ADef: TTSNode);
begin
  var LKey: string:= ScaImplKey(FSrc, ADef);
  var LList: TList<TScaDecl>;
  if (LKey = '') or not FDecls.TryGetValue(LKey, LList) then Exit;
  var LImplArgs: TTSNode:= ADef.ChildByField('header').ChildByField('args');
  var LImplNames: TArray<TTSNode>:= ScaParamNames(LImplArgs);
  if Length(LImplNames) = 0 then Exit;  { no parameters, or a header that omits its parameter list }
  var LSig: string:= ParamSignature(LImplArgs);
  var LMatch: TScaDecl;
  var LCount: Integer:= 0;
  for var D: TScaDecl in LList do
    if (not (D.Header = ADef.ChildByField('header'))) and (ParamSignature(D.Args) = LSig) then  // dl:ok nonminimal-bool@d600 -- REVIEWED 2026-12-09 v168 SCAGAPS: TTSNode has an Equal operator and no NotEqual, so <> does not compile
    begin
      LMatch:= D;
      Inc(LCount);
    end;
  if LCount <> 1 then Exit;  { no declaration with these parameter types, or an ambiguous overload set }
  var LDeclNames: TArray<TTSNode>:= ScaParamNames(LMatch.Args);
  if Length(LDeclNames) <> Length(LImplNames) then Exit;
  for var I: Integer:= 0 to High(LImplNames) do
  begin
    var LImpl: string:= CmpText(FSrc, LImplNames[I]);
    var LDecl: string:= CmpText(FSrc, LDeclNames[I]);
    if SameText(LImpl, LDecl) then Continue;
    FOut.Add(CmpFinding(FFile, RULE_PARAM_NAME_MISMATCH, SEV_HINT,
      Format('Parameter %s is named %s in the declaration (line %d); Help Insight and the <param> doc comments show %s',
        [LImpl, LDecl, Integer(LMatch.Header.StartPoint.Row) + 1, LDecl]), LImplNames[I], LImplNames[I]));
  end;
end;

{ The lower-case name of the routine an inherited node calls ('' when it is not a call shape this rule reads), and
  in AStmt the node that stands for the whole call (the inherited node or the call / dot node around it). }
function TScaRun.InheritedTarget(const ANode: TTSNode; const AOwnName: string; out AStmt: TTSNode): string;
begin
  AStmt:= ANode;
  var LUp: TTSNode:= ANode.Parent;
  while (not LUp.IsNull) and ((LUp.NodeType = 'exprCall') or (LUp.NodeType = 'exprDot'))
    and LowerCase(CmpText(FSrc, LUp)).StartsWith('inherited') do
  begin
    AStmt:= LUp;
    LUp:= LUp.Parent;
  end;
  var LText: string:= MaskCode(CmpText(FSrc, AStmt));
  if LText.Contains('.') then Exit('');  { inherited Items.Clear: a member of a result, not the ancestor routine }
  { 2.12: with inherited Canvas do reads a property }
  if (not LUp.IsNull) and (LUp.NodeType = 'with') and (AStmt.EndByte < LUp.NamedChild(LUp.NamedChildCount - 1).StartByte) then Exit('');
  var LMatch: TMatch:= TRegEx.Match(LText, RX_INHERITED_NAME, [roIgnoreCase]);
  if LMatch.Success then Exit(LowerCase(LMatch.Groups[1].Value));
  if TRegEx.IsMatch(LText, '^inherited\s*$', [roIgnoreCase]) then Exit(AOwnName);
  Result:= '';
end;

procedure TScaRun.CollectInherited(const ANode: TTSNode; APath: TList<TTSNode>; ACalls: TList<TNodePath>);
begin
  if ANode.IsNull then Exit;
  var LKind: string:= ANode.NodeType;
  { another routine's inherited, a deferred call, a call repeated by design }
  if MatchStr(LKind, ['defProc', 'lambda', 'for', 'foreach', 'while', 'repeat']) then Exit;
  APath.Add(ANode);
  try
    if LKind = 'inherited' then
      ACalls.Add(APath.ToArray)
    else
      for var I: Integer:= 0 to ANode.NamedChildCount - 1 do CollectInherited(ANode.NamedChild(I), APath, ACalls);
  finally
    APath.Delete(APath.Count - 1);
  end;
end;

{ True when the two calls cannot both run: they sit in different arms of the branch node they share, or the earlier
  call is inside a conditional that leaves the routine. }
function TScaRun.Exclusive(const APathA, APathB: TArray<TTSNode>): Boolean;
const
  ARMS: array[0..2] of string = ('exceptionHandler', 'exceptionElse', 'caseCase');
begin
  var K: Integer:= 0;
  while (K < Length(APathA)) and (K < Length(APathB)) and (APathA[K] = APathB[K]) do Inc(K);
  if (K = 0) or (K >= Length(APathA)) or (K >= Length(APathB)) then Exit(False);
  var LCommon: TTSNode:= APathA[K - 1];
  var LKind: string:= LCommon.NodeType;
  if MatchStr(LKind, ['if', 'ifElse', 'case', 'exprIf']) then Exit(True);
  if MatchStr(APathA[K].NodeType, ARMS) or MatchStr(APathB[K].NodeType, ARMS) then Exit(True);
  if LKind = 'try' then
    for var I: Integer:= 0 to LCommon.ChildCount - 1 do
      if LCommon.Child(I).NodeType = 'kExcept' then Exit(True);
  { 2.8: `if X then inherited; .. if not X then inherited;`, or a flag that says whether the first call ran }
  var LGuardA: string:= GuardOf(APathA, K);
  var LGuardB: string:= GuardOf(APathB, K);
  if (LGuardA <> '') and (LGuardB <> '') and ((LGuardA = 'not' + LGuardB) or (LGuardB = 'not' + LGuardA)) then Exit(True);
  if TRegEx.IsMatch(LGuardB, '^not\w*(inherited|called|done|handled)\w*$') then Exit(True);
  { the earlier call is conditional below the shared node, and its branch leaves the routine }
  for var I: Integer:= K to High(APathA) do
  begin
    var LBranch: string:= APathA[I].NodeType;
    if (LBranch = 'if') or (LBranch = 'ifElse') or (LBranch = 'case') or (LBranch = 'try') then
      Exit(TRegEx.IsMatch(MaskCode(CmpText(FSrc, APathA[K])), RX_LEAVES, [roIgnoreCase]));
  end;
  Result:= False;
end;

{ 2.8: False when both calls write their arguments and the arguments differ: two pieces of work, not one done twice. }
function TScaRun.SameArguments(const AHeader, ACallA, ACallB: TTSNode): Boolean;
begin
  var LA: string:= TRegEx.Replace(LowerCase(CmpText(FSrc, ACallA)), '\s', '');
  var LB: string:= TRegEx.Replace(LowerCase(CmpText(FSrc, ACallB)), '\s', '');
  if LA = LB then Exit(True);
  if LA.Contains('(') and LB.Contains('(') then Exit(False);
  { 2.12: inherited; hands over the own parameters; a call with any other argument is another piece of work }
  var LWritten: string:= if LA.Contains('(') then LA else LB;
  var LOwn: string:= LowerCase(CmpText(FSrc, AHeader));
  Result:= True;
  for var LArg: string in LWritten.Substring(LWritten.IndexOf('(') + 1).TrimRight([')', ';']).Split([',']) do
    if not TRegEx.IsMatch(LOwn, '\b' + TRegEx.Escape(LArg) + '\b') then Exit(False);
end;

{ 2.8: the condition of the first `if` on APath from AFrom on, lower case without blanks and parentheses; '' when there is none. }
function TScaRun.GuardOf(const APath: TArray<TTSNode>; AFrom: Integer): string;
begin
  Result:= '';
  for var I: Integer:= AFrom to High(APath) do
    if MatchStr(APath[I].NodeType, ['if', 'ifElse']) then
      Exit(TRegEx.Replace(LowerCase(CmpText(FSrc, APath[I].ChildByField('condition'))), '[\s()]', ''));
end;

procedure TScaRun.CheckInherited(const ADef: TTSNode);
begin
  var LBody: TTSNode:= ADef.ChildByField('body');
  if LBody.IsNull then Exit;
  var LOwnName: string:= CmpLeaf(ScaImplKey(FSrc, ADef));
  var LPath: TList<TTSNode>:= TList<TTSNode>.Create;
  var LCalls: TList<TNodePath>:= TList<TNodePath>.Create;
  try
    CollectInherited(LBody, LPath, LCalls);  { the body is the shared root of every path }
    var LTargets: TArray<string>;
    var LStmts: TArray<TTSNode>;
    SetLength(LTargets, LCalls.Count);
    SetLength(LStmts, LCalls.Count);
    for var I: Integer:= 0 to LCalls.Count - 1 do
    begin
      LTargets[I]:= InheritedTarget(LCalls[I][High(LCalls[I])], LOwnName, LStmts[I]);
      if (LTargets[I] <> '') and not IsStatement(LStmts[I]) then LTargets[I]:= '';
    end;
    for var B: Integer:= 1 to LCalls.Count - 1 do
    begin
      if LTargets[B] = '' then Continue;
      for var A: Integer:= 0 to B - 1 do
        if (LTargets[A] = LTargets[B]) and SameArguments(ADef.ChildByField('header'), LStmts[A], LStmts[B]) and not Exclusive(LCalls[A], LCalls[B]) then
        begin
          FOut.Add(CmpFinding(FFile, RULE_INHERITED_TWICE, SEV_WARNING,
            Format('inherited %s is called a second time in this method (first call at line %d)',
              [LTargets[B], Integer(LStmts[A].StartPoint.Row) + 1]), LStmts[B], LStmts[B]));
          Break;
        end;
    end;
  finally
    LCalls.Free;
    LPath.Free;
  end;
end;

function TScaRun.Run(const ARoot: TTSNode; ARules: TScaRules): TArray<TLintFinding>;
begin
  Collect(ARoot, '');
  for var D: TTSNode in FImpls do
  begin
    if srParams in ARules then CheckParamNames(D);
    if srInherited in ARules then CheckInherited(D);
  end;
  Result:= FOut.ToArray;
end;

{ ---------------------------------------------------------------- lane }

function RuleOn(const ACtx: TV151FileCtx; const ARule: string): Boolean;
begin
  Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
end;

class procedure TV168SCARules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_UTF8_NO_BOM, CAT_BUG, SEV_WARNING, 'UTF-8 text in a unit without a byte order mark: ' +
    'dcc reads it in the ANSI code page and string literals compile garbled'));
  ADecls.Add(V151Rule(RULE_NON_ASCII, CAT_POLICY, SEV_HINT, 'Source byte that is not 7-bit ASCII (policy for ' +
    'ASCII-only code bases), one finding per line, and a byte order mark', False));
  ADecls.Add(V151Rule(RULE_PARAM_NAME_MISMATCH, CAT_DOC, SEV_HINT, 'Implementation parameter named differently ' +
    'from the declaration it implements; Help Insight and <param> doc comments show the declared name'));
  ADecls.Add(V151Rule(RULE_INHERITED_TWICE, CAT_BUG, SEV_WARNING, 'The same inherited routine is called twice ' +
    'as a statement on one path of a method'));
end;

class function TV168SCARules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LRules: TScaRules:= [];
  if RuleOn(ACtx, RULE_PARAM_NAME_MISMATCH) then Include(LRules, srParams);
  if RuleOn(ACtx, RULE_INHERITED_TWICE) then Include(LRules, srInherited);
  if LRules = [] then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LRun: TScaRun:= TScaRun.Create(ACtx.Path, LParsed.Src);
  try
    Result:= LRun.Run(LParsed.Tree.RootNode, LRules);
  finally
    LRun.Free;
  end;
end;

class function TV168SCARules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@85b8 -- REVIEWED 2026-12-09 v168 SCAGAPS: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV168SCARules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;
begin
  Result:= nil;
  if Length(ABytes) = 0 then Exit;
  var LIsDfm: Boolean:= SameText(ExtractFileExt(AFilePath), '.dfm');
  if LIsDfm and IsBinaryForm(ABytes) then Exit;
  if (not LIsDfm) and RuleOn(ACtx, RULE_UTF8_NO_BOM) then Result:= CheckUtf8WithoutBom(AFilePath, ABytes);
  if RuleOn(ACtx, RULE_NON_ASCII) then Result:= Result + CheckNonAscii(AFilePath, ABytes);
end;

class function TV168SCARules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@8800 -- REVIEWED 2026-12-09 v168 SCAGAPS: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
