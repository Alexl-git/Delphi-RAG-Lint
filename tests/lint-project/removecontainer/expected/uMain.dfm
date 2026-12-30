object MainForm: TMainForm
  Left = 0
  Top = 0
  Caption = 'Main'
  ClientHeight = 300
  ClientWidth = 500
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  TextHeight = 13
  object Before: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    TabOrder = 0
  end
  object Title: TLabel
    Left = 48
    Top = 56
    Width = 49
    Height = 23
    Caption = 'Title'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clMaroon
    Font.Height = -19
    Font.Name = 'Tahoma'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object Small: TLabel
    Left = 48
    Top = 88
    Width = 25
    Height = 13
    Caption = 'Small'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -11
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
  end
  object Dot: TShape
    Left = 310
    Top = 56
    Width = 20
    Height = 20
  end
  object Code: TEdit
    Left = 120
    Top = 84
    Width = 200
    Height = 31
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clMaroon
    Font.Height = -19
    Font.Name = 'Tahoma'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 2
    Text = 'Code'
  end
  object Save: TButton
    Left = 240
    Top = 208
    Width = 80
    Height = 30
    Caption = 'Save'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clMaroon
    Font.Height = -19
    Font.Name = 'Tahoma'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 1
    OnClick = SaveClick
  end
  object Lines: TMemo
    Left = 48
    Top = 120
    Width = 180
    Height = 49
    Lines.Strings = (
      'One line'
      
        'and a second one that is long enough for Delphi to put it on a l' +
        'ine of its own')
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clMaroon
    Font.Height = -19
    Font.Name = 'Tahoma'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 3
  end
  object Inner: TGroupBox
    Left = 48
    Top = 176
    Width = 180
    Height = 60
    Caption = 'Inner'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clMaroon
    Font.Height = -19
    Font.Name = 'Tahoma'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 4
    object Flag: TCheckBox
      Left = 16
      Top = 24
      Width = 97
      Height = 25
      Anchors = [akTop, akRight]
      Caption = 'Flag'
      TabOrder = 0
    end
  end
  object After: TButton
    Left = 400
    Top = 8
    Width = 75
    Height = 25
    Caption = 'After'
    TabOrder = 5
  end
  object Ticker: TTimer
    Left = 100
    Top = 100
  end
end
