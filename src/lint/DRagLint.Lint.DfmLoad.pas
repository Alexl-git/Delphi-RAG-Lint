unit DRagLint.Lint.DfmLoad;

{ The .dfm rules that answer one question: does TReader get through this form?
  dfm-property-not-declared, dfm-invalid-property-value and dfm-class-not-component share one reader of the class
  chain (TDfmClasses), so they agree on which class a .dfm name means and on when the chain is unknown.

  dfm-property-not-declared (R1, PLAN-lint-tree section 4).

  A .dfm sets a property that the component's class and its ancestors do not
  declare. At runtime that is an obscure load failure or a silently dropped
  setting, and nothing in the catalog covers it: the DFM and the class are
  checked by two different tools that never meet.

  THE POSITIVE CASE IS EASY AND IRRELEVANT. What decides whether this rule can
  ship is the four ways it fires on CORRECT code, and the gates below exist
  one per way:

  (a) THE PROPERTY IS INHERITED. Most properties a .dfm sets are declared on an
      ancestor, not on the component's own class -- Caption, Left, Font. A rule
      that looks only at the immediate class reports nearly every form in the
      corpus. Hence the full ancestor walk.

  (b) AN ANCESTOR CANNOT BE RESOLVED. The chain is then UNKNOWN, not empty, and
      the honest answer is silence. Treating unresolved as "no such property"
      reports the entire VCL. `UnresolvedAncestorNames` IS this gate -- it
      returns the names it could not resolve, and a non-empty answer means stop.
      This is the single most important line in the rule.

  (c) THE CLASS NAME NAMES ANOTHER CLASS. The .dfm's bare type token means the
      class the FORM UNIT sees, so only a top-level class whose unit that .pas
      uses (or the .pas itself) is a candidate; none, or more than one, is
      silence. "The one class of that name in the index" was measured and
      REFUTED (2.6 XFP26-1): TeeChart's TChart is in no index, so 180 rows of
      one project were judged against the demo class dxFcEdit.TChart, and 156
      TAction rows of another against a class NESTED in TdxRichEdit options.

  (d) THE PROPERTY IS STREAMED BY HAND, not declared. `DefineProperties` calls
      `Filer.DefineProperty('Name')` and the .dfm then sets `Name` exactly like
      a real property, with no declaration anywhere. MEASURED, and it is the
      whole volume: 321 findings on ORM3 CLIENT before this gate, 2 after, and
      226 of the 321 were `Left`/`Top` -- which NEITHER `TComponent` NOR
      `TPersistent` declares, because `TComponent.DefineProperties` streams
      them for every non-visual component. `AddStreamedNames` reads the literal
      names out of the body; its comment records why the class-level version of
      this gate was refuted by measurement. A body that hands its filer to
      another object (`Command.DefineProperties(AFiler)`, which is how a
      TFDQuery streams ParamData) streams that object's names too, so the
      resolved call is followed.

  (e) AN ANCESTOR IS MIS-RESOLVED TO A RECORD. The index can bind a class's
      ancestor name to a same-named record (measured: a routine-local record in
      another unit, YADF 2026-11-03). A class cannot descend from a record, so
      the chain is unknown and the rule stays silent, as for gate (b).

  A DOTTED PROPERTY IS ITS FIRST SEGMENT. `Font.Style` sets Style on the object
  held by the Font property; the class declares Font, not Font.Style. Checking
  the whole dotted string would report every sub-object property in the corpus.

  COLLECTION ITEMS NEED NO GATE, and that is a measurement rather than an
  assumption: the DFM extractor emits `Columns = <item ... end>` as ONE
  dfm-prop row whose value text happens to contain the item's properties. The
  inner names never reach this rule as property names, so there is nothing to
  suppress -- and the guard asserts that, because an implementation that split
  the value text would reintroduce the problem.

  MEMOISED PER CLASS SYMBOL, not per property. A form sets dozens of properties on a
  handful of classes; resolving the chain once per class turns an O(properties)
  walk into an O(classes) one. }

{ What TReader does, read from System.Classes / System.TypInfo (Delphi 13); each line is one gate of the rules below.
    * TReader.ReadProperty asks GetPropInfo, which lists PUBLISHED properties only, in the class and every ancestor. A
      property nobody in the chain publishes goes to DefineProperties and then raises "Property X does not exist". So one
      published declaration anywhere in the chain is enough, also when a descendant redeclares the property as public.
    * tkEnumeration: GetEnumValue(ReadIdent) by NAME, then the names of AddEnumElementAliases; a number or a string where
      a name belongs raises as well. tkSet: every element by name. Any miss raises "Invalid property value".
    * An `inherited` object is the component the ancestor form created, whatever class the .dfm writes after its name.
    * FindComponentClass takes the class from the published fields of the form (by ClassName) or from the registered
      classes and their aliases, also for `inherited` and `inline`; no TComponent -> "Class X not found". }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>Rule id: a .dfm sets a property the class does not have, or has without publishing it.</summary>
  DFM_PROPERTY_NOT_DECLARED_RULE = 'dfm-property-not-declared';
  /// <summary>Rule id: a .dfm gives an enumeration or set property a value its type does not have.</summary>
  DFM_INVALID_PROPERTY_VALUE_RULE = 'dfm-invalid-property-value';
  /// <summary>Rule id: a .dfm `object` names a class that is no component, or that does not exist.</summary>
  DFM_CLASS_NOT_COMPONENT_RULE = 'dfm-class-not-component';

/// <summary>Reports the properties a .dfm sets that TReader cannot find: neither the class of the component nor an
/// ancestor declares or streams the property, or it is declared and never published.</summary>
/// <param name="AStore">The project index; its .dfm files are judged.</param>
/// <param name="ALibStore">The platform library index; nil leaves the library classes unknown.</param>
/// <returns>One finding per property line. A class whose ancestor chain is not completely known gives none.</returns>
function CollectDfmPropertyNotDeclared(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;

/// <summary>Reports the values of enumeration, Boolean and set properties that the property's type does not have, also
/// behind a dotted path (`Font.Style`).</summary>
/// <param name="AStore">The project index; its .dfm files are judged.</param>
/// <param name="ALibStore">The platform library index; nil leaves the library types unknown.</param>
/// <returns>One finding per property line; none for a type that is not completely known, a type name with two visible
/// meanings that disagree, or a value named in a unit that calls AddEnumElementAliases.</returns>
/// <remarks>Properties of collection items are not judged: the class of the item is not in the .dfm.</remarks>
function CollectDfmInvalidPropertyValue(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;

/// <summary>Reports the `object` blocks whose class TReader cannot create: every class of that name is no TComponent, or
/// no index knows the name although every unit the form uses is indexed.</summary>
/// <param name="AStore">The project index; its .dfm files are judged.</param>
/// <param name="ALibStore">The platform library index. nil yields no findings: without it nothing is known to be absent.</param>
/// <returns>One finding per object. A name registered with RegisterClassAlias, a type alias and a class with an unknown
/// chain give none.</returns>
function CollectDfmClassNotComponent(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;

implementation

uses
  DRagLint.Core.Encoding, { ReadSourceFileLines }
  System.SysUtils
  , System.StrUtils
  , System.Classes
  , System.Math
  , System.Generics.Collections
  , System.RegularExpressions
  , DRagLint.Core.UsesInsert { TUsesText.SameUnit -- a unit written with or without its scope prefix }
  ;

const
  SEV_WARNING = 'warning';
  KIND_LITERAL = 'literal';

type
  { One class of a chain, with what it declares itself. Parent = nil and not Broken: the chain ends in TObject here.
    Broken: the parent is not known, so nothing may be concluded from an absence. }
  TClassNode = class
  strict private
    FNames   : TStringList;
    FStreamed: TStringList;
    FPrefixes: TStringList;
  public
    Sym   : TSymbol;
    Store : ISymbolStore;
    Parent: TClassNode;
    Broken: Boolean;
    Props : TArray<TSymbol>;
    constructor Create(const ASym: TSymbol; const AStore: ISymbolStore);
    destructor Destroy; override;
    { Every member name; the names DefineProperties streams. Sorted, any case. }
    property Names: TStringList read FNames;
    property Streamed: TStringList read FStreamed;
    { Literals DefineProperties hands to a helper with the filer: the helper composes the names from them. }
    property Prefixes: TStringList read FPrefixes;
  end;

  TPropState = (psAbsent, psHidden, psPublished);

  TTypeShape = (tsUnknown, tsEnum, tsSet, tsClass);

  TTypeInfoRow = record
    Shape : TTypeShape;
    Values: TArray<string>;
    Node  : TClassNode;
  end;

  { One .dfm: the units its .pas sees and its object headers. }
  TDfmFile = record
    Id     : Int64;
    Path   : string;
    Visible: TArray<string>;
    Objects: TArray<TDfmObjectRow>;
  end;

  { Classes, properties and types as a form unit sees them, over the project and the library index. }
  TDfmClasses = class  // dl:ok high-response@e5d5 -- DFMVALUE27: one reader of the .dfm class chain shared by three rules; splitting it would make them disagree about which class a name means
  strict private
    FStore, FLib: ISymbolStore;
    FNodes      : TObjectDictionary<string, TClassNode>;
    FUses       : TDictionary<string, TArray<string>>;
    { '<store>:<fileId>' -> every 'literal' row of that file, fetched once: System.Classes.pas alone carries
      TComponent.DefineProperties, which practically every class of a form asks for. }
    FLits       : TDictionary<string, TArray<TStringLiteral>>;
    FTypes      : TDictionary<string, TTypeInfoRow>;
    FInForm     : TDictionary<string, TClassNode>;
    FSources    : TDictionary<string, TArray<string>>;
    FAliases    : TStringList;
    FUnits      : TStringList;
    function KeyOf(const AStore: ISymbolStore; AId: Int64): string;
    function LiteralsOf(const AStore: ISymbolStore; AFileId: Int64): TArray<TStringLiteral>;
    procedure AddStreamedNames(const AOwner: TSymbol; ANode: TClassNode; ASeen: TList<Int64>);
    procedure AddHelperPrefixes(const AOwner: TSymbol; ANode: TClassNode);
    procedure FillMembers(ANode: TClassNode);
    procedure LinkParents(ANode: TClassNode);
    function NewNode(const AStore: ISymbolStore; const ASym: TSymbol): TClassNode;
    class function TypeCandidates(const AStore: ISymbolStore; const AQualifier, AName: string; const AUnits: TArray<string>;
      AScope: TClassNode): TArray<TSymbol>; static;
    function ShapeOf(const AStore: ISymbolStore; const ASym: TSymbol; ADepth: Integer): TTypeInfoRow;
    function SourceOf(const AStore: ISymbolStore; const ASym: TSymbol): TArray<string>;
    function EnumShape(const AStore: ISymbolStore; const ASym: TSymbol): TTypeInfoRow;
    function ResolveIn(const AStore: ISymbolStore; AFileId: Int64; AScope: TClassNode; const AType: string; ADepth: Integer): TTypeInfoRow;
  public
    constructor Create(const AStore, ALibStore: ISymbolStore);
    destructor Destroy; override;
    { The units a .pas sees: itself first, then its uses clauses. Empty when the file is not indexed. }
    function UnitsOf(const AStore: ISymbolStore; AFileId: Int64): TArray<string>;
    function NodeOf(const AStore: ISymbolStore; const ASym: TSymbol): TClassNode;
    { Gate (c): the class AName means in a unit that sees AUnits; nil when none or more than one is visible. }
    function ClassSeen(const AName: string; const AUnits: TArray<string>): TClassNode;
    { ClassSeen for one form, remembered: a form names a handful of classes hundreds of times. }
    function ClassInForm(const AForm: TDfmFile; const AName: string): TClassNode;
    class function ChainKnown(ANode: TClassNode): Boolean; static;
    class function Declares(ANode: TClassNode; const AName: string): Boolean; static;
    class function Streams(ANode: TClassNode; const AName: string): Boolean; static;
    class function DescendsFrom(ANode: TClassNode; const AName: string): Boolean; static;
    { How the chain has the property; ADecl / AOwner = the declaration GetPropInfo finds (psPublished) or the nearest
      one (psHidden). }
    class function PropertyState(ANode: TClassNode; const AName: string; out ADecl: TSymbol; out AOwner: TClassNode): TPropState; static;
    function TypeOfProperty(AOwner: TClassNode; const AName: string): TTypeInfoRow;
    { The type of a dotted path from ANode; tsUnknown as soon as a step is not published. ATypeName = as declared. }
    function TypeOfPath(ANode: TClassNode; const APath: string; out ATypeName: string): TTypeInfoRow;
    function InOtherBranch(ANode: TClassNode; const AName: string): Boolean;
    function IsValueAlias(const AValue: string): Boolean;
    function UnitIndexed(const AUnit: string): Boolean;
  end;

{ `Font.Style` -> `Font`. }
function HeadOf(const APath: string): string;
begin
  var P: Integer:= Pos('.', APath);
  Result:= if P > 0 then Copy(APath, 1, P - 1) else APath;
end;

{ A dotted name of plain identifiers: no generic argument, range or bracket. }
function IsTypeName(const AText: string): Boolean;
begin
  Result:= AText <> '';
  for var C: Char in AText do
    if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) then Exit(False);
end;

function DfmFinding(const ARule, APath: string; ALine, ACol, AEndLine, AEndCol: Integer; const AMessage: string): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId   := ARule;
  Result.Severity := SEV_WARNING;
  Result.FilePath := APath;
  Result.StartLine:= ALine;
  Result.StartCol := ACol;
  Result.EndLine  := AEndLine;
  Result.EndCol   := AEndCol;
  Result.Message  := AMessage;
end;

{ TClassNode }

constructor TClassNode.Create(const ASym: TSymbol; const AStore: ISymbolStore);

  function NameList: TStringList;
  begin
    Result:= TStringList.Create;
    Result.CaseSensitive:= False;
    Result.Sorted       := True;
    Result.Duplicates   := dupIgnore;
  end;

begin
  inherited Create;
  Sym      := ASym;
  Store    := AStore;
  FNames   := NameList;
  FStreamed:= NameList;
  FPrefixes:= NameList;
end;

destructor TClassNode.Destroy;
begin
  FStreamed.Free;
  FPrefixes.Free;
  FNames   .Free;
  inherited;
end;

{ TDfmClasses }

constructor TDfmClasses.Create(const AStore, ALibStore: ISymbolStore);
begin
  inherited Create;
  FStore:= AStore;
  FLib  := ALibStore;
  FNodes:= TObjectDictionary<string, TClassNode>.Create([doOwnsValues]);
  FUses := TDictionary<string, TArray<string>>.Create;
  FSources:= TDictionary<string, TArray<string>>.Create;
  FLits := TDictionary<string, TArray<TStringLiteral>>.Create;
  FTypes:= TDictionary<string, TTypeInfoRow>.Create;
  FInForm:= TDictionary<string, TClassNode>.Create;
end;

destructor TDfmClasses.Destroy;
begin
  FUnits  .Free;
  FAliases.Free;
  FInForm .Free;
  FTypes  .Free;
  FLits   .Free;
  FSources.Free;
  FUses   .Free;
  FNodes  .Free;
  inherited;
end;

{ An id is only unique within one database, and the project and the library are two. }
function TDfmClasses.KeyOf(const AStore: ISymbolStore; AId: Int64): string;
begin
  Result:= (if AStore = FStore then 'p' else 'l') + ':' + IntToStr(AId);
end;

function TDfmClasses.LiteralsOf(const AStore: ISymbolStore; AFileId: Int64): TArray<TStringLiteral>;
begin
  var Key: string:= KeyOf(AStore, AFileId);
  if FLits.TryGetValue(Key, Result) then Exit;
  Result:= AStore.GetLiteralsByKind(AFileId, KIND_LITERAL);
  FLits.Add(Key, Result);
end;

function TDfmClasses.UnitsOf(const AStore: ISymbolStore; AFileId: Int64): TArray<string>;
begin
  if AFileId <= 0 then Exit(nil);
  var Key: string:= KeyOf(AStore, AFileId);
  if FUses.TryGetValue(Key, Result) then Exit;
  Result:= [ChangeFileExt(ExtractFileName(AStore.GetFilePath(AFileId)), ''), 'System'];
  for var U: TUnitUse in AStore.GetUnitUsesForFile(AFileId) do Result:= Result + [Trim(U.UnitName)];
  FUses.Add(Key, Result);
end;

{ Add the PSEUDO-properties a class streams by hand -- the literal names its
  own DefineProperties body passes to Filer.DefineProperty. They are set in
  the .dfm exactly like declared properties and appear in no declaration at
  all, so without this the rule reports correct code.

  THE VOLUME THIS ANSWERS: 226 of the 321 findings on ORM3 CLIENT were
  `Left`/`Top`, which NEITHER TComponent NOR TPersistent declares --
  TComponent.DefineProperties streams them for every non-visual component.

  WHY THE NAMES AND NOT THE CLASS. "Silence a class whose chain declares
  DefineProperties" was measured and REFUTED: it missed the 132 TOvcTC*
  findings (no DefineProperties anywhere in their chain) and would have
  silenced every visual control, since TControl, TWinControl, TCustomForm and
  TDataModule all declare it. Reading the names keeps a class that streams
  'Left' reportable for a name it neither declares nor streams.

  WHY THE IMPL SPAN and not string_literals.symbol_id: for a .pas BODY literal
  the stored symbol_id is the UNIT and owner_name is empty (SearchText,
  Storage.SQLite.pas), so the owning routine is resolved live by line span --
  the same way SearchText does it.

  DELIBERATELY NO "empty body -> silence everything" fallback:
  TPersistent.DefineProperties has an empty body and would re-open the whole
  hole. A body that passes the name through a const still fires; that is left
  to be handled on measurement rather than guessed at now.

  ASeen holds the bodies already read: two objects may stream each other. }
procedure TDfmClasses.AddStreamedNames(const AOwner: TSymbol; ANode: TClassNode; ASeen: TList<Int64>);
begin
  if (AOwner.ImplStartLine <= 0) or ASeen.Contains(AOwner.Id) then Exit;
  ASeen.Add(AOwner.Id);
  for var Lit: TStringLiteral in LiteralsOf(ANode.Store, AOwner.FileId) do
    if InRange(Lit.StartLine, AOwner.ImplStartLine, AOwner.ImplEndLine) and (Trim(Lit.Text) <> '') then
      ANode.Streamed.Add(Trim(Lit.Text));
  AddHelperPrefixes(AOwner, ANode);
  for var Edge: TCallEdge in ANode.Store.GetCallEdgesFromSymbol(AOwner.Id) do
  begin
    var Callee: TSymbol:= ANode.Store.GetSymbolById(Edge.TargetSymbolId);
    if SameText(Callee.Name, AOwner.Name) then AddStreamedNames(Callee, ANode, ASeen);
  end;
end;

{ `FColor.DefineColorProperty('Color', AFiler, HasColor)` (DevExpress TcxStyle) streams ColorType and ColorValue: the
  literal is only the front of the names. Read from the source, so no call into a record field has to resolve.
  DefineProperty and DefineBinaryProperty take the whole name and give no prefix. }
procedure TDfmClasses.AddHelperPrefixes(const AOwner: TSymbol; ANode: TClassNode);
const
  HELPER_CALL = '(?i)\b(?!Define(?:Binary)?Property\b)\w+\s*\(\s*''(\w+)''\s*,\s*\w*Filer\b';
begin
  var Body: TSymbol:= AOwner;
  Body.StartLine:= AOwner.ImplStartLine;
  Body.EndLine  := AOwner.ImplEndLine;
  for var M: TMatch in TRegEx.Matches(string.Join(sLineBreak, SourceOf(ANode.Store, Body)), HELPER_CALL) do
    ANode.Prefixes.Add(M.Groups[1].Value);
end;

procedure TDfmClasses.FillMembers(ANode: TClassNode);
const
  STREAMING_METHOD = 'DefineProperties';
begin
  var Seen: TList<Int64>:= TList<Int64>.Create;
  try
    for var Ch: TSymbol in ANode.Store.FindAllChildSymbols(ANode.Sym.Id) do
    begin
      if Ch.Name = '' then Continue;
      ANode.Names.Add(Ch.Name);
      if Ch.Kind = skProperty then ANode.Props:= ANode.Props + [Ch];
      if SameText(Ch.Name, STREAMING_METHOD) then AddStreamedNames(Ch, ANode, Seen);
    end;
  finally
    Seen.Free;
  end;
end;

{ Gates (b) and (e): links ANode to its parent and that one to its own, up to TObject, to a class whose chain is known
  already, or to a parent that cannot be named (Broken). One read of the ancestor rows serves the whole climb; it is read
  again only where the next name is missing in it, which an interposer (`TEdit = class(Vcl.StdCtrls.TEdit)`) causes: the
  rows keep a name once. A project index does not hold TForm or TPanel, so an entry it cannot resolve is looked up in the
  library as the declaring unit sees it. }
procedure TDfmClasses.LinkParents(ANode: TClassNode);
const
  ROOT_CLASS = 'TObject';
var
  Rows: TArray<TTypeAncestor>;
  Next: Integer              ;

  { The first heritage entry, without generic arguments. }
  function ParentName(const AHeritage: string): string;
  begin
    Result:= Trim(AHeritage);
    for var I: Integer:= 1 to Length(Result) do
      if CharInSet(Result[I], [',', '<']) then Exit(Trim(Copy(Result, 1, I - 1)));
  end;

  { The row of that name behind the last one used; -1 when there is none. }
  function RowOf(const AName: string): Integer;
  begin
    for Result:= Next to High(Rows) do
      if SameText(Rows[Result].Name, AName) then Exit;
    Result:= -1;
  end;

  { False for a row bound to anything but a class (gate e). }
  function ParentSym(const ARow: TTypeAncestor; out ASym: TSymbol): Boolean;
  begin
    ASym  := ANode.Store.GetSymbolById(ARow.SymbolId);
    Result:= (ASym.Id = ARow.SymbolId) and (ASym.Kind = skClass);
  end;

  { 2.8: AWanted names another class than the one the index bound: `TGrid = class(Vcl.Grids.TGrid)` is bound to itself, and
    `TNames = class(Vcl.Grids.TGrid)` to a TGrid of the project, for the index does not hold the library class. }
  function IsMisbound(const AWanted: string; const ASym: TSymbol): Boolean;
  begin
    if ANode.Store <> FStore then Exit(False);
    if ASym.Id = ANode.Sym.Id then Exit(True);
    var Dot: Integer:= LastDelimiter('.', AWanted);
    if Dot = 0 then Exit(False);
    var Owner: TSymbol:= ANode.Store.GetSymbolById(ASym.ParentId);
    Result:= (Owner.Kind = skUnit) and not TUsesText.SameUnit(Copy(AWanted, 1, Dot - 1), Owner.Name);
  end;

begin
  Rows:= nil;
  Next:= 0;
  repeat
    var Wanted: string:= ParentName(ANode.Sym.Heritage);
    if (Wanted = '') or MatchText(Wanted, [ROOT_CLASS, 'System.' + ROOT_CLASS]) then Exit;
    var At: Integer:= RowOf(Wanted);
    if At < 0 then
    begin
      Rows:= ANode.Store.GetTransitiveAncestors(ANode.Sym.Id);
      At  := if Rows = nil then -1 else 0;
    end;
    ANode.Broken:= True;
    if (At < 0) and (ANode.Store <> FStore) then Exit;
    var Row: TTypeAncestor:= Default(TTypeAncestor);
    if At >= 0 then Row:= Rows[At];
    Next:= At + 1;
    var P  : TClassNode:= nil;
    var Sym: TSymbol;
    var IsNew: Boolean:= False;
    if Row.Resolved then
    begin
      ANode.Broken:= not SameText(Row.Kind, 'interface');   { class(IFoo): the class part is TObject }
      if not ANode.Broken or not ParentSym(Row, Sym) then Exit;
    end;
    if Row.Resolved and IsMisbound(Wanted, Sym) then P:= ClassSeen(Wanted, UnitsOf(ANode.Store, ANode.Sym.FileId))
    else if Row.Resolved then
    begin
      IsNew:= not FNodes.TryGetValue(KeyOf(ANode.Store, Sym.Id), P);
      if IsNew then P:= NewNode(ANode.Store, Sym);
    end
    { 2.8: by the written name, Vcl.Grids.TGrid; the row keeps only TGrid, which may be the class of the project itself. }
    else if ANode.Store = FStore then P:= ClassSeen(Wanted, UnitsOf(ANode.Store, ANode.Sym.FileId));
    { A name bound to the class itself or to a descendant would close a circle: not the parent. }
    var Up: TClassNode:= P;
    while (Up <> nil) and (Up <> ANode) do Up:= Up.Parent;
    if (P = nil) or (Up = ANode) then Exit;
    ANode.Parent:= P;
    ANode.Broken:= False;
    if not IsNew then Exit;
    ANode:= P;
  until False;
end;

function TDfmClasses.NewNode(const AStore: ISymbolStore; const ASym: TSymbol): TClassNode;
begin
  Result:= TClassNode.Create(ASym, AStore);
  FNodes.Add(KeyOf(AStore, ASym.Id), Result);
  FillMembers(Result);
end;

function TDfmClasses.NodeOf(const AStore: ISymbolStore; const ASym: TSymbol): TClassNode;
begin
  if FNodes.TryGetValue(KeyOf(AStore, ASym.Id), Result) then Exit;
  Result:= NewNode(AStore, ASym);
  LinkParents(Result);
end;
function TDfmClasses.ClassSeen(const AName: string; const AUnits: TArray<string>): TClassNode;
begin
  Result:= nil;
  if not IsTypeName(AName) then Exit;
  var Dot: Integer:= LastDelimiter('.', AName);
  for var St: ISymbolStore in [FStore, FLib] do
  begin
    if St = nil then Continue;
    var Hits: TArray<TSymbol>:= nil;
    for var S: TSymbol in TypeCandidates(St, Copy(AName, 1, Dot - 1), Copy(AName, Dot + 1), AUnits, nil) do
      if S.Kind = skClass then Hits:= Hits + [S];
    if Length(Hits) = 1 then Result:= NodeOf(St, Hits[0]);
    if Hits <> nil then Exit;
  end;
end;

function TDfmClasses.ClassInForm(const AForm: TDfmFile; const AName: string): TClassNode;
begin
  var Key: string:= IntToStr(AForm.Id) + '|' + LowerCase(AName);
  if FInForm.TryGetValue(Key, Result) then Exit;
  Result:= ClassSeen(AName, AForm.Visible);
  FInForm.Add(Key, Result);
end;

class function TDfmClasses.ChainKnown(ANode: TClassNode): Boolean;
begin
  Result:= ANode <> nil;
  while Result and (ANode <> nil) do
  begin
    Result:= not ANode.Broken;
    ANode := ANode.Parent;
  end;
end;

class function TDfmClasses.Declares(ANode: TClassNode; const AName: string): Boolean;
begin
  while ANode <> nil do
  begin
    if ANode.Names.IndexOf(AName) >= 0 then Exit(True);
    ANode:= ANode.Parent;
  end;
  Result:= False;
end;

class function TDfmClasses.Streams(ANode: TClassNode; const AName: string): Boolean;
begin
  while ANode <> nil do
  begin
    if ANode.Streamed.IndexOf(AName) >= 0 then Exit(True);
    for var Prefix: string in ANode.Prefixes do
      if (Length(AName) > Length(Prefix)) and AName.StartsWith(Prefix, True) then Exit(True);
    ANode:= ANode.Parent;
  end;
  Result:= False;
end;

class function TDfmClasses.DescendsFrom(ANode: TClassNode; const AName: string): Boolean;
begin
  while ANode <> nil do
  begin
    if SameText(ANode.Sym.Name, AName) then Exit(True);
    ANode:= ANode.Parent;
  end;
  Result:= False;
end;

{ An unlabelled leading section is published in every TPersistent descendant, while Modifiers says 'public'. }
class function TDfmClasses.PropertyState(ANode: TClassNode; const AName: string; out ADecl: TSymbol; out AOwner: TClassNode): TPropState;
begin
  Result:= psAbsent;
  ADecl := Default(TSymbol);
  AOwner:= nil;
  while ANode <> nil do
  begin
    for var P: TSymbol in ANode.Props do
      if SameText(P.Name, AName) then
      begin
        var IsPublished: Boolean:= SameText(Trim(P.Modifiers), 'published') or not P.VisExplicit;
        if IsPublished or (Result = psAbsent) then
        begin
          ADecl := P;
          AOwner:= ANode;
        end;
        if IsPublished then Exit(psPublished);
        Result:= psHidden;
      end;
    ANode:= ANode.Parent;
  end;
end;

{ The candidates a name has at one place, nearest scope first: nested in the class itself, the own unit (the first of
  AUnits), the used units. A type nested in an ANCESTOR is only added to the winner: for TBitBtn.Style the compiler takes
  Vcl.Buttons.TButtonStyle, not TCustomButton.TButtonStyle (seen in the RTTI). All candidates of the winning scope are returned; which of two used units wins is not
  decided here, so the caller treats a disagreement as unknown. A .dfm is a VCL form: an FMX unit is no candidate. }
class function TDfmClasses.TypeCandidates(const AStore: ISymbolStore; const AQualifier, AName: string; const AUnits: TArray<string>;
  AScope: TClassNode): TArray<TSymbol>;
const
  TYPE_KINDS = [skClass, skInterface, skRecord, skEnum, skTypeAlias];
  FMX_SCOPE = 'FMX.';
begin
  var Nested, Above, Own, Used: TArray<TSymbol>;
  Nested:= nil;
  Above := nil;
  Own   := nil;
  Used  := nil;
  for var S: TSymbol in AStore.FindSymbolsByNameOfKinds(AName, TYPE_KINDS) do
  begin
    var Owner: TSymbol:= AStore.GetSymbolById(S.ParentId);
    if Owner.Kind <> skUnit then
    begin
      var N: TClassNode:= if AQualifier = '' then AScope else nil;
      while N <> nil do
      begin
        if (N.Store = AStore) and (N.Sym.Id = Owner.Id) then
        begin
          if N = AScope then Nested:= Nested + [S] else Above:= Above + [S];
          Break;
        end;
        N:= N.Parent;
      end;
      Continue;
    end;
    if StartsText(FMX_SCOPE, Owner.Name) or ((AQualifier <> '') and not TUsesText.SameUnit(AQualifier, Owner.Name)) then Continue;
    for var I: Integer:= 0 to High(AUnits) do
      if TUsesText.SameUnit(AUnits[I], Owner.Name) then
      begin
        if I = 0 then Own:= Own + [S] else Used:= Used + [S];
        Break;
      end;
  end;
  Result:= if Nested <> nil then Nested else (if Own <> nil then Own else Used) + Above;
end;

{ The source lines ASym is declared on; empty when the file is gone. }
function TDfmClasses.SourceOf(const AStore: ISymbolStore; const ASym: TSymbol): TArray<string>;
begin
  var Path: string:= AStore.GetFilePath(ASym.FileId);
  var All: TArray<string>;
  if not FSources.TryGetValue(Path, All) then
  begin
    All:= nil;
    if FileExists(Path) then All:= ReadSourceFileLines(Path);
    FSources.Add(Path, All);
  end;
  Result:= Copy(All, Max(ASym.StartLine, 1) - 1, ASym.EndLine - ASym.StartLine + 1);
end;

{ True when a class of the chain has `property AName` on a source line where the index has no such property: it stands in a
  conditional branch the index did not take (its define often comes from an include file), and the built class may have it. }
function TDfmClasses.InOtherBranch(ANode: TClassNode; const AName: string): Boolean;
const
  PROP = 'property ';
begin
  while ANode <> nil do
  begin
    var Lines: TArray<string>:= SourceOf(ANode.Store, ANode.Sym);
    for var I: Integer:= 0 to High(Lines) do
    begin
      var At: Integer:= Pos(PROP + LowerCase(AName), LowerCase(Lines[I]));
      if (At = 0) or IsTypeName(Copy(Lines[I], At + Length(PROP) + Length(AName), 1)) then Continue;
      var Indexed: Boolean:= False;
      for var P: TSymbol in ANode.Props do Indexed:= Indexed or (P.StartLine = ANode.Sym.StartLine + I);
      if not Indexed then Exit(True);
    end;
    ANode:= ANode.Parent;
  end;
  Result:= False;
end;

function TDfmClasses.EnumShape(const AStore: ISymbolStore; const ASym: TSymbol): TTypeInfoRow;
begin
  Result:= Default(TTypeInfoRow);
  var Values: TArray<string>:= nil;
  var Top: Integer:= -1;
  for var V: TSymbol in AStore.FindAllChildSymbols(ASym.Id) do
    if V.Kind = skEnumValue then
    begin
      var Ordinal: Integer:= StrToIntDef(Trim(V.Signature), -1);
      if Ordinal < 0 then Exit;
      Top   := Max(Top, Ordinal);
      Values:= Values + [V.Name];
    end;
  { Holes or assigned values: no names at run time. A directive inside: other builds may have other values. }
  if (Values = nil) or (Top <> High(Values)) or string.Join(' ', SourceOf(AStore, ASym)).Contains('{$') then Exit;
  Result.Shape := tsEnum;
  Result.Values:= Values;
end;

function TDfmClasses.ShapeOf(const AStore: ISymbolStore; const ASym: TSymbol; ADepth: Integer): TTypeInfoRow;
const
  SET_OF = 'set of ';
  STRONG = 'type ';
begin
  Result:= Default(TTypeInfoRow);
  case ASym.Kind of
    skEnum : Exit(EnumShape(AStore, ASym));
    skClass:
      begin
        Result.Shape:= tsClass;
        Result.Node := NodeOf(AStore, ASym);
      end;
    skTypeAlias:
      begin
        var Text: string:= Trim(ASym.Signature);
        if StartsText(STRONG, Text) then Text:= Trim(Copy(Text, Length(STRONG) + 1));
        var OfSet: Boolean:= StartsText(SET_OF, Text);
        if OfSet then Text:= Trim(Copy(Text, Length(SET_OF) + 1));
        var Target: TTypeInfoRow:= ResolveIn(AStore, ASym.FileId, nil, Text, ADepth + 1);
        if not OfSet then Exit(Target);
        if Target.Shape <> tsEnum then Exit;
        Result.Shape := tsSet;
        Result.Values:= Target.Values;
      end;
  end;
end;

{ What a type name means in one file. Two visible candidates must have one shape; their values are joined, so a value is
  only judged missing when no candidate has it. }
function TDfmClasses.ResolveIn(const AStore: ISymbolStore; AFileId: Int64; AScope: TClassNode; const AType: string; ADepth: Integer): TTypeInfoRow;
const
  MAX_ALIASES = 8;
begin
  Result:= Default(TTypeInfoRow);
  if (ADepth > MAX_ALIASES) or not IsTypeName(AType) then Exit;
  if MatchText(AType, ['Boolean', 'System.Boolean']) then
  begin
    Result.Shape := tsEnum;
    Result.Values:= ['False', 'True'];
    Exit;
  end;
  var Dot: Integer:= LastDelimiter('.', AType);
  for var St: ISymbolStore in [FStore, FLib] do
  begin
    if (St = nil) or ((St = FStore) and (AStore <> FStore)) then Continue;
    var Cands: TArray<TSymbol>:= TypeCandidates(St, Copy(AType, 1, Dot - 1), Copy(AType, Dot + 1), UnitsOf(AStore, AFileId), AScope);
    if Cands = nil then Continue;
    for var I: Integer:= 0 to High(Cands) do
    begin
      var One: TTypeInfoRow:= ShapeOf(St, Cands[I], ADepth);
      if (One.Shape = tsUnknown) or ((I > 0) and ((One.Shape <> Result.Shape) or (One.Shape = tsClass))) then Exit(Default(TTypeInfoRow));
      One.Values:= Result.Values + One.Values;
      Result:= One;
    end;
    Exit;
  end;
end;

{ AOwner declares the property; a redeclaration without a type (`property Align;`) takes the ancestor's. }
function TDfmClasses.TypeOfProperty(AOwner: TClassNode; const AName: string): TTypeInfoRow;
begin
  Result:= Default(TTypeInfoRow);
  while AOwner <> nil do
  begin
    var TypeName: string:= '';
    for var P: TSymbol in AOwner.Props do
      if SameText(P.Name, AName) then
      begin
        var Text: string:= Trim(P.Signature);
        if StartsText(':', Text) then Text:= Trim(Copy(Text, 2));
        if (TypeName <> '') and not SameText(TypeName, Text) then Exit;   { two conditional branches, two types }
        TypeName:= Text;
      end;
    if TypeName <> '' then
    begin
      var Key: string:= KeyOf(AOwner.Store, AOwner.Sym.Id) + ':' + LowerCase(TypeName);
      if FTypes.TryGetValue(Key, Result) then Exit;
      Result:= ResolveIn(AOwner.Store, AOwner.Sym.FileId, AOwner, TypeName, 0);
      FTypes.Add(Key, Result);
      Exit;
    end;
    AOwner:= AOwner.Parent;
  end;
end;

function TDfmClasses.TypeOfPath(ANode: TClassNode; const APath: string; out ATypeName: string): TTypeInfoRow;
var
  Decl : TSymbol   ;
  Owner: TClassNode;
begin
  Result:= Default(TTypeInfoRow);
  ATypeName:= '';
  var Steps: TArray<string>:= APath.Split(['.']);
  for var I: Integer:= 0 to High(Steps) do
  begin
    if not ChainKnown(ANode) or (PropertyState(ANode, Steps[I], Decl, Owner) <> psPublished) then Exit(Default(TTypeInfoRow));
    Result:= TypeOfProperty(Owner, Steps[I]);
    ATypeName:= Trim(StringReplace(Decl.Signature, ':', '', []));
    if I < High(Steps) then
    begin
      if Result.Shape <> tsClass then Exit(Default(TTypeInfoRow));
      ANode:= Result.Node;
    end;
  end;
end;

{ AddEnumElementAliases(TypeInfo(T), ['oldName']) makes a name valid that no declaration has. The type is not matched: every
  literal of a unit with such a call counts. }
function TDfmClasses.IsValueAlias(const AValue: string): Boolean;
const
  ALIAS_CALL = 'AddEnumElementAliases';
begin
  if FAliases = nil then
  begin
    FAliases:= TStringList.Create;
    FAliases.CaseSensitive:= False;
    FAliases.Sorted       := True;
    FAliases.Duplicates   := dupIgnore;
    for var St: ISymbolStore in [FStore, FLib] do
      if St <> nil then
        for var R: TReference in St.FindCallersByName(ALIAS_CALL) do
          for var Lit: TStringLiteral in LiteralsOf(St, R.FileId) do FAliases.Add(Trim(Lit.Text));
  end;
  Result:= FAliases.IndexOf(AValue) >= 0;
end;

function TDfmClasses.UnitIndexed(const AUnit: string): Boolean;
begin
  if FUnits = nil then
  begin
    FUnits:= TStringList.Create;
    FUnits.CaseSensitive:= False;
    FUnits.Sorted       := True;
    FUnits.Duplicates   := dupIgnore;
    for var St: ISymbolStore in [FStore, FLib] do
      if St <> nil then
        for var S: TSymbol in St.FindSymbolsByKind('unit', False, MaxInt) do
        begin
          FUnits.Add(S.Name);
          FUnits.Add(Copy(S.Name, LastDelimiter('.', S.Name) + 1));
        end;
  end;
  Result:= FUnits.IndexOf(AUnit) >= 0;
end;

{ Every .dfm of the index with its .pas beside it; without the .pas no class name can be identified. }
function DfmFiles(const AStore: ISymbolStore; AClasses: TDfmClasses): TArray<TDfmFile>;
begin
  Result:= nil;
  for var Fid: Int64 in AStore.GetAllFileIds do
  begin
    var F: TDfmFile:= Default(TDfmFile);
    F.Id  := Fid;
    F.Path:= AStore.GetFilePath(Fid);
    if not SameText(ExtractFileExt(F.Path), '.dfm') then Continue;
    F.Visible:= AClasses.UnitsOf(AStore, AStore.FindFileIdByPath(ChangeFileExt(F.Path, '.pas')));
    if F.Visible = nil then Continue;
    F.Objects:= AStore.GetDfmObjects(Fid);
    Result:= Result + [F];
  end;
end;

{ 'name|class' of every object some form creates. }
function CreatedObjects(const AForms: TArray<TDfmFile>): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  for var F: TDfmFile in AForms do
    for var O: TDfmObjectRow in F.Objects do
      if not SameText(O.ObjKind, 'inherited') then Result.AddOrSetValue(LowerCase(O.Name + '|' + O.ClassName), True);
end;

{ The class written on an `inherited` object may be out of date; it counts when some form creates an object of that name
  and class. The root is created by its own class, whatever its keyword. }
function ClassIsCertain(const AObj: TDfmObjectRow; ACreated: TDictionary<string, Boolean>): Boolean;
begin
  Result:= (AObj.Depth = 0) or not SameText(AObj.ObjKind, 'inherited') or
    ACreated.ContainsKey(LowerCase(AObj.Name + '|' + AObj.ClassName));
end;

function CollectDfmPropertyNotDeclared(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;
var
  Classes: TDfmClasses                 ;
  Created: TDictionary<string, Boolean>;
  Decl   : TSymbol                     ;
  Owner  : TClassNode                  ;

  { True when the .dfm header at that line is one whose class can be trusted. }
  function Certain(const AForm: TDfmFile; ALine: Integer): Boolean;
  begin
    for var O: TDfmObjectRow in AForm.Objects do
      if O.StartLine = ALine then Exit(ClassIsCertain(O, Created));
    Result:= False;
  end;

begin
  Result := nil;
  Created:= nil;
  Classes:= TDfmClasses.Create(AStore, ALibStore);
  try
    var Forms: TArray<TDfmFile>:= DfmFiles(AStore, Classes);
    Created:= CreatedObjects(Forms);
    var BaseSeen: Boolean:= Classes.ClassSeen('TComponent', ['System.Classes']) <> nil;
    for var F: TDfmFile in Forms do
      for var Lit: TStringLiteral in AStore.GetLiteralsByKind(F.Id, 'dfm-prop') do
      begin
        { The enclosing `object` block; the extractor stores its class in the signature. Unresolved -> silent. }
        var Head: string:= HeadOf(Lit.OwnerName);
        if (Head = '') or (Lit.SymbolId <= 0) then Continue;
        var Comp: TSymbol:= AStore.GetSymbolById(Lit.SymbolId);
        if Comp.Id <> Lit.SymbolId then Continue;
        var Node: TClassNode:= Classes.ClassInForm(F, Trim(Comp.Signature));
        { A root that is no component: the .dfm is left over beside a unit without a form, and nobody loads it. }
        if (Comp.Kind = skForm) and (Node <> nil) and (Trim(Node.Sym.Heritage) <> '') and not Classes.DescendsFrom(Node, 'TComponent') then Continue;
        { An object of a form is a component. A class that is none is another class of that name: the unit with the right one is not indexed. }
        if BaseSeen and Classes.ChainKnown(Node) and not Classes.DescendsFrom(Node, 'TComponent') then Continue;
        if not Classes.ChainKnown(Node) or Classes.Streams(Node, Head) or Classes.Streams(Node, Lit.OwnerName) then Continue;
        var IsDeclared: Boolean:= Classes.Declares(Node, Head);
        if IsDeclared and (Classes.PropertyState(Node, Head, Decl, Owner) <> psHidden) or Classes.InOtherBranch(Node, Head) then Continue;
        if not IsDeclared then
          Result:= Result + [DfmFinding(DFM_PROPERTY_NOT_DECLARED_RULE, F.Path, Lit.StartLine, Lit.StartCol, Lit.EndLine, Lit.EndCol,
            Format('.dfm sets "%s" on %s: %s, but neither that class nor any of its ancestors declares it -- the form ' +
            'will fail to load or drop the setting', [Lit.OwnerName, Comp.Name, Trim(Comp.Signature)]))]
        else if Certain(F, Comp.StartLine) then
          Result:= Result + [DfmFinding(DFM_PROPERTY_NOT_DECLARED_RULE, F.Path, Lit.StartLine, Lit.StartCol, Lit.EndLine, Lit.EndCol,
            Format('.dfm sets "%s" on %s: %s, but the property is only %s there (declared in %s) and no class of the chain ' +
            'publishes it -- the form will fail to load ("Property %s does not exist")',
            [Lit.OwnerName, Comp.Name, Trim(Comp.Signature), Trim(Decl.Modifiers), Owner.Sym.Name, Head]))];
      end;
  finally
    Created.Free;
    Classes.Free;
  end;
end;

{ The part of a value that the type does not have, or '' for a value that loads (or cannot be judged). }
function BadPart(const AType: TTypeInfoRow; const ARow: TDfmPropertyRow; AClasses: TDfmClasses): string;

  function Known(const AName: string): Boolean;
  begin
    Result:= (AName = '') or AName.Contains('.') or MatchText(AName, AType.Values) or AClasses.IsValueAlias(AName);
  end;

begin
  Result:= '';
  var Value: string:= Trim(ARow.ValueText);
  if AType.Shape = tsEnum then
  begin
    if SameText(ARow.ValueKind, 'ident') and not Known(Value) or MatchText(ARow.ValueKind, ['integer', 'set']) then Result:= Value;
    Exit;
  end;
  if AType.Shape <> tsSet then Exit;
  if MatchText(ARow.ValueKind, ['ident', 'integer']) then Exit(Value);
  if not SameText(ARow.ValueKind, 'set') then Exit;
  for var Item: string in Value.Trim(['[', ']', ' ']).Split([',']) do
    if not Known(Trim(Item)) then Exit(Trim(Item));
end;

function CollectDfmInvalidPropertyValue(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;
const
  JUDGED_KINDS: array[0..2] of string = ('ident', 'integer', 'set');
var
  Classes : TDfmClasses                 ;
  Created : TDictionary<string, Boolean>;
  TypeName: string                      ;
begin
  Result:= nil;
  if not AStore.HasDfmProperties then Exit;
  Created:= nil;
  Classes:= TDfmClasses.Create(AStore, ALibStore);
  try
    var Forms: TArray<TDfmFile>:= DfmFiles(AStore, Classes);
    Created:= CreatedObjects(Forms);
    for var F: TDfmFile in Forms do
      for var Row: TDfmPropertyRow in AStore.GetDfmProperties(F.Id) do
      begin
        if (Row.Depth > 0) or not InRange(Row.ObjectOrdinal, 0, High(F.Objects)) or not MatchText(Row.ValueKind, JUDGED_KINDS) then Continue;
        var Obj: TDfmObjectRow:= F.Objects[Row.ObjectOrdinal];
        if not ClassIsCertain(Obj, Created) then Continue;
        var Node: TClassNode:= Classes.ClassInForm(F, Trim(Obj.ClassName));
        if Node = nil then Continue;
        var PropType: TTypeInfoRow:= Classes.TypeOfPath(Node, Row.Name, TypeName);
        var Bad: string:= BadPart(PropType, Row, Classes);
        if Bad <> '' then
          Result:= Result + [DfmFinding(DFM_INVALID_PROPERTY_VALUE_RULE, F.Path, Row.StartLine, Row.StartCol, Row.EndLine, Row.EndCol,
            Format('.dfm gives %s.%s (%s) the value %s, which %s does not have -- the form will fail to load ("Invalid ' +
            'property value")', [Obj.Name, Row.Name, Trim(Obj.ClassName), Bad, TypeName]))];
      end;
  finally
    Created.Free;
    Classes.Free;
  end;
end;

function CollectDfmClassNotComponent(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;
const
  ALIAS_CALL = 'RegisterClassAlias';
  TYPE_KINDS = [skClass, skInterface, skRecord, skEnum, skTypeAlias];
var
  Classes : TDfmClasses                ;
  Verdicts: TDictionary<string, string>;
  Aliases : TStringList                ;

  { Why no class of that name can be created, or '': one of them is a component, unknown, or no class at all. ANone = no
    index has the name. }
  function Verdict(const AName: string; out ANone: Boolean): string;
  begin
    ANone:= Verdicts.TryGetValue('?' + LowerCase(AName), Result);
    if ANone or Verdicts.TryGetValue(LowerCase(AName), Result) then Exit;
    Result:= '';
    var Holder: string:= '';
    var Loads: Boolean:= Aliases.IndexOf(AName) >= 0;
    for var St: ISymbolStore in [AStore, ALibStore] do
      for var S: TSymbol in St.FindSymbolsByNameOfKinds(AName, TYPE_KINDS) do
      begin
        var Node: TClassNode:= if S.Kind = skClass then Classes.NodeOf(St, S) else nil;
        Loads := Loads or not Classes.ChainKnown(Node) or Classes.DescendsFrom(Node, 'TComponent');
        Holder:= St.GetSymbolById(S.ParentId).Name;
      end;
    ANone:= not Loads and (Holder = '');
    if ANone then Result:= 'no indexed unit declares that class, and every unit the form uses is indexed'
    else if not Loads then Result:= Format('that class (%s) does not descend from TComponent', [Holder]);
    Verdicts.Add((if ANone then '?' else '') + LowerCase(AName), Result);
  end;

  function UsesAllIndexed(const AForm: TDfmFile): Boolean;
  begin
    for var U: string in AForm.Visible do
      if not Classes.UnitIndexed(U) then Exit(False);
    Result:= True;
  end;

var
  None: Boolean;
begin
  Result:= nil;
  if ALibStore = nil then Exit;
  Verdicts:= nil;
  Aliases := nil;
  Classes := TDfmClasses.Create(AStore, ALibStore);
  try
    Verdicts:= TDictionary<string, string>.Create;
    { Read once: asking per class name scans the literal arguments of the whole library each time. }
    Aliases := TStringList.Create;
    Aliases.CaseSensitive:= False;
    Aliases.Sorted       := True;
    Aliases.Duplicates   := dupIgnore;
    for var St: ISymbolStore in [AStore, ALibStore] do
      for var Arg: TCallLiteralArgRow in St.FindCallLiteralArgs(ALIAS_CALL, '') do Aliases.Add(Arg.Value);
    for var F: TDfmFile in DfmFiles(AStore, Classes) do
      for var Obj: TDfmObjectRow in F.Objects do
      begin
        var ClsName: string:= Trim(Obj.ClassName);
        if (Obj.Depth = 0) or not IsTypeName(ClsName) then Continue;
        var Seen: TClassNode:= Classes.ClassInForm(F, ClsName);
        if Classes.ChainKnown(Seen) and Classes.DescendsFrom(Seen, 'TComponent') then Continue;
        var Why: string:= Verdict(ClsName, None);
        if (Why = '') or (None and not UsesAllIndexed(F)) then Continue;
        Result:= Result + [DfmFinding(DFM_CLASS_NOT_COMPONENT_RULE, F.Path, Obj.StartLine, Obj.StartCol, Obj.StartLine, Obj.StartCol,
          Format('.dfm creates %s: %s, but %s -- the form will fail to load ("Class %s not found")', [Obj.Name, ClsName, Why, ClsName]))];
      end;
  finally
    Aliases .Free;
    Verdicts.Free;
    Classes .Free;
  end;
end;

end.
