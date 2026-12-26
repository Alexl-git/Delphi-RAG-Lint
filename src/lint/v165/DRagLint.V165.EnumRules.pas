unit DRagLint.V165.EnumRules;

{ Wave v165 (1.65.0-alpha) lane ENUMRULES -- three AST rules about enums that were never enums (ORM3 enum tools,
  PLAN-163 addendum E6 + E7 + const-group-enum). All three are hints, OFF by default (a new rule stays OFF until
  measured). Called only by DRagLint.V151.Dispatch.

  enum-raw-literal (E6): an enum value read as a CHARACTER and tied to a char literal -- Char(E) = 'A',
  Chr(Ord(E)) <> #66, case AnsiChar(E) of 'A':, Char(E) := 'A' -- or an enum made from the ordinal of a char literal
  (TKind(Ord('A')), TKind(Byte(#66))). The integer-literal shapes (TKind(3), Ord(E) = 3) are the rule
  enum-ordinal-cast's and are NOT repeated here (C1 overlap check: a pure mirror is dropped). What is an enum is
  decided from this unit's own declarations plus a unique enum of that name in the index.

  enum-explicit-values-no-rtti (E7): an enum declaration whose explicit values are not the natural 0..n ordinals
  ((Elem1 = -2, Elem2 = 0) or (a = 1, b)): such an enum carries no RTTI, so GetEnumName, TValue, published
  properties and component streaming cannot use it. `(a = 0, b = 1)` is the natural run and stays silent.

  const-group-enum: an integer type alias (TInspLevel = type SmallInt) with a gapless family of 3 or more typed
  integer consts (TInspLevel_S1: TInspLevel = -2, or TInspLevel_S1 = SmallInt(-2), ...) in the same unit: that is an enum in disguise. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>An enum value read as a character and tied to a char literal, or made from one.</summary>
  RULE_ENUM_RAW_LITERAL = 'enum-raw-literal';
  /// <summary>An enum declaration with explicit values that are not the natural ordinals.</summary>
  RULE_ENUM_EXPLICIT_VALUES = 'enum-explicit-values-no-rtti';
  /// <summary>An integer type alias plus a gapless typed-const family used as an enum.</summary>
  RULE_CONST_GROUP_ENUM = 'const-group-enum';

type
  /// <summary>Checker entry points of v165 lane ENUMRULES; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV165EnumRules = class
  public
    /// <summary>Declares enum-raw-literal, enum-explicit-values-no-rtti and const-group-enum (hints, OFF by default).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas for the three rules.</summary>
    /// <param name="ACtx">The file being linted; Store (may be nil) resolves enum type names declared elsewhere.</param>
    /// <returns>Findings anchored on the offending expression, enum declaration or alias; nil when every rule is off,
    /// the unit does not parse or nothing qualifies.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V165.EnumRules.RuleOn, DRagLint.V165.EnumRules.TEnumRulesScan.Create, DRagLint.V165.EnumRules.TEnumRulesScan.Run, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; LScan.Run(LParsed.Tree.RootNode)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V165.EnumRules.RuleOn"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TEnumRulesScan.Create"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TEnumRulesScan.Run"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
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
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.CheckProject"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.CheckProject"/>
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
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.EnumRules.TV165EnumRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Lint.InReach,
  System.StrUtils
  , System.RegularExpressions
  , TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.Diagnostics.ParseCache
  ;

const
  CATEGORY_BUGS = 'bug-patterns';
  CATEGORY_REFACTOR = 'refactoring';
  SEVERITY = 'hint';
  FIELD_NAME = 'name';
  FIELD_TYPE = 'type';
  FIELD_VALUE = 'value';
  FIELD_DEFAULT = 'defaultValue';
  CHAR_CASTS: array[0..4] of string = ('char', 'ansichar', 'widechar', 'unicodechar', 'chr');
  ORD_CASTS: array[0..8] of string = ('ord', 'byte', 'integer', 'shortint', 'smallint', 'word', 'cardinal', 'longint', 'longword');
  COMPARE_OPS: array[0..5] of string = ('=', '<>', '<', '>', '<=', '>=');
  INT_ALIASES: array[0..13] of string = ('shortint', 'smallint', 'integer', 'longint', 'byte', 'word', 'cardinal',
    'longword', 'int8', 'int16', 'int32', 'uint8', 'uint16', 'uint32');
  MIN_CONST_FAMILY = 3;
  CAST_CONST_PATTERN = '^=?[A-Za-z_]\w*\((-?\d+)\)$';
  CHAR_LITERAL_PATTERN = '^(''([^'']|'''''')''|#\d{1,5}|#\$[0-9A-Fa-f]{1,4})$';

type
  TEnumRulesScan = class  // dl:ok high-response@10b6 -- REVIEWED 2026-12-03 INT-165: one scanner class per rule family by design (V151 provider pattern); splitting it would only spread the same calls
  strict private
    FPath: string;
    FSrc: TBytes;
    FStore: ISymbolStore;
    FWantRaw: Boolean;
    FWantExplicit: Boolean;
    FWantGroup: Boolean;
    FFindings: TList<TLintFinding>;
    FEnumTypes: TDictionary<string, Boolean>;
    FEnumValues: TDictionary<string, string>;
    FDeclTypes: TDictionary<string, string>;
    FAliasNodes: TDictionary<string, TTSNode>;
    FConstValues: TDictionary<string, TList<Integer>>;
    FBareConsts: TList<TPair<string, Integer>>;
    FStoreEnum: TDictionary<string, Boolean>;
    function NodeStr(const N: TTSNode): string;
    class function BareLower(const AText: string): string; static;
    class function InList(const AText: string; const AList: array of string): Boolean; static;
    class function Unparen(const N: TTSNode): TTSNode; static;
    function SingleArg(const ACall: TTSNode): TTSNode;
    function CalleeName(const ACall: TTSNode): string;
    function IsKnownEnum(const ALowerType: string): Boolean;
    function LastIdent(const N: TTSNode): TTSNode;
    function EnumTypeOfExpr(const N: TTSNode): string;
    function IsCharLiteral(const N: TTSNode): Boolean;
    function IsOrdOfCharLiteral(const N: TTSNode): Boolean;
    function IsEnumToChar(const N: TTSNode): Boolean;
    class function TryIntText(const AText: string; out AValue: Integer): Boolean; static;
    function TryConstValue(const AText: string; out AValue: Integer): Boolean;
    procedure Emit(const ARule: string; const ANode: TTSNode; const AMsg: string);
    procedure NoteDeclType(const AName, AType: string);
    procedure CheckEnumDecl(const AEnum: TTSNode);
    procedure NoteAlias(const ADeclType: TTSNode);
    procedure NoteConst(const AConst: TTSNode);
    procedure Collect(const N: TTSNode);
    function CaseHasCharLabel(const ACase: TTSNode): Boolean;
    procedure Visit(const N: TTSNode);
    procedure ReportGroup(const AAlias: TTSNode; const AValues: TList<Integer>);
    procedure ReportGroups;
  public
    constructor Create(const APath: string; const ASrc: TBytes; const AStore: ISymbolStore;
      AWantRaw, AWantExplicit, AWantGroup: Boolean);
    destructor Destroy; override;
    function Run(const ARoot: TTSNode): TArray<TLintFinding>;
  end;

constructor TEnumRulesScan.Create(const APath: string; const ASrc: TBytes; const AStore: ISymbolStore;
  AWantRaw, AWantExplicit, AWantGroup: Boolean);
begin
  inherited Create;
  FPath:= APath;
  FSrc:= ASrc;
  FStore:= AStore;
  FWantRaw:= AWantRaw;
  FWantExplicit:= AWantExplicit;
  FWantGroup:= AWantGroup;
  FFindings:= TList<TLintFinding>.Create;
  FEnumTypes:= TDictionary<string, Boolean>.Create;
  FEnumValues:= TDictionary<string, string>.Create;
  FDeclTypes:= TDictionary<string, string>.Create;
  FAliasNodes:= TDictionary<string, TTSNode>.Create;
  FConstValues:= TDictionary<string, TList<Integer>>.Create;
  FBareConsts:= TList<TPair<string, Integer>>.Create;
  FStoreEnum:= TDictionary<string, Boolean>.Create;
end;

destructor TEnumRulesScan.Destroy;
begin
  for var LList: TList<Integer> in FConstValues.Values do LList.Free;
  FConstValues.Free;
  FBareConsts.Free;
  FAliasNodes.Free;
  FStoreEnum.Free;
  FDeclTypes.Free;
  FEnumValues.Free;
  FEnumTypes.Free;
  FFindings.Free;
  inherited;
end;

function TEnumRulesScan.NodeStr(const N: TTSNode): string;
begin
  Result:= '';
  if N.IsNull then Exit;
  var LStart: Integer:= Integer(N.StartByte);
  var LEnd: Integer:= Integer(N.EndByte);
  if (LEnd <= LStart) or (LStart < 0) or (LEnd > Length(FSrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(FSrc, LStart, LEnd - LStart);
end;

class function TEnumRulesScan.BareLower(const AText: string): string;
begin
  Result:= Trim(AText);
  var LDot: Integer:= LastDelimiter('.', Result);
  if LDot > 0 then Result:= Copy(Result, LDot + 1, MaxInt);
  Result:= LowerCase(Result);
end;

class function TEnumRulesScan.InList(const AText: string; const AList: array of string): Boolean;
begin
  Result:= False;
  for var LItem: string in AList do
    if SameText(AText, LItem) then Exit(True);
end;

class function TEnumRulesScan.Unparen(const N: TTSNode): TTSNode;
begin
  Result:= N;
  while not Result.IsNull and (Result.NodeType = 'exprParens') and (Result.NamedChildCount = 1) do
    Result:= Result.NamedChild(0);
end;

function TEnumRulesScan.SingleArg(const ACall: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LArgs: TTSNode:= ACall.ChildByField('args');
  if not LArgs.IsNull and (LArgs.NamedChildCount = 1) then Result:= Unparen(LArgs.NamedChild(0));
end;

function TEnumRulesScan.CalleeName(const ACall: TTSNode): string;
begin
  Result:= '';
  if ACall.IsNull or (ACall.NodeType <> 'exprCall') then Exit;
  var LEntity: TTSNode:= ACall.ChildByField('entity');
  if not LEntity.IsNull and (LEntity.NodeType = 'identifier') then Result:= Trim(NodeStr(LEntity));
end;

function TEnumRulesScan.IsKnownEnum(const ALowerType: string): Boolean;
begin
  if ALowerType = '' then Exit(False);
  if FEnumTypes.ContainsKey(ALowerType) then Exit(True);
  if FStore = nil then Exit(False);
  if FStoreEnum.TryGetValue(ALowerType, Result) then Exit;
  var LCount: Integer:= 0;
  for var LSym: TSymbol in NamedInReach(FStore, FStore.FindFileIdByPath(FPath), ALowerType) do
    if (LSym.Kind = skEnum) and SameText(LSym.Name, ALowerType) then Inc(LCount);
  Result:= LCount = 1;
  FStoreEnum.Add(ALowerType, Result);
end;

function TEnumRulesScan.LastIdent(const N: TTSNode): TTSNode;
begin
  Result:= Unparen(N);
  if Result.IsNull then Exit;
  if Result.NodeType = 'exprDot' then Result:= Result.ChildByField('rhs');
  if Result.IsNull or (Result.NodeType <> 'identifier') then Result:= Default(TTSNode);
end;

function TEnumRulesScan.EnumTypeOfExpr(const N: TTSNode): string;
begin
  Result:= '';
  var LId: TTSNode:= LastIdent(N);
  if LId.IsNull then Exit;
  var LName: string:= LowerCase(Trim(NodeStr(LId)));
  if FEnumValues.TryGetValue(LName, Result) then Exit;
  var LType: string;
  if FDeclTypes.TryGetValue(LName, LType) and IsKnownEnum(LType) then Result:= LType;
end;

function TEnumRulesScan.IsCharLiteral(const N: TTSNode): Boolean;
begin
  var LNode: TTSNode:= Unparen(N);
  Result:= not LNode.IsNull and (LNode.NodeType = 'literalString')
    and TRegEx.IsMatch(Trim(NodeStr(LNode)), CHAR_LITERAL_PATTERN);
end;

function TEnumRulesScan.IsOrdOfCharLiteral(const N: TTSNode): Boolean;
begin
  Result:= False;
  var LNode: TTSNode:= Unparen(N);
  if LNode.IsNull or (LNode.NodeType <> 'exprCall') or not InList(CalleeName(LNode), ORD_CASTS) then Exit;
  Result:= IsCharLiteral(SingleArg(LNode));
end;

function TEnumRulesScan.IsEnumToChar(const N: TTSNode): Boolean;
begin
  Result:= False;
  var LNode: TTSNode:= Unparen(N);
  if LNode.IsNull or (LNode.NodeType <> 'exprCall') or not InList(CalleeName(LNode), CHAR_CASTS) then Exit;
  var LArg: TTSNode:= SingleArg(LNode);
  if LArg.IsNull then Exit;
  if (LArg.NodeType = 'exprCall') and InList(CalleeName(LArg), ORD_CASTS) then LArg:= SingleArg(LArg);
  Result:= (not LArg.IsNull) and (EnumTypeOfExpr(LArg) <> '');
end;

class function TEnumRulesScan.TryIntText(const AText: string; out AValue: Integer): Boolean;
begin
  var LText: string:= StringReplace(Trim(AText), ' ', '', [rfReplaceAll]);
  if StartsText('=', LText) then Delete(LText, 1, 1);
  Result:= TryStrToInt(LText, AValue);
end;

{ An integer literal, or SmallInt(-3) -- a cast of one (the untyped const family of MSCTYPES.PAS). }
function TEnumRulesScan.TryConstValue(const AText: string; out AValue: Integer): Boolean;
begin
  var LMatch: TMatch:= TRegEx.Match(StringReplace(Trim(AText), ' ', '', [rfReplaceAll]), CAST_CONST_PATTERN);
  Result:= if LMatch.Success then TryStrToInt(LMatch.Groups[1].Value, AValue) else TryIntText(AText, AValue);
end;

procedure TEnumRulesScan.Emit(const ARule: string; const ANode: TTSNode; const AMsg: string);
begin
  var LFinding: TLintFinding:= Default(TLintFinding);
  LFinding.RuleId:= ARule;
  LFinding.Severity:= SEVERITY;
  LFinding.FilePath:= FPath;
  LFinding.StartLine:= Integer(ANode.StartPoint.row) + 1;
  LFinding.StartCol:= TAstParseCache.CharCol(FPath, ANode.StartPoint);
  LFinding.EndLine:= Integer(ANode.EndPoint.row) + 1;
  LFinding.EndCol:= TAstParseCache.CharCol(FPath, ANode.EndPoint);
  LFinding.Message:= AMsg;
  FFindings.Add(LFinding);
end;

procedure TEnumRulesScan.NoteDeclType(const AName, AType: string);
begin
  var LOld: string;
  if FDeclTypes.TryGetValue(AName, LOld) then
  begin
    if LOld <> AType then FDeclTypes[AName]:= '';
  end
  else
    FDeclTypes.Add(AName, AType);
end;

procedure TEnumRulesScan.CheckEnumDecl(const AEnum: TTSNode);
begin
  var LParent: TTSNode:= AEnum.Parent;
  while not LParent.IsNull and (LParent.NodeType <> 'declType') do LParent:= LParent.Parent;
  if LParent.IsNull then Exit;
  var LTypeName: string:= Trim(NodeStr(LParent.ChildByField(FIELD_NAME)));
  var LOrdinal: Integer:= 0;  { the place of the value in the list; up to the first value that is off it is also the natural value }
  var LFirstOff: string:= '';
  for var LIdx: Integer:= 0 to AEnum.NamedChildCount - 1 do
  begin
    var LVal: TTSNode:= AEnum.NamedChild(LIdx);
    if LVal.NodeType <> 'declEnumValue' then Continue;
    FEnumValues.AddOrSetValue(LowerCase(Trim(NodeStr(LVal.ChildByField(FIELD_NAME)))), LowerCase(LTypeName));
    var LExplicit: TTSNode:= LVal.ChildByField(FIELD_VALUE);
    if not LExplicit.IsNull then
    begin
      var LNumber: Integer;
      var LParsed: Boolean:= TryIntText(NodeStr(LExplicit), LNumber);
      if not (LParsed and (LNumber = LOrdinal)) and (LFirstOff = '') then
        LFirstOff:= Trim(NodeStr(LVal));
    end;
    Inc(LOrdinal);
  end;
  FEnumTypes.AddOrSetValue(LowerCase(LTypeName), True);
  if FWantExplicit and (LFirstOff <> '') then
    Emit(RULE_ENUM_EXPLICIT_VALUES, LParent, Format('%s has explicit enum values (%s): an enum whose values are ' +
      'not the natural ordinals 0..n carries no RTTI, so GetEnumName, TValue, published properties and ' +
      'component streaming cannot use it. Declare it contiguous from 0 and fill the gaps with named fillers.',
      [LTypeName, LFirstOff]));
end;

procedure TEnumRulesScan.NoteAlias(const ADeclType: TTSNode);
begin
  { type X (strong alias) has a kType child; the target is the LAST child of node type 'type' }
  var LTarget: TTSNode:= Default(TTSNode);
  for var LIdx: Integer:= 0 to ADeclType.NamedChildCount - 1 do
    if ADeclType.NamedChild(LIdx).NodeType = FIELD_TYPE then LTarget:= ADeclType.NamedChild(LIdx);
  var LBase: string:= LowerCase(Trim(NodeStr(LTarget)));
  if not InList(LBase, INT_ALIASES) then Exit;
  var LName: string:= LowerCase(Trim(NodeStr(ADeclType.ChildByField(FIELD_NAME))));
  if LName <> '' then FAliasNodes.AddOrSetValue(LName, ADeclType);
end;

procedure TEnumRulesScan.NoteConst(const AConst: TTSNode);
begin
  var LType: string:= BareLower(NodeStr(AConst.ChildByField(FIELD_TYPE)));
  var LValNode: TTSNode:= AConst.ChildByField(FIELD_DEFAULT);
  if LValNode.IsNull then Exit;
  var LNumber: Integer;
  if not TryConstValue(NodeStr(LValNode), LNumber) then Exit;
  if LType = '' then
  begin
    FBareConsts.Add(TPair<string, Integer>.Create(LowerCase(Trim(NodeStr(AConst.ChildByField(FIELD_NAME)))), LNumber));
    Exit;
  end;
  var LList: TList<Integer>;
  if not FConstValues.TryGetValue(LType, LList) then
  begin
    LList:= TList<Integer>.Create;
    FConstValues.Add(LType, LList);
  end;
  LList.Add(LNumber);
end;

procedure TEnumRulesScan.Collect(const N: TTSNode);
begin
  if N.IsNull then Exit;
  var LType: string:= N.NodeType;
  if LType = 'declEnum' then CheckEnumDecl(N)
  else if LType = 'declType' then NoteAlias(N)
  else if LType = 'declConst' then NoteConst(N)
  else if (LType = 'declVar') or (LType = 'declArg') or (LType = 'declField') then  // dl:ok duplicate-code@bbff -- REVIEWED 2026-12-03 INT-165: sibling rule-lane scaffolding (per-lane provider pattern); merging lanes is a refactor of its own, not part of the 1.65 integration
  begin
    var LTypeNode: TTSNode:= N.ChildByField(FIELD_TYPE);
    if not LTypeNode.IsNull then
    begin
      var LTypeStart: Integer:= Integer(LTypeNode.StartByte);
      var LTypeName: string:= BareLower(NodeStr(LTypeNode));
      for var LIdx: Integer:= 0 to N.NamedChildCount - 1 do
      begin
        var LChild: TTSNode:= N.NamedChild(LIdx);
        if (LChild.NodeType = 'identifier') and (Integer(LChild.StartByte) < LTypeStart) then
          NoteDeclType(LowerCase(Trim(NodeStr(LChild))), LTypeName);
      end;
    end;
  end;
  for var LIdx: Integer:= 0 to N.NamedChildCount - 1 do Collect(N.NamedChild(LIdx));
end;

function TEnumRulesScan.CaseHasCharLabel(const ACase: TTSNode): Boolean;
begin
  Result:= False;
  for var LIdx: Integer:= 0 to ACase.NamedChildCount - 1 do
  begin
    var LBranch: TTSNode:= ACase.NamedChild(LIdx);
    if LBranch.NodeType <> 'caseCase' then Continue;
    var LLabel: TTSNode:= LBranch.ChildByField('label');
    if LLabel.IsNull then Continue;
    for var LJdx: Integer:= 0 to LLabel.NamedChildCount - 1 do
      if IsCharLiteral(LLabel.NamedChild(LJdx)) then Exit(True);
  end;
end;

procedure TEnumRulesScan.Visit(const N: TTSNode);
begin
  if N.IsNull then Exit;
  var LType: string:= N.NodeType;
  if LType = 'exprCall' then
  begin
    if IsKnownEnum(LowerCase(CalleeName(N))) and IsOrdOfCharLiteral(SingleArg(N)) then
      Emit(RULE_ENUM_RAW_LITERAL, N, Format('%s builds an enum from the code of a character literal -- name the ' +
        'enum member (or use one mapping routine) instead.', [Trim(NodeStr(N))]));
  end
  else if (LType = 'exprBinary') or (LType = 'assignment') then
  begin
    var LLeft: TTSNode:= N.ChildByField('lhs');
    var LRight: TTSNode:= N.ChildByField('rhs');
    var LOk: Boolean:= LType = 'assignment';
    if not LOk then LOk:= InList(Trim(NodeStr(N.ChildByField('operator'))), COMPARE_OPS);
    if LOk and ((IsEnumToChar(LLeft) and IsCharLiteral(LRight)) or (IsCharLiteral(LLeft) and IsEnumToChar(LRight))) then
      Emit(RULE_ENUM_RAW_LITERAL, N, Format('%s ties an enum value to a raw character literal -- name the enum ' +
        'member instead; the letter is a storage code, not the value.', [Trim(NodeStr(N))]));
  end
  else if LType = 'case' then
  begin
    var LSelector: TTSNode:= Default(TTSNode);
    for var LIdx: Integer:= 0 to N.NamedChildCount - 1 do
    begin
      var LChild: TTSNode:= N.NamedChild(LIdx);
      if StartsText('k', LChild.NodeType) or (LChild.NodeType = 'caseCase') then Continue;
      LSelector:= LChild;
      Break;
    end;
    if CaseHasCharLabel(N) and IsEnumToChar(LSelector) then
      Emit(RULE_ENUM_RAW_LITERAL, N, Format('case %s of ... with character labels ties an enum value to raw ' +
        'character codes -- case on the enum value itself.', [Trim(NodeStr(LSelector))]));
  end;
  for var LIdx: Integer:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(LIdx));
end;

procedure TEnumRulesScan.ReportGroup(const AAlias: TTSNode; const AValues: TList<Integer>);
begin
  if AValues.Count < MIN_CONST_FAMILY then Exit;
  var LSorted: TArray<Integer>:= AValues.ToArray;
  TArray.Sort<Integer>(LSorted);
  for var LIdx: Integer:= 1 to High(LSorted) do
    if Int64(LSorted[LIdx]) - LSorted[LIdx - 1] <> 1 then Exit;
  Emit(RULE_CONST_GROUP_ENUM, AAlias, Format('%s is an integer alias with %d consts covering %d..%d without a ' +
    'gap: that is an enum in disguise -- declare an enum (contiguous from 0, fillers for the gaps).',
    [Trim(NodeStr(AAlias.ChildByField(FIELD_NAME))), AValues.Count, LSorted[0], LSorted[High(LSorted)]]));
end;

procedure TEnumRulesScan.ReportGroups;
begin
  for var LPair: TPair<string, TTSNode> in FAliasNodes do
  begin
    var LValues: TList<Integer>:= TList<Integer>.Create;
    try
      var LTyped: TList<Integer>;
      if FConstValues.TryGetValue(LPair.Key, LTyped) then LValues.AddRange(LTyped);
      for var LBare: TPair<string, Integer> in FBareConsts do
        if StartsText(LPair.Key + '_', LBare.Key) then LValues.Add(LBare.Value);
      ReportGroup(LPair.Value, LValues);
    finally
      LValues.Free;
    end;
  end;
end;

function TEnumRulesScan.Run(const ARoot: TTSNode): TArray<TLintFinding>;
begin
  Collect(ARoot);
  if FWantRaw then Visit(ARoot);
  if FWantGroup then ReportGroups;
  Result:= FFindings.ToArray;
end;

function RuleOn(const ACtx: TV151FileCtx; const ARuleId: string): Boolean;
begin
  Result:= (SameText(ACtx.NarrowRule, ARuleId) or ACtx.Cfg.IsEnabled(ARuleId)) and ACtx.Wants(ARuleId);
end;

class procedure TV165EnumRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_ENUM_RAW_LITERAL, CATEGORY_BUGS, SEVERITY, 'An enum value read as a character (Char / ' +
    'AnsiChar / Chr, with or without Ord) and compared with, case''d over or assigned a char literal, or an enum ' +
    'cast from the ordinal of a char literal: name the enum member. The integer-literal shapes are ' +
    'enum-ordinal-cast''s. OFF by default', False));
  ADecls.Add(V151Rule(RULE_ENUM_EXPLICIT_VALUES, CATEGORY_BUGS, SEVERITY, 'An enum declaration whose explicit values ' +
    'are not the natural ordinals 0..n ((Elem1 = -2, Elem2 = 0) or (a = 1, b)): the enum carries no RTTI, so ' +
    'GetEnumName, TValue, published properties and streaming cannot use it. OFF by default', False));
  ADecls.Add(V151Rule(RULE_CONST_GROUP_ENUM, CATEGORY_REFACTOR, SEVERITY, 'An integer type alias (TLevel = type ' +
    'SmallInt) with a gapless family of 3 or more integer consts in the same unit (typed X: TLevel = 2, or named TLevel_X = SmallInt(2)): an enum in disguise. ' +
    'OFF by default', False));
end;

class function TV165EnumRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LRaw: Boolean:= RuleOn(ACtx, RULE_ENUM_RAW_LITERAL);
  var LExplicit: Boolean:= RuleOn(ACtx, RULE_ENUM_EXPLICIT_VALUES);
  var LGroup: Boolean:= RuleOn(ACtx, RULE_CONST_GROUP_ENUM);
  if not (LRaw or LExplicit or LGroup) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LScan: TEnumRulesScan:= TEnumRulesScan.Create(ACtx.Path, LParsed.Src, ACtx.Store, LRaw, LExplicit, LGroup);
  try
    Result:= LScan.Run(LParsed.Tree.RootNode);
  finally
    LScan.Free;
  end;
end;

class function TV165EnumRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@14e2 -- REVIEWED 2026-12-02 v165 ENUMRULES: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165EnumRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@ab54 -- REVIEWED 2026-12-02 v165 ENUMRULES: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165EnumRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@f69a -- REVIEWED 2026-12-02 v165 ENUMRULES: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
