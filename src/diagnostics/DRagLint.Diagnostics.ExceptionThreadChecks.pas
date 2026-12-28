unit DRagLint.Diagnostics.ExceptionThreadChecks;

{ Gap-rules wave (plan 2026-10-27-rule-gaps-and-compliance-plan.md), lane G6.
  G6 implements the four rules (AST walk only; no index needed).
  The ids are already in LINT_GATE_EXCEPTION_THREAD (CLI.pas) and in
  TRuleCatalog.BuiltinRegistry -- a lane registers nothing new in CLI.pas or
  RuleCatalog.pas.
  Rules: exception-escapes-thread, raise-in-destructor, network-client-without-timeout, closure-captures-loop-local. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Config
  ;

type
  /// <summary>Checker for the ExceptionThreadChecks rules of the gap-rules wave (G6).</summary>
  /// <remarks>
  /// Stateless; thread-safe. Called from DoLint and DoLintAll behind
  /// LintRuleWants(rule, LINT_GATE_EXCEPTION_THREAD).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TExceptionThreadChecker = class
  public
    /// <summary>Runs the ExceptionThreadChecks rules against one source file.</summary>
    /// <param name="AFile">Absolute path to the .pas/.inc source file.</param>
    /// <param name="ACfg">Effective lint configuration (thresholds via ThresholdFor).</param>
    /// <param name="AStore">Optional symbol store; nil when the run has no index.</param>
    /// <param name="AFileId">File id within AStore (ignored when AStore is nil).</param>
    /// <param name="ALibStore"><!-- drag-lint:auto type -->const ISymbolStore = nil</param>
    /// <returns>One finding per violation; empty when clean or unparsable. The CLI filters by --rule.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: AddLoopAssigned, AddNames, AlwaysRaises, Canon, CharInSet, ContainsText, ContainsTryExcept, Copy, Default, Delete (+49 more)</para>
    /// <para>Returns: False; nil; Findings.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check.CheckAsyncLambda"/>
    /// <seealso cref="DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check.CheckClosure"/>
    /// <seealso cref="DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check.CheckDestructor"/>
    /// <seealso cref="DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check.CheckExecute"/>
    /// <seealso cref="DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check.CheckNetworkIn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ACfg: TLintConfig;
      const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore = nil): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.RefTypeRules
  , DRagLint.Lint.ThreadGuard
  ;

const
  RULE_THREAD   = 'exception-escapes-thread';
  RULE_DTOR     = 'raise-in-destructor';
  RULE_NET      = 'network-client-without-timeout';
  RULE_CLOSURE  = 'closure-captures-loop-local';
  { 2.9: Indy only. THTTPClient and TNetHTTPClient start with 60 seconds for every phase, a TRESTRequest gives its client 30. }
  NET_CLIENTS: array[0..5] of string = (
    'tidhttp', 'tidtcpclient', 'tidsmtp', 'tidpop3', 'tidftp', 'tidimap4');
  ASYNC_CALLS: array[0..4] of string = (
    'tthread.queue', 'tthread.forcequeue', 'ttask.run', 'tthread.createanonymousthread', 'ttask.future');
  GUARDED_CALLS: array[0..1] of string = ('tthread.createanonymousthread', 'ttask.run');
  LOOP_NODES: array[0..3] of string = ('for', 'foreach', 'while', 'repeat');
  MAX_ANCESTRY = 16;

class function TExceptionThreadChecker.Check(const AFile: string; const ACfg: TLintConfig;  // dl:ok unused-parameter@5857 -- signature fixed by the shared checker gate; no thresholds
  const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore): TArray<TLintFinding>;
var
  Src      : TBytes;
  PF       : TParsedFile;
  Findings : TList<TLintFinding>;
  ParentOf : TDictionary<string, string>;
  ExecOvr  : TDictionary<string, Boolean>;
  AllNodes : TList<TTSNode>;
  Node     : TTSNode;
  Reader   : TExprTypeReader;
  Keeper   : TThreadGuard;
  LeakWay  : string; { how the first try..except of the routine being judged lets an exception out }

  function NodeStr(const N: TTSNode): string;
  var
    S, E, L: Integer;
  begin
    Result:= '';
    if N.IsNull then Exit;
    S:= Integer(N.StartByte);
    E:= Integer(N.EndByte);
    L:= E - S;
    if (L <= 0) or (S < 0) or (E > Length(Src)) then Exit;
    Result:= TEncoding.UTF8.GetString(Src, S, L);
  end;

  { Lower-cased text, blanks removed, a leading 'self.' dropped. }
  function Canon(const AText: string): string;
  begin
    Result:= LowerCase(StringReplace(StringReplace(StringReplace(Trim(AText), ' ', '', [rfReplaceAll]),
      #13, '', [rfReplaceAll]), #10, '', [rfReplaceAll]));
    if StartsText('self.', Result) then Delete(Result, 1, Length('self.'));
  end;

  function InList(const AValue: string; const AList: array of string): Boolean;
  var
    I: Integer;
  begin
    Result:= False;
    for I:= Low(AList) to High(AList) do
      if AValue = AList[I] then Exit(True);
  end;

  procedure Emit(const ANode: TTSNode; const ARule, AMsg: string);
  var
    P: TTSPoint;
    F: TLintFinding;
  begin
    P:= ANode.StartPoint;
    F:= Default(TLintFinding);
    F.RuleId   := ARule;
    F.Severity := 'warning';
    F.Message  := AMsg;
    F.FilePath := AFile;
    F.StartLine:= Integer(P.Row) + 1;
    F.StartCol := TAstParseCache.CharCol(F.FilePath, P); { 1.52 BK-COLS2: character column }
    F.EndLine  := F.StartLine;
    F.EndCol   := F.StartCol;
    Findings.Add(F);
  end;

  { Appends N and every named descendant (document order) to AList. }
  procedure Flatten(const N: TTSNode; const AList: TList<TTSNode>);
  var
    I: Integer;
  begin
    if N.IsNull then Exit;
    AList.Add(N);
    for I:= 0 to N.NamedChildCount - 1 do Flatten(N.NamedChild(I), AList);
  end;

  function Nodes(const N: TTSNode): TList<TTSNode>;
  begin
    Result:= TList<TTSNode>.Create;
    Flatten(N, Result);
  end;

  function HasExcept(const ATry: TTSNode): Boolean;
  var
    I: Integer;
  begin
    Result:= False;
    for I:= 0 to ATry.ChildCount - 1 do
      if ATry.Child(I).NodeType = 'kExcept' then Exit(True);
  end;

  { True when the statement, or the statement list, raises on every way through it: a raise behind an if is not judged. }
  function AlwaysRaises(const N: TTSNode): Boolean;
  begin
    Result:= False;
    if N.IsNull then Exit;
    if N.NodeType = 'raise' then Exit(True);
    if not InList(N.NodeType, ['statements', 'statement', 'block', 'exceptionElse']) then Exit;
    for var K: Integer:= 0 to N.NamedChildCount - 1 do
      if AlwaysRaises(N.NamedChild(K)) then Exit(True);
  end;

  { 2.10: how an exception still leaves a try..except; '' when the handlers keep every one. A handler of one class that raises again
    beside a handler for the rest is taken for intended. }
  function WayOut(const ATry: TTSNode): string;
  begin
    Result:= 'handles only some exception classes';
    var Behind: Boolean:= False;
    var EveryClass: TRegEx:= TRegEx.Create('^\s*on\s+(\w+\s*:\s*)?(\w+\.)*(Exception|TObject)\s+do\b', [roIgnoreCase]);
    for var K: Integer:= 0 to ATry.NamedChildCount - 1 do
    begin
      var Part: TTSNode:= ATry.NamedChild(K);
      if Part.NodeType = 'kExcept' then
      begin
        Behind:= True;
        Result:= ''; { except end; }
      end
      else if Behind and InList(Part.NodeType, ['statements', 'exceptionElse', 'raise']) then
        Exit(if AlwaysRaises(Part) then 'raises the exception again' else '')
      else if Behind and (Part.NodeType = 'exceptionHandler') then
      begin
        if EveryClass.IsMatch(NodeStr(Part)) then
          Exit(if AlwaysRaises(Part.ChildByField('body')) then 'raises the exception again' else '');
        Result:= 'handles only some exception classes';
      end;
    end;
  end;

  { True for a try..except that lets no exception out. }
  function Holds(const ATry: TTSNode): Boolean;
  begin
    if not HasExcept(ATry) then Exit(False);
    var Way: string:= WayOut(ATry);
    Result:= Way = '';
    if LeakWay = '' then LeakWay:= Way;
  end;

  { True when ANode holds a try..except that lets nothing out, outside any nested routine or lambda. }
  function ContainsTryExcept(const ANode: TTSNode): Boolean;
  var
    I: Integer;
  begin
    Result:= False;
    if ANode.IsNull then Exit;
    if (ANode.NodeType = 'lambda') or (ANode.NodeType = 'defProc') then Exit;
    if (ANode.NodeType = 'try') and Holds(ANode) then Exit(True);
    for I:= 0 to ANode.NamedChildCount - 1 do
      if ContainsTryExcept(ANode.NamedChild(I)) then Exit(True);
  end;

  { 2.9 W52: the finally part of ATry does more than give things back (List.SaveToFile(..), Query.Post): what fails there leaves
    the thread. Free, FreeAndNil and other calls without arguments on what the routine holds count as giving back, and a
    message to the main thread as the last word of the thread. }
  function WorksInFinally(const ATry: TTSNode): Boolean;

    function Works(const N: TTSNode): Boolean;
    begin
      if N.NodeType = 'exprCall' then
      begin
        var Args: TTSNode:= N.ChildByField('args');
        var Callee: TTSNode:= N.ChildByField('entity');
        if not Args.IsNull and (Args.NamedChildCount > 0) and (Callee.NodeType = 'exprDot') then
          Exit(not MatchText(NodeStr(Callee.ChildByField('rhs')), ['Synchronize', 'Queue', 'ForceQueue']));
      end;
      Result:= False;
      if (N.NodeType = 'lambda') or ((N.NodeType = 'try') and HasExcept(N)) then Exit;
      for var K: Integer:= 0 to N.NamedChildCount - 1 do
        if Works(N.NamedChild(K)) then Exit(True);
    end;

  begin
    Result:= False;
    var Behind: Boolean:= False;
    for var K: Integer:= 0 to ATry.ChildCount - 1 do
      if ATry.Child(K).NodeType = 'kFinally' then Behind:= True
      else if Behind and Works(ATry.Child(K)) then Exit(True);
  end;

  { An Execute / thread body is guarded when a try..except is a direct statement
    of it (possibly inside a nested begin..end) or sits inside a top-level loop. }
  function Guarded(const ABody: TTSNode): Boolean;
  var
    I  : Integer;
    Kid: TTSNode;
  begin
    Result:= False;
    if ABody.IsNull then Exit;
    for I:= 0 to ABody.NamedChildCount - 1 do
    begin
      Kid:= ABody.NamedChild(I);
      if (Kid.NodeType = 'try') and Holds(Kid) then Exit(True);
      { 2.8: a try..except inside the try part of a try..finally guards the work just as well }
      if (Kid.NodeType = 'try') and not WorksInFinally(Kid) and Guarded(Kid.ChildByField('try')) then Exit(True);
      if Kid.NodeType = 'block' then
      begin
        if Guarded(Kid) then Exit(True);
      end
      else if InList(Kid.NodeType, LOOP_NODES) and ContainsTryExcept(Kid) then
        Exit(True);
    end;
  end;

  { 2.10 R3: nothing in the body can raise or lets an exception out, or somebody reads FatalException of the class ACls. }
  function Harmless(const ABody: TTSNode; const ACls: string): Boolean;
  begin
    if Keeper = nil then Keeper:= TThreadGuard.Create(AFile, AStore, AFileId, ALibStore);
    Result:= Keeper.Contained(ABody) or ((ACls <> '') and Keeper.Watched(ACls));
  end;

  { The index fact (type_ancestors) on whether ACls descends from AAnc; tdUnknown without a store, without
    the 1.44 tables, or when the ancestry is not provable. Never raises. The reader is made on first use. }
  function DescentOf(const ACls, AAnc: string): TDescent;
  begin
    Result:= tdUnknown;
    if AStore = nil then Exit;
    if Reader = nil then Reader:= TExprTypeReader.Create(AStore, ALibStore, AFileId, Src);
    if Reader.Ready then Result:= Reader.Descends(ACls, AAnc);
  end;

  { Spelling decides today (a parent in this file named T*thread). The index may overrule it: tdNo drops a class
    that only looks like a thread, tdYes adds a class whose thread base is declared in another unit. }
  function IsThreadClass(const AName: string): Boolean;
  var
    Cur, Par: string;
    Depth   : Integer;
    Spelled : Boolean;
  begin
    Result:= False;
    Cur:= AName;
    Spelled:= False;
    for Depth:= 1 to MAX_ANCESTRY do
    begin
      if not ParentOf.TryGetValue(Cur, Par) then Break;
      if (Length(Par) >= Length('tthread')) and StartsText('t', Par) and EndsText('thread', Par) then
      begin
        Spelled:= True;
        Break;
      end;
      Cur:= Par;
    end;
    Result:= if Spelled then DescentOf(AName, 'tthread') <> tdNo
      else ParentOf.ContainsKey(AName) and (DescentOf(AName, 'tthread') = tdYes);
  end;

  { A network client by constructor name (today), or a class the index proves descends from one. }
  function IsNetClient(const AClass: string): Boolean;
  var
    I: Integer;
  begin
    Result:= InList(AClass, NET_CLIENTS);
    if Result or (AStore = nil) then Exit;
    for I:= Low(NET_CLIENTS) to High(NET_CLIENTS) do
      if DescentOf(AClass, NET_CLIENTS[I]) = tdYes then Exit(True);
  end;

  procedure CollectClass(const N: TTSNode);
  var
    Cls, TypeN, Sect, Proc: TTSNode;
    Name, Par, MethName, Attr: string;
    I, J, K: Integer;
  begin
    Name:= Canon(NodeStr(N.ChildByField('name')));
    Cls:= Default(TTSNode);
    TypeN:= N.ChildByField('type');
    for I:= 0 to TypeN.NamedChildCount - 1 do
      if TypeN.NamedChild(I).NodeType = 'declClass' then Cls:= TypeN.NamedChild(I);
    if Cls.IsNull or (Name = '') then Exit;
    Par:= '';
    for I:= 0 to Cls.NamedChildCount - 1 do
      if (Par = '') and (Cls.NamedChild(I).NodeType = 'typeref') then Par:= Canon(NodeStr(Cls.NamedChild(I)));
    K:= LastDelimiter('.', Par);
    if K > 0 then Par:= Copy(Par, K + 1, MaxInt);
    if Par <> '' then ParentOf.AddOrSetValue(Name, Par);
    for I:= 0 to Cls.NamedChildCount - 1 do
    begin
      Sect:= Cls.NamedChild(I);
      if Sect.NodeType <> 'declSection' then Continue;
      for J:= 0 to Sect.NamedChildCount - 1 do
      begin
        Proc:= Sect.NamedChild(J);
        if Proc.NodeType <> 'declProc' then Continue;
        MethName:= Canon(NodeStr(Proc.ChildByField('name')));
        Attr:= Canon(NodeStr(Proc.ChildByField('attribute')));
        if (MethName = 'execute') and ContainsText(Attr, 'override') then ExecOvr.AddOrSetValue(Name, True);
      end;
    end;
  end;

  { What the routine judged last lacks. }
  function Missing: string;
  begin
    Result:= if LeakWay = '' then 'has no top-level try..except' else 'has a try..except that ' + LeakWay;
  end;

  procedure CheckExecute(const ADefProc: TTSNode);
  var
    Hdr, NameN: TTSNode;
    Cls, Meth : string;
  begin
    Hdr:= ADefProc.ChildByField('header');
    NameN:= Hdr.ChildByField('name');
    if NameN.IsNull or (NameN.NodeType <> 'genericDot') then Exit;
    Cls := Canon(NodeStr(NameN.ChildByField('lhs')));
    Meth:= Canon(NodeStr(NameN.ChildByField('rhs')));
    if (Meth <> 'execute') or (not ExecOvr.ContainsKey(Cls)) or (not IsThreadClass(Cls)) then Exit;
    LeakWay:= '';
    if not Guarded(ADefProc.ChildByField('body')) and not Harmless(ADefProc.ChildByField('body'), Cls) then
      Emit(Hdr, RULE_THREAD, Format('%s.Execute ' + Missing + ' -- an exception escaping a TThread ' +
        'terminates the thread silently (or the process); catch it and report it', [NodeStr(NameN.ChildByField('lhs'))]));
  end;

  { True when AText holds AWord as a whole identifier (case already folded by the caller). }
  function HasWord(const AText, AWord: string): Boolean;
  var
    P, Q: Integer;
  begin
    Result:= False;
    if AWord = '' then Exit;
    P:= Pos(AWord, AText);
    while P > 0 do
    begin
      Q:= P + Length(AWord);
      if ((P = 1) or (not CharInSet(AText[P - 1], ['a'..'z', '0'..'9', '_'])))
        and ((Q > Length(AText)) or (not CharInSet(AText[Q], ['a'..'z', '0'..'9', '_']))) then Exit(True);
      P:= PosEx(AWord, AText, P + 1);
    end;
  end;

  { B14: a variable the routine later Waits (T.Wait), reads (T.Result) or passes to TTask.WaitForAll / WaitForAny. }
  function TargetObserved(const AAssign: TTSNode; const ATarget: string): Boolean;
  var
    Proc, N: TTSNode;
    Ent, Txt: string;
    WaitsAll: Boolean;
    All: TList<TTSNode>;
  begin
    Result:= False;
    Proc:= AAssign.Parent;
    while (not Proc.IsNull) and (Proc.NodeType <> 'defProc') do Proc:= Proc.Parent;
    if Proc.IsNull then Exit;
    All:= Nodes(Proc.ChildByField('body'));
    try
      for N in All do
      begin
        if N.StartByte <= AAssign.StartByte then Continue;
        Ent:= Canon(NodeStr(N.ChildByField('entity')));
        Txt:= Canon(NodeStr(N));
        WaitsAll:= (N.NodeType = 'exprCall') and (EndsText('.waitforall', Ent) or EndsText('.waitforany', Ent));
        Result:= (WaitsAll and HasWord(Txt, ATarget)) or StartsText(ATarget + '.wait', Txt)
          or StartsText(ATarget + '.result', Txt);
        if Result then Break;
      end;
    finally
      All.Free;
    end;
  end;

  { B14: the ITask a TTask.Run call returns is observed when the call is chained into .Wait / .Result, or is
    assigned to a variable the same routine later observes -- the exception then surfaces in the caller. }
  function TaskObserved(const ACall: TTSNode): Boolean;
  var
    Par, Lhs, Kid: TTSNode;
    CallTxt, ParTxt, Target: string;
    I, K: Integer;
  begin
    Result:= False;
    Par:= ACall.Parent;
    if Par.IsNull then Exit;
    CallTxt:= Canon(NodeStr(ACall));
    ParTxt := Canon(NodeStr(Par));
    if StartsText(CallTxt + '.', ParTxt) then
      Result:= StartsText(CallTxt + '.wait', ParTxt) or StartsText(CallTxt + '.result', ParTxt)
    else if Par.NodeType = 'assignment' then
    begin
      Lhs:= Par.ChildByField('lhs');
      { v152 FPS: an inline `var T[: ITask] := TTask.Run(..)` parses as varAssignDef(kVar, identifier[, type]);
        the task variable is its first identifier, not the whole "var t" text. }
      if (not Lhs.IsNull) and (Lhs.NodeType = 'varAssignDef') then
      begin
        Kid:= Lhs.ChildByField('name');
        for I:= 0 to Lhs.NamedChildCount - 1 do
          if Kid.IsNull and (Lhs.NamedChild(I).NodeType = 'identifier') then Kid:= Lhs.NamedChild(I);
        Lhs:= Kid;
      end;
      Target:= if Lhs.IsNull then '' else Canon(NodeStr(Lhs));
      K:= Target.IndexOf('[');
      if K >= 0 then Target:= Copy(Target, 1, K);
      Result:= (Target <> '') and TargetObserved(Par, Target);
    end;
  end;

  procedure CheckAsyncLambda(const ALambda: TTSNode);
  var
    Args, Call: TTSNode;
  begin
    Args:= ALambda.Parent;
    if Args.IsNull or (Args.NodeType <> 'exprArgs') then Exit;
    Call:= Args.Parent;
    if Call.IsNull or (Call.NodeType <> 'exprCall') then Exit;
    if not InList(Canon(NodeStr(Call.ChildByField('entity'))), GUARDED_CALLS) then Exit;
    if (Canon(NodeStr(Call.ChildByField('entity'))) = 'ttask.run') and TaskObserved(Call) then Exit;
    LeakWay:= '';
    if not Guarded(ALambda.ChildByField('body')) and not Harmless(ALambda.ChildByField('body'), '') then
      Emit(ALambda, RULE_THREAD, Format('anonymous method passed to %s ' + Missing + ' -- an exception ' +
        'escaping it is lost or kills the worker; catch it inside', [NodeStr(Call.ChildByField('entity'))]));
  end;

  { Walks a destructor body; AProtected = inside the try part of a try..except. }
  procedure ScanRaise(const N: TTSNode; AProtected: Boolean);
  var
    I      : Integer;
    HasExc : Boolean;
    InTry  : Boolean;
    Kid    : TTSNode;
  begin
    if N.IsNull then Exit;
    if (N.NodeType = 'lambda') or (N.NodeType = 'defProc') then Exit;
    if N.NodeType = 'raise' then
    begin
      if not AProtected then
        Emit(N, RULE_DTOR, 'raise in a destructor -- an exception leaving Destroy skips the remaining cleanup ' +
          'and aborts unwinding; swallow or log it instead');
      Exit;
    end;
    if N.NodeType = 'try' then
    begin
      HasExc:= HasExcept(N);
      InTry := True;
      for I:= 0 to N.ChildCount - 1 do
      begin
        Kid:= N.Child(I);
        if (Kid.NodeType = 'kExcept') or (Kid.NodeType = 'kFinally') then InTry:= False;
        if Kid.IsNamed then ScanRaise(Kid, AProtected or (HasExc and InTry));
      end;
      Exit;
    end;
    for I:= 0 to N.NamedChildCount - 1 do ScanRaise(N.NamedChild(I), AProtected);
  end;

  procedure CheckDestructor(const ADefProc: TTSNode);
  var
    Hdr: TTSNode;
  begin
    Hdr:= ADefProc.ChildByField('header');
    if Hdr.IsNull or (Hdr.ChildCount = 0) or (Hdr.Child(0).NodeType <> 'kDestructor') then Exit;
    ScanRaise(ADefProc.ChildByField('body'), False);
  end;

  { ---- network-client-without-timeout ---- }

  function SetsTimeout(const ARoot: TTSNode; const ATarget: string): Boolean;
  var
    All: TList<TTSNode>;
    N  : TTSNode;
    L  : string;
  begin
    Result:= False;
    All:= Nodes(ARoot);
    try
      for N in All do
      begin
        if N.NodeType <> 'assignment' then Continue;
        L:= Canon(NodeStr(N.ChildByField('lhs')));
        if StartsText(ATarget + '.', L) and EndsText('timeout', L) then Exit(True);
      end;
    finally
      All.Free;
    end;
  end;

  { The object is handed to some other routine (which may configure it); Free / FreeAndNil do not count. }
  function PassedAsArgument(const ARoot: TTSNode; const ATarget: string): Boolean;
  var
    All   : TList<TTSNode>;
    N     : TTSNode;
    I     : Integer;
    Callee: string;
  begin
    Result:= False;
    All:= Nodes(ARoot);
    try
      for N in All do
      begin
        if (N.NodeType <> 'exprArgs') or N.Parent.IsNull or (N.Parent.NodeType <> 'exprCall') then Continue;
        Callee:= Canon(NodeStr(N.Parent.ChildByField('entity')));
        if EndsText('free', Callee) or EndsText('freeandnil', Callee) then Continue;
        for I:= 0 to N.NamedChildCount - 1 do
          if Canon(NodeStr(N.NamedChild(I))) = ATarget then Exit(True);
      end;
    finally
      All.Free;
    end;
  end;

  { Adds every name one declaration gives: `I, Number: Integer` declares two (2.8: only the first one counted). }
  procedure AddNames(const ADecl: TTSNode; const ANames: TList<string>);
  begin
    var TypeNode: TTSNode:= ADecl.ChildByField('type');
    for var K: Integer:= 0 to ADecl.NamedChildCount - 1 do
    begin
      var Kid: TTSNode:= ADecl.NamedChild(K);
      if (not TypeNode.IsNull) and (Kid.StartByte >= TypeNode.StartByte) then Exit;
      if Kid.NodeType = 'identifier' then ANames.Add(Canon(NodeStr(Kid)));
    end;
  end;

  { Lower-cased names declared in the routine's own var section. }
  function LocalNames(const ADefProc: TTSNode): TList<string>;
  var
    All: TList<TTSNode>;
    N  : TTSNode;
  begin
    Result:= TList<string>.Create;
    All:= Nodes(ADefProc.ChildByField('local'));
    try
      for N in All do
        if N.NodeType = 'declVar' then AddNames(N, Result);
    finally
      All.Free;
    end;
  end;

  procedure CheckNetworkIn(const ADefProc, ARoot: TTSNode);
  var
    Locals: TList<string>;
    All   : TList<TTSNode>;
    N, Lhs, Rhs, Scope: TTSNode;
    Target, Ctor : string;
  begin
    Locals:= LocalNames(ADefProc);
    All   := Nodes(ADefProc.ChildByField('body'));
    try
      for N in All do
      begin
        if N.NodeType <> 'assignment' then Continue;
        Rhs:= N.ChildByField('rhs');
        if Rhs.IsNull then Continue;
        Ctor:= Canon(NodeStr(if Rhs.NodeType = 'exprCall' then Rhs.ChildByField('entity') else Rhs));
        if not EndsText('.create', Ctor) then Continue;
        if not IsNetClient(Copy(Ctor, 1, Length(Ctor) - Length('.create'))) then Continue;
        { 2.6 FPFIX26-2: `var Client:= THTTPClient.Create` -- the name, not the text `var Client`, is what the timeouts are set on }
        Lhs:= N.ChildByField('lhs');
        var IsInline: Boolean:= Lhs.NodeType = 'varAssignDef';
        if IsInline then Lhs:= Lhs.NamedChild(1); // child 0 is the word var
        Target:= Canon(NodeStr(Lhs));
        Scope:= if IsInline or (Locals.IndexOf(Target) >= 0) then ADefProc else ARoot;
        if not (SetsTimeout(Scope, Target) or PassedAsArgument(Scope, Target)) then
          Emit(N, RULE_NET, Format('%s is created without any timeout being set on it -- a stalled peer blocks ' +
            'the call forever; assign ReadTimeout / ConnectTimeout (or the client''s equivalent)',
            [NodeStr(Lhs)]));
      end;
    finally
      All.Free;
      Locals.Free;
    end;
  end;

  { ---- closure-captures-loop-local ---- }

  function IsAsyncContext(const ALambda: TTSNode): Boolean;
  var
    Par, Gp: TTSNode;
    Callee, Lhs: string;
    K: Integer;
  begin
    Result:= False;
    Par:= ALambda.Parent;
    if Par.IsNull then Exit;
    Gp:= Par.Parent;
    if (Par.NodeType = 'exprArgs') and (not Gp.IsNull) and (Gp.NodeType = 'exprCall') then
    begin
      Callee:= Canon(NodeStr(Gp.ChildByField('entity')));
      if InList(Callee, ASYNC_CALLS) then Exit(True);
      K:= LastDelimiter('.', Callee);
      if (K > 0) and (Copy(Callee, K + 1, MaxInt) = 'add') then Exit(True);
    end
    else if Par.NodeType = 'assignment' then
    begin
      Lhs:= Canon(NodeStr(Par.ChildByField('lhs')));
      K:= LastDelimiter('.', Lhs);
      if (K > 0) and StartsText('on', Copy(Lhs, K + 1, MaxInt)) then Exit(True);
    end;
  end;

  { Adds to AAssigned every routine local assigned in ALoop's body before byte AUntil. }
  procedure AddLoopAssigned(const ALoop: TTSNode; AUntil: Cardinal; const ALocals, AAssigned: TList<string>);
  var
    Body, N  : TTSNode;
    All      : TList<TTSNode>;
    BodyStart: Cardinal;
    Nm       : string;
  begin
    Body:= ALoop.ChildByField('body');
    BodyStart:= if Body.IsNull then ALoop.StartByte else Body.StartByte;
    All:= Nodes(ALoop);
    try
      for N in All do
      begin
        if (N.NodeType <> 'assignment') or (N.StartByte < BodyStart) or (N.EndByte > AUntil) then Continue;
        Nm:= Canon(NodeStr(N.ChildByField('lhs')));
        if (ALocals.IndexOf(Nm) >= 0) and (AAssigned.IndexOf(Nm) < 0) then AAssigned.Add(Nm);
      end;
    finally
      All.Free;
    end;
  end;

  procedure CheckClosure(const ALambda: TTSNode);
  var
    Anc, Routine, N: TTSNode;
    Locals   : TList<string>;
    Assigned : TList<string>;
    Params   : TList<string>;
    All      : TList<TTSNode>;
    LamStart : Cardinal;
    Nm       : string;
  begin
    if not IsAsyncContext(ALambda) then Exit;
    Routine:= ALambda.Parent;
    while (not Routine.IsNull) and (Routine.NodeType <> 'defProc') do Routine:= Routine.Parent;
    if Routine.IsNull then Exit;
    Locals  := LocalNames(Routine);
    Assigned:= TList<string>.Create;
    Params  := TList<string>.Create;
    try
      All:= Nodes(ALambda.ChildByField('args'));
      try
        for N in All do
          if N.NodeType = 'declArg' then AddNames(N, Params);
      finally
        All.Free;
      end;
      LamStart:= ALambda.StartByte;
      Anc:= ALambda.Parent;
      while (not Anc.IsNull) and (Anc.StartByte <> Routine.StartByte) do
      begin
        if InList(Anc.NodeType, LOOP_NODES) then
          AddLoopAssigned(Anc, LamStart, Locals, Assigned);
        Anc:= Anc.Parent;
      end;
      if Assigned.Count = 0 then Exit;
      All:= Nodes(ALambda.ChildByField('body'));
      try
        for N in All do
        begin
          if N.NodeType <> 'identifier' then Continue;
          if (not N.Parent.IsNull) and (N.Parent.NodeType = 'exprDot')
            and (N.Parent.ChildByField('rhs').StartByte = N.StartByte) then Continue;
          Nm:= Canon(NodeStr(N));
          if (Assigned.IndexOf(Nm) >= 0) and (Params.IndexOf(Nm) < 0) then
          begin
            Emit(ALambda, RULE_CLOSURE, Format('anonymous method captures ''%s'', which is assigned inside the ' +
              'enclosing loop -- it runs later and sees the variable''s last value, not this iteration''s; pass it ' +
              'through a per-iteration copy', [NodeStr(N)]));
            Break;
          end;
        end;
      finally
        All.Free;
      end;
    finally
      Params.Free;
      Assigned.Free;
      Locals.Free;
    end;
  end;

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  ParentOf:= TDictionary<string, string>.Create;
  ExecOvr := TDictionary<string, Boolean>.Create;
  Reader  := nil;
  Keeper  := nil;
  try
    AllNodes:= Nodes(PF.Tree.RootNode);
    try
      for Node in AllNodes do
        if Node.NodeType = 'declType' then CollectClass(Node);
      for Node in AllNodes do
        if Node.NodeType = 'defProc' then
        begin
          CheckExecute(Node);
          CheckDestructor(Node);
          CheckNetworkIn(Node, PF.Tree.RootNode);
        end
        else if Node.NodeType = 'lambda' then
        begin
          CheckAsyncLambda(Node);
          CheckClosure(Node);
        end;
    finally
      AllNodes.Free;
    end;
    Result:= Findings.ToArray;
  finally
    Keeper.Free;
    Reader.Free;
    ExecOvr.Free;
    ParentOf.Free;
    Findings.Free;
  end;
end;

end.
