unit DRagLint.V210.RootCertificate;

{ Rule root-certificate-added. A program that puts a certificate into the Windows ROOT store makes every program of that
  user or machine trust whatever the certificate signs. }

interface

uses
  DRagLint.V210.BugShape.Support
  , DRagLint.V210.Modern.Support // dl:unit DRagLint.V210.Modern.Support accepted -- the shared category / severity consts of this rule family are declared once there
  ;

const
  /// <summary>Rule id: a certificate is added to the trusted root store.</summary>
  RULE_ROOT_CERTIFICATE = 'root-certificate-added';

/// <summary>Finds CertAdd.. calls on a store opened as ROOT, and certutil command lines that add to it.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One hit per call or command line. Silent when the store name is not a constant, and when the store variable also
/// receives another store in the routine.</returns>
function CheckRootCertificate(AUnit: TBugShapeUnit): TArray<TModernHit>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  ROOT_STORE = 'root';
  N_CALL = 'exprCall';
  OPEN_CALLS: array[0..3] of string = ('certopensystemstore', 'certopensystemstorea', 'certopensystemstorew', 'certopenstore');
  ADD_CALLS: array[0..3] of string = ('certaddcertificatecontexttostore', 'certaddencodedcertificatetostore',
    'certaddcertificatelinktostore', 'certaddserializedelementtostore');
  ADD_BY_NAME = 'certaddencodedcertificatetosystemstore';   { also with an A or W at the end }
  ADD_SWITCHES: array[0..1] of string = ('-addstore', '/addstore');
  MSG = '%s adds a certificate to the trusted root store: every program here then trusts whatever it signs. Pin the certificate ' +
    'in this program, or let an administrator install it';

{ True when the node opens the store named ROOT: the name is the last argument of every CertOpen.. routine. }
function OpensRoot(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;
begin
  var LCall: TTSNode:= TBugShapeUnit.Strip(ANode);
  Result:= (not LCall.IsNull) and (LCall.NodeType = N_CALL) and MatchStr(TModern.CalledName(AUnit, LCall), OPEN_CALLS)
    and SameText(TModern.StringValue(AUnit, TBugShapeUnit.Arg(LCall, TBugShapeUnit.ArgCount(LCall) - 1)), ROOT_STORE);
end;

{ True when AStore is a root store: opened in place, or a variable that only ever receives one in this routine. }
function IsRootStore(AUnit: TBugShapeUnit; const AStore: TTSNode): Boolean;
begin
  if not TModern.IsName(AStore) then Exit(OpensRoot(AUnit, AStore));
  Result:= False;
  var LRoutine: TTSNode:= TBugShapeUnit.Routine(AStore);
  if LRoutine.IsNull then Exit;
  for var LAssign: TTSNode in AUnit.Nodes('assignment') do
  begin
    if (LAssign.StartByte < LRoutine.StartByte) or (LAssign.EndByte > LRoutine.EndByte)
        or (AUnit.Key(TModern.Assigned(LAssign)) <> AUnit.Key(AStore)) then Continue;
    var LValue: TTSNode:= LAssign.ChildByField('rhs');
    if OpensRoot(AUnit, LValue) then Result:= True
    else if LValue.NodeType = N_CALL then Exit(False);
  end;
end;

{ True for `certutil .. -addstore .. root ..`. }
function IsAddCommand(const ALiteral: string): Boolean;
begin
  Result:= False;
  var LSwitch: Boolean:= False;
  for var LWord: string in ALiteral.ToLower.Split([' ', '''', '"'], TStringSplitOptions.ExcludeEmpty) do
    if MatchStr(LWord, ADD_SWITCHES) then LSwitch:= True
    else if LSwitch and (LWord = ROOT_STORE) then Exit(True);
end;

function CheckRootCertificate(AUnit: TBugShapeUnit): TArray<TModernHit>;
begin
  Result:= nil;
  for var LCall: TTSNode in AUnit.Nodes(N_CALL) do
  begin
    var LName: string:= TModern.CalledName(AUnit, LCall);
    var LFirst: TTSNode:= TBugShapeUnit.Arg(LCall, 0);
    if (StartsStr(ADD_BY_NAME, LName) and SameText(TModern.StringValue(AUnit, LFirst), ROOT_STORE))
        or (MatchStr(LName, ADD_CALLS) and IsRootStore(AUnit, LFirst)) then
      Result:= Result + [TModern.Hit(AUnit, RULE_ROOT_CERTIFICATE, PLATFORM_SEVERITY, LCall, Format(MSG, [AUnit.Text(LCall.ChildByField('entity'))]))];
  end;
  for var LLiteral: TTSNode in AUnit.Nodes('literalString') do
    if IsAddCommand(AUnit.Text(LLiteral)) then
      Result:= Result + [TModern.Hit(AUnit, RULE_ROOT_CERTIFICATE, PLATFORM_SEVERITY, LLiteral, Format(MSG, ['This certutil command']))];
end;

end.
