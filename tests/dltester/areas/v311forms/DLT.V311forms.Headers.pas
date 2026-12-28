unit DLT.V311forms.Headers;

/// <summary>Memos lower than a line, titles of list views, headers and DevExpress grids wider than their columns, and a bevel whose line goes through a
/// label.</summary>
/// <remarks>The form is checked without a library index. Tahoma 8: a line has 13 pixels, 'Kundennummer' is 74 pixels wide. The numbers of the limits were
/// measured on the real controls, with and without a Windows theme. Category v311forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One form, checked once.</summary>
  [TestFixture]
  [Category('v311forms')]
  TDLTV311HeadersTest = class
  strict private
    FWork, FJson: string;
  public
    /// <summary>Writes, indexes and checks the form.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>What form-check says about a control.</summary>
    /// <param name="pControl">The control.</param>
    /// <param name="pSaid">A part of the message; '' = there is no message of dfm-text-cut, dfm-caption-cut or dfm-label-overlap.</param>
    [TestCase('Memo', 'LowMemo|a line of its font is 13 px high and has room for 10 px: 3 rows of its pixels are cut', '|')]
    [TestCase('MemoWithBar', 'BarMemo|has room for 9 px', '|')]
    [TestCase('MemoWithSideBar', 'SideMemo|', '|')]
    [TestCase('MemoFits', 'FineMemo|', '|')]
    [TestCase('DataMemo', 'DataMemo|has room for 10 px', '|')]
    [TestCase('ListOnePixelShort', 'Narrow, column 1: |the title ''Kundennummer'' is 74 px wide and has room for 73 px, so it ends with dots', '|')]
    [TestCase('ListJustFits', 'Narrow, column 2: |', '|')]
    [TestCase('ListDefaultWidth', 'Narrow, column 3: |has room for 38 px', '|')]
    [TestCase('ListFindsTheWidth', 'Narrow, column 4: |', '|')]
    [TestCase('ListWithPicture', 'Narrow, column 5: |', '|')]
    [TestCase('ListAsIcons', 'Icons|', '|')]
    [TestCase('ListWithoutTitles', 'Bare|', '|')]
    [TestCase('Header', 'Head, column 1: |has room for 73 px, so it ends with dots', '|')]
    [TestCase('HeaderFits', 'Head, column 2: |', '|')]
    [TestCase('GridColumn', 'ColShort (TcxGridDBColumn)|: the title ''Kundennummer'' is 74 px wide and has room for 64 px', '|')]
    [TestCase('GridColumnFits', 'ColFine|', '|')]
    [TestCase('GridColumnWithoutCaption', 'ColData|', '|')]
    [TestCase('GridThatFitsItsColumns', 'ColAuto|', '|')]
    [TestCase('BevelOverLabel', 'Struck|a line of Line1 (TBevel, fixed size) goes through the text ''Angabe''', '|')]
    [TestCase('BevelUnderLabel', 'Titled|', '|')]
    [TestCase('BevelUnderTransparentLabel', 'Clear|a line of Line2 (TBevel, fixed size) goes through the text ''Angabe''', '|')]
    [TestCase('BevelAroundLabel', 'Framed|', '|')]
    [TestCase('BevelAsUnderline', 'Underlined|', '|')]
    [TestCase('BevelOfNothing', 'Spaced|', '|')]
    procedure Said(const pControl, pSaid: string);
    /// <summary>The realign command does not take the box of a bevel for a place that a control needs.</summary>
    [Test] procedure RealignLeavesTheBevel;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  AREA = 'v311forms';
  EOL = #13#10;
  TITLE = 'Kundennummer';

function Control(const pName, pClass, pValues: string; pLeft, pTop, pWidth, pHeight: Integer): string;
begin
  Result:= Format('  object %s: %s' + EOL + '    Left = %d' + EOL + '    Top = %d' + EOL + '    Width = %d' + EOL + '    Height = %d' + EOL, [pName, pClass, pLeft, pTop, pWidth, pHeight]);
  for var Value in pValues.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    Result:= Result + '    ' + Value + EOL;
  Result:= Result + '  end' + EOL;
end;

function GridOf(const pName, pViewValue, pColumns: string): string;
begin
  Result:= '  object ' + pName + ': TcxGrid' + EOL + '    Left = 8' + EOL + '    Top = 300' + EOL + '    Width = 300' + EOL + '    Height = 90' + EOL + '    object ' + pName + 'View: TcxGridDBTableView' + EOL +
    (if pViewValue = '' then '' else '      ' + pViewValue + EOL) + pColumns + '    end' + EOL + '  end' + EOL;
end;

function GridColumn(const pName, pCaption: string; pWidth: Integer): string;
begin
  Result:= '      object ' + pName + ': TcxGridDBColumn' + EOL + (if pCaption = '' then '' else '        Caption = ''' + pCaption + '''' + EOL) + '        Width = ' + pWidth.ToString + EOL + '      end' + EOL;
end;

procedure TDLTV311HeadersTest.SetupFixture;
const
  HEAD = 'object OldForm: TOldForm' + EOL + '  Left = 0' + EOL + '  Top = 0' + EOL + '  ClientHeight = 600' + EOL + '  ClientWidth = 700' + EOL + '  Font.Height = -11' + EOL + '  Font.Name = ''Tahoma''' + EOL +
    '  Font.Style = []' + EOL + '  PixelsPerInch = 96' + EOL + '  TextHeight = 13' + EOL;
  COLUMNS = 'Columns = <;  item;    Caption = ''' + TITLE + ''';    Width = 85;  end;  item;    Caption = ''' + TITLE + ''';    Width = 86;  end;  item;    Caption = ''' + TITLE + ''';  end;  item;    AutoSize = True;    Caption = ''' +
    TITLE + ''';    Width = 20;  end;  item;    Caption = ''' + TITLE + ''';    ImageIndex = 1;    Width = 20;  end>;';
  SECTIONS = 'Sections = <;  item;    ImageIndex = -1;    Text = ''' + TITLE + ''';    Width = 85;  end;  item;    ImageIndex = -1;    Text = ''' + TITLE + ''';    Width = 86;  end>';
  ANGABE = 'Caption = ''Angabe''';
  SOURCE = 'unit uOld;' + EOL + 'interface' + EOL + 'uses Controls, Forms, StdCtrls, ExtCtrls, ComCtrls;' + EOL + 'type' + EOL + '  TOldForm = class(TForm)' + EOL + '    LowMemo: TMemo;' + EOL + '  end;' + EOL + 'implementation' + EOL +
    'end.' + EOL;
begin
  FWork:= TDLWorkDir.New(AREA);
  TFile.WriteAllText(TPath.Combine(FWork, 'uOld.dfm'), HEAD + Control('LowMemo', 'TMemo', '', 400, 8, 100, 14) + Control('BarMemo', 'TMemo', 'ScrollBars = ssHorizontal;WordWrap = False', 400, 40, 100, 30) +
    Control('SideMemo', 'TMemo', 'ScrollBars = ssVertical', 400, 80, 100, 17) + Control('FineMemo', 'TMemo', '', 400, 110, 100, 17) + Control('DataMemo', 'TDBMemo', '', 400, 140, 100, 14) +
    Control('Narrow', 'TListView', COLUMNS + 'ViewStyle = vsReport', 8, 8, 300, 60) + Control('Icons', 'TListView', COLUMNS, 8, 80, 300, 60) +
    Control('Bare', 'TListView', COLUMNS + 'ShowColumnHeaders = False;ViewStyle = vsReport', 8, 150, 300, 60) + Control('Head', 'THeaderControl', 'Align = alNone;' + SECTIONS, 8, 220, 300, 17) +
    GridOf('Grid', '', GridColumn('ColShort', TITLE, 70) + GridColumn('ColFine', TITLE, 80) + GridColumn('ColData', '', 20)) + GridOf('Wide', 'OptionsView.ColumnAutoWidth = True', GridColumn('ColAuto', TITLE, 20)) +
    Control('LowLabel', 'TLabel', 'AutoSize = False;' + ANGABE, 8, 560, 80, 9) + Control('Struck', 'TLabel', ANGABE, 520, 8, 36, 13) + Control('Line1', 'TBevel', 'Shape = bsTopLine', 500, 14, 150, 9) +
    Control('Line2', 'TBevel', 'Shape = bsTopLine', 500, 54, 150, 9) + Control('Titled', 'TLabel', ANGABE, 520, 48, 36, 13) + Control('Clear', 'TLabel', ANGABE + ';Transparent = True', 580, 48, 36, 13) +
    Control('Framed', 'TLabel', ANGABE, 520, 90, 36, 13) + Control('Frame', 'TBevel', '', 500, 80, 150, 33) +
    Control('Underlined', 'TLabel', ANGABE, 520, 130, 36, 13) + Control('Line3', 'TBevel', 'Shape = bsBottomLine', 500, 130, 150, 13) +
    Control('Spaced', 'TLabel', ANGABE, 520, 170, 36, 13) + Control('Space', 'TBevel', 'Shape = bsSpacer', 500, 176, 150, 9) + 'end' + EOL);
  TFile.WriteAllText(TPath.Combine(FWork, 'uOld.pas'), SOURCE);
  var Db:= TPath.Combine(FWork, 'old.sqlite');
  TDLProcess.Run(TDLPaths.EngineExe, ['index', FWork, '--db', Db, '--library-db', 'none'], FWork);
  FJson:= TDLProcess.Run(TDLPaths.EngineExe, ['form-check', '--db', Db, '--library-db', 'none', '--json'], FWork).StdOut;
end;

procedure TDLTV311HeadersTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV311HeadersTest.Said(const pControl, pSaid: string);
begin
  var Text:= '';
  var Doc:= TJSONObject.ParseJSONValue(FJson);
  try
    Assert.IsTrue(Doc is TJSONObject, FJson);
    for var List in ['findings', 'possible'] do
      for var Item in TJSONObject(Doc).FindValue('forms[0].' + List) as TJSONArray do
        if MatchStr(Item.GetValue<string>('rule'), ['dfm-text-cut', 'dfm-caption-cut', 'dfm-label-overlap']) and Item.GetValue<string>('message').StartsWith(pControl) then
          Text:= Text + List + ' ' + Item.GetValue<string>('message') + EOL;
  finally
    Doc.Free;
  end;
  if pSaid = '' then
    Assert.AreEqual('', Text)
  else
  begin
    Assert.StartsWith('findings ', Text);
    Assert.Contains(Text, pSaid);
  end;
end;

procedure TDLTV311HeadersTest.RealignLeavesTheBevel;
begin
  var Plan:= TDLProcess.Run(TDLPaths.EngineExe, ['form-realign', '--db', TPath.Combine(FWork, 'old.sqlite'), '--library-db', 'none'], FWork).StdOut;
  Assert.Contains(Plan, 'LowLabel'); { the positive control: the form was planned }
  Assert.DoesNotContain(Plan, 'Struck');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311HeadersTest);

end.
