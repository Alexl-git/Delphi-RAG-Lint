unit DRagLint.FieldRepo.OrmUnitSet;

{ drag-lint 2.6 -- lane ORMWHOLE26: the units of one table (i<T>, u<T>, u<T>_SERVER, u<T>_CLIENT) as one set for repo
  update-orm. Two questions, answered from texts only:

  * May the regions that can be written be written while others are kept? A region is kept when it holds hand code or its unit is
    refused. The regions of a set share names: a column's field, accessors and property, a parameter and a selected column of the SQL
    text. OrmSharedChanges finds the names whose declaration changes and that a kept region AND a region to be written both have to
    follow; one such name and the set must stay as it is, else a unit does not compile or Save binds the wrong parameter. Nothing here
    knows a table, a column or what a region number means.
  * Which hand code, outside the regions, uses a member the set no longer declares? (OrmGoneMembers, TOrmHandCodeScan)

  2.7 -- lane ORMINIT27: which fields does an Initialize the run leaves as it is not set? (OrmListInitializeGaps) }

interface

uses
  System.Classes,
  System.Generics.Collections;

const
  /// <summary>Start of a line of the run's messages that names hand-written code to change; no skipped or refused unit.</summary>
  ORM_HAND_CODE_PREFIX = 'hand code ';
  /// <summary>How a line ends that names a unit of the repository's tables with no file (2.20: counted apart from what is skipped).</summary>
  ORM_NO_FILE = ': file does not exist';
  /// <summary>End of such a line when the code may be right as it is: the member is still there, with another type.</summary>
  ORM_HAND_CODE_CHECK = ': check the use';
  /// <summary>Start of a line of the run's messages about a column whose property is new, gone or of another type; no skipped unit.</summary>
  ORM_COLUMN_PREFIX = 'column ';
  /// <summary>End of such a line when the units of the table are left as they are.</summary>
  ORM_COLUMN_NOT_WRITTEN = ' -- not written, see REFUSED';
  /// <summary>How NextID of a server unit with the fields FThreadStorage and fGenName draws its number.</summary>
  ORM_DRAW_NUMBER = 'NextSequence(FThreadStorage, fGenName);';
  /// <summary>The comment behind it.</summary>
  ORM_DRAW_COMMENT = '// 2. Draw the number in this transaction';

type
  /// <summary>One region of one unit: its body in the unit and the body the generator writes now.</summary>
  TOrmRegionDraft = record
    /// <summary>Full path of the unit.</summary>
    FileName: string;
    /// <summary>The region id (9, 1A, CL-KEY, ...).</summary>
    Id: string;
    /// <summary>The body as it stands in the unit.</summary>
    OldBody: string;
    /// <summary>The generated body.</summary>
    NewBody: string;
    /// <summary>True when the unit keeps OldBody.</summary>
    Kept: Boolean;
    /// <summary>The body the unit has after the run.</summary>
    /// <returns>OldBody when Kept, else NewBody.</returns>
    function FinalBody: string;
  end;

  /// <summary>Why a set cannot be written in part: a kept region and a region to be written both follow a changed name.</summary>
  TOrmSharedChange = record
    /// <summary>Unit of the kept region.</summary>
    FileName: string;
    /// <summary>Id of the kept region; '' when the regions of the unit cannot be read.</summary>
    Id: string;
    /// <summary>The changed names both follow; the columns only (property, parameter) when there is one, at most NAME_LIMIT.</summary>
    Names: TArray<string>;
    /// <summary>Unit of a region that would be written.</summary>
    OtherFile: string;
    /// <summary>Id of that region.</summary>
    OtherId: string;
    /// <summary>The first generated line of the kept region about one of Names that its body lacks; '' when there is none.</summary>
    NewLine: string;
  end;

  /// <summary>A property whose type the generated units change.</summary>
  TOrmTypeChange = record
    /// <summary>The property.</summary>
    Name: string;
    /// <summary>Its type in the units before the run; '' = it is new.</summary>
    OldType: string;
    /// <summary>Its type after the run; '' = it is gone.</summary>
    NewType: string;
  end;

/// <summary>The properties a set declares with another type, for the first time or no longer.</summary>
/// <param name="pDrafts">Every readable region of the set.</param>
/// <returns>The changes in the order of the text, the vanished ones last; compared with the generated text, also for a kept region.</returns>
function OrmTypeChanges(const pDrafts: TArray<TOrmRegionDraft>): TArray<TOrmTypeChange>;

/// <summary>The message about one such property.</summary>
/// <param name="pTable">The table.</param>
/// <param name="pChange">The change.</param>
/// <param name="pWritten">False when the set is left unchanged: the line says so.</param>
/// <returns>ORM_COLUMN_PREFIX + '&lt;table&gt;.&lt;property&gt;: Int64 -&gt; Integer', 'new, ...' or '..., no longer there'.</returns>
function OrmTypeChangeLine(const pTable: string; const pChange: TOrmTypeChange; pWritten: Boolean): string;

/// <summary>The kept regions of a set whose changed names a region to be written follows too.</summary>
/// <param name="pDrafts">Every readable region of the set.</param>
/// <param name="pUnreadable">Units of the set whose regions cannot be read; each counts as kept for every changed name.</param>
/// <returns>One entry per kept region (or unreadable unit) in the way; nil = the other regions may be written.</returns>
/// <remarks>
/// A name changes when a region declares it with another type or signature, for the first time or no longer, or names it as another
/// parameter / selected column of its SQL text. A region follows a changed name when the parts of its lines that hold the name differ
/// between the two bodies; for a parameter that only moved, when its index there differs. So a hand edit about another column is
/// no obstacle, and neither is a kept region whose lines about the name are already the generated ones. Comments and white space
/// do not count.
/// </remarks>
function OrmSharedChanges(const pDrafts: TArray<TOrmRegionDraft>; const pUnreadable: TArray<string>): TArray<TOrmSharedChange>;

/// <summary>The message of a set that is left unchanged.</summary>
/// <param name="pTable">The table.</param>
/// <param name="pUnitFile">The unit the message starts with (the u unit of the table).</param>
/// <param name="pUnits">Every unit of the set that exists.</param>
/// <param name="pChanges">The answer of OrmSharedChanges, not empty.</param>
/// <returns>One line: '&lt;unit&gt;: REFUSED, the unit set of table ... is left unchanged ...' with region, reason and way out.</returns>
function OrmSetRefusalLine(const pTable, pUnitFile: string; const pUnits: TArray<string>;
  const pChanges: TArray<TOrmSharedChange>): string;

/// <summary>True for a line OrmSetRefusalLine made.</summary>
/// <param name="pLine">One message line of the run.</param>
/// <returns>True when pLine is a set refusal.</returns>
function IsOrmSetRefusal(const pLine: string): Boolean;

/// <summary>True for a line that says a unit, or a whole set, was left unchanged; False for a kept region.</summary>
/// <param name="pLine">One message line of the run.</param>
/// <returns>True when pLine refuses a unit or a set.</returns>
function IsOrmUnitRefusal(const pLine: string): Boolean;

/// <summary>The members the regions of a set declared before the run and no unit of the set declares after it.</summary>
/// <param name="pDrafts">Every readable region of the set.</param>
/// <param name="pUnitTexts">The units of the set as they are after the run; a member hand code declares there is not gone.</param>
/// <returns>Fields, accessors, methods and properties, in the order of the text.</returns>
function OrmGoneMembers(const pDrafts: TArray<TOrmRegionDraft>; const pUnitTexts: TArray<string>): TArray<string>;

/// <summary>Names the fields of a row class its Initialize does not set: an object that is used again keeps their old values.</summary>
/// <param name="pFile">Full path of the class unit, for the message.</param>
/// <param name="pText">The unit as it is after the run.</param>
/// <param name="pIdent">Table identifier: Tmc&lt;pIdent&gt; is the class.</param>
/// <param name="pRegionIds">The ids of the generated regions; region 1 declares the fields.</param>
/// <param name="pOut">Receives one ORM_HAND_CODE_PREFIX line with every such field, in the order of the unit; nothing when there is none, when
/// the regions cannot be read or when the unit has no Initialize of the class. Not cleared.</param>
/// <remarks>
/// The whole method counts, hand code around region 3 included. A field is set by an assignment (also through its property), a member
/// call (fNOTES.Clear) or as an argument of a call; reading it in an expression, a comment or a text does not set it.
/// </remarks>
procedure OrmListInitializeGaps(const pFile, pText, pIdent: string; const pRegionIds: TArray<string>; pOut: TStrings);

/// <summary>Names the columns whose Assign or AssignTo still copies the object onto itself, the form TableTools wrote: the other object gets
/// nothing.</summary>
/// <param name="pFile">Full path of the class unit, for the message.</param>
/// <param name="pText">The unit as it is after the run.</param>
/// <param name="pIdent">Table identifier: Tmc&lt;pIdent&gt; is the class.</param>
/// <param name="pOut">Receives one ORM_HAND_CODE_PREFIX line per method with such a column; nothing when there is none. Not cleared.</param>
/// <remarks>Such a line is fX:= X; in Assign and X:= fX; in AssignTo, with or without the old 'with' around it. update-orm writes the right form
/// into every region it may write; what is named here stands in a region it kept.</remarks>
procedure OrmListSelfCopies(const pFile, pText, pIdent: string; pOut: TStrings);

/// <summary>The units whose NextID reads the row of the sequence command without fetching it, the form generated up to 2.11: it ends in an
/// access violation.</summary>
/// <param name="pDirs">The folders with server units, read with their subfolders; '' and a missing one are left out.</param>
/// <returns>Full paths, each once, in the order of the names.</returns>
function OrmUnfetchedNumberUnits(const pDirs: TArray<string>): TArray<string>;

/// <summary>Lets such a NextID draw its number with NextSequence of uMicNextNumber.</summary>
/// <param name="pText">The unit.</param>
/// <param name="pNewText">The unit with the two statements replaced by one; everything else, a comment between them too, as in pText. The uses
/// clause is not changed.</param>
/// <param name="pFixes">One 'line ...' text per repaired place.</param>
/// <returns>False, with pNewText = pText, when the unit has another form of the statements or lacks FThreadStorage or fGenName.</returns>
function OrmTryRepairNumber(const pText: string; out pNewText: string; out pFixes: TArray<string>): Boolean;

/// <summary>Names units OrmTryRepairNumber did not repair.</summary>
/// <param name="pFiles">The units; nil = no line.</param>
/// <param name="pAdvice">What to do, the end of the line.</param>
/// <param name="pOut">Receives one ORM_HAND_CODE_PREFIX line for all of them: the first unit and the number of others. Not cleared.</param>
procedure OrmNameUnfetchedNumbers(const pFiles: TArray<string>; const pAdvice: string; pOut: TStrings);

/// <summary>OrmListSelfCopies for the units in the folders of the run that update-orm does not change: a copy of a unit, a class without a table.</summary>
/// <param name="pDirs">The folders, read with their subfolders; '' and a missing one are left out.</param>
/// <param name="pDone">The units the run did read.</param>
/// <param name="pRepoTables">The identifiers of all tables of the repository.</param>
/// <param name="pRunTables">The identifiers of the tables of this run.</param>
/// <param name="pOut">Receives one ORM_HAND_CODE_PREFIX line per class, with the reason, and one line without the prefix for all classes of other
/// tables of the repository, which the next run can repair: the first one and the number of others. Not cleared.</param>
procedure OrmListOtherSelfCopies(const pDirs, pDone, pRepoTables, pRunTables: TArray<string>; pOut: TStrings);

type
  /// <summary>Finds hand-written code that uses a member the generated units no longer declare, or declare with another type.</summary>
  /// <remarks>
  /// Reads text, no index: the receiver's type is the nearest declaration of its name above the use in the same file, the type of a cast,
  /// or the class whose method holds the line (a descendant declared in the same file counts as its ancestor). A receiver declared
  /// nowhere in the file is reported for AssignI only, and only when no scanned file declares an AssignI. Not thread-safe.
  /// </remarks>
  TOrmHandCodeScan = class
  strict private
    FRegionIds: TArray<string>;
    FGone: TDictionary<string, TArray<string>>;
    FRetyped: TDictionary<string, TArray<TOrmTypeChange>>;
    FTexts: TDictionary<string, string>;
    FFiles: TStringList;
    FAnyAssignI: Boolean;
    function HandText(const pText: string): string;
    procedure ScanFile(const pFile: string; pOut: TStrings);
    function IsGone(const pTable, pMember: string): Boolean;
    function IsRetyped(const pTable, pMember: string; out pChange: TOrmTypeChange): Boolean;
  public
    /// <summary>Creates an empty scan.</summary>
    /// <param name="pRegionIds">The ids of the generated regions; their bodies are no hand code.</param>
    constructor Create(const pRegionIds: TArray<string>);
    /// <summary>Frees the texts.</summary>
    destructor Destroy; override;
    /// <summary>States what a table's units lost.</summary>
    /// <param name="pIdent">Table identifier: Tmc&lt;pIdent&gt; and Imc&lt;pIdent&gt; are its class and interface.</param>
    /// <param name="pMembers">OrmGoneMembers of its set; AssignI is added when pUnitTexts do not declare it.</param>
    /// <param name="pUnitTexts">The i and u unit after the run.</param>
    procedure AddTable(const pIdent: string; const pMembers, pUnitTexts: TArray<string>);
    /// <summary>States which properties of a table have another type.</summary>
    /// <param name="pIdent">Table identifier, as for AddTable.</param>
    /// <param name="pChanges">OrmTypeChanges of its set; the new and the vanished ones are left out.</param>
    /// <remarks>Delphi puts an Int64 into an Integer without a word, so the compiler does not find such a use.</remarks>
    procedure AddRetyped(const pIdent: string; const pChanges: TArray<TOrmTypeChange>);
    /// <summary>Gives the text a file has after the run; the file on disk is not read then.</summary>
    /// <param name="pFile">Full path.</param>
    /// <param name="pText">The text.</param>
    procedure AddText(const pFile, pText: string);
    /// <summary>Adds every .pas file below a folder, the IDE's __history and __recovery folders left out, and files whose name is no unit
    /// name ('uX - Copy.pas').</summary>
    /// <param name="pDir">The folder; '' or a missing one adds nothing.</param>
    procedure AddFolder(const pDir: string);
    /// <summary>Lists the hand code, sorted by file and line.</summary>
    /// <param name="pOut">Receives ORM_HAND_CODE_PREFIX + '&lt;file&gt;(&lt;line&gt;): ...' per line of code and member; not cleared.</param>
    procedure Run(pOut: TStrings);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Defaults,
  System.RegularExpressions,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.HandlersRegions,
  DRagLint.FieldRepo.OrmUses;

const
  SKIP_DIRS: array [0 .. 1] of string = ('\__history\', '\__recovery\');
  NAME_LIMIT = 5;
  LINE_LIMIT = 160;
  LINES_SHOWN = 3;
  SET_MARK = ': REFUSED, the unit set of table ';
  UNIT_MARK = ': REFUSED, ';
  ASSIGNI_NAME = 'AssignI';
  { what a name is declared as; a positional kind has its place in the SQL text as value }
  KIND_PROPERTY = 'p';
  KIND_FIELD = 'f';
  KIND_ROUTINE = 'r';
  KIND_PARAM = 'q';
  KIND_SELECTED = 's';
  POSITIONAL = [KIND_PARAM, KIND_SELECTED];
  { a string literal is matched first and kept; everything else matched is a comment or a directive }
  PAT_COMMENT = '''(?:[^''\r\n]|'''')*''(*SKIP)(*F)|\{[^}]*\}|\(\*.*?\*\)|//[^\r\n]*';
  { two literals joined by '+' are one text (the generator cuts a long SQL line anywhere) }
  PAT_JOIN = '''\s*\+\s*''';
  PAT_LITERAL = '''(?:[^''\r\n]|'''')*''';
  PAT_FIELD = '(?im)^[ \t]*&?(\w+(?:\s*,\s*\w+)*)\s*:\s*([\w.<>]+)\s*;';
  PAT_PROPERTY = '(?im)^[ \t]*property\s+&?(\w+)\s*:\s*([\w.<>]+)';
  PAT_ROUTINE = '(?im)^[ \t]*(?:class\s+)?(?:function|procedure)\s+(?:\w+\.)*(\w+)\s*(\([^)]*\))?\s*(:\s*[\w.<>]+)?\s*;';
  PAT_PARAM = '(?<![\w:]):([A-Za-z_]\w*)';
  PAT_SELECTED = '(?i)(?<![\w:$"])"?[\w$]+"?\s+AS\s+(?!TYPE\s+OF\b)"?(\w+)';
  PAT_WORD = '[A-Za-z_]\w*';
  PAT_INDEX = '\[\d+\]';

type
  { kind + lower-case name -> what is declared; Spelled gives the name as written }
  TFacts = class
  private
    FValues: TDictionary<string, string>;
    FSpelled: TDictionary<string, string>;
    procedure Add(pKind: Char; const pName, pValue: string);
  public
    constructor Create(const pBody: string);
    destructor Destroy; override;
    { the declared text; '' = not declared }
    function ValueOf(const pKey: string): string;
  end;

  { a draft taken apart: its facts and, per lower-case name, the parts of its lines that hold the name }
  TRegionView = class
  private
    FDraft: TOrmRegionDraft;
    FOldFacts: TFacts;
    FNewFacts: TFacts;
    FOldParts: TDictionary<string, string>;
    FNewParts: TDictionary<string, string>;
  public
    constructor Create(const pDraft: TOrmRegionDraft);
    destructor Destroy; override;
    { True when the region has to be rewritten for the change of the fact pKey }
    function Follows(const pKey: string; pMoved: Boolean): Boolean;
  end;

function NameOf(const pKey: string): string;
begin
  Result:= pKey.Substring(1);
end;

function WithoutComments(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, PAT_COMMENT, ' ', [roSingleLine]);
end;

{ the code of a body, its joined literals made one }
function CodeOfBody(const pBody: string): string;
begin
  Result:= TRegEx.Replace(WithoutComments(pBody), PAT_JOIN, '');
end;

function Compact(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '\s+', '').ToLower;
end;

{ per name the parts of the body that hold it, sorted: a line, cut at its commas (one SQL line names every column) }
function PartsByName(const pBody: string): TDictionary<string, string>;
var
  Parts: TStringList;
  Words: TRegEx;
begin
  Result:= TDictionary<string, string>.Create;
  Words:= TRegEx.Create(PAT_WORD);
  Parts:= TStringList.Create;
  try
    for var Line: string in CodeOfBody(pBody).Split([#10, ',']) do
      if Line.Trim <> '' then
        Parts.Add(Line);
    Parts.Sort;
    for var Part: string in Parts do
    begin
      var Norm: string:= Compact(Part);
      var Seen: TArray<string>:= nil;
      for var M: TMatch in Words.Matches(Part.ToLower) do
        if not MatchStr(M.Value, Seen) then
        begin
          Seen:= Seen + [M.Value];
          var Known: string;
          if not Result.TryGetValue(M.Value, Known) then
            Known:= '';
          Result.AddOrSetValue(M.Value, Known + Norm + #10);
        end;
    end;
  finally
    Parts.Free;
  end;
end;

{ TOrmRegionDraft }

function TOrmRegionDraft.FinalBody: string;
begin
  Result:= if Kept then OldBody else NewBody;
end;

{ TFacts }

constructor TFacts.Create(const pBody: string);
var
  M: TMatch;
  ParamRx   : TRegEx;
  SelectedRx: TRegEx;
begin
  inherited Create;
  ParamRx:= TRegEx.Create(PAT_PARAM);
  SelectedRx:= TRegEx.Create(PAT_SELECTED);
  FValues:= TDictionary<string, string>.Create;
  FSpelled:= TDictionary<string, string>.Create;
  var Code: string:= CodeOfBody(pBody);
  for M in TRegEx.Matches(Code, PAT_FIELD) do
    for var Name: string in M.Groups[1].Value.Split([',']) do
      Add(KIND_FIELD, Name.Trim, M.Groups[2].Value);
  for M in TRegEx.Matches(Code, PAT_PROPERTY) do
    Add(KIND_PROPERTY, M.Groups[1].Value, M.Groups[2].Value);
  for M in TRegEx.Matches(Code, PAT_ROUTINE) do
    Add(KIND_ROUTINE, M.Groups[1].Value, M.Value.Substring(M.Groups[1].Index + M.Groups[1].Length - M.Index));
  var Params: Integer:= 0;
  var Selected: Integer:= 0;
  for var Literal: TMatch in TRegEx.Matches(Code, PAT_LITERAL) do
  begin
    for M in ParamRx.Matches(Literal.Value) do
      if ValueOf(KIND_PARAM + M.Groups[1].Value.ToLower) = '' then
      begin
        Inc(Params);
        Add(KIND_PARAM, M.Groups[1].Value, IntToStr(Params));
      end;
    for M in SelectedRx.Matches(Literal.Value) do
      if ValueOf(KIND_SELECTED + M.Groups[1].Value.ToLower) = '' then
      begin
        Inc(Selected);
        Add(KIND_SELECTED, M.Groups[1].Value, IntToStr(Selected));
      end;
  end;
end;

destructor TFacts.Destroy;
begin
  FSpelled.Free;
  FValues.Free;
  inherited Destroy;
end;

procedure TFacts.Add(pKind: Char; const pName, pValue: string);
begin
  var Key: string:= pKind + pName.ToLower;
  FValues.AddOrSetValue(Key, ValueOf(Key) + Compact(pValue));
  FSpelled.AddOrSetValue(Key, pName);
end;

function TFacts.ValueOf(const pKey: string): string;
begin
  if not FValues.TryGetValue(pKey, Result) then
    Result:= '';
end;

{ the properties of some bodies with their types, the first declaration of a name counts }
function PropertiesOf(const pBodies: TArray<string>): TArray<TOrmTypeChange>;
begin
  Result:= nil;
  var Prop: TRegEx:= TRegEx.Create(PAT_PROPERTY);
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  try
    for var Body: string in pBodies do
      for var M: TMatch in Prop.Matches(WithoutComments(Body)) do
        if Seen.TryAdd(M.Groups[1].Value, True) then
        begin
          var Item: TOrmTypeChange:= Default(TOrmTypeChange);
          Item.Name:= M.Groups[1].Value;
          Item.NewType:= M.Groups[2].Value;
          Result:= Result + [Item];
        end;
  finally
    Seen.Free;
  end;
end;

function TypeIn(const pList: TArray<TOrmTypeChange>; const pName: string): string;
begin
  Result:= '';
  for var Item: TOrmTypeChange in pList do
    if SameText(Item.Name, pName) then
      Exit(Item.NewType);
end;

function OrmTypeChanges(const pDrafts: TArray<TOrmRegionDraft>): TArray<TOrmTypeChange>;
var
  OldBodies, NewBodies: TArray<string>;
begin
  Result:= nil;
  OldBodies:= nil;
  NewBodies:= nil;
  for var Draft: TOrmRegionDraft in pDrafts do
  begin
    OldBodies:= OldBodies + [Draft.OldBody];
    NewBodies:= NewBodies + [Draft.NewBody];
  end;
  var OldList: TArray<TOrmTypeChange>:= PropertiesOf(OldBodies);
  var NewList: TArray<TOrmTypeChange>:= PropertiesOf(NewBodies);
  { units that held no property yet are not changed, they are written for the first time }
  if OldList = nil then
    Exit;
  for var Item: TOrmTypeChange in NewList do
  begin
    var Change: TOrmTypeChange:= Item;
    Change.OldType:= TypeIn(OldList, Item.Name);
    if not SameText(Change.OldType, Change.NewType) then
      Result:= Result + [Change];
  end;
  for var Item: TOrmTypeChange in OldList do
    if TypeIn(NewList, Item.Name) = '' then
    begin
      var Change: TOrmTypeChange:= Item;
      Change.OldType:= Item.NewType;
      Change.NewType:= '';
      Result:= Result + [Change];
    end;
end;

function OrmTypeChangeLine(const pTable: string; const pChange: TOrmTypeChange; pWritten: Boolean): string;
begin
  Result:= if pChange.OldType = '' then 'new, ' + pChange.NewType
    else if pChange.NewType = '' then pChange.OldType + ', no longer there'
    else pChange.OldType + ' -> ' + pChange.NewType;
  Result:= Format('%s%s.%s: %s%s', [ORM_COLUMN_PREFIX, pTable, pChange.Name, Result, if pWritten then '' else ORM_COLUMN_NOT_WRITTEN]);
end;

{ TRegionView }

constructor TRegionView.Create(const pDraft: TOrmRegionDraft);
begin
  inherited Create;
  FDraft:= pDraft;
  FOldFacts:= TFacts.Create(pDraft.OldBody);
  FNewFacts:= TFacts.Create(pDraft.NewBody);
  FOldParts:= PartsByName(pDraft.OldBody);
  FNewParts:= PartsByName(pDraft.NewBody);
end;

destructor TRegionView.Destroy;
begin
  FNewParts.Free;
  FOldParts.Free;
  FNewFacts.Free;
  FOldFacts.Free;
  inherited Destroy;
end;

{ the places a region gives a name: the [n] beside it and its place in the SQL text }
function PlacesOf(const pParts: string; pFacts: TFacts; const pKey: string): string;
begin
  var Places: TArray<string>:= [pFacts.ValueOf(pKey)];
  for var M: TMatch in TRegEx.Matches(pParts, PAT_INDEX) do
    Places:= Places + [M.Value];
  Result:= string.Join('', Places);
end;

function TRegionView.Follows(const pKey: string; pMoved: Boolean): Boolean;
var
  OldPart: string;
  NewPart: string;
begin
  if not FOldParts.TryGetValue(NameOf(pKey), OldPart) then
    OldPart:= '';
  if not FNewParts.TryGetValue(NameOf(pKey), NewPart) then
    NewPart:= '';
  Result:= if pMoved then PlacesOf(OldPart, FOldFacts, pKey) <> PlacesOf(NewPart, FNewFacts, pKey) else OldPart <> NewPart;
end;

type
  { a changed name of the set }
  TChangedName = record
    Key: string;
    Spelled: string;
    { True for a parameter / selected column that only has another place }
    Moved: Boolean;
  end;

{ the names whose declaration differs between the old and the generated regions; kept regions count: what they declare would have
  to change too }
function ChangedNames(pViews: TObjectList<TRegionView>): TArray<TChangedName>;
var
  Seen: TDictionary<string, Integer>;
  List: TList<TChangedName>;

  procedure Look(pFrom, pOther: TFacts);
  begin
    for var Pair: TPair<string, string> in pFrom.FValues do
    begin
      var Other: string:= pOther.ValueOf(Pair.Key);
      if Other = Pair.Value then
        Continue;
      var Changed: TChangedName;
      Changed.Key:= Pair.Key;
      Changed.Spelled:= pFrom.FSpelled[Pair.Key];
      Changed.Moved:= CharInSet(Pair.Key[1], POSITIONAL) and (Other <> '');
      var At: Integer;
      if not Seen.TryGetValue(Pair.Key, At) then
        Seen.Add(Pair.Key, List.Add(Changed))
      else if not Changed.Moved then
        List[At]:= Changed;
    end;
  end;

begin
  List:= TList<TChangedName>.Create;
  Seen:= TDictionary<string, Integer>.Create;
  try
    for var View: TRegionView in pViews do
    begin
      Look(View.FOldFacts, View.FNewFacts);
      Look(View.FNewFacts, View.FOldFacts);
    end;
    { the columns first: a property or a parameter, then the members behind it }
    List.Sort(TComparer<TChangedName>.Construct(
      function(const pLeft, pRight: TChangedName): Integer
      const
        ORDER: string = KIND_PROPERTY + KIND_PARAM + KIND_SELECTED + KIND_FIELD + KIND_ROUTINE;
      begin
        Result:= ORDER.IndexOf(pLeft.Key[1]) - ORDER.IndexOf(pRight.Key[1]);
        if Result = 0 then
          Result:= CompareText(pLeft.Spelled, pRight.Spelled);
      end));
    Result:= List.ToArray;
  finally
    Seen.Free;
    List.Free;
  end;
end;

{ the first line pNew has about pName and pOld lacks, trimmed }
function FirstNewLine(const pOld, pNew, pName: string): string;
var
  NameRx: TRegEx;
begin
  NameRx:= TRegEx.Create('\b' + pName + '\b', [roIgnoreCase]);
  var OldCode: string:= #10 + TRegEx.Replace(WithoutComments(pOld).ToLower, '[^\S\n]+', '') + #10;
  for var Line: string in WithoutComments(pNew).Split([#10]) do
    if NameRx.IsMatch(Line) and not OldCode.Contains(#10 + Compact(Line) + #10) then
    begin
      Result:= Line.Trim;
      Exit(if Result.Length > LINE_LIMIT then Result.Substring(0, LINE_LIMIT) + '...' else Result);
    end;
  Result:= '';
end;

{ takes pName into the names of pChange: a member (field, accessor) only when no column is named }
procedure TakeName(var pChange: TOrmSharedChange; const pName: TChangedName);
begin
  if MatchText(pName.Spelled, pChange.Names) or (Length(pChange.Names) >= NAME_LIMIT) then
    Exit;
  if (pChange.Names <> nil) and CharInSet(pName.Key[1], [KIND_FIELD, KIND_ROUTINE]) then
    Exit;
  pChange.Names:= pChange.Names + [pName.Spelled];
end;

{ the region to be written that follows pName; nil = none }
function WrittenFollower(pViews: TObjectList<TRegionView>; const pName: TChangedName): TRegionView;
begin
  for var View: TRegionView in pViews do
    if not View.FDraft.Kept and View.Follows(pName.Key, pName.Moved) then
      Exit(View);
  Result:= nil;
end;

function OrmSharedChanges(const pDrafts: TArray<TOrmRegionDraft>; const pUnreadable: TArray<string>): TArray<TOrmSharedChange>;
var
  Views: TObjectList<TRegionView>;
  Shared: TArray<TChangedName>;
  Followers: TArray<TRegionView>;
begin
  Result:= nil;
  var AnyKept: Boolean:= pUnreadable <> nil;
  for var Draft: TOrmRegionDraft in pDrafts do
    AnyKept:= AnyKept or Draft.Kept;
  if not AnyKept then
    Exit;
  Views:= TObjectList<TRegionView>.Create;
  try
    for var Draft: TOrmRegionDraft in pDrafts do
      Views.Add(TRegionView.Create(Draft));
    { only a name a region to be written follows can be in the way }
    for var Name: TChangedName in ChangedNames(Views) do
    begin
      var Follower: TRegionView:= WrittenFollower(Views, Name);
      if Assigned(Follower) then
      begin
        Shared:= Shared + [Name];
        Followers:= Followers + [Follower];
      end;
    end;
    for var View: TRegionView in Views do
    begin
      if not View.FDraft.Kept then
        Continue;
      var Change: TOrmSharedChange:= Default(TOrmSharedChange);
      for var I: Integer:= 0 to High(Shared) do
        if View.Follows(Shared[I].Key, Shared[I].Moved) then
        begin
          if Change.Names = nil then
          begin
            Change.OtherFile:= Followers[I].FDraft.FileName;
            Change.OtherId:= Followers[I].FDraft.Id;
          end;
          TakeName(Change, Shared[I]);
          if Change.NewLine = '' then
            Change.NewLine:= FirstNewLine(View.FDraft.OldBody, View.FDraft.NewBody, Shared[I].Spelled);
        end;
      if Change.Names = nil then
        Continue;
      Change.FileName:= View.FDraft.FileName;
      Change.Id:= View.FDraft.Id;
      Result:= Result + [Change];
    end;
    if Shared <> nil then
      for var FileName: string in pUnreadable do
      begin
        var Change: TOrmSharedChange:= Default(TOrmSharedChange);
        Change.FileName:= FileName;
        Change.OtherFile:= Followers[0].FDraft.FileName;
        Change.OtherId:= Followers[0].FDraft.Id;
        for var Name: TChangedName in Shared do
          TakeName(Change, Name);
        Result:= Result + [Change];
      end;
  finally
    Views.Free;
  end;
end;

function OrmSetRefusalLine(const pTable, pUnitFile: string; const pUnits: TArray<string>;
  const pChanges: TArray<TOrmSharedChange>): string;
var
  Units  : TArray<string>;
  Reasons: TArray<string>;
  Ids    : TArray<string>;
  Lines  : TArray<string>;
  AnyUnreadable: Boolean;
begin
  AnyUnreadable:= False;
  for var FileName: string in pUnits do
    Units:= Units + [ExtractFileName(FileName)];
  for var Change: TOrmSharedChange in pChanges do
  begin
    var Name: string:= ExtractFileName(Change.FileName);
    if Change.Id = '' then
    begin
      AnyUnreadable:= True;
      Reasons:= Reasons + [Format('%s is refused (its own line says why) and may need the change of %s', [Name, string.Join(', ', Change.Names)])];
    end
    else
    begin
      Reasons:= Reasons + [Format('region %s of %s is kept and needs the change of %s', [Change.Id, Name, string.Join(', ', Change.Names)])];
      if not MatchText(Change.Id, Ids) then
        Ids:= Ids + [Change.Id];
      if (Change.NewLine <> '') and (Length(Lines) < LINES_SHOWN) then
        Lines:= Lines + [Format('region %s of %s: %s', [Change.Id, Name, Change.NewLine])];
    end;
  end;
  var First: TOrmSharedChange:= pChanges[0];
  Result:= Format('%s' + SET_MARK + '%s is left unchanged (%s): %s, as region %s of %s does (%s); a part of the set alone would not ' +
    'compile or would load or save wrong values.', [pUnitFile, pTable, string.Join(', ', Units), string.Join('; ', Reasons), First.OtherId,
    ExtractFileName(First.OtherFile), string.Join(', ', First.Names)]);
  if AnyUnreadable then
    Result:= Result + ' Settle the refused unit and run again.';
  if Ids = nil then
    Exit;
  Result:= Result + ' Either write the generated lines about it into the kept region by hand and run again';
  if Lines <> nil then
    Result:= Result + ' (e.g. ' + string.Join('; ', Lines) + ')';
  Result:= Result + Format(', or give up the hand code there: --table %s --overwrite-edited %s', [pTable, string.Join(',', Ids)]);
end;

function IsOrmSetRefusal(const pLine: string): Boolean;
begin
  Result:= pLine.Contains(SET_MARK);
end;

function IsOrmUnitRefusal(const pLine: string): Boolean;
begin
  Result:= pLine.Contains(UNIT_MARK);
end;

function OrmGoneMembers(const pDrafts: TArray<TOrmRegionDraft>; const pUnitTexts: TArray<string>): TArray<string>;
var
  After : TFacts;
  Before: TFacts;
begin
  Result:= nil;
  { most runs change no declaration: ask the texts only then }
  After:= nil;
  try
    for var Draft: TOrmRegionDraft in pDrafts do
    begin
      if Draft.Kept or (Draft.OldBody = Draft.NewBody) then
        Continue;
      Before:= TFacts.Create(Draft.OldBody);
      try
        for var Key: string in Before.FValues.Keys do
        begin
          if CharInSet(Key[1], POSITIONAL) then
            Continue;
          if After = nil then
            After:= TFacts.Create(string.Join(#13#10, pUnitTexts));
          if (After.ValueOf(Key) = '') and not MatchText(NameOf(Key), Result) then
            Result:= Result + [Before.FSpelled[Key]];
        end;
      finally
        Before.Free;
      end;
    end;
  finally
    After.Free;
  end;
end;

{ the names region 1 of the unit declares, as they are written; nil when the regions cannot be read }
function DeclaredFields(const pText, pCode: string; const pRegionIds: TArray<string>): TArray<string>;
const
  FIELDS_REGION = '1';
var
  Regions: TArray<TDlfrRegion>;
begin
  Result:= nil;
  if ReadOrmRegions(pText, pRegionIds, Regions) <> '' then
    Exit;
  var Declaration: TRegEx:= TRegEx.Create(PAT_FIELD);
  for var Region: TDlfrRegion in Regions do
    if Region.Id = FIELDS_REGION then
      for var M: TMatch in Declaration.Matches(Copy(pCode, Region.Body.First, Region.Body.Last - Region.Body.First)) do
        for var Name: string in M.Groups[1].Value.Split([',']) do
          Result:= Result + [Name.Trim];
end;

procedure OrmListInitializeGaps(const pFile, pText, pIdent: string; const pRegionIds: TArray<string>; pOut: TStrings);
const
  { the method up to the next method of a class; %s = the class }
  PAT_INITIALIZE = '(?ims)^[ \t]*procedure\s+%s\.Initialize\s*;.*?(?=^[ \t]*(?:class\s+)?(?:procedure|function|constructor|destructor|operator)\s+\w+\.|\z)';
  { %0:s = the field without its f }
  PAT_SETS = '(?i)(?<!\w)(?:(?<!&)%0:s\s*:=|f%0:s\s*(?::=|[.\[]))|[(,]\s*(?:Self\s*\.\s*)?&?f%0:s\s*[,)]';
begin
  var Code: string:= CodeOnly(pText);
  var ClassId: string:= 'Tmc' + pIdent;
  var Method: TMatch:= TRegEx.Match(Code, Format(PAT_INITIALIZE, [ClassId]));
  if not Method.Success then
    Exit;
  var Missing: TArray<string>:= nil;
  for var Field: string in DeclaredFields(pText, Code, pRegionIds) do
    if not TRegEx.IsMatch(Method.Value, Format(PAT_SETS, [Field.Substring(1)])) then
      Missing:= Missing + [Field];
  if Length(Missing) = 0 then
    Exit;
  var LineNo: Integer:= Copy(Code, 1, Method.Index).CountChar(#10) + 1;
  pOut.Add(Format('%s%s(%d): Initialize of %s does not set %s: an object that is used again keeps the old value there; region 3 was left as it is, '
    + 'so set each field by hand or settle what is skipped for this table', [ORM_HAND_CODE_PREFIX, pFile, LineNo, ClassId, string.Join(', ', Missing)]));
end;

type
  TCopyMethod = record
    Name, RegionId, Pattern: string;
  end;
const
  COPY_METHODS: array [0 .. 1] of TCopyMethod = (
    (Name: 'Assign'; RegionId: '4'; Pattern: '(?im)^[ \t]*f(\w+)[ \t]*:=[ \t]*&?\1[ \t]*;'),
    (Name: 'AssignTo'; RegionId: '6'; Pattern: '(?im)^[ \t]*&?(\w+)[ \t]*:=[ \t]*f\1[ \t]*;'));
  { the method up to the next method of a class; %0:s = the class, %1:s = the method }
  PAT_METHOD_OF = '(?ims)^[ \t]*procedure\s+%0:s\.%1:s\s*\(\s*\w+\s*:\s*(?:System\.Classes\.)?TPersistent\s*\).*?' +
    '(?=^[ \t]*(?:class\s+)?(?:procedure|function|constructor|destructor|operator)\s+\w+\.|\z)';

{ the columns the method of pClass copies onto themselves, and its line; pCode = CodeOnly of the unit }
function SelfCopied(const pCode, pClass: string; const pCopying: TCopyMethod; out pLine: Integer): TArray<string>;
begin
  Result:= nil;
  pLine:= 0;
  var Method: TMatch:= TRegEx.Match(pCode, Format(PAT_METHOD_OF, [pClass, pCopying.Name]));
  if not Method.Success then
    Exit;
  for var Line: TMatch in TRegEx.Matches(Method.Value, pCopying.Pattern) do
    Result:= Result + [Line.Groups[1].Value];
  pLine:= Copy(pCode, 1, Method.Index).CountChar(#10) + 1;
end;

procedure OrmListSelfCopies(const pFile, pText, pIdent: string; pOut: TStrings);
begin
  var Code: string:= CodeOnly(pText);
  var ClassId: string:= 'Tmc' + pIdent;
  for var Copying: TCopyMethod in COPY_METHODS do
  begin
    var LineNo: Integer;
    var Columns: TArray<string>:= SelfCopied(Code, ClassId, Copying, LineNo);
    if Columns = nil then
      Continue;
    pOut.Add(Format('%s%s(%d): %s.%s copies the object onto itself, the other object does not get %s: region %s was left as it is, so '
      + 'settle what is skipped for this table or let --overwrite-edited %6:s write the region', [ORM_HAND_CODE_PREFIX, pFile,
      LineNo, ClassId, Copying.Name, string.Join(', ', Columns), Copying.RegionId]));
  end;
end;

const
  { the command is opened and its first row read, with no Fetch between }
  PAT_UNFETCHED = '(?is)\bF?CmdNextID\s*\.\s*Open\s*;(?:(?!\bFetch|\bend\s*;).)*?\bF?CmdNextID\s*\.\s*Define\s*\.\s*Rows\s*\[';

function OrmUnfetchedNumberUnits(const pDirs: TArray<string>): TArray<string>;
var
  Found: TStringList;
begin
  var Unfetched: TRegEx:= TRegEx.Create(PAT_UNFETCHED);
  Found:= TStringList.Create(TDuplicates.dupIgnore, {Sorted=}True, {CaseSensitive=}False);
  try
    for var Dir: string in pDirs do
      if (Dir <> '') and TDirectory.Exists(Dir) then
        for var FileName: string in TDirectory.GetFiles(ExpandFileName(Dir), '*.pas', TSearchOption.soAllDirectories) do
        begin
          if (Found.IndexOf(FileName) >= 0) or ContainsText(FileName, SKIP_DIRS[0]) or ContainsText(FileName, SKIP_DIRS[1]) then
            Continue;
          var Text: string:= ReadSourceFileText(FileName);
          if ContainsText(Text, 'CmdNextID') and Unfetched.IsMatch(CodeOnly(Text)) then
            Found.Add(FileName);
        end;
    Result:= Found.ToStringArray;
  finally
    Found.Free;
  end;
end;

function OrmTryRepairNumber(const pText: string; out pNewText: string; out pFixes: TArray<string>): Boolean;
const
  { groups: 1 the command, 2 what stands between the two statements, 3 the variable }
  PAT_STATEMENTS = '(?i)\b(F?CmdNextID)\s*\.\s*Open\s*;(\s*)\b(\w+)\s*:=\s*\1\s*\.\s*Define\s*\.\s*Rows\s*\[\s*0\s*\]\s*\.\s*GetData\s*\(\s*0\s*\)\s*;';
  PAT_FIELDS: array [0 .. 1] of string = ('(?i)\bFThreadStorage\s*:\s*IThreadStorage\b', '(?i)\bfGenName\s*:\s*string\b');
  { the comments the generator wrote behind the two statements }
  PAT_COMMENT_OPEN = '//\s*2\. Execute the prepared command[ \t]*';
  PAT_COMMENT_READ = '\A([ \t]*)//\s*3\. Direct engine access for maximum speed';
begin
  Result:= False;
  pNewText:= pText;
  pFixes:= nil;
  var Code: string:= CodeOnly(pText);
  for var Field: string in PAT_FIELDS do
    if not TRegEx.IsMatch(Code, Field) then
      Exit;
  var Places: TMatchCollection:= TRegEx.Matches(Code, PAT_STATEMENTS);
  var CommentOpen: TRegEx:= TRegEx.Create(PAT_COMMENT_OPEN);
  var CommentRead: TRegEx:= TRegEx.Create(PAT_COMMENT_READ);
  { from the last one on, so the positions before it stay right }
  for var I: Integer:= Places.Count - 1 downto 0 do
  begin
    var Place: TMatch:= Places[I];
    var Head: string:= Copy(pText, 1, Place.Index - 1);
    var Between: string:= CommentOpen.Replace(Copy(pText, Place.Groups[2].Index, Place.Groups[2].Length), '').Trim;
    if Between <> '' then
      Between:= Between + sLineBreak + StringOfChar(' ', Head.Length - Head.LastIndexOf(#10) - 1);
    pNewText:= Head + Between + Place.Groups[3].Value + ':= ' + ORM_DRAW_NUMBER +
      CommentRead.Replace(Copy(pNewText, Place.Index + Place.Length, MaxInt), '$1' + ORM_DRAW_COMMENT);
    pFixes:= [Format('line %d: the number is drawn with NextSequence; the row of %s was read before it was fetched',
      [Head.CountChar(#10) + 1, Place.Groups[1].Value])] + pFixes;
  end;
  Result:= pFixes <> nil;
end;

procedure OrmNameUnfetchedNumbers(const pFiles: TArray<string>; const pAdvice: string; pOut: TStrings);
begin
  if pFiles = nil then
    Exit;
  var Code: string:= CodeOnly(ReadSourceFileText(pFiles[0]));
  var Place: TMatch:= TRegEx.Match(Code, PAT_UNFETCHED);
  var Others: string:= if Length(pFiles) > 1 then Format('; the same in %d other unit(s)', [Length(pFiles) - 1]) else '';
  pOut.Add(Format('%s%s(%d): NextID reads the number before the command has fetched it and ends in an access violation%s: %s', [ORM_HAND_CODE_PREFIX,
    pFiles[0], Copy(Code, 1, Place.Index + Place.Length).CountChar(#10) + 1, Others, pAdvice]));
end;

procedure OrmListOtherSelfCopies(const pDirs, pDone, pRepoTables, pRunTables: TArray<string>; pOut: TStrings);
const
  PAT_CLASSES = '(?im)^[ \t]*procedure\s+Tmc(\w+)\.Assign(?:To)?\s*\(';
var
  Seen: TStringList;
  LeftOut: TArray<string>;  { the classes whose table is not in this run }

  { why update-orm did not change the class Tmc<pIdent> of the file; '' = its table was left out with --table }
  function Reason(const pFile, pIdent: string): string;
  begin
    var UnitName: string:= TPath.GetFileNameWithoutExtension(pFile);
    if not IsValidIdent(UnitName, True) then
      Exit('the name of the file is no unit name, it looks like a copy; delete it or repair it by hand');
    if not MatchText(pIdent, pRepoTables) then
      Exit('the repository has no table ' + pIdent + '; repair it by hand');
    if not MatchText(pIdent, pRunTables) then
      Exit('');
    Result:= if SameText(UnitName, 'u' + pIdent) then 'the table is skipped, see above, or the unit is not in --code-dir'
      else 'it is not the unit u' + pIdent + ' of the table; repair it by hand';
  end;

  procedure One(const pFile: string);
  begin
    var Text: string:= ReadSourceFileText(pFile);
    if not TRegEx.IsMatch(Text, PAT_CLASSES) then
      Exit;
    var Code: string:= CodeOnly(Text);
    var Idents: TArray<string>:= nil;
    for var Found: TMatch in TRegEx.Matches(Code, PAT_CLASSES) do
      if not MatchText(Found.Groups[1].Value, Idents) then
        Idents:= Idents + [Found.Groups[1].Value];
    for var Ident: string in Idents do
    begin
      var Names: string:= '';
      var FirstLine: Integer:= 0;
      for var Copying: TCopyMethod in COPY_METHODS do
      begin
        var LineNo: Integer;
        if SelfCopied(Code, 'Tmc' + Ident, Copying, LineNo) = nil then
          Continue;
        Names:= Names + (if Names = '' then '' else ' and ') + 'Tmc' + Ident + '.' + Copying.Name;
        FirstLine:= if FirstLine = 0 then LineNo else Min(FirstLine, LineNo);
      end;
      var Why: string:= if Names = '' then '' else Reason(pFile, Ident);
      if Why <> '' then
        pOut.Add(Format('%s%s(%d): %s: the object is copied onto itself, the other object gets nothing; update-orm does not change this file: %s',
          [ORM_HAND_CODE_PREFIX, pFile, FirstLine, Names, Why]))
      else if Names <> '' then
        LeftOut:= LeftOut + [Format('%s(%d): %s: the object is copied to itself, the other object gets nothing. --table leaves the table of %s out of this run: ' +
          'run update-orm for it too', [pFile, FirstLine, Names, Ident])];
    end;
  end;

begin
  LeftOut:= nil;
  Seen:= TStringList.Create(TDuplicates.dupIgnore, {Sorted=}True, {CaseSensitive=}False);
  try
    for var Done: string in pDone do
      Seen.Add(ExpandFileName(Done));
    for var Dir: string in pDirs do
      if (Dir <> '') and TDirectory.Exists(Dir) then
        for var FileName: string in TDirectory.GetFiles(ExpandFileName(Dir), '*.pas', TSearchOption.soAllDirectories) do
          if (Seen.IndexOf(FileName) < 0) and not ContainsText(FileName, SKIP_DIRS[0]) and not ContainsText(FileName, SKIP_DIRS[1]) then
          begin
            Seen.Add(FileName);
            One(FileName);
          end;
    if LeftOut <> nil then
      pOut.Add(LeftOut[0] + (if Length(LeftOut) > 1 then Format('; the same in %d other class(es)', [Length(LeftOut) - 1]) else ''));
  finally
    Seen.Free;
  end;
end;

{ TOrmHandCodeScan }

const
  { %s = the member }
  PAT_DECLARES = '(?i)\bprocedure\s+(?:\w+\.)?%s\b';
  PAT_USE = '(?i)(?:\b(\w+)|\))\s*\.\s*&?%s\b(?!\s*:(?!=))';
  PAT_BARE = '(?i)(?<![\w.&])%s\b';
  { a cast that ends right before the use }
  PAT_CAST_CALL = '(?i)\b((?:Tmc|Imc)\w+)\s*\(\s*[^()]*\)$';
  PAT_CAST_AS = '(?i)\bas\s+([\w.]+)\s*\)$';
  { %s = the variable; the last match above a use is its declaration }
  PAT_TYPED = '(?i)(?<![\w.])%s\s*(?:,\s*\w+\s*)*(?::(?!=)\s*([\w.]+)|:=\s*((?:Tmc)\w+)\s*(?:\.\s*Create\b|\())';
  PAT_METHOD = '(?im)^[ \t]*(?:class\s+)?(?:procedure|function|constructor|destructor|operator)\s+(\w+)\.';
  PAT_PARENT = '(?i)\b(\w+)\s*=\s*class\s*(?:abstract\s*|sealed\s*)?\(\s*([\w.]+)';
  ROW_PREFIX_LENGTH = Length('Tmc');
  PARENT_STEPS = 16;
  SELF_NAME = 'Self';

{ the table identifier of Tmc<T> / Imc<T>; '' for another type }
function TableOfType(const pType: string): string;
begin
  var Name: string:= pType.Substring(pType.LastIndexOf('.') + 1);
  Result:= if MatchText(Name.Substring(0, ROW_PREFIX_LENGTH), ['Tmc', 'Imc']) then Name.Substring(ROW_PREFIX_LENGTH).ToUpper else '';
end;

type
  { one file while it is scanned }
  TCodeFile = record
    Code: string;
    { class name -> parent name, of the classes the file declares }
    Parents: TDictionary<string, string>;
    { the table of a type, a descendant declared in the file included; '' = none }
    function TableOf(const pType: string): string;
    { offset (1-based) and class of the method the offset is in; 0 = none }
    function MethodAt(pAt: Integer; out pClass: string): Integer;
    { the type of the name a use at pAt has before its dot; '' = not declared above }
    function TypeOf(const pName: string; pAt: Integer): string;
  end;

function TCodeFile.TableOf(const pType: string): string;
begin
  var Name: string:= pType;
  for var Step: Integer:= 1 to PARENT_STEPS do
  begin
    Result:= TableOfType(Name);
    if (Result <> '') or not Parents.TryGetValue(Name.ToLower, Name) then
      Exit;
  end;
end;

function TCodeFile.MethodAt(pAt: Integer; out pClass: string): Integer;
begin
  Result:= 0;
  pClass:= '';
  for var M: TMatch in TRegEx.Matches(Code, PAT_METHOD) do
  begin
    if M.Index > pAt then
      Break;
    Result:= M.Index;
    pClass:= M.Groups[1].Value;
  end;
end;

function TCodeFile.TypeOf(const pName: string; pAt: Integer): string;
begin
  Result:= '';
  if SameText(pName, SELF_NAME) then
  begin
    MethodAt(pAt, Result);
    Exit;
  end;
  for var M: TMatch in TRegEx.Matches(Copy(Code, 1, pAt - 1), Format(PAT_TYPED, [pName])) do
    Result:= if M.Groups[1].Length > 0 then M.Groups[1].Value else M.Groups[2].Value;
end;

constructor TOrmHandCodeScan.Create(const pRegionIds: TArray<string>);
begin
  inherited Create;
  FRegionIds:= pRegionIds;
  FGone:= TDictionary<string, TArray<string>>.Create;
  FRetyped:= TDictionary<string, TArray<TOrmTypeChange>>.Create;
  FTexts:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  FFiles:= TStringList.Create;
  FFiles.Sorted:= True;
  FFiles.Duplicates:= dupIgnore;
end;

destructor TOrmHandCodeScan.Destroy;
begin
  FFiles.Free;
  FTexts.Free;
  FRetyped.Free;
  FGone.Free;
  inherited Destroy;
end;

procedure TOrmHandCodeScan.AddTable(const pIdent: string; const pMembers, pUnitTexts: TArray<string>);
begin
  var Members: TArray<string>:= pMembers;
  var Declared: Boolean:= False;
  for var Text: string in pUnitTexts do
    Declared:= Declared or TRegEx.IsMatch(CodeOnly(Text), Format(PAT_DECLARES, [ASSIGNI_NAME]));
  if not Declared and not MatchText(ASSIGNI_NAME, Members) then
    Members:= Members + [ASSIGNI_NAME];
  FGone.AddOrSetValue(pIdent.ToUpper, Members);
end;

procedure TOrmHandCodeScan.AddRetyped(const pIdent: string; const pChanges: TArray<TOrmTypeChange>);
begin
  var Retyped: TArray<TOrmTypeChange>:= nil;
  for var Change: TOrmTypeChange in pChanges do
    if (Change.OldType <> '') and (Change.NewType <> '') then
      Retyped:= Retyped + [Change];
  if Retyped <> nil then
    FRetyped.AddOrSetValue(pIdent.ToUpper, Retyped);
end;

procedure TOrmHandCodeScan.AddText(const pFile, pText: string);
begin
  FTexts.AddOrSetValue(ExpandFileName(pFile), pText);
end;

procedure TOrmHandCodeScan.AddFolder(const pDir: string);
begin
  if (pDir = '') or not TDirectory.Exists(pDir) then
    Exit;
  for var FileName: string in TDirectory.GetFiles(ExpandFileName(pDir), '*.pas', TSearchOption.soAllDirectories) do
    if IsValidIdent(TPath.GetFileNameWithoutExtension(FileName), True) and not ContainsText(FileName, SKIP_DIRS[0]) and
      not ContainsText(FileName, SKIP_DIRS[1]) then
      FFiles.Add(FileName);
end;

{ the code of a unit with comments, literals and the generated region bodies blanked; offsets and lines stay }
function TOrmHandCodeScan.HandText(const pText: string): string;  // dl:ok method-order@4aed -- REVIEWED 2026-12-24 SELFLZ26: beside the scan that calls it
var
  Regions: TArray<TDlfrRegion>;
begin
  Result:= CodeOnly(pText);
  if not pText.Contains('$REGION') or (ReadOrmRegions(pText, FRegionIds, Regions) <> '') then
    Exit;
  for var Region: TDlfrRegion in Regions do
    for var I: Integer:= Region.Body.First to Region.Body.Last - 1 do
      if not CharInSet(Result[I], [#13, #10]) then
        Result[I]:= ' ';
end;

function TOrmHandCodeScan.IsGone(const pTable, pMember: string): Boolean;
var
  Members: TArray<string>;
begin
  { a table this run did not read: only AssignI is known to be gone, and only when nothing declares it }
  Result:= if FGone.TryGetValue(pTable, Members) then MatchText(pMember, Members) else SameText(pMember, ASSIGNI_NAME) and not FAnyAssignI;
end;

function TOrmHandCodeScan.IsRetyped(const pTable, pMember: string; out pChange: TOrmTypeChange): Boolean;
var
  Changes: TArray<TOrmTypeChange>;
begin
  Result:= False;
  if FRetyped.TryGetValue(pTable, Changes) then
    for var Change: TOrmTypeChange in Changes do
      if SameText(Change.Name, pMember) then
      begin
        pChange:= Change;
        Exit(True);
      end;
end;

procedure TOrmHandCodeScan.ScanFile(const pFile: string; pOut: TStrings);
var
  Source: TCodeFile;
  Hits: TStringList;

  procedure Hit(pAt: Integer; const pMember, pOwner: string);
  begin
    var LineNo: Integer:= 1;
    for var I: Integer:= 1 to pAt - 1 do
      if Source.Code[I] = #10 then
        Inc(LineNo);
    var Change: TOrmTypeChange;
    var What: string:= if IsRetyped(Source.TableOf(pOwner), pMember, Change) then
      Format('uses %s of %s, which was %s and is %s now%s', [pMember, pOwner, Change.OldType, Change.NewType, ORM_HAND_CODE_CHECK])
    else if SameText(pMember, ASSIGNI_NAME) then
      Format('calls AssignI of %s, which is no longer generated: change it to Assign', [pOwner])
    else
      Format('uses %s of %s, which is no longer generated: change or remove the use', [pMember, pOwner]);
    var Entry: string:= Format('%.8d %s%s(%d): %s', [LineNo, ORM_HAND_CODE_PREFIX, pFile, LineNo, What]);
    if Hits.IndexOf(Entry) < 0 then
      Hits.Add(Entry);
  end;

  function IsChanged(const pTable, pMember: string): Boolean;
  begin
    var Change: TOrmTypeChange;
    Result:= (pTable <> '') and (IsGone(pTable, pMember) or IsRetyped(pTable, pMember, Change));
  end;

  { X.Member, Tmc<T>(X).Member, (X as Tmc<T>).Member }
  procedure Dotted(const pMember: string);
  begin
    for var M: TMatch in TRegEx.Matches(Source.Code, Format(PAT_USE, [pMember])) do
    begin
      var Owner: string:= '';
      { an index into Groups is valid only for a group that took part }
      if (M.Groups.Count > 1) and (M.Groups[1].Length > 0) then
      begin
        Owner:= Source.TypeOf(M.Groups[1].Value, M.Index);
        if (Owner = '') and SameText(pMember, ASSIGNI_NAME) and not FAnyAssignI then
        begin
          Hit(M.Index + M.Length - 1, pMember, M.Groups[1].Value);
          Continue;
        end;
      end
      else
      begin
        var Before: string:= Copy(Source.Code, 1, M.Index);
        Before:= Before.Substring(Before.LastIndexOf(';') + 1);
        for var Pattern: string in [PAT_CAST_CALL, PAT_CAST_AS] do
        begin
          var Cast: TMatch:= TRegEx.Match(Before, Pattern);
          if Cast.Success then
            Owner:= Cast.Groups[1].Value;
        end;
      end;
      var Table: string:= Source.TableOf(Owner);
      if IsChanged(Table, pMember) then
        Hit(M.Index + M.Length - 1, pMember, Owner);
    end;
  end;

  { Member alone, in a method of the class or of a descendant }
  procedure Bare(const pMember: string);
  begin
    for var M: TMatch in TRegEx.Matches(Source.Code, Format(PAT_BARE, [pMember])) do
    begin
      var Owner: string;
      var From: Integer:= Source.MethodAt(M.Index, Owner);
      if From = 0 then
        Continue;
      var Table: string:= Source.TableOf(Owner);
      { a parameter or variable of the same name, declared in the method }
      if IsChanged(Table, pMember) and
        not TRegEx.IsMatch(Copy(Source.Code, From, M.Index - From + M.Length + 1), '(?i)\b' + pMember + '\s*(?:,[\w\s,]*)?:(?!=)') then
        Hit(M.Index, pMember, Owner);
    end;
  end;

var
  Text: string;
begin
  if not FTexts.TryGetValue(pFile, Text) then
    Text:= ReadSourceFileText(pFile);
  var Members: TArray<string>:= nil;
  { nearly every table lost AssignI and nothing else; that one is asked for once, below }
  for var Gone: TPair<string, TArray<string>> in FGone do
    if ((Length(Gone.Value) > 1) or ((Gone.Value <> nil) and not SameText(Gone.Value[0], ASSIGNI_NAME))) and
      ContainsText(Text, 'mc' + Gone.Key) then
      for var Member: string in Gone.Value do
        if not MatchText(Member, Members) and ContainsText(Text, Member) then
          Members:= Members + [Member];
  for var Retyped: TPair<string, TArray<TOrmTypeChange>> in FRetyped do
    if ContainsText(Text, 'mc' + Retyped.Key) then
      for var Change: TOrmTypeChange in Retyped.Value do
        if not MatchText(Change.Name, Members) and ContainsText(Text, Change.Name) then
          Members:= Members + [Change.Name];
  if ContainsText(Text, ASSIGNI_NAME) and not MatchText(ASSIGNI_NAME, Members) then
    Members:= Members + [ASSIGNI_NAME];
  if Members = nil then
    Exit;
  Hits:= TStringList.Create;
  Source.Parents:= TDictionary<string, string>.Create;
  try
    Source.Code:= HandText(Text);
    for var M: TMatch in TRegEx.Matches(Source.Code, PAT_PARENT) do
      Source.Parents.AddOrSetValue(M.Groups[1].Value.ToLower, M.Groups[2].Value);
    for var Member: string in Members do
    begin
      Dotted(Member);
      Bare(Member);
    end;
    Hits.Sort;
    for var Entry: string in Hits do
      pOut.Add(Entry.Substring(Entry.IndexOf(' ') + 1));
  finally
    Source.Parents.Free;
    Hits.Free;
  end;
end;

procedure TOrmHandCodeScan.Run(pOut: TStrings);
begin
  for var Pair: TPair<string, string> in FTexts do
    if not FAnyAssignI and ContainsText(Pair.Value, ASSIGNI_NAME) then
      FAnyAssignI:= TRegEx.IsMatch(CodeOnly(Pair.Value), Format(PAT_DECLARES, [ASSIGNI_NAME]));
  for var FileName: string in FFiles do
    if not FAnyAssignI and not FTexts.ContainsKey(FileName) then
    begin
      var Text: string:= ReadSourceFileText(FileName);
      if ContainsText(Text, ASSIGNI_NAME) then
        FAnyAssignI:= TRegEx.IsMatch(CodeOnly(Text), Format(PAT_DECLARES, [ASSIGNI_NAME]));
    end;
  for var FileName: string in FFiles do
    ScanFile(FileName, pOut);
end;

end.