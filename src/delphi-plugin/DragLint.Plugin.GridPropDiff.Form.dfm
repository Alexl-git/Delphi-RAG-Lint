object GridPropDiffForm: TGridPropDiffForm
  Left = 0
  Top = 0
  Caption = 'Write to Grid'
  ClientHeight = 480
  ClientWidth = 900
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  TextHeight = 15
  object Pages: TPageControl
    Left = 0
    Top = 0
    Width = 900
    Height = 440
    ActivePage = TabAll
    Align = alClient
    TabOrder = 0
    object TabAll: TTabSheet
      Caption = 'All changes'
      object ListAll: TListView
        Left = 0
        Top = 0
        Width = 892
        Height = 410
        Align = alClient
        Checkboxes = True
        Columns = <
          item
            Caption = 'Tick'
            Width = 40
          end
          item
            Caption = 'Id'
            Width = 36
          end
          item
            Caption = 'Column'
            Width = 140
          end
          item
            Caption = 'Property'
            Width = 150
          end
          item
            Caption = 'Current'
            Width = 120
          end
          item
            Caption = 'Repository'
            Width = 120
          end
          item
            Caption = 'Source'
            Width = 210
          end
          item
            Caption = 'Op'
            Width = 56
          end
          item
            Caption = 'Note'
            Width = 320
          end>
        ReadOnly = True
        RowSelect = True
        ShowHint = True
        TabOrder = 0
        ViewStyle = vsReport
      end
    end
    object TabColumns: TTabSheet
      Caption = 'By column'
      ImageIndex = 1
      object ColumnPages: TPageControl
        Left = 0
        Top = 0
        Width = 892
        Height = 410
        Align = alClient
        TabOrder = 0
      end
    end
    object TabText: TTabSheet
      Caption = 'DFM text'
      ImageIndex = 2
      OnResize = TabTextResize
      object TextTop: TPanel
        Left = 0
        Top = 0
        Width = 892
        Height = 32
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object ObjectPick: TComboBox
          Left = 4
          Top = 4
          Width = 400
          Height = 23
          Style = csDropDownList
          TabOrder = 0
          OnChange = ObjectPickChange
        end
      end
      object BeforeMemo: TMemo
        Left = 0
        Top = 32
        Width = 443
        Height = 378
        Align = alLeft
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Consolas'
        Font.Style = []
        ParentFont = False
        ReadOnly = True
        ScrollBars = ssBoth
        TabOrder = 1
        WordWrap = False
      end
      object TextSplitter: TSplitter
        Left = 443
        Top = 32
        Width = 6
        Height = 378
      end
      object AfterMemo: TMemo
        Left = 449
        Top = 32
        Width = 443
        Height = 378
        Align = alClient
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Consolas'
        Font.Style = []
        ParentFont = False
        ReadOnly = True
        ScrollBars = ssBoth
        TabOrder = 2
        WordWrap = False
      end
    end
  end
  object ButtonPanel: TPanel
    Left = 0
    Top = 440
    Width = 900
    Height = 40
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 1
    object TickAllButton: TButton
      Left = 8
      Top = 8
      Width = 90
      Height = 25
      Caption = 'Tick all'
      TabOrder = 0
      OnClick = TickAllButtonClick
    end
    object UntickAllButton: TButton
      Left = 104
      Top = 8
      Width = 90
      Height = 25
      Caption = 'Untick all'
      TabOrder = 1
      OnClick = UntickAllButtonClick
    end
    object WriteButton: TButton
      Left = 704
      Top = 8
      Width = 90
      Height = 25
      Caption = 'Write 0'
      Default = True
      Enabled = False
      ModalResult = 1
      TabOrder = 2
    end
    object CancelButton: TButton
      Left = 800
      Top = 8
      Width = 90
      Height = 25
      Caption = 'Cancel'
      Cancel = True
      ModalResult = 2
      TabOrder = 3
    end
  end
end
