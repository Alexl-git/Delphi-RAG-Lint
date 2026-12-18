unit DLT.V169ttdfmevents.DfmViewRead;

/// <summary>1.69.1 TTDFM-INHERIT: `repo read-dfm` stores the events of a grid VIEW, the same DL_GRID_VIEW_EVENTS rows
/// `repo read-grid` stores, and keeps them up to date by the same rules.</summary>
/// <remarks>Spec: docs\wiki\repo-read-dfm.md "The events of a grid view". Category v169ttdfmevents.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.FieldRepo.GridViewEvents,
  DLT.V169ttdfmevents.Common;

type
  /// <summary>View events read by read-dfm.</summary>
  [TestFixture]
  [Category('v169ttdfmevents')]
  TDLV169DfmViewEventReadTest = class
  strict private
    FKit: TDLGridEventsKit;
    procedure Use(const pFolder, pUnit: string);
    function ReadDfm(const pArgs: array of string): string;
    function Rows: string;
    procedure ClearRows;
  public
    /// <summary>A copy of the viewevents form and an empty repository.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>D1: both readers give the same rows, every cell, for a form, a descendant form and a form with a banded and a
    /// second table view.</summary>
    [Test]
    [TestCase('form', 'viewevents,uViewEvents,2')]
    [TestCase('descendant', 'inheritevents,uInhChild,2')]
    [TestCase('several views', 'gridcopy,uCopy,4')]
    procedure D1_SameRowsAsReadGrid(const pFolder, pUnit: string; pCount: Integer);
    /// <summary>D2: the dry run lists the inserts and writes nothing; an event DL does not read is named in a warning; after
    /// either reader stored the events the other one plans nothing for them.</summary>
    [Test] procedure D2_DryRunAndReread;
    /// <summary>D3: changed code is one update; an event the DFM no longer states is an unchecked delete, which --apply
    /// leaves out and a --select file carries out.</summary>
    [Test] procedure D3_UpdateAndDelete;
    /// <summary>D4: --dataset limits the read to the views of that dataset and plans no delete.</summary>
    [Test] procedure D4_DatasetLimits;
    /// <summary>D5: a schema-10 repository: one warning names repo migrate and the rest is read.</summary>
    [Test] procedure D5_OlderSchema;
    /// <summary>D6: two DFMs with one form name: the events of the first are stored, a warning names the second.</summary>
    [Test] procedure D6_SameFormNameTwice;
    /// <summary>D7: the rows read-dfm stored are what gen-events writes into the form without handlers.</summary>
    [Test] procedure D7_GenEventsTakesThem;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.Engine;

const
  NL = #13#10;
  TARGET = 'DL_GRID_VIEW_EVENTS frmViewEvents|tvOrders|';
  DRAW_CELL = 'OnCustomDrawCell';
  MOUSE_DOWN = 'OnMouseDown';
  MOUSE_LINE = '      OnMouseDown = tvOrdersMouseDown' + NL;
  SCHEMA_BEFORE = 10;

procedure TDLV169DfmViewEventReadTest.Setup;
begin
  FKit := TDLGridEventsKit.New('viewevents', 'uViewEvents');
end;

procedure TDLV169DfmViewEventReadTest.TearDown;
begin
  FKit.Drop;
end;

procedure TDLV169DfmViewEventReadTest.Use(const pFolder, pUnit: string);
begin
  FKit.Drop;
  FKit := TDLGridEventsKit.New(pFolder, pUnit);
end;

function TDLV169DfmViewEventReadTest.ReadDfm(const pArgs: array of string): string;
var
  VArgs: TArray<string>;
  VArg: string;
  VR: TDLRunResult;
begin
  VArgs := ['--direction', 'dfm-to-repo'];
  for VArg in pArgs do
    VArgs := VArgs + [VArg];
  VR := FKit.Repo_('read-dfm', VArgs);
  Assert.AreEqual<Integer>(0, VR.ExitCode, 'read-dfm: ' + VR.Both);
  Result := VR.Both;
end;

{ Every cell of every stored view event, one text. }
function TDLV169DfmViewEventReadTest.Rows: string;
var
  VConn: TFDConnection;
  VEvent: TFrViewEvent;
begin
  Result := '';
  VConn := OpenRepository(FKit.Repo, True);
  try
    for VEvent in LoadViewEvents(VConn, '', '') do
      Result := Result + '#' + string.Join('|', [VEvent.FormName, VEvent.ViewName, VEvent.Event, VEvent.TableName, VEvent.Names,
        VEvent.Code]) + NL;
  finally
    VConn.Free;
  end;
end;

procedure TDLV169DfmViewEventReadTest.ClearRows;
begin
  FKit.Sql(['DELETE FROM "DL_GRID_VIEW_EVENTS"']);
end;

procedure TDLV169DfmViewEventReadTest.D1_SameRowsAsReadGrid(const pFolder, pUnit: string; pCount: Integer);
var
  VGrid: string;
  VR: TDLRunResult;
begin
  Use(pFolder, pUnit);
  VR := FKit.Repo_('read-grid', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VGrid := Rows;
  Assert.AreEqual<Integer>(pCount, TRegEx.Matches(VGrid, '^#', [roMultiLine]).Count, 'control: read-grid ' + VGrid + VR.Both);
  ClearRows;
  ReadDfm(['--apply']);
  Assert.AreEqual(VGrid, Rows);
end;

procedure TDLV169DfmViewEventReadTest.D2_DryRunAndReread;
var
  VOut: string;
  VR: TDLRunResult;
begin
  VOut := ReadDfm([]);
  Assert.Contains(VOut, 'insert ' + TARGET + DRAW_CELL);
  Assert.Contains(VOut, 'insert ' + TARGET + MOUSE_DOWN);
  Assert.Contains(VOut, 'warning: uViewEvents.dfm tvOrders.OnMouseLeave = tvOrdersMouseLeave not stored: DL does not read this view event');
  Assert.AreEqual('', Rows, 'the dry run wrote');
  ReadDfm(['--apply']);
  Assert.AreNotEqual('', Rows);
  Assert.DoesNotContain(ReadDfm([]), 'DL_GRID_VIEW_EVENTS');
  VR := FKit.Repo_('read-grid', []);
  Assert.DoesNotContain(VR.Both, 'DL_GRID_VIEW_EVENTS');
end;

procedure TDLV169DfmViewEventReadTest.D3_UpdateAndDelete;
var
  VOut, VSelect, VId: string;
begin
  ReadDfm(['--apply']);
  FKit.PutPas(FKit.PasText.Replace('[fsBold]', '[fsItalic]'));
  TFile.WriteAllText(FKit.Dfm, FKit.DfmText.Replace(MOUSE_LINE, ''), TEncoding.ASCII);
  VOut := ReadDfm(['--apply']);
  Assert.Contains(VOut, 'update ' + TARGET + DRAW_CELL + ' EVENT_CODE');
  Assert.Contains(VOut, 'delete ' + TARGET + MOUSE_DOWN);
  Assert.Contains(Rows, '[fsItalic]');
  Assert.Contains(Rows, MOUSE_DOWN, '--apply deleted an unchecked row');
  VOut := ReadDfm([]);
  Assert.DoesNotContain(VOut, 'update ' + TARGET);
  VId := TRegEx.Match(VOut, '\[(\d+)\] delete ' + TRegEx.Escape(TARGET + MOUSE_DOWN)).Groups[1].Value;
  VSelect := TPath.Combine(FKit.Dir, 'sel.txt');
  TFile.WriteAllText(VSelect, VId + NL, TEncoding.ASCII);
  ReadDfm(['--select', VSelect]);
  Assert.DoesNotContain(Rows, MOUSE_DOWN);
  Assert.Contains(Rows, DRAW_CELL);
end;

procedure TDLV169DfmViewEventReadTest.D4_DatasetLimits;
var
  VOther, VText: string;
begin
  VOther := '  object memOther: TFDMemTable' + NL + '    UpdateOptions.UpdateTableName = ''OTHER''' + NL + '  end' + NL;
  VText := FKit.DfmText.Replace('  object dsOrders: TDataSource', VOther + '  object dsOrders: TDataSource');
  TFile.WriteAllText(FKit.Dfm, VText, TEncoding.ASCII);
  Assert.DoesNotContain(ReadDfm(['--dataset', 'memOther']), 'DL_GRID_VIEW_EVENTS');
  Assert.Contains(ReadDfm(['--dataset', 'memOrders', '--apply']), 'insert ' + TARGET + DRAW_CELL);
  TFile.WriteAllText(FKit.Dfm, FKit.DfmText.Replace(MOUSE_LINE, ''), TEncoding.ASCII);
  Assert.DoesNotContain(ReadDfm(['--dataset', 'memOrders']), 'delete ' + TARGET);
  Assert.Contains(ReadDfm([]), 'delete ' + TARGET);
end;

procedure TDLV169DfmViewEventReadTest.D5_OlderSchema;
var
  VOut: string;
begin
  TFile.Delete(FKit.Repo);
  CreateRepository(FKit.Repo, SCHEMA_BEFORE);
  VOut := ReadDfm(['--apply']);
  Assert.Contains(VOut, 'tvOrders: the code of 2 view events is not stored: the repository is schema 10');
  Assert.Contains(VOut, 'insert DL_GRID_COLUMNS frmViewEvents|tvOrders|tvOrdersQTY');
end;

procedure TDLV169DfmViewEventReadTest.D6_SameFormNameTwice;
var
  VSecond, VOut: string;
  VR: TDLRunResult;
begin
  VSecond := TPath.Combine(FKit.Dir, 'second');
  TDirectory.CreateDirectory(VSecond);
  TFile.Copy(FKit.Dfm, TPath.Combine(VSecond, 'uSecond.dfm'));
  TFile.WriteAllText(TPath.Combine(VSecond, 'uSecond.pas'), FKit.PasText.Replace('[fsBold]', '[fsItalic]'), TEncoding.ASCII);
  VR := TDLEngine.Run(['repo', 'read-dfm', '--repo', FKit.Repo, '--dfm', FKit.Dfm + ';' + TPath.Combine(VSecond, 'uSecond.dfm'),
    '--direction', 'dfm-to-repo', '--apply'], FKit.Dir);
  VOut := VR.Both;
  Assert.AreEqual<Integer>(0, VR.ExitCode, VOut);
  Assert.Contains(VOut, 'uSecond.dfm tvOrders: another DFM with the form name frmViewEvents has this view: its events are not stored');
  Assert.Contains(Rows, '[fsBold]');
  Assert.DoesNotContain(Rows, '[fsItalic]');
end;

procedure TDLV169DfmViewEventReadTest.D7_GenEventsTakesThem;
var
  VText: string;
  VR: TDLRunResult;
begin
  ReadDfm(['--apply']);
  TFile.WriteAllText(FKit.Dfm, FKit.DfmText.Replace(MOUSE_LINE, ''), TEncoding.ASCII);
  VText := TRegEx.Replace(FKit.PasText, '    procedure tvOrdersMouseDown\([^)]*\);\r\n', '');
  VText := TRegEx.Replace(VText, 'procedure TfrmViewEvents\.tvOrdersMouseDown\(.*?\r\nend;\r\n\r\n', '', [roSingleLine]);
  FKit.PutPas(VText);
  VR := FKit.Repo_('gen-events', ['--to', 'tvOrders', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'insert uViewEvents.dfm tvOrders ' + MOUSE_DOWN);
  Assert.Contains(RegionOf(FKit.PasText, 'tvOrders.' + MOUSE_DOWN), 'Self.Calls + ''mouse''');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169DfmViewEventReadTest);

end.
