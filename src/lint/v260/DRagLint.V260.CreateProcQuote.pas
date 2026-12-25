unit DRagLint.V260.CreateProcQuote;

{ An unquoted program path in a command line that Windows has to tokenise itself (CWE-428). CreateProcess with a nil
  lpApplicationName, and WinExec, take the program out of the command line: when that path holds a space and is not
  wrapped in double quotes, Windows tries `C:\Program.exe`, then `C:\Program Files\Tool.exe` ..., so a planted file
  earlier on the path runs instead. ShellExecute is NOT read: its lpFile is a separate argument and may hold spaces.

  Reported: the command line (through PChar / AnsiString casts and ONE local assignment) is a `+` chain whose first
  operand is a runtime value (a variable, TPath.Combine(..), ExtractFilePath(..)) that is not wrapped in AnsiQuotedStr,
  or a literal that starts with a drive or UNC path whose program name holds a space and has no opening quote.
  Silent: a first operand that is a string literal without a space in the path part (`'C:\Tools\t.exe ' + Arg`), a first
  literal that opens with a double quote, AnsiQuotedStr(..) first, a constant name, a command line that is one variable
  or a Format call (not a `+` chain), and any CreateProcess whose lpApplicationName is not nil.
  Silent since 2.7 (RULETAILS27), for the first operand or the one assignment it was filled by: a variable that by its
  name holds a whole command line (`pCmd + ' /x'`: the program was quoted, or not, where it was built; not `Cmd + ' ' +
  Params`, where Cmd is the program), the command
  interpreter (ComSpec, GetEnvironmentVariable('COMSPEC')), an 8.3 path (ExtractShortPathName) and a text that itself
  starts with a double quote or AnsiQuotedStr. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a program path with a runtime part in a command line, not wrapped in double quotes.</summary>
  RULE_CREATEPROCESS_UNQUOTED = 'createprocess-unquoted-path';

/// <summary>Finds CreateProcess(W) calls with a nil lpApplicationName and WinExec calls whose command line starts with an
/// unquoted program path that holds a runtime value or a space.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per call, on the call. Silent for a quoted first token, a space-free constant path, a non-nil
/// lpApplicationName, ShellExecute, a command line that is not a `+` chain, and a chain that starts with a variable
/// named as a command line, with ComSpec or with an 8.3 path.</returns>
/// <remarks>Default OFF: a variable that never holds a space (a path under C:\Tools) is reported too, as the rule cannot
/// know. The command line is followed through ONE assignment in the same routine; a second assignment makes it unreadable
/// and silent. unsafe-shellexecute (CWE-78) asks a different question and is not repeated.</remarks>
function CheckCreateProcessUnquoted(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  ;

const
  N_CALL = 'exprCall';
  N_ASSIGN = 'assignment';
  N_LITERAL = 'literalString';
  N_BINARY = 'exprBinary';
  N_IDENT = 'identifier';
  F_ENTITY = 'entity';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  OP_ADD = 'kAdd';
  KEY_NIL = 'nil';
  PROC_NAMES: array[0..4] of string = ('createprocess', 'createprocessw', 'winapi.windows.createprocess',
    'winapi.windows.createprocessw', 'createprocessa');
  EXEC_NAMES: array[0..1] of string = ('winexec', 'winapi.windows.winexec');
  CAST_NAMES: array[0..8] of string = ('pchar', 'pwidechar', 'pansichar', 'ansistring', 'string', 'widestring',
    'unicodestring', 'utf8string', 'rawbytestring');
  QUOTE_FUNCS: array[0..1] of string = ('ansiquotedstr', 'system.sysutils.ansiquotedstr');
  SHORT_PATH_FUNCS: array[0..1] of string = ('extractshortpathname', 'system.sysutils.extractshortpathname');
  ENV_FUNCS: array[0..1] of string = ('getenvironmentvariable', 'system.sysutils.getenvironmentvariable');
  COMSPEC_NAME = 'comspec';
  CMD_WORDS: array[0..1] of string = ('cmd', 'command');
  LINE_WORD = 'line';
  { a name with a command word that ends like this holds the program, not the whole line (CmdExe, CommandPath) }
  PROGRAM_TAILS: array[0..6] of string = ('exe', 'path', 'dir', 'file', 'filename', 'folder', 'tool');
  PROC_ARG = 1;
  EXEC_ARG = 0;
  EXE_EXT = '.exe';
  DQUOTE = '"';
  MSG_UNQUOTED = '%s: the program path in the command line is not wrapped in double quotes. With a space in the path ' +
    'Windows tries C:\Program.exe first (CWE-428). Wrap it: AnsiQuotedStr(Path, ''"'') + '' args''';

{ Text of a literalString node without its quotes ('' folded to '); the doubled quotes are rare in a path. }
function LiteralValue(const AText: string): string;
begin
  Result:= AText;
  if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then
    Result:= Copy(Result, 2, Length(Result) - 2);
  Result:= StringReplace(Result, '''''', '''', [rfReplaceAll]);
end;

{ The expression under parentheses and string / PChar casts. }
function Peel(AUnit: TBugShapeUnit; const ANode: TTSNode): TTSNode;
begin
  Result:= TBugShapeUnit.Strip(ANode);
  while (not Result.IsNull) and (Result.NodeType = N_CALL) and (TBugShapeUnit.ArgCount(Result) = 1)
    and MatchStr(AUnit.Key(Result.ChildByField(F_ENTITY)), CAST_NAMES) do
    Result:= TBugShapeUnit.Strip(TBugShapeUnit.Arg(Result, 0));
end;

{ The `+` operands of a chain, left to right; a node that is not a sum is its own single operand. }
procedure PlusOperands(const ANode: TTSNode; AList: TList<TTSNode>);
begin
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if (not LNode.IsNull) and (LNode.NodeType = N_BINARY) and (TBugShapeUnit.Op(LNode) = OP_ADD) then
  begin
    PlusOperands(LNode.ChildByField(F_LHS), AList);
    PlusOperands(LNode.ChildByField(F_RHS), AList);
  end
  else AList.Add(LNode);
end;

{ The one assignment `AName := ..` in the routine that holds ACall; a null node when there is none or more than one. }
function OneAssignment(AUnit: TBugShapeUnit; const ACall: TTSNode; const AName: string): TTSNode;
begin
  Result:= Default(TTSNode);
  var LRoutine: TTSNode:= TBugShapeUnit.OuterRoutine(ACall);
  if LRoutine.IsNull then Exit;
  var LCount: Integer:= 0;
  for var LAssign: TTSNode in AUnit.Nodes(N_ASSIGN) do
  begin
    var LHome: TTSNode:= TBugShapeUnit.OuterRoutine(LAssign);
    if LHome.IsNull or (LHome.StartByte <> LRoutine.StartByte) or (AUnit.Key(LAssign.ChildByField(F_LHS)) <> AName) then Continue;
    Inc(LCount);
    Result:= LAssign.ChildByField(F_RHS);
  end;
  if LCount <> 1 then Result:= Default(TTSNode);
end;

{ True when a literal command line start names a program path (drive or UNC) with a space before `.exe` and no opening quote. }
function LiteralPathUnquoted(const AText: string): Boolean;
begin
  var LExe: Integer:= Pos(EXE_EXT, LowerCase(AText));
  var LIsPath: Boolean:= ((Length(AText) > 2) and (AText[2] = ':') and (AText[3] = '\')) or StartsStr('\\', AText);
  Result:= (AText <> '') and (AText[1] <> DQUOTE) and LIsPath and (LExe > 0) and ContainsStr(Copy(AText, 1, LExe), ' ');
end;

{ True when the operand after the first is a lone blank: `Cmd + ' ' + Params` joins a program and its arguments. }
function JoinsProgramAndArgs(AUnit: TBugShapeUnit; AOps: TList<TTSNode>): Boolean;
begin
  Result:= (AOps.Count > 1) and (AOps[1].NodeType = N_LITERAL) and (Trim(LiteralValue(AUnit.Text(AOps[1]))) = '');
end;

{ True when the first operand of AOps, a variable or a field, by its name holds a whole command line or ComSpec. }
function NameHoldsCommandLine(AUnit: TBugShapeUnit; AOps: TList<TTSNode>): Boolean;
begin
  var LKey: string:= AUnit.Key(Peel(AUnit, AOps[0]));
  var LName: string:= Copy(LKey, LastDelimiter('.', LKey) + 1, MaxInt);
  Result:= ContainsStr(LName, COMSPEC_NAME);
  if Result then Exit;
  for var LTail: string in PROGRAM_TAILS do
    if EndsStr(LTail, LName) then Exit(False);
  for var LWord: string in CMD_WORDS do
    if ContainsStr(LName, LWord) then Exit(ContainsStr(LName, LWord + LINE_WORD) or not JoinsProgramAndArgs(AUnit, AOps));
end;

{ True for a call whose text needs no quotes or has them: AnsiQuotedStr, ExtractShortPathName, the COMSPEC variable. }
function CallIsSafeStart(AUnit: TBugShapeUnit; const ACall: TTSNode): Boolean;
begin
  var LName: string:= AUnit.Key(ACall.ChildByField(F_ENTITY));
  Result:= if MatchStr(LName, ENV_FUNCS) then
      (TBugShapeUnit.ArgCount(ACall) = 1)
        and SameText(LiteralValue(AUnit.Text(TBugShapeUnit.Arg(ACall, 0))), COMSPEC_NAME)
    else MatchStr(LName, QUOTE_FUNCS) or MatchStr(LName, SHORT_PATH_FUNCS);
end;

{ True when the runtime value that starts the chain AChain is a safe start of a command line: see the unit comment. A
  local is followed through its one assignment in the routine of ACall, once. }
function IsSafeStart(AUnit: TBugShapeUnit; const ACall: TTSNode; AChain: TList<TTSNode>): Boolean;
begin
  var LFirst: TTSNode:= Peel(AUnit, AChain[0]);
  if LFirst.NodeType = N_CALL then Exit(CallIsSafeStart(AUnit, LFirst));
  Result:= NameHoldsCommandLine(AUnit, AChain);
  if Result or (LFirst.NodeType <> N_IDENT) then Exit;
  var LValue: TTSNode:= OneAssignment(AUnit, ACall, AUnit.Key(LFirst));
  if LValue.IsNull then Exit;
  var LOps: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    PlusOperands(Peel(AUnit, LValue), LOps);
    var LStart: TTSNode:= Peel(AUnit, LOps[0]);
    if LStart.IsNull then Exit;
    if LStart.NodeType = N_LITERAL then Result:= StartsStr(DQUOTE, LiteralValue(AUnit.Text(LStart)))
    else if LStart.NodeType = N_CALL then Result:= CallIsSafeStart(AUnit, LStart)
    else Result:= NameHoldsCommandLine(AUnit, LOps);
  finally
    LOps.Free;
  end;
end;

{ True when the first operand of the command line chain AChain (one operand or more) starts an unquoted program path. }
function FirstTokenUnquoted(AUnit: TBugShapeUnit; const ACall: TTSNode; AChain: TList<TTSNode>): Boolean;
begin
  var LFirst: TTSNode:= Peel(AUnit, AChain[0]);
  if LFirst.IsNull then Result:= False
  else if LFirst.NodeType = N_LITERAL then Result:= LiteralPathUnquoted(LiteralValue(AUnit.Text(LFirst)))
  else Result:= (AChain.Count >= 2)
    and not IsSafeStart(AUnit, ACall, AChain)
    and not AUnit.IsConstantName(LFirst);  // dl:ok side-effect-in-short-circuit@3151 -- REVIEWED 2026-12-24 INTFP26: IsConstantName fills only the unit's own local-type cache, so a skipped call changes nothing
end;
{ True when the command line expression ACmd (through casts and one assignment) is an unquoted program path. }
function CmdUnquoted(AUnit: TBugShapeUnit; const ACall, ACmd: TTSNode): Boolean;
begin
  Result:= False;
  var LCmd: TTSNode:= Peel(AUnit, ACmd);
  if LCmd.IsNull then Exit;
  if LCmd.NodeType = N_IDENT then
  begin
    LCmd:= OneAssignment(AUnit, ACall, AUnit.Key(LCmd));
    if LCmd.IsNull then Exit;
  end;
  var LOps: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    PlusOperands(Peel(AUnit, LCmd), LOps);
    if LOps.Count = 0 then Exit;
    Result:= FirstTokenUnquoted(AUnit, ACall, LOps);
  finally
    LOps.Free;
  end;
end;

function CheckCreateProcessUnquoted(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LCall: TTSNode in AUnit.Nodes(N_CALL) do
  begin
    var LName: string:= AUnit.Key(LCall.ChildByField(F_ENTITY));
    var LCmd: TTSNode;
    if MatchStr(LName, PROC_NAMES) then
    begin
      if AUnit.Key(TBugShapeUnit.Arg(LCall, 0)) <> KEY_NIL then Continue;
      LCmd:= TBugShapeUnit.Arg(LCall, PROC_ARG);
    end
    else if MatchStr(LName, EXEC_NAMES) then LCmd:= TBugShapeUnit.Arg(LCall, EXEC_ARG)
    else Continue;
    if CmdUnquoted(AUnit, LCall, LCmd) then
      Result:= Result + [AUnit.Finding(RULE_CREATEPROCESS_UNQUOTED, LCall, Format(MSG_UNQUOTED, [LName]))];
  end;
end;

end.
