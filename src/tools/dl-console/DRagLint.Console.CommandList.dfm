object DLCommandList: TDLCommandList
  Left = 0
  Top = 0
  Width = 340
  Height = 566
  Align = alLeft
  TabOrder = 0
  object pnlCommands: TPanel
    Left = 0
    Top = 0
    Width = 340
    Height = 566
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 0
    DesignSize = (
      340
      566)
    object lblFilter: TLabel
      Left = 8
      Top = 7
      Width = 29
      Height = 15
      Caption = '&Find'
      FocusControl = edtFilter
    end
    object edtFilter: TEdit
      Left = 76
      Top = 4
      Width = 260
      Height = 23
      Anchors = [akLeft, akTop, akRight]
      TabOrder = 0
      TextHint = 'a verb, a flag or a word of the help'
      OnChange = edtFilterChange
    end
    object trvCommands: TTreeView
      Left = 8
      Top = 33
      Width = 328
      Height = 529
      Anchors = [akLeft, akTop, akRight, akBottom]
      HideSelection = False
      Indent = 19
      ReadOnly = True
      TabOrder = 1
      OnChange = trvCommandsChange
    end
  end
end
