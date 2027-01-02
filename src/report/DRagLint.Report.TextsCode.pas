unit DRagLint.Report.TextsCode;

{ drag-lint 2.17, translation helper, lane TRANSB317: the texts written in the code. Every string literal of the code gives a row: what the
  user reads, and, with the reason, what he probably does not. The syntax tree says where a literal goes at its own place, TTextWays follows
  it through constants, variables, parameters and functions of all files. }

interface

uses
  DRagLint.Report.Texts;

/// <summary>The texts written in the code: resourcestring, const, literal.</summary>
/// <returns>A source for the .pas, .dpr, .dpk and .inc files of the input.</returns>
/// <remarks>Reads through TAstParseCache. With its preprocessor on, a text in a branch this build does not compile is marked as no text, and it
/// comes after the others of its unit; it releases the trees it does not
/// need any more. Not thread-safe. A text put together with variables is one row with {1}, {2} for them; the note names them.</remarks>
function CodeTextSource: ITextSource;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DRagLint.Core.NameRegEx,
  TreeSitter,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.LSP.SyntaxTree,
  DRagLint.Report.TextsBranches,
  DRagLint.V154.SqlText,
  DRagLint.V210.Ast,
  DRagLint.Report.TextsCode.Classes,
  DRagLint.Report.TextsCode.Ends,
  DRagLint.Report.TextsCode.Owners,
  DRagLint.Report.TextsSecret;

const
  N_STRING = 'literalString';
  N_PARENS = 'exprParens';
  N_SUBSCRIPT = 'exprSubscript';
  N_BRACKETS = 'exprBrackets';
  N_IF = 'exprIf';
  N_DEFAULT = 'defaultValue';
  N_INHERITED = 'inherited';
  N_HEAD = 'declProc';
  N_ARGUMENT = 'declArg';
  N_CONST = 'declConst';
  N_ELSE = 'kElse';
  N_THEN = 'kThen';
  F_ARGS = 'args';
  F_TYPE = 'type';
  OF_SELF = 'self';
  RESULT_NAME = 'result';
  EMPTY_TEXT = '''''';
  NO_ITEM = 0;
  OTHER_BUILD = 'not in this build';

type
  { One text at its place. }
  TFoundText = record
    Row: TUserText;
    Goal: TTextEnd;
    Bare: string; { the text without the marks of the variables }
    Joined: Boolean;
    InTest: Boolean;
    IsSecret: Boolean; { it is given to something that holds a password }
    IsDoubt: Boolean; { it stands where a password can stand }
    Loose: TArray<string>; { the lists it is put into }
    Parts: TArray<string>; { the names it is joined with }
    IsOther: Boolean; { this build does not compile it }
    EndsSentence: Boolean; { it goes on with a sentence that stands in a constant }
    StartByte: Cardinal;
  end;

  { A routine or class around the place that is read. }
  TScope = class
    Owner: TScope;
    Name: string; { qualified, as written }
    Routine: string; { lower case; '' = no routine }
    Prefix: string; { of its locals in TTextWays }
    ClassName: string; { the class a name without a dot can belong to; '' = none }
    Locals: TDictionary<string, string>; { a name, and its type as a path of PlaceName }
    constructor Create(pOwner: TScope);
    destructor Destroy; override;
  end;

  { A text put together from pieces. }
  TJoin = record
    Text: string;
    Bare: string;
    Variables: TArray<string>;
    Names: TArray<string>; { of the variables that are one name, as TTextWays knows them }
    HasLiteral: Boolean;
    Line: Integer;
    StartByte: Cardinal;
    Rest: TArray<TTSNode>; { what is no literal and is read on its own }
  end;

  { Where a name is declared. }
  TNamePlace = (npInterface, npImplementation, npRoutine, npType);

  { Reads one file. }
  TCodeFile = class  // dl:ok high-response@f86b -- REVIEWED 2026-12-31 TRANSB317: one short method for each kind of syntax node; a split would tear the walk apart
  strict private
    FPath: string;
    FUnit: string;
    FNumber: Integer;
    FSrc: TBytes;
    FTexts: TList<TFoundText>;
    FWays: TTextWays;
    FNames: TTextNames;
    FScope: TScope;
    FRoutines: Integer;
    FInTest: Boolean;
    FIsSecret: Boolean; { what is read now is given to something that holds a password }
    FIsDoubt: Boolean; { what is read now stands where a password can stand }
    FLoose: TArray<string>; { what is read now is put into these lists }
    FWiths: Integer; { how many `with` stand around the place }
    FValueType: string; { the type of the constant that is read, as a path of PlaceName }
    FDefaults: TDictionary<string, Boolean>; { default values of parameters are written twice }
    function Source(const pNode: TTSNode): string;
    function UnitNames(const pName: string): TArray<string>;
    function NamesOf(const pName: string): TArray<string>;
    function Around: string;
    function TypeOfNode(const pNode: TTSNode): string;
    function LocalType(const pName: string; out pType: string): Boolean;
    function PathOf(const pNode: TTSNode): string;
    procedure NoteFile(const pRoot: TTSNode);
    procedure NoteNames(const pNode: TTSNode; pPlace: TNamePlace; const pClass: TTextClass; pIsLinked: Boolean);
    procedure NoteRoutine(const pHead: TTSNode; pPlace: TNamePlace; const pClass: TTextClass; pIsLinked: Boolean);
    procedure NoteType(const pNode: TTSNode);
    function TargetEnd(const pNode: TTSNode): TTextEnd;
    procedure Enter(const pName: string);
    procedure Leave;
    procedure Declare(const pName, pType: string);
    procedure Emit(const pJoin: TJoin; const pGoal: TTextEnd; pKind: TTextKind; const pOwner, pProp: string; pItem: Integer);
    procedure Piece(const pNode: TTSNode; var pJoin: TJoin);
    procedure Variable(const pNode: TTSNode; var pJoin: TJoin);
    function IsPattern(const pNode: TTSNode; out pPattern: TTSNode): Boolean;
    procedure ReadText(const pNode: TTSNode; const pGoal: TTextEnd; pKind: TTextKind; const pOwner, pProp: string; pItem: Integer);
    procedure ReadChildren(const pNode: TTSNode);
    procedure ReadName(const pName: string; const pGoal: TTextEnd);
    procedure ReadNames(const pNames: TArray<string>; const pGoal: TTextEnd);
    procedure ReadSecret(const pNode: TTSNode; const pGoal: TTextEnd; pIsSecret: Boolean);
    function NamesOfList(const pNode: TTSNode): TArray<string>;
    procedure ReadCall(const pNode: TTSNode; const pGoal: TTextEnd);
    procedure ReadBinary(const pNode: TTSNode; const pGoal: TTextEnd);
    procedure ReadIf(const pNode: TTSNode; const pGoal: TTextEnd);
    procedure ReadAssignment(const pNode: TTSNode);
    procedure ReadConst(const pNode: TTSNode; pKind: TTextKind);
    procedure ReadDot(const pNode: TTSNode; const pGoal: TTextEnd);
    procedure ReadForIn(const pNode: TTSNode);
    procedure ReadWith(const pNode: TTSNode);
    procedure ReadLoose(const pNode: TTSNode; const pGoal: TTextEnd; pIsSecret, pIsDoubt: Boolean; const pLoose: TArray<string>);
    procedure ReadValue(const pNode: TTSNode; const pGoal: TTextEnd; pKind: TTextKind; const pOwner: string; pItem: Integer);
    procedure ReadConsts(const pNode: TTSNode);
    procedure ReadVar(const pNode: TTSNode);
    procedure ReadHead(const pNode: TTSNode; pIsBody: Boolean);
    procedure ReadRoutine(const pNode: TTSNode);
    procedure ReadType(const pNode: TTSNode);
    procedure ReadProperty(const pNode: TTSNode);
    procedure Read(const pNode: TTSNode; const pGoal: TTextEnd);
    function NameOfHead(const pNode: TTSNode): string;
    function PlainName(const pNode: TTSNode): string;
    procedure DeclareParameter(const pName, pType: string; pPosition: Integer; pComesBack: Boolean);
    procedure ReadDefault(const pNode: TTSNode; const pName: string; pPosition: Integer);
  public
    { pVersion: 0 = as this build compiles it, else the version of OtherBranches }
    constructor Create(const pPath: string; pNumber, pVersion: Integer; pTexts: TList<TFoundText>; pWays: TTextWays; pNames: TTextNames);
    destructor Destroy; override;
    procedure Run(const pSrc: TBytes; const pRoot: TTSNode);
  end;

  TCodeTextSource = class(TInterfacedObject, ITextSource)
  strict private
    procedure ReadFile(const pPath: string; pNumber: Integer; const pFound: TList<TFoundText>; pWays: TTextWays; pNames: TTextNames);
    procedure Finish(var pFound: TFoundText; pWays: TTextWays);
  public
    procedure Collect(const pInput: TTextInput; const pTexts: TTextList);
  end;

function CodeTextSource: ITextSource;
begin
  Result:= TCodeTextSource.Create;
end;

{ ---------- TScope ---------- }

constructor TScope.Create(pOwner: TScope);
begin
  inherited Create;
  Owner:= pOwner;
  Locals:= TDictionary<string, string>.Create;
  if Assigned(pOwner) then
    ClassName:= pOwner.ClassName;
end;

destructor TScope.Destroy;
begin
  Locals.Free;
  inherited;
end;

{ ---------- TCodeFile ---------- }

constructor TCodeFile.Create(const pPath: string; pNumber, pVersion: Integer; pTexts: TList<TFoundText>; pWays: TTextWays; pNames: TTextNames);
const
  MOST_ROUTINES = 1_000_000; { the locals of two versions are not the same ones }
begin
  inherited Create;
  FRoutines:= pVersion * MOST_ROUTINES;
  FPath:= pPath;
  FUnit:= ChangeFileExt(ExtractFileName(pPath), '');
  FNumber:= pNumber;
  FTexts:= pTexts;
  FWays:= pWays;
  FNames:= pNames;
  FScope:= TScope.Create(nil);
  FDefaults:= TDictionary<string, Boolean>.Create;
end;

destructor TCodeFile.Destroy;
begin
  while Assigned(FScope) do
    Leave;
  FDefaults.Free;
  inherited;
end;

procedure TCodeFile.Enter(const pName: string);
begin
  var Scope:= TScope.Create(FScope);
  Scope.Name:= if FScope.Name = '' then pName else FScope.Name + '.' + pName;
  FScope:= Scope;
end;

procedure TCodeFile.Leave;
begin
  var Scope:= FScope;
  FScope:= Scope.Owner;
  Scope.Free;
end;

procedure TCodeFile.Declare(const pName, pType: string);
begin
  FScope.Locals.AddOrSetValue(LowerCase(pName), pType);
end;

function TCodeFile.Source(const pNode: TTSNode): string;
begin
  Result:= if pNode.IsNull then '' else TEncoding.UTF8.GetString(FSrc, pNode.StartByte, pNode.EndByte - pNode.StartByte);
end;

{ The class for PlaceName. }
function TCodeFile.Around: string;
begin
  Result:= if FWiths > 0 then IN_WITH else FScope.ClassName;
end;

{ A name without a dot: a member of the class around it, something of this unit or of a used one. }
function TCodeFile.UnitNames(const pName: string): TArray<string>;
begin
  Result:= [PlaceName(FNumber, Around, '', pName)];
end;

{ The type a declaration names, from TypeText; '' = none. }
function TCodeFile.TypeOfNode(const pNode: TTSNode): string;
begin
  var Node:= pNode.ChildByField(F_TYPE);
  Result:= if Node.IsNull then '' else TypeText(Source(Node));
end;

{ Is it a local name, and of what type? }
function TCodeFile.LocalType(const pName: string; out pType: string): Boolean;
begin
  pType:= '';
  var Scope:= FScope;
  while Assigned(Scope) do
  begin
    if Scope.Locals.TryGetValue(LowerCase(pName), pType) then
      Exit(True);
    Scope:= Scope.Owner;
  end;
  Result:= False;
end;

{ What stands before a dot, as PlaceName wants it. }
function TCodeFile.PathOf(const pNode: TTSNode): string;
var
  Before: string;
begin
  var Node:= V210Unwrap(pNode);
  if Node.IsNull then
    Exit(A_MEMBER);
  var Kind:= Node.NodeType;
  Result:= A_MEMBER;
  if Kind = V210_IDENT then
  begin
    var Name:= LowerCase(Source(Node)).Replace('&', '');
    if LocalType(Name, Before) then
      Result:= if Before = '' then A_MEMBER else Before
    else if Name = OF_SELF then
      Result:= if FScope.ClassName = '' then A_MEMBER else TYPE_MARK + FScope.ClassName
    else if (Name <> RESULT_NAME) and (FWiths = 0) then
      Result:= Name;
    Exit;
  end;
  if Kind = V210_DOT then
  begin
    Before:= PathOf(Node.ChildByField(V210_F_LHS));
    if Before <> A_MEMBER then
      Result:= Before + '.' + LowerCase(Source(Node.ChildByField(V210_F_RHS)));
  end
  else if (Kind = N_SUBSCRIPT) or (Kind = V210_CALL) then
  begin
    Before:= PathOf(Node.ChildByField(V210_F_ENTITY));
    if Before <> A_MEMBER then
      Result:= Before + (if Kind = V210_CALL then CALL_MARK else ITEM_MARK);
  end
  else if Kind = V210_UNARY then
  begin
    if Source(Node).EndsWith('^') then
      Result:= PathOf(Node.ChildByField('operand'));
  end
  else if (Kind = V210_BINARY) and (Node.ChildByField('operator').NodeType = 'kAs') then
    Result:= TYPE_MARK + TypeText(Source(Node.ChildByField(V210_F_RHS)));
end;

procedure TCodeFile.NoteRoutine(const pHead: TTSNode; pPlace: TNamePlace; const pClass: TTextClass; pIsLinked: Boolean);
begin
  var Name:= NameOfHead(pHead);
  if (Name = '') or Name.Contains('.') then
    Exit;
  if pPlace = npRoutine then
    FNames.DeclareInner(FNumber, Name)
  else if pPlace <> npType then
    FNames.Declare(FNumber, Name, pPlace = npInterface, TypeOfNode(pHead))
  else if Assigned(pClass) then
  begin
    var Member:= Default(TClassMember);
    Member.TypeName:= TypeOfNode(pHead);
    Member.IsMethod:= True;
    Member.IsOverride:= TRegEx.IsMatch(Source(pHead), '(?i);\s*override\b');
    FNames.Classes.DeclareMember(pClass, Name, Member, pIsLinked);
  end;
end;

{ A class, record or interface with its members, or another name of a type. }
procedure TCodeFile.NoteType(const pNode: TTSNode);
begin
  var Name:= '';
  for var Child in V210Children(pNode) do
    if (Name = '') and MatchStr(Child.NodeType, [V210_IDENT, 'genericTpl']) then
      Name:= PlainName(Child);
  var Node:= pNode.ChildByField(F_TYPE);
  if (Name = '') or Node.IsNull then
    Exit;
  var Body:= if (Node.NodeType = 'type') and (Node.NamedChildCount > 0) then Node.NamedChild(0) else Node;
  if MatchStr(Body.NodeType, ['typeref', 'declArray']) then
  begin
    FNames.Classes.Declare(FNumber, Name, '').Alias:= TypeText(Source(Node));
    Exit;
  end;
  var Head:= LowerCase(Source(Body));
  var IsHelper:= TRegEx.IsMatch(Head, '^(class|record) helper\b');
  if not IsHelper and not TRegEx.IsMatch(Head, '^(packed )?(class|record|object|interface|dispinterface)\b') then
    Exit;
  var Ancestor:= '';
  for var Part in V210Children(Body) do
    if (Part.NodeType = 'typeref') and (Ancestor = '') and not IsHelper then
      Ancestor:= TypeText(Source(Part));
  NoteNames(Body, npType, FNames.Classes.Declare(FNumber, Name, Ancestor), IsHelper or Head.StartsWith('interface') or Head.StartsWith('dispinterface'));
end;

{ What the file declares, without the statements. }
procedure TCodeFile.NoteNames(const pNode: TTSNode; pPlace: TNamePlace; const pClass: TTextClass; pIsLinked: Boolean);
begin
  for var Child in V210Children(pNode) do
  begin
    var Kind:= Child.NodeType;
    if MatchStr(Kind, ['block', 'asm', N_DEFAULT, 'declUses', N_ARGUMENT, 'declArgs', 'declPropArgs', 'typeref', 'comment']) then
      Continue;
    if Kind = N_HEAD then
      NoteRoutine(Child, pPlace, pClass, pIsLinked)
    else if Kind = V210_ROUTINE then
    begin
      for var Head in V210Children(Child) do
        if Head.NodeType = N_HEAD then
          NoteRoutine(Head, pPlace, pClass, pIsLinked);
      for var Inner in V210Children(Child) do
        if Inner.NodeType = V210_ROUTINE then
          NoteNames(Child, npRoutine, nil, False);
    end
    else if MatchStr(Kind, [N_CONST, 'declVar', 'declField', 'declProp']) then
    begin
      var TypeName:= TypeOfNode(Child);
      var IsProperty:= Kind = 'declProp';
      if IsProperty and not Child.ChildByField(F_ARGS).IsNull and (TypeName <> '') then
        TypeName:= TypeName + LIST_MARK;
      for var I:= 0 to Child.NamedChildCount - 1 do
      begin
        var Part:= Child.NamedChild(I);
        if Part.NodeType <> V210_IDENT then
          Continue;
        if pPlace <> npType then
        begin
          if pPlace <> npRoutine then
            FNames.Declare(FNumber, Source(Part), pPlace = npInterface, TypeName);
        end
        else if Assigned(pClass) and not (IsProperty and Child.ChildByField(F_TYPE).IsNull) then { `property Title;` is the one of the ancestor }
        begin
          var Member:= Default(TClassMember);
          Member.TypeName:= TypeName;
          FNames.Classes.DeclareMember(pClass, Source(Part), Member, pIsLinked);
        end;
        if IsProperty then
          Break; { the accessors are no names of their own }
      end;
    end
    else if Kind = 'declType' then
      NoteType(Child)
    else
      NoteNames(Child, if MatchStr(Kind, ['implementation', 'program', 'library']) then npImplementation else pPlace, pClass, pIsLinked);
  end;
end;

procedure TCodeFile.NoteFile(const pRoot: TTSNode);

  procedure ReadUses(const pNode: TTSNode; pList: TList<string>);
  begin
    for var Child in V210Children(pNode) do
      if Child.NodeType = 'declUsesUnit' then
      begin
        for var Part in V210Children(Child) do
          if Part.NodeType = 'moduleName' then
            pList.Add(LowerCase(Source(Part)));
      end
      else if MatchStr(Child.NodeType, ['unit', 'program', 'library', 'package', 'interface', 'implementation', 'declUses']) then
        ReadUses(Child, pList);
  end;

begin
  var HasInclude:= TRegEx.IsMatch(Source(pRoot), '(?i)(\{|\(\*)\$I(NCLUDE)?\s');
  var Names:= FNames.AddFile(FNumber, FUnit, HasInclude or SameText(ExtractFileExt(FPath), '.inc'));
  ReadUses(pRoot, Names.UsedUnits);
  NoteNames(pRoot, npInterface, nil, False);
end;

{ The names of something in TTextWays: a local of the routine, or a name of the unit that other units can use too. }
function TCodeFile.NamesOf(const pName: string): TArray<string>;
begin
  var Name:= LowerCase(pName);
  var Scope:= FScope;
  while Assigned(Scope) do
  begin
    if (Scope.Routine <> '') and (Name = RESULT_NAME) then
      Exit(UnitNames(Scope.Routine));
    if (Scope.Prefix <> '') and Scope.Locals.ContainsKey(Name) then
    begin
      Result:= [Scope.Prefix + Name];
      Exit;
    end;
    Scope:= Scope.Owner;
  end;
  Result:= UnitNames(Name);
end;

{ `Conn.Password`, `edtPassword.Text`, `Params.Values['Password']`, `Q.ParamByName('PASSWORD').AsString`; not `edtPassword.Caption` }
function HoldsSecret(const pExpression: string): Boolean;
begin
  var Whole:= TRegEx.Replace(pExpression, '\s|\^', '');
  var IsIndexed:= Whole.EndsWith(']');
  if IsIndexed then
    Whole:= TRegEx.Replace(Whole, '\[([^\[\]]*)\]$', '.$1');
  var Last:= TRegEx.Replace(LastPart(Whole), '\W', '');
  Result:= NamesSecret(Last) or MatchText(Last, ['Text', 'Value', 'EditValue', 'AsString', 'AsWideString', 'AsAnsiString', 'AsVariant', 'Lines']) and NamesSecret(Whole);
end;

{ Reads an expression that is, or is not, given to something that holds a password. }
procedure TCodeFile.ReadSecret(const pNode: TTSNode; const pGoal: TTextEnd; pIsSecret: Boolean);
begin
  ReadLoose(pNode, pGoal, pIsSecret, False, nil);
end;

{ The same for an expression that can hold a password, or is put into lists that can hold one. }
procedure TCodeFile.ReadLoose(const pNode: TTSNode; const pGoal: TTextEnd; pIsSecret, pIsDoubt: Boolean; const pLoose: TArray<string>);
begin
  var WasSecret:= FIsSecret;
  var WasDoubt:= FIsDoubt;
  var Lists:= FLoose;
  FIsSecret:= pIsSecret;
  FIsDoubt:= pIsDoubt;
  FLoose:= pLoose;
  try
    Read(pNode, pGoal);
  finally
    FIsSecret:= WasSecret;
    FIsDoubt:= WasDoubt;
    FLoose:= Lists;
  end;
end;

{ The left side without index and pointer: `Grid.Cells[0, 1]` is `Grid.Cells`. }
function TCodeFile.TargetEnd(const pNode: TTSNode): TTextEnd;
begin
  var Node:= V210Unwrap(pNode);
  var Indexed:= Node.NodeType = N_SUBSCRIPT;
  if Indexed then
    Node:= Node.ChildByField(V210_F_ENTITY);
  if Node.IsNull then
    Exit(TTextEnd.Unknown);
  var Target:= TRegEx.Replace(Source(Node), '\s|\^|\[[^\]]*\]', '');
  if Target.Contains('(') then { TButton(Sender).Caption }
    Target:= 'X.' + LastPart(Target);
  if Indexed and MatchText(LastPart(Target), ['Values', 'FieldValues', 'Params']) then
    Exit(TTextEnd.Named(NamesOf(LastPart(Target))));
  var Names:= NamesOf(LastPart(Target));
  if Node.NodeType = V210_DOT then
    Names:= [PlaceName(FNumber, Around, PathOf(Node.ChildByField(V210_F_LHS)), LastPart(Target))];
  var LocalOne: string;
  if (Node.NodeType = V210_IDENT) and LocalType(Target, LocalOne) then
    Exit(TTextEnd.Named(Names)); { a local variable may be called Text or Hint }
  Result:= EndOfTarget(Target, Names);
end;

procedure TCodeFile.Emit(const pJoin: TJoin; const pGoal: TTextEnd; pKind: TTextKind; const pOwner, pProp: string; pItem: Integer);
begin
  if pJoin.Bare = '' then
    Exit;
  var Found:= Default(TFoundText);
  Found.Goal:= pGoal;
  Found.Bare:= pJoin.Bare;
  Found.Joined:= pJoin.Variables <> nil;
  Found.Parts:= pJoin.Names;
  Found.InTest:= FInTest;
  Found.IsSecret:= FIsSecret;
  Found.IsDoubt:= FIsDoubt;
  Found.Loose:= FLoose;
  Found.StartByte:= pJoin.StartByte;
  Found.Row.Kind:= pKind;
  Found.Row.Text:= pJoin.Text;
  Found.Row.Key:= CodeTextKey(pKind, FUnit, pOwner, pJoin.Text);
  Found.Row.FilePath:= FPath;
  Found.Row.Line:= pJoin.Line;
  Found.Row.Prop:= pProp;
  Found.Row.ItemNo:= pItem;
  Found.Row.Place:= if FScope.Name = '' then FUnit else FScope.Name;
  if Found.Joined then
  begin
    var Parts: TArray<string>:= nil;
    for var I:= 0 to High(pJoin.Variables) do
      Parts:= Parts + [Format('{%d} = %s', [I + 1, pJoin.Variables[I]])];
    Found.Row.Note:= 'joined from parts: ' + string.Join(', ', Parts);
  end;
  FTexts.Add(Found);
end;

procedure TCodeFile.Variable(const pNode: TTSNode; var pJoin: TJoin);
const
  MOST_LETTERS = 60;
begin
  var Name:= SourceWithoutTexts(Source(pNode));
  pJoin.Variables:= pJoin.Variables + [if Name.Length > MOST_LETTERS then Name.Substring(0, MOST_LETTERS) + '...' else Name];
  pJoin.Text:= pJoin.Text + Format('{%d}', [Length(pJoin.Variables)]);
  pJoin.Rest:= pJoin.Rest + [pNode];
  if pNode.NodeType = V210_IDENT then
    pJoin.Names:= pJoin.Names + NamesOf(Source(pNode));
end;

{ Format('..', [..]) and '..'.Format([..]) with a literal pattern }
function TCodeFile.IsPattern(const pNode: TTSNode; out pPattern: TTSNode): Boolean;
begin
  Result:= False;
  if pNode.NodeType <> V210_CALL then
    Exit;
  var Callee:= pNode.ChildByField(V210_F_ENTITY);
  if Callee.IsNull or not SameText(LastPart(Source(Callee)), 'Format') then
    Exit;
  pPattern:= Callee;
  if Callee.NodeType = V210_DOT then
    pPattern:= Callee.ChildByField(V210_F_LHS)
  else
    pPattern:= Callee;
  if pPattern.NodeType <> N_STRING then
  begin
    var Args:= V210Args(pNode);
    if Args = nil then
      Exit;
    pPattern:= Args[0];
  end;
  Result:= pPattern.NodeType = N_STRING;
end;

{ Adds one operand of a chain of +. }
procedure TCodeFile.Piece(const pNode: TTSNode; var pJoin: TJoin);
var
  Text: string;
  Pattern: TTSNode;
begin
  var Node:= V210Unwrap(pNode);
  if (Node.NodeType = V210_BINARY) and (Node.ChildByField('operator').NodeType = 'kAdd') then
  begin
    { a left-deep chain can have thousands of links }
    var Right:= TStack<TTSNode>.Create;
    try
      while (Node.NodeType = V210_BINARY) and (Node.ChildByField('operator').NodeType = 'kAdd') do
      begin
        Right.Push(Node.ChildByField(V210_F_RHS));
        Node:= V210Unwrap(Node.ChildByField(V210_F_LHS));
      end;
      Piece(Node, pJoin);
      while Right.Count > 0 do
        Piece(Right.Pop, pJoin);
    finally
      Right.Free;
    end;
    Exit;
  end;
  if Node.NodeType = N_STRING then
  begin
    if not LiteralText(Source(Node), Text) then
      Text:= Source(Node).DeQuotedString;
    if (Text <> '') and not pJoin.HasLiteral then
    begin
      pJoin.HasLiteral:= True;
      pJoin.Line:= Integer(Node.StartPoint.row) + 1;
      pJoin.StartByte:= Node.StartByte;
    end;
    pJoin.Text:= pJoin.Text + Text;
    pJoin.Bare:= pJoin.Bare + Text;
  end
  else if (Node.NodeType = V210_IDENT) and MatchText(Source(Node), ['sLineBreak', 'CRLF', 'LineBreak', 'NewLine', 'NL', 'EOL', 'CR', 'LF', 'cCRLF', 'C_CRLF']) then
    pJoin.Text:= pJoin.Text + #13#10
  else if IsPattern(Node, Pattern) then
  begin
    Piece(Pattern, pJoin);
    for var Arg in V210Args(Node) do
      if not V210Same(Arg, Pattern) then
        pJoin.Rest:= pJoin.Rest + [Arg];
  end
  else
    Variable(Node, pJoin);
end;

{ A literal, or a chain with a literal; the rest of the chain goes to the same place. }
procedure TCodeFile.ReadText(const pNode: TTSNode; const pGoal: TTextEnd; pKind: TTextKind; const pOwner, pProp: string; pItem: Integer);
begin
  var Join:= Default(TJoin);
  Piece(pNode, Join);
  Emit(Join, pGoal, pKind, if pKind = tkLiteral then FScope.Name else pOwner, pProp, pItem);
  { Format('Password=%s', ['x']) }
  { a number behind LAST_KEY= is no text }
  var IsPair:= TRegEx.IsMatch(Join.Bare, '(?i)((password|passwd|pwd|passwort|secret|token)"?\s*[=:]|key"?\s*[=:](?!\s*%[-\d:.*]*[dux]))');
  for var Part in Join.Rest do
    ReadLoose(Part, pGoal, FIsSecret or IsPair, FIsDoubt, FLoose);
end;

procedure TCodeFile.ReadChildren(const pNode: TTSNode);
begin
  for var I:= 0 to pNode.NamedChildCount - 1 do
    Read(pNode.NamedChild(I), TTextEnd.Unknown);
end;

{ What has this name goes to pGoal. }
procedure TCodeFile.ReadName(const pName: string; const pGoal: TTextEnd);
begin
  ReadNames(NamesOf(pName), pGoal);
end;

procedure TCodeFile.ReadNames(const pNames: TArray<string>; const pGoal: TTextEnd);
begin
  for var Name in pNames do
  begin
    FWays.Add(Name, pGoal);
    if FIsSecret then
      FWays.Add(Name, TTextEnd.Hidden(SECRET_REASON));
    if FLoose <> nil then
      FWays.AddLoose(Name, TTextEnd.Named(FLoose));
  end;
end;

{ L.Add('x'), Dict.AddOrSetValue('key', 'x') }
function PutsIntoList(const pRoutine: string): Boolean;
begin
  Result:= MatchText(pRoutine, ['Add', 'AddPair', 'AddObject', 'AddOrSetValue', 'AddStrings', 'AddRange', 'Append', 'Insert', 'Push', 'Enqueue', 'Put', 'TryAdd']);
end;

{ Conn.Open('name', 'x'), Login(.., 'x'): the name of the user comes first, and a library does not say what its parameters are called }
function IsLoginArgument(const pRoutine: string; pArg, pLast: Integer): Boolean;
begin
  Result:= (pArg > 0) and (pLast > 0) and MatchText(pRoutine, ['Open', 'Connect', 'Login', 'Logon', 'LogOnUser', 'Authenticate', 'SignIn', 'SetCredentials', 'AddCredential']);
end;

{ Password:= Ini.ReadString('Db', 'Login', 'x'): the last argument, but not a key. Password:= Known('x'): each that is no key or file }
function IsValueArgument(const pRoutine: string; pArg, pLast: Integer; const pGoal: TTextEnd): Boolean;
begin
  Result:= if StartsText('Read', pRoutine) or StartsText('Get', pRoutine) then (pArg > 0) and (pArg = pLast) else pGoal.Kind <> teHidden;
end;

{ The list something is put into. }
function TCodeFile.NamesOfList(const pNode: TTSNode): TArray<string>;
begin
  var Node:= V210Unwrap(pNode);
  Result:= nil;
  if Node.NodeType = V210_IDENT then
    Result:= NamesOf(Source(Node))
  else if Node.NodeType = V210_DOT then
    Result:= [PlaceName(FNumber, Around, PathOf(Node.ChildByField(V210_F_LHS)), LastPart(Source(Node)))];
end;

procedure TCodeFile.ReadCall(const pNode: TTSNode; const pGoal: TTextEnd);
var
  Pattern: TTSNode;
begin
  if IsPattern(pNode, Pattern) then
  begin
    ReadText(pNode, pGoal, tkLiteral, '', '', NO_ITEM);
    Exit;
  end;
  var Entity:= pNode.ChildByField(V210_F_ENTITY);
  if Entity.IsNull then
    Entity:= pNode.NamedChild(0);
  var Callee:= Source(Entity);
  if Entity.NodeType = N_INHERITED then
    Callee:= Callee.Substring(N_INHERITED.Length).Trim;
  Callee:= TRegEx.Replace(Callee, '\s|\^|\[[^\]]*\]|<[^>]*>', '');
  if Callee.Contains('(') or Callee.Contains('''') then { Items(1).Add, 'a'.Replace }
    Callee:= 'X.' + LastPart(Callee);
  if Entity.NodeType = V210_DOT then
    Read(Entity.ChildByField(V210_F_LHS), if PassesOn(Callee, 0) or MatchText(LastPart(Callee), ['Replace', 'Substring']) then pGoal else TTextEnd.Unknown);
  var Args:= V210Args(pNode);
  var IsSecret:= NamesSecret(LastPart(Callee));
  var IsComparing:= TRegEx.IsMatch(LastPart(Callee), '(?i)^(Ansi)?(Same|Compare)(Text|Str)$|^Equals$');
  if IsComparing then
    for var Arg in Args do
      IsSecret:= IsSecret or HoldsSecret(Source(Arg));
  var Before:= if Entity.NodeType = V210_DOT then PathOf(Entity.ChildByField(V210_F_LHS)) else if Callee.Contains('.') then A_MEMBER else '';
  if ((pGoal.Kind <> teUnknown) or FIsSecret) and not PassesOn(Callee, 0) then
    if Before = '' then
      ReadNames(NamesOf(Callee), pGoal)
    else
    begin
      FWays.Add(PlaceName(FNumber, Around, Before, LastPart(Callee)), pGoal);
      if FIsSecret then
        FWays.AddSecret(PlaceName(FNumber, Around, Before, LastPart(Callee)));
    end;
  var Lists: TArray<string>:= FLoose;
  if (Entity.NodeType = V210_DOT) and PutsIntoList(LastPart(Callee)) then
    Lists:= Lists + NamesOfList(Entity.ChildByField(V210_F_LHS));
  for var I:= 0 to High(Args) do
  begin
    var Goal: TTextEnd;
    if SameText(Callee, 'Exit') then
      Goal:= TTextEnd.Named(NamesOf(RESULT_NAME))
    else if PassesOn(Callee, I) then
      Goal:= pGoal
    else
      Goal:= EndOfArgument(Callee, I, Source(Args[0]));
    for var N:= 0 to High(Goal.Names) do
      if Goal.Names[N] = ParamName(LastPart(Callee), I) then
        Goal.Names[N]:= PlaceParam(FNumber, Around, Before, LastPart(Callee), I);
    var CanHold:= FIsDoubt or FIsSecret and IsValueArgument(LastPart(Callee), I, High(Args), Goal) or IsLoginArgument(LastPart(Callee), I, High(Args));
    ReadLoose(Args[I], Goal, FIsSecret and PassesOn(Callee, I) or IsSecret and (Goal.Kind <> teShown), CanHold, Lists);
    { Add('Password', 'x') }
    IsSecret:= IsSecret or (Args[I].NodeType = N_STRING) and NamesSecret(Source(Args[I])) and not Source(Args[I]).Contains(' ');
    { a var or out parameter brings a text back }
    if (Goal.Kind = teNamed) and (Args[I].NodeType = V210_IDENT) then
      for var Name in Goal.Names do
        FWays.Add(BackName(Name), TTextEnd.Named(NamesOf(Source(Args[I]))));
  end;
end;

procedure TCodeFile.ReadBinary(const pNode: TTSNode; const pGoal: TTextEnd);
const
  COMPARING: array[0..6] of string = ('kEq', 'kNeq', 'kLt', 'kGt', 'kLte', 'kGte', 'kIn');
begin
  var Operation:= pNode.ChildByField('operator').NodeType;
  if Operation = 'kAdd' then
  begin
    ReadText(pNode, pGoal, tkLiteral, '', '', NO_ITEM);
    Exit;
  end;
  var Goal:= if MatchStr(Operation, COMPARING) then TTextEnd.Hidden(WHY_COMPARED) else TTextEnd.Unknown;
  var Left:= pNode.ChildByField(V210_F_LHS);
  var Right:= pNode.ChildByField(V210_F_RHS);
  { `if Msg <> ''` says nothing about what Msg is }
  if (Source(Left) <> EMPTY_TEXT) and (Source(Right) <> EMPTY_TEXT) then
  begin
    ReadSecret(Left, Goal, HoldsSecret(Source(Right)));
    ReadSecret(Right, Goal, HoldsSecret(Source(Left)));
  end
  else
    for var Side in [Left, Right] do
      if not MatchStr(Side.NodeType, [V210_IDENT, V210_DOT]) then
        Read(Side, TTextEnd.Unknown);
end;

procedure TCodeFile.ReadIf(const pNode: TTSNode; const pGoal: TTextEnd);
begin
  var Goal:= TTextEnd.Unknown;
  for var I:= 0 to pNode.NamedChildCount - 1 do
  begin
    var Child:= pNode.NamedChild(I);
    if MatchStr(Child.NodeType, [N_THEN, N_ELSE]) then
      Goal:= pGoal
    else
      Read(Child, Goal);
  end;
end;

procedure TCodeFile.ReadAssignment(const pNode: TTSNode);
begin
  var Left:= pNode.ChildByField(V210_F_LHS);
  var Right:= pNode.ChildByField(V210_F_RHS);
  if Left.IsNull or Right.IsNull then
  begin
    ReadChildren(pNode);
    Exit;
  end;
  if Left.NodeType = 'varAssignDef' then
  begin
    var TypeName:= TypeOfNode(Left);
    var Path:= if TypeName <> '' then TYPE_MARK + TypeName else PathOf(Right);
    for var Child in V210Children(Left) do
      if Child.NodeType = V210_IDENT then
      begin
        Declare(Source(Child), Path);
        Left:= Child;
      end;
  end
  else if Left.NodeType = V210_DOT then
    Read(Left.ChildByField(V210_F_LHS), TTextEnd.Unknown) { to write Box.Title is no use of it }
  else if Left.NodeType <> V210_IDENT then
    Read(Left, TTextEnd.Unknown);
  var Goal:= TargetEnd(Left);
  var First:= FTexts.Count;
  ReadSecret(Right, Goal, HoldsSecret(Source(Left)));
  if Goal.Kind <> teShown then
    Exit;
  var Prop:= SourceWithoutTexts(Source(Left));
  for var I:= First to FTexts.Count - 1 do
    if (FTexts[I].Row.Kind = tkLiteral) and (FTexts[I].Row.Prop = '') then
    begin
      var Found:= FTexts[I];
      Found.Row.Prop:= Prop;
      FTexts[I]:= Found;
    end;
end;

{ The value of a constant: a text, or the texts of an array or record. }
procedure TCodeFile.ReadValue(const pNode: TTSNode; const pGoal: TTextEnd; pKind: TTextKind; const pOwner: string; pItem: Integer);
begin
  var IsList:= MatchStr(pNode.NodeType, ['arrInitializer', N_BRACKETS]) or (pNode.NodeType = N_PARENS) and (pItem = NO_ITEM) and (pNode.Parent.NodeType = N_DEFAULT);
  if IsList then
  begin
    var Item:= 0;
    var Outer:= FValueType;
    if Outer <> '' then
      FValueType:= Outer + ITEM_MARK;
    for var Child in V210Children(pNode) do
    begin
      Inc(Item);
      ReadValue(Child, pGoal, pKind, pOwner + '[]', Item);
    end;
    FValueType:= Outer;
  end
  else if pNode.NodeType = 'recInitializer' then
  begin
    { (Name: 'Password'; Value: 'x') }
    var Outside:= FIsSecret;
    var OneWord:= TRegEx.Create(':\s*''[^\s'']+''\s*$');
    for var Child in V210Children(pNode) do
    begin
      ReadValue(Child, pGoal, pKind, pOwner, pItem);
      FIsSecret:= FIsSecret or OneWord.IsMatch(Source(Child)) and NamesSecret(Source(Child));
    end;
    FIsSecret:= Outside;
  end
  else if pNode.NodeType = 'recInitializerField' then
  begin
    var Parts:= V210Children(pNode);
    if Length(Parts) < 2 then
      Exit;
    var Field:= Source(Parts[0]);
    var Outer:= FValueType;
    var Goal:= EndOfTarget('X.' + Field, [PlaceName(FNumber, Around, if Outer = '' then A_MEMBER else Outer, Field)] + pGoal.Names);
    if Outer <> '' then
      FValueType:= Outer + '.' + LowerCase(Field);
    ReadValue(Parts[1], Goal, pKind, pOwner + '.' + Field, pItem);
    FValueType:= Outer;
  end
  else if (pNode.NodeType = N_STRING) or (pNode.NodeType = V210_BINARY) and (pNode.ChildByField('operator').NodeType = 'kAdd') then
  begin
    var First:= FTexts.Count;
    ReadText(pNode, pGoal, pKind, pOwner, LastPart(pOwner), pItem);
    if (pItem > NO_ITEM) and (pKind = tkConst) and (FTexts.Count > First) then
    begin
      var Found:= FTexts[First];
      Found.Row.Key:= CodeTextKey(pKind, FUnit, pOwner + '#' + TextHash(Found.Row.Text), '');
      FTexts[First]:= Found;
    end;
  end
  else
    Read(pNode, pGoal);
end;

procedure TCodeFile.ReadConst(const pNode: TTSNode; pKind: TTextKind);
begin
  var Name:= '';
  var TypeName:= TypeOfNode(pNode);
  FValueType:= if TypeName = '' then '' else TYPE_MARK + TypeName;
  for var Child in V210Children(pNode) do
    if (Child.NodeType = V210_IDENT) and (Name = '') then
    begin
      Name:= Source(Child);
      if FScope.Prefix <> '' then
        Declare(Name, FValueType);
    end
    else if Child.NodeType <> 'type' then
    begin
      var Value:= Child;
      if Value.NodeType = N_DEFAULT then
      begin
        var Values:= V210Children(Value);
        if Values = nil then
          Continue;
        Value:= Values[0];
      end;
      var Goal:= if pKind = tkResourceString then TTextEnd.Shown('resourcestring') else TTextEnd.Named(NamesOf(Name));
      FIsSecret:= (pKind = tkConst) and NamesSecret(Name);
      if pKind = tkResourceString then
        FLoose:= NamesOf(Name); { it is shown, and nothing else would say that a password is made of it }
      ReadValue(Value, Goal, pKind, if FScope.Name = '' then Name else FScope.Name + '.' + Name, NO_ITEM);
      FIsSecret:= False;
      FLoose:= nil;
    end;
end;

procedure TCodeFile.ReadConsts(const pNode: TTSNode);
begin
  var Kind:= tkConst;
  for var I:= 0 to pNode.NamedChildCount - 1 do
  begin
    var Child:= pNode.NamedChild(I);
    if Child.NodeType = 'kResourcestring' then
      Kind:= tkResourceString
    else if Child.NodeType = N_CONST then
      ReadConst(Child, Kind)
    else
      Read(Child, TTextEnd.Unknown);
  end;
end;

procedure TCodeFile.ReadVar(const pNode: TTSNode);
begin
  var Name:= '';
  var TypeName:= TypeOfNode(pNode);
  FValueType:= if TypeName = '' then '' else TYPE_MARK + TypeName;
  for var Child in V210Children(pNode) do
    if Child.NodeType = V210_IDENT then
    begin
      Name:= Source(Child);
      if FScope.Prefix <> '' then
        Declare(Name, FValueType);
    end
    else if (Child.NodeType = N_DEFAULT) and (V210Children(Child) <> nil) then
    begin
      FIsSecret:= NamesSecret(Name);
      ReadValue(V210Children(Child)[0], TTextEnd.Named(NamesOf(Name)), tkLiteral, Name, NO_ITEM);
      FIsSecret:= False;
    end;
end;

function TCodeFile.NameOfHead(const pNode: TTSNode): string;
begin
  Result:= '';
  for var Child in V210Children(pNode) do
    if MatchStr(Child.NodeType, [V210_IDENT, 'genericDot', V210_DOT, 'genericTpl']) then
      Exit(PlainName(Child));
end;

{ The name of a class or routine without blanks and type parameters. }
function TCodeFile.PlainName(const pNode: TTSNode): string;
begin
  Result:= TRegEx.Replace(Source(pNode), '\s|<[^>]*>', '');
end;

{ What is given to a parameter goes to its name inside of the body; a var or out parameter gives it back. }
procedure TCodeFile.DeclareParameter(const pName, pType: string; pPosition: Integer; pComesBack: Boolean);
begin
  Declare(pName, if pType = '' then '' else TYPE_MARK + pType);
  var Inside:= TTextEnd.Named(NamesOf(pName));
  var Parts:= FScope.Name.Split(['.']);
  var Outside: TArray<string>:= [PlaceParam(FNumber, FScope.ClassName, '', FScope.Routine, pPosition)];
  if Length(Parts) > 1 then
    Outside:= Outside + [ParamName(Parts[High(Parts) - 1] + '.' + FScope.Routine, pPosition)];
  for var One in Outside do
  begin
    FWays.Add(One, Inside);
    if NamesSecret(pName) then
      FWays.Add(One, TTextEnd.Hidden(SECRET_REASON));
    if pComesBack then
      FWays.Add(Inside.Names[0], TTextEnd.Named([BackName(One)]));
  end;
end;

{ The default value of a parameter, once although it can stand in the class and in the body. }
procedure TCodeFile.ReadDefault(const pNode: TTSNode; const pName: string; pPosition: Integer);
begin
  var Values:= V210Children(pNode);
  var Mark:= LowerCase(FScope.Name + ':' + pName + Source(pNode));
  if (Values = nil) or FDefaults.ContainsKey(Mark) then
    Exit;
  FDefaults.Add(Mark, True);
  var Name:= PlaceParam(FNumber, FScope.ClassName, '', LastPart(FScope.Name), pPosition);
  ReadSecret(Values[0], TTextEnd.Named([Name]), NamesSecret(pName));
end;

{ The parameters: each is known by its place outside and by its name inside. }
procedure TCodeFile.ReadHead(const pNode: TTSNode; pIsBody: Boolean);
begin
  var Position:= 0;
  var Args:= pNode.ChildByField(F_ARGS);
  if Args.IsNull then
    for var Child in V210Children(pNode) do
      if Child.NodeType = 'declArgs' then
        Args:= Child;
  for var Arg in V210Children(Args) do
  begin
    if Arg.NodeType <> N_ARGUMENT then
      Continue;
    var ComesBack:= StartsText('var ', Source(Arg)) or StartsText('out ', Source(Arg));
    var Name:= '';
    for var Part in V210Children(Arg) do
      if Part.NodeType = V210_IDENT then
      begin
        Name:= Source(Part);
        if pIsBody then
          DeclareParameter(Name, TypeOfNode(Arg), Position, ComesBack);
        Inc(Position);
      end
      else if Part.NodeType = N_DEFAULT then
        ReadDefault(Part, Name, Position - 1);
  end;
end;

procedure TCodeFile.ReadRoutine(const pNode: TTSNode);
begin
  var Head:= pNode;
  for var Child in V210Children(pNode) do
    if Child.NodeType = N_HEAD then
    begin
      Head:= Child;
      Break;
    end;
  var FullName:= NameOfHead(Head);
  Enter(FullName);
  if FullName.Contains('.') then
    FScope.ClassName:= LowerCase(LastPart(FullName.Substring(0, FullName.LastIndexOf('.'))));
  var Withs:= FWiths;
  FWiths:= 0;
  try
    Inc(FRoutines);
    FScope.Routine:= LowerCase(LastPart(FScope.Name));
    FScope.Prefix:= Format('l:%d:%d:', [FNumber, FRoutines]);
    ReadHead(Head, True);
    for var Child in V210Children(pNode) do
      if Child.NodeType <> N_HEAD then
        Read(Child, TTextEnd.Unknown);
  finally
    FWiths:= Withs;
    Leave;
  end;
end;

procedure TCodeFile.ReadType(const pNode: TTSNode);
begin
  var Name:= '';
  for var Child in V210Children(pNode) do
    if (Name = '') and MatchStr(Child.NodeType, [V210_IDENT, 'genericTpl']) then
    begin
      Name:= PlainName(Child);
      Enter(Name);
      FScope.ClassName:= LowerCase(Name);
    end
    else
    begin
      if (Child.NodeType = 'type') and (Child.NamedChildCount > 0) and (Child.NamedChild(0).NodeType = 'declClass') then
          for var Part in V210Children(Child.NamedChild(0)) do
            if Part.NodeType = 'typeref' then
            begin
              FWays.AddClass(Name, Source(Part));
              Break;
            end;
      Read(Child, TTextEnd.Unknown);
    end;
  if Name <> '' then
    Leave;
end;

{ property Title: string read FTitle write SetTitle: what shows Title shows FTitle; what is given to Title is given to SetTitle. }
procedure TCodeFile.ReadProperty(const pNode: TTSNode);
begin
  var Name:= '';
  var Word:= '';
  for var I:= 0 to pNode.NamedChildCount - 1 do
  begin
    var Child:= pNode.NamedChild(I);
    if (Child.NodeType = V210_IDENT) and (Name = '') then
      Name:= Source(Child)
    else if MatchStr(Child.NodeType, ['kRead', 'kWrite']) then
      Word:= Child.NodeType
    else if (Child.NodeType = V210_IDENT) and (Word <> '') then
    begin
      var Accessor:= Source(Child);
      if Word = 'kRead' then
        ReadName(Accessor, TTextEnd.Named(NamesOf(Name)))
      else
        ReadName(Name, TTextEnd.Named(NamesOf(Accessor) + [PlaceParam(FNumber, Around, '', Accessor, 0)]));
      Word:= '';
    end
    else if (Child.NodeType = V210_DOT) and (Word <> '') then { read FData.Title }
    begin
      var Inner:= NamesOfList(Child);
      if Word = 'kRead' then
        ReadNames(Inner, TTextEnd.Named(NamesOf(Name)))
      else
        ReadName(Name, TTextEnd.Named(Inner));
      Word:= '';
    end
    else
      Read(Child, TTextEnd.Unknown);
  end;
end;

{ Settings.DbWord, uConst.TITLE, Word.Trim }
procedure TCodeFile.ReadDot(const pNode: TTSNode; const pGoal: TTextEnd);
begin
  var Left:= pNode.ChildByField(V210_F_LHS);
  var Member:= pNode.ChildByField(V210_F_RHS);
  if (Member.NodeType = V210_IDENT) and PassesOn(Source(Member), 0) then
  begin
    Read(Left, pGoal);
    Exit;
  end;
  if Member.NodeType = V210_IDENT then
  begin
    var Name:= PlaceName(FNumber, Around, PathOf(Left), Source(Member));
    FWays.Add(Name, pGoal);
    if FIsSecret then
      FWays.AddSecret(Name);
    if FLoose <> nil then
      FWays.AddLoose(Name, TTextEnd.Named(FLoose));
  end;
  if (Left.NodeType <> V210_IDENT) or not MatchText(Source(Member), ['Length', 'IsEmpty']) then { they say nothing about the text }
    ReadLoose(Left, TTextEnd.Unknown, FIsSecret and not MatchStr(Left.NodeType, [V210_IDENT, V210_DOT, N_SUBSCRIPT]), FIsDoubt, nil);
end;

{ The loop over a list: each of its texts is in the variable. }
procedure TCodeFile.ReadForIn(const pNode: TTSNode);
begin
  var List:= pNode.ChildByField('iterable');
  var Item:= pNode.ChildByField('iterator');
  var Goal:= TTextEnd.Unknown;
  if Item.NodeType = 'varAssignDef' then
  begin
    var TypeName:= TypeOfNode(Item);
    var Path:= PathOf(List);
    Path:= if TypeName <> '' then TYPE_MARK + TypeName else if Path = A_MEMBER then '' else Path + ITEM_MARK;
    for var Part in V210Children(Item) do
      if Part.NodeType = V210_IDENT then
      begin
        Declare(Source(Part), Path);
        Goal:= TTextEnd.Named(NamesOf(Source(Part)));
      end;
  end
  else if Item.NodeType = V210_IDENT then
    Goal:= TTextEnd.Named(NamesOf(Source(Item)));
  for var Child in V210Children(pNode) do
    if V210Same(Child, List) then
      Read(Child, Goal)
    else if not V210Same(Child, Item) then
      Read(Child, TTextEnd.Unknown);
end;

{ Inside of it a name without a dot can belong to what the `with` names. }
procedure TCodeFile.ReadWith(const pNode: TTSNode);
begin
  var Body:= pNode.ChildByField(V210_F_BODY);
  for var Child in V210Children(pNode) do
    if Body.IsNull or not V210Same(Child, Body) then
      Read(Child, TTextEnd.Unknown);
  Inc(FWiths);
  try
    Read(Body, TTextEnd.Unknown);
  finally
    Dec(FWiths);
  end;
end;

{ pGoal: where the value of this expression goes. }
procedure TCodeFile.Read(const pNode: TTSNode; const pGoal: TTextEnd);
begin
  if pNode.IsNull then
    Exit;
  var Kind:= pNode.NodeType;
  if Kind = N_STRING then
    ReadText(pNode, pGoal, tkLiteral, '', '', NO_ITEM)
  else if Kind = V210_IDENT then
    ReadName(Source(pNode), pGoal)
  else if Kind = V210_BINARY then
    ReadBinary(pNode, pGoal)
  else if Kind = V210_CALL then
    ReadCall(pNode, pGoal)
  else if Kind = V210_ASSIGN then
    ReadAssignment(pNode)
  else if Kind = V210_DOT then
    ReadDot(pNode, pGoal)
  else if Kind = 'foreach' then
    ReadForIn(pNode)
  else if Kind = 'with' then
    ReadWith(pNode)
  else if (Kind = N_PARENS) or (Kind = N_BRACKETS) then
  begin
    for var Child in V210Children(pNode) do
      Read(Child, pGoal);
  end
  else if Kind = N_IF then
    ReadIf(pNode, pGoal)
  else if Kind = N_SUBSCRIPT then
  begin
    Read(pNode.ChildByField(V210_F_ENTITY), pGoal);
    for var Arg in V210Args(pNode) do
      ReadSecret(Arg, TTextEnd.Hidden(WHY_KEY), False);
  end
  else if Kind = 'declConsts' then
    ReadConsts(pNode)
  else if Kind = 'constInline' then
    ReadConst(pNode, tkConst)
  else if Kind = 'declVar' then
    ReadVar(pNode)
  else if Kind = V210_ROUTINE then
    ReadRoutine(pNode)
  else if Kind = N_HEAD then
  begin
    Enter(NameOfHead(pNode));
    ReadHead(pNode, False);
    Leave;
  end
  else if Kind = 'declType' then
    ReadType(pNode)
  else if Kind = 'declProp' then
    ReadProperty(pNode)
  else if Kind = 'declField' then
  begin
    for var Child in V210Children(pNode) do
      if Child.NodeType <> V210_IDENT then { to declare it is no use of it }
        Read(Child, TTextEnd.Unknown);
  end
  else if Kind = 'caseLabel' then
  begin
    for var Child in V210Children(pNode) do
      Read(Child, TTextEnd.Hidden(WHY_COMPARED));
  end
  else if Kind = 'rttiAttributes' then
  begin
    for var Item in V210Children(pNode) do
      for var Arg in V210Args(Item) do
        Read(Arg, TTextEnd.Hidden('attribute'));
  end
  else if Kind = 'moduleName' then
    FInTest:= FInTest or TRegEx.IsMatch(Source(pNode), '(?i)^(DUnitX\.|TestFramework$|TestInsight)')
  else if (Kind <> 'comment') and (Kind <> 'typeref') then
    ReadChildren(pNode);
end;

procedure TCodeFile.Run(const pSrc: TBytes; const pRoot: TTSNode);
begin
  FSrc:= pSrc;
  NoteFile(pRoot);
  Read(pRoot, TTextEnd.Unknown);
end;

{ ---------- the reasons of a text without a known end ---------- }

{ `NAME AS CODE`, `VALUES (:ID`, `where ID = :ID`, ` order by NAME` }
function IsSqlPart(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '\w AS \w|\bVALUES ?\(|[ (,=]:[A-Za-z_]\w*\b(?!:)|\b\w+ ?= ?(''?%[sd]|''?\{\d+\}''?|\d+)''? (AND|OR|and|or) |[A-Z_]{2,} IN \(') or
    TRegEx.IsMatch(pText, '(?i)^\s*(select\s+(\*|distinct\b|first\b|count\b|max\b|min\b|\w+(\.\w+)?\s*,)|from\s+\w+\s*(where|join|order|$)|where\s+\w+(\.\w+)?\s*(=|<|>|in\b|is\b|like\b)|' +
    'and\s+\(?\w+(\.\w+)?\s*(=|<|>)|(order|group)\s+by\b|(left|inner|right)\s+(outer\s+)?join\b|set\s+\w+\s*=|(create|alter|drop)\s+(table|view|index|trigger|procedure|domain|generator)\b)');
end;

{ `yyyy-mm-dd hh:nn`, `#,##0.00` }
function IsNumberFormat(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '^([dmyhnszt]{1,4}|am/pm|[-/:. ,''#0])+$', [roIgnoreCase]) and TRegEx.IsMatch(pText, '(?i)dd|mm|yy|hh|nn|ss|[#0][.,]');
end;

{ A tag, a switch, a program line: `<b>`, `--output x`, `end;` }
function IsCode(const pText: string): Boolean;
begin
  var Text:= pText.Trim;
  Result:= TRegEx.IsMatch(Text, '^</?[A-Za-z!?][^>]*>?$|^(--?|/)[a-z][\w-]*([ =].*)?$|:=|^\w+=\S*$|^[\[{]"|^\\\w|^\(\?|^&#?\w+;$|^<[!?]|^[a-z-]+/[a-z-]+$|^0123456789');
end;

{ `Monday` and `Open...` can be a text, `abc`, `USD`, `x` in an unknown place mostly are none. }
function IsPlainWord(const pText: string): Boolean;
begin
  var Text:= pText.Trim;
  for var Ch in Text do
    if Ch > #127 then { names, keys and codes have plain letters; a word with others is written for people }
      Exit(False);
  Result:= TRegEx.IsMatch(Text, '^[A-Za-z0-9_$%@#*~^|\\/.,;:<>=+()\[\]{}"''-]+$') and not TRegEx.IsMatch(Text, '^[A-Z]?[a-z]{2,}(''[a-z]+)?[.:!?]+$|^[A-Z][a-z]+$|^[A-Z][a-z]+(-[A-Za-z]+)+[.:!?]*$');
end;

{ Four words of small letters in a row: no file name, but perhaps the text of a mail that is started with an address }
function IsProse(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '(\b[a-z]+ ){3}[a-z]+\b') and not pText.Contains('\');
end;

{ ---------- TCodeTextSource ---------- }

{ CalcDisplayString, FTitle, SMsgSaved: the name of what holds the text says that it is shown }
function HolderShows(const pFound: TFoundText): Boolean;
begin
  var Holders: TArray<string>:= [pFound.Row.Prop];
  for var Name in pFound.Goal.Names do
    Holders:= Holders + [LastPart(Name.Substring(Name.LastIndexOf(':') + 1))];
  Result:= TRegEx.IsMatch(string.Join(' ', Holders), '(?i)disp(lay|l)?|caption|title|label|hint|text(?!file)|msg|messag|prompt|header|descr|choices|string\[|str\[');
end;

{ Why a text is none when nothing shows it at a place that is known; '' = it can be one. }
function ReasonOfUnknown(const pFound: TFoundText): string;
begin
  if IsNumberFormat(pFound.Bare) then
    Result:= 'format of a number or date'
  else if IsCode(pFound.Bare) then
    Result:= 'code or switch'
  else if IsPlainWord(pFound.Bare) and not HolderShows(pFound) then
    Result:= 'one word, seen nowhere on the screen'
  else
    Result:= '';
end;

{ `ID = 3` filters data; `Text files` can be the name of a file type that is joined to a filter later }
function IsDataFilter(const pFound: TFoundText): Boolean;
begin
  if pFound.Bare.Contains('|') then
    Exit(False);
  Result:= (pFound.Goal.Kind = teShown) or not pFound.Bare.Trim.Contains(' ') or (pFound.Bare.IndexOfAny(['=', '<', '>']) >= 0);
end;

{ The last end of a text, corrected by what the text itself says. }
function GoalOf(const pFound: TFoundText; pWays: TTextWays): TTextEnd;
begin
  Result:= pWays.Final(pFound.Goal);
  var IsSentence:= pFound.Bare.Trim.Contains(' ');
  if Result.Kind = teHidden then
  begin
    { a caption in the `Name` of a record }
    if IsSentence and (Result.Why = WHY_NAME) or (IsProse(pFound.Bare) or pFound.EndsSentence) and (Result.Why = WHY_FILE) then
      Result:= TTextEnd.Unknown;
  end
  else if (Result.Kind = teShown) and not IsSentence and (pFound.Goal.Kind = teNamed) and pWays.IsHiddenOnce(pFound.Goal, WHY_FIELD) then
    Result:= TTextEnd.Hidden(WHY_FIELD); { the name of a column in an error message }
end;

{ Why a text is none for the user; '' = it is one, or can be. }
function ReasonOf(const pFound: TFoundText; const pGoal: TTextEnd): string;
const
  FEW_STEPS = 3;
begin
  var IsShown:= pGoal.Kind = teShown;
  var IsFilter:= IsShown and (pGoal.Why = SHOWN_FILTER);
  { `Images|*.bmp` alone looks like a file }
  Result:= if IsFilter and pFound.Bare.Contains('|') then '' else NoTextReason(pFound.Bare);
  if (Result = '') and not IsShown and IsSqlPart(pFound.Bare) then
    Result:= 'SQL';
  if (Result = '') and (pGoal.Kind = teHidden) then
    Result:= pGoal.Why;
  if (Result = '') and IsFilter and IsDataFilter(pFound) then
    Result:= 'filter of data';
  if (Result = '') and LooksLikeName(pFound.Bare.Trim) then
    Result:= 'looks like a name';
  if (Result = '') and pFound.InTest then
    Result:= 'test code';
  { a word that comes to an exception through a variable mostly is a part of its data; a long way can go through two things of one name }
  var IsData:= IsShown and ((pGoal.Steps > 0) and (pGoal.ExceptionClass <> '') or (pGoal.Steps > FEW_STEPS));
  if (Result = '') and ((pGoal.Kind = teUnknown) or IsData) then
    Result:= ReasonOfUnknown(pFound);
end;

{ `JAN|JANUARY|ENERO` in an array Tokens: the words a parser knows, which it copies into a Token }
function IsWordOfParser(const pFound: TFoundText): Boolean;
begin
  Result:= (pFound.Row.Kind = tkConst) and SameText(pFound.Row.Prop, 'Tokens[]') and TRegEx.IsMatch(pFound.Bare, '^[A-Za-z]+(\|[A-Za-z]+)+$');
end;

{ Is it a word that is given to something that holds a password, at once or over a constant, a variable or a parameter? }
function IsSecretWord(const pFound: TFoundText; const pGoal: TTextEnd; pWays: TTextWays): Boolean;
const
  MOST_STEPS = 3; { a longer way can go through two things of one name }
begin
  Result:= (pFound.Row.Kind <> tkResourceString) and CanBeSecret(pFound.Bare) and
    (pFound.IsSecret or not IsWordOfParser(pFound) and pWays.ComesTo(pFound.Goal, SECRET_REASON, if pGoal.Kind = teShown then 1 else MOST_STEPS));
end;

{ No way is certain: a word of it can come to a password. }
function CanArrive(const pFound: TFoundText; const pWays: TTextWays): Boolean;
begin
  Result:= pFound.IsDoubt or pWays.CanComeToSecret(pFound.Goal) or pWays.CanComeToSecret(TTextEnd.Named(pFound.Loose));
end;

{ Why a text that is not masked can be a password all the same; '' = nothing says so. }
function DoubtOf(const pFound: TFoundText; const pGoal: TTextEnd; pWays: TTextWays): string;
const
  SHORTEST = 3;
  MOST_STEPS = 3;
  MOST_LETTERS = 40;
begin
  Result:= '';
  var Text:= pFound.Bare.Trim;
  if (Text.Length < SHORTEST) or not TRegEx.IsMatch(Text, '[A-Za-z0-9]') or (pGoal.Kind = teShown) and Text.Contains(' ') or
    TRegEx.IsMatch(Text, '(?i)^(n[/_]a|true|false|yes|no(ne)?|null|nil|nan|default|unknown|[\d.,:%+-]{1,4})$') then
    Exit;
  var IsGiven:= pFound.IsSecret or pWays.ComesTo(pFound.Goal, SECRET_REASON, MOST_STEPS);
  if NamesSecret(Text) and EndsText('_' + Text, pFound.Row.Prop) then
    Exit; { fn_RSA_private_encrypt = 'RSA_private_encrypt' }
  var IsExplained:= (pGoal.Kind = teHidden) and not MatchStr(pGoal.Why, [WHY_KEY, WHY_COMPARED]);
  if IsGiven and (Text.Length <= MOST_LETTERS) then
    Result:= 'it is given to something that holds a password'
  else if CanBeSecret(Text) and not pFound.Joined and not IsExplained and CanArrive(pFound, pWays) then
    Result:= 'it can come to something that holds a password';
end;

{ `SBase + ' or attach %s'`: the end of a sentence is judged with its beginning. What the rule for unread texts takes for a password stays hidden. }
procedure MarkEndsOfSentences(const pTexts: TList<TFoundText>);
begin
  var Secrets:= TTextSecrets.Create;
  var Sentences:= TDictionary<string, Boolean>.Create;
  try
    for var One in pTexts do
      if (One.Row.Kind = tkConst) and IsProse(One.Bare) then
        for var Name in One.Goal.Names do
          Sentences.AddOrSetValue(Name, True);
    for var I:= 0 to pTexts.Count - 1 do
    begin
      var One:= pTexts[I];
      if not One.Bare.Trim.Contains(' ') or One.Bare.Contains('\') then
        Continue;
      for var Name in One.Parts do
        One.EndsSentence:= One.EndsSentence or Sentences.ContainsKey(Name);
      if One.EndsSentence and not Secrets.IsSecret(One.Bare, False) then
        pTexts[I]:= One;
    end;
  finally
    Sentences.Free;
    Secrets.Free;
  end;
end;

{ Numbers the texts without a name: the hash in the key changes with the text, the number does not. The texts of an array have theirs. }
procedure NumberTexts(const pTexts: TList<TFoundText>);
begin
  var Places:= TDictionary<string, Integer>.Create;
  try
    for var I:= 0 to pTexts.Count - 1 do
    begin
      var One:= pTexts[I];
      if (One.Row.Kind <> tkLiteral) and not One.Row.Key.Contains('[][]') then
        Continue;
      var Place:= One.Row.Key.Substring(0, One.Row.Key.LastIndexOf('#'));
      Places.TryGetValue(Place, One.Row.ItemNo);
      Inc(One.Row.ItemNo);
      Places.AddOrSetValue(Place, One.Row.ItemNo);
      pTexts[I]:= One;
    end;
  finally
    Places.Free;
  end;
end;

{ Decides whether it is a text of the user, when all files are read. }
procedure TCodeTextSource.Finish(var pFound: TFoundText; pWays: TTextWays);

  procedure AddNote(const pNote: string);
  begin
    pFound.Row.Note:= pFound.Row.Note + (if pFound.Row.Note = '' then '' else '; ') + pNote;
  end;

begin
  var Goal:= GoalOf(pFound, pWays);
  var Reason:= if IsSecretWord(pFound, Goal, pWays) then SECRET_REASON else ReasonOf(pFound, Goal);
  pFound.Row.NoText:= if (Reason = '') and pFound.IsOther then OTHER_BUILD else Reason;
  if Reason <> SECRET_REASON then
    pFound.Row.Doubt:= DoubtOf(pFound, Goal, pWays);
  if Reason <> '' then
    Exit;
  if Goal.Kind = teUnknown then
    AddNote('place on the screen not known')
  else if pFound.Row.Kind <> tkResourceString then
    AddNote('shown as: ' + Goal.Why);
end;

{ The unit as this build compiles it, then the texts of the branches it leaves out: their keys come last. }
procedure TCodeTextSource.ReadFile(const pPath: string; pNumber: Integer; const pFound: TList<TFoundText>; pWays: TTextWays; pNames: TTextNames);
var
  InFile, Others: TList<TFoundText>;

  procedure ReadVersion(pVersion: Integer; const pSrc: TBytes; const pRoot: TTSNode);
  begin
    InFile.Clear;
    var CodeFile:= TCodeFile.Create(pPath, pNumber, pVersion, InFile, pWays, pNames);
    try
      CodeFile.Run(pSrc, pRoot);
    finally
      CodeFile.Free;
    end;
  end;

  procedure AddSorted(const pTexts: TList<TFoundText>);
  begin
    pTexts.Sort;
    NumberTexts(pTexts);
    pFound.AddRange(pTexts);
  end;

begin
  var ByPlace:= TComparer<TFoundText>.Construct(
    function(const pLeft, pRight: TFoundText): Integer
    begin
      Result:= if pLeft.StartByte < pRight.StartByte then -1 else if pLeft.StartByte > pRight.StartByte then 1 else 0;
    end);
  InFile:= TList<TFoundText>.Create(ByPlace);
  Others:= TList<TFoundText>.Create(ByPlace);
  var Places:= TDictionary<Cardinal, Boolean>.Create;
  try
    var Parsed:= TAstParseCache.Get(pPath);
    if not Assigned(Parsed.Tree) then
      Exit;
    ReadVersion(0, Parsed.Src, Parsed.Tree.RootNode);
    AddSorted(InFile);
    var Versions:= OtherBranches(Parsed.RawSrc, Parsed.Src);
    for var I:= 0 to High(Versions) do
    begin
      var Tree:= ParseDelphiUtf8(Versions[I]);
      try
        ReadVersion(I + 1, Versions[I], Tree.RootNode);
      finally
        Tree.Free;
      end;
      for var One in InFile do
        if (Parsed.RawSrc[One.StartByte] <> Parsed.Src[One.StartByte]) and Places.TryAdd(One.StartByte, True) then
        begin
          var Other:= One;
          Other.IsOther:= True;
          Others.Add(Other);
        end;
    end;
    AddSorted(Others);
  finally
    Places.Free;
    Others.Free;
    InFile.Free;
  end;
end;

procedure TCodeTextSource.Collect(const pInput: TTextInput; const pTexts: TTextList);
begin
  var Ways:= TTextWays.Create;
  var Names:= TTextNames.Create;
  var Found:= TList<TFoundText>.Create;
  try
    for var I:= 0 to High(pInput.Files) do
    begin
      if not MatchText(ExtractFileExt(pInput.Files[I]), ['.pas', '.dpr', '.dpk', '.inc']) then
        Continue;
      ReadFile(pInput.Files[I], I, Found, Ways, Names);
      TAstParseCache.ClearAbove;
    end;
    var WhatIsMeant: TFindNames:=
      function(const pName: string): TArray<string>
      begin
        Result:= Names.Find(pName);
      end;
    Ways.Rename(WhatIsMeant, SECRET_REASON);
    for var I:= 0 to Found.Count - 1 do
    begin
      var One:= Found[I];
      One.Goal:= One.Goal.Renamed(WhatIsMeant);
      One.Parts:= RenamedAll(One.Parts, WhatIsMeant);
      One.Loose:= RenamedAll(One.Loose, WhatIsMeant);
      Found[I]:= One;
    end;
    Ways.Solve;
    MarkEndsOfSentences(Found);
    for var I:= 0 to Found.Count - 1 do
    begin
      var One:= Found[I];
      Finish(One, Ways);
      pTexts.Add(One.Row);
    end;
  finally
    Found.Free;
    Names.Free;
    Ways.Free;
  end;
end;

end.
