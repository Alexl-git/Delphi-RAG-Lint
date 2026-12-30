object TableForm: TTableForm
  Left = 0
  Top = 0
  Caption = 'TableForm'
  ClientHeight = 700
  ClientWidth = 640
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object Docked: TPanel
    Left = 8
    Top = 8
    Width = 400
    Height = 160
    BevelOuter = bvNone
    object RowA: TPanel
      Left = 3
      Top = 3
      Width = 394
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      AlignWithMargins = True
      object ActA: TcxLabel
        Left = 314
        Top = 0
        Width = 80
        Height = 30
        AutoSize = False
        Caption = 'Run'
        Properties.Alignment.Horz = taCenter
        Properties.Alignment.Vert = taVCenter
        Align = alRight
        AnchorX = 354
        AnchorY = 15
      end
      object NameA: TcxLabel
        Left = 0
        Top = 0
        Width = 60
        Height = 30
        AutoSize = False
        Caption = 'Stop'
        Properties.Alignment.Horz = taRightJustify
        Properties.Alignment.Vert = taVCenter
        Align = alLeft
        AnchorX = 60
        AnchorY = 15
      end
      object TextA: TcxLabel
        Left = 60
        Top = 0
        Width = 254
        Height = 30
        AutoSize = False
        Caption = 'one'
        Properties.Alignment.Vert = taVCenter
        Align = alClient
        AnchorY = 15
      end
    end
    object RowB: TPanel
      Left = 3
      Top = 39
      Width = 394
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      AlignWithMargins = True
      object ActB: TcxLabel
        Left = 314
        Top = 0
        Width = 80
        Height = 30
        AutoSize = False
        Caption = 'Run'
        Properties.Alignment.Horz = taCenter
        Properties.Alignment.Vert = taVCenter
        Align = alRight
        AnchorX = 354
        AnchorY = 15
      end
      object HitB: TcxLabel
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
      object TextB: TcxLabel
        Left = 60
        Top = 0
        Width = 254
        Height = 30
        AutoSize = False
        Caption = 'two'
        Properties.Alignment.Vert = taVCenter
        Align = alClient
        AnchorY = 15
      end
    end
    object RowC: TPanel
      Left = 3
      Top = 75
      Width = 394
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      AlignWithMargins = True
      object ActC: TcxLabel
        Left = 314
        Top = 0
        Width = 80
        Height = 30
        AutoSize = False
        Caption = 'Run'
        Properties.Alignment.Horz = taCenter
        Properties.Alignment.Vert = taVCenter
        Align = alRight
        AnchorX = 354
        AnchorY = 15
      end
      object NameC: TcxLabel
        Left = 0
        Top = 0
        Width = 60
        Height = 30
        AutoSize = False
        Caption = 'Go'
        Properties.Alignment.Horz = taRightJustify
        Properties.Alignment.Vert = taVCenter
        Align = alLeft
        AnchorX = 60
        AnchorY = 15
      end
      object TextC: TcxLabel
        Left = 60
        Top = 0
        Width = 254
        Height = 30
        AutoSize = False
        Caption = 'three'
        Properties.Alignment.Vert = taVCenter
        Align = alClient
        AnchorY = 15
      end
    end
    object RowD: TPanel
      Left = 3
      Top = 111
      Width = 394
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      AlignWithMargins = True
      object ActD: TcxLabel
        Left = 314
        Top = 0
        Width = 80
        Height = 30
        AutoSize = False
        Caption = 'Run'
        Properties.Alignment.Horz = taCenter
        Properties.Alignment.Vert = taVCenter
        Align = alRight
        AnchorX = 354
        AnchorY = 15
      end
      object NameD: TcxLabel
        Left = 0
        Top = 0
        Width = 60
        Height = 30
        AutoSize = False
        Caption = 'Wait'
        Properties.Alignment.Horz = taRightJustify
        Properties.Alignment.Vert = taVCenter
        Align = alLeft
        AnchorX = 60
        AnchorY = 15
      end
      object TextD: TcxLabel
        Left = 60
        Top = 0
        Width = 254
        Height = 30
        AutoSize = False
        Caption = 'four'
        Properties.Alignment.Vert = taVCenter
        Align = alClient
        AnchorY = 15
      end
    end
  end
  object Loose: TPanel
    Left = 8
    Top = 180
    Width = 420
    Height = 100
    BevelOuter = bvNone
    object FreeA: TPanel
      Left = 8
      Top = 4
      Width = 400
      Height = 28
      BevelOuter = bvNone
      object LabA: TcxLabel
        Left = 4
        Top = 4
        Width = 60
        Height = 17
        AutoSize = False
        Caption = 'Name'
        Properties.Alignment.Horz = taRightJustify
        AnchorX = 64
      end
      object EdA: TEdit
        Left = 68
        Top = 2
        Width = 100
        Height = 21
      end
      object FeA: TEdit
        Left = 180
        Top = 2
        Width = 100
        Height = 21
      end
    end
    object FreeB: TPanel
      Left = 8
      Top = 34
      Width = 400
      Height = 28
      BevelOuter = bvNone
      object HitLoose: TcxLabel
        Left = 4
        Top = 4
        Width = 60
        Height = 17
        AutoSize = False
        Caption = 'Customer number of the last order'
        Properties.Alignment.Horz = taRightJustify
        AnchorX = 64
      end
      object EdB: TEdit
        Left = 68
        Top = 2
        Width = 100
        Height = 21
      end
      object FeB: TEdit
        Left = 180
        Top = 2
        Width = 100
        Height = 21
      end
    end
    object FreeC: TPanel
      Left = 8
      Top = 64
      Width = 400
      Height = 28
      BevelOuter = bvNone
      object LabC: TcxLabel
        Left = 4
        Top = 4
        Width = 60
        Height = 17
        AutoSize = False
        Caption = 'Name'
        Properties.Alignment.Horz = taRightJustify
        AnchorX = 64
      end
      object EdC: TEdit
        Left = 68
        Top = 2
        Width = 100
        Height = 21
      end
      object FeC: TEdit
        Left = 180
        Top = 2
        Width = 100
        Height = 21
      end
    end
  end
  object Odd: TPanel
    Left = 8
    Top = 290
    Width = 400
    Height = 100
    BevelOuter = bvNone
    object RowOA: TPanel
      Left = 3
      Top = 3
      Width = 394
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      AlignWithMargins = True
      object ActOA: TcxLabel
        Left = 314
        Top = 0
        Width = 80
        Height = 30
        AutoSize = False
        Caption = 'Run'
        Properties.Alignment.Horz = taCenter
        Properties.Alignment.Vert = taVCenter
        Align = alRight
        AnchorX = 354
        AnchorY = 15
      end
      object NameOA: TcxLabel
        Left = 0
        Top = 0
        Width = 60
        Height = 30
        AutoSize = False
        Caption = 'Stop'
        Properties.Alignment.Horz = taRightJustify
        Properties.Alignment.Vert = taVCenter
        Align = alLeft
        AnchorX = 60
        AnchorY = 15
      end
      object TextOA: TcxLabel
        Left = 60
        Top = 0
        Width = 254
        Height = 30
        AutoSize = False
        Caption = 'one'
        Properties.Alignment.Vert = taVCenter
        Align = alClient
        AnchorY = 15
      end
    end
    object RowOB: TPanel
      Left = 3
      Top = 39
      Width = 394
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      AlignWithMargins = True
      object ActOB: TcxLabel
        Left = 314
        Top = 0
        Width = 80
        Height = 30
        AutoSize = False
        Caption = 'Run'
        Properties.Alignment.Horz = taCenter
        Properties.Alignment.Vert = taVCenter
        Align = alRight
        AnchorX = 354
        AnchorY = 15
      end
      object HitOB: TcxLabel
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
      object TextOB: TcxLabel
        Left = 60
        Top = 0
        Width = 254
        Height = 30
        AutoSize = False
        Caption = 'two'
        Properties.Alignment.Vert = taVCenter
        Align = alClient
        AnchorY = 15
      end
    end
    object RowSpan: TPanel
      Left = 3
      Top = 75
      Width = 394
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      AlignWithMargins = True
      object Heading: TLabel
        Left = 20
        Top = 4
        Width = 200
        Height = 17
        AutoSize = False
        Caption = 'Heading'
      end
    end
  end
  object Tight: TPanel
    Left = 8
    Top = 400
    Width = 400
    Height = 80
    BevelOuter = bvNone
    object RowTA: TPanel
      Left = 3
      Top = 3
      Width = 394
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      AlignWithMargins = True
      object ActTA: TcxLabel
        Left = 314
        Top = 0
        Width = 80
        Height = 30
        AutoSize = False
        Caption = 'Run'
        Properties.Alignment.Horz = taCenter
        Properties.Alignment.Vert = taVCenter
        Align = alRight
        AnchorX = 354
        AnchorY = 15
      end
      object NameTA: TcxLabel
        Left = 0
        Top = 0
        Width = 60
        Height = 30
        AutoSize = False
        Caption = 'Stop'
        Properties.Alignment.Horz = taRightJustify
        Properties.Alignment.Vert = taVCenter
        Align = alLeft
        AnchorX = 60
        AnchorY = 15
      end
      object TextTA: TcxLabel
        Left = 60
        Top = 0
        Width = 254
        Height = 30
        AutoSize = False
        Caption = 'A text that takes nearly all of the room here'
        Properties.Alignment.Vert = taVCenter
        Align = alClient
        AnchorY = 15
      end
    end
    object RowTB: TPanel
      Left = 3
      Top = 39
      Width = 394
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      AlignWithMargins = True
      object ActTB: TcxLabel
        Left = 314
        Top = 0
        Width = 80
        Height = 30
        AutoSize = False
        Caption = 'Run'
        Properties.Alignment.Horz = taCenter
        Properties.Alignment.Vert = taVCenter
        Align = alRight
        AnchorX = 354
        AnchorY = 15
      end
      object HitTB: TcxLabel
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
      object TextTB: TcxLabel
        Left = 60
        Top = 0
        Width = 254
        Height = 30
        AutoSize = False
        Caption = 'two'
        Properties.Alignment.Vert = taVCenter
        Align = alClient
        AnchorY = 15
      end
    end
  end
  object Wrapped: TPanel
    Left = 8
    Top = 490
    Width = 400
    Height = 100
    BevelOuter = bvNone
    object WRow0: TPanel
      Left = 0
      Top = 0
      Width = 400
      Height = 32
      BevelOuter = bvNone
      Align = alTop
      object WCell0: TcxLabel
        Left = 320
        Top = 0
        Width = 80
        Height = 32
        AutoSize = False
        Caption = 'Run'
        Properties.Alignment.Horz = taCenter
        Properties.Alignment.Vert = taVCenter
        Align = alRight
        Properties.WordWrap = True
        AnchorX = 360
        AnchorY = 16
      end
      object WText0: TcxLabel
        Left = 0
        Top = 0
        Width = 320
        Height = 32
        AutoSize = False
        Caption = 'one'
        Properties.Alignment.Vert = taVCenter
        Align = alClient
        AnchorY = 16
      end
    end
    object WRow1: TPanel
      Left = 0
      Top = 32
      Width = 400
      Height = 32
      BevelOuter = bvNone
      Align = alTop
      object HitNarrow: TcxLabel
        Left = 320
        Top = 0
        Width = 80
        Height = 32
        AutoSize = False
        Caption = 'Customer number and place'
        Properties.Alignment.Horz = taCenter
        Properties.Alignment.Vert = taVCenter
        Align = alRight
        Properties.WordWrap = True
        AnchorX = 360
        AnchorY = 16
      end
      object WText1: TcxLabel
        Left = 0
        Top = 0
        Width = 320
        Height = 32
        AutoSize = False
        Caption = 'one'
        Properties.Alignment.Vert = taVCenter
        Align = alClient
        AnchorY = 16
      end
    end
    object WRow2: TPanel
      Left = 0
      Top = 64
      Width = 400
      Height = 32
      BevelOuter = bvNone
      Align = alTop
      object WCell2: TcxLabel
        Left = 320
        Top = 0
        Width = 80
        Height = 32
        AutoSize = False
        Caption = 'Run'
        Properties.Alignment.Horz = taCenter
        Properties.Alignment.Vert = taVCenter
        Align = alRight
        Properties.WordWrap = True
        AnchorX = 360
        AnchorY = 16
      end
      object WText2: TcxLabel
        Left = 0
        Top = 0
        Width = 320
        Height = 32
        AutoSize = False
        Caption = 'one'
        Properties.Alignment.Vert = taVCenter
        Align = alClient
        AnchorY = 16
      end
    end
  end
end
