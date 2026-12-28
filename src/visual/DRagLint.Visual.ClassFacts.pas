unit DRagLint.Visual.ClassFacts;

{ drag-lint 2.10, Form Check, lane FORM-V3: what a control class is for the visual checks.

  The answer comes from the ancestors of the class in the project index and the platform library index. BASE_ROLES names the
  framework classes a role starts at, nothing else; TRzLabel is a label because it descends from TCustomLabel. What the index
  cannot tell (a label drawn by a TGraphicControl of its own, the distance from border to text) stands in
  rules\visual-classes.json. Walking from the class to TObject the first class with an entry decides; a row of the table goes
  before the framework list for the same class. }

interface

uses
  System.SysUtils,
  System.Types,
  System.Generics.Collections,
  DRagLint.Core.Interfaces,
  DRagLint.Lint.DfmLoad,
  DRagLint.Visual.Model;

type
  /// <summary>The table of class exceptions cannot be used.</summary>
  EVisualClassTable = class(Exception);

  /// <summary>One row of the exception table. A field that is not written is left to the ancestors.</summary>
  TVisualClassRow = record
    /// <summary>What the class and its descendants are; read only when HasRole.</summary>
    Role: TVisualRole;
    /// <summary>Is a role written?</summary>
    HasRole: Boolean;
    /// <summary>Default values, as a form file would write them.</summary>
    Defaults: TArray<TPair<string, string>>;
    /// <summary>From the border to the text; read only when HasTextPadding.</summary>
    TextPadding: TRect;
    /// <summary>Is a text padding written?</summary>
    HasTextPadding: Boolean;
    /// <summary>From the border to the page of a page control; read only when HasClientInset.</summary>
    ClientInset: TRect;
    /// <summary>Is a client inset written?</summary>
    HasClientInset: Boolean;
  end;

  /// <summary>The exception table, rules\visual-classes.json.</summary>
  /// <remarks>Not thread-safe while it is loaded, read-only afterwards.</remarks>
  TVisualClassTable = class
  strict private
    FRows: TDictionary<string, TVisualClassRow>;
  public
    /// <summary>Constructor. Makes an empty table: only the index and the framework list count.</summary>
    constructor Create;
    /// <summary>Frees the rows.</summary>
    destructor Destroy; override;
    /// <summary>Adds the rows of a file. A class that is there already gets the new row, so a file of the user can be read
    /// after the one of the product.</summary>
    /// <param name="pPath">The JSON file.</param>
    /// <exception cref="EVisualClassTable">The file is missing, no JSON object, or a row has an unknown field, role or
    /// value; the message names the file and the class. The table is then unchanged.</exception>
    procedure LoadFromFile(const pPath: string);
    /// <summary>The row of a class.</summary>
    /// <param name="pClass">The class, any case.</param>
    /// <param name="pRow">The row.</param>
    /// <returns>False when the table has none.</returns>
    function Find(const pClass: string; out pRow: TVisualClassRow): Boolean;
    /// <summary>Number of rows.</summary>
    /// <returns>The count.</returns>
    function Count: Integer;
    /// <summary>The table of the rules folder (--rules-dir, else beside the running program).</summary>
    /// <returns>The path; the file may be missing.</returns>
    class function DefaultPath: string; static;
  end;

  /// <summary>Class facts from the indexes and the exception table.</summary>
  /// <remarks>Remembers every answer per form and class. Not thread-safe; one instance per run.</remarks>
  TVisualClassFactsReader = class(TInterfacedObject, IVisualClasses)
  strict private
    FChains: IDfmClassChains;
    FTable : TVisualClassTable;
    FFacts : TDictionary<string, TVisualClassFacts>;
    FKnowsStandard: Boolean;
    function FactsOfChain(const pClass: string; const pChain: TDfmClassChain): TVisualClassFacts;
    function Merged(const pAll: TArray<TVisualClassFacts>): TVisualClassFacts;
  public
    /// <summary>Makes the reader.</summary>
    /// <param name="pStore">The project index.</param>
    /// <param name="pLibStore">The platform library index; nil leaves the library classes to the table.</param>
    /// <param name="pTable">The exception table; the reader owns it. nil: no exceptions.</param>
    /// <param name="pKnowsStandard">A chain no index can follow goes on with the ancestors of the components that come with Delphi. Their
    /// published properties stay unknown and count as not there.</param>
    constructor Create(const pStore, pLibStore: ISymbolStore; const pTable: TVisualClassTable; pKnowsStandard: Boolean = False);
    /// <summary>Frees the table.</summary>
    destructor Destroy; override;
    /// <summary>What a class is, see IVisualClasses.FactsOf.</summary>
    /// <param name="pClass">The class as written in the form file.</param>
    /// <param name="pFormPath">The form file; the uses clauses of the unit beside it decide which class is meant.</param>
    /// <returns>The facts. PublishedProps and Defaults also hold the parts of Properties, Properties.Alignment and Style with
    /// dotted names. When several classes of the name are possible and agree on the role, only what all of them say.</returns>
    /// <remarks>A known role with an incomplete ancestor chain lists the properties of the known part only; Why says so.</remarks>
    function FactsOf(const pClass, pFormPath: string): TVisualClassFacts;
  end;

implementation

uses
  System.StrUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  DRagLint.Core.Encoding,
  DRagLint.Core.RuleFiles,
  DRagLint.Visual.StandardClasses;

type
  TBaseRole = record
    ClsName: string;
    Role: TVisualRole;
  end;

  TStandardClass = record
    ClsName: string;
    Above: string; { the ancestors, nearest first }
    Props: string; { name=default, .. }
  end;

const
  TABLE_FILE = 'visual-classes.json';
  WINDOWED_ROOT = 'TWinControl';
  GRAPHIC_ROOT = 'TGraphicControl';
  CONTROL_ROOT = 'TControl';
  { The object properties whose parts a visual check asks for. }
  SUB_OBJECTS: TArray<string> = ['Properties', 'Properties.Alignment', 'Style'];
  { Where a role starts in the VCL and in the DevExpress editors. A class of another library belongs into the JSON table. }
  BASE_ROLES: array[0..37] of TBaseRole = (
    (ClsName: 'TCustomForm'; Role: vrForm),
    (ClsName: 'TCustomFrame'; Role: vrForm),
    (ClsName: 'TCustomLabel'; Role: vrLabel),
    (ClsName: 'TDBText'; Role: vrDataText),
    (ClsName: 'TCustomStaticText'; Role: vrStaticText),
    (ClsName: 'TCustomEdit'; Role: vrEdit),
    (ClsName: 'TCustomCombo'; Role: vrEdit),
    (ClsName: 'TCustomButton'; Role: vrButton),
    (ClsName: 'TCustomSpeedButton'; Role: vrButton),
    (ClsName: 'TSpeedButton'; Role: vrButton),
    (ClsName: 'TCustomCheckBox'; Role: vrCheck),
    (ClsName: 'TRadioButton'; Role: vrCheck),
    (ClsName: 'TCustomGroupBox'; Role: vrGroup),
    (ClsName: 'TCustomPanel'; Role: vrPanel),
    (ClsName: 'TCustomGridPanel'; Role: vrLayout),
    (ClsName: 'TCustomFlowPanel'; Role: vrLayout),
    (ClsName: 'TCustomStackPanel'; Role: vrLayout),
    (ClsName: 'TCustomRelativePanel'; Role: vrLayout),
    (ClsName: 'TCustomCardPanel'; Role: vrPages),
    (ClsName: 'TCustomCard'; Role: vrPage),
    (ClsName: 'TScrollingWinControl'; Role: vrScroll),
    (ClsName: 'TCustomTabControl'; Role: vrPages),
    (ClsName: 'TTabSheet'; Role: vrPage),
    (ClsName: 'TNotebook'; Role: vrPages),
    (ClsName: 'TPage'; Role: vrPage),
    (ClsName: 'TDBCtrlGrid'; Role: vrRepeater),
    (ClsName: 'TToolWindow'; Role: vrBar),
    (ClsName: 'TCustomStatusBar'; Role: vrBar),
    (ClsName: 'TSplitter'; Role: vrBar),
    (ClsName: 'TBevel'; Role: vrDecoration),
    (ClsName: 'TShape'; Role: vrDecoration),
    (ClsName: 'TImage'; Role: vrDecoration),
    (ClsName: 'TcxCustomEdit'; Role: vrEdit),
    (ClsName: 'TcxCustomLabel'; Role: vrLabel),
    (ClsName: 'TcxCustomCheckBox'; Role: vrCheck),
    (ClsName: 'TcxCustomGroupBox'; Role: vrGroup),
    (ClsName: 'TcxCustomTabControl'; Role: vrPages),
    (ClsName: 'TcxTabSheet'; Role: vrPage));
  { The VCL classes of nearly every form, for a check without a library index: class, ancestors, published properties with their defaults. Delphi 5 to 13 agree on these. }
  STANDARD: array[0..24] of TStandardClass = (
    (ClsName: 'TLabel'; Above: 'TCustomLabel,TGraphicControl,TControl';
      Props: 'AutoSize=True,WordWrap=False,Caption=,Layout=tlTop,Alignment=taLeftJustify,ShowAccelChar=True'),
    (ClsName: 'TDBText'; Above: 'TCustomLabel,TGraphicControl,TControl';
      Props: 'AutoSize=False,WordWrap=False'),
    (ClsName: 'TStaticText'; Above: 'TCustomStaticText,TWinControl,TControl';
      Props: 'AutoSize=True,BorderStyle=sbsNone,Caption='),
    (ClsName: 'TButton'; Above: 'TCustomButton,TButtonControl,TWinControl,TControl';
      Props: 'Caption='),
    (ClsName: 'TBitBtn'; Above: 'TCustomBitBtn,TCustomButton,TButtonControl,TWinControl,TControl';
      Props: 'Caption='),
    (ClsName: 'TSpeedButton'; Above: 'TCustomSpeedButton,TGraphicControl,TControl';
      Props: 'Caption='),
    (ClsName: 'TCheckBox'; Above: 'TCustomCheckBox,TButtonControl,TWinControl,TControl';
      Props: 'Caption=,Alignment=taRightJustify'),
    (ClsName: 'TRadioButton'; Above: 'TButtonControl,TWinControl,TControl';
      Props: 'Caption=,Alignment=taRightJustify'),
    (ClsName: 'TDBCheckBox'; Above: 'TCustomCheckBox,TButtonControl,TWinControl,TControl';
      Props: 'Caption=,Alignment=taRightJustify'),
    (ClsName: 'TGroupBox'; Above: 'TCustomGroupBox,TCustomControl,TWinControl,TControl';
      Props: 'Caption='),
    (ClsName: 'TRadioGroup'; Above: 'TCustomRadioGroup,TCustomGroupBox,TCustomControl,TWinControl,TControl';
      Props: 'Caption='),
    (ClsName: 'TPanel'; Above: 'TCustomPanel,TCustomControl,TWinControl,TControl';
      Props: 'AutoSize=False,BevelInner=bvNone,BevelOuter=bvRaised,BevelWidth=1,BorderWidth=0,BorderStyle=bsNone,Caption='),
    (ClsName: 'TEdit'; Above: 'TCustomEdit,TWinControl,TControl';
      Props: 'AutoSize=True,BorderStyle=bsSingle'),
    (ClsName: 'TMaskEdit'; Above: 'TCustomMaskEdit,TCustomEdit,TWinControl,TControl';
      Props: 'AutoSize=True,BorderStyle=bsSingle'),
    (ClsName: 'TDBEdit'; Above: 'TCustomMaskEdit,TCustomEdit,TWinControl,TControl';
      Props: 'AutoSize=True,BorderStyle=bsSingle'),
    (ClsName: 'TMemo'; Above: 'TCustomMemo,TCustomEdit,TWinControl,TControl';
      Props: 'BorderStyle=bsSingle'),
    (ClsName: 'TDBMemo'; Above: 'TCustomMemo,TCustomEdit,TWinControl,TControl';
      Props: 'BorderStyle=bsSingle'),
    (ClsName: 'TComboBox'; Above: 'TCustomComboBox,TCustomCombo,TWinControl,TControl';
      Props: ''),
    (ClsName: 'TDBComboBox'; Above: 'TCustomComboBox,TCustomCombo,TWinControl,TControl';
      Props: ''),
    (ClsName: 'TListBox'; Above: 'TCustomListBox,TWinControl,TControl';
      Props: 'BorderStyle=bsSingle'),
    (ClsName: 'TDBGrid'; Above: 'TCustomDBGrid,TWinControl,TControl';
      Props: 'BorderStyle=bsSingle'),
    (ClsName: 'TPageControl'; Above: 'TCustomTabControl,TWinControl,TControl';
      Props: ''),
    (ClsName: 'TTabSheet'; Above: 'TWinControl,TControl';
      Props: ''),
    (ClsName: 'TBevel'; Above: 'TGraphicControl,TControl';
      Props: ''),
    (ClsName: 'TShape'; Above: 'TGraphicControl,TControl';
      Props: ''));
  { The words of the table, in the order of TVisualRole. }
  ROLE_WORDS: array[TVisualRole] of string = ('opaque', 'non-visual', 'form', 'label', 'static-text', 'data-text', 'edit', 'button',
    'check', 'group', 'panel', 'pages', 'page', 'scroll', 'layout', 'repeater', 'bar', 'decoration', 'report', 'windowed', 'graphic');

{ TVisualClassTable }

constructor TVisualClassTable.Create;
begin
  inherited Create;
  FRows:= TDictionary<string, TVisualClassRow>.Create;
end;

destructor TVisualClassTable.Destroy;
begin
  FRows.Free;
  inherited;
end;

function TVisualClassTable.Count: Integer;
begin
  Result:= FRows.Count;
end;

function TVisualClassTable.Find(const pClass: string; out pRow: TVisualClassRow): Boolean;
begin
  Result:= FRows.TryGetValue(LowerCase(pClass), pRow);
end;

class function TVisualClassTable.DefaultPath: string;
begin
  Result:= RuleDataFile(TABLE_FILE);
end;

{ [left, top, right, bottom], whole numbers. }
function RectOf(const pValue: TJSONValue; out pRect: TRect): Boolean;
const
  SIDES = 4;
begin
  pRect:= TRect.Empty;
  if (pValue is not TJSONArray) or (TJSONArray(pValue).Count <> SIDES) then Exit(False);
  var N: TArray<Integer>;
  SetLength(N, SIDES);
  for var I: Integer:= 0 to SIDES - 1 do
    if not TryStrToInt(TJSONArray(pValue).Items[I].Value, N[I]) then Exit(False);
  pRect := TRect.Create(N[0], N[1], N[2], N[3]);
  Result:= True;
end;

{ '' or what is wrong with the row. }
function ReadRow(const pJson: TJSONValue; out pRow: TVisualClassRow): string;
begin
  pRow:= Default(TVisualClassRow);
  if pJson is not TJSONObject then Exit('is not an object');
  for var Pair: TJSONPair in TJSONObject(pJson) do
  begin
    var Ok: Boolean:= True;
    case IndexStr(Pair.JsonString.Value, ['role', 'defaults', 'textPadding', 'clientInset', 'why']) of
      0:
        begin
          var At: Integer:= IndexStr(Pair.JsonValue.Value, ROLE_WORDS);
          Ok:= At >= 0;
          if Ok then pRow.Role:= TVisualRole(At);
          pRow.HasRole:= Ok;
        end;
      1:
        begin
          Ok:= Pair.JsonValue is TJSONObject;
          if Ok then
            for var D: TJSONPair in TJSONObject(Pair.JsonValue) do
              pRow.Defaults:= pRow.Defaults + [TPair<string, string>.Create(D.JsonString.Value, D.JsonValue.Value)];
        end;
      2:
        begin
          Ok:= RectOf(Pair.JsonValue, pRow.TextPadding);
          pRow.HasTextPadding:= Ok;
        end;
      3:
        begin
          Ok:= RectOf(Pair.JsonValue, pRow.ClientInset);
          pRow.HasClientInset:= Ok;
        end;
      4: ; { why: for the reader of the file }
    else
      Exit(Format('has the unknown field "%s"', [Pair.JsonString.Value]));
    end;
    if not Ok then Exit(Format('has a wrong value in "%s": %s', [Pair.JsonString.Value, Pair.JsonValue.ToJSON]));
  end;
  Result:= '';
end;

procedure TVisualClassTable.LoadFromFile(const pPath: string);
var
  Row: TVisualClassRow;
begin
  if not TFile.Exists(pPath) then raise EVisualClassTable.CreateFmt('%s: the file does not exist', [pPath]);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(TSourceFile.ReadSettings(pPath));
  try
    var Classes: TJSONValue:= if Root is TJSONObject then TJSONObject(Root).GetValue('classes') else nil;
    if Classes is not TJSONObject then raise EVisualClassTable.CreateFmt('%s: no JSON object with an object "classes"', [pPath]);
    var Rows: TDictionary<string, TVisualClassRow>:= TDictionary<string, TVisualClassRow>.Create(FRows);
    try
      for var Pair: TJSONPair in TJSONObject(Classes) do
      begin
        var Wrong: string:= ReadRow(Pair.JsonValue, Row);
        if Wrong <> '' then raise EVisualClassTable.CreateFmt('%s: class %s %s', [pPath, Pair.JsonString.Value, Wrong]);
        Rows.AddOrSetValue(LowerCase(Pair.JsonString.Value), Row);
      end;
      var Old: TDictionary<string, TVisualClassRow>:= FRows;
      FRows:= Rows;
      Rows := Old;
    finally
      Rows.Free;
    end;
  finally
    Root.Free;
  end;
end;

{ TVisualClassFactsReader }

constructor TVisualClassFactsReader.Create(const pStore, pLibStore: ISymbolStore; const pTable: TVisualClassTable; pKnowsStandard: Boolean);
begin
  inherited Create;
  FKnowsStandard:= pKnowsStandard;
  FTable := if pTable <> nil then pTable else TVisualClassTable.Create;
  FFacts := TDictionary<string, TVisualClassFacts>.Create;
  FChains:= NewDfmClassChains(pStore, pLibStore, SUB_OBJECTS);
end;

destructor TVisualClassFactsReader.Destroy;
begin
  FFacts.Free;
  FTable.Free;
  inherited;
end;

{ The framework role of exactly this class. }
function BaseRole(const pClass: string; out pRole: TVisualRole): Boolean;
begin
  for var B: TBaseRole in BASE_ROLES do
    if SameText(B.ClsName, pClass) then
    begin
      pRole:= B.Role;
      Exit(True);
    end;
  pRole := vrUnknown;
  Result:= False;
end;

function IndexOfDefault(const pRows: TArray<TPair<string, string>>; const pName: string): Integer;
begin
  for Result:= 0 to High(pRows) do
    if SameText(pRows[Result].Key, pName) then Exit;
  Result:= -1;
end;

function TVisualClassFactsReader.FactsOfChain(const pClass: string; const pChain: TDfmClassChain): TVisualClassFacts;
var
  Row : TVisualClassRow;
  Role: TVisualRole;
begin
  Result:= TVisualClassFacts.Opaque(pClass, '');
  var HasRole: Boolean:= False;
  for var Name: string in pChain.Names do
  begin
    if FTable.Find(Name, Row) then
    begin
      if Row.HasRole and not HasRole then
      begin
        Result.Role:= Row.Role;
        Result.Why := Format('the class table says so for %s', [Name]);
        HasRole:= True;
      end;
      for var D: TPair<string, string> in Row.Defaults do
        if IndexOfDefault(Result.Defaults, D.Key) < 0 then Result.Defaults:= Result.Defaults + [D];
      if Row.HasTextPadding and not Result.TextPaddingKnown then
      begin
        Result.TextPadding:= Row.TextPadding;
        Result.TextPaddingKnown:= True;
      end;
      if Row.HasClientInset and not Result.ClientInsetKnown and (pChain.PagesPlacedBy = '') then
      begin
        Result.ClientInset:= Row.ClientInset;
        Result.ClientInsetKnown:= True;
      end;
    end;
    if not HasRole and BaseRole(Name, Role) then
    begin
      Result.Role:= Role;
      Result.Why := if SameText(Name, pClass) then 'a framework class' else Format('descends from %s', [Name]);
      HasRole:= True;
    end;
  end;
  if MatchText(WINDOWED_ROOT, pChain.Names) then Result.Windowed:= vaYes
  else if pChain.Known or MatchText(GRAPHIC_ROOT, pChain.Names) then Result.Windowed:= vaNo;
  if not HasRole then
  begin
    if Result.Windowed = vaYes then Result.Role:= vrWindowed
    else if MatchText(CONTROL_ROOT, pChain.Names) then Result.Role:= vrGraphic
    else if pChain.Known then Result.Role:= vrNonVisual;
    case Result.Role of
      vrWindowed : Result.Why:= 'a windowed control without a role of its own';
      vrGraphic  : Result.Why:= 'a control without a window and without a role of its own';
      vrNonVisual: Result.Why:= 'no ancestor is a control';
    end;
  end;
  if not pChain.Known then
  begin
    var Gap: string:= if pChain.Missing = '' then 'no index has the class' else Format('no index has its ancestor %s', [pChain.Missing]);
    Result.Why:= if Result.Why = '' then Gap else Result.Why + '; ' + Gap;
  end;
  for var P: TDfmPublished in pChain.PublishedProps do
  begin
    Result.PublishedProps:= Result.PublishedProps + [P.Path];
    if (P.DefaultText <> '') and (IndexOfDefault(Result.Defaults, P.Path) < 0) then
      Result.Defaults:= Result.Defaults + [TPair<string, string>.Create(P.Path, P.DefaultText)];
  end;
end;

{ Two units of one name, or no unit to choose by: only what every candidate says is said. }
function TVisualClassFactsReader.Merged(const pAll: TArray<TVisualClassFacts>): TVisualClassFacts;
begin
  Result:= pAll[0];
  for var I: Integer:= 1 to High(pAll) do
  begin
    var Other: TVisualClassFacts:= pAll[I];
    if Other.Role <> Result.Role then
      Exit(TVisualClassFacts.Opaque(Result.ClsName, Format('%d classes have this name and are not the same kind of control', [Length(pAll)])));
    if Other.Windowed <> Result.Windowed then Result.Windowed:= vaNotKnown;
    Result.TextPaddingKnown:= Result.TextPaddingKnown and Other.TextPaddingKnown and (Result.TextPadding = Other.TextPadding);
    Result.ClientInsetKnown:= Result.ClientInsetKnown and Other.ClientInsetKnown and (Result.ClientInset = Other.ClientInset);
    var Props: TArray<string>:= nil;
    for var P: string in Result.PublishedProps do
      if MatchText(P, Other.PublishedProps) then Props:= Props + [P];
    Result.PublishedProps:= Props;
    var Same: TArray<TPair<string, string>>:= nil;
    for var D: TPair<string, string> in Result.Defaults do
    begin
      var At: Integer:= IndexOfDefault(Other.Defaults, D.Key);
      if (At >= 0) and SameText(Other.Defaults[At].Value, D.Value) then Same:= Same + [D];
    end;
    Result.Defaults:= Same;
  end;
end;

{ The class without an index: one of STANDARD, or only its name. }
function ChainAlone(const pClass: string): TDfmClassChain;
begin
  Result:= Default(TDfmClassChain);
  Result.Names:= [pClass];
  for var Row in STANDARD do
    if SameText(Row.ClsName, pClass) then
    begin
      Result.Names:= Result.Names + Row.Above.Split([',']);
      Result.Known:= True;
      for var Part in Row.Props.Split([','], TStringSplitOptions.ExcludeEmpty) do
      begin
        var Prop:= Default(TDfmPublished);
        Prop.Path:= Part.Substring(0, Part.IndexOf('='));
        Prop.DefaultText:= Part.Substring(Part.IndexOf('=') + 1);
        Result.PublishedProps:= Result.PublishedProps + [Prop];
      end;
      Exit;
    end;
end;

{ Follows a chain that ends at a class no index has, when that is a component of Delphi. }
procedure AddStandardAncestors(var pChain: TDfmClassChain);
begin
  if pChain.Known then Exit;
  var Name: string:= if pChain.Missing <> '' then pChain.Missing else pChain.Names[High(pChain.Names)];
  var Parent: string:= StandardAncestor(Name);
  if Parent = '' then Exit;
  if pChain.Missing <> '' then pChain.Names:= pChain.Names + [Name.Substring(Name.LastIndexOf('.') + 1)];
  while Parent <> '' do
  begin
    pChain.Names:= pChain.Names + [Parent];
    Parent:= StandardAncestor(Parent);
  end;
  pChain.Known  := True;
  pChain.Missing:= '';
end;

function TVisualClassFactsReader.FactsOf(const pClass, pFormPath: string): TVisualClassFacts;
begin
  var Key: string:= LowerCase(pFormPath + '|' + pClass);
  if FFacts.TryGetValue(Key, Result) then Exit;
  var Chains: TArray<TDfmClassChain>:= FChains.ChainsOf(pClass, pFormPath);
  if Chains = nil then
    Chains:= [ChainAlone(pClass)]; { the table may know a class that no index has }
  if FKnowsStandard then
    for var I: Integer:= 0 to High(Chains) do AddStandardAncestors(Chains[I]);
  var All: TArray<TVisualClassFacts>:= nil;
  for var C: TDfmClassChain in Chains do All:= All + [FactsOfChain(pClass, C)];
  Result:= Merged(All);
  FFacts.Add(Key, Result);
end;

end.
