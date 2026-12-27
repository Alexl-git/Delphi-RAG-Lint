object LiveForm: TLiveForm
  Left = 0
  Top = 0
  Caption = 'Live'
  ClientHeight = 420
  ClientWidth = 640
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Tahoma'
  Font.Style = []
  TextHeight = 16
  object LblPlain: TLabel
    Left = 8
    Top = 8
    Width = 5
    Height = 5
    Caption = 'Follows the form'
  end
  object LblStale: TLabel
    Left = 8
    Top = 30
    Width = 200
    Height = 13
    Alignment = taRightJustify
    Caption = 'Keeps its right edge'
  end
  object LblBold: TLabel
    Left = 8
    Top = 52
    Width = 10
    Height = 10
    Caption = 'Font of its own'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -16
    Font.Name = 'Segoe UI'
    Font.Style = [fsBold, fsItalic]
    ParentFont = False
  end
  object LblPart: TLabel
    Left = 8
    Top = 80
    Width = 10
    Height = 10
    Caption = 'Only the style is written'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object LblSize: TLabel
    Left = 8
    Top = 104
    Width = 10
    Height = 10
    Caption = 'Written with a size'
    Font.Name = 'Arial'
    Font.Size = 12
    ParentFont = False
  end
  object LblNoFont: TLabel
    Left = 8
    Top = 130
    Width = 10
    Height = 10
    Caption = 'ParentFont is off, no font'
    ParentFont = False
  end
  object LblWrap: TLabel
    Left = 8
    Top = 154
    Width = 90
    Height = 13
    Caption = 'A longer text that is broken into lines at this width'
    WordWrap = True
  end
  object LblRaw: TLabel
    Left = 8
    Top = 250
    Width = 10
    Height = 10
    Caption = 'Terms && &conditions'
    ShowAccelChar = False
  end
  object LblFixed: TLabel
    Left = 220
    Top = 8
    Width = 180
    Height = 40
    AutoSize = False
    Caption = 'Right and low'
    Alignment = taRightJustify
    Layout = tlBottom
  end
  object LblMiddle: TLabel
    Left = 220
    Top = 60
    Width = 180
    Height = 60
    Alignment = taCenter
    AutoSize = False
    Caption = 'Two lines in the middle of a box, both centred'
    Layout = tlCenter
    WordWrap = True
  end
  object GrpBox: TGroupBox
    Left = 220
    Top = 130
    Width = 190
    Height = 140
    Caption = 'Group with a font'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -11
    Font.Name = 'MS Sans Serif'
    Font.Style = []
    ParentFont = False
    TabOrder = 0
    object LblInside: TLabel
      Left = 10
      Top = 20
      Width = 3
      Height = 3
      Caption = 'Follows the group'
    end
    object PnlDeep: TPanel
      Left = 10
      Top = 44
      Width = 160
      Height = 80
      TabOrder = 0
      object LblDeep: TLabel
        Left = 6
        Top = 6
        Width = 3
        Height = 3
        Caption = 'Follows through a panel'
      end
      object ChkOne: TCheckBox
        Left = 6
        Top = 28
        Width = 140
        Height = 17
        Caption = 'Box on the left'
        TabOrder = 0
      end
      object ChkTwo: TCheckBox
        Left = 6
        Top = 50
        Width = 140
        Height = 17
        Alignment = taLeftJustify
        Caption = 'Box on the right'
        TabOrder = 1
      end
    end
  end
  object BtnGo: TButton
    Left = 430
    Top = 8
    Width = 120
    Height = 25
    Caption = 'Press here'
    TabOrder = 1
  end
  object RadOne: TRadioButton
    Left = 430
    Top = 44
    Width = 150
    Height = 21
    Caption = 'One of several'
    TabOrder = 2
  end
  object StaAuto: TStaticText
    Left = 430
    Top = 80
    Width = 10
    Height = 10
    Caption = 'Static && sized'
    TabOrder = 3
  end
  object StaFixed: TStaticText
    Left = 430
    Top = 110
    Width = 90
    Height = 60
    AutoSize = False
    Caption = 'Static text that is broken at blanks'
    TabOrder = 4
  end
  object BtnWord: TButton
    Left = 430
    Top = 180
    Width = 90
    Height = 60
    Caption = 'Kundennummernverzeichnis'
    TabOrder = 5
    WordWrap = True
  end
  object ChkWord: TCheckBox
    Left = 530
    Top = 180
    Width = 90
    Height = 60
    Caption = 'Kundennummernverzeichnis'
    TabOrder = 6
    WordWrap = True
  end
  object BtnSome: TButton
    Left = 430
    Top = 250
    Width = 90
    Height = 80
    Caption = 'Das Kundennummernverzeichnis hier'
    TabOrder = 7
    WordWrap = True
  end
end
