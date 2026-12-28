object AnchorForm: TAnchorForm
  Left = 100
  Top = 100
  Caption = 'List'
  Position = poScreenCenter
  ClientHeight = 300
  ClientWidth = 400
  PixelsPerInch = 96
  TextHeight = 13
  object OkGrid: TStringGrid
    Left = 0
    Top = 0
    Width = 400
    Height = 250
    Anchors = [akLeft, akTop, akRight, akBottom]
    TabOrder = 0
  end
end
