unit DRagLint.Refactor.RemoveContainerCode;

{ drag-lint 2.14: what the code says about a container that is to leave its form. The controls inside it get another parent, so three things in the
  code matter: a use of the container itself, a use of the place, the parent or the order of a control inside it, and code that goes through the
  controls of a form without naming them. The text of the units is read from the disk, not from the index: comments and strings are set apart, every
  branch of a conditional counts. When in doubt the answer is an obstacle. Nothing is written. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.V270.Support;

type
  /// <summary>A reason not to take the container away, with its place.</summary>
  TContainerObstacle = record
    /// <summary>The form file or the source file.</summary>
    Path: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>One sentence without a full stop.</summary>
    Text: string;
    /// <summary>An obstacle.</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pLine">1-based line.</param>
    /// <param name="pText">The sentence.</param>
    /// <returns>The record.</returns>
    class function Make(const pPath: string; pLine: Integer; const pText: string): TContainerObstacle; static;
  end;

  /// <summary>The names of the form that the code can use.</summary>
  TContainerNames = record
    /// <summary>The unit of the form, full path.</summary>
    UnitPath: string;
    /// <summary>The class of the form and the name of its object.</summary>
    FormClass, FormName: string;
    /// <summary>The container and its class.</summary>
    Container, ContainerClass: string;
    /// <summary>The controls directly inside the container.</summary>
    Children: TArray<string>;
    /// <summary>All components of the form file.</summary>
    Components: TArray<string>;
    /// <summary>The object the container stands in; '' = the form.</summary>
    Around: string;
    /// <summary>Does the container keep its colour when the one around it changes?</summary>
    OwnColour: Boolean;
  end;

  /// <summary>One word, number or sign of a unit; comments and strings are not there.</summary>
  TCodeWord = record
    /// <summary>In lower case; `:=`, `&lt;&gt;` are one word.</summary>
    Text: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
  end;

  /// <summary>The words of one source file.</summary>
  TCodeText = class
  strict private
    FPath: string;
    FSource: TSourceText;
    FWords: TArray<TCodeWord>;
    { where each word stands first, and for each place the next one of the same word: a large unit is asked for a name again and again }
    FFirst: TDictionary<string, Integer>;
    FNext: TArray<Integer>;
    procedure ReadWords;
    function GetWord(pAt: Integer): string;
  public
    /// <summary>Reads the file.</summary>
    /// <param name="pPath">A .pas, .dpr or include file.</param>
    constructor Create(const pPath: string);
    /// <summary>Frees the text.</summary>
    destructor Destroy; override;
    /// <summary>Is there this word outside comments and strings?</summary>
    /// <param name="pWord">In lower case.</param>
    /// <returns>True when it is there.</returns>
    function Has(const pWord: string): Boolean;
    function PlacesOf(const pWord: string): TArray<Integer>;
    /// <summary>Is the name at this place a declaration, `Name: Type` or `Name, Other: Type`?</summary>
    /// <param name="pAt">0-based number of the word.</param>
    /// <returns>True for a field, a variable or a parameter.</returns>
    function IsDeclared(pAt: Integer): Boolean;
    /// <summary>The types under which a name is declared in this file.</summary>
    /// <param name="pName">In lower case.</param>
    /// <returns>The first word of each type, in lower case.</returns>
    function TypesOf(const pName: string): TArray<string>;
    /// <summary>The source file.</summary>
    property Path: string read FPath;
    /// <summary>The text with its strings.</summary>
    property Source: TSourceText read FSource;
    /// <summary>The words in their order.</summary>
    property Words: TArray<TCodeWord> read FWords;
    /// <summary>A word by its number; '' outside the file.</summary>
    /// <param name="pAt">0-based number.</param>
    property Word[pAt: Integer]: string read GetWord; default;
  end;

  /// <summary>Asks the code of a project about a container. Each file is read once.</summary>
  TContainerCode = class
  strict private
    FTexts: TObjectDictionary<string, TCodeText>;
    FUnits, FIncludes, FFolders: TArray<string>;
    FNames: TContainerNames;
    FChildren, FComponents: TDictionary<string, Boolean>;
    FFound: TList<TContainerObstacle>;
    function TextOf(const pPath: string): TCodeText;
    function FindInclude(const pFrom, pName: string): string;
    procedure Add(const pText: TCodeText; pAt: Integer; const pSentence: string);
    procedure ReadIncludes(const pText: TCodeText; pDepth: Integer);
    procedure ReadStrings(const pText: TCodeText);
    function PlacesToRead(const pText: TCodeText): TArray<Integer>;
    procedure ReadOwn(const pText: TCodeText; pIsUnit: Boolean);
    procedure ReadOther(const pText: TCodeText);
    procedure LookAtChild(const pText: TCodeText; pAt: Integer);
    procedure LookAtPlace(const pText: TCodeText; pAt: Integer);
    procedure LookAtSelf(const pText: TCodeText; pAt: Integer);
    procedure LookAtLook(const pText: TCodeText; pAt: Integer);
    procedure LookAtWalk(const pText: TCodeText; pAt: Integer);
    function WhatIsPlaced(const pText: TCodeText; pAt: Integer): string;
    procedure Take(const pNames: TContainerNames);
    procedure LookAtDocked(const pText: TCodeText; const pName: string; pIsOwn: Boolean);
    function UsersOf(const pNames: TContainerNames): TArray<TCodeText>;
  public
    /// <summary>Prepares the questions; no file is read yet.</summary>
    /// <param name="pUnits">The .pas and .dpr files of the project.</param>
    /// <param name="pIncludes">Its include files.</param>
    constructor Create(const pUnits, pIncludes: TArray<string>);
    /// <summary>Frees the texts.</summary>
    destructor Destroy; override;
    /// <summary>The obstacles in the unit of the form and in the files it includes.</summary>
    /// <param name="pNames">The names of the form.</param>
    /// <returns>In the order of the lines; nil = none.</returns>
    function InOwnUnit(const pNames: TContainerNames): TArray<TContainerObstacle>;
    /// <summary>The obstacles in the units that use the unit of the form.</summary>
    /// <param name="pNames">The names of the form.</param>
    /// <returns>By file; nil = none.</returns>
    function InOtherUnits(const pNames: TContainerNames): TArray<TContainerObstacle>;
    /// <summary>The places where the program can move, hide or resize a control that shares its room with others by Align.</summary>
    /// <param name="pNames">The names of the form.</param>
    /// <param name="pDocked">These controls.</param>
    /// <returns>In the unit of the form and in the units that use it; nil = none.</returns>
    function WhereDockedMove(const pNames: TContainerNames; const pDocked: TArray<string>): TArray<TContainerObstacle>;
  end;

const
  /// <summary>The members of a control that say where it stands, in lower case. In a form file the first ones are also names of stored properties.</summary>
  CONTAINER_PLACE_MEMBERS: array[0..5] of string = ('left', 'top', 'align', 'anchors', 'setbounds', 'boundsrect');

implementation

uses
  System.Character,
  System.IOUtils,
  System.RegularExpressions,
  System.Math,
  System.StrUtils,
  DRagLint.Core.NameRegEx;

const
  WORD_SELF = 'self';
  WORD_WITH = 'with';
  WORD_PARENT = 'parent';
  WORD_SELECT = 'selectnext';
  WORD_PAINT = 'paint';
  WORD_ONPAINT = 'onpaint';
  WORD_COLOUR = 'color';
  WORD_CANVAS = 'canvas';
  { of the canvas of the form: these draw nothing }
  MEASURES: array[0..5] of string = ('textwidth', 'textheight', 'textextent', 'font', 'pen', 'brush');
  WORD_ASSIGN = ':=';
  MAX_INCLUDES = 20; { a file that includes itself would never end }
  { of a control inside the container: another parent gives them another meaning }
  CHILD_MEMBERS: array[0..23] of string = ('left', 'top', 'align', 'anchors', 'setbounds', 'boundsrect', 'parent', 'margins', 'alignwithmargins', 'taborder',
    'bringtofront', 'sendtoback', 'clienttoparent', 'parenttoclient', 'parentfont', 'parentcolor', 'parentbackground', 'parentshowhint', 'parentbidimode',
    'parentdoublebuffered', 'manualdock', 'dock', 'getparentcomponent', 'hasparent');
  { of a docked control: the ones beside it move }
  DOCK_MEMBERS: array[0..18] of string = ('left', 'top', 'width', 'height', 'clientwidth', 'clientheight', 'visible', 'hide', 'show', 'align', 'anchors', 'autosize',
    'constraints', 'setbounds', 'boundsrect', 'margins', 'alignwithmargins', 'wordwrap', 'free');
  { each of them looks for controls without a name, or asks for their order }
  WALKERS: array[0..23] of string = ('controlcount', 'componentcount', 'findcomponent', 'findchildcontrol', 'getchildren', 'controlatpos', 'windowfrompoint',
    'childwindowfrompoint', 'findvclwindow', 'finddragtarget', 'findcontrol', 'findnextcontrol', 'selectfirst', 'gettaborderlist', 'gettabcontrollist',
    'taborder', 'broadcast', 'notifycontrols', 'flipchildren', 'aligncontrols', 'containscontrol', 'insertcontrol', 'removecontrol', 'enumchildwindows');
  SCALERS: array[0..3] of string = ('scaleby', 'scalecontrols', 'changescale', 'scaleforppi');
  LISTS: array[0..1] of string = ('controls', 'components');
  { a variable of these is no control of the container; one of any other type can be }
  NO_CHILD: array[0..11] of string = ('trect', 'trectf', 'tgridrect', 'tsmallrect', 'tpoint', 'tcxrect', 'tform', 'tcustomform', 'tframe', 'tmonitor', 'tscreen', 'tbitmap');

class function TContainerObstacle.Make(const pPath: string; pLine: Integer; const pText: string): TContainerObstacle;
begin
  Result.Path:= pPath;
  Result.Line:= pLine;
  Result.Text:= pText;
end;

{ ---------- the words of a file ---------- }

constructor TCodeText.Create(const pPath: string);
begin
  inherited Create;
  FPath:= pPath;
  FFirst:= TDictionary<string, Integer>.Create;
  FSource:= TSourceText.Create(pPath);
  if FSource.Readable then
    ReadWords;
end;

destructor TCodeText.Destroy;
begin
  FSource.Free;
  FFirst.Free;
  inherited;
end;

function IsPartOfName(pChar: Char): Boolean;
begin
  Result:= (pChar = '_') or pChar.IsLetterOrDigit;
end;

procedure TCodeText.ReadWords;
begin
  var Found:= TList<TCodeWord>.Create;
  try
    var Code:= FSource.CodeOf(1, MaxInt).ToLower;
    var Item: TCodeWord;
    Item.Line:= 1;
    var I:= 1;
    while I <= Code.Length do
    begin
      var From:= I;
      if Code[I] = #10 then
        Inc(Item.Line);
      if IsPartOfName(Code[I]) then
        while (I <= Code.Length) and IsPartOfName(Code[I]) do
          Inc(I)
      else
      begin
        var IsPair: Boolean:= (I < Code.Length) and MatchStr(Copy(Code, I, 2), [WORD_ASSIGN, '<>', '..']);
        Inc(I, if IsPair then 2 else 1);
      end;
      Item.Text:= Copy(Code, From, I - From);
      if Item.Text.Trim <> '' then
        Found.Add(Item);
    end;
    FWords:= Found.ToArray;
    SetLength(FNext, Length(FWords));
    for I:= High(FWords) downto 0 do
    begin
      var Later: Integer;
      FNext[I]:= if FFirst.TryGetValue(FWords[I].Text, Later) then Later else -1;
      FFirst.AddOrSetValue(FWords[I].Text, I);
    end;
  finally
    Found.Free;
  end;
end;

function TCodeText.GetWord(pAt: Integer): string;
begin
  Result:= if InRange(pAt, 0, High(FWords)) then FWords[pAt].Text else '';
end;

function TCodeText.Has(const pWord: string): Boolean;
begin
  Result:= FFirst.ContainsKey(pWord);
end;

{ Its numbers, from the first to the last. }
function TCodeText.PlacesOf(const pWord: string): TArray<Integer>;
begin
  Result:= nil;
  var At: Integer;
  if not FFirst.TryGetValue(pWord, At) then
    Exit;
  while At >= 0 do
  begin
    Result:= Result + [At];
    At:= FNext[At];
  end;
end;

function ListOf(const pNames: array of string): TArray<string>;
begin
  Result:= nil;
  for var Name in pNames do
    Result:= Result + [Name];
end;

{ The number of the first word of the type; -1 = no declaration. }
function TypeAt(const pText: TCodeText; pAt: Integer): Integer;
begin
  while pText[pAt + 1] = ',' do
    Inc(pAt, 2);
  Result:= if pText[pAt + 1] = ':' then pAt + 2 else -1;
end;

function TCodeText.IsDeclared(pAt: Integer): Boolean;
begin
  Result:= (GetWord(pAt - 1) <> '.') and (TypeAt(Self, pAt) >= 0);
end;

function TCodeText.TypesOf(const pName: string): TArray<string>;
begin
  Result:= nil;
  for var I in PlacesOf(pName) do
    if IsDeclared(I) then
    begin
      var At:= TypeAt(Self, I);
      while GetWord(At + 1) = '.' do { System.Types.TRect }
        Inc(At, 2);
      Result:= Result + [GetWord(At)];
    end;
end;

{ ---------- the project ---------- }

constructor TContainerCode.Create(const pUnits, pIncludes: TArray<string>);
begin
  inherited Create;
  FUnits:= pUnits;
  FIncludes:= pIncludes;
  for var Path in pUnits do
    if not MatchText(ExtractFileDir(Path), FFolders) then
      FFolders:= FFolders + [ExtractFileDir(Path)];
  FTexts:= TObjectDictionary<string, TCodeText>.Create([doOwnsValues]);
  FChildren:= TDictionary<string, Boolean>.Create;
  FComponents:= TDictionary<string, Boolean>.Create;
  FFound:= TList<TContainerObstacle>.Create;
end;

destructor TContainerCode.Destroy;
begin
  FFound.Free;
  FComponents.Free;
  FChildren.Free;
  FTexts.Free;
  inherited;
end;

function TContainerCode.TextOf(const pPath: string): TCodeText;
begin
  if FTexts.TryGetValue(LowerCase(pPath), Result) then
    Exit;
  Result:= TCodeText.Create(pPath);
  FTexts.Add(LowerCase(pPath), Result);
end;

procedure TContainerCode.Take(const pNames: TContainerNames);
begin
  FNames:= pNames;
  FNames.Container:= LowerCase(pNames.Container);
  FNames.ContainerClass:= LowerCase(pNames.ContainerClass);
  FNames.FormClass:= LowerCase(pNames.FormClass);
  FNames.FormName:= LowerCase(pNames.FormName);
  FNames.Around:= LowerCase(pNames.Around);
  FChildren.Clear;
  FComponents.Clear;
  FFound.Clear;
  for var Name in pNames.Children do
    FChildren.AddOrSetValue(LowerCase(Name), True);
  for var Name in pNames.Components do
    FComponents.AddOrSetValue(LowerCase(Name), True);
end;

procedure TContainerCode.Add(const pText: TCodeText; pAt: Integer; const pSentence: string);
begin
  FFound.Add(TContainerObstacle.Make(pText.Path, pText.Words[pAt].Line, pSentence));
end;

{ '' = not found, or more than one that could be meant. }
function TContainerCode.FindInclude(const pFrom, pName: string): string;
begin
  Result:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(pFrom), pName));
  if TFile.Exists(Result) then
    Exit;
  { the compiler looks in the search path of the project too, and its folders are mostly folders with units }
  Result:= '';
  var Places: TArray<string>:= nil;
  for var Path in FIncludes do
    if SameText(ExtractFileName(Path), ExtractFileName(pName)) then
      Places:= Places + [Path];
  for var Folder in FFolders do
    Places:= Places + [TPath.Combine(Folder, ExtractFileName(pName))];
  for var Path in Places do
    if not SameText(Path, Result) and TFile.Exists(Path) then
    begin
      if Result <> '' then
        Exit('');
      Result:= Path;
    end;
end;

procedure TContainerCode.ReadIncludes(const pText: TCodeText; pDepth: Integer);
begin
  for var Hit in TRegEx.Matches(pText.Source.RawOf(1, MaxInt), '(?:\{|\(\*)\$(?:I|INCLUDE)\s+([^}*\r\n]+)', [roIgnoreCase]) do
  begin
    var Name:= Hit.Groups[1].Value.Trim.Trim(['''', '"']);
    var Line:= 1 + pText.Source.RawOf(1, MaxInt).Substring(0, Hit.Index - 1).CountChar(#10);
    if ExtractFileExt(Name) = '' then
      Name:= Name + '.pas'; { what the compiler looks for }
    var Path:= if pDepth >= MAX_INCLUDES then '' else FindInclude(pText.Path, Name);
    if (Path = '') or not TextOf(Path).Source.Readable then
    begin
      FFound.Add(TContainerObstacle.Make(pText.Path, Line, Format('the include file %s was not found, so its code is not known', [Name])));
      Continue;
    end;
    ReadStrings(TextOf(Path));
    ReadOwn(TextOf(Path), False);
    ReadIncludes(TextOf(Path), pDepth + 1);
  end;
end;

{ A name in a string: FindComponent, a list of names, a key under which something is stored. }
procedure TContainerCode.ReadStrings(const pText: TCodeText);
begin
  for var Place in pText.Source.Places(FNames.Container) do
    if Place.InText then
      FFound.Add(TContainerObstacle.Make(pText.Path, Place.Line, FNames.Container + ' stands in a string or a directive here'));
end;

{ The control stands in the code: is it about something that another parent changes? }
procedure TContainerCode.LookAtChild(const pText: TCodeText; pAt: Integer);
begin
  if pText.IsDeclared(pAt) then
    Exit;
  var Name:= pText[pAt];
  var After:= pText[pAt + 1];
  var Before:= pText[pAt - 1];
  if (Before = '.') and (pText[pAt - 2] = WORD_SELF) then
    Before:= pText[pAt - 3];
  if After = '.' then
  begin
    if MatchStr(pText[pAt + 2], CHILD_MEMBERS) then
      Add(pText, pAt, Format('the code uses %s of %s, which depends on the container', [pText[pAt + 2], Name]));
    Exit;
  end;
  if MatchStr(After, ['=', '<>']) or MatchStr(Before, ['=', '<>']) then
    Exit;
  if (Before = WORD_ASSIGN) and (MatchStr(pText[pAt - 2], ['activecontrol', 'focuscontrol']) or MatchStr(pText[pAt - 4], ['activecontrol', 'focuscontrol'])) then
    Exit;
  Add(pText, pAt, Format('the code hands on %s, a control of the container, and what happens with it there is not known', [Name]));
end;

{ '' when the place that is named here is not the one of a control of the container; else a sentence. pAt = the word Left, Top .. after a point. }
function TContainerCode.WhatIsPlaced(const pText: TCodeText; pAt: Integer): string;
begin
  Result:= '';
  var Name:= pText[pAt - 2];
  if (Name = WORD_SELF) or FChildren.ContainsKey(Name) or FComponents.ContainsKey(Name) or (Name = FNames.Container) then
    Exit; { of a control of the container: LookAtChild says it }
  var Types:= pText.TypesOf(Name);
  var IsSafe:= (Types <> nil) or (Name = 'screen');
  for var TypeName in Types do
    IsSafe:= IsSafe and MatchStr(TypeName, NO_CHILD);
  if not IsSafe then
    Result:= Format('the code uses %s of %s, which may be a control of the container', [pText[pAt], if MatchStr(Name, [')', ']', '^']) then 'an object without a name' else Name]);
end;

{ Is there a with statement before the word in its routine? }
function InWith(const pText: TCodeText; pAt: Integer): Boolean;
begin
  Result:= False;
  for var I:= pAt - 1 downto 0 do
    if pText[I] = WORD_WITH then
      Exit(True)
    else if MatchStr(pText[I], ['procedure', 'function', 'constructor', 'destructor']) and not MatchStr(pText[I - 1], ['(', ',', WORD_ASSIGN]) then
      Exit; { not the start of an anonymous method }
end;

procedure TContainerCode.LookAtPlace(const pText: TCodeText; pAt: Integer);
begin
  if pText[pAt - 1] = '.' then
  begin
    var What:= WhatIsPlaced(pText, pAt);
    if What <> '' then
      Add(pText, pAt, What);
    Exit;
  end;
  if InWith(pText, pAt) and not pText.IsDeclared(pAt) then
    Add(pText, pAt, Format('the code uses %s without a name in front, and the routine has a with statement', [pText[pAt]]));
end;

{ A routine that gets the form can go through its controls. A constructor gets it as the owner. }
procedure TContainerCode.LookAtSelf(const pText: TCodeText; pAt: Integer);
begin
  if not MatchStr(pText[pAt - 1], ['(', ',']) or not MatchStr(pText[pAt + 1], [')', ',']) then
    Exit;
  var Open:= 1;
  var I:= pAt - 1;
  while (I >= 0) and (Open > 0) do
  begin
    if pText[I] = ')' then
      Inc(Open)
    else if pText[I] = '(' then
      Dec(Open);
    Dec(I);
  end;
  if pText[I].StartsWith('create') then
    Exit;
  Add(pText, pAt, Format('the form is handed to %s, which may go through its controls', [if pText[I] = '' then 'other code' else pText[I]]));
end;

{ The colour around the container, or a drawing on the form: the container hid both from its controls. }
procedure TContainerCode.LookAtLook(const pText: TCodeText; pAt: Integer);
begin
  var Owner:= if pText[pAt - 1] = '.' then pText[pAt - 2] else '';
  if (Owner = '') and pText.IsDeclared(pAt) then
    Exit;
  var IsAround:= MatchStr(Owner, ['', WORD_SELF, ')', FNames.FormName, FNames.Around]);
  if not IsAround then
    Exit;
  if (pText[pAt] = WORD_COLOUR) and (pText[pAt + 1] = WORD_ASSIGN) and FNames.OwnColour then
    Add(pText, pAt, 'the code sets the colour around the container, which keeps its own now')
  else if (pText[pAt] = WORD_CANVAS) and MatchStr(Owner, ['', WORD_SELF, FNames.FormName]) and not MatchStr(pText[pAt + 2], MEASURES) then
    Add(pText, pAt, 'the form draws on itself, perhaps under the container');
end;

{ Words that stand for controls without a name. }
procedure TContainerCode.LookAtWalk(const pText: TCodeText; pAt: Integer);
begin
  var Name:= pText[pAt];
  if MatchStr(Name, WALKERS) then
  begin
    if not pText.IsDeclared(pAt) then
      Add(pText, pAt, Format('the code uses %s, which can reach the container or the order of the controls', [Name]));
  end
  else if MatchStr(Name, SCALERS) then
    Add(pText, pAt, Format('the code scales controls (%s), and the places of nested controls are rounded another way', [Name]))
  else if MatchStr(Name, LISTS) then
  begin
    if pText[pAt + 1] = '[' then
      Add(pText, pAt, Format('the code goes through %s, the container among them', [Name]));
  end
  else if Name = WORD_PARENT then
  begin
    if (pText[pAt - 1] = '.') and (pText[pAt + 1] = WORD_ASSIGN) or pText.IsDeclared(pAt) then
      Exit;
    Add(pText, pAt, 'the code asks for the Parent of a control');
  end
  else if Name = WORD_SELECT then
  begin
    { with True, True the whole order of the form counts, else the controls of one parent }
    var Close:= pAt;
    while (Close <= High(pText.Words)) and not MatchStr(pText[Close], [')', ';']) do
      Inc(Close);
    if (pText[Close - 1] <> 'true') or (pText[Close - 3] <> 'true') then
      Add(pText, pAt, 'the code uses SelectNext for the controls of one parent');
  end
  else if ((Name = WORD_PAINT) and (pText[pAt - 1] = 'procedure')) or (Name = WORD_ONPAINT) then
    Add(pText, pAt, 'the form draws on itself, perhaps under the container');
end;

{ Every word that ReadOwn looks at, in the order of the file. }
function TContainerCode.PlacesToRead(const pText: TCodeText): TArray<Integer>;
begin
  var Names:= TDictionary<string, Boolean>.Create;
  var Found:= TList<Integer>.Create;
  try
    for var Name in FChildren.Keys do
      Names.AddOrSetValue(Name, True);
    for var Group in [TArray<string>.Create(FNames.Container, FNames.ContainerClass, WORD_SELF, WORD_PARENT, WORD_SELECT, WORD_PAINT, WORD_ONPAINT, WORD_COLOUR,
      WORD_CANVAS), ListOf(CONTAINER_PLACE_MEMBERS),
      ListOf(WALKERS), ListOf(SCALERS), ListOf(LISTS)] do
      for var Name in Group do
        Names.AddOrSetValue(Name, True);
    for var Name in Names.Keys do
      Found.AddRange(pText.PlacesOf(Name));
    Found.Sort;
    Result:= Found.ToArray;
  finally
    Found.Free;
    Names.Free;
  end;
end;

procedure TContainerCode.ReadOwn(const pText: TCodeText; pIsUnit: Boolean);
begin
  var FieldSeen:= not pIsUnit;
  for var I in PlacesToRead(pText) do
  begin
    var Name:= pText[I];
    if Name = FNames.Container then
    begin
      if not FieldSeen and pText.IsDeclared(I) then
        FieldSeen:= True
      else
        Add(pText, I, 'the code uses the container');
    end
    else if FChildren.ContainsKey(Name) then
      LookAtChild(pText, I)
    else if MatchStr(Name, CONTAINER_PLACE_MEMBERS) then
      LookAtPlace(pText, I)
    else if Name = WORD_SELF then
      LookAtSelf(pText, I)
    else if MatchStr(Name, [WORD_COLOUR, WORD_CANVAS]) then
      LookAtLook(pText, I)
    else if Name = FNames.ContainerClass then
    begin
      if MatchStr(pText[I - 1], ['is', 'as']) or MatchStr(pText[I + 1], ['(', '.']) then
        Add(pText, I, Format('the code asks for the class %s', [FNames.ContainerClass]));
    end
    else
      LookAtWalk(pText, I);
  end;
end;

{ Is the form named between `with` and `do`? pAt = the word with. }
function NamesForm(const pText: TCodeText; pAt: Integer; const pNames: TContainerNames): Boolean;
begin
  Result:= False;
  while (pAt <= High(pText.Words)) and (pText[pAt] <> 'do') do
  begin
    Result:= Result or MatchStr(pText[pAt], [pNames.FormName, pNames.FormClass]);
    Inc(pAt);
  end;
end;

{ Another unit has controls with the same names of its own, so only a use through the form counts, or one of a name it does not declare. }
procedure TContainerCode.ReadOther(const pText: TCodeText);
begin
  for var I:= 0 to High(pText.Words) do
  begin
    var Name:= pText[I];
    var Through: Boolean:= (pText[I - 1] = '.') and (pText[I - 2] <> WORD_SELF);
    if Name = FNames.Container then
    begin
      if Through or (pText.TypesOf(Name) = nil) then
        Add(pText, I, 'the code uses the container, or one of the same name');
    end
    else if FChildren.ContainsKey(Name) then
    begin
      if Through then
        LookAtChild(pText, I);
    end
    else if Through and MatchStr(Name, [WORD_COLOUR, WORD_CANVAS]) then
    begin
      if MatchStr(pText[I - 2], [FNames.FormName, FNames.Around]) then
        LookAtLook(pText, I);
    end
    else if Name = WORD_WITH then
    begin
      if NamesForm(pText, I, FNames) then
        Add(pText, I, 'a with statement names the form');
    end
    else if (Name = FNames.FormClass) and (pText[I - 1] = '(') and (pText[I - 2] = 'class') then
      Add(pText, I, 'a class inherits from the class of the form')
    else if (Name = FNames.FormClass) and (pText[I - 1] = 'for') then
      Add(pText, I, 'a class helper extends the class of the form')
    else if Through and (MatchStr(Name, WALKERS) or MatchStr(Name, LISTS) or MatchStr(Name, SCALERS)) then
    begin
      var IsCast:= (pText[I - 2] = ')') and pText.Has(FNames.FormClass);
      if IsCast or (pText[I - 2] = FNames.FormName) then
        Add(pText, I, Format('the code uses %s of the form', [Name]));
    end;
  end;
end;

function TContainerCode.InOwnUnit(const pNames: TContainerNames): TArray<TContainerObstacle>;
begin
  Take(pNames);
  var Text:= TextOf(pNames.UnitPath);
  if not Text.Source.Readable then
  begin
    Result:= [TContainerObstacle.Make(pNames.UnitPath, 1, 'the unit of the form cannot be read')];
    Exit;
  end;
  ReadOwn(Text, True);
  ReadStrings(Text);
  for var I:= 0 to High(Text.Words) do
    if (Text[I] = FNames.FormClass) and (((Text[I - 1] = '(') and (Text[I - 2] = 'class')) or (Text[I - 1] = 'for')) then
      Add(Text, I, 'a class inherits from the class of the form or extends it');
  ReadIncludes(Text, 0);
  Result:= FFound.ToArray;
end;

function TContainerCode.InOtherUnits(const pNames: TContainerNames): TArray<TContainerObstacle>;
begin
  Take(pNames);
  var UnitName:= LowerCase(ChangeFileExt(ExtractFileName(pNames.UnitPath), ''));
  UnitName:= UnitName.Substring(UnitName.LastIndexOf('.') + 1);
  for var Path in FUnits do
    if not SameText(Path, pNames.UnitPath) then
    begin
      var Text:= TextOf(Path);
      if not Text.Source.Readable then
        FFound.Add(TContainerObstacle.Make(Path, 1, 'the file cannot be read, so whether it uses the form is not known'))
      else if Text.Has(UnitName) then
        ReadOther(Text);
    end;
  Result:= FFound.ToArray;
end;

procedure TContainerCode.LookAtDocked(const pText: TCodeText; const pName: string; pIsOwn: Boolean);
begin
  for var At in pText.PlacesOf(LowerCase(pName)) do
  begin
    var Through: Boolean:= (pText[At - 1] = '.') and (pText[At - 2] <> WORD_SELF);
    if pText.IsDeclared(At) or not pIsOwn and not Through then
      Continue; { another unit has controls of the same name }
    var After:= pText[At + 1];
    if After = '.' then
    begin
      if MatchStr(pText[At + 2], DOCK_MEMBERS) then
        Add(pText, At, Format('the code uses %s of %s, and the controls docked beside it follow', [pText[At + 2], pName]));
    end
    else if not MatchStr(After, ['=', '<>']) and not MatchStr(pText[At - 1], ['=', '<>']) then
      Add(pText, At, Format('the code hands on %s; when it changes its size or hides, the controls docked beside it follow', [pName]));
  end;
end;

{ The texts of the other units that use the unit of the form. }
function TContainerCode.UsersOf(const pNames: TContainerNames): TArray<TCodeText>;
begin
  Result:= nil;
  var UnitName:= LowerCase(ChangeFileExt(ExtractFileName(pNames.UnitPath), ''));
  UnitName:= UnitName.Substring(UnitName.LastIndexOf('.') + 1);
  for var Path in FUnits do
    if not SameText(Path, pNames.UnitPath) and TextOf(Path).Has(UnitName) then
      Result:= Result + [TextOf(Path)];
end;

function TContainerCode.WhereDockedMove(const pNames: TContainerNames; const pDocked: TArray<string>): TArray<TContainerObstacle>;
begin
  Take(pNames);
  for var Name in pDocked do
  begin
    LookAtDocked(TextOf(pNames.UnitPath), Name, True);
    for var Text in UsersOf(pNames) do
      LookAtDocked(Text, Name, False);
  end;
  Result:= FFound.ToArray;
end;

end.
