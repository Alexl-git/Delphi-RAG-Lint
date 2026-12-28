object Present: TPresent
  Left = 0
  Top = 0
  ClientHeight = 100
  ClientWidth = 200
  object Box: TTreeBox
    Left = 8
    Top = 8
  end
  object Presenter: TBoxPresenter
    TreeView = Box
    Left = 40
    Top = 8
  end
  object IdlePresenter: TBoxPresenter
    Left = 72
    Top = 8
  end
  object Handler: TFIBErrorHandler
    Left = 104
    Top = 8
  end
end