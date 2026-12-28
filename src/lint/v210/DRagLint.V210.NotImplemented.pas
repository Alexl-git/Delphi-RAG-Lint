unit DRagLint.V210.NotImplemented;

{ not-implemented-stub (bug-patterns, hint): a routine whose whole body raises "not implemented" -- the message literal says
  so, or the exception class is ENotImplemented*. Assignments before the raise (Result := nil) are allowed. Not reported: a
  routine declared virtual or dynamic (a base class that makes descendants override it), a message such as "not supported" (a
  decision, not unfinished work), a helper named *NotImplemented, and a raise in one branch of a longer body. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;
const
  /// <summary>Rule id: a routine whose body only raises "not implemented".</summary>
  RULE_NOT_IMPLEMENTED = 'not-implemented-stub';

type
  /// <summary>Checker entry points of the rule; called by TV151Dispatch only.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210NotImplemented = class
  public
    /// <summary>Declares the rule.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Reports every routine whose body only raises "not implemented".</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>The findings; nil when the rule is off or nothing was found.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;
implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the shared node names and helpers of the 2.1 rules
  ;

const
  N_RAISE = 'raise';
  N_DECL = 'declProc';
  F_EXCEPTION = 'exception';
  F_HEADER = 'header';
  F_NAME = 'name';
  CLASS_PREFIX = 'enotimplemented';
  NAME_HELPER = 'notimplemented';
  LITERAL_PREFIX = 'literal';
  PHRASES: array[0..5] of string = ('not implemented', 'not yet implemented', 'unimplemented', 'isn''''t implemented',
    'to be implemented', 'not been implemented');
  VIRTUAL_WORDS: array[0..1] of string = ('virtual', 'dynamic');

{ The raise a body consists of; a null node when the body does anything else. }
function OnlyRaise(const ABody: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  for var LStatement: TTSNode in V210Children(ABody) do
  begin
    if LStatement.NodeType = V210_ASSIGN then Continue;
    if (LStatement.NodeType <> N_RAISE) or not Result.IsNull then Exit(Default(TTSNode));
    Result:= LStatement;
  end;
end;

function SaysNotImplemented(const AUnit: TV210Unit; const ARaise: TTSNode): Boolean;
begin
  var LRaised: TTSNode:= ARaise.ChildByField(F_EXCEPTION);
  if LRaised.IsNull then Exit(False);
  if AUnit.Low(LRaised).StartsWith(CLASS_PREFIX) then Exit(True);
  Result:= False;
  for var LArg: TTSNode in V210Args(LRaised) do
  begin
    var LFirst: TTSNode:= LArg;
    while (not LFirst.IsNull) and (LFirst.NodeType <> V210_IDENT) and not LFirst.NodeType.StartsWith(LITERAL_PREFIX) do
    begin
      var LParts: TArray<TTSNode>:= V210Children(LFirst);
      LFirst:= if LParts = nil then Default(TTSNode) else LParts[High(LParts)];
    end;
    for var LPhrase: string in PHRASES do
      if (not LFirst.IsNull) and LFirst.NodeType.StartsWith(LITERAL_PREFIX) and ContainsStr(AUnit.Low(LArg), LPhrase) then Exit(True);
  end;
end;

{ A routine name without generic parameters: `TBase<T>.Run` is `TBase.Run`. }
function PlainName(const AName: string): string;
begin
  Result:= TRegEx.Replace(AName, '<[^.]*>', '');

end;

{ Names `class.method` (lower case) of the methods this unit declares virtual or dynamic. }
function VirtualMethods(const AUnit: TV210Unit): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  var LDecls: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(AUnit.Root, N_DECL, LDecls);
    for var LDecl: TTSNode in LDecls do
    begin
      var LIsVirtual: Boolean:= False;
      for var LWord: string in SplitString(AUnit.Low(LDecl), '; '#13#10) do
        LIsVirtual:= LIsVirtual or MatchStr(LWord, VIRTUAL_WORDS);
      if not LIsVirtual then Continue;
      var LOwner: TTSNode:= LDecl.Parent;
      while (not LOwner.IsNull) and (LOwner.NodeType <> 'declType') do LOwner:= LOwner.Parent;
      if LOwner.IsNull then Continue;
      Result.AddOrSetValue(PlainName(AUnit.Low(LOwner.ChildByField(F_NAME))) + '.' + AUnit.Low(LDecl.ChildByField(F_NAME)), True);
    end;
  finally
    LDecls.Free;
  end;
end;

procedure Scan(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  var LRoutines: TList<TTSNode>:= TList<TTSNode>.Create;
  var LVirtual: TDictionary<string, Boolean>:= VirtualMethods(AUnit);
  try
    V210Collect(AUnit.Root, V210_ROUTINE, LRoutines);
    for var LRoutine: TTSNode in LRoutines do
    begin
      var LRaise: TTSNode:= OnlyRaise(LRoutine.ChildByField(V210_F_BODY));
      if LRaise.IsNull or not SaysNotImplemented(AUnit, LRaise) then Continue;
      var LName: string:= AUnit.Text(LRoutine.ChildByField(F_HEADER).ChildByField(F_NAME));
      { a helper that exists to raise this error is finished }
      if ContainsStr(LowerCase(LName), NAME_HELPER) or LVirtual.ContainsKey(PlainName(LowerCase(LName))) then Continue;
      AOut.Add(AUnit.Finding(RULE_NOT_IMPLEMENTED, V210_HINT, Format('%s is a stub: its body only raises "not implemented", so every ' +
        'call fails at run time. Write the body, or remove the routine until it exists', [LName]), LRaise));
    end;
  finally
    LVirtual.Free;
    LRoutines.Free;
  end;
end;

class procedure TV210NotImplemented.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_NOT_IMPLEMENTED, V210_BUG, V210_HINT, 'A routine whose whole body raises "not implemented" (the message ' +
    'says so, or the class is ENotImplemented): every call fails at run time. Virtual methods, "not supported" messages and a raise ' +
    'in one branch of a longer body are not reported', False));
end;

class function TV210NotImplemented.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= V210Run(ACtx, RULE_NOT_IMPLEMENTED, ['implemented'], Scan);
end;

end.
