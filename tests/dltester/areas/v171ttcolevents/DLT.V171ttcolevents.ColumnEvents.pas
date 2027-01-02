unit DLT.V171ttcolevents.ColumnEvents;

/// <summary>1.71 lane TTCOLEVENTS (TABLETOOLS PLAN.md section 5, the column half of the grid event survey): every grid COLUMN
/// event that a form of the Micronite (M2022) or the ORM3 CLIENT project assigns is one DL reads, stores and writes
/// (FR_COLUMN_EVENTS); `repo read-dfm` and `repo read-grid` store the ones that are not field-row columns in DL_LAYOUT_EVENTS
/// (layout DBTable / DBBanded, {{FIELD}} macros) and `repo gen-events` writes them back with the IDE's handler name
/// (tvOrdersNOTEPropertiesButtonClick) and the signature of their event type. An event neither project assigns
/// (OnGetFilterDisplayText) is not stored (negative control).</summary>
/// <remarks>Spec: TABLETOOLS PLAN.md section 5 and docs\wiki\repo-read-grid.md "The events of a grid column". Fixture
/// tests\fixtures\fieldrepo\colevents171. Category v171ttcolevents.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V169ttdfmevents.Common;

type
  /// <summary>The surveyed column events are read, stored and regenerated.</summary>
  [TestFixture]
  [Category('v171ttcolevents')]
  TDLV171ColumnEventsTest = class
  strict private
    FKit: TDLGridEventsKit;
    function Rows: string;
    procedure StoreAndTakeOut;
  public
    /// <summary>A copy of the colevents171 form and an empty repository.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>C1: every column event of the survey has a handler signature (FindColumnEventType); an unused one has none;
    /// a table view keeps OnGetDisplayText / OnCustomDrawCell in the field row, a banded view does not.</summary>
    [Test] procedure C1_EverySurveyedEventIsKnown;
    /// <summary>C2: read-dfm stores the 14 rows of the fixture (12 DBTable, 2 DBBanded) with their code, field components as
    /// {{FIELD}} macros; tvOrdersQTY.OnGetDisplayText stays in the field row, OnGetFilterDisplayText is not stored; a second
    /// read plans no DL_LAYOUT_EVENTS change.</summary>
    [Test] procedure C2_ReadDfmStoresThem;
    /// <summary>C3: read-grid stores the same rows, every cell.</summary>
    [Test] procedure C3_ReadGridStoresTheSame;
    /// <summary>C4: a changed handler body is an update of EVENT_CODE.</summary>
    [Test] procedure C4_ChangedCodeIsAnUpdate;
    /// <summary>C5: into the form without three of the handlers gen-events writes them back: DFM line (a dotted one for the
    /// editor event), handler named as the IDE does, declaration with the event type's parameters, region with the stored
    /// code, macros expanded.</summary>
    [Test] procedure C5_GenEventsWritesThemBack;
    /// <summary>2.20: with an index, stored code with a name that neither the unit nor a unit it uses declares is not written by --apply; the
    /// note names it.</summary>
    [Test] procedure C6_UnknownNameNotTicked;
    /// <summary>2.20: stored code with a member of a helper whose unit the target does not use is not written by --apply. IsDigit and its
    /// like are known without an index; a member another type has too is not judged.</summary>
    [Test] procedure C7_MemberOfHelperNotTicked;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.GridViewEvents,
  DRagLint.FieldRepo.GridColumnEvents,
  DLT.Engine;

const
  NL = #13#10;
  ROW_COUNT = 14;
  SQL_ROWS = 'SELECT "TABLE_NAME", "FIELD_NAME", "LAYOUT_TYPE", "EVENT_NAME", "EVENT_CODE" FROM "DL_LAYOUT_EVENTS" ' +
    'ORDER BY 1, 2, 3, 4';

  /// <summary>The column events (On* properties of a TcxGrid*Column / TcxGridDBLayoutViewItem object, Properties.On*
  /// included) assigned on at least one form of the Micronite M2022 or the ORM3 CLIENT project, 2026-12-18 (PLAN.md
  /// section 5 table).</summary>
  SURVEYED: array[0..13] of string = ('OnGetDisplayText', 'OnCustomDrawCell', 'OnGetDataText', 'OnGetProperties',
    'OnGetCellHint', 'OnCustomDrawGroupSummaryCell', 'OnCustomDrawHeader', 'Properties.OnButtonClick',
    'Properties.OnValidate', 'Properties.OnChange', 'Properties.OnEditValueChanged', 'Properties.OnCloseUp',
    'Properties.OnPopup', 'Properties.OnInitPopup');

  /// <summary>Row key prefix (TABLE|FIELD|LAYOUT|EVENT|) and a piece of its stored code.</summary>
  STORED: array[0..13, 0..1] of string = (
    ('ORDERS|CODE|DBTable|Properties.OnCloseUp|', 'closeup'),
    ('ORDERS|CODE|DBTable|Properties.OnInitPopup|', 'initpopup'),
    ('ORDERS|CODE|DBTable|Properties.OnPopup|', '''popup '''),
    ('ORDERS|NOTE|DBTable|Properties.OnButtonClick|', '{{NOTE}}.AsString'),
    ('ORDERS|NOTE|DBTable|Properties.OnChange|', 'change'),
    ('ORDERS|NOTE|DBTable|Properties.OnEditValueChanged|', 'edited'),
    ('ORDERS|NOTE|DBTable|Properties.OnValidate|', 'Error := VarToStr(DisplayValue)'),
    ('ORDERS|QTY|DBBanded|OnGetCellHint|', 'banded'),
    ('ORDERS|QTY|DBBanded|OnGetDisplayText|', 'AText + ''!'''),
    ('ORDERS|QTY|DBTable|OnCustomDrawGroupSummaryCell|', 'fsBold'),
    ('ORDERS|QTY|DBTable|OnCustomDrawHeader|', 'clNavy'),
    ('ORDERS|QTY|DBTable|OnGetCellHint|', 'pieces'),
    ('ORDERS|QTY|DBTable|OnGetDataText|', ' pc'),
    ('ORDERS|QTY|DBTable|OnGetProperties|', 'AProperties := nil'));

  /// <summary>Column, event, handler gen-events names, the declaration it writes, a piece of the code it writes.</summary>
  WRITTEN: array[0..2, 0..4] of string = (
    ('tvOrdersNOTE', 'Properties.OnButtonClick', 'tvOrdersNOTEPropertiesButtonClick',
      'procedure tvOrdersNOTEPropertiesButtonClick(Sender: TObject; AButtonIndex: Integer);', 'memOrdersNOTE.AsString'),
    ('tvOrdersQTY', 'OnCustomDrawHeader', 'tvOrdersQTYCustomDrawHeader', 'procedure tvOrdersQTYCustomDrawHeader('
      + 'Sender: TcxGridTableView; ACanvas: TcxCanvas; AViewInfo: TcxGridColumnHeaderViewInfo; var ADone: Boolean);',
      'clNavy'),
    ('tvOrdersQTY', 'OnCustomDrawGroupSummaryCell', 'tvOrdersQTYCustomDrawGroupSummaryCell',
      'procedure tvOrdersQTYCustomDrawGroupSummaryCell(Sender: TObject; ACanvas: TcxCanvas; ARow: TcxGridGroupRow; '
      + 'AColumn: TcxGridColumn; ASummaryItem: TcxDataSummaryItem; AViewInfo: TcxCustomGridViewCellViewInfo; '
      + 'var ADone: Boolean);', 'fsBold'));

procedure TDLV171ColumnEventsTest.Setup;
begin
  FKit := TDLGridEventsKit.New('colevents171', 'uColEvents171');
end;

procedure TDLV171ColumnEventsTest.TearDown;
begin
  FKit.Drop;
end;

{ Every cell of every DL_LAYOUT_EVENTS row, one text, rows in key order. }
function TDLV171ColumnEventsTest.Rows: string;
var
  VConn: TFDConnection;
  VQuery: TFDQuery;
  VCol: Integer;
begin
  Result := '';
  VConn := OpenRepository(FKit.Repo, True);
  try
    VQuery := TFDQuery.Create(nil);
    try
      VQuery.Connection := VConn;
      VQuery.Open(SQL_ROWS);
      while not VQuery.Eof do
      begin
        Result := Result + '#';
        for VCol := 0 to VQuery.FieldCount - 1 do
          Result := Result + VQuery.Fields[VCol].AsString + (if VCol < VQuery.FieldCount - 1 then '|' else '');
        Result := Result + NL;
        VQuery.Next;
      end;
    finally
      VQuery.Free;
    end;
  finally
    VConn.Free;
  end;
end;

procedure TDLV171ColumnEventsTest.C1_EverySurveyedEventIsKnown;
var
  VEvent: string;
  VType: TFrViewEventType;
begin
  for VEvent in SURVEYED do
  begin
    Assert.IsTrue(FindColumnEventType(VEvent, VType), VEvent + ' is not read');
    Assert.AreEqual(VEvent, VType.Event);
    Assert.AreNotEqual('', VType.Params, VEvent + ': no parameters');
    Assert.IsTrue(IsLayoutColumnEvent(FR_COLUMN_LAYOUT_BANDED, VEvent), VEvent + ' (banded)');
  end;
  Assert.IsFalse(FindColumnEventType('OnGetFilterDisplayText', VType), 'control: an unused event');
  Assert.IsFalse(IsLayoutColumnEvent(FR_COLUMN_LAYOUT_TABLE, 'OnGetDisplayText'), 'a field-row event of a table view');
  Assert.IsFalse(IsLayoutColumnEvent(FR_COLUMN_LAYOUT_TABLE, 'OnCustomDrawCell'), 'a field-row event of a table view');
  Assert.IsTrue(IsLayoutColumnEvent(FR_COLUMN_LAYOUT_TABLE, 'Properties.OnButtonClick'));
end;

procedure TDLV171ColumnEventsTest.C2_ReadDfmStoresThem;
var
  VR: TDLRunResult;
  VRows: string;
  VI: Integer;
begin
  VR := FKit.Repo_('read-dfm', ['--direction', 'dfm-to-repo', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VRows := Rows;
  Assert.AreEqual<Integer>(ROW_COUNT, TRegEx.Matches(VRows, '^#', [roMultiLine]).Count, VRows + VR.Both);
  for VI := Low(STORED) to High(STORED) do
  begin
    Assert.Contains(VRows, '#' + STORED[VI, 0]);
    Assert.IsTrue(TRegEx.IsMatch(VRows, '#' + TRegEx.Escape(STORED[VI, 0]) + '[^#]*' + TRegEx.Escape(STORED[VI, 1])),
      STORED[VI, 0] + ' lacks ' + STORED[VI, 1] + NL + VRows);
  end;
  Assert.DoesNotContain(VRows, 'OnGetFilterDisplayText');
  Assert.DoesNotContain(VRows, 'DBTable|OnGetDisplayText', 'a table view keeps it in the field row');
  VR := FKit.Repo_('read-dfm', ['--direction', 'dfm-to-repo']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.DoesNotContain(VR.Both, 'DL_LAYOUT_EVENTS', 'a second read changes nothing');
end;

procedure TDLV171ColumnEventsTest.C3_ReadGridStoresTheSame;
var
  VDfm: string;
  VR: TDLRunResult;
begin
  VR := FKit.Repo_('read-dfm', ['--direction', 'dfm-to-repo', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VDfm := Rows;
  FKit.Sql(['DELETE FROM "DL_LAYOUT_EVENTS"']);
  VR := FKit.Repo_('read-grid', []);
  Assert.Contains(VR.Both, 'insert DL_LAYOUT_EVENTS ORDERS|NOTE|DBTable|Properties.OnButtonClick');
  VR := FKit.Repo_('read-grid', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual(VDfm, Rows);
end;

procedure TDLV171ColumnEventsTest.C4_ChangedCodeIsAnUpdate;
var
  VR: TDLRunResult;
begin
  VR := FKit.Repo_('read-dfm', ['--direction', 'dfm-to-repo', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  FKit.PutPas(FKit.PasText.Replace('''closeup ''', '''closed '''));
  VR := FKit.Repo_('read-dfm', ['--direction', 'dfm-to-repo', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'update DL_LAYOUT_EVENTS ORDERS|CODE|DBTable|Properties.OnCloseUp');
  Assert.Contains(Rows, '''closed ''');
  Assert.DoesNotContain(Rows, '''closeup ''');
end;

{ The events of WRITTEN in the repository, and out of the form. }
procedure TDLV171ColumnEventsTest.StoreAndTakeOut;
var
  VR: TDLRunResult;
  VDfm, VPas, VName: string;
  VI: Integer;
begin
  VR := FKit.Repo_('read-grid', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VDfm := FKit.DfmText;
  VPas := FKit.PasText;
  for VI := Low(WRITTEN) to High(WRITTEN) do
  begin
    VName := WRITTEN[VI, 2];
    VDfm := VDfm.Replace('        ' + WRITTEN[VI, 1] + ' = ' + VName + NL, '');
    VPas := TRegEx.Replace(VPas, '    procedure ' + VName + '\([^)]*\);\r\n', '');
    VPas := TRegEx.Replace(VPas, 'procedure TfrmColEvents171\.' + VName + '\(.*?\r\nend;\r\n\r\n', '', [roSingleLine]);
  end;
  Assert.DoesNotContain(VPas, 'tvOrdersNOTEPropertiesButtonClick', 'control: the handlers are gone');
  Assert.DoesNotContain(VDfm, 'Properties.OnButtonClick', 'control: the DFM line is gone');
  TFile.WriteAllText(FKit.Dfm, VDfm, TEncoding.ASCII);
  FKit.PutPas(VPas);
end;

procedure TDLV171ColumnEventsTest.C5_GenEventsWritesThemBack;
var
  VR: TDLRunResult;
  VDfm, VPas, VName: string;
  VI: Integer;
begin
  StoreAndTakeOut;
  VR := FKit.Repo_('gen-events', ['--to', 'tvOrders', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VDfm := FKit.DfmText;
  VPas := FKit.PasText;
  for VI := Low(WRITTEN) to High(WRITTEN) do
  begin
    VName := WRITTEN[VI, 2];
    Assert.Contains(VR.Both, 'insert uColEvents171.dfm ' + WRITTEN[VI, 0] + ' ' + WRITTEN[VI, 1]);
    Assert.Contains(VDfm, WRITTEN[VI, 1] + ' = ' + VName);
    Assert.Contains(VPas, WRITTEN[VI, 3]);
    Assert.Contains(RegionOf(VPas, WRITTEN[VI, 0] + '.' + WRITTEN[VI, 1]), WRITTEN[VI, 4]);
  end;
end;

procedure TDLV171ColumnEventsTest.C6_UnknownNameNotTicked;
var
  VLib: string;
  VR: TDLRunResult;
begin
  StoreAndTakeOut;
  FKit.Sql(['UPDATE "DL_LAYOUT_EVENTS" SET "EVENT_CODE" = ''PaintLikeBefore(ACanvas);'' WHERE "EVENT_NAME" = ''OnCustomDrawHeader''']);
  VLib := TPath.Combine(TPath.GetDirectoryName(FKit.Dfm), 'lib');
  TDirectory.CreateDirectory(VLib);
  TFile.WriteAllText(TPath.Combine(VLib, 'uPaint.pas'), 'unit uPaint;' + NL + 'interface' + NL + 'procedure PaintLikeBefore(pCanvas: TObject);' + NL + 'implementation' + NL +
    'procedure PaintLikeBefore(pCanvas: TObject);' + NL + 'begin' + NL + 'end;' + NL + 'end.' + NL);
  Assert.AreEqual<Integer>(0, TDLEngine.Run(['index', VLib, '--db', VLib + '.sqlite'], TPath.GetDirectoryName(FKit.Dfm)).ExitCode, 'index');
  Assert.DoesNotContain(FKit.Repo_('gen-events', ['--to', 'tvOrders']).Both, '(unchecked)', 'control: nobody knows without an index');
  VR := FKit.Repo_('gen-events', ['--to', 'tvOrders', '--library-db', VLib + '.sqlite']);
  Assert.IsMatch('OnCustomDrawHeader: [^\r\n]*\r?\n +\(unchecked\)', VR.Both);
  Assert.Contains(VR.Both, 'not checked, declared in neither form: PaintLikeBefore (uPaint)');
  VR := FKit.Repo_('gen-events', ['--to', 'tvOrders', '--library-db', VLib + '.sqlite', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.DoesNotContain(FKit.PasText, 'PaintLikeBefore');
  Assert.Contains(FKit.PasText, 'procedure tvOrdersNOTEPropertiesButtonClick(', 'control: the other code is written');
end;

procedure TDLV171ColumnEventsTest.C7_MemberOfHelperNotTicked;
const
  NOTE = 'not checked, declared in neither form: IsDigit (System.Character)';
var
  VLib, VBody: string;
  VR: TDLRunResult;
begin
  StoreAndTakeOut;
  VBody := 'if (''''1'''').Chars[0].IsDigit then Beep;';
  FKit.Sql(['UPDATE "DL_LAYOUT_EVENTS" SET "EVENT_CODE" = ''' + VBody + ''' WHERE "EVENT_NAME" = ''OnCustomDrawHeader''']);  // dl:ok sql-injection-concat@f9e6 -- the text stands in this test, no input
  VR := FKit.Repo_('gen-events', ['--to', 'tvOrders']);
  Assert.IsMatch('OnCustomDrawHeader: [^\r\n]*\r?\n +\(unchecked\)', VR.Both);
  Assert.Contains(VR.Both, NOTE);
  VR := FKit.Repo_('gen-events', ['--to', 'tvOrders', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.DoesNotContain(FKit.PasText, 'IsDigit');
  Assert.Contains(FKit.PasText, 'procedure tvOrdersNOTEPropertiesButtonClick(', 'control: the other code is written');
  { a helper the index finds; Amount is a member of a class too, so nobody can say that the code means the helper }
  VBody := 'if (''''1'''').Twice = (''''1'''').Amount then Beep;';
  FKit.Sql(['UPDATE "DL_LAYOUT_EVENTS" SET "EVENT_CODE" = ''' + VBody + ''' WHERE "EVENT_NAME" = ''OnCustomDrawHeader''']);  // dl:ok sql-injection-concat@f9e6 -- the text stands in this test, no input
  VLib := TPath.Combine(TPath.GetDirectoryName(FKit.Dfm), 'lib');
  TDirectory.CreateDirectory(VLib);
  TFile.WriteAllText(TPath.Combine(VLib, 'uHelps.pas'), 'unit uHelps;' + NL + 'interface' + NL + 'type' + NL + '  TPlain = class' + NL +
    '    function Amount: string;' + NL + '  end;' + NL + '  THelps = record helper for string' + NL + '    function Twice: string;' + NL +
    '    function Amount: string;' + NL + '  end;' + NL + 'procedure Beep;' + NL + 'implementation' + NL + 'end.' + NL);
  Assert.AreEqual<Integer>(0, TDLEngine.Run(['index', VLib, '--db', VLib + '.sqlite'], TPath.GetDirectoryName(FKit.Dfm)).ExitCode, 'index');
  VR := FKit.Repo_('gen-events', ['--to', 'tvOrders', '--library-db', VLib + '.sqlite']);
  Assert.Contains(VR.Both, 'Twice (uHelps)');
  Assert.DoesNotContain(VR.Both, 'Amount (uHelps)');
  { control: with the unit in the uses clause the code is fine }
  FKit.PutPas(TRegEx.Replace(FKit.PasText, '\buses\b', 'uses System.Character, uHelps,', [roIgnoreCase]));
  Assert.DoesNotContain(FKit.Repo_('gen-events', ['--to', 'tvOrders', '--library-db', VLib + '.sqlite']).Both, '(unchecked)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171ColumnEventsTest);

end.
