unit DRagLint.FieldRepo.CalcPlace;

{ drag-lint 2.13.1 -- lane CALCORDER314: where the generated region of an OnCalcFields handler has to stand.

  The dataset clears every calculated field before the handler runs, so a statement that reads a field the region sets must
  come after the region, and a statement that sets a field the region reads must come before it. The handler is cut into its
  top-level statements; of each one the text says which fields it reads and which it sets: through the component, through
  FieldByName / DataSet['X'], and through the routines of the unit it calls. The region goes to the LAST place that is right,
  so without a reader it stays at the end of the handler, where it always was.

  When one statement needs the region before it and another one, further down or the same, needs it behind, no single place
  is right: the answer is a reason with the lines, and nothing is written. What a call does that the unit does not show
  (inherited code, a routine of another unit that gets the dataset) is not known: the region goes before it when it can, and
  a note says so. A routine of another unit that gets neither the dataset, a field nor the form is taken as one that reads
  none of the fields. }

interface

type
  /// <summary>A persistent field of the dataset.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFrPlaceField = record
    /// <summary>Component name.</summary>
    Component: string;
    /// <summary>What FieldByName gets.</summary>
    FieldName: string;
    /// <summary>True for a calculated field.</summary>
    IsCalc: Boolean;
  end;

  /// <summary>The generated code of one field, macros expanded.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFrPlaceBlock = record
    /// <summary>Component name of the field it calculates.</summary>
    Component: string;
    /// <summary>The statements.</summary>
    Code: string;
  end;

  /// <summary>A handler and what is generated into it.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFrPlaceJob = record
    /// <summary>Qualified method, e.g. TfrmOrders.tblOrdersCalcFields.</summary>
    Method: string;
    /// <summary>The dataset component.</summary>
    Dataset: string;
    /// <summary>The persistent fields of the dataset.</summary>
    Fields: TArray<TFrPlaceField>;
    /// <summary>The generated blocks in the order they run.</summary>
    Blocks: TArray<TFrPlaceBlock>;
  end;

  /// <summary>The unit text without the region, and where the region stood.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFrPlaceText = record
    /// <summary>The unit text without the region of the job; 7-bit ASCII.</summary>
    Text: string;
    /// <summary>1-based offset in Text where the region stood; 0 = there is none yet.</summary>
    Current: Integer;
    /// <summary>Lines the region had: added to the line numbers of messages behind Current.</summary>
    Lines: Integer;
  end;

  /// <summary>Where the region belongs.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFrPlace = record
    /// <summary>True: the region stands where it can stay.</summary>
    Keep: Boolean;
    /// <summary>1-based offset of the statement the region goes before; 0 = the end of the handler.</summary>
    Position: Integer;
    /// <summary>'' or why no place is right.</summary>
    Reason: string;
    /// <summary>What a reader should know.</summary>
    Notes: TArray<string>;
  end;

/// <summary>Finds the place of the generated region in an OnCalcFields handler.</summary>
/// <param name="pText">The unit without the region, and where the region stood.</param>
/// <param name="pJob">The handler, the fields and the generated blocks.</param>
/// <returns>Keep for a region that stands right (also one a person put inside a statement); else Position, or a Reason.
/// A handler that is not in the unit or does not parse gives Position 0 without a reason: the caller checks that.</returns>
/// <remarks>Pure text work, nothing is written. Line numbers in Reason and Notes are those of the unit with its region.</remarks>
function PlaceCalcRegion(const pText: TFrPlaceText; const pJob: TFrPlaceJob): TFrPlace;

/// <summary>Looks for calculated fields that need each other in the code of one whole OnCalcFields handler.</summary>
/// <param name="pCode">The statements, macros expanded.</param>
/// <param name="pDataset">The dataset component.</param>
/// <param name="pFields">Its persistent fields; a field the code names by text only counts too.</param>
/// <returns>'' or `calc cycle A -> B -> A`: A reads B before B has a value, and B is calculated from A later on. A field that
/// is read after its first assignment and set again is no cycle.</returns>
/// <remarks>Pure text work; the order of the text is taken as the order of the run.</remarks>
function CalcCodeCycle(const pCode, pDataset: string; const pFields: TArray<TFrPlaceField>): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  System.RegularExpressions,
  TreeSitter,
  TreeSitterLib,
  DRagLint.FieldRepo.HandlersRegions;

function tree_sitter_delphi13: PTSLanguage; cdecl; external 'tree-sitter-delphi13' delayed; // not from the parser unit: it uses the whole engine

const
  LF = #10;
  READ_CHUNK = 65536; // bytes per read of the parser
  N_PROC = 'defProc';
  N_BLOCK = 'block';
  KW_BEGIN = 'begin';
  KW_END = 'end';
  WORD_CHARS = ['A'..'Z', 'a'..'z', '0'..'9', '_'];
  WORD_STARTS = ['A'..'Z', 'a'..'z', '_'];
  BLANKS = [' ', #9, #13, #10];
  DIRECTIVES_INCLUDE: array[0..1] of string = ('I', 'INCLUDE');
  NAME_SELF = 'Self';
  NAME_DATASET = 'DataSet';
  NAME_ASSIGNED = 'Assigned';
  BY_NAME: array[0..1] of string = ('FieldByName', 'FindField');
  BY_INDEX: array[0..1] of string = ('FieldValues', 'Fields');
  { members of a field that set its value / that have nothing to do with it }
  SETTERS: array[0..7] of string = ('Clear', 'Assign', 'AssignValue', 'SetData', 'LoadFromFile', 'LoadFromStream', 'SetFieldType', 'SetBlobData');
  FIELD_NEUTRAL: array[0..29] of string = ('Visible', 'DisplayLabel', 'DisplayWidth', 'DisplayFormat', 'DisplayName', 'EditFormat', 'EditMask',
    'Tag', 'Name', 'FieldName', 'FullName', 'Alignment', 'Index', 'ReadOnly', 'Required', 'FieldKind', 'FieldNo', 'DataType', 'DataSize',
    'Size', 'Precision', 'Currency', 'Calculated', 'Lookup', 'Origin', 'DataSet', 'ClassName', 'ClassType', 'Owner', 'FocusControl');
  { members of the dataset that do not give the value of a field; the ones of BY_NAME / BY_INDEX are read where they stand }
  DATASET_NEUTRAL: array[0..33] of string = ('State', 'Active', 'IsEmpty', 'Eof', 'Bof', 'RecNo', 'RecordCount', 'RecordSize', 'Name', 'Tag', 'Owner',
    'ParamByName', 'Params', 'FindParam', 'SQL', 'Filter', 'Filtered', 'ControlsDisabled', 'DisableControls', 'EnableControls', 'FieldCount',
    'FieldDefs', 'Modified', 'CanModify', 'ClassName', 'ClassType', 'Connection', 'UpdateStatus', 'TableName', 'IndexFieldNames', 'IndexName',
    'Bookmark', 'DataSource', 'UpdateOptions');
  { words that start a statement and are no call of an unknown routine }
  KNOWN_STARTS: array[0..53] of string = ('begin', 'end', 'if', 'case', 'with', 'try', 'for', 'while', 'repeat', 'until', 'else', 'finally', 'except', 'on',
    'raise', 'goto', 'asm', 'var', 'const', 'exit', 'break', 'continue', 'abort', 'inc', 'dec', 'beep', 'setlength', 'freeandnil', 'assert',
    'delete', 'insert', 'str', 'val', 'include', 'exclude', 'fillchar', 'move', 'new', 'dispose', 'write', 'writeln', 'randomize', 'sleep',
    'showmessage', 'finalize', 'initialize', 'getmem', 'freemem', 'append', 'halt', 'outputdebugstring', 'inherited', 'self', 'result');
  STATEMENT_WORDS: array[0..8] of string = ('begin', 'then', 'else', 'do', 'try', 'finally', 'except', 'repeat', 'of');
  STATEMENT_ENDS: array[0..5] of string = ('end', 'else', 'until', 'except', 'finally', 'on');
  NO_COMPONENT = '''';  // in front of the name of a field the code names by text and that has no component
  CYCLE_TEXT = 'calc cycle ';
  PAT_PIECE_END = '(?i);|\belse\b';
  PAT_EXIT = '(?i)(?<![.&\w])Exit\b';
  PAT_ALIASES = '(?i)((?:\w+\s*,\s*)*\w+)\s*:\s*(?:\w+\s*\.\s*)*T\w*(?:DataSet|Query|Table|MemData|StoredProc)\w*';
  PAT_CAST_TAIL = '\G(?:\s+as\s+[\w.]+)?\s*\)\s*\.\s*(\w+)';
  PAT_CAST_HEAD = '(?i)(?:^|[^\w])(?:T\w+|)\s*\($';
  PAT_HEAD_NAME = '(?i)^\s*(?:class\s+)?(?:procedure|function|constructor|destructor|operator)\s+(?:\w+\s*(?:<[^>]*>)?\s*\.\s*)*(\w+)';
  PAT_PROPERTY = '(?i)\bproperty\s+(\w+)[^;]*';
  PAT_ACCESSOR = '(?i)\b(?:read|write)\s+(\w+)';

type
  { A piece of source: positions are those of Text, Code is the same text with comments and strings blanked. }
  TPart = record
    Text: string;
    Code: string;
    First: Integer;
    Last: Integer; // exclusive
    Aliases: TArray<string>; // names that stand for the dataset
  end;

  { What code does with the fields; components in upper case. }
  TEffects = record
    Reads: TArray<string>;
    Writes: TArray<string>;
    Passed: TArray<string>; // the field itself is handed on: Reads holds it too
    Unknown: string;        // '' or what cannot be seen
  end;

  TRoutine = record
    Name: string;
    Body: TPart;
  end;

  { A top-level statement with what follows it up to the next one. }
  TSegment = record
    First: Integer;
    Last: Integer;
    CanInsert: Boolean; // the region can go before it
    Effects: TEffects;
  end;

  TPlacer = class  // dl:ok high-response@08e6 -- one pass over one handler; splitting it would share all its state
  strict private
    FUnit: TFrPlaceText;
    FJob: TFrPlaceJob;
    FMain: TPart;           // the body of the handler, begin and end left out
    FScan: TPasScan;
    FRoutines: TArray<TRoutine>;
    FAccessors: TDictionary<string, TArray<string>>; // property -> its getter and setter
    FVisited: TList<Integer>;
    FSegments: TArray<TSegment>;
    FGenerated: TArray<string>;  // fields the region sets
    FInputs: TArray<string>;     // other fields it reads
    FChained: TArray<string>;    // generated fields another block reads
    FHasExit: Boolean;
    FBlockUnknown: string;
    FNeeds: TDictionary<string, TArray<string>>; // a field -> the fields its calculation reads
    FPieces: TArray<TEffects>;                   // statements in text order (AddNeeds)
    { ---- text ---- }
    class function NextPos(const pPart: TPart; pPos: Integer): Integer; static;
    class function PrevPos(const pPart: TPart; pPos: Integer): Integer; static;
    class function WordAt(const pPart: TPart; pPos: Integer): string; static;
    function WordBefore(const pPart: TPart; pPos: Integer): string;
    function IsAssigned(const pPart: TPart; pPos: Integer): Boolean;
    class function LiteralAt(const pPart: TPart; pPos: Integer; pOpen, pClose: Char; out pName: string; out pAfter: Integer): Boolean; static;
    function CallAround(const pPart: TPart; pPos: Integer): string;
    function ReceiverIsDataset(const pPart: TPart; pStart: Integer): Boolean;
    function IsAlias(const pPart: TPart; const pWord: string): Boolean;
    function IsStatementCall(const pPart: TPart; pStart, pAfter: Integer): Boolean;
    function LineOf(pPos: Integer): Integer;
    { ---- names ---- }
    function KeyOfComponent(const pName: string): string;
    function KeyOfField(const pName: string): string;
    function HasRoutine(const pName: string): Boolean;
    function NamesOf(const pKeys: TArray<string>): string;
    { ---- effects ---- }
    procedure Scan(const pPart: TPart; var pEffects: TEffects);
    procedure ReadWord(const pPart: TPart; pStart, pAfter: Integer; const pWord: string; var pEffects: TEffects);
    procedure UseField(const pPart: TPart; pStart, pAfter: Integer; const pKey: string; var pEffects: TEffects);
    procedure UseByName(const pPart: TPart; pStart, pAfter: Integer; pOpen, pClose: Char; const pWhat: string; var pEffects: TEffects);
    procedure UseDataset(const pPart: TPart; pStart, pAfter: Integer; const pWord: string; var pEffects: TEffects);
    class procedure UseMember(const pMember: string; var pEffects: TEffects); static;
    procedure CallRoutines(const pName: string; var pEffects: TEffects);
    function EffectsOf(const pPart: TPart): TEffects;
    { ---- the unit ---- }
    procedure CollectRoutines(const pNode: TTSNode);
    procedure CollectAccessors;
    function FindHandler(const pNode: TTSNode; out pBlock: TTSNode): Boolean;
    procedure ReadSegments(const pBlock: TTSNode);
    procedure ReadBlocks;
    { ---- the place ---- }
    function Behind(pIndex: Integer): Integer;
    function FindPlace: TFrPlace;
    function CheckCurrent(out pPlace: TFrPlace): Boolean;
    function PartOf(pFirst, pLast: Integer): TPart;
    { ---- cycles ---- }
    procedure AddNeeds(const pPart: TPart);
    procedure AddNeed(const pField, pInput: string);
    function PathTo(const pFrom, pTo: string): TArray<string>;
    function CycleText(const pPath: TArray<string>): string;
    function RegionCycle: string;
  public
    constructor Create(const pText: TFrPlaceText; const pJob: TFrPlaceJob);
    destructor Destroy; override;
    function Execute: TFrPlace;
    { The cycle in pCode, which is the whole code of the handler; '' = none. }
    function CodeCycle(const pCode: string): string;
  end;

function PlaceCalcRegion(const pText: TFrPlaceText; const pJob: TFrPlaceJob): TFrPlace;
var
  VPlacer: TPlacer;
begin
  VPlacer := TPlacer.Create(pText, pJob);
  try
    Result := VPlacer.Execute;
  finally
    VPlacer.Free;
  end;
end;

function CalcCodeCycle(const pCode, pDataset: string; const pFields: TArray<TFrPlaceField>): string;
var
  VPlacer: TPlacer;
  VJob: TFrPlaceJob;
begin
  VJob := Default(TFrPlaceJob);
  VJob.Dataset := pDataset;
  VJob.Fields := pFields;
  VPlacer := TPlacer.Create(Default(TFrPlaceText), VJob);
  try
    Result := VPlacer.CodeCycle(pCode);
  finally
    VPlacer.Free;
  end;
end;

function HasName(const pList: TArray<string>; const pName: string): Boolean;
var
  VName: string;
begin
  Result := False;
  for VName in pList do
    if SameText(VName, pName) then
      Exit(True);
end;

procedure AddName(var pList: TArray<string>; const pName: string);
begin
  if not HasName(pList, pName) then
    pList := pList + [pName];
end;

function Common(const pLeft, pRight: TArray<string>): TArray<string>;
var
  VName: string;
begin
  Result := nil;
  for VName in pLeft do
    if HasName(pRight, VName) then
      AddName(Result, VName);
end;

function AliasesIn(const pDeclarations: string): TArray<string>;
var
  VMatch: TMatch;
  VName: string;
begin
  Result := nil;
  for VMatch in TRegEx.Matches(pDeclarations, PAT_ALIASES) do
    for VName in VMatch.Groups[1].Value.Split([',']) do
      AddName(Result, Trim(VName));
end;

{ TPlacer }

constructor TPlacer.Create(const pText: TFrPlaceText; const pJob: TFrPlaceJob);
begin
  inherited Create;
  FUnit := pText;
  FJob := pJob;
  FAccessors := TDictionary<string, TArray<string>>.Create;
  FVisited := TList<Integer>.Create;
  FNeeds := TDictionary<string, TArray<string>>.Create;
  FScan := ScanPascal(pText.Text);
end;

destructor TPlacer.Destroy;
begin
  FNeeds.Free;
  FVisited.Free;
  FAccessors.Free;
  inherited;
end;

{ ---- text ---- }

{ The first character of the code at pPos or behind; Last = none. }
class function TPlacer.NextPos(const pPart: TPart; pPos: Integer): Integer;
begin
  Result := pPos;
  while (Result < pPart.Last) and CharInSet(pPart.Code[Result], BLANKS) do
    Inc(Result);
end;

{ The last character of the code at pPos or before it; 0 = none. }
class function TPlacer.PrevPos(const pPart: TPart; pPos: Integer): Integer;
begin
  Result := pPos;
  while (Result >= pPart.First) and CharInSet(pPart.Code[Result], BLANKS) do
    Dec(Result);
  if Result < pPart.First then
    Result := 0;
end;

class function TPlacer.WordAt(const pPart: TPart; pPos: Integer): string;
var
  VLast: Integer;
begin
  VLast := pPos;
  while (VLast < pPart.Last) and CharInSet(pPart.Code[VLast], WORD_CHARS) do
    Inc(VLast);
  Result := Copy(pPart.Code, pPos, VLast - pPos);
end;

{ The word that ends at or before pPos with only blanks between; '' = no word stands there. }
function TPlacer.WordBefore(const pPart: TPart; pPos: Integer): string;
var
  VLast, VFirst: Integer;
begin
  VLast := PrevPos(pPart, pPos);
  VFirst := VLast;
  while (VFirst >= pPart.First) and (VFirst > 0) and CharInSet(pPart.Code[VFirst], WORD_CHARS) do
    Dec(VFirst);
  Result := Copy(pPart.Code, VFirst + 1, VLast - VFirst);
end;

{ True when := stands at pPos. }
function TPlacer.IsAssigned(const pPart: TPart; pPos: Integer): Boolean;
begin
  Result := Copy(pPart.Code, NextPos(pPart, pPos), 2) = ':=';
end;

{ ('NAME') or ['NAME'] at pPos; pAfter = behind the closing one. }
class function TPlacer.LiteralAt(const pPart: TPart; pPos: Integer; pOpen, pClose: Char; out pName: string; out pAfter: Integer): Boolean;
var
  VMatch: TMatch;
begin
  VMatch := TRegEx.Create('\G\s*' + TRegEx.Escape(pOpen) + '\s*''((?:[^''\r\n]|'''')*)''\s*' + TRegEx.Escape(pClose)).Match(pPart.Text, pPos);
  Result := VMatch.Success;
  pName := '';
  pAfter := pPos;
  if Result then
  begin
    pName := VMatch.Groups[1].Value.Replace('''''', '''');
    pAfter := pPos + VMatch.Length;
  end;
end;

{ The name in front of the open bracket around pPos: `Foo` in Foo(1, X); '' = X is in no bracket of a call. }
function TPlacer.CallAround(const pPart: TPart; pPos: Integer): string;
var
  VPos, VDepth: Integer;
begin
  VDepth := 0;
  VPos := pPos - 1;
  while VPos >= pPart.First do
  begin
    case pPart.Code[VPos] of
      ')', ']': Inc(VDepth);
      '[': Dec(VDepth);
      ';': Exit('');
      '(':
        if VDepth = 0 then
          Exit(WordBefore(pPart, VPos - 1))
        else
          Dec(VDepth);
    end;
    Dec(VPos);
  end;
  Result := '';
end;

function TPlacer.IsAlias(const pPart: TPart; const pWord: string): Boolean;
begin
  Result := SameText(pWord, FJob.Dataset) or SameText(pWord, NAME_DATASET) or HasName(pPart.Aliases, pWord);
end;

{ Whether the member at pStart is one of the dataset, or may be: without a name in front it stands in a `with`. }
function TPlacer.ReceiverIsDataset(const pPart: TPart; pStart: Integer): Boolean;
var
  VDot, VFirst, VDepth: Integer;
  VMatch: TMatch;
begin
  VDot := PrevPos(pPart, pStart - 1);
  if (VDot = 0) or (pPart.Code[VDot] <> '.') then
    Exit(True);
  VFirst := VDot - 1;
  VDepth := 0;
  while (VFirst >= pPart.First) and ((VDepth > 0) or CharInSet(pPart.Code[VFirst], WORD_CHARS + ['.', ')'])) do
  begin
    if pPart.Code[VFirst] = ')' then
      Inc(VDepth)
    else if pPart.Code[VFirst] = '(' then
      Dec(VDepth);
    Dec(VFirst);
  end;
  Result := False;
  for VMatch in TRegEx.Matches(Copy(pPart.Code, VFirst + 1, VDot - VFirst - 1), '\w+') do
    if IsAlias(pPart, VMatch.Value) then
      Exit(True);
end;

{ `Name;` or `Name(...);` where a statement starts. }
function TPlacer.IsStatementCall(const pPart: TPart; pStart, pAfter: Integer): Boolean;
var
  VPos, VDepth: Integer;
begin
  VPos := PrevPos(pPart, pStart - 1);
  if (VPos > 0) and not CharInSet(pPart.Code[VPos], [';', ':']) and not MatchText(WordBefore(pPart, VPos), STATEMENT_WORDS) then
    Exit(False);
  VPos := NextPos(pPart, pAfter);
  if (VPos < pPart.Last) and (pPart.Code[VPos] = '(') then
  begin
    VDepth := 0;
    repeat
      if pPart.Code[VPos] = '(' then
        Inc(VDepth)
      else if pPart.Code[VPos] = ')' then
        Dec(VDepth);
      Inc(VPos);
    until (VDepth = 0) or (VPos >= pPart.Last);
    VPos := NextPos(pPart, VPos);
  end;
  Result := (VPos >= pPart.Last) or (pPart.Code[VPos] = ';') or MatchText(WordAt(pPart, VPos), STATEMENT_ENDS);
end;

{ The line in the unit as it is on disk. }
function TPlacer.LineOf(pPos: Integer): Integer;
var
  VI: Integer;
begin
  Result := if (FUnit.Current > 0) and (pPos >= FUnit.Current) then FUnit.Lines + 1 else 1;
  for VI := 1 to pPos - 1 do
    if FUnit.Text[VI] = LF then
      Inc(Result);
end;

{ ---- names ---- }

function TPlacer.KeyOfComponent(const pName: string): string;
var
  VField: TFrPlaceField;
begin
  Result := '';
  for VField in FJob.Fields do
    if SameText(VField.Component, pName) then
      Exit(UpperCase(VField.Component));
end;

function TPlacer.KeyOfField(const pName: string): string;
var
  VField: TFrPlaceField;
begin
  Result := '';
  for VField in FJob.Fields do
    if SameText(VField.FieldName, pName) then
      Exit(UpperCase(VField.Component));
end;

function TPlacer.HasRoutine(const pName: string): Boolean;
var
  VRoutine: TRoutine;
begin
  Result := False;
  for VRoutine in FRoutines do
    if SameText(VRoutine.Name, pName) then
      Exit(True);
end;

{ The components as the form writes them. }
function TPlacer.NamesOf(const pKeys: TArray<string>): string;
var
  VField: TFrPlaceField;
  VKey: string;
  VNames: TArray<string>;
begin
  VNames := nil;
  for VField in FJob.Fields do
    if HasName(pKeys, VField.Component) then
      VNames := VNames + [VField.Component];
  for VKey in pKeys do
    if VKey.StartsWith(NO_COMPONENT) then
      VNames := VNames + [VKey.Substring(1)];
  Result := string.Join(', ', VNames);
end;

{ ---- effects ---- }

{ Every routine of the unit with that name, in whatever class: which one runs is not decided here. }
procedure TPlacer.CallRoutines(const pName: string; var pEffects: TEffects);
var
  VI: Integer;
begin
  for VI := 0 to High(FRoutines) do
    if SameText(FRoutines[VI].Name, pName) and not FVisited.Contains(VI) then
    begin
      FVisited.Add(VI);
      Scan(FRoutines[VI].Body, pEffects);
    end;
end;

procedure TPlacer.UseField(const pPart: TPart; pStart, pAfter: Integer; const pKey: string; var pEffects: TEffects);
var
  VNext: Integer;
  VMember, VCall: string;
begin
  VNext := NextPos(pPart, pAfter);
  if (VNext < pPart.Last) and (pPart.Code[VNext] = '.') then
  begin
    VNext := NextPos(pPart, VNext + 1);
    VMember := WordAt(pPart, VNext);
    if MatchText(VMember, FIELD_NEUTRAL) then
      Exit;
    if MatchText(VMember, SETTERS) or IsAssigned(pPart, VNext + Length(VMember)) then
      AddName(pEffects.Writes, pKey)
    else
      AddName(pEffects.Reads, pKey);
    Exit;
  end;
  if (VNext < pPart.Last) and CharInSet(pPart.Code[VNext], ['=', '<', '>']) then
    Exit; // compared with nil or with another field object
  VCall := CallAround(pPart, pStart);
  if SameText(VCall, NAME_ASSIGNED) then
    Exit;
  AddName(pEffects.Reads, pKey);
  AddName(pEffects.Passed, pKey);
end;

{ FieldByName('X') and ['X']; pWhat names it in the message when the name is no literal. }
procedure TPlacer.UseByName(const pPart: TPart; pStart, pAfter: Integer; pOpen, pClose: Char; const pWhat: string; var pEffects: TEffects);
var
  VName, VKey: string;
  VAfter: Integer;
begin
  if not LiteralAt(pPart, pAfter, pOpen, pClose, VName, VAfter) then
  begin
    pEffects.Unknown := pWhat + ' names a field that only the run knows';
    Exit;
  end;
  VKey := KeyOfField(VName);
  if VKey = '' then
    VKey := NO_COMPONENT + UpperCase(VName);
  if pOpen = '(' then
    UseField(pPart, pStart, VAfter, VKey, pEffects)
  else if IsAssigned(pPart, VAfter) then
    AddName(pEffects.Writes, VKey)
  else
    AddName(pEffects.Reads, VKey);
end;

{ A member of the dataset that is no field access. }
class procedure TPlacer.UseMember(const pMember: string; var pEffects: TEffects);
begin
  if not MatchText(pMember, DATASET_NEUTRAL) and not MatchText(pMember, BY_NAME) and not MatchText(pMember, BY_INDEX) then
    pEffects.Unknown := pMember + ' of the dataset may reach every field';
end;

{ The dataset itself, or the form: a routine that gets it can reach every field. }
procedure TPlacer.UseDataset(const pPart: TPart; pStart, pAfter: Integer; const pWord: string; var pEffects: TEffects);  // dl:ok too-many-exit-points@d681 -- one guard per form of use, read top down
var
  VNext, VPrev: Integer;
  VCall: string;
  VCast: TMatch;
begin
  VNext := NextPos(pPart, pAfter);
  VPrev := PrevPos(pPart, pStart - 1);
  if VNext < pPart.Last then
    case pPart.Code[VNext] of
      '.':
        begin
          if not SameText(pWord, NAME_SELF) then
            UseMember(WordAt(pPart, NextPos(pPart, VNext + 1)), pEffects);
          Exit;
        end;
      '[':
        begin
          UseByName(pPart, pStart, VNext, '[', ']', pWord + '[..]', pEffects);
          Exit;
        end;
      '=', '<', '>': Exit;
    end;
  if MatchText(WordAt(pPart, VNext), ['do', 'is']) then
    Exit;
  if (VPrev > 0) and CharInSet(pPart.Code[VPrev], ['=', '>']) then
  begin
    if (pPart.Code[VPrev] = '>') or (pPart.Code[VPrev - 1] <> ':') then
      Exit; // compared
    if IsAlias(pPart, WordBefore(pPart, VPrev - 2)) then
      Exit; // D := DataSet, and D is followed like the dataset
  end;
  VCast := TRegEx.Create(PAT_CAST_TAIL).Match(pPart.Code, pAfter);
  if VCast.Success and TRegEx.IsMatch(Copy(pPart.Code, pPart.First, Max(0, VPrev - pPart.First + 1)), PAT_CAST_HEAD) then
  begin
    UseMember(VCast.Groups[1].Value, pEffects);
    Exit;
  end;
  VCall := CallAround(pPart, pStart);
  if not HasRoutine(VCall) and not SameText(VCall, NAME_ASSIGNED) then
    pEffects.Unknown := (if VCall = '' then 'the code hands on ' + pWord else VCall + ' gets ' + pWord) + ' and may read or set every field';
end;

procedure TPlacer.ReadWord(const pPart: TPart; pStart, pAfter: Integer; const pWord: string; var pEffects: TEffects);
var
  VKey: string;
  VAccessors: TArray<string>;
  VName: string;
  VPrev: Integer;
begin
  VKey := KeyOfComponent(pWord);
  if VKey <> '' then
  begin
    UseField(pPart, pStart, pAfter, VKey, pEffects);
    Exit;
  end;
  if MatchText(pWord, BY_NAME) then
  begin
    if ReceiverIsDataset(pPart, pStart) then
      UseByName(pPart, pStart, pAfter, '(', ')', pWord, pEffects);
    Exit;
  end;
  if MatchText(pWord, BY_INDEX) and (Copy(pPart.Code, NextPos(pPart, pAfter), 1) = '[') then
  begin
    if ReceiverIsDataset(pPart, pStart) then
      UseByName(pPart, pStart, pAfter, '[', ']', pWord + '[..]', pEffects);
    Exit;
  end;
  if IsAlias(pPart, pWord) or SameText(pWord, NAME_SELF) then
  begin
    UseDataset(pPart, pStart, pAfter, pWord, pEffects);
    Exit;
  end;
  if SameText(pWord, 'inherited') then
    pEffects.Unknown := 'inherited code may read or set every field'
  else if HasRoutine(pWord) then
    CallRoutines(pWord, pEffects)
  else if FAccessors.TryGetValue(UpperCase(pWord), VAccessors) then
    for VName in VAccessors do
      CallRoutines(VName, pEffects)
  else
  begin
    VPrev := PrevPos(pPart, pStart - 1);
    if ((VPrev = 0) or (pPart.Code[VPrev] <> '.')) and not MatchText(pWord, KNOWN_STARTS) and IsStatementCall(pPart, pStart, pAfter) then
      pEffects.Unknown := pWord + ' is not in this unit and may read or set every field';
  end;
end;

procedure TPlacer.Scan(const pPart: TPart; var pEffects: TEffects);
var
  VPos: Integer;
  VWord: string;
begin
  VPos := pPart.First;
  while VPos < pPart.Last do
    if CharInSet(pPart.Code[VPos], WORD_STARTS) then
    begin
      VWord := WordAt(pPart, VPos);
      ReadWord(pPart, VPos, VPos + Length(VWord), VWord, pEffects);
      Inc(VPos, Length(VWord));
    end
    else if CharInSet(pPart.Code[VPos], ['0'..'9', '$']) then
      repeat // a number: 1E5, $FF
        Inc(VPos);
      until (VPos >= pPart.Last) or not CharInSet(pPart.Code[VPos], WORD_CHARS)
    else
      Inc(VPos);
end;

function TPlacer.EffectsOf(const pPart: TPart): TEffects;
begin
  Result := Default(TEffects);
  FVisited.Clear;
  Scan(pPart, Result);
end;

{ ---- the unit ---- }

{ A part of the handler. }
function TPlacer.PartOf(pFirst, pLast: Integer): TPart;
begin
  Result := FMain;
  Result.First := pFirst;
  Result.Last := pLast;
end;

{ Every routine with a body, the ones inside another included. }
procedure TPlacer.CollectRoutines(const pNode: TTSNode);
var
  VI, VFirst: Integer;
  VRoutine: TRoutine;
  VMatch: TMatch;
  VChild: TTSNode;
begin
  if pNode.NodeType = N_PROC then
    for VI := 0 to Integer(pNode.NamedChildCount) - 1 do
    begin
      VChild := pNode.NamedChild(VI);
      if VChild.NodeType <> N_BLOCK then
        Continue;
      VFirst := Integer(pNode.StartByte) + 1;
      VRoutine := Default(TRoutine);
      VRoutine.Body.Text := FUnit.Text;
      VRoutine.Body.Code := FScan.Code;
      VRoutine.Body.First := Integer(VChild.StartByte) + 1;
      VRoutine.Body.Last := Integer(VChild.EndByte) + 1;
      VMatch := TRegEx.Match(Copy(FScan.Code, VFirst, VRoutine.Body.First - VFirst), PAT_HEAD_NAME);  // dl:ok regex-created-in-loop@8f03 -- runs once per routine or statement of one unit
      if not VMatch.Success then
        Continue;
      VRoutine.Name := VMatch.Groups[1].Value;
      VRoutine.Body.Aliases := AliasesIn(Copy(FScan.Code, VFirst, VRoutine.Body.First - VFirst));
      FRoutines := FRoutines + [VRoutine];
    end;
  for VI := 0 to Integer(pNode.NamedChildCount) - 1 do
    CollectRoutines(pNode.NamedChild(VI));
end;

procedure TPlacer.CollectAccessors;
var
  VProperty, VAccessor: TMatch;
  VNames: TArray<string>;
begin
  for VProperty in TRegEx.Matches(FScan.Code, PAT_PROPERTY) do
  begin
    VNames := nil;
    for VAccessor in TRegEx.Matches(VProperty.Value, PAT_ACCESSOR) do  // dl:ok regex-created-in-loop@cbbf -- runs once per routine or statement of one unit
      if HasRoutine(VAccessor.Groups[1].Value) then
        AddName(VNames, VAccessor.Groups[1].Value);
    if VNames <> nil then
      FAccessors.AddOrSetValue(UpperCase(VProperty.Groups[1].Value), VNames);
  end;
end;

{ The body of the handler; FMain gets its declarations. }
function TPlacer.FindHandler(const pNode: TTSNode; out pBlock: TTSNode): Boolean;
var
  VI, VFirst: Integer;
  VHead: string;
begin
  pBlock := pNode;
  if pNode.NodeType = N_PROC then
  begin
    VFirst := Integer(pNode.StartByte) + 1;
    for VI := Integer(pNode.NamedChildCount) - 1 downto 0 do
      if pNode.NamedChild(VI).NodeType = N_BLOCK then
      begin
        pBlock := pNode.NamedChild(VI);
        VHead := Copy(FScan.Code, VFirst, Integer(pBlock.StartByte) + 1 - VFirst);
        if not TRegEx.IsMatch(VHead, '(?i)^\s*procedure\s+' + TRegEx.Escape(FJob.Method).Replace('\.', '\s*\.\s*') + '\b') then
          Exit(False);
        FMain.Aliases := AliasesIn(VHead);
        Exit(True);
      end;
    Exit(False);
  end;
  Result := False;
  for VI := 0 to Integer(pNode.NamedChildCount) - 1 do
    if FindHandler(pNode.NamedChild(VI), pBlock) then
      Exit(True);
end;

procedure TPlacer.ReadSegments(const pBlock: TTSNode);
var
  VI, VFirst, VLast: Integer;
  VBody, VCode: string;
  VSegment: TSegment;
  VDirective: TPasDirective;
begin
  VFirst := Integer(pBlock.StartByte) + 1;
  VBody := Copy(FScan.Code, VFirst, Integer(pBlock.EndByte) + 1 - VFirst).TrimRight([' ', ';', #13, #10, #9]);
  FMain.Text := FUnit.Text;
  FMain.Code := FScan.Code;
  FMain.First := VFirst + Length(KW_BEGIN);
  FMain.Last := VFirst + Length(VBody) - Length(KW_END);
  { code in front of the first statement is a branch of a conditional: nothing goes before it }
  VSegment := Default(TSegment);
  VSegment.First := FMain.First;
  FSegments := [VSegment];
  for VI := 0 to Integer(pBlock.NamedChildCount) - 1 do
  begin
    VFirst := Integer(pBlock.NamedChild(VI).StartByte) + 1;
    VLast := Integer(pBlock.NamedChild(VI).EndByte) + 1;
    VCode := Trim(Copy(FScan.Code, VFirst, VLast - VFirst));
    if (VFirst < FMain.First) or (VFirst >= FMain.Last) or (VCode = '') or (VCode = ';') or (FScan.IfDepthAt(VFirst) > 0) then
      Continue;
    VSegment.First := VFirst;
    VSegment.CanInsert := True;
    FSegments := FSegments + [VSegment];
  end;
  for VI := 0 to High(FSegments) do
    FSegments[VI].Last := if VI < High(FSegments) then FSegments[VI + 1].First else FMain.Last;
  if Trim(Copy(FScan.Code, FSegments[0].First, FSegments[0].Last - FSegments[0].First)) = '' then
    Delete(FSegments, 0, 1)
  else if FScan.IfDepthAt(NextPos(FMain, FSegments[0].First)) = 0 then
  begin
    FSegments[0].First := NextPos(FMain, FSegments[0].First); // a bare `inherited;` is no statement of its own in the tree
    FSegments[0].CanInsert := True;
  end;
  for VI := 0 to High(FSegments) do
  begin
    FSegments[VI].Effects := EffectsOf(PartOf(FSegments[VI].First, FSegments[VI].Last));
    for VDirective in FScan.Directives do
      if (VDirective.Start >= FSegments[VI].First) and (VDirective.Start < FSegments[VI].Last) and MatchStr(VDirective.Keyword, DIRECTIVES_INCLUDE) then
        FSegments[VI].Effects.Unknown := 'the included file may read or set every field';
  end;
end;

{ What the generated blocks set and need. }
procedure TPlacer.ReadBlocks;
var
  VBlock: TFrPlaceBlock;
  VPart: TPart;
  VEffects: TEffects;
  VName: string;
begin
  for VBlock in FJob.Blocks do
    AddName(FGenerated, UpperCase(VBlock.Component));
  for VBlock in FJob.Blocks do
  begin
    VPart := Default(TPart);
    VPart.Text := VBlock.Code;
    VPart.Code := ScanPascal(VBlock.Code).Code;
    VPart.First := 1;
    VPart.Last := Length(VPart.Code) + 1;
    VEffects := EffectsOf(VPart);
    FHasExit := FHasExit or TRegEx.IsMatch(VPart.Code, PAT_EXIT);  // dl:ok regex-created-in-loop@76fe -- runs once per routine or statement of one unit
    if VEffects.Unknown <> '' then
      FBlockUnknown := VBlock.Component + ': ' + VEffects.Unknown;
    for VName in VEffects.Reads do
      AddNeed(UpperCase(VBlock.Component), VName);
    for VName in VEffects.Reads do
      if HasName(FGenerated, VName) then
      begin
        if not SameText(VName, VBlock.Component) then
          AddName(FChained, VName);
      end
      else
        AddName(FInputs, VName);
  end;
end;

{ ---- cycles ---- }

procedure TPlacer.AddNeed(const pField, pInput: string);
var
  VInputs: TArray<string>;
begin
  if SameText(pField, pInput) then
    Exit;
  if not FNeeds.TryGetValue(pField, VInputs) then
    VInputs := nil;
  AddName(VInputs, pInput);
  FNeeds.AddOrSetValue(pField, VInputs);
end;

{ Statement by statement: what a statement sets is calculated from what it reads. }
procedure TPlacer.AddNeeds(const pPart: TPart);
var
  VPiece: TPart;
  VEnd: TMatch;
  VEffects: TEffects;
  VField, VInput: string;
begin
  VPiece := pPart;
  while VPiece.First < pPart.Last do
  begin
    VEnd := TRegEx.Create(PAT_PIECE_END).Match(pPart.Code, VPiece.First);  // dl:ok regex-created-in-loop@16de -- runs once per routine or statement of one unit
    VPiece.Last := if VEnd.Success and (VEnd.Index < pPart.Last) then VEnd.Index else pPart.Last;
    VEffects := EffectsOf(VPiece);
    FPieces := FPieces + [VEffects];
    for VField in VEffects.Writes do
      for VInput in VEffects.Reads do
        AddNeed(VField, VInput);
    VPiece.First := VPiece.Last + 1;
  end;
end;

{ The fields from pFrom to pTo, each calculated from the next; nil = pFrom does not need pTo. }
function TPlacer.PathTo(const pFrom, pTo: string): TArray<string>;
var
  VSeen: TArray<string>;

  function Walk(const pField: string): TArray<string>;
  var
    VInputs, VRest: TArray<string>;
    VInput: string;
  begin
    Result := nil;
    if SameText(pField, pTo) then
    begin
      Result := [pField];
      Exit;
    end;
    if HasName(VSeen, pField) or not FNeeds.TryGetValue(pField, VInputs) then
      Exit;
    AddName(VSeen, pField);
    for VInput in VInputs do
    begin
      VRest := Walk(VInput);
      if VRest = nil then
        Continue;
      Result := [pField] + VRest;
      Break;
    end;
  end;

begin
  VSeen := nil;
  Result := Walk(pFrom);
end;

function TPlacer.CycleText(const pPath: TArray<string>): string;
var
  VKey, VName: string;
  VField: TFrPlaceField;
begin
  Result := '';
  for VKey in pPath do
  begin
    VName := VKey.TrimLeft([NO_COMPONENT]);
    for VField in FJob.Fields do
      if SameText(VField.Component, VKey) then
        VName := VField.FieldName;
    Result := Result + (if Result = '' then CYCLE_TEXT else ' -> ') + VName;  // dl:ok concat-in-loop@ab9d -- a handler has a few names, not thousands
  end;
end;

{ A generated field that hand code needs for one of the fields the generated code reads; '' = none. }
function TPlacer.RegionCycle: string;
var
  VField, VInput: string;
  VInputs, VPath: TArray<string>;
begin
  if FSegments <> nil then
    AddNeeds(PartOf(FSegments[0].First, FMain.Last));
  Result := '';
  for VField in FGenerated do
    if FNeeds.TryGetValue(VField, VInputs) then
      for VInput in VInputs do
      begin
        VPath := PathTo(VInput, VField);
        if (VPath <> nil) and (Common(VPath, FInputs) <> nil) then
          Exit(CycleText([VField] + VPath));
      end;
end;

function TPlacer.CodeCycle(const pCode: string): string;
var
  VPart: TPart;
  VPiece: TEffects;
  VAll, VSet, VPath: TArray<string>;
  VField, VInput: string;
begin
  VPart := Default(TPart);
  VPart.Text := pCode;
  VPart.Code := ScanPascal(pCode).Code;
  VPart.First := 1;
  VPart.Last := Length(pCode) + 1;
  AddNeeds(VPart);
  VAll := nil;
  for VPiece in FPieces do
    VAll := VAll + VPiece.Writes;
  VSet := nil;
  Result := '';
  for VPiece in FPieces do
  begin
    for VField in VPiece.Writes do
      for VInput in VPiece.Reads do
        if not SameText(VField, VInput) and HasName(VAll, VInput) and not HasName(VSet, VInput) then
        begin
          VPath := PathTo(VInput, VField);
          if VPath <> nil then
            Exit(CycleText([VField] + VPath));
        end;
    VSet := VSet + VPiece.Writes;
  end;
end;

{ ---- the place ---- }

{ The first place behind every statement that sets a field the region reads, statements from pIndex on; pIndex = none. A
  field that is only handed to a routine counts when nothing else sets it. }
function TPlacer.Behind(pIndex: Integer): Integer;
var
  VI: Integer;
  VInput: string;
  VHasWriter: Boolean;
begin
  Result := pIndex;
  for VInput in FInputs do
  begin
    VHasWriter := False;
    for VI := 0 to High(FSegments) do
      if HasName(FSegments[VI].Effects.Writes, VInput) then
      begin
        VHasWriter := True;
        Result := Max(Result, VI + 1);
      end;
    if not VHasWriter then
      for VI := 0 to High(FSegments) do
        if HasName(FSegments[VI].Effects.Passed, VInput) and (Common(FSegments[VI].Effects.Reads, FGenerated) = nil) then
          Result := Max(Result, VI + 1);
  end;
end;

{ The last place that is right for a region that stands nowhere yet, or wrong. }
function TPlacer.FindPlace: TFrPlace;
var
  VI, VPlace, VBehind, VDoubt: Integer;
  VBoth: TArray<string>;
  VField: TFrPlaceField;
  VOpen: Boolean;
  VOpenName, VWhy: string;
begin
  Result := Default(TFrPlace);
  VPlace := Length(FSegments);
  for VI := High(FSegments) downto 0 do
    if Common(FSegments[VI].Effects.Reads, FGenerated) <> nil then
      VPlace := VI;
  VBehind := Behind(0);
  if VBehind > VPlace then
  begin
    Result.Reason := RegionCycle;
    if Result.Reason <> '' then
      Exit;
    Result.Reason := Format('line %d reads %s, which the generated code sets, but line %d sets %s, which the generated code reads: ' +
      'no one place is right for it. Move the statement that sets the field up, or let the repository calculate it (repo read-dfm)',
      [LineOf(FSegments[VPlace].First), NamesOf(Common(FSegments[VPlace].Effects.Reads, FGenerated)), LineOf(FSegments[VBehind - 1].First),
      NamesOf(Common(FSegments[VBehind - 1].Effects.Writes + FSegments[VBehind - 1].Effects.Passed, FInputs))]);
    Exit;
  end;
  for VI := VPlace to High(FSegments) do
  begin
    VBoth := Common(Common(FSegments[VI].Effects.Reads, FSegments[VI].Effects.Writes), FChained);
    if VBoth <> nil then
    begin
      Result.Reason := Format('line %d changes %s after the generated code has set it, and other generated code reads it: no one place is ' +
        'right for it. Put the change into the stored calculation of the field', [LineOf(FSegments[VI].First), NamesOf(VBoth)]);
      Exit;
    end;
  end;
  VWhy := if VPlace < Length(FSegments) then
    'which reads ' + NamesOf(Common(FSegments[VPlace].Effects.Reads, FGenerated)) else '';
  { a calculated input that nothing in the unit sets: the code that cannot be seen may set it }
  VOpen := False;
  VOpenName := '';
  for VField in FJob.Fields do
    if VField.IsCalc and HasName(FInputs, VField.Component) then
    begin
      VOpen := True;
      VOpenName := VField.Component;
      for VI := 0 to High(FSegments) do
        if HasName(FSegments[VI].Effects.Writes + FSegments[VI].Effects.Passed, VField.Component) then
          VOpen := False;
      if VOpen then
        Break;
    end;
  VDoubt := -1;
  if VOpen and (VBehind = 0) then
    Result.Notes := ['the generated code reads ' + VOpenName + ', and nothing in this unit calculates it: it is empty there'];
  for VI := VPlace - 1 downto 0 do
    if FSegments[VI].Effects.Unknown <> '' then
      VDoubt := VI;
  if VDoubt >= 0 then
    if not VOpen and (VBehind <= VDoubt) and FSegments[VDoubt].CanInsert then
    begin
      VPlace := VDoubt;
      VWhy := FSegments[VDoubt].Effects.Unknown;
    end
    else
      Result.Notes := Result.Notes + [Format('check line %d, it runs before the generated code: %s', [LineOf(FSegments[VDoubt].First), FSegments[VDoubt].Effects.Unknown])];
  while (VPlace > VBehind) and (VPlace < Length(FSegments)) and not FSegments[VPlace].CanInsert do
    Dec(VPlace);
  if VPlace = Length(FSegments) then
    Exit;
  if not FSegments[VPlace].CanInsert then
    Result.Reason := Format('line %d is a branch of a conditional, %s: the generated code cannot go before it', [LineOf(FSegments[VPlace].First), VWhy])
  else if FHasExit then
    Result.Reason := Format('the generated code calls Exit, which would skip the code from line %d on, %s', [LineOf(FSegments[VPlace].First), VWhy])
  else
  begin
    Result.Position := FSegments[VPlace].First;
    Result.Notes := Result.Notes + [Format('the generated code stands before line %d, %s', [LineOf(FSegments[VPlace].First), VWhy])];
  end;
end;

{ False = the region stands wrong and has to move. A region inside a statement was put there by a person. }
function TPlacer.CheckCurrent(out pPlace: TFrPlace): Boolean;
var
  VSegment: TSegment;
  VBefore, VAfter, VEffects: TEffects;
  VLate, VBoth: TArray<string>;
  VIsNested: Boolean;
  VInput: string;
begin
  pPlace := Default(TFrPlace);
  pPlace.Keep := True;
  VBefore := Default(TEffects);
  VAfter := Default(TEffects);
  VBoth := nil;
  VIsNested := False;
  for VSegment in FSegments do
  begin
    VEffects := VSegment.Effects;
    if VSegment.First >= FUnit.Current then
    begin
      VAfter.Writes := VAfter.Writes + VEffects.Writes;
      VBoth := VBoth + Common(Common(VEffects.Reads, VEffects.Writes), FChained);
    end
    else if Trim(Copy(FScan.Code, FUnit.Current, VSegment.Last - FUnit.Current)).Trim([';', ' ']) = '' then
    begin
      VBefore.Reads := VBefore.Reads + VEffects.Reads;
      VBefore.Writes := VBefore.Writes + VEffects.Writes;
      if VEffects.Unknown <> '' then
        pPlace.Notes := [Format('check line %d, it runs before the generated code: %s', [LineOf(VSegment.First), VEffects.Unknown])];
    end
    else
    begin
      VIsNested := True;
      VEffects := EffectsOf(PartOf(VSegment.First, FUnit.Current));
      VBefore.Reads := VBefore.Reads + VEffects.Reads;
      VBefore.Writes := VBefore.Writes + VEffects.Writes;
      VAfter.Writes := VAfter.Writes + EffectsOf(PartOf(FUnit.Current, VSegment.Last)).Writes;
    end;
  end;
  VLate := nil;
  for VInput in Common(VAfter.Writes, FInputs) do
    if not HasName(VBefore.Writes, VInput) then
      AddName(VLate, VInput)
    else
      pPlace.Notes := pPlace.Notes + ['hand code behind the region sets ' + NamesOf([VInput]) + ' again; the region has used the value from before'];
  Result := (Common(VBefore.Reads, FGenerated) = nil) and (VLate = nil);
  if Result then
  begin
    if VBoth <> nil then
      pPlace.Notes := pPlace.Notes + ['hand code behind the region changes ' + NamesOf(VBoth) + '; the region has used the value from before'];
    Exit;
  end;
  if not VIsNested then
    Exit;
  pPlace.Keep := False;
  pPlace.Reason := 'the region stands inside a statement, and hand code ' + (if VLate = nil then 'before it reads ' +
    NamesOf(Common(VBefore.Reads, FGenerated)) else 'behind it sets ' + NamesOf(VLate)) + ': move the region by hand';
  Result := True;
end;

{ The syntax tree of a unit in 7-bit ASCII; nil = none. }
function ParseUnit(const pText: string): TTSTree;
var
  VBytes: TBytes;
  VParser: TTSParser;
begin
  VBytes := TEncoding.ASCII.GetBytes(pText);
  VParser := TTSParser.Create;
  try
    VParser.Language := tree_sitter_delphi13;
    Result := VParser.Parse(
      function(pByteIndex: UInt32; pPosition: TTSPoint; var pBytesRead: UInt32): TBytes
      begin
        Result := Copy(VBytes, Integer(pByteIndex), READ_CHUNK);
        pBytesRead := Length(Result);
      end, TTSInputEncoding.TSInputEncodingUTF8);
  finally
    VParser.Free;
  end;
end;

function TPlacer.Execute: TFrPlace;
var
  VTree: TTSTree;
  VBlock: TTSNode;
begin
  Result := Default(TFrPlace);
  VTree := ParseUnit(FUnit.Text);
  if VTree = nil then
    Exit;
  try
    if not FindHandler(VTree.RootNode, VBlock) then
      Exit;
    CollectRoutines(VTree.RootNode);
    CollectAccessors;
    ReadBlocks;
    ReadSegments(VBlock);
  finally
    VTree.Free;
  end;
  if (FUnit.Current = 0) or not CheckCurrent(Result) then
    Result := FindPlace;
  if (Result.Reason = '') and (FBlockUnknown <> '') and (Length(FSegments) > 0) then
    Result.Notes := Result.Notes + ['stored code of ' + FBlockUnknown];
end;

end.
