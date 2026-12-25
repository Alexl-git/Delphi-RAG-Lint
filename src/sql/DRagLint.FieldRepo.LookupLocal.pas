unit DRagLint.FieldRepo.LookupLocal;  // dl:ok unit-used-by-no-unit@ff5f -- REVIEWED 2026-12-01 INT 3b:

{ drag-lint 1.62 -- lookup fallback tiers 1 / 2: the plan of a generated TFDTable / TFDQuery that holds a lookup table
  (spec docs\superpowers\specs\2026-12-01-fieldrepo-lookup-source-design.md section 5.2; contract
  2026-12-01-contracts-162.md section 2.5). Owned by lane LOOKUP-LOCAL (scaffold: LOOKUP-SPEC commit 1).
  DRagLint.CLI.RepoDfmWrite hands the two callbacks to the planner when fieldrepo.lookup.tier is 1 or 2.

  One component per lookup table, an UNCHECKED change set of write-dfm: the object in the DFM of the target (the form,
  or the data module named by fieldrepo.lookup.local.module, or the module the dataset's Connection names), its
  declaration in the class of that unit, FireDAC.Comp.Client in the uses of that unit when missing, and the unit of the
  module in the implementation uses of the form unit when the form does not use it yet. The probe and the plan share one
  computation, so what the probe offers is what the plan writes. Nothing is written here: the plan returns file changes
  (TOrmFileChange) for the planner / ApplyOrmChanges. }

interface

uses
  DRagLint.FieldRepo.LookupTier, // dl:unit DRagLint.FieldRepo.LookupTier accepted -- the local lookup query is the tier contract (contracts-162 2.6) owned by LookupTier
  DRagLint.FieldRepo.LookupFacts,
  DRagLint.FieldRepo.LookupSource;

/// <summary>The tier 1 / 2 probe: can a generated or reused local dataset supply the table to the form?</summary>
/// <param name="pSettings">The project's lookup settings (tier, component kind, module).</param>
/// <param name="pFacts">The index facts: the data modules of the project (Modules). Without an index
/// (TNoLookupFacts) the module is looked for beside the form.</param>
/// <returns>The probe. For a request it answers Tier = pSettings.Tier and either Available = True with Kind 'table' /
/// 'query' and RefName = the component a DFM names (bare in the form, 'Module.Component' in a data module; an existing
/// generated component of the same table is REUSED, tblLookup&lt;T&gt;2, 3 ... on a name used by another table), or
/// Available = False, Kind 'none' and the Reason: tier not set (names fieldrepo.lookup.tier), tier 3 (not a local
/// tier), no table, the dataset not in the form, the connection of the dataset not stated in a DFM (names
/// fieldrepo.lookup.local.module), the module not found, a DFM or unit that cannot be edited safely (the DFM writer's
/// refusals: conditional compilation, a line that holds other code) or holds a non-ASCII byte.</returns>
/// <remarks>
/// The probe never writes. It reads the DFM of the form and of the module and the units beside them.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: Default, DRagLint.FieldRepo.LookupLocal.PlanOf</para>
/// <para>Returns: Default(TLookupFallback)</para>
/// <seealso cref="DRagLint.FieldRepo.LookupLocal.PlanOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LookupLocalProbe(const pSettings: TLookupSettings; const pFacts: ILookupFacts): TLookupFallbackProbe;  // dl:ok unused-public-symbol@009d -- REVIEWED 2026-12-01 INT 3b: public API pinned by its DUnit test project under tests\fieldrepo (outside the cli closure) and by contracts-162

/// <summary>The tier 1 / 2 plan: the file changes that add the local dataset.</summary>
/// <param name="pSettings">The project's lookup settings.</param>
/// <param name="pFacts">The index facts.</param>
/// <returns>The plan callback. For an available fallback it returns the changed files in this order: the DFM of the
/// target (the new object, `Connection`, `UpdateOptions.ReadOnly = True`, `TableName` / `SQL.Strings`), the unit of the
/// target (the declaration; `FireDAC.Comp.Client` in the interface uses when missing), and, when the target is a data
/// module the form unit does not use, the form unit (the module's unit in the implementation uses). A REUSED component
/// plans no change at all. pWireLine is '' (the wiring is a DFM property, LookupDataSet = Fallback.RefName).
/// Raises EDfmWriteError when the fallback is not available (the planner calls the plan only after an available
/// probe) or when pFallback.RefName is not what the files give now (a stale probe).</returns>
/// <exception cref="EDfmWriteError">The fallback is not available, or the probe is stale.</exception>
/// <remarks>
/// The plan reads the files at the time of the call. The planner has to give a second lookup into the same
/// table the files of the first one (or call the probe again after applying), else it generates the component twice.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.FieldRepo.LookupLocal.PlanOf, System.SysUtils.Exception.Create/1, System.SysUtils.Exception.CreateFmt, System.SysUtils.SameText/2</para>
/// <para>Returns: VPlan.Changes</para>
/// <seealso cref="DRagLint.FieldRepo.LookupLocal.PlanOf"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LookupLocalPlan(const pSettings: TLookupSettings; const pFacts: ILookupFacts): TLookupFallbackPlan;  // dl:ok unused-public-symbol@325f -- REVIEWED 2026-12-01 INT 3b: public API pinned by its DUnit test project under tests\fieldrepo (outside the cli closure) and by contracts-162

implementation

uses
  DRagLint.Core.Encoding,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.DfmRead,
  DRagLint.FieldRepo.OrmGen;

const
  CLASS_TABLE = 'TFDTable';
  CLASS_QUERY = 'TFDQuery';
  CLASS_CONNECTION = 'TFDConnection';
  PREFIX_TABLE = 'tblLookup';
  PREFIX_QUERY = 'qryLookup';
  UNIT_FIREDAC = 'FireDAC.Comp.Client';
  KIND_NONE = 'none';
  MAX_SUFFIX = 99;
  MAX_ASCII_BYTE = 127;
  TIER_LAYER = 3;
  STEP = '  ';
  SQL_PREFIX = 'SELECT * FROM ';

type
  /// One DFM + unit pair a component can be generated into.
  TLocalTarget = record
    DfmFile: string;
    PasFile: string;
    RootName: string;
    RootClass: string;
    UnitName: string;
    IsForm: Boolean;
  end;

  /// The shared result of the probe and the plan.
  TLocalPlan = record
    Ok: Boolean;
    Reason: string;
    Kind: string;
    RefName: string;
    Changes: TArray<TOrmFileChange>;
  end;

  TUsesToken = record
    Text: string;
    Pos: Integer;
    Len: Integer;
  end;

function NoPlan(const pReason: string): TLocalPlan;
begin
  Result:= Default(TLocalPlan);
  Result.Reason:= pReason;
  Result.Kind:= KIND_NONE;
end;

{ The bytes of a source file; 7-bit ASCII only, because ApplyOrmChanges writes the text back as ASCII. }
function ReadAscii(const pFile: string): TBytes;
var
  VByte: Byte;
begin
  if not TFile.Exists(pFile) then
    raise EDfmWriteError.CreateFmt('%s does not exist', [pFile]);
  Result:= TSourceFile.ReadAllBytes(pFile);
  for VByte in Result do
    if VByte > MAX_ASCII_BYTE then
      raise EDfmWriteError.CreateFmt('%s holds a non-ASCII byte: the file is left alone', [ExtractFileName(pFile)]);
end;

function AsText(const pBytes: TBytes): string;
begin
  Result:= TEncoding.ASCII.GetString(pBytes);
end;

function FileChange(const pFile: string; const pOldBytes, pNewBytes: TBytes): TOrmFileChange;
begin
  Result:= Default(TOrmFileChange);
  Result.FileName:= pFile;
  Result.OldText:= AsText(pOldBytes);
  Result.NewText:= AsText(pNewBytes);
  Result.Kind:= if Result.OldText = Result.NewText then ockUnchanged else ockChanged;
end;

function SamePath(const pA, pB: string): Boolean;
begin
  Result:= SameText(ExpandFileName(pA), ExpandFileName(pB));
end;

{ ---- uses clause editing (text level; comments, directives and strings are skipped) ---- }

function IsIdentChar(pChar: Char): Boolean;
begin
  Result:= CharInSet(pChar, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']);
end;

function SkipPast(const pText, pEnd: string; pFrom: Integer): Integer;
begin
  Result:= pText.IndexOf(pEnd, pFrom);
  Result:= if Result < 0 then pText.Length else Result + pEnd.Length;
end;

function LiteralEnd(const pText: string; pFrom: Integer): Integer;
begin
  Result:= pFrom + 1;
  while Result < pText.Length do
  begin
    if pText[Result + 1] = '''' then
    begin
      if (Result + 1 < pText.Length) and (pText[Result + 2] = '''') then
        Inc(Result)
      else
        Exit(Result + 1);
    end;
    Inc(Result);
  end;
end;

function Tokens(const pText: string): TArray<TUsesToken>;
var
  VList: TArray<TUsesToken>;
  VPos, VStart: Integer;
  VChar: Char;

  procedure Add(pFrom, pTo: Integer);
  var
    VToken: TUsesToken;
  begin
    VToken.Pos:= pFrom;
    VToken.Len:= pTo - pFrom;
    VToken.Text:= pText.Substring(pFrom, pTo - pFrom);
    VList:= VList + [VToken];
  end;

begin
  VList:= nil;
  VPos:= 0;
  while VPos < pText.Length do
  begin
    VChar:= pText[VPos + 1];
    VStart:= VPos;
    if VChar = '{' then
      VPos:= SkipPast(pText, '}', VPos)
    else if (VChar = '(') and (VPos + 1 < pText.Length) and (pText[VPos + 2] = '*') then
      VPos:= SkipPast(pText, '*)', VPos + 2)
    else if (VChar = '/') and (VPos + 1 < pText.Length) and (pText[VPos + 2] = '/') then
    begin
      VPos:= pText.IndexOf(#10, VPos);
      VPos:= if VPos < 0 then pText.Length else VPos + 1;
    end
    else if VChar = '''' then
    begin
      VPos:= LiteralEnd(pText, VPos);
      Add(VStart, VPos);
    end
    else if IsIdentChar(VChar) then
    begin
      while (VPos < pText.Length) and IsIdentChar(pText[VPos + 1]) do
        Inc(VPos);
      Add(VStart, VPos);
    end
    else
    begin
      Inc(VPos);
      if not CharInSet(VChar, [' ', #9, #13, #10]) then
        Add(VStart, VPos);
    end;
  end;
  Result:= VList;
end;

function SectionIndex(const pTokens: TArray<TUsesToken>; const pSection: string): Integer;
var
  VI: Integer;
begin
  for VI:= 0 to High(pTokens) do
    if SameText(pTokens[VI].Text, pSection) then
      Exit(VI);
  raise EDfmWriteError.CreateFmt('the unit has no %s section', [pSection]);
end;

{ The index of the `uses` token that follows the section word, -1 = the section has no uses clause. }
function UsesIndex(const pTokens: TArray<TUsesToken>; pSection: Integer): Integer;
begin
  Result:= if (pSection < High(pTokens)) and SameText(pTokens[pSection + 1].Text, 'uses') then pSection + 1 else -1;
end;

function UsesHas(const pText, pSection, pUnit: string): Boolean;
var
  VTokens: TArray<TUsesToken>;
  VI: Integer;
begin
  Result:= False;
  VTokens:= Tokens(pText);
  VI:= UsesIndex(VTokens, SectionIndex(VTokens, pSection));
  if VI < 0 then
    Exit;
  Inc(VI);
  while (VI <= High(VTokens)) and (VTokens[VI].Text <> ';') do
  begin
    if SameText(VTokens[VI].Text, pUnit) then
      Exit(True);
    Inc(VI);
  end;
end;

function EolOf(const pText: string): string;
begin
  Result:= if pText.Contains(#13#10) then #13#10 else #10;
end;

{ Adds pUnit to the uses clause of the section; a section without a clause gets one right after its word. }
function UsesAdded(const pText, pSection, pUnit: string): string;
var
  VTokens: TArray<TUsesToken>;
  VSection, VUses, VEnd, VAt: Integer;
  VEol: string;
begin
  VTokens:= Tokens(pText);
  VSection:= SectionIndex(VTokens, pSection);
  VUses:= UsesIndex(VTokens, VSection);
  VEol:= EolOf(pText);
  if VUses < 0 then
  begin
    VAt:= VTokens[VSection].Pos + VTokens[VSection].Len;
    Exit(pText.Substring(0, VAt) + VEol + VEol + 'uses' + VEol + STEP + pUnit + ';' + pText.Substring(VAt));
  end;
  VEnd:= VUses + 1;
  while (VEnd <= High(VTokens)) and (VTokens[VEnd].Text <> ';') do
    Inc(VEnd);
  if VEnd > High(VTokens) then
    raise EDfmWriteError.CreateFmt('the %s uses clause has no end', [pSection]);
  VAt:= VTokens[VEnd - 1].Pos + VTokens[VEnd - 1].Len;
  Result:= pText.Substring(0, VAt) + ',' + VEol + STEP + pUnit + pText.Substring(VAt);
end;

{ ---- targets ---- }

function RootOf(pDoc: TDfmDocument): TDfmwObject;
begin
  Result:= pDoc.Objects[0];
end;

function TargetOfDfm(const pDfmFile, pUnitName: string; pIsForm: Boolean): TLocalTarget;
var
  VDoc: TDfmDocument;
begin
  VDoc:= TDfmDocument.Create(ReadAscii(pDfmFile), pDfmFile);
  try
    Result.DfmFile:= pDfmFile;
    Result.PasFile:= ChangeFileExt(pDfmFile, '.pas');
    Result.RootName:= RootOf(VDoc).Name;
    Result.RootClass:= RootOf(VDoc).ObjClass;
    Result.UnitName:= if pUnitName <> '' then pUnitName else ChangeFileExt(ExtractFileName(pDfmFile), '');
    Result.IsForm:= pIsForm;
  finally
    VDoc.Free;
  end;
end;

{ The root component of a DFM; '' for a DFM this editor cannot read (it is then no candidate module). }
function RootNameOrEmpty(const pFile: string): string;
begin
  try
    Result:= DfmRootName(pFile);
  except
    on EDfmWriteError do
      Result:= '';
  end;
end;

{ The data module whose root component is pRoot: the index first, else a DFM of the form's folder. }
function FindModule(const pFacts: ILookupFacts; const pFormFile, pRoot: string; out pTarget: TLocalTarget): Boolean;
var
  VModule: TLookupModule;
  VFile: string;
begin
  Result:= False;
  pTarget:= Default(TLocalTarget);
  for VModule in pFacts.Modules do
    if SameText(VModule.RootName, pRoot) and (VModule.DfmFile <> '') then
    begin
      pTarget:= TargetOfDfm(VModule.DfmFile, VModule.UnitName, SamePath(VModule.DfmFile, pFormFile));
      Exit(True);
    end;
  for VFile in TDirectory.GetFiles(ExtractFilePath(pFormFile), '*.dfm') do
    if SameText(RootNameOrEmpty(VFile), pRoot) then
    begin
      pTarget:= TargetOfDfm(VFile, '', SamePath(VFile, pFormFile));
      Exit(True);
    end;
end;

function ChildNames(pDoc: TDfmDocument; pParent: Integer): TArray<string>;
var
  VI: Integer;
begin
  Result:= nil;
  for VI:= pParent + 1 to High(pDoc.Objects) do
    if pDoc.Objects[VI].Parent = pParent then
      Result:= Result + [pDoc.Objects[VI].Name];
end;

{ The only TFDConnection of a DFM, '' when there are none or several. }
function OnlyConnection(pDoc: TDfmDocument; out pCount: Integer): string;
var
  VObject: TDfmwObject;
begin
  Result:= '';
  pCount:= 0;
  for VObject in pDoc.Objects do
    if SameText(VObject.ObjClass, CLASS_CONNECTION) then
    begin
      Inc(pCount);
      Result:= VObject.Name;
    end;
  if pCount <> 1 then
    Result:= '';
end;

function Squash(const pText: string): string;
var
  VChar: Char;
  VBuilder: TStringBuilder;
begin
  VBuilder:= TStringBuilder.Create;
  try
    for VChar in pText do
      if not CharInSet(VChar, [' ', #9, #13, #10, '(', ')', '''']) then
        VBuilder.Append(VChar);
    Result:= VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

{ True when the object is a generated lookup source of the class and table. }
function ReadsTable(pDoc: TDfmDocument; pObject: Integer; pQuery: Boolean; const pTable: string): Boolean;
var
  VText: string;
begin
  Result:= if pQuery then SameText(pDoc.Objects[pObject].ObjClass, CLASS_QUERY) and pDoc.TryProp(pObject, 'SQL.Strings', VText)
      and SameText(Squash(VText), Squash(SQL_PREFIX + pTable))
    else SameText(pDoc.Objects[pObject].ObjClass, CLASS_TABLE) and pDoc.TryProp(pObject, 'TableName', VText)
      and SameText(VText, pTable);
end;

function NameIndex(pDoc: TDfmDocument; const pName: string): Integer;
var
  VI: Integer;
begin
  Result:= -1;
  for VI:= 0 to High(pDoc.Objects) do
    if SameText(pDoc.Objects[VI].Name, pName) then
      Exit(VI);
end;

function SqlLines(const pTable: string): TArray<string>;
var
  VParts: TArray<string>;
  VI: Integer;
begin
  VParts:= DfmStringLiteral(SQL_PREFIX + pTable).Split([#13#10]);
  Result:= ['  SQL.Strings = ('];
  for VI:= 0 to High(VParts) do
    Result:= Result + [STEP + STEP + (if VI = 0 then VParts[VI].TrimLeft else VParts[VI]) + (if VI = High(VParts) then ')' else '')];
end;

{ The line(s) that name the table: the SQL of a query, TableName of a table. }
function TableLines(const pTable: string; pQuery: Boolean): TArray<string>;
begin
  if pQuery then
    Exit(SqlLines(pTable));
  Result:= ['  TableName =' + DfmStringLiteral(pTable)];
end;

function BlockOf(const pName, pClass, pConnection, pTable: string; pQuery: Boolean): TArray<string>;
begin
  Result:= ['object ' + pName + ': ' + pClass, '  Connection = ' + pConnection, '  UpdateOptions.ReadOnly = True']
    + TableLines(pTable, pQuery) + ['end'];
end;

{ The connection property of the generated component, as written in the DFM of pTarget. }
function ConnectionFor(const pTarget: TLocalTarget; pTargetDoc: TDfmDocument; const pDataset, pConn: string): string;
var
  VDot, VCount: Integer;
  VOnly: string;
begin
  VDot:= pConn.IndexOf('.');
  if (VDot > 0) and SameText(pConn.Substring(0, VDot), pTarget.RootName) then
    Exit(pConn.Substring(VDot + 1));
  if (pConn <> '') and (VDot < 0) and pTarget.IsForm then
    Exit(pConn);
  VOnly:= OnlyConnection(pTargetDoc, VCount);
  if VOnly <> '' then
    Exit(VOnly);
  if (VDot > 0) and (VCount = 0) then
    Exit(pConn);  // a connection of another module, named as the dataset names it
  if pConn = '' then
    raise EDfmWriteError.CreateFmt('the connection of %s is not stated in a DFM and %s has %d %s components: name its connection',
      [pDataset, pTarget.RootName, VCount, CLASS_CONNECTION]);
  raise EDfmWriteError.CreateFmt('%s has %d %s components: the connection %s of %s is a component of its form; name the one to take',
    [pTarget.RootName, VCount, CLASS_CONNECTION, pConn, pDataset]);
end;

const
  NOT_STATED = 'the connection of %s is not stated in a DFM: name fieldrepo.lookup.local.module';

{ Chooses the target of the generated component: the module of the setting, else the module the dataset's Connection
  names, else the form itself when the connection is a component of the form. }
function ChooseTarget(const pSettings: TLookupSettings; const pFacts: ILookupFacts; const pRequest: TLookupRequest;
  pFormDoc: TDfmDocument; out pTarget: TLocalTarget; out pConn: string): Boolean;
var
  VDataset: Integer;
  VName, VModule: string;
begin
  VName:= if pRequest.DatasetName <> '' then pRequest.DatasetName else 'the lookup dataset';
  pConn:= '';
  if pRequest.DatasetName <> '' then
  begin
    VDataset:= pFormDoc.FindObject(pRequest.DatasetName, '');
    if VDataset < 0 then
      raise EDfmWriteError.CreateFmt('%s is not in %s', [pRequest.DatasetName, ExtractFileName(pRequest.FormFile)]);
    pConn:= if pFormDoc.TryProp(VDataset, 'Connection', pConn) then pConn.Trim else '';
  end;
  if pSettings.LocalModule <> '' then
  begin
    if FindModule(pFacts, pRequest.FormFile, pSettings.LocalModule, pTarget) then
      Exit(True);
    raise EDfmWriteError.CreateFmt('the data module %s (fieldrepo.lookup.local.module) was not found', [pSettings.LocalModule]);
  end;
  if pConn = '' then
    raise EDfmWriteError.CreateFmt(NOT_STATED, [VName]);
  if pConn.Contains('.') then
  begin
    VModule:= pConn.Substring(0, pConn.IndexOf('.'));
    if FindModule(pFacts, pRequest.FormFile, VModule, pTarget) then
      Exit(True);
    raise EDfmWriteError.CreateFmt('the data module %s, which holds the connection of %s, was not found: name fieldrepo.lookup.local.module',
      [VModule, VName]);
  end;
  if pFormDoc.FindObject(pConn, '') < 0 then
    raise EDfmWriteError.CreateFmt(NOT_STATED, [VName]);
  pTarget:= TargetOfDfm(pRequest.FormFile, '', True);
  Result:= True;
end;

function NewName(pDoc: TDfmDocument; const pPrefix, pTable: string; pQuery: Boolean; out pReuse: Boolean): string;
var
  VN, VIndex: Integer;
  VBase: string;
  VChar: Char;
  VBuilder: TStringBuilder;
begin
  VBuilder:= TStringBuilder.Create;
  try
    for VChar in pTable do
      VBuilder.Append(if CharInSet(VChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then VChar else '_');
    VBase:= pPrefix + VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
  pReuse:= False;
  for VN:= 1 to MAX_SUFFIX do
  begin
    Result:= if VN = 1 then VBase else VBase + IntToStr(VN);
    VIndex:= NameIndex(pDoc, Result);
    if VIndex < 0 then
      Exit;
    if ReadsTable(pDoc, VIndex, pQuery, pTable) then
    begin
      pReuse:= True;
      Exit;
    end;
  end;
  raise EDfmWriteError.CreateFmt('no free name %sN for the lookup of %s', [VBase, pTable]);
end;

function PlanOf(const pSettings: TLookupSettings; const pFacts: ILookupFacts; const pRequest: TLookupRequest): TLocalPlan;
var
  VFormDoc, VDoc: TDfmDocument;
  VTarget: TLocalTarget;
  VConn, VName, VClass, VPasText, VFormText: string;
  VQuery, VReuse: Boolean;
  VSiblings: TArray<string>;
  VDfmBytes, VPasBytes, VFormBytes: TBytes;
  VUnit: TDfmUnitDocument;
begin
  Result:= NoPlan('');
  if pSettings.Tier = 0 then
    Exit(NoPlan(Format('no dataset holds %s unfiltered; set fieldrepo.lookup.tier (1, 2 or 3) to let DL generate a lookup source',
      [pRequest.Table])));
  if pSettings.Tier = TIER_LAYER then
    Exit(NoPlan('tier 3 supplies lookups through the lookup layer, not a local component'));
  if pRequest.Table = '' then
    Exit(NoPlan('the lookup names no table'));
  VQuery:= SameText(pSettings.LocalComponent, LOOKUP_LOCAL_QUERY);
  try
    VFormDoc:= TDfmDocument.Create(ReadAscii(pRequest.FormFile), pRequest.FormFile);
    try
      ChooseTarget(pSettings, pFacts, pRequest, VFormDoc, VTarget, VConn);
      VDfmBytes:= ReadAscii(VTarget.DfmFile);
      VDoc:= if VTarget.IsForm then VFormDoc else TDfmDocument.Create(VDfmBytes, VTarget.DfmFile);
      try
        VName:= NewName(VDoc, if VQuery then PREFIX_QUERY else PREFIX_TABLE, pRequest.Table, VQuery, VReuse);
        Result.Kind:= if VQuery then 'query' else 'table';
        Result.RefName:= if VTarget.IsForm then VName else VTarget.RootName + '.' + VName;
        Result.Ok:= True;
        if VReuse then
          Exit;
        VClass:= if VQuery then CLASS_QUERY else CLASS_TABLE;
        VSiblings:= ChildNames(VDoc, 0);
        VDoc.InsertChild(0, BlockOf(VName, VClass, ConnectionFor(VTarget, VDoc, pRequest.DatasetName, VConn), pRequest.Table, VQuery),
          VSiblings);
        VPasBytes:= ReadAscii(VTarget.PasFile);
        VUnit:= TDfmUnitDocument.Create(VPasBytes, VTarget.PasFile);
        try
          VUnit.AddField(VTarget.RootClass, VName, VClass, VSiblings);
          VPasText:= AsText(VUnit.Output);
        finally
          VUnit.Free;
        end;
        if not (UsesHas(VPasText, 'interface', UNIT_FIREDAC) or UsesHas(VPasText, 'implementation', UNIT_FIREDAC)) then
          VPasText:= UsesAdded(VPasText, 'interface', UNIT_FIREDAC);
        Result.Changes:= [FileChange(VTarget.DfmFile, VDfmBytes, VDoc.Output),
          FileChange(VTarget.PasFile, VPasBytes, TEncoding.ASCII.GetBytes(VPasText))];
        if not VTarget.IsForm then
        begin
          VFormBytes:= ReadAscii(ChangeFileExt(pRequest.FormFile, '.pas'));
          VFormText:= AsText(VFormBytes);
          if not (pFacts.UnitUses(ChangeFileExt(pRequest.FormFile, '.pas'), VTarget.UnitName) or UsesHas(VFormText, 'interface', VTarget.UnitName)
            or UsesHas(VFormText, 'implementation', VTarget.UnitName)) then
            Result.Changes:= Result.Changes + [FileChange(ChangeFileExt(pRequest.FormFile, '.pas'), VFormBytes,
              TEncoding.ASCII.GetBytes(UsesAdded(VFormText, 'implementation', VTarget.UnitName)))];
        end;
      finally
        if VDoc <> VFormDoc then
          VDoc.Free;
      end;
    finally
      VFormDoc.Free;
    end;
  except
    on E: EDfmWriteError do
      Result:= NoPlan(E.Message);
    on E: EInOutError do
      Result:= NoPlan(E.Message);
    on E: EStreamError do
      Result:= NoPlan(E.Message);
  end;
end;

function LookupLocalProbe(const pSettings: TLookupSettings; const pFacts: ILookupFacts): TLookupFallbackProbe;
var
  VSettings: TLookupSettings;
begin
  VSettings:= pSettings;
  Result:=
    function(const pRequest: TLookupRequest): TLookupFallback
    var
      VPlan: TLocalPlan;
    begin
      VPlan:= PlanOf(VSettings, pFacts, pRequest);
      Result:= Default(TLookupFallback);
      Result.Tier:= VSettings.Tier;
      Result.Kind:= VPlan.Kind;
      Result.Available:= VPlan.Ok;
      Result.Reason:= VPlan.Reason;
      Result.RefName:= VPlan.RefName;
    end;
end;

function LookupLocalPlan(const pSettings: TLookupSettings; const pFacts: ILookupFacts): TLookupFallbackPlan;
var
  VSettings: TLookupSettings;
begin
  VSettings:= pSettings;
  Result:=
    function(const pRequest: TLookupRequest; const pFallback: TLookupFallback; out pWireLine: string):
      TArray<TOrmFileChange>
    var
      VPlan: TLocalPlan;
    begin
      pWireLine:= '';
      if not pFallback.Available then
        raise EDfmWriteError.Create(pFallback.Reason);
      VPlan:= PlanOf(VSettings, pFacts, pRequest);
      if not VPlan.Ok then
        raise EDfmWriteError.Create(VPlan.Reason);
      if not SameText(VPlan.RefName, pFallback.RefName) then
        raise EDfmWriteError.CreateFmt('the files changed since the probe: %s is now %s', [pFallback.RefName, VPlan.RefName]);
      Result:= VPlan.Changes;
    end;
end;

end.
