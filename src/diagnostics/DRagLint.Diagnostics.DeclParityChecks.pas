unit DRagLint.Diagnostics.DeclParityChecks;

{ Gap-rules wave (plan 2026-10-27-rule-gaps-and-compliance-plan.md), lane G7.
  The ids are in LINT_GATE_DECL_PARITY (CLI.pas) and in TRuleCatalog.BuiltinRegistry.
  Rules:
    hides-ancestor-virtual   : a method without override / reintroduce / overload / message
                               whose name is a virtual / dynamic / override method of an
                               ancestor (same file; plus cross-unit through the store).
    needless-exit            : Exit; / Exit(Result) as the last statement of a routine body.
    free-of-parameter        : P.Free / P.DisposeOf / FreeAndNil(P) on a by-value or const
                               parameter of the enclosing routine.
    property-accessor-name   : read / write accessor that is neither F<Prop> nor
                               Get<Prop> / Set<Prop>.
    unused-loop-variable     : for I := a to b do ... where I is not used in the body (OFF).
    property-references-itself (extension, accessor-body shape): a read accessor whose body
                               reads its own property, a write accessor that assigns it.
  Pure AST; AStore is consulted by hides-ancestor-virtual and property-accessor-name for ancestors
  that are not declared in the file, ALibStore (1.67; hides-ancestor-virtual since 1.68) by both, for
  ancestors outside the project index. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Config
  ;

type
  /// <summary>Checker for the DeclParityChecks rules of the gap-rules wave (G7).</summary>
  /// <remarks>
  /// Stateless; thread-safe. Called from DoLint and DoLintAll behind
  /// LintRuleWants(rule, LINT_GATE_DECL_PARITY).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDeclParityChecker = class
  public
    /// <summary>Runs the DeclParityChecks rules against one source file.</summary>
    /// <param name="AFile">Absolute path to the .pas/.inc source file.</param>
    /// <param name="ACfg">Effective lint configuration (unused by these rules).</param>
    /// <param name="AStore">Optional symbol store; nil when the run has no index. Used by hides-ancestor-virtual for ancestors declared in other units.</param>
    /// <param name="AFileId">File id within AStore (ignored when AStore is nil).</param>
    /// <param name="ALibStore">Optional platform library store; nil when the run has none. property-accessor-name
    /// reads it for ancestors the project index cannot climb (a TComponent's virtual SetName), so a property whose
    /// Get/Set name is an inherited library virtual is not reported, and (1.68) hides-ancestor-virtual reports a method
    /// that hides a library virtual (TComponent.Loaded) without override. When the class's ancestry ends at a name in
    /// no index, property-accessor-name is silent on a getter and a setter that put the same letter before the
    /// property's name (GetZNAME and SetZNAME for NAME).</param>
    /// <returns>One finding per violation; empty when clean or unparsable. The CLI filters by --rule.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.DeclParityChecks.TParityRun.Create, DRagLint.Diagnostics.DeclParityChecks.TParityRun.Run, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; Run.Run(PF.Tree.RootNode)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.DeclParityChecks.TParityRun.Create"/>
    /// <seealso cref="DRagLint.Diagnostics.DeclParityChecks.TParityRun.Run"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ACfg: TLintConfig;
      const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding,
  DRagLint.Lint.InReach,
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Analysis.Flow.Lattices { TRoutineVarTable }
  ;

const
  MAX_CHAIN = 16;

type
  TParityRun = class  // dl:ok high-response@a5e7 -- REVIEWED 2026-11-21 SLZ-S04: RFC 90; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  strict private
    FFile    : string;
    FSrc     : TBytes;
    FStore   : ISymbolStore;
    FLibStore: ISymbolStore;
    FFileId  : Int64;
    FFindings: TList<TLintFinding>;
    FParents : TDictionary<string, TArray<string>>;
    FVirt    : TObjectDictionary<string, TDictionary<string, Boolean>>;
    FReadAcc : TDictionary<string, string>;
    { 2.11: read accessors with an overload beside them, of a property without an index: the one without a parameter reads it }
    FPlainAcc: TDictionary<string, Boolean>;
    FWriteAcc: TDictionary<string, string>;
    FStoreVirt: TObjectDictionary<string, TDictionary<string, Boolean>>;
    FLibVirt : TObjectDictionary<string, TDictionary<string, Boolean>>;
    function NodeStr(const N: TTSNode): string;
    function LowerText(const N: TTSNode): string;
    procedure EmitSpan(const AFrom, ATo: TTSNode; const ARule, AMsg, ASev: string);
    procedure EmitAt(const N: TTSNode; const ARule, AMsg, ASev: string);
    class function StripGeneric(const S: string): string; static;
    class function LastSegment(const S: string): string; static;
    class function IsFreeingRoutine(const AName, AParam, AType: string): Boolean; static;
    class function HasKeyword(const N: TTSNode; const AKinds: array of string): Boolean; static;
    class function IsDotRhs(const N: TTSNode): Boolean; static;
    class function InPrivateSection(const N: TTSNode): Boolean; static;
    function HasOtherParamsThanOwner(const N: TTSNode): Boolean;
    function OverridesInAnotherBuild(const N: TTSNode): Boolean;
    class function IsAssignLhs(const N: TTSNode): Boolean; static;
    function ClassNameOf(const ADeclType: TTSNode; out ACls: TTSNode): string;
    procedure GatherMembers(const N: TTSNode; AList: TList<TTSNode>);
    procedure CollectClass(const ACls: TTSNode; const AName: string);
    procedure CollectClasses(const N: TTSNode);
    function StoreVirtOf(const AParent: string): TDictionary<string, Boolean>;
    function LibVirtOf(const AParent: string): TDictionary<string, Boolean>;
    function InheritsVirtual(const AClass, AName: string; ADepth: Integer): Boolean;
    function ImplementsInterfaceMember(const AClass, AMethod: string): Boolean;
    class function FirstAncestorOf(const AHeritage: string): string; static;
    function AncestryLeavesIndexes(const AClass: string): Boolean;
    procedure CheckHides(const ACls: TTSNode; const AName: string);
    procedure CheckAccessorNames(const ACls: TTSNode; const AName: string);
    procedure CheckClasses(const N: TTSNode);
    procedure CheckNeedlessExit(const ADef: TTSNode);
    function IsParamIdent(const N: TTSNode; AParams: TDictionary<string, Boolean>): Boolean;
    procedure ScanFree(const N: TTSNode; AParams: TDictionary<string, Boolean>);
    procedure CheckFreeOfParam(const ADef: TTSNode);
    procedure ScanSelfRead(const N: TTSNode; const AProp: string; AInWith: Boolean = False);
    function  RefusesOnce(const AStore: TTSNode): Boolean;
    procedure ScanSelfWrite(const N: TTSNode; const AProp: string; AInWith: Boolean = False);
    procedure CheckAccessorBody(const ADef: TTSNode);
    function UsesName(const N: TTSNode; const AName: string): Boolean;
    function HasEarlyExit(const N: TTSNode): Boolean;
    function IsGuardBound(const AEnd: TTSNode): Boolean;
    class function RoutineOf(const N: TTSNode): TTSNode; static;
    class function IsPointerTypeText(const AType: string): Boolean; static;
    function DeclaredPointer(const AScope: TTSNode; const AName: string): Boolean;
    function AdvancesPointer(const ANode, AScope: TTSNode): Boolean;
    function AnyPointerIdent(const ANode, AScope: TTSNode): Boolean;
    procedure CheckLoop(const AFor: TTSNode);
    procedure VisitRoutines(const N: TTSNode);
  public
    constructor Create(const AFile: string; const ASrc: TBytes; const AStore: ISymbolStore; AFileId: Int64;
      const ALibStore: ISymbolStore);
    destructor Destroy; override;
    function Run(const ARoot: TTSNode): TArray<TLintFinding>;
  end;

{ ---------------------------------------------------------------- plumbing }

constructor TParityRun.Create(const AFile: string; const ASrc: TBytes; const AStore: ISymbolStore;
  AFileId: Int64; const ALibStore: ISymbolStore);
begin
  inherited Create;
  FFile     := AFile;
  FSrc      := ASrc;
  FStore    := AStore;
  FLibStore := ALibStore;
  FFileId   := AFileId;
  FFindings := TList<TLintFinding>.Create;
  FParents  := TDictionary<string, TArray<string>>.Create;
  FVirt     := TObjectDictionary<string, TDictionary<string, Boolean>>.Create([doOwnsValues]);
  FReadAcc  := TDictionary<string, string>.Create;
  FPlainAcc := TDictionary<string, Boolean>.Create;
  FWriteAcc := TDictionary<string, string>.Create;
  FStoreVirt:= TObjectDictionary<string, TDictionary<string, Boolean>>.Create([doOwnsValues]);
  FLibVirt  := TObjectDictionary<string, TDictionary<string, Boolean>>.Create([doOwnsValues]);
end;

destructor TParityRun.Destroy;
begin
  FFindings.Free;
  FParents.Free;
  FVirt.Free;
  FReadAcc.Free;
  FPlainAcc.Free;
  FWriteAcc.Free;
  FStoreVirt.Free;
  FLibVirt.Free;
  inherited Destroy;
end;

function TParityRun.NodeStr(const N: TTSNode): string;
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

function TParityRun.LowerText(const N: TTSNode): string;
begin
  Result:= LowerCase(StringReplace(Trim(NodeStr(N)), ' ', '', [rfReplaceAll]));
end;

{ Finding spanning AFrom..ATo (start of AFrom to the end of ATo). }
procedure TParityRun.EmitSpan(const AFrom, ATo: TTSNode; const ARule, AMsg, ASev: string);
var
  P, Q: TTSPoint;
  F   : TLintFinding;
begin
  P:= AFrom.StartPoint;
  Q:= ATo.EndPoint;
  F:= Default(TLintFinding);
  F.RuleId   := ARule;
  F.Severity := ASev;
  F.Message  := AMsg;
  F.FilePath := FFile;
  F.StartLine:= Integer(P.Row) + 1;
  F.StartCol := TAstParseCache.CharCol(F.FilePath, P); { 1.52 BK-COLS2: character column }
  F.EndLine  := Integer(Q.Row) + 1;
  F.EndCol   := TAstParseCache.CharCol(F.FilePath, Q); { 1.52 BK-COLS2: character column }
  FFindings.Add(F);
end;

procedure TParityRun.EmitAt(const N: TTSNode; const ARule, AMsg, ASev: string);
begin
  EmitSpan(N, N, ARule, AMsg, ASev);
end;

class function TParityRun.StripGeneric(const S: string): string;
var
  P: Integer;
begin
  P:= Pos('<', S);
  Result:= if P > 0 then Copy(S, 1, P - 1) else S;
end;

class function TParityRun.LastSegment(const S: string): string;
var
  P: Integer;
begin
  P:= LastDelimiter('.', S);
  Result:= if P > 0 then Copy(S, P + 1, MaxInt) else S;
end;

{ FPFIX25-7: a routine named Free<X> / Destroy<X> / Dispose<X> / Release<X> / Cleanup<X> exists to free what it is handed, so
  freeing its parameter is its contract and the caller knows it (FreeParts(parts)). }
class function TParityRun.IsFreeingRoutine(const AName, AParam, AType: string): Boolean;
begin
  { 2.8: the word at the end of the name too (FactoryFree), and the notification that an item leaves an owning list }
  if TRegEx.IsMatch(AName, '^(free|destroy|dispos|releas|cleanup|discard|finaliz)|^notify$|^(item)?(removed|deleted)$', [roIgnoreCase])
    or TRegEx.IsMatch(AName, '(?:Free|Destroy|Dispos|Releas|Clean[Uu]p|Discard|Finaliz)[a-z]*$') then Exit(True);
  { 2.9: a verb with a word behind it frees what that word names: DoFreeNode(ANode), RemoveItem(ANode). CalcFreeSpace(AStream) says
    nothing about its parameter, and RemoveComments(AList) takes several things out of it. }
  var Verb: TMatch:= TRegEx.Match(AName, '(?:^(?i:remove|delete)|(?:Free|Destroy|Dispose|Release|Discard|Finalize))(\w*)$');
  if not Verb.Success then Exit(False);
  var Rest: string:= if Verb.Groups.Count > 1 then LowerCase(Verb.Groups[1].Value) else '';
  if (Rest = '') or Rest.StartsWith('and') or Rest.StartsWith('with') then Exit(True);
  if TRegEx.IsMatch(AName, '^(remove|delete)', [roIgnoreCase]) and not Rest.EndsWith('s') then Exit(True);
  var Core: string:= LowerCase(TRegEx.Replace(AParam, '^[Ap](?=[A-Z])', ''));
  Result:= Rest.Contains(Core) or Core.Contains(Rest) or LowerCase(AType).Contains(Rest);
end;

class function TParityRun.HasKeyword(const N: TTSNode; const AKinds: array of string): Boolean;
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

class function TParityRun.IsDotRhs(const N: TTSNode): Boolean;
var
  P, R: TTSNode;
begin
  P:= N.Parent;
  if P.IsNull or (P.NodeType <> 'exprDot') then Exit(False);
  R:= P.ChildByField('rhs');
  Result:= (not R.IsNull) and (R.StartByte = N.StartByte) and (R.EndByte = N.EndByte);
end;

{ 1.68.2 FP: True when the member N sits in a private or strict private section of its class. A caller cannot see such a
  member, so it hides nothing for the caller (hides-ancestor-virtual stays silent). }
class function TParityRun.InPrivateSection(const N: TTSNode): Boolean;
var
  P: TTSNode;
  I: Integer;
begin
  Result:= False;
  P:= N.Parent;
  if P.IsNull or (P.NodeType <> 'declSection') then Exit;
  for I:= 0 to P.NamedChildCount - 1 do
    if P.NamedChild(I).NodeType = 'kPrivate' then Exit(True);
end;

class function TParityRun.IsAssignLhs(const N: TTSNode): Boolean;
var
  P, L: TTSNode;
begin
  P:= N.Parent;
  if P.IsNull or (P.NodeType <> 'assignment') then Exit(False);
  L:= P.ChildByField('lhs');
  Result:= (not L.IsNull) and (L.StartByte = N.StartByte) and (L.EndByte = N.EndByte);
end;

{ ------------------------------------------------------------ class facts }

{ The declClass node of a declType (direct child or under its type node); lower class name. }
function TParityRun.ClassNameOf(const ADeclType: TTSNode; out ACls: TTSNode): string;
var
  J: Integer;
  C: TTSNode;
begin
  ACls:= Default(TTSNode);
  Result:= '';
  for J:= 0 to ADeclType.NamedChildCount - 1 do
  begin
    C:= ADeclType.NamedChild(J);
    if C.NodeType = 'declClass' then ACls:= C;
    if (C.NodeType = 'type') and (C.NamedChildCount > 0) and (C.NamedChild(0).NodeType = 'declClass') then
      ACls:= C.NamedChild(0);
  end;
  if not ACls.IsNull then
    Result:= LastSegment(StripGeneric(LowerText(ADeclType.ChildByField('name'))));
end;

{ Class members (declProc / declProp), looking through visibility sections. }
procedure TParityRun.GatherMembers(const N: TTSNode; AList: TList<TTSNode>);
var
  I: Integer;
  C: TTSNode;
begin
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    C:= N.NamedChild(I);
    if MatchStr(C.NodeType, ['declProc', 'declProp']) then AList.Add(C)
    else if C.NodeType = 'declSection' then GatherMembers(C, AList);
  end;
end;

procedure TParityRun.CollectClass(const ACls: TTSNode; const AName: string);
var
  I       : Integer;
  C       : TTSNode;
  Parents : TList<string>;
  Members : TList<TTSNode>;
  Virt    : TDictionary<string, Boolean>;
  M, Acc  : TTSNode;
  Nm, Prop: string;
  Key     : string;
begin
  Parents:= TList<string>.Create;
  Members:= TList<TTSNode>.Create;
  Virt:= TDictionary<string, Boolean>.Create;
  try
    for I:= 0 to ACls.NamedChildCount - 1 do
    begin
      C:= ACls.NamedChild(I);
      if C.NodeType = 'typeref' then Parents.Add(LastSegment(StripGeneric(LowerText(C))));
    end;
    GatherMembers(ACls, Members);
    for M in Members do
      if M.NodeType = 'declProc' then
      begin
        if HasKeyword(M, ['kVirtual', 'kDynamic', 'kOverride']) then
          Virt.AddOrSetValue(LastSegment(LowerText(M.ChildByField('name'))), True);
      end
      else
      begin
        Prop:= LowerText(M.ChildByField('name'));
        Acc:= M.ChildByField('getter');
        if (not Acc.IsNull) and (Acc.NodeType = 'identifier') then
        begin
          Key:= AName + '|' + LowerText(Acc);
          if FReadAcc.ContainsKey(Key) and (FReadAcc[Key] <> Prop) then FReadAcc.AddOrSetValue(Key, '')
          else FReadAcc.AddOrSetValue(Key, Prop);
          var Namesakes: Integer:= 0;
          for var Other: TTSNode in Members do
            if (Other.NodeType = 'declProc') and (LowerText(Other.ChildByField('name')) = LowerText(Acc)) then Inc(Namesakes);
          if (Namesakes > 1) and not NodeStr(M).Split([':'])[0].Contains('[') then FPlainAcc.AddOrSetValue(Key, True);
        end;
        Acc:= M.ChildByField('setter');
        if (not Acc.IsNull) and (Acc.NodeType = 'identifier') then
        begin
          Nm:= LowerText(Acc);
          Key:= AName + '|' + Nm;
          if FWriteAcc.ContainsKey(Key) and (FWriteAcc[Key] <> Prop) then FWriteAcc.AddOrSetValue(Key, '')
          else FWriteAcc.AddOrSetValue(Key, Prop);
        end;
      end;
    FParents.AddOrSetValue(AName, Parents.ToArray);
    FVirt.AddOrSetValue(AName, Virt);
    Virt:= nil;
  finally
    Virt.Free;
    Members.Free;
    Parents.Free;
  end;
end;

procedure TParityRun.CollectClasses(const N: TTSNode);
var
  I   : Integer;
  Cls : TTSNode;
  Name: string;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'declType' then
  begin
    Name:= ClassNameOf(N, Cls);
    if (Name <> '') and (not FParents.ContainsKey(Name)) then CollectClass(Cls, Name);
  end;
  for I:= 0 to N.NamedChildCount - 1 do CollectClasses(N.NamedChild(I));
end;

{ ------------------------------------------------------ hides-ancestor-virtual }

{ Virtual methods the store knows for an ancestor declared in another unit (cached); never nil. }
function TParityRun.StoreVirtOf(const AParent: string): TDictionary<string, Boolean>;
var
  Names: TArray<string>;
  S    : string;
begin
  if FStoreVirt.TryGetValue(AParent, Result) then Exit;
  Result:= TDictionary<string, Boolean>.Create;
  FStoreVirt.Add(AParent, Result);
  if FStore = nil then Exit;
  Names:= FStore.GetVirtualMethodsIncludingAncestors(AParent, FFileId);
  for S in Names do Result.AddOrSetValue(LowerCase(S), True);
end;

{ 1.67 L5-LINTFIX: the virtual methods the PLATFORM LIBRARY declares for the part of AParent's chain the project
  index cannot climb -- AParent itself when the project does not declare it (TComponent), else every unresolved
  ancestor of its project chain (TMyBase = class(TComponent) in another project unit). A project store stops at
  the first library ancestor, so TComponent.SetName was invisible and property-accessor-name demanded SetName for a
  property whose setter cannot take that name (INBOX orm3-server-153, DB-RAD GetZNAME / SetZNAME for NAME).
  Cached per ancestor name; never nil. }
function TParityRun.LibVirtOf(const AParent: string): TDictionary<string, Boolean>;
var
  Leaves: TList<string>;
  Sy    : TSymbol;
  A     : TTypeAncestor;
  Found : Boolean;
begin
  if FLibVirt.TryGetValue(AParent, Result) then Exit;
  Result:= TDictionary<string, Boolean>.Create;
  FLibVirt.Add(AParent, Result);
  if FLibStore = nil then Exit;
  Leaves:= TList<string>.Create;
  try
    Found:= False;
    if FStore <> nil then
      for Sy in InReach(FStore, FFileId, FStore.FindSymbolsByNameAnyCase(AParent)) do
        if Sy.Kind = skClass then
        begin
          Found:= True;
          for A in FStore.GetTransitiveAncestors(Sy.Id) do
            if not A.Resolved then Leaves.Add(A.Name);
          Break;
        end;
    if not Found then Leaves.Add(AParent);
    for var Leaf: string in Leaves do
      for Sy in FLibStore.FindSymbolsByNameAnyCase(Leaf) do
        if Sy.Kind = skClass then
        begin
          for var V: string in FLibStore.GetVirtualMethodsIncludingAncestors(Sy.Name, Sy.FileId) do
            Result.AddOrSetValue(LowerCase(V), True);
          Break;
        end;
  finally
    Leaves.Free;
  end;
end;

{ True when a (transitive) ancestor of AClass declares AName virtual / dynamic / override, the platform library
  included for ancestors outside the project index (LibVirtOf). 1.68 FP168-MISC ORM3S-17: hides-ancestor-virtual
  reads the library too (a TComponent descendant's Loaded without override), not only property-accessor-name. }
function TParityRun.InheritsVirtual(const AClass, AName: string; ADepth: Integer): Boolean;
var
  Parents: TArray<string>;
  P      : string;
  Virt   : TDictionary<string, Boolean>;
begin
  Result:= False;
  if (ADepth > MAX_CHAIN) or (not FParents.TryGetValue(AClass, Parents)) then Exit;
  { 2.8: only the first heritage entry can be a class. IUnknown further on is the interface, not the class Winapi.Ole2 has. }
  for P in Copy(Parents, 0, 1) do
  begin
    if FVirt.TryGetValue(P, Virt) then
    begin
      if Virt.ContainsKey(AName) or InheritsVirtual(P, AName, ADepth + 1) then Exit(True);
    end
    else if StoreVirtOf(P).ContainsKey(AName) then Exit(True)
    else if LibVirtOf(P).ContainsKey(AName) then Exit(True);
  end;
end;

{ FPFIX25-7: True when a resolved INTERFACE ancestor of AClass declares a member named AMethod. A method of that name is then the
  class implementing the interface member (function Equals(const A, B: T): Boolean for IEqualityComparer<T>), not a
  redeclaration of the ancestor class's virtual. Name-based, like the doc facts' Implements; needs the project index. }
function TParityRun.ImplementsInterfaceMember(const AClass, AMethod: string): Boolean;
var
  Sy : TSymbol;
  Anc: TTypeAncestor;
begin
  Result:= False;
  if not Assigned(FStore) then Exit;
  for Sy in FStore.FindSymbolsByNameAnyCase(AClass) do
  begin
    if (Sy.Kind <> skClass) or ((FFileId > 0) and (Sy.FileId <> FFileId)) then Continue;
    for Anc in FStore.GetTransitiveAncestors(Sy.Id) do
      if SameText(Anc.Kind, 'interface') and Anc.Resolved and (Anc.SymbolId > 0)
         and (FStore.FindChildSymbolByName(Anc.SymbolId, AMethod).Id > 0) then Exit(True);
    Break;
  end;
end;

{ A constructor is virtual to be called through a class reference with one parameter, the owner. One with none or with
  more is a second way to make the object, and nobody expects it to stand in for the first. }
function TParityRun.HasOtherParamsThanOwner(const N: TTSNode): Boolean;
begin
  if not HasKeyword(N, ['kConstructor']) then Exit(False);
  var Names: Integer:= 0;
  var Args: TTSNode:= N.ChildByField('args');
  if not Args.IsNull then
    for var I: Integer:= 0 to Args.NamedChildCount - 1 do
      if Args.NamedChild(I).NodeType = 'declArg' then
        for var J: Integer:= 0 to Args.NamedChild(I).NamedChildCount - 1 do
          if Args.NamedChild(I).NamedChild(J).NodeType = 'identifier' then Inc(Names);
  Result:= Names <> 1;
end;

{ The word override stands behind the declaration, in a directive this build leaves out. }
function TParityRun.OverridesInAnotherBuild(const N: TTSNode): Boolean;
begin
  Result:= ContainsText(TAstParseCache.InactiveText(FFile, Integer(N.StartPoint.Row) + 1, Integer(N.EndPoint.Row) + 1), 'override');
end;

procedure TParityRun.CheckHides(const ACls: TTSNode; const AName: string);
var
  Members: TList<TTSNode>;
  M, Nm  : TTSNode;
  Method : string;
begin
  Members:= TList<TTSNode>.Create;
  try
    GatherMembers(ACls, Members);
    for M in Members do
    begin
      if M.NodeType <> 'declProc' then Continue;
      if HasKeyword(M, ['kOverride', 'kReintroduce', 'kOverload', 'kMessage']) then Continue;
      if InPrivateSection(M) then Continue;
      if HasOtherParamsThanOwner(M) or OverridesInAnotherBuild(M) then Continue;
      Nm:= M.ChildByField('name');
      if NodeStr(Nm).Contains('.') then Continue; { function IFoo.Init = InitFoo; names the interface method }
      Method:= LastSegment(LowerText(Nm));
      if (Method <> '') and InheritsVirtual(AName, Method, 0)
         and not ImplementsInterfaceMember(AName, LastSegment(Trim(NodeStr(Nm)))) then
        EmitAt(Nm, 'hides-ancestor-virtual',
          Format('Method "%s" hides a virtual method of an ancestor: add override (or reintroduce)',
            [Trim(NodeStr(Nm))]), 'warning');
    end;
  finally
    Members.Free;
  end;
end;

{ ---------------------------------------------------- property-accessor-name }

{ FPFIX26-1: the first entry of a heritage list in lower case, unit qualifier and type arguments cut:
  'TMicBase<IFoo>, IFoo' -> tmicbase. '' for an empty list. }
class function TParityRun.FirstAncestorOf(const AHeritage: string): string;
var
  P: Integer;
begin
  P:= Pos(',', AHeritage);
  Result:= LowerCase(Trim(LastSegment(Trim(StripGeneric(if P > 0 then Copy(AHeritage, 1, P - 1) else AHeritage)))));
end;

{ FPFIX26-1: True when the ANCESTOR CLASS chain of AClass ends at a name that neither the file, nor the project index,
  nor the library index declares (a base class in a package the project only requires). The virtual methods the class
  inherits are then unknown. Interfaces do not count: they bring no virtual method. Without a library index nothing is
  said (False): the missing hop is then the caller's choice, not a gap. }
function TParityRun.AncestryLeavesIndexes(const AClass: string): Boolean;
var
  Cur    : string;
  Parents: TArray<string>;
  Syms   : TArray<TSymbol>;
  Hop    : Integer;
  Home   : Int64;  { the file that names Cur }
begin
  Result:= False;
  if not (Assigned(FStore) and Assigned(FLibStore)) then Exit;
  Cur:= AClass;
  Home:= FFileId;
  for Hop:= 0 to MAX_CHAIN do
  begin
    if FParents.TryGetValue(Cur, Parents) then
      Cur:= if Length(Parents) > 0 then Parents[0] else ''
    else
    begin
      Syms:= InReach(FStore, Home, FStore.FindSymbolsByNameAnyCase(Cur));
      if Length(Syms) = 0 then Exit(Length(FLibStore.FindSymbolsByNameAnyCase(Cur)) = 0);
      { an alias or another kind of symbol is declared here, so it is no gap: its Heritage is '' }
      Cur:= '';
      for var Sy: TSymbol in Syms do
        if Sy.Kind = skClass then
        begin
          Cur:= FirstAncestorOf(Sy.Heritage);
          Home:= Sy.FileId;
          Break;
        end;
    end;
    if (Cur = '') or (Cur = 'tobject') then Exit;
  end;
end;

{ 1.66 TAILS166-I: a property whose conventional Get<Prop> or Set<Prop> is a virtual method the class inherits
  cannot take that name without hiding it (DB-RAD's GetZNAME / SetZNAME for NAME on a TComponent descendant,
  whose SetName is virtual), so neither accessor of that property is reported: the pair keeps one stem.
  FPFIX26-1: when the ancestry leaves the indexes (AncestryLeavesIndexes) that question has no answer. A getter AND a
  setter with the same ONE letter before the property name (GetZNAME, SetZNAME) are then taken as such a sidestep and
  stay silent. The letter in one accessor alone is reported (GetZLSL beside SetLSL: the plain name was free), as is any
  other name (FetchNumber, GetRowTitle). }
procedure TParityRun.CheckAccessorNames(const ACls: TTSNode; const AName: string);
var
  Members : TList<TTSNode>;
  AccUses    : TDictionary<string, Integer>;
  M, Acc  : TTSNode;
  Prop : string;
  Cnt     : Integer;

  procedure Count(const AAcc: TTSNode);
  var
    K: string;
  begin
    if AAcc.IsNull or (AAcc.NodeType <> 'identifier') then Exit;
    K:= LowerText(AAcc);
    AccUses.TryGetValue(K, Cnt);
    AccUses.AddOrSetValue(K, Cnt + 1);
  end;

  { Both accessors of M are Get / Set, the same one letter and the property's name: getzname and setzname for name. }
  function PairStepsAside: Boolean;
  const
    VERB_LEN = 3; { 'get', 'set' }
  var
    G: string;
    W: string;
  begin
    G:= LowerText(M.ChildByField('getter'));
    W:= LowerText(M.ChildByField('setter'));
    if not (StartsStr('get', G) and StartsStr('set', W)) then Exit(False);
    Result:= (Length(G) = VERB_LEN + 1 + Length(Prop)) and EndsStr(Prop, G)
      and CharInSet(G[VERB_LEN + 1], ['a'..'z']) and SameStr(Copy(G, VERB_LEN + 1, MaxInt), Copy(W, VERB_LEN + 1, MaxInt));
  end;

  procedure Verify(const AAcc: TTSNode; const APrefix: string);
  var
    A: string;
  begin
    if AAcc.IsNull or (AAcc.NodeType <> 'identifier') then Exit;
    A:= LowerText(AAcc);
    if (A = 'f' + Prop) or (A = LowerCase(APrefix) + Prop) then Exit;
    if AccUses.TryGetValue(A, Cnt) and (Cnt > 1) then Exit;
    if PairStepsAside and AncestryLeavesIndexes(AName) then Exit;
    EmitAt(AAcc, 'property-accessor-name',
      Format('Accessor "%s" of property "%s" should be named F%s or %s%s',
        [Trim(NodeStr(AAcc)), Trim(NodeStr(M.ChildByField('name'))),
         Trim(NodeStr(M.ChildByField('name'))), APrefix, Trim(NodeStr(M.ChildByField('name')))]), 'info');
  end;

begin
  Members:= TList<TTSNode>.Create;
  AccUses:= TDictionary<string, Integer>.Create;
  try
    GatherMembers(ACls, Members);
    for M in Members do
      if M.NodeType = 'declProp' then
      begin
        Count(M.ChildByField('getter'));
        if LowerText(M.ChildByField('setter')) <> LowerText(M.ChildByField('getter')) then
          Count(M.ChildByField('setter'));
      end;
    for M in Members do
    begin
      if M.NodeType <> 'declProp' then Continue;
      if (not M.ChildByField('index').IsNull) or HasKeyword(M, ['kIndex']) then Continue;
      { 2.11: the & of a name that is a reserved word is no part of the name: GetBegin reads &Begin }
      Prop:= LowerText(M.ChildByField('name')).TrimLeft(['&']);
      if InheritsVirtual(AName, 'get' + Prop, 0) or InheritsVirtual(AName, 'set' + Prop, 0) then Continue;
      Acc:= M.ChildByField('getter');
      Verify(Acc, 'Get');
      Acc:= M.ChildByField('setter');
      Verify(Acc, 'Set');
    end;
  finally
    AccUses.Free;
    Members.Free;
  end;
end;

procedure TParityRun.CheckClasses(const N: TTSNode);
var
  I   : Integer;
  Cls : TTSNode;
  Name: string;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'declType' then
  begin
    Name:= ClassNameOf(N, Cls);
    if Name <> '' then
    begin
      CheckHides(Cls, Name);
      CheckAccessorNames(Cls, Name);
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do CheckClasses(N.NamedChild(I));
end;

{ ------------------------------------------------------------ needless-exit }

procedure TParityRun.CheckNeedlessExit(const ADef: TTSNode);
var
  Body, Last: TTSNode;
  I         : Integer;
  T         : string;
begin
  Body:= ADef.ChildByField('body');
  if Body.IsNull or (Body.NodeType <> 'block') then Exit;
  Last:= Default(TTSNode);
  for I:= Body.NamedChildCount - 1 downto 0 do
    if not MatchStr(Body.NamedChild(I).NodeType, ['kEnd', 'comment', 'pp']) then
    begin
      Last:= Body.NamedChild(I);
      Break;
    end;
  if Last.IsNull or (Last.NodeType = 'kBegin') then Exit;
  T:= LowerText(Last);
  if EndsStr(';', T) then T:= Copy(T, 1, Length(T) - 1);
  { a plain Exit is redundant-continue-exit's line too: DRagLint.V290.OtherShapes reports it when that rule does not }
  if T = 'exit(result)' then
    EmitAt(Last, 'needless-exit', 'Exit as the last statement of the routine does nothing: remove it', 'hint');
end;

{ ------------------------------------------------------- free-of-parameter }

function TParityRun.IsParamIdent(const N: TTSNode; AParams: TDictionary<string, Boolean>): Boolean;
begin
  Result:= (N.NodeType = 'identifier') and AParams.ContainsKey(LowerText(N));
end;

procedure TParityRun.ScanFree(const N: TTSNode; AParams: TDictionary<string, Boolean>);
var
  I        : Integer;
  Lhs, Rhs : TTSNode;
  Ent, Args: TTSNode;
  Msg      : string;
begin
  if N.IsNull or (N.NodeType = 'defProc') then Exit;
  { 2.8: `if OwnsObjects then AItem.Free`, `if AFreeItem then ..`: the contract says who owns the object.
    2.9: own is a word of the name (not Down), and that the class has an owner (FOwner <> nil) says nothing about the item. }
  if (N.NodeType = 'if') and TRegEx.IsMatch(TRegEx.Replace(NodeStr(N.ChildByField('condition')),
    '(?<![\w.])(?:Self\s*\.\s*)?F?Owner\s*<>\s*nil\b|\bAssigned\s*\(\s*(?:Self\s*\.\s*)?F?Owner\s*\)', '', [roIgnoreCase]),
    'Own|Free|Dispos|(?<![A-Za-z])(?:own|free|dispos)|OWN|FREE') then Exit;
  Msg:= 'Parameter "%s" is freed by the routine that received it: the caller''s reference now dangles';
  if N.NodeType = 'exprDot' then
  begin
    Lhs:= N.ChildByField('lhs');
    Rhs:= N.ChildByField('rhs');
    if (not Lhs.IsNull) and (not Rhs.IsNull) and (Lhs.NodeType = 'identifier')
       and MatchStr(LowerText(Rhs), ['free', 'disposeof']) and AParams.ContainsKey(LowerText(Lhs)) then
      EmitAt(N, 'free-of-parameter', Format(Msg, [Trim(NodeStr(Lhs))]), 'warning');
  end
  else if N.NodeType = 'exprCall' then
  begin
    Ent:= N.ChildByField('entity');
    Args:= N.ChildByField('args');
    if (not Ent.IsNull) and (not Args.IsNull) and (Args.NamedChildCount > 0)
       and SameText(LastSegment(Trim(NodeStr(Ent))), 'FreeAndNil')
       and IsParamIdent(Args.NamedChild(0), AParams) then
      EmitAt(N, 'free-of-parameter', Format(Msg, [Trim(NodeStr(Args.NamedChild(0)))]), 'warning');
  end;
  for I:= 0 to N.NamedChildCount - 1 do ScanFree(N.NamedChild(I), AParams);
end;

procedure TParityRun.CheckFreeOfParam(const ADef: TTSNode);
var
  Hdr, Args, Arg, Ty, C, Body: TTSNode;
  Params                     : TDictionary<string, Boolean>;
  I, J, K, TyStart           : Integer;
  ByValue                    : Boolean;
begin
  Hdr:= ADef.ChildByField('header');
  Body:= ADef.ChildByField('body');
  if Hdr.IsNull or Body.IsNull then Exit;
  Args:= Hdr.ChildByField('args');
  if Args.IsNull then Exit;
  var Name: string:= LastSegment(StripGeneric(Trim(NodeStr(Hdr.ChildByField('name')))));
  Params:= TDictionary<string, Boolean>.Create;
  try
    for I:= 0 to Args.NamedChildCount - 1 do
    begin
      Arg:= Args.NamedChild(I);
      if Arg.NodeType <> 'declArg' then Continue;
      ByValue:= True;
      for K:= 0 to Arg.NamedChildCount - 1 do
        if MatchStr(Arg.NamedChild(K).NodeType, ['kVar', 'kOut']) then ByValue:= False;
      if not ByValue then Continue;
      Ty:= Arg.ChildByField('type');
      TyStart:= if Ty.IsNull then MaxInt else Integer(Ty.StartByte);
      for J:= 0 to Arg.NamedChildCount - 1 do
      begin
        C:= Arg.NamedChild(J);
        if (C.NodeType = 'identifier') and (Integer(C.StartByte) < TyStart)
          and not IsFreeingRoutine(Name, Trim(NodeStr(C)), Trim(NodeStr(Ty))) then
          Params.AddOrSetValue(LowerText(C), True);
      end;
    end;
    if Params.Count > 0 then ScanFree(Body, Params);
  finally
    Params.Free;
  end;
end;

{ ------------------------------------------ property-references-itself (body) }

procedure TParityRun.ScanSelfRead(const N: TTSNode; const AProp: string; AInWith: Boolean);
var
  I        : Integer;
  Lhs, Rhs : TTSNode;
begin
  { 2.5 FPFIX26-A: `inherited Visible` reads the ANCESTOR's property (a static call), never this
    accessor -- ORM3 uCalc GetVisible. }
  if N.IsNull or (N.NodeType = 'defProc') or (N.NodeType = 'inherited') then Exit;
  { 2.8 PREC28-B: `with FResource^ do if Handle = 0` names the field of the record. 2.9: Self.Handle does not }
  var InWith: Boolean:= AInWith or (N.NodeType = 'with');
  if N.NodeType = 'exprDot' then
  begin
    Lhs:= N.ChildByField('lhs');
    Rhs:= N.ChildByField('rhs');
    if (not Lhs.IsNull) and (not Rhs.IsNull) and SameText(Trim(NodeStr(Lhs)), 'Self')
       and (LowerText(Rhs) = AProp) and (not IsAssignLhs(N)) then
      EmitAt(N, 'property-references-itself',
        Format('Read accessor reads its own property "%s": infinite recursion; read the backing field',
          [Trim(NodeStr(Rhs))]), 'warning');
  end
  else if (not InWith) and (N.NodeType = 'identifier') and (LowerText(N) = AProp) and (not IsDotRhs(N))
          and (not IsAssignLhs(N)) then
    EmitAt(N, 'property-references-itself',
      Format('Read accessor reads its own property "%s": infinite recursion; read the backing field',
        [Trim(NodeStr(N))]), 'warning');
  for I:= 0 to N.NamedChildCount - 1 do ScanSelfRead(N.NamedChild(I), AProp, InWith);
end;

{ 2.8 PREC28-B: `if Value and Declined then Active := False`: the second call brings another value and takes the other way.
  2.9: `if Value then Active := True` and `if FList <> nil then Busy := False` take the same way for ever. The finding needs
  that proof: every condition above the store holds for the stored value as well, and nothing the routine did before can
  have changed one. }
function TParityRun.RefusesOnce(const AStore: TTSNode): Boolean;
var
  Stored, Value, Earlier: string;

  { True when ACond, which was AWas, may turn out otherwise once the parameter holds the stored value }
  function MayTurn(const ACond: TTSNode; AWas: Boolean): Boolean;  // dl:ok too-many-exit-points@4763 -- one early exit per shape of the condition
  begin
    if ACond.NodeType = 'exprParens' then Exit(MayTurn(ACond.NamedChild(0), AWas));
    if (ACond.NodeType = 'exprBinary') and MatchStr(ACond.ChildByField('operator').NodeType, ['kAnd', 'kOr']) then
      Exit(MayTurn(ACond.ChildByField('lhs'), AWas) or MayTurn(ACond.ChildByField('rhs'), AWas));
    if (ACond.NodeType = 'exprUnary') and (ACond.ChildByField('operator').NodeType = 'kNot') then
      Exit(MayTurn(ACond.ChildByField('operand'), not AWas));
    if LowerText(ACond) = Value then Exit(Stored <> (if AWas then 'true' else 'false'));
    if UsesName(ACond, Value) then Exit(True);
    { a call may answer otherwise the next time, and so may a name that got its value here }
    if TRegEx.IsMatch(TRegEx.Replace(LowerText(ACond), '\bassigned\s*\(', ''), '\w\s*\(') then Exit(True);
    Result:= False;
    for var Word: TMatch in TRegEx.Matches(LowerText(ACond), '[a-z_]\w*') do
      if TRegEx.IsMatch(Earlier, '\b' + Word.Value + '\s*:=') then Exit(True);
  end;

begin
  Stored:= LowerText(AStore.ChildByField('rhs'));
  if not MatchStr(Stored, ['true', 'false', 'nil', '0', '''''']) then Exit(False);
  var Proc: TTSNode:= AStore.Parent;
  while (not Proc.IsNull) and (Proc.NodeType <> 'defProc') do Proc:= Proc.Parent;
  if Proc.IsNull then Exit(False);
  Value:= '';
  var Args: TTSNode:= Proc.ChildByField('header').ChildByField('args');
  if (not Args.IsNull) and (Args.NamedChildCount > 0) then
  begin
    var Last: TTSNode:= Args.NamedChild(Args.NamedChildCount - 1);
    for var I: Integer:= 0 to Last.NamedChildCount - 1 do
      if (Value = '') and (Last.NamedChild(I).NodeType = 'identifier') then Value:= LowerText(Last.NamedChild(I));
  end;
  Earlier:= TSourcePage.ByteText(FSrc, Integer(Proc.ChildByField('body').StartByte), Integer(AStore.StartByte) - Integer(Proc.ChildByField('body').StartByte));
  Earlier:= LowerCase(TRegEx.Replace(Earlier, '//[^\r\n]*|\{[^}]*\}', ''));
  Result:= False;
  var Turned, HasIf: Boolean;
  Turned:= False;
  HasIf := False;
  var Below: TTSNode:= AStore;
  while Below.StartByte <> Proc.StartByte do
  begin
    var Up: TTSNode:= Below.Parent;
    if MatchStr(Up.NodeType, ['if', 'ifElse']) then
    begin
      HasIf:= True;
      Turned:= Turned or MayTurn(Up.ChildByField('condition'), Up.ChildByField('then') = Below);
    end
    else if MatchStr(Up.NodeType, ['case', 'while', 'repeat', 'for', 'foreach', 'try']) then Turned:= True
    else
      for var I: Integer:= 0 to Up.NamedChildCount - 1 do
      begin
        { work before the store, or an early way out by the value }
        var Before: TTSNode:= Up.NamedChild(I);
        if (Before.StartByte >= Below.StartByte) or Before.NodeType.StartsWith('k') or MatchStr(Before.NodeType, ['comment', 'pp']) then Continue;
        if not HasIf or (UsesName(Before, Value) and TRegEx.IsMatch(NodeStr(Before), '\b(exit|raise)\b', [roIgnoreCase])) then Turned:= True;  // dl:ok regex-created-in-loop@b1f2 -- one short pattern on the few statements before one store
      end;
    Below:= Up;
  end;
  Result:= HasIf and Turned;
end;

procedure TParityRun.ScanSelfWrite(const N: TTSNode; const AProp: string; AInWith: Boolean);
var
  I  : Integer;
  Lhs: TTSNode;
  Txt: string;
begin
  if N.IsNull or (N.NodeType = 'defProc') then Exit;
  var InWith: Boolean:= AInWith or (N.NodeType = 'with');
  if N.NodeType = 'assignment' then
  begin
    Lhs:= N.ChildByField('lhs');
    Txt:= LowerText(Lhs);
    if (not Lhs.IsNull) and not RefusesOnce(N) and (((Txt = AProp) and not InWith) or (Txt = 'self.' + AProp)) then
      EmitAt(Lhs, 'property-references-itself',
        Format('Write accessor assigns its own property "%s": infinite recursion; assign the backing field',
          [Trim(NodeStr(Lhs))]), 'warning');
  end;
  for I:= 0 to N.NamedChildCount - 1 do ScanSelfWrite(N.NamedChild(I), AProp, InWith);
end;

procedure TParityRun.CheckAccessorBody(const ADef: TTSNode);
var
  Hdr, Body: TTSNode;
  Full, Cls, Method, Key, Prop: string;
  P: Integer;
begin
  Hdr:= ADef.ChildByField('header');
  Body:= ADef.ChildByField('body');
  if Hdr.IsNull or Body.IsNull then Exit;
  Full:= StripGeneric(LowerText(Hdr.ChildByField('name')));
  P:= LastDelimiter('.', Full);
  if P = 0 then Exit;
  Method:= Copy(Full, P + 1, MaxInt);
  Cls:= LastSegment(Copy(Full, 1, P - 1));
  Key:= Cls + '|' + Method;
  { 2.8 PREC28-B: a parameter or local variable spelled like the property hides it, so the accessor names that one. }
  var Vars: TRoutineVarTable:= TRoutineVarTable.Build(ADef, FSrc, True);
  try
    if FReadAcc.TryGetValue(Key, Prop) and (Vars.IndexOf(Prop) >= 0) then Exit;
    if FWriteAcc.TryGetValue(Key, Prop) and (Vars.IndexOf(Prop) >= 0) then Exit;
  finally
    Vars.Free;
  end;
  { 2.11: so does a constant of the routine }
  for var I: Integer:= 0 to ADef.NamedChildCount - 1 do
    if ADef.NamedChild(I).NodeType = 'declConsts' then
      for var J: Integer:= 0 to ADef.NamedChild(I).NamedChildCount - 1 do
      begin
        var Name: string:= LowerText(ADef.NamedChild(I).NamedChild(J).ChildByField('name'));
        if (Name <> '') and ((FReadAcc.TryGetValue(Key, Prop) and (Prop = Name)) or (FWriteAcc.TryGetValue(Key, Prop) and (Prop = Name))) then Exit;
      end;
  if FPlainAcc.ContainsKey(Key) and not Hdr.ChildByField('args').IsNull then Exit;
  if FReadAcc.TryGetValue(Key, Prop) and (Prop <> '') then ScanSelfRead(Body, Prop);
  if FWriteAcc.TryGetValue(Key, Prop) and (Prop <> '') then ScanSelfWrite(Body, Prop);
end;

{ --------------------------------------------------------- unused-loop-variable }

function TParityRun.UsesName(const N: TTSNode; const AName: string): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if N.IsNull then Exit;
  if N.NodeType = 'asm' then Exit(True);
  if (N.NodeType = 'identifier') and (LowerText(N) = AName) and (not IsDotRhs(N)) then Exit(True);
  for I:= 0 to N.NamedChildCount - 1 do
    if UsesName(N.NamedChild(I), AName) then Exit(True);
end;

{ True when the subtree holds an Exit or Break (an early leave of the walk). }
function TParityRun.HasEarlyExit(const N: TTSNode): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if N.IsNull then Exit;
  if (N.NodeType = 'identifier') and MatchStr(LowerText(N), ['exit', 'break']) then Exit(True);
  for I:= 0 to N.NamedChildCount - 1 do
    if HasEarlyExit(N.NamedChild(I)) then Exit(True);
end;

{ A named upper-case constant (MAX_DEPTH, DF_RECEIVER_DEPTH) as the upper bound: the project spelling of an iteration cap. }
function TParityRun.IsGuardBound(const AEnd: TTSNode): Boolean;
var
  LText: string;
  I    : Integer;
begin
  Result:= False;
  if AEnd.IsNull or (AEnd.NodeType <> 'identifier') then Exit;
  LText:= Trim(NodeStr(AEnd));
  if Length(LText) < 3 then Exit;
  for I:= 1 to Length(LText) do
    if not CharInSet(LText[I], ['A'..'Z', '0'..'9', '_']) then Exit;
  Result:= True;
end;

{ The innermost enclosing defProc of N (the root when there is none). }
class function TParityRun.RoutineOf(const N: TTSNode): TTSNode;
begin
  Result:= N;
  while (not Result.Parent.IsNull) and (Result.NodeType <> 'defProc') do Result:= Result.Parent;
end;

{ True for a pointer type spelling: ^T, Pointer, or a P-prefixed type (PDouble, PByte, PChar). }
class function TParityRun.IsPointerTypeText(const AType: string): Boolean;
var
  S: string;
begin
  S:= Trim(AType);
  Result:= (S <> '') and ((S[1] = '^') or SameText(S, 'pointer'));
  if Result or (Length(S) < 2) then Exit;
  Result:= CharInSet(S[1], ['P', 'p']) and CharInSet(S[2], ['A'..'Z']);
end;

{ True when AScope declares AName (parameter or variable) with a pointer type. }
function TParityRun.DeclaredPointer(const AScope: TTSNode; const AName: string): Boolean;
var
  Ty, C: TTSNode;
  I    : Integer;
begin
  Result:= False;
  if AScope.IsNull then Exit;
  if MatchStr(AScope.NodeType, ['declArg', 'declVar']) then
  begin
    Ty:= AScope.ChildByField('type');
    if (not Ty.IsNull) and IsPointerTypeText(NodeStr(Ty)) then
      for I:= 0 to AScope.NamedChildCount - 1 do
      begin
        C:= AScope.NamedChild(I);
        if (C.NodeType = 'identifier') and (Integer(C.StartByte) < Integer(Ty.StartByte)) and (LowerText(C) = AName) then Exit(True);
      end;
  end;
  for I:= 0 to AScope.NamedChildCount - 1 do
    if DeclaredPointer(AScope.NamedChild(I), AName) then Exit(True);
end;

{ True when an identifier under ANode names a pointer-typed declaration of AScope. }
function TParityRun.AnyPointerIdent(const ANode, AScope: TTSNode): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  if (ANode.NodeType = 'identifier') and DeclaredPointer(AScope, LowerText(ANode)) then Exit(True);
  for I:= 0 to ANode.NamedChildCount - 1 do
    if AnyPointerIdent(ANode.NamedChild(I), AScope) then Exit(True);
end;

{ 2.3 PTRWALK23: True when the subtree advances a pointer each pass -- Inc / Dec of a pointer-typed name, or
  P := <expression using P> for a pointer-typed P. The loop counter then only counts passes of a pointer walk. }
function TParityRun.AdvancesPointer(const ANode, AScope: TTSNode): Boolean;
var
  I   : Integer;
  Lhs : TTSNode;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  if (ANode.NodeType = 'exprCall') and MatchStr(LowerText(ANode.ChildByField('entity')), ['inc', 'dec'])
    and AnyPointerIdent(ANode, AScope) then Exit(True);
  if ANode.NodeType = 'assignment' then
  begin
    Lhs:= ANode.ChildByField('lhs');
    if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') and DeclaredPointer(AScope, LowerText(Lhs))
      and UsesName(ANode.ChildByField('rhs'), LowerText(Lhs)) then Exit(True);
  end;
  for I:= 0 to ANode.NamedChildCount - 1 do
    if AdvancesPointer(ANode.NamedChild(I), AScope) then Exit(True);
end;
procedure TParityRun.CheckLoop(const AFor: TTSNode);
var
  Start, Lhs, Body, VarNode: TTSNode;
  I                       : Integer;
begin
  Start:= AFor.ChildByField('start');
  Body:= AFor.ChildByField('body');
  if Start.IsNull or Body.IsNull then Exit;
  Lhs:= Start.ChildByField('lhs');
  if Lhs.IsNull then Exit;
  VarNode:= Default(TTSNode);
  if Lhs.NodeType = 'identifier' then VarNode:= Lhs
  else
    for I:= 0 to Lhs.NamedChildCount - 1 do
      if Lhs.NamedChild(I).NodeType = 'identifier' then
      begin
        VarNode:= Lhs.NamedChild(I);
        Break;
      end;
  if VarNode.IsNull then Exit;
  { A bounded walk guard (for G:= 1 to MAX_DEPTH do ... Exit / Break) counts iterations on purpose. }
  if IsGuardBound(AFor.ChildByField('end')) and HasEarlyExit(Body) then Exit;
  { 2.3 PTRWALK23: a counted pointer walk (Inc(P) / P:= P + 1 on a pointer-typed name each pass) counts passes only. }
  if (not UsesName(Body, LowerText(VarNode))) and (not AdvancesPointer(Body, RoutineOf(AFor))) then
    EmitAt(VarNode, 'unused-loop-variable',
      Format('Loop variable "%s" is never used in the loop body', [Trim(NodeStr(VarNode))]), 'hint');
end;

{ ------------------------------------------------------------------- driver }

procedure TParityRun.VisitRoutines(const N: TTSNode);
var
  I: Integer;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'defProc' then
  begin
    CheckNeedlessExit(N);
    CheckFreeOfParam(N);
    CheckAccessorBody(N);
  end
  else if N.NodeType = 'for' then CheckLoop(N);
  for I:= 0 to N.NamedChildCount - 1 do VisitRoutines(N.NamedChild(I));
end;

function TParityRun.Run(const ARoot: TTSNode): TArray<TLintFinding>;
var
  Seen: TDictionary<string, Boolean>;
  Res : TList<TLintFinding>;
  F   : TLintFinding;
  Key : string;
begin
  CollectClasses(ARoot);
  CheckClasses(ARoot);
  VisitRoutines(ARoot);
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

{ ------------------------------------------------------- TDeclParityChecker }

class function TDeclParityChecker.Check(const AFile: string; const ACfg: TLintConfig;  // dl:ok unused-parameter@5416 -- fixed checker signature shared by every gate unit
  const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore): TArray<TLintFinding>;
var
  PF : TParsedFile;
  Run: TParityRun;
begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if (PF.Tree = nil) or (PF.Src = nil) then Exit;
  Run:= TParityRun.Create(AFile, PF.Src, AStore, AFileId, ALibStore);
  try
    Result:= Run.Run(PF.Tree.RootNode);
  finally
    Run.Free;
  end;
end;

end.
