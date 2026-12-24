unit DLT.V260attrcol26.StartCol;

/// <summary>2.6 ATTRCOL26: `[Mapped] Tag: Integer` was indexed at the column of the bracket, so rename answered "index
/// out of date (no Tag at column 5)". The symbol of an attributed field now starts at its first name and that of an
/// attributed property at the `property` / `class` keyword, as for a member without an attribute.</summary>
/// <remarks>Spawned engine on scratch units. RED on the base: every col_ row of an attributed member on the
/// attribute's line, every rename_attr_ row, and fix_reason_ (fields behind a comment or another field were stopped
/// by the wrong column, not by the rtti-mapped net; the batch fix keeps leaving attributed fields alone, owner ruling
/// O-FP10). Controls, green on both: a plain field and property, the second name of a list, an attributed method (its
/// range still starts at the attribute), a member whose attribute has a line of its own (line and column unchanged),
/// and the plain fields of the fix unit. A col_ row also counts the attributes that reach the member, one of them
/// behind a non-ASCII argument, where byte and character columns differ. Category v260attrcol26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Start column of attributed members, rename and fix on them, with controls.</summary>
  [TestFixture]
  [Category('v260attrcol26')]
  TDLTV260attrcol26StartColTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckPositions(const pFx: TC4Fx);
    procedure CheckRenames(const pFx: TC4Fx);
    procedure CheckFix(const pFx: TC4Fx);
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260attrcol26Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  UNIT_REL = 'src\AttrFx.pas';
  OUT_HEAD = 1200; { characters of an engine output shown in a failure message }
  { UTF-8 source: #$00E9 widens the argument in bytes, not in characters }
  CT_SRC =
    'unit AttrFx;'#10#10'interface'#10#10'type'#10 +
    '  MappedAttribute = class(TCustomAttribute)'#10 +
    '    constructor Create(const AName: string = '''');'#10 +
    '  end;'#10#10 +
    '  TRow = class'#10'  strict private'#10 +
    '    FPlain: Integer;'#10 +
    '    [Mapped] Tag: Integer;'#10 +
    '    [Mapped(''' + #$00E9#$00E9#$00E9#$00E9#$00E9#$00E9#$00E9#$00E9#$00E9#$00E9#$00E9#$00E9 + ''')] [Mapped] Stacked: Integer;'#10 +
    '    [Mapped, Mapped(''b'')] One, Two: Integer;'#10 +
    '    [Mapped] { why } Noted: Integer;'#10 +
    '    [Mapped]'#10 +
    '    OwnLine: Integer;'#10 +
    '  public'#10 +
    '    function Sum: Integer;'#10 +
    '    property Plain: Integer read FPlain;'#10 +
    '    [Mapped] property Attr: Integer read Tag;'#10 +
    '    [Mapped] class property Cls: Integer read GetCls;'#10 +
    '    [Mapped] procedure Meth;'#10 +
    '  end;'#10#10 +
    'implementation'#10#10 +
    'constructor MappedAttribute.Create(const AName: string);'#10'begin'#10'end;'#10#10 +
    'procedure TRow.Meth;'#10'begin'#10'end;'#10#10 +
    'function TRow.Sum: Integer;'#10'begin'#10 +
    '  Result:= FPlain + Tag + Stacked + One + Two + Noted + OwnLine;'#10'end;'#10#10'end.'#10;

procedure TDLTV260attrcol26StartColTest.CheckPositions(const pFx: TC4Fx);
begin
  var R: TC4Res:= pFx.Run(['sql', '--db', pFx.P('a.sqlite'), '--query',
    'SELECT ''<'' || s.name || ''='' || s.start_line || '':'' || s.start_col || '':'' || ' +
    '(SELECT count(*) FROM attributes a WHERE a.symbol_id = s.id) || ''>'' AS row FROM symbols s ORDER BY s.id']);
  { id, name, line:col:number of attributes }
  var Rows: TArray<TArray<string>>:= [
    ['col_plain_field', 'FPlain', '12:5:0'],
    ['col_attr_field', 'Tag', '13:14:1'],
    ['col_attr_stacked_nonascii', 'Stacked', '14:39:2'],
    ['col_attr_list_first', 'One', '15:27:2'],
    ['col_attr_list_second', 'Two', '15:32:2'],
    ['col_attr_then_comment', 'Noted', '16:22:1'],
    ['col_attr_own_line_unchanged', 'OwnLine', '17:5:1'],
    ['col_plain_property', 'Plain', '21:5:0'],
    ['col_attr_property', 'Attr', '22:14:1'],
    ['col_attr_class_property', 'Cls', '23:14:1'],
    ['col_attr_method_unchanged', 'Meth', '24:5:1']];
  for var C: TArray<string> in Rows do
    FRec.Add(C[0], R.Out.Contains('<' + C[1] + '=' + C[2] + '>'), C[1] + ' expected ' + C[2] + ' in ' + Copy(R.Out, 1, OUT_HEAD));
end;

procedure TDLTV260attrcol26StartColTest.CheckRenames(const pFx: TC4Fx);
begin
  { id, member, the declaration edit the plan must hold }
  var Rows: TArray<TArray<string>>:= [
    ['rename_plain_field', 'FPlain', 'L12:C5 '],
    ['rename_attr_field', 'Tag', 'L13:C14 '],
    ['rename_attr_stacked_nonascii', 'Stacked', 'L14:C39 '],
    ['rename_attr_list_first', 'One', 'L15:C27 '],
    ['rename_attr_property', 'Attr', 'L22:C23 '],
    ['rename_attr_class_property', 'Cls', 'L23:C29 ']];
  for var C: TArray<string> in Rows do
  begin
    var R: TC4Res:= pFx.Run(['rename', '--kind', 'symbol', '--name', 'AttrFx.TRow.' + C[1], '--to', 'Zz' + C[1], '--plan',
      '--db', pFx.P('a.sqlite'), '--library-db', 'none']);
    FRec.Add(C[0], R.Out.Contains(C[2]) and R.Out.Contains('Zz' + C[1]), Copy(R.Out, 1, OUT_HEAD));
  end;
end;

procedure TDLTV260attrcol26StartColTest.CheckFix(const pFx: TC4Fx);
const
  LIB_SRC = 'unit System;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TObject = class'#13#10'  end;'#13#10 +
    '  TCustomAttribute = class(TObject)'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  NET_SRC = 'unit NetFx;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  MappedAttribute = class(TCustomAttribute)'#13#10'  end;'#13#10#13#10 +
    '  TNet = class'#13#10'  strict private'#13#10 +
    '    [Mapped] Tag: Integer;'#13#10 +
    '    { c } [Mapped] Lead: Integer;'#13#10 +
    '    FA: Integer; [Mapped] Mid: Integer;'#13#10 +
    '    { c } [Mapped] { d } One, Two: Integer;'#13#10 +
    '    Buf: array[0..1] of Byte; Bare: Integer;'#13#10 +
    '  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
begin
  pFx.Put('lib\System.pas', LIB_SRC);
  pFx.Put('net\NetFx.pas', NET_SRC);
  pFx.Run(['index', pFx.P('lib'), '--db', pFx.P('lib.sqlite')]);
  pFx.Run(['index', pFx.P('net'), '--db', pFx.P('net.sqlite')]);
  var R: TC4Res:= pFx.Run(['lint', pFx.P('net\NetFx.pas'), '--db', pFx.P('net.sqlite'), '--library-db', pFx.P('lib.sqlite'), '--fix',
    '--rule', 'field-name-prefix', '--apply', '--no-compile-gate', '--no-backup']);
  var Src: string:= pFx.Text('net\NetFx.pas');
  var Shown: string:= Copy(R.Out + #10 + Src, 1, OUT_HEAD);
  FRec.Add('fix_reason_is_the_attribute', R.Out.Contains('(rtti-mapped=4)'), Shown);
  FRec.Add('fix_attributed_fields_kept', Src.Contains('    [Mapped] Tag:') and Src.Contains('[Mapped] Lead:') and Src.Contains('[Mapped] Mid:')
    and Src.Contains('{ d } One, Two:'), Shown);
  FRec.Add('fix_plain_fields_renamed', Src.Contains('    FBuf: array[0..1] of Byte; FBare: Integer;'), Shown);
end;

procedure TDLTV260attrcol26StartColTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260attrcol26');
  try
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Fx.P(UNIT_REL)));
    TFile.WriteAllText(Fx.P(UNIT_REL), string(CT_SRC).Replace(#10, #13#10), TEncoding.UTF8);
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Fx.P('a.sqlite')]);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    CheckPositions(Fx);
    CheckRenames(Fx);
    CheckFix(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260attrcol26StartColTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260attrcol26StartColTest.V260attrcol26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260attrcol26Check', ['index', 'col_plain_field', 'col_attr_field', 'col_attr_stacked_nonascii', 'col_attr_list_first',
    'col_attr_list_second', 'col_attr_then_comment', 'col_attr_own_line_unchanged', 'col_plain_property', 'col_attr_property',
    'col_attr_class_property', 'col_attr_method_unchanged', 'rename_plain_field', 'rename_attr_field', 'rename_attr_stacked_nonascii',
    'rename_attr_list_first', 'rename_attr_property', 'rename_attr_class_property', 'fix_reason_is_the_attribute',
    'fix_attributed_fields_kept', 'fix_plain_fields_renamed']);
  TDUnitX.RegisterTestFixture(TDLTV260attrcol26StartColTest);

end.
