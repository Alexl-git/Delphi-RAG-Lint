unit DRagLint.FieldRepo.EventUiUse;

{ drag-lint 2.9 -- lane FEV29-C: what stored event code takes from the form it was read from. DRagLint.FieldRepo.EventSide
  knows the names of the VCL alone; this unit adds the components of the form (edtQty.Text) and routines of your own that
  open a dialog, in the unit of the form and, with a project index, in the units it uses. Text and index only; nothing is
  compiled. A call through an object (Tools.Ask) is not followed. }

interface

uses
  System.Generics.Collections,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.EventSide; // dl:unit DRagLint.FieldRepo.EventSide accepted -- the sides and the warning text belong to the event sides

type
  /// <summary>The routines of one unit and the words of its code.</summary>
  /// <remarks>Read only; not thread-safe.</remarks>
  TFrUnitRoutines = class
  strict private
    FRoutines: TDictionary<string, string>;
    FWords: TDictionary<string, Boolean>;
    FFileName: string;
  public
    /// <summary>Reads a unit.</summary>
    /// <param name="pFileName">The .pas file; one that does not exist gives no routine.</param>
    /// <param name="pClass">The class whose methods count as routines; '' = none.</param>
    constructor Create(const pFileName, pClass: string);
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>The text of a routine, header and nested routines included.</summary>
    /// <param name="pName">Its name without the class; case does not matter.</param>
    /// <param name="pText">Receives the text of every overload.</param>
    /// <returns>False when the unit implements no such routine.</returns>
    function TryRoutine(const pName: string; out pText: string): Boolean;
    /// <summary>True when the code of the unit has the word, e.g. a unit in its uses clause.</summary>
    /// <param name="pWord">The word; a dotted unit name is looked for by its last part.</param>
    /// <returns>False also for a word in a comment or a string.</returns>
    function HasWord(const pWord: string): Boolean;
    /// <summary>The file as given.</summary>
    property FileName: string read FFileName;
  end;

  /// <summary>A form and the code of its unit, asked about event code that was read from it.</summary>
  /// <remarks>Read only; not thread-safe. The index connection is not owned.</remarks>
  TFrFormCode = class
  strict private
    FDocument: TDfmDocument;
    FUnits: TObjectDictionary<string, TFrUnitRoutines>;
    FFormUnit: TFrUnitRoutines;
    FNames: TFrUiNames;
    FDeclared: TArray<string>;
    FFormName, FFormClass: string;
    FIndex: TFDConnection;
    FIsInherited: Boolean;
    function ComponentIndex(const pName: string): Integer;
    function IsUiComponent(pIndex: Integer): Boolean;
    function UnitOf(const pFileName: string): TFrUnitRoutines;
    function IndexUnits(const pName: string; pUser: TFrUnitRoutines): TArray<string>;
    function UseIn(pUnit: TFrUnitRoutines; const pCode: string; pSeen: TDictionary<string, Boolean>; pTop: Boolean): string;
  public
    /// <summary>Reads a form, text or binary, and the unit beside it.</summary>
    /// <param name="pDfm">The form file.</param>
    /// <param name="pIndex">An open project index to follow routines of other units; nil = the form's unit only.</param>
    /// <exception cref="EDfmWriteError">The form cannot be read.</exception>
    /// <exception cref="ERepoError">The list of user interface names is missing or damaged.</exception>
    constructor Create(const pDfm: string; pIndex: TFDConnection = nil);
    /// <summary>Frees the parsed units.</summary>
    destructor Destroy; override;
    /// <summary>The user interface some code reaches through the form.</summary>
    /// <param name="pCode">Stored event code.</param>
    /// <returns>e.g. `the component edtQty (TEdit) of ClientForm` or `AskQty, which uses ShowMessage`; '' = nothing found.
    /// A name of the list of user interface names is not repeated here.</returns>
    function UiUse(const pCode: string): string;
    /// <summary>The names in some code that another form knows and this one does not: it does not compile here.</summary>
    /// <param name="pCode">Stored event code.</param>
    /// <param name="pSource">The form the code was read from; with its project index also the routines of the units it uses count.</param>
    /// <returns>The names; none for a form or class that inherits from another one of the project, which may declare them.</returns>
    function MissingFrom(const pCode: string; pSource: TFrFormCode): TArray<string>;
    /// <summary>The names in some code that this form does not know and the project index knows from elsewhere: a component or member of
    /// another form, or something of a unit this one does not use.</summary>
    /// <param name="pCode">Stored event code of an unknown origin.</param>
    /// <returns>The names; none without a project index, and none for a form or class that inherits from another one.</returns>
    function NamesOfOthers(const pCode: string): TArray<string>;
    /// <summary>True when the form or its unit declares the name.</summary>
    /// <param name="pName">A component, a member of the form class or a name of the unit.</param>
    /// <returns>Case does not matter.</returns>
    function Declares(const pName: string): Boolean;
    /// <summary>The units with a routine of that name that the unit of the form uses.</summary>
    /// <param name="pName">Routine name.</param>
    /// <returns>Full paths; nil without a project index.</returns>
    function RoutineUnits(const pName: string): TArray<string>;
    /// <summary>Name of the root object.</summary>
    property FormName: string read FFormName;
    /// <summary>The unit beside the form.</summary>
    property FormUnit: TFrUnitRoutines read FFormUnit;
  end;

/// <summary>Adds what the form knows to the warnings of the events that run on the server.</summary>
/// <param name="pEvents">Events of LoadEventSides; one with a warning keeps it, one of the client gets none.</param>
/// <param name="pForm">The form the events were read from.</param>
procedure AddFormWarnings(var pEvents: TArray<TFrEventSide>; pForm: TFrFormCode);

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  FireDAC.Stan.Param,
  TreeSitter,
  DRagLint.Core.Encoding,
  DRagLint.LSP.SyntaxTree,
  DRagLint.FieldRepo.DfmRead,
  DRagLint.FieldRepo.DfmReadCalc,
  DRagLint.FieldRepo.HandlersRegions;

const
  N_PROC = 'defProc';
  KIND_INHERITED = 'inherited';
  PAS_EXT = '.pas';
  PAT_HEAD = '^\s*(?:class\s+)?(?:procedure|function|constructor|destructor|operator)\s+([\w.&]+)';
  PAT_WORD = '[A-Za-z_]\w*';
  PAT_ANCESTOR = '\b%s\s*=\s*class\s*\(\s*([\w.]+)';
  PLAIN_ANCESTORS: array [0..4] of string = ('TForm', 'TDataModule', 'TFrame', 'TCustomForm', 'TdxForm');
  { a component on the screen states one of these, a non-visual one never does }
  VISUAL_PROPS: array [0..6] of string = ('Width', 'Height', 'TabOrder', 'Caption', 'ClientHeight', 'ClientWidth', 'Align');
  SQL_ROUTINE = 'SELECT DISTINCT F."path" FROM "symbols" S JOIN "files" F ON F."id" = S."file_id" JOIN "symbols" U ON U."id" = S."parent_id" ' +
    'WHERE S."name" = :N COLLATE NOCASE AND S."kind" IN (''procedure'', ''function'') AND U."kind" = ''unit'' AND S."impl_start_line" > 0 ORDER BY 1';

  { what the project declares under a name: members and components of a class or form, and the names of a unit }
  SQL_DECLARED = 'SELECT DISTINCT U."kind", F."path" FROM "symbols" S JOIN "files" F ON F."id" = S."file_id" JOIN "symbols" U ON U."id" = S."parent_id" ' +
    'WHERE S."name" = :N COLLATE NOCASE AND (U."kind" = ''unit'' OR S."kind" = ''component'' OR (S."kind" IN (''field'', ''method'') ' +
    { a member of another class says nothing: a class can have a method Exit or Format }
    'AND U."name" COLLATE NOCASE IN (SELECT O."class_name" FROM "dfm_objects" O WHERE O."ordinal" = 0))) ORDER BY 1, 2';
  KIND_UNIT = 'unit';
  { the parameters of the field events are names of the handler itself }
  EVENT_PARAMS: array[0..3] of string = ('Sender', 'Text', 'DisplayText', 'DataSet');

{ TFrUnitRoutines }

constructor TFrUnitRoutines.Create(const pFileName, pClass: string);
var
  VBytes: TBytes;
  VTree: TTSTree;

  function TextOf(const pNode: TTSNode): string;
  begin
    Result := TEncoding.UTF8.GetString(VBytes, pNode.StartByte, pNode.EndByte - pNode.StartByte);
  end;

  procedure Collect(const pNode: TTSNode);
  var
    VI: Integer;
    VMatch: TMatch;
    VName, VText, VOld: string;
  begin
    if pNode.NodeType <> N_PROC then
    begin
      for VI := 0 to Integer(pNode.NamedChildCount) - 1 do
        Collect(pNode.NamedChild(VI));
      Exit;
    end;
    VText := TextOf(pNode);
    VMatch := TRegEx.Match(VText, NamePattern(PAT_HEAD), [roIgnoreCase]);
    if not VMatch.Success then
      Exit;
    VName := VMatch.Groups[1].Value.ToUpperInvariant;
    if (pClass <> '') and VName.StartsWith(pClass.ToUpperInvariant + '.') then
      VName := VName.Substring(Length(pClass) + 1);
    if VName.Contains('.') then
      Exit; // a method of another class: a bare name does not call it
    if not FRoutines.TryGetValue(VName, VOld) then
      VOld := '';
    FRoutines.AddOrSetValue(VName, VOld + VText + #10);
  end;

var
  VMatch: TMatch;
begin
  inherited Create;
  FFileName := pFileName;
  FRoutines := TDictionary<string, string>.Create;
  FWords := TDictionary<string, Boolean>.Create;
  if not TFile.Exists(pFileName) then
    Exit;
  VBytes := EnsureUtf8Bytes(TSourceFile.ReadAllBytes(pFileName), pFileName);
  for VMatch in TRegEx.Matches(ScanPascal(TEncoding.UTF8.GetString(VBytes)).Code, NamePattern(PAT_WORD)) do
    FWords.AddOrSetValue(VMatch.Value.ToUpperInvariant, True);
  VTree := ParseDelphiUtf8(VBytes, pFileName);
  if VTree = nil then
    Exit;
  try
    Collect(VTree.RootNode);
  finally
    VTree.Free;
  end;
end;

destructor TFrUnitRoutines.Destroy;
begin
  FWords.Free;
  FRoutines.Free;
  inherited;
end;

function TFrUnitRoutines.TryRoutine(const pName: string; out pText: string): Boolean;
begin
  Result := FRoutines.TryGetValue(pName.ToUpperInvariant, pText);
end;

function TFrUnitRoutines.HasWord(const pWord: string): Boolean;
begin
  Result := FWords.ContainsKey(pWord.Substring(pWord.LastIndexOf('.') + 1).ToUpperInvariant);
end;

{ TFrFormCode }

constructor TFrFormCode.Create(const pDfm: string; pIndex: TFDConnection);
var
  VPas, VCode: string;
  VUnit: TDfmrUnit;
  VMatch: TMatch;
begin
  inherited Create;
  FIndex := pIndex;
  FNames := TFrUiNames.Load(EventUiNamesFile);
  FUnits := TObjectDictionary<string, TFrUnitRoutines>.Create([doOwnsValues]);
  FDocument := TDfmDocument.CreateAny(TSourceFile.ReadAllBytes(pDfm), ExtractFileName(pDfm), pDfm);
  FFormName := FDocument.Objects[0].Name;
  FFormClass := FDocument.Objects[0].ObjClass;
  FIsInherited := SameText(FDocument.Objects[0].Kind, KIND_INHERITED);
  VPas := ChangeFileExt(TPath.GetFullPath(pDfm), PAS_EXT);
  FFormUnit := UnitOf(VPas);
  if not TFile.Exists(VPas) then
    Exit;
  VUnit := TDfmrUnit.Create(VPas);
  try
    FDeclared := VUnit.DeclaredNames(FFormClass);
  finally
    VUnit.Free;
  end;
  VCode := ScanPascal(TEncoding.UTF8.GetString(EnsureUtf8Bytes(TSourceFile.ReadAllBytes(VPas), VPas))).Code;
  VMatch := TRegEx.Match(VCode, NamePattern(Format(PAT_ANCESTOR, [FFormClass])), [roIgnoreCase]);
  if VMatch.Success then
    FIsInherited := FIsInherited or not MatchText(VMatch.Groups[1].Value.Substring(VMatch.Groups[1].Value.LastIndexOf('.') + 1), PLAIN_ANCESTORS);
end;

destructor TFrFormCode.Destroy;
begin
  FDocument.Free;
  FUnits.Free;
  inherited;
end;

function TFrFormCode.UnitOf(const pFileName: string): TFrUnitRoutines;
begin
  if FUnits.TryGetValue(pFileName.ToUpperInvariant, Result) then
    Exit;
  Result := TFrUnitRoutines.Create(pFileName, if FFormUnit = nil then FFormClass else ''); // the first unit is the form's own
  FUnits.Add(pFileName.ToUpperInvariant, Result);
end;

function TFrFormCode.ComponentIndex(const pName: string): Integer;
var
  VI: Integer;
begin
  Result := -1;
  for VI := 1 to High(FDocument.Objects) do
    if SameText(FDocument.Objects[VI].Name, pName) then
      Exit(VI);
end;

function TFrFormCode.IsUiComponent(pIndex: Integer): Boolean;
var
  VProp: TDfmwProp;
  VClass, VPrefix: string;
begin
  VClass := FDocument.Objects[pIndex].ObjClass;
  if IsDatasetClass(VClass) or IsPersistentFieldClass(VClass, True) then
    Exit(False);
  Result := MatchText(VClass, FNames.Types);
  for VPrefix in FNames.TypePrefixes do
    Result := Result or StartsText(VPrefix, VClass);
  for VProp in FDocument.Objects[pIndex].Props do
    Result := Result or MatchText(VProp.Name, VISUAL_PROPS);
end;

function TFrFormCode.Declares(const pName: string): Boolean;
begin
  Result := MatchText(pName, FDeclared) or (ComponentIndex(pName) >= 0);
end;

{ The units of the index that implement a routine of that name and that pUser names in its code (its uses clause). }
function TFrFormCode.IndexUnits(const pName: string; pUser: TFrUnitRoutines): TArray<string>;
var
  VQuery: TFDQuery;
  VPath: string;
begin
  Result := nil;
  if FIndex = nil then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := FIndex;
    OpenWide(VQuery, SQL_ROUTINE, [pName]);
    while not VQuery.Eof do
    begin
      VPath := VQuery.Fields[0].AsString;
      if not SameText(VPath, pUser.FileName) and pUser.HasWord(TPath.GetFileNameWithoutExtension(VPath)) then
        Result := Result + [VPath];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function TFrFormCode.RoutineUnits(const pName: string): TArray<string>;
begin
  Result := IndexUnits(pName, FFormUnit);
end;

{ '' or the user interface the code of pUnit reaches. pTop = stored event code: names of the list were reported already. }
function TFrFormCode.UseIn(pUnit: TFrUnitRoutines; const pCode: string; pSeen: TDictionary<string, Boolean>; pTop: Boolean): string;
var
  VName, VText, VFile: string;
  VIndex: Integer;

  function UseOfRoutine(pOwner: TFrUnitRoutines): string;
  var
    VUse: string;
  begin
    Result := '';
    if not pSeen.TryAdd((pOwner.FileName + '|' + VName).ToUpperInvariant, True) then
      Exit;
    VUse := UseIn(pOwner, VText, pSeen, False);
    if VUse <> '' then
      Result := VName + ', which uses ' + VUse;
  end;

begin
  Result := if pTop then '' else FNames.FirstUse(pCode);
  if Result <> '' then
    Exit;
  for VName in EventOuterNames(pCode) do
  begin
    if pUnit = FFormUnit then
    begin
      VIndex := ComponentIndex(VName);
      if (VIndex >= 0) and IsUiComponent(VIndex) then
        Exit(Format('the component %s (%s) of %s', [FDocument.Objects[VIndex].Name, FDocument.Objects[VIndex].ObjClass, FFormName]));
    end;
    if pUnit.TryRoutine(VName, VText) then
      Result := UseOfRoutine(pUnit)
    else if (pUnit <> FFormUnit) or not Declares(VName) then
      for VFile in IndexUnits(VName, pUnit) do
        if (Result = '') and UnitOf(VFile).TryRoutine(VName, VText) then
          Result := UseOfRoutine(UnitOf(VFile));
    if Result <> '' then
      Exit;
  end;
end;

function TFrFormCode.UiUse(const pCode: string): string;
var
  VSeen: TDictionary<string, Boolean>;
begin
  VSeen := TDictionary<string, Boolean>.Create;
  try
    Result := UseIn(FFormUnit, pCode, VSeen, True);
  finally
    VSeen.Free;
  end;
end;

function TFrFormCode.MissingFrom(const pCode: string; pSource: TFrFormCode): TArray<string>;
var
  VName, VText, VFile: string;
  VUsesSource, VIsKnown: Boolean;
  VUnits: TArray<string>;
begin
  Result := nil;
  if FIsInherited then
    Exit;
  VUsesSource := FFormUnit.HasWord(TPath.GetFileNameWithoutExtension(pSource.FormUnit.FileName));
  for VName in EventOuterNames(pCode) do
  begin
    if Declares(VName) then
      Continue;
    if pSource.Declares(VName) then
      VIsKnown := VUsesSource and (pSource.ComponentIndex(VName) < 0) and pSource.FormUnit.TryRoutine(VName, VText)
    else
    begin
      VUnits := pSource.RoutineUnits(VName);
      VIsKnown := VUnits = nil;
      for VFile in VUnits do
        VIsKnown := VIsKnown or FFormUnit.HasWord(TPath.GetFileNameWithoutExtension(VFile));
    end;
    if not VIsKnown then
      Result := Result + [VName];
  end;
end;

function TFrFormCode.NamesOfOthers(const pCode: string): TArray<string>;
var
  VQuery: TFDQuery;
  VName: string;
  VIsElsewhere, VIsKnown: Boolean;
begin
  Result := nil;
  if FIsInherited or (FIndex = nil) then
    Exit;
  for VName in EventOuterNames(pCode) do
  begin
    if Declares(VName) or MatchText(VName, EVENT_PARAMS) then
      Continue;
    VIsElsewhere := False;
    VIsKnown := False;
    VQuery := TFDQuery.Create(nil);
    try
      VQuery.Connection := FIndex;
      OpenWide(VQuery, SQL_DECLARED, [VName]);
      while not VQuery.Eof do
      begin
        VIsElsewhere := True;
        VIsKnown := VIsKnown or (SameText(VQuery.Fields[0].AsString, KIND_UNIT) and FFormUnit.HasWord(TPath.GetFileNameWithoutExtension(VQuery.Fields[1].AsString)));
        VQuery.Next;
      end;
    finally
      VQuery.Free;
    end;
    if VIsElsewhere and not VIsKnown then
      Result := Result + [VName];
  end;
end;

procedure AddFormWarnings(var pEvents: TArray<TFrEventSide>; pForm: TFrFormCode);
var
  VI: Integer;
  VUse: string;
begin
  for VI := 0 to High(pEvents) do
    if (pEvents[VI].Side <> EVENT_SIDE_CLIENT) and (pEvents[VI].Warning = '') then
    begin
      VUse := pForm.UiUse(pEvents[VI].Code);
      if VUse <> '' then
        pEvents[VI].Warning := EVENT_WARNING_UI + VUse;
    end;
end;

end.