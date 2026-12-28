unit DRagLint.Report.ComponentFit;

{ drag-lint 2.11: does a class fit in the place of another one? Every property the forms and the code of a project use is looked
  up in the target class, as conversion rules resolve it (DRagLint.Convert.PropCache). }

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Report.ComponentCode,
  DRagLint.Report.Components;

type
  /// <summary>What the target class says about one property.</summary>
  TFitStatus = (
    /// <summary>Published there, with the same type.</summary>
    fsFits,
    /// <summary>The target class has no such property.</summary>
    fsMissing,
    /// <summary>The target class has it, but not published, so a form file cannot set it.</summary>
    fsNotPublished,
    /// <summary>An event whose handler has other parameters there.</summary>
    fsOtherEvent,
    /// <summary>The same name with another type: look at it.</summary>
    fsOtherType,
    /// <summary>The source class does not declare it either: the class writes it itself, as Left of a component that is not visible.</summary>
    fsOwnStream);

  /// <summary>One place that uses a property.</summary>
  TFitPlace = record
    /// <summary>The full path of the file.</summary>
    FilePath: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>The component of a form file; '' for code.</summary>
    Component: string;
  end;

  /// <summary>One used property and its counterpart.</summary>
  TFitRow = record
    /// <summary>The property path; for a collection the collection itself.</summary>
    Path: string;
    /// <summary>What the target class says.</summary>
    Status: TFitStatus;
    /// <summary>The types or parameter lists that differ; '' when there is nothing to add.</summary>
    Detail: string;
    /// <summary>The type in the source class; '' = not known.</summary>
    SourceType: string;
    /// <summary>Number of components that set it in form files.</summary>
    Components: Integer;
    /// <summary>Number of places in code that set or read it.</summary>
    CodePlaces: Integer;
    /// <summary>The places, form files first.</summary>
    Places: TArray<TFitPlace>;
    /// <summary>True when a conversion loses something here.</summary>
    /// <returns>True for fsMissing, fsNotPublished and fsOtherEvent.</returns>
    function Breaks: Boolean;
  end;

  /// <summary>One source class against the target class.</summary>
  TClassFit = record
    /// <summary>The source class.</summary>
    ClassName: string;
    /// <summary>Its qualified name; '' = in no index, so types and parameters are not compared.</summary>
    QName: string;
    /// <summary>Number of components of the class in the form files.</summary>
    Components: Integer;
    /// <summary>The used properties: what breaks first, then by number of uses.</summary>
    Rows: TArray<TFitRow>;
    /// <summary>Number of rows that break.</summary>
    /// <returns>The count.</returns>
    function BreakCount: Integer;
  end;

const
  /// <summary>The names of the states in JSON.</summary>
  FIT_STATUS_NAMES: array[TFitStatus] of string = ('fits', 'missing', 'not-published', 'other-event', 'other-type', 'own-stream');
  /// <summary>The states in words, for the text and the page.</summary>
  FIT_STATUS_WORDS: array[TFitStatus] of string = ('fits', 'NOT THERE', 'NOT PUBLISHED', 'OTHER PARAMETERS', 'other type, check', 'written by the class itself, check');

/// <summary>Compares the used properties of classes with a target class.</summary>
/// <param name="pStores">Open indexes; the first that holds the target is used. Not owned.</param>
/// <param name="pTarget">The qualified name of the target class.</param>
/// <param name="pClasses">The source classes, without unit.</param>
/// <param name="pForms">The components of the form files.</param>
/// <param name="pCode">The code side; may be empty.</param>
/// <returns>One result per source class, in the order given; empty when no index holds the target.</returns>
/// <remarks>Reads the indexes only.</remarks>
function CheckComponentFit(const pStores: TArray<ISymbolStore>; const pTarget: string; const pClasses: TArray<string>; const pForms: TComponentForms;
  const pCode: TComponentCode): TArray<TClassFit>;

/// <summary>The qualified names of the classes with one name.</summary>
/// <param name="pStores">Open indexes; not owned.</param>
/// <param name="pName">A class name, with or without a unit; only its last part is compared, without case.</param>
/// <returns>Each qualified name once, sorted.</returns>
function ClassCandidates(const pStores: TArray<ISymbolStore>; const pName: string): TArray<string>;

/// <summary>The line `class not found: X`, with the full names of the classes that have this name.</summary>
/// <param name="pStores">Open indexes; not owned.</param>
/// <param name="pName">The name that was not found.</param>
/// <param name="pOption">The option it was given with, `--from`; '' = the full names are listed without one.</param>
/// <returns>One line, and one more per candidate.</returns>
function ClassNotFoundText(const pStores: TArray<ISymbolStore>; const pName, pOption: string): string;

implementation

uses
  System.SysUtils
, System.StrUtils
, System.Classes
, System.Generics.Collections
, System.Generics.Defaults
, System.RegularExpressions, DRagLint.Core.NameRegEx
, DRagLint.Core.Model
, DRagLint.Convert.PropCache
, DRagLint.Convert.PropTree
  ;

type
  TFitRun = class
  private
    FStores: TArray<ISymbolStore>;
    FTargetStore: ISymbolStore;
    FSourceStore: ISymbolStore;
    FTarget: string;
    FSource: string;
    FCaches: TObjectDictionary<string, TPropMemberCache>; { one per index, by its position }
    function CacheOf(const pStore: ISymbolStore): TPropMemberCache;
    function StoreWith(const pQName: string): ISymbolStore;
    procedure Compare(var pRow: TFitRow; pInForm: Boolean);
    function UsedRows(const pClass: string; const pForms: TComponentForms; const pCode: TComponentCode): TArray<TFitRow>;
  public
    constructor Create(const pStores: TArray<ISymbolStore>);
    destructor Destroy; override;
    function Run(const pTarget: string; const pClasses: TArray<string>; const pForms: TComponentForms; const pCode: TComponentCode): TArray<TClassFit>;
  end;

function TFitRow.Breaks: Boolean;
begin
  Result:= Status in [fsMissing, fsNotPublished, fsOtherEvent];
end;

function TClassFit.BreakCount: Integer;
begin
  Result:= 0;
  for var Row in Rows do
    if Row.Breaks then
      Inc(Result);
end;

function LastPart(const pName: string): string;
begin
  Result:= pName.Substring(pName.LastIndexOf('.') + 1);
end;

function ClassCandidates(const pStores: TArray<ISymbolStore>; const pName: string): TArray<string>;
begin
  var Names:= TStringList.Create(dupIgnore, True, False);
  try
    for var Store in pStores do
      for var Symbol in Store.FindSymbolsByNameOfKinds(LastPart(pName), [skClass]) do
        if IsUnitLevel(Store, Symbol) then
          Names.Add(Symbol.QualifiedName);
    Result:= Names.ToStringArray;
  finally
    Names.Free;
  end;
end;

function ClassNotFoundText(const pStores: TArray<ISymbolStore>; const pName, pOption: string): string;
begin
  Result:= 'class not found: ' + pName;
  var Names:= ClassCandidates(pStores, pName);
  if Length(Names) = 0 then
    Exit;
  Result:= Result + (if pName.Contains('.') then ' -- a class of this name is in another unit:' else ' -- give the name with its unit:');
  for var Name in Names do
    Result:= Result + sLineBreak + '  use: ' + (if pOption = '' then Name else pOption + ' ' + Name);  // dl:ok concat-in-loop@fabb -- 2026-12-27 CENSUS311: the few units that declare one class name
end;

constructor TFitRun.Create(const pStores: TArray<ISymbolStore>);
begin
  inherited Create;
  FStores:= pStores;
  FCaches:= TObjectDictionary<string, TPropMemberCache>.Create([doOwnsValues]);
end;

destructor TFitRun.Destroy;
begin
  FCaches.Free;
  inherited;
end;

function TFitRun.CacheOf(const pStore: ISymbolStore): TPropMemberCache;
begin
  var Key:= '';
  for var I:= 0 to High(FStores) do
    if FStores[I] = pStore then
      Key:= I.ToString;
  if FCaches.TryGetValue(Key, Result) then
    Exit;
  var Options:= Default(TPropTreeOptions);
  Options.ToPersistent:= True;
  Result:= TPropMemberCache.Create(pStore, Options);
  FCaches.Add(Key, Result);
end;

function TFitRun.StoreWith(const pQName: string): ISymbolStore;
begin
  if pQName <> '' then
    for var Store in FStores do
      if CacheOf(Store).MembersOf(pQName).RootType <> '' then
        Exit(Store);
  Result:= nil;
end;

{ `procedure(Sender: TObject; X, Y: Integer) of object` as `procedure(TObject;Integer;Integer)`: names, spaces and unit names do not
  matter, order, passing and types do. }
function NormalSignature(const pText: string): string;
const
  PARAMETERS = 2; { groups of the expression }
  FUNCTION_TYPE = 3;
begin
  Result:= '';
  var Found:= TRegEx.Match(pText, '^\s*(procedure|function)\s*(?:\(([^)]*)\))?\s*(?::\s*([\w.]+))?', [roIgnoreCase]);
  if not Found.Success then
    Exit;
  var Parts: TArray<string>:= nil;
  if Found.Groups.Count > PARAMETERS then
    for var Group in Found.Groups[PARAMETERS].Value.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    begin
      var Halves:= Group.Split([':']);
      var Left:= Halves[0].Trim;
      var Passing:= '';
      for var Word in ['var ', 'const ', 'out '] do
        if StartsText(Word, Left) then
        begin
          Passing:= Word;
          Left:= Left.Substring(Length(Word));
        end;
      var TypeName:= if Length(Halves) > 1 then LastPart(Halves[1].Split(['='])[0].Trim) else '';
      for var Name in Left.Split([',']) do
        if Name.Trim <> '' then
          Parts:= Parts + [Passing + TypeName];
    end;
  Result:= LowerCase(Found.Groups[1].Value) + '(' + LowerCase(string.Join(';', Parts)) + ')';
  if Found.Groups.Count > FUNCTION_TYPE then
    Result:= Result + LowerCase(LastPart(Found.Groups[FUNCTION_TYPE].Value));
end;

{ The parameter list of an event type; '' when the type is no event or two units declare it differently and none of them is the
  unit of the property. }
function EventText(const pStore: ISymbolStore; const pType, pDeclaredIn: string): string;
begin
  Result:= '';
  var Home:= pDeclaredIn.Substring(0, pDeclaredIn.LastIndexOf('.') + 1);
  var Differs:= False;
  for var Symbol in pStore.FindSymbolsByNameOfKinds(LastPart(pType), [skTypeAlias]) do
  begin
    if NormalSignature(Symbol.Signature) = '' then
      Continue;
    if SameText(Symbol.QualifiedName, Home + LastPart(pType)) then
      Exit(Symbol.Signature);
    Differs:= Differs or ((Result <> '') and (NormalSignature(Result) <> NormalSignature(Symbol.Signature)));
    Result:= Symbol.Signature;
  end;
  if Differs then
    Result:= '';
end;

{ Fills Path (cut to the part the source class declares), Status and Detail. }
procedure TFitRun.Compare(var pRow: TFitRow; pInForm: Boolean);
begin
  var Surface:= if pInForm then psDfm else psPas;
  var Source:= Default(TPathResolution);
  if FSourceStore <> nil then
  begin
    { `Glyph.Data` and `Lines.Strings`: the last part is written by the class of the property itself }
    var Declared:= pRow.Path;
    while Declared <> '' do
    begin
      Source:= CacheOf(FSourceStore).ResolvePathEx(FSource, Declared, Surface);
      if Source.Outcome <> poNotFound then
        Break;
      Declared:= Declared.Substring(0, Declared.LastIndexOf('.'));
    end;
    if (Declared = '') and CacheOf(FTargetStore).ResolvePath(FTarget, pRow.Path, Surface, Source.Node) then
      Exit; { status fsFits }
    if Declared = '' then
    begin
      pRow.Status:= fsOwnStream;
      Exit;
    end;
    pRow.Path:= Declared;
    pRow.SourceType:= Source.Node.TypeName;
  end;
  var Target:= CacheOf(FTargetStore).ResolvePathEx(FTarget, pRow.Path, Surface);
  if (Target.Outcome = poNotFound) and (FSourceStore = nil) and MatchText(LastPart(pRow.Path), ['Data', 'Strings']) and pRow.Path.Contains('.') then
  begin
    pRow.Path:= pRow.Path.Substring(0, pRow.Path.LastIndexOf('.'));
    Target:= CacheOf(FTargetStore).ResolvePathEx(FTarget, pRow.Path, Surface);
  end;
  case Target.Outcome of
    poNotFound: pRow.Status:= fsMissing;
    poUnreachable:
    begin
      if Source.Outcome = poUnreachable then
      begin
        { set in a form file although the source class does not publish it: that class writes it itself, as TControl does with
          IsControl. Two classes with that ancestor both read it. }
        pRow.Status:= if SameText(Source.DeclaringClass, Target.DeclaringClass) then fsFits else fsOwnStream;
        Exit;
      end;
      pRow.Status:= fsNotPublished;
      pRow.Detail:= Format('%s in %s', [Target.Visibility, Target.DeclaringClass]);
    end;
  else
    if (FSourceStore = nil) or (Source.Outcome <> poFound) then
      Exit;
    var Here:= EventText(FSourceStore, Source.Node.TypeName, Source.Node.DeclaredIn);
    var There:= EventText(FTargetStore, Target.Node.TypeName, Target.Node.DeclaredIn);
    if (Here <> '') and (There <> '') then
    begin
      if NormalSignature(Here) <> NormalSignature(There) then
      begin
        pRow.Status:= fsOtherEvent;
        pRow.Detail:= Here + ' -> ' + There;
      end;
    end
    else if not SameText(LastPart(Source.Node.TypeName), LastPart(Target.Node.TypeName)) and not MatchText('unknown', [Source.Node.TypeName, Target.Node.TypeName]) then
    begin
      pRow.Status:= fsOtherType;
      pRow.Detail:= Source.Node.TypeName + ' -> ' + Target.Node.TypeName;
    end;
  end;
end;

{ One row per used property, compared; two paths that end at the same declared property are one row. }
function TFitRun.UsedRows(const pClass: string; const pForms: TComponentForms; const pCode: TComponentCode): TArray<TFitRow>;
var
  Rows: TDictionary<string, TFitRow>;
  Compared: TDictionary<string, TFitRow>;

  function RowFor(const pPath: string; pInForm: Boolean; out pKey: string): TFitRow;
  begin
    var Asked:= Format('%d|%s', [Ord(pInForm), LowerCase(PropertyOfItem(pPath))]);
    if not Compared.TryGetValue(Asked, Result) then
    begin
      Result:= Default(TFitRow);
      Result.Path:= PropertyOfItem(pPath);
      Compare(Result, pInForm);
      Compared.Add(Asked, Result);
    end;
    pKey:= LowerCase(Result.Path);
    var Known: TFitRow;
    if not Rows.TryGetValue(pKey, Known) then
      Exit;
    { what a form file cannot set is worse than what code can }
    if Known.Status = fsFits then
    begin
      Known.Status:= Result.Status;
      Known.Detail:= Result.Detail;
    end;
    Result:= Known;
  end;

begin
  Rows:= TDictionary<string, TFitRow>.Create;
  Compared:= TDictionary<string, TFitRow>.Create;
  var Seen:= TDictionary<string, Boolean>.Create;
  try
    for var Component in pForms.Components do
      if SameText(Component.ClassName, pClass) then
      begin
        Seen.Clear; { a component counts once per property }
        for var Prop in Component.Props do
        begin
          var Key: string;
          var Row:= RowFor(Prop.Path, True, Key);
          if not Seen.TryAdd(Key, True) then
            Continue;
          Inc(Row.Components);
          var Place: TFitPlace;
          Place.FilePath:= pForms.Forms[Component.FormNo].FilePath;
          Place.Line:= Prop.Line;
          Place.Component:= Component.Path;
          Row.Places:= Row.Places + [Place];
          Rows.AddOrSetValue(Key, Row);
        end;
      end;
    for var Use in pCode.Uses_ do
      if SameText(Use.ClassName, pClass) then
      begin
        var Key: string;
        var Row:= RowFor(Use.Path, False, Key);
        Inc(Row.CodePlaces);
        var Place:= Default(TFitPlace);
        Place.FilePath:= Use.FilePath;
        Place.Line:= Use.Line;
        Row.Places:= Row.Places + [Place];
        Rows.AddOrSetValue(Key, Row);
      end;
    Result:= Rows.Values.ToArray;
  finally
    Seen.Free;
    Compared.Free;
    Rows.Free;
  end;
  TArray.Sort<TFitRow>(Result, TComparer<TFitRow>.Construct(
    function(const pLeft, pRight: TFitRow): Integer
    begin
      Result:= Ord(pRight.Breaks) - Ord(pLeft.Breaks);
      if Result = 0 then
        Result:= (pRight.Components + pRight.CodePlaces) - (pLeft.Components + pLeft.CodePlaces);
      if Result = 0 then
        Result:= CompareText(pLeft.Path, pRight.Path);
    end));
end;

function TFitRun.Run(const pTarget: string; const pClasses: TArray<string>; const pForms: TComponentForms; const pCode: TComponentCode): TArray<TClassFit>;
begin
  Result:= nil;
  FTarget:= pTarget;
  FTargetStore:= StoreWith(pTarget);
  if FTargetStore = nil then
    Exit;
  for var Name in pClasses do
  begin
    var Fit:= Default(TClassFit);
    Fit.ClassName:= LastPart(Name);
    FSource:= if Name.Contains('.') then Name else '';
    var UnitName:= pCode.OriginOf(Fit.ClassName).UnitName;
    if (FSource = '') and (UnitName <> '') then
      FSource:= UnitName + '.' + Fit.ClassName;
    if FSource = '' then
    begin
      var Names:= ClassCandidates(FStores, Name);
      if Length(Names) = 1 then
        FSource:= Names[0];
    end;
    FSourceStore:= StoreWith(FSource);
    if FSourceStore <> nil then
      Fit.QName:= FSource;
    for var Component in pForms.Components do
      if SameText(Component.ClassName, Fit.ClassName) and not Component.IsOverride then
        Inc(Fit.Components);
    Fit.Rows:= UsedRows(Fit.ClassName, pForms, pCode);
    Result:= Result + [Fit];
  end;
end;

function CheckComponentFit(const pStores: TArray<ISymbolStore>; const pTarget: string; const pClasses: TArray<string>; const pForms: TComponentForms;
  const pCode: TComponentCode): TArray<TClassFit>;
begin
  var Run:= TFitRun.Create(pStores);
  try
    Result:= Run.Run(pTarget, pClasses, pForms, pCode);
  finally
    Run.Free;
  end;
end;

end.