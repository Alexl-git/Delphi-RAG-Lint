unit DRagLint.V210.ThreadRules;

{ 2.1 thread rules (category concurrency; every rule needs --db). Which code runs on a worker thread: DRagLint.V210.ThreadCode.

  thread-execute-called-directly (CWE-572): X.Execute where X is a TThread. The body runs on the caller's thread; no thread starts.

  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism). }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: Execute of a thread object called like a plain method.</summary>
  RULE_EXECUTE_DIRECT = 'thread-execute-called-directly';

type
  /// <summary>Checker entry points of the 2.1 thread rules; called by TV151Dispatch.</summary>
  /// <remarks>Stateless; class methods only. A method that has nothing to check returns nil.</remarks>
  TV210ThreadRules = class
  public
    /// <summary>Declares the rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>Called once at start-up; touches no file and no store.</remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks one .pas with the rules this run enabled.</summary>
    /// <param name="ACtx">The file being linted; Store nil means no finding.</param>
    /// <returns>Findings; nil when none, without an index or when the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V151.THRB.Support
  , DRagLint.V210.ThreadCode
  ;

const
  CATEGORY = 'concurrency';
  SEVERITY = 'warning';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  CLASS_THREAD = 'tthread';
  NAME_EXECUTE = 'execute';

  MSG_EXECUTE = '%s.Execute runs the thread''s code here, on the calling thread: no thread is started, and the caller waits ' +
    'until it ends (CWE-572); call %0:s.Start';

type
  { The checks over one unit. }
  TThreadChecks = class
  strict private
    FPath: string;
    FCode: TThreadCode;
    FOut: TList<TLintFinding>;
    procedure Emit(const ARule: string; const ANode: TTSNode; const AMessage: string);
  public
    constructor Create(const ACtx: TV151FileCtx);
    destructor Destroy; override;
    procedure ExecuteDirect;
    function Findings: TArray<TLintFinding>;
  end;

{ The part after the last dot of a called expression's node; a null node when it has no dot. }
function Receiver(const ANode: TTSNode): TTSNode;
begin
  var LEntity: TTSNode:= if ANode.NodeType = N_CALL then ANode.ChildByField(F_ENTITY) else ANode;
  Result:= if (not LEntity.IsNull) and (LEntity.NodeType = N_DOT) then LEntity.ChildByField(F_LHS) else Default(TTSNode);
end;

{ The number of arguments of a call node. }
function ArgCount(const ANode: TTSNode): Integer;
begin
  Result:= 0;
  if ANode.NodeType <> N_CALL then Exit;
  var LArgs: TTSNode:= ANode.ChildByField(F_ARGS);
  if not LArgs.IsNull then Result:= LArgs.NamedChildCount;
end;

{ TThreadChecks }

constructor TThreadChecks.Create(const ACtx: TV151FileCtx);
begin
  inherited Create;
  FPath:= ACtx.Path;
  FOut:= TList<TLintFinding>.Create;
  FCode:= TThreadCode.Create(ACtx);
end;

destructor TThreadChecks.Destroy;
begin
  FCode.Free;
  FOut.Free;
  inherited;
end;

procedure TThreadChecks.Emit(const ARule: string; const ANode: TTSNode; const AMessage: string);
begin
  FOut.Add(CmpFinding(FPath, ARule, SEVERITY, AMessage, ANode, ANode));
end;

function TThreadChecks.Findings: TArray<TLintFinding>;
begin
  Result:= FOut.ToArray;
end;

procedure TThreadChecks.ExecuteDirect;
begin
  if not FCode.Ready then Exit;
  for var N: TTSNode in FCode.Source.Nodes do
  begin
    { the entity of a call is a name too: CallName answers for the call node and for a bare statement only }
    if (ThrbLeaf(FCode.CallName(N)) <> NAME_EXECUTE) or (ArgCount(N) > 0) then Continue;
    var LReceiver: TTSNode:= Receiver(N);
    if LReceiver.IsNull or SameText(FCode.Source.Text(LReceiver), 'Self') then Continue;
    if FCode.IsOfType(LReceiver, [CLASS_THREAD]) then
      Emit(RULE_EXECUTE_DIRECT, N, Format(MSG_EXECUTE, [FCode.Source.Text(LReceiver)]));
  end;
end;

{ TV210ThreadRules }

class procedure TV210ThreadRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_EXECUTE_DIRECT, CATEGORY, SEVERITY, 'Execute of a TThread descendant is called like a plain ' +
    'method (T.Execute): the body runs on the calling thread and no thread starts (CWE-572) -- call Start. Not reported: ' +
    'inherited Execute and a call through Self. Needs --db', True));
end;

class function TV210ThreadRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
var
  LText: string;

  function Enabled(const ARule: string; const ANeedles: array of string): Boolean;
  begin
    Result:= False;
    if not ((SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule)) then Exit;
    for var S: string in ANeedles do
      if ContainsStr(LText, S) then Exit(True);
  end;

begin
  Result:= nil;
  if ACtx.Store = nil then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  LText:= LowerCase(TEncoding.UTF8.GetString(LParsed.Src));
  var LDirect: Boolean:= Enabled(RULE_EXECUTE_DIRECT, ['.' + NAME_EXECUTE]);
  if not LDirect then Exit;
  var LChecks: TThreadChecks:= TThreadChecks.Create(ACtx);
  try
    if LDirect then LChecks.ExecuteDirect;
    Result:= LChecks.Findings;
  finally
    LChecks.Free;
  end;
end;

class function TV210ThreadRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
end;

end.