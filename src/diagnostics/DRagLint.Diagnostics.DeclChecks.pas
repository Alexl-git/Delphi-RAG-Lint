unit DRagLint.Diagnostics.DeclChecks;

{ Clippy-parity wave (plan 2026-10-27-clippy-rules-plan.md), lane L7.
  Rules (all OFF by default; ids/catalog/gate registered by L0):
    missing-const-param   : a by-value parameter of a managed type (string, interface,
                            dynamic array, Variant) that the routine never assigns,
                            never hands to a modifying intrinsic / same-unit routine
                            with a var parameter, and never takes the address of.
    local-shadows-field   : a local (or inline) var, or a parameter, named like a field (a local: or a property) of the method's
                            own class or of an ancestor declared in the same file.
    method-could-be-static: a plain method whose body touches nothing of its class.
  Pure AST, same-file class knowledge: a class whose ancestry leaves the file is skipped by
  method-could-be-static instead of guessed at. 1.67 FP-F1: missing-const-param skips a method
  that may implement an interface method (its parameter modifiers are the interface's); an
  interface declared in this file answers by its members, one declared elsewhere by AStore
  (any interface type declaring a member of that name), and with no store the method is
  skipped. method-could-be-static skips a method whose declaration carries an RTTI
  attribute ([Test], [Setup] ...): RTTI finds it on an instance. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Config
  ;

type
  /// <summary>Checker for the missing-const-param, local-shadows-field and method-could-be-static rules.</summary>
  /// <remarks>
  /// Stateless; thread-safe. Called from DoLint and DoLintAll behind
  /// LintRuleWants(rule, LINT_GATE_DECL). Skips (never reports) virtual, override,
  /// dynamic, message, abstract and external methods, event handlers (first parameter
  /// named Sender) and methods whose address is taken anywhere in the file.
  /// missing-const-param also skips a method that may implement an interface method;
  /// method-could-be-static also skips a method declared with an RTTI attribute.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDeclChecker = class
  public
    /// <summary>Runs the DeclChecks rules against one source file.</summary>
    /// <param name="AFile">Absolute path to the .pas/.inc source file.</param>
    /// <param name="ACfg">Effective lint configuration (unused by these rules).</param>
    /// <param name="AStore">Optional symbol store; nil when the run has no index. Consulted only by
    /// missing-const-param, for the members of an interface declared outside the file.</param>
    /// <param name="AFileId">File id within AStore (ignored when AStore is nil).</param>
    /// <returns>One finding per violation; empty when clean or unparsable. The CLI filters by --rule.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.DeclChecks.TDeclRun.Create, DRagLint.Diagnostics.DeclChecks.TDeclRun.Run, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; Run.Run(PF.Tree.RootNode)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.DeclChecks.TDeclRun.Create"/>
    /// <seealso cref="DRagLint.Diagnostics.DeclChecks.TDeclRun.Run"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ACfg: TLintConfig;
      const AStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding,
  DRagLint.Lint.InReach,
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  ;

const
  { Intrinsics / RTL routines that write through a var parameter. }
  MODIFYING_CALLS: array[0..21] of string = (
    'inc', 'dec', 'setlength', 'delete', 'insert', 'include', 'exclude', 'val', 'move',
    'fillchar', 'read', 'readln', 'str', 'uniquestring', 'setstring', 'swap', 'exchange',
    'zeromemory', 'fillmemory', 'copymemory', 'sort', 'reverse');
  { Members every class inherits from TObject / TPersistent / TInterfacedObject. }
  ROOT_MEMBERS: array[0..28] of string = (
    'free', 'classname', 'classtype', 'inheritsfrom', 'tostring', 'destroy', 'create',
    'gethashcode', 'equals', 'fieldaddress', 'methodaddress', 'dispatch', 'disposeof',
    'beforedestruction', 'afterconstruction', 'classparent', 'instancesize', 'classnameis',
    'unitname', 'getinterface', 'safecallexception', 'newinstance', 'freeinstance',
    'cleanupinstance', 'defaulthandler', 'assign', 'assignto', 'getowner', 'queryinterface');
  ROOT_CLASSES: array[0..2] of string = ('tobject', 'tinterfacedobject', 'tpersistent');
  MANAGED_TYPES: array[0..10] of string = (
    'string', 'ansistring', 'unicodestring', 'widestring', 'rawbytestring', 'utf8string',
    'variant', 'olevariant', 'tbytes', 'tstringdynarray', 'iinterface');
  MAX_CHAIN = 16;

type
  TClassInfo = class
  public
    Parents : TList<string>;
    HasIntf : Boolean;
    Members : TDictionary<string, Boolean>;
    Fields  : TDictionary<string, Boolean>;
    Props   : TDictionary<string, Boolean>;
    Shared  : TDictionary<string, Boolean>;  { class vars and class properties: what a class method can reach }
    NoStatic: TDictionary<string, Boolean>;
    NoConst : TDictionary<string, Boolean>;
    IsPlainRecord: Boolean;
    IntfNames: TList<string>;
    constructor Create;
    destructor Destroy; override;
  end;

  TDeclRun = class  // dl:ok high-response@4211 -- REVIEWED 2026-11-21 SLZ-S04: RFC 95; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  strict private
    FFile      : string;
    FSrc       : TBytes;
    FFindings  : TList<TLintFinding>;
    FClasses   : TObjectDictionary<string, TClassInfo>;
    FIntfs     : TObjectDictionary<string, TClassInfo>;
    FAddrTaken : TDictionary<string, Boolean>;
    FVarRoutine: TDictionary<string, Boolean>;
    FStore     : ISymbolStore;
    FFileId    : Int64;
    FIntfMember: TDictionary<string, Boolean>;
    function NodeStr(const N: TTSNode): string;
    procedure EmitAt(const N: TTSNode; const ARule, AMsg, ASev: string);
    function LowerText(const N: TTSNode): string;
    class function IsDotRhs(const N: TTSNode): Boolean; static;
    function RootName(const N: TTSNode): string;
    function IsLeafSelf(const N: TTSNode): Boolean;
    class function StripGeneric(const S: string): string; static;
    class function LastSegment(const S: string): string; static;
    class function IsManagedType(const AType: string): Boolean; static;
    class function PlainRecordText(const ADeclText: string): Boolean; static;
    function IsPlainRecordType(const ATy: TTSNode): Boolean;
    function IsClassNamedLikeIntf(const ATy: TTSNode): Boolean;
    class function IsInterfaceName(const S: string): Boolean; static;
    class function HasKeyword(const N: TTSNode; const AKinds: array of string): Boolean; static;
    procedure NoteAddr(const N: TTSNode);
    procedure CollectAddrTaken(const N: TTSNode);
    procedure CollectVarRoutines(const N: TTSNode);
    procedure CollectClasses(const N: TTSNode);
    procedure ReadClass(const ACls: TTSNode; AInfo: TClassInfo);
    procedure ReadMember(const N: TTSNode; AInfo: TClassInfo; APublished: Boolean);
    procedure AddVarNames(const N: TTSNode; AInfo: TClassInfo);
    function ClassOf(const AHdr: TTSNode; out AMethod: string): TClassInfo;
    function ChainKnown(AInfo: TClassInfo; ADepth: Integer): Boolean;
    procedure AddShared(const N: TTSNode; AInfo: TClassInfo);
    procedure KeepShared(AInfo: TClassInfo; AFields: TDictionary<string, Boolean>);
    procedure ChainCollect(AInfo: TClassInfo; ADepth: Integer;
      AMembers, AFields: TDictionary<string, Boolean>);
    procedure ScanUse(const N: TTSNode; AHdrStart: Cardinal; AMod, AUsed: TDictionary<string, Boolean>);
    procedure ScanStatic(const N: TTSNode; AMembers: TDictionary<string, Boolean>;
      var ABad: Boolean; var AIds: Integer);
    procedure ScanNestedStatic(const ADef: TTSNode; AMembers: TDictionary<string, Boolean>;
      var ABad: Boolean; var AIds: Integer);
    procedure ScanLocals(const N: TTSNode; AFields: TDictionary<string, Boolean>);
    function FirstArgIsSender(const AArgs: TTSNode): Boolean;
    function IntfDeclares(const AIntf, AMethod: string; ADepth: Integer; var AUnknown: Boolean): Boolean;
    function StoreIntfMember(const AIntf, AMember: string): Boolean;
    function MayImplementIntf(AInfo: TClassInfo; const AMethod, AMethodText: string): Boolean;
    procedure CheckConst(const ADef, AHdr: TTSNode; AInfo: TClassInfo; const AMethod: string);
    procedure ScanParams(const AHdr: TTSNode; AFields: TDictionary<string, Boolean>);
    procedure CheckShadow(const ADef: TTSNode; AInfo: TClassInfo);
    procedure CheckStatic(const ADef, AHdr: TTSNode; AInfo: TClassInfo; const AMethod: string);
    procedure Visit(const N: TTSNode; AOuter: TClassInfo);
  public
    constructor Create(const AFile: string; const ASrc: TBytes; const AStore: ISymbolStore; AFileId: Int64);
    destructor Destroy; override;
    function Run(const ARoot: TTSNode): TArray<TLintFinding>;
  end;

{ ---------------------------------------------------------------- TClassInfo }

constructor TClassInfo.Create;
begin
  inherited Create;
  Parents := TList<string>.Create;
  Members := TDictionary<string, Boolean>.Create;
  Fields  := TDictionary<string, Boolean>.Create;
  Props   := TDictionary<string, Boolean>.Create;
  Shared  := TDictionary<string, Boolean>.Create;
  NoStatic:= TDictionary<string, Boolean>.Create;
  NoConst := TDictionary<string, Boolean>.Create;
  IntfNames:= TList<string>.Create;
end;

destructor TClassInfo.Destroy;
begin
  IntfNames.Free;
  Parents.Free;
  Members.Free;
  Fields.Free;
  Shared.Free;
  Props.Free;
  NoStatic.Free;
  NoConst.Free;
  inherited Destroy;
end;

{ ------------------------------------------------------------------ TDeclRun }

constructor TDeclRun.Create(const AFile: string; const ASrc: TBytes; const AStore: ISymbolStore; AFileId: Int64);
begin
  inherited Create;
  FFile      := AFile;
  FSrc       := ASrc;
  FStore     := AStore;
  FFileId    := AFileId;
  FFindings  := TList<TLintFinding>.Create;
  FClasses   := TObjectDictionary<string, TClassInfo>.Create([doOwnsValues]);
  FIntfs     := TObjectDictionary<string, TClassInfo>.Create([doOwnsValues]);
  FAddrTaken := TDictionary<string, Boolean>.Create;
  FVarRoutine:= TDictionary<string, Boolean>.Create;
  FIntfMember:= TDictionary<string, Boolean>.Create;
end;

destructor TDeclRun.Destroy;
begin
  FFindings.Free;
  FIntfMember.Free;
  FIntfs.Free;
  FClasses.Free;
  FAddrTaken.Free;
  FVarRoutine.Free;
  inherited Destroy;
end;

function TDeclRun.NodeStr(const N: TTSNode): string;
var
  S, L: Integer;
begin
  Result:= '';
  if N.IsNull then Exit;
  S:= Integer(N.StartByte);
  L:= Integer(N.EndByte) - S;
  if (L <= 0) or (S < 0) or (S + L > Length(FSrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(FSrc, S, L);
end;

function TDeclRun.LowerText(const N: TTSNode): string;
begin
  Result:= LowerCase(StringReplace(Trim(NodeStr(N)), ' ', '', [rfReplaceAll]));
end;

procedure TDeclRun.EmitAt(const N: TTSNode; const ARule, AMsg, ASev: string);
var
  P: TTSPoint;
  F: TLintFinding;
begin
  P:= N.StartPoint;
  F:= Default(TLintFinding);
  F.RuleId   := ARule;
  F.Severity := ASev;
  F.Message  := AMsg;
  F.FilePath := FFile;
  F.StartLine:= Integer(P.Row) + 1;
  F.StartCol := TAstParseCache.CharCol(F.FilePath, P); { 1.52 BK-COLS2: character column }
  F.EndLine  := F.StartLine;
  F.EndCol   := F.StartCol + Length(Trim(NodeStr(N)));
  FFindings.Add(F);
end;

class function TDeclRun.StripGeneric(const S: string): string;
var
  P: Integer;
begin
  P:= Pos('<', S);
  Result:= if P > 0 then Copy(S, 1, P - 1) else S;
end;

class function TDeclRun.LastSegment(const S: string): string;
var
  P: Integer;
begin
  P:= LastDelimiter('.', S);
  Result:= if P > 0 then Copy(S, P + 1, MaxInt) else S;
end;

{ I + uppercase letter + identifier characters: the Delphi interface naming convention. }
class function TDeclRun.IsInterfaceName(const S: string): Boolean;
var
  T: string;
  I: Integer;
begin
  T:= LastSegment(StripGeneric(S));
  Result:= (Length(T) > 1) and (T[1] = 'I') and CharInSet(T[2], ['A'..'Z']);
  if not Result then Exit;
  for I:= 2 to Length(T) do
    if not IsNameChar(T[I]) then Exit(False);
end;

class function TDeclRun.IsManagedType(const AType: string): Boolean;
var
  T: string;
begin
  T:= LowerCase(StringReplace(Trim(AType), ' ', '', [rfReplaceAll]));
  if T = '' then Exit(False);
  if StartsStr('string[', T) then Exit(False);
  Result:= MatchStr(LastSegment(T), MANAGED_TYPES) or StartsStr('arrayof', T)
    or StartsStr('tarray<', T) or StartsStr('ansistring(', T)
    or IsInterfaceName(Trim(AType));
end;

{ ADeclText is the lower-cased, blank-free text of a declType: a plain record (not packed-helper, not one with
  a method / operator / constructor that could modify Self) is passed by value as a copy, so a read-only record
  param should be const. v163 B5. }
class function TDeclRun.PlainRecordText(const ADeclText: string): Boolean;
var
  Body, Word: string;
begin
  Body:= Copy(ADeclText, Pos('=', ADeclText) + 1, MaxInt);
  if StartsStr('packed', Body) then Delete(Body, 1, Length('packed'));
  Result:= StartsStr('record', Body) and (not StartsStr('recordhelper', Body));
  for Word in ['procedure', 'function', 'constructor', 'destructor', 'operator'] do
    if ContainsStr(Body, Word) then Exit(False);
end;

function TDeclRun.IsPlainRecordType(const ATy: TTSNode): Boolean;
var
  Info: TClassInfo;
begin
  Result:= FClasses.TryGetValue(LastSegment(StripGeneric(LowerText(ATy))), Info) and Info.IsPlainRecord;
end;

{ 2.18: `IStatus = class(IVersioned)` of Firebird.pas: a class with the name of an interface has no reference count. }
function TDeclRun.IsClassNamedLikeIntf(const ATy: TTSNode): Boolean;
var
  Info: TClassInfo;
begin
  var Name: string:= Trim(NodeStr(ATy));
  if not IsInterfaceName(Name) then Exit(False);
  Name:= StripGeneric(Name);
  if FClasses.TryGetValue(LowerCase(LastSegment(Name)), Info) then Exit(not Info.IsPlainRecord);
  Result:= (FStore <> nil) and not FIntfs.ContainsKey(LowerCase(LastSegment(Name))) and (CategoryInReach(FStore, Name, FFileId) = tcClass);
end;

class function TDeclRun.HasKeyword(const N: TTSNode; const AKinds: array of string): Boolean;
var
  I, J: Integer;
  C   : TTSNode;
begin
  Result:= False;
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    C:= N.NamedChild(I);
    if MatchStr(C.NodeType, AKinds) then Exit(True);
    if C.NodeType = 'procAttribute' then
      for J:= 0 to C.NamedChildCount - 1 do
        if MatchStr(C.NamedChild(J).NodeType, AKinds) then Exit(True);
  end;
end;

class function TDeclRun.IsDotRhs(const N: TTSNode): Boolean;
var
  P, R: TTSNode;
begin
  P:= N.Parent;
  if P.IsNull or (P.NodeType <> 'exprDot') then Exit(False);
  R:= P.ChildByField('rhs');
  Result:= (not R.IsNull) and (R.StartByte = N.StartByte) and (R.EndByte = N.EndByte);
end;

function TDeclRun.IsLeafSelf(const N: TTSNode): Boolean;
begin
  Result:= (N.ChildCount = 0) and SameText(Trim(NodeStr(N)), 'self');
end;

{ Root identifier of an lvalue/operand path: S, S[i], S.F, S^, (S). Lower case, or ''. }
function TDeclRun.RootName(const N: TTSNode): string;
var
  C: TTSNode;
begin
  Result:= '';
  C:= N;
  while not C.IsNull do
  begin
    if C.NodeType = 'identifier' then Exit(LowerText(C));
    if C.NodeType = 'exprDot' then C:= C.ChildByField('lhs')
    else if C.NodeType = 'exprUnary' then C:= C.ChildByField('operand')
    else if C.NodeType = 'exprCall' then C:= C.ChildByField('entity')
    else if MatchStr(C.NodeType, ['exprSubscript', 'exprBrackets', 'exprParens']) then
    begin
      if C.NamedChildCount = 0 then Exit;
      C:= C.NamedChild(0);
    end
    else Exit;
  end;
end;

{ ------------------------------------------------------------- pass 1: facts }

procedure TDeclRun.NoteAddr(const N: TTSNode);
var
  Nm: string;
begin
  if N.IsNull then Exit;
  Nm:= LastSegment(LowerText(N));
  if Nm <> '' then FAddrTaken.AddOrSetValue(Nm, True);
end;

{ Names handed around as values: @X, bare identifier arguments, rhs of an assignment. }
procedure TDeclRun.CollectAddrTaken(const N: TTSNode);
var
  I   : Integer;
  Node: TTSNode;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'exprCall' then
  begin
    Node:= N.ChildByField('args');
    if not Node.IsNull then
      for I:= 0 to Node.NamedChildCount - 1 do
        if MatchStr(Node.NamedChild(I).NodeType, ['identifier', 'exprDot']) then
          NoteAddr(Node.NamedChild(I));
  end
  else if N.NodeType = 'assignment' then
  begin
    Node:= N.ChildByField('rhs');
    if (not Node.IsNull) and MatchStr(Node.NodeType, ['identifier', 'exprDot']) then
      NoteAddr(Node);
  end
  else if (N.NodeType = 'exprUnary') and (N.NamedChildCount > 1)
          and (N.NamedChild(0).NodeType = 'kAt') then
    NoteAddr(N.NamedChild(1));
  for I:= 0 to N.NamedChildCount - 1 do CollectAddrTaken(N.NamedChild(I));
end;

{ True when any declArg of AArgs carries a var/out modifier. }
function HasVarParam(const AArgs: TTSNode): Boolean;
var
  I, J: Integer;
  Arg : TTSNode;
begin
  Result:= False;
  if AArgs.IsNull then Exit;
  for I:= 0 to AArgs.NamedChildCount - 1 do
  begin
    Arg:= AArgs.NamedChild(I);
    if Arg.NodeType <> 'declArg' then Continue;
    for J:= 0 to Arg.NamedChildCount - 1 do
      if MatchStr(Arg.NamedChild(J).NodeType, ['kVar', 'kOut']) then Exit(True);
  end;
end;

{ Bare names of routines that declare a var/out parameter: passing a value
  parameter to one of them is a modification. }
procedure TDeclRun.CollectVarRoutines(const N: TTSNode);
var
  I : Integer;
  Nm: string;
begin
  if N.IsNull then Exit;
  if (N.NodeType = 'declProc') and HasVarParam(N.ChildByField('args')) then
  begin
    Nm:= LastSegment(LowerText(N.ChildByField('name')));
    if Nm <> '' then FVarRoutine.AddOrSetValue(Nm, True);
  end;
  for I:= 0 to N.NamedChildCount - 1 do CollectVarRoutines(N.NamedChild(I));
end;

procedure TDeclRun.AddVarNames(const N: TTSNode; AInfo: TClassInfo);
var
  I: Integer;
  C: TTSNode;
begin
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    C:= N.NamedChild(I);
    { N31 F7: `[Weak] FStore: ISymbolStore;` -- the attribute comes before the names; skip it, a
      field it hides was reported as unused and the method made static (E2124) }
    if C.NodeType = 'rttiAttributes' then Continue;
    if C.NodeType <> 'identifier' then Break;
    AInfo.Members.AddOrSetValue(LowerText(C), True);
    AInfo.Fields.AddOrSetValue(LowerText(C), True);
  end;
end;

procedure TDeclRun.AddShared(const N: TTSNode; AInfo: TClassInfo);
var
  I: Integer;
begin
  for I:= 0 to N.NamedChildCount - 1 do
    if N.NamedChild(I).NodeType = 'identifier' then AInfo.Shared.AddOrSetValue(LowerText(N.NamedChild(I)), True);
end;

procedure TDeclRun.ReadMember(const N: TTSNode; AInfo: TClassInfo; APublished: Boolean);
var
  I   : Integer;
  Nm  : string;
  Contract: Boolean;
begin
  if N.NodeType = 'declSection' then
  begin
    APublished:= False;
    for I:= 0 to N.NamedChildCount - 1 do
      if N.NamedChild(I).NodeType = 'kPublished' then APublished:= True;
    for I:= 0 to N.NamedChildCount - 1 do ReadMember(N.NamedChild(I), AInfo, APublished);
  end
  else if MatchStr(N.NodeType, ['declField', 'declFieldNoSemi']) then
    AddVarNames(N, AInfo)
  else if N.NodeType = 'declVars' then
  begin
    for I:= 0 to N.NamedChildCount - 1 do
      if N.NamedChild(I).NodeType = 'declVar' then
      begin
        AddVarNames(N.NamedChild(I), AInfo);
        if HasKeyword(N, ['kClass']) then AddShared(N.NamedChild(I), AInfo);
      end;
  end
  else if N.NodeType = 'declProc' then
  begin
    Nm:= LastSegment(LowerText(N.ChildByField('name')));
    if Nm = '' then Exit;
    AInfo.Members.AddOrSetValue(Nm, True);
    Contract:= HasKeyword(N, ['kVirtual', 'kDynamic', 'kOverride', 'kMessage', 'kAbstract',
      'kExternal', 'kStatic', 'kReintroduce']);
    if Contract then AInfo.NoConst.AddOrSetValue(Nm, True);
    { 1.67 FP-F1: an RTTI attribute ([Test], [Setup], [TestCase(..)]) means RTTI finds the method on an
      instance (DUnitX test discovery) -- a class method is no longer found. }
    if Contract or APublished or HasKeyword(N, ['kClass', 'kConstructor', 'kDestructor', 'kOperator', 'rttiAttributes']) then
      AInfo.NoStatic.AddOrSetValue(Nm, True);
  end
  else if N.NodeType = 'declProp' then
  begin
    for I:= 0 to N.NamedChildCount - 1 do
      if N.NamedChild(I).NodeType = 'identifier' then
      begin
        Nm:= LowerText(N.NamedChild(I));
        AInfo.Members.AddOrSetValue(Nm, True);
        AInfo.NoStatic.AddOrSetValue(Nm, True);
      end;
    { only the name itself: the identifiers after read and write are the accessors }
    Nm:= LowerText(N.ChildByField('name'));
    if Nm = '' then Exit;
    AInfo.Props.AddOrSetValue(Nm, True);
    if HasKeyword(N, ['kClass']) then AInfo.Shared.AddOrSetValue(Nm, True);
  end;
end;

procedure TDeclRun.ReadClass(const ACls: TTSNode; AInfo: TClassInfo);
var
  I: Integer;
  C: TTSNode;
  T: string;
begin
  for I:= 0 to ACls.NamedChildCount - 1 do
  begin
    C:= ACls.NamedChild(I);
    if C.NodeType = 'typeref' then
    begin
      T:= Trim(NodeStr(C));
      { every heritage entry after the first is an interface; the first is one when it is named like one }
      if IsInterfaceName(T) or (AInfo.Parents.Count > 0) then
        AInfo.IntfNames.Add(LastSegment(StripGeneric(LowerCase(T))));
      AInfo.Parents.Add(LastSegment(StripGeneric(LowerCase(T))));
      if IsInterfaceName(T) then AInfo.HasIntf:= True;
    end
    else ReadMember(C, AInfo, False);
  end;
  if AInfo.Parents.Count > 1 then AInfo.HasIntf:= True;
end;

procedure TDeclRun.CollectClasses(const N: TTSNode);
var
  I, J: Integer;
  Cls : TTSNode;
  Info: TClassInfo;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'declType' then
  begin
    Cls:= Default(TTSNode);
    for J:= 0 to N.NamedChildCount - 1 do
    begin
      if MatchStr(N.NamedChild(J).NodeType, ['declClass', 'declIntf']) then Cls:= N.NamedChild(J);
      if (N.NamedChild(J).NodeType = 'type') and (N.NamedChild(J).NamedChildCount > 0)
         and MatchStr(N.NamedChild(J).NamedChild(0).NodeType, ['declClass', 'declIntf']) then
        Cls:= N.NamedChild(J).NamedChild(0);
    end;
    if (not Cls.IsNull) and (Cls.NodeType = 'declIntf') then
    begin
      { 1.67 FP-F1: an interface declared here -- its members decide missing-const-param on implementers }
      Info:= TClassInfo.Create;
      ReadClass(Cls, Info);
      FIntfs.AddOrSetValue(LastSegment(StripGeneric(LowerText(N.ChildByField('name')))), Info);
    end
    else if not Cls.IsNull then
    begin
      Info:= TClassInfo.Create;
      ReadClass(Cls, Info);
      Info.IsPlainRecord:= PlainRecordText(LowerText(N));
      FClasses.AddOrSetValue(LastSegment(StripGeneric(LowerText(N.ChildByField('name')))), Info);
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do CollectClasses(N.NamedChild(I));
end;

{ ---------------------------------------------------------- class resolution }

function TDeclRun.ClassOf(const AHdr: TTSNode; out AMethod: string): TClassInfo;
var
  Full, Cls: string;
  P        : Integer;
begin
  Result:= nil;
  AMethod:= '';
  Full:= LowerText(AHdr.ChildByField('name'));
  P:= LastDelimiter('.', StripGeneric(Full));
  if P = 0 then Exit;
  AMethod:= Copy(Full, P + 1, MaxInt);
  Cls:= LastSegment(StripGeneric(Copy(Full, 1, P - 1)));
  if not FClasses.TryGetValue(Cls, Result) then Result:= nil;
end;

{ True when every ancestor of AInfo is declared in this file or is a root class. }
function TDeclRun.ChainKnown(AInfo: TClassInfo; ADepth: Integer): Boolean;
var
  P   : string;
  Next: TClassInfo;
begin
  Result:= False;
  if ADepth > MAX_CHAIN then Exit;
  Result:= True;
  for P in AInfo.Parents do
  begin
    if MatchStr(P, ROOT_CLASSES) then Continue;
    if IsInterfaceName(P) then Continue;
    if not FClasses.TryGetValue(P, Next) then Exit(False);
    if not ChainKnown(Next, ADepth + 1) then Exit(False);
  end;
end;

{ AFields: name -> True for a field, False for a property (2.8). }
procedure TDeclRun.ChainCollect(AInfo: TClassInfo; ADepth: Integer;
  AMembers, AFields: TDictionary<string, Boolean>);
var
  P   : string;
  K   : string;
  Next: TClassInfo;
begin
  if ADepth > MAX_CHAIN then Exit;
  for K in AInfo.Members.Keys do AMembers.AddOrSetValue(K, True);
  for K in AInfo.Fields.Keys do AFields.AddOrSetValue(K, True);
  for K in AInfo.Props.Keys do
    if not AFields.ContainsKey(K) then AFields.Add(K, False);
  for P in AInfo.Parents do
    if FClasses.TryGetValue(P, Next) and (Next <> AInfo) then
      ChainCollect(Next, ADepth + 1, AMembers, AFields);
end;

{ Removes from AFields what a class method of AInfo cannot reach: instance fields and instance properties. }
procedure TDeclRun.KeepShared(AInfo: TClassInfo; AFields: TDictionary<string, Boolean>);
var
  K: string;

  function IsShared(AFrom: TClassInfo; ADepth: Integer): Boolean;
  var
    P   : string;
    Next: TClassInfo;
  begin
    Result:= AFrom.Shared.ContainsKey(K);
    if Result or (ADepth > MAX_CHAIN) then Exit;
    for P in AFrom.Parents do
      if FClasses.TryGetValue(P, Next) and (Next <> AFrom) and IsShared(Next, ADepth + 1) then Exit(True);
  end;

begin
  for K in AFields.Keys.ToArray do
    if not IsShared(AInfo, 0) then AFields.Remove(K);
end;

function TDeclRun.FirstArgIsSender(const AArgs: TTSNode): Boolean;
var
  I   : Integer;
  Arg : TTSNode;
begin
  Result:= False;
  if AArgs.IsNull then Exit;
  for I:= 0 to AArgs.NamedChildCount - 1 do
  begin
    Arg:= AArgs.NamedChild(I);
    if Arg.NodeType <> 'declArg' then Continue;
    Exit((Arg.NamedChildCount > 0) and (Arg.NamedChild(0).NodeType = 'identifier')
      and SameText(Trim(NodeStr(Arg.NamedChild(0))), 'Sender'));
  end;
end;

{ ------------------------------------------------------- missing-const-param }

{ True when interface AIntf (lower-cased bare name) or one of its interface ancestors declares AMethod.
  AUnknown is set when a link of that chain is declared outside this file (its members are not visible). }
function TDeclRun.IntfDeclares(const AIntf, AMethod: string; ADepth: Integer; var AUnknown: Boolean): Boolean;
var
  Info  : TClassInfo;
  Parent: string;
begin
  Result:= False;
  if MatchStr(AIntf, ['iinterface', 'iunknown', 'idispatch']) then Exit;
  if (ADepth > MAX_CHAIN) or (not FIntfs.TryGetValue(AIntf, Info)) then
  begin
    AUnknown:= True;
    Exit;
  end;
  if Info.Members.ContainsKey(AMethod) then Exit(True);
  for Parent in Info.Parents do
    if IntfDeclares(Parent, AMethod, ADepth + 1, AUnknown) then Exit(True);
end;

{ True when the index knows AIntf, a name of this file, as an interface that has AMember, itself or from an ancestor. 2.9: a member of
  that name in any other interface of the project says nothing. }
function TDeclRun.StoreIntfMember(const AIntf, AMember: string): Boolean;
begin
  var Key: string:= LowerCase(AIntf + '|' + AMember);
  if FIntfMember.TryGetValue(Key, Result) then Exit;
  Result:= False;
  for var Intf: TSymbol in NamedInReach(FStore, FFileId, AIntf) do
  begin
    if Intf.Kind <> skInterface then Continue;
    Result:= Result or (FStore.FindChildSymbolByName(Intf.Id, AMember).Id > 0);
    for var Anc: TTypeAncestor in FStore.GetTransitiveAncestors(Intf.Id) do
      Result:= Result or ((Anc.SymbolId > 0) and (FStore.FindChildSymbolByName(Anc.SymbolId, AMember).Id > 0));
  end;
  FIntfMember.Add(Key, Result);
end;

{ 1.67 FP-F1 (MEASURE-ON interface-implementation-signature, 3 of 36 samples): True when method AMethod of a
  class that lists interfaces may implement one of their methods -- its parameter modifiers are then the
  interface's, and adding const would no longer compile. An interface declared in this file answers by its
  members; one declared elsewhere by the index (StoreIntfMember), or True without an index. }
function TDeclRun.MayImplementIntf(AInfo: TClassInfo; const AMethod, AMethodText: string): Boolean;
var
  Intf   : string;
  Unknown: Boolean;
begin
  Result:= False;
  if (AInfo = nil) or (AInfo.IntfNames.Count = 0) then Exit;
  Unknown:= False;
  for Intf in AInfo.IntfNames do
    if IntfDeclares(Intf, AMethod, 0, Unknown) then Exit(True);
  if not Unknown then Exit;
  if FStore = nil then Exit(True);
  for Intf in AInfo.IntfNames do
    if StoreIntfMember(Intf, AMethodText) then Exit(True);
end;

{ One walk of the routine (header excluded): which names are modified, which used. }
procedure TDeclRun.ScanUse(const N: TTSNode; AHdrStart: Cardinal;
  AMod, AUsed: TDictionary<string, Boolean>);
var
  I, J  : Integer;
  Callee: string;
  Args  : TTSNode;
  Ent   : TTSNode;
  Nm    : string;
begin
  if N.IsNull then Exit;
  if (N.NodeType = 'declProc') and (N.StartByte = AHdrStart) then Exit;
  if (N.NodeType = 'identifier') and (not IsDotRhs(N)) then AUsed.AddOrSetValue(LowerText(N), True);
  if N.NodeType = 'assignment' then
  begin
    Nm:= RootName(N.ChildByField('lhs'));
    if Nm <> '' then AMod.AddOrSetValue(Nm, True);
  end
  else if (N.NodeType = 'exprUnary') and (N.NamedChildCount > 1)
          and (N.NamedChild(0).NodeType = 'kAt') then
  begin
    Nm:= RootName(N.NamedChild(1));
    if Nm <> '' then AMod.AddOrSetValue(Nm, True);
  end
  else if N.NodeType = 'with' then
  begin
    for I:= 0 to N.NamedChildCount - 1 do
    begin
      Nm:= RootName(N.NamedChild(I));
      if Nm <> '' then AMod.AddOrSetValue(Nm, True);
    end;
  end
  else if N.NodeType = 'exprCall' then
  begin
    Ent:= N.ChildByField('entity');
    Callee:= LastSegment(LowerText(Ent));
    Args:= N.ChildByField('args');
    if (not Args.IsNull) and (MatchStr(Callee, MODIFYING_CALLS) or FVarRoutine.ContainsKey(Callee)) then
      for J:= 0 to Args.NamedChildCount - 1 do
      begin
        Nm:= RootName(Args.NamedChild(J));
        if Nm <> '' then AMod.AddOrSetValue(Nm, True);
      end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do ScanUse(N.NamedChild(I), AHdrStart, AMod, AUsed);
end;

procedure TDeclRun.CheckConst(const ADef, AHdr: TTSNode; AInfo: TClassInfo; const AMethod: string);
var
  Args, Arg, Ty, Nm: TTSNode;
  I, J, TyStart: Integer;
  Modified, Used: TDictionary<string, Boolean>;
  K: Integer;
  ByValue: Boolean;
  Lower: string;
  IntfState: Integer;  { 0 = not asked, 1 = may implement an interface method, -1 = does not }
begin
  IntfState:= 0;
  Args:= AHdr.ChildByField('args');
  if Args.IsNull or FirstArgIsSender(Args) then Exit;
  if (AMethod <> '') and ((AInfo = nil) or AInfo.NoConst.ContainsKey(AMethod)) then Exit;
  if FAddrTaken.ContainsKey(LastSegment(LowerText(AHdr.ChildByField('name')))) then Exit;
  Modified:= TDictionary<string, Boolean>.Create;
  Used:= TDictionary<string, Boolean>.Create;
  try
    ScanUse(ADef, AHdr.StartByte, Modified, Used);
    for I:= 0 to Args.NamedChildCount - 1 do
    begin
      Arg:= Args.NamedChild(I);
      if Arg.NodeType <> 'declArg' then Continue;
      ByValue:= True;
      for K:= 0 to Arg.NamedChildCount - 1 do
        if MatchStr(Arg.NamedChild(K).NodeType, ['kConst', 'kConstref', 'kVar', 'kOut']) then
          ByValue:= False;
      if not ByValue then Continue;
      Ty:= Arg.ChildByField('type');
      if Ty.IsNull or not (IsManagedType(NodeStr(Ty)) or IsPlainRecordType(Ty)) or IsClassNamedLikeIntf(Ty) then Continue;
      TyStart:= Integer(Ty.StartByte);
      for J:= 0 to Arg.NamedChildCount - 1 do
      begin
        Nm:= Arg.NamedChild(J);
        if (Nm.NodeType <> 'identifier') or (Integer(Nm.StartByte) >= TyStart) then Continue;
        Lower:= LowerText(Nm);
        if (Lower = 'self') or Modified.ContainsKey(Lower) or (not Used.ContainsKey(Lower)) then Continue;
        { 1.67 FP-F1: asked once per method, only when a finding is due (the index lookup is not free) }
        if IntfState = 0 then
          IntfState:= if (AMethod <> '') and MayImplementIntf(AInfo, AMethod,
            StripGeneric(LastSegment(Trim(NodeStr(AHdr.ChildByField('name')))))) then 1 else -1;
        if IntfState > 0 then Exit;
        EmitAt(Nm, 'missing-const-param',
          Format('Parameter "%s" is never modified: declare it "const" to avoid the copy / reference count',
            [Trim(NodeStr(Nm))]), 'hint');
      end;
    end;
  finally
    Used.Free;
    Modified.Free;
  end;
end;

{ ---------------------------------------------------------- local-shadows-field }

procedure TDeclRun.ScanLocals(const N: TTSNode; AFields: TDictionary<string, Boolean>);
var
  I, TyStart: Integer;
  IsField   : Boolean;
  C, Ty     : TTSNode;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'defProc' then Exit; { nested routines are visited on their own }
  if MatchStr(N.NodeType, ['declVar', 'varDef', 'varAssignDef']) then
  begin
    Ty:= N.ChildByField('type');
    TyStart:= if Ty.IsNull then MaxInt else Integer(Ty.StartByte);
    for I:= 0 to N.NamedChildCount - 1 do
    begin
      C:= N.NamedChild(I);
      if C.NodeType <> 'identifier' then Continue;
      if Integer(C.StartByte) >= TyStart then Break;
      if AFields.TryGetValue(LowerText(C), IsField) then
        EmitAt(C, 'local-shadows-field',
          Format('Local "%s" shadows a %s of the enclosing class', [Trim(NodeStr(C)), if IsField then 'field' else 'property']), 'info');
      if Ty.IsNull and (N.NodeType = 'declVar') then Break; { `X := Y` default: only the first identifier is a name }
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do ScanLocals(N.NamedChild(I), AFields);
end;

{ Parameters of the method header whose name equals a field (gap-rules wave G7, FI W517). A parameter with the name of a property is the
  usual way to pass its first value, so it is not reported. }
procedure TDeclRun.ScanParams(const AHdr: TTSNode; AFields: TDictionary<string, Boolean>);
var
  Args, Arg, Ty, C: TTSNode;
  I, J, TyStart   : Integer;
  IsField         : Boolean;
begin
  Args:= AHdr.ChildByField('args');
  if Args.IsNull then Exit;
  for I:= 0 to Args.NamedChildCount - 1 do
  begin
    Arg:= Args.NamedChild(I);
    if Arg.NodeType <> 'declArg' then Continue;
    Ty:= Arg.ChildByField('type');
    TyStart:= if Ty.IsNull then MaxInt else Integer(Ty.StartByte);
    for J:= 0 to Arg.NamedChildCount - 1 do
    begin
      C:= Arg.NamedChild(J);
      if (C.NodeType = 'identifier') and (Integer(C.StartByte) < TyStart)
         and AFields.TryGetValue(LowerText(C), IsField) and IsField then
        EmitAt(C, 'local-shadows-field',
          Format('Parameter "%s" hides a field of the enclosing class', [Trim(NodeStr(C))]), 'info');
    end;
  end;
end;

procedure TDeclRun.CheckShadow(const ADef: TTSNode; AInfo: TClassInfo);
var
  Members, Fields: TDictionary<string, Boolean>;
  I: Integer;
  C: TTSNode;
begin
  Members:= TDictionary<string, Boolean>.Create;
  Fields:= TDictionary<string, Boolean>.Create;
  try
    ChainCollect(AInfo, 0, Members, Fields);
    { 2.8: a class method has no instance; a name in it hides only what the class itself has. }
    if HasKeyword(ADef.ChildByField('header'), ['kClass']) then KeepShared(AInfo, Fields);
    if Fields.Count = 0 then Exit;
    ScanParams(ADef.ChildByField('header'), Fields);
    for I:= 0 to ADef.NamedChildCount - 1 do
    begin
      C:= ADef.NamedChild(I);
      if C.NodeType <> 'declProc' then ScanLocals(C, Fields);
    end;
  finally
    Fields.Free;
    Members.Free;
  end;
end;

{ ------------------------------------------------------ method-could-be-static }

procedure TDeclRun.ScanStatic(const N: TTSNode; AMembers: TDictionary<string, Boolean>;
  var ABad: Boolean; var AIds: Integer);
var
  I: Integer;
begin
  if ABad or N.IsNull then Exit;
  if MatchStr(N.NodeType, ['inherited', 'with', 'asm']) or IsLeafSelf(N) then
  begin
    ABad:= True;
    Exit;
  end;
  if (N.NodeType = 'identifier') and (not IsDotRhs(N)) then
  begin
    Inc(AIds);
    if AMembers.ContainsKey(LowerText(N)) then
    begin
      ABad:= True;
      Exit;
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do ScanStatic(N.NamedChild(I), AMembers, ABad, AIds);
end;

{ method-could-be-static, 1.67 FP-F1 (re-measure nested-proc-uses-self, 1 FP): the bodies of the routines nested
  in ADef count as the method's own -- a nested routine that touches a member makes the method need Self. }
procedure TDeclRun.ScanNestedStatic(const ADef: TTSNode; AMembers: TDictionary<string, Boolean>;
  var ABad: Boolean; var AIds: Integer);
var
  I: Integer;
  C: TTSNode;
begin
  for I:= 0 to ADef.NamedChildCount - 1 do
  begin
    if ABad then Exit;
    C:= ADef.NamedChild(I);
    if C.NodeType <> 'defProc' then Continue;
    ScanStatic(C.ChildByField('body'), AMembers, ABad, AIds);
    ScanNestedStatic(C, AMembers, ABad, AIds);
  end;
end;

procedure TDeclRun.CheckStatic(const ADef, AHdr: TTSNode; AInfo: TClassInfo; const AMethod: string);
var
  Members, Fields: TDictionary<string, Boolean>;
  Body           : TTSNode;
  Bad            : Boolean;
  Ids         : Integer;
begin
  if (AInfo = nil) or (not AInfo.Members.ContainsKey(AMethod)) or AInfo.NoStatic.ContainsKey(AMethod) then Exit;
  if FAddrTaken.ContainsKey(AMethod) or AInfo.HasIntf or (not ChainKnown(AInfo, 0)) then Exit;
  if HasKeyword(AHdr, ['kClass', 'kConstructor', 'kDestructor', 'kOperator', 'kVirtual', 'kOverride']) then Exit;
  if FirstArgIsSender(AHdr.ChildByField('args')) then Exit;
  Body:= ADef.ChildByField('body');
  if Body.IsNull then Exit;
  Members:= TDictionary<string, Boolean>.Create;
  Fields:= TDictionary<string, Boolean>.Create;
  try
    ChainCollect(AInfo, 0, Members, Fields);
    for var Item in ROOT_MEMBERS do Members.AddOrSetValue(Item, True);
    Bad:= False;
    Ids:= 0;
    ScanStatic(Body, Members, Bad, Ids);
    ScanNestedStatic(ADef, Members, Bad, Ids);
    if (not Bad) and (Ids > 0) then
      EmitAt(AHdr.ChildByField('name'), 'method-could-be-static',
        Format('Method "%s" uses nothing of its class: make it a class method or a standalone routine',
          [Trim(NodeStr(AHdr.ChildByField('name')))]), 'hint');
  finally
    Fields.Free;
    Members.Free;
  end;
end;

{ ------------------------------------------------------------------- driver }

procedure TDeclRun.Visit(const N: TTSNode; AOuter: TClassInfo);
var
  I      : Integer;
  Hdr    : TTSNode;
  Body   : TTSNode;
  Info   : TClassInfo;
  Method : string;
begin
  if N.IsNull then Exit;
  Info:= AOuter;
  if N.NodeType = 'defProc' then
  begin
    Hdr:= N.ChildByField('header');
    Body:= N.ChildByField('body');
    if (not Hdr.IsNull) and (not Body.IsNull) then
    begin
      Method:= '';
      Info:= ClassOf(Hdr, Method);
      if Method = '' then
      begin
        Info:= AOuter; { nested routine: the enclosing method's class still applies for shadowing }
        CheckConst(N, Hdr, nil, '');
      end
      else
      begin
        CheckConst(N, Hdr, Info, Method);
        if Info <> nil then
        begin
          CheckShadow(N, Info);
          CheckStatic(N, Hdr, Info, Method);
        end;
      end;
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I), Info);
end;

function TDeclRun.Run(const ARoot: TTSNode): TArray<TLintFinding>;
var
  Seen: TDictionary<string, Boolean>;
  Res : TList<TLintFinding>;
  F   : TLintFinding;
  Key : string;
begin
  CollectClasses(ARoot);
  CollectAddrTaken(ARoot);
  CollectVarRoutines(ARoot);
  Visit(ARoot, nil);
  Seen:= TDictionary<string, Boolean>.Create;
  Res:= TList<TLintFinding>.Create;
  try
    for F in FFindings do
    begin
      Key:= F.RuleId + ':' + IntToStr(F.StartLine) + ':' + IntToStr(F.StartCol);
      if Seen.ContainsKey(Key) then Continue;
      Seen.Add(Key, True);
      Res.Add(F);
    end;
    Result:= Res.ToArray;
  finally
    Res.Free;
    Seen.Free;
  end;
end;

{ ------------------------------------------------------------- TDeclChecker }

class function TDeclChecker.Check(const AFile: string; const ACfg: TLintConfig;  // dl:ok unused-parameter@7a51 -- fixed checker signature shared by every gate unit
  const AStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>;
var
  PF : TParsedFile;
  Run: TDeclRun;
begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if (PF.Tree = nil) or (PF.Src = nil) then Exit;
  Run:= TDeclRun.Create(AFile, PF.Src, AStore, AFileId);
  try
    Result:= Run.Run(PF.Tree.RootNode);
  finally
    Run.Free;
  end;
end;

end.
