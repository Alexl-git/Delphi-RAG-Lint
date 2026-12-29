unit DRagLint.V312.ActsWhenLoaded;

{ A component can work only by being on the form: it hooks the form, registers itself or stops a second copy of the program when the
  form is loaded, or it is there for the unit it brings into the program. Asked by dfm-component-unused after its table of well-known
  classes (DRagLint.V290.ActingComponents) gave no answer: this unit reads the source of the class, wherever an index names it. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>Tells from the source of a component class whether an object of it works without being named.</summary>
  /// <remarks>Not thread-safe. Does not own the stores and must not outlive them. Answers are cached per class and uses list.</remarks>
  TLoadedComponents = class
  strict private
    FStore  : ISymbolStore;
    FLib    : ISymbolStore;
    FAnswers: TDictionary<string, Boolean>;
    FSources: TDictionary<string, TArray<string>>;
    function LinesOf(const APath: string): TArray<string>;
    function BodyOf(const APath: string; AFirst, ALast: Integer): string;
    function Judge(const AClass: string; const AUses: TArray<string>): Boolean;
    class function FindClass(const AStore: ISymbolStore; const AClass: string; const AUses: TArray<string>): Int64;
    function RunsWhenLoaded(const AStore: ISymbolStore; AId: Int64; out ADirect: Boolean): Boolean;
    class function OffersNothing(const AStore: ISymbolStore; AId: Int64): Boolean;
    function UnitStartsUp(const AStore: ISymbolStore; AId: Int64): Boolean;
  public
    /// <summary>Opens the reader over a project index and the platform library.</summary>
    /// <param name="AStore">The project index (SQLite); not nil.</param>
    /// <param name="ALibStore">The platform library index, or nil.</param>
    constructor Create(const AStore, ALibStore: ISymbolStore);
    /// <summary>Frees the caches.</summary>
    destructor Destroy; override;
    /// <summary>Whether an object of the class does its work by standing on the form.</summary>
    /// <param name="AClass">Class name as the form file writes it.</param>
    /// <param name="AUses">Lower-case unit names the form unit uses; of several classes of one name the one in a used unit counts.</param>
    /// <returns>True when Loaded or AfterConstruction of the class or of an ancestor, or a method of the same class they call, does something
    /// that is left out at design time (csDesigning); True when neither the class nor its ancestors below TComponent offer a method or
    /// a property and the unit has an initialization section: the component is there to bring its unit. False when the source is not known, and for datasets, data
    /// sources, connections and dialogs: what these do at loading serves whoever names them. A menu counts when its own loading
    /// method does so.</returns>
    function Acts(const AClass: string; const AUses: TArray<string>): Boolean;
  end;

implementation

uses
  DRagLint.Sql.WideBind
  , DRagLint.Core.Encoding
  , System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx
  , Data.DB
  , FireDAC.Comp.Client
  , FireDAC.Stan.Param
  , DRagLint.Storage.SQLite
  ;

const
  MAX_ANCESTORS = 32;  { a circle of names ends here }
  { the chain ends at one of these: a plain component }
  PLAIN_ROOTS: array[0..1] of string = ('TComponent', 'TFmxObject');
  { they load themselves for the object that names them }
  SERVES_OTHERS: array[0..7] of string = ('TDataSet', 'TDataSource', 'TCustomConnection', 'TCommonDialog', 'TCustomImageList',
    'TCustomActionList', 'TBasicAction', 'TdxBarComponent');
  MENU_ROOT = 'TMenu';  { what a menu does at loading serves its form, but a descendant can work on the form itself }
  RX_COMMENT = '\{[^$][^}]*\}|\(\*.*?\*\)|//[^\n]*';
  { An else branch that only raises again reports an error, it does no work of its own.
    "not (csDesigning in ComponentState)", "if csDesigning in ComponentState then Exit", "then .. else ..", "ComponentState * [csDesigning, csLoading] = []" }
  RX_RUN_TIME_ONLY = '\bnot\s*\(+\s*csDesigning\s+in\b|\bcsDesigning\s+in\s+[\w.]*ComponentState\b[^;]*?\bthen\s+(begin\s+)?Exit\b|' +
    '\bcsDesigning\s+in\s+[\w.]*ComponentState\b[^;]*?\bthen\b[^;]*?\belse\b(?![^;]*\braise\b)|' +
    'ComponentState\s*\*\s*\[[^\]]*csDesigning[^\]]*\]\s*=\s*\[\s*\]|\[[^\]]*csDesigning[^\]]*\]\s*\*\s*ComponentState\s*=\s*\[\s*\]';

type
  TMethodBody = record
    Name: string;
    Path: string;
    First: Integer;
    Last: Integer;
  end;

function OpenQuery(const AStore: ISymbolStore; const ASql: string): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  Result.Connection:= (AStore as TSQLiteSymbolStore).GetConnection;
  Result.SQL.Text:= ASql;
end;

constructor TLoadedComponents.Create(const AStore, ALibStore: ISymbolStore);
begin
  inherited Create;
  FStore:= AStore;
  FLib:= if (ALibStore <> nil) and (ALibStore is TSQLiteSymbolStore) then ALibStore else nil;
  FAnswers:= TDictionary<string, Boolean>.Create;
  FSources:= TDictionary<string, TArray<string>>.Create;
end;

destructor TLoadedComponents.Destroy;
begin
  FSources.Free;
  FAnswers.Free;
  inherited Destroy;
end;

function TLoadedComponents.LinesOf(const APath: string): TArray<string>;
begin
  if FSources.TryGetValue(LowerCase(APath), Result) then Exit;
  Result:= if FileExists(APath) then ReadSourceFileLines(APath) else nil;
  FSources.Add(LowerCase(APath), Result);
end;

{ The lines without comments; '' when the file is shorter than the index says. }
function TLoadedComponents.BodyOf(const APath: string; AFirst, ALast: Integer): string;
begin
  var Lines: TArray<string>:= LinesOf(APath);
  if (AFirst < 1) or (ALast < AFirst) or (ALast > Length(Lines)) then Exit('');
  Result:= TRegEx.Replace(string.Join(#10, Copy(Lines, AFirst - 1, ALast - AFirst + 1)), RX_COMMENT, ' ', [roSingleLine]);
end;

{ The full declaration of a class: in a used unit when there is one, else the first; 0 = none. }
class function TLoadedComponents.FindClass(const AStore: ISymbolStore; const AClass: string; const AUses: TArray<string>): Int64;
begin
  Result:= 0;
  if AStore = nil then Exit;
  var Q: TFDQuery:= OpenQuery(AStore, 'SELECT s.id, s.qualified_name FROM symbols s WHERE s.name = :n COLLATE NOCASE AND s.kind = ''class'' ' +
    'AND COALESCE(s.section, '''') <> ''implementation'' ORDER BY EXISTS (SELECT 1 FROM type_ancestors a WHERE a.symbol_id = s.id) DESC, s.id');
  try
    BindText(Q.ParamByName('n'), AClass);
    Q.Open;
    while not Q.Eof do
    begin
      if Result = 0 then Result:= Q.Fields[0].AsLargeInt;
      var Home: string:= LowerCase(Copy(Q.Fields[1].AsString, 1, Length(Q.Fields[1].AsString) - Length(AClass) - 1));
      for var U: string in AUses do
        if (Home <> '') and ((Home = U) or EndsStr('.' + U, Home)) then Exit(Q.Fields[0].AsLargeInt);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ ADirect: the loading method itself says so, not only a method it calls. }
function TLoadedComponents.RunsWhenLoaded(const AStore: ISymbolStore; AId: Int64; out ADirect: Boolean): Boolean;
begin
  Result := False;
  ADirect:= False;
  var Bodies: TArray<TMethodBody>:= nil;
  var Q: TFDQuery:= OpenQuery(AStore, 'SELECT s.name, f.path, s.impl_start_line, s.impl_end_line FROM symbols s ' +
    'JOIN files f ON f.id = COALESCE(s.impl_file_id, s.file_id) WHERE s.parent_id = :p AND s.impl_start_line > 0');
  try
    Q.ParamByName('p').AsLargeInt:= AId;
    Q.Open;
    while not Q.Eof do
    begin
      var Body: TMethodBody;
      Body.Name := Q.Fields[0].AsString;
      Body.Path := Q.Fields[1].AsString;
      Body.First:= Q.Fields[2].AsInteger;
      Body.Last := Q.Fields[3].AsInteger;
      Bodies:= Bodies + [Body];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  var RunTimeOnly: TRegEx:= TRegEx.Create(RX_RUN_TIME_ONLY, [roIgnoreCase, roSingleLine]);
  for var Start: TMethodBody in Bodies do
  begin
    if not MatchText(Start.Name, ['Loaded', 'AfterConstruction']) then Continue;
    var Text: string:= BodyOf(Start.Path, Start.First, Start.Last);
    ADirect:= RunTimeOnly.IsMatch(Text);
    if ADirect then Exit(True);
    for var Called: TMethodBody in Bodies do
      if not SameText(Called.Name, Start.Name) and TRegEx.IsMatch(Text, '(?<![\w.])' + TRegEx.Escape(Called.Name) + '\b', [roIgnoreCase])
         and RunTimeOnly.IsMatch(BodyOf(Called.Path, Called.First, Called.Last)) then Result:= True;
  end;
end;

{ No method, property or event that another object or code could use. }
class function TLoadedComponents.OffersNothing(const AStore: ISymbolStore; AId: Int64): Boolean;
begin
  var Q: TFDQuery:= OpenQuery(AStore, 'SELECT 1 FROM symbols WHERE parent_id = :p AND kind NOT IN (''constructor'', ''destructor'') ' +
    'AND COALESCE(modifiers, '''') NOT LIKE ''%private%'' LIMIT 1');
  try
    Q.ParamByName('p').AsLargeInt:= AId;
    Q.Open;
    Result:= Q.Eof;
  finally
    Q.Free;
  end;
end;

{ The unit of the class does something when the program starts: it has an initialization section. }
function TLoadedComponents.UnitStartsUp(const AStore: ISymbolStore; AId: Int64): Boolean;
begin
  Result:= False;
  var Section: TRegEx:= TRegEx.Create('^\s*initialization\b', [roIgnoreCase]);
  var Q: TFDQuery:= OpenQuery(AStore, 'SELECT f.path FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.id = :id');
  try
    Q.ParamByName('id').AsLargeInt:= AId;
    Q.Open;
    if not Q.Eof then
      for var Line: string in LinesOf(Q.Fields[0].AsString) do
        if Section.IsMatch(Line) then Exit(True);
  finally
    Q.Free;
  end;
end;

function TLoadedComponents.Judge(const AClass: string; const AUses: TArray<string>): Boolean;
begin
  Result:= False;
  var Runs: Boolean:= False;
  var Direct: Boolean:= False;
  var Empty: Boolean:= True;
  var StartsUp: Boolean:= False;
  var Name: string:= AClass;
  var Store: ISymbolStore:= nil;
  var Id: Int64:= 0;
  for var Step: Integer:= 1 to MAX_ANCESTORS do
  begin
    if MatchText(Name, SERVES_OTHERS) then Exit(False);
    if SameText(Name, MENU_ROOT) then Exit(Direct); { a menu that calls a method to paint its items paints nothing when nobody shows it }
    if MatchText(Name, PLAIN_ROOTS) then Exit(Runs or (Empty and StartsUp));
    if Id = 0 then
    begin
      Store:= FStore;
      Id:= FindClass(FStore, Name, AUses);
      if Id = 0 then
      begin
        Store:= FLib;
        Id:= FindClass(FLib, Name, AUses);
      end;
      if Id = 0 then Exit(False); { neither its source nor its place in the family is known }
    end;
    var Here: Boolean;
    if RunsWhenLoaded(Store, Id, Here) then Runs:= True;
    Direct:= Direct or Here;
    Empty:= Empty and OffersNothing(Store, Id);
    StartsUp:= StartsUp or (Empty and UnitStartsUp(Store, Id));
    var Q: TFDQuery:= OpenQuery(Store, 'SELECT ancestor_name, ancestor_symbol_id FROM type_ancestors WHERE symbol_id = :id AND ordinal = 0');
    try
      Q.ParamByName('id').AsLargeInt:= Id;
      Q.Open;
      if Q.Eof then Exit(False);
      Name:= Copy(Q.Fields[0].AsString, LastDelimiter('.', Q.Fields[0].AsString) + 1, MaxInt);
      Id:= if Q.Fields[1].IsNull then 0 else Q.Fields[1].AsLargeInt;
    finally
      Q.Free;
    end;
  end;
end;

function TLoadedComponents.Acts(const AClass: string; const AUses: TArray<string>): Boolean;
begin
  var Key: string:= LowerCase(AClass) + '|' + string.Join(',', AUses);
  if FAnswers.TryGetValue(Key, Result) then Exit;
  Result:= Judge(AClass, AUses);
  FAnswers.Add(Key, Result);
end;

end.
