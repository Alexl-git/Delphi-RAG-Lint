unit DLT.V169ttdfmevents.ViewWrite;

/// <summary>1.69 TT-DFM-EVENTS slice 3 (owner ruling C, 2026-12-15): `repo gen-events` writes the stored events of a grid
/// VIEW into a form whose view lacks the handler, keeps the volatile region up to date, and reports what another form lacks
/// instead of writing code that does not compile.</summary>
/// <remarks>Spec: 2026-11-16-tabletools-into-dl-design.md section 13.3. Forms: copies of the viewevents fixture; `Strip`
/// makes the same form without the two handlers. Category v169ttdfmevents.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V169ttdfmevents.Common;

type
  /// <summary>View events written into forms.</summary>
  [TestFixture]
  [Category('v169ttdfmevents')]
  TDLV169ViewEventWriteTest = class
  strict private
    FKit: TDLGridEventsKit;
    procedure Strip;
    procedure Rename;
    procedure UseBold;
    function Gen(const pArgs: array of string; pExit: Integer = 0): string;
    function LoadForm: string;
  public
    /// <summary>The fixture form read into the repository (two view events), then stripped of its handlers.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>W1 (control): the form without the handlers compiles, loads and calls nothing.</summary>
    [Test] procedure W1_StrippedFormLoads;
    /// <summary>W2: two inserts; --apply writes both handlers with volatile regions and assigns them in the view object; the
    /// form compiles, loads, and both handlers run.</summary>
    [Test] procedure W2_WrittenFormCompilesLoadsRuns;
    /// <summary>W3: a changed stored body is an update of the region only; code outside and the DFM stay; a second run does
    /// nothing.</summary>
    [Test] procedure W3_UpdateRegion;
    /// <summary>W4: the original form keeps its own handlers: two remarks, nothing written.</summary>
    [Test] procedure W4_OwnHandlersReported;
    /// <summary>W5: another form with the same names, whose unit uses every name of other units in the code, takes it with
    /// --from --apply; it compiles, loads and runs.</summary>
    [Test] procedure W5_OtherForm;
    /// <summary>W6: another form that lacks a column, a method and a routine of the code: the change is blocked and names
    /// exactly these; the event that needs none of them is written.</summary>
    [Test] procedure W6_MissingNamesBlocked;
    /// <summary>W7: without --from a form with no events of its own gets a remark naming the view that has some.</summary>
    [Test] procedure W7_OtherViewNamed;
    /// <summary>W8: a name neither form declares and the target uses nowhere is in the note of the change; such a change is
    /// unchecked: --apply leaves it out, a --select file writes it.</summary>
    [Test] procedure W8_UncheckedNamesNoted;
    /// <summary>W9: --from without a dot is a usage error (exit 2); a view without stored events is an error (exit 1).</summary>
    [Test] procedure W9_FromErrors;
    /// <summary>W10: --json has the view handler with its op and the change of the view.</summary>
    [Test] procedure W10_Json;
    /// <summary>W11: a view the DFM inherits: the ancestor may have a handler of its own, so a new handler is blocked; the
    /// control is the same form with the view declared in it (W2).</summary>
    [Test] procedure W11_InheritedViewBlocked;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc;

const
  NL = #13#10;
  SOURCE_VIEW = 'frmViewEvents.tvOrders';
  DRAW_REGION = 'tvOrders.OnCustomDrawCell';
  RAN_BOTH = 'calls=draw mouse7TcxGridDBTableView ';

procedure TDLV169ViewEventWriteTest.Setup;
var
  VR: TDLRunResult;
begin
  FKit := TDLGridEventsKit.New('viewevents', 'uViewEvents');
  VR := FKit.Repo_('read-grid', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Strip;
end;

procedure TDLV169ViewEventWriteTest.TearDown;
begin
  FKit.Drop;
end;

{ Takes the OnCustomDrawCell and OnMouseDown handlers out of the form: DFM lines, declarations, implementations. }
procedure TDLV169ViewEventWriteTest.Strip;
var
  VText: string;
begin
  TFile.WriteAllText(FKit.Dfm, TRegEx.Replace(FKit.DfmText, '      On(MouseDown|CustomDrawCell) = \w+\r\n', ''), TEncoding.ASCII);
  VText := TRegEx.Replace(FKit.PasText, '    procedure tvOrders(CustomDrawCell|MouseDown)\([^)]*\);\r\n', '');
  VText := TRegEx.Replace(VText, 'procedure TfrmViewEvents\.tvOrders(CustomDrawCell|MouseDown)\(.*?\r\nend;\r\n\r\n', '',
    [roSingleLine]);
  Assert.DoesNotContain(VText, 'tvOrdersMouseDown');
  Assert.DoesNotContain(VText, 'tvOrdersCustomDrawCell');
  FKit.PutPas(VText);
end;

{ The form under another name; the files keep theirs. }
procedure TDLV169ViewEventWriteTest.Rename;
begin
  TFile.WriteAllText(FKit.Dfm, FKit.DfmText.Replace('frmViewEvents', 'frmOther'), TEncoding.ASCII);
  FKit.PutPas(FKit.PasText.Replace('frmViewEvents', 'frmOther'));
  TFile.WriteAllText(TPath.Combine(TPath.GetDirectoryName(FKit.Dfm), 'ViewEventsLoad.dpr'),
    TFile.ReadAllText(TPath.Combine(TPath.GetDirectoryName(FKit.Dfm), 'ViewEventsLoad.dpr')).Replace('TfrmViewEvents', 'TfrmOther'),
    TEncoding.ASCII);
end;

{ The target unit uses fsBold itself, so this name of Vcl.Graphics in the stored code is known to compile there. }
procedure TDLV169ViewEventWriteTest.UseBold;
var
  VText: string;
begin
  VText := FKit.PasText.Replace('  LIMIT = 10;', '  LIMIT = 10;' + NL + '  BOLD: TFontStyles = [fsBold];');
  Assert.AreNotEqual(FKit.PasText, VText);
  FKit.PutPas(VText);
end;

function TDLV169ViewEventWriteTest.Gen(const pArgs: array of string; pExit: Integer): string;
var
  VArgs: TArray<string>;
  VArg: string;
  VR: TDLRunResult;
begin
  VArgs := ['--to', 'tvOrders'];
  for VArg in pArgs do
    VArgs := VArgs + [VArg];
  VR := FKit.Repo_('gen-events', VArgs);
  Assert.AreEqual<Integer>(pExit, VR.ExitCode, 'gen-events: ' + VR.Both);
  Result := VR.Both;
end;

function TDLV169ViewEventWriteTest.LoadForm: string;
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

procedure TDLV169ViewEventWriteTest.W1_StrippedFormLoads;
var
  VOut: string;
begin
  VOut := LoadForm;
  Assert.Contains(VOut, 'draw=(none)');
  Assert.Contains(VOut, 'mouse=(none)');
  Assert.DoesNotContain(VOut, RAN_BOTH);
end;

procedure TDLV169ViewEventWriteTest.W2_WrittenFormCompilesLoadsRuns;
var
  VOut, VPas, VDfm: string;
begin
  VPas := FKit.PasText;
  VOut := Gen([]);
  Assert.Contains(VOut, 'insert uViewEvents.dfm tvOrders OnCustomDrawCell:  -> tvOrdersCustomDrawCell');
  Assert.Contains(VOut, 'insert uViewEvents.dfm tvOrders OnMouseDown:  -> tvOrdersMouseDown');
  Assert.Contains(VOut, 'NOTE: DL_GRID_VIEW_EVENTS ' + SOURCE_VIEW);
  Assert.AreEqual(VPas, FKit.PasText, 'the dry run wrote');
  Assert.Contains(Gen(['--apply']), 'applied 2, written 2');
  VDfm := FKit.DfmText;
  Assert.Contains(VDfm, '      OnCustomDrawCell = tvOrdersCustomDrawCell' + NL);
  Assert.IsTrue(VDfm.IndexOf('OnCustomDrawCell = ') < VDfm.IndexOf('object tvOrdersQTY'), 'the event is not on the view object');
  Assert.Contains(FKit.PasText, '{$REGION ''DLFR ' + DRAW_REGION + ' volatile''}');
  VOut := LoadForm;
  Assert.Contains(VOut, 'draw=tvOrdersCustomDrawCell');
  Assert.Contains(VOut, RAN_BOTH);
end;

procedure TDLV169ViewEventWriteTest.W3_UpdateRegion;
var
  VText, VDfm, VOut: string;
begin
  Gen(['--apply']);
  VText := FKit.PasText;
  VText := VText.Replace('  ' + RegionOf(VText, DRAW_REGION), '  Calls := Calls + ''mine '';' + NL + '  ' + RegionOf(VText, DRAW_REGION));
  FKit.PutPas(VText);
  VDfm := FKit.DfmText;
  FKit.Sql(['UPDATE "DL_GRID_VIEW_EVENTS" SET "EVENT_CODE" = REPLACE("EVENT_CODE", ''[fsBold]'', ''[fsItalic]'')']);
  VOut := Gen(['--apply']);
  Assert.Contains(VOut, 'update uViewEvents.dfm tvOrders OnCustomDrawCell');
  Assert.Contains(VOut, 'hand edits in it are overwritten');
  Assert.Contains(VOut, 'tvOrders.OnMouseDown is assigned to tvOrdersMouseDown already: its region is current');
  Assert.Contains(VOut, 'applied 1, written 1');
  Assert.AreEqual(VText.Replace('[fsBold]', '[fsItalic]'), FKit.PasText);
  Assert.AreEqual(VDfm, FKit.DfmText);
  Assert.Contains(Gen(['--apply']), 'applied 0, written 0');
end;

procedure TDLV169ViewEventWriteTest.W4_OwnHandlersReported;
var
  VText, VOut: string;
begin
  Gen(['--apply']);
  VText := FKit.PasText;
  VText := VText.Replace(RegionOf(VText, DRAW_REGION), 'ADone := False;');
  FKit.PutPas(VText);
  VOut := Gen(['--apply']);
  Assert.Contains(VOut, 'tvOrders.OnCustomDrawCell is assigned to tvOrdersCustomDrawCell already: not replaced');
  Assert.AreEqual(VText, FKit.PasText);
end;

procedure TDLV169ViewEventWriteTest.W5_OtherForm;
begin
  Rename;
  UseBold;
  Assert.Contains(Gen(['--from', SOURCE_VIEW, '--apply']), 'applied 2, written 2');
  Assert.Contains(FKit.PasText, 'procedure TfrmOther.tvOrdersCustomDrawCell(');
  Assert.Contains(LoadForm, RAN_BOTH);
end;

procedure TDLV169ViewEventWriteTest.W6_MissingNamesBlocked;
var
  VOut: string;
begin
  Rename;
  TFile.WriteAllText(FKit.Dfm, FKit.DfmText.Replace('tvOrdersNOTE', 'tvOrdersREMARK'), TEncoding.ASCII);
  FKit.PutPas(FKit.PasText.Replace('tvOrdersNOTE', 'tvOrdersREMARK').Replace('CellColor', 'ColorOfCell').Replace('procedure Note(',
    'procedure NoteIt('));
  VOut := Gen(['--from', SOURCE_VIEW, '--apply']);
  Assert.Contains(VOut, '2 changes, 1 blocked');
  Assert.Contains(VOut, 'BLOCKED: TfrmOther and its unit have no CellColor, Note, tvOrdersNOTE: the code of ' + SOURCE_VIEW
    + ' uses it');
  Assert.Contains(VOut, 'applied 1, written 2');
  Assert.DoesNotContain(FKit.PasText, 'tvOrdersCustomDrawCell');
  Assert.Contains(LoadForm, 'calls=mouse7TcxGridDBTableView ');
end;

procedure TDLV169ViewEventWriteTest.W7_OtherViewNamed;
var
  VOut: string;
begin
  Rename;
  VOut := Gen([]);
  Assert.Contains(VOut, 'the repository holds view events of ' + SOURCE_VIEW + ' for this table, none of frmOther.tvOrders: '
    + '--from FORM.VIEW takes them');
  Assert.Contains(VOut, ': 0 changes');
end;

procedure TDLV169ViewEventWriteTest.W8_UncheckedNamesNoted;
var
  VOut, VSelect: string;
begin
  FKit.Sql(['UPDATE "DL_GRID_VIEW_EVENTS" SET "EVENT_CODE" = ''var I := gOtherUnitCount;'' || char(13, 10) || ' +
    '''if I > 0 then InheritedCall(Sender, True);'' WHERE "EVENT_NAME" = ''OnMouseDown''']);
  Assert.DoesNotContain(Gen([]), 'not checked', 'the own form needs no such note');
  Rename;
  Assert.Contains(Gen(['--from', SOURCE_VIEW]), 'not checked, declared in neither form: fsBold' + NL);
  Assert.Contains(Gen(['--from', SOURCE_VIEW, '--apply']), 'applied 0, written 0');
  UseBold;
  VOut := Gen(['--from', SOURCE_VIEW]);
  Assert.Contains(VOut, 'not checked, declared in neither form: gOtherUnitCount, InheritedCall');
  Assert.Contains(VOut, '2 changes, 0 blocked, 1 unchecked');
  Assert.Contains(Gen(['--from', SOURCE_VIEW, '--apply']), 'applied 1, written 2');
  Assert.Contains(FKit.PasText, 'TfrmOther.tvOrdersCustomDrawCell');
  Assert.DoesNotContain(FKit.PasText, 'tvOrdersMouseDown');
  VSelect := TPath.Combine(FKit.Dir, 'sel.txt');
  VOut := Gen(['--from', SOURCE_VIEW]);
  TFile.WriteAllText(VSelect, TRegEx.Match(VOut, '# plan [0-9a-f]{16}').Value + NL + '1' + NL, TEncoding.ASCII);
  Assert.Contains(Gen(['--from', SOURCE_VIEW, '--select', VSelect]), 'applied 1, written 2');
  Assert.Contains(FKit.PasText, 'TfrmOther.tvOrdersMouseDown');
end;

procedure TDLV169ViewEventWriteTest.W11_InheritedViewBlocked;
var
  VText, VDfm, VOut: string;
begin
  VDfm := FKit.DfmText.Replace('    object tvOrders: TcxGridDBTableView', '    inherited tvOrders: TcxGridDBTableView');
  Assert.AreNotEqual(FKit.DfmText, VDfm);
  TFile.WriteAllText(FKit.Dfm, VDfm, TEncoding.ASCII);
  VText := FKit.PasText;
  VOut := Gen(['--apply']);
  Assert.Contains(VOut, '2 changes, 2 blocked');
  Assert.Contains(VOut, 'BLOCKED: tvOrders is inherited');
  Assert.AreEqual(VText, FKit.PasText);
  Assert.AreEqual(VDfm, FKit.DfmText);
end;

procedure TDLV169ViewEventWriteTest.W9_FromErrors;
begin
  Assert.Contains(Gen(['--from', 'tvOrders'], 2), '--from <FORM>.<VIEW>');
  Assert.Contains(Gen(['--from', 'frmNone.tvOrders'], 1), 'the repository holds no view events of frmNone.tvOrders');
end;

procedure TDLV169ViewEventWriteTest.W10_Json;
var
  VR: TDLRunResult;
  VJson: TJSONObject;
begin
  VR := FKit.Repo_('gen-events', ['--to', 'tvOrders', '--json']);
  VJson := TJSONObject.ParseJSONValue(VR.StdOut.Substring(VR.StdOut.IndexOf('{'))) as TJSONObject;
  try
    Assert.IsNotNull(VJson, VR.StdOut);
    Assert.AreEqual('tvOrders', VJson.GetValue<string>('handlers[0].column'));
    Assert.AreEqual('tvOrdersCustomDrawCell', VJson.GetValue<string>('handlers[0].handler'));
    Assert.AreEqual('insert', VJson.GetValue<string>('handlers[0].op'));
    Assert.AreEqual('2', VJson.GetValue<string>('changeSet.count'));
  finally
    VJson.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ViewEventWriteTest);

end.
