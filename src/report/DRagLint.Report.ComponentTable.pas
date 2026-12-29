unit DRagLint.Report.ComponentTable;

{ drag-lint 2.11: the component census as rows -- one per class, with its properties, events and places. }

interface

uses
  DRagLint.Report.ComponentCode,
  DRagLint.Report.Components;

type
  /// <summary>One place of a class or property.</summary>
  TCensusPlace = record
    /// <summary>The full path of the file.</summary>
    FilePath: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>The component of a form file; '' for code.</summary>
    Component: string;
    /// <summary>`dfm`, `inherited` (a descendant form changes the component), `set`, `read` or `create`.</summary>
    Kind: string;
    /// <summary>The method of an event in a form file; '' otherwise.</summary>
    Handler: string;
  end;

  /// <summary>One value of a property and how often it stands in the form files.</summary>
  TCensusValue = record
    /// <summary>The value, as TSetProperty.Value.</summary>
    Text: string;
    /// <summary>Number of components with it; for a property of collection items the number of items.</summary>
    Count: Integer;
  end;

  /// <summary>One property of a class.</summary>
  TCensusProp = record
    /// <summary>The property path, as TSetProperty.Path.</summary>
    Path: string;
    /// <summary>True when a form file wires a method to it.</summary>
    IsEvent: Boolean;
    /// <summary>Number of component blocks that set it.</summary>
    Components: Integer;
    /// <summary>The values in the form files, the most frequent first; empty for an event.</summary>
    Values: TArray<TCensusValue>;
    /// <summary>Number of components of the class whose form file does not set it; NOT_COUNTED for an event and for a property of collection items.
    /// A block of a descendant form that only changes an inherited component does not count.</summary>
    NotSet: Integer;
    /// <summary>What the property is when the form file does not set it, from the `default` clause; '' = not known.</summary>
    DefaultText: string;
    /// <summary>The value of a component without a line can also come from its parent, an action or code (a `stored` clause).</summary>
    DefaultMayDiffer: Boolean;
    /// <summary>Number of assignments in code.</summary>
    CodeSets: Integer;
    /// <summary>Number of reads in code.</summary>
    CodeReads: Integer;
    /// <summary>The places, form files first.</summary>
    Places: TArray<TCensusPlace>;
  end;

  /// <summary>One component class.</summary>
  TCensusClass = record
    /// <summary>The class.</summary>
    Name: string;
    /// <summary>Its unit and library.</summary>
    Origin: TClassOrigin;
    /// <summary>Number of components the form files declare.</summary>
    Components: Integer;
    /// <summary>Number of form files that declare one.</summary>
    Forms: Integer;
    /// <summary>Number of blocks in descendant forms that change an inherited component.</summary>
    Overrides: Integer;
    /// <summary>Number of constructor calls in code.</summary>
    Creates: Integer;
    /// <summary>The properties, most used first; events after them.</summary>
    Props: TArray<TCensusProp>;
    /// <summary>The components and constructor calls.</summary>
    Places: TArray<TCensusPlace>;
  end;

const
  /// <summary>TCensusProp.NotSet when the number has no meaning.</summary>
  NOT_COUNTED = -1;

/// <summary>Counts the components per class.</summary>
/// <param name="pForms">The components of the form files.</param>
/// <param name="pCode">The code side; may be empty.</param>
/// <param name="pClasses">Only these classes, without case, unit names ignored; empty = all.</param>
/// <returns>The classes, most components first, then by name. Every class asked for has a row, also one that is not used.</returns>
function CountComponents(const pForms: TComponentForms; const pCode: TComponentCode; const pClasses: TArray<string>): TArray<TCensusClass>;

/// <summary>The values of a property on one line: `bvNone 20, bvLowered 3; not set: 11 (default bvRaised)`.</summary>
/// <param name="pProp">The property.</param>
/// <param name="pMost">The number of values shown; the others are counted.</param>
/// <returns>The line; '' for an event.</returns>
function ValuesText(const pProp: TCensusProp; pMost: Integer): string;

implementation

uses
  System.SysUtils
, System.Generics.Collections
, System.Generics.Defaults
  ;

type
  { One class while it is counted. }
  TClassCount = class
  public
    Row: TCensusClass;
    LastForm: Integer;
    Props: TDictionary<string, TCensusProp>;
    PropPlaces: TObjectDictionary<string, TList<TCensusPlace>>;
    PropValues: TObjectDictionary<string, TDictionary<string, Integer>>;
    SetHere: TDictionary<string, Integer>; { components that a form declares and that set the property }
    Places: TList<TCensusPlace>;
    constructor Create(const pName: string);
    destructor Destroy; override;
    procedure AddComponent(const pComponent: TFormComponent; const pFilePath: string);
    procedure AddUse(const pUse: TComponentCodeUse);
    function PropFor(const pPath: string; const pPlace: TCensusPlace): TCensusProp;
    procedure AddValue(const pKey, pValue: string);
    function ValuesOf(const pKey: string): TArray<TCensusValue>;
    function Finished: TCensusClass;
  end;

constructor TClassCount.Create(const pName: string);
begin
  inherited Create;
  Row.Name:= pName;
  LastForm:= -1;
  Props:= TDictionary<string, TCensusProp>.Create;
  PropPlaces:= TObjectDictionary<string, TList<TCensusPlace>>.Create([doOwnsValues]);
  PropValues:= TObjectDictionary<string, TDictionary<string, Integer>>.Create([doOwnsValues]);
  SetHere:= TDictionary<string, Integer>.Create;
  Places:= TList<TCensusPlace>.Create;
end;

destructor TClassCount.Destroy;
begin
  Places.Free;
  SetHere.Free;
  PropValues.Free;
  PropPlaces.Free;
  Props.Free;
  inherited;
end;

function TClassCount.PropFor(const pPath: string; const pPlace: TCensusPlace): TCensusProp;
begin
  var Key:= LowerCase(pPath);
  if not Props.TryGetValue(Key, Result) then
  begin
    Result:= Default(TCensusProp);
    Result.Path:= pPath;
    PropPlaces.Add(Key, TList<TCensusPlace>.Create);
  end;
  PropPlaces[Key].Add(pPlace);
end;

procedure TClassCount.AddValue(const pKey, pValue: string);
begin
  var Values: TDictionary<string, Integer>;
  if not PropValues.TryGetValue(pKey, Values) then
  begin
    Values:= TDictionary<string, Integer>.Create;
    PropValues.Add(pKey, Values);
  end;
  var Count: Integer;
  if not Values.TryGetValue(pValue, Count) then
    Count:= 0;
  Values.AddOrSetValue(pValue, Count + 1);
end;

function TClassCount.ValuesOf(const pKey: string): TArray<TCensusValue>;
begin
  Result:= nil;
  var Values: TDictionary<string, Integer>;
  if not PropValues.TryGetValue(pKey, Values) then
    Exit;
  for var Pair in Values do
  begin
    var Item: TCensusValue;
    Item.Text:= Pair.Key;
    Item.Count:= Pair.Value;
    Result:= Result + [Item];
  end;
  TArray.Sort<TCensusValue>(Result, TComparer<TCensusValue>.Construct(
    function(const pLeft, pRight: TCensusValue): Integer
    begin
      Result:= pRight.Count - pLeft.Count;
      if Result = 0 then
        Result:= CompareStr(pLeft.Text, pRight.Text);
    end));
end;

procedure TClassCount.AddComponent(const pComponent: TFormComponent; const pFilePath: string);
begin
  var Place:= Default(TCensusPlace);
  Place.FilePath:= pFilePath;
  Place.Line:= pComponent.Line;
  Place.Component:= pComponent.Path;
  Place.Kind:= if pComponent.IsOverride then 'inherited' else 'dfm';
  Places.Add(Place);
  if pComponent.IsOverride then
    Inc(Row.Overrides)
  else
  begin
    Inc(Row.Components);
    if LastForm <> pComponent.FormNo then
      Inc(Row.Forms);
    LastForm:= pComponent.FormNo; { the components come form by form }
  end;
  var Seen:= TDictionary<string, Boolean>.Create;
  try
    for var Prop in pComponent.Props do
    begin
      var Key:= LowerCase(Prop.Path);
      AddValue(Key, Prop.Value);
      if not Seen.TryAdd(Key, True) then
        Continue; { the same property of the next collection item }
      if not pComponent.IsOverride then
      begin
        var Declared: Integer;
        if not SetHere.TryGetValue(Key, Declared) then
          Declared:= 0;
        SetHere.AddOrSetValue(Key, Declared + 1);
      end;
      Place.Line:= Prop.Line;
      Place.Handler:= Prop.Handler;
      var Count:= PropFor(Prop.Path, Place);
      Inc(Count.Components);
      Count.IsEvent:= Count.IsEvent or (Prop.Handler <> '');
      Props.AddOrSetValue(Key, Count);
    end;
  finally
    Seen.Free;
  end;
end;

procedure TClassCount.AddUse(const pUse: TComponentCodeUse);
begin
  var Place:= Default(TCensusPlace);
  Place.FilePath:= pUse.FilePath;
  Place.Line:= pUse.Line;
  Place.Kind:= if pUse.IsSet then 'set' else 'read';
  var Count:= PropFor(pUse.Path, Place);
  if pUse.IsSet then
    Inc(Count.CodeSets)
  else
    Inc(Count.CodeReads);
  Props.AddOrSetValue(LowerCase(pUse.Path), Count);
end;

function TClassCount.Finished: TCensusClass;
begin
  Result:= Row;
  Result.Places:= Places.ToArray;
  for var Pair in Props do
  begin
    var Prop:= Pair.Value;
    Prop.Places:= PropPlaces[Pair.Key].ToArray;
    Prop.NotSet:= NOT_COUNTED;
    if not Prop.IsEvent then
    begin
      Prop.Values:= ValuesOf(Pair.Key);
      var Declared: Integer;
      if not SetHere.TryGetValue(Pair.Key, Declared) then
        Declared:= 0;
      if PropertyOfItem(Prop.Path) = Prop.Path then
        Prop.NotSet:= Row.Components - Declared;
    end;
    Result.Props:= Result.Props + [Prop];
  end;
  TArray.Sort<TCensusProp>(Result.Props, TComparer<TCensusProp>.Construct(
    function(const pLeft, pRight: TCensusProp): Integer
    begin
      Result:= Ord(pLeft.IsEvent) - Ord(pRight.IsEvent);
      if Result = 0 then
        Result:= pRight.Components - pLeft.Components;
      if Result = 0 then
        Result:= pRight.CodeSets - pLeft.CodeSets;
      if Result = 0 then
        Result:= CompareText(pLeft.Path, pRight.Path);
    end));
end;

function CountComponents(const pForms: TComponentForms; const pCode: TComponentCode; const pClasses: TArray<string>): TArray<TCensusClass>;
begin
  Result:= nil;
  var Counts:= TObjectDictionary<string, TClassCount>.Create([doOwnsValues]);
  try
    for var Name in pClasses do
    begin
      var Bare:= Name.Substring(Name.LastIndexOf('.') + 1);
      if not Counts.ContainsKey(LowerCase(Bare)) then
        Counts.Add(LowerCase(Bare), TClassCount.Create(Bare));
    end;
    var All:= Counts.Count = 0;
    var Count: TClassCount;
    for var Component in pForms.Components do
    begin
      if not Counts.TryGetValue(LowerCase(Component.ClassName), Count) then
      begin
        if not All then
          Continue;
        Count:= TClassCount.Create(Component.ClassName);
        Counts.Add(LowerCase(Component.ClassName), Count);
      end;
      Count.AddComponent(Component, pForms.Forms[Component.FormNo].FilePath);
    end;
    for var Item in pCode.Creates do
    begin
      if not Counts.TryGetValue(LowerCase(Item.ClassName), Count) then
      begin
        if not All then
          Continue;
        Count:= TClassCount.Create(Item.ClassName);
        Counts.Add(LowerCase(Item.ClassName), Count);
      end;
      Inc(Count.Row.Creates);
      var Place:= Default(TCensusPlace);
      Place.FilePath:= Item.FilePath;
      Place.Line:= Item.Line;
      Place.Kind:= 'create';
      Count.Places.Add(Place);
    end;
    for var Use in pCode.Uses_ do
      if Counts.TryGetValue(LowerCase(Use.ClassName), Count) then
        Count.AddUse(Use);
    for Count in Counts.Values do
    begin
      var Row:= Count.Finished;
      Row.Origin:= pCode.OriginOf(Row.Name);
      Result:= Result + [Row];
    end;
  finally
    Counts.Free;
  end;
  TArray.Sort<TCensusClass>(Result, TComparer<TCensusClass>.Construct(
    function(const pLeft, pRight: TCensusClass): Integer
    begin
      Result:= pRight.Components - pLeft.Components;
      if Result = 0 then
        Result:= CompareText(pLeft.Name, pRight.Name);
    end));
end;

function ValuesText(const pProp: TCensusProp; pMost: Integer): string;
begin
  var Parts: TArray<string>:= nil;
  if (Length(pProp.Values) > pMost) and (pProp.Values[0].Count = 1) then
    Parts:= [Format('%d different values', [Length(pProp.Values)])]
  else
    for var I:= 0 to High(pProp.Values) do
      if I < pMost then
        Parts:= Parts + [Format('%s %d', [pProp.Values[I].Text, pProp.Values[I].Count])]
      else
      begin
        Parts:= Parts + [Format('... %d more value(s)', [Length(pProp.Values) - pMost])];
        Break;
      end;
  Result:= string.Join(', ', Parts);
  if pProp.NotSet <= 0 then
    Exit;
  Result:= Result + (if Result = '' then '' else '; ') + Format('not set: %d', [pProp.NotSet]);
  if pProp.DefaultText <> '' then
    Result:= Result + Format(' (default %s%s)', [pProp.DefaultText, if pProp.DefaultMayDiffer then ', or as the parent, an action or code sets it' else '']);
end;

end.