unit DLT.V169ttdfmevents.Regions;

/// <summary>1.69 TT-DFM-EVENTS slice 1 (owner ruling B, 2026-12-15): the regions of generated grid event handlers are
/// volatile. `repo gen-events` (field columns) and `repo write-grid` (unbound entries) rewrite them on every update; hand
/// edits inside are lost and the dry run says so; everything outside the region survives byte for byte; a handler without
/// a DL region is never touched.</summary>
/// <remarks>Spec: 2026-11-16-tabletools-into-dl-design.md section 13.1. Forms: copies of the eventgen and gridwrite
/// fixtures. Category v169ttdfmevents.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V169ttdfmevents.Common;

type
  /// <summary>Volatile regions of grid event handlers.</summary>
  [TestFixture]
  [Category('v169ttdfmevents')]
  TDLV169GridEventRegionsTest = class
  strict private
    FKit: TDLGridEventsKit;
    procedure Generate;
    function Gen(const pArgs: array of string): string;
    procedure HashRegion;
    procedure WriteGrid(const pBody: string);
  public
    /// <summary>A copy of the eventgen form and a repository with code for QTY.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>V1: a new handler of gen-events carries a volatile region without a hash.</summary>
    [Test] procedure V1_NewRegionIsVolatile;
    /// <summary>V2: a changed stored body is an update; after --apply only the region's content differs, hand code before and
    /// behind it and every other byte is kept, the DFM is not written.</summary>
    [Test] procedure V2_UpdateKeepsCodeOutside;
    /// <summary>V3: a hand edit inside the region: the dry run says it will be overwritten and writes nothing; --apply
    /// restores the generated text.</summary>
    [Test] procedure V3_HandEditIsAnnouncedAndOverwritten;
    /// <summary>V4: a hand edit that only deletes a line is announced too.</summary>
    [Test] procedure V4_DeletedLineIsAnnounced;
    /// <summary>V5: an intact hashed region (1.61 .. 1.68) is converted, with the note gen-calc gives.</summary>
    [Test] procedure V5_HashedRegionConverted;
    /// <summary>V6: a hashed region edited by hand is blocked, as gen-calc refuses it; nothing is written.</summary>
    [Test] procedure V6_EditedHashedRegionBlocked;
    /// <summary>V7: the user's own handler (PRICE) is reported and its code unchanged, also when the column whose region the
    /// unit holds points at another handler now.</summary>
    [Test] procedure V7_OwnHandlerUntouched;
    /// <summary>V8: a second run on an unchanged repository offers nothing.</summary>
    [Test] procedure V8_SecondRunNothing;
    /// <summary>V9 (control): the region of a TField event stays hashed, the one of a grid event is volatile.</summary>
    [Test] procedure V9_FieldEventsStayHashed;
    /// <summary>V10: write-grid updates the volatile region of an unbound entry it generated before.</summary>
    [Test] procedure V10_WriteGridUpdatesEntry;
    /// <summary>V11: write-grid leaves an entry's handler without a DL region alone.</summary>
    [Test] procedure V11_WriteGridOwnHandler;
    /// <summary>V12: the form with the rewritten region compiles, loads, and the NEW code runs.</summary>
    [Test] procedure V12_UpdatedFormCompilesAndRuns;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.FieldRepo.Handlers,
  DRagLint.FieldRepo.HandlersRegions,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc;

const
  NL = #13#10;
  KIND_DATA = 1;
  KIND_UNBOUND = 10;
  QTY_TEXT = 'tvOrdersQTY.OnGetDisplayText';
  ICON_DRAW = 'tvOrdersICON.OnCustomDrawCell';
  BODY_1 = 'AText := ''<'' + AText + ''>'';';
  BODY_2 = 'AText := ''['' + AText + '']'';' + NL + 'AText := AText + ''!'';';
  DRAW_1 = 'ADone := {{QTY}}.AsInteger > 10;';
  DRAW_2 = 'ADone := {{QTY}}.AsInteger > 20;';
  VOLATILE_MARK = '{$REGION ''DLFR ' + QTY_TEXT + ' volatile''}';
  SAYS_LOST = 'hand edits in it are overwritten';

procedure TDLV169GridEventRegionsTest.Setup;
begin
  FKit := TDLGridEventsKit.New('eventgen', 'uEventGen');
  FKit.SetField('QTY', KIND_DATA, BODY_1, '');
end;

procedure TDLV169GridEventRegionsTest.TearDown;
begin
  FKit.Drop;
end;

function TDLV169GridEventRegionsTest.Gen(const pArgs: array of string): string;
var
  VArgs: TArray<string>;
  VArg: string;
  VR: TDLRunResult;
begin
  VArgs := ['--to', 'tvOrders'];
  for VArg in pArgs do
    VArgs := VArgs + [VArg];
  VR := FKit.Repo_('gen-events', VArgs);
  Assert.AreEqual<Integer>(0, VR.ExitCode, 'gen-events: ' + VR.Both);
  Result := VR.Both;
end;

procedure TDLV169GridEventRegionsTest.Generate;
begin
  Gen(['--apply']);
  Assert.IsTrue(RegionOf(FKit.PasText, QTY_TEXT) <> '', 'no region generated');
end;

{ Puts the generated region back into the hashed form 1.61 .. 1.68 wrote. }
procedure TDLV169GridEventRegionsTest.HashRegion;
var
  VText, VOld, VInner: string;
  VFirst, VLast: Integer;
begin
  VText := FKit.PasText;
  VOld := RegionOf(VText, QTY_TEXT);
  VFirst := VOld.IndexOf(NL) + Length(NL);
  VLast := VOld.LastIndexOf(NL) + Length(NL);
  VInner := VOld.Substring(VFirst, VLast - VFirst);
  FKit.PutPas(VText.Replace('  ' + VOld + NL, RenderDlfrRegion(QTY_TEXT, VInner, '  ', NL)));
  Assert.Contains(FKit.PasText, QTY_TEXT + ' hash=', 'the control region is not hashed');
end;

procedure TDLV169GridEventRegionsTest.V1_NewRegionIsVolatile;
begin
  Generate;
  Assert.Contains(FKit.PasText, VOLATILE_MARK);
  Assert.DoesNotContain(FKit.PasText, 'hash=');
end;

procedure TDLV169GridEventRegionsTest.V2_UpdateKeepsCodeOutside;
var
  VText, VRegion, VDfm, VOut, VNew: string;
begin
  Generate;
  VText := FKit.PasText;
  VRegion := RegionOf(VText, QTY_TEXT);
  VText := VText.Replace('  ' + VRegion, '  Calls := Calls + ''before '';  // mine' + NL + '  ' + VRegion + NL
    + NL + '  Calls   :=   Calls + ''after '';');
  FKit.PutPas(VText);
  VDfm := FKit.DfmText;
  FKit.SetField('QTY', KIND_DATA, BODY_2, '');
  VOut := Gen([]);
  Assert.Contains(VOut, '[1] update uEventGen.dfm tvOrdersQTY OnGetDisplayText');
  Assert.AreEqual(VText, FKit.PasText, 'the dry run wrote the unit');
  VOut := Gen(['--apply']);
  Assert.Contains(VOut, 'applied 1, written 1');
  VNew := RegionOf(FKit.PasText, QTY_TEXT);
  Assert.Contains(VNew, 'AText := ''['' + AText + '']'';');
  Assert.DoesNotContain(VNew, '''<''');
  Assert.AreEqual(VText.Replace(VRegion, VNew), FKit.PasText, 'a byte outside the region changed');
  Assert.AreEqual(VDfm, FKit.DfmText, 'the DFM changed');
end;

procedure TDLV169GridEventRegionsTest.V3_HandEditIsAnnouncedAndOverwritten;
var
  VText, VEdited, VOut: string;
begin
  Generate;
  VText := FKit.PasText;
  VEdited := VText.Replace('AText := ''<'' + AText + ''>'';', 'AText := ''hand edit'';');
  Assert.AreNotEqual(VText, VEdited);
  FKit.PutPas(VEdited);
  VOut := Gen([]);
  Assert.Contains(VOut, '[1] update');
  Assert.Contains(VOut, SAYS_LOST);
  Assert.Contains(VOut, '1 line');
  Assert.AreEqual(VEdited, FKit.PasText, 'the dry run wrote the unit');
  Gen(['--apply']);
  Assert.AreEqual(VText, FKit.PasText, 'the generated text is not back');
end;

procedure TDLV169GridEventRegionsTest.V4_DeletedLineIsAnnounced;
var
  VText, VOut: string;
begin
  FKit.SetField('QTY', KIND_DATA, BODY_2, '');
  Generate;
  VText := FKit.PasText;
  FKit.PutPas(VText.Replace('AText := AText + ''!'';', ''));
  VOut := Gen([]);
  Assert.Contains(VOut, '[1] update');
  Assert.Contains(VOut, SAYS_LOST);
  Gen(['--apply']);
  Assert.AreEqual(VText, FKit.PasText);
end;

procedure TDLV169GridEventRegionsTest.V5_HashedRegionConverted;
var
  VText, VOut: string;
begin
  Generate;
  VText := FKit.PasText;
  HashRegion;
  VOut := Gen(['--apply']);
  Assert.Contains(VOut, 'converted: the hashed region is volatile now');
  Assert.AreEqual(VText, FKit.PasText, 'only the marker may change');
  Assert.Contains(FKit.PasText, VOLATILE_MARK);
end;

procedure TDLV169GridEventRegionsTest.V6_EditedHashedRegionBlocked;
var
  VText, VOut: string;
begin
  Generate;
  HashRegion;
  VText := FKit.PasText.Replace('AText := ''<'' + AText + ''>'';', 'AText := ''hand edit'';');
  FKit.PutPas(VText);
  VOut := Gen(['--apply']);
  Assert.Contains(VOut, '1 blocked');
  Assert.Contains(VOut, 'BLOCKED: hand-edited');
  Assert.AreEqual(VText, FKit.PasText, 'a blocked region was written');
end;

procedure TDLV169GridEventRegionsTest.V7_OwnHandlerUntouched;
var
  VText, VDfm, VOut: string;
begin
  FKit.SetField('PRICE', KIND_DATA, BODY_1, '');
  Generate;
  Assert.Contains(FKit.PasText, 'AText := ''hand'';');
  VText := FKit.PasText;
  VDfm := FKit.DfmText;
  TFile.WriteAllText(FKit.Dfm, VDfm.Replace('OnGetDisplayText = tvOrdersQTYGetDisplayText',
    'OnGetDisplayText = tvOrdersPRICEGetDisplayText'), TEncoding.ASCII);
  FKit.SetField('QTY', KIND_DATA, BODY_2, '');
  FKit.SetField('PRICE', KIND_DATA, BODY_2, '');
  VOut := Gen(['--apply']);
  Assert.Contains(VOut, 'tvOrdersPRICE.OnGetDisplayText is assigned to tvOrdersPRICEGetDisplayText already: not replaced');
  Assert.Contains(VOut, 'tvOrdersQTY.OnGetDisplayText is assigned to tvOrdersPRICEGetDisplayText already: not replaced');
  Assert.Contains(VOut, 'applied 0, written 0');
  Assert.AreEqual(VText, FKit.PasText);
end;

procedure TDLV169GridEventRegionsTest.V8_SecondRunNothing;
var
  VText: string;
begin
  Generate;
  VText := FKit.PasText;
  Assert.Contains(Gen(['--apply']), 'applied 0, written 0');
  Assert.AreEqual(VText, FKit.PasText);
end;

procedure TDLV169GridEventRegionsTest.V9_FieldEventsStayHashed;
var
  VText, VReason: string;
begin
  Assert.IsTrue(NewHandlerRegion(nil, 'memQTY', 'OnGetText', 'Text := ''x'';', NL, VText, VReason), VReason);
  Assert.Contains(VText, '{$REGION ''DLFR memQTY.OnGetText hash=');
  Assert.IsTrue(NewHandlerRegion(nil, 'tvQTY', 'OnGetDisplayText', 'AText := ''x'';', NL, VText, VReason), VReason);
  Assert.Contains(VText, '{$REGION ''DLFR tvQTY.OnGetDisplayText volatile''}');
end;

{ The gridwrite form with the unbound entry ICON written into tvOrders. }
procedure TDLV169GridEventRegionsTest.WriteGrid(const pBody: string);
var
  VR: TDLRunResult;
begin
  FKit.Drop;
  FKit := TDLGridEventsKit.New('gridwrite', 'uGridWrite');
  FKit.SetField('ICON', KIND_UNBOUND, '', pBody);
  VR := FKit.Repo_('write-grid', ['--to', 'tvOrders', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(FKit.PasText, '{$REGION ''DLFR ' + ICON_DRAW + ' volatile''}');
end;

procedure TDLV169GridEventRegionsTest.V10_WriteGridUpdatesEntry;
var
  VText, VDfm, VOut, VRegion: string;
begin
  WriteGrid(DRAW_1);
  VText := FKit.PasText;
  VDfm := FKit.DfmText;
  VRegion := RegionOf(VText, ICON_DRAW);
  Assert.Contains(FKit.Repo_('write-grid', ['--to', 'tvOrders']).Both, ': 0 changes');
  FKit.SetField('ICON', KIND_UNBOUND, '', DRAW_2);
  VOut := FKit.Repo_('write-grid', ['--to', 'tvOrders']).Both;
  Assert.Contains(VOut, '[1] update uGridWrite.dfm tvOrdersICON OnCustomDrawCell');
  Assert.Contains(VOut, SAYS_LOST);
  Assert.AreEqual(VText, FKit.PasText, 'the dry run wrote the unit');
  VOut := FKit.Repo_('write-grid', ['--to', 'tvOrders', '--apply']).Both;
  Assert.Contains(VOut, 'applied 1, written 1');
  Assert.Contains(RegionOf(FKit.PasText, ICON_DRAW), 'memOrdersQTY.AsInteger > 20');
  Assert.AreEqual(VText.Replace(VRegion, RegionOf(FKit.PasText, ICON_DRAW)), FKit.PasText);
  Assert.AreEqual(VDfm, FKit.DfmText);
end;

procedure TDLV169GridEventRegionsTest.V11_WriteGridOwnHandler;
var
  VText, VRegion: string;
begin
  WriteGrid(DRAW_1);
  VText := FKit.PasText;
  VRegion := RegionOf(VText, ICON_DRAW);
  VText := VText.Replace(VRegion, 'ADone := False;');
  FKit.PutPas(VText);
  FKit.SetField('ICON', KIND_UNBOUND, '', DRAW_2);
  Assert.Contains(FKit.Repo_('write-grid', ['--to', 'tvOrders', '--apply']).Both, ': 0 changes');
  Assert.AreEqual(VText, FKit.PasText);
end;

procedure TDLV169GridEventRegionsTest.V12_UpdatedFormCompilesAndRuns;
var
  VBuild: TDLProcResult;
  VForm, VOut: string;
begin
  Generate;
  FKit.SetField('QTY', KIND_DATA, BODY_2, '');
  Gen(['--apply']);
  VForm := TPath.GetDirectoryName(FKit.Dfm);
  VBuild := TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_fieldrepo_eventgen_form_local.bat'), [VForm]);
  Assert.Contains(VBuild.Both, 'BUILD_EXITCODE=0');
  VOut := TDLProcess.Run(TPath.Combine(VForm, 'EventGenLoad.exe'), [], VForm).StdOut;
  Assert.Contains(VOut, 'tvOrdersQTY|text=tvOrdersQTYGetDisplayText>[x]!|');
  Assert.Contains(VOut, 'LOADED');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169GridEventRegionsTest);

end.
