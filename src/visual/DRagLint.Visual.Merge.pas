unit DRagLint.Visual.Merge;

{ drag-lint 2.10, Form Check, lane FORM-V1 (V4): the layout of a form with everything other files give to it, in the order the
  VCL reads them: the ancestor form first, then the form itself; a frame starts from the file of its class. Style controllers of
  cx controls are looked up in the form and in other forms and data modules. TFormTree finds the files. }

interface

uses
  System.Generics.Collections,
  System.Types,
  DRagLint.Report.FormTree,
  DRagLint.Visual.Model;

type
  /// <summary>Reads forms of one set of files into the layout model.</summary>
  /// <remarks>
  /// <para>What is not among the files stays "not known" and gives a note: Ancestor, Frame or StyleController.</para>
  /// <para>An ancestor or frame saved at other pixels per inch is not merged: its numbers do not fit this form.</para>
  /// <para>The place in the order of the siblings that an heir writes for a new object ([3] behind the class) is not in the rows of
  /// the form reader: new objects come last.</para>
  /// <para>Not thread-safe.</para>
  /// </remarks>
  TVisualMerge = class
  strict private
    FTree: TFormTree;
    FClasses: IVisualClasses;
    FModules: TObjectDictionary<TFormFile, TVisualForm>; { the forms controllers were looked up in; without class facts }
    FByName: TObjectDictionary<string, TList<TFormFile>>; { by the name of the form object }
    class function Build(const pSource: TFormFile; const pClasses: IVisualClasses): TVisualForm; static;
    function ModuleOf(const pSource: TFormFile): TVisualForm;
    procedure FindControllers(const pForm: TVisualForm);
    function FindController(const pForm: TVisualForm; const pObj: TVisualObject; const pName: string; out pWhy: string): TVisualObject;
    function FindElsewhere(const pForm: TVisualForm; const pObj: TVisualObject; const pName: string; out pWhy: string): TVisualObject;
  public
    /// <summary>Makes the reader.</summary>
    /// <param name="pTree">The forms and units of the project; not owned, must live longer.</param>
    /// <param name="pClasses">Answers what a class is; nil makes every class unknown.</param>
    constructor Create(const pTree: TFormTree; const pClasses: IVisualClasses);
    /// <summary>Frees the forms that were read for style controllers.</summary>
    destructor Destroy; override;
    /// <summary>Reads one form with its ancestors, frames and style controllers and calculates its layout.</summary>
    /// <param name="pPath">The .dfm; one of the files of the tree.</param>
    /// <returns>The form; owned by the caller. An object keeps the file and line of the form itself when that mentions it, else those of
    /// the ancestor or frame. Every value knows its own file and line.</returns>
    /// <exception cref="EDfmReadError">The file is not in the tree, because it is missing or damaged, or holds no object.</exception>
    function Read(const pPath: string): TVisualForm;
  end;

/// <summary>Places an aligned or anchored control again after its parent got another size, and everything inside it.</summary>
/// <param name="pChild">The control. A page, which stores no place, only hands the change on.</param>
/// <param name="pMore">The pixels the parent is wider and higher; negative when it is smaller.</param>
/// <param name="pLevels">So many aligned controls have to grow around a control before its anchors count: 0 = the size changes at run time.</param>
/// <param name="pPath">Objects this file gives a place keep it; '' = none.</param>
/// <remarks>Changes the values, not the layout: call TVisualForm.Calculate afterwards.</remarks>
procedure DockAgain(const pChild: TVisualObject; const pMore: TPoint; pLevels: Integer; const pPath: string);

implementation

uses
  System.Math,
  System.SysUtils,
  System.StrUtils,
  DRagLint.FieldRepo.DfmRead;

const
  PROP_LEFT = 'Left';
  PROP_TOP = 'Top';
  PROP_WIDTH = 'Width';
  PROP_HEIGHT = 'Height';
  KIND_INLINE = 'inline';
  KIND_INHERITED = 'inherited';
  KIND_OBJECT = 'object';
  NOTE_ANCESTOR = 'Ancestor';
  NOTE_FRAME = 'Frame';
  NOTE_CONTROLLER = 'StyleController';
  PROP_CONTROLLER = 'Style.StyleController';
  PROP_PPI = 'PixelsPerInch';
  DEFAULT_PPI = '96';
  MAX_LEVELS = 50; { a frame that lies on itself would never end }

type
  /// Puts the files of one form together.
  TFormBuilder = class
  private
    FForm: TVisualForm;
    FAsked: TFormFile;
    FPpi: string;
    FByKey: TDictionary<string, TVisualObject>;
    procedure Apply(const pSource: TFormFile; const pScope: TVisualObject; pLevel: Integer);
    procedure KeepLevel(const pSource: TFormFile);
    procedure StartFrom(const pSource: TFormFile; pObject: Integer; const pObj: TVisualObject; pLevel: Integer);
    function Place(const pSource: TFormFile; pObject: Integer; const pScope, pParent: TVisualObject; pLevel: Integer): TVisualObject;
  public
    constructor Create(const pForm: TVisualForm; const pAsked: TFormFile);
    destructor Destroy; override;
    procedure Run;
  end;

function PpiOf(const pSource: TFormFile): string;
begin
  Result:= pSource.Value(0, PROP_PPI); { Delphi 11 and later omit 96; a frame of an older one has it from its forms }
  if Result = '' then
    Result:= DEFAULT_PPI;
end;

{ ---------- one form ---------- }

constructor TFormBuilder.Create(const pForm: TVisualForm; const pAsked: TFormFile);
begin
  inherited Create;
  FForm:= pForm;
  FAsked:= pAsked;
  FPpi:= PpiOf(pAsked);
  FByKey:= TDictionary<string, TVisualObject>.Create;
end;

destructor TFormBuilder.Destroy;
begin
  FByKey.Free;
  inherited;
end;

procedure TFormBuilder.Run;
begin
  var Row:= FAsked.Objects[0];
  Apply(FAsked, FForm.AddObject(nil, Row.Name, Row.ClassName, Row.ObjKind), 0);
end;

{ The values an object starts with: those of the ancestor form or of the file of the frame. }
procedure TFormBuilder.StartFrom(const pSource: TFormFile; pObject: Integer; const pObj: TVisualObject; pLevel: Integer);
begin
  var From:= pSource.Sources[pObject];
  var Row:= pSource.Objects[pObject];
  var What:= if pObject = 0 then NOTE_ANCESTOR else NOTE_FRAME;
  if From = nil then
  begin
    if not SameText(Row.ObjKind, KIND_OBJECT) then
    begin
      pObj.Incomplete:= True;
      FForm.AddNote(pObj, What, (if pObject = 0 then 'the ancestor form of ' else 'the frame ') + Row.ClassName +
        ' is not among the files');
    end;
    Exit;
  end;
  pObj.Incomplete:= True;
  if pLevel >= MAX_LEVELS then
    FForm.AddNote(pObj, What, ExtractFileName(From.Path) + ' contains itself')
  else if PpiOf(From) <> FPpi then
    FForm.AddNote(pObj, What, Format('%s was saved at %s pixels per inch, this form at %s', [ExtractFileName(From.Path), PpiOf(From), FPpi]))
  else
  begin
    pObj.Incomplete:= False;
    Apply(From, pObj, pLevel + 1); { sets Incomplete again when a file further up is missing }
  end;
end;

{ The object of the form that an object of a file means. }
function TFormBuilder.Place(const pSource: TFormFile; pObject: Integer; const pScope, pParent: TVisualObject; pLevel: Integer): TVisualObject;
begin
  var Row:= pSource.Objects[pObject];
  var NoName:= Row.ClassName = ''; { a page of a TNotebook: object TPage }
  var Name:= if NoName then '' else Row.Name;
  if SameText(Row.ObjKind, KIND_INHERITED) then
  begin
    { the owner of the parent holds the name: the innermost frame, else the form }
    var Owner:= pParent;
    while (Owner <> pScope) and not SameText(Owner.Kind, KIND_INLINE) do
      Owner:= Owner.Parent;
    if (Name <> '') and FByKey.TryGetValue(LowerCase((if Owner.Parent = nil then '' else Owner.Key + '.') + Name), Result) then
      Exit;
  end;
  { a frame is one also when an old file calls it object: its constructor reads its file }
  var IsFrame:= pSource.Sources[pObject] <> nil;
  Result:= FForm.AddObject(pParent, Name, if NoName then Row.Name else Row.ClassName, if IsFrame then KIND_INLINE else Row.ObjKind);
  Result.DeclaredIn:= pSource.Path;
  if Name <> '' then
    FByKey.AddOrSetValue(LowerCase(Result.Key), Result);
  if SameText(Row.ObjKind, KIND_INHERITED) then
  begin
    if not pScope.Incomplete and not pParent.Incomplete then
      FForm.AddNote(Result, NOTE_ANCESTOR, Row.Name + ' is no longer in the ancestor form or frame');
  end
  else
    StartFrom(pSource, pObject, Result, pLevel);
end;

{ The written size; False when it is not written or is the size with the window frame. }
function SizeOfObject(const pObj: TVisualObject; out pSize: TPoint): Boolean;
begin
  var Client:= if pObj.Has('ClientWidth') then 'Client' else '';
  Result:= TryStrToInt(pObj.Text(Client + PROP_WIDTH), pSize.X) and TryStrToInt(pObj.Text(Client + PROP_HEIGHT), pSize.Y);
end;

{ The sides an object follows when its parent gets another size; 'l', 't', 'r', 'b'. pByAnchors: else only by Align. }
function SidesOf(const pObj: TVisualObject; pByAnchors: Boolean): string;
const
  ALIGNED: array[0..4, 0..1] of string = (('alTop', 'ltr'), ('alBottom', 'lbr'), ('alLeft', 'ltb'), ('alRight', 'trb'), ('alClient', 'ltrb'));
begin
  Result:= '';
  for var I:= Low(ALIGNED) to High(ALIGNED) do
    if SameText(pObj.Text('Align'), ALIGNED[I, 0]) then
      Exit(ALIGNED[I, 1]);
  if not pByAnchors or not pObj.Has('Anchors') then
    Exit;
  var Written:= pObj.Text('Anchors');
  for var Side in ['Left', 'Top', 'Right', 'Bottom'] do
    if ContainsText(Written, 'ak' + Side) then
      Result:= Result + LowerCase(Side.Chars[0]);
end;

procedure Follow(const pObj: TVisualObject; const pPlace, pSize: string; pMore: Integer; pNear, pFar: Boolean; out pGrown: Integer);
begin
  pGrown:= 0;
  if (pMore = 0) or not pFar then
    Exit;
  var Prop: TVisualProp;
  var Value: Integer;
  if not pObj.Find(if pNear then pSize else pPlace, Prop) or not TryStrToInt(Prop.Text, Value) then
    Exit;
  var After:= if pNear then Max(0, Value + pMore) else Value + pMore;
  if pNear then
    pGrown:= After - Value;
  Prop.Text:= IntToStr(After);
  pObj.SetProp(Prop); { the value still names the file it comes from: nothing here is written in the file of the heir }
end;

{ The stored client area of an object, or of a page, grows with it. }
procedure GrowArea(const pObj: TVisualObject; const pMore: TPoint);
const
  PROP_DESIGN_SIZE = 'DesignSize';
begin
  var Size: TPoint;
  var Prop: TVisualProp;
  if not pObj.DesignSize(Size) or not pObj.Find(PROP_DESIGN_SIZE, Prop) then
    Exit;
  Prop.Text:= Format('%d %d', [Size.X + pMore.X, Size.Y + pMore.Y]);
  pObj.SetProp(Prop);
end;

{ An heir, or the form a frame lies on, gives an object another size than its own file did. Measured on real forms (lane FORMS311): when the
  form is shown the VCL docks the aligned children again. What is anchored moves only inside of these, because their size changes after loading;
  directly in the object it stays where its file says. Objects the file pPath gives a place itself have the right one already. }
procedure DockAgain(const pChild: TVisualObject; const pMore: TPoint; pLevels: Integer; const pPath: string);
begin
  if not (pChild.Has(PROP_WIDTH) or pChild.Has(PROP_HEIGHT) or pChild.Has(PROP_LEFT)) then
  begin
    GrowArea(pChild, pMore); { a page is as large as its page control }
    for var Inside in pChild.Children do
      DockAgain(Inside, pMore, pLevels, pPath);
    Exit;
  end;
  var Own:= False;
  var Prop: TVisualProp;
  for var Name in [PROP_LEFT, PROP_TOP, PROP_WIDTH, PROP_HEIGHT] do
    Own:= Own or pChild.Find(Name, Prop) and SameText(Prop.Path, pPath);
  var Sides:= SidesOf(pChild, pLevels = 0);
  if Own or (Sides = '') then
    Exit;
  var Grown: TPoint;
  Follow(pChild, PROP_LEFT, PROP_WIDTH, pMore.X, Sides.Contains('l'), Sides.Contains('r'), Grown.X);
  Follow(pChild, PROP_TOP, PROP_HEIGHT, pMore.Y, Sides.Contains('t'), Sides.Contains('b'), Grown.Y);
  if (Grown.X = 0) and (Grown.Y = 0) then
    Exit;
  GrowArea(pChild, Grown);
  for var Inside in pChild.Children do
    DockAgain(Inside, Grown, Max(0, pLevels - 1), pPath);
end;

{ The root of the form with every value it has after this file: what this file finds when it is read. }
procedure TFormBuilder.KeepLevel(const pSource: TFormFile);
begin
  var Level:= FForm.AddOther(FForm.Root.ObjName, FForm.Root.ClsName);
  Level.Path:= pSource.Path;
  Level.Line:= pSource.Objects[0].StartLine;
  Level.Incomplete:= FForm.Root.Incomplete;
  for var Prop in FForm.Root.Props do
    Level.SetProp(Prop);
  FForm.Levels:= FForm.Levels + [Level];
end;

procedure TFormBuilder.Apply(const pSource: TFormFile; const pScope: TVisualObject; pLevel: Integer);
begin
  StartFrom(pSource, 0, pScope, pLevel);
  var Placed: TArray<TVisualObject>;
  var Before: TArray<TPoint>; { the size before this file changed it; 0, 0 = not known }
  SetLength(Placed, Length(pSource.Objects));
  SetLength(Before, Length(pSource.Objects));
  var Next:= 0; { the rows of an object come before those of the next one }
  var Rows:= pSource.Rows;
  for var I:= 0 to High(pSource.Objects) do
  begin
    if (I > 0) and (pSource.Parents[I] < 0) then
      raise EDfmReadError.CreateFmt('more than one form in the form file: %s', [pSource.Path]);
    var Obj:= if I = 0 then pScope else Place(pSource, I, pScope, Placed[pSource.Parents[I]], pLevel);
    Placed[I]:= Obj;
    if not SizeOfObject(Obj, Before[I]) then
      Before[I]:= Point(0, 0);
    { the file of a frame does not say where the frame lies; the form that carries it does }
    if (I > 0) or (pLevel = 0) or (pScope.Parent = nil) then
    begin
      Obj.Path:= pSource.Path;
      Obj.Line:= pSource.Objects[I].StartLine;
    end;
    var First:= Next;
    while (Next <= High(Rows)) and (Rows[Next].ObjectOrdinal = I) do
      Inc(Next);
    if I = 0 then
      for var J:= First to Next - 1 do
        if (Rows[J].Depth = 0) and MatchText(Rows[J].Name, ['Width', 'Height']) then
        begin { the size with the window frame replaces the client size an ancestor form stored }
          Obj.RemoveProp('ClientWidth');
          Obj.RemoveProp('ClientHeight');
          Break;
        end;
    for var J:= First to Next - 1 do
      if Rows[J].Depth = 0 then
        Obj.SetProp(TVisualProp.FromRow(Rows, J, pSource.Path));
    if Obj.Parent = nil then
      KeepLevel(pSource);
  end;
  for var I:= 0 to High(Placed) do
  begin
    var After: TPoint;
    if (Before[I] <> Point(0, 0)) and SizeOfObject(Placed[I], After) and (After <> Before[I]) then
      for var Child in Placed[I].Children do
        DockAgain(Child, After - Before[I], 1, pSource.Path);
  end;
end;

{ ---------- all forms ---------- }

constructor TVisualMerge.Create(const pTree: TFormTree; const pClasses: IVisualClasses);
begin
  inherited Create;
  FTree:= pTree;
  FClasses:= pClasses;
  FModules:= TObjectDictionary<TFormFile, TVisualForm>.Create([doOwnsValues]);
  FByName:= TObjectDictionary<string, TList<TFormFile>>.Create([doOwnsValues]);
  for var Form in pTree.Forms do
    if Length(Form.Objects) > 0 then
    begin
      var Key:= LowerCase(Form.Objects[0].Name);
      var Forms: TList<TFormFile>;
      if not FByName.TryGetValue(Key, Forms) then
      begin
        Forms:= TList<TFormFile>.Create;
        FByName.Add(Key, Forms);
      end;
      Forms.Add(Form);
    end;
end;

destructor TVisualMerge.Destroy;
begin
  FByName.Free;
  FModules.Free;
  inherited;
end;

class function TVisualMerge.Build(const pSource: TFormFile; const pClasses: IVisualClasses): TVisualForm;
begin
  if Length(pSource.Objects) = 0 then
    raise EDfmReadError.CreateFmt('no object in the form file: %s', [pSource.Path]);
  Result:= TVisualForm.Create(pSource.Path, pClasses);
  try
    var Builder:= TFormBuilder.Create(Result, pSource);
    try
      Builder.Run;
    finally
      Builder.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TVisualMerge.Read(const pPath: string): TVisualForm;
begin
  var Source:= FTree.FormOf(pPath);
  if Source = nil then
    raise EDfmReadError.CreateFmt('the form file is not among the files that could be read: %s', [pPath]);
  Result:= Build(Source, FClasses);
  try
    FindControllers(Result);
    Result.Calculate;
  except
    Result.Free;
    raise;
  end;
end;

function TVisualMerge.ModuleOf(const pSource: TFormFile): TVisualForm;
begin
  if not FModules.TryGetValue(pSource, Result) then
  begin
    Result:= Build(pSource, nil);
    FModules.Add(pSource, Result);
  end;
end;

procedure TVisualMerge.FindControllers(const pForm: TVisualForm);
begin
  var Known:= TDictionary<string, TVisualObject>.Create; { one copy for each controller of another form }
  try
    for var Obj in pForm.Objects do
    begin
      var Name:= Obj.Text(PROP_CONTROLLER);
      if Name = '' then
        Continue;
      var Why:= '';
      var Controller: TVisualObject;
      if not Known.TryGetValue(LowerCase(Name), Controller) then
      begin
        Controller:= FindController(pForm, Obj, Name, Why);
        if (Controller <> nil) and (Controller.Index < 0) then
          Known.Add(LowerCase(Name), Controller);
      end;
      Obj.StyleController:= Controller;
      Obj.StyleControllerWhy:= Why;
      if Controller = nil then
        pForm.AddNote(Obj, NOTE_CONTROLLER, Why);
    end;
  finally
    Known.Free;
  end;
end;

{ A name without a dot belongs to the frame the object is in or to a form around it. }
function TVisualMerge.FindController(const pForm: TVisualForm; const pObj: TVisualObject; const pName: string; out pWhy: string): TVisualObject;
begin
  pWhy:= '';
  if pName.Contains('.') then
  begin
    Result:= pForm.Find(pName); { Frame1.Controller1 }
    Exit(if Result <> nil then Result else FindElsewhere(pForm, pObj, pName, pWhy));
  end;
  var Up:= pObj;
  while Up <> nil do
  begin
    if (Up.Parent = nil) or SameText(Up.Kind, KIND_INLINE) then
    begin
      Result:= pForm.Find((if Up.Parent = nil then '' else Up.Key + '.') + pName);
      if Result <> nil then
        Exit;
    end;
    Up:= Up.Parent;
  end;
  Result:= nil;
  pWhy:= 'the style controller ' + pName + ' is not in the form';
end;

function TVisualMerge.FindElsewhere(const pForm: TVisualForm; const pObj: TVisualObject; const pName: string; out pWhy: string): TVisualObject;
begin
  Result:= nil;
  var Dot:= pName.IndexOf('.');
  var FormName:= pName.Substring(0, Dot);
  var Forms: TList<TFormFile>;
  if not FByName.TryGetValue(LowerCase(FormName), Forms) then
  begin
    pWhy:= Format('the style controller %s: no form %s among the files', [pName, FormName]);
    Exit;
  end;
  var Source:= Forms[0];
  if Forms.Count > 1 then { the one the unit of the form uses that names the controller }
  begin
    Source:= nil;
    var Prop: TVisualProp;
    pObj.Find(PROP_CONTROLLER, Prop);
    var Writer:= FTree.FormOf(Prop.Path);
    var Used:= 0;
    for var Candidate in Forms do
      if Writer.UsesForm(Candidate) then
      begin
        Source:= Candidate;
        Inc(Used);
      end;
    if Used <> 1 then
      Source:= nil;
  end;
  if Source = nil then
  begin
    pWhy:= Format('the style controller %s: %d forms have the name %s', [pName, Forms.Count, FormName]);
    Exit;
  end;
  var Found:= ModuleOf(Source).Find(pName.Substring(Dot + 1));
  if Found = nil then
  begin
    pWhy:= Format('the style controller %s is not in %s', [pName, ExtractFileName(Source.Path)]);
    Exit;
  end;
  Result:= pForm.AddOther(Found.ObjName, Found.ClsName);
  Result.Key:= pName;
  Result.Path:= Found.Path;
  Result.Line:= Found.Line;
  Result.Kind:= Found.Kind;
  for var Prop in Found.Props do
    Result.SetProp(Prop);
end;

end.
