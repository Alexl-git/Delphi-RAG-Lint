unit DLT.V169ttdfmevents.InheritView;

/// <summary>1.69.1 TTDFM-INHERIT: `repo gen-events` on a grid view of an inherited form. A handler the ancestor form assigns
/// to a column is never replaced by a new one of the descendant, and a region DL made in the descendant is kept up to date
/// although the descendant DFM states neither the field of the column nor the data source of the view.</summary>
/// <remarks>Spec: docs\wiki\repo-gen-events.md "An inherited form". Forms: copies of the inheritevents fixture, whose
/// descendant DFM has the shape Delphi streams. Category v169ttdfmevents.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V169ttdfmevents.Common;

type
  /// <summary>Column events of inherited grid views.</summary>
  [TestFixture]
  [Category('v169ttdfmevents')]
  TDLV169InheritedViewTest = class
  strict private
    FKit: TDLGridEventsKit;
    function Gen(const pArgs: array of string): string;
    function LoadForm: string;
    function AncestorFile(const pExt: string): string;
    procedure RestateField;
  public
    /// <summary>A copy of the two forms and an empty repository.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>I1 (control): the fixture compiles and loads; the column tvOrdersQTY runs the handler of the ancestor.</summary>
    [Test] procedure I1_FixtureLoads;
    /// <summary>I2: an inherited column that states its FieldName: the new handler is blocked and nothing is written; at run time
    /// the column still runs the handler of the ancestor.</summary>
    [Test] procedure I2_AncestorHandlerNotReplaced;
    /// <summary>I3: the same column as Delphi streams it, without FieldName: blocked too, not "no column in this DFM".</summary>
    [Test] procedure I3_StreamedColumnBlocked;
    /// <summary>I4: the region of an inherited column is rewritten without --table; the code around it, the DFM and the ancestor
    /// files stay; the field macro names the field component of the ancestor; the form loads and runs the new code.</summary>
    [Test] procedure I4_RegionUpdated;
    /// <summary>I5: a column the descendant declares itself gets its handler; the form loads and runs it.</summary>
    [Test] procedure I5_OwnColumnWritten;
    /// <summary>I6: a handler without region on an inherited column is the user's own: reported, not touched.</summary>
    [Test] procedure I6_OwnHandlerReported;
    /// <summary>I7: without the ancestor DFM the field is not known: a remark says the events of the column are not checked.</summary>
    [Test] procedure I7_AncestorMissing;
    /// <summary>I8: two inherited levels: the field, the table and the dataset come from the form at the top.</summary>
    [Test] procedure I8_TwoLevels;
    /// <summary>I9: an ancestor DFM nobody can read is as one that is not found: the column the descendant declares is still
    /// written.</summary>
    [Test] procedure I9_AncestorUnreadable;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc;

const
  NL = #13#10;
  KIND_DATA = 1;
  NOTE_TEXT = 'tvOrdersNOTE.OnGetDisplayText';
  NEW_BODY = 'AText := ''new '' + AText;';
  QTY_LINE = '      inherited tvOrdersQTY: TcxGridDBColumn' + NL;

procedure TDLV169InheritedViewTest.Setup;
begin
  FKit := TDLGridEventsKit.New('inheritevents', 'uInhChild');
end;

procedure TDLV169InheritedViewTest.TearDown;
begin
  FKit.Drop;
end;

function TDLV169InheritedViewTest.AncestorFile(const pExt: string): string;
begin
  Result := TPath.Combine(TPath.GetDirectoryName(FKit.Dfm), 'uInhBase' + pExt);
end;

{ The DFM of a form whose designer changed the FieldName of the inherited column: the property is in the descendant then. }
procedure TDLV169InheritedViewTest.RestateField;
var
  VText: string;
begin
  VText := FKit.DfmText.Replace(QTY_LINE, QTY_LINE + '        DataBinding.FieldName = ''QTY''' + NL);
  Assert.AreNotEqual(FKit.DfmText, VText);
  TFile.WriteAllText(FKit.Dfm, VText, TEncoding.ASCII);
end;

function TDLV169InheritedViewTest.Gen(const pArgs: array of string): string;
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

function TDLV169InheritedViewTest.LoadForm: string;
var
  VForm: string;
  VBuild: TDLProcResult;
begin
  VForm := TPath.GetDirectoryName(FKit.Dfm);
  VBuild := TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_fieldrepo_viewevents_form_local.bat'), [VForm]);
  Assert.Contains(VBuild.Both, 'BUILD_EXITCODE=0');
  Result := TDLProcess.Run(TPath.Combine(VForm, 'ViewEventsLoad.exe'), [], VForm).StdOut;
  Assert.Contains(Result, 'LOADED');
end;

procedure TDLV169InheritedViewTest.I1_FixtureLoads;
var
  VOut: string;
begin
  VOut := LoadForm;
  Assert.Contains(VOut, 'qty=ancestor x');
  Assert.Contains(VOut, 'note=old x');
  Assert.Contains(VOut, 'total=x');
  Assert.Contains(VOut, 'calls=before after ');
end;

procedure TDLV169InheritedViewTest.I2_AncestorHandlerNotReplaced;
var
  VOut, VPas, VDfm, VRun: string;
begin
  RestateField;
  FKit.SetField('QTY', KIND_DATA, NEW_BODY, '');
  VPas := FKit.PasText;
  VDfm := FKit.DfmText;
  VOut := Gen(['--table', 'ORDERS', '--apply']);
  VRun := LoadForm;
  Assert.Contains(VRun, 'qty=ancestor x', 'the handler of the ancestor is lost');
  Assert.Contains(VOut, '1 changes, 1 blocked');
  Assert.Contains(VOut, 'BLOCKED: tvOrdersQTY is inherited and the ancestor form may assign OnGetDisplayText itself: '
    + 'generate in the ancestor''s DFM and unit');
  Assert.AreEqual(VPas, FKit.PasText);
  Assert.AreEqual(VDfm, FKit.DfmText);
end;

procedure TDLV169InheritedViewTest.I3_StreamedColumnBlocked;
var
  VOut: string;
begin
  FKit.SetField('QTY', KIND_DATA, NEW_BODY, '');
  VOut := Gen(['--table', 'ORDERS', '--apply']);
  Assert.Contains(VOut, 'BLOCKED: tvOrdersQTY is inherited');
  Assert.DoesNotContain(VOut, 'no column in uInhChild.dfm');
  Assert.Contains(VOut, 'applied 0, written 0');
end;

procedure TDLV169InheritedViewTest.I4_RegionUpdated;
var
  VText, VDfm, VOut, VBasePas, VBaseDfm: string;
begin
  FKit.SetField('NOTE', KIND_DATA, 'AText := ''new '' + {{QTY}}.FieldName + AText;', '');
  VText := FKit.PasText;
  VDfm := FKit.DfmText;
  VBasePas := TFile.ReadAllText(AncestorFile('.pas'));
  VBaseDfm := TFile.ReadAllText(AncestorFile('.dfm'));
  VOut := Gen(['--apply']);
  Assert.Contains(VOut, 'update uInhChild.dfm tvOrdersNOTE OnGetDisplayText');
  Assert.Contains(VOut, 'hand edits in it are overwritten');
  Assert.Contains(VOut, 'applied 1, written 1');
  Assert.Contains(RegionOf(FKit.PasText, NOTE_TEXT), '''new '' + memOrdersQTY.FieldName');
  Assert.AreEqual(VText.Replace(RegionOf(VText, NOTE_TEXT), RegionOf(FKit.PasText, NOTE_TEXT)), FKit.PasText,
    'a byte outside the region changed');
  Assert.AreEqual(VDfm, FKit.DfmText, 'the DFM changed');
  Assert.AreEqual(VBasePas, TFile.ReadAllText(AncestorFile('.pas')));
  Assert.AreEqual(VBaseDfm, TFile.ReadAllText(AncestorFile('.dfm')));
  Assert.Contains(Gen(['--apply']), 'tvOrdersNOTE.OnGetDisplayText is assigned to tvOrdersNOTEGetDisplayText already: '
    + 'its region is current');
  VOut := LoadForm;
  Assert.Contains(VOut, 'note=new QTYx');
  Assert.Contains(VOut, 'calls=before after ');
end;

procedure TDLV169InheritedViewTest.I5_OwnColumnWritten;
var
  VOut: string;
begin
  FKit.SetField('TOTAL', KIND_DATA, 'AText := {{TOTAL}}.FieldName + AText;', '');
  VOut := Gen(['--apply']);
  Assert.Contains(VOut, 'insert uInhChild.dfm tvOrdersTOTAL OnGetDisplayText');
  Assert.Contains(VOut, 'applied 1, written 2');
  VOut := LoadForm;
  Assert.Contains(VOut, 'total=TOTALx');
  Assert.Contains(VOut, 'qty=ancestor x');
end;

procedure TDLV169InheritedViewTest.I6_OwnHandlerReported;
var
  VText, VOut: string;
begin
  VText := FKit.PasText;
  VText := VText.Replace(RegionOf(VText, NOTE_TEXT), 'AText := ''mine'';');
  FKit.PutPas(VText);
  FKit.SetField('NOTE', KIND_DATA, NEW_BODY, '');
  VOut := Gen(['--table', 'ORDERS', '--apply']);
  Assert.Contains(VOut, NOTE_TEXT + ' is assigned to tvOrdersNOTEGetDisplayText already: not replaced');
  Assert.AreEqual(VText, FKit.PasText);
end;

procedure TDLV169InheritedViewTest.I7_AncestorMissing;
var
  VText, VOut: string;
begin
  TFile.Delete(AncestorFile('.dfm'));
  FKit.SetField('NOTE', KIND_DATA, NEW_BODY, '');
  VText := FKit.PasText;
  VOut := Gen(['--table', 'ORDERS', '--apply']);
  Assert.Contains(VOut, 'NOTE: tvOrdersNOTE is inherited and no DFM of an ancestor that names its field was read: its events are not checked');
  Assert.Contains(VOut, 'applied 0, written 0');
  Assert.AreEqual(VText, FKit.PasText);
end;

procedure TDLV169InheritedViewTest.I8_TwoLevels;
var
  VFolder, VOut: string;
begin
  VFolder := TPath.GetDirectoryName(FKit.Dfm);
  TFile.WriteAllText(TPath.Combine(VFolder, 'uInhMid.dfm'), 'inherited frmInhMid: TfrmInhMid' + NL + '  Caption = ''Middle''' + NL
    + 'end' + NL, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(VFolder, 'uInhMid.pas'), 'unit uInhMid;' + NL + 'interface' + NL + 'uses uInhBase;' + NL + 'type'
    + NL + '  TfrmInhMid = class(TfrmInhBase)' + NL + '  end;' + NL + 'implementation' + NL + '{$R *.dfm}' + NL + 'end.' + NL,
    TEncoding.ASCII);
  FKit.PutPas(FKit.PasText.Replace('cxGrid, uInhBase;', 'cxGrid, uInhBase, uInhMid;').Replace('class(TfrmInhBase)',
    'class(TfrmInhMid)'));
  FKit.SetField('NOTE', KIND_DATA, NEW_BODY, '');
  VOut := Gen(['--apply']);
  Assert.Contains(VOut, 'applied 1, written 1');
  Assert.Contains(LoadForm, 'note=new x');
end;

procedure TDLV169InheritedViewTest.I9_AncestorUnreadable;
var
  VOut: string;
begin
  TFile.WriteAllText(AncestorFile('.dfm'), 'object frmInhBase: TfrmInhBase' + NL + '  Caption = ' + NL, TEncoding.ASCII);
  FKit.SetField('TOTAL', KIND_DATA, NEW_BODY, '');
  VOut := Gen(['--table', 'ORDERS', '--apply']);
  Assert.Contains(VOut, 'tvOrdersNOTE is inherited and no DFM of an ancestor that names its field was read');
  Assert.Contains(VOut, 'applied 1, written 2');
  Assert.Contains(FKit.PasText, 'tvOrdersTOTALGetDisplayText');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169InheritedViewTest);

end.
