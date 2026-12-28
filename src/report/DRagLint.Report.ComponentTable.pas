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

  /// <summary>One property of a class.</summary>
  TCensusProp = record
    /// <summary>The property path, as TSetProperty.Path.</summary>
    Path: string;
    /// <summary>True when a form file wires a method to it.</summary>
    IsEvent: Boolean;
    /// <summary>Number of component blocks that set it.</summary>
    Components: Integer;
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

/// <summary>Counts the components per class.</summary>
/// <param name="pForms">The components of the form files.</param>
/// <param name="pCode">The code side; may be empty.</param>
/// <param name="pClasses">Only these classes, without case, unit names ignored; empty = all.</param>
/// <returns>The classes, most components first, then by name. Every class asked for has a row, also one that is not used.</returns>
function CountComponents(const pForms: TComponentForms; const pCode: TComponentCode; const pClasses: TArray<string>): TArray<TCensusClass>;

implementation

uses
  System.SysUtils
, System.StrUtils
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
    Places: TList<TCensusPlace>;
    constructor Create(const pName: string);
    destructor Destroy; override;
    procedure AddComponent(const pComponent: TFormComponent; const pFilePath: string);
    procedure AddUse(const pUse: TComponentCodeUse);
    function PropFor(const pPath: string; const pPlace: TCensusPlace): TCensusProp;
    function Finished: TCensusClass;
  end;

constructor TClassCount.Create(const pName: string);
begin
  inherited Create;
  Row.Name:= pName;
  LastForm:= -1;
  Props:= TDictionary<string, TCensusProp>.Create;
  PropPlaces:= TObjectDictionary<string, TList<TCensusPlace>>.Create([doOwnsValues]);
  Places:= TList<TCensusPlace>.Create;
end;

destructor TClassCount.Destroy;
begin
  Places.Free;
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
  PropPlaces[Key].Add(pPlace);  // dl:ok dictionary-get-without-check -- 2026-12-27 CENSUS311: PropPlaces gets a key wherever Props does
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
      if not Seen.TryAdd(LowerCase(Prop.Path), True) then
        Continue; { the same property of the next collection item }
      Place.Line:= Prop.Line;
      Place.Handler:= Prop.Handler;
      var Count:= PropFor(Prop.Path, Place);
      Inc(Count.Components);
      Count.IsEvent:= Count.IsEvent or (Prop.Handler <> '');
      Props.AddOrSetValue(LowerCase(Prop.Path), Count);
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
    Prop.Places:= PropPlaces[Pair.Key].ToArray;  // dl:ok dictionary-get-without-check -- 2026-12-27 CENSUS311: PropPlaces gets a key wherever Props does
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

end.