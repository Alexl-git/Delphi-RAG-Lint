unit DRagLint.FieldRepo.FieldEvents;

{ drag-lint 2.9 -- lane FEV29-B: --field-events of repo gen-orm, gen-dataservice and update-orm.

  Works on the plan those verbs have made: the units they write get, or lose, the regions with stored event code. Without the
  option a plan stays as it is, with one exception: a verb that writes a whole unit anew does not write over one that has
  event code, as that code would be gone.
  The regions of the row object come from DRagLint.FieldRepo.OrmCalc, those of the server unit from ServerEvents. }

interface

uses
  System.Classes,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.DomainBind,
  DRagLint.FieldRepo.OrmStreamForm,
  DRagLint.FieldRepo.OrmUses, // dl:unit DRagLint.FieldRepo.OrmUses accepted -- the unit query of the uses clause is shared by the generators
  DRagLint.FieldRepo.OrmGen; // dl:unit DRagLint.FieldRepo.OrmGen accepted -- the plan this unit changes is of that generator's type

type
  /// <summary>--field-events: not given, on, off.</summary>
  TFieldEventMode = (feLeave, feOn, feOff);

  /// <summary>Finds a variable that lives as long as the program.</summary>
  /// <param name="pName">A name of the stored code, `GCount` or `uShared.GCount`.</param>
  /// <returns>'' = none; else what it is and where, e.g. `a variable of unit uShared (C:\app\uShared.pas:7)`.</returns>
  TFevGlobalFinder = reference to function(const pName: string): string;

  /// <summary>How the event code is planned.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFieldEventOptions = record
    Mode: TFieldEventMode;
    /// <summary>True for a verb that writes whole units (gen-orm, gen-dataservice).</summary>
    WholeUnits: Boolean;
    /// <summary>Where the row objects are; '' = not known.</summary>
    CodeDir: string;
    /// <summary>Where the server units are; '' = not known.</summary>
    ServerDir: string;
    /// <summary>Upper-case ids of regions that are replaced though they were changed by hand; ALL = every one.</summary>
    Overwrite: TArray<string>;
    /// <summary>Asked for the others; nil = keep them.</summary>
    Ask: TOrmAskOverwrite;
    /// <summary>The index for the uses clauses; nil = none.</summary>
    Resolver: TOrmUnitResolver;
    /// <summary>The project index for variables of units; nil = none, and the check does not run.</summary>
    Globals: TFevGlobalFinder;
    /// <summary>The domain bindings of the run.</summary>
    Binds: TArray<TOrmDomainBind>;
    /// <summary>The form of the units.</summary>
    Form: TOrmFormOptions;
  end;

/// <summary>Reads the value of --field-events.</summary>
/// <param name="pValue">on, off or ''.</param>
/// <param name="pMode">Receives the mode; '' = feLeave.</param>
/// <returns>False for another value.</returns>
function ParseFieldEvents(const pValue: string; out pMode: TFieldEventMode): Boolean;

/// <summary>Brings the event code into the planned units, or takes it out.</summary>
/// <param name="pRepo">An open repository.</param>
/// <param name="pOptions">What to do.</param>
/// <param name="pPlan">The plan; the new text of its units changes, and the unit with TMicEventRow can be added.</param>
/// <param name="pSkipped">Receives one line per warning, per event that is not generated and per region that is kept.</param>
procedure PlanFieldEvents(pRepo: TFDConnection; const pOptions: TFieldEventOptions; var pPlan: TArray<TOrmFileChange>; pSkipped: TStrings);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.Kinds,
  DRagLint.FieldRepo.OrmNames,
  DRagLint.FieldRepo.EventSide, // dl:unit DRagLint.FieldRepo.EventSide accepted -- the scope words are those of the repository reader
  DRagLint.FieldRepo.EventRow, // dl:unit DRagLint.FieldRepo.EventRow accepted -- the name of the generated row unit has one source
  DRagLint.FieldRepo.EventRegions,
  DRagLint.FieldRepo.OrmCalc,
  DRagLint.FieldRepo.ServerEvents;

type
  { The part a unit of the plan plays for its table. }
  TUnitRole = (urNone, urInterface, urClass, urServer);

  { One table of the run while its units are changed. }
  TTablePlan = record
    Table: string;
    Ident: string;
    Units: array[TUnitRole] of Integer; // index in the plan; -1 = not planned
  end;

  { The names stored code often uses, by unit. }
  TKnownNames = record
    UnitName: string;
    Names: string;
  end;

const
  WARN = ': WARNING, ';
  REFUSED = ': REFUSED, the event code of the unit is left as it is: ';
  REFUSED_REGION = ': REFUSED region ';
  RUN_NAME = 'field events';
  OVERWRITE_ALL = 'ALL';
  SERVER_SUFFIX = '_SERVER';
  SYSUTILS = 'System.SysUtils';
  KNOWN_NAMES: array[0..7] of TKnownNames = (
    (UnitName: EVENT_ROW_UNIT; Names: 'TMicEventRow'),
    (UnitName: 'Data.DB'; Names: 'TDataSet TField TFieldType EDatabaseError DatabaseError dsInactive dsBrowse dsEdit dsInsert ftInteger ' +
      'ftLargeint ftBoolean ftFloat ftCurrency ftFMTBcd ftWideString ftWideMemo ftDate ftTime ftDateTime ftTimeStamp ftTimeStampOffset ftBlob'),
    (UnitName: SYSUTILS; Names: 'Abort EAbort Exception EArgumentException EArgumentOutOfRangeException ENotSupportedException StrToInt StrToIntDef ' +
      'TryStrToInt StrToInt64 StrToFloat StrToFloatDef TryStrToFloat FloatToStr CurrToStr FormatFloat FormatDateTime SameText CompareText ' +
      'UpperCase LowerCase TrimLeft TrimRight DateToStr TimeToStr DateTimeToStr DayOfWeek DecodeDate DecodeTime IncMonth IsLeapYear ' +
      'QuotedStr StringReplace FreeAndNil BoolToStr'),
    (UnitName: 'System.DateUtils'; Names: 'YearOf MonthOf DayOf WeekOf DateOf TimeOf DayOfTheWeek DaysBetween HoursBetween MinutesBetween ' +
      'SecondsBetween MonthsBetween YearsBetween IncYear IncWeek IncDay IncHour IncMinute IncSecond StartOfTheMonth EndOfTheMonth ' +
      'StartOfTheYear EndOfTheYear StartOfTheDay EndOfTheDay EncodeDateTime CompareDate CompareDateTime SameDate SameDateTime'),
    (UnitName: 'System.Math'; Names: 'Max Min Ceil Floor RoundTo SimpleRoundTo Power IsZero SameValue CompareValue IfThen Sign InRange EnsureRange'),
    (UnitName: 'System.StrUtils'; Names: 'ContainsText ContainsStr StartsText StartsStr EndsText EndsStr LeftStr RightStr MidStr MatchText ' +
      'MatchStr IndexText AnsiIndexText ReplaceText ReplaceStr DupeString ReverseString PosEx'),
    (UnitName: 'System.Variants'; Names: 'VarIsNull VarIsEmpty VarToStr VarToStrDef Null Unassigned'),
    (UnitName: 'Vcl.Dialogs'; Names: 'ShowMessage ShowMessageFmt MessageDlg InputBox InputQuery'));

function ParseFieldEvents(const pValue: string; out pMode: TFieldEventMode): Boolean;
const
  VALUES: array[TFieldEventMode] of string = ('', 'on', 'off');
var
  VIndex: Integer;
begin
  VIndex := IndexText(pValue, VALUES);
  Result := VIndex >= 0;
  pMode := if Result then TFieldEventMode(VIndex) else feLeave;
end;

function KnownNames: TArray<TPair<string, string>>;
var
  VKnown: TKnownNames;
  VName: string;
begin
  Result := nil;
  for VKnown in KNOWN_NAMES do
    for VName in VKnown.Names.Split([' ']) do
      Result := Result + [TPair<string, string>.Create(VName, VKnown.UnitName)];
end;

function PrefixOf(pRole: TUnitRole; const pIdent: string): string;
begin
  Result := pIdent + (if pRole = urServer then '.Event.' else '.Calc.');
end;

function ClassNameOf(pRole: TUnitRole; const pIdent: string): string;
begin
  case pRole of
    urInterface: Result := 'Imc' + pIdent;
    urServer: Result := 'TDataService_' + pIdent + SERVER_SUFFIX;
  else
    Result := 'Tmc' + pIdent;
  end;
end;

function UnitOf(pRole: TUnitRole; const pChange: TOrmFileChange; const pIdent: string; pOld: Boolean = False): TFevUnit;
begin
  Result := TFevUnit.Create(if pOld then pChange.OldText else pChange.NewText, PrefixOf(pRole, pIdent), ClassNameOf(pRole, pIdent));
end;

{ The tables whose units are in the plan. }
function TablesOfPlan(pGen: TOrmGenerator; const pPlan: TArray<TOrmFileChange>): TArray<TTablePlan>;
var
  VTable: string;
  VPlan: TTablePlan;
  VI: Integer;
  VRole: TUnitRole;
  VNames: array[TUnitRole] of string;
  VAny: Boolean;
begin
  Result := nil;
  for VTable in pGen.TableNames do
  begin
    VPlan.Table := VTable;
    VPlan.Ident := OrmIdentifier(VTable);
    VNames[urNone] := '';
    VNames[urInterface] := ORM_INTF_PREFIX + VPlan.Ident;
    VNames[urClass] := ORM_PAS_PREFIX + VPlan.Ident;
    VNames[urServer] := VNames[urClass] + SERVER_SUFFIX;
    VAny := False;
    for VRole := Low(TUnitRole) to High(TUnitRole) do
    begin
      VPlan.Units[VRole] := -1;
      for VI := 0 to High(pPlan) do
        if SameText(TPath.GetFileNameWithoutExtension(pPlan[VI].FileName), VNames[VRole]) then
          VPlan.Units[VRole] := VI;
      VAny := VAny or (VPlan.Units[VRole] >= 0);
    end;
    if VAny then
      Result := Result + [VPlan];
  end;
end;

procedure SetText(var pChange: TOrmFileChange; const pText: string);
begin
  pChange.NewText := pText;
  if pChange.Kind <> ockNew then
    pChange.Kind := if pText = pChange.OldText then ockUnchanged else ockChanged;
end;

{ The regions of a table changed by hand, in all its units on disk that are planned; the first one. }
function FirstEdited(const pTable: TTablePlan; const pPlan: TArray<TOrmFileChange>): string;
var
  VRole: TUnitRole;
  VUnit: TFevUnit;
  VEdited: TArray<string>;
begin
  Result := '';
  for VRole := urInterface to urServer do
    if (pTable.Units[VRole] >= 0) and (Result = '') then
    begin
      VUnit := UnitOf(VRole, pPlan[pTable.Units[VRole]], pTable.Ident, {pOld=}True);
      try
        VEdited := VUnit.Edited;
        if VEdited <> nil then
          Result := VEdited[0];
      finally
        VUnit.Free;
      end;
    end;
end;

function HasEventCode(pRole: TUnitRole; const pChange: TOrmFileChange; const pIdent: string): Boolean;
var
  VUnit: TFevUnit;
begin
  VUnit := UnitOf(pRole, pChange, pIdent, {pOld=}True);
  try
    try
      Result := VUnit.Ids <> nil;
    except
      on EFevError do
        Result := ContainsText(pChange.OldText, PrefixOf(pRole, pIdent)); // regions that do not nest: treated as code
    end;
  finally
    VUnit.Free;
  end;
end;

{ feLeave of a verb that writes whole units: a unit with event code is not replaced by one without. }
procedure KeepUnits(const pTables: TArray<TTablePlan>; var pPlan: TArray<TOrmFileChange>; pSkipped: TStrings);
var
  VTable: TTablePlan;
  VRole: TUnitRole;
  VAny: Boolean;
begin
  for VTable in pTables do
  begin
    VAny := False;
    for VRole := urInterface to urServer do
      VAny := VAny or ((VTable.Units[VRole] >= 0) and HasEventCode(VRole, pPlan[VTable.Units[VRole]], VTable.Ident));
    if VAny then
      for VRole := urInterface to urServer do
        if (VTable.Units[VRole] >= 0) and (pPlan[VTable.Units[VRole]].Kind <> ockNew) then
        begin
          SetText(pPlan[VTable.Units[VRole]], pPlan[VTable.Units[VRole]].OldText);
          pSkipped.Add(pPlan[VTable.Units[VRole]].FileName + ': REFUSED, the unit is left unchanged: the units of ' + VTable.Table +
            ' have stored event code; give --field-events on to renew it or --field-events off to remove it');
        end;
  end;
end;

{ feOff: every region goes, from all units of the table or from none. }
procedure RemoveFrom(const pTable: TTablePlan; const pOptions: TFieldEventOptions; var pPlan: TArray<TOrmFileChange>; pSkipped: TStrings);
var
  VRole: TUnitRole;
  VUnit: TFevUnit;
  VEdited: string;
begin
  try
    VEdited := FirstEdited(pTable, pPlan);
    if VEdited <> '' then
      VEdited := 'region ' + VEdited + ' was changed by hand; move that code away first';
  except
    on E: EFevError do
      VEdited := E.Message;
  end;
  for VRole := urInterface to urServer do
  begin
    if pTable.Units[VRole] < 0 then
      Continue;
    if VEdited <> '' then
    begin
      if pOptions.WholeUnits and HasEventCode(VRole, pPlan[pTable.Units[VRole]], pTable.Ident) then
        SetText(pPlan[pTable.Units[VRole]], pPlan[pTable.Units[VRole]].OldText);
      pSkipped.Add(pPlan[pTable.Units[VRole]].FileName + REFUSED + VEdited);
      Continue;
    end;
    VUnit := UnitOf(VRole, pPlan[pTable.Units[VRole]], pTable.Ident);
    try
      VUnit.RemoveAll;
      SetText(pPlan[pTable.Units[VRole]], VUnit.Text);
    finally
      VUnit.Free;
    end;
  end;
end;

{ How many lines of the unit on disk the fresh one does not have; the event regions and the uses clauses do not count. }
function LostLines(pRole: TUnitRole; const pChange: TOrmFileChange; const pIdent: string): Integer;
const
  PAT_GUID = '^\s*\[''\{[0-9A-Fa-f-]+\}''\]';
  PAT_USES = '(?im)^[ \t]*uses\b[^;]*;';
var
  VUnit: TFevUnit;
  VNew: TDictionary<string, Boolean>;
  VLine: string;
  VGuid: TRegEx;
begin
  Result := 0;
  VGuid := TRegEx.Create(PAT_GUID);
  VNew := TDictionary<string, Boolean>.Create;
  VUnit := UnitOf(pRole, pChange, pIdent, {pOld=}True);
  try
    for VLine in pChange.NewText.Split([#10]) do
      VNew.AddOrSetValue(VLine.Trim.TrimRight([',', ';']), True);
    for VLine in TRegEx.Replace(VUnit.WithoutRegions, PAT_USES, '').Split([#10]) do
      if (VLine.Trim <> '') and not VNew.ContainsKey(VLine.Trim.TrimRight([',', ';'])) and not VGuid.IsMatch(VLine) then
        Inc(Result);
  finally
    VUnit.Free;
    VNew.Free;
  end;
end;

{ What the code of an event can do wrong on a server: a user interface name, a variable of a unit, IsNull of a value that has no NULL. }
procedure Warnings(const pFile: string; const pTable: TFevTable; const pEvent: TFevEvent; const pGlobals: TFevGlobalFinder; pSkipped: TStrings);
var
  VName, VFound: string;
  VMatch: TMatch;
  VField: TFevField;
  VSeen: TArray<string>;
begin
  if pEvent.Side.Warning <> '' then
    pSkipped.Add(pFile + WARN + pEvent.Name + ' runs on the server: ' + pEvent.Side.Warning);
  VSeen := nil;
  if Assigned(pGlobals) then
    for VName in OuterNames(pEvent.Body) do
    begin
      VFound := pGlobals(VName);
      if (VFound = '') or MatchText(VFound, VSeen) then
        Continue;
      VSeen := VSeen + [VFound];
      pSkipped.Add(pFile + WARN + pEvent.Name + ' uses ' + VName + ', ' + VFound + ': all threads of the server share it');
    end;
  VSeen := nil;
  for VMatch in TRegEx.Matches(BlankStringsAndComments(pEvent.Body), '(?i)\{\{\s*([^{}]+?)\s*\}\}\s*\.\s*IsNull\b') do
  begin
    VName := VMatch.Groups[1].Value;
    if pTable.Find(VName, VField) and not VField.KnowsNull and not MatchText(VName, VSeen) then
    begin
      VSeen := VSeen + [VName];
      pSkipped.Add(pFile + WARN + pEvent.Name + ' asks ' + VName + '.IsNull: a row object has no NULL for its type, so it is never null on the server');
    end;
  end;
end;

procedure NameRefused(const pFile, pPrefix: string; const pRefused: TArray<TFevRefusal>; pSkipped: TStrings);
var
  VRefusal: TFevRefusal;
begin
  for VRefusal in pRefused do
    pSkipped.Add(pFile + REFUSED_REGION + pPrefix + VRefusal.Event.Name + ', not generated: ' + VRefusal.Reason);
end;

{ Writes the regions of one unit; False = the unit stays without a change of its event code. }
function WriteUnit(pGen: TOrmGenerator; const pOptions: TFieldEventOptions; pRole: TUnitRole; const pIdent: string;  // dl:ok too-many-parameters@c882 -- FEV29-B: private helper with one caller; a record would only rename the values
  const pRegions: TArray<TFevRegion>; const pUnits: TArray<string>; var pChange: TOrmFileChange; pSkipped: TStrings): Boolean;
var
  VUnit: TFevUnit;
  VFile, VId: string;
  VMust: TArray<string>;
  VLost: Integer;
begin
  Result := False;
  VFile := pChange.FileName;
  VUnit := UnitOf(pRole, pChange, pIdent);
  try
    try
      if pOptions.WholeUnits and (pChange.Kind <> ockNew) then
      begin
        VLost := LostLines(pRole, pChange, pIdent);
        if VLost > 0 then
          pSkipped.Add(Format('%s%s%d line(s) of the unit are not in the fresh one; run repo update-orm instead when they were written by hand',
            [VFile, WARN, VLost]));
        VUnit.Carry(pChange.OldText);
      end;
      if (pRegions = nil) and (VUnit.Edited = nil) then
        VUnit.RemoveAll
      else
        VUnit.Apply(pRegions,
          function(const pId: string): Boolean
          begin
            Result := MatchText(OVERWRITE_ALL, pOptions.Overwrite) or MatchText(pId, pOptions.Overwrite) or
              (Assigned(pOptions.Ask) and pOptions.Ask(VFile, pId));
          end);
    except
      on E: EFevError do
      begin
        pSkipped.Add(VFile + REFUSED + E.Message);
        { a fresh unit would lose the code }
        if pOptions.WholeUnits and HasEventCode(pRole, pChange, pIdent) then
          SetText(pChange, pChange.OldText);
        Exit;
      end;
    end;
    for VId in VUnit.Kept do
      pSkipped.Add(VFile + REFUSED_REGION + VId + ', hand-edited: kept as it is; --overwrite-edited ' + VId.ToUpper + ' of repo update-orm replaces it');
    VMust := pUnits;
    VMust := VMust + [if pRole = urInterface then EVENT_ROW_UNIT else SYSUTILS];
    { 2.10: the units of update-orm keep the stream form they have }
    if not pOptions.WholeUnits then
      pGen.Form := OrmKeptForm(if pRole = urClass then pChange.NewText else '', pChange.NewText, pOptions.Form);
    if VUnit.Ids <> nil then
      VUnit.Text := pGen.WithNeededUnits(VUnit.Text, VUnit.Contents({pInterface=}True), VUnit.Contents({pInterface=}False), KnownNames, VMust);
    SetText(pChange, VUnit.Text);
    Result := VUnit.Ids <> nil;
  finally
    VUnit.Free;
  end;
end;

{ Whether the row object of the table has EventRow, in the plan or in the folder. '' = it has, or nobody can say. }
function MissingRow(const pTable: TTablePlan; const pOptions: TFieldEventOptions; const pPlan: TArray<TOrmFileChange>): string;
var
  VFile: string;
  VText: string;
begin
  VFile := '';
  if pTable.Units[urInterface] >= 0 then
    VText := pPlan[pTable.Units[urInterface]].NewText
  else if pOptions.CodeDir = '' then
    Exit('')
  else
  begin
    VFile := TPath.Combine(pOptions.CodeDir, ORM_INTF_PREFIX + pTable.Ident + ORM_FILE_EXT);
    VText := if TFile.Exists(VFile) then TSourceFile.ReadAllText(VFile) else '';
  end;
  Result := if ContainsText(VText, 'function EventRow') then '' else
    'Imc' + pTable.Ident + ' has no EventRow; run repo gen-orm or repo update-orm --field-events on for its unit';
end;

{ The unit with TMicEventRow: once, unless a folder or the index has it. }
procedure PlanRowUnit(const pOptions: TFieldEventOptions; var pPlan: TArray<TOrmFileChange>);
var
  VLines: TStringList;
begin
  if pOptions.CodeDir = '' then
    Exit; // it belongs beside the row objects
  if Assigned(pOptions.Resolver) and (pOptions.Resolver(ORM_UNIT_QUERY + EVENT_ROW_UNIT) <> '') then
    Exit;
  if OrmBaseUnitFile(EVENT_ROW_UNIT, [pOptions.CodeDir, pOptions.ServerDir]) <> '' then
    Exit;

  VLines := TStringList.Create;
  try
    VLines.AddStrings(EventRowUnitLines);
    pPlan := pPlan + [OrmPlanFile(TPath.Combine(pOptions.CodeDir, EVENT_ROW_UNIT + ORM_FILE_EXT), VLines)];
  finally
    VLines.Free;
  end;
end;

{ An event of a grid view, or of a dataset without one table, belongs to a form; no generated unit has a place for it. }
procedure NameFormEvents(pRepo: TFDConnection; pSkipped: TStrings);
var
  VEvent: TFrEventSide;
begin
  for VEvent in LoadEventSides(pRepo) do
    if (VEvent.Scope = EVENT_SCOPE_VIEW) and not SameText(VEvent.Side, EVENT_SIDE_CLIENT) then
      pSkipped.Add(RUN_NAME + WARN + VEvent.Path + ' is marked ' + VEvent.Side + ' and belongs to a grid view of a form, not to a table: not generated')
    else if VEvent.IsOfDataset and (VEvent.Note <> '') and not SameText(VEvent.Side, EVENT_SIDE_CLIENT) then
      pSkipped.Add(RUN_NAME + WARN + VEvent.Path + ' is not generated: ' + VEvent.Note);
end;

procedure AddTo(pRepo: TFDConnection; pGen: TOrmGenerator; const pTable: TTablePlan; const pOptions: TFieldEventOptions;
  var pPlan: TArray<TOrmFileChange>; pSkipped: TStrings; var pAny: Boolean);
var
  VTable: TFevTable;
  VRefused: TArray<TFevRefusal>;
  VRegions: TArray<TFevRegion>;
  VUnits: TArray<string>;
  VEvent: TFevEvent;
  VRefusal: TFevRefusal;
  VMissing, VFile: string;
  VNotThere: TArray<string>;
  VWritten: Boolean;
begin
  VTable := LoadEventTable(pRepo, pGen, pTable.Table);
  if not VTable.HasCode and (VTable.Refused = nil) then
    pGen.LoadTable(pTable.Table);
  if pTable.Units[urClass] >= 0 then
  begin
    VFile := pPlan[pTable.Units[urClass]].FileName;
    NameRefused(VFile, PrefixOf(urClass, pTable.Ident), VTable.Refused, pSkipped);
    for VEvent in VTable.CalcEvents do
      Warnings(VFile, VTable, VEvent, pOptions.Globals, pSkipped);
    VWritten := WriteUnit(pGen, pOptions, urClass, pTable.Ident, OrmClassRegions(VTable), nil, pPlan[pTable.Units[urClass]], pSkipped);
    pAny := pAny or VWritten;
    { the class and its interface change together }
    if (pTable.Units[urInterface] >= 0) and (VWritten or not VTable.HasCode) then
      WriteUnit(pGen, pOptions, urInterface, pTable.Ident, OrmInterfaceRegions(VTable), nil, pPlan[pTable.Units[urInterface]], pSkipped);
  end;
  if pTable.Units[urServer] < 0 then
    Exit;
  VFile := pPlan[pTable.Units[urServer]].FileName;
  VRegions := ServerEventRegions(VTable, VRefused, VUnits);
  NameRefused(VFile, PrefixOf(urServer, pTable.Ident), VRefused, pSkipped);
  if VRegions <> nil then
  begin
    VMissing := MissingRow(pTable, pOptions, pPlan);
    if VMissing <> '' then
      pSkipped.Add(VFile + WARN + VMissing);
  end;
  VNotThere := nil;
  for VRefusal in VRefused do
    VNotThere := VNotThere + [VRefusal.Event.Name];
  for VEvent in VTable.Events do
    if not MatchText(VEvent.Name, VNotThere) then
      Warnings(VFile, VTable, VEvent, pOptions.Globals, pSkipped);
  VWritten := WriteUnit(pGen, pOptions, urServer, pTable.Ident, VRegions, VUnits, pPlan[pTable.Units[urServer]], pSkipped);
  pAny := pAny or VWritten;
end;

procedure PlanFieldEvents(pRepo: TFDConnection; const pOptions: TFieldEventOptions; var pPlan: TArray<TOrmFileChange>; pSkipped: TStrings);
var
  VGen: TOrmGenerator;
  VTables: TArray<TTablePlan>;
  VTable: TTablePlan;
  VAny: Boolean;
begin
  if (pOptions.Mode = feLeave) and not pOptions.WholeUnits then
    Exit;
  VGen := TOrmGenerator.Create(pRepo);
  try
    VGen.Form := pOptions.Form;
    VGen.UnitResolver := pOptions.Resolver;
    VGen.EnumSource := OrmEnumSourceFile([pOptions.CodeDir, pOptions.ServerDir]);
    VGen.DomainBinds := MergeDomainBinds(LoadDomainBinds(pRepo), pOptions.Binds);
    VTables := TablesOfPlan(VGen, pPlan);
    case pOptions.Mode of
      feLeave: KeepUnits(VTables, pPlan, pSkipped);
      feOff:
        for VTable in VTables do
          RemoveFrom(VTable, pOptions, pPlan, pSkipped);
      feOn:
        begin
          VAny := False;
          for VTable in VTables do
            AddTo(pRepo, VGen, VTable, pOptions, pPlan, pSkipped, VAny);  // dl:ok query-in-loop@72f6 -- FEV29-B: one read per table of the run, a few tables; LoadTable is the shared reader
          NameFormEvents(pRepo, pSkipped);
          if VAny then
            PlanRowUnit(pOptions, pPlan);
          if VAny and not Assigned(pOptions.Globals) then
            pSkipped.Add(RUN_NAME + WARN + 'the check for variables of a unit did not run: no project index (--db)');
        end;
    end;
  finally
    VGen.Free;
  end;
end;

end.
