object Radios: TRadios
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HitEight: TRadioGroup
    Left = 8
    Top = 8
    Width = 100
    Height = 200
    Items.Strings = (
      'Choice 1'
      'Choice 2'
      'Choice 3'
      'Choice 4'
      'Choice 5'
      'Choice 6'
      'Choice 7'
      'Choice 8')
  end
  object OkSeven: TRadioGroup
    Left = 120
    Top = 8
    Width = 100
    Height = 200
    Items.Strings = (
      'Choice 1'
      'Choice 2'
      'Choice 3'
      'Choice 4'
      'Choice 5'
      'Choice 6'
      'Choice 7')
  end
  object OkFilled: TRadioGroup
    Left = 232
    Top = 8
    Width = 100
    Height = 200
    Items.Strings = (
      'Choice 1'
      'Choice 2'
      'Choice 3'
      'Choice 4'
      'Choice 5'
      'Choice 6'
      'Choice 7'
      'Choice 8')
  end
  object Alone: TGroupBox
    Left = 344
    Top = 8
    Width = 140
    Height = 60
    object HitOnly: TRadioButton
      Left = 8
      Top = 20
      Width = 100
      Height = 17
      Caption = 'Print'
    end
  end
  object Pair: TGroupBox
    Left = 344
    Top = 80
    Width = 140
    Height = 80
    object OkFirst: TRadioButton
      Left = 8
      Top = 20
      Width = 100
      Height = 17
      Caption = 'Screen'
    end
    object OkSecond: TRadioButton
      Left = 8
      Top = 44
      Width = 100
      Height = 17
      Caption = 'Printer'
    end
  end
end
