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
// Slice 2 moves within one unit (the target class lives in the member's unit); anything the index cannot prove is
// REFUSED with a named reason (TMoveMemberRefusal); the planner never guesses.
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

/// <summary>Plans one move of a class member to another class of the same unit: reads the index and the source file,
/// writes nothing.</summary>
/// <param name="pStore">The project index; must be a SQLite store (anything else refuses with mmrNoTarget).</param>
/// <param name="pRequest">The request.</param>
/// <returns>The plan (TargetClass and Mode set, TargetUnit empty), or a refusal with its reason. Every edit carries
/// the AtomGroup 'move-member:' + Symbol and is anchored.</returns>
/// <remarks>Refuses: a constructor, destructor or class method, and a field or property sent to a class that is not
/// an ancestor (unsupported-member); virtual / dynamic / abstract / override / reintroduce / message members and a
/// body that calls inherited (virtual-chain); published members and default-visibility members of a form unit
/// (published); a member a .dfm names (dfm-reference); default visibility, or a strict private member a staying
/// member uses, in a pull-up (visibility); a generic class on either side (generic-class); a target in another unit
/// (cross-unit); moved text that uses a member that stays, Self, or a TObject method in a delegated body (self-use);
/// a name the target, its ancestors or its descendants already carry (name-clash); several fields of the target type
/// without --via (ambiguous-via). Not thread-safe per store connection.</remarks>
function PlanMoveClassMember(const pStore: ISymbolStore; const pRequest: TMoveClassMemberRequest): TMoveMemberPlan;

implementation

uses
  System.SysUtils, System.Classes, System.StrUtils, System.IOUtils, System.Math, System.RegularExpressions,
  System.Generics.Collections, System.Generics.Defaults,
  FireDAC.Comp.Client,
  DRagLint.Refactor.TextEdit, DRagLint.Refactor.RedundantCast, DRagLint.Storage.SQLite;

const
  CModePullUp   = 'pull-up';
  CModeDelegate = 'delegate';
  CCrLf         = #13#10;
  CMaxDepth     = 64;
  CClassKind    = 'class';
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

  /// <summary>Raised inside the planner to stop with a refusal; never leaves PlanMoveClassMember.</summary>
  ECmRefused = class(Exception)
  public
    Why: TMoveMemberRefusal;
    constructor Create(pWhy: TMoveMemberRefusal; const pReason: string);
  end;

  /// <summary>One planning run: reads the index through one connection and the unit's text once.</summary>
  TCmPlanner = class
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
    procedure CheckMember;
    procedure CheckVisibility;
    procedure CheckClash;
    procedure CheckSelfUse;
    function FirstNameIn(pLo, pHi: Integer; const pNames: TArray<string>; out pLine: Integer): string;
    procedure LoadText;
    function DeclTextLo: Integer;
    function TargetEndLine: Integer;
    procedure AddEdit(pKind: TTextEditKind; pLine, pEndLine: Integer; const pText, pExpect: string; pExpectLine: Integer);
    function Requalified(const pHeaderLine: string): string;
    procedure PlanPullUp;
    procedure PlanDelegate;
    procedure CheckRootsAndFresh;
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
procedure Refuse(pWhy: TMoveMemberRefusal; const pFmt: string; const pArgs: array of const);
begin
  raise ECmRefused.Create(pWhy, Format(pFmt, pArgs));
end;

{ A name without its generic parameter lists: TFoo<T>.Bar -> TFoo.Bar. }
function StripGenerics(const pName: string): string;
begin
  Result:= TRegEx.Replace(pName, '<[^<>]*>', '');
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
  while (I <= Length(pText)) and CharInSet(pText[I], ['a'..'z', 'A'..'Z', '0'..'9', '_']) do Inc(I);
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
  FEdits:= TList<TTextEdit>.Create;
end;

destructor TCmPlanner.Destroy;
begin
  FEdits.Free;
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
      Result.ParamByName(Chr(Ord('a') + I)).Value:= pArgs[I];
    Result.Open;  // dl:ok dataset-open-without-close@f8d5 -- REVIEWED 2026-12-21 F23: a query factory -- every caller frees the returned query in its own finally (Free closes it); the except frees it when Open raises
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
  if FTarget.FileId <> FSource.FileId then
    Refuse(mmrCrossUnit, '%s lives in another unit than %s; slice 2 moves within one unit', [FTarget.QName, FSource.Name]);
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
    if FMember.IsVirtual or TRegEx.IsMatch(Dirs, '\b' + W + '\b') then
      Refuse(mmrVirtualChain, '%s is %s; moving it would change which method a virtual call reaches', [FReq.Symbol,
        (if TRegEx.IsMatch(Dirs, '\b' + W + '\b') then W else 'virtual')]);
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
  if (FPath = '') or not TFile.Exists(FPath) then
    Refuse(mmrCallerOutsideIndex, '%s: the index names this file but it is not on disk', [ExtractFileName(FPath)]);
  FLines.Text:= TFile.ReadAllText(FPath);
  MaskLines(FLines, FMasked);
end;

{ The first of pNames written as a whole word on lines pLo..pHi of the masked text; '' when none is. }
function TCmPlanner.FirstNameIn(pLo, pHi: Integer; const pNames: TArray<string>; out pLine: Integer): string;
begin
  pLine:= 0;
  for var L:= pLo to Min(pHi, FMasked.Count) do
    for var N in pNames do
      if TRegEx.IsMatch(FMasked[L - 1], '(?<![\w.])' + TRegEx.Escape(N) + '\b', [roIgnoreCase]) or
        TRegEx.IsMatch(FMasked[L - 1], '\bSelf\s*\.\s*' + TRegEx.Escape(N) + '\b', [roIgnoreCase]) then
      begin
        pLine:= L;
        Exit(N);
      end;
  Result:= '';
end;

procedure TCmPlanner.CheckVisibility;
begin
  if FMode <> CModePullUp then Exit;
  if not FMember.VisExplicit then
    Refuse(mmrVisibility, '%s is declared before any visibility keyword; its visibility depends on $M and the class, ' +
      'so the planner cannot keep it', [FReq.Symbol]);
  if not ContainsText(FMember.Modifiers, 'strict private') then Exit;
  { a strict private member is invisible to the members that stay in the class once it lives in the ancestor }
  var Q:= Query('SELECT name, start_line, end_line, COALESCE(impl_start_line, 0), COALESCE(impl_end_line, 0) FROM symbols ' +
    'WHERE parent_id = :a AND id <> :b ORDER BY start_line', [FSource.Id, FMember.Id]);
  try
    while not Q.Eof do
    begin
      var L: Integer;
      if (FirstNameIn(Q.Fields[1].AsInteger, Q.Fields[2].AsInteger, [FMember.Name], L) <> '') or
        ((Q.Fields[3].AsInteger > 0) and (FirstNameIn(Q.Fields[3].AsInteger, Q.Fields[4].AsInteger, [FMember.Name], L) <> '')) then
        Refuse(mmrVisibility, '%s is strict private and %s, which stays in %s, uses it (%s)', [FMember.Name,
          Q.Fields[0].AsString, FSource.Name, Place(L)]);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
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
  var Tail:= Trim(Copy(FMasked[FMember.EndLine - 1], FMember.EndCol, MaxInt));
  if Tail.Replace(';', '').Trim <> '' then
    Refuse(mmrUnparsedSite, '%s holds more than %s', [Place(FMember.EndLine), FMember.Name]);
  Result:= FMember.StartLine;
  while StartsStr('///', Trim(LineOf(Result - 1))) do Dec(Result);
end;

{ The target class's `end;` line. }
function TCmPlanner.TargetEndLine: Integer;
begin
  Result:= FTarget.EndLine;
  if not TRegEx.IsMatch(Trim(FMasked[Result - 1]), '^end\s*;?$', [roIgnoreCase]) then
    Refuse(mmrUnparsedSite, '%s: the end of %s shares its line with something else', [Place(Result), FTarget.Name]);
end;

procedure TCmPlanner.AddEdit(pKind: TTextEditKind; pLine, pEndLine: Integer; const pText, pExpect: string;
  pExpectLine: Integer);
begin
  var E:= Default(TTextEdit);
  E.FilePath:= FPath;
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
  var Rx:= '\b' + TRegEx.Escape(FSource.Name) + '(\s*\.\s*' + TRegEx.Escape(FMember.Name) + '\b)';
  if not TRegEx.IsMatch(pHeaderLine, Rx, [roIgnoreCase]) then
    Refuse(mmrUnparsedSite, '%s: the implementation header does not read %s.%s', [Place(FMember.ImplStart), FSource.Name,
      FMember.Name]);
  Result:= TRegEx.Replace(pHeaderLine, Rx, FTarget.Name + '$1', [roIgnoreCase]);
end;

{ The visibility keyword of the member's modifiers. }
function VisibilityOf(const pModifiers: string): string;
begin
  Result:= '';
  for var V in CVisibilities do
    if ContainsText(pModifiers, V) then Exit(V);
end;

{ The routine needs an implementation in this file. }
procedure CheckImpl(const pMember: TCmSym; const pPlace: string);
begin
  if pMember.ImplStart = 0 then Refuse(mmrUnparsedSite, '%s has no implementation in the index', [pPlace]);
  if (pMember.ImplFileId <> 0) and (pMember.ImplFileId <> pMember.FileId) then
    Refuse(mmrUnparsedSite, '%s is implemented in another file (an include)', [pPlace]);
end;

procedure TCmPlanner.PlanPullUp;
begin
  var Lo:= DeclTextLo;
  var EndL:= TargetEndLine;
  var Indent:= IndentOf(LineOf(EndL));
  var Text:= Indent + VisibilityOf(FMember.Modifiers);
  for var L:= Lo to FMember.EndLine do Text:= Text + CCrLf + LineOf(L);
  AddEdit(tekDeleteLines, Lo, FMember.EndLine, '', FMember.Name, FMember.StartLine);
  AddEdit(tekInsertLines, EndL - 1, 0, Text, 'end', EndL);
  if IsRoutine then
  begin
    CheckImpl(FMember, FReq.Symbol);
    var Old:= LineOf(FMember.ImplStart);
    AddEdit(tekReplaceLines, FMember.ImplStart, FMember.ImplStart, Requalified(Old), Old, 0);
  end;
end;

procedure TCmPlanner.PlanDelegate;
begin
  CheckImpl(FMember, FReq.Symbol);
  var Lo:= DeclTextLo;
  var EndL:= TargetEndLine;
  var Decl:= IndentOf(LineOf(EndL)) + 'public';
  for var L:= Lo to FMember.EndLine do Decl:= Decl + CCrLf + LineOf(L);
  AddEdit(tekInsertLines, EndL - 1, 0, Decl, 'end', EndL);
  { the header runs to the first line that starts a declaration block or the body }
  var HeaderEnd:= FMember.ImplStart;
  while (HeaderEnd < FMember.ImplEnd) and not MatchText(FirstWord(Trim(FMasked[HeaderEnd])), CHeaderEnders) do
    Inc(HeaderEnd);
  if (HeaderEnd >= FMember.ImplEnd) or not StartsText('end', Trim(LineOf(FMember.ImplEnd))) then
    Refuse(mmrUnparsedSite, '%s: the planner cannot find where the body of %s starts and ends', [Place(FMember.ImplStart),
      FMember.Name]);
  var Header:= Requalified(LineOf(FMember.ImplStart));
  for var L:= FMember.ImplStart + 1 to HeaderEnd do Header:= Header + CCrLf + LineOf(L);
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
  var Text:= 'begin' + CCrLf + '  ' + (if IsFunction then 'Result := ' else '') + Call + ';' + CCrLf + 'end;' + CCrLf + CCrLf +
    Header;
  for var L:= HeaderEnd + 1 to FMember.ImplEnd do Text:= Text + CCrLf + LineOf(L);
  AddEdit(tekReplaceLines, HeaderEnd + 1, FMember.ImplEnd, Text, LineOf(HeaderEnd + 1), 0);
end;

procedure TCmPlanner.CheckRootsAndFresh;
begin
  if Length(FReq.Roots) > 0 then
  begin
    var Inside:= False;
    for var R in FReq.Roots do
      if StartsText(IncludeTrailingPathDelimiter(ExpandFileName(R)), ExpandFileName(FPath)) then Inside:= True;
    if not Inside then
      Refuse(mmrCallerOutsideIndex, '%s lies outside the roots the plan may edit', [ExtractFileName(FPath)]);
  end;
  if not IsFileCurrent(FStore, FPath) then
    Refuse(mmrStaleFile, '%s changed since it was indexed; reindex, then plan again', [ExtractFileName(FPath)]);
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
  if FMode = CModePullUp then PlanPullUp else PlanDelegate;
  FEdits.Sort(TComparer<TTextEdit>.Construct(
    function(const pA, pB: TTextEdit): Integer
    begin
      Result:= pA.Line - pB.Line;
      if Result = 0 then Result:= Ord(pA.Kind) - Ord(pB.Kind);
    end));
  pPlan.Edits:= FEdits.ToArray;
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
      end;
    end;
  finally
    Planner.Free;
  end;
end;

end.
