unit DLT.V270extr27.BinaryForms;

/// <summary>2.7 EXTR27: form files without rows. (1) A form saved as a binary stream, bare or behind a resource header, has
/// the same rows as its text form, places included. (2) A text form over the parse limit is read when only its picture data
/// makes it large; one that is large without pictures stays out and is named. (3) A binary form that is cut short is named
/// and the run goes on. (4) A handler named only in a binary form is not reported as unused, and
/// lint-all has the findings it has for the text form. (5) rename refuses a binary form
/// and leaves its bytes.</summary>
/// <remarks>Category v270extr27. The binary files are made from the text fixture by the RTL.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Rows of the same project with text forms and with binary forms.</summary>
  [TestFixture]
  [Category('v270extr27')]
  TDLTV270extr27BinaryFormsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixtures and reads the rows once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V270extr27FormCheck(const pId: string);
    /// <summary>The reason for a damaged form is one readable line: the RTL puts the bytes at the damage into its message.</summary>
    [Test]
    procedure DamageIsNamedInOneReadableLine;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.T2f1.Common,
  DRagLint.Core.FormText;

const
  CT_MAIN_UNIT = '''
    unit FxMain;
    interface
    uses
      Classes, Controls, Forms, StdCtrls, ExtCtrls;
    type
      TMainForm = class(TForm)
        Button1: TButton;
        Image1: TImage;
        Memo1: TMemo;
        procedure Button1Click(Sender: TObject);
        procedure FormCreate(Sender: TObject);
      private
        procedure NeverCalled;
      end;
    var
      MainForm: TMainForm;
    implementation
    {$R *.dfm}
    procedure TMainForm.Button1Click(Sender: TObject);
    begin
      Memo1.Clear;
    end;
    procedure TMainForm.FormCreate(Sender: TObject);
    begin
      Caption:= '1';
    end;
    procedure TMainForm.NeverCalled;
    begin
      Caption:= '2';
    end;
    end.
    ''';
  CT_MAIN_FORM = '''
    object MainForm: TMainForm
      Left = -4
      Top = 107
      Caption = 'It''s a form'
      Font.Height = -11
      Font.Name = 'MS Sans Serif'
      OnCreate = FormCreate
      PixelsPerInch = 96
      TextHeight = 13
      object Button1: TButton
        Left = 8
        Top = 8
        Hint = 'caf'#233
        Anchors = [akLeft, akTop]
        Default = True
        OnClick = Button1Click
      end
      object Image1: TImage
        Left = 80
        Picture.Data = {
          07544269746D617036030000424D360300000000000036000000280000001000
          0000100000000100180000000000000300000000000000000000000000000000
          000000000000}
        Stretch = True
      end
      object Memo1: TMemo
        Lines.Strings = (
          'first {line}'
          'second')
      end
      object Table1: TTable
        Factor = 1.500000000000000000
        IndexDefs = <
          item
            Name = 'ByName'
            Fields = 'NAME'
          end
          item
            Name = 'ById'
          end>
      end
    end
    ''';
  CT_CHILD_UNIT = '''
    unit FxChild;
    interface
    uses
      Classes, FxMain;
    type
      TChildForm = class(TMainForm)
        procedure ChildClick(Sender: TObject);
      end;
    implementation
    {$R *.dfm}
    procedure TChildForm.ChildClick(Sender: TObject);
    begin
      Caption:= '3';
    end;
    end.
    ''';
  CT_CHILD_FORM = '''
    inherited ChildForm: TChildForm
      Caption = 'Child'
      inherited Button1: TButton
        OnClick = ChildClick
      end
    end
    ''';
  CT_PROGRAM = '''
    program FxForms;
    uses
      Forms,
      FxMain in 'FxMain.pas' {MainForm},
      FxChild in 'FxChild.pas' {ChildForm};
    begin
      Application.CreateForm(TMainForm, MainForm);
      Application.Run;
    end.
    ''';
  { check id, one row per stored row without the ids }
  CT_TABLES: array[0..6] of array[0..1] of string = (
    ('same_objects', 'select f.ordinal || ''|'' || f.name || ''|'' || f.class_name || ''|'' || ifnull(f.parent_name, '''') || ''|'' || f.obj_kind || ' +
      '''|'' || f.depth || ''|'' || f.start_line || '':'' || f.start_col || ''-'' || f.end_line || '':'' || f.end_col || ''|'' || ' +
      'ifnull(p.qualified_name, '''') from dfm_objects f left join symbols p on p.id = f.pas_symbol_id'),
    ('same_properties', 'select f.object_ordinal || ''|'' || f.ordinal || ''|'' || f.name || ''='' || ifnull(f.value_text, '''') || ''|'' || ' +
      'f.value_kind || ''|'' || f.start_line || '':'' || f.start_col || ''-'' || f.end_line || '':'' || f.end_col from dfm_properties f'),
    ('same_tree', 'select f.ordinal || ''|'' || f.parent || ''|'' || f.line || ''|'' || f.name || ''|'' || f.comp_class || ''|'' || ' +
      'ifnull(f.coll_prop, '''') from dfm_nav_nodes f'),
    ('same_tree_values', 'select f.node || ''|'' || f.name || ''='' || ifnull(f.value, '''') from dfm_nav_props f'),
    ('same_texts', 'select f.source || ''|'' || f.kind || ''|'' || ifnull(f.owner_name, '''') || ''|'' || f.text || ''|'' || f.start_line || '':'' || ' +
      'f.start_col from string_literals f'),
    ('same_symbols', 'select f.kind || ''|'' || f.qualified_name || ''|'' || ifnull(f.signature, '''') || ''|'' || f.start_line || '':'' || ' +
      'f.start_col from symbols f'),
    ('same_refs', 'select f.kind || ''|'' || f.name_text || ''|'' || f.start_line || '':'' || f.start_col || ''|'' || ' +
      'ifnull(t.qualified_name, '''') from refs f left join symbols t on t.id = f.symbol_id'));
  CT_CHECKS: array[0..19] of string = ('text_indexed', 'binary_indexed', 'binary_is_binary', 'caller_named', 'caller_line_shown', 'handler_not_unused',
    'unused_same', 'findings_same', 'bytes_are_no_text', 'binary_again_skipped', 'large_pictures_read', 'large_pictures_same_places', 'large_text_named', 'cut_named',
    'cut_run_goes_on', 'cut_no_rows', 'rename_refused', 'rename_bytes_kept',
    'rename_child_bytes_kept', 'rename_child_named');

type
  TFormShape = (fsText, fsStream, fsResource);

{ The text form as the RTL writes it, or the same form as a binary file. }
function FormBytes(const AText: string; AShape: TFormShape): TBytes;
begin
  var Source: TStringStream:= TStringStream.Create(AText, TEncoding.ASCII);
  var Binary: TBytesStream:= TBytesStream.Create;
  var Target: TBytesStream:= TBytesStream.Create;
  try
    if AShape = fsResource then ObjectTextToResource(Source, Binary) else ObjectTextToBinary(Source, Binary);
    if AShape <> fsText then Exit(Copy(Binary.Bytes, 0, Binary.Size));
    Binary.Position:= 0;
    ObjectBinaryToText(Binary, Target);
    Result:= Copy(Target.Bytes, 0, Target.Size);
  finally
    Target.Free;
    Binary.Free;
    Source.Free;
  end;
end;

procedure PutProject(AFx: TC4Fx; const AFolder: string; AMain, AChild: TFormShape);
begin
  AFx.Put(AFolder + '\FxMain.pas', CT_MAIN_UNIT);
  AFx.Put(AFolder + '\FxChild.pas', CT_CHILD_UNIT);
  AFx.Put(AFolder + '\FxForms.dpr', CT_PROGRAM);
  TFile.WriteAllBytes(AFx.P(AFolder + '\FxMain.dfm'), FormBytes(CT_MAIN_FORM, AMain));
  TFile.WriteAllBytes(AFx.P(AFolder + '\FxChild.dfm'), FormBytes(CT_CHILD_FORM, AChild));
end;

function IndexFolder(AFx: TC4Fx; const AFolder: string): TC4Res;
begin
  Result:= AFx.Run(['index', AFx.P(AFolder), '--db', AFx.P(AFolder + '.sqlite'), '--deep', '--library-db', 'none']);
end;

function Rows(AFx: TC4Fx; const ADb, AQuery: string): string;
begin
  var List: TStringList:= TStringList.Create;
  try
    List.AddStrings(TT2f.Col0(AFx, AFx.P(ADb), AQuery));
    List.Sort;
    Result:= List.Text;
  finally
    List.Free;
  end;
end;

{ The first line in which two row lists differ. }
function FirstDifference(const ALeft, ARight: string): string;
begin
  var L: TArray<string>:= ALeft.Split([sLineBreak]);
  var R: TArray<string>:= ARight.Split([sLineBreak]);
  for var I: Integer:= 0 to High(L) do
    if (I > High(R)) or (L[I] <> R[I]) then Exit(L[I] + ' <> ' + (if I > High(R) then '(none)' else R[I]));
  Result:= Format('%d and %d rows', [Length(L), Length(R)]);
end;

{ The methods find-deadcode lists, without the path. }
function Unused(AFx: TC4Fx; const AFolder: string): string;
begin
  var Text: string:= AFx.Run(['find-deadcode', '--kind', 'method', '--include-private', '--db', AFx.P(AFolder + '.sqlite')]).Out;
  var Names: TArray<string>:= nil;
  for var Line: string in Text.Split([#10]) do
    if Line.IndexOf('[method]') > 0 then Names:= Names + [Trim(Line.Substring(0, Line.IndexOf('[method]')))];
  Result:= string.Join(sLineBreak, Names);
end;

{ All findings of lint-all, one line each, without the folder and in one order. }
function Findings(AFx: TC4Fx; const AFolder: string): string;
begin
  var Text: string:= AFx.Run(['lint-all', '--db', AFx.P(AFolder + '.sqlite')]).Out;
  var List: TStringList:= TStringList.Create;
  try
    for var Line: string in Text.Split([#10]) do
      if Line.IndexOf('\' + AFolder + '\') > 0 then List.Add(Trim(Line.Substring(Line.IndexOf('\' + AFolder + '\') + Length(AFolder) + 2)));
    List.Sort;
    Result:= List.Text;
  finally
    List.Free;
  end;
end;

procedure CheckSameRows(ARec: TC4Rec; AFx: TC4Fx);
begin
  PutProject(AFx, 'text', fsText, fsText);
  PutProject(AFx, 'binary', fsStream, fsResource);
  var R: TC4Res:= IndexFolder(AFx, 'text');
  ARec.Add('text_indexed', R.Code = 0, R.Out);
  R:= IndexFolder(AFx, 'binary');
  ARec.Add('binary_indexed', (R.Code = 0) and not ContainsText(R.Out, 'binary DFM'), R.Out);
  var Bare: TBytes:= AFx.Bytes('binary\FxMain.dfm');
  var Header: TBytes:= AFx.Bytes('binary\FxChild.dfm');
  ARec.Add('binary_is_binary', (Bare[0] = Ord('T')) and (Bare[1] = Ord('P')) and (Header[0] = $FF), 'fixture');
  for var I: Integer:= Low(CT_TABLES) to High(CT_TABLES) do
  begin
    var Query: string:= CT_TABLES[I][1] + ' join files x on x.id = f.file_id where x.path like ''%Fx%''';
    var Want: string:= Rows(AFx, 'text.sqlite', Query);
    var Got: string:= Rows(AFx, 'binary.sqlite', Query);
    ARec.Add(CT_TABLES[I][0], (Trim(Want) <> '') and (Want = Got), FirstDifference(Want, Got));
  end;
  R:= AFx.Run(['query', 'find-callers', '--name', 'Button1Click', '--db', AFx.P('binary.sqlite')]);
  ARec.Add('caller_named', ContainsText(R.Out, 'FxMain.dfm:'), R.Out);
  ARec.Add('caller_line_shown', ContainsStr(R.Out, ': ' + '    OnClick = Button1Click'), R.Out);
  var InText: string:= Unused(AFx, 'text');
  var InBinary: string:= Unused(AFx, 'binary');
  ARec.Add('handler_not_unused', not ContainsText(InBinary, 'Click') and not ContainsText(InBinary, 'FormCreate'), InBinary);
  ARec.Add('unused_same', ContainsText(InText, 'NeverCalled') and (InText = InBinary), InText + ' <> ' + InBinary);
  InText:= Findings(AFx, 'text');
  InBinary:= Findings(AFx, 'binary');
  ARec.Add('findings_same', (Trim(InText) <> '') and (InText = InBinary), FirstDifference(InBinary, InText));
  ARec.Add('bytes_are_no_text', not ContainsText(InBinary, 'control-char') and not ContainsText(InBinary, 'non-ascii'), InBinary);
  R:= IndexFolder(AFx, 'binary');
  ARec.Add('binary_again_skipped', (R.Code = 0) and not C4Rx(R.Out, '\.dfm ->'), R.Out);
end;

{ A text form of AKilobytes whose size is picture data (APictures) or list lines. }
function LargeForm(AKilobytes: Integer; APictures: Boolean): string;
const
  CHexLine  = '      0000000000000000000000000000000000000000000000000000000000000000';
  CListLine = '      ''a line of a list that somebody typed into the form, number after number''';
begin
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    Text.AppendLine('object MainForm: TMainForm').AppendLine('  object Image1: TImage');
    Text.AppendLine(if APictures then '    Picture.Data = {' else '    Lines.Strings = (');
    while Text.Length < AKilobytes * 1024 do Text.AppendLine(if APictures then CHexLine else CListLine);
    Text.AppendLine(if APictures then '      0000}' else '      ''end'')');
    Text.AppendLine('  end').AppendLine('  object Button1: TButton').AppendLine('    OnClick = Button1Click').AppendLine('  end').AppendLine('end');
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

procedure CheckLarge(ARec: TC4Rec; AFx: TC4Fx);
const
  CKilobytes = 2300;
  CPlaces = 'select f.name || ''|'' || f.start_line || '':'' || f.start_col || ''-'' || f.end_line || '':'' || f.end_col ' +
    'from dfm_properties f join files x on x.id = f.file_id where x.path like ''%FxMain.dfm''';
begin
  AFx.Put('large\FxMain.pas', CT_MAIN_UNIT);
  AFx.Put('large\FxMain.dfm', LargeForm(CKilobytes, True));
  var R: TC4Res:= IndexFolder(AFx, 'large');
  var Got: string:= Rows(AFx, 'large.sqlite', CPlaces);
  ARec.Add('large_pictures_read', (R.Code = 0) and ContainsStr(Got, 'OnClick'), R.Out);
  { the same file with the limit off keeps its data in the parse: the places must agree }
  R:= AFx.Run(['index', AFx.P('large'), '--db', AFx.P('whole.sqlite'), '--deep', '--library-db', 'none', '--max-file-kb', '0']);
  var Want: string:= Rows(AFx, 'whole.sqlite', CPlaces);
  ARec.Add('large_pictures_same_places', (R.Code = 0) and (Trim(Want) <> '') and (Want = Got), FirstDifference(Want, Got));
  AFx.Put('list\FxMain.pas', CT_MAIN_UNIT);
  AFx.Put('list\FxMain.dfm', LargeForm(CKilobytes, False));
  R:= IndexFolder(AFx, 'list');
  ARec.Add('large_text_named', (R.Code = 0) and ContainsText(R.Out, 'FxMain.dfm NOT indexed') and
    (Trim(Rows(AFx, 'list.sqlite', CPlaces)) = ''), R.Out);
end;

procedure CheckCut(ARec: TC4Rec; AFx: TC4Fx);
begin
  PutProject(AFx, 'cut', fsStream, fsResource);
  var Whole: TBytes:= AFx.Bytes('cut\FxMain.dfm');
  TFile.WriteAllBytes(AFx.P('cut\FxMain.dfm'), Copy(Whole, 0, Length(Whole) div 2));
  var R: TC4Res:= IndexFolder(AFx, 'cut');
  ARec.Add('cut_named', (R.Code = 0) and C4Rx(R.Out, 'FxMain\.dfm: binary DFM .*cannot be read'), R.Out);
  var Found: string:= Rows(AFx, 'cut.sqlite', 'select x.path from dfm_objects f join files x on x.id = f.file_id');
  ARec.Add('cut_run_goes_on', ContainsText(Found, 'FxChild.dfm'), Found);
  ARec.Add('cut_no_rows', not ContainsText(Found, 'FxMain.dfm'), Found);
end;

procedure CheckRename(ARec: TC4Rec; AFx: TC4Fx);
begin
  var Before: TBytes:= AFx.Bytes('binary\FxMain.dfm');
  var Source: TBytes:= AFx.Bytes('binary\FxMain.pas');
  var R: TC4Res:= AFx.Run(['rename', '--kind', 'symbol', '--name', 'FxMain.TMainForm.Button1Click', '--to', 'Button1Pressed', '--db', AFx.P('binary.sqlite'), '--apply']);
  ARec.Add('rename_refused', (R.Code <> 0) and ContainsText(R.Out, 'binary'), IntToStr(R.Code) + ' ' + R.Out);
  ARec.Add('rename_bytes_kept', C4SameBytes(Before, AFx.Bytes('binary\FxMain.dfm')) and C4SameBytes(Source, AFx.Bytes('binary\FxMain.pas')), R.Out);
  { the owner form is text, a descendant form that names the component is binary }
  PutProject(AFx, 'mixed', fsText, fsStream);
  IndexFolder(AFx, 'mixed');
  Before:= AFx.Bytes('mixed\FxChild.dfm');
  R:= AFx.Run(['rename', '--kind', 'symbol', '--name', 'FxMain.TMainForm.Button1', '--to', 'OkButton', '--db', AFx.P('mixed.sqlite'), '--apply']);
  ARec.Add('rename_child_bytes_kept', C4SameBytes(Before, AFx.Bytes('mixed\FxChild.dfm')), R.Out);
  ARec.Add('rename_child_named', ContainsText(R.Out, 'FxChild.dfm'), IntToStr(R.Code) + ' ' + R.Out);
end;

function CheckIds: TArray<string>;
begin
  Result:= nil;
  for var Id: string in CT_CHECKS do Result:= Result + [Id];
  for var I: Integer:= Low(CT_TABLES) to High(CT_TABLES) do Result:= Result + [CT_TABLES[I][0]];
end;

procedure TDLTV270extr27BinaryFormsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v270extr27forms');
  try
    CheckSameRows(FRec, Fx);
    CheckLarge(FRec, Fx);
    CheckCut(FRec, Fx);
    CheckRename(FRec, Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV270extr27BinaryFormsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV270extr27BinaryFormsTest.V270extr27FormCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLTV270extr27BinaryFormsTest.DamageIsNamedInOneReadableLine;
const
  { TForm F with a property whose name is a line break and two bytes, and no such kind of value }
  DAMAGED: array[0..16] of Byte = (Ord('T'), Ord('P'), Ord('F'), Ord('0'), 5, Ord('T'), Ord('F'), Ord('o'), Ord('r'), Ord('m'), 1, Ord('F'),
    4, 13, 10, 0, 200);
var
  Bytes, Text: TBytes;
  Error: string;
begin
  SetLength(Bytes, Length(DAMAGED));
  Move(DAMAGED[0], Bytes[0], Length(DAMAGED));
  Assert.IsFalse(BinaryFormToText(Bytes + [255, 0], Text, Error));
  Assert.IsTrue(Error.Length > 5, 'control: there is a reason');
  for var C in Error do
    Assert.IsFalse(CharInSet(C, [#0..#31, #127..#159]) or (C = #$FFFD), Format('character %d in: %s', [Ord(C), Error]));
end;

initialization
  TC4Registry.Add('V270extr27FormCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV270extr27BinaryFormsTest);

end.
