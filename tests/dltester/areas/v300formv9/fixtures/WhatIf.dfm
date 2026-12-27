object WhatIf: TLiveForm
  Left = 0
  Top = 0
  Caption = 'What if'
  ClientHeight = 300
  ClientWidth = 400
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  TextHeight = 13
  object LblNear: TLabel
    Left = 8
    Top = 11
    Width = 80
    Height = 13
    Caption = 'Customer number'
  end
  object LblFar: TLabel
    Left = 8
    Top = 41
    Width = 80
    Height = 13
    Caption = 'Customer number'
  end
  object LblUnder: TLabel
    Left = 8
    Top = 71
    Width = 80
    Height = 13
    Caption = 'Customer number'
  end
  object LblOwn: TLabel
    Left = 8
    Top = 101
    Width = 80
    Height = 13
    Caption = 'Customer number'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -11
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
  end
  object LblGoes: TLabel
    Left = 8
    Top = 131
    Width = 80
    Height = 13
    Caption = 'Customer number'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -19
    Font.Name = 'Courier New'
    Font.Style = []
    ParentFont = False
  end
  object Label7: TLabel
    Left = 8
    Top = 161
    Width = 34
    Height = 13
    Caption = 'Label7'
  end
  object EdtNear: TEdit
    Left = 98
    Top = 8
    Width = 121
    Height = 21
    TabOrder = 0
  end
  object EdtFar: TEdit
    Left = 200
    Top = 38
    Width = 121
    Height = 21
    TabOrder = 1
  end
  object EdtOver: TEdit
    Left = 60
    Top = 68
    Width = 121
    Height = 21
    TabOrder = 2
  end
  object EdtOwn: TEdit
    Left = 98
    Top = 98
    Width = 121
    Height = 21
    TabOrder = 3
  end
  object EdtGoes: TEdit
    Left = 130
    Top = 128
    Width = 121
    Height = 21
    TabOrder = 4
  end
end