unit DRagLint.Refactor.MoveClassMember;

// ---------------------------------------------------------------------------
// move-member, slice 2 (2.2, F23): a class member (field, method, property) to another class -- the PLAN only.
// Nothing here writes a file; the verb (DRagLint.CLI.MoveMember, --to-class) writes through the compile gate.
//
// Two shapes, both leave every caller untouched:
// * pull-up: the target is an indexed ancestor of the member's class. The declaration (with its /// lines) moves into
//   the ancestor under its own visibility keyword; a method's implementation stays where it is and only its class
//   qualifier changes (TFoo.Bar -> TBase.Bar). Callers still reach it through inheritance.
// * delegate: the target is the type of a field of the member's class. The target gains the declaration (public) and
//   the body; the member's class keeps the method, whose body becomes one call through the field.
// Slice 3 (2.2, F23C) lets the target class live in another unit: a pull-up then moves the body too (into the
// ancestor's implementation), a delegate puts the body in the field type's unit. The target unit gains the uses
// entries the moved text needs -- interface for the declaration, implementation for the body -- through F20's
// PlanMoveMemberUses, which refuses an interface entry that closes a uses cycle. A private / protected member a user
// outside the target unit could no longer see refuses (visibility) unless the request widens it to public.
// Anything the index cannot prove is REFUSED with a named reason (TMoveMemberRefusal); the planner never guesses.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces, DRagLint.Refactor.MoveMember;

type
  /// <summary>One class-member move request.</summary>
  /// <remarks>Default(TMoveClassMemberRequest) plus Symbol and TargetClass is a complete request.</remarks>
  TMoveClassMemberRequest = record
    /// <summary>The member's qualified name: unit.TFoo.Member (a generic class may be written without its type
    /// parameters).</summary>
    Symbol: string;
    /// <summary>The class it moves to: TBar, or unit.TBar.</summary>
    TargetClass: string;
    /// <summary>Delegate mode only: the field of TFoo that holds the TBar; '' = the only field of that type.</summary>
    Via: string;
    /// <summary>--widen-visibility: a member whose visibility cannot be kept (strict private used by a member that
    /// stays; moved to another unit, private or protected with a user that could no longer see it) is declared public
    /// in the target, and the plan's Visibility names the change; False = such a move refuses with visibility.</summary>
    Widen: Boolean;
    /// <summary>Folders the plan may edit; empty = no bound. An edit outside them refuses the plan.</summary>
    Roots: TArray<string>;
  end;

/// <summary>Plans one move of a class member to another class, of the same unit or of another unit: reads the index
/// and the two source files, writes nothing.</summary>
/// <param name="pStore">The project index; must be a SQLite store (anything else refuses with mmrNoTarget).</param>
/// <param name="pRequest">The request.</param>
/// <returns>The plan (TargetClass and Mode set, TargetUnit empty), or a refusal with its reason. Every edit carries
/// the AtomGroup 'move-member:' + Symbol and is anchored.</returns>
/// <remarks>Refuses: a constructor, destructor or class method, and a field or property sent to a class that is not
/// an ancestor (unsupported-member); virtual / dynamic / abstract / override / reintroduce / message members and a
/// body that calls inherited (virtual-chain); published members and default-visibility members of a form unit
/// (published); a member a .dfm names (dfm-reference); default visibility, or a strict private member a staying
/// member uses, in a pull-up (visibility); a generic class on either side (generic-class); a target in the
/// implementation section of another unit or in a file that is not a unit (cross-unit); moved text that uses a member
/// that stays, Self, or a TObject method in a delegated body (self-use); a name the target, its ancestors or its
/// descendants already carry (name-clash); several fields of the target type without --via (ambiguous-via).
/// Across units also: moved text naming an implementation-section symbol, a program symbol, or a private / protected
/// member of a class outside the target's chain in another unit (not-visible); a uses entry of the target's interface
/// that closes a cycle (uses-cycle); a pull-up of a private or strict private member used outside the moved text, or
/// of a protected member used outside a method of a descendant of the target, from another unit (visibility, unless
/// pRequest.Widen: then it is declared public and the plan's Visibility says so). Callers are never edited. Not
/// thread-safe per store connection.</remarks>
function PlanMoveClassMember(const pStore: ISymbolStore; const pRequest: TMoveClassMemberRequest): TMoveMemberPlan;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils, System.Classes, System.StrUtils, System.IOUtils, System.Math, System.RegularExpressions, DRagLint.Core.DelphiName,
  System.Generics.Collections, System.Generics.Defaults,
  FireDAC.Comp.Client,
  DRagLint.Refactor.TextEdit, DRagLint.Refactor.ChangeSignature.Family, DRagLint.Refactor.RedundantCast, DRagLint.Storage.SQLite, DRagLint.Sql.WideBind;

const
  CModePullUp   = 'pull-up';
  CModeDelegate = 'delegate';
  CCrLf         = #13#10;
  CMaxDepth     = 64;
  CClassKind    = 'class';
  CIntfSection  = 'interface';
  CImplSection  = 'implementation';
  CPublic       = 'public';
  { the parent kinds whose children are members: reaching one needs no uses entry, only visibility }
  CMemberParents: array[0..2] of string = ('class', 'record', 'interface');
  CVirtualWords: array[0..5] of string = ('virtual', 'dynamic', 'abstract', 'override', 'reintroduce', 'message');
  CVisibilities: array[0..5] of string = ('strict private', 'strict protected', 'private', 'protected', 'public',
    'published');
  CFormExts: array[0..1] of string = ('.dfm', '.fmx');
  { what a body may name that the member's class has as a TObject: unqualified, it would bind to the target instead }
  CObjectMembers: array[0..19] of string = ('Free', 'Destroy', 'ClassName', 'ClassType', 'ClassParent', 'ClassInfo',
    'InheritsFrom', 'InstanceSize', 'FieldAddress', 'MethodAddress', 'MethodName', 'Dispatch', 'DefaultHandler',
    'FreeInstance', 'CleanupInstance', 'AfterConstruction', 'BeforeDestruction', 'Equals', 'GetHashCode', 'ToString');
  { first words that end a routine header in an implementation }
  CHeaderEnders: array[0..7] of string = ('begin', 'var', 'const', 'type', 'label', 'asm', 'procedure', 'function');
  CSymCols = 's.id, s.name, s.qualified_name, s.kind, COALESCE(s.modifiers, ''''), COALESCE(s.directives, ''''), ' +
    'COALESCE(s.signature, ''''), COALESCE(s.generic_params, ''''), s.file_id, COALESCE(s.impl_file_id, 0), ' +
    'COALESCE(s.vis_explicit, 0), COALESCE(s.is_virtual, 0), COALESCE(s.is_class_method, 0), s.start_line, ' +
    's.start_col, s.end_line, s.end_col, COALESCE(s.impl_start_line, 0), COALESCE(s.impl_end_line, 0), ' +
    'COALESCE(s.parent_id, 0)';

type
  /// <summary>One symbol row, as the planner reads it.</summary>
  TCmSym = record
    Id: Int64;
    Name: string;
    QName: string;
    Kind: string;
    Modifiers: string;
    Directives: string;
    Signature: string;
    Generics: string;
    FileId: Int64;
    ImplFileId: Int64;
    VisExplicit: Boolean;
    IsVirtual: Boolean;
    IsClassMethod: Boolean;
    StartLine: Integer;
    StartCol: Integer;
    EndLine: Integer;
    EndCol: Integer;
    ImplStart: Integer;
    ImplEnd: Integer;
    ParentId: Int64;
  end;

  /// <summary>One reference of the moved text with the symbol it resolves to, as CollectNeeds reads it.</summary>
  TCmRef = record
    Name: string;
    SymId: Int64;
    Line: Integer;
    QName: string;
    FileId: Int64;
    Section: string;
    ParentId: Int64;
    ParentKind: string;
    Modifiers: string;
    Path: string;
    ParentName: string;
  end;

  /// <summary>Raised inside the planner to stop with a refusal; never leaves PlanMoveClassMember.</summary>
  ECmRefused = class(Exception)
  public
    Why: TMoveMemberRefusal;
    constructor Create(pWhy: TMoveMemberRefusal; const pReason: string);
  end;

  /// <summary>One planning run: reads the index through one connection and the unit's text once.</summary>
  TCmPlanner = class  // dl:ok god-class@7302, high-response@7302 -- REVIEWED 2026-12-21 v210 INT21h: TCmPlanner is the one planner of move-member --to-class (pull-up, delegate, cross-unit uses, refusals); its steps share the parsed source state, splitting would pass it around; REVIEWED 2026-12-21 v210 INT21h: same planner: the response set is its step methods over one shared parse
  strict private
    FStore: ISymbolStore;
    FConn: TFDConnection;
    FReq: TMoveClassMemberRequest;
    FGroup: string;
    FMember: TCmSym;
    FSource: TCmSym;
    FTarget: TCmSym;
    FStaying: TList<Int64>;
    FMode: string;
    FVia: string;
    FOpenAncestor: string;
    FPath: string;
    FLines: TStringList;
    FMasked: TStringList;
    { the target class's file: the source file's text again when both live in one unit }
    FCrossUnit: Boolean;
    FTgtPath: string;
    FTgtLines: TStringList;
    FTgtMasked: TStringList;
    FTgtSection: string;
    FNewVis: string;
    FWidened: string;
    FNeeds: TList<TMoveMemberNeed>;
    FEdits: TList<TTextEdit>;
    function Query(const pSql: string; const pArgs: array of Variant): TFDQuery;
    function LineOf(pLine: Integer): string;
    function Place(pLine: Integer): string;
    function IsRoutine: Boolean;
    procedure FindMember;
    procedure FindSource;
    procedure FindTarget;
    function FirstAncestor(pClassId: Int64; out pName: string): Int64;
    procedure ChooseMode;
    procedure CheckReach;
    procedure CheckMember;
    function InMovedText(pFileId: Int64; pLine: Integer): Boolean;
    function StrictPrivateUser: string;
    function CrossUnitUser: string;
    procedure CheckVisibility;
    procedure AddNeed(pFileId: Int64; const pUnit: string; pUnitFileId: Int64; const pSection: string);
    function TargetChain: TList<Int64>;
    function NeedsNothing(const pRef: TCmRef): Boolean;
    procedure TakeRef(const pRef: TCmRef; pChain: TList<Int64>; const pSection: string);
    procedure AddUnresolvedNeeds(pInDecl, pInBody: Boolean; const pDeclSection: string);
    procedure CheckOrder;
    procedure CollectNeeds;
    function TargetBodyAnchor: Integer;
    procedure MoveBody(const pHeader: string; pFrom: Integer; pDelete: Boolean);
    procedure CheckClash;
    procedure CheckSelfUse;
    function FirstNameIn(pLo, pHi: Integer; const pNames: TArray<string>; out pLine: Integer): string;
    procedure LoadText;
    function DeclTextLo: Integer;
    function TargetEndLine: Integer;
    procedure AddEdit(const pPath: string; pKind: TTextEditKind; pLine, pEndLine: Integer; const pText, pExpect: string;
      pExpectLine: Integer);
    function Requalified(const pHeaderLine: string): string;
    procedure PlanPullUp;
    procedure PlanDelegate;
    procedure CheckRootsAndFresh;
    procedure CheckUnread;
  public
    constructor Create(const pStore: ISymbolStore; const pReq: TMoveClassMemberRequest);
    destructor Destroy; override;
    procedure Run(var pPlan: TMoveMemberPlan);
  end;

constructor ECmRefused.Create(pWhy: TMoveMemberRefusal; const pReason: string);
begin
  inherited Create(pReason);
  Why:= pWhy;
end;

{ Stops the plan with a refusal. }
procedure Refuse(pWhy: TMoveMemberRefusal; const pFmt: string; const pArgs: array of const); noreturn;
begin
  raise ECmRefused.Create(pWhy, Format(pFmt, pArgs));
end;

{ A name without its generic parameter lists: TFoo<T>.Bar -> TFoo.Bar. }
function StripGenerics(const pName: string): string;
begin
  Result:= TNameRegEx.Replace(pName, '<[^<>]*>', '');
end;

{ The visibility keyword of the member's modifiers. }
function VisibilityOf(const pModifiers: string): string;
begin
  Result:= '';
  for var V in CVisibilities do
    if ContainsText(pModifiers, V) then Exit(V);
end;

{ The text after the last dot. }
function LastPart(const pName: string): string;
begin
  var P:= LastDelimiter('.', pName);
  Result:= Copy(pName, P + 1, MaxInt);
end;

{ The first word of a trimmed, lowercased line. }
function FirstWord(const pText: string): string;
begin
  var I:= 1;
  while (I <= Length(pText)) and IsNameChar(pText[I]) do Inc(I);
  Result:= LowerCase(Copy(pText, 1, I - 1));
end;

{ The leading blanks of a line. }
function IndentOf(const pLine: string): string;
begin
  var I:= 1;
  while (I <= Length(pLine)) and CharInSet(pLine[I], [' ', #9]) do Inc(I);
  Result:= Copy(pLine, 1, I - 1);
end;

{ Blanks out string literals and comments of each line; pInBrace / pInParen carry a comment across lines. }
procedure MaskLines(pSrc, pDst: TStringList);
begin
  var InBrace:= False;
  var InParen:= False;
  for var Raw in pSrc do
  begin
    var S:= Raw;
    var I:= 1;
    var InStr:= False;
    while I <= Length(S) do
    begin
      if InBrace then
      begin
        if S[I] = '}' then InBrace:= False;
        S[I]:= ' ';
      end
      else if InParen then
      begin
        if (S[I] = '*') and (I < Length(S)) and (S[I + 1] = ')') then
        begin
          InParen:= False;
          S[I + 1]:= ' ';
        end;
        S[I]:= ' ';
      end
      else if InStr then
      begin
        if S[I] = '''' then InStr:= False;
        S[I]:= ' ';
      end
      else if S[I] = '''' then
      begin
        InStr:= True;
        S[I]:= ' ';
      end
      else if S[I] = '{' then
      begin
        InBrace:= True;
        S[I]:= ' ';
      end
      else if (S[I] = '(') and (I < Length(S)) and (S[I + 1] = '*') then
      begin
        InParen:= True;
        S[I]:= ' ';
      end
      else if (S[I] = '/') and (I < Length(S)) and (S[I + 1] = '/') then
      begin
        for var K:= I to Length(S) do S[K]:= ' ';
        Break;
      end;
      Inc(I);
    end;
    pDst.Add(S);
  end;
end;

{ TCmPlanner }

constructor TCmPlanner.Create(const pStore: ISymbolStore; const pReq: TMoveClassMemberRequest);
begin
  inherited Create;
  FStore:= pStore;
  FConn:= (pStore as TSQLiteSymbolStore).GetConnection;
  FReq:= pReq;
  FGroup:= 'move-member:' + pReq.Symbol;
  FStaying:= TList<Int64>.Create;
  FLines:= TStringList.Create;
  FMasked:= TStringList.Create;
  FTgtLines:= TStringList.Create;
  FTgtMasked:= TStringList.Create;
  FNeeds:= TList<TMoveMemberNeed>.Create;
  FEdits:= TList<TTextEdit>.Create;
end;

destructor TCmPlanner.Destroy;
begin
  FEdits.Free;
  FNeeds.Free;
  FTgtMasked.Free;
  FTgtLines.Free;
  FMasked.Free;
  FLines.Free;
  FStaying.Free;
  inherited Destroy;
end;

{ An open query; params are :a, :b, ... in order. The caller frees it. }
function TCmPlanner.Query(const pSql: string; const pArgs: array of Variant): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  try
    Result.Connection:= FConn;
    Result.SQL.Text:= pSql;
    for var I:= 0 to High(pArgs) do
      BindParam(Result.ParamByName(Chr(Ord('a') + I)), pArgs[I]);
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

{ A symbol row from the CSymCols column list. }
function ReadSym(pQ: TFDQuery): TCmSym;
begin
  Result.Id:= pQ.Fields[0].AsLargeInt;
  Result.Name:= pQ.Fields[1].AsString;
  Result.QName:= pQ.Fields[2].AsString;
  Result.Kind:= pQ.Fields[3].AsString;
  Result.Modifiers:= pQ.Fields[4].AsString;
  Result.Directives:= pQ.Fields[5].AsString;
  Result.Signature:= pQ.Fields[6].AsString;
  Result.Generics:= pQ.Fields[7].AsString;
  Result.FileId:= pQ.Fields[8].AsLargeInt;
  Result.ImplFileId:= pQ.Fields[9].AsLargeInt;
  Result.VisExplicit:= pQ.Fields[10].AsInteger <> 0;
  Result.IsVirtual:= pQ.Fields[11].AsInteger <> 0;
  Result.IsClassMethod:= pQ.Fields[12].AsInteger <> 0;
  Result.StartLine:= pQ.Fields[13].AsInteger;
  Result.StartCol:= pQ.Fields[14].AsInteger;
  Result.EndLine:= pQ.Fields[15].AsInteger;
  Result.EndCol:= pQ.Fields[16].AsInteger;
  Result.ImplStart:= pQ.Fields[17].AsInteger;
  Result.ImplEnd:= pQ.Fields[18].AsInteger;
  Result.ParentId:= pQ.Fields[19].AsLargeInt;
end;

function TCmPlanner.LineOf(pLine: Integer): string;
begin
  Result:= if InRange(pLine, 1, FLines.Count) then FLines[pLine - 1] else '';
end;

function TCmPlanner.Place(pLine: Integer): string;
begin
  Result:= Format('%s:%d', [ExtractFileName(FPath), pLine]);
end;

function TCmPlanner.IsRoutine: Boolean;
begin
  Result:= MatchText(FMember.Kind, ['method', 'function', 'procedure', 'constructor', 'destructor', 'operator']);
end;

procedure TCmPlanner.FindMember;
begin
  var Want:= StripGenerics(FReq.Symbol);
  var Q:= Query('SELECT ' + CSymCols + ', COALESCE(p.kind, ''''), COALESCE(p.qualified_name, '''') FROM symbols s ' +
    'LEFT JOIN symbols p ON p.id = s.parent_id WHERE s.name = :a COLLATE NOCASE AND s.kind NOT IN (''param'', ' +
    '''local_var'') ORDER BY s.file_id, s.start_line', [LastPart(Want)]);
  try
    var Rows:= 0;
    var Found:= 0;
    while not Q.Eof do
    begin
      if SameText(StripGenerics(Q.Fields[21].AsString) + '.' + Q.Fields[1].AsString, Want) then
      begin
        Inc(Rows);
        if Q.Fields[20].AsString = CClassKind then
        begin
          Inc(Found);
          FMember:= ReadSym(Q);
        end;
      end;
      Q.Next;
    end;
    if Rows = 0 then Refuse(mmrNoTarget, '%s: no symbol of that name in the index', [FReq.Symbol]);
    if Found = 0 then
      Refuse(mmrNotClassMember, '%s: not a field, method or property of a class (a unit-level symbol moves with ' +
        '--to-unit)', [FReq.Symbol]);
    if Found > 1 then Refuse(mmrAmbiguousTarget, '%s: %d members carry that name (overloads)', [FReq.Symbol, Found]);
  finally
    Q.Free;
  end;
end;

procedure TCmPlanner.FindSource;
begin
  var Q:= Query('SELECT ' + CSymCols + ', COALESCE(p.kind, '''') FROM symbols s LEFT JOIN symbols p ON ' +
    'p.id = s.parent_id WHERE s.id = :a', [FMember.ParentId]);
  try
    FSource:= ReadSym(Q);
    if not MatchText(Q.Fields[20].AsString, ['unit', 'program', 'library']) then
      Refuse(mmrUnparsedSite, '%s is declared inside another type; nested classes move in a later slice', [FSource.QName]);
  finally
    Q.Free;
  end;
end;

procedure TCmPlanner.FindTarget;
begin
  var Want:= StripGenerics(FReq.TargetClass);
  var Q:= Query('SELECT ' + CSymCols + ' FROM symbols s WHERE s.kind = :a AND s.name LIKE :b ORDER BY s.file_id, ' +
    's.start_line', [CClassKind, LastPart(Want) + '%']);
  try
    var Found:= 0;
    var Where: TArray<string>:= nil;
    while not Q.Eof do
    begin
      var S:= ReadSym(Q);
      { a forward declaration `TBar = class;` is one line and not the class }
      if (SameText(StripGenerics(S.Name), Want) or SameText(StripGenerics(S.QName), Want)) and (S.EndLine > S.StartLine) then
      begin
        Inc(Found);
        FTarget:= S;
        Where:= Where + [S.QName];
      end;
      Q.Next;
    end;
    if Found = 0 then Refuse(mmrNoTargetClass, '%s: no class of that name in the index', [FReq.TargetClass]);
    if Found > 1 then
      Refuse(mmrNoTargetClass, '%s: %d classes carry that name (%s); qualify it as unit.Class', [FReq.TargetClass,
        Found, string.Join(', ', Where)]);
  finally
    Q.Free;
  end;
  if FTarget.Id = FSource.Id then Refuse(mmrBadRequest, '%s already belongs to %s', [FReq.Symbol, FTarget.Name]);
end;

{ The indexed class ancestor of a class (0 = none in the index); pName = its name as written ('' = no heritage). }
function TCmPlanner.FirstAncestor(pClassId: Int64; out pName: string): Int64;
begin
  Result:= 0;
  pName:= '';
  var Q:= Query('SELECT COALESCE(ancestor_symbol_id, 0), ancestor_name, COALESCE(ancestor_kind, '''') FROM ' +
    'type_ancestors WHERE symbol_id = :a AND ordinal = 0', [pClassId]);
  try
    if Q.Eof or SameText(Q.Fields[2].AsString, 'interface') then Exit;
    pName:= Q.Fields[1].AsString;
    Result:= Q.Fields[0].AsLargeInt;
  finally
    Q.Free;
  end;
end;

procedure TCmPlanner.ChooseMode;
begin
  if (FSource.Generics <> '') or (FTarget.Generics <> '') then
    Refuse(mmrGenericClass, '%s or %s has type parameters; generic classes move in a later slice', [FSource.Name,
      FTarget.Name]);
  CheckReach;
  { pull-up: the target is on the class's ancestor chain; the classes passed on the way stay behind }
  FStaying.Add(FSource.Id);
  var Cur:= FSource.Id;
  for var Depth:= 1 to CMaxDepth do
  begin
    var AncName: string;
    var Anc:= FirstAncestor(Cur, AncName);
    if Anc = FTarget.Id then
    begin
      FMode:= CModePullUp;
      Exit;
    end;
    if Anc = 0 then
    begin
      if (AncName <> '') and not SameText(AncName, 'TObject') then FOpenAncestor:= AncName;
      Break;
    end;
    FStaying.Add(Anc);
    Cur:= Anc;
  end;
  { delegate: a field of the class holds the target }
  var Fields: TArray<string>:= nil;
  var Q:= Query('SELECT name, COALESCE(signature, '''') FROM symbols WHERE parent_id = :a AND kind = ''field'' ' +
    'ORDER BY start_line, start_col', [FSource.Id]);
  try
    while not Q.Eof do
    begin
      if SameText(StripGenerics(Trim(Q.Fields[1].AsString)), FTarget.Name) then Fields:= Fields + [Q.Fields[0].AsString];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  if FReq.Via <> '' then
  begin
    for var F in Fields do
      if SameText(F, FReq.Via) then FVia:= F;
    if FVia = '' then
      Refuse(mmrAmbiguousVia, '%s is not a field of %s of type %s (fields of that type: %s)', [FReq.Via, FSource.Name,
        FTarget.Name, (if Length(Fields) = 0 then 'none' else string.Join(', ', Fields))]);
  end
  else if Length(Fields) = 0 then
    Refuse(mmrNotRelated, '%s is neither an ancestor of %s nor the type of one of its fields', [FTarget.Name, FSource.Name])
  else if Length(Fields) > 1 then
    Refuse(mmrAmbiguousVia, '%s has %d fields of type %s (%s); name one with --via', [FSource.Name, Length(Fields),
      FTarget.Name, string.Join(', ', Fields)])
  else
    FVia:= Fields[0];
  FMode:= CModeDelegate;
end;

{ A target in another file must be a class the member's unit can see: declared in the interface of a unit. }
procedure TCmPlanner.CheckReach;
begin
  var Q:= Query('SELECT COALESCE(s.section, ''''), COALESCE(f.path, '''') FROM symbols s LEFT JOIN files f ON ' +
    'f.id = s.file_id WHERE s.id = :a', [FTarget.Id]);
  try
    if not Q.Eof then
    begin
      FTgtSection:= LowerCase(Q.Fields[0].AsString);
      FTgtPath:= Q.Fields[1].AsString;
    end;
  finally
    Q.Free;
  end;
  FCrossUnit:= FTarget.FileId <> FSource.FileId;
  if not FCrossUnit then Exit;
  if not SameText(ExtractFileExt(FTgtPath), '.pas') then
    Refuse(mmrCrossUnit, '%s is declared in %s, which is not a unit; no other unit can use it', [FTarget.QName,
      ExtractFileName(FTgtPath)]);
  if FTgtSection <> CIntfSection then
    Refuse(mmrCrossUnit, '%s is declared in the implementation section of %s; %s cannot see it', [FTarget.QName,
      ExtractFileName(FTgtPath), FSource.Name]);
end;

procedure TCmPlanner.CheckMember;
begin
  if MatchText(FMember.Kind, ['constructor', 'destructor', 'operator']) or FMember.IsClassMethod or
    ContainsText(FMember.Modifiers, 'class') then
    Refuse(mmrUnsupportedMember, '%s is a %s; constructors, destructors and class members stay in this slice',
      [FReq.Symbol, (if FMember.IsClassMethod then 'class method' else FMember.Kind)]);
  if (FMode = CModeDelegate) and not IsRoutine then
    Refuse(mmrUnsupportedMember, '%s is a %s; only a method can move to the class of a field (%s.%s)', [FReq.Symbol,
      FMember.Kind, FSource.Name, FVia]);
  var Dirs:= LowerCase(FMember.Directives);
  for var W in CVirtualWords do
    if FMember.IsVirtual or TNameRegEx.IsMatch(Dirs, '\b' + W + '\b') then
      Refuse(mmrVirtualChain, '%s is %s; moving it would change which method a virtual call reaches', [FReq.Symbol,
        (if TNameRegEx.IsMatch(Dirs, '\b' + W + '\b') then W else 'virtual')]);
  if ContainsText(FMember.Modifiers, 'published') then
    Refuse(mmrPublished, '%s is published; the streaming system and RTTI bind it by name in %s', [FReq.Symbol, FSource.Name]);
  var Path:= '';
  var Q:= Query('SELECT path FROM files WHERE id = :a', [FMember.FileId]);
  try
    if not Q.Eof then Path:= Q.Fields[0].AsString;
  finally
    Q.Free;
  end;
  for var Ext in CFormExts do
    if not FMember.VisExplicit and (Path <> '') and TFile.Exists(ChangeFileExt(Path, Ext)) then
      Refuse(mmrPublished, '%s has default visibility in a form unit (%s): the form reader binds it by name', [FReq.Symbol,
        ExtractFileName(ChangeFileExt(Path, Ext))]);
  Q:= Query('SELECT f.path, p.start_line, p.name FROM dfm_properties p JOIN files f ON f.id = p.file_id ' +
    'WHERE p.value_text = :a COLLATE NOCASE ORDER BY f.path, p.start_line LIMIT 1', [FMember.Name]);
  try
    if not Q.Eof then
      Refuse(mmrDfmReference, '%s: %s:%d names it (%s = %s); a streamed name stays in its class', [FReq.Symbol,
        ExtractFileName(Q.Fields[0].AsString), Q.Fields[1].AsInteger, Q.Fields[2].AsString, FMember.Name]);
  finally
    Q.Free;
  end;
  Q:= Query('SELECT f.path, o.start_line FROM dfm_objects o JOIN files f ON f.id = o.file_id ' +
    'WHERE o.name = :a COLLATE NOCASE ORDER BY f.path, o.start_line LIMIT 1', [FMember.Name]);
  try
    if not Q.Eof then
      Refuse(mmrDfmReference, '%s: %s:%d streams a component of that name', [FReq.Symbol,
        ExtractFileName(Q.Fields[0].AsString), Q.Fields[1].AsInteger]);
  finally
    Q.Free;
  end;
end;

procedure TCmPlanner.LoadText;
begin
  var Q:= Query('SELECT path FROM files WHERE id = :a', [FMember.FileId]);
  try
    if not Q.Eof then FPath:= Q.Fields[0].AsString;
  finally
    Q.Free;
  end;
  if not FCrossUnit then FTgtPath:= FPath;
  var Paths: TArray<string>:= [FPath, FTgtPath];
  for var Path in Paths do
    if (Path = '') or not TFile.Exists(Path) then
      Refuse(mmrCallerOutsideIndex, '%s: the index names this file but it is not on disk', [ExtractFileName(Path)]);
  FLines.Text:= TSourceFile.ReadAllText(FPath);
  MaskLines(FLines, FMasked);
  FTgtLines.Text:= if FCrossUnit then TSourceFile.ReadAllText(FTgtPath) else FLines.Text;
  MaskLines(FTgtLines, FTgtMasked);
end;

{ The first of pNames written as a whole word on lines pLo..pHi of the masked text, bare or behind `Self.`; '' when none is.
  The words of a line are taken once: a class with 2,000 members asked every line 4,000 times (2.11 REFACT311: 29 minutes). }
function TCmPlanner.FirstNameIn(pLo, pHi: Integer; const pNames: TArray<string>; out pLine: Integer): string;
begin
  pLine:= 0;
  Result:= '';
  var Words: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var L: Integer:= pLo to Min(pHi, FMasked.Count) do
    begin
      Words.Clear;
      for var Hit: TMatch in TNameRegEx.Matches(FMasked[L - 1], '\b(Self)\s*\.\s*&?(\w+)|(?<![\w.])(\w+)', [roIgnoreCase]) do
        for var I: Integer:= 1 to Hit.Groups.Count - 1 do
          if Hit.Groups[I].Success then Words.AddOrSetValue(LowerCase(Hit.Groups[I].Value), True);
      if Words.Count = 0 then Continue;
      for var N: string in pNames do
        if Words.ContainsKey(LowerCase(WithoutNameEscape(N))) then
        begin
          pLine:= L;
          Exit(N);
        end;
    end;
  finally
    Words.Free;
  end;
end;

{ A strict private member is invisible to the members that stay in the class once it lives in the ancestor: the first
  staying member that names it, as a reason; '' when none does. }
function TCmPlanner.StrictPrivateUser: string;
begin
  Result:= '';
  var Q:= Query('SELECT name, start_line, end_line, COALESCE(impl_start_line, 0), COALESCE(impl_end_line, 0) FROM symbols ' +
    'WHERE parent_id = :a AND id <> :b ORDER BY start_line', [FSource.Id, FMember.Id]);
  try
    while not Q.Eof do
    begin
      var L: Integer;
      if (FirstNameIn(Q.Fields[1].AsInteger, Q.Fields[2].AsInteger, [FMember.Name], L) <> '') or
        ((Q.Fields[3].AsInteger > 0) and (FirstNameIn(Q.Fields[3].AsInteger, Q.Fields[4].AsInteger, [FMember.Name], L) <> '')) then
        Exit(Format('%s is strict private and %s, which stays in %s, uses it (%s)', [FMember.Name, Q.Fields[0].AsString,
          FSource.Name, Place(L)]));
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ Is the line part of the text that moves (the declaration, and a routine's implementation)? }
function TCmPlanner.InMovedText(pFileId: Int64; pLine: Integer): Boolean;
begin
  Result:= (pFileId = FMember.FileId) and (InRange(pLine, FMember.StartLine, FMember.EndLine) or
    ((FMember.ImplStart > 0) and InRange(pLine, FMember.ImplStart, FMember.ImplEnd)));
end;

{ Pull-up across units: the first user that could not see the member once it is declared in the target's unit, as a
  reason; '' when every user still can. Private: any user outside the target unit. Protected: a user outside the
  target unit that is not inside a method of a descendant of the target. }
function TCmPlanner.CrossUnitUser: string;
begin
  Result:= '';
  if not MatchText(FNewVis, ['private', 'strict private', 'protected', 'strict protected']) then Exit;
  var IsProtected:= ContainsText(FNewVis, 'protected');
  { the target's indexed descendants: their methods may use a protected member of it }
  var Down:= TList<Int64>.Create;
  try
    Down.Add(FTarget.Id);
    var Next:= 0;
    while IsProtected and (Next < Down.Count) and (Down.Count < CMaxDepth * CMaxDepth) do
    begin
      var Q:= Query('SELECT symbol_id FROM type_ancestors WHERE ancestor_symbol_id = :a ORDER BY symbol_id', [Down[Next]]);
      try
        while not Q.Eof do
        begin
          if not Down.Contains(Q.Fields[0].AsLargeInt) then Down.Add(Q.Fields[0].AsLargeInt);
          Q.Next;
        end;
      finally
        Q.Free;
      end;
      Inc(Next);
    end;
    var Q:= Query('SELECT r.file_id, r.start_line, f.path FROM refs r JOIN files f ON f.id = r.file_id ' +
      'WHERE r.symbol_id = :a OR r.id IN (SELECT ref_id FROM call_edges WHERE target_symbol_id = :a) ' +
      'ORDER BY f.path, r.start_line, r.start_col', [FMember.Id]);
    try
      while not Q.Eof do
      begin
        var FileId:= Q.Fields[0].AsLargeInt;
        var Line:= Q.Fields[1].AsInteger;
        var Seen:= (FileId = FTarget.FileId) or InMovedText(FileId, Line);
        if not Seen and IsProtected then
        begin
          var M:= Query('SELECT parent_id FROM symbols WHERE COALESCE(NULLIF(impl_file_id, 0), file_id) = :a AND ' +
            'COALESCE(impl_start_line, 0) > 0 AND :b BETWEEN impl_start_line AND impl_end_line ORDER BY impl_start_line DESC',
            [FileId, Line]);
          try
            while not M.Eof and not Seen do
            begin
              Seen:= Down.Contains(M.Fields[0].AsLargeInt);
              M.Next;
            end;
          finally
            M.Free;
          end;
        end;
        if not Seen then
          Exit(Format('%s is %s and %s:%d uses it, where %s.%s in %s would not be visible', [FMember.Name, FNewVis,
            ExtractFileName(Q.Fields[2].AsString), Line, FTarget.Name, FMember.Name, ExtractFileName(FTgtPath)]));
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    Down.Free;
  end;
end;

procedure TCmPlanner.CheckVisibility;
begin
  FNewVis:= VisibilityOf(FMember.Modifiers);
  if FMode <> CModePullUp then Exit;
  if not FMember.VisExplicit then
    Refuse(mmrVisibility, '%s is declared before any visibility keyword; its visibility depends on $M and the class, ' +
      'so the planner cannot keep it', [FReq.Symbol]);
  var Blocker:= if ContainsText(FMember.Modifiers, 'strict private') then StrictPrivateUser else '';
  if (Blocker = '') and FCrossUnit then Blocker:= CrossUnitUser;
  if Blocker = '' then Exit;
  if not FReq.Widen then
    Refuse(mmrVisibility, '%s; pass --widen-visibility to declare it public in %s', [Blocker, FTarget.Name]);
  FWidened:= FNewVis + ' -> ' + CPublic;
  FNewVis:= CPublic;
end;

procedure TCmPlanner.CheckClash;
begin
  { the target, its indexed ancestors and every indexed descendant: a second member of the name would hide or clash }
  var Ids:= TList<Int64>.Create;
  try
    Ids.Add(FTarget.Id);
    var Cur:= FTarget.Id;
    for var Depth:= 1 to CMaxDepth do
    begin
      var AncName: string;
      Cur:= FirstAncestor(Cur, AncName);
      if (Cur = 0) or Ids.Contains(Cur) then Break;
      Ids.Add(Cur);
    end;
    var Next:= 0;
    var Down:= TList<Int64>.Create;
    try
      Down.Add(FTarget.Id);
      while Next < Down.Count do
      begin
        var Q:= Query('SELECT symbol_id FROM type_ancestors WHERE ancestor_symbol_id = :a ORDER BY symbol_id', [Down[Next]]);
        try
          while not Q.Eof do
          begin
            var D:= Q.Fields[0].AsLargeInt;
            if not Down.Contains(D) and (Down.Count < CMaxDepth * CMaxDepth) then
            begin
              Down.Add(D);
              if not Ids.Contains(D) then Ids.Add(D);
            end;
            Q.Next;
          end;
        finally
          Q.Free;
        end;
        Inc(Next);
      end;
    finally
      Down.Free;
    end;
    for var Id in Ids do
    begin
      var Q:= Query('SELECT qualified_name, start_line FROM symbols WHERE parent_id = :a AND name = :b COLLATE NOCASE ' +
        'AND id <> :c AND kind NOT IN (''param'', ''local_var'') LIMIT 1', [Id, FMember.Name, FMember.Id]);
      try
        if not Q.Eof then
          Refuse(mmrNameClash, '%s already declares %s (line %d)', [Q.Fields[0].AsString, FMember.Name, Q.Fields[1].AsInteger]);
      finally
        Q.Free;
      end;
    end;
  finally
    Ids.Free;
  end;
end;

procedure TCmPlanner.CheckSelfUse;
begin
  var L: Integer;
  if IsRoutine and (FirstNameIn(FMember.ImplStart, FMember.ImplEnd, ['inherited'], L) <> '') then
    Refuse(mmrVirtualChain, '%s calls inherited (%s); in %s it would reach another method', [FReq.Symbol, Place(L),
      FTarget.Name]);
  { the members of the classes that stay behind; a delegated body also loses Self and the TObject methods }
  var Names: TArray<string>:= nil;
  var Owners:= TDictionary<string, string>.Create;
  try
    for var Id in FStaying do
    begin
      var Q:= Query('SELECT s.name, p.name FROM symbols s JOIN symbols p ON p.id = s.parent_id WHERE s.parent_id = :a ' +
        'AND s.id <> :b AND s.name <> :c COLLATE NOCASE AND s.kind NOT IN (''param'', ''local_var'') ' +
        'ORDER BY s.start_line', [Id, FMember.Id, FMember.Name]);
      try
        while not Q.Eof do
        begin
          if not Owners.ContainsKey(LowerCase(Q.Fields[0].AsString)) then
          begin
            Names:= Names + [Q.Fields[0].AsString];
            Owners.Add(LowerCase(Q.Fields[0].AsString), 'stays in ' + Q.Fields[1].AsString);
          end;
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    end;
    if FMode = CModeDelegate then
    begin
      Names:= Names + ['Self'];
      Owners.AddOrSetValue('self', 'is the ' + FSource.Name + ' instance');
      for var N in CObjectMembers do
        if not Owners.ContainsKey(LowerCase(N)) then
        begin
          Names:= Names + [N];
          Owners.Add(LowerCase(N), 'would bind to the ' + FTarget.Name + ' instance');
        end;
    end;
    var Hit:= FirstNameIn(FMember.StartLine, FMember.EndLine, Names, L);
    if (Hit = '') and IsRoutine then
      Hit:= FirstNameIn(FMember.ImplStart + 1, FMember.ImplEnd, Names, L);
    if Hit <> '' then
      Refuse(mmrSelfUse, '%s uses %s, which %s (%s); it would not compile in %s', [FMember.Name, Hit,
        Owners[LowerCase(Hit)], Place(L), FTarget.Name]);
  finally
    Owners.Free;
  end;
  { an ancestor outside the index may give the class members the body names bare }
  if (FMode = CModeDelegate) and (FOpenAncestor <> '') and IsRoutine then
  begin
    var Q:= Query('SELECT name_text, start_line FROM refs WHERE file_id = :a AND start_line BETWEEN :b AND :c AND ' +
      'symbol_id IS NULL AND COALESCE(receiver_text, '''') = '''' AND name_text <> ''Result'' COLLATE NOCASE ' +
      'ORDER BY start_line, start_col LIMIT 1', [FMember.FileId, FMember.ImplStart + 1, FMember.ImplEnd]);
    try
      if not Q.Eof then
        Refuse(mmrSelfUse, '%s names %s (%s), which may be a member %s inherits from %s, which is not in the index',
          [FMember.Name, Q.Fields[0].AsString, Place(Q.Fields[1].AsInteger), FSource.Name, FOpenAncestor]);
    finally
      Q.Free;
    end;
  end;
end;

{ The first line of the declaration with the `///` lines directly above it; the declaration lines must hold nothing
  but the member. }
function TCmPlanner.DeclTextLo: Integer;
begin
  if Trim(Copy(LineOf(FMember.StartLine), 1, FMember.StartCol - 1)) <> '' then
    Refuse(mmrUnparsedSite, '%s shares its line with another declaration', [Place(FMember.StartLine)]);
  { 2.11: `A,` and `B: T` on two lines are one declaration }
  var Above:= FMember.StartLine - 1;
  while (Above > 1) and (Trim(FMasked[Above - 1]) = '') do Dec(Above);
  if (Above > 0) and Trim(FMasked[Above - 1]).EndsWith(',') then
    Refuse(mmrUnparsedSite, '%s shares its declaration with the name above it', [Place(FMember.StartLine)]);
  var Tail:= Trim(Copy(FMasked[FMember.EndLine - 1], FMember.EndCol, MaxInt));
  if Tail.Replace(';', '').Trim <> '' then
    Refuse(mmrUnparsedSite, '%s holds more than %s', [Place(FMember.EndLine), FMember.Name]);
  Result:= FMember.StartLine;
  while StartsStr('///', Trim(LineOf(Result - 1))) do Dec(Result);
end;

{ The target class's `end;` line (in the target's file). }
function TCmPlanner.TargetEndLine: Integer;
begin
  Result:= FTarget.EndLine;
  if not InRange(Result, 1, FTgtMasked.Count) or
    not TNameRegEx.IsMatch(Trim(FTgtMasked[Result - 1]), '^end\s*;?$', [roIgnoreCase]) then
    Refuse(mmrUnparsedSite, '%s:%d: the end of %s shares its line with something else', [ExtractFileName(FTgtPath), Result,
      FTarget.Name]);
end;

procedure TCmPlanner.AddEdit(const pPath: string; pKind: TTextEditKind; pLine, pEndLine: Integer; const pText,
  pExpect: string; pExpectLine: Integer);
begin
  var E:= Default(TTextEdit);
  E.FilePath:= pPath;
  E.Kind:= pKind;
  E.Line:= pLine;
  E.EndLine:= pEndLine;
  E.Text:= pText;
  E.ExpectText:= pExpect;
  E.ExpectLine:= pExpectLine;
  E.Owner:= FGroup;
  E.AtomGroup:= FGroup;
  FEdits.Add(E);
end;

{ An implementation header line with TFoo.Bar requalified as TBar.Bar. }
function TCmPlanner.Requalified(const pHeaderLine: string): string;
begin
  var Rx:= NamePattern('\b' + TRegEx.Escape(FSource.Name) + '(\s*\.\s*' + TRegEx.Escape(FMember.Name) + '\b)');
  if not TNameRegEx.IsMatch(pHeaderLine, Rx, [roIgnoreCase]) then
    Refuse(mmrUnparsedSite, '%s: the implementation header does not read %s.%s', [Place(FMember.ImplStart), FSource.Name,
      FMember.Name]);
  Result:= TNameRegEx.Replace(pHeaderLine, Rx, FTarget.Name + '$1', [roIgnoreCase]);
end;

{ The routine needs an implementation in this file. }
procedure CheckImpl(const pMember: TCmSym; const pPlace: string);
begin
  if pMember.ImplStart = 0 then Refuse(mmrUnparsedSite, '%s has no implementation in the index', [pPlace]);
  if (pMember.ImplFileId <> 0) and (pMember.ImplFileId <> pMember.FileId) then
    Refuse(mmrUnparsedSite, '%s is implemented in another file (an include)', [pPlace]);
end;

{ The unit name of a file: its name without folder and extension. }
function UnitOfPath(const pPath: string): string;
begin
  Result:= ChangeFileExt(ExtractFileName(pPath), '');
end;

{ The first word of a trimmed, lowercased line, a trailing dot kept ('end.'). }
function AnchorWord(const pLine: string): string;
begin
  var S:= LowerCase(Trim(pLine));
  var I:= 1;
  while (I <= Length(S)) and (IsNameChar(S[I]) or (S[I] = '.')) do Inc(I);
  Result:= Copy(S, 1, I - 1);
end;

procedure TCmPlanner.AddNeed(pFileId: Int64; const pUnit: string; pUnitFileId: Int64; const pSection: string);
begin
  var N: TMoveMemberNeed;
  N.FileId:= pFileId;
  N.UnitName:= pUnit;
  N.UnitFileId:= pUnitFileId;
  N.Section:= pSection;
  FNeeds.Add(N);
end;

{ The target's class and its indexed ancestors: what the moved text reaches of them it reaches by inheritance. The
  caller frees the list. }
function TCmPlanner.TargetChain: TList<Int64>;
begin
  Result:= TList<Int64>.Create;
  Result.Add(FTarget.Id);
  var Cur:= FTarget.Id;
  for var Depth:= 1 to CMaxDepth do
  begin
    var AncName: string;
    Cur:= FirstAncestor(Cur, AncName);
    if (Cur = 0) or Result.Contains(Cur) then Break;
    Result.Add(Cur);
  end;
end;

{ A reference that needs nothing: the member itself, its parameters and locals, the class qualifier of its
  implementation header, or a symbol of the target's own unit. }
function TCmPlanner.NeedsNothing(const pRef: TCmRef): Boolean;
begin
  var Own:= (pRef.SymId = FMember.Id) or (pRef.ParentId = FMember.Id) or
    StartsText(LowerCase(FMember.QName) + '.', pRef.QName);
  var Qualifier:= (pRef.SymId = FSource.Id) and (pRef.Line = FMember.ImplStart);
  Result:= Own or Qualifier or (pRef.FileId = FTarget.FileId);
end;

{ One resolved reference of the moved text: a uses need of the target's unit, nothing, or a refusal. }
procedure TCmPlanner.TakeRef(const pRef: TCmRef; pChain: TList<Int64>; const pSection: string);
begin
  if NeedsNothing(pRef) then Exit;
  var At:= Format('%s:%d', [ExtractFileName(pRef.Path), pRef.Line]);
  if MatchText(pRef.ParentKind, CMemberParents) then
  begin
    { a member: no uses entry, but private / protected ones of a class outside the target's chain stay behind }
    var Hidden:= ContainsText(pRef.Modifiers, 'private') or ContainsText(pRef.Modifiers, 'protected');
    if Hidden and not pChain.Contains(pRef.ParentId) then
      Refuse(mmrNotVisible, '%s names %s.%s (%s), %s; %s in %s cannot see it', [FReq.Symbol, pRef.ParentName,
        pRef.Name, At, VisibilityOf(pRef.Modifiers), FTarget.Name, ExtractFileName(FTgtPath)]);
    Exit;
  end;
  if SameText(pRef.Section, CImplSection) then
    Refuse(mmrNotVisible, '%s names %s (%s), declared in the implementation section of %s; %s cannot see it',
      [FReq.Symbol, pRef.Name, At, UnitOfPath(pRef.Path), ExtractFileName(FTgtPath)]);
  if SameText(ExtractFileExt(pRef.Path), '.dpr') then
    Refuse(mmrNotVisible, '%s names %s, declared in the program %s; a unit cannot use a program', [FReq.Symbol, pRef.Name,
      ExtractFileName(pRef.Path)]);
  if not SameText(ExtractFileExt(pRef.Path), '.pas') then
    Refuse(mmrUnparsedSite, '%s names %s, declared in %s (not a unit); the planner cannot name its unit', [FReq.Symbol,
      pRef.Name, ExtractFileName(pRef.Path)]);
  AddNeed(FTarget.FileId, UnitOfPath(pRef.Path), pRef.FileId, pSection);
end;

{ An unresolved name may come from any library unit the member's unit uses there: the target gains the ones it lacks
  (F20's compile-safe superset). }
procedure TCmPlanner.AddUnresolvedNeeds(pInDecl, pInBody: Boolean; const pDeclSection: string);
begin
  if not (pInDecl or pInBody) then Exit;
  var Q:= Query('SELECT unit_name, LOWER(section) FROM unit_uses WHERE file_id = :a AND target_file_id IS NULL ' +
    'ORDER BY start_line, start_col', [FMember.FileId]);
  try
    while not Q.Eof do
    begin
      var Sec:= Q.Fields[1].AsString;
      if (Sec = CIntfSection) and pInDecl then AddNeed(FTarget.FileId, Q.Fields[0].AsString, 0, pDeclSection)
      else if (Sec = CIntfSection) or ((Sec = CImplSection) and pInBody) then
        AddNeed(FTarget.FileId, Q.Fields[0].AsString, 0, CImplSection);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ A declaration sees what stands above it only: what the member's declaration names must stand above the target class. }
procedure TCmPlanner.CheckOrder;
begin
  var Q:= Query('SELECT r.name_text, d.start_line FROM refs r JOIN symbols d ON d.id = r.symbol_id JOIN symbols p ON p.id = d.parent_id ' +
    'WHERE r.file_id = :a AND r.start_line BETWEEN :b AND :c AND d.file_id = :d AND p.kind = ''unit'' AND d.id <> :e AND d.start_line > :f ' +
    'AND NOT EXISTS (SELECT 1 FROM symbols x WHERE x.file_id = d.file_id AND x.parent_id = d.parent_id AND x.name = d.name COLLATE NOCASE ' +
    'AND x.start_line < :f) ORDER BY r.start_line, r.start_col LIMIT 1',
    [FMember.FileId, FMember.StartLine, FMember.EndLine, FTarget.FileId, FTarget.Id, FTarget.StartLine]);
  try
    if not Q.Eof then
      Refuse(mmrNotVisible, '%s names %s, declared below %s (%s:%d); a declaration sees only what stands above it', [FReq.Symbol,
        Q.Fields[0].AsString, FTarget.Name, ExtractFileName(FTgtPath), Q.Fields[1].AsInteger]);
  finally
    Q.Free;
  end;
end;

{ Across units: what the moved text names. A unit-level symbol of another unit becomes a uses entry of the target's
  unit (interface for the declaration, implementation for the body); what that unit could not see refuses. A delegate
  also needs the member's unit to see the target's (met when the field's type resolves; the need is then dropped). }
procedure TCmPlanner.CollectNeeds;
begin
  if not FCrossUnit then Exit;
  var DeclSec:= if FTgtSection = CImplSection then CImplSection else CIntfSection;
  var BodyLo:= if IsRoutine then FMember.ImplStart else 0;
  var BodyHi:= if IsRoutine then FMember.ImplEnd else 0;
  var UnresolvedDecl:= False;
  var UnresolvedBody:= False;
  var Chain:= TargetChain;
  try
    var Q:= Query('SELECT r.name_text, COALESCE(r.symbol_id, 0), r.start_line, COALESCE(d.qualified_name, ''''), ' +
      'COALESCE(d.file_id, 0), COALESCE(d.section, ''''), COALESCE(d.parent_id, 0), COALESCE(p.kind, ''''), ' +
      'COALESCE(d.modifiers, ''''), COALESCE(f.path, ''''), COALESCE(p.name, '''') FROM refs r ' +
      'LEFT JOIN symbols d ON d.id = r.symbol_id LEFT JOIN symbols p ON p.id = d.parent_id ' +
      'LEFT JOIN files f ON f.id = d.file_id WHERE r.file_id = :a AND ((r.start_line BETWEEN :b AND :c) OR ' +
      '(r.start_line BETWEEN :d AND :e)) ORDER BY r.start_line, r.start_col',
      [FMember.FileId, FMember.StartLine, FMember.EndLine, BodyLo, BodyHi]);
    try
      while not Q.Eof do
      begin
        var R:= Default(TCmRef);
        R.Name:= Q.Fields[0].AsString;
        R.SymId:= Q.Fields[1].AsLargeInt;
        R.Line:= Q.Fields[2].AsInteger;
        R.QName:= Q.Fields[3].AsString;
        R.FileId:= Q.Fields[4].AsLargeInt;
        R.Section:= Q.Fields[5].AsString;
        R.ParentId:= Q.Fields[6].AsLargeInt;
        R.ParentKind:= Q.Fields[7].AsString;
        R.Modifiers:= Q.Fields[8].AsString;
        R.Path:= Q.Fields[9].AsString;
        R.ParentName:= Q.Fields[10].AsString;
        var InDecl:= InRange(R.Line, FMember.StartLine, FMember.EndLine);
        if R.SymId <> 0 then TakeRef(R, Chain, if InDecl then DeclSec else CImplSection)
        else if not SameText(R.Name, 'Result') then
          if InDecl then UnresolvedDecl:= True else UnresolvedBody:= True;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    Chain.Free;
  end;
  AddUnresolvedNeeds(UnresolvedDecl, UnresolvedBody, DeclSec);
  if FMode <> CModeDelegate then Exit;
  var S:= Query('SELECT COALESCE(section, '''') FROM symbols WHERE id = :a', [FSource.Id]);
  try
    AddNeed(FSource.FileId, UnitOfPath(FTgtPath), FTarget.FileId,
      if (not S.Eof) and SameText(S.Fields[0].AsString, CImplSection) then CImplSection else CIntfSection);
  finally
    S.Free;
  end;
end;

{ The target's line a moved body goes above: initialization / finalization, else the final end. }
function TCmPlanner.TargetBodyAnchor: Integer;
begin
  Result:= 0;
  var Impl:= 0;
  for var L:= 1 to FTgtMasked.Count do
  begin
    var W:= AnchorWord(FTgtMasked[L - 1]);
    if (W = CImplSection) and (Impl = 0) then Impl:= L
    else if ((W = 'initialization') or (W = 'finalization')) and (Impl > 0) then Exit(L);
  end;
  if Impl > 0 then
    for var L:= FTgtMasked.Count downto Impl + 1 do
      if StartsStr('end.', AnchorWord(FTgtMasked[L - 1])) then Exit(L);
  if Result = 0 then
    Refuse(mmrUnparsedSite, '%s: no implementation line or no final end.', [ExtractFileName(FTgtPath)]);
end;

{ Across units: the implementation -- pHeader, then the source lines pFrom..ImplEnd -- goes into the target's
  implementation; pDelete = the source loses ImplStart..ImplEnd (with the `///` lines above, and one blank line). }
procedure TCmPlanner.MoveBody(const pHeader: string; pFrom: Integer; pDelete: Boolean);
begin
  var Lo:= FMember.ImplStart;
  if pDelete then
    while StartsStr('///', Trim(LineOf(Lo - 1))) do Dec(Lo);
  var Text:= '';
  for var L:= Lo to FMember.ImplStart - 1 do Text:= Text + LineOf(L) + CCrLf;  // dl:ok concat-in-loop@c2da -- REVIEWED 2026-12-21 v210 INT21h: one moved member's own lines (a body of tens of lines), built once per plan
  Text:= Text + pHeader;
  for var L:= pFrom to FMember.ImplEnd do Text:= Text + CCrLf + LineOf(L);  // dl:ok concat-in-loop@bba4 -- REVIEWED 2026-12-21 v210 INT21h: one moved member's own lines (a body of tens of lines), built once per plan
  var Anchor:= TargetBodyAnchor;
  var Before:= if InRange(Anchor - 1, 1, FTgtLines.Count) and (Trim(FTgtLines[Anchor - 2]) = '') then '' else CCrLf;
  AddEdit(FTgtPath, tekInsertLines, Anchor - 1, 0, Before + Text + CCrLf, AnchorWord(FTgtLines[Anchor - 1]), Anchor);
  if not pDelete then Exit;
  var Hi:= FMember.ImplEnd;
  if (Trim(LineOf(Lo - 1)) = '') and (Trim(LineOf(Hi + 1)) = '') and InRange(Hi + 1, 1, FLines.Count) then Inc(Hi);
  AddEdit(FPath, tekDeleteLines, Lo, Hi, '', FMember.Name, FMember.ImplStart);
end;

procedure TCmPlanner.PlanPullUp;
begin
  var Lo:= DeclTextLo;
  var EndL:= TargetEndLine;
  var Text:= IndentOf(FTgtLines[EndL - 1]) + FNewVis;
  for var L:= Lo to FMember.EndLine do Text:= Text + CCrLf + LineOf(L);  // dl:ok concat-in-loop@d61d -- REVIEWED 2026-12-21 v210 INT21h: one moved member's declaration lines, built once per plan
  AddEdit(FPath, tekDeleteLines, Lo, FMember.EndLine, '', FMember.Name, FMember.StartLine);
  AddEdit(FTgtPath, tekInsertLines, EndL - 1, 0, Text, 'end', EndL);
  if not IsRoutine then Exit;
  CheckImpl(FMember, FReq.Symbol);
  var Old:= LineOf(FMember.ImplStart);
  if FCrossUnit then MoveBody(Requalified(Old), FMember.ImplStart + 1, True)
  else AddEdit(FPath, tekReplaceLines, FMember.ImplStart, FMember.ImplStart, Requalified(Old), Old, 0);
end;

{ The brackets a masked line opens less those it closes. }
function BracketsOf(const pLine: string): Integer;
begin
  Result:= pLine.CountChar('(') - pLine.CountChar(')');
end;

procedure TCmPlanner.PlanDelegate;
begin
  CheckImpl(FMember, FReq.Symbol);
  var Lo:= DeclTextLo;
  var EndL:= TargetEndLine;
  var Decl:= IndentOf(FTgtLines[EndL - 1]) + CPublic;
  for var L:= Lo to FMember.EndLine do Decl:= Decl + CCrLf + LineOf(L);  // dl:ok concat-in-loop@5a18 -- REVIEWED 2026-12-21 v210 INT21h: one moved member's declaration lines, built once per plan
  AddEdit(FTgtPath, tekInsertLines, EndL - 1, 0, Decl, 'end', EndL);
  { the header runs to the first line that starts a declaration block or the body; a var or const between the brackets is a parameter }
  var HeaderEnd:= FMember.ImplStart;
  var Depth:= BracketsOf(FMasked[HeaderEnd - 1]);
  while (HeaderEnd < FMember.ImplEnd) and ((Depth > 0) or not MatchText(FirstWord(Trim(FMasked[HeaderEnd])), CHeaderEnders)) do
  begin
    Inc(HeaderEnd);
    Inc(Depth, BracketsOf(FMasked[HeaderEnd - 1]));
  end;
  if (HeaderEnd >= FMember.ImplEnd) or not StartsText('end', Trim(LineOf(FMember.ImplEnd))) then
    Refuse(mmrUnparsedSite, '%s: the planner cannot find where the body of %s starts and ends', [Place(FMember.ImplStart),
      FMember.Name]);
  var Header:= Requalified(LineOf(FMember.ImplStart));
  for var L:= FMember.ImplStart + 1 to HeaderEnd do Header:= Header + CCrLf + LineOf(L);  // dl:ok concat-in-loop@8b87 -- REVIEWED 2026-12-21 v210 INT21h: the header lines of one routine, built once per plan
  { the call through the field, with the parameters in their order }
  var Args: TArray<string>:= nil;
  var Q:= Query('SELECT name FROM symbols WHERE parent_id = :a AND kind = ''param'' ORDER BY start_line, start_col',
    [FMember.Id]);
  try
    while not Q.Eof do
    begin
      Args:= Args + [Q.Fields[0].AsString];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  var Call:= FVia + '.' + FMember.Name + (if Length(Args) > 0 then '(' + string.Join(', ', Args) + ')' else '');
  var IsFunction:= FirstWord(Trim(FMasked[FMember.StartLine - 1])) = 'function';
  var Text:= 'begin' + CCrLf + '  ' + (if IsFunction then 'Result := ' else '') + Call + ';' + CCrLf + 'end;';
  if FCrossUnit then MoveBody(Header, HeaderEnd + 1, False)
  else
  begin
    Text:= Text + CCrLf + CCrLf + Header;
    for var L:= HeaderEnd + 1 to FMember.ImplEnd do Text:= Text + CCrLf + LineOf(L);  // dl:ok concat-in-loop@1429 -- REVIEWED 2026-12-21 v210 INT21h: one moved member's own lines, built once per plan
  end;
  AddEdit(FPath, tekReplaceLines, HeaderEnd + 1, FMember.ImplEnd, Text, LineOf(HeaderEnd + 1), 0);
end;

{ 2.13: what the moved text names is read from the references; text without rows could name what the target does not see. A use of a
  private member must be read too when the member leaves the place that may see it. }
procedure TCmPlanner.CheckUnread;
begin
  var Unread: string:= UnreadPartOf(FStore, FMember.FileId, FMember.StartLine, FMember.EndLine);
  if (Unread = '') and IsRoutine then Unread:= UnreadPartOf(FStore, FMember.FileId, FMember.ImplStart, FMember.ImplEnd);
  if Unread <> '' then Refuse(mmrUnparsedSite, '%s cannot move: %s, and the index does not know what it names', [FReq.Symbol, Unread]);
  if (FMode = CModeDelegate) or not FNewVis.Contains('private') or not (FCrossUnit or FNewVis.Contains('strict')) then Exit;
  for var Place: TCsPlace in UnreadUses(FConn, FMember.Name) do
    if Place.FileId = FMember.FileId then
      Refuse(mmrVisibility, '%s: %s at %s:%d %s', [FReq.Symbol, FMember.Name, ExtractFileName(Place.Path), Place.Line, Place.Why]);
end;

procedure TCmPlanner.CheckRootsAndFresh;
begin
  var Paths: TArray<string>:= [FPath];
  if FCrossUnit then Paths:= Paths + [FTgtPath];
  for var Path in Paths do
  begin
    if Length(FReq.Roots) > 0 then
    begin
      var Inside:= False;
      for var R in FReq.Roots do
        if StartsText(IncludeTrailingPathDelimiter(ExpandFileName(R)), ExpandFileName(Path)) then Inside:= True;
      if not Inside then
        Refuse(mmrCallerOutsideIndex, '%s lies outside the roots the plan may edit', [ExtractFileName(Path)]);
    end;
    if not IsFileCurrent(FStore, Path) then
      Refuse(mmrStaleFile, '%s changed since it was indexed; reindex, then plan again', [ExtractFileName(Path)]);
  end;
end;

procedure TCmPlanner.Run(var pPlan: TMoveMemberPlan);
begin
  if (Trim(FReq.Symbol) = '') or (Trim(FReq.TargetClass) = '') then
    Refuse(mmrBadRequest, 'a member and a target class are both required', []);
  FindMember;
  pPlan.Kind:= FMember.Kind;
  FindSource;
  FindTarget;
  ChooseMode;
  pPlan.Mode:= FMode;
  CheckMember;
  LoadText;
  { before any text check: a changed file would read as a shape the planner cannot parse }
  CheckRootsAndFresh;
  CheckVisibility;
  CheckClash;
  CheckSelfUse;
  CheckOrder;
  CheckUnread;
  CollectNeeds;
  if FMode = CModePullUp then PlanPullUp else PlanDelegate;
  pPlan.Visibility:= FWidened;
  pPlan.Edits:= FEdits.ToArray;
  PlanMoveMemberUses(FStore, FNeeds.ToArray, pPlan);
  if pPlan.Refused then raise ECmRefused.Create(pPlan.Refusal, pPlan.Reason);
  TArray.Sort<TTextEdit>(pPlan.Edits, TComparer<TTextEdit>.Construct(
    function(const pA, pB: TTextEdit): Integer
    begin
      Result:= CompareText(ExtractFileName(pA.FilePath), ExtractFileName(pB.FilePath));
      if Result = 0 then Result:= pA.Line - pB.Line;
      if Result = 0 then Result:= Ord(pA.Kind) - Ord(pB.Kind);
      if Result = 0 then Result:= pA.Col - pB.Col;
    end));
end;

function PlanMoveClassMember(const pStore: ISymbolStore; const pRequest: TMoveClassMemberRequest): TMoveMemberPlan;
begin
  Result:= Default(TMoveMemberPlan);
  Result.Symbol:= pRequest.Symbol;
  Result.TargetClass:= pRequest.TargetClass;
  if (pStore = nil) or (pStore is not TSQLiteSymbolStore) then
  begin
    Result.Refusal:= mmrNoTarget;
    Result.Reason:= 'no SQLite index';
    Exit;
  end;
  var Planner:= TCmPlanner.Create(pStore, pRequest);
  try
    try
      Planner.Run(Result);
    except
      on E: ECmRefused do
      begin
        Result.Refusal:= E.Why;
        Result.Reason:= E.Message;
        Result.Edits:= nil;
        Result.UsesAdded:= nil;
        Result.Visibility:= '';
      end;
    end;
  finally
    Planner.Free;
  end;
end;

end.
