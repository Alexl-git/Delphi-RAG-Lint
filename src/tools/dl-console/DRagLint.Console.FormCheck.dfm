object DLFormCheckPage: TDLFormCheckPage
  Left = 0
  Top = 0
  Width = 1056
  Height = 480
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  ParentFont = False
  TabOrder = 0
  object splForms: TSplitter
    Left = 310
    Top = 124
    Width = 5
    Height = 356
  end
  object pnlOptions: TPanel
    Left = 0
    Top = 0
    Width = 1056
    Height = 124
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    DesignSize = (
      1056
      124)
    object lblFontFrom: TLabel
      Left = 8
      Top = 6
      Width = 82
      Height = 15
      Caption = '&Font to replace'
      FocusControl = edtFontFrom
    end
    object lblFontTo: TLabel
      Left = 170
      Top = 6
      Width = 49
      Height = 15
      Caption = 'Ne&w font'
      FocusControl = cboFontTo
    end
    object lblSizes: TLabel
      Left = 368
      Top = 6
      Width = 73
      Height = 15
      Caption = 'Si&ze changes'
      FocusControl = edtSizes
    end
    object lblScale: TLabel
      Left = 482
      Top = 6
      Width = 78
      Height = 15
      Caption = 'Screen scalin&g'
      FocusControl = cboScale
    end
    object lblGrowth: TLabel
      Left = 600
      Top = 6
      Width = 66
      Height = 15
      Caption = '&Longer texts'
      FocusControl = cboGrowth
    end
    object edtFontFrom: TEdit
      Left = 8
      Top = 24
      Width = 154
      Height = 23
      Hint = 'The font as the form files name it. Empty: the fonts stay.'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 0
      TextHint = 'Tahoma'
    end
    object cboFontTo: TComboBox
      Left = 170
      Top = 24
      Width = 190
      Height = 23
      DropDownCount = 24
      TabOrder = 1
      TextHint = 'Segoe UI'
    end
    object edtSizes: TEdit
      Left = 368
      Top = 24
      Width = 106
      Height = 23
      Hint = 'A size in points that changes with the font: old=new. Empty: every size stays.'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 2
      TextHint = '8=9'
    end
    object cboScale: TComboBox
      Left = 482
      Top = 24
      Width = 110
      Height = 23
      Style = csDropDownList
      TabOrder = 3
    end
    object cboGrowth: TComboBox
      Left = 600
      Top = 24
      Width = 110
      Height = 23
      Style = csDropDownList
      TabOrder = 4
    end
    object btnFormCheck: TButton
      Left = 8
      Top = 56
      Width = 92
      Height = 27
      Hint = 'Check all forms of the project, with the change filled in above. Nothing is written.'
      Caption = '&Check'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 5
      OnClick = btnFormCheckClick
    end
    object btnFormCancel: TButton
      Left = 106
      Top = 56
      Width = 92
      Height = 27
      Caption = 'C&ancel'
      TabOrder = 6
      OnClick = btnFormCancelClick
    end
    object btnFormPreview: TButton
      Left = 214
      Top = 56
      Width = 130
      Height = 27
      Hint = 'Show how the texts that are cut would get their room, for the form chosen below or for all forms. Nothing is written.'
      Caption = 'Pre&view repair'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 7
      OnClick = btnFormPreviewClick
    end
    object btnFormRepair: TButton
      Left = 350
      Top = 56
      Width = 130
      Height = 27
      Hint = 'Write the repairs of the preview. The files are named and you are asked first.'
      Caption = 'Wri&te repair...'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 8
      OnClick = btnFormRepairClick
    end
    object btnFormBrowser: TButton
      Left = 486
      Top = 56
      Width = 130
      Height = 27
      Caption = 'Open &in browser'
      TabOrder = 9
      OnClick = btnFormBrowserClick
    end
    object pbFormRun: TProgressBar
      Left = 632
      Top = 61
      Width = 416
      Height = 17
      Anchors = [akLeft, akTop, akRight]
      Style = pbstMarquee
      TabOrder = 11
      Visible = False
    end
    object edtFormCommand: TEdit
      Left = 8
      Top = 92
      Width = 1040
      Height = 23
      Anchors = [akLeft, akTop, akRight]
      ReadOnly = True
      TabOrder = 10
    end
  end
  object lvForms: TListView
    Left = 0
    Top = 124
    Width = 310
    Height = 356
    Align = alLeft
    Columns = <
      item
        Caption = 'Form'
        Width = 160
      end
      item
        Caption = 'Findings'
        Width = 70
      end
      item
        Caption = 'New'
        Width = 50
      end>
    HideSelection = False
    ReadOnly = True
    RowSelect = True
    TabOrder = 1
    ViewStyle = vsReport
    OnSelectItem = lvFormsSelectItem
  end
  object pnlShown: TPanel
    Left = 315
    Top = 124
    Width = 741
    Height = 356
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object splFindings: TSplitter
      Left = 0
      Top = 211
      Width = 741
      Height = 5
      Cursor = crVSplit
      Align = alBottom
    end
    object pnlPicture: TPanel
      Left = 0
      Top = 0
      Width = 741
      Height = 211
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 0
    end
    object lvFormFindings: TListView
      Left = 0
      Top = 216
      Width = 741
      Height = 140
      Align = alBottom
      Columns = <
        item
          Caption = 'No'
          Width = 40
        end
        item
          Caption = 'Change'
          Width = 60
        end
        item
          Caption = 'Control'
          Width = 130
        end
        item
          Caption = 'Finding'
          Width = 420
        end
        item
          Caption = 'Rule'
          Width = 140
        end>
      HideSelection = False
      ReadOnly = True
      RowSelect = True
      TabOrder = 1
      ViewStyle = vsReport
      OnDblClick = lvFormFindingsDblClick
    end
  end
  object tmrFormRun: TTimer
    Enabled = False
    Interval = 100
    OnTimer = tmrFormRunTimer
    Left = 400
    Top = 180
  end
end
