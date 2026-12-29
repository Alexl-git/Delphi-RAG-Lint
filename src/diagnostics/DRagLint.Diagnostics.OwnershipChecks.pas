unit DRagLint.Diagnostics.OwnershipChecks;

{ Gap-rules wave (plan 2026-10-27-rule-gaps-and-compliance-plan.md), lane G4.
  The ids are in LINT_GATE_OWNERSHIP (CLI.pas) and in TRuleCatalog.BuiltinRegistry.
  Rules: field-created-not-freed, free-of-owned-item, mismatched-alloc-free,
  freeonterminate-then-wait, begin-end-pair-not-in-finally.

  Every rule is a purely syntactic, per-file scan over the tree-sitter AST (no
  index needed). Three of them carry a registered autofix (see the
  initialization section): mismatched-alloc-free, begin-end-pair-not-in-finally
  (present-End shape) and field-created-not-freed (existing destructor only). }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Config
  ;

type
  /// <summary>Checker for the OwnershipChecks rules of the gap-rules wave (G4).</summary>
  /// <remarks>
  /// Stateless; thread-safe. Called from DoLint and DoLintAll behind
  /// LintRuleWants(rule, LINT_GATE_OWNERSHIP).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOwnershipChecker = class
  public
    /// <summary>Runs the OwnershipChecks rules against one source file.</summary>
    /// <param name="AFile">Absolute path to the .pas/.inc source file.</param>
    /// <param name="ACfg">Effective lint configuration (thresholds via ThresholdFor).</param>
    /// <param name="AStore">Optional symbol store; nil when the run has no index.</param>
    /// <param name="AFileId">File id within AStore (ignored when AStore is nil).</param>
    /// <returns>One finding per violation; empty when clean or unparsable. The CLI filters by --rule.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.OwnershipChecks.TOwnershipScan.Create, DRagLint.Diagnostics.OwnershipChecks.TOwnershipScan.Run, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; Scan.Run(PF.Tree.RootNode)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.OwnershipChecks.TOwnershipScan.Create"/>
    /// <seealso cref="DRagLint.Diagnostics.OwnershipChecks.TOwnershipScan.Run"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ACfg: TLintConfig;
      const AStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.Classes
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Analysis.Flow.Lattices
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Refactor.TextEdit
  , DRagLint.Lint.Autofix
  ;

const
  CURSOR_BEGIN_CONSTS: array[0..22] of string = ('crnone', 'crarrow', 'crcross', 'cribeam', 'crsize', 'crsizenesw', 'crsizens', 'crsizenwse', 'crsizewe', 'cruparrow', 'crhourglass', 'crdrag', 'crnodrop', 'crhsplit', 'crvsplit', 'crmultidrag', 'crsqlwait', 'crno', 'crappstart', 'crhelp', 'crhandpoint', 'crsizeall', 'crwait');
  RULE_FIELD   = 'field-created-not-freed' ;
  RULE_OWNED   = 'free-of-owned-item'      ;
  RULE_MISMATCH= 'mismatched-alloc-free'   ;
  RULE_FOT     = 'freeonterminate-then-wait';
  RULE_PAIR    = 'begin-end-pair-not-in-finally';
  PAIR_COUNT   = 11;
  { Index 6 is the transaction pair (a Rollback in an except also closes it); index 10 is the
    Screen.Cursor pair, which is an ASSIGNMENT pair (busy cursor ... crDefault), not a call pair --
    its names below are for the message only and never match a call. }
  PAIR_BEGIN: array[0..PAIR_COUNT - 1] of string = (
    'beginupdate', 'disablecontrols', 'beginread', 'beginwrite', 'locklist', 'lock', 'starttransaction',
    'acquire', 'enter', 'disablealign', 'Screen.Cursor := <busy cursor>');
  PAIR_END  : array[0..PAIR_COUNT - 1] of string = (
    'endupdate', 'enablecontrols', 'endread', 'endwrite', 'unlocklist', 'unlock', 'commit',
    'release', 'leave', 'enablealign', 'Screen.Cursor := crDefault');
  PAIR_TRANSACTION = 6;
  PAIR_SCREEN      = 10;
  LOCK_METHODS: array[0..8] of string = ('Enter', 'Leave', 'TryEnter', 'Acquire', 'Release', 'BeginRead', 'EndRead', 'BeginWrite', 'EndWrite');
  FAM_MEM = 'mem';
  FAM_NEW = 'new';
  FAM_STR = 'str';
  FAM_OBJ = 'obj';
  FAMILY_NAMES: array[0..3] of string = (
    'GetMem/AllocMem (FreeMem)', 'New (Dispose)', 'StrAlloc/StrNew (StrDispose)', 'Create (Free)');
  { VCL / DevExpress controls: a constructor argument is their owner or parent, which frees them. }
  { records of the RTL that have a constructor }
  { Release of these gives the lock back }
  GIVEN_BACK_TYPES: array[0..4] of string = ('TSemaphore', 'TMutex', 'TCriticalSection', 'TLightweightSemaphore', 'TSynchroObject');
  RECORD_TYPES: array[0..8] of string = ('TRegEx', 'TMatch', 'TGUID', 'TURI', 'TStopwatch', 'TTimeSpan', 'TRttiContext', 'TNameValuePair', 'TValue');
  OWNED_CONTROLS: array[0..33] of string = (
    'tbutton', 'tedit', 'tlabel', 'tpanel', 'tcheckbox', 'tcombobox', 'tmemo', 'tlistbox', 'tlistview',
    'ttreeview', 'timage', 'ttimer', 'tpagecontrol', 'ttabsheet', 'tsplitter', 'tbitbtn', 'tspeedbutton',
    'tgroupbox', 'tradiobutton', 'tstatusbar', 'ttoolbar', 'ttoolbutton', 'tprogressbar', 'tpopupmenu',
    'tmenuitem', 'taction', 'tactionlist', 'timagelist', 'tdatasource', 'tbevel', 'tscrollbox', 'tpaintbox',
    'tshape', 'tcontrolbar');

type
  { One statement-level call, split into receiver and method. }
  TCallInfo = record
    Node   : TTSNode;
    Callee : string ;
    Recv   : string ;
    Meth   : string ;
    Arg0   : string ;
    Arg0Raw: string ;
    RecvRaw: string ;
  end;

  { A Begin/End style call found in a routine. }
  TPairCall = record
    Node   : TTSNode;
    Recv   : string ;
    Idx    : Integer;
    IsBegin: Boolean;
    InFin  : Boolean;
    InExc  : Boolean;
  end;

  { One scan of one file; owns every collection it builds. }
  TOwnershipScan = class  // dl:ok high-response@d3b8 -- REVIEWED 2026-11-21 SLZ-S04: RFC 105; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  strict private
    FFile      : string                      ;
    FSrc       : TBytes                      ;
    FRootNode  : TTSNode                     ;
    FFindings  : TList<TLintFinding>         ;
    FRoutines  : TList<TTSNode>              ;
    FFileTypes : TDictionary<string, string> ;
    FFieldType : TDictionary<string, string> ;
    FFieldNames: TDictionary<string, Boolean>;
    FHandled   : TDictionary<string, Boolean>;
    FClasses   : TDictionary<string, Boolean>; { lower-case names of the classes this file declares }
    FRecords   : TDictionary<string, Boolean>; { lower-case full names of the records this file declares }
    FOwnFlags  : TDictionary<string, Integer>;
    FFotFields : TDictionary<string, Boolean>;
    FFotSetBy  : TDictionary<string, Boolean>;
    FFotClasses: TDictionary<string, Boolean>;
    FEmitted   : TDictionary<string, Boolean>;
    function NodeStr(const N: TTSNode): string;
    class function Canon(const AText: string): string; static;
    procedure GatherAllRoutines(const N: TTSNode; const AList: TList<TTSNode>);
    procedure Gather(const ARoot: TTSNode; const ATypes: array of string; const AList: TList<TTSNode>);
    procedure GatherWalk(const N: TTSNode; AIsRoot: Boolean; const ATypes: array of string; const AList: TList<TTSNode>);
    procedure Emit(const ARule: string; const N: TTSNode; const AMsg, ASym: string);
    function CallOf(const AStmt: TTSNode): TCallInfo;
    function ClassOf(const ARoutine: TTSNode): string;
    function FullTypeName(const ADecl: TTSNode): string;
    function SameObjectNextRound(const AIf: TTSNode; const AAddArm, AName: string): Boolean;
    function IsRecordName(const AType, AClass: string): Boolean;
    class function IsCtor(const ARoutine: TTSNode): Boolean; static;
    class procedure ParseDecl(const AText: string; const AMap: TDictionary<string, string>; const AFields: TDictionary<string, Boolean>); static;
    procedure LocalsOf(const ARoutine: TTSNode; const ALocals, AAll: TDictionary<string, string>);
    class function IsCreateText(const ACanon: string): Boolean; static;
    function CreateArgs(const ARhs: TTSNode; out AArgs: TArray<string>): Boolean;
    procedure CollectFileFacts;
    procedure MarkHandled(const ARoutine: TTSNode; const AClass: string);
    procedure CheckFieldCreated;
    procedure CheckOwnedItems;
    procedure CheckForeachFree(const AForeach: TTSNode; const AOwning: TDictionary<string, string>);
    procedure CheckOwnedRoutine(const ARoutine: TTSNode; const AIdx: Integer);
    procedure CheckMismatch(const ARoutine: TTSNode);
    procedure CollectFotClasses;
    function FotTypeOf(const ARoutine: TTSNode; const ALocals: TDictionary<string, string>; const ATarget: string): Boolean;
    procedure CheckFotRoutine(const ARoutine: TTSNode; const AIdx: Integer);
    procedure CheckFotOtherMethods;
    procedure CheckPairs(const ARoutine: TTSNode);
  public
    constructor Create(const AFile: string; const ASrc: TBytes);
    destructor Destroy; override;
    function Run(const ARoot: TTSNode): TArray<TLintFinding>;
  end;

function StripGeneric(const AName: string): string;
var
  P: Integer;
begin
  P:= Pos('<', AName);
  Result:= if P > 0 then Copy(AName, 1, P - 1) else AName;
end;

{ A statement call that allocates through a var parameter: New(P), GetMem(P, n),
  ReallocMem(P, n). }
function AllocOf(const C: TCallInfo; out AName, AFamily: string): Boolean;
begin
  AName  := C.Arg0;
  AFamily:= '';
  if C.Arg0 <> '' then
  begin
    if C.Callee = 'new' then AFamily:= FAM_NEW
    else if (C.Callee = 'getmem') or (C.Callee = 'reallocmem') then AFamily:= FAM_MEM;
  end;
  Result:= AFamily <> '';
end;

{ A statement call that releases memory or an object: which family it belongs
  to, the pointer's canonical name and its source spelling. }
function ReleaseOf(const C: TCallInfo; out AFamily, AName, ARaw: string): Boolean;
begin
  AFamily:= '';
  AName  := C.Arg0;
  ARaw   := C.Arg0Raw;
  if C.Arg0 <> '' then
  begin
    if C.Callee = 'freemem' then AFamily:= FAM_MEM
    else if C.Callee = 'dispose' then AFamily:= FAM_NEW
    else if C.Callee = 'strdispose' then AFamily:= FAM_STR
    else if C.Callee = 'freeandnil' then AFamily:= FAM_OBJ;
  end
  else if (C.Recv <> '') and ((C.Meth = 'free') or (C.Meth = 'disposeof')) then
  begin
    AFamily:= FAM_OBJ;
    AName  := C.Recv;
    ARaw   := C.RecvRaw;
  end;
  Result:= AFamily <> '';
end;
{ Constructor of a control that takes an owner or parent: TLabel.Create(Panel). }
function IsOwnedControlCreate(const ARhsCanon: string): Boolean;
var
  Cls: string;
  D  : Integer;
begin
  Cls:= Copy(ARhsCanon, 1, Pos('.create', ARhsCanon + '.create') - 1);
  D:= LastDelimiter('.', Cls);
  Cls:= Copy(Cls, D + 1, MaxInt);
  Result:= (IndexStr(Cls, OWNED_CONTROLS) >= 0) or StartsStr('tcx', Cls) or StartsStr('tdx', Cls);
end;

function IsContainerType(const ACanonType: string): Boolean;
begin
  { 2.5 FPFIX25-7B: TComponentList is NOT a container of this rule. It registers FreeNotification on every
    item and Extracts a component that is freed (System.Contnrs HandleFreeNotify), so `Chart.Free` on a
    listed component is the supported way to remove it, not a double free (SelectedCharts.pas:714,
    OperationAnalysis.pas:2282 read this way). TObjectList / TObjectDictionary have no such notification. }
  Result:= SameText(StripGeneric(ACanonType), 'tobjectlist') or SameText(StripGeneric(ACanonType), 'tobjectdictionary');
end;

constructor TOwnershipScan.Create(const AFile: string; const ASrc: TBytes);
begin
  inherited Create;
  FFile      := AFile;
  FSrc       := ASrc;
  FFindings  := TList<TLintFinding>.Create;
  FRoutines  := TList<TTSNode>.Create;
  FFileTypes := TDictionary<string, string>.Create;
  FFieldType := TDictionary<string, string>.Create;
  FFieldNames:= TDictionary<string, Boolean>.Create;
  FHandled   := TDictionary<string, Boolean>.Create;
  FClasses   := TDictionary<string, Boolean>.Create;
  FRecords   := TDictionary<string, Boolean>.Create;
  FOwnFlags  := TDictionary<string, Integer>.Create;
  FFotFields := TDictionary<string, Boolean>.Create;
  FFotSetBy  := TDictionary<string, Boolean>.Create;
  FFotClasses:= TDictionary<string, Boolean>.Create;
  FEmitted   := TDictionary<string, Boolean>.Create;
end;

destructor TOwnershipScan.Destroy;
begin
  FEmitted.Free;
  FFotClasses.Free;
  FFotSetBy.Free;
  FFotFields.Free;
  FOwnFlags.Free;
  FHandled.Free;
  FRecords.Free;
  FClasses.Free;
  FFieldNames.Free;
  FFieldType.Free;
  FFileTypes.Free;
  FRoutines.Free;
  FFindings.Free;
  inherited Destroy;
end;

function TOwnershipScan.NodeStr(const N: TTSNode): string;
var
  S, E, L: Integer;
begin
  Result:= '';
  if N.IsNull then Exit;
  S:= Integer(N.StartByte);
  E:= Integer(N.EndByte);
  L:= E - S;
  if (L <= 0) or (S < 0) or (E > Length(FSrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(FSrc, S, L);
end;

{ Lower-cased, blanks removed, a leading 'self.' dropped: 'Self.FLock' and
  'FLock' name the same thing. }
class function TOwnershipScan.Canon(const AText: string): string;
begin
  Result:= LowerCase(StringReplace(StringReplace(StringReplace(Trim(AText), ' ', '', [rfReplaceAll]),
    #13, '', [rfReplaceAll]), #10, '', [rfReplaceAll]));
  if StartsText('self.', Result) then Delete(Result, 1, Length('self.'));
end;

procedure TOwnershipScan.GatherWalk(const N: TTSNode; AIsRoot: Boolean; const ATypes: array of string;
  const AList: TList<TTSNode>);
var
  I, J: Integer;
begin
  if N.IsNull then Exit;
  if (not AIsRoot) and ((N.NodeType = 'defProc') or (N.NodeType = 'lambda')) then Exit;
  for J:= Low(ATypes) to High(ATypes) do
    if N.NodeType = ATypes[J] then
    begin
      AList.Add(N);
      Break;
    end;
  for I:= 0 to N.NamedChildCount - 1 do GatherWalk(N.NamedChild(I), False, ATypes, AList);
end;

{ Every defProc of the file, nested ones included, in document order. }
procedure TOwnershipScan.GatherAllRoutines(const N: TTSNode; const AList: TList<TTSNode>);
var
  I: Integer;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'defProc' then AList.Add(N);
  for I:= 0 to N.NamedChildCount - 1 do GatherAllRoutines(N.NamedChild(I), AList);
end;

{ Document-order walk; a nested routine or anonymous method is not entered
  (it has its own scan). }
procedure TOwnershipScan.Gather(const ARoot: TTSNode; const ATypes: array of string; const AList: TList<TTSNode>);
begin
  GatherWalk(ARoot, True, ATypes, AList);
end;

procedure TOwnershipScan.Emit(const ARule: string; const N: TTSNode; const AMsg, ASym: string);
var
  P, Q: TTSPoint;
  F   : TLintFinding;
  Key : string;
begin
  P:= N.StartPoint;
  Q:= N.EndPoint;
  Key:= Format('%s|%d|%d', [ARule, Integer(P.Row), Integer(P.Column)]);
  if FEmitted.ContainsKey(Key) then Exit;
  FEmitted.Add(Key, True);
  F:= Default(TLintFinding);
  F.RuleId    := ARule;
  F.Severity  := 'warning';
  F.Message   := AMsg;
  F.FilePath  := FFile;
  F.StartLine := Integer(P.Row) + 1;
  F.StartCol  := TAstParseCache.CharCol(F.FilePath, P); { 1.52 BK-COLS2: character column }
  F.EndLine   := Integer(Q.Row) + 1;
  F.EndCol    := TAstParseCache.CharCol(F.FilePath, Q); { 1.52 BK-COLS2: character column }
  F.SymbolName:= ASym;
  FFindings.Add(F);
end;

{ The call a statement makes: receiver, method and first argument. }
function TOwnershipScan.CallOf(const AStmt: TTSNode): TCallInfo;
var
  Kid, Ent, Args, A0: TTSNode;
  Dot               : Integer;
begin
  Result:= Default(TCallInfo);
  if (AStmt.NodeType <> 'statement') or (AStmt.NamedChildCount <> 1) then Exit;
  Kid:= AStmt.NamedChild(0);
  Result.Node:= Kid;
  if Kid.NodeType = 'exprCall' then
  begin
    Ent:= Kid.ChildByField('entity');
    Result.Callee:= Canon(NodeStr(Ent));
    if (Ent.NodeType = 'exprDot') then Result.RecvRaw:= Trim(NodeStr(Ent.ChildByField('lhs')));
    Args:= Kid.ChildByField('args');
    if (not Args.IsNull) and (Args.NamedChildCount > 0) then
    begin
      A0:= Args.NamedChild(0);
      Result.Arg0   := Canon(NodeStr(A0));
      Result.Arg0Raw:= Trim(NodeStr(A0));
    end;
  end
  else if (Kid.NodeType = 'exprDot') or (Kid.NodeType = 'identifier') then
  begin
    Result.Callee:= Canon(NodeStr(Kid));
    if Kid.NodeType = 'exprDot' then Result.RecvRaw:= Trim(NodeStr(Kid.ChildByField('lhs')));
  end
  else Exit;
  Dot:= LastDelimiter('.', Result.Callee);
  Result.Meth:= Copy(Result.Callee, Dot + 1, MaxInt);
  if Dot > 0 then Result.Recv:= Copy(Result.Callee, 1, Dot - 1);
end;

function TOwnershipScan.ClassOf(const ARoutine: TTSNode): string;
var
  Nm: string;
  D : Integer;
begin
  Result:= '';
  Nm:= Trim(NodeStr(ARoutine.ChildByField('header').ChildByField('name')));
  D:= LastDelimiter('.', Nm);
  if D > 1 then Result:= Copy(Nm, 1, D - 1);
end;

class function TOwnershipScan.IsCtor(const ARoutine: TTSNode): Boolean;
var
  H: TTSNode;
  I: Integer;
begin
  Result:= False;
  H:= ARoutine.ChildByField('header');
  if H.IsNull then Exit;
  for I:= 0 to H.ChildCount - 1 do
    if H.Child(I).NodeType = 'kConstructor' then Exit(True);
end;

{ 'A, B: T;' -> A and B both typed T (canonical, blanks removed). }
class procedure TOwnershipScan.ParseDecl(const AText: string; const AMap: TDictionary<string, string>;
  const AFields: TDictionary<string, Boolean>);
var
  P, Cut  : Integer;
  Names, T: string;
  Nm      : string;
begin
  P:= Pos(':', AText);
  if P < 2 then Exit;
  Names:= Copy(AText, 1, P - 1);
  T:= Copy(AText, P + 1, MaxInt);
  Cut:= Pos(';', T);
  if Cut > 0 then T:= Copy(T, 1, Cut - 1);
  Cut:= Pos('=', T);
  if Cut > 0 then T:= Copy(T, 1, Cut - 1);
  T:= StringReplace(StringReplace(StringReplace(Trim(T), ' ', '', [rfReplaceAll]), #13, '', [rfReplaceAll]),
    #10, '', [rfReplaceAll]);
  for Nm in Names.Split([',']) do
    if Trim(Nm) <> '' then
    begin
      AMap.AddOrSetValue(LowerCase(Trim(Nm)), T);
      if AFields <> nil then AFields.AddOrSetValue(LowerCase(Trim(Nm)), True);
    end;
end;

{ Locals (declVars only) go to ALocals; locals plus parameters go to AAll. }
procedure TOwnershipScan.LocalsOf(const ARoutine: TTSNode; const ALocals, AAll: TDictionary<string, string>);
var
  I, J  : Integer;
  K, D  : TTSNode;
  Args  : TTSNode;
begin
  for I:= 0 to ARoutine.NamedChildCount - 1 do
  begin
    K:= ARoutine.NamedChild(I);
    if K.NodeType <> 'declVars' then Continue;
    for J:= 0 to K.NamedChildCount - 1 do
    begin
      D:= K.NamedChild(J);
      if D.NodeType <> 'declVar' then Continue;
      ParseDecl(NodeStr(D), ALocals, nil);
      ParseDecl(NodeStr(D), AAll, nil);
    end;
  end;
  Args:= ARoutine.ChildByField('header').ChildByField('args');
  if Args.IsNull then Exit;
  for J:= 0 to Args.NamedChildCount - 1 do
  begin
    D:= Args.NamedChild(J);
    if D.NodeType = 'declArg' then ParseDecl(NodeStr(D), AAll, nil);
  end;
end;

{ 'tfoo.create' / 'unit.tfoo<x>.create': a class constructor call by the
  Delphi T-prefix convention. }
class function TOwnershipScan.IsCreateText(const ACanon: string): Boolean;
var
  Cls: string;
  D  : Integer;
begin
  Result:= False;
  if not EndsText('.create', ACanon) then Exit;
  Cls:= Copy(ACanon, 1, Length(ACanon) - Length('.create'));
  D:= LastDelimiter('.', Cls);
  Cls:= Copy(Cls, D + 1, MaxInt);
  Result:= (Length(Cls) > 1) and (Cls[1] = 't');
end;

{ True when ARhs is `TFoo.Create` or `TFoo.Create(args)`; AArgs holds the
  canonical argument texts. }
function TOwnershipScan.CreateArgs(const ARhs: TTSNode; out AArgs: TArray<string>): Boolean;
var
  Args: TTSNode;
  I   : Integer;
begin
  AArgs:= nil;
  Result:= False;
  if ARhs.NodeType = 'exprDot' then
    Exit(IsCreateText(Canon(NodeStr(ARhs))));
  if ARhs.NodeType <> 'exprCall' then Exit;
  if not IsCreateText(Canon(NodeStr(ARhs.ChildByField('entity')))) then Exit;
  Result:= True;
  Args:= ARhs.ChildByField('args');
  if Args.IsNull then Exit;
  SetLength(AArgs, Args.NamedChildCount);
  for I:= 0 to Args.NamedChildCount - 1 do AArgs[I]:= Canon(NodeStr(Args.NamedChild(I)));
end;

procedure TOwnershipScan.CollectFileFacts;
var
  Decls: TList<TTSNode>;
  N    : TTSNode;
  Types: TList<TTSNode>;
  Cls  : TTSNode;
  CName: string;
  Flds : TList<TTSNode>;
  F    : TTSNode;
  Tmp  : TDictionary<string, string>;
  Pair : TPair<string, string>;
begin
  Decls:= TList<TTSNode>.Create;
  Types:= TList<TTSNode>.Create;
  Flds := TList<TTSNode>.Create;
  Tmp  := TDictionary<string, string>.Create;
  try
    Gather(FRootNode, ['declVar', 'declField'], Decls);
    for N in Decls do ParseDecl(NodeStr(N), FFileTypes, nil);
    Gather(FRootNode, ['declType'], Types);
    for N in Types do
    begin
      Cls:= N.ChildByField('type');
      if (not Cls.IsNull) and (Cls.NodeType = 'type') and (Cls.NamedChildCount > 0) then Cls:= Cls.NamedChild(0);
      if Cls.IsNull or (Cls.NodeType <> 'declClass') then Continue;
      CName:= LowerCase(StripGeneric(Trim(NodeStr(N.ChildByField('name')))));
      { 2.8: a record with a constructor needs no Free. 2.9: filed under its full name (touter.tnode), see IsRecordName }
      if TRegEx.IsMatch(NodeStr(Cls), '^\s*(?:packed\s+)?record\b', [roIgnoreCase]) then FRecords.AddOrSetValue(FullTypeName(N), True) else FClasses.AddOrSetValue(CName, True);  // dl:ok regex-created-in-loop@37cd -- one short pattern on the head of each declared type of a unit
      Flds.Clear;
      Gather(Cls, ['declField'], Flds);
      for F in Flds do
      begin
        Tmp.Clear;
        ParseDecl(NodeStr(F), Tmp, FFieldNames);
        for Pair in Tmp do FFieldType.AddOrSetValue(CName + '.' + Pair.Key, Pair.Value);
      end;
    end;
  finally
    Tmp.Free;
    Flds.Free;
    Types.Free;
    Decls.Free;
  end;
end;

{ Records what each method of AClass does with a field: frees it, hands it to a
  call, or stores it elsewhere -- all of which stop it being a leak. }
procedure TOwnershipScan.MarkHandled(const ARoutine: TTSNode; const AClass: string);
var
  FldType: string;
  L  : TList<TTSNode>;
  N  : TTSNode;
  C  : TCallInfo;
  I  : Integer;
begin
  L:= TList<TTSNode>.Create;
  try
    Gather(ARoutine, ['statement', 'exprArgs', 'assignment'], L);
    for N in L do
      if N.NodeType = 'statement' then
      begin
        C:= CallOf(N);
        { 2.9 W52: FGate.Release gives a semaphore back, the object stays }
        var GivesBack: Boolean:= (C.Meth = 'release') and FFieldType.TryGetValue(AClass + '.' + C.Recv, FldType) and MatchText(FldType, GIVEN_BACK_TYPES);
        if (C.Recv <> '') and MatchStr(C.Meth, ['free', 'disposeof', 'destroy', 'release']) and not GivesBack then
          FHandled.AddOrSetValue(AClass + '|' + C.Recv, True);
      end
      else if N.NodeType = 'exprArgs' then
      begin
        { a named argument Foo(Name := FField) hands on its VALUE; the label is no field }
        for I:= 0 to N.NamedChildCount - 1 do
          FHandled.AddOrSetValue(AClass + '|' + Canon(NodeStr(ArgValueNode(N.NamedChild(I)))), True);
      end
      else
        FHandled.AddOrSetValue(AClass + '|' + Canon(NodeStr(N.ChildByField('rhs'))), True);
  finally
    L.Free;
  end;
end;

{ 'touter.tnode' for the type TNode declared inside TOuter, 'tnode' for one of the unit. }
function TOwnershipScan.FullTypeName(const ADecl: TTSNode): string;
begin
  Result:= '';
  var Up: TTSNode:= ADecl;
  while not Up.IsNull do
  begin
    if Up.NodeType = 'declType' then Result:= LowerCase(StripGeneric(Trim(NodeStr(Up.ChildByField('name'))))) + (if Result = '' then '' else '.' + Result);
    Up:= Up.Parent;
  end;
end;

{ 2.9: AType, as the class AClass (lower case) writes it, is a record of this file: one of the unit, or one declared
  inside AClass or a class around it. A record inside another class has its name to itself. }
function TOwnershipScan.IsRecordName(const AType, AClass: string): Boolean;
begin
  if FRecords.ContainsKey(AType) then Exit(True);
  Result:= False;
  var Scope: string:= AClass;
  while (Scope <> '') and not Result do
  begin
    Result:= FRecords.ContainsKey(Scope + '.' + AType);
    Scope:= Copy(Scope, 1, LastDelimiter('.', Scope) - 1);
  end;
end;

procedure TOwnershipScan.CheckFieldCreated;
const
  COLLECTION_ARG = '(?i)\.\w*(?:layers|columns|items|panels|sections|bands|buttons|nodes|collection)$';
  OWNER_TYPES: array[0..8] of string = ('TPanel', 'TForm', 'TFrame', 'TScrollBox', 'TGroupBox', 'TTabSheet', 'TPageControl', 'TWinControl', 'TComponent');
var
  R, A    : TTSNode;
  Assigns : TList<TTSNode>;
  Cls, Fld: string;
  FldRaw  : string;
  ClsRaw  : string;
  FldType : string;
  Args    : TArray<string>;
  Arg     : string;
  Owned   : Boolean;
begin
  Assigns:= TList<TTSNode>.Create;
  try
    for R in FRoutines do
    begin
      ClsRaw:= ClassOf(R);
      if ClsRaw <> '' then MarkHandled(R, LowerCase(ClsRaw));
    end;
    for R in FRoutines do
    begin
      if not IsCtor(R) then Continue;
      ClsRaw:= ClassOf(R);
      if ClsRaw = '' then Continue;
      Cls:= LowerCase(ClsRaw);
      Assigns.Clear;
      Gather(R, ['assignment'], Assigns);
      var OfACollection: TRegEx:= TRegEx.Create(COLLECTION_ARG);
      for A in Assigns do
      begin
        FldRaw:= Trim(NodeStr(A.ChildByField('lhs')));
        if StartsText('self.', FldRaw) then Delete(FldRaw, 1, Length('self.'));
        Fld:= LowerCase(FldRaw);
        if not FFieldType.TryGetValue(Cls + '.' + Fld, FldType) then Continue;
        if not CreateArgs(A.ChildByField('rhs'), Args) then Continue;
        Owned:= False;
        for Arg in Args do
          { FPFIX25-7: the Application singleton is an owner too -- TTable.Create(Application) hands the object on }
          if MatchStr(Arg, ['self', 'aowner', 'owner', 'powner', 'application']) then Owned:= True;
        { TTileLayer.Create(ImgView.Layers): an item is made in the collection that frees it }
        if (Length(Args) > 0) and OfACollection.IsMatch(Args[0]) then Owned:= True;
        { TMeter.Create(FPanel): the panel owns it. FView := TView.Create(nil); FView.Parent := X: a parent frees its controls }
        var OwnerType: string;
        if (Length(Args) > 0) and FFieldType.TryGetValue(Cls + '.' + LowerCase(Args[0]), OwnerType) and MatchText(OwnerType, OWNER_TYPES) then Owned:= True;
        if TRegEx.IsMatch(NodeStr(R), '\b' + TRegEx.Escape(FldRaw) + '\s*\.\s*Parent\s*:=', [roIgnoreCase]) then Owned:= True;
        if Owned then Continue;
        if (Length(Args) > 0) and IsOwnedControlCreate(Canon(NodeStr(A.ChildByField('rhs')))) then Continue;
        if (Length(FldType) > 1) and (FldType[1] = 'I') and CharInSet(FldType[2], ['A'..'Z']) then Continue;
        if (MatchText(StripGeneric(FldType), RECORD_TYPES) and not FClasses.ContainsKey(LowerCase(FldType))) or IsRecordName(LowerCase(StripGeneric(FldType)), Cls) then Continue;
        if FHandled.ContainsKey(Cls + '|' + Fld) then Continue;
        Emit(RULE_FIELD, A, Format('Field %s is created in the constructor of %s but no method of the class frees it, ' +
          'hands it on or stores it elsewhere -- it leaks when the owner is destroyed; free it in the destructor',
          [FldRaw, ClsRaw]), ClsRaw + '.' + FldRaw);
      end;
    end;
  finally
    Assigns.Free;
  end;
end;

{ 2.9: a statement that can raise runs after AAdd and before the byte AEnd: L.Add(Obj); Work; except. Storing a plain name
  or nil cannot raise, the end of a section in a finally part does not either, and the other arm of an if does not run. }
function WorkFollows(const AAdd: TTSNode; AEnd: Cardinal): Boolean;
begin
  Result:= False;
  var Cur: TTSNode:= AAdd;
  while (not Cur.Parent.IsNull) and (Cur.EndByte <= AEnd) do
  begin
    if Cur.Parent.NodeType <> 'ifElse' then
      for var I: Integer:= 0 to Cur.Parent.NamedChildCount - 1 do
      begin
        var Next: TTSNode:= Cur.Parent.NamedChild(I);
        if Next.NodeType = 'kFinally' then Break;
        if (Next.StartByte < Cur.EndByte) or (Next.StartByte >= AEnd) or Next.NodeType.StartsWith('k')
          or MatchStr(Next.NodeType, ['comment', 'pp']) then Continue;
        if (Next.NodeType <> 'assignment') or not MatchStr(Next.ChildByField('rhs').NodeType, ['identifier', 'kNil', 'kTrue', 'kFalse', 'literalNumber'])
          or (Next.ChildByField('lhs').NodeType <> 'identifier') then Exit(True);
      end;
    Cur:= Cur.Parent;
  end;
end;

{ 2.8: N stands behind the `except` of a try: it runs only when the protected part, the Add included, failed.
  2.9: when AAdded (the Add, or a null node) is over before something else fails, the list has the object already. }
function InExceptPart(const N, AAdded: TTSNode): Boolean;
var
  Cur, Up: TTSNode;
  I      : Integer;
begin
  Result:= False;
  Cur:= N;
  Up:= N.Parent;
  while (not Up.IsNull) and (Up.NodeType <> 'defProc') do
  begin
    if Up.NodeType = 'try' then
      for I:= 0 to Up.ChildCount - 1 do
        if (Up.Child(I).NodeType = 'kExcept') and (Up.Child(I).StartByte < Cur.StartByte) then
          Exit(AAdded.IsNull or (AAdded.StartByte > Up.Child(I).StartByte) or not WorkFollows(AAdded, Up.Child(I).StartByte));
    Cur:= Up;
    Up:= Up.Parent;
  end;
end;

{ 2.9: the if AIf stands in a loop that does not give AName a new object, so one round adds it and the next one frees it.
  AAddArm that leaves the loop ends it before that. }
function TOwnershipScan.SameObjectNextRound(const AIf: TTSNode; const AAddArm, AName: string): Boolean;
begin
  Result:= False;
  var Up: TTSNode:= AIf.Parent;
  while (not Up.IsNull) and (Up.NodeType <> 'defProc') and not MatchStr(Up.NodeType, ['for', 'foreach', 'while', 'repeat']) do Up:= Up.Parent;
  if Up.IsNull or (Up.NodeType = 'defProc') then Exit;
  Result:= not TRegEx.IsMatch(NodeStr(Up), '\b' + TRegEx.Escape(AName) + '\s*(?::\s*[\w.<>]+\s*)?(?::=|\bin\b)', [roIgnoreCase])
    and not TRegEx.IsMatch(AAddArm, '\b(break|exit|raise)\b', [roIgnoreCase]);
end;

{ 2.8: A and B stand in different arms of one if .. else, so one run never executes both. AIf and AArm receive that if
  and the arm of A. }
function InOtherArm(const A, B: TTSNode; out AIf, AArm: TTSNode): Boolean; overload;
var
  Up  : TTSNode;
  I   : Integer;
  Arm : TTSNode;
begin
  Result:= False;
  Up:= A.Parent;
  while (not Up.IsNull) and (Up.NodeType <> 'defProc') do
  begin
    if (Up.NodeType = 'ifElse') and (Up.StartByte <= B.StartByte) and (Up.EndByte >= B.EndByte) then
      for I:= 0 to Up.NamedChildCount - 1 do
      begin
        Arm:= Up.NamedChild(I);
        if (Arm.StartByte <= A.StartByte) and (Arm.EndByte >= A.EndByte) then
        begin
          AIf := Up;
          AArm:= Arm;
          Exit((B.StartByte < Arm.StartByte) or (B.EndByte > Arm.EndByte));
        end;
      end;
    Up:= Up.Parent;
  end;
end;

function InOtherArm(const A, B: TTSNode): Boolean; overload;
var
  WholeIf, Arm: TTSNode;
begin
  Result:= InOtherArm(A, B, WholeIf, Arm);
end;

{ Ownership of a container created by AArgs: 1 = owns its items, 2 = does not. }
function ContainerOwnership(const ATypeName: string; const AArgs: TArray<string>): Integer;
var
  Arg: string;
begin
  if SameText(StripGeneric(ATypeName), 'tobjectdictionary') then
  begin
    Result:= 2;
    for Arg in AArgs do
      if ContainsText(Arg, 'doownsvalues') then Result:= 1;
  end
  else
  begin
    Result:= 1;
    for Arg in AArgs do
      if Arg = 'false' then Result:= 2;
  end;
end;

procedure TOwnershipScan.CheckOwnedItems;
var
  I       : Integer;
  Locals  : TDictionary<string, string>;
  All     : TDictionary<string, string>;
  Assigns : TList<TTSNode>;
  A       : TTSNode;
  Nm, T   : string;
  Args    : TArray<string>;
  Key     : string;
  Flag    : Integer;
begin
  { pass 1: how is each container created? }
  Locals := TDictionary<string, string>.Create;
  All    := TDictionary<string, string>.Create;
  Assigns:= TList<TTSNode>.Create;
  try
    for I:= 0 to FRoutines.Count - 1 do
    begin
      Locals.Clear;
      All.Clear;
      LocalsOf(FRoutines[I], Locals, All);
      Assigns.Clear;
      Gather(FRoutines[I], ['assignment'], Assigns);
      for A in Assigns do
      begin
        Nm:= Canon(NodeStr(A.ChildByField('lhs')));
        if (not All.TryGetValue(Nm, T)) and (not FFileTypes.TryGetValue(Nm, T)) then Continue;
        if not IsContainerType(T) then Continue;
        if not CreateArgs(A.ChildByField('rhs'), Args) then Continue;
        Key:= if Locals.ContainsKey(Nm) then IntToStr(I) + '|' + Nm else Nm;
        if not FOwnFlags.TryGetValue(Key, Flag) then Flag:= 0;
        FOwnFlags.AddOrSetValue(Key, Flag or ContainerOwnership(T, Args));
      end;
    end;
  finally
    Assigns.Free;
    All.Free;
    Locals.Free;
  end;
  for I:= 0 to FRoutines.Count - 1 do CheckOwnedRoutine(FRoutines[I], I);
end;

procedure TOwnershipScan.CheckForeachFree(const AForeach: TTSNode; const AOwning: TDictionary<string, string>);
var
  Inner: TList<TTSNode>;
  S    : TTSNode;
  C    : TCallInfo;
  Lst  : string;
  Iter : string;
begin
  Lst:= Canon(NodeStr(AForeach.ChildByField('iterable')));
  if not AOwning.ContainsKey(Lst) then Exit;
  Iter:= Trim(NodeStr(AForeach.ChildByField('iterator')));
  if StartsText('var ', Iter) then Delete(Iter, 1, Length('var '));
  Iter:= Canon(Iter);
  Inner:= TList<TTSNode>.Create;
  try
    Gather(AForeach.ChildByField('body'), ['statement'], Inner);
    for S in Inner do
    begin
      C:= CallOf(S);
      if ((C.Recv = Iter) and (C.Meth = 'free')) or ((C.Callee = 'freeandnil') and (C.Arg0 = Iter)) then
        Emit(RULE_OWNED, S.NamedChild(0), Format('%s is freed here but the container %s already owns its items -- ' +
          'double free; drop the Free or create the container with OwnsObjects = False', [Trim(NodeStr(S.NamedChild(0))), Lst]), '');
    end;
  finally
    Inner.Free;
  end;
end;

procedure TOwnershipScan.CheckOwnedRoutine(const ARoutine: TTSNode; const AIdx: Integer);
var
  Locals, All: TDictionary<string, string>;
  Owning     : TDictionary<string, string>;
  Alias      : TDictionary<string, string>;
  Extracted  : TDictionary<string, Boolean>;
  AddedAt    : TDictionary<string, TTSNode>; { item -> the statement that added it }
  Added      : TTSNode;
  WholeIf    : TTSNode;
  AddArm     : TTSNode;
  Nodes      : TList<TTSNode>;
  N          : TTSNode;
  C          : TCallInfo;
  Nm, T, Key : string;
  Flag       : Integer;
  Rhs        : TTSNode;
  RhsC, Base : string;
begin
  Locals   := TDictionary<string, string>.Create;
  All      := TDictionary<string, string>.Create;
  Owning   := TDictionary<string, string>.Create;
  Alias    := TDictionary<string, string>.Create;
  AddedAt  := TDictionary<string, TTSNode>.Create;
  Extracted:= TDictionary<string, Boolean>.Create;
  Nodes    := TList<TTSNode>.Create;
  try
    LocalsOf(ARoutine, Locals, All);
    { owning containers visible here: locals, then file-wide names }
    for Nm in All.Keys do
      if IsContainerType(All[Nm]) and FOwnFlags.TryGetValue(IntToStr(AIdx) + '|' + Nm, Flag) and (Flag = 1) then
        Owning.AddOrSetValue(Nm, '');
    for Nm in FFileTypes.Keys do
      if IsContainerType(FFileTypes[Nm]) and (not All.ContainsKey(Nm)) and FOwnFlags.TryGetValue(Nm, Flag) and (Flag = 1) then
        Owning.AddOrSetValue(Nm, '');
    if Owning.Count = 0 then Exit;
    Gather(ARoutine, ['foreach', 'assignment', 'statement'], Nodes);
    for N in Nodes do
      if N.NodeType = 'statement' then
      begin
        C:= CallOf(N);
        if (C.Meth = 'extract') and (C.Recv <> '') then Extracted.AddOrSetValue(C.Recv, True);
      end;
    for N in Nodes do
    begin
      if N.NodeType = 'foreach' then CheckForeachFree(N, Owning)
      else if N.NodeType = 'assignment' then
      begin
        Nm := Canon(NodeStr(N.ChildByField('lhs')));
        Rhs:= N.ChildByField('rhs');
        Alias.Remove(Nm);
        if Rhs.NodeType = 'exprSubscript' then
        begin
          Base:= Canon(NodeStr(Rhs.ChildByField('entity')));
          if EndsText('.items', Base) then Base:= Copy(Base, 1, Length(Base) - Length('.items'));
          RhsC:= Base;
          if Owning.ContainsKey(RhsC) then Alias.AddOrSetValue(Nm, RhsC);
        end;
      end
      else
      begin
        C:= CallOf(N);
        if (C.Meth = 'add') and Owning.ContainsKey(C.Recv) and (C.Arg0 <> '') and (not IsCreateText(C.Arg0)) and
           (not ContainsStr(C.Arg0, '(')) then
        begin
          Alias.AddOrSetValue(C.Arg0, C.Recv);
          AddedAt.AddOrSetValue(C.Arg0, N);
        end
        else if ((C.Meth = 'free') and (C.Recv <> '')) or ((C.Callee = 'freeandnil') and (C.Arg0 <> '')) then
        begin
          Key:= if C.Callee = 'freeandnil' then C.Arg0 else C.Recv;
          if not AddedAt.TryGetValue(Key, Added) then Added:= Default(TTSNode);
          if Alias.TryGetValue(Key, T) and (not Extracted.ContainsKey(T)) and not InExceptPart(N, Added)  // dl:ok boolean-expression-complexity@fb0d -- the exceptions of one finding, each a named question
             and not ((not Added.IsNull) and InOtherArm(Added, N, WholeIf, AddArm)
               and not SameObjectNextRound(WholeIf, NodeStr(AddArm), Key)) then
            Emit(RULE_OWNED, C.Node, Format('%s is freed here but the container %s already owns its items -- ' +
              'double free; drop the Free or create the container with OwnsObjects = False', [Trim(NodeStr(C.Node)), T]), '');
        end;
      end;
    end;
  finally
    Nodes.Free;
    AddedAt.Free;
    Extracted.Free;
    Alias.Free;
    Owning.Free;
    All.Free;
    Locals.Free;
  end;
end;

procedure TOwnershipScan.CheckMismatch(const ARoutine: TTSNode);
var
  Locals, All: TDictionary<string, string>;
  Fam        : TDictionary<string, string>;
  Nodes      : TList<TTSNode>;
  N, Rhs     : TTSNode;
  C          : TCallInfo;
  P, Allocd  : string;
  Rel, Entity: string;
  Raw, Repl  : string;
  Args       : TArray<string>;

  function ReplacementFor(const AFam, ARaw: string): string;
  begin
    if AFam = FAM_MEM then Result:= 'FreeMem(' + ARaw + ')'
    else if AFam = FAM_NEW then Result:= 'Dispose(' + ARaw + ')'
    else if AFam = FAM_STR then Result:= 'StrDispose(' + ARaw + ')'
    else Result:= ARaw + '.Free';
  end;

  function FamilyName(const AFam: string): string;
  begin
    Result:= FAMILY_NAMES[IndexStr(AFam, [FAM_MEM, FAM_NEW, FAM_STR, FAM_OBJ])];
  end;

begin
  Locals:= TDictionary<string, string>.Create;
  All   := TDictionary<string, string>.Create;
  Fam   := TDictionary<string, string>.Create;
  Nodes := TList<TTSNode>.Create;
  try
    LocalsOf(ARoutine, Locals, All);
    Gather(ARoutine, ['assignment', 'statement'], Nodes);
    for N in Nodes do
    begin
      if N.NodeType = 'assignment' then
      begin
        P:= Canon(NodeStr(N.ChildByField('lhs')));
        Rhs:= N.ChildByField('rhs');
        Fam.Remove(P);
        if Rhs.NodeType = 'exprCall' then
        begin
          Entity:= Canon(NodeStr(Rhs.ChildByField('entity')));
          if (Entity = 'getmem') or (Entity = 'allocmem') or (Entity = 'reallocmem') then Fam.AddOrSetValue(P, FAM_MEM)
          else if (Entity = 'stralloc') or (Entity = 'strnew') then Fam.AddOrSetValue(P, FAM_STR);
        end;
        if CreateArgs(Rhs, Args) then Fam.AddOrSetValue(P, FAM_OBJ);
        Continue;
      end;
      C:= CallOf(N);
      if C.Callee = '' then Continue;
      if AllocOf(C, P, Allocd) then
      begin
        Fam.AddOrSetValue(P, Allocd);
        Continue;
      end;
      if not ReleaseOf(C, Rel, P, Raw) then Continue;
      if (Length(P) > 1) and (P[1] = '@') and ((Rel = FAM_MEM) or (Rel = FAM_NEW)) then
      begin
        if Locals.ContainsKey(Copy(P, 2, MaxInt)) then
          Emit(RULE_MISMATCH, C.Node, Format('%s releases the address of a local variable -- it was never ' +
            'allocated on the heap; release the pointer that was allocated', [Trim(NodeStr(C.Node))]), '');
        Continue;
      end;
      if Fam.TryGetValue(P, Allocd) then
      begin
        if Allocd <> Rel then
        begin
          Repl:= ReplacementFor(Allocd, Raw);
          Emit(RULE_MISMATCH, C.Node, Format('%s was allocated by %s but is released by %s -- heap corruption; use %s',
            [Raw, FamilyName(Allocd), Trim(NodeStr(C.Node)), Repl]), Repl);
        end;
        Fam.Remove(P);
      end;
    end;
  finally
    Nodes.Free;
    Fam.Free;
    All.Free;
    Locals.Free;
  end;
end;

{ Classes of this file whose constructor sets FreeOnTerminate := True: every instance frees itself,
  so a WaitFor or Free on a variable of that type is a use-after-free whichever method makes it. }
procedure TOwnershipScan.CollectFotClasses;
var
  R, N : TTSNode;
  Nodes: TList<TTSNode>;
  Lhs  : string;
begin
  Nodes:= TList<TTSNode>.Create;
  try
    for R in FRoutines do
    begin
      if (not IsCtor(R)) or (ClassOf(R) = '') then Continue;
      Nodes.Clear;
      Gather(R, ['assignment'], Nodes);
      for N in Nodes do
      begin
        Lhs:= Canon(NodeStr(N.ChildByField('lhs')));
        if ((Lhs = 'freeonterminate') or (Lhs = 'self.freeonterminate')) and (Canon(NodeStr(N.ChildByField('rhs'))) = 'true') then
          FFotClasses.AddOrSetValue(LowerCase(StripGeneric(ClassOf(R))), True);
      end;
    end;
  finally
    Nodes.Free;
  end;
end;

{ True when ATarget is a local, parameter or field of this routine's class declared as a class found by CollectFotClasses. }
function TOwnershipScan.FotTypeOf(const ARoutine: TTSNode; const ALocals: TDictionary<string, string>;
  const ATarget: string): Boolean;
var
  T: string;
begin
  Result:= False;
  if FFotClasses.Count = 0 then Exit;
  if not (ALocals.TryGetValue(ATarget, T) or FFieldType.TryGetValue(LowerCase(StripGeneric(ClassOf(ARoutine))) + '.' + ATarget, T)) then Exit;
  Result:= FFotClasses.ContainsKey(LowerCase(StripGeneric(T)));
end;

procedure TOwnershipScan.CheckFotRoutine(const ARoutine: TTSNode; const AIdx: Integer);
var
  Fot         : TDictionary<string, Boolean>;
  FotAt       : TDictionary<string, TTSNode>; { thread -> the statement that sets its FreeOnTerminate }
  SetAt       : TTSNode;
  WholeIf     : TTSNode;
  SetArm      : TTSNode;
  Locals, All : TDictionary<string, string>;
  Nodes       : TList<TTSNode>;
  N           : TTSNode;
  C           : TCallInfo;
  Lhs, Recv   : string;
  Target      : string;
begin
  Fot  := TDictionary<string, Boolean>.Create;
  FotAt:= TDictionary<string, TTSNode>.Create;
  Nodes:= TList<TTSNode>.Create;
  Locals:= TDictionary<string, string>.Create;
  All   := TDictionary<string, string>.Create;
  try
    LocalsOf(ARoutine, Locals, All);
    Gather(ARoutine, ['assignment', 'statement'], Nodes);
    for N in Nodes do
    begin
      if N.NodeType = 'assignment' then
      begin
        Lhs:= Canon(NodeStr(N.ChildByField('lhs')));
        if EndsText('.freeonterminate', Lhs) then
        begin
          Recv:= Copy(Lhs, 1, Length(Lhs) - Length('.freeonterminate'));
          if Canon(NodeStr(N.ChildByField('rhs'))) = 'true' then
          begin
            Fot.AddOrSetValue(Recv, True);
            FotAt.AddOrSetValue(Recv, N);
            if FFieldNames.ContainsKey(Recv) then
            begin
              FFotFields.AddOrSetValue(Recv, True);
              FFotSetBy.AddOrSetValue(IntToStr(AIdx) + '|' + Recv, True);
            end;
          end
          else Fot.Remove(Recv);
        end
        else Fot.Remove(Lhs);
        Continue;
      end;
      C:= CallOf(N);
      Target:= '';
      if (C.Recv <> '') and ((C.Meth = 'waitfor') or (C.Meth = 'free')) then Target:= C.Recv
      else if (C.Callee = 'freeandnil') and (C.Arg0 <> '') then Target:= C.Arg0;
      if (Target <> '') and Fot.ContainsKey(Target) and not (FotAt.TryGetValue(Target, SetAt) and InOtherArm(SetAt, N, WholeIf, SetArm)
        and not SameObjectNextRound(WholeIf, NodeStr(SetArm), Target)) then  // 2.9 W52: the next round of a loop takes the other arm
        Emit(RULE_FOT, C.Node, Format('%s.FreeOnTerminate is True, so the thread frees itself -- %s may touch a ' +
          'thread that is already gone; clear FreeOnTerminate or drop the wait/free', [Target, Trim(NodeStr(C.Node))]), '')
      else if (Target <> '') and FotTypeOf(ARoutine, All, Target) then
        Emit(RULE_FOT, C.Node, Format('%s is a thread class whose constructor sets FreeOnTerminate, so it frees itself -- %s may touch a ' +
          'thread that is already gone; drop the wait/free', [Target, Trim(NodeStr(C.Node))]), '');
    end;
  finally
    All.Free;
    Locals.Free;
    Nodes.Free;
    FotAt.Free;
    Fot.Free;
  end;
end;

{ A field whose thread sets FreeOnTerminate in one method and is waited for or
  freed in another. }
procedure TOwnershipScan.CheckFotOtherMethods;
var
  I     : Integer;
  Nodes : TList<TTSNode>;
  Locals, All: TDictionary<string, string>;
  N     : TTSNode;
  C     : TCallInfo;
  Target: string;
begin
  if FFotFields.Count = 0 then Exit;
  Nodes := TList<TTSNode>.Create;
  Locals:= TDictionary<string, string>.Create;
  All   := TDictionary<string, string>.Create;
  try
    for I:= 0 to FRoutines.Count - 1 do
    begin
      Locals.Clear;
      All.Clear;
      LocalsOf(FRoutines[I], Locals, All);
      Nodes.Clear;
      Gather(FRoutines[I], ['statement'], Nodes);
      for N in Nodes do
      begin
        C:= CallOf(N);
        Target:= '';
        if (C.Recv <> '') and ((C.Meth = 'waitfor') or (C.Meth = 'free')) then Target:= C.Recv
        else if (C.Callee = 'freeandnil') and (C.Arg0 <> '') then Target:= C.Arg0;
        if (Target = '') or (not FFotFields.ContainsKey(Target)) or All.ContainsKey(Target) then Continue;
        if FFotSetBy.ContainsKey(IntToStr(I) + '|' + Target) then Continue;
        Emit(RULE_FOT, C.Node, Format('%s.FreeOnTerminate is set to True in another method, so the thread frees ' +
          'itself -- %s may touch a thread that is already gone', [Target, Trim(NodeStr(C.Node))]), '');
      end;
    end;
  finally
    All.Free;
    Locals.Free;
    Nodes.Free;
  end;
end;

procedure TOwnershipScan.CheckPairs(const ARoutine: TTSNode);
var
  Locals, All: TDictionary<string, string>;
  Dots       : TList<TTSNode>;
  Asgs       : TList<TTSNode>;
  Calls      : TList<TPairCall>;
  D          : TTSNode;
  Rhs        : string;
  Nm         : string;
  K          : Integer;
  PC         : TPairCall;
  B, E       : TPairCall;
  HasEnd     : Boolean;
  Safe       : Boolean;
  Sym        : string;

  function PairIndex(const AName: string; AIsBegin: Boolean): Integer;
  var
    J: Integer;
  begin
    Result:= -1;
    for J:= 0 to PAIR_SCREEN - 1 do
      if (AIsBegin and (PAIR_BEGIN[J] = AName)) or ((not AIsBegin) and (PAIR_END[J] = AName)) then Exit(J);
    if (not AIsBegin) and (AName = 'rollback') then Result:= PAIR_TRANSACTION;
  end;

  procedure Context(const AN: TTSNode; out AInFin, AInExc: Boolean);
  var
    Q  : TTSNode;
    J  : Integer;
    Kid: TTSNode;
  begin
    AInFin:= False;
    AInExc:= False;
    Q:= AN.Parent;
    while (not Q.IsNull) and (Q.NodeType <> 'defProc') do
    begin
      if Q.NodeType = 'try' then
        for J:= 0 to Q.ChildCount - 1 do
        begin
          Kid:= Q.Child(J);
          if (Kid.NodeType = 'kFinally') and (AN.StartByte >= Kid.EndByte) then AInFin:= True;
          if (Kid.NodeType = 'kExcept') and (AN.StartByte >= Kid.EndByte) then AInExc:= True;
        end;
      Q:= Q.Parent;
    end;
  end;

  function StatementOf(const AN: TTSNode): TTSNode;
  var
    Q: TTSNode;
  begin
    Q:= AN.Parent;
    if (not Q.IsNull) and (Q.NodeType = 'exprCall') then Q:= Q.Parent;
    Result:= Default(TTSNode);
    if (not Q.IsNull) and (Q.NodeType = 'statement') then Result:= Q;
  end;

  function SameParent(const A1, A2: TTSNode): Boolean;
  var
    P1, P2: TTSNode;
  begin
    P1:= A1.Parent;
    P2:= A2.Parent;
    Result:= (not P1.IsNull) and (not P2.IsNull) and (P1.StartByte = P2.StartByte) and (P1.EndByte = P2.EndByte) and
      (P1.NodeType = P2.NodeType);
  end;

  { 2.9: the branch AArm holds the call or assignment ACall and nothing else }
  function HoldsOnly(const AArm, ACall: TTSNode): Boolean;
  begin
    var Rest: string:= TRegEx.Replace(NodeStr(AArm), '//[^\r\n]*|\{[^}]*\}', '').Replace(Trim(NodeStr(ACall)), '');
    Result:= Trim(TRegEx.Replace(Rest, '\b(?:begin|end)\b|[;()]', '', [roIgnoreCase])) = '';
  end;

  { 2.8: if Wanted then Lock.Acquire else Lock.Release: the two never run in one pass.
    2.9: a branch that begins and then works on, with the end only in the other one, forgot its own end. A cursor is a
    state of the screen that each branch chooses (AState), no section }
  function InOtherBranch(const ABegin, AEnd: TTSNode; AState: Boolean): Boolean;
  var
    Q: TTSNode;
  begin
    Result:= False;
    Q:= ABegin.Parent;
    while (not Q.IsNull) and (Q.NodeType <> 'defProc') and not Result do
    begin
      if Q.NodeType = 'ifElse' then
      begin
        var InElse: TTSNode:= Q.ChildByField('else');
        Result:= (not InElse.IsNull) and (ABegin.EndByte <= InElse.StartByte) and
          (AEnd.StartByte >= InElse.StartByte) and (AEnd.EndByte <= InElse.EndByte) and (AState or HoldsOnly(Q.ChildByField('then'), ABegin));
      end;
      Q:= Q.Parent;
    end;
  end;

  { 2.8: nothing but calls of the same object stands between the two (Lock.Enter; Lock.Leave), so nothing can raise there }
  function NothingBetween(const ABegin, AEnd: TTSNode; const ARecv: string): Boolean;
  var
    S1, S2: TTSNode;
    Text  : string;
  begin
    S1:= StatementOf(ABegin);
    S2:= StatementOf(AEnd);
    if S1.IsNull or S2.IsNull or not SameParent(S1, S2) then Exit(False);
    Text:= TEncoding.UTF8.GetString(FSrc, Integer(S1.EndByte), Integer(S2.StartByte) - Integer(S1.EndByte));
    Text:= TRegEx.Replace(Text, '//[^\r\n]*|\{[^}]*\}', '');
    Text:= TRegEx.Replace(Text, '\b' + TRegEx.Escape(ARecv) + '\s*\.\s*(?:' + string.Join('|', PAIR_BEGIN) + '|' + string.Join('|', PAIR_END) + ')\s*;', '', [roIgnoreCase]);
    Result:= Trim(Text.Replace(';', '')) = '';
  end;

  { 2.9: what ATarget holds is still there when the routine ends: Result, a field, a parameter, an interface variable
    (which ends the section when it goes), or a local that ARest stores in one of these }
  function OutlivesRoutine(const ATarget, ARest: string): Boolean;
  var
    Ty: string;
  begin
    if not Locals.TryGetValue(Canon(ATarget), Ty) then Exit(True);
    if (Length(Ty) > 1) and (Ty[1] = 'I') and CharInSet(Ty[2], ['A'..'Z']) then Exit(True);
    Result:= False;
    for var Store: TMatch in TRegEx.Matches(ARest, '([\w.]+)\s*:=\s*' + TRegEx.Escape(ATarget) + '\s*;|\bExit\s*\(\s*' + TRegEx.Escape(ATarget) + '\s*\)', [roIgnoreCase]) do
      if (Store.Groups.Count = 1) or not Locals.ContainsKey(Canon(Store.Groups[1].Value)) then Exit(True);
  end;

  { 2.8: the begun object goes on to another owner, whose method ends the section: Result:= TAdapter.Create(Transaction).
    2.9: an owner that this routine throws away again ends nothing, and a list handed back in BeginUpdate stays frozen }
  function HandedOn(const ABegin: TPairCall): Boolean;
  var
    Rest: string;
  begin
    Rest:= NodeStr(ARoutine);
    Rest:= Copy(Rest, Pos(LowerCase(NodeStr(ABegin.Node)), LowerCase(Rest)), MaxInt);
    if (ABegin.Idx = PAIR_TRANSACTION) and TRegEx.IsMatch(Rest, '\bResult\s*:=\s*' + TRegEx.Escape(ABegin.Recv) + '\s*;', [roIgnoreCase]) then Exit(True);
    Result:= False;
    for var Made: TMatch in TRegEx.Matches(Rest, '(?:\bExit\s*\(|[(,]|([\w.]+)\s*:=)\s*T\w+(?:<[^;()]*>)?\s*\.\s*Create\w*\s*\((?:[^;]*,)?\s*' + TRegEx.Escape(ABegin.Recv) + '\s*[,)]', [roIgnoreCase]) do
      if (Made.Groups.Count = 1) or OutlivesRoutine(Made.Groups[1].Value, Rest) then Exit(True);
  end;

  { 2.8: TTransaction.StartTransaction that starts one on each connection: its partner method ends them }
  function IsPartnerMethod(AIdx: Integer): Boolean;
  begin
    Result:= TRegEx.IsMatch(NodeStr(ARoutine.ChildByField('header').ChildByField('name')), '(?:^|\.)' + PAIR_BEGIN[AIdx] + '$', [roIgnoreCase]);
  end;

begin
  Locals:= TDictionary<string, string>.Create;
  All   := TDictionary<string, string>.Create;
  Dots  := TList<TTSNode>.Create;
  Asgs  := TList<TTSNode>.Create;
  Calls := TList<TPairCall>.Create;
  try
    LocalsOf(ARoutine, Locals, All);
    Gather(ARoutine, ['assignment'], Asgs);
    for D in Asgs do
    begin
      if Canon(NodeStr(D.ChildByField('lhs'))) <> 'screen.cursor' then Continue;
      Rhs:= LowerCase(Trim(NodeStr(D.ChildByField('rhs'))));
      PC:= Default(TPairCall);
      PC.Node:= D;
      PC.Recv:= 'screen';
      PC.Idx := PAIR_SCREEN;
      { FIX165 item 6 / REVFIX: any Vcl cursor constant but crDefault starts a section (crCross, crNo, crWait ...), not only the three busy cursors; a variable (a restore, e.g. crOld) is neither -- matched by the constant list, not by a 'cr' prefix. }
      if MatchText(Rhs, CURSOR_BEGIN_CONSTS) then PC.IsBegin:= True
      else if Rhs <> 'crdefault' then Continue;
      Context(D, PC.InFin, PC.InExc);
      Calls.Add(PC);
    end;
    Gather(ARoutine, ['exprDot'], Dots);
    for D in Dots do
    begin
      Nm:= LowerCase(Trim(NodeStr(D.ChildByField('rhs'))));
      PC:= Default(TPairCall);
      PC.Node:= D;
      PC.Recv:= Canon(NodeStr(D.ChildByField('lhs')));
      K:= PairIndex(Nm, True);
      if K >= 0 then PC.IsBegin:= True else K:= PairIndex(Nm, False);
      if K < 0 then Continue;
      { 2.8: Enter(List.Lock), List.Lock.Enter: a field that is named Lock, no call }
      if D.Parent.NodeType = 'exprArgs' then Continue;
      { 2.11: RegisterMethod(@TStrings.BeginUpdate, 'BeginUpdate') takes the address of the method }
      if (D.Parent.NodeType = 'exprUnary') and StartsStr('@', Trim(NodeStr(D.Parent))) then Continue;
      { 2.11: List.Lock.Acquire, Module.Lock.EndWrite: what is called is a method of the lock }
      if (Nm = 'lock') and (D.Parent.NodeType = 'exprDot') and (D.Parent.ChildByField('lhs').StartByte = D.StartByte)
        and MatchText(Trim(NodeStr(D.Parent.ChildByField('rhs'))), LOCK_METHODS) then Continue;
      PC.Idx:= K;
      Context(D, PC.InFin, PC.InExc);
      Calls.Add(PC);
    end;
    for B in Calls do
    begin
      if not B.IsBegin then Continue;
      HasEnd:= False;
      Safe  := False;
      E:= Default(TPairCall);
      var Elsewhere: Boolean:= False;
      for PC in Calls do
      begin
        if PC.IsBegin or (PC.Idx <> B.Idx) or (PC.Recv <> B.Recv) or (PC.Node.StartByte <= B.Node.StartByte) then Continue;
        if InOtherBranch(B.Node, PC.Node, B.Idx = PAIR_SCREEN) then
        begin
          Elsewhere:= True;
          Continue;
        end;
        if not HasEnd then E:= PC;
        HasEnd:= True;
        if PC.InFin or ((B.Idx = PAIR_TRANSACTION) and PC.InExc) then Safe:= True;
      end;
      if Safe or (Elsewhere and not HasEnd) then Continue;
      if HasEnd and (B.Idx <> PAIR_TRANSACTION) and (B.Idx <> PAIR_SCREEN) and NothingBetween(B.Node, E.Node, B.Recv) then Continue;
      if (not HasEnd) and (B.Idx <> PAIR_SCREEN) and (HandedOn(B) or IsPartnerMethod(B.Idx)) then Continue;
      Sym:= '';
      if HasEnd then
      begin
        if (not StatementOf(B.Node).IsNull) and (not StatementOf(E.Node).IsNull) and
           SameParent(StatementOf(B.Node), StatementOf(E.Node)) then
          Sym:= IntToStr(Integer(E.Node.StartPoint.Row) + 1);
        if B.Idx = PAIR_TRANSACTION then
          Emit(RULE_PAIR, B.Node, Format('%s: an exception before %s leaves the transaction open -- roll it back in an ' +
            'except block and raise again', [Trim(NodeStr(B.Node)), PAIR_END[B.Idx]]), '')  { no fix: Commit does not belong in a finally block }
        else
          Emit(RULE_PAIR, B.Node, Format('%s is not paired with %s inside a finally block -- an exception between the ' +
            'two leaves it unbalanced; wrap the work in try / finally', [Trim(NodeStr(B.Node)), PAIR_END[B.Idx]]), Sym);
      end
      else if Locals.ContainsKey(B.Recv) then
        Emit(RULE_PAIR, B.Node, Format('%s has no matching %s in this routine -- the local is left in the begun state',
          [Trim(NodeStr(B.Node)), PAIR_END[B.Idx]]), '');
    end;
  finally
    Calls.Free;
    Asgs.Free;
    Dots.Free;
    All.Free;
    Locals.Free;
  end;
end;

function TOwnershipScan.Run(const ARoot: TTSNode): TArray<TLintFinding>;
var
  Defs: TList<TTSNode>;
  I   : Integer;
begin
  FRootNode:= ARoot;
  Defs:= TList<TTSNode>.Create;
  try
    GatherAllRoutines(ARoot, Defs);
    FRoutines.AddRange(Defs);
  finally
    Defs.Free;
  end;
  CollectFileFacts;
  CollectFotClasses;
  CheckFieldCreated;
  CheckOwnedItems;
  for I:= 0 to FRoutines.Count - 1 do
  begin
    CheckMismatch(FRoutines[I]);
    CheckFotRoutine(FRoutines[I], I);
    CheckPairs(FRoutines[I]);
  end;
  CheckFotOtherMethods;
  Result:= FFindings.ToArray;
end;

class function TOwnershipChecker.Check(const AFile: string; const ACfg: TLintConfig;  // dl:ok unused-parameter@1578
  const AStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>;  // dl:ok unused-parameter@255c
var
  PF  : TParsedFile    ;
  Scan: TOwnershipScan ;
begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Scan:= TOwnershipScan.Create(AFile, PF.Src);
  try
    Result:= Scan.Run(PF.Tree.RootNode);
  finally
    Scan.Free;
  end;
end;

{ ---- autofixes ------------------------------------------------------------ }

{ mismatched-alloc-free: swap the release call for the allocation family's. The
  checker put the full replacement text in SymbolName; '' (a @Local release)
  has no fix. Single-line spans only. }
function FixMismatchedAlloc(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  Line, Span: string;
  E         : TTextEdit;
begin
  Result:= nil;
  if (AFinding.SymbolName = '') or (AFinding.StartLine <> AFinding.EndLine) or (AFinding.StartLine > ALines.Count) then Exit;
  Line:= ALines[AFinding.StartLine - 1];
  Span:= Copy(Line, AFinding.StartCol, AFinding.EndCol - AFinding.StartCol);
  if Span = '' then Exit;
  E:= Default(TTextEdit);
  E.FilePath  := AFinding.FilePath;
  E.Kind      := tekReplaceInLine;
  E.Line      := AFinding.StartLine;
  E.Col       := AFinding.StartCol;
  E.EndCol    := AFinding.EndCol;
  E.Text      := AFinding.SymbolName;
  E.ExpectText:= Span;
  Result:= [E];
end;

function LeadingBlanks(const ALine: string): string;
var
  N: Integer;
begin
  N:= 0;
  while (N < Length(ALine)) and CharInSet(ALine[N + 1], [' ', #9]) do Inc(N);
  Result:= Copy(ALine, 1, N);
end;

function IsSingleStatementLine(const ALine: string): Boolean;
var
  T: string;
begin
  T:= Trim(ALine);
  Result:= (T <> '') and (T[Length(T)] = ';') and (Pos(';', T) = Length(T)) and (not ContainsStr(T, '//')) and
    (not ContainsStr(T, '{'));
end;

{ begin-end-pair-not-in-finally (present-End shape): the Begin call and the End
  call each sit alone on their line, in the same block. The statements between
  them move into try, the End call into finally. SymbolName holds the End line. }
function FixBeginEndPair(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  B, E   : Integer;
  Wrap   : TTextEdit;
begin
  Result:= nil;
  B:= AFinding.StartLine;
  if (B >= 1) and (B <= ALines.Count) and ContainsText(ALines[B - 1], 'StartTransaction') then
    Exit(RefuseFix(AFinding, 'a transaction ends with Commit or, after an error, with Rollback; a finally cannot tell which'));
  if not TryStrToInt(AFinding.SymbolName, E) then Exit(RefuseFix(AFinding, 'the closing call is missing or not in the same block'));
  if (B < 1) or (E < B + 2) or (E > ALines.Count) then Exit(RefuseFix(AFinding, 'no line stands between the two calls'));
  if not (IsSingleStatementLine(ALines[B - 1]) and IsSingleStatementLine(ALines[E - 1])) then
    Exit(RefuseFix(AFinding, 'one of the two calls shares its line with other code or a comment'));
  if not WrapInTryFinally(AFinding.FilePath, ALines, B + 1, E - 1, Trim(ALines[E - 1]), LeadingBlanks(ALines[B - 1]), Wrap) then
    Exit(RefuseFix(AFinding, 'a directive, a non-ASCII character or part of another statement stands between the two calls'));
  { The wrap replaces B+1..E-1; the End call it moved into the finally goes too. }
  Wrap.EndLine:= E;
  Result:= [Wrap];
end;

{ field-created-not-freed: insert FreeAndNil(<field>); before `inherited` in the
  EXISTING destructor of the class (SymbolName = 'TClass.FField'). No
  destructor, or none with an `inherited` line, means no fix. }
function FixFieldDestructor(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  Cls, Fld, Lo : string;
  Dot, I, J    : Integer;
  Indent, BodyI: string;
  Anchor       : Integer;
  E, U         : TTextEdit;
begin
  Result:= nil;
  Dot:= Pos('.', AFinding.SymbolName);
  if Dot < 2 then Exit;
  Cls:= Copy(AFinding.SymbolName, 1, Dot - 1);
  Fld:= Copy(AFinding.SymbolName, Dot + 1, MaxInt);
  for I:= 0 to ALines.Count - 1 do
  begin
    Lo:= LowerCase(Trim(ALines[I]));
    if not StartsText('destructor ' + LowerCase(Cls) + '.destroy', Lo) then Continue;
    Indent:= LeadingBlanks(ALines[I]);
    for J:= I + 1 to ALines.Count - 1 do
    begin
      Lo:= LowerCase(Trim(ALines[J]));
      if (Lo = 'end;') and (LeadingBlanks(ALines[J]) = Indent) then Exit;
      if StartsText('inherited', Lo) then
      begin
        Anchor:= J;
        BodyI:= LeadingBlanks(ALines[J]);
        E:= Default(TTextEdit);
        E.FilePath  := AFinding.FilePath;
        E.Kind      := tekInsertLines;
        E.Line      := Anchor;
        E.Text      := BodyI + 'FreeAndNil(' + Fld + ');';
        E.ExpectLine:= Anchor;
        E.ExpectText:= Trim(ALines[Anchor - 1]);
        Result:= [E];
        if EnsureImplUses(AFinding.FilePath, ALines, 'System.SysUtils', U) then Result:= Result + [U];
        Exit;
      end;
    end;
    Exit;
  end;
end;

initialization
  RegisterFixer('mismatched-alloc-free', FixMismatchedAlloc, True);
  RegisterFixer('begin-end-pair-not-in-finally', FixBeginEndPair);
  RegisterFixer('field-created-not-freed', FixFieldDestructor, True);

end.
