object AnchorForm: TAnchorForm
  Left = 0
  Top = 0
  Caption = 'AnchorForm'
  ClientHeight = 560
  ClientWidth = 640
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object P1: TPanel
    Left = 8
    Top = 8
    Width = 600
    Height = 30
    BevelOuter = bvNone
    object HitRight: TcxLabel
      Left = 300
      Top = 6
      Width = 60
      Height = 17
      AutoSize = False
      Caption = 'Customer number of the last order'
      Properties.Alignment.Horz = taRightJustify
      AnchorX = 360
    end
  end
  object P2: TPanel
    Left = 10
    Top = 40
    Width = 590
    Height = 30
    BevelOuter = bvNone
    object HitCentre: TcxLabel
      Left = 300
      Top = 6
      Width = 60
      Height = 17
      AutoSize = False
      Caption = 'Customer number of the last order'
      Properties.Alignment.Horz = taCenter
      Properties.Alignment.Vert = taVCenter
      AnchorX = 330
      AnchorY = 15
    end
  end
  object P3: TPanel
    Left = 12
    Top = 72
    Width = 580
    Height = 30
    BevelOuter = bvNone
    object HitPush: TLabel
      Left = 8
      Top = 6
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
    object LiveRight: TcxLabel
      Left = 72
      Top = 6
      Width = 30
      Height = 17
      Caption = 'Sum'
      Properties.Alignment.Horz = taRightJustify
      AnchorX = 102
    end
    object LiveCentre: TcxLabel
      Left = 140
      Top = 6
      Width = 31
      Height = 17
      Caption = 'Mean'
      Properties.Alignment.Horz = taCenter
      AnchorX = 156
    end
    object StoredMid: TcxLabel
      Left = 200
      Top = 6
      Width = 61
      Height = 17
      AutoSize = False
      Caption = 'Max'
      Properties.Alignment.Horz = taCenter
      AnchorX = 231
    end
    object EdPush: TEdit
      Left = 280
      Top = 4
      Width = 60
      Height = 21
    end
  end
  object P4: TPanel
    Left = 8
    Top = 104
    Width = 400
    Height = 30
    BevelOuter = bvNone
    object HitDock: TcxLabel
      Left = 0
      Top = 0
      Width = 60
      Height = 30
      AutoSize = False
      Caption = 'Customer number of the last order'
      Properties.Alignment.Horz = taRightJustify
      Properties.Alignment.Vert = taVCenter
      Align = alLeft
      AnchorX = 60
      AnchorY = 15
    end
    object EdDock: TEdit
      Left = 340
      Top = 0
      Width = 60
      Height = 30
      Align = alRight
    end
  end
  object P5: TPanel
    Left = 554
    Top = 136
    Width = 82
    Height = 60
    BevelOuter = bvNone
    object HitDown: TcxLabel
      Left = 8
      Top = 4
      Width = 70
      Height = 17
      AutoSize = False
      Caption = 'Customer number'
      Properties.Alignment.Vert = taVCenter
      Properties.WordWrap = True
      AnchorY = 13
    end
  end
  object P6: TPanel
    Left = 18
    Top = 200
    Width = 560
    Height = 30
    BevelOuter = bvNone
    object HitOld: TcxLabel
      Left = 8
      Top = 6
      Width = 60
      Height = 17
      AutoSize = False
      Caption = 'Customer number of the last order'
      AnchorX = 68
    end
    object EdOld: TEdit
      Left = 300
      Top = 4
      Width = 60
      Height = 21
    end
  end
  object P7: TPanel
    Left = 20
    Top = 232
    Width = 550
    Height = 30
    BevelOuter = bvNone
    object HitWrap: TLabel
      Left = 8
      Top = 6
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
    object WrapAuto: TcxLabel
      Left = 72
      Top = 6
      Width = 60
      Height = 17
      Caption = 'Sum'
      Properties.Alignment.Horz = taRightJustify
      Properties.WordWrap = True
      AnchorX = 132
    end
  end
  object P8: TPanel
    Left = 22
    Top = 264
    Width = 540
    Height = 30
    BevelOuter = bvNone
    object HitRepo: TLabel
      Left = 8
      Top = 6
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
    object Repo: TcxLabel
      Left = 72
      Top = 6
      Width = 60
      Height = 17
      AutoSize = False
      Caption = 'Sum'
      Properties.Alignment.Horz = taRightJustify
      RepositoryItem = LabelItem
      AnchorX = 132
    end
  end
  object P9: TPanel
    Left = 8
    Top = 296
    Width = 240
    Height = 30
    BevelOuter = bvNone
    object HitFull: TcxLabel
      Left = 0
      Top = 0
      Width = 60
      Height = 30
      AutoSize = False
      Caption = 'Customer number of the last order'
      Properties.Alignment.Horz = taRightJustify
      Align = alLeft
      AnchorX = 60
    end
    object EdFull: TEdit
      Left = 60
      Top = 0
      Width = 180
      Height = 30
      Align = alClient
    end
  end
end
