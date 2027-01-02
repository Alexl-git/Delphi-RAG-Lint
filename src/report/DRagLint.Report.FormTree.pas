unit DRagLint.Report.FormTree;

{ drag-lint 2.8 -- lane FONTREPL28: the forms of a set of files and how they depend on each other, read from the files, no index.
  An inherited form takes every value of its ancestor form it does not set itself; so does a frame put on a form. A class name is
  followed only into the file itself or a unit its unit uses, so two forms of one class name are not mixed up. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model, // dl:unit DRagLint.Core.Model accepted -- the row records of the .dfm parser
  DRagLint.Report.FontCode,
  DRagLint.Report.FormSource;

type
  /// <summary>What a .dfm says about ParentFont of one object.</summary>
  TParentFont = (pfNotSet, pfTrue, pfFalse);

  /// <summary>One .dfm.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TFormFile = class
  private
    FPath: string;
    FUnit: TFontCodeUnit;
    FObjects: TArray<TDfmObjectRow>;
    FRows: TArray<TDfmPropertyRow>;
    FParents: TArray<Integer>;
    FKeys: TArray<string>;
    FParentFonts: TArray<TParentFont>;
    FTexts: TArray<string>;
    FVisual: TArray<Boolean>;
    FSources: TArray<TFormFile>;
    FGap: TFormGap;
    FUtf16: Boolean;
    procedure ReadParents;
    procedure ReadFacts;
  public
    /// <summary>Reads the form.</summary>
    /// <param name="pPath">The .dfm, text or binary.</param>
    /// <param name="pUnit">The unit beside it; nil when it was not read. Not owned.</param>
    /// <exception cref="EDfmReadError">The file is missing or damaged.</exception>
    constructor Create(const pPath: string; const pUnit: TFontCodeUnit);
    /// <summary>The value of a property of an object itself, not of a collection item.</summary>
    /// <param name="pObject">Index into Objects.</param>
    /// <param name="pName">The property.</param>
    /// <returns>The value; '' when the form does not set it.</returns>
    function Value(pObject: Integer; const pName: string): string;
    /// <summary>Lies one object inside another?</summary>
    /// <param name="pInner">Index of the inner object.</param>
    /// <param name="pOuter">Index of the outer object.</param>
    /// <returns>True for a child at any depth; False for the object itself.</returns>
    function IsInside(pInner, pOuter: Integer): Boolean;
    /// <summary>Does the unit of this form use the unit of another one?</summary>
    /// <param name="pOther">The other form.</param>
    /// <returns>False also when the unit beside this form was not read.</returns>
    function UsesForm(const pOther: TFormFile): Boolean;
    /// <summary>The full path of the .dfm.</summary>
    property Path: string read FPath;
    /// <summary>The objects; index 0 is the form.</summary>
    property Objects: TArray<TDfmObjectRow> read FObjects;
    /// <summary>The index of the enclosing object; -1 for the form.</summary>
    property Parents: TArray<Integer> read FParents;
    /// <summary>The name of each object as its form knows it: '' for the form, Label1, Frame1.Label1 inside a frame.</summary>
    property Keys: TArray<string> read FKeys;
    /// <summary>The texts of each object that can be on screen, joined with blanks: every string but names and font names.</summary>
    property Texts: TArray<string> read FTexts;
    /// <summary>True for each object with a Width or Height, so for controls and not for a timer or a data set.</summary>
    property Visual: TArray<Boolean> read FVisual;
    /// <summary>ParentFont of each object.</summary>
    property ParentFonts: TArray<TParentFont> read FParentFonts;
    /// <summary>For each object the form file its values start from before this file sets its own: for the form (index 0) the
    /// ancestor form, for a frame put on it the file of the frame. nil when there is none or it is not among the files. Filled by
    /// TFormTree. Not owned.</summary>
    property Sources: TArray<TFormFile> read FSources;
    /// <summary>All property rows.</summary>
    property Rows: TArray<TDfmPropertyRow> read FRows;
    /// <summary>What of the file was not read.</summary>
    property Gap: TFormGap read FGap;
    /// <summary>Is it a text form in UTF-16, which Delphi cannot load?</summary>
    property Utf16: Boolean read FUtf16;
  end;

  /// <summary>An object of another form that takes its values from an object of a form.</summary>
  TFormHeir = record
    /// <summary>The other form.</summary>
    Form: TFormFile;
    /// <summary>The key of the object there.</summary>
    Key: string;
    /// <summary>Number of classes between: 1 = directly inherited, 0 = this frame put on a form.</summary>
    Distance: Integer;
  end;

  /// <summary>The forms of a project.</summary>
  TFormTree = class
  private type
    TInstance = record
      Form: TFormFile;
      ObjectNo: Integer;
      Distance: Integer;
    end;
  private
    FDeclaring: TObjectDictionary<string, TList<TFontCodeUnit>>; { by class name }
    FInstances: TObjectDictionary<TFormFile, TList<TInstance>>;  { the objects of each form class }
    FByPath: TDictionary<string, TFormFile>;
    FUnits: TObjectDictionary<string, TFontCodeUnit>;
    FOrder: TList<TFontCodeUnit>;
    FForms: TObjectList<TFormFile>;
    FGaps: TArray<TFormGap>;
    function FormBeside(const pUnitPath: string): string;
    procedure NameMissingSource(const pForm: TFormFile; const pUnitPath: string);
    function UnitOf(const pFrom: TFontCodeUnit; const pClass: string): TFontCodeUnit;
    procedure AddUnit(const pUnit: TFontCodeUnit);
    procedure AddInstances(const pForm: TFormFile);
    procedure SetKeys(const pForm: TFormFile);
  public
    /// <summary>Reads the forms and the units.</summary>
    /// <param name="pFiles">Full paths of .dfm and code files. A form file that cannot be read is left out, see Gaps; a unit that
    /// another program holds was reported by the reader.</param>
    constructor Create(const pFiles: TArray<string>);
    /// <summary>Frees the forms and units.</summary>
    destructor Destroy; override;
    /// <summary>A form by its path.</summary>
    /// <param name="pPath">The .dfm.</param>
    /// <returns>The form; nil when it was not read.</returns>
    function FormOf(const pPath: string): TFormFile;
    /// <summary>The objects of other forms that take the values of an object: in forms inherited from this one, and where
    /// this frame, or one inherited from it, is put on a form.</summary>
    /// <param name="pForm">The form or frame.</param>
    /// <param name="pKey">The key of the object, see TFormFile.Keys.</param>
    /// <returns>The heirs, nearest first. Distance counts the classes between: 1 = directly inherited, 0 = this frame on a form.</returns>
    function HeirsOf(const pForm: TFormFile; const pKey: string): TArray<TFormHeir>;
    /// <summary>The forms, in the order of the files.</summary>
    property Forms: TObjectList<TFormFile> read FForms;
    /// <summary>Has this form a gap?</summary>
    /// <param name="pPath">The .dfm.</param>
    /// <returns>True for one of Gaps.</returns>
    function HasGap(const pPath: string): Boolean;
    /// <summary>The form files that were not read or only partly, each once. Partly read is also a form whose ancestor form or frame has
    /// a gap: the values it takes from there are missing.</summary>
    property Gaps: TArray<TFormGap> read FGaps;
  end;

implementation

uses
  System.SysUtils
, System.StrUtils
, System.Math
, System.Generics.Defaults
, DRagLint.Core.Encoding
  ;

const
  FORM_EXTENSION = '.dfm';
  FIREMONKEY_EXTENSION = '.fmx';
  KIND_STRING = 'string';
  MAX_ANCESTORS = 50; { a class that is its own ancestor would never end }

{ ---------- one form ---------- }

constructor TFormFile.Create(const pPath: string; const pUnit: TFontCodeUnit);
begin
  inherited Create;
  FPath:= pPath;
  FUnit:= pUnit;
  var Source:= TFormSource.Read(pPath);
  FObjects:= Source.Objects;
  FRows:= Source.Rows;
  FGap:= Source.Gap;
  FUtf16:= Source.Utf16;
  ReadParents;
  ReadFacts;
end;

procedure TFormFile.ReadFacts;
begin
  SetLength(FParentFonts, Length(FObjects));
  SetLength(FTexts, Length(FObjects));
  SetLength(FVisual, Length(FObjects));
  for var Row in FRows do
  begin
    if not InRange(Row.ObjectOrdinal, 0, High(FObjects)) then
      Continue;
    if (Row.ValueKind = KIND_STRING) and not EndsText('Name', Row.Name) then
      FTexts[Row.ObjectOrdinal]:= FTexts[Row.ObjectOrdinal] + ' ' + Row.ValueText;
    if Row.Depth > 0 then
      Continue;
    if SameText(Row.Name, 'ParentFont') then
      FParentFonts[Row.ObjectOrdinal]:= if SameText(Row.ValueText, 'True') then pfTrue else pfFalse
    else if MatchText(Row.Name, ['Width', 'Height']) then
      FVisual[Row.ObjectOrdinal]:= True;
  end;
end;

procedure TFormFile.ReadParents;
begin
  SetLength(FParents, Length(FObjects));
  var Open:= TList<Integer>.Create; { the enclosing objects by depth }
  try
    for var I:= 0 to High(FObjects) do
    begin
      while Open.Count > FObjects[I].Depth do
        Open.Delete(Open.Count - 1);
      FParents[I]:= if Open.Count > 0 then Open.Last else -1;
      Open.Add(I);
    end;
  finally
    Open.Free;
  end;
end;

function TFormFile.Value(pObject: Integer; const pName: string): string;
begin
  Result:= '';
  for var Row in FRows do
    if (Row.ObjectOrdinal = pObject) and (Row.Depth = 0) and SameText(Row.Name, pName) then
      Exit(Row.ValueText);
end;

function TFormFile.UsesForm(const pOther: TFormFile): Boolean;
begin
  Result:= (FUnit <> nil) and FUnit.UsesUnit(ChangeFileExt(ExtractFileName(pOther.Path), ''));
end;

function TFormFile.IsInside(pInner, pOuter: Integer): Boolean;
begin
  var Up:= FParents[pInner];
  while (Up >= 0) and (Up <> pOuter) do
    Up:= FParents[Up];
  Result:= Up = pOuter;
end;

{ ---------- all forms ---------- }

function UnitKey(const pPath: string): string;
begin
  Result:= LowerCase(ChangeFileExt(pPath, ''));
end;

constructor TFormTree.Create(const pFiles: TArray<string>);
begin
  inherited Create;
  FUnits:= TObjectDictionary<string, TFontCodeUnit>.Create([doOwnsValues]);
  FOrder:= TList<TFontCodeUnit>.Create;
  FForms:= TObjectList<TFormFile>.Create;
  FDeclaring:= TObjectDictionary<string, TList<TFontCodeUnit>>.Create([doOwnsValues]);
  FInstances:= TObjectDictionary<TFormFile, TList<TInstance>>.Create([doOwnsValues]);
  FByPath:= TDictionary<string, TFormFile>.Create;
  for var Path in pFiles do
    if SameText(ExtractFileExt(Path), '.pas') and not FUnits.ContainsKey(UnitKey(Path)) then
      try
        var CodeUnit:= TFontCodeUnit.Create(Path, ReadSourceFileText(Path));
        FUnits.Add(UnitKey(Path), CodeUnit);
        AddUnit(CodeUnit);
      except  // the font report over the same files names it
        on EInOutError do
          Continue;
      end;
  for var Path in pFiles do
    if MatchText(ExtractFileExt(Path), [FORM_EXTENSION, FIREMONKEY_EXTENSION]) and (FormOf(Path) = nil) then
      try
        var Beside: TFontCodeUnit;
        if not FUnits.TryGetValue(UnitKey(Path), Beside) then
          Beside:= nil;
        FForms.Add(TFormFile.Create(Path, Beside));
        FByPath.Add(LowerCase(Path), FForms.Last);
        if FForms.Last.Gap.Exists then
          FGaps:= FGaps + [FForms.Last.Gap];
      except
        on E: Exception do  // whatever a damaged file raises, it must not cost the other forms; it is named
          FGaps:= FGaps + [TFormGap.Make(Path, E.Message, False)];
      end;
  for var Form in FForms do
    SetKeys(Form);
  for var Form in FForms do
    AddInstances(Form);
end;

function TFormTree.HasGap(const pPath: string): Boolean;
begin
  Result:= False;
  for var Gap in FGaps do
    Result:= Result or SameText(Gap.Path, pPath);
end;

{ The form file of a unit: the .fmx when it is among the files. }
function TFormTree.FormBeside(const pUnitPath: string): string;
begin
  Result:= ChangeFileExt(pUnitPath, FIREMONKEY_EXTENSION);
  if (FormOf(Result) = nil) and not HasGap(Result) then
    Result:= ChangeFileExt(pUnitPath, FORM_EXTENSION);
end;

{ The form takes values from the form beside a unit; when that one was not read completely, they are missing here. }
procedure TFormTree.NameMissingSource(const pForm: TFormFile; const pUnitPath: string);
begin
  var Source:= FormBeside(pUnitPath);
  if HasGap(Source) and not HasGap(pForm.Path) then
    FGaps:= FGaps + [TFormGap.Make(pForm.Path, Format('it takes values from %s, which was not read to its end', [Source]), True)];
end;

procedure TFormTree.AddUnit(const pUnit: TFontCodeUnit);
begin
  FOrder.Add(pUnit);
  for var Name in pUnit.ClassNames do
  begin
    var Units: TList<TFontCodeUnit>;
    if not FDeclaring.TryGetValue(Name, Units) then
    begin
      Units:= TList<TFontCodeUnit>.Create;
      FDeclaring.Add(Name, Units);
    end;
    Units.Add(pUnit);
  end;
end;

destructor TFormTree.Destroy;
begin
  FByPath.Free;
  FInstances.Free;
  FDeclaring.Free;
  FForms.Free;
  FOrder.Free;
  FUnits.Free;
  inherited;
end;

function TFormTree.FormOf(const pPath: string): TFormFile;
begin
  if not FByPath.TryGetValue(LowerCase(pPath), Result) then
    Result:= nil;
end;

{ The unit that declares a class as seen from another unit; nil when it is not one of the files. }
function TFormTree.UnitOf(const pFrom: TFontCodeUnit; const pClass: string): TFontCodeUnit;
begin
  Result:= nil;
  var Units: TList<TFontCodeUnit>;
  if (pFrom = nil) or not FDeclaring.TryGetValue(LowerCase(pClass), Units) then
    Exit;
  if Units.Contains(pFrom) then
    Exit(pFrom);
  for var CodeUnit in Units do
    if pFrom.UsesUnit(ChangeFileExt(ExtractFileName(CodeUnit.Path), '')) then
      Exit(CodeUnit);
end;

{ Notes each object of a form under every form class it descends from. }
procedure TFormTree.AddInstances(const pForm: TFormFile);
begin
  SetLength(pForm.FSources, Length(pForm.FObjects));
  for var I:= 0 to High(pForm.FObjects) do
  begin
    var Name:= pForm.FObjects[I].ClassName;
    var At:= UnitOf(pForm.FUnit, Name);
    var Distance:= 0;
    while (At <> nil) and (Distance <= MAX_ANCESTORS) do
    begin
      NameMissingSource(pForm, At.Path);
      var Target:= FormOf(FormBeside(At.Path));
      if (Target <> nil) and (Length(Target.FObjects) > 0) and SameText(Name, Target.FObjects[0].ClassName) and
        ((Target <> pForm) or (I > 0)) then
      begin
        if pForm.FSources[I] = nil then { the walk starts with the nearest class }
          pForm.FSources[I]:= Target;
        var Instances: TList<TInstance>;
        if not FInstances.TryGetValue(Target, Instances) then
        begin
          Instances:= TList<TInstance>.Create;
          FInstances.Add(Target, Instances);
        end;
        var Item: TInstance;
        Item.Form:= pForm;
        Item.ObjectNo:= I;
        Item.Distance:= Distance;
        Instances.Add(Item);
      end;
      var Parent: string;
      At.ClassParent(Name, Parent); { UnitOf found the class in this unit }
      Name:= Parent;
      At:= UnitOf(At, Name);
      Inc(Distance);
    end;
  end;
end;

{ An object is known by its name, below a frame by the name of the frame and its own. }
procedure TFormTree.SetKeys(const pForm: TFormFile);
begin
  SetLength(pForm.FKeys, Length(pForm.FObjects));
  var Scopes: TArray<string>; { what stands before the names inside each object }
  SetLength(Scopes, Length(pForm.FObjects));
  for var I:= 1 to High(pForm.FObjects) do
  begin
    var Up:= pForm.FParents[I];
    var Scope:= if Up > 0 then Scopes[Up] else '';
    pForm.FKeys[I]:= Scope + pForm.FObjects[I].Name;
    var Declaring:= UnitOf(pForm.FUnit, pForm.FObjects[I].ClassName);
    var IsFrame:= SameText(pForm.FObjects[I].ObjKind, 'inline') or
      (Declaring <> nil) and (FormOf(FormBeside(Declaring.Path)) <> nil);
    Scopes[I]:= if IsFrame then pForm.FKeys[I] + '.' else Scope;
  end;
end;

function TFormTree.HeirsOf(const pForm: TFormFile; const pKey: string): TArray<TFormHeir>;
begin
  Result:= nil;
  var Instances: TList<TInstance>;
  if not FInstances.TryGetValue(pForm, Instances) then
    Exit;
  for var Item in Instances do
  begin
    var Heir: TFormHeir;
    Heir.Form:= Item.Form;
    Heir.Distance:= Item.Distance;
    Heir.Key:= if Item.ObjectNo = 0 then pKey else Item.Form.FKeys[Item.ObjectNo] + (if pKey = '' then '' else '.' + pKey);
    Result:= Result + [Heir];
  end;
  TArray.Sort<TFormHeir>(Result, TComparer<TFormHeir>.Construct(
    function(const pA, pB: TFormHeir): Integer
    begin
      Result:= CompareValue(pA.Distance, pB.Distance);
      if Result = 0 then
        Result:= CompareText(pA.Form.Path + '|' + pA.Key, pB.Form.Path + '|' + pB.Key);
    end));
end;

end.
