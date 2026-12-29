object RaizeForm: TRaizeForm
  Left = 0
  Top = 0
  Caption = 'RaizeForm form'
  ClientHeight = 600
  ClientWidth = 640
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  OnCreate = FormCreate
  object OkRzStyleInCode: TRzGroupBox
    Left = 300
    Top = 540
    Width = 90
    Height = 40
    Caption = 'Customer number of the last order'
  end
  object HitRzGroup: TRzGroupBox
    Left = 8
    Top = 8
    Width = 90
    Height = 40
    Caption = 'Customer number of the last order'
  end
  object HitRzRadio: TRzRadioGroup
    Left = 8
    Top = 58
    Width = 90
    Height = 40
    Caption = 'Customer number of the last order'
  end
  object HitRzDBRadio: TRzDBRadioGroup
    Left = 8
    Top = 108
    Width = 90
    Height = 40
    Caption = 'Customer number of the last order'
  end
  object HitRzStandard: TRzGroupBox
    Left = 8
    Top = 158
    Width = 164
    Height = 40
    Caption = 'Customer number of the last order'
    GroupStyle = gsStandard
  end
  object HitRzFlat: TRzGroupBox
    Left = 8
    Top = 208
    Width = 164
    Height = 40
    Caption = 'Customer number of the last order'
  end
  object HitRzBanner: TRzGroupBox
    Left = 8
    Top = 258
    Width = 164
    Height = 40
    Caption = 'Customer number of the last order'
    GroupStyle = gsBanner
  end
  object HitRzCentre: TRzGroupBox
    Left = 8
    Top = 308
    Width = 164
    Height = 40
    Caption = 'Customer number of the last order'
    Alignment = taCenter
  end
  object HitRzTopLine: TRzGroupBox
    Left = 8
    Top = 358
    Width = 90
    Height = 40
    Caption = 'Customer number of the last order'
    GroupStyle = gsTopLine
  end
  object HitRzUnderline: TRzGroupBox
    Left = 8
    Top = 408
    Width = 90
    Height = 40
    Caption = 'Customer number of the last order'
    GroupStyle = gsUnderline
  end
  object OkRzTopLine: TRzGroupBox
    Left = 8
    Top = 458
    Width = 164
    Height = 40
    Caption = 'Customer number of the last order'
    GroupStyle = gsTopLine
  end
  object OkRzUnderline: TRzGroupBox
    Left = 8
    Top = 508
    Width = 164
    Height = 40
    Caption = 'Customer number of the last order'
    GroupStyle = gsUnderline
  end
  object OkRzGroup: TRzGroupBox
    Left = 278
    Top = 8
    Width = 250
    Height = 40
    Caption = 'Customer number of the last order'
  end
  object OkRzRadio: TRzRadioGroup
    Left = 278
    Top = 58
    Width = 250
    Height = 40
    Caption = 'Customer number of the last order'
  end
  object OkRzCustom: TRzGroupBox
    Left = 278
    Top = 108
    Width = 90
    Height = 40
    Caption = 'Customer number of the last order'
    GroupStyle = gsCustom
  end
  object OkRzCheck: TRzGroupBox
    Left = 278
    Top = 158
    Width = 90
    Height = 40
    Caption = 'Customer number of the last order'
    ShowCheckBox = True
  end
  object OkRzCaptionFont: TRzGroupBox
    Left = 278
    Top = 208
    Width = 90
    Height = 40
    Caption = 'Customer number of the last order'
    CaptionFont.Height = -8
  end
  object OkRzCentreBanner: TRzGroupBox
    Left = 278
    Top = 258
    Width = 90
    Height = 40
    Caption = 'Customer number of the last order'
    Alignment = taCenter
    GroupStyle = gsBanner
  end
end
