unit DRagLint.Lint.FixPlace;

{ 2.8 FIXPROOF28. The fixes that change a result for some input (RESULT_CHANGING_RULES in DRagLint.Lint.FixTier) are possible, not
  certain. For some of these rules there are places where nothing can change: the array is a local nobody else reaches, the
  statements between Enter and Leave cannot raise, the freed variable is a local no destructor can see. This unit asks that question
  for ONE finding, from the syntax tree and the index. What is not shown is not proved: the fix stays possible, and the answer says why.

  Every proof has a unit in tests\autofix\v280-edge that is compiled and run before and after the fix: the procedures named Fix..
  must be rewritten, the ones named Keep.. must stay byte for byte. }

interface

uses
  DRagLint.Core.Model
  ;

/// <summary>Is there any place at which the fix of the rule is proved to change nothing?</summary>
/// <param name="ARuleId">The rule id; compared case-insensitively.</param>
/// <returns>True for the rules WhyPossible can answer '' for.</returns>
function IsProvedAtPlace(const ARuleId: string): Boolean;

/// <summary>Why the fix of a rule that changes results is not certain at this place.</summary>
/// <param name="AFinding">The finding whose fix is about to be planned.</param>
/// <returns>'' when the fix is proved to change nothing here; else one reason, worded to follow a colon.</returns>
/// <remarks>Reads AutofixStore and the libraries of SetFixProofLibraries; without them fewer places are proved. Not thread-safe.</remarks>
function WhyPossible(const AFinding: TLintFinding): string;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , System.IOUtils
  , TreeSitter
  , DRagLint.Core.Encoding
  , DRagLint.Core.Interfaces
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.FixProof
  , DRagLint.Lint.FixUsesOrder
  ;

const
  RULE_FOR_IN     = 'index-loop-to-for-in';
  RULE_BARE       = 'bare-except';
  RULE_USES       = 'uses-movable-to-implementation';
  RULE_FREE_NIL   = 'free-then-nil-to-freeandnil';
  RULE_PAIR       = 'begin-end-pair-not-in-finally';
  RULE_LOCK       = 'criticalsection-not-released';
  RULE_FREE       = 'unprotected-object-free';
  RULE_CREATE_TRY = 'create-inside-try';
  RULE_DISCARDED  = 'discarded-effect-free-result';
  RULE_CONST      = 'missing-const-param';
  RULE_STATIC     = 'method-could-be-static';
  PROVED_AT_PLACE: array[0..10] of string = (RULE_FOR_IN, RULE_BARE, RULE_USES, RULE_FREE_NIL, RULE_PAIR, RULE_LOCK, RULE_FREE,
    RULE_CREATE_TRY, RULE_DISCARDED, RULE_CONST, RULE_STATIC);

type
  TRuleWhy = record
    Rule: string;
    Why : string;
  end;

const
  { what the fix changes wherever it is applied }
  NEVER: array[0..56] of TRuleWhy = (
    (Rule: 'approx-constant'; Why: 'the exact constant has other digits than the literal'),
    (Rule: 'classname-string-compare'; Why: '`is` is also True for a descendant, and False instead of an access violation for nil'),
    (Rule: 'collection-modified-in-loop'; Why: 'the loop runs downwards afterwards'),
    (Rule: 'compare-result-equals-literal'; Why: 'a comparison may answer any positive or negative number, not only the literal'),
    (Rule: 'constructor-call-on-instance'; Why: 'a new object is created where the old one was initialised again'),
    (Rule: 'copy-paste-assignment'; Why: 'another field is written; the intent is a guess'),
    (Rule: 'dataset-open-without-close'; Why: 'the dataset is closed for a caller that goes on reading'),
    (Rule: 'destructor-not-nil-safe'; Why: 'a field that is nil raises no exception afterwards'),
    (Rule: 'destructor-without-override'; Why: 'the destructor runs through a base class reference afterwards'),
    (Rule: 'dfm-password-edit-unmasked'; Why: 'the edit shows bullets afterwards'),
    (Rule: 'enum-bare-read-scoped'; Why: 'the code does not compile before the fix, so there is no result to compare'),
    (Rule: 'exception-constructed-but-not-raised'; Why: 'the exception is raised afterwards'),
    (Rule: 'field-by-name-in-loop'; Why: 'the field is looked up once, also for no row, and is not looked up again when the dataset is reopened'),
    (Rule: 'field-created-not-freed'; Why: 'the destructor frees the field; another owner would free it twice'),
    (Rule: 'field-free-without-nil'; Why: 'the field is nil afterwards instead of the address of a freed object'),
    (Rule: 'fillchar-args-swapped'; Why: 'other bytes are written'),
    (Rule: 'firedac-open-execsql-mismatch'; Why: 'the other method is called'),
    (Rule: 'float-equality-comparison'; Why: 'two values closer than the epsilon are equal afterwards'),
    (Rule: 'freeandnil-on-interface'; Why: 'a reference is released where the object was freed'),
    (Rule: 'gettickcount-wraparound'; Why: 'the counter goes on after 49.7 days instead of starting at 0'),
    (Rule: 'index-possibly-out-of-range'; Why: 'a guard skips code or raises another exception'),
    (Rule: 'inherited-bare'; Why: 'the ancestor may have another routine of this name, which the written call would take'),
    (Rule: 'interface-without-guid'; Why: 'a new GUID makes Supports and `as` find the interface'),
    (Rule: 'locale-sensitive-conversion'; Why: 'the text differs where the user''s separators do'),
    (Rule: 'loop-off-by-one'; Why: 'the last pass does not run afterwards'),
    (Rule: 'loop-var-too-narrow'; Why: 'a loop whose bound is above the type ends afterwards'),
    (Rule: 'mismatched-alloc-free'; Why: 'another release routine is called'),
    (Rule: 'missing-begin-update'; Why: 'the control repaints and fires its events at another time'),
    (Rule: 'missing-inherited-call'; Why: 'the inherited code runs afterwards'),
    (Rule: 'missing-inherited-ctor'; Why: 'the inherited constructor runs afterwards'),
    (Rule: 'missing-inherited-dtor'; Why: 'the inherited destructor runs afterwards'),
    (Rule: 'not-comparison-precedence'; Why: 'the expression is grouped another way'),
    (Rule: 'not-in-precedence'; Why: 'the expression is grouped another way'),
    (Rule: 'off-by-one-count'; Why: 'the item behind the last one is not read afterwards'),
    (Rule: 'outputdebugstring'; Why: 'the debugger does not get the text afterwards'),
    (Rule: 'overflow-before-widening'; Why: 'a product above the narrow type does not overflow afterwards'),
    (Rule: 'param-name-mismatch'; Why: 'the code does not compile before the fix, so there is no result to compare'),
    (Rule: 'parameter-type-too-wide'; Why: 'a caller in another project, or a member the two classes both declare, may bind another way'),
    (Rule: 'pos-arguments-swapped'; Why: 'the search is another one'),
    (Rule: 'public-field'; Why: 'a public name changes its kind: a property has no address and is no var argument'),
    (Rule: 'redundant-cast'; Why: 'only a compile run shows that no overload needs the cast'),
    (Rule: 'redundant-field-init'; Why: 'a constructor called again on the object no longer resets the field'),
    (Rule: 'reraise-loses-stack'; Why: 'the original exception goes on instead of the handled object'),
    (Rule: 'setfocus-in-formcreate'; Why: 'another call sets the focus, at another time'),
    (Rule: 'stream-position-not-reset'; Why: 'the stream is read from its start afterwards'),
    (Rule: 'stream-read-result-ignored'; Why: 'a short read raises afterwards'),
    (Rule: 'suboptimal-math'; Why: 'the last digits or the overflow differ for some values'),
    (Rule: 'swap-without-temp'; Why: 'the two values are exchanged afterwards'),
    (Rule: 'trivial-accessor'; Why: 'the accessor is gone; RTTI and an interface can name it'),
    (Rule: 'unit-missing-from-uses'; Why: 'the code does not compile before the fix, so there is no result to compare'),
    (Rule: 'unsafe-typecast-without-is'; Why: 'an object of another class raises EInvalidCast afterwards'),
    (Rule: 'uppercase-compare-always-false'; Why: 'the comparison can be True afterwards'),
    (Rule: 'uses-not-alphabetical'; Why: 'the order of the uses clause is the order of the initialization sections and of the name lookup'),
    (Rule: 'virtual-never-overridden'; Why: 'a descendant in another project may override it, and a call on nil fails later'),
    (Rule: 'win64-pointer-cast'; Why: 'an address above 4 GB is not cut off afterwards'),
    (Rule: 'wrong-size-memory-op'; Why: 'another number of bytes is written'),
    (Rule: 'xml-external-entities-enabled'; Why: 'external entities are not resolved afterwards'));

  RTL_CONVERSIONS: array[0..33] of string = ('strtoint', 'strtoint64', 'strtouint', 'strtouint64', 'strtofloat', 'strtocurr', 'strtodate',
    'strtotime', 'strtodatetime', 'strtobool', 'encodedate', 'encodetime', 'datetostr', 'timetostr', 'datetimetostr', 'floattostr',
    'currtostr', 'booltostr', 'inttohex', 'trim', 'trimleft', 'trimright', 'uppercase', 'lowercase', 'copy', 'pos', 'round', 'trunc', 'int',
    'frac', 'abs', 'sqrt', 'sametext', 'stringreplace');
  { they get a variable by reference and keep nothing of it }
  BY_REF_KEEPS_NOTHING: array[0..18] of string = ('setlength', 'length', 'high', 'low', 'freeandnil', 'assigned', 'inc', 'dec', 'include', 'exclude',
    'insert', 'delete', 'val', 'str', 'write', 'writeln', 'sizeof', 'finalize', 'ord');
  NO_ACT_WORDS: array[0..7] of string = ('Break', 'Continue', 'Exit', 'True', 'False', 'Self', 'nil', 'Result');
  { `T*List.Create` and what a routine may do with a list it created itself: nothing here hands the list, or an event of it, out }
  LIST_MEMBERS: array[0..30] of string = ('append', 'appendline', 'addpair', 'containskey', 'tostring', 'length', 'add', 'addrange', 'count', 'items', 'strings', 'free', 'sort', 'clear', 'insert', 'delete', 'remove',
    'contains', 'indexof', 'first', 'last', 'capacity', 'reverse', 'exchange', 'move', 'trimexcess', 'binarysearch', 'text', 'commatext', 'duplicates', 'sorted');
  OWN_LIST_CALLS: array[0..17] of string = ('add', 'count', 'free', 'clear', 'text', 'commatext', 'loadfromfile', 'savetofile', 'delete', 'insert',
    'indexof', 'strings', 'values', 'names', 'position', 'size', 'sort', 'items');
  FLOATS: array[0..10] of string = ('double', 'single', 'extended', 'real', 'real48', 'comp', 'currency', 'tdatetime', 'tdate', 'ttime', 'extended80');
  { how much of an expression a reason quotes }
  SHOWN_CHARS = 60;
  { the group of the type in the pattern of a parameter group }
  TYPE_GROUP = 3;
  PLAIN_NAMES: array[0..26] of string = ('format', 'inttostr', 'chr', 'integer', 'cardinal', 'int64', 'uint64', 'byte', 'word', 'boolean', 'char',
    'string', 'double', 'single', 'pointer', 'max', 'min', 'fillchar', 'maxint', 'pchar', 'exception', 'odd', 'now', 'date', 'ansichar', 'pbyte', 'nativeint');
  RTL_SCOPES: array[0..6] of string = ('', 'System.', 'Winapi.', 'Vcl.', 'Data.', 'System.Win.', 'Xml.');
  { these answer about their argument and change nothing }
  ANSWERS_ONLY: array[0..2] of string = ('assigned', 'inttostr', 'odd');
  SCALAR_BASES: array[0..32] of string = ('integer', 'longint', 'int64', 'uint64', 'cardinal', 'longword', 'dword', 'byte', 'word', 'shortint',
    'smallint', 'int8', 'int16', 'int32', 'uint8', 'uint16', 'uint32', 'nativeint', 'nativeuint', 'boolean', 'bytebool', 'wordbool',
    'longbool', 'char', 'widechar', 'ansichar', 'double', 'single', 'extended', 'currency', 'enum', 'class', 'classref');
  INDEX_TYPES: array[0..4] of string = ('integer', 'longint', 'int32', 'int64', 'nativeint');
  STRING_BASES: array[0..1] of string = ('string', 'unicodestring');
  ROUTINE_KINDS = [skFunction, skProcedure, skMethod, skConstructor, skDestructor];
  AF_NAMED = [roIgnoreCase];
  RX_GENERIC_LIST = '^(?:system\.generics\.collections\.)?t(?:object)?list<(.+)>$';
  NOT_LOCAL = '%s is not declared as a local variable of this routine, so other code can reach it';
  SHARED = '%s is handed to a nested routine, an anonymous method, a var parameter or a pointer';

type
  TLocalKind = (lkNone, lkVar, lkValue, lkConst, lkByRef);

  { one parameter of a signature: `const`, `var`, `out`, 'untyped' or '' and its type }
  TParamInfo = record
    Mode: string;
    Ty  : string;
  end;

function SameNode(const A, B: TTSNode): Boolean;
begin
  Result:= (not A.IsNull) and (not B.IsNull) and (A.StartByte = B.StartByte) and (A.EndByte = B.EndByte) and (A.NodeType = B.NodeType);
end;

function Holds(const AOuter, N: TTSNode): Boolean;
begin
  Result:= (not AOuter.IsNull) and (AOuter.StartByte <= N.StartByte) and (N.EndByte <= AOuter.EndByte);
end;

{ the text of N for a message: one line, not too long }
function Shown(const P: TProof; const N: TTSNode): string;
begin
  Result:= TRegEx.Replace(Copy(P.Txt(N), 1, SHOWN_CHARS), '\s+', ' ');
end;

{ the text of N as it stands in the file: Txt shows the branches this build compiles only }
function FileText(const P: TProof; const N: TTSNode): string;
begin
  var Raw: TBytes:= TAstParseCache.Get(P.Path).RawSrc;
  if Length(Raw) < Integer(N.EndByte) then Raw:= P.Src;
  Result:= TEncoding.UTF8.GetString(Raw, Integer(N.StartByte), Integer(N.EndByte) - Integer(N.StartByte));
end;

{ Does N hold a condition or an include? Another build compiles other code there, and the fix is written for all of them. }
function IsConditional(const P: TProof; const N: TTSNode): Boolean;
begin
  Result:= TRegEx.IsMatch(FileText(P, N), '(\{|\(\*)\$(IF|ELSE|END|I\s|INCLUDE)', AF_NAMED);
end;

{ Does the unit name AName more often than this build sees: in a branch it leaves out? }
function NamedInOtherBuild(const P: TProof; const AName: string): Boolean;
begin
  var Word: string:= '\b' + TRegEx.Escape(AName) + '\b';
  Result:= TRegEx.Matches(FileText(P, P.Root), Word, AF_NAMED).Count <> TRegEx.Matches(P.Txt(P.Root), Word, AF_NAMED).Count;
end;

{ the innermost routine or anonymous method around N }
function OwnerRoutine(const N: TTSNode): TTSNode;
begin
  Result:= N.Parent;
  while (not Result.IsNull) and not MatchStr(Result.NodeType, ['defProc', 'lambda']) do Result:= Result.Parent;
end;

function HasKind(const N: TTSNode; const AKinds: array of string): Boolean;
begin
  if N.IsNull then Exit(False);
  if MatchStr(N.NodeType, AKinds) then Exit(True);
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if HasKind(N.NamedChild(I), AKinds) then Exit(True);
  Result:= False;
end;

function ChildOf(const N: TTSNode; const AKind: string): TTSNode;
begin
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if N.NamedChild(I).NodeType = AKind then Exit(N.NamedChild(I));
  Result:= Default(TTSNode);
end;

{ How the routine ADef declares AName: lkNone when it does not, or declares it twice; lkByRef too for `absolute`, an untyped and a
  [ref] parameter, which are another variable's storage. }
function LocalKindOf(const P: TProof; const ADef: TTSNode; const AName: string): TLocalKind;
var
  Kind: TLocalKind;
  Hits: Integer   ;

  procedure Names(const N: TTSNode; AKind: TLocalKind);
  begin
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
    begin
      if N.NamedChild(I).NodeType = 'type' then Break;
      if (N.NamedChild(I).NodeType = 'identifier') and SameText(P.Txt(N.NamedChild(I)), AName) then
      begin
        Inc(Hits);
        Kind:= AKind;
      end;
    end;
  end;

  procedure Walk(const N: TTSNode);
  begin
    if MatchStr(N.NodeType, ['defProc', 'lambda']) then Exit;
    if N.NodeType = 'declVar' then Names(N, if ChildOf(N, 'kAbsolute').IsNull then lkVar else lkByRef)
    else if MatchStr(N.NodeType, ['varDef', 'varAssignDef']) then Names(N, lkVar)
    else if N.NodeType = 'declArg' then
      Names(N, if ChildOf(N, 'type').IsNull or HasKind(N, ['kVar', 'kOut', 'rttiAttributes']) then lkByRef
        else if ChildOf(N, 'kConst').IsNull then lkValue else lkConst)
    else
      for var I: Integer:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  Kind:= lkNone;
  Hits:= 0;
  if ADef.IsNull or (ADef.NodeType <> 'defProc') then Exit(lkNone);
  for var I: Integer:= 0 to ADef.NamedChildCount - 1 do Walk(ADef.NamedChild(I));
  Result:= if Hits = 1 then Kind else lkNone;
end;

{ the name of the routine ADef without its class }
function LeafName(const ADef: TTSNode): TTSNode;
begin
  Result:= ADef.ChildByField('header').ChildByField('name');
  while (not Result.IsNull) and (Result.NodeType <> 'identifier') do
    Result:= if Result.NamedChildCount = 0 then Default(TTSNode) else Result.NamedChild(Result.NamedChildCount - 1);
end;

{ is the identifier N a local or a parameter of a routine around the one it stands in? }
function DeclaredAround(const P: TProof; const N: TTSNode): Boolean;
var
  Def: TTSNode;
begin
  Def:= OwnerRoutine(N);
  Result:= False;
  while not (Result or Def.IsNull) do
  begin
    Def:= OwnerRoutine(Def);
    Result:= (not Def.IsNull) and ((Def.NodeType = 'lambda') or (LocalKindOf(P, Def, P.Txt(N)) <> lkNone));
  end;
end;
{ the parameters of `(const A: Integer; var B, C: string): X` }
function ParamsOf(const ASignature: string): TArray<TParamInfo>;
var
  Depth, From: Integer;

  procedure Take(const AGroup: string);
  var
    One  : TParamInfo;
    Names: string    ;
    M    : TMatch    ;
  begin
    if Trim(AGroup) = '' then Exit;
    M:= TRegEx.Match(Trim(AGroup), '^(?:\[[^\]]*\]\s*)?(?:(const|var|out)\s+)?(?:\[[^\]]*\]\s*)?([\w\s,&]+?)\s*(?::\s*(.*?))?\s*(?:=.*)?$', AF_NAMED + [roSingleLine]);
    One:= Default(TParamInfo);
    if not M.Success then
    begin
      One.Mode:= 'untyped';
      Result:= Result + [One];
      Exit;
    end;
    One.Mode:= LowerCase(M.Groups[1].Value);
    if (M.Groups.Count > TYPE_GROUP) and (M.Groups[TYPE_GROUP].Value <> '') then One.Ty:= NormType(M.Groups[TYPE_GROUP].Value) else One.Mode:= 'untyped';
    if AGroup.Contains('[ref]') then One.Mode:= 'untyped';
    Names:= M.Groups[2].Value;
    for var I: Integer:= 0 to Names.CountChar(',') do Result:= Result + [One];
  end;

begin
  Result:= nil;
  Depth:= 0;
  From:= 0;
  for var I: Integer:= 1 to Length(ASignature) do
    case ASignature[I] of
      '(', '<':
        begin
          Inc(Depth);
          if (Depth = 1) and (From = 0) then From:= I + 1;
        end;
      ')', '>':
        begin
          Dec(Depth);
          if Depth = 0 then
          begin
            Take(Copy(ASignature, From, I - From));
            Exit;
          end;
        end;
      ';':
        if Depth = 1 then
        begin
          Take(Copy(ASignature, From, I - From));
          From:= I + 1;
        end;
    end;
end;

{ the last name of a called or read path }
function LeafOf(const N: TTSNode): TTSNode;
begin
  Result:= if (not N.IsNull) and (N.NodeType = 'exprDot') then N.ChildByField('rhs') else N;
end;

{ the unit of a library that AUnit of a uses clause names, '' when no library has it }
function LibraryUnit(const AUnit: string; out ALibrary: ISymbolStore): string;
begin
  ALibrary:= nil;
  for var Lib: ISymbolStore in FixProofLibraries do
    for var Scope: string in RTL_SCOPES do
      if Lib.FindSymbolsByNameOfKinds(Scope + AUnit, [skUnit]) <> nil then
      begin
        ALibrary:= Lib;
        Exit(LowerCase(Scope + AUnit));
      end;
  Result:= '';
end;

{ Does the bare name AName, of one of AKinds, stand for what the RTL declares: no unit of the project has it, and no other library
  unit this one uses? A used unit no index holds may declare it. }
function IsRtlName(const P: TProof; const AName: string; const AKinds: TSymbolKindFilter): Boolean;
var
  Lib       : ISymbolStore;
  Name, Full: string      ;
begin
  if (P.Store = nil) or (P.FileId = 0) or (P.Store.FindSymbolsByNameOfKinds(AName, AKinds) <> nil) then Exit(False);
  for var U: TUnitUse in P.Store.GetUnitUsesForFile(P.FileId) do
  begin
    Name:= LowerCase(U.UnitName);
    if StartsText('system.', Name) or StartsText('winapi.', Name) or (Name = 'sysutils') or (Name = 'classes') then Continue;
    if P.Store.FindSymbolsByNameOfKinds(U.UnitName, [skUnit]) <> nil then Continue;
    Full:= LibraryUnit(U.UnitName, Lib);
    if Full = '' then Exit(False);
    if StartsText('system.', Full) or StartsText('winapi.', Full) then Continue;
    for var S: TSymbol in Lib.FindSymbolsByNameOfKinds(AName, AKinds) do
      if StartsText(Full + '.', S.QualifiedName) then Exit(False);
  end;
  Result:= True;
end;

{ Is AName a routine of this project, or of a unit that is not the RTL's? A bare name of the RTL would then be that one. }
function ProjectHasRoutine(const P: TProof; const AName: string): Boolean;
begin
  Result:= not IsRtlName(P, AName, ROUTINE_KINDS);
end;

{ the routine the call entity N names: of the project, else of the platform library }
function RoutineOf(const P: TProof; const N: TTSNode; out ARoutine: TSymbol): Boolean;
var
  Leaf: TTSNode   ;
  R   : TReference;
  Hits: TArray<TSymbol>;
begin
  ARoutine:= Default(TSymbol);
  Leaf:= LeafOf(N);
  if Leaf.IsNull or (Leaf.NodeType <> 'identifier') then Exit(False);
  if P.Symbol(Leaf, ARoutine) then Exit(ARoutine.Kind in ROUTINE_KINDS);
  if (P.Store = nil) or (P.FileId = 0) then Exit(False);
  R:= P.Store.FindReferenceAt(P.FileId, Integer(Leaf.StartPoint.Row) + 1, TAstParseCache.CharCol(P.Path, Leaf.StartPoint));
  if (not SameText(R.NameText, P.Txt(Leaf))) or (R.ExternalTarget = '') then Exit(False);
  Hits:= nil;
  for var Lib: ISymbolStore in FixProofLibraries do
    if Hits = nil then Hits:= Lib.FindSymbolsByQualifiedName(R.ExternalTarget);
  Result:= (Length(Hits) = 1) and (Hits[0].Kind in ROUTINE_KINDS);
  if Result then ARoutine:= Hits[0];
end;

{ may argument AArg of the call ACall be passed by reference? True too when the callee is not known }
function PassedByRef(const P: TProof; const ACall, AArg: TTSNode): Boolean;
var
  Args  : TTSNode;
  S     : TSymbol;
  Params: TArray<TParamInfo>;
  At    : Integer;
begin
  if MatchText(P.Txt(ACall.ChildByField('entity')), BY_REF_KEEPS_NOTHING) and not ProjectHasRoutine(P, P.Txt(ACall.ChildByField('entity'))) then Exit(False);
  if not RoutineOf(P, ACall.ChildByField('entity'), S) then Exit(True);
  Args:= ACall.ChildByField('args');
  At:= -1;
  for var I: Integer:= 0 to Args.NamedChildCount - 1 do
    if SameNode(Args.NamedChild(I), AArg) then At:= I;
  Params:= ParamsOf(S.Signature);
  Result:= (At < 0) or (At > High(Params)) or MatchStr(Params[At].Mode, ['var', 'out', 'untyped']) or HasKind(Args, ['comment']);
end;

{ Nobody but the statements of ADef itself reaches the local AName: no nested routine and no anonymous method names it, no pointer to
  it is taken and it is passed by value only. }
function IsUnshared(const P: TProof; const ADef: TTSNode; const AName: string): Boolean;
var
  Hits: TArray<TTSNode>;
  Up  : TTSNode        ;
begin
  if HasKind(ADef, ['asm']) or HasKind(ADef, ['kAbsolute']) then Exit(False);
  Hits:= nil;
  CollectName(P, ADef, AName, Hits);
  for var H: TTSNode in Hits do
  begin
    Up:= H.Parent;
    if (Up.NodeType = 'exprDot') and SameNode(Up.ChildByField('rhs'), H) then Continue;   { a member of something else }
    if not SameNode(OwnerRoutine(H), ADef) then Exit(False);
    if (Up.NodeType = 'exprUnary') and (Up.ChildByField('operator').NodeType = 'kAt') then Exit(False);
    if (Up.NodeType = 'exprArgs') and (Up.Parent.NodeType = 'exprCall') and PassedByRef(P, Up.Parent, H) then Exit(False);
    if Up.NodeType = 'exprArgNamed' then Exit(False);
  end;
  Result:= True;
end;

{ the type of the left side of a dot is no pointer, which would make the field another variable's storage }
function NoPointerInPath(var P: TProof; const N: TTSNode): Boolean;
var
  Ty: string;
begin
  if (N.NodeType <> 'exprDot') or P.Qualifier(N.ChildByField('lhs')) or SameText(P.Txt(N.ChildByField('lhs')), 'Self') then Exit(True);
  Result:= P.Storage(N.ChildByField('lhs'), Ty) and MatchStr(BaseOf(P, Ty), ['class', 'record', 'tobject']) and NoPointerInPath(P, N.ChildByField('lhs'));
end;

{ Does the assignment to ALeft change that variable and nothing else: a local, or a field of one simple value? }
function StoresAlone(var P: TProof; const ALeft: TTSNode): Boolean;
var
  Ty  : string    ;
  Kind: TLocalKind;
begin
  if ALeft.NodeType = 'varAssignDef' then Exit(True);
  if not MatchStr(ALeft.NodeType, ['identifier', 'exprDot']) or not P.Storage(ALeft, Ty) then Exit(False);
  if P.UseOf(Ty) <> tuPlain then Exit(False);
  Kind:= if ALeft.NodeType = 'identifier' then LocalKindOf(P, OwnerRoutine(ALeft), P.Txt(ALeft)) else lkNone;
  if Kind in [lkVar, lkValue] then Exit(True);
  if Kind <> lkNone then Exit(False);
  Ty:= BaseOf(P, Ty);
  Result:= (MatchStr(Ty, SCALAR_BASES) or (MatchStr(Ty, STRING_BASES) and not SameText(P.Txt(ALeft), 'Result'))) and NoPointerInPath(P, ALeft);
  { a name neither a local nor `Result` here may still be a var parameter of the routine around this one }
  if Result and (ALeft.NodeType = 'identifier') and not SameText(P.Txt(ALeft), 'Result') then Result:= not DeclaredAround(P, ALeft);
end;

function IsPrivateObject(var P: TProof; const ADef: TTSNode; const AName: string; const AMembers: array of string): Boolean; forward;
function IsPassiveContainer(var P: TProof; const AType: string): Boolean; forward;
function CreatedClass(const P: TProof; const ADef: TTSNode; const AName: string): string; forward;

{ Is N a member or an item of a list or string builder this routine created and nobody else knows? Using it changes that object only. }
function UsesOwnContainer(var P: TProof; const N: TTSNode): Boolean;
var
  Obj: TTSNode;
  Def: TTSNode;
begin
  if N.IsNull or not MatchStr(N.NodeType, ['exprDot', 'exprSubscript']) then Exit(False);
  Obj:= if N.NodeType = 'exprDot' then N.ChildByField('lhs') else N.ChildByField('entity');
  if Obj.NodeType <> 'identifier' then Exit(False);
  Def:= OwnerRoutine(N);
  Result:= (not Def.IsNull) and (Def.NodeType = 'defProc') and IsPrivateObject(P, Def, P.Txt(Obj), LIST_MEMBERS)
    and IsPassiveContainer(P, CreatedClass(P, Def, P.Txt(Obj)));
end;

{ Everything under N that may run code of others, or store through a reference: the calls, properties, unknown names and stores. }
procedure CollectActs(var P: TProof; const N: TTSNode; var AActs: TArray<TTSNode>);  // dl:ok too-many-exit-points@a339 -- REVIEWED 2026-12-25 FIXPROOF28: one guard clause per question, most with a reason of their own
var
  Ty  : string ;
  Kind: string ;
  E   : TTSNode;
begin
  if N.IsNull then Exit;
  Kind:= N.NodeType;
  if MatchStr(Kind, ['lambda', 'defProc', 'with', 'inherited', 'goto', 'asm', 'raise', 'label', 'exprArgNamed']) then
  begin
    AActs:= AActs + [N];
    Exit;
  end;
  if Kind = 'assignment' then
  begin
    CollectActs(P, N.ChildByField('rhs'), AActs);
    if not StoresAlone(P, N.ChildByField('lhs')) then AActs:= AActs + [N];
    Exit;
  end;
  if MatchStr(Kind, ['identifier', 'exprDot', 'exprSubscript']) then
  begin
    if (Kind = 'identifier') and MatchText(P.Txt(N), NO_ACT_WORDS) then Exit;
    if (Kind = 'exprDot') and P.Qualifier(N) then Exit;
    if UsesOwnContainer(P, N) then
    begin
      if Kind = 'exprSubscript' then CollectActs(P, N.ChildByField('args'), AActs);
      Exit;
    end;
    if not P.Storage(N, Ty, True) or (P.UseOf(Ty) not in [tuPlain, tuInterface]) and (Ty <> '') then AActs:= AActs + [N];
    Exit;
  end;
  if Kind = 'exprCall' then
  begin
    E:= N.ChildByField('entity');
    if not (SameText(P.Txt(E), 'Exit') or P.RtlFunction(E) or (MatchText(P.Txt(E), ANSWERS_ONLY) and not ProjectHasRoutine(P, P.Txt(E))) or P.Qualifier(E) or UsesOwnContainer(P, E)  // dl:ok boolean-expression-complexity@e070 -- REVIEWED 2026-12-25 FIXPROOF28: the list of what is harmless, one alternative per line
      or (MatchText(P.Txt(E), ['Inc', 'Dec']) and (N.ChildByField('args').NamedChildCount = 1)
        and StoresAlone(P, N.ChildByField('args').NamedChild(0)))) then
    begin
      AActs:= AActs + [N];
      if E.NodeType = 'exprDot' then CollectActs(P, E.ChildByField('lhs'), AActs);
    end;
    CollectActs(P, N.ChildByField('args'), AActs);
    Exit;
  end;
  if (Kind = 'exprBinary') and (N.ChildByField('operator').NodeType = 'kAs') then AActs:= AActs + [N];
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if N.NamedChild(I).NodeType <> 'type' then CollectActs(P, N.NamedChild(I), AActs);
end;

function ActsOf(var P: TProof; const N: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  var Why: string:= P.Why;
  CollectActs(P, N, Result);
  P.Why:= Why;      { what the search tripped over is not the reason }
end;

{ ---- index-loop-to-for-in ---- }

{ the reads `C[I]` under N }
procedure CollectReads(const P: TProof; const N: TTSNode; const ACounter: string; var AReads: TArray<TTSNode>);
var
  Args: TTSNode;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'exprSubscript' then
  begin
    Args:= N.ChildByField('args');
    if (Args.NamedChildCount = 1) and SameText(P.Txt(Args.NamedChild(0)), ACounter) then AReads:= AReads + [N];
  end;
  for var I: Integer:= 0 to N.NamedChildCount - 1 do CollectReads(P, N.NamedChild(I), ACounter, AReads);
end;

{ Does each pass read its element before anything ran that could have changed it? The for-in loop reads it once, at the start of the
  pass. AActed: something ran before N. }
function ReadsComeFirst(var P: TProof; const N: TTSNode; const ACounter: string; var AActed: Boolean): Boolean;  // dl:ok too-many-exit-points@571b -- REVIEWED 2026-12-25 FIXPROOF28: one guard clause per question, most with a reason of their own
var
  Reads, Acts: TArray<TTSNode>;
  Before, Any: Boolean;
begin
  if N.IsNull then Exit(True);
  if MatchStr(N.NodeType, ['while', 'repeat']) then
  begin
    Reads:= nil;
    CollectReads(P, N, ACounter, Reads);
    Acts:= ActsOf(P, N);
    Result:= (Reads = nil) or ((Acts = nil) and not AActed);
    AActed:= AActed or (Acts <> nil);
    Exit;
  end;
  if MatchStr(N.NodeType, ['if', 'ifElse', 'case']) then
  begin
    { the condition, then one branch: what the other branch did is not done here }
    Before:= AActed;
    Any:= False;
    var InHead: Boolean:= True;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
    begin
      if MatchStr(N.NamedChild(I).NodeType, ['kThen', 'kOf']) then
      begin
        InHead:= False;
        Before:= AActed;
      end
      else
      begin
        if not InHead then AActed:= Before;
        if not ReadsComeFirst(P, N.NamedChild(I), ACounter, AActed) then Exit(False);
        Any:= Any or AActed;
      end;
    end;
    AActed:= Any;
    Exit(True);
  end;
  if MatchStr(N.NodeType, ['block', 'statements', 'try', 'caseCase', 'exceptionHandler', 'exceptionElse']) then
  begin
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if not ReadsComeFirst(P, N.NamedChild(I), ACounter, AActed) then Exit(False);
    Exit(True);
  end;
  Reads:= nil;
  CollectReads(P, N, ACounter, Reads);
  Acts:= ActsOf(P, N);
  if (Reads <> nil) and AActed then Exit(False);
  { inside one statement the order of evaluation is the compiler's: a call that takes the element runs after the read }
  for var A: TTSNode in Acts do
    for var R: TTSNode in Reads do
      if not Holds(A, R) then Exit(False);
  AActed:= AActed or (Acts <> nil);
  Result:= True;
end;

{ The local AName is a list this routine created itself and nobody else knows: each mention is `X:= T.Create..`, a plain member, an
  index or FreeAndNil. }
function IsPrivateObject(var P: TProof; const ADef: TTSNode; const AName: string; const AMembers: array of string): Boolean;
var
  Hits: TArray<TTSNode>;
  Up  : TTSNode        ;
  Made: Boolean        ;
begin
  if (LocalKindOf(P, ADef, AName) <> lkVar) or not IsUnshared(P, ADef, AName) then Exit(False);
  Hits:= nil;
  Made:= False;
  CollectName(P, ADef, AName, Hits);
  for var H: TTSNode in Hits do
  begin
    if InWithBody(H) then Exit(False);
    Up:= H.Parent;
    if MatchStr(Up.NodeType, ['declVar', 'varDef']) then Continue;
    if (Up.NodeType = 'exprDot') and SameNode(Up.ChildByField('rhs'), H) then Continue;
    if (Up.NodeType = 'varAssignDef') then Up:= Up.Parent;
    if (Up.NodeType = 'assignment') and Holds(Up.ChildByField('lhs'), H) then
    begin
      if Up.ChildByField('rhs').NodeType = 'kNil' then Continue;
      { created without an argument, as exactly the declared class }
      if not TRegEx.IsMatch(P.Txt(Up.ChildByField('rhs')), '^[\w.]+(<.*>)?\.Create(\(\s*\))?$', AF_NAMED) then Exit(False);  // dl:ok regex-created-in-loop@b791 -- REVIEWED 2026-12-25 FIXPROOF28: a handful of passes for one planned fix, and TRegEx keeps the pattern beside its use
      Made:= True;
      Continue;
    end;
    if (Up.NodeType = 'exprDot') and MatchText(P.Txt(Up.ChildByField('rhs')), AMembers) then Continue;
    if (Up.NodeType = 'exprSubscript') and SameNode(Up.ChildByField('entity'), H) then Continue;
    if (Up.NodeType = 'exprArgs') and MatchText(P.Txt(Up.Parent.ChildByField('entity')), ['FreeAndNil', 'Assigned']) then Continue;
    if (Up.NodeType = 'foreach') then Continue;
    Exit(False);
  end;
  Result:= Made;
end;

{ the class every `X:= T.Create` of the local names, '' when they differ }
function CreatedClass(const P: TProof; const ADef: TTSNode; const AName: string): string;
var
  Hits: TArray<TTSNode>;
  Up  : TTSNode        ;
  One : string         ;
begin
  Result:= '';
  Hits:= nil;
  CollectName(P, ADef, AName, Hits);
  for var H: TTSNode in Hits do
  begin
    Up:= if H.Parent.NodeType = 'varAssignDef' then H.Parent.Parent else H.Parent;
    if (Up.NodeType <> 'assignment') or not Holds(Up.ChildByField('lhs'), H) or (Up.ChildByField('rhs').NodeType = 'kNil') then Continue;
    One:= NormType(Caught(P.Txt(Up.ChildByField('rhs')), '^(.*)\.Create\b'));
    if (One = '') or ((Result <> '') and (Result <> One)) then Exit('');
    Result:= One;
  end;
end;

{ the class of that name is the RTL's }
function IsRtlClass(const P: TProof; const AType: string): Boolean;
begin
  Result:= IsRtlName(P, TRegEx.Replace(TRegEx.Replace(AType, '<.*$', ''), '^.*\.', ''), [skClass, skInterface, skRecord, skTypeAlias, skClassRef]);
end;

function IsOneOfNodes(const N: TTSNode; const ANodes: TArray<TTSNode>): Boolean;
begin
  for var One: TTSNode in ANodes do
    if SameNode(One, N) then Exit(True);
  Result:= False;
end;

{ A `for I:= 0 to ..` over the array or list X: }
function ForInReadsTheSame(var P: TProof; const AFinding: TLintFinding): Boolean;  // dl:ok cyclomatic-complexity@4139, too-many-exit-points@35df -- REVIEWED 2026-12-25 FIXPROOF28: one short question after the other, each may refuse; split up they would need the same dozen variables; one guard clause per question, most with a reason of their own
var
  N, Body, Def, Bound, X: TTSNode;
  Counter, Ty, Elem, Root, Act: string;
  IsList, Quiet, Acted: Boolean;
  Reads, Hits         : TArray<TTSNode>;
  Kind                : TLocalKind;
  M                   : TMatch;
begin
  N:= NodeOfFinding(P, AFinding, 'for');
  if N.IsNull then Exit(P.Fail('no for loop starts here'));
  Body:= N.ChildByField('body');
  Def:= OwnerRoutine(N);
  if Def.IsNull or (Def.NodeType <> 'defProc') then Exit(P.Fail('the loop stands outside of a routine or in an anonymous method'));
  if InWithBody(N) or HasKind(Body, ['with', 'lambda', 'asm', 'goto', 'label']) then
    Exit(P.Fail('a with statement, an anonymous method, a label or assembler in or around the loop'));
  { the counter: a local of this routine, wide enough for every index, that no nested routine reads }
  X:= N.ChildByField('start').ChildByField('lhs');
  if X.NodeType = 'varAssignDef' then X:= ChildOf(X, 'identifier');
  Counter:= P.Txt(X);
  { several loops may each declare an inline counter of this name }
  if (LocalKindOf(P, Def, Counter) = lkNone) and (N.ChildByField('start').ChildByField('lhs').NodeType <> 'varAssignDef') then
    Exit(P.Fail(Format('the counter %s is not a local of this routine', [Counter])));
  if N.ChildByField('start').ChildByField('lhs').NodeType <> 'varAssignDef' then
  begin
    if not P.Name(X, Ty, False) or not MatchStr(BaseOf(P, Ty), INDEX_TYPES) then Exit(P.Fail(Format('the counter %s is too narrow for every index', [Counter])));
    if not IsUnshared(P, Def, Counter) then Exit(P.Fail(Format('a nested routine or a pointer can read the counter %s', [Counter])));
  end
  else if not ChildOf(N.ChildByField('start').ChildByField('lhs'), 'type').IsNull
    and not MatchStr(BaseOf(P, NormType(P.Txt(ChildOf(N.ChildByField('start').ChildByField('lhs'), 'type')))), INDEX_TYPES) then
    Exit(P.Fail(Format('the counter %s is too narrow for every index', [Counter])));
  { the bound: High(X), Length(X) - 1, X.Count - 1 }
  Bound:= N.ChildByField('end');
  if Bound.NodeType = 'exprBinary' then Bound:= Bound.ChildByField('lhs');
  IsList:= Bound.NodeType = 'exprDot';
  if IsList then X:= Bound.ChildByField('lhs')
  else
  begin
    if not P.RtlFunction(Bound.ChildByField('entity')) then Exit(P.Fail('High or Length is a routine of this project'));
    X:= Bound.ChildByField('args').NamedChild(0);
  end;
  if not P.Storage(X, Ty) then Exit(False);
  if IsList then
  begin
    M:= TRegEx.Match(Ty, RX_GENERIC_LIST);
    if M.Success then Elem:= M.Groups[1].Value
    else if MatchStr(Ty, ['tstringlist', 'tstrings', 'system.classes.tstringlist', 'system.classes.tstrings']) then Elem:= 'string'
    else Exit(P.Fail(Format('%s is no TList<T> and no TStringList, its Count and its items may run code', [P.Txt(X)])));
    if not IsRtlClass(P, Ty) then Exit(P.Fail(Format('the project declares a class with the name of the type of %s', [P.Txt(X)])));
  end
  else
  begin
    if not TRegEx.IsMatch(Ty, '^(system\.)?tarray<|^arrayof|^(packed)?array\[0\.\.[^,\]]+\]of') then
      Exit(P.Fail(Format('%s is not written as an array that starts at 0', [P.Txt(X)])));
    Elem:= ElementType(Ty, 1);
  end;
  if (Elem = '') or (P.UseOf(Elem) <> tuPlain) then
    Exit(P.Fail(Format('an item of %s is an interface, a Variant, a record with operators or of an unknown type: the loop variable keeps it longer', [P.Txt(X)])));
  { no other way to write the array or the list may stand in the body }
  Reads:= nil;
  CollectReads(P, Body, Counter, Reads);
  Hits:= nil;
  Root:= P.Txt(LeafOf(X));
  CollectName(P, Body, Root, Hits);
  if Length(Hits) <> Length(Reads) then Exit(P.Fail(Format('%s is named in the loop in another way than %0:s[%s]', [Root, Counter])));
  { reading an item of the list or array itself is no act }
  Hits:= nil;
  for var A: TTSNode in ActsOf(P, Body) do
    if not IsOneOfNodes(A, Reads) then Hits:= Hits + [A];
  Quiet:= Hits = nil;
  Act:= if Quiet then '' else Shown(P, Hits[0]);
  if Quiet and (X.NodeType = 'exprDot') then
  begin
    { `Obj.List`: a store to Obj in the body would change which list is meant }
    var Path: TTSNode:= X;
    while Path.NodeType = 'exprDot' do Path:= Path.ChildByField('lhs');
    Hits:= nil;
    CollectName(P, Body, P.Txt(Path), Hits);
    for var H: TTSNode in Hits do Quiet:= Quiet and not ((H.Parent.NodeType = 'assignment') and SameNode(H.Parent.ChildByField('lhs'), H));
    Quiet:= Quiet and (SameText(P.Txt(X.ChildByField('lhs')), P.Txt(Path)));
  end;
  if Quiet and (Elem <> 'string') then Exit(True);
  if Quiet and not IsList then Exit(True);
  if X.NodeType <> 'identifier' then Exit(P.Fail(Format('`%s` in the loop can change %s', [Act, P.Txt(X)])));
  Kind:= LocalKindOf(P, Def, Root);
  if IsList then
  begin
    if Quiet and not IsPrivateObject(P, Def, Root, LIST_MEMBERS) then
      Exit(P.Fail(Format('%s is not created here, a descendant of TStringList may run code of its own for each item', [Root])));
    if not IsPrivateObject(P, Def, Root, LIST_MEMBERS) then
      Exit(P.Fail(Format('%s is not a list this routine creates and keeps to itself: `%s` in the loop can change it', [Root, Act])));
    if (Elem = 'string') and not MatchStr(CreatedClass(P, Def, Root), ['tstringlist', 'system.classes.tstringlist']) then
      Exit(P.Fail(Format('%s is not created as a TStringList', [Root])));
    Exit((Elem = 'string') or (CreatedClass(P, Def, Root) = Ty) or P.Fail(Format('%s is not created as the class it is declared as', [Root])));
  end;
  { a const parameter is the caller's own variable, which called code may resize }
  if Kind not in [lkVar, lkValue] then Exit(P.Fail(Format('%s is no local variable of this routine: `%s` in the loop can change it', [Root, Act])));
  if not IsUnshared(P, Def, Root) then Exit(P.Fail(Format(SHARED, [Root])));
  if BaseOf(P, Elem) = 'record' then
    for var R: TTSNode in Reads do
      if R.Parent.NodeType = 'exprArgs' then Exit(P.Fail('a record of the array is passed on by reference, the loop variable is a copy'));
  Acted:= False;
  Result:= ReadsComeFirst(P, Body, Counter, Acted)
    or P.Fail(Format('code that can write the same array through another variable runs before the last %s[%s] of a pass', [Root, Counter]));
end;

{ ---- free-then-nil-to-freeandnil ---- }

{ Is the container class AType one whose destructor frees memory only: no item with code, no event? }
function IsPassiveContainer(var P: TProof; const AType: string): Boolean;
var
  M: TMatch;
begin
  if not IsRtlClass(P, AType) then Exit(False);
  if MatchStr(AType, ['tstringlist', 'tstringbuilder', 'tmemorystream']) then Exit(True);
  M:= TRegEx.Match(AType, '^t(?:list|queue|stack)<([\w.]+)>$');
  if M.Success then Exit(P.UseOf(M.Groups[1].Value) = tuPlain);
  M:= TRegEx.Match(AType, '^tdictionary<([\w.]+),([\w.]+)>$');
  Result:= M.Success and (P.UseOf(M.Groups[1].Value) = tuPlain) and (P.UseOf(M.Groups[2].Value) = tuPlain);
end;

{ Every mention of AName in the unit creates it as AType without an argument, uses a member that is no event and no ownership switch,
  or tests, indexes or frees it: the object is a plain AType with no handler. }
function UnitKeepsItPlain(const P: TProof; const AName, AType: string): Boolean;
var
  Hits : TArray<TTSNode>;
  E, Up: TTSNode        ;
begin
  if NamedInOtherBuild(P, AName) then Exit(False);
  Hits:= nil;
  CollectName(P, P.Root, AName, Hits);
  for var H: TTSNode in Hits do
  begin
    E:= H;
    Up:= H.Parent;
    if MatchStr(Up.NodeType, ['declField', 'declVar']) then Continue;
    if InWithBody(H) then Exit(False);
    if (Up.NodeType = 'exprDot') and SameNode(Up.ChildByField('rhs'), H) then
    begin
      E:= Up;
      Up:= Up.Parent;
    end;
    if (Up.NodeType = 'assignment') and SameNode(Up.ChildByField('lhs'), E) then
    begin
      if Up.ChildByField('rhs').NodeType = 'kNil' then Continue;
      if NormType(TRegEx.Replace(P.Txt(Up.ChildByField('rhs')), '\(\s*\)$', '')) = AType + '.create' then Continue;  // dl:ok regex-created-in-loop@19cd -- REVIEWED 2026-12-25 FIXPROOF28: a handful of passes for one planned fix, and TRegEx keeps the pattern beside its use
      Exit(False);
    end;
    if (Up.NodeType = 'exprDot') and SameNode(Up.ChildByField('lhs'), E) then
    begin
      if TRegEx.IsMatch(P.Txt(Up.ChildByField('rhs')), '^(On\w*|OwnsObjects|Create|Destroy)$', AF_NAMED) then Exit(False);  // dl:ok regex-created-in-loop@1392 -- REVIEWED 2026-12-25 FIXPROOF28: a handful of passes for one planned fix, and TRegEx keeps the pattern beside its use
      Continue;
    end;
    if (Up.NodeType = 'exprSubscript') and SameNode(Up.ChildByField('entity'), E) then Continue;
    if (Up.NodeType = 'exprArgs') and MatchText(P.Txt(Up.Parent.ChildByField('entity')), ['FreeAndNil', 'Assigned']) then Continue;
    if (Up.NodeType = 'exprBinary') and MatchStr(Up.ChildByField('operator').NodeType, ['kEq', 'kNeq']) then Continue;
    if Up.NodeType = 'foreach' then Continue;
    Exit(False);
  end;
  Result:= Hits <> nil;
end;

{ Does a helper of the project declare a Free? `X.Free` would call that one, FreeAndNil does not. }
function HelperHasFree(const P: TProof): Boolean;
var
  Lines: TArray<string>;
  Owner: TSymbol       ;
begin
  for var S: TSymbol in P.Store.FindSymbolsByNameOfKinds('Free', ROUTINE_KINDS) do
  begin
    Owner:= P.Store.GetSymbolById(S.ParentId);
    if (Owner.Id = 0) or not TFile.Exists(P.Store.GetFilePath(Owner.FileId)) then Exit(True);
    Lines:= TSourceFile.ReadAllLines(P.Store.GetFilePath(Owner.FileId));
    if (Owner.StartLine < 1) or (Owner.StartLine > Length(Lines)) or TRegEx.IsMatch(Lines[Owner.StartLine - 1], '\bhelper\b', AF_NAMED) then Exit(True);  // dl:ok regex-created-in-loop@e1df -- REVIEWED 2026-12-25 FIXPROOF28: a handful of passes for one planned fix, and TRegEx keeps the pattern beside its use
  end;
  Result:= False;
end;

{ `X.Free; X:= nil` as FreeAndNil(X), which sets X to nil before the destructor runs: }
function NobodySeesTheGap(var P: TProof; const AFinding: TLintFinding): Boolean;  // dl:ok too-many-exit-points@9c8a -- REVIEWED 2026-12-25 FIXPROOF28: one guard clause per question, most with a reason of their own
var
  N, X, Def, Up: TTSNode   ;
  Ty, Nm       : string    ;
  S            : TSymbol   ;
begin
  N:= NodeOfFinding(P, AFinding, 'exprDot');
  if N.IsNull then Exit(P.Fail('no call of Free starts here'));
  X:= N.ChildByField('lhs');
  Nm:= P.Txt(X);
  Def:= OwnerRoutine(N);
  if (X.NodeType <> 'identifier') or InWithBody(N) then Exit(P.Fail(Format('%s is not a plain variable', [Nm])));
  if ProjectHasRoutine(P, 'FreeAndNil') then Exit(P.Fail(if P.Store = nil then 'there is no index' else 'a used unit may declare a FreeAndNil of its own'));
  if not P.Storage(X, Ty) then Exit(False);
  if not MatchStr(BaseOf(P, Ty), ['class', 'tobject']) or MayHaveOwnFree(P, Ty) then
    Exit(P.Fail(Format('the class of %s is not known, or it has a Free of its own', [Nm])));
  if HelperHasFree(P) then Exit(P.Fail('a class helper of the project has a Free'));
  if (not Def.IsNull) and (LocalKindOf(P, Def, Nm) in [lkVar, lkValue]) then
  begin
    if not IsUnshared(P, Def, Nm) then Exit(P.Fail(Format(SHARED, [Nm])));
    { a destructor that raises leaves X set before the fix, nil after it }
    Up:= N;
    while not SameNode(Up.Parent, Def) do
    begin
      if Up.Parent.NodeType = 'try' then
        for var I: Integer:= 0 to Up.Parent.NamedChildCount - 1 do
          if (Up.Parent.NamedChild(I).StartByte > N.EndByte) and Mentions(P, Up.Parent.NamedChild(I), Nm) then
            Exit(P.Fail(Format('the except or finally part around it reads %s after a destructor that raises', [Nm])));
      if (Up.Parent.NodeType = 'try') and not ChildOf(Up.Parent, 'kExcept').IsNull then
        Exit(P.Fail(Format('an except part around it goes on after a destructor that raises, with %s set', [Nm])));
      Up:= Up.Parent;
    end;
    Exit(True);
  end;
  if not P.Symbol(X, S) then Exit(P.Fail(Format(NOT_LOCAL, [Nm])));
  if not ((S.Kind = skField) and EndsText('private', S.Modifiers) or (S.Kind = skVarDecl) and SameText(S.Section, 'implementation')) then
    Exit(P.Fail(Format('%s can be read by other units, and by the destructor, before it is nil', [Nm])));
  if not IsPassiveContainer(P, Ty) then
    Exit(P.Fail(Format('the destructor of %s may run code that reads the variable', [Nm])));
  Result:= UnitKeepsItPlain(P, Nm, Ty)
    or P.Fail(Format('%s is handed on, gets an event handler or is not created here as a plain %s', [Nm, Ty]));
end;

{ ---- statements that cannot leave: begin-end pairs, locks, Free ---- }

{ Can storing AValue in a variable of the type AType not raise: the same type, or a literal the compiler checked? }
function StoreCannotRaise(var P: TProof; const AType: string; const AValue: TTSNode): Boolean;  // dl:ok too-many-exit-points@1422 -- REVIEWED 2026-12-25 FIXPROOF28: one guard clause per question, most with a reason of their own
var
  Base, Ty: string ;
  V       : TTSNode;
begin
  Base:= BaseOf(P, AType);
  V:= Inner(AValue);
  if V.IsNull or (Base = '') then Exit(False);
  if V.NodeType = 'literalString' then Exit(MatchStr(Base, STRING_BASES));
  if V.NodeType = 'literalNumber' then Exit(MatchStr(Base, SCALAR_BASES));
  if MatchStr(V.NodeType, ['kTrue', 'kFalse']) then Exit(Base = 'boolean');
  if V.NodeType = 'kNil' then Exit(MatchStr(Base, ['class', 'tobject', 'pointer', 'classref']));
  if MatchStr(V.NodeType, ['exprBinary', 'exprUnary']) then Exit((Base = 'boolean') and IsBoolean(P, V));
  Result:= ValueType(P, V, Ty) and (Ty = AType);
end;

{ The statement N runs to its end and goes on behind it: no call, no exit, nothing that raises. AFields: the object is known not to be
  nil, so its fields can be used. }
function RunsThrough(var P: TProof; const N: TTSNode; AFields: Boolean): Boolean;  // dl:ok too-many-exit-points@3c9a -- REVIEWED 2026-12-25 FIXPROOF28: one guard clause per question, most with a reason of their own
var
  Ty: string;

  function FieldFree(const E: TTSNode): Boolean;
  var
    S: TSymbol;
    L: TLocalKind;
  begin
    if E.NodeType = 'identifier' then
    begin
      L:= LocalKindOf(P, OwnerRoutine(E), P.Txt(E));
      if L <> lkNone then Exit(L <> lkByRef);
      Exit(SameText(P.Txt(E), 'Result') or (P.Symbol(E, S) and (S.Kind <> skField)));
    end;
    for var I: Integer:= 0 to E.NamedChildCount - 1 do
      if not FieldFree(E.NamedChild(I)) then Exit(False);
    Result:= True;
  end;

  { each name under E is a plain value whose comparison cannot raise: no Variant, and no float, which raises for NaN on Win32; and no
    variable is negated, which can overflow }
  function Compares(const E: TTSNode): Boolean;
  var
    S : TSymbol;
    Of1: string ;
  begin
    if (E.NodeType = 'exprUnary') and (E.ChildByField('operator').NodeType = 'kSub') then Exit(E.ChildByField('operand').NodeType = 'literalNumber');
    if MatchStr(E.NodeType, ['identifier', 'exprDot']) then
    begin
      if P.Symbol(LeafOf(E), S) and (S.Kind in [skConstDecl, skEnumValue]) then Exit(True);
      Exit(P.Storage(E, Of1, True) and (P.UseOf(Of1) = tuPlain) and not MatchStr(BaseOf(P, Of1), FLOATS));
    end;
    if E.NodeType = 'literalNumber' then Exit(TRegEx.IsMatch(P.Txt(E), '^[\$%]?[0-9A-F_]+$', AF_NAMED));
    for var I: Integer:= 0 to E.NamedChildCount - 1 do
      if not Compares(E.NamedChild(I)) then Exit(False);
    Result:= True;
  end;

  function Safe(const E: TTSNode): Boolean;
  begin
    if MatchStr(Inner(E).NodeType, ['exprBinary', 'exprUnary']) and not Compares(E) then
      Exit(P.Fail(Format('`%s` may raise', [P.Txt(E)])));
    Result:= (P.Expr(E) and not CanRaise(P, E) and (AFields or FieldFree(E))) or P.Fail(Format('`%s` may raise', [P.Txt(E)]));
  end;

begin
  if N.NodeType = 'comment' then Exit(True);
  if N.NodeType = 'assignment' then
  begin
    if N.ChildByField('lhs').NodeType = 'varAssignDef' then Exit(P.Fail('an inline variable would be declared inside the try'));
    if N.ChildByField('operator').NodeType <> 'kAssign' then Exit(P.Fail(Format('`%s` may raise', [P.Txt(N)])));
    if not P.Storage(N.ChildByField('lhs'), Ty) or not Safe(N.ChildByField('lhs')) or not Safe(N.ChildByField('rhs')) then Exit(False);
    Exit(((P.UseOf(Ty) = tuPlain) and StoreCannotRaise(P, Ty, N.ChildByField('rhs'))) or P.Fail(Format('`%s` may raise', [P.Txt(N)])));
  end;
  if MatchStr(N.NodeType, ['block', 'statements']) then
  begin
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if not MatchStr(N.NamedChild(I).NodeType, ['kBegin', 'kEnd']) and not RunsThrough(P, N.NamedChild(I), AFields) then Exit(False);
    Exit(True);
  end;
  if MatchStr(N.NodeType, ['if', 'ifElse']) then
  begin
    if not IsBoolean(P, N.ChildByField('condition')) or not Safe(N.ChildByField('condition')) then Exit(P.Fail('a condition may raise'));
    if not RunsThrough(P, N.ChildByField('then'), AFields) then Exit(False);
    Exit((N.NodeType = 'if') or RunsThrough(P, N.ChildByField('else'), AFields));
  end;
  Result:= P.Fail(Format('`%s` may raise or leave', [Shown(P, N)]));
end;

{ the statement that starts on line ALine, and its index among the statements of its list }
function StatementsFrom(const P: TProof; const AFinding: TLintFinding; out AAt: Integer): TArray<TTSNode>;
var
  Hit, List: TTSNode;

  procedure Find(const N: TTSNode);
  begin
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
    begin
      var C: TTSNode:= N.NamedChild(I);
      if (Integer(C.EndPoint.Row) + 1 < AFinding.StartLine) or (Integer(C.StartPoint.Row) + 1 > AFinding.StartLine) then Continue;
      if (Integer(C.StartPoint.Row) + 1 = AFinding.StartLine) and MatchStr(N.NodeType, ['block', 'statements']) and Hit.IsNull
        and not MatchStr(C.NodeType, ['comment', 'kBegin', 'kEnd']) then
      begin
        Hit:= C;
        List:= N;
      end;
      Find(C);
    end;
  end;

begin
  Result:= nil;
  AAt:= -1;
  Hit:= Default(TTSNode);
  List:= Default(TTSNode);
  Find(P.Root);
  if Hit.IsNull then Exit;
  for var I: Integer:= 0 to List.NamedChildCount - 1 do
    if not MatchStr(List.NamedChild(I).NodeType, ['comment', 'kBegin', 'kEnd']) then
    begin
      if SameNode(List.NamedChild(I), Hit) then AAt:= Length(Result);
      Result:= Result + [List.NamedChild(I)];
    end;
end;

{ Does the opening statement name a field of the object? It would have failed on nil. }
function OpensThroughField(const P: TProof; const N: TTSNode): Boolean;
var
  S: TSymbol;
begin
  if (N.NodeType = 'identifier') and P.Symbol(N, S) and (S.Kind = skField) then Exit(True);
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if OpensThroughField(P, N.NamedChild(I)) then Exit(True);
  Result:= False;
end;

{ a statement in lower case without blanks, a `;` or an empty argument list }
function PlainStatement(const AText: string): string;
begin
  Result:= TRegEx.Replace(LowerCase(TRegEx.Replace(AText, '\s+', '')), '(\(\))?;*$', '');
end;

{ the statement that releases what `X.Enter`, `X.Acquire`, `TMonitor.Enter(X)` or `EnterCriticalSection(X)` took }
function ReleaseOf(const AText: string): string;
var
  M: TMatch;
begin
  M:= TRegEx.Match(PlainStatement(AText), '^(?:([\w.]+)\.(enter|acquire)|(tmonitor\.enter|entercriticalsection)\(([\w.]+)\))$');
  if not M.Success then Exit('');
  if M.Groups[1].Value <> '' then Exit(M.Groups[1].Value + (if M.Groups[2].Value = 'enter' then '.leave' else '.release'));
  Result:= (if M.Groups[3].Value = 'tmonitor.enter' then 'tmonitor.exit(' else 'leavecriticalsection(') + M.Groups[4].Value + ')';
end;

{ Nothing between the opening call at the finding and its closing call can raise or leave, so a try..finally around it is never felt }
function PairCannotBreak(var P: TProof; const AFinding: TLintFinding): Boolean;
var
  List       : TArray<TTSNode>;
  At, Closing: Integer        ;
  Release    : string         ;
begin
  List:= StatementsFrom(P, AFinding, At);
  if At < 0 then Exit(P.Fail('no statement starts here'));
  Closing:= StrToIntDef(AFinding.SymbolName, -1);
  Release:= if SameText(AFinding.RuleId, RULE_LOCK) then ReleaseOf(P.Txt(List[At])) else '';
  if (Release = '') and (Closing <= AFinding.StartLine) then Exit(P.Fail('no closing call is known'));
  var Fields: Boolean:= OpensThroughField(P, List[At]);
  for var I: Integer:= At + 1 to High(List) do
  begin
    { the closing call the fix moves: the release of the same lock, or the line the rule names }
    if (Release <> '') and (PlainStatement(P.Txt(List[I])) = Release) then Exit(True);
    if (Release = '') and (Integer(List[I].StartPoint.Row) + 1 = Closing) then Exit(True);
    if not RunsThrough(P, List[I], Fields) then Exit(False);
  end;
  Result:= P.Fail('no closing call follows in the same block');
end;

{ `X:= T.Create; S; X.Free`: S cannot raise or leave }
function FreeIsAlwaysReached(var P: TProof; const AFinding: TLintFinding): Boolean;
var
  List: TArray<TTSNode>;
  At  : Integer        ;
  Nm  : string         ;
begin
  List:= StatementsFrom(P, AFinding, At);
  if At < 0 then Exit(P.Fail('no statement starts here'));
  Nm:= NormType(Caught(P.Txt(List[At]), '^(?:FreeAndNil\s*\(\s*)?([\w.]+?)(?:\.(?:Free|DisposeOf))?\s*\)?\s*;?$'));
  for var I: Integer:= At - 1 downto 0 do
  begin
    if (Nm <> '') and (List[I].NodeType = 'assignment') and (NormType(P.Txt(List[I].ChildByField('lhs'))) = Nm) then
      Exit(ContainsText(P.Txt(List[I].ChildByField('rhs')), '.Create') or P.Fail(Format('%s is not created here', [Nm])));
    if not RunsThrough(P, List[I], False) then Exit(False);
  end;
  Result:= P.Fail('the object is not created in the same block');
end;

{ ---- create-inside-try ---- }

{ `try X:= T.Create(..); .. finally X.Free end` with the first statement moved above the try: }
function CreateMayMove(var P: TProof; const AFinding: TLintFinding): Boolean;  // dl:ok too-many-exit-points@28be -- REVIEWED 2026-12-25 FIXPROOF28: one guard clause per question, most with a reason of their own
var
  A, Def      : TTSNode;
  Nm, Ty, Made: string ;
begin
  A:= NodeOfFinding(P, AFinding, 'assignment');
  if A.IsNull then Exit(P.Fail('no assignment starts here'));
  Nm:= P.Txt(A.ChildByField('lhs'));
  Def:= OwnerRoutine(A);
  if (A.ChildByField('lhs').NodeType <> 'identifier') or (LocalKindOf(P, Def, Nm) <> lkVar) then Exit(P.Fail(Format(NOT_LOCAL, [Nm])));
  if not IsUnshared(P, Def, Nm) then Exit(P.Fail(Format(SHARED, [Nm])));
  if not P.Storage(A.ChildByField('lhs'), Ty) then Exit(False);
  if (BaseOf(P, Ty) <> 'class') or MayHaveOwnFree(P, Ty) then
    Exit(P.Fail(Format('the class of %s is not known, or it has a Free of its own', [Nm])));
  if Mentions(P, A.ChildByField('rhs'), Nm) then Exit(P.Fail(Format('the constructor call reads %s', [Nm])));
  { a class of the RTL without an argument: its constructor cannot raise }
  Made:= NormType(TRegEx.Replace(P.Txt(A.ChildByField('rhs')), '\(\s*\)$', ''));
  Result:= ((Made = Ty + '.create') and IsPassiveContainer(P, Ty)) or P.Fail(Format('a constructor that raises frees whatever %s held before', [Nm]));
end;

{ ---- bare-except ---- }

{ `X:= TStringList.Create` with X a list only this routine knows, of the class of the RTL }
function OwnClassStore(var P: TProof; const N, ADef: TTSNode): Boolean;
var
  Nm: string;
begin
  Nm:= P.Txt(N.ChildByField('lhs'));
  Result:= IsPrivateObject(P, ADef, Nm, OWN_LIST_CALLS) and IsRtlClass(P, CreatedClass(P, ADef, Nm));
end;
{ Can N raise nothing but Exception and its descendants? Only plain code, conversions of the RTL and `raise Exception.Create`. }
function RaisesExceptionsOnly(var P: TProof; const N: TTSNode; const ADef: TTSNode): Boolean;  // dl:ok cyclomatic-complexity@ebaa, too-many-exit-points@38e6 -- REVIEWED 2026-12-25 FIXPROOF28: one short question after the other, each may refuse; split up they would need the same dozen variables; one guard clause per question, most with a reason of their own
var
  Kind, Nm, Ty: string ;
  E           : TTSNode;

  function No: Boolean;
  begin
    Result:= P.Fail(Format('`%s` may run code that raises an object which is no Exception', [Shown(P, N)]));
  end;

  { a call of a method of a TStringList or TMemoryStream only this routine knows }
  function OwnListCall(const AEntity: TTSNode): Boolean;
  begin
    if AEntity.IsNull or (AEntity.NodeType <> 'exprDot') or (AEntity.ChildByField('lhs').NodeType <> 'identifier') then Exit(False);
    var Obj: string:= P.Txt(AEntity.ChildByField('lhs'));
    Result:= IsPrivateObject(P, ADef, Obj, OWN_LIST_CALLS)
      and MatchStr(CreatedClass(P, ADef, Obj), ['tstringlist', 'tmemorystream']) and IsRtlClass(P, CreatedClass(P, ADef, Obj));
  end;

begin
  if N.IsNull then Exit(True);
  Kind:= N.NodeType;
  if MatchStr(Kind, ['literalNumber', 'literalString', 'literalChar', 'comment', 'type']) or ((Length(Kind) > 1) and (Kind[1] = 'k') and CharInSet(Kind[2], ['A'..'Z'])) then
    Exit((Kind <> 'kAs') or No);
  if MatchStr(Kind, ['identifier', 'exprDot', 'exprSubscript']) then
  begin
    if (Kind = 'identifier') and MatchText(P.Txt(N), NO_ACT_WORDS) then Exit(True);
    if (Kind = 'exprDot') and OwnListCall(N) then Exit(True);
    var Why: string:= P.Why;
    if P.Storage(N, Ty, True) and (P.UseOf(Ty) = tuPlain) then Exit(True);
    P.Why:= Why;
    Exit(No);
  end;
  if Kind = 'exprCall' then
  begin
    E:= N.ChildByField('entity');
    Nm:= P.Txt(E);
    if not (P.RtlFunction(E) or OwnListCall(E)  // dl:ok boolean-expression-complexity@9db0 -- REVIEWED 2026-12-25 FIXPROOF28: the list of what is harmless, one alternative per line
      or (((E.NodeType = 'identifier') and MatchText(Nm, RTL_CONVERSIONS) or MatchText(Nm, ['Exit', 'Inc', 'Dec'])) and not ProjectHasRoutine(P, Nm))) then Exit(No);
    Exit(RaisesExceptionsOnly(P, N.ChildByField('args'), ADef));
  end;
  if Kind = 'raise' then
    Exit(TRegEx.IsMatch(P.Txt(N), '^raise\s+(Exception|EAbort|EConvertError|EArgumentException|EInvalidOp)\.Create\(''[^'']*''\)\s*;?$', AF_NAMED) or No);
  if (Kind = 'assignment') and (N.ChildByField('lhs').NodeType = 'identifier') and (LocalKindOf(P, ADef, P.Txt(N.ChildByField('lhs'))) = lkVar)
    and MatchStr(NormType(TRegEx.Replace(P.Txt(N.ChildByField('rhs')), '\(\s*\)$', '')), ['tstringlist.create', 'tmemorystream.create'])
    and OwnClassStore(P, N, ADef) then Exit(True);
  if not MatchStr(Kind, ['statement', 'statements', 'block', 'assignment', 'if', 'ifElse', 'while', 'repeat', 'for', 'case', 'caseCase', 'caseLabel', 'range',
    'exprBinary', 'exprUnary', 'exprParens', 'exprBrackets', 'exprArgs', 'exprIf', 'try', 'varAssignDef', 'varDef', 'exceptionElse']) then Exit(No);
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
  begin
    if MatchStr(Kind, ['varAssignDef', 'varDef']) and (N.NamedChild(I).NodeType = 'identifier') then
    begin
      if P.Storage(N.NamedChild(I), Ty) and (Ty <> '') and (P.UseOf(Ty) <> tuPlain) then Exit(No);
      Continue;
    end;
    if not RaisesExceptionsOnly(P, N.NamedChild(I), ADef) then Exit(False);
  end;
  Result:= True;
end;

{ `except S end` as `except on E: Exception do S end`: }
function HandlerCatchesTheSame(var P: TProof; const AFinding: TLintFinding): Boolean;
var
  K, T, Def: TTSNode;
begin
  K:= NodeOfFinding(P, AFinding, 'kExcept');
  if K.IsNull then Exit(P.Fail('no except starts here'));
  T:= K.Parent;
  Def:= OwnerRoutine(T);
  if Def.IsNull or (Def.NodeType <> 'defProc') then Exit(P.Fail('the try stands outside of a routine or in an anonymous method'));
  if not IsRtlName(P, 'Exception', [skClass, skTypeAlias]) then
    Exit(P.Fail('there is no index, or a used unit declares an Exception of its own'));
  if InWithBody(T) or P.Txt(T).Contains('''''''') then Exit(P.Fail('it stands in a with statement or holds a multi-line text'));
  for var I: Integer:= 0 to T.NamedChildCount - 1 do
    if (T.NamedChild(I).StartByte < K.StartByte) and not RaisesExceptionsOnly(P, T.NamedChild(I), Def) then Exit(False);
  Result:= True;
end;

{ ---- discarded-effect-free-result ---- }

{ Does each assignment under N store in a local variable, a value parameter or Result, as a whole? Then N leaves nothing behind when it
  also calls nothing. This does not ask the purity fact of the index, which is only what made the rule look here. }
function StoresLocallyOnly(const P: TProof; const N, ADef: TTSNode): Boolean;
var
  L: TTSNode;
begin
  if N.NodeType = 'assignment' then
  begin
    L:= N.ChildByField('lhs');
    if (L.NodeType <> 'identifier') or not (SameText(P.Txt(L), 'Result') or (LocalKindOf(P, ADef, P.Txt(L)) in [lkVar, lkValue])) then Exit(False);
  end;
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if not StoresLocallyOnly(P, N.NamedChild(I), ADef) then Exit(False);
  Result:= True;
end;

function CallCannotRaise(var P: TProof; const AFinding: TLintFinding): Boolean;  // dl:ok cyclomatic-complexity@2fbe, too-many-exit-points@93b0 -- REVIEWED 2026-12-25 FIXPROOF28: one short question after the other, each may refuse; split up they would need the same dozen variables; one guard clause per question, most with a reason of their own
var
  List  : TArray<TTSNode>;
  At    : Integer        ;
  C, E  : TTSNode        ;
  Args  : TTSNode        ;
  S     : TSymbol        ;
  Q     : TProof         ;
  Params: TArray<TParamInfo>;
  Body  : TTSNode        ;

  procedure Find(const N: TTSNode);
  begin
    if (N.NodeType = 'defProc') and (Integer(N.StartPoint.Row) + 1 = S.ImplStartLine) then Body:= N;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if Body.IsNull and (Integer(N.NamedChild(I).EndPoint.Row) + 1 >= S.ImplStartLine) then Find(N.NamedChild(I));
  end;

begin
  List:= StatementsFrom(P, AFinding, At);
  if (At < 0) or (List[At].NodeType <> 'statement') then Exit(P.Fail('no call starts here'));
  C:= List[At].NamedChild(0);
  E:= if C.NodeType = 'exprCall' then C.ChildByField('entity') else C;
  if not P.Symbol(LeafOf(E), S) or (S.ImplStartLine <= 0) or S.IsVirtual then Exit(P.Fail('the called routine is not one known body'));
  Params:= ParamsOf(S.Signature);
  Args:= if C.NodeType = 'exprCall' then C.ChildByField('args') else Default(TTSNode);
  var Given: Integer:= if Args.IsNull then 0 else Args.NamedChildCount;
  if Given <> Length(Params) then Exit(P.Fail('not every parameter is given'));
  for var I: Integer:= 0 to Given - 1 do
  begin
    if (P.UseOf(Params[I].Ty) <> tuPlain) or not P.Expr(Args.NamedChild(I)) or CanRaise(P, Args.NamedChild(I))
      or not StoreCannotRaise(P, Params[I].Ty, Args.NamedChild(I)) then Exit(P.Fail(Format('passing `%s` may raise', [P.Txt(Args.NamedChild(I))])));
  end;
  if (E.NodeType = 'exprDot') and not P.Qualifier(E.ChildByField('lhs')) and not SameText(P.Txt(E.ChildByField('lhs')), 'Self') then
    Exit(P.Fail(Format('%s may be nil or a wrong object', [P.Txt(E.ChildByField('lhs'))])));
  if not Q.Open(P.Store.GetFilePath(S.FileId)) then Exit(P.Fail('the called routine cannot be read'));
  Body:= Default(TTSNode);
  Find(Q.Root);
  if Body.IsNull or HasKind(Body, ['asm', 'lambda', 'varDef', 'varAssignDef']) then Exit(P.Fail('the called routine is not plain code'));
  if IsConditional(Q, Body) or NamedInOtherBuild(Q, S.Name) then Exit(P.Fail('another build compiles another body of the called routine'));
  for var I: Integer:= 0 to Body.NamedChildCount - 1 do
  begin
    C:= Body.NamedChild(I);
    if C.NodeType = 'defProc' then Exit(P.Fail('the called routine has a nested routine'));
    if C.NodeType = 'declVars' then
      for var J: Integer:= 0 to C.NamedChildCount - 1 do
        if (C.NamedChild(J).NodeType = 'declVar') and (Q.UseOf(NormType(Q.Txt(ChildOf(C.NamedChild(J), 'type')))) <> tuPlain) then
          Exit(P.Fail('a local of the called routine may run code'));
    if (C.NodeType = 'block') and not RunsThrough(Q, C, False) then Exit(P.Fail(Format('in the called routine %s', [Q.Why])));
    if (C.NodeType = 'block') and not StoresLocallyOnly(Q, C, Body) then Exit(P.Fail('the called routine stores a value that stays'));
  end;
  Result:= True;
end;

{ ---- missing-const-param, method-could-be-static ---- }

{ Can only this unit name the routine: a private method, or a routine the interface section does not declare? }
function IsUnitPrivate(const P: TProof; const ADef: TTSNode): Boolean;
var
  S: TSymbol;
begin
  if (P.Store = nil) or (P.FileId = 0) then Exit(False);
  for S in P.Store.FindSymbolsByFile(P.Path) do
    if (S.Kind in ROUTINE_KINDS) and (S.ImplStartLine = Integer(ADef.StartPoint.Row) + 1) then
    begin
      if ADef.Parent.NodeType = 'defProc' then Exit(True);
      if P.Txt(ADef.ChildByField('header').ChildByField('name')).Contains('.') then Exit(EndsText('private', S.Modifiers) and (S.Directives = ''));
      Exit((not SameText(S.Section, 'interface')) and (S.Directives = ''));
    end;
  Result:= False;
end;

{ Each mention of the routine AName in the unit declares it or calls it; ASelfOnly: it is called without an object or through Self }
function IsOnlyCalled(const P: TProof; const AName: string; ASelfOnly: Boolean): Boolean;
var
  Hits: TArray<TTSNode>;
  E   : TTSNode        ;
begin
  if NamedInOtherBuild(P, AName) then Exit(False);
  Hits:= nil;
  CollectName(P, P.Root, AName, Hits);
  for var H: TTSNode in Hits do
  begin
    E:= H;
    if MatchStr(E.Parent.NodeType, ['declProc', 'genericDot']) then Continue;
    if (E.Parent.NodeType = 'exprDot') and SameNode(E.Parent.ChildByField('rhs'), E) then
    begin
      if ASelfOnly and not SameText(P.Txt(E.Parent.ChildByField('lhs')), 'Self') then Exit(False);
      E:= E.Parent;
    end;
    if (E.Parent.NodeType = 'exprCall') and SameNode(E.Parent.ChildByField('entity'), E) then Continue;
    if ASelfOnly and (E.Parent.NodeType = 'statement') and not InWithBody(E) then Continue;   { a call without arguments }
    Exit(False);
  end;
  Result:= True;
end;

{ `A: string` as `const A: string`: the caller's variable cannot change while the routine runs }
function ArgumentStaysUnchanged(var P: TProof; const AFinding: TLintFinding): Boolean;  // dl:ok too-many-exit-points@8d58 -- REVIEWED 2026-12-25 FIXPROOF28: one guard clause per question, most with a reason of their own
var
  X, Def, Body: TTSNode;
  Ty, Base, Nm: string ;
  Hits        : TArray<TTSNode>;

  { the stores of the routine reach no variable the argument can be }
  function StoresMiss(const N: TTSNode): Boolean;
  var
    L : TTSNode;
    LT: string ;
  begin
    if N.NodeType = 'assignment' then
    begin
      L:= N.ChildByField('lhs');
      if (L.NodeType <> 'varAssignDef') and not ((L.NodeType = 'identifier') and (LocalKindOf(P, Def, P.Txt(L)) in [lkVar, lkValue]))  // dl:ok boolean-expression-complexity@a004 -- REVIEWED 2026-12-25 FIXPROOF28: the list of what is harmless, one alternative per line
        and (not P.Storage(L, LT) or not MatchStr(BaseOf(P, LT), SCALAR_BASES) or (MatchStr(Base, ['record', 'array']) and not SameText(P.Txt(L), 'Result'))) then
        Exit(P.Fail(Format('`%s` can be the variable the caller passed', [P.Txt(L)])));
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if not StoresMiss(N.NamedChild(I)) then Exit(False);
    Result:= True;
  end;

  { is H, or a part of it, assigned, counted or the variable of a loop? }
  function IsWritten(const H: TTSNode): Boolean;
  var
    N: TTSNode;
  begin
    N:= H;
    while MatchStr(N.Parent.NodeType, ['exprDot', 'exprSubscript', 'exprUnary']) do N:= N.Parent;
    if N.Parent.NodeType = 'assignment' then Exit(SameNode(N.Parent.ChildByField('lhs'), N));
    Result:= (N.Parent.NodeType = 'exprArgs') and (N.Parent.Parent.NodeType = 'exprCall')
      and MatchText(P.Txt(N.Parent.Parent.ChildByField('entity')), ['Inc', 'Dec', 'Insert', 'Delete', 'SetLength', 'Include', 'Exclude', 'Val', 'Str']);
  end;

begin
  X:= NodeOfFinding(P, AFinding, 'identifier');
  if X.IsNull then Exit(P.Fail('no parameter starts here'));
  Nm:= P.Txt(X);
  Def:= X;
  while (not Def.IsNull) and (Def.NodeType <> 'defProc') do Def:= Def.Parent;
  if Def.IsNull then Exit(P.Fail('the body of the routine is not in this unit'));
  if not IsUnitPrivate(P, Def) then Exit(P.Fail('another unit can call the routine, or assign it to a variable of its type'));
  if not IsOnlyCalled(P, P.Txt(LeafName(Def)), False) then Exit(P.Fail('the routine is used as a value, whose type names the parameter without const'));
  Ty:= NormType(P.Txt(ChildOf(X.Parent, 'type')));
  Base:= BaseOf(P, Ty);
  if not (MatchStr(Base, STRING_BASES) or MatchStr(Base, SCALAR_BASES) or MatchStr(Base, ['record', 'array', 'set'])) or (P.UseOf(Ty) <> tuPlain) then
    Exit(P.Fail(Format('the type of %s is an interface, a Variant or not known: const changes when it is released', [Nm])));
  Body:= Def.ChildByField('body');
  if Body.IsNull or HasKind(Def, ['asm', 'lambda', 'with', 'kAbsolute', 'inherited']) then Exit(P.Fail('the body holds assembler, an anonymous method, with or absolute'));
  for var I: Integer:= 0 to Def.NamedChildCount - 1 do
    if Def.NamedChild(I).NodeType = 'defProc' then Exit(P.Fail('the routine has a nested routine'));
  Hits:= nil;
  CollectName(P, Body, Nm, Hits);
  for var H: TTSNode in Hits do
  begin
    if (H.Parent.NodeType = 'exprUnary') and (H.Parent.ChildByField('operator').NodeType = 'kAt') then Exit(P.Fail(Format('the address of %s is taken', [Nm])));
    if IsWritten(H) then Exit(P.Fail(Format('the routine writes %s', [Nm])));
  end;
  if MatchStr(Base, SCALAR_BASES) then Exit(True);                 { passed by value with and without const }
  if not StoresMiss(Body) then Exit(False);
  for var A: TTSNode in ActsOf(P, Body) do
    if A.NodeType <> 'assignment' then
      Exit(P.Fail(Format('`%s` can change the variable the caller passed', [Shown(P, A)])));
  Result:= True;
end;

{ Is every bare name in the body N something else than a member of the object: a local, a name of a unit, a plain RTL routine? A name
  the index cannot bind may be a member of an ancestor it does not know. }
function NamesNoMember(var P: TProof; const N, ADef: TTSNode): Boolean;  // dl:ok too-many-exit-points@4596 -- REVIEWED 2026-12-25 FIXPROOF28: one guard clause per question, most with a reason of their own
var
  S : TSymbol;
  Up: TTSNode;
begin
  if N.NodeType = 'identifier' then
  begin
    Up:= N.Parent;
    if MatchText(P.Txt(N), NO_ACT_WORDS) and not SameText(P.Txt(N), 'Self') then Exit(True);
    if (Up.NodeType = 'exprDot') and SameNode(Up.ChildByField('rhs'), N) then Exit(True);
    if MatchStr(Up.NodeType, ['varDef', 'varAssignDef']) or (LocalKindOf(P, ADef, P.Txt(N)) <> lkNone) or DeclaredAround(P, N) then Exit(True);
    if P.Symbol(N, S) then
      Exit((S.Kind in [skUnit, skClass, skRecord, skInterface, skEnum, skEnumValue, skTypeAlias, skClassRef]) or
        (P.Store.GetSymbolById(S.ParentId).Kind in [skUnit, skProgram]) or P.Fail(Format('it uses %s of its object', [P.Txt(N)])));
    if RoutineOf(P, N, S) and (S.Kind in [skFunction, skProcedure]) then Exit(True);
    Exit((MatchText(P.Txt(N), RTL_CONVERSIONS) or MatchText(P.Txt(N), BY_REF_KEEPS_NOTHING) or MatchText(P.Txt(N), PLAIN_NAMES))
      or P.Fail(Format('%s is in no index, it may be a member of an ancestor', [P.Txt(N)])));
  end;
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if not NamesNoMember(P, N.NamedChild(I), ADef) then Exit(False);
  Result:= True;
end;

{ a method that reads nothing of its object, as a static class method }
function ObjectIsNeverNeeded(var P: TProof; const AFinding: TLintFinding): Boolean;  // dl:ok too-many-exit-points@470c -- REVIEWED 2026-12-25 FIXPROOF28: one guard clause per question, most with a reason of their own
var
  Def: TTSNode;

  procedure Find(const N: TTSNode);
  begin
    if (N.NodeType = 'defProc') and (Integer(N.StartPoint.Row) + 1 <= AFinding.StartLine) and (AFinding.StartLine <= Integer(N.EndPoint.Row) + 1) then Def:= N;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do Find(N.NamedChild(I));
  end;

begin
  Def:= Default(TTSNode);
  Find(P.Root);
  if Def.IsNull then Exit(P.Fail('the body of the method is not in this unit'));
  if IsConditional(P, Def) then Exit(P.Fail('the body holds conditional compilation or an include'));
  if not IsUnitPrivate(P, Def) then Exit(P.Fail('another unit, a descendant or RTTI can reach the method'));
  if HasKind(Def, ['asm', 'inherited']) then Exit(P.Fail('the body holds assembler or an inherited call'));
  if TRegEx.IsMatch(P.Txt(P.Root), '\{\$(RTTI|M\+|TYPEINFO\s+ON)', AF_NAMED) then Exit(P.Fail('the unit asks for RTTI of its private methods'));
  if InWithBody(Def) or HasKind(Def, ['with']) then Exit(P.Fail('the body holds a with statement'));
  if not NamesNoMember(P, Def.ChildByField('body'), Def) then Exit(False);
  Result:= IsOnlyCalled(P, P.Txt(LeafName(Def)), True)
    or P.Fail('the method is used as a value, or called through an object, whose expression would no longer be needed');
end;

{ ---- entries ---- }

{ the outermost routine whose body or header holds line ALine, else the declaration that starts there }
function OuterRoutine(const P: TProof; ALine: Integer): TTSNode;

  procedure Find(const N: TTSNode);
  begin
    if (Integer(N.StartPoint.Row) >= ALine) or (Integer(N.EndPoint.Row) + 1 < ALine) or not Result.IsNull then Exit;
    if MatchStr(N.NodeType, ['defProc', 'declProc']) then Result:= N
    else
      for var I: Integer:= 0 to N.NamedChildCount - 1 do Find(N.NamedChild(I));
  end;

begin
  Result:= Default(TTSNode);
  Find(P.Root);
  if Result.IsNull then Result:= P.Root;
end;

function IsProvedAtPlace(const ARuleId: string): Boolean;
begin
  Result:= MatchText(ARuleId, PROVED_AT_PLACE);
end;

function WhyNeverCertain(const ARuleId: string): string;
begin
  for var N: TRuleWhy in NEVER do
    if SameText(N.Rule, ARuleId) then Exit(N.Why);
  Result:= '';
end;

{ WhyPossible while every file it asks for can be read }
function WhyNotProved(const AFinding: TLintFinding): string;
var
  P     : TProof ;
  Rule  : string ;
  Proved: Boolean;
begin
  Rule:= LowerCase(AFinding.RuleId);
  if not IsProvedAtPlace(Rule) then Exit(WhyNeverCertain(Rule));
  if Rule = RULE_USES then Exit(if AFinding.Certainty = 'certain' then WhyInitOrderMayChange(AFinding) else 'the finding names what the move could break');
  if not P.Open(AFinding.FilePath) then Exit(P.Why);
  P.RtlCall:= True;
  if IsConditional(P, OuterRoutine(P, AFinding.StartLine)) then Exit('the routine holds conditional compilation or an include, another build runs other code');
  if Rule = RULE_FOR_IN then Proved:= ForInReadsTheSame(P, AFinding)
  else if Rule = RULE_BARE then Proved:= HandlerCatchesTheSame(P, AFinding)
  else if Rule = RULE_FREE_NIL then Proved:= NobodySeesTheGap(P, AFinding)
  else if MatchStr(Rule, [RULE_PAIR, RULE_LOCK]) then Proved:= PairCannotBreak(P, AFinding)
  else if Rule = RULE_FREE then Proved:= FreeIsAlwaysReached(P, AFinding)
  else if Rule = RULE_CREATE_TRY then Proved:= CreateMayMove(P, AFinding)
  else if Rule = RULE_DISCARDED then Proved:= CallCannotRaise(P, AFinding)
  else if Rule = RULE_CONST then Proved:= ArgumentStaysUnchanged(P, AFinding)
  else Proved:= ObjectIsNeverNeeded(P, AFinding);
  Result:= if Proved then '' else if P.Why <> '' then P.Why else 'it is not proved that nothing changes here';
end;

function WhyPossible(const AFinding: TLintFinding): string;
begin
  try
    Result:= WhyNotProved(AFinding);
  except
    on E: ESourceUnreadable do Result:= 'a source file of the proof cannot be read: ' + E.Path;
  end;
end;

end.
