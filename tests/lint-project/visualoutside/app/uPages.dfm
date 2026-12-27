object Pages: TPages
  BorderStyle = bsDialog
  ClientHeight = 300
  ClientWidth = 400
  Font.Height = -11
  Font.Name = 'Tahoma'
  object Frame: TPanel
    Left = 220
    Top = 0
    Width = 100
    Height = 16
    object OkCropped: TEdit
      Left = -2
      Top = -2
      Width = 104
      Height = 21
    end
  end
  object TiedAlike: TPanel
    Left = 220
    Top = 20
    Width = 100
    Height = 50
    DesignSize = (
      100
      50)
    object HitTiedAlike: TButton
      Left = 80
      Top = 8
      Width = 75
      Height = 25
      Anchors = [akTop, akRight]
    end
  end
  object Icons: TPanel
    Left = 220
    Top = 80
    Width = 100
    Height = 40
    object OkPicture: TIcon
      Left = 88
      Top = 0
      Width = 16
      Height = 16
    end
    object HitOneEdge: TEdit
      Left = -1
      Top = 18
      Width = 105
      Height = 21
    end
    object HitPicture: TIcon
      Left = 104
      Top = 0
      Width = 16
      Height = 16
    end
    object OkLargerHere: TLabel
      Left = 2
      Top = 20
      Width = 90
      Height = 13
      Caption = 'Customer number of the last order'
    end
  end
  object RolledUp: TPanel
    Left = 0
    Top = 200
    Width = 200
    Height = 22
    Collapsed = True
    object OkRolledUp: TButton
      Left = 8
      Top = 40
      Width = 75
      Height = 25
    end
  end
  object Tabs: TPageControl
    Left = 0
    Top = 0
    Width = 208
    Height = 128
    ActivePage = Plain
    object Plain: TTabSheet
      object OkInDoubt: TButton
        Left = 130
        Top = 8
        Width = 75
        Height = 25
      end
      object HitPageLow: TButton
        Left = 8
        Top = 90
        Width = 75
        Height = 25
      end
      object HitNotWholly: TButton
        Left = 100
        Top = 104
        Width = 75
        Height = 25
      end
    end
    object Filled: TTabSheet
      object Back: TPanel
        Left = 0
        Top = 0
        Width = 200
        Height = 120
        Align = alClient
      end
      object OkFilled: TButton
        Left = 8
        Top = 95
        Width = 75
        Height = 25
      end
    end
  end
end
