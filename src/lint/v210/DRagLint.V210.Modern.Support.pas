unit DRagLint.V210.Modern.Support;

{ Shared part of the 2.1 simplification and platform-call rules: a finding together with its replacement text, and the
  tree helpers the rules have in common. One analysis serves both `lint` and `lint --fix`: the fixer
  (DRagLint.Fix.V210.Modern) runs the same check again and takes the replacement from the hit, so a rewrite never rests on
  the text of a message. }

interface

uses
  TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Category of the simplification rules.</summary>
  MODERN_CATEGORY = 'modernize';
  /// <summary>Severity of the simplification rules.</summary>
  MODERN_SEVERITY = 'hint';
  /// <summary>Severity of the platform-call rules.</summary>
  PLATFORM_SEVERITY = 'warning';

type
  /// <summary>One finding and, when the rewrite is proven to give the same result, its replacement.</summary>
  TModernHit = record
    /// <summary>The finding.</summary>
    Finding: TLintFinding;
    /// <summary>True when the replacement below is proven equal.</summary>
    Fixable: Boolean;
    /// <summary>First byte of the text to replace.</summary>
    FromByte: Cardinal;
    /// <summary>Position of FromByte.</summary>
    FromPoint: TTSPoint;
    /// <summary>Byte after the text to replace.</summary>
    ToByte: Cardinal;
    /// <summary>Position of ToByte.</summary>
    ToPoint: TTSPoint;
    /// <summary>The replacement; '' deletes the text.</summary>
    NewText: string;
    /// <summary>Unit the replacement needs in a uses clause; '' for none.</summary>
    NeedsUnit: string;
  end;

  /// <summary>One rule: reads a unit and returns its hits.</summary>
  /// <param name="AUnit">The parsed unit.</param>
  /// <returns>The hits; nil when there is none.</returns>
  TModernCheck = function(AUnit: TBugShapeUnit): TArray<TModernHit>;

  /// <summary>Tree helpers of the simplification rules.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V210.ComString.CheckComString (DRagLint.V210.ComString.pas), DRagLint.V210.DefaultArgument.CalledRoutine (DRagLint.V210.DefaultArgument.pas), DRagLint.V210.DefaultArgument.HitOf (DRagLint.V210.DefaultArgument.pas), DRagLint.V210.ExceptionFormat.AncestorOf (DRagLint.V210.ExceptionFormat.pas), DRagLint.V210.ExceptionFormat.CheckExceptionFormat (DRagLint.V210.ExceptionFormat.pas) (+38 more)</para>
  /// <para>Used in units: DRagLint.V210.ComString, DRagLint.V210.DefaultArgument, DRagLint.V210.ExceptionFormat, DRagLint.V210.ExecMemory, DRagLint.V210.LoopCounter, DRagLint.V210.ManualMinMax, DRagLint.V210.PlusOneCompare, DRagLint.V210.RootCertificate, DRagLint.V210.RtlLoop, DRagLint.V210.UnusedTypeParam</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TModern = class
  public
    /// <summary>Builds a hit without a replacement.</summary>
    /// <param name="AUnit">The parsed unit.</param>
    /// <param name="ARule">Rule id.</param>
    /// <param name="ASeverity">Severity of the finding.</param>
    /// <param name="ANode">The node the finding spans.</param>
    /// <param name="AMessage">The message.</param>
    /// <returns>The hit; Fixable is False.</returns>
    class function Hit(AUnit: TBugShapeUnit; const ARule, ASeverity: string; const ANode: TTSNode; const AMessage: string): TModernHit; static;
    /// <summary>Adds the replacement of a whole node to a hit; a node that holds a comment stays without one.</summary>
    /// <param name="AHit">The hit.</param>
    /// <param name="ANode">The node to replace.</param>
    /// <param name="ANewText">The new text.</param>
    /// <param name="ANeedsUnit">Unit the new text needs; '' for none.</param>
    class procedure Replace(var AHit: TModernHit; const ANode: TTSNode; const ANewText: string; const ANeedsUnit: string = ''); static;
    /// <summary>The named children of a node without its comments.</summary>
    /// <param name="ANode">Any node; a null node gives none.</param>
    /// <returns>The children in source order.</returns>
    class function Parts(const ANode: TTSNode): TArray<TTSNode>; static;
    /// <summary>The statements of a body: those between begin and end, or the one statement itself.</summary>
    /// <param name="ANode">The body node.</param>
    /// <returns>The statements in source order.</returns>
    class function Statements(const ANode: TTSNode): TArray<TTSNode>; static;
    /// <summary>True when the node holds a comment or a compiler directive.</summary>
    /// <param name="ANode">Any node.</param>
    /// <returns>False for a null node.</returns>
    class function HasComment(const ANode: TTSNode): Boolean; static;
    /// <summary>True when the node sits in a with statement: a bare name there may mean a member.</summary>
    /// <param name="ANode">Any node.</param>
    /// <returns>True inside a with statement.</returns>
    class function InWith(const ANode: TTSNode): Boolean; static;
    /// <summary>True when the subtree holds a node of one of the types.</summary>
    /// <param name="ANode">Root of the search.</param>
    /// <param name="ATypes">Node types.</param>
    /// <returns>False for a null node.</returns>
    class function HasNode(const ANode: TTSNode; const ATypes: array of string): Boolean; static;
    /// <summary>Counts the identifiers of one name below a node.</summary>
    /// <param name="AUnit">The parsed unit.</param>
    /// <param name="ANode">Root of the search.</param>
    /// <param name="ALowName">The name, lower case.</param>
    /// <returns>Number of identifier nodes with that text, member names included.</returns>
    class function CountName(AUnit: TBugShapeUnit; const ANode: TTSNode; const ALowName: string): Integer; static;
    /// <summary>The variable an assignment writes, also for an inline `var X: T:= ..`.</summary>
    /// <param name="AAssign">An assignment node.</param>
    /// <returns>The target expression, or the name of the inline variable.</returns>
    class function Assigned(const AAssign: TTSNode): TTSNode; static;
    /// <summary>The call of a statement node (`Inc(K);`).</summary>
    /// <param name="AStatement">A statement or call node.</param>
    /// <returns>The exprCall node; a null node when the statement is something else.</returns>
    class function CallOf(const AStatement: TTSNode): TTSNode; static;
    /// <summary>The last name of the called routine, lower case: `Winapi.Windows.VirtualAlloc` gives `virtualalloc`.</summary>
    /// <param name="AUnit">The parsed unit.</param>
    /// <param name="ACall">An exprCall node; a null node gives ''.</param>
    /// <returns>The name.</returns>
    class function CalledName(AUnit: TBugShapeUnit; const ACall: TTSNode): string; static;
    /// <summary>True for a plain name.</summary>
    /// <param name="ANode">An expression node.</param>
    /// <returns>False for a null node and for a qualified name.</returns>
    class function IsName(const ANode: TTSNode): Boolean; static;
    /// <summary>Text of a string literal or of an untyped string constant of the unit.</summary>
    /// <param name="AUnit">The parsed unit.</param>
    /// <param name="ANode">The expression; a PChar / PWideChar / PAnsiChar cast is looked through.</param>
    /// <returns>The text without its quotes; '' when it is not a known constant.</returns>
    class function StringValue(AUnit: TBugShapeUnit; const ANode: TTSNode): string; static;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.V151.CMP.Support
  ;

const
  N_IDENT = 'identifier';
  N_CALL = 'exprCall';
  N_COMMENT = 'comment';
  QUOTE = '''';
  MAX_LOOKTHROUGH = 4;  { casts, parentheses and names around a string constant }
  POINTER_CASTS: array[0..5] of string = ('pchar', 'pwidechar', 'pansichar', 'lpcwstr', 'lpcstr', 'lpctstr');

class function TModern.Hit(AUnit: TBugShapeUnit; const ARule, ASeverity: string; const ANode: TTSNode; const AMessage: string): TModernHit;
begin
  Result:= Default(TModernHit);
  Result.Finding:= CmpFinding(AUnit.Ctx.Path, ARule, ASeverity, AMessage, ANode, ANode);
end;

class procedure TModern.Replace(var AHit: TModernHit; const ANode: TTSNode; const ANewText, ANeedsUnit: string);
begin
  AHit.Fixable:= not HasComment(ANode);
  AHit.FromByte:= ANode.StartByte;
  AHit.FromPoint:= ANode.StartPoint;
  AHit.ToByte:= ANode.EndByte;
  AHit.ToPoint:= ANode.EndPoint;
  AHit.NewText:= ANewText;
  AHit.NeedsUnit:= ANeedsUnit;
end;

class function TModern.Parts(const ANode: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  if ANode.IsNull then Exit;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if ANode.NamedChild(I).NodeType <> N_COMMENT then Result:= Result + [ANode.NamedChild(I)];
end;

class function TModern.Statements(const ANode: TTSNode): TArray<TTSNode>;
begin
  if ANode.IsNull then Exit(nil);
  Result:= [ANode];
  if ANode.NodeType <> 'block' then Exit;
  Result:= nil;
  for var LPart: TTSNode in Parts(ANode) do
    if not MatchStr(LPart.NodeType, ['kBegin', 'kEnd']) then Result:= Result + [LPart];
end;

class function TModern.HasNode(const ANode: TTSNode; const ATypes: array of string): Boolean;
begin
  if ANode.IsNull then Exit(False);
  if MatchStr(ANode.NodeType, ATypes) then Exit(True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if HasNode(ANode.NamedChild(I), ATypes) then Exit(True);
  Result:= False;
end;

class function TModern.HasComment(const ANode: TTSNode): Boolean;
begin
  if ANode.IsNull then Exit(False);
  if (ANode.NodeType = N_COMMENT) or StartsStr('pp', ANode.NodeType) then Exit(True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if HasComment(ANode.NamedChild(I)) then Exit(True);
  Result:= False;
end;

class function TModern.InWith(const ANode: TTSNode): Boolean;
begin
  var LUp: TTSNode:= ANode.Parent;
  while (not LUp.IsNull) and (LUp.NodeType <> 'with') do LUp:= LUp.Parent;
  Result:= not LUp.IsNull;
end;

class function TModern.CountName(AUnit: TBugShapeUnit; const ANode: TTSNode; const ALowName: string): Integer;
begin
  Result:= 0;
  if ANode.IsNull then Exit;
  if ANode.NodeType = N_IDENT then Exit(if AUnit.Key(ANode) = ALowName then 1 else 0);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Inc(Result, CountName(AUnit, ANode.NamedChild(I), ALowName));
end;

class function TModern.Assigned(const AAssign: TTSNode): TTSNode;
begin
  Result:= AAssign.ChildByField('lhs');
  if (not Result.IsNull) and (Result.NodeType = 'varAssignDef') and (Result.NamedChildCount > 1) then Result:= Result.NamedChild(1);  { kVar, then the name }
end;

class function TModern.CallOf(const AStatement: TTSNode): TTSNode;
begin
  Result:= AStatement;
  if (not Result.IsNull) and (Result.NodeType = 'statement') and (Result.NamedChildCount > 0) then Result:= Result.NamedChild(0);
  if (not Result.IsNull) and (Result.NodeType <> N_CALL) then Result:= Default(TTSNode);
end;

class function TModern.CalledName(AUnit: TBugShapeUnit; const ACall: TTSNode): string;
begin
  Result:= '';
  if ACall.IsNull then Exit;
  var LEntity: TTSNode:= ACall.ChildByField('entity');
  if (not LEntity.IsNull) and (LEntity.NodeType = 'exprDot') then LEntity:= LEntity.ChildByField('rhs');
  if IsName(LEntity) then Result:= AUnit.Key(LEntity);
end;

class function TModern.IsName(const ANode: TTSNode): Boolean;
begin
  Result:= (not ANode.IsNull) and (ANode.NodeType = N_IDENT);
end;

{ The value of the untyped constant ALowName of the unit; a null node when there is none or more than one. }
function ConstInit(AUnit: TBugShapeUnit; const ALowName: string): TTSNode;
begin
  Result:= Default(TTSNode);
  for var LDecl: TTSNode in AUnit.Nodes('declConst') do
  begin
    if AUnit.Key(LDecl.NamedChild(0)) <> ALowName then Continue;
    if not Result.IsNull then Exit(Default(TTSNode));
    var LInit: TTSNode:= LDecl.NamedChild(LDecl.NamedChildCount - 1);
    if LInit.NodeType = 'defaultValue' then Result:= LInit.NamedChild(LInit.NamedChildCount - 1);
  end;
end;

{ The text of one quoted literal; '' for a literal with #13 parts or more than one quoted part. }
function Unquoted(const AText: string): string;
begin
  var LText: string:= AText;
  Result:= AnsiDequotedStr(LText, QUOTE);
  if QuotedStr(Result) <> AText then Result:= '';
end;

class function TModern.StringValue(AUnit: TBugShapeUnit; const ANode: TTSNode): string;
begin
  Result:= '';
  var LNode: TTSNode:= ANode;
  for var I: Integer:= 1 to MAX_LOOKTHROUGH do
  begin
    LNode:= TBugShapeUnit.Strip(LNode);
    if LNode.IsNull then Exit;
    if LNode.NodeType = 'literalString' then Exit(Unquoted(AUnit.Text(LNode)));
    if IsName(LNode) and (AUnit.DeclText(LNode) = '') then LNode:= ConstInit(AUnit, AUnit.Key(LNode))
    else if (LNode.NodeType = N_CALL) and (TBugShapeUnit.ArgCount(LNode) = 1) and MatchStr(CalledName(AUnit, LNode), POINTER_CASTS) then
      LNode:= TBugShapeUnit.Arg(LNode, 0)
    else Exit;
  end;
end;

end.
