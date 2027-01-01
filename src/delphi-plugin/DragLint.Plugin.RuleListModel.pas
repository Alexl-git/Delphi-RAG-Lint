unit DragLint.Plugin.RuleListModel;
{ OPTIONS311 (2.11): what the Lint rules page shows and changes, without a window: the rules of `rules --json` in groups, the search,
  the changes that are not saved yet, and their way into TLintConfig. The page (LintOptionsFrame) and its list (RuleList) only show it.
  A change is held as the difference to the settings that were read, so Save writes the difference and Cancel drops it. }

interface

uses
  System.Generics.Collections,
  DRagLint.Lint.Config;

type
  /// <summary>Kind of the value of a rule parameter, from "type" of the catalog.</summary>
  TParamKind = (pkInt, pkString, pkStringList, pkBool);

  /// <summary>One parameter of a rule as the catalog names it.</summary>
  TRuleParam = record
    Name        : string;
    Kind        : TParamKind;
    DefaultValue: string;
    /// <summary>The accepted values, separated by commas; empty when any text is accepted.</summary>
    Values      : string;
  end;

  /// <summary>One rule of the catalog (`drag-lint rules --json`).</summary>
  TCatalogRule = record
    Id             : string;
    Category       : string;
    Title          : string;
    DefaultSeverity: string;
    /// <summary>Why the rule is off by default; empty for the most rules.</summary>
    DefaultReason  : string;
    DefaultEnabled : Boolean;
    Fixable        : Boolean;
    Params         : TArray<TRuleParam>;
  end;

  /// <summary>State of the check box of a group: none, some or all of its shown rules are on.</summary>
  TGroupState = (gsOff, gsMixed, gsOn);

  /// <summary>One line of the list. Rule is the index into Rules, or -1 for the line of the group itself.</summary>
  TRuleRow = record
    Group: Integer;
    Rule : Integer;
  end;

  /// <summary>One parameter with its three texts: the default, the one of the settings file, the one on the page.</summary>
  /// <remarks>Rules that name the same setting (param_prefix) share one slot, so they can never show two values.</remarks>
  TParamSlot = record
    Name       : string;
    Kind       : TParamKind;
    /// <summary>Id of the rule for a threshold, which is stored by rule; empty for a setting that is stored by its own name.</summary>
    RuleId     : string;
    DefaultText: string;
    /// <summary>The accepted values, separated by commas; empty when any text is accepted.</summary>
    Values     : string;
    SavedText  : string;
    Text       : string;
  end;

  /// <summary>The rules of the page with their groups, filter and unsaved changes.</summary>
  /// <remarks>A category with more than 60 rules has a second level by subject. A filtered list shows the categories only.
  /// Not thread-safe: used by the window's thread only.</remarks>
  TRuleListModel = class  // dl:ok god-class@7326, high-response@7326 -- one list: search, groups and changes work on the same arrays; without a window, so it is tested as a whole; see god-class
  private type
    TGroup = record
      Id       : string;
      Title    : string;
      { -1: a category; otherwise the big category this subject belongs to }
      Parent   : Integer;
      Subjects : TArray<Integer>;
      Rules    : TArray<Integer>;
      Shown    : TArray<Integer>;
      Best     : Integer;
      Collapsed: Boolean;
      { its state in a filtered list, where every group starts open }
      Folded   : Boolean;
    end;
  private
    FRules    : TArray<TCatalogRule>;
    FIndex    : TDictionary<string, Integer>;
    FGroups   : TArray<TGroup>;
    FOrder    : TArray<Integer>;
    FRows     : TArray<TRuleRow>;
    FSlots    : TArray<TParamSlot>;
    FSlotsOf  : TArray<TArray<Integer>>;
    FIdText   : TArray<string>;
    FTitleText: TArray<string>;
    FOn, FSavedOn, FDefaultOn: TArray<Boolean>;
    FFixOn, FFixSaved        : TArray<Boolean>;
    { the innermost group of each rule }
    FHome     : TArray<Integer>;
    FFiltered : Boolean;
    FShownCount    : Integer;
    FExactCount    : Integer;
    procedure BuildGroups;
    procedure SplitGroup(pGroup: Integer);
    procedure BuildSlots;
    procedure BuildRows;
    procedure AddRules(pGroup: Integer; var pCount: Integer);
    function IsNamed(pGroup: Integer; const pParts: TArray<string>): Boolean;
    function Score(pRule: Integer; const pParts: TArray<string>; const pLetters: string; pTitleToo: Boolean): Integer;
    function GetFolded(pGroup: Integer): Boolean;
    function GetChecked(pRule: Integer): Boolean;
    procedure SetChecked(pRule: Integer; pValue: Boolean);
    function GetAutoFix(pRule: Integer): Boolean;
    procedure SetAutoFix(pRule: Integer; pValue: Boolean);
    function GetSlotText(pSlot: Integer): string;
    procedure SetSlotText(pSlot: Integer; const pText: string);
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Takes the rules of the catalog; every group starts closed.</summary>
    /// <param name="pJSON">Output of `drag-lint rules --json`.</param>
    /// <returns>Number of rules; 0 for a text that is no catalog.</returns>
    function LoadCatalog(const pJSON: string): Integer;
    /// <summary>Shows these settings; filter and open groups stay.</summary>
    /// <param name="pCfg">The settings, a profile already merged in.</param>
    /// <param name="pKeepEdits">True keeps the unsaved changes on top of them.</param>
    procedure ShowConfig(const pCfg: TLintConfig; pKeepEdits: Boolean = False);
    /// <summary>Shows only the rules that fit. Never changes the state of a rule.</summary>
    /// <param name="pSearch">Parts between blanks or asterisks: each must occur, in this order, in the name or the title. The whole name
    /// or id of a group finds its rules, after the hits by name and title. Letters that
    /// stand apart in the name (abc = *a*b*c*) come after these hits; in the title up to four of them count when nothing else fits.</param>
    /// <param name="pOnlyChanged">Only the rules that differ from the default now.</param>
    procedure Filter(const pSearch: string; pOnlyChanged: Boolean);
    /// <summary>Opens or closes a group line; the rows are new after it.</summary>
    procedure Fold(pGroup: Integer; pFold: Boolean);
    /// <summary>Opens or closes every group.</summary>
    procedure FoldAll(pFold: Boolean);
    /// <summary>Is the group closed?</summary>
    property Folded[pGroup: Integer]: Boolean read GetFolded;
    /// <summary>The state of the check box of a group, from its shown rules.</summary>
    function GroupState(pGroup: Integer): TGroupState;
    /// <summary>The text beside a group name: "12 of 40 on", with a filter also how many rules are shown.</summary>
    function GroupText(pGroup: Integer): string;
    /// <summary>Readable name of a group.</summary>
    function GroupName(pGroup: Integer): string;
    /// <summary>Category of a group as the catalog writes it; the group of a subject answers with its name.</summary>
    function GroupId(pGroup: Integer): string;
    /// <summary>The group around a subject of a big group; -1 for a category.</summary>
    function ParentOf(pGroup: Integer): Integer;
    /// <summary>Index of the line of this rule or group. When it is not on show: the closed group that holds it, without a filter only.</summary>
    /// <returns>-1 when there is no such line.</returns>
    function LineOf(const pRow: TRuleRow): Integer;
    /// <summary>Switches the shown rules of a group.</summary>
    procedure SetGroup(pGroup: Integer; pOn: Boolean);
    /// <summary>Switches every shown rule, rules in closed groups included.</summary>
    procedure SetShown(pOn: Boolean);
    /// <summary>Gives every shown rule its default state; parameters and auto-fix stay.</summary>
    procedure DefaultShown;
    /// <summary>Index of a rule id, -1 when the catalog does not have it.</summary>
    function IndexOf(const pId: string): Integer;
    /// <summary>Does the rule differ from the default in its state, its auto-fix or a parameter?</summary>
    function IsChanged(pRule: Integer): Boolean;
    /// <summary>Has this rule an on / off change that is not saved?</summary>
    function HasEdit(const pId: string): Boolean;
    /// <summary>Is there any change that is not saved?</summary>
    function Dirty: Boolean;
    /// <summary>Back to the settings that were read.</summary>
    procedure DropEdits;
    /// <summary>Number of rules that are on.</summary>
    function OnCount: Integer;
    /// <summary>Number of rules that differ from the default.</summary>
    function ChangedCount: Integer;
    /// <summary>Puts the unsaved changes into pCfg, nothing else.</summary>
    /// <returns>A text for each value that is not allowed; pCfg must not be saved then.</returns>
    function ApplyTo(var pCfg: TLintConfig): TArray<string>;
    /// <summary>The project-wide overrides of pCfg that would undo an unsaved change.</summary>
    function OverridesInTheWay(const pCfg: TLintConfig): TArray<string>;
    /// <summary>The parameters of a rule as indices for Slots.</summary>
    function SlotsOf(pRule: Integer): TArray<Integer>;
    /// <summary>Index of the setting with this name that is not stored by rule; -1 when there is none.</summary>
    function SlotNamed(const pName: string): Integer;
    /// <summary>A parameter with its texts.</summary>
    function Slot(pSlot: Integer): TParamSlot;
    /// <summary>The text of a parameter on the page.</summary>
    property SlotText[pSlot: Integer]: string read GetSlotText write SetSlotText;
    /// <summary>Is the rule on?</summary>
    property Checked[pRule: Integer]: Boolean read GetChecked write SetChecked;
    /// <summary>May the auto-fix of the rule run? Always True for a rule without one.</summary>
    property AutoFix[pRule: Integer]: Boolean read GetAutoFix write SetAutoFix;
    /// <summary>The rules in the order of the catalog.</summary>
    property Rules: TArray<TCatalogRule> read FRules;
    /// <summary>The lines of the list now.</summary>
    property Rows: TArray<TRuleRow> read FRows;
    /// <summary>Is a search or "only changed" active?</summary>
    property Filtered: Boolean read FFiltered;
    /// <summary>Number of rules that fit the filter.</summary>
    property ShownCount: Integer read FShownCount;
    /// <summary>Those of them whose parts were found connected.</summary>
    property ExactCount: Integer read FExactCount;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Defaults,
  DragLint.Plugin.RuleSubjects,
  DRagLint.Lint.ConfigWriter;

const
  PARAM_MIN_IDENTIFIER_LEN = 'min_identifier_len';
  PARAM_EXCEPTION_CLASS    = 'exception_class';
  PARAM_CONST_CASE         = 'const_case';
  PARAM_HUNGARIAN_PREFIXES = 'hungarian_prefixes';
  PARAM_SHORT_IDENTIFIERS  = 'short_identifier_check';
  { how well a rule fits the search, the best first }
  SCORE_EXACT      = 0;
  SCORE_NAME_START = 1;
  SCORE_NAME       = 2;
  SCORE_TITLE      = 3;
  SCORE_BOTH       = 4;
  SCORE_GROUP      = 5;
  SCORE_LETTERS    = 6;
  SCORE_NONE       = MaxInt;
  { ten letters in this order are in every third title, four are not }
  TITLE_LETTERS    = 4;
  { a category with more rules has a second level; a subject with fewer goes to the others }
  BIG_GROUP        = 60;
  LEAST_SUBJECT    = 3;

{ ---- search ---- }

{ The parts of a search text: lower case, split at blanks and asterisks. }
function SearchParts(const pSearch: string): TArray<string>;
begin
  Result:= pSearch.ToLower.Split([' ', '*', #9], TStringSplitOptions.ExcludeEmpty);
end;

{ Do the parts occur in pText in this order, without overlap? Both in lower case. }
function PartsInOrder(const pText: string; const pParts: TArray<string>): Boolean;
begin
  var From: Integer:= 1;
  for var Part: string in pParts do
  begin
    From:= Pos(Part, pText, From);
    if From = 0 then Exit(False);
    Inc(From, Length(Part));
  end;
  Result:= True;
end;

{ The letters of pLetters in this order, anything between them. }
function LettersInOrder(const pText, pLetters: string): Boolean;
begin
  var From: Integer:= 1;
  for var Letter: Char in pLetters do
  begin
    From:= Pos(Letter, pText, From);
    if From = 0 then Exit(False);
    Inc(From);
  end;
  Result:= True;
end;

{ ---- texts of the parameters: the place each one has in the settings ---- }

function SplitList(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var Part: string in pText.Split([',']) do
    if Part.Trim <> '' then Result:= Result + [Part.Trim];
end;

function NamingText(const pNaming: TNamingConfig; const pName: string; out pText: string): Boolean;
begin
  Result:= True;
  if SameText(pName, 'class_prefix') then pText:= pNaming.ClassPrefix
  else if SameText(pName, 'exception_prefix') then pText:= pNaming.ExceptionPrefix
  else if SameText(pName, 'interface_prefix') then pText:= pNaming.InterfacePrefix
  else if SameText(pName, 'pointer_prefix') then pText:= pNaming.PointerPrefix
  else if SameText(pName, 'field_prefix') then pText:= pNaming.FieldPrefix
  else if SameText(pName, 'method_case') then pText:= pNaming.MethodCase
  else if SameText(pName, 'local_case') then pText:= pNaming.LocalCase
  else if SameText(pName, 'keyword_case') then pText:= pNaming.KeywordCase
  else if SameText(pName, PARAM_CONST_CASE) then pText:= string.Join(', ', pNaming.ConstCase)
  else if SameText(pName, PARAM_HUNGARIAN_PREFIXES) then pText:= string.Join(', ', pNaming.HungarianPrefixes)
  else if SameText(pName, PARAM_SHORT_IDENTIFIERS) then pText:= if pNaming.ShortIdentifierCheck then 'true' else 'false'
  else if SameText(pName, PARAM_MIN_IDENTIFIER_LEN) then pText:= pNaming.MinIdentifierLen.ToString
  else Result:= False;
end;

function SetNamingText(var pNaming: TNamingConfig; const pName, pText: string): Boolean;
begin
  Result:= True;
  if SameText(pName, 'class_prefix') then pNaming.ClassPrefix:= pText
  else if SameText(pName, 'exception_prefix') then pNaming.ExceptionPrefix:= pText
  else if SameText(pName, 'interface_prefix') then pNaming.InterfacePrefix:= pText
  else if SameText(pName, 'pointer_prefix') then pNaming.PointerPrefix:= pText
  else if SameText(pName, 'field_prefix') then pNaming.FieldPrefix:= pText
  else if SameText(pName, 'method_case') then pNaming.MethodCase:= pText
  else if SameText(pName, 'local_case') then pNaming.LocalCase:= pText
  else if SameText(pName, 'keyword_case') then pNaming.KeywordCase:= pText
  else if SameText(pName, PARAM_CONST_CASE) then pNaming.ConstCase:= SplitList(pText)
  else if SameText(pName, PARAM_HUNGARIAN_PREFIXES) then pNaming.HungarianPrefixes:= SplitList(pText)
  else if SameText(pName, PARAM_SHORT_IDENTIFIERS) then pNaming.ShortIdentifierCheck:= SameText(pText.Trim, 'true')
  else if SameText(pName, PARAM_MIN_IDENTIFIER_LEN) then pNaming.MinIdentifierLen:= StrToIntDef(pText, pNaming.MinIdentifierLen)
  else Result:= False;
end;

{ The text of a parameter in these settings. pRuleId <> '': a threshold, stored under the id of the rule. }
function TextIn(const pCfg: TLintConfig; const pRuleId: string; const pParam: TRuleParam): string;
begin
  if pRuleId <> '' then Exit(pCfg.ThresholdFor(pRuleId, StrToIntDef(pParam.DefaultValue, 0)).ToString);
  if TLintConfigWriter.TryParamText(pCfg, pParam.Name, Result) then
  begin
    { an exception class that is not set shows the default of the catalog; SetParamText does not store that back }
    if (Result = '') and SameText(pParam.Name, PARAM_EXCEPTION_CLASS) then Result:= pParam.DefaultValue;
    Exit;
  end;
  if not NamingText(pCfg.Naming, pParam.Name, Result) then Result:= pParam.DefaultValue;
end;

{ ---- catalog ---- }

function TextOf(const pObj: TJSONObject; const pName: string): string;
begin
  var Value: TJSONValue:= pObj.GetValue(pName);
  Result:= if Value = nil then '' else Value.Value;
end;

function KindOf(const pType: string): TParamKind;
begin
  Result:= if SameText(pType, 'int') then pkInt
    else if SameText(pType, 'bool') then pkBool
    else if SameText(pType, 'stringlist') then pkStringList
    else pkString;
end;

function ParamsOf(const pObj: TJSONObject): TArray<TRuleParam>;
begin
  Result:= nil;
  if pObj.GetValue('params') is not TJSONArray then Exit;
  for var Item: TJSONValue in TJSONArray(pObj.GetValue('params')) do
  begin
    if Item is not TJSONObject then Continue;
    var Param: TRuleParam;
    Param.Name        := TextOf(TJSONObject(Item), 'name');
    Param.Kind        := KindOf(TextOf(TJSONObject(Item), 'type'));
    Param.DefaultValue:= TextOf(TJSONObject(Item), 'default');
    Param.Values      := TextOf(TJSONObject(Item), 'values');
    Result:= Result + [Param];
  end;
end;

function CatalogRules(const pJSON: string): TArray<TCatalogRule>;
begin
  Result:= nil;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pJSON);
  try
    if Root is not TJSONObject then Exit;
    { the cast is needed: GetValue of TJSONValue is generic }
    var List: TJSONValue:= TJSONObject(Root).GetValue('rules');
    if List is not TJSONArray then Exit;
    for var Item: TJSONValue in TJSONArray(List) do
    begin
      if Item is not TJSONObject then Continue;
      var Obj: TJSONObject:= TJSONObject(Item);
      var Rule: TCatalogRule;
      Rule.Id             := TextOf(Obj, 'id');
      Rule.Category       := TextOf(Obj, 'category');
      Rule.Title          := TextOf(Obj, 'title');
      Rule.DefaultSeverity:= TextOf(Obj, 'default_severity');
      Rule.DefaultReason  := TextOf(Obj, 'default_reason');
      Rule.DefaultEnabled := not SameText(TextOf(Obj, 'default_enabled'), 'false');
      Rule.Fixable        := SameText(TextOf(Obj, 'fixable'), 'true');
      Rule.Params         := ParamsOf(Obj);
      if Rule.Id <> '' then Result:= Result + [Rule];
    end;
  finally
    Root.Free;
  end;
end;

{ ---- TRuleListModel ---- }

constructor TRuleListModel.Create;
begin
  inherited Create;
  FIndex:= TDictionary<string, Integer>.Create;
end;

destructor TRuleListModel.Destroy;
begin
  FIndex.Free;
  inherited Destroy;
end;

function TRuleListModel.LoadCatalog(const pJSON: string): Integer;
begin
  FRules:= CatalogRules(pJSON);
  Result:= Length(FRules);
  FIndex.Clear;
  FIdText   := nil;
  FTitleText:= nil;
  for var I: Integer:= 0 to High(FRules) do
  begin
    FIndex.AddOrSetValue(FRules[I].Id.ToLower, I);
    FIdText   := FIdText + [FRules[I].Id.ToLower];
    FTitleText:= FTitleText + [FRules[I].Title.ToLower];
  end;
  BuildGroups;
  BuildSlots;
  ShowConfig(TLintConfig.Load('', ''));
  FDefaultOn:= Copy(FSavedOn);
  for var S: Integer:= 0 to High(FSlots) do FSlots[S].DefaultText:= FSlots[S].SavedText;
  Filter('', False);
end;

procedure TRuleListModel.BuildGroups;
begin
  FGroups:= nil;
  var Known: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var I: Integer:= 0 to High(FRules) do
    begin
      var G: Integer;
      if not Known.TryGetValue(FRules[I].Category, G) then
      begin
        var Group: TGroup:= Default(TGroup);
        Group.Id       := FRules[I].Category;
        Group.Title    := CategoryTitle(Group.Id);
        Group.Parent   := -1;
        Group.Collapsed:= True;
        G:= Length(FGroups);
        FGroups:= FGroups + [Group];
        Known.Add(Group.Id, G);
      end;
      FGroups[G].Rules:= FGroups[G].Rules + [I];
    end;
  finally
    Known.Free;
  end;
  TArray.Sort<TGroup>(FGroups, TComparer<TGroup>.Construct(
    function(const pLeft, pRight: TGroup): Integer
    begin
      Result:= CompareText(pLeft.Title, pRight.Title);
    end));
  SetLength(FHome, Length(FRules));
  for var G: Integer:= High(FGroups) downto 0 do
  begin
    for var I: Integer in FGroups[G].Rules do FHome[I]:= G;
    if Length(FGroups[G].Rules) > BIG_GROUP then SplitGroup(G);
  end;
end;

{ The subjects follow the categories in FGroups, so the index of a category never changes. }
procedure TRuleListModel.SplitGroup(pGroup: Integer);

  procedure Add(const pSubject: string; const pRules: TArray<Integer>);
  begin
    var Group: TGroup:= Default(TGroup);
    Group.Id       := pSubject;
    Group.Title    := pSubject;
    Group.Parent   := pGroup;
    Group.Rules    := pRules;
    Group.Collapsed:= True;
    for var I: Integer in pRules do FHome[I]:= Length(FGroups);
    FGroups[pGroup].Subjects:= FGroups[pGroup].Subjects + [Length(FGroups)];
    FGroups:= FGroups + [Group];
  end;

begin
  var Subjects: TDictionary<string, TArray<Integer>>:= TDictionary<string, TArray<Integer>>.Create;
  try
    for var I: Integer in FGroups[pGroup].Rules do
    begin
      var Name: string:= SubjectOf(FRules[I].Id);
      var Found: TArray<Integer>;
      if not Subjects.TryGetValue(Name, Found) then Found:= nil;
      Subjects.AddOrSetValue(Name, Found + [I]);
    end;
    var Names: TArray<string>:= Subjects.Keys.ToArray;
    TArray.Sort<string>(Names);
    var Others: TArray<Integer>:= nil;
    for var Name: string in Names do
      if (Name = OTHER_SUBJECT) or (Length(Subjects[Name]) < LEAST_SUBJECT) then Others:= Others + Subjects[Name]
      else Add(Name, Subjects[Name]);
    if Others <> nil then Add(OTHER_SUBJECT, Others);
  finally
    Subjects.Free;
  end;
end;
procedure TRuleListModel.BuildSlots;
begin
  FSlots  := nil;
  FSlotsOf:= nil;
  SetLength(FSlotsOf, Length(FRules));
  for var I: Integer:= 0 to High(FRules) do
    for var Param: TRuleParam in FRules[I].Params do
    begin
      var Slot: TParamSlot:= Default(TParamSlot);
      Slot.Name  := Param.Name;
      Slot.Kind  := Param.Kind;
      Slot.Values:= Param.Values;
      Slot.RuleId:= if (Param.Kind = pkInt) and not SameText(Param.Name, PARAM_MIN_IDENTIFIER_LEN) then FRules[I].Id else '';
      var At: Integer:= if Slot.RuleId = '' then SlotNamed(Param.Name) else -1;
      if At < 0 then
      begin
        At:= Length(FSlots);
        FSlots:= FSlots + [Slot];
      end;
      FSlotsOf[I]:= FSlotsOf[I] + [At];
    end;
end;

procedure TRuleListModel.ShowConfig(const pCfg: TLintConfig; pKeepEdits: Boolean);
begin
  var WasOn: TArray<Boolean>:= Copy(FSavedOn);
  var WasFix: TArray<Boolean>:= Copy(FFixSaved);
  var WasSlots: TArray<TParamSlot>:= Copy(FSlots);
  var MineOn: TArray<Boolean>:= FOn;
  var MineFix: TArray<Boolean>:= FFixOn;
  SetLength(FSavedOn, Length(FRules));
  SetLength(FFixSaved, Length(FRules));
  for var I: Integer:= 0 to High(FRules) do
  begin
    FSavedOn[I] := pCfg.ShouldKeep(FRules[I].Id, not FRules[I].DefaultEnabled);
    FFixSaved[I]:= not FRules[I].Fixable or not pCfg.IsAutoFixOff(FRules[I].Id);
    for var P: Integer:= 0 to High(FSlotsOf[I]) do
      FSlots[FSlotsOf[I][P]].SavedText:= TextIn(pCfg, FSlots[FSlotsOf[I][P]].RuleId, FRules[I].Params[P]);
  end;
  DropEdits;
  if not pKeepEdits then Exit;
  for var I: Integer:= 0 to High(FRules) do
  begin
    if MineOn[I] <> WasOn[I] then FOn[I]:= MineOn[I];
    if MineFix[I] <> WasFix[I] then FFixOn[I]:= MineFix[I];
  end;
  for var S: Integer:= 0 to High(FSlots) do
    if WasSlots[S].Text <> WasSlots[S].SavedText then FSlots[S].Text:= WasSlots[S].Text;
end;

procedure TRuleListModel.DropEdits;
begin
  FOn   := Copy(FSavedOn);
  FFixOn:= Copy(FFixSaved);
  for var S: Integer:= 0 to High(FSlots) do FSlots[S].Text:= FSlots[S].SavedText;
end;

function TRuleListModel.Score(pRule: Integer; const pParts: TArray<string>; const pLetters: string; pTitleToo: Boolean): Integer;
begin
  var Id: string:= FIdText[pRule];
  if PartsInOrder(Id, pParts) then
    Exit(if Id = string.Join('-', pParts) then SCORE_EXACT else if Id.StartsWith(pParts[0]) then SCORE_NAME_START else SCORE_NAME);
  if PartsInOrder(FTitleText[pRule], pParts) then Exit(SCORE_TITLE);
  var Both: string:= Id + ' ' + FTitleText[pRule];
  if PartsInOrder(Both, pParts) then Exit(SCORE_BOTH);
  Result:= if LettersInOrder(if pTitleToo then Both else Id, pLetters) then SCORE_LETTERS else SCORE_NONE;
end;

{ Are the parts the whole name or the whole id of the group? }
function TRuleListModel.IsNamed(pGroup: Integer; const pParts: TArray<string>): Boolean;
begin
  Result:= SameText(FGroups[pGroup].Id, string.Join('-', pParts)) or SameText(FGroups[pGroup].Title, string.Join(' ', pParts));
end;

procedure TRuleListModel.Filter(const pSearch: string; pOnlyChanged: Boolean);
begin
  var Parts: TArray<string>:= SearchParts(pSearch);
  var Letters: string:= string.Join('', Parts);
  var Scores: TArray<Integer>;
  SetLength(Scores, Length(FRules));
  FFiltered:= (Parts <> nil) or pOnlyChanged;
  var Named: TArray<Boolean>:= nil;
  for var G: Integer:= 0 to High(FGroups) do
    Named:= Named + [IsNamed(G, Parts) or (FGroups[G].Parent >= 0) and Named[FGroups[G].Parent]];
  { letters apart in a title fit nearly every rule: only when nothing else fits, and only a few of them }
  for var TitleToo: Boolean:= False to True do
  begin
    FShownCount:= 0;
    FExactCount:= 0;
    for var I: Integer:= 0 to High(FRules) do
    begin
      Scores[I]:= if pOnlyChanged and not IsChanged(I) then SCORE_NONE
        else if Parts = nil then SCORE_EXACT
        else Score(I, Parts, Letters, TitleToo);
      if (Scores[I] >= SCORE_LETTERS) and Named[FHome[I]] and (not pOnlyChanged or IsChanged(I)) then Scores[I]:= SCORE_GROUP;
      if Scores[I] = SCORE_NONE then Continue;
      Inc(FShownCount);
      if Scores[I] < SCORE_LETTERS then Inc(FExactCount);
    end;
    if (FShownCount > 0) or (Letters.Length > TITLE_LETTERS) then Break;
  end;

  var ByScore: IComparer<Integer>:= TComparer<Integer>.Construct(
    function(const pLeft, pRight: Integer): Integer
    begin
      Result:= Scores[pLeft] - Scores[pRight];
      if Result = 0 then Result:= CompareText(FRules[pLeft].Id, FRules[pRight].Id);
    end);
  FOrder:= nil;
  for var G: Integer:= 0 to High(FGroups) do
  begin
    FGroups[G].Folded:= False;
    FGroups[G].Shown := nil;
    for var I: Integer in FGroups[G].Rules do
      if Scores[I] <> SCORE_NONE then FGroups[G].Shown:= FGroups[G].Shown + [I];
    if FGroups[G].Shown = nil then Continue;
    TArray.Sort<Integer>(FGroups[G].Shown, ByScore);
    FGroups[G].Best:= Scores[FGroups[G].Shown[0]];
    if FGroups[G].Parent < 0 then FOrder:= FOrder + [G];
  end;
  TArray.Sort<Integer>(FOrder, TComparer<Integer>.Construct(
    function(const pLeft, pRight: Integer): Integer
    begin
      Result:= FGroups[pLeft].Best - FGroups[pRight].Best;
      if Result = 0 then Result:= pLeft - pRight;
    end));
  BuildRows;
end;

function TRuleListModel.GetFolded(pGroup: Integer): Boolean;
begin
  Result:= if FFiltered then FGroups[pGroup].Folded else FGroups[pGroup].Collapsed;
end;

{ The line of a group and, when it is open, the lines in it. }
procedure TRuleListModel.AddRules(pGroup: Integer; var pCount: Integer);
begin
  FRows[pCount].Group:= pGroup;
  FRows[pCount].Rule := -1;
  Inc(pCount);
  if GetFolded(pGroup) then Exit;
  if (FGroups[pGroup].Subjects <> nil) and not FFiltered then
  begin
    for var Subject: Integer in FGroups[pGroup].Subjects do AddRules(Subject, pCount);
    Exit;
  end;
  for var I: Integer in FGroups[pGroup].Shown do
  begin
    FRows[pCount].Group:= pGroup;
    FRows[pCount].Rule := I;
    Inc(pCount);
  end;
end;

procedure TRuleListModel.BuildRows;
begin
  SetLength(FRows, Length(FGroups) + FShownCount);
  var Count: Integer:= 0;
  for var G: Integer in FOrder do AddRules(G, Count);
  SetLength(FRows, Count);
end;

procedure TRuleListModel.Fold(pGroup: Integer; pFold: Boolean);
begin
  if FFiltered then FGroups[pGroup].Folded:= pFold else FGroups[pGroup].Collapsed:= pFold;
  BuildRows;
end;

procedure TRuleListModel.FoldAll(pFold: Boolean);
begin
  for var G: Integer:= 0 to High(FGroups) do
    if FFiltered then FGroups[G].Folded:= pFold else FGroups[G].Collapsed:= pFold;
  BuildRows;
end;

function TRuleListModel.GroupState(pGroup: Integer): TGroupState;
begin
  var Count: Integer:= 0;
  for var I: Integer in FGroups[pGroup].Shown do
    if FOn[I] then Inc(Count);
  Result:= if Count = 0 then gsOff else if Count = Length(FGroups[pGroup].Shown) then gsOn else gsMixed;
end;

function TRuleListModel.GroupText(pGroup: Integer): string;
begin
  var Count: Integer:= 0;
  for var I: Integer in FGroups[pGroup].Rules do
    if FOn[I] then Inc(Count);
  Result:= Format('%d of %d on', [Count, Length(FGroups[pGroup].Rules)]);
  if FFiltered then Result:= Format('%d shown, %s', [Length(FGroups[pGroup].Shown), Result]);
end;

function TRuleListModel.GroupName(pGroup: Integer): string;
begin
  Result:= FGroups[pGroup].Title;
end;

function TRuleListModel.GroupId(pGroup: Integer): string;
begin
  Result:= FGroups[pGroup].Id;
end;

function TRuleListModel.ParentOf(pGroup: Integer): Integer;
begin
  Result:= FGroups[pGroup].Parent;
end;

function TRuleListModel.LineOf(const pRow: TRuleRow): Integer;
begin
  for var I: Integer:= 0 to High(FRows) do
    if (FRows[I].Rule = pRow.Rule) and ((pRow.Rule >= 0) or (FRows[I].Group = pRow.Group)) then Exit(I);
  Result:= -1;
  if FFiltered or (pRow.Group < 0) then Exit;
  var G: Integer:= if pRow.Rule >= 0 then FHome[pRow.Rule] else FGroups[pRow.Group].Parent;
  while (G >= 0) and (Result < 0) do
  begin
    for var I: Integer:= 0 to High(FRows) do
      if (FRows[I].Rule < 0) and (FRows[I].Group = G) then Exit(I);
    G:= FGroups[G].Parent;
  end;
end;

procedure TRuleListModel.SetGroup(pGroup: Integer; pOn: Boolean);
begin
  for var I: Integer in FGroups[pGroup].Shown do FOn[I]:= pOn;
end;

procedure TRuleListModel.SetShown(pOn: Boolean);
begin
  for var G: Integer in FOrder do SetGroup(G, pOn);
end;

procedure TRuleListModel.DefaultShown;
begin
  for var G: Integer in FOrder do
    for var I: Integer in FGroups[G].Shown do FOn[I]:= FDefaultOn[I];
end;

function TRuleListModel.IndexOf(const pId: string): Integer;
begin
  if not FIndex.TryGetValue(pId.ToLower, Result) then Result:= -1;
end;

function TRuleListModel.IsChanged(pRule: Integer): Boolean;
begin
  Result:= (FOn[pRule] <> FDefaultOn[pRule]) or not FFixOn[pRule];
  for var S: Integer in FSlotsOf[pRule] do Result:= Result or (FSlots[S].Text <> FSlots[S].DefaultText);
end;

function TRuleListModel.HasEdit(const pId: string): Boolean;
begin
  var I: Integer:= IndexOf(pId);
  Result:= (I >= 0) and (FOn[I] <> FSavedOn[I]);
end;

function TRuleListModel.Dirty: Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to High(FRules) do Result:= Result or (FOn[I] <> FSavedOn[I]) or (FFixOn[I] <> FFixSaved[I]);
  for var Slot: TParamSlot in FSlots do Result:= Result or (Slot.Text <> Slot.SavedText);
end;

function TRuleListModel.OnCount: Integer;
begin
  Result:= 0;
  for var State: Boolean in FOn do
    if State then Inc(Result);
end;

function TRuleListModel.ChangedCount: Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(FRules) do
    if IsChanged(I) then Inc(Result);
end;

function TRuleListModel.ApplyTo(var pCfg: TLintConfig): TArray<string>;
begin
  Result:= nil;
  var FixOff: TArray<string>:= pCfg.AutoFixOffIds;
  for var I: Integer:= 0 to High(FRules) do
  begin
    var Id: string:= FRules[I].Id;
    if FOn[I] <> FSavedOn[I] then
      if FRules[I].DefaultEnabled then TLintConfigWriter.SetRuleDisabled(pCfg, Id, not FOn[I])
      else TLintConfigWriter.SetRuleEnabled(pCfg, Id, FOn[I]);
    if FFixOn[I] = FFixSaved[I] then Continue;
    if FFixOn[I] then
    begin
      for var F: Integer:= High(FixOff) downto 0 do
        if SameText(FixOff[F], Id) then Delete(FixOff, F, 1);
    end
    else FixOff:= FixOff + [Id];
  end;
  pCfg.SetAutoFixOff(FixOff);
  for var Slot: TParamSlot in FSlots do
  begin
    if Slot.Text = Slot.SavedText then Continue;
    var Number: Integer:= 0;
    var Problem: string:= if Slot.RuleId = '' then TLintConfigWriter.ParamTextError(Slot.Name, Slot.Text)
      else if TryStrToInt(Slot.Text.Trim, Number) then ''
      else Format('%s: "%s" is not a whole number; nothing was saved.', [Slot.RuleId, Slot.Text]);
    if Problem <> '' then Result:= Result + [Problem]
    else if Slot.RuleId <> '' then
      TLintConfigWriter.SetThreshold(pCfg, Slot.RuleId, Number)
    else if not SetNamingText(pCfg.Naming, Slot.Name, Slot.Text) then
      TLintConfigWriter.SetParamText(pCfg, Slot.Name, Slot.Text);
  end;
end;

function TRuleListModel.OverridesInTheWay(const pCfg: TLintConfig): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(FRules) do
  begin
    var Found: TRuleOverride;
    if (FOn[I] <> FSavedOn[I]) and pCfg.FindRuleOverride(FRules[I].Id, Found) and Found.HasEnabled and (Found.Enabled <> FOn[I]) then
      Result:= Result + [FRules[I].Id];
  end;
end;

function TRuleListModel.SlotsOf(pRule: Integer): TArray<Integer>;
begin
  Result:= FSlotsOf[pRule];
end;

function TRuleListModel.SlotNamed(const pName: string): Integer;
begin
  for var S: Integer:= 0 to High(FSlots) do
    if (FSlots[S].RuleId = '') and SameText(FSlots[S].Name, pName) then Exit(S);
  Result:= -1;
end;

function TRuleListModel.Slot(pSlot: Integer): TParamSlot;
begin
  Result:= FSlots[pSlot];
end;

function TRuleListModel.GetSlotText(pSlot: Integer): string;
begin
  Result:= FSlots[pSlot].Text;
end;

procedure TRuleListModel.SetSlotText(pSlot: Integer; const pText: string);
begin
  FSlots[pSlot].Text:= pText;
end;

function TRuleListModel.GetChecked(pRule: Integer): Boolean;
begin
  Result:= FOn[pRule];
end;

procedure TRuleListModel.SetChecked(pRule: Integer; pValue: Boolean);
begin
  FOn[pRule]:= pValue;
end;

function TRuleListModel.GetAutoFix(pRule: Integer): Boolean;
begin
  Result:= FFixOn[pRule];
end;

procedure TRuleListModel.SetAutoFix(pRule: Integer; pValue: Boolean);
begin
  FFixOn[pRule]:= pValue or not FRules[pRule].Fixable;
end;

end.
