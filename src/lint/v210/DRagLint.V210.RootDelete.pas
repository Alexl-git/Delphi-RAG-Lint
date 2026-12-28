unit DRagLint.V210.RootDelete;

{ recursive-delete-of-root-folder (bug-patterns, error, CWE-73): TDirectory.Delete(P, True) or DelTree(P) where P IS a shared
  root -- the temp / home / documents / program-data folder, the current folder, the folder of the program, a drive root or a
  Windows folder -- and not something below it. P is a call that returns such a folder, a literal, or a local variable whose
  only assignment in the routine is one of them. A path the code cannot decide is not reported. No index needed. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;
const
  /// <summary>Rule id: a recursive delete whose target is a system, temp or home root folder.</summary>
  RULE_ROOT_DELETE = 'recursive-delete-of-root-folder';

type
  /// <summary>Checker entry points of the rule; called by TV151Dispatch only.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210RootDelete = class
  public
    /// <summary>Declares the rule.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Reports every recursive delete whose folder argument is a shared root.</summary>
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
  SEV_ERROR = 'error';
  NEEDLE_DELETE = '.delete';
  NEEDLE_DELTREE = 'deltree';
  ENTITY_DELETE: array[0..1] of string = ('tdirectory.delete', 'system.ioutils.tdirectory.delete');
  { Wrappers that return the same folder in another spelling. }
  SAME_FOLDER: array[0..6] of string = ('includetrailingpathdelimiter', 'excludetrailingpathdelimiter', 'includetrailingbackslash',
    'excludetrailingbackslash', 'expandfilename', 'trim', 'getfullpath');
  { Functions that return a shared root folder. }
  ROOT_FUNCTIONS: array[0..17] of string = ('gettemppath', 'gettempdir', 'gettempdirectory', 'gethomepath', 'getdocumentspath',
    'getdownloadspath', 'getdesktoppath', 'getpublicpath', 'getlibrarypath', 'getcachepath', 'getshareddocumentspath',
    'getpicturespath', 'getmusicpath', 'getmoviespath', 'getcurrentdir', 'getcurrentdirectory', 'extractfiledrive', 'getpathroot');
  FILE_FOLDER: array[0..2] of string = ('extractfilepath', 'extractfiledir', 'getdirectoryname');
  PROGRAM_FILE: array[0..2] of string = ('paramstr(0)', 'application.exename', 'forms.application.exename');
  ENV_FUNCTION = 'getenvironmentvariable';
  ROOT_VARIABLES: array[0..12] of string = ('temp', 'tmp', 'windir', 'systemroot', 'systemdrive', 'homedrive', 'programfiles',
    'programfiles(x86)', 'programdata', 'userprofile', 'appdata', 'localappdata', 'public');
  LITERAL_PREFIX = 'literal';
  LITERAL_ROOT = '^([a-z]:[\\/]*|[\\/]+|[a-z]:[\\/]+(windows([\\/]+system32)?|program files( \(x86\))?|programdata|users|temp)[\\/]*)$';
  ARG_TRUE = 'true';
  DELETE_ARGS = 2;

{ Text of a one-line string literal without its quotes. }
function LiteralText(const AText: string): string;
begin
  Result:= if (Length(AText) > 1) and (AText[1] = '''') then AnsiDequotedStr(AText, '''') else AText;
end;

{ The folder text AFolder names, when it is a shared root; '' otherwise. AFollow = a local variable may be followed. }
function RootOf(const AUnit: TV210Unit; const AFolder: TTSNode; AFollow: Boolean): string; forward;

{ The right side of the only assignment to the local AName in the routine around AAt, when it comes before AAt. }
function OnlyValueOf(const AUnit: TV210Unit; const AName: string; const AAt: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LRoutine: TTSNode:= V210Routine(AAt);
  if LRoutine.IsNull then Exit;
  var LAssigns: TList<TTSNode>:= TList<TTSNode>.Create;
  var LUses: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(LRoutine, V210_ASSIGN, LAssigns);
    var LCount: Integer:= 0;
    for var LAssign: TTSNode in LAssigns do
    begin
      var LLhs: TTSNode:= LAssign.ChildByField(V210_F_LHS);
      var LDeclared: TArray<TTSNode>:= V210Children(LLhs);
      var LIsInline: Boolean:= (AUnit.Name(LLhs) = '') and (Length(LDeclared) > 0) and (AUnit.Name(LDeclared[0]) = AName);
      if (AUnit.Name(LLhs) <> AName) and not LIsInline then Continue;
      Inc(LCount);
      if LAssign.EndByte < AAt.StartByte then Result:= LAssign.ChildByField(V210_F_RHS);
    end;
    { another mention before the delete may change it (a var argument) }
    V210Collect(LRoutine, V210_IDENT, LUses);
    for var LUse: TTSNode in LUses do
      if (AUnit.Low(LUse) = AName) and (LUse.Parent.NodeType = 'exprArgs') and (LUse.StartByte < AAt.StartByte) then Inc(LCount);
    if LCount <> 1 then Result:= Default(TTSNode);
  finally
    LUses.Free;
    LAssigns.Free;
  end;
end;

function RootOfCall(const AUnit: TV210Unit; const ACall: TTSNode; AFollow: Boolean): string;
begin
  Result:= '';
  { a project routine of the same name may return a folder of its own }
  var LSymbol: TSymbol;
  if AUnit.Target(V210Leaf(ACall), LSymbol) then Exit;
  var LArgs: TArray<TTSNode>:= V210Args(ACall);
  var LName: string:= AUnit.Low(V210Leaf(ACall));
  if MatchStr(LName, ROOT_FUNCTIONS) then Exit(AUnit.Text(ACall));
  if Length(LArgs) <> 1 then Exit;
  if MatchStr(LName, SAME_FOLDER) then Exit(RootOf(AUnit, LArgs[0], AFollow));
  var LOfProgram: Boolean:= MatchStr(LName, FILE_FOLDER) and
    MatchStr(StringReplace(AUnit.Low(LArgs[0]), ' ', '', [rfReplaceAll]), PROGRAM_FILE);
  var LOfVariable: Boolean:= (LName = ENV_FUNCTION) and MatchStr(LowerCase(LiteralText(AUnit.Text(LArgs[0]))), ROOT_VARIABLES);
  if LOfProgram or LOfVariable then Result:= AUnit.Text(ACall);
end;

function RootOf(const AUnit: TV210Unit; const AFolder: TTSNode; AFollow: Boolean): string;
begin
  Result:= '';
  var LFolder: TTSNode:= V210Unwrap(AFolder);
  if LFolder.IsNull then Exit;
  var LName: string:= AUnit.Name(LFolder);
  if (LName <> '') and (AUnit.Ctx.Store <> nil) and (AUnit.LocalType(LName, LFolder) = '') and not MatchStr(LName, ROOT_FUNCTIONS) then Exit;
  if LFolder.NodeType.StartsWith(LITERAL_PREFIX) then
  begin
    if TRegEx.IsMatch(LowerCase(LiteralText(AUnit.Text(LFolder))), LITERAL_ROOT) then Result:= AUnit.Text(LFolder);
  end
  else if MatchStr(LFolder.NodeType, [V210_CALL, V210_DOT]) or MatchStr(LName, ROOT_FUNCTIONS) then
    Result:= RootOfCall(AUnit, LFolder, AFollow)
  else if AFollow and (LName <> '') then
    Result:= RootOf(AUnit, OnlyValueOf(AUnit, LName, LFolder), False);
end;

{ The folder argument of a recursive delete; a null node for any other call. }
function DeletedFolder(const AUnit: TV210Unit; const ACall: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LArgs: TArray<TTSNode>:= V210Args(ACall);
  if LArgs = nil then Exit;
  var LEntity: string:= AUnit.Low(ACall.ChildByField(V210_F_ENTITY));
  if MatchStr(LEntity, ENTITY_DELETE) and (Length(LArgs) = DELETE_ARGS) and (AUnit.Low(LArgs[1]) = ARG_TRUE) then Exit(LArgs[0]);
  if AUnit.Low(V210Leaf(ACall)) = NEEDLE_DELTREE then Result:= LArgs[0];
end;

procedure Scan(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  var LCalls: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(AUnit.Root, V210_CALL, LCalls);
    for var LCall: TTSNode in LCalls do
    begin
      var LFolder: TTSNode:= DeletedFolder(AUnit, LCall);
      if LFolder.IsNull then Continue;
      var LRoot: string:= RootOf(AUnit, LFolder, True);
      if LRoot = '' then Continue;
      AOut.Add(AUnit.Finding(RULE_ROOT_DELETE, SEV_ERROR, Format('This deletes everything below %s, a folder other programs and ' +
        'the user keep files in, not a folder of this program (CWE-73). Create a subfolder of your own and delete that one', [LRoot]), LFolder));
    end;
  finally
    LCalls.Free;
  end;
end;

class procedure TV210RootDelete.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_ROOT_DELETE, V210_BUG, SEV_ERROR, 'TDirectory.Delete(.., True) or DelTree on a shared root folder itself: ' +
    'the temp, home or documents folder, the current folder, the folder of the program, a drive root or a Windows folder (CWE-73). ' +
    'Reported only when the argument is such a folder, directly or through a local variable assigned once'));
end;

class function TV210RootDelete.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= V210Run(ACtx, RULE_ROOT_DELETE, [NEEDLE_DELETE, NEEDLE_DELTREE], Scan);
end;

end.
