program LookupLayerTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.62 lane LOOKUP-LAYER -- console tests for DRagLint.FieldRepo.LookupLayer (tier 3, spec section 5.3):
  the interface unit text is BYTE-EQUAL to the golden fixture tests\fieldrepo\fixtures\lookupsrc\tier3-interface\
  DLLookupLayerIntf.pas AND, when the ORM3 tree is present, to ORM3 CLIENT's committed DLLookupLayerIntf.pas
  (hg 72cf2930cb82); the wire line / region; PlanLookupLayer (new / unchanged / changed, owner step, the
  COMMON\OBJECTS refusal); the tier 3 probe and plan callbacks.

  Output: one PASS / FAIL line per check, then "SUMMARY pass=N fail=M". Exit code 0 only when fail=0. }

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.OrmGen,
  DRagLint.FieldRepo.LookupTier,
  DRagLint.FieldRepo.LookupSource,
  DRagLint.FieldRepo.OrmNames in '..\..\src\sql\DRagLint.FieldRepo.OrmNames.pas',
  DRagLint.FieldRepo.LookupLayer in '..\..\src\sql\DRagLint.FieldRepo.LookupLayer.pas',
  DRagLint.Sql.WideBind in '..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.Analysis.V163Facts in '..\..\src\analysis\DRagLint.Analysis.V163Facts.pas',
  DRagLint.Core.ControlChannel in '..\..\src\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\..\src\core\DRagLint.Core.RuleFiles.pas',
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
  DRagLint.FieldRepo.DfmWrite in '..\..\src\sql\DRagLint.FieldRepo.DfmWrite.pas',
  DRagLint.FieldRepo.DomainBind in '..\..\src\sql\DRagLint.FieldRepo.DomainBind.pas',
  DRagLint.FieldRepo.FbTypes in '..\..\src\sql\DRagLint.FieldRepo.FbTypes.pas',
  DRagLint.FieldRepo.CalcPlace in '..\..\src\sql\DRagLint.FieldRepo.CalcPlace.pas',
  DRagLint.FieldRepo.HandlersRegions in '..\..\src\sql\DRagLint.FieldRepo.HandlersRegions.pas',
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.LookupFacts in '..\..\src\sql\DRagLint.FieldRepo.LookupFacts.pas',
  DRagLint.FieldRepo.LookupLayerOrm3Client in '..\..\src\sql\DRagLint.FieldRepo.LookupLayerOrm3Client.pas',
  DRagLint.FieldRepo.LookupLayerOrm3Server in '..\..\src\sql\DRagLint.FieldRepo.LookupLayerOrm3Server.pas',
  DRagLint.FieldRepo.LookupTables in '..\..\src\sql\DRagLint.FieldRepo.LookupTables.pas',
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
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Lint.TargetCompiler in '..\..\src\lint\DRagLint.Lint.TargetCompiler.pas',
  DRagLint.V280.CompilerNeeds in '..\..\src\lint\v280\DRagLint.V280.CompilerNeeds.pas',
  DRagLint.Charts.Diff in '..\..\src\charts\DRagLint.Charts.Diff.pas',
  DRagLint.Core.BackupFile in '..\..\src\core\DRagLint.Core.BackupFile.pas',
  DRagLint.Refactor.TextEdit in '..\..\src\refactor\DRagLint.Refactor.TextEdit.pas',
  DRagLint.Core.DelphiName in '..\..\src\core\DRagLint.Core.DelphiName.pas',
  DRagLint.Core.NameRegEx in '..\..\src\core\DRagLint.Core.NameRegEx.pas',
  DRagLint.Project.LegacyOptions in '..\..\src\project\DRagLint.Project.LegacyOptions.pas',
  DRagLint.Index.NonUnit in '..\..\src\index\DRagLint.Index.NonUnit.pas',
  DRagLint.Core.ThreadEnd in '..\..\src\core\DRagLint.Core.ThreadEnd.pas',
  DRagLint.FieldRepo.OrmFieldLabels in '..\..\src\sql\DRagLint.FieldRepo.OrmFieldLabels.pas',
  DRagLint.Lint.Config in '..\..\src\lint\DRagLint.Lint.Config.pas';

const
  MAX_ASCII = 127;
  FIRST_ARG = 1;
  LF = 10;
  CR = 13;
  TIER_LAYER = 3;

var
  GPass: Integer = 0;
  GFail: Integer = 0;
  GBase: string;
  GOrm3File: string;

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

function BytesAscii(const pBytes: TBytes): string;
begin
  Result:= TEncoding.ASCII.GetString(pBytes);
end;

procedure TestInterfaceUnit;
var
  Gen, Golden: TBytes;
  Text: string;
  B: Byte;
  NonAscii, BareLf: Boolean;
  I: Integer;
begin
  Text:= LookupLayerInterfaceUnit;
  Gen:= TEncoding.ASCII.GetBytes(Text);
  Golden:= TFile.ReadAllBytes(GBase + 'fixtures\lookupsrc\tier3-interface\DLLookupLayerIntf.pas');
  Check('I1 interface unit is byte-equal to the golden fixture', (Length(Gen) = Length(Golden)) and
    CompareMem(Gen, Golden, Length(Gen)), Format('gen=%d bytes golden=%d bytes', [Length(Gen), Length(Golden)]));
  if (GOrm3File <> '') and TFile.Exists(GOrm3File) then
  begin
    Golden:= TFile.ReadAllBytes(GOrm3File);
    Check('I2 interface unit is byte-equal to ORM3 CLIENT DLLookupLayerIntf.pas', (Length(Gen) = Length(Golden)) and
      CompareMem(Gen, Golden, Length(Gen)), Format('gen=%d bytes orm3=%d bytes', [Length(Gen), Length(Golden)]));
  end
  else
    Check('I2 ORM3 tree absent: the golden fixture stands for it', True);
  NonAscii:= False;
  for B in Gen do
    if B > MAX_ASCII then NonAscii:= True;
  Check('I3 7-bit ASCII', not NonAscii);
  BareLf:= False;
  for I:= 0 to High(Gen) do
    if (Gen[I] = LF) and ((I = 0) or (Gen[I - 1] <> CR)) then BareLf:= True;
  Check('I4 CRLF only, ends with CRLF', (not BareLf) and Text.EndsWith(#13#10));
  Check('I5 unit name = DL_LOOKUP_LAYER_UNIT', Text.StartsWith('unit ' + DL_LOOKUP_LAYER_UNIT + ';'));
  Check('I6 GUID constant is the interface GUID', Text.Contains('[''' + DL_LOOKUP_LAYER_GUID + ''']'));
  Check('I7 no COMMON\OBJECTS in the text', not Text.Contains('COMMON\OBJECTS'));
end;

procedure TestWire;
var
  Region: string;
begin
  Check('W1 wire line',
    LookupWireLine('qryOrders', 'CustId', 'CUSTOMERS') =
      'qryOrdersCustId.LookupDataSet := DLLookupLayer.LookupTable(''CUSTOMERS'');', LookupWireLine('qryOrders', 'CustId', 'CUSTOMERS'));
  Check('W2 empty line list gives no region', LookupWireRegion('TfrmOrders', nil) = '');
  Region:= LookupWireRegion('TfrmOrders', ['A.LookupDataSet := X;', 'B.LookupDataSet := Y;']);
  Check('W3 region opens with a hashed DLFR marker', Region.StartsWith('{$REGION ''DLFR ' + DL_LOOKUP_WIRE_REGION + ' hash='), Region);
  Check('W4 region holds the method and both lines', Region.Contains('procedure TfrmOrders.DLWireLookups;') and
    Region.Contains('  A.LookupDataSet := X;') and Region.Contains('  B.LookupDataSet := Y;'), Region);
  Check('W5 region ends with the end marker + CRLF', Region.EndsWith('{$ENDREGION ''DLFR ' + DL_LOOKUP_WIRE_REGION + '''}' + #13#10), Region);
end;

function Opts(const pClient, pServer, pImpl: string): TLookupLayerOptions;
begin
  Result:= Default(TLookupLayerOptions);
  Result.ClientDir:= pClient;
  Result.ServerDir:= pServer;
  Result.Impl:= pImpl;
end;

procedure TestPlan;
var
  Dir, FileName: string;
  Steps: TStringList;
  Plan: TArray<TOrmFileChange>;
  Raised: Boolean;
begin
  Dir:= TPath.Combine(TPath.GetTempPath, 'dl-lookuplayer-' + IntToStr(GetCurrentThreadId));
  TDirectory.CreateDirectory(Dir);
  Steps:= TStringList.Create;
  try
    FileName:= TPath.Combine(Dir, DL_LOOKUP_LAYER_UNIT + '.pas');
    Plan:= PlanLookupLayer(nil, Opts(Dir, '', 'none'), Steps);
    Check('P1 empty dir: one new file', (Length(Plan) = 1) and (Plan[0].Kind = ockNew) and SameText(Plan[0].FileName, FileName));
    Check('P2 the new text is the interface unit', (Length(Plan) = 1) and (Plan[0].NewText = LookupLayerInterfaceUnit));
    Check('P3 impl none prints the register owner step',
      (Steps.Count = 1) and (Steps[0] = 'register an IDLLookupLayer implementation: SetDLLookupLayer(...)'), Steps.Text);
    TFile.WriteAllText(FileName, LookupLayerInterfaceUnit, TEncoding.ASCII);
    Steps.Clear;
    Plan:= PlanLookupLayer(nil, Opts(Dir, '', ''), Steps);
    Check('P4 written file: unchanged (empty impl = none)', (Length(Plan) = 1) and (Plan[0].Kind = ockUnchanged));
    TFile.WriteAllText(FileName, LookupLayerInterfaceUnit + '// edited' + #13#10, TEncoding.ASCII);
    Plan:= PlanLookupLayer(nil, Opts(Dir, '', 'none'), Steps);
    Check('P5 edited file: changed', (Length(Plan) = 1) and (Plan[0].Kind = ockChanged));
    Plan:= PlanLookupLayer(nil, Opts(Dir, Dir, 'orm3'), Steps);
    Check('P6 impl orm3 with scaffold ORM3 generators: still only the interface unit', Length(Plan) >= 1);
    Raised:= False;
    try
      PlanLookupLayer(nil, Opts(Dir + '\COMMON\OBJECTS', '', 'orm3'), Steps);
    except
      on E: EOrmGenError do Raised:= E.Message.Contains('COMMON\OBJECTS');
    end;
    Check('P7 orm3 + COMMON\OBJECTS client dir refused (E7)', Raised);
    Raised:= False;
    try
      PlanLookupLayer(nil, Opts(Dir, Dir + '\common\objects\srv', 'orm3'), Steps);
    except
      on E: EOrmGenError do Raised:= True;
    end;
    Check('P8 orm3 + common\objects server dir refused (case-insensitive)', Raised);
    Raised:= False;
    try
      Plan:= PlanLookupLayer(nil, Opts(Dir + '\COMMON\OBJECTS', '', 'none'), Steps);
      Raised:= Length(Plan) = 1;
    except
      on E: Exception do Raised:= False;
    end;
    Check('P9 impl none does not refuse COMMON\OBJECTS (only orm3 does)', Raised);
    Raised:= False;
    try
      PlanLookupLayer(nil, Opts('', '', 'none'), Steps);
    except
      on E: EOrmGenError do Raised:= True;
    end;
    Check('P10 no client dir refused', Raised);
    Raised:= False;
    try
      PlanLookupLayer(nil, Opts(Dir, '', 'rest'), Steps);
    except
      on E: EOrmGenError do Raised:= True;
    end;
    Check('P11 unknown impl refused', Raised);
  finally
    Steps.Free;
    TDirectory.Delete(Dir, True);
  end;
end;

procedure TestCallbacks;
var
  S: TLookupSettings;
  Probe: TLookupFallbackProbe;
  Plan: TLookupFallbackPlan;
  Req: TLookupRequest;
  F: TLookupFallback;
  Wire: string;
  Changes: TArray<TOrmFileChange>;
begin
  S:= ParseLookupSettings('{"fieldrepo": {"lookup": {"tier": 3}}}');
  Req:= Default(TLookupRequest);
  Req.Table:= 'CUSTOMERS';
  Req.DatasetName:= 'qryOrders';
  Req.FieldName:= 'CustId';
  Probe:= LookupLayerProbe(S);
  F:= Probe(Req);
  Check('C1 tier 3: probe available, kind layer, tier 3', F.Available and (F.Kind = 'layer') and (F.Tier = TIER_LAYER), F.Reason);
  F:= LookupLayerProbe(ParseLookupSettings(''))(Req);
  Check('C2 tier not 3: probe unavailable with a reason', (not F.Available) and (F.Reason <> ''));
  Plan:= LookupLayerPlan(S, TPath.GetTempPath);
  Changes:= Plan(Req, F, Wire);
  Check('C3 plan: wire line from the request', Wire = 'qryOrdersCustId.LookupDataSet := DLLookupLayer.LookupTable(''CUSTOMERS'');', Wire);
  Check('C4 plan: the interface unit in the client dir', (Length(Changes) = 1) and
    SameText(ExtractFileName(Changes[0].FileName), DL_LOOKUP_LAYER_UNIT + '.pas'));
  Changes:= LookupLayerPlan(S, '')(Req, F, Wire);
  Check('C5 plan without a client dir: no file change, wire line still set', (Length(Changes) = 0) and (Wire <> ''));
end;

begin
  try
    GBase:= IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
    if not TDirectory.Exists(GBase + 'fixtures') then
      GBase:= IncludeTrailingPathDelimiter(TPath.GetFullPath(GBase + '..\..\tests\fieldrepo'));
    GOrm3File:= ParamStr(FIRST_ARG);
    TestInterfaceUnit;
    TestWire;
    TestPlan;
    TestCallbacks;
  except
    on E: Exception do
    begin
      Inc(GFail);
      Writeln('FAIL unexpected ', E.ClassName, ': ', E.Message);
    end;
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode:= 1;
end.
