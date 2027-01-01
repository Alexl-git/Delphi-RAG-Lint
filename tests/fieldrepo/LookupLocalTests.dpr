program LookupLocalTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.62 lane LOOKUP-LOCAL -- console tests for DRagLint.FieldRepo.LookupLocal: the tier 1 / 2 fallback of the
  lookup source resolution (spec docs\superpowers\specs\2026-12-01-fieldrepo-lookup-source-design.md section 5.2,
  contract 2026-12-01-contracts-162.md section 2.5): the probe, the plan (a generated TFDTable / TFDQuery in the form or
  in the module named by fieldrepo.lookup.local.module), the declaration, the uses entries, the reuse of a generated
  component and the refusals. The plans are compared byte for byte with the files under
  tests\fixtures\fieldrepo\lookupsrc\<fixture>\expected\ and APPLIED into a work folder; DLT.T4e2.FieldrepoLookupLocal
  then compiles and loads each applied fixture with dcc.

  Usage: LookupLocalTests <fixture root> <work folder>
  Output: one PASS / FAIL line per check, then "SUMMARY pass=N fail=M". Exit code 0 only when fail=0. }

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DRagLint.Core.DelphiName in '..\..\src\core\DRagLint.Core.DelphiName.pas',
  DRagLint.Core.NameRegEx in '..\..\src\core\DRagLint.Core.NameRegEx.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.FieldRepo.OrmNames in '..\..\src\sql\DRagLint.FieldRepo.OrmNames.pas',
  DRagLint.FieldRepo.DfmWrite in '..\..\src\sql\DRagLint.FieldRepo.DfmWrite.pas',
  DRagLint.Sql.WideBind in '..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.FieldRepo.DomainBind in '..\..\src\sql\DRagLint.FieldRepo.DomainBind.pas',
  DRagLint.FieldRepo.OrmGen in '..\..\src\sql\DRagLint.FieldRepo.OrmGen.pas',
  DRagLint.FieldRepo.LookupTier in '..\..\src\sql\DRagLint.FieldRepo.LookupTier.pas',
  DRagLint.FieldRepo.LookupFacts in '..\..\src\sql\DRagLint.FieldRepo.LookupFacts.pas',
  DRagLint.FieldRepo.LookupSource in '..\..\src\sql\DRagLint.FieldRepo.LookupSource.pas',
  DRagLint.FieldRepo.LookupLocal in '..\..\src\sql\DRagLint.FieldRepo.LookupLocal.pas',
  DRagLint.Analysis.V163Facts in '..\..\src\analysis\DRagLint.Analysis.V163Facts.pas',
  DRagLint.Core.ControlChannel in '..\..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.Interfaces in '..\..\src\core\DRagLint.Core.Interfaces.pas',
  DRagLint.Core.JsonFile in '..\..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.Model in '..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.OutputEncoding in '..\..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.Versions in '..\..\src\core\DRagLint.Core.Versions.pas',
  DRagLint.Lint.Compliance in '..\..\src\lint\DRagLint.Lint.Compliance.pas',
  DRagLint.Lint.MarkerHash in '..\..\src\lint\DRagLint.Lint.MarkerHash.pas',
  DRagLint.Lint.ReviewMarker in '..\..\src\lint\DRagLint.Lint.ReviewMarker.pas',
  DRagLint.Analysis.Cfg in '..\..\src\analysis\DRagLint.Analysis.Cfg.pas',
  DRagLint.Lint.BodyShape in '..\..\src\lint\DRagLint.Lint.BodyShape.pas',
  DRagLint.Lint.RuleCatalog in '..\..\src\lint\DRagLint.Lint.RuleCatalog.pas',
  DRagLint.Parser.DFM in '..\..\src\parser\DRagLint.Parser.DFM.pas',
  DRagLint.Parser.DfmNav in '..\..\src\parser\DRagLint.Parser.DfmNav.pas',
  DRagLint.Parser.DFMProps in '..\..\src\parser\DRagLint.Parser.DFMProps.pas',
  DRagLint.Parser.TreeErrors in '..\..\src\parser\DRagLint.Parser.TreeErrors.pas',
  DRagLint.Preprocess.Types in '..\..\src\preprocess\DRagLint.Preprocess.Types.pas',
  DRagLint.Project.OwnRoots in '..\..\src\project\DRagLint.Project.OwnRoots.pas',
  DRagLint.Project.Settings in '..\..\src\project\DRagLint.Project.Settings.pas',
  DRagLint.FieldRepo.CaptionRule in '..\..\src\sql\DRagLint.FieldRepo.CaptionRule.pas',
  DRagLint.FieldRepo.CaptionSources in '..\..\src\sql\DRagLint.FieldRepo.CaptionSources.pas',
  DRagLint.FieldRepo.DfmRead in '..\..\src\sql\DRagLint.FieldRepo.DfmRead.pas',
  DRagLint.FieldRepo.DfmReadInherit in '..\..\src\sql\DRagLint.FieldRepo.DfmReadInherit.pas',
  DRagLint.FieldRepo.DfmReadSql in '..\..\src\sql\DRagLint.FieldRepo.DfmReadSql.pas',
  DRagLint.FieldRepo.FbTypes in '..\..\src\sql\DRagLint.FieldRepo.FbTypes.pas',
  DRagLint.FieldRepo.CalcPlace in '..\..\src\sql\DRagLint.FieldRepo.CalcPlace.pas',
  DRagLint.FieldRepo.HandlersRegions in '..\..\src\sql\DRagLint.FieldRepo.HandlersRegions.pas',
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.OrmBase in '..\..\src\sql\DRagLint.FieldRepo.OrmBase.pas',
  DRagLint.FieldRepo.OrmHeaders in '..\..\src\sql\DRagLint.FieldRepo.OrmHeaders.pas',
  DRagLint.FieldRepo.OrmLegacyForm in '..\..\src\sql\DRagLint.FieldRepo.OrmLegacyForm.pas',
  DRagLint.FieldRepo.OrmPublicBase in '..\..\src\sql\DRagLint.FieldRepo.OrmPublicBase.pas',
  DRagLint.FieldRepo.OrmStreamForm in '..\..\src\sql\DRagLint.FieldRepo.OrmStreamForm.pas',
  DRagLint.FieldRepo.OrmBlocks in '..\..\src\sql\DRagLint.FieldRepo.OrmBlocks.pas',
  DRagLint.FieldRepo.OrmFile in '..\..\src\sql\DRagLint.FieldRepo.OrmFile.pas',
  DRagLint.FieldRepo.OrmStorage in '..\..\src\sql\DRagLint.FieldRepo.OrmStorage.pas',
  DRagLint.FieldRepo.OrmListService in '..\..\src\sql\DRagLint.FieldRepo.OrmListService.pas',
  DRagLint.FieldRepo.FieldMarks in '..\..\src\sql\DRagLint.FieldRepo.FieldMarks.pas',
  DRagLint.FieldRepo.OrmSensitive in '..\..\src\sql\DRagLint.FieldRepo.OrmSensitive.pas',
  DRagLint.FieldRepo.OrmNewKey in '..\..\src\sql\DRagLint.FieldRepo.OrmNewKey.pas',
  DRagLint.FieldRepo.OrmUnitSet in '..\..\src\sql\DRagLint.FieldRepo.OrmUnitSet.pas',
  DRagLint.FieldRepo.OrmUses in '..\..\src\sql\DRagLint.FieldRepo.OrmUses.pas',
  DRagLint.FieldRepo.Schema in '..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.Storage.FileMembership in '..\..\src\storage\DRagLint.Storage.FileMembership.pas',
  DRagLint.Storage.IndexAge in '..\..\src\storage\DRagLint.Storage.IndexAge.pas',
  DRagLint.Storage.Schema in '..\..\src\storage\DRagLint.Storage.Schema.pas',
  TreeSitter in '..\..\third_party\delphi-tree-sitter\TreeSitter.pas',
  TreeSitterLib in '..\..\third_party\delphi-tree-sitter\TreeSitterLib.pas',
  DRagLint.Lint.TargetCompiler in '..\..\src\lint\DRagLint.Lint.TargetCompiler.pas',
  DRagLint.V280.CompilerNeeds in '..\..\src\lint\v280\DRagLint.V280.CompilerNeeds.pas',
  DRagLint.Charts.Diff in '..\..\src\charts\DRagLint.Charts.Diff.pas',
  DRagLint.Core.BackupFile in '..\..\src\core\DRagLint.Core.BackupFile.pas',
  DRagLint.Refactor.TextEdit in '..\..\src\refactor\DRagLint.Refactor.TextEdit.pas',
  DRagLint.Project.LegacyOptions in '..\..\src\project\DRagLint.Project.LegacyOptions.pas',
  DRagLint.Index.NonUnit in '..\..\src\index\DRagLint.Index.NonUnit.pas',
  DRagLint.Core.ThreadEnd in '..\..\src\core\DRagLint.Core.ThreadEnd.pas',
  DRagLint.FieldRepo.OrmFieldLabels in '..\..\src\sql\DRagLint.FieldRepo.OrmFieldLabels.pas',
  DRagLint.Lint.Config in '..\..\src\lint\DRagLint.Lint.Config.pas';

type
  { An index with only the data modules of the project; every other fact is "none". }
  TFakeFacts = class(TNoLookupFacts, ILookupFacts)
  strict private
    FModules: TArray<TLookupModule>;
  public
    constructor Create(const pModules: TArray<TLookupModule>);
    function HasIndex: Boolean;
    function Modules: TArray<TLookupModule>;
  end;

var
  GPass: Integer = 0;
  GFail: Integer = 0;
  GRoot: string;
  GWork: string;

constructor TFakeFacts.Create(const pModules: TArray<TLookupModule>);
begin
  inherited Create;
  FModules:= pModules;
end;

function TFakeFacts.HasIndex: Boolean;
begin
  Result:= True;
end;

function TFakeFacts.Modules: TArray<TLookupModule>;
begin
  Result:= FModules;
end;

procedure Check(const pName: string; pCond: Boolean; const pDetail: string = '');
begin
  if pCond then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, ' ', pDetail);
  end;
end;

function ReadText(const pFile: string): string;
begin
  Result:= TEncoding.ASCII.GetString(TFile.ReadAllBytes(pFile));
end;

procedure WriteText(const pFile, pText: string);
begin
  TFile.WriteAllBytes(pFile, TEncoding.ASCII.GetBytes(pText));
end;

{ Copies the input files of a fixture (not expected\, not expected-load.txt) to work\<pTo>. }
function Stage(const pFixture, pTo: string): string;
var
  VFile: string;
begin
  Result:= TPath.Combine(GWork, pTo);
  if TDirectory.Exists(Result) then
    TDirectory.Delete(Result, True);
  TDirectory.CreateDirectory(Result);
  for VFile in TDirectory.GetFiles(TPath.Combine(GRoot, pFixture)) do
    if not SameText(ExtractFileName(VFile), 'expected-load.txt') then
      TFile.Copy(VFile, TPath.Combine(Result, ExtractFileName(VFile)));
end;

function Settings(pTier: Integer; const pComponent: string = 'table'; const pModule: string = ''): TLookupSettings;
begin
  Result:= ReadLookupSettings(nil);
  Result.Tier:= pTier;
  Result.LocalComponent:= pComponent;
  Result.LocalModule:= pModule;
end;

function Request(const pDir, pTable: string; const pDataset: string = 'qryOrders'): TLookupRequest;
begin
  Result:= Default(TLookupRequest);
  Result.Table:= pTable;
  Result.FormFile:= TPath.Combine(pDir, 'uOrders.dfm');
  Result.DatasetName:= pDataset;
  Result.FieldName:= 'CUSTNAME';
end;

function NoFacts: ILookupFacts;
begin
  Result:= TNoLookupFacts.Create;
end;

function ModuleFacts(const pDir: string): ILookupFacts;
var
  VModule: TLookupModule;
begin
  VModule:= Default(TLookupModule);
  VModule.DfmFile:= TPath.Combine(pDir, 'uLookups.dfm');
  VModule.UnitName:= 'uLookups';
  VModule.RootName:= 'dmlSystemLookup';
  VModule.RootClass:= 'TdmlSystemLookup';
  VModule.Kind:= 'datamodule';
  Result:= TFakeFacts.Create([VModule]);
end;

function Probe(const pSettings: TLookupSettings; const pFacts: ILookupFacts; const pRequest: TLookupRequest): TLookupFallback;
begin
  Result:= LookupLocalProbe(pSettings, pFacts)(pRequest);
end;

function Plan(const pSettings: TLookupSettings; const pFacts: ILookupFacts; const pRequest: TLookupRequest;
  out pWire: string): TArray<TOrmFileChange>;
begin
  Result:= LookupLocalPlan(pSettings, pFacts)(pRequest, Probe(pSettings, pFacts, pRequest), pWire);
end;

function ChangeIndex(const pChanges: TArray<TOrmFileChange>; const pName: string): Integer;
var
  VI: Integer;
begin
  Result:= -1;
  for VI:= 0 to High(pChanges) do
    if SameText(ExtractFileName(pChanges[VI].FileName), pName) then
      Exit(VI);
end;

{ The file of the plan equals the expected file of the fixture, byte for byte. }
procedure CheckFile(const pTag, pFixture: string; const pChanges: TArray<TOrmFileChange>; const pName: string);
var
  VIndex: Integer;
  VWant: string;
begin
  VIndex:= ChangeIndex(pChanges, pName);
  Check(pTag + ': ' + pName + ' is planned', VIndex >= 0);
  if VIndex < 0 then
    Exit;
  VWant:= ReadText(TPath.Combine(TPath.Combine(TPath.Combine(GRoot, pFixture), 'expected'), pName));
  Check(pTag + ': ' + pName + ' = expected', pChanges[VIndex].NewText = VWant,
    #13#10'--- got'#13#10 + pChanges[VIndex].NewText + #13#10'--- want'#13#10 + VWant);
  Check(pTag + ': ' + pName + ' is a change of an existing file', pChanges[VIndex].Kind = ockChanged);
end;

function Raises(const pSettings: TLookupSettings; const pFacts: ILookupFacts; const pRequest: TLookupRequest;
  out pMessage: string): Boolean;
var
  VWire: string;
begin
  Result:= False;
  pMessage:= '';
  try
    Plan(pSettings, pFacts, pRequest, VWire);
  except
    on E: EDfmWriteError do
    begin
      Result:= True;
      pMessage:= E.Message;
    end;
  end;
end;

procedure TestNotSet;
var
  VDir, VMessage: string;
  VFb: TLookupFallback;
  VS: TLookupSettings;
begin
  VDir:= Stage('tier-not-set', 'tier-not-set');
  VS:= Settings(0);
  VFb:= Probe(VS, NoFacts, Request(VDir, 'CUSTOMER'));
  Check('tier-not-set: probe not available', not VFb.Available, VFb.Reason);
  Check('tier-not-set: the reason names the setting',
    VFb.Reason.Contains('fieldrepo.lookup.tier (1, 2 or 3)') and VFb.Reason.Contains('CUSTOMER'), VFb.Reason);
  Check('tier-not-set: tier 0, kind none', (VFb.Tier = 0) and (VFb.Kind = 'none'));
  Check('tier-not-set: the plan refuses (EDfmWriteError)', Raises(VS, NoFacts, Request(VDir, 'CUSTOMER'), VMessage), VMessage);
  VFb:= Probe(Settings(3), NoFacts, Request(VDir, 'CUSTOMER'));
  Check('tier-not-set: tier 3 is not this unit''s tier', (not VFb.Available) and (VFb.Tier = 3), VFb.Reason);
  Check('tier-not-set: control, tier 2 on the same form is available', Probe(Settings(2), NoFacts, Request(VDir, 'CUSTOMER')).Available);
end;

procedure TestTable;
var
  VDir, VWire: string;
  VFb: TLookupFallback;
  VChanges: TArray<TOrmFileChange>;
  VS: TLookupSettings;
begin
  VDir:= Stage('tier2-table', 'tier2-table');
  VS:= Settings(2);
  VFb:= Probe(VS, NoFacts, Request(VDir, 'CUSTOMER'));
  Check('tier2-table: available', VFb.Available, VFb.Reason);
  Check('tier2-table: tier 2, kind table, ref tblLookupCUSTOMER',
    (VFb.Tier = 2) and (VFb.Kind = 'table') and (VFb.RefName = 'tblLookupCUSTOMER'), VFb.Kind + ' ' + VFb.RefName);
  VChanges:= Plan(VS, NoFacts, Request(VDir, 'CUSTOMER'), VWire);
  Check('tier2-table: two changes (dfm, unit), no wire line', (Length(VChanges) = 2) and (VWire = ''), IntToStr(Length(VChanges)));
  CheckFile('tier2-table', 'tier2-table', VChanges, 'uOrders.dfm');
  CheckFile('tier2-table', 'tier2-table', VChanges, 'uOrders.pas');
  ApplyOrmChanges(VChanges, False);
  VFb:= Probe(Settings(1), NoFacts, Request(VDir, 'CUSTOMER'));
  Check('tier2-table: after the apply the table is found again (reuse), tier 1 answers like tier 2',
    VFb.Available and (VFb.Tier = 1) and (VFb.RefName = 'tblLookupCUSTOMER'), VFb.RefName + ' ' + VFb.Reason);
  VChanges:= Plan(Settings(1), NoFacts, Request(VDir, 'CUSTOMER'), VWire);
  Check('tier2-table: reuse plans nothing', Length(VChanges) = 0, IntToStr(Length(VChanges)));
  { tier 1 plans exactly what tier 2 does }
  VDir:= Stage('tier2-table', 'tier1-table');
  VChanges:= Plan(Settings(1), NoFacts, Request(VDir, 'CUSTOMER'), VWire);
  CheckFile('tier1-table', 'tier2-table', VChanges, 'uOrders.dfm');
end;

procedure TestQuery;
var
  VDir, VWire: string;
  VFb: TLookupFallback;
  VChanges: TArray<TOrmFileChange>;
  VS: TLookupSettings;
begin
  VDir:= Stage('tier2-query', 'tier2-query');
  VS:= Settings(2, 'query');
  VFb:= Probe(VS, NoFacts, Request(VDir, 'CUSTOMER'));
  Check('tier2-query: kind query, ref qryLookupCUSTOMER',
    VFb.Available and (VFb.Kind = 'query') and (VFb.RefName = 'qryLookupCUSTOMER'), VFb.Kind + ' ' + VFb.RefName + ' ' + VFb.Reason);
  VChanges:= Plan(VS, NoFacts, Request(VDir, 'CUSTOMER'), VWire);
  CheckFile('tier2-query', 'tier2-query', VChanges, 'uOrders.dfm');
  CheckFile('tier2-query', 'tier2-query', VChanges, 'uOrders.pas');
  ApplyOrmChanges(VChanges, False);
  VFb:= Probe(VS, NoFacts, Request(VDir, 'CUSTOMER'));
  Check('tier2-query: reuse after the apply', VFb.Available and (VFb.RefName = 'qryLookupCUSTOMER'), VFb.RefName + ' ' + VFb.Reason);
  Check('tier2-query: control, a query is not reused as a table',
    Probe(Settings(2), NoFacts, Request(VDir, 'CUSTOMER')).RefName = 'tblLookupCUSTOMER');
end;

procedure TestModule;
var
  VDir, VWire, VMessage, VText: string;
  VFb: TLookupFallback;
  VChanges: TArray<TOrmFileChange>;
  VS: TLookupSettings;
  VIndex: Integer;
begin
  VDir:= Stage('tier2-module-setting', 'tier2-module-setting');
  VS:= Settings(2, 'table', 'dmlSystemLookup');
  VFb:= Probe(VS, ModuleFacts(VDir), Request(VDir, 'CUSTOMER'));
  Check('tier2-module-setting: ref is module.component',
    VFb.Available and (VFb.RefName = 'dmlSystemLookup.tblLookupCUSTOMER'), VFb.RefName + ' ' + VFb.Reason);
  VChanges:= Plan(VS, ModuleFacts(VDir), Request(VDir, 'CUSTOMER'), VWire);
  Check('tier2-module-setting: three changes (module dfm, module unit, form unit uses)', Length(VChanges) = 3, IntToStr(Length(VChanges)));
  CheckFile('tier2-module-setting', 'tier2-module-setting', VChanges, 'uLookups.dfm');
  CheckFile('tier2-module-setting', 'tier2-module-setting', VChanges, 'uLookups.pas');
  CheckFile('tier2-module-setting', 'tier2-module-setting', VChanges, 'uOrders.pas');
  Check('tier2-module-setting: the form dfm is not touched', ChangeIndex(VChanges, 'uOrders.dfm') < 0);
  ApplyOrmChanges(VChanges, False);
  VChanges:= Plan(VS, ModuleFacts(VDir), Request(VDir, 'CUSTOMER'), VWire);
  Check('tier2-module-setting: reuse after the apply plans nothing', Length(VChanges) = 0, IntToStr(Length(VChanges)));
  { no setting: the form names the module in its Connection; no index: the module is found beside the form }
  VDir:= Stage('tier2-module-setting', 'tier2-module-noset');
  VS:= Settings(2);
  VFb:= Probe(VS, NoFacts, Request(VDir, 'CUSTOMER'));
  Check('tier2-module-setting: Connection = Module.Conn finds the module beside the form (no index)',
    VFb.Available and (VFb.RefName = 'dmlSystemLookup.tblLookupCUSTOMER'), VFb.RefName + ' ' + VFb.Reason);
  VChanges:= Plan(VS, NoFacts, Request(VDir, 'CUSTOMER'), VWire);
  CheckFile('tier2-module-noset', 'tier2-module-setting', VChanges, 'uLookups.dfm');
  { the form unit already uses the module: no uses change }
  VDir:= Stage('tier2-module-setting', 'tier2-module-uses');
  VS:= Settings(2, 'table', 'dmlSystemLookup');
  VText:= ReadText(TPath.Combine(VDir, 'uOrders.pas'));
  WriteText(TPath.Combine(VDir, 'uOrders.pas'),
    VText.Replace('implementation'#13#10, 'implementation'#13#10#13#10'uses'#13#10'  uLookups;'#13#10));
  VChanges:= Plan(VS, ModuleFacts(VDir), Request(VDir, 'CUSTOMER'), VWire);
  Check('tier2-module-setting: control, the form unit that uses the module is left alone',
    (Length(VChanges) = 2) and (ChangeIndex(VChanges, 'uOrders.pas') < 0), IntToStr(Length(VChanges)));
  { the module unit lacks FireDAC.Comp.Client: it is added }
  VDir:= Stage('tier2-module-setting', 'tier2-module-nouses');
  VText:= ReadText(TPath.Combine(VDir, 'uLookups.pas'));
  WriteText(TPath.Combine(VDir, 'uLookups.pas'), VText.Replace(', FireDAC.Comp.Client', ''));
  VChanges:= Plan(VS, ModuleFacts(VDir), Request(VDir, 'CUSTOMER'), VWire);
  VIndex:= ChangeIndex(VChanges, 'uLookups.pas');
  Check('tier2-module-setting: FireDAC.Comp.Client is added to the uses of the module unit',
    (VIndex >= 0) and VChanges[VIndex].NewText.Contains('FireDAC.Stan.Intf,'#13#10'  FireDAC.Comp.Client;'));
  { the module is not there }
  VFb:= Probe(Settings(2, 'table', 'dmNowhere'), ModuleFacts(VDir), Request(VDir, 'CUSTOMER'));
  Check('tier2-module-setting: an unknown module is named in the reason', (not VFb.Available) and VFb.Reason.Contains('dmNowhere'), VFb.Reason);
  Check('tier2-module-setting: the plan of it refuses',
    Raises(Settings(2, 'table', 'dmNowhere'), ModuleFacts(VDir), Request(VDir, 'CUSTOMER'), VMessage), VMessage);
end;

procedure TestReuse;
var
  VDir, VWire, VText: string;
  VFb: TLookupFallback;
  VChanges: TArray<TOrmFileChange>;
  VS: TLookupSettings;
begin
  VDir:= Stage('tier2-reuse', 'tier2-reuse');
  VS:= Settings(2);
  VFb:= Probe(VS, NoFacts, Request(VDir, 'CUSTOMER'));
  Check('tier2-reuse: the second lookup into CUSTOMER finds the generated table',
    VFb.Available and (VFb.RefName = 'tblLookupCUSTOMER'), VFb.RefName + ' ' + VFb.Reason);
  Check('tier2-reuse: reuse = no change', Length(Plan(VS, NoFacts, Request(VDir, 'CUSTOMER'), VWire)) = 0);
  Check('tier2-reuse: the table name is compared ignoring case', Length(Plan(VS, NoFacts, Request(VDir, 'customer'), VWire)) = 0);
  VChanges:= Plan(VS, NoFacts, Request(VDir, 'ORDERLINE'), VWire);
  Check('tier2-reuse: control, another table is generated', Length(VChanges) = 2, IntToStr(Length(VChanges)));
  CheckFile('tier2-reuse', 'tier2-reuse', VChanges, 'uOrders.dfm');
  CheckFile('tier2-reuse', 'tier2-reuse', VChanges, 'uOrders.pas');
  ApplyOrmChanges(VChanges, False);
  { a name that exists with another table: suffix 2 }
  VDir:= Stage('tier2-reuse', 'tier2-clash');
  VText:= ReadText(TPath.Combine(VDir, 'uOrders.dfm'));
  WriteText(TPath.Combine(VDir, 'uOrders.dfm'), VText.Replace('TableName = ''CUSTOMER''', 'TableName = ''OTHER'''));
  VFb:= Probe(VS, NoFacts, Request(VDir, 'CUSTOMER'));
  Check('tier2-reuse: the name of another table is not taken, suffix 2',
    VFb.Available and (VFb.RefName = 'tblLookupCUSTOMER2'), VFb.RefName + ' ' + VFb.Reason);
  VChanges:= Plan(VS, NoFacts, Request(VDir, 'CUSTOMER'), VWire);
  Check('tier2-reuse: the clash plan declares tblLookupCUSTOMER2',
    (ChangeIndex(VChanges, 'uOrders.dfm') >= 0) and (ChangeIndex(VChanges, 'uOrders.pas') >= 0)
    and VChanges[ChangeIndex(VChanges, 'uOrders.dfm')].NewText.Contains('object tblLookupCUSTOMER2: TFDTable')
    and VChanges[ChangeIndex(VChanges, 'uOrders.pas')].NewText.Contains('tblLookupCUSTOMER2: TFDTable;'));
end;

procedure TestRefusals;
var
  VDir, VText, VMessage, VBlock: string;
  VStart, VEnd: Integer;
  VFb: TLookupFallback;
  VS: TLookupSettings;
begin
  VS:= Settings(2);
  VDir:= Stage('tier2-table', 'refuse-noconn');
  VText:= ReadText(TPath.Combine(VDir, 'uOrders.dfm'));
  WriteText(TPath.Combine(VDir, 'uOrders.dfm'), VText.Replace('    Connection = FDConnection1'#13#10, ''));
  VFb:= Probe(VS, NoFacts, Request(VDir, 'CUSTOMER'));
  Check('refusal: a dataset with no Connection in the DFM',
    (not VFb.Available) and VFb.Reason.Contains('the connection of qryOrders is not stated in a DFM: name fieldrepo.lookup.local.module'),
    VFb.Reason);
  Check('refusal: the plan raises', Raises(VS, NoFacts, Request(VDir, 'CUSTOMER'), VMessage), VMessage);
  VDir:= Stage('tier2-table', 'refuse-nods');
  VFb:= Probe(VS, NoFacts, Request(VDir, 'CUSTOMER', 'qryMissing'));
  Check('refusal: the dataset is not in the form', (not VFb.Available) and VFb.Reason.Contains('qryMissing'), VFb.Reason);
  VFb:= Probe(VS, NoFacts, Request(VDir, ''));
  Check('refusal: no table', not VFb.Available, VFb.Reason);
  VDir:= Stage('tier2-table', 'refuse-ansi');
  TFile.WriteAllBytes(TPath.Combine(VDir, 'uOrders.pas'), TFile.ReadAllBytes(TPath.Combine(VDir, 'uOrders.pas')) + [$E9]);
  VFb:= Probe(VS, NoFacts, Request(VDir, 'CUSTOMER'));
  Check('refusal: a unit with a non-ASCII byte is refused (ApplyOrmChanges writes ASCII)',
    (not VFb.Available) and VFb.Reason.Contains('non-ASCII'), VFb.Reason);
  VDir:= Stage('tier2-table', 'refuse-ifdef');
  VText:= ReadText(TPath.Combine(VDir, 'uOrders.pas'));
  VStart:= VText.IndexOf('  TfrmOrders = class(TForm)');
  VEnd:= VText.IndexOf('  end;', VStart) + Length('  end;'#13#10);
  VBlock:= VText.Substring(VStart, VEnd - VStart);
  WriteText(TPath.Combine(VDir, 'uOrders.pas'),
    VText.Substring(0, VStart) + '{$IFDEF X}'#13#10 + VBlock + '{$ELSE}'#13#10 + VBlock + '{$ENDIF}'#13#10 + VText.Substring(VEnd));
  VFb:= Probe(VS, NoFacts, Request(VDir, 'CUSTOMER'));
  Check('refusal: a class declared twice (conditional compilation) is refused by the unit editor', not VFb.Available, VFb.Reason);
end;

begin
  try
    if ParamCount < 2 then
    begin
      Writeln('usage: LookupLocalTests <fixture root> <work folder>');
      Halt(2);
    end;
    GRoot:= ExpandFileName(ParamStr(1));
    GWork:= ExpandFileName(ParamStr(2));
    TDirectory.CreateDirectory(GWork);
    TestNotSet;
    TestTable;
    TestQuery;
    TestModule;
    TestReuse;
    TestRefusals;
  except
    on E: Exception do
    begin
      Inc(GFail);
      Writeln('FAIL crashed ', E.ClassName, ': ', E.Message);
    end;
  end;
  Writeln('SUMMARY pass=', GPass, ' fail=', GFail);
  if GFail > 0 then
    Halt(1);
end.
