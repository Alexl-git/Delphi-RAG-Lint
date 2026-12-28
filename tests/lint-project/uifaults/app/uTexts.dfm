object Form7: TForm7
  Left = 100
  Top = 100
  Caption = 'Form7'
  BorderStyle = bsDialog
  Position = poScreenCenter
  OnShow = FormShow
  ClientHeight = 300
  ClientWidth = 400
  PixelsPerInch = 96
  TextHeight = 13
  object Button1: TButton
    Left = 10
    Top = 10
    Width = 75
    Height = 25
    Caption = 'Button1'
    TabOrder = 0
    OnClick = FormShow
  end
  object Label1: TLabel
    Left = 100
    Top = 10
    Width = 60
    Height = 13
    Caption = 'Label1'
  end
  object Edit1: TEdit
    Left = 100
    Top = 30
    Width = 100
    Height = 21
    TabOrder = 1
    Text = 'Edit1'
  end
  object Memo1: TMemo
    Left = 100
    Top = 60
    Width = 100
    Height = 60
    Lines.Strings = (
      'Memo1')
    TabOrder = 2
  end
  object Panel1: TPanel
    Left = 10
    Top = 130
    Width = 100
    Height = 40
    Caption = 'Panel1'
    TabOrder = 3
  end
  object CheckBox1: TCheckBox
    Left = 10
    Top = 180
    Width = 97
    Height = 17
    Caption = 'CheckBox1'
    TabOrder = 4
  end
  object Label2: TLabel
    Left = 10
    Top = 200
    Width = 60
    Height = 13
    Caption = 'Label2'
  end
  object Button3: TButton
    Left = 10
    Top = 220
    Width = 75
    Height = 25
    Caption = 'Print'
    TabOrder = 5
    OnClick = FormShow
  end
  object Panel2: TPanel
    Left = 150
    Top = 130
    Width = 100
    Height = 40
    Caption = 'Panel2'
    TabOrder = 6
    object Inside: TButton
      Left = 5
      Top = 5
      Width = 75
      Height = 25
      Caption = 'Go'
      OnClick = FormShow
    end
  end
  object Title1: TLabel
    Left = 300
    Top = 10
    Width = 60
    Height = 13
    Caption = 'Title1'
  end
  object Label9: TLabel
    Left = 300
    Top = 40
    Width = 60
    Height = 13
    Caption = 'Label9'
    Visible = False
  end
end
