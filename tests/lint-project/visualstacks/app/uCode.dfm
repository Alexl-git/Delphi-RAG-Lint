object CodeForm: TCodeForm
  Left = 0
  Top = 0
  ClientHeight = 300
  ClientWidth = 400
  object Bar: TPanel
    Left = 0
    Top = 270
    Width = 400
    Height = 30
    Align = alBottom
    BevelOuter = bvNone
    object Due: TPanel
      Left = 270
      Top = 0
      Width = 130
      Height = 30
      Align = alRight
      BevelOuter = bvNone
      Caption = 'Due'
      object HitDue: TPanel
        Left = 43
        Top = 55
        Width = 80
        Height = 44
        Caption = 'Left over'
      end
    end
  end
  object Mystery: TMystery
    Left = 0
    Top = 0
    Width = 400
    Height = 100
    Align = alTop
    object Inner: TPanel
      Left = 0
      Top = 0
      Width = 300
      Height = 100
      Align = alClient
      BevelOuter = bvNone
      object HitText: TEdit
        Left = 200
        Top = 8
        Width = 125
        Height = 21
        Text = 'Text'
      end
    end
    object NotMystery: TEdit
      Left = 350
      Top = 8
      Width = 90
      Height = 21
      Text = 'Text'
    end
  end
  object Sized: TPanel
    Left = 0
    Top = 110
    Width = 100
    Height = 40
    BevelOuter = bvNone
    object NotSized: TEdit
      Left = 8
      Top = 8
      Width = 120
      Height = 21
    end
  end
  object Moved: TPanel
    Left = 110
    Top = 110
    Width = 100
    Height = 40
    BevelOuter = bvNone
    object NotMoved: TEdit
      Left = 8
      Top = 8
      Width = 120
      Height = 21
    end
  end
  object Hidden: TPanel
    Left = 220
    Top = 110
    Width = 100
    Height = 40
    BevelOuter = bvNone
    Visible = False
    object NotHidden: TEdit
      Left = 8
      Top = 8
      Width = 120
      Height = 21
    end
  end
  object Kind: TPanel
    Left = 0
    Top = 210
    Width = 100
    Height = 40
    BevelOuter = bvNone
    BevelKind = bkFlat
    object HitKind: TEdit
      Left = 8
      Top = 4
      Width = 120
      Height = 21
    end
  end
  object Panes: TRzSplitter
    Left = 230
    Top = 160
    Width = 160
    Height = 100
    Anchors = [akLeft, akTop, akRight, akBottom]
    Orientation = orVertical
    object Lower: TPanel
      Left = 0
      Top = 0
      Width = 160
      Height = 40
      Align = alClient
      BevelOuter = bvNone
      object HitPane: TEdit
        Left = 8
        Top = 4
        Width = 170
        Height = 21
      end
      object NotPane: TEdit
        Left = 8
        Top = 30
        Width = 60
        Height = 21
      end
    end
  end
  object Fits: TPanel
    Left = 0
    Top = 160
    Width = 100
    Height = 40
    BevelOuter = bvNone
    object OkFits: TEdit
      Left = 8
      Top = 8
      Width = 92
      Height = 21
    end
  end
  object Roll: TScrollBox
    Left = 110
    Top = 160
    Width = 100
    Height = 40
    object OkRoll: TEdit
      Left = 8
      Top = 8
      Width = 120
      Height = 21
    end
  end
end
