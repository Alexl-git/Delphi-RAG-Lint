unit DLT.V169ttdfmevents.ViewRead;

/// <summary>1.69 TT-DFM-EVENTS slice 2 (owner ruling C, 2026-12-15): `repo read-grid` stores the events of a grid VIEW --
/// the one OnCustomDrawCell that draws every column -- whole, one DL_GRID_VIEW_EVENTS row (schema 11) per form, view and
/// event; `repo migrate` makes the table and `repo check` knows it.</summary>
/// <remarks>Spec: 2026-11-16-tabletools-into-dl-design.md section 13.2. Form: a copy of the viewevents fixture. Category
/// v169ttdfmevents.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.FieldRepo.GridViewEvents,
  DLT.V169ttdfmevents.Common;

type
  /// <summary>View events read into the repository.</summary>
  [TestFixture]
  [Category('v169ttdfmevents')]
  TDLV169ViewEventReadTest = class
  strict private
    FKit: TDLGridEventsKit;
    function Read(const pArgs: array of string): string;
    function Stored(const pEvent: string): TFrViewEvent;
    function StoredCount: Integer;
  public
    /// <summary>A copy of the viewevents form and an empty repository.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>R1: the dry run lists one insert per read event and writes nothing; --apply stores OnCustomDrawCell whole:
    /// comments, every column's branch, the used local as an inline declaration, the unused one left out, no macro.</summary>
    [Test] procedure R1_WholeBodyStored;
    /// <summary>R2: the names the body uses from its own form and unit are stored; a name of a used unit (clRed), a
    /// parameter, a local and a member behind a dot are not among them.</summary>
    [Test] procedure R2_FormNames;
    /// <summary>R3: a parameter the handler names differently gets the name of the event type.</summary>
    [Test] procedure R3_ParameterRenamed;
    /// <summary>R4: an event DL does not read (OnMouseLeave; OnKeyPress is read since 1.70) is named in a warning and not stored.</summary>
    [Test] procedure R4_OtherEventWarned;
    /// <summary>R5: a second read plans nothing for the view events; changed code is one update; the stored row follows.</summary>
    [Test] procedure R5_RereadAndUpdate;
    /// <summary>R6: an event the DFM no longer states is an unchecked delete: --apply keeps the row.</summary>
    [Test] procedure R6_GoneEventUncheckedDelete;
    /// <summary>R7: a handler with compiler directives is reported, not stored, and its stored row is not a delete.</summary>
    [Test] procedure R7_UnreadableKeepsRow;
    /// <summary>R8: a schema-10 repository: a warning names repo migrate, the columns are read as before; after the migration
    /// (CREATE TABLE only) the events are stored.</summary>
    [Test] procedure R8_OlderSchemaAndMigrate;
    /// <summary>R9: the text backup carries the rows; a restore gives the same backup.</summary>
    [Test] procedure R9_BackupRoundTrip;
    /// <summary>R10: repo check is silent about good rows and names an unknown event, an empty body and an orphan view.</summary>
    [Test] procedure R10_RepoCheck;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.Engine;

const
  NL = #13#10;
  FORM_NAME = 'frmViewEvents';
  VIEW_NAME = 'tvOrders';
  DRAW_CELL = 'OnCustomDrawCell';
  MOUSE_DOWN = 'OnMouseDown';
  TARGET = 'DL_GRID_VIEW_EVENTS frmViewEvents|tvOrders|';
  SCHEMA_BEFORE = 10;
  READ_EVENTS = 2;

procedure TDLV169ViewEventReadTest.Setup;
begin
  FKit := TDLGridEventsKit.New('viewevents', 'uViewEvents');
end;

procedure TDLV169ViewEventReadTest.TearDown;
begin
  FKit.Drop;
end;

function TDLV169ViewEventReadTest.Read(const pArgs: array of string): string;
var
  VR: TDLRunResult;
begin
  VR := FKit.Repo_('read-grid', pArgs);
  Assert.AreEqual<Integer>(0, VR.ExitCode, 'read-grid: ' + VR.Both);
  Result := VR.Both;
end;

function TDLV169ViewEventReadTest.Stored(const pEvent: string): TFrViewEvent;
var
  VConn: TFDConnection;
  VEvent: TFrViewEvent;
begin
  Result := Default(TFrViewEvent);
  VConn := OpenRepository(FKit.Repo, True);
  try
    for VEvent in LoadViewEvents(VConn, FORM_NAME, VIEW_NAME) do
      if VEvent.Event = pEvent then
        Result := VEvent;
  finally
    VConn.Free;
  end;
end;

function TDLV169ViewEventReadTest.StoredCount: Integer;
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(FKit.Repo, True);
  try
    Result := Length(LoadViewEvents(VConn, '', ''));
  finally
    VConn.Free;
  end;
end;

procedure TDLV169ViewEventReadTest.R1_WholeBodyStored;
var
  VOut: string;
  VEvent: TFrViewEvent;
begin
  VOut := Read([]);
  Assert.Contains(VOut, 'insert ' + TARGET + DRAW_CELL);
  Assert.AreEqual<Integer>(0, StoredCount, 'the dry run wrote');
  Read(['--apply']);
  Assert.AreEqual<Integer>(READ_EVENTS, StoredCount);
  VEvent := Stored(DRAW_CELL);
  Assert.AreEqual('ORDERS', VEvent.TableName);
  Assert.IsTrue(VEvent.Code.StartsWith('var VValue: Variant;' + NL + '// every column in one method' + NL
    + 'if AViewInfo = nil then' + NL + 'begin' + NL + '  Note(Self, ''draw'');' + NL + '  Exit;' + NL + 'end;' + NL), VEvent.Code);
  Assert.Contains(VEvent.Code, 'if AViewInfo.Item = tvOrdersQTY then' + NL + '  ACanvas.Font.Color := CellColor(VValue)' + NL);
  Assert.Contains(VEvent.Code, '{ the note is bold for an order without a quantity }');
  Assert.Contains(VEvent.Code, 'if memOrdersQTY.IsNull then');
  Assert.DoesNotContain(VEvent.Code, 'VUnused');
  Assert.DoesNotContain(VEvent.Code, '{{');
end;

procedure TDLV169ViewEventReadTest.R2_FormNames;
begin
  Read(['--apply']);
  Assert.AreEqual('CellColor;Note;memOrdersQTY;tvOrdersNOTE;tvOrdersQTY', Stored(DRAW_CELL).Names);
end;

procedure TDLV169ViewEventReadTest.R3_ParameterRenamed;
var
  VEvent: TFrViewEvent;
begin
  Read(['--apply']);
  VEvent := Stored(MOUSE_DOWN);
  Assert.AreEqual('Self.Calls := Self.Calls + ''mouse'' + (X + Y).ToString + Sender.ClassName + '' '';', VEvent.Code);
  Assert.AreEqual('Calls', VEvent.Names);
end;

procedure TDLV169ViewEventReadTest.R4_OtherEventWarned;
begin
  Assert.Contains(Read(['--apply']), 'tvOrders.OnMouseLeave = tvOrdersMouseLeave not stored');
  Assert.AreEqual('', Stored('OnMouseLeave').Code);
end;

procedure TDLV169ViewEventReadTest.R5_RereadAndUpdate;
var
  VOut: string;
begin
  Read(['--apply']);
  Assert.DoesNotContain(Read([]), 'DL_GRID_VIEW_EVENTS');
  FKit.PutPas(FKit.PasText.Replace('[fsBold]', '[fsItalic]'));
  VOut := Read(['--apply']);
  Assert.Contains(VOut, 'update ' + TARGET + DRAW_CELL + ' EVENT_CODE');
  Assert.DoesNotContain(VOut, 'update ' + TARGET + MOUSE_DOWN);
  Assert.Contains(Stored(DRAW_CELL).Code, '[fsItalic]');
  Assert.AreEqual<Integer>(READ_EVENTS, StoredCount);
end;

procedure TDLV169ViewEventReadTest.R6_GoneEventUncheckedDelete;
var
  VOut: string;
begin
  Read(['--apply']);
  TFile.WriteAllText(FKit.Dfm, FKit.DfmText.Replace('      OnMouseDown = tvOrdersMouseDown' + NL, ''), TEncoding.ASCII);
  VOut := Read(['--apply']);
  Assert.Contains(VOut, 'delete ' + TARGET + MOUSE_DOWN);
  Assert.Contains(VOut, '(unchecked)');
  Assert.AreEqual<Integer>(READ_EVENTS, StoredCount, '--apply deleted an unchecked row');
end;

procedure TDLV169ViewEventReadTest.R7_UnreadableKeepsRow;
var
  VOut: string;
begin
  Read(['--apply']);
  FKit.PutPas(FKit.PasText.Replace('  // every column in one method', '  {$IFDEF X} Exit; {$ENDIF}'));
  VOut := Read([]);
  Assert.Contains(VOut, 'tvOrders.OnCustomDrawCell = tvOrdersCustomDrawCell not stored: the handler holds compiler directives');
  Assert.DoesNotContain(VOut, 'DL_GRID_VIEW_EVENTS');
end;

procedure TDLV169ViewEventReadTest.R8_OlderSchemaAndMigrate;
var
  VOut: string;
  VR: TDLRunResult;
begin
  TFile.Delete(FKit.Repo);
  CreateRepository(FKit.Repo, SCHEMA_BEFORE);
  VOut := Read(['--apply']);
  Assert.Contains(VOut, 'tvOrders: the code of 2 view events is not stored: the repository is schema 10');
  Assert.Contains(VOut, 'repo migrate --apply');
  Assert.Contains(VOut, 'insert DL_GRID_COLUMNS frmViewEvents|tvOrders|tvOrdersQTY');
  VR := TDLEngine.Run(['repo', 'migrate', '--repo', FKit.Repo, '--apply'], FKit.Dir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'v10 -> v15: add DL_FIELDS_INFO.LONG_LABEL, SENSITIVE, widen DL_FIELDS_INFO.DESTTABLE 35 to 68, create DL_GRID_VIEW_EVENTS,');
  Read(['--apply']);
  Assert.AreEqual<Integer>(READ_EVENTS, StoredCount);
end;

procedure TDLV169ViewEventReadTest.R9_BackupRoundTrip;
var
  VFirst, VSecond, VCopy: string;

  procedure Verb(const pArgs: array of string);
  var
    VR: TDLRunResult;
  begin
    VR := TDLEngine.Run(pArgs, FKit.Dir);
    Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  end;

begin
  Read(['--apply']);
  VFirst := TPath.Combine(FKit.Dir, 'a.txt');
  VSecond := TPath.Combine(FKit.Dir, 'b.txt');
  VCopy := TPath.Combine(FKit.Dir, 'copy.dlrepo');
  Verb(['repo', 'backup', '--repo', FKit.Repo, '--out', VFirst]);
  Assert.Contains(TFile.ReadAllText(VFirst), '#end DL_GRID_VIEW_EVENTS 2');
  Verb(['repo', 'restore', '--repo', VCopy, '--in', VFirst]);
  Verb(['repo', 'backup', '--repo', VCopy, '--out', VSecond]);
  Assert.AreEqual(TFile.ReadAllText(VFirst), TFile.ReadAllText(VSecond));
end;

procedure TDLV169ViewEventReadTest.R10_RepoCheck;
var
  VOut: string;
begin
  Read(['--apply']);
  Assert.DoesNotContain(TDLEngine.Run(['repo', 'check', '--repo', FKit.Repo], FKit.Dir).Both, 'view-event');
  FKit.Sql(['INSERT INTO "DL_GRID_VIEW_EVENTS" ("FORM_NAME", "VIEW_NAME", "EVENT_NAME", "EVENT_CODE") VALUES ' +
    '(''frmViewEvents'', ''tvOrders'', ''OnFooBar'', ''Beep;''), (''frmViewEvents'', ''tvOrders'', ''OnDragDrop'', '' ''), ' +
    '(''frmGone'', ''tvGone'', ''OnDragDrop'', ''Beep;'')']);
  VOut := TDLEngine.Run(['repo', 'check', '--repo', FKit.Repo], FKit.Dir).Both;
  Assert.Contains(VOut, 'ERROR view-event-unknown view frmViewEvents.tvOrders OnFooBar');
  Assert.Contains(VOut, 'ERROR view-event-empty view frmViewEvents.tvOrders OnDragDrop');
  Assert.Contains(VOut, 'WARN view-event-orphan view frmGone.tvGone OnDragDrop');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ViewEventReadTest);

end.
