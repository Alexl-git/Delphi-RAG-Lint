object DLSearchBox: TDLSearchBox
  Left = 0
  Top = 0
  Width = 1064
  Height = 28
  Align = alTop
  TabOrder = 0
  object edtSearch: TEdit
    Left = 8
    Top = 3
    Width = 1048
    Height = 23
    Anchors = [akLeft, akTop, akRight]
    TabOrder = 0
    TextHint = 'Find a command (Ctrl+K): a word, initials such as qfc, a wildcard such as *re*sy*, or a group'
    OnChange = edtSearchChange
    OnKeyDown = edtSearchKeyDown
  end
  object trvSearchResults: TTreeView
    Left = 8
    Top = 30
    Width = 328
    Height = 100
    HideSelection = False
    Indent = 19
    ReadOnly = True
    TabOrder = 1
    Visible = False
    OnDblClick = trvSearchResultsDblClick
    OnKeyDown = trvSearchResultsKeyDown
  end
end
