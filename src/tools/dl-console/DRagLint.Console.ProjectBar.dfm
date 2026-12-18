object DLProjectBar: TDLProjectBar
  Left = 0
  Top = 0
  Width = 1064
  Height = 122
  Align = alTop
  TabOrder = 0
  object pnlProject: TPanel
    Left = 0
    Top = 0
    Width = 1064
    Height = 122
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 0
    DesignSize = (
      1064
      122)
    object lblProject: TLabel
      Left = 8
      Top = 11
      Width = 37
      Height = 15
      Caption = '&Project'
      FocusControl = edtProject
    end
    object lblDb: TLabel
      Left = 8
      Top = 40
      Width = 48
      Height = 15
      Caption = '&Database'
      FocusControl = edtDb
    end
    object lblRecent: TLabel
      Left = 8
      Top = 69
      Width = 39
      Height = 15
      Caption = 'Rece&nt'
      FocusControl = cboRecent
    end
    object edtProject: TEdit
      Left = 76
      Top = 8
      Width = 800
      Height = 23
      Anchors = [akLeft, akTop, akRight]
      TabOrder = 0
      TextHint = 'a .dproj, .dpr or .dpk file'
      OnEnter = EditEnter
      OnExit = EditExit
    end
    object btnProject: TButton
      Left = 882
      Top = 7
      Width = 84
      Height = 25
      Anchors = [akTop, akRight]
      Caption = '&Browse...'
      TabOrder = 1
      OnClick = btnProjectClick
    end
    object btnOpen: TButton
      Left = 972
      Top = 7
      Width = 84
      Height = 25
      Anchors = [akTop, akRight]
      Caption = '&Open'
      TabOrder = 2
      OnClick = btnOpenClick
    end
    object edtDb: TEdit
      Left = 76
      Top = 37
      Width = 800
      Height = 23
      Anchors = [akLeft, akTop, akRight]
      TabOrder = 3
      TextHint = 'filled when a project is opened; or pick an index .sqlite file'
      OnChange = edtDbChange
    end
    object btnDb: TButton
      Left = 882
      Top = 36
      Width = 84
      Height = 25
      Anchors = [akTop, akRight]
      Caption = 'B&rowse...'
      TabOrder = 4
      OnClick = btnDbClick
    end
    object cboRecent: TComboBox
      Left = 76
      Top = 66
      Width = 800
      Height = 23
      Style = csDropDownList
      Anchors = [akLeft, akTop, akRight]
      TabOrder = 7
      OnChange = cboRecentChange
    end
    object btnEngine: TButton
      Left = 972
      Top = 36
      Width = 84
      Height = 25
      Hint = 'Look for drag-lint.exe again and re-read its command list'
      Anchors = [akTop, akRight]
      Caption = 'R&eload engine'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 5
      OnClick = btnEngineClick
    end
    object lblEngine: TStaticText
      Left = 76
      Top = 98
      Width = 980
      Height = 19
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      ShowAccelChar = False
      TabOrder = 6
    end
  end
end
