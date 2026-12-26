unit DRagLint.Diagnostics.LeakProof;

{ The proof behind the rule object-leak: the object is made here, and nobody else can come to own it.

  The escape lattice (TEscape) answers "is there a path on which the object stays open". That is a question about paths
  the program may never take, and about half of its answers were wrong. This unit asks the two questions whose answer does
  not depend on a condition:

    1. nothing that can run after the creation frees the object, stores it, returns it or hands it over;
    2. there is a way out of the routine to which EVERY path brings the object unhandled.

  Each use of the variable has to be understood for that: a member that is called must keep the object too, so the source
  of the member, of the constructor and of the class are read. What cannot be read is no proof. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  TreeSitter,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Analysis.Cfg,
  DRagLint.Analysis.Flow.Lattices;

type
  /// <summary>How code uses a member of an object: it calls it, reads it as a value or writes to it.</summary>
  TMemberUse = (muCall, muRead, muWrite);

  /// <summary>Answers from the sources of a class whether an object of it stays in the care of the code that made it.</summary>
  /// <remarks>Both indexes are read only. Answers are kept per class and member; one instance serves one unit. Not
  /// thread-safe.</remarks>
  TObjectCare = class
  strict private type
    TClassRef = record
      Store: ISymbolStore;
      Sym  : TSymbol;
    end;
    TChain = record
      Links   : TArray<TClassRef>;
      Complete: Boolean; { every ancestor up to TObject was found }
    end;
  strict private
    FStore   : ISymbolStore;
    FLibStore: ISymbolStore;
    FFileId  : Int64;
    FChains  : TDictionary<string, TArray<TChain>>;
    FTexts   : TDictionary<string, string>;
    FMembers : TDictionary<string, Boolean>;
    FSelfEnds: TDictionary<string, Boolean>;
    function ChainsOf(const ATypeName: string): TArray<TChain>;
    function ChainFrom(const AStore: ISymbolStore; const ASym: TSymbol): TChain;
    function TextOf(const AClass: TClassRef): string;
    function BodiesOf(const AClass: TClassRef; const AMethod: string): TArray<string>;
    function MemberAt(const AChain: TChain; const AName: string; AFrom: Integer; out AIndex: Integer): TSymbol;
    function Accessor(const AChain: TChain; const AName: string; AFrom: Integer; const AWord: string): string;
    function BodyKeeps(const AChain: TChain; const AMethod: string; AFrom, ADepth: Integer): Boolean;
    function KeepsIn(const AChain: TChain; const AMember: string; AUse: TMemberUse): Boolean;
    function HelperHas(const AMember: string): Boolean;
    function EndsItself(const AClass: TClassRef): Boolean;
  public
    /// <param name="AStore">Index of the project; must not be nil.</param>
    /// <param name="ALibStore">Index of the platform library; nil when there is none.</param>
    /// <param name="AFileId">The unit being checked, scope of the type names.</param>
    constructor Create(const AStore, ALibStore: ISymbolStore; AFileId: Int64);
    /// <summary>Frees the answers.</summary>
    destructor Destroy; override;
    /// <summary>True when the maker of a new object of this class has to free it: the class and all its ancestors are
    /// known, no constructor named ACtor hands Self to anybody, and no method of the class ends the object by itself.</summary>
    /// <param name="ATypeName">Class name as written at the constructor call.</param>
    /// <param name="ACtor">Name of the constructor.</param>
    /// <returns>False when the class is unknown or its source cannot be read.</returns>
    function MakerMustFree(const ATypeName, ACtor: string): Boolean;
    /// <summary>True when using this member neither frees the object nor gives anybody a reference to it.</summary>
    /// <param name="ATypeName">Class the object was made as.</param>
    /// <param name="AMember">Name of the member.</param>
    /// <param name="AUse">Called, read or written.</param>
    /// <returns>False when the member is unknown.</returns>
    function MemberKeeps(const ATypeName, AMember: string; AUse: TMemberUse): Boolean;
  end;

  /// <summary>What LeakProof found.</summary>
  TLeakProof = (
    /// <summary>No proof; the object may well be handled.</summary>
    lpNone,
    /// <summary>Nothing after the creation handles the object.</summary>
    lpNever,
    /// <summary>Every path to one way out of the routine brings the object unhandled.</summary>
    lpWayOut);

/// <summary>Proves that the object made by a constructor call in this routine is lost.</summary>
/// <param name="ACfg">Flow graph of the routine, predecessors computed.</param>
/// <param name="AVars">Variables of the routine.</param>
/// <param name="AIdx">Slot of the local that takes the object.</param>
/// <param name="ASrc">Source bytes of the unit.</param>
/// <param name="ACare">Knowledge about the classes; must not be nil.</param>
/// <param name="AOwns">Tells whether a routine keeps an argument; may be nil, then every argument is handed over.</param>
/// <param name="ALine">Line of the creation, or for lpWayOut the last line before the way out.</param>
/// <returns>lpNone when there is no proof.</returns>
/// <remarks>A mention of the variable outside the flow graph (nested routine, assembler, code that does not parse) is no
/// proof. The exception that leaves a routine from the middle of a statement is not a way out here.</remarks>
function LeakProof(ACfg: TCfg; AVars: TRoutineVarTable; AIdx: Integer; const ASrc: TBytes; ACare: TObjectCare;
  const AOwns: TCallArgOwns; out ALine: Integer): TLeakProof;

implementation

uses
  System.StrUtils,
  System.RegularExpressions,
  DRagLint.Core.Encoding;

const
  MAX_DEPTH = 3; { calls followed inside a class }
  { `Self` used without letting go of it: a member of Self, a comparison, the sender of an event, the owner reference of a
    part (`FItems := TItems.Create(Self)`), the copy protocol of TPersistent }
  HARMLESS_SELF = '\bAssignTo\s*\(\s*Self\s*\)|\bSelf\s*\.|(?:<>|=)\s*Self\b|\bSelf\s*(?:<>|=)|\bF?On\w+\s*\(\s*Self\b|\.Create\w*\s*\(\s*Self\s*\)|\bSelf\s+is\b|\bClassType\b';
  ENDS_SELF = '(?<![.\w])(?:Free|Release|Destroy|DisposeOf)\s*(?:;|\(\s*\)|\s(?:end|else|until)\b)|\bSelf\s*\.\s*(?:Free|Release|Destroy|DisposeOf)\b'
    + '|\bFreeAndNil\s*\(\s*Self\b|\bcaFree\b|\bFreeOnTerminate\s*:=|\bCM_RELEASE\b';
  OPTS: TRegExOptions = [roIgnoreCase, roMultiLine];

{ Pascal text without comments and string literals, so that a word found in it is code. }
function CodeOnly(const AText: string): string;
begin
  Result := TRegEx.Replace(AText, '''(?:[^''\r\n]|'''')*''|\{[^}]*\}|\(\*[\s\S]*?\*\)|//[^\r\n]*', ' ');
end;

function NodeStr(const N: TTSNode; const ASrc: TBytes): string;
begin
  Result := if N.IsNull then '' else TEncoding.UTF8.GetString(ASrc, Integer(N.StartByte), Integer(N.EndByte - N.StartByte));
end;

function ClassKey(const AClass: TSymbol; const AStore: ISymbolStore): string;
begin
  Result := AStore.GetFilePath(AClass.FileId) + '#' + LowerCase(AClass.Name);
end;

{ ----- TObjectCare ----- }

constructor TObjectCare.Create(const AStore, ALibStore: ISymbolStore; AFileId: Int64);
begin
  inherited Create;
  FStore    := AStore;
  FLibStore := ALibStore;
  FFileId   := AFileId;
  FChains   := TDictionary<string, TArray<TChain>>.Create;
  FTexts    := TDictionary<string, string>.Create;
  FMembers  := TDictionary<string, Boolean>.Create;
  FSelfEnds := TDictionary<string, Boolean>.Create;
end;

destructor TObjectCare.Destroy;
begin
  FSelfEnds.Free;
  FMembers.Free;
  FTexts.Free;
  FChains.Free;
  inherited;
end;

{ The class and its ancestors, nearest first. An ancestor the project index does not know is looked up in the library. }
function TObjectCare.ChainFrom(const AStore: ISymbolStore; const ASym: TSymbol): TChain;

  procedure Put(const AFrom: ISymbolStore; const AWhat: TSymbol);
  begin
    var Ref: TClassRef;
    Ref.Store := AFrom;
    Ref.Sym   := AWhat;
    Result.Links := Result.Links + [Ref];
  end;

  procedure Climb(const AFrom: ISymbolStore; const AWhat: TSymbol);
  begin
    Put(AFrom, AWhat);
    for var Up: TTypeAncestor in AFrom.GetTransitiveAncestors(AWhat.Id) do
    begin
      if Up.Resolved then
      begin
        var Sym: TSymbol := AFrom.GetSymbolById(Up.SymbolId);
        if Sym.Kind = skClass then Put(AFrom, Sym);
        Continue;
      end;
      if SameText(Up.Name, 'TObject') or TRegEx.IsMatch(Up.Name, '^(?:\w+\.)*I[A-Z]') then Continue;
      var Hits: Integer := 0;
      if Assigned(FLibStore) and (AFrom <> FLibStore) then
        for var Sym: TSymbol in FLibStore.FindSymbolsByExactName(Up.Name.Substring(Up.Name.LastIndexOf('.') + 1)) do
          if (Sym.Kind = skClass) and not Sym.IsHelper then
          begin
            Inc(Hits);
            if Hits = 1 then Climb(FLibStore, Sym);
          end;
      if Hits <> 1 then Result.Complete := False;
    end;
  end;

begin
  Result.Links    := nil;
  Result.Complete := True;
  Climb(AStore, ASym);
end;

{ The candidates for a type name: the one class the project resolves it to, else every class of that name in the library
  (TBitmap is one of the VCL and one of FMX); an answer has to hold for all of them. }
function TObjectCare.ChainsOf(const ATypeName: string): TArray<TChain>;
begin
  var Key: string := LowerCase(ATypeName);
  if FChains.TryGetValue(Key, Result) then Exit;
  Result := nil;
  var Bare: string := TRegEx.Replace(ATypeName, '<.*$', '').Trim;
  Bare := Bare.Substring(Bare.LastIndexOf('.') + 1);
  var Own: TSymbol := FStore.ResolveTypeNameToClass(Bare, FFileId);
  if (Own.Id > 0) and (Own.Kind = skClass) then Result := [ChainFrom(FStore, Own)]
  else if (Own.Id <= 0) and Assigned(FLibStore) then
    for var Sym: TSymbol in FLibStore.FindSymbolsByExactName(Bare) do
      if (Sym.Kind = skClass) and not Sym.IsHelper then Result := Result + [ChainFrom(FLibStore, Sym)];
  FChains.Add(Key, Result);
end;

function TObjectCare.TextOf(const AClass: TClassRef): string;
begin
  var Path: string := AClass.Store.GetFilePath(AClass.Sym.FileId);
  if FTexts.TryGetValue(Path, Result) then Exit;
  Result := '';
  if (Path <> '') and FileExists(Path) then Result := CodeOnly(TEncoding.ANSI.GetString(TSourceFile.ReadAllBytes(Path)));
  FTexts.Add(Path, Result);
end;

{ The bodies of all overloads of a method, code only. AMethod is a name or \w+ for every method. }
function TObjectCare.BodiesOf(const AClass: TClassRef; const AMethod: string): TArray<string>;
begin
  Result := nil;
  for var M: TMatch in TRegEx.Matches(TextOf(AClass), Format(
    '^[ \t]*(?:class[ \t]+)?(?:procedure|function|constructor|destructor)\s+(?:\w+(?:<[^>]*>)?\.)*%s(?:<[^>]*>)?\.%s\b[\s\S]*?^end[ \t]*;',
    [TRegEx.Escape(AClass.Sym.Name), AMethod]), OPTS) do
    Result := Result + [M.Value];
end;

function TObjectCare.MemberAt(const AChain: TChain; const AName: string; AFrom: Integer; out AIndex: Integer): TSymbol;
begin
  for var K: Integer := AFrom to High(AChain.Links) do
  begin
    Result := AChain.Links[K].Store.FindChildSymbolByName(AChain.Links[K].Sym.Id, AName);
    AIndex := K;
    if Result.Id > 0 then Exit;
  end;
  Result := Default(TSymbol);
  AIndex := -1;
end;

{ The routine or field behind `read` or `write` (AWord) of a property, from its declaration or the one it repeats; '' when
  none is written. }
function TObjectCare.Accessor(const AChain: TChain; const AName: string; AFrom: Integer; const AWord: string): string;
begin
  Result := '';
  var At: Integer := AFrom;
  repeat
    var Prop: TSymbol := MemberAt(AChain, AName, At, At);
    if (Prop.Id <= 0) or (Prop.Kind <> skProperty) then Exit;
    for var M: TMatch in TRegEx.Matches(TextOf(AChain.Links[At]), Format('\bproperty\s+%s\b[^;]*;', [TRegEx.Escape(AName)]), OPTS) do
    begin
      var Hit: TMatch := TRegEx.Match(M.Value, '\b' + AWord + '\s+(\w+)', OPTS);
      { several classes of one unit may have a property of this name: the one whose accessor this class has }
      var Ignored: Integer;
      if Hit.Success and (MemberAt(AChain, Hit.Groups[1].Value, At, Ignored).Id > 0) then Exit(Hit.Groups[1].Value);
    end;
    Inc(At);
  until At > High(AChain.Links);
end;

{ True when no body of AMethod, looked for from link AFrom on, lets go of Self or ends the object. Own methods it calls are
  followed; behind MAX_DEPTH calls the answer is True, a hand-over that deep belongs to the class's inner life. }
function TObjectCare.BodyKeeps(const AChain: TChain; const AMethod: string; AFrom, ADepth: Integer): Boolean;
var
  Bodies: TArray<string>;
  At    : Integer;
begin
  var Key: string := Format('%s#%s#%d', [ClassKey(AChain.Links[0].Sym, AChain.Links[0].Store), LowerCase(AMethod), AFrom]);
  if FMembers.TryGetValue(Key, Result) then Exit;
  FMembers.Add(Key, True); { a method that calls itself }
  Bodies := nil;
  At := AFrom - 1;
  while (Bodies = nil) and (At < High(AChain.Links)) do
  begin
    Inc(At);
    Bodies := BodiesOf(AChain.Links[At], AMethod);
  end;
  Result := Bodies <> nil;
  for var Body: string in Bodies do
  begin
    if not Result then Break;
    if TRegEx.IsMatch(Body, ENDS_SELF, OPTS) or TRegEx.IsMatch(TRegEx.Replace(Body, HARMLESS_SELF, ' ', OPTS), '\bSelf\b', OPTS) then
      Exit(False);
    if ADepth >= MAX_DEPTH then Continue;
    var Seen: string := ';' + LowerCase(AMethod) + ';';
    for var Call: TMatch in TRegEx.Matches(Body, '(?<![.\w])(inherited\s+)?([A-Za-z_]\w*)\s*(?=[(;])', OPTS) do
    begin
      var Name: string := Call.Groups[2].Value;
      if SameText(Name, 'inherited') then Name := AMethod;
      var Above: Boolean := SameText(Call.Groups[2].Value, 'inherited') or (Call.Groups[1].Length > 0);
      if not Above and Seen.Contains(';' + LowerCase(Name) + ';') then Continue;
      if not Above then Seen := Seen + LowerCase(Name) + ';';
      var Link: Integer;
      var Member: TSymbol := MemberAt(AChain, Name, if Above then At + 1 else 0, Link);
      if (Member.Id <= 0) or not (Member.Kind in [skMethod, skConstructor, skProcedure, skFunction]) then Continue;
      if (BodiesOf(AChain.Links[Link], Name) <> nil) and not BodyKeeps(AChain, Name, Link, ADepth + 1) then
      begin
        Result := False;
        Break;
      end;
    end;
  end;
  FMembers.AddOrSetValue(Key, Result);
end;

{ A class helper of the project declares a member of this name: which one a call means is not decided here. }
function TObjectCare.HelperHas(const AMember: string): Boolean;
begin
  Result := False;
  for var Sym: TSymbol in FStore.FindSymbolsByNameAnyCase(AMember) do
    if (Sym.ParentId > 0) and (Sym.Kind in [skMethod, skProperty]) and FStore.GetSymbolById(Sym.ParentId).IsHelper then Exit(True);
end;

{ True when a method of the class ends the object: `Free;` in a message handler, Action := caFree, FreeOnTerminate. The
  reference counting of an interfaced object runs only for somebody who got an interface, which is a hand-over seen
  elsewhere. }
function TObjectCare.EndsItself(const AClass: TClassRef): Boolean;
begin
  var Key: string := ClassKey(AClass.Sym, AClass.Store);
  if FSelfEnds.TryGetValue(Key, Result) then Exit;
  Result := False;
  for var Body: string in BodiesOf(AClass, '(?!_Release\b)\w+') do
    if TRegEx.IsMatch(Body, ENDS_SELF, OPTS) then
    begin
      Result := True;
      Break;
    end;
  FSelfEnds.Add(Key, Result);
end;

function TObjectCare.MakerMustFree(const ATypeName, ACtor: string): Boolean;
begin
  var Chains: TArray<TChain> := ChainsOf(ATypeName);
  Result := Chains <> nil;
  for var Chain: TChain in Chains do
  begin
    if not Chain.Complete then Exit(False);
    for var Link: TClassRef in Chain.Links do
      if TextOf(Link) = '' then Exit(False);
    var At: Integer;
    var Ctor: TSymbol := MemberAt(Chain, ACtor, 0, At);
    { no constructor of its own: the one of TObject }
    if (Ctor.Id > 0) and (BodiesOf(Chain.Links[At], ACtor) <> nil) and not BodyKeeps(Chain, ACtor, At, 0) then Exit(False);
    for var Link: TClassRef in Chain.Links do
      if not SameText(Link.Sym.Name, 'TObject') and EndsItself(Link) then Exit(False);
  end;
end;

function TObjectCare.KeepsIn(const AChain: TChain; const AMember: string; AUse: TMemberUse): Boolean;
begin
  var At: Integer;
  var Member: TSymbol := MemberAt(AChain, AMember, 0, At);
  if Member.Id <= 0 then Exit(False);
  if Member.Kind = skField then Exit(True);
  if Member.Kind = skProperty then
  begin
    var Acc: string := Accessor(AChain, AMember, At, if AUse = muWrite then 'write' else 'read');
    if Acc = '' then Exit(False);
    var AccAt: Integer;
    var Behind: TSymbol := MemberAt(AChain, Acc, 0, AccAt);
    Exit((Behind.Id > 0) and ((Behind.Kind = skField) or BodyKeeps(AChain, Acc, AccAt, 0)));
  end;
  if not (Member.Kind in [skMethod, skConstructor, skProcedure, skFunction]) then Exit(False);
  { a method read as a value: a parameterless function is called, anything else is a method pointer that keeps the object }
  if (AUse = muWrite) or (AUse = muRead) and not Member.Signature.Trim.StartsWith(':') then Exit(False);
  Result := BodyKeeps(AChain, AMember, At, 0);
end;

function TObjectCare.MemberKeeps(const ATypeName, AMember: string; AUse: TMemberUse): Boolean;
begin
  if MatchText(AMember, ['ClassName', 'ClassType', 'ClassNameIs', 'InheritsFrom', 'InstanceSize', 'ToString', 'GetHashCode', 'UnitName']) then Exit(True);
  var Chains: TArray<TChain> := ChainsOf(ATypeName);
  if (Chains = nil) or HelperHas(AMember) then Exit(False);
  for var Chain: TChain in Chains do
    if not KeepsIn(Chain, AMember, AUse) then Exit(False);
  Result := True;
end;

{ ----- LeakProof ----- }

type
  { what an item does to the object }
  TItemEffect = (ieNone, ieCreates, ieHandles, ieReplaces);

function LeakProof(ACfg: TCfg; AVars: TRoutineVarTable; AIdx: Integer; const ASrc: TBytes; ACare: TObjectCare;
  const AOwns: TCallArgOwns; out ALine: Integer): TLeakProof;
var
  TypeName: string;                      { class made at every creation; '' = none yet }
  Known   : Boolean;                     { every creation makes that class and leaves it to us }
  Seen    : TDictionary<Cardinal, Boolean>; { start of every mention inside the graph }
  Effects : TArray<TArray<TItemEffect>>;
  Reached : TArray<Boolean>;

  function IsVar(const N: TTSNode): Boolean;
  begin
    Result := (N.NodeType = 'identifier') and (AVars.IndexOfAt(NodeText(N, ASrc), Integer(N.StartByte)) = AIdx);
  end;

  { True when a mention below N lets go of the object. AWritten is the member path being assigned to, null elsewhere. }
  function LetsGo(const N, AWritten: TTSNode): Boolean;
  begin
    if N.IsNull then Exit(False);
    var K: string := N.NodeType;
    if K = 'identifier' then
    begin
      Result := IsVar(N);
      if Result then Seen.AddOrSetValue(N.StartByte, True);
      Exit;
    end;
    if K = 'exprDot' then
    begin
      var Left: TTSNode := N.ChildByField('lhs');
      if not IsVar(Left) then Exit(LetsGo(Left, AWritten));
      Seen.AddOrSetValue(Left.StartByte, True);
      var Up: TTSNode := N.Parent;
      var Use: TMemberUse := muRead;
      if not AWritten.IsNull and (AWritten.StartByte = N.StartByte) and (AWritten.EndByte = N.EndByte) then Use := muWrite
      else if (Up.NodeType = 'statement') or (Up.NodeType = 'exprCall') and (Up.ChildByField('entity').StartByte = N.StartByte) then Use := muCall
      else if (Up.NodeType = 'exprUnary') and (Up.ChildByField('operator').NodeType = 'kAt') then Exit(True);
      Exit(not ACare.MemberKeeps(TypeName, NodeStr(N.ChildByField('rhs'), ASrc).Trim, Use));
    end;
    if (K = 'exprSubscript') and IsVar(N.ChildByField('entity')) then
    begin
      { the default property: List[I] }
      Seen.AddOrSetValue(N.ChildByField('entity').StartByte, True);
      Result := False;
      for var I: Integer := 1 to N.NamedChildCount - 1 do
        if LetsGo(N.NamedChild(I), Default(TTSNode)) then Result := True;
      Exit;
    end;
    if K = 'exprCall' then
    begin
      var Callee: TTSNode := N.ChildByField('entity');
      Result := LetsGo(Callee, Default(TTSNode));
      var Args: TTSNode := N.ChildByField('args');
      if Args.IsNull then Exit;
      for var I: Integer := 0 to Args.NamedChildCount - 1 do
        if IsVar(Args.NamedChild(I)) then
        begin
          Seen.AddOrSetValue(Args.NamedChild(I).StartByte, True);
          if (Callee.NodeType <> 'identifier') or not Assigned(AOwns) or AOwns(NodeStr(Callee, ASrc).Trim, I) then Result := True;
        end
        else if LetsGo(ArgValueNode(Args.NamedChild(I)), Default(TTSNode)) then Result := True;
      Exit;
    end;
    Result := False;
    for var I: Integer := 0 to N.NamedChildCount - 1 do
      if LetsGo(N.NamedChild(I), AWritten) then Result := True;
  end;

  { `T.Create(..)` or `T.Create`: the type and the constructor. }
  procedure Constructed(const ARhs: TTSNode; out AType, ACtor: string);
  begin
    var Dot: TTSNode := ARhs;
    if Dot.NodeType = 'exprCall' then Dot := Dot.ChildByField('entity');
    AType := NodeStr(Dot.ChildByField('lhs'), ASrc).Trim;
    ACtor := NodeStr(Dot.ChildByField('rhs'), ASrc).Trim;
  end;

  function EffectOf(const AItem: TCfgItem): TItemEffect;
  begin
    if AItem.Opaque or AItem.WithEntity then
    begin
      { a with body: whose member a name is cannot be told here }
      Exit(if LetsGo(AItem.Node, Default(TTSNode)) or TRegEx.IsMatch(NodeStr(AItem.Node, ASrc), '\b' + AVars.Get(AIdx).Name + '\b', [roIgnoreCase])
        then ieHandles else ieNone);
    end;
    if AItem.Node.NodeType = 'identifier' then
    begin
      { the list of a for..in }
      if IsVar(AItem.Node) then Seen.AddOrSetValue(AItem.Node.StartByte, True);
      Exit(ieNone);
    end;
    if AItem.Node.NodeType <> 'assignment' then Exit(if LetsGo(AItem.Node, Default(TTSNode)) then ieHandles else ieNone);
    var Lhs: TTSNode := AItem.Node.ChildByField('lhs');
    var Rhs: TTSNode := AItem.Node.ChildByField('rhs');
    var Gone: Boolean := LetsGo(Rhs, Default(TTSNode));
    if AssignmentTargetIndex(AItem.Node, ASrc, AVars) <> AIdx then
    begin
      if LetsGo(Lhs, Lhs) then Gone := True;
      Exit(if Gone then ieHandles else ieNone);
    end;
    if IsVar(Lhs) then Seen.AddOrSetValue(Lhs.StartByte, True);
    if Gone then Exit(ieHandles);
    Result := if ExprIsConstructor(Rhs, ASrc) then ieCreates else ieReplaces;
  end;

  { The class of every creation. Two classes for one variable are no case for the member questions. }
  procedure ReadCreations;
  begin
    Known := True;
    TypeName := '';
    for var Block: TCfgBlock in ACfg.Blocks do
      for var Item: TCfgItem in Block.Items do
        if not Item.Opaque and (Item.Node.NodeType = 'assignment') and (AssignmentTargetIndex(Item.Node, ASrc, AVars) = AIdx)
           and ExprIsConstructor(Item.Node.ChildByField('rhs'), ASrc) then
        begin
          var Made, Ctor: string;
          Constructed(Item.Node.ChildByField('rhs'), Made, Ctor);
          if (TypeName <> '') and not SameText(TypeName, Made) or not ACare.MakerMustFree(Made, Ctor) then Known := False;
          TypeName := Made;
        end;
    if TypeName = '' then Known := False;
  end;

  { True when the routine mentions the variable where the graph has no item. }
  function MentionedElsewhere(const N: TTSNode): Boolean;
  begin
    var K: string := N.NodeType;
    if K = 'identifier' then Exit(IsVar(N) and not Seen.ContainsKey(N.StartByte));
    if StartsText('decl', K) or (K = 'varAssignDef') then Exit(False);
    Result := False;
    for var I: Integer := 0 to N.NamedChildCount - 1 do
    begin
      var Sub: TTSNode := N.NamedChild(I);
      if (K = 'exprDot') and (Sub.StartByte = N.ChildByField('rhs').StartByte) then Continue;
      if (K = 'exprArgNamed') and (Sub.StartByte <> N.ChildByField('value').StartByte) then Continue;
      if (Sub.NodeType = 'defProc') or (Sub.NodeType = 'lambda') or (Sub.NodeType = 'asm') or Sub.IsError then
      begin
        if TRegEx.IsMatch(NodeStr(Sub, ASrc), '\b' + AVars.Get(AIdx).Name + '\b', [roIgnoreCase]) then Exit(True);
      end
      else if MentionedElsewhere(Sub) then Exit(True);
    end;
  end;

  { No item that can run after item AFirst - 1 of ABlock handles the object before the variable gets another one. }
  function NothingHandles(ABlock, AFirst: Integer; ADone: TDictionary<Integer, Boolean>): Boolean;
  begin
    for var I: Integer := AFirst to High(Effects[ABlock]) do
      case Effects[ABlock][I] of
        ieHandles: Exit(False);
        ieCreates, ieReplaces: Exit(True);
      end;
    for var S: Integer in ACfg.Blocks[ABlock].Succ do
      if not ADone.ContainsKey(S) then
      begin
        ADone.Add(S, True);
        if not NothingHandles(S, 0, ADone) then Exit(False);
      end;
    Result := True;
  end;

  function NeverHandledFrom(out ACreateLine: Integer): Boolean;
  begin
    Result := False;
    for var B: Integer := 0 to ACfg.BlockCount - 1 do
      for var I: Integer := 0 to High(Effects[B]) do
        if Reached[B] and (Effects[B][I] = ieCreates) then
        begin
          var Done: TDictionary<Integer, Boolean> := TDictionary<Integer, Boolean>.Create;
          try
            if NothingHandles(B, I + 1, Done) then
            begin
              ACreateLine := Integer(ACfg.Blocks[B].Items[I].Node.StartPoint.Row) + 1;
              Exit(True);
            end;
          finally
            Done.Free;
          end;
        end;
  end;

  function OpenAfter(ABlock: Integer; AOpen: Boolean): Boolean;
  begin
    Result := AOpen;
    for var E: TItemEffect in Effects[ABlock] do
      case E of
        ieCreates            : Result := True;
        ieHandles, ieReplaces: Result := False;
      end;
  end;

  { A block in front of the exit that every path enters or leaves with the object open. Open starts as "yes" everywhere
    and only ever falls, so what stays is true on all paths. }
  function OpenWayOut(out ALastLine: Integer): Boolean;
  var
    Open: TArray<Boolean>;
  begin
    SetLength(Open, ACfg.BlockCount);
    for var B: Integer := 0 to High(Open) do Open[B] := B <> ACfg.EntryIdx;
    var Fell: Boolean := True;
    while Fell do
    begin
      Fell := False;
      for var B: Integer := 0 to High(Open) do
        if Reached[B] and not OpenAfter(B, Open[B]) then
          for var S: Integer in ACfg.Blocks[B].Succ do
            if Open[S] then
            begin
              Open[S] := False;
              Fell := True;
            end;
    end;
    Result := False;
    ALastLine := 0;
    for var P: Integer in ACfg.Blocks[ACfg.ExitIdx].Pred do
      if Reached[P] and not ACfg.Blocks[P].EndsProcess and OpenAfter(P, Open[P]) then
      begin
        var Last: Integer := ACfg.Blocks[P].Items.Count - 1;
        if Last >= 0 then ALastLine := Integer(ACfg.Blocks[P].Items[Last].Node.StartPoint.Row) + 1;
        Exit(True);
      end;
  end;

  procedure MarkReached(ABlock: Integer);
  begin
    if Reached[ABlock] then Exit;
    Reached[ABlock] := True;
    for var S: Integer in ACfg.Blocks[ABlock].Succ do MarkReached(S);
  end;

begin
  Result := lpNone;
  ALine  := 0;
  if ACfg.Skipped or AVars.Get(AIdx).Captured then Exit;
  ReadCreations;
  if not Known then Exit;
  Seen := TDictionary<Cardinal, Boolean>.Create;
  try
    SetLength(Effects, ACfg.BlockCount);
    SetLength(Reached, ACfg.BlockCount);
    MarkReached(ACfg.EntryIdx);
    for var B: Integer := 0 to ACfg.BlockCount - 1 do
    begin
      SetLength(Effects[B], ACfg.Blocks[B].Items.Count);
      for var I: Integer := 0 to High(Effects[B]) do Effects[B][I] := EffectOf(ACfg.Blocks[B].Items[I]);
    end;
    if MentionedElsewhere(ACfg.RoutineNode) then Exit;
    if NeverHandledFrom(ALine) then Exit(lpNever);
    if OpenWayOut(ALine) then Exit(lpWayOut);
  finally
    Seen.Free;
  end;
end;

end.