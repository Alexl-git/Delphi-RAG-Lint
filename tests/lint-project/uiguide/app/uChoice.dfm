object Choice: TChoice
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  OnCreate = FormCreate
  object HitGroup: TRadioGroup
    Left = 8
    Top = 8
    Width = 100
    Height = 60
    Caption = 'Size'
    Items.Strings = (
      'One'
      'Two')
  end
  object OkGroup: TRadioGroup
    Left = 120
    Top = 8
    Width = 100
    Height = 60
    Caption = 'Paper'
    ItemIndex = 0
    Items.Strings = (
      'One'
      'Two')
  end
  object OkCode: TRadioGroup
    Left = 230
    Top = 8
    Width = 100
    Height = 60
    Caption = 'Printer'
    Items.Strings = (
      'One'
      'Two')
  end
  object Box: TGroupBox
    Left = 8
    Top = 100
    Width = 200
    Height = 60
    Caption = 'Order'
    object HitUp: TRadioButton
      Left = 8
      Top = 20
      Width = 60
      Height = 17
      Caption = 'Up'
    end
    object OkDown: TRadioButton
      Left = 80
      Top = 20
      Width = 60
      Height = 17
      Caption = 'Down'
    end
  end
  object Box2: TGroupBox
    Left = 220
    Top = 100
    Width = 200
    Height = 60
    Caption = 'Sort'
    object OkUp: TRadioButton
      Left = 8
      Top = 20
      Width = 60
      Height = 17
      Caption = 'Up'
      Checked = True
    end
    object OkDown2: TRadioButton
      Left = 80
      Top = 20
      Width = 60
      Height = 17
      Caption = 'Down'
    end
  end
end
