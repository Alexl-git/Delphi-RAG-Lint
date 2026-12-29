object InputForm: TInputForm
  Left = 100
  Top = 100
  BorderStyle = bsDialog
  Caption = 'Input'
  Position = poScreenCenter
  OnShow = FormShow
  ClientHeight = 300
  ClientWidth = 400
  PixelsPerInch = 96
  TextHeight = 13
  object CountEdit: TEdit
    Left = 10
    Top = 10
    Width = 75
    Height = 21
    TabOrder = 0
  end
  object AmountEdit: TEdit
    Left = 300
    Top = 10
    Width = 75
    Height = 21
    TabOrder = 40
  end
  object DigitsEdit: TEdit
    Left = 10
    Top = 40
    Width = 75
    Height = 21
    NumbersOnly = True
    TabOrder = 1
  end
  object KeysEdit: TEdit
    Left = 10
    Top = 70
    Width = 75
    Height = 21
    TabOrder = 2
    OnKeyPress = KeysEditKeyPress
  end
  object TriedEdit: TEdit
    Left = 10
    Top = 100
    Width = 75
    Height = 21
    TabOrder = 3
  end
  object ShownEdit: TEdit
    Left = 10
    Top = 130
    Width = 75
    Height = 21
    ReadOnly = True
    TabOrder = 4
  end
  object NameList: TListBox
    Left = 100
    Top = 10
    Width = 100
    Height = 100
    TabOrder = 5
    OnClick = NameListClick
  end
  object OtherList: TListBox
    Left = 210
    Top = 10
    Width = 100
    Height = 100
    TabOrder = 6
  end
  object PathLabel: TLabel
    Left = 100
    Top = 150
    Width = 60
    Height = 13
  end
  object PlainLabel: TLabel
    Left = 100
    Top = 170
    Width = 60
    Height = 13
    ShowAccelChar = False
  end
  object DoButton: TButton
    Left = 10
    Top = 200
    Width = 75
    Height = 25
    Caption = 'Do'
    TabOrder = 7
    OnClick = DoButtonClick
  end
  object SafeButton: TButton
    Left = 100
    Top = 200
    Width = 75
    Height = 25
    Caption = 'Safe'
    TabOrder = 8
    OnClick = SafeButtonClick
  end
end
