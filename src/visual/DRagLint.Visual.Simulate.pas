unit DRagLint.Visual.Simulate;

{ drag-lint 2.10, Form Check, lane FORM-V9: "what if". A form is looked at as it is and once more with a change in memory: other fonts,
  another scaling, longer texts. The answer is the difference: the findings the change makes, and those it takes away. No file is
  written and no form is started.

  The rules come in through IVisualCheck, so a new rule needs no change here.

  What is NOT calculated again: docking and anchors (a label with Align = alTop that becomes higher does not move the controls below it),
  and the height an edit or combo box takes from its font. After another scaling the aligned controls of a window that keeps its size are placed
  again.

  2.15, lane FORMSCALE315: vcLoad is the step a Delphi makes when it loads the form, see DRagLint.Visual.LoadScale. It is no change of the user, so
  SimulateChange takes it as pAlways: the form is looked at after it both times. }

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  DRagLint.Visual.Model;

type
  /// <summary>One finding about a form, with the objects it is about, so that two looks can be compared.</summary>
  TVisualFinding = record
    /// <summary>The rule.</summary>
    Rule: string;
    /// <summary>TVisualObject.Index of the object.</summary>
    ObjNo: Integer;
    /// <summary>The second object, as for an overlap; NO_OBJECT when there is none.</summary>
    OtherNo: Integer;
    /// <summary>The name of the object inside the form, see TVisualObject.Key.</summary>
    Key: string;
    /// <summary>The form file the finding is made at.</summary>
    Path: string;
    /// <summary>Its line, 1-based.</summary>
    Line: Integer;
    /// <summary>What is wrong, for the user.</summary>
    Text: string;
    /// <summary>Tells the findings of one object apart, the columns of a grid for example; 0 = there is one only.</summary>
    Part: Integer;
    /// <summary>A finding about an object.</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">The object; its line is the line of the finding.</param>
    /// <param name="pText">What is wrong.</param>
    /// <param name="pOther">The second object, or nil.</param>
    /// <returns>The finding.</returns>
    class function Make(const pRule: string; const pForm: TVisualForm; const pObj: TVisualObject; const pText: string;
      const pOther: TVisualObject = nil): TVisualFinding; static;
    /// <summary>What makes it the same finding in two looks at one form: the rule and the objects, in any order; not the text.</summary>
    /// <returns>The identity.</returns>
    function Id: string;
  end;

  /// <summary>What would be a finding if the form ran as its file says, but code or a text of the program decides about it.</summary>
  TVisualPossible = record
    /// <summary>What is wrong with the numbers and texts of the form file.</summary>
    Finding: TVisualFinding;
    /// <summary>Why it is not reported as a finding, without a full stop.</summary>
    Why: string;
  end;

  /// <summary>An object a rule could not judge.</summary>
  TVisualNotJudged = record
    /// <summary>The rule.</summary>
    Rule: string;
    /// <summary>TVisualObject.Index of the object.</summary>
    ObjNo: Integer;
    /// <summary>Its name inside the form.</summary>
    Key: string;
    /// <summary>The reason, without a full stop.</summary>
    Why: string;
  end;

  /// <summary>What the rules say about one form in one state.</summary>
  /// <remarks>Owned by the caller of the rules. Not thread-safe.</remarks>
  TVisualLook = class
  strict private
    FFindings: TList<TVisualFinding>;
    FPossible: TList<TVisualPossible>;
    FNotJudged: TDictionary<string, TVisualNotJudged>;
    FMeasured: TDictionary<Integer, Boolean>;
    class function KeyOf(const pRule: string; pObjNo: Integer): string; static;
  public
    /// <summary>Constructor: creates an empty answer.</summary>
    constructor Create;
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>A rule reports a finding.</summary>
    /// <param name="pFinding">The finding.</param>
    procedure Add(const pFinding: TVisualFinding);
    /// <summary>A rule names a place the user should look at himself. It is never a finding, and two looks are not compared by it.</summary>
    /// <param name="pFinding">What the form file shows.</param>
    /// <param name="pWhy">Why that is not certain, without a full stop.</param>
    procedure AddPossible(const pFinding: TVisualFinding; const pWhy: string);
    /// <summary>Is there a finding of this rule about the object?</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pObjNo">TVisualObject.Index.</param>
    /// <returns>True when Add was called with it.</returns>
    function HasFinding(const pRule: string; pObjNo: Integer): Boolean;
    /// <summary>A rule says that it cannot judge an object it would look at. Without this a finding that only becomes visible because
    /// the change makes something known would be taken for a new one.</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pObj">The object.</param>
    /// <param name="pWhy">The reason, without a full stop.</param>
    procedure AddNotJudged(const pRule: string; const pObj: TVisualObject; const pWhy: string);
    /// <summary>A rule about texts says that it measured the text of an object, whatever came out.</summary>
    /// <param name="pObj">The object. One that is given twice counts once.</param>
    /// <param name="pHeightOnly">The text is not known, data or a text that code sets: only the height of a line was compared.</param>
    procedure AddMeasured(const pObj: TVisualObject; pHeightOnly: Boolean = False);
    /// <summary>The number of objects given to AddMeasured.</summary>
    /// <param name="pHeightOnly">Those of which only the height was compared, or all others.</param>
    /// <returns>0 when no rule about texts looked.</returns>
    function MeasuredCount(pHeightOnly: Boolean): Integer;
    /// <summary>Could one of the objects of a finding not be judged by its rule in this look?</summary>
    /// <param name="pFinding">A finding of another look at the same form.</param>
    /// <returns>True when nothing can be said about it here.</returns>
    function LeavesOpen(const pFinding: TVisualFinding): Boolean;
    /// <summary>Was the object not judged by this rule?</summary>
    /// <param name="pItem">An object of another look at the same form.</param>
    /// <returns>True when it was not.</returns>
    function HasNotJudged(const pItem: TVisualNotJudged): Boolean;
    /// <summary>The findings, in the order they were reported.</summary>
    property Findings: TList<TVisualFinding> read FFindings;
    /// <summary>The places of AddPossible, in the order they were named.</summary>
    property Possible: TList<TVisualPossible> read FPossible;
    /// <summary>What could not be judged, by object.</summary>
    /// <returns>Sorted by object and rule.</returns>
    function NotJudged: TArray<TVisualNotJudged>;
  end;

  /// <summary>One or more visual rules.</summary>
  /// <remarks>A rule may keep nothing it calculated from a form: the next look has other sizes.</remarks>
  IVisualCheck = interface
    ['{A8C5B7C2-7D5B-4E57-9D0B-4B9C6E1D7F29}']
    /// <summary>Looks at a form as it is now.</summary>
    /// <param name="pForm">The form with its layout calculated. Not changed by the rule.</param>
    /// <param name="pLook">Gets the findings and the objects that could not be judged.</param>
    procedure Look(const pForm: TVisualForm; const pLook: TVisualLook);
  end;

  /// <summary>One value of a form file and its new text.</summary>
  TVisualEdit = record
    /// <summary>The form file the value is written in. An heir or a form with the frame takes the value too.</summary>
    Path: string;
    /// <summary>Its line, 1-based; for a binary form the line of its text form.</summary>
    Line: Integer;
    /// <summary>The property as written: Font.Name.</summary>
    Prop: string;
    /// <summary>The new value, a string without quotes.</summary>
    Value: string;
    /// <summary>An edit.</summary>
    /// <param name="pPath">See Path.</param>
    /// <param name="pLine">See Line.</param>
    /// <param name="pProp">See Prop.</param>
    /// <param name="pValue">See Value.</param>
    /// <returns>The edit.</returns>
    class function Make(const pPath: string; pLine: Integer; const pProp, pValue: string): TVisualEdit; static;
  end;

  /// <summary>What a change does.</summary>
  TVisualChangeKind = (vcEdits, vcFont, vcScale, vcLongerText, vcLoad);

  /// <summary>A change to try. Make one with the class functions.</summary>
  TVisualChange = record
  strict private
    FKind: TVisualChangeKind;
    FEditList: TArray<TVisualEdit>;
    FFromFont, FToFont: string;
    FOldSize, FNewSize, FNumber: Integer;
    FAnyCase: Boolean;
  public
    /// <summary>Values of form files get other texts: what a refactoring is about to write.</summary>
    /// <param name="pEdits">The values.</param>
    /// <returns>The change.</returns>
    class function Edits(const pEdits: TArray<TVisualEdit>): TVisualChange; static;
    /// <summary>Every place that names a font names another one. A place that only inherits the font follows, a form that stores no
    /// font stays as it is.</summary>
    /// <param name="pFrom">The font name, exactly as written.</param>
    /// <param name="pTo">The new name.</param>
    /// <param name="pOldSize">With pNewSize: places of this size in points get the new size; 0 = every place keeps its size.</param>
    /// <param name="pNewSize">The new size in points.</param>
    /// <returns>The change.</returns>
    class function Font(const pFrom, pTo: string; pOldSize: Integer = 0; pNewSize: Integer = 0): TVisualChange; static;
    /// <summary>A font that stands in for another one, which is not installed here: every place that names it, in any case.</summary>
    /// <param name="pFrom">The font name of the form files.</param>
    /// <param name="pTo">An installed one.</param>
    /// <returns>The change. The sizes stay.</returns>
    class function FontAs(const pFrom, pTo: string): TVisualChange; static;
    /// <summary>The form on a screen with another scaling, as TCustomForm.ScaleForPPI of Delphi 13 makes it.</summary>
    /// <param name="pPixelsPerInch">96 = 100 %, 120 = 125 %, 144 = 150 %, 192 = 200 %.</param>
    /// <returns>The change. On a form with Scaled = False it changes nothing and says so.</returns>
    class function Scale(pPixelsPerInch: Integer): TVisualChange; static;
    /// <summary>Captions become longer, as in a translation. The added part is made of the characters of the caption itself.</summary>
    /// <param name="pPercent">By how many percent of its characters, rounded up.</param>
    /// <returns>The change. Place holders stay as they are.</returns>
    class function LongerText(pPercent: Integer): TVisualChange; static;
    /// <summary>The form as a Delphi has it after loading, see MakeLoaded. Give it last: it measures the font the other changes made.</summary>
    /// <param name="pCompilerVersion">CompilerVersion of the Delphi of the project; 13 = Delphi 5.</param>
    /// <returns>The change. A change of the kind vcScale before it is made by the loading itself when that Delphi multiplies its forms.</returns>
    class function Load(pCompilerVersion: Integer): TVisualChange; static;
    /// <summary>For a change of a font: is this the old one?</summary>
    /// <param name="pFont">A font name of a form file.</param>
    /// <returns>True for FromFont as written; after FontAs in any case.</returns>
    function IsFrom(const pFont: string): Boolean;
    /// <summary>What it does.</summary>
    property Kind: TVisualChangeKind read FKind;
    /// <summary>For Edits: the values.</summary>
    property EditList: TArray<TVisualEdit> read FEditList;
    /// <summary>For Font: the old name.</summary>
    property FromFont: string read FFromFont;
    /// <summary>For Font: the new name.</summary>
    property ToFont: string read FToFont;
    /// <summary>For Font: the size that changes; 0 = none.</summary>
    property OldSize: Integer read FOldSize;
    /// <summary>For Font: the size it becomes.</summary>
    property NewSize: Integer read FNewSize;
    /// <summary>For Scale the pixels per inch, for LongerText the percent, for Load the CompilerVersion.</summary>
    property Number: Integer read FNumber;
  end;

  /// <summary>What a change does to the findings of a form.</summary>
  TVisualDifference = record
    /// <summary>Did the change touch a value of this form? When not, everything else is empty.</summary>
    Touched: Boolean;
    /// <summary>Findings that do not exist before the change, with the sizes after it.</summary>
    New: TArray<TVisualFinding>;
    /// <summary>Findings that are gone after the change, with the sizes before it. One whose object can no longer be judged is not
    /// here.</summary>
    Gone: TArray<TVisualFinding>;
    /// <summary>Findings before and after the change, with the sizes after it. They may have become better or worse.</summary>
    Kept: TArray<TVisualFinding>;
    /// <summary>Findings after the change about objects that could not be judged before it: whether they are new is not known.</summary>
    Unsure: TArray<TVisualFinding>;
    /// <summary>Objects that were judged before the change and cannot be judged after it, for example because the new font is not
    /// installed.</summary>
    NoLonger: TArray<TVisualNotJudged>;
    /// <summary>What the change did not do, one sentence each without a full stop.</summary>
    Notes: TArray<string>;
  end;

const
  /// <summary>TVisualFinding.OtherNo of a finding about one object.</summary>
  NO_OBJECT = -1;

/// <summary>The findings a change makes and takes away.</summary>
/// <param name="pForm">The form after TVisualForm.Calculate. It is changed during the call and has its old values afterwards, also when
/// a rule raises an exception.</param>
/// <param name="pChanges">Done one after the other.</param>
/// <param name="pChecks">The rules.</param>
/// <param name="pAlways">Done in both looks, after pChanges: the loading, and the font that stands in for a missing one.</param>
/// <returns>The difference.</returns>
function SimulateChange(const pForm: TVisualForm; const pChanges: TArray<TVisualChange>; const pChecks: TArray<IVisualCheck>;
  const pAlways: TArray<TVisualChange> = nil): TVisualDifference;

/// <summary>Does something while a change is made, to draw the form as it would look.</summary>
/// <param name="pForm">The form after TVisualForm.Calculate. It has its old values afterwards, also when pDo raises an exception.</param>
/// <param name="pChanges">Done one after the other.</param>
/// <param name="pDo">Called once with the layout of the changed form calculated.</param>
procedure WhileChanged(const pForm: TVisualForm; const pChanges: TArray<TVisualChange>; const pDo: TProc);

/// <summary>What a stored TextHeight does when the font of the form changes and TextHeight stays.</summary>
/// <param name="pForm">The form.</param>
/// <param name="pCompilerVersion">CompilerVersion of the Delphi the project belongs to (37 = Delphi 13); 0 = not known.</param>
/// <returns>One sentence without a full stop; '' when the form stores no TextHeight. For Delphi 13 it is measured: the value is read and
/// not used. Delphi 5 and older multiply the form. For every other version it says that this was not measured.</returns>
function TextHeightNote(const pForm: TVisualForm; pCompilerVersion: Integer): string;

implementation
uses
  Winapi.Windows,
  System.Classes,
  System.Generics.Defaults,
  System.Math,
  System.StrUtils,
  System.Types,
  DRagLint.Visual.LoadScale,
  DRagLint.Visual.Text;

const
  FONT_NAME = 'Font.Name';
  FONT_HEIGHT = 'Font.Height';
  FONT_SIZE = 'Font.Size';
  CAPTION_PROP = 'Caption';
  PIXELS_PROP = 'PixelsPerInch';
  PROP_DESIGN_SIZE = 'DesignSize';
  POINTS_PER_INCH = 72;
  COMPILER_DELPHI_13 = 37;
  WHOLE = 100;
  TEXT_ROLES = [vrLabel, vrStaticText, vrButton, vrCheck, vrGroup];

{ ---------- findings ---------- }

class function TVisualFinding.Make(const pRule: string; const pForm: TVisualForm; const pObj: TVisualObject; const pText: string;
  const pOther: TVisualObject): TVisualFinding;
begin
  Result.Rule:= pRule;
  Result.ObjNo:= pObj.Index;
  Result.OtherNo:= if pOther = nil then NO_OBJECT else pOther.Index;
  Result.Key:= pObj.Key;
  Result.Path:= pForm.Path;
  Result.Line:= pObj.Line;
  Result.Text:= pText;
  Result.Part:= 0;
end;

function TVisualFinding.Id: string;
begin
  Result:= Format('%s|%d|%d|%d', [LowerCase(Rule), Min(ObjNo, OtherNo), Max(ObjNo, OtherNo), Part]);
end;

constructor TVisualLook.Create;
begin
  inherited Create;
  FFindings:= TList<TVisualFinding>.Create;
  FPossible:= TList<TVisualPossible>.Create;
  FNotJudged:= TDictionary<string, TVisualNotJudged>.Create;
  FMeasured:= TDictionary<Integer, Boolean>.Create;
end;

destructor TVisualLook.Destroy;
begin
  FMeasured.Free;
  FNotJudged.Free;
  FPossible.Free;
  FFindings.Free;
  inherited;
end;

class function TVisualLook.KeyOf(const pRule: string; pObjNo: Integer): string;
begin
  Result:= LowerCase(pRule) + '|' + IntToStr(pObjNo);
end;

procedure TVisualLook.Add(const pFinding: TVisualFinding);
begin
  FFindings.Add(pFinding);
end;

procedure TVisualLook.AddPossible(const pFinding: TVisualFinding; const pWhy: string);
begin
  var Item: TVisualPossible;
  Item.Finding:= pFinding;
  Item.Why:= pWhy;
  FPossible.Add(Item);
end;

function TVisualLook.HasFinding(const pRule: string; pObjNo: Integer): Boolean;
begin
  Result:= False;
  for var Finding in FFindings do
    if (Finding.ObjNo = pObjNo) and SameText(Finding.Rule, pRule) then
      Exit(True);
end;

procedure TVisualLook.AddNotJudged(const pRule: string; const pObj: TVisualObject; const pWhy: string);
begin
  var Item: TVisualNotJudged;
  Item.Rule:= pRule;
  Item.ObjNo:= pObj.Index;
  Item.Key:= pObj.Key;
  Item.Why:= pWhy;
  FNotJudged.AddOrSetValue(KeyOf(pRule, pObj.Index), Item);
end;

procedure TVisualLook.AddMeasured(const pObj: TVisualObject; pHeightOnly: Boolean);
begin
  FMeasured.AddOrSetValue(pObj.Index, pHeightOnly);
end;

function TVisualLook.MeasuredCount(pHeightOnly: Boolean): Integer;
begin
  Result:= 0;
  for var HeightOnly in FMeasured.Values do
    if HeightOnly = pHeightOnly then
      Inc(Result);
end;

function TVisualLook.LeavesOpen(const pFinding: TVisualFinding): Boolean;
begin
  Result:= FNotJudged.ContainsKey(KeyOf(pFinding.Rule, pFinding.ObjNo)) or FNotJudged.ContainsKey(KeyOf(pFinding.Rule, pFinding.OtherNo));
end;

function TVisualLook.HasNotJudged(const pItem: TVisualNotJudged): Boolean;
begin
  Result:= FNotJudged.ContainsKey(KeyOf(pItem.Rule, pItem.ObjNo));
end;

function TVisualLook.NotJudged: TArray<TVisualNotJudged>;
begin
  Result:= FNotJudged.Values.ToArray;
  TArray.Sort<TVisualNotJudged>(Result, TComparer<TVisualNotJudged>.Construct(
    function(const pLeft, pRight: TVisualNotJudged): Integer
    begin
      Result:= pLeft.ObjNo - pRight.ObjNo;
      if Result = 0 then
        Result:= CompareText(pLeft.Rule, pRight.Rule);
    end));
end;

{ ---------- changes ---------- }

class function TVisualEdit.Make(const pPath: string; pLine: Integer; const pProp, pValue: string): TVisualEdit;
begin
  Result.Path:= pPath;
  Result.Line:= pLine;
  Result.Prop:= pProp;
  Result.Value:= pValue;
end;

class function TVisualChange.Edits(const pEdits: TArray<TVisualEdit>): TVisualChange;
begin
  Result:= Default(TVisualChange);
  Result.FKind:= vcEdits;
  Result.FEditList:= pEdits;
end;

class function TVisualChange.Font(const pFrom, pTo: string; pOldSize, pNewSize: Integer): TVisualChange;
begin
  Result:= Default(TVisualChange);
  Result.FKind:= vcFont;
  Result.FFromFont:= pFrom;
  Result.FToFont:= pTo;
  Result.FOldSize:= pOldSize;
  Result.FNewSize:= pNewSize;
end;

class function TVisualChange.FontAs(const pFrom, pTo: string): TVisualChange;
begin
  Result:= Font(pFrom, pTo);
  Result.FAnyCase:= True;
end;

{ Does a form file mean this font? }
function TVisualChange.IsFrom(const pFont: string): Boolean;
begin
  Result:= if FAnyCase then SameText(pFont, FFromFont) else pFont = FFromFont;
end;

class function TVisualChange.Scale(pPixelsPerInch: Integer): TVisualChange;
begin
  Result:= Default(TVisualChange);
  Result.FKind:= vcScale;
  Result.FNumber:= pPixelsPerInch;
end;

class function TVisualChange.LongerText(pPercent: Integer): TVisualChange;
begin
  Result:= Default(TVisualChange);
  Result.FKind:= vcLongerText;
  Result.FNumber:= pPercent;
end;

class function TVisualChange.Load(pCompilerVersion: Integer): TVisualChange;
begin
  Result:= Default(TVisualChange);
  Result.FKind:= vcLoad;
  Result.FNumber:= pCompilerVersion;
end;

type
  { The values of a form, to change them and to put them back. }
  TSimulator = class
  strict private
    type
      TSaved = record
        Obj: TVisualObject;
        Props: TArray<TVisualProp>;
        Facts: TVisualClassFacts;
      end;
    var
      FForm: TVisualForm;
      FSaved: TArray<TSaved>;
      FTouched: Boolean;
      FNotes: TArray<string>;
      FLoad: TVisualLoad; { as it was }
    function IsSaved(const pObj: TVisualObject): Boolean;
    procedure Save(const pObj: TVisualObject);
    procedure SetText(const pObj: TVisualObject; const pProp: TVisualProp; const pText: string);
    procedure ScaleNumber(const pObj: TVisualObject; const pName: string; pTo, pFrom: Integer);
    procedure ScaleSide(const pObj: TVisualObject; const pPlace, pSize: string; pTo, pFrom: Integer);
    procedure ScaleObject(const pObj: TVisualObject; pTo, pFrom: Integer);
    procedure DoEdits(const pEdits: TArray<TVisualEdit>);
    procedure DoFont(const pChange: TVisualChange);
    procedure DoTitles(const pObj: TVisualObject; const pProp: TVisualProp; const pChange: TVisualChange);
    procedure DoSize(const pObj: TVisualObject; const pPrefix: string; const pChange: TVisualChange);
    procedure DoScale(pPixels: Integer);
    procedure DoLoad(pCompilerVersion, pPixels: Integer);
    procedure DoLongerText(pPercent: Integer);
  public
    constructor Create(const pForm: TVisualForm);
    { Touched is about pChanges only. }
    procedure Apply(const pChanges: TArray<TVisualChange>; const pAlways: TArray<TVisualChange> = nil);
    procedure Restore;
    property Touched: Boolean read FTouched;
    property Notes: TArray<string> read FNotes;
  end;

constructor TSimulator.Create(const pForm: TVisualForm);
begin
  inherited Create;
  FForm:= pForm;
  FLoad:= pForm.Load;
  for var Obj in FForm.Objects do
    Save(Obj);
  for var Level in FForm.Levels do
    Save(Level);
  { a style controller can stand in another file, then it is not among the objects }
  for var Obj in FForm.Objects do
    for var Controller in [Obj.StyleController, Obj.DefaultController] do
      if (Controller <> nil) and not IsSaved(Controller) then
        Save(Controller);
end;

function TSimulator.IsSaved(const pObj: TVisualObject): Boolean;
begin
  Result:= False;
  for var Known in FSaved do
    if Known.Obj = pObj then
      Exit(True);
end;

procedure TSimulator.Save(const pObj: TVisualObject);
begin
  var Item: TSaved;
  Item.Obj:= pObj;
  Item.Props:= pObj.Props.ToArray;
  Item.Facts:= pObj.Facts;
  FSaved:= FSaved + [Item];
end;

procedure TSimulator.Restore;
begin
  for var Item in FSaved do
  begin
    Item.Obj.Props.Clear;
    Item.Obj.Props.AddRange(Item.Props);
    Item.Obj.Facts:= Item.Facts;
  end;
  FForm.Load:= FLoad;
  FForm.Calculate;
end;

{ The value keeps its file and line: the rules ask which form a value comes from. }
procedure TSimulator.SetText(const pObj: TVisualObject; const pProp: TVisualProp; const pText: string);
begin
  if pProp.Text = pText then
    Exit;
  var Changed:= pProp;
  Changed.Text:= pText;
  pObj.SetProp(Changed);
  FTouched:= True;
end;

procedure TSimulator.DoEdits(const pEdits: TArray<TVisualEdit>);

  function KeyOf(const pPath: string; pLine: Integer; const pProp: string): string;
  begin
    Result:= LowerCase(pPath) + '|' + IntToStr(pLine) + '|' + LowerCase(pProp);
  end;

begin
  var Values:= TDictionary<string, string>.Create;
  try
    for var Edit in pEdits do
      Values.AddOrSetValue(KeyOf(Edit.Path, Edit.Line, Edit.Prop), Edit.Value);
    for var Item in FSaved do
      for var Prop in Item.Obj.Props.ToArray do
      begin
        var Value: string;
        if Values.TryGetValue(KeyOf(Prop.Path, Prop.Line, Prop.Name), Value) then
          SetText(Item.Obj, Prop, Value);
      end;
  finally
    Values.Free;
  end;
end;

{ A size in pixels or points beside a font name; the prefix is '' or 'Style.'. }
procedure TSimulator.DoSize(const pObj: TVisualObject; const pPrefix: string; const pChange: TVisualChange);
begin
  if pChange.OldSize = 0 then
    Exit;
  var Pixels:= FForm.PixelsPerInch.Value;
  var Prop: TVisualProp;
  if pObj.Find(pPrefix + FONT_HEIGHT, Prop) then
  begin
    var Height: Integer;
    if TryStrToInt(Prop.Text, Height) and (Pixels > 0) and (-MulDiv(Height, POINTS_PER_INCH, Pixels) = pChange.OldSize) then
      SetText(pObj, Prop, IntToStr(TVisualFont.HeightOfSize(pChange.NewSize, Pixels)));
  end
  else if pObj.Find(pPrefix + FONT_SIZE, Prop) and (Prop.Text = IntToStr(pChange.OldSize)) then
    SetText(pObj, Prop, IntToStr(pChange.NewSize));
end;

procedure TSimulator.DoTitles(const pObj: TVisualObject; const pProp: TVisualProp; const pChange: TVisualChange);
begin
  var Changed:= pProp;
  Changed.Columns:= Copy(pProp.Columns);
  var Pixels:= FForm.PixelsPerInch.Value;
  var Any:= False;
  for var I:= 0 to High(Changed.Columns) do
    if pChange.IsFrom(Changed.Columns[I].FontName) then
    begin
      Any:= True;
      Changed.Columns[I].FontName:= pChange.ToFont;
      if (pChange.OldSize <> 0) and (Pixels > 0) and (-MulDiv(Changed.Columns[I].FontHeight, POINTS_PER_INCH, Pixels) = pChange.OldSize) then
        Changed.Columns[I].FontHeight:= TVisualFont.HeightOfSize(pChange.NewSize, Pixels);
    end;
  if not Any then
    Exit;
  pObj.SetProp(Changed);
  FTouched:= True;
end;

procedure TSimulator.DoFont(const pChange: TVisualChange);
begin
  for var Item in FSaved do
    for var Prop in Item.Obj.Props.ToArray do
      if Prop.Columns <> nil then
        DoTitles(Item.Obj, Prop, pChange)
      else
      if pChange.IsFrom(Prop.Text) and EndsText(FONT_NAME, Prop.Name) then
      begin
        SetText(Item.Obj, Prop, pChange.ToFont);
        DoSize(Item.Obj, Prop.Name.Substring(0, Prop.Name.Length - Length(FONT_NAME)), pChange);
      end;
end;

procedure TSimulator.ScaleNumber(const pObj: TVisualObject; const pName: string; pTo, pFrom: Integer);
begin
  var Prop: TVisualProp;
  var Value: Integer;
  if pObj.Find(pName, Prop) and TryStrToInt(Prop.Text, Value) then
    SetText(pObj, Prop, IntToStr(MulDiv(Value, pTo, pFrom)));
end;

{ TControl.ChangeScale: the far edge is scaled and the size is what lies between, so neighbours stay neighbours. }
procedure TSimulator.ScaleSide(const pObj: TVisualObject; const pPlace, pSize: string; pTo, pFrom: Integer);
begin
  var Place:= StrToIntDef(pObj.Text(pPlace), 0);
  var Prop: TVisualProp;
  var Size: Integer;
  if pObj.Find(pSize, Prop) and TryStrToInt(Prop.Text, Size) then
    SetText(pObj, Prop, IntToStr(MulDiv(Place + Size, pTo, pFrom) - MulDiv(Place, pTo, pFrom)));
  ScaleNumber(pObj, pPlace, pTo, pFrom);
end;

{ BevelWidth and BorderWidth of a panel stay: no panel of the VCL scales them. Measured with Delphi 13: the size of a window with its frame stays when the
  form is loaded on another screen, only a stored client area is scaled. }
procedure TSimulator.ScaleObject(const pObj: TVisualObject; pTo, pFrom: Integer);
const
  LENGTHS: array[0..11] of string = ('ClientWidth', 'ClientHeight', 'ClientRectLeft', 'ClientRectTop', 'ClientRectRight', 'ClientRectBottom',
    'Padding.Left', 'Padding.Top', 'Padding.Right', 'Padding.Bottom', FONT_HEIGHT, 'Style.' + FONT_HEIGHT);
begin
  if (pObj <> FForm.Root) or (FForm.RootKind <> rkForm) then
  begin
    ScaleSide(pObj, 'Left', 'Width', pTo, pFrom);
    ScaleSide(pObj, 'Top', 'Height', pTo, pFrom);
  end;
  for var Name in LENGTHS do
    ScaleNumber(pObj, Name, pTo, pFrom);
  var Area: TPoint;
  var Prop: TVisualProp;
  if pObj.DesignSize(Area) and pObj.Find(PROP_DESIGN_SIZE, Prop) then
    SetText(pObj, Prop, Format('%d %d', [MulDiv(Area.X, pTo, pFrom), MulDiv(Area.Y, pTo, pFrom)]));
  var Facts:= pObj.Facts;
  Facts.TextPadding:= TRect.Create(MulDiv(Facts.TextPadding.Left, pTo, pFrom), MulDiv(Facts.TextPadding.Top, pTo, pFrom),
    MulDiv(Facts.TextPadding.Right, pTo, pFrom), MulDiv(Facts.TextPadding.Bottom, pTo, pFrom));
  pObj.Facts:= Facts;
end;

procedure TSimulator.DoScale(pPixels: Integer);
begin
  var Before:= FForm.PixelsPerInch;
  if FForm.Root.Flag('Scaled') = vaNo then
  begin
    FNotes:= FNotes + ['the form has Scaled = False: Delphi does not scale it, so nothing was tried'];
    Exit;
  end;
  if not Before.Known or (Before.Value <= 0) then
  begin
    FNotes:= FNotes + ['the form was not scaled: ' + Before.Why];
    Exit;
  end;
  if Before.Value = pPixels then
    Exit;
  var Room:= FixedRoomOf(FForm);
  for var Item in FSaved do
    ScaleObject(Item.Obj, pPixels, Before.Value);
  for var Child in FForm.Root.Children do
    FitIntoWindow(Child, Room, pPixels, Before.Value, 1);
  var Prop: TVisualProp;
  if not FForm.Root.Find(PIXELS_PROP, Prop) then
  begin
    Prop.Name:= PIXELS_PROP;
    Prop.Kind:= 'integer';
    Prop.Path:= FForm.Root.Path;
    Prop.Line:= FForm.Root.Line;
    Prop.Text:= '';
  end;
  SetText(FForm.Root, Prop, IntToStr(pPixels));
end;

{ The caption and its own characters once more behind a blank, so that a wrapped text can break there. }
function Lengthened(const pText: string; pPercent: Integer): string;
begin
  var Extra:= Ceil(pText.Length * pPercent / WHOLE);
  var Source:= ' ' + pText.Replace('&', '').Replace(#13, ' ').Replace(#10, ' ').Trim;
  if (Extra <= 0) or (Source = ' ') then
    Exit(pText);
  var Added:= DupeString(Source, Extra div Source.Length + 1).Substring(0, Extra);
  if Added.EndsWith(' ') then
    Added:= Added.Substring(0, Extra - 1) + Source[Low(Source) + 1];  // a blank at the end draws nothing
  Result:= pText + Added;
end;

procedure TSimulator.DoLongerText(pPercent: Integer);
begin
  for var Obj in FForm.Objects do
  begin
    var Prop: TVisualProp;
    if (Obj.Facts.Role in TEXT_ROLES) and Obj.Find(CAPTION_PROP, Prop) and not IsPlaceholderCaption(Prop.Text, Obj.ObjName, Obj.ClsName) then
      SetText(Obj, Prop, Lengthened(Prop.Text, pPercent));
  end;
end;

procedure TSimulator.DoLoad(pCompilerVersion, pPixels: Integer);
begin
  if MakeLoaded(FForm, pCompilerVersion, pPixels) then
    FTouched:= True;
end;

{ A Delphi that multiplies its forms at load does it once, with the height the font has on that screen: then the scale is left to the loading. }
procedure TSimulator.Apply(const pChanges, pAlways: TArray<TVisualChange>);
begin
  var LoadScales:= False;
  for var Change in pChanges + pAlways do
    LoadScales:= LoadScales or (Change.Kind = vcLoad) and (LoadBehaviourOf(Change.Number) = lbScales);
  var Pixels:= SCREEN_PIXELS;

  var Run: TProc<TArray<TVisualChange>>:= procedure(pList: TArray<TVisualChange>)
    begin
      for var Change in pList do
        case Change.Kind of
          vcEdits: DoEdits(Change.EditList);
          vcFont: DoFont(Change);
          vcScale:
            if LoadScales and (FForm.Root.Flag('Scaled') <> vaNo) then
              Pixels:= Change.Number
            else
              DoScale(Change.Number);
          vcLongerText: DoLongerText(Change.Number);
          vcLoad: DoLoad(Change.Number, Pixels);
        end;
    end;

  Run(pChanges);
  var ByChanges:= FTouched;
  FTouched:= False;
  Run(pAlways);
  var ByAlways:= FTouched;
  FTouched:= ByChanges or ByAlways and (Pixels <> SCREEN_PIXELS);
  if ByChanges or ByAlways then
    FForm.Calculate;
end;

{ ---------- the difference ---------- }

procedure LookAt(const pForm: TVisualForm; const pChecks: TArray<IVisualCheck>; const pLook: TVisualLook);
begin
  for var Check in pChecks do
    Check.Look(pForm, pLook);
end;

function IdsOf(const pLook: TVisualLook): TArray<string>;
begin
  Result:= nil;
  for var Finding in pLook.Findings do
    Result:= Result + [Finding.Id];
end;

procedure Compare(const pBefore, pAfter: TVisualLook; var pResult: TVisualDifference);
begin
  var Before:= IdsOf(pBefore);
  var After:= IdsOf(pAfter);
  for var Finding in pAfter.Findings do
    if MatchStr(Finding.Id, Before) then
      pResult.Kept:= pResult.Kept + [Finding]
    else if pBefore.LeavesOpen(Finding) then
      pResult.Unsure:= pResult.Unsure + [Finding]
    else
      pResult.New:= pResult.New + [Finding];
  for var Finding in pBefore.Findings do
    if not MatchStr(Finding.Id, After) and not pAfter.LeavesOpen(Finding) then
      pResult.Gone:= pResult.Gone + [Finding];
  for var Item in pAfter.NotJudged do
    if not pBefore.HasNotJudged(Item) then
      pResult.NoLonger:= pResult.NoLonger + [Item];
end;

{ The findings of the rules after some changes. }
procedure LookAfter(const pForm: TVisualForm; const pChanges, pAlways: TArray<TVisualChange>; const pChecks: TArray<IVisualCheck>; const pLook: TVisualLook;
  var pResult: TVisualDifference);
begin
  var Simulator:= TSimulator.Create(pForm);
  try
    try
      Simulator.Apply(pChanges, pAlways);
      pResult.Touched:= pResult.Touched or Simulator.Touched;
      pResult.Notes:= pResult.Notes + Simulator.Notes;
      if pResult.Touched then
        LookAt(pForm, pChecks, pLook);
    finally
      Simulator.Restore;
    end;
  finally
    Simulator.Free;
  end;
end;

function SimulateChange(const pForm: TVisualForm; const pChanges: TArray<TVisualChange>; const pChecks: TArray<IVisualCheck>;
  const pAlways: TArray<TVisualChange>): TVisualDifference;
begin
  Result:= Default(TVisualDifference);
  if pForm.Root = nil then
    Exit;
  var Before:= TVisualLook.Create;
  var After:= TVisualLook.Create;
  try
    LookAfter(pForm, pChanges, pAlways, pChecks, After, Result);
    if not Result.Touched then
      Exit;
    if pAlways = nil then
      LookAt(pForm, pChecks, Before)
    else
      LookAfter(pForm, nil, pAlways, pChecks, Before, Result);
    Compare(Before, After, Result);
  finally
    After.Free;
    Before.Free;
  end;
end;

procedure WhileChanged(const pForm: TVisualForm; const pChanges: TArray<TVisualChange>; const pDo: TProc);
begin
  var Simulator:= TSimulator.Create(pForm);
  try
    try
      Simulator.Apply(pChanges);
      pDo();
    finally
      Simulator.Restore;
    end;
  finally
    Simulator.Free;
  end;
end;

function TextHeightNote(const pForm: TVisualForm; pCompilerVersion: Integer): string;
const
  IN_DELPHI_13 = 'TextHeight = %s stays: Delphi 13 reads it and does not use it, so the form keeps its size';
  IN_OTHERS = 'Delphi 5 and every older Delphi scale the whole form at load when TextHeight does not fit the font; the versions between them were not measured';
begin
  Result:= '';
  if (pForm.Root = nil) or not pForm.Root.Has('TextHeight') then
    Exit;
  var Stored:= pForm.Root.Text('TextHeight');
  if pCompilerVersion = COMPILER_DELPHI_13 then
    Result:= Format(IN_DELPHI_13, [Stored])
  else if LoadBehaviourOf(pCompilerVersion) = lbScales then
    Result:= Format('TextHeight = %s stays: Delphi 5 and older multiply every control when they load the form and the value does not fit the font', [Stored])
  else if pCompilerVersion = 0 then
    Result:= Format(IN_DELPHI_13, [Stored]) + '; ' + IN_OTHERS
  else
    Result:= Format('TextHeight = %s stays: what this Delphi version does with it was not measured; ', [Stored]) + IN_OTHERS;
end;

end.
