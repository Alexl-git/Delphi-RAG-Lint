unit DLT.V280FontRepl28.Sample;

/// <summary>The sample project of the font-replace tests: a program that can be compiled, with inherited forms, a frame on a form,
/// a form in cp1252, one with LF line ends, and two binary forms.</summary>

interface

type
  /// <summary>Writes the sample and reads its files back.</summary>
  TFontReplSample = record
  public
    /// <summary>Writes all files.</summary>
    /// <param name="pFolder">An existing empty folder.</param>
    /// <returns>The path of the .dpr.</returns>
    class function WriteTo(const pFolder: string): string; static;
    /// <summary>The text form of a .dfm.</summary>
    /// <param name="pPath">A text or binary .dfm.</param>
    /// <returns>The text; the bytes of a text form one to one as characters.</returns>
    class function FormText(const pPath: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils;

const
  { prints the font of every component of every form; no form is shown }
  PROGRAM_TEXT =
    'program FontSample;'#13#10 +
    '{$APPTYPE CONSOLE}'#13#10 +
    'uses'#13#10 +
    '  System.SysUtils, System.Classes, Vcl.Controls, Vcl.Graphics, Vcl.Forms,'#13#10 +
    '  FrBase in ''FrBase.pas'' {BaseForm},'#13#10 +
    '  FrChild in ''FrChild.pas'' {ChildForm},'#13#10 +
    '  FrGrand in ''FrGrand.pas'' {GrandForm},'#13#10 +
    '  FaPart in ''FaPart.pas'' {PartFrame: TFrame},'#13#10 +
    '  FrHost in ''FrHost.pas'' {HostForm},'#13#10 +
    '  FrBin in ''FrBin.pas'' {BinForm},'#13#10 +
    '  FrOld in ''FrOld.pas'' {OldForm},'#13#10 +
    '  FontNames in ''FontNames.pas'';'#13#10 +
    'type TOpen = class(TControl);'#13#10 +
    'procedure Show(const pForm: string; pItem: TComponent);'#13#10 +
    'begin'#13#10 +
    '  if pItem is TControl then'#13#10 +
    '    Writeln(pForm, ''.'', pItem.Name, ''='', TOpen(pItem).Font.Name, ''|'', TOpen(pItem).Font.Height, ''|'', TOpen(pItem).Font.Charset);'#13#10 +
    '  for var I := 0 to pItem.ComponentCount - 1 do Show(pForm + ''.'' + pItem.Name, pItem.Components[I]);'#13#10 +
    'end;'#13#10 +
    'begin'#13#10 +
    '  for var C in [TBaseForm, TChildForm, TGrandForm, THostForm, TBinForm, TOldForm] do'#13#10 +
    '  begin'#13#10 +
    '    var F := TFormClass(C).Create(nil);'#13#10 +
    '    Show(C.ClassName, F);'#13#10 +
    '    F.Free;'#13#10 +
    '  end;'#13#10 +
    'end.'#13#10;

  { %e is the byte E9 of cp1252; the tests name the line numbers }
  BASE_DFM =
    'object BaseForm: TBaseForm'#13#10 +                       // 1
    '  Width = 400'#13#10 +
    '  Height = 300'#13#10 +
    '  Font.Charset = DEFAULT_CHARSET'#13#10 +
    '  Font.Color = clWindowText'#13#10 +
    '  Font.Height = -11'#13#10 +
    '  Font.Name = ''Arial'''#13#10 +                           // 7
    '  Font.Style = []'#13#10 +
    '  PixelsPerInch = 96'#13#10 +
    '  TextHeight = 13'#13#10 +
    '  object PanelTop: TPanel'#13#10 +
    '    Width = 200'#13#10 +
    '    Height = 200'#13#10 +
    '    Caption = ''Caf%e'''#13#10 +
    '    object LabelTitle: TLabel'#13#10 +
    '      Width = 40'#13#10 +
    '      Height = 13'#13#10 +
    '      Caption = ''Arial'''#13#10 +                         // 18
    '      Font.Charset = SYMBOL_CHARSET'#13#10 +
    '      Font.Height = -19'#13#10 +
    '      Font.Name = '#13#10 +                                // 21
    '        ''Ar'' +'#13#10 +
    '        ''ial'''#13#10 +
    '      Font.Style = [fsBold]'#13#10 +
    '      ParentFont = False'#13#10 +
    '    end'#13#10 +
    '    object LabelOwn: TLabel'#13#10 +
    '      Width = 40'#13#10 +
    '      Height = 13'#13#10 +
    '      Font.Height = -11'#13#10 +
    '      Font.Name = ''Courier New'''#13#10 +
    '      ParentFont = False'#13#10 +
    '    end'#13#10 +
    '    object ButtonGo: TButton'#13#10 +
    '      Width = 75'#13#10 +
    '      Height = 25'#13#10 +
    '      Caption = ''WWWWWWWW'''#13#10 +
    '      Font.Height = -11'#13#10 +
    '      Font.Name = ''Arial Narrow'''#13#10 +
    '      ParentFont = False'#13#10 +
    '    end'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
  CHILD_DFM =
    'inherited ChildForm: TChildForm'#13#10 +
    '  inherited PanelTop: TPanel'#13#10 +
    '    inherited LabelTitle: TLabel'#13#10 +
    '      Font.Height = -16'#13#10 +
    '      Font.Name = ''Verdana'''#13#10 +                     // 5
    '    end'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
  GRAND_DFM =
    'inherited GrandForm: TGrandForm'#13#10 +
    '  Caption = ''Grand'''#13#10 +
    'end'#13#10;
  { LF line ends, written as they are }
  PART_DFM =
    'object PartFrame: TPartFrame'#10 +
    '  Width = 100'#10 +
    '  Height = 100'#10 +
    '  object LabelPart: TLabel'#10 +
    '    Width = 40'#10 +
    '    Height = 13'#10 +
    '    Font.Height = -11'#10 +
    '    Font.Name = ''Arial'''#10 +                            // 8
    '    ParentFont = False'#10 +
    '  end'#10 +
    'end'#10;
  HOST_DFM =
    'object HostForm: THostForm'#13#10 +
    '  Width = 400'#13#10 +
    '  Height = 300'#13#10 +
    '  inline PartOne: TPartFrame'#13#10 +
    '    Width = 100'#13#10 +
    '    Height = 100'#13#10 +
    '  end'#13#10 +
    '  inline PartTwo: TPartFrame'#13#10 +
    '    Width = 100'#13#10 +
    '    Height = 100'#13#10 +
    '    inherited LabelPart: TLabel'#13#10 +
    '      Font.Name = ''Tahoma'''#13#10 +                      // 12
    '    end'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
  BIN_DFM =
    'object %s: T%s'#13#10 +
    '  Left = 300'#13#10 +
    '  Width = 400'#13#10 +
    '  Height = 300'#13#10 +
    '  object LabelA: TLabel'#13#10 +
    '    Width = 40'#13#10 +
    '    Height = 13'#13#10 +
    '    Caption = ''Font.Name = ''''Arial'''''''#13#10 +
    '    Font.Height = -11'#13#10 +
    '    Font.Name = ''Courier New'''#13#10 +
    '    ParentFont = False'#13#10 +
    '  end'#13#10 +
    '  object LabelB: TLabel'#13#10 +
    '    Width = 40'#13#10 +
    '    Height = 13'#13#10 +
    '    Font.Height = -11'#13#10 +
    '    Font.Name = ''Arial'''#13#10 +                         // 17
    '    ParentFont = False'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
  FORM_UNIT =
    'unit %s;'#13#10'interface'#13#10'uses System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls%s;'#13#10'type'#13#10'  T%s = class(%s)'#13#10'%s  end;'#13#10 +
    'implementation'#13#10'{$R *.dfm}'#13#10'%send.'#13#10;
  BASE_FIELDS = '    PanelTop: TPanel;'#13#10'    LabelTitle: TLabel;'#13#10'    LabelOwn: TLabel;'#13#10'    ButtonGo: TButton;'#13#10'    procedure Setup(pOther: TLabel);'#13#10;
  BASE_CODE =
    'uses FontNames, FontTools;'#13#10 +
    'procedure TBaseForm.Setup(pOther: TLabel);'#13#10 +
    'begin'#13#10 +
    '  LabelOwn.Font.Name := ''Arial'';'#13#10 +               // 18
    '  LabelTitle.Font.Name := cTitleFont;'#13#10 +
    '  LabelOwn.Font.Name := cSharedFont;'#13#10 +
    '  ButtonGo.Font.Name := BestFont(''Arial'');'#13#10 +
    '  PanelTop.Font.Assign(pOther.Font);'#13#10 +
    '  LabelOwn.Font.Name := cPrefix + '' Narrow'';'#13#10 +
    '  { LabelOwn.Font.Name := ''Arial''; }'#13#10 +
    'end;'#13#10;
  NAMES_UNIT =
    'unit FontNames;'#13#10'interface'#13#10'const'#13#10 +
    '  cTitleFont = ''Arial'';'#13#10 +                         // 4
    '  cSharedFont = ''Arial'';'#13#10 +
    '  cPrefix = ''Arial'';'#13#10 +
    'implementation'#13#10'end.'#13#10;
  { UTF-8 with a byte order mark }
  TOOLS_UNIT =
    'unit FontTools;'#13#10'interface'#13#10'function BestFont(const pName: string): string;'#13#10'implementation'#13#10 +
    'uses Vcl.StdCtrls, FontNames;'#13#10 +
    '// %u'#13#10 +
    'function BestFont(const pName: string): string;'#13#10'begin'#13#10 +
    '  Result := if pName = cSharedFont then ''Tahoma'' else pName;'#13#10'end;'#13#10 +
    'procedure Marked(pLabel: TLabel);'#13#10'begin'#13#10 +
    '  pLabel.Caption := ''%u''; pLabel.Font.Name := ''Arial'';'#13#10'end;'#13#10'end.'#13#10;

procedure WriteBytes(const pPath, pText: string; pEncoding: TEncoding);
begin
  TFile.WriteAllBytes(pPath, pEncoding.GetPreamble + pEncoding.GetBytes(pText));
end;

function BinaryForm(const pName: string; pResource: Boolean): TBytes;
begin
  var Source:= TStringStream.Create(Format(BIN_DFM, [pName, pName]), TEncoding.ASCII);
  var Target:= TBytesStream.Create;
  try
    if pResource then
      ObjectTextToResource(Source, Target)
    else
      ObjectTextToBinary(Source, Target);
    Result:= Copy(Target.Bytes, 0, Target.Size);
  finally
    Target.Free;
    Source.Free;
  end;
end;

{ Left = 300 becomes 8 in the same two bytes: a value the RTL writes in one. Old Delphi versions wrote such forms. }
function OldForm: TBytes;
const
  PROP = 'Left';
  LOW_BYTE = Length(PROP) + 1; { behind the name stands the kind of the value }
  SMALL_LEFT = 8;
begin
  Result:= BinaryForm('OldForm', True);
  for var I:= 0 to High(Result) - LOW_BYTE - 1 do
    if TEncoding.ASCII.GetString(Result, I, Length(PROP)) = PROP then
    begin
      Result[I + LOW_BYTE]:= SMALL_LEFT;
      Result[I + LOW_BYTE + 1]:= 0;
      Exit;
    end;
  raise EArgumentException.Create('no Left in the sample form');
end;

procedure WriteUnit(const pFolder, pUnit, pUses, pClass, pParent, pFields, pCode: string);
begin
  WriteBytes(TPath.Combine(pFolder, pUnit + '.pas'), Format(FORM_UNIT, [pUnit, pUses, pClass, pParent, pFields, pCode]), TEncoding.ASCII);
end;

class function TFontReplSample.WriteTo(const pFolder: string): string;
const
  TWO_LABELS = '    LabelA: TLabel;'#13#10'    LabelB: TLabel;'#13#10;
  E_ACUTE = #$E9;
  WESTERN = 1252;
begin
  Result:= TPath.Combine(pFolder, 'FontSample.dpr');
  WriteBytes(Result, PROGRAM_TEXT, TEncoding.ASCII);
  WriteUnit(pFolder, 'FrBase', '', 'BaseForm', 'TForm', BASE_FIELDS, BASE_CODE);
  WriteUnit(pFolder, 'FrChild', ', FrBase', 'ChildForm', 'TBaseForm', '', '');
  WriteUnit(pFolder, 'FrGrand', ', FrChild', 'GrandForm', 'TChildForm', '', '');
  WriteUnit(pFolder, 'FaPart', '', 'PartFrame', 'TFrame', '    LabelPart: TLabel;'#13#10, '');
  WriteUnit(pFolder, 'FrHost', ', FaPart', 'HostForm', 'TForm', '    PartOne: TPartFrame;'#13#10'    PartTwo: TPartFrame;'#13#10, '');
  WriteUnit(pFolder, 'FrBin', '', 'BinForm', 'TForm', TWO_LABELS, '');
  WriteUnit(pFolder, 'FrOld', '', 'OldForm', 'TForm', TWO_LABELS, '');
  WriteBytes(TPath.Combine(pFolder, 'FontNames.pas'), NAMES_UNIT, TEncoding.ASCII);
  WriteBytes(TPath.Combine(pFolder, 'FontTools.pas'), TOOLS_UNIT.Replace('%u', E_ACUTE), TEncoding.UTF8);
  var Ansi:= TEncoding.GetEncoding(WESTERN);
  try
    TFile.WriteAllBytes(TPath.Combine(pFolder, 'FrBase.dfm'), Ansi.GetBytes(BASE_DFM.Replace('%e', E_ACUTE)));
  finally
    Ansi.Free;
  end;
  WriteBytes(TPath.Combine(pFolder, 'FrChild.dfm'), CHILD_DFM, TEncoding.ASCII);
  WriteBytes(TPath.Combine(pFolder, 'FrGrand.dfm'), GRAND_DFM, TEncoding.ASCII);
  WriteBytes(TPath.Combine(pFolder, 'FaPart.dfm'), PART_DFM, TEncoding.ASCII);
  WriteBytes(TPath.Combine(pFolder, 'FrHost.dfm'), HOST_DFM, TEncoding.ASCII);
  TFile.WriteAllBytes(TPath.Combine(pFolder, 'FrBin.dfm'), BinaryForm('BinForm', True));
  TFile.WriteAllBytes(TPath.Combine(pFolder, 'FrOld.dfm'), OldForm);
end;

class function TFontReplSample.FormText(const pPath: string): string;
begin
  var Bytes:= TFile.ReadAllBytes(pPath);
  if Bytes[0] <> $FF then
    Exit(TEncoding.ANSI.GetString(Bytes));
  var Source:= TBytesStream.Create(Bytes);
  var Target:= TStringStream.Create('', TEncoding.UTF8);
  try
    ObjectResourceToText(Source, Target);
    Result:= Target.DataString;
  finally
    Target.Free;
    Source.Free;
  end;
end;

end.