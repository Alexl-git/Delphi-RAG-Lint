object Icons: TIcons
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  OnCreate = FormCreate
  object HitIcon: TSpeedButton
    Left = 8
    Top = 8
    Width = 23
    Height = 22
    Glyph.Data = {
      0A0B0C0D}
  end
  object OkHint: TSpeedButton
    Left = 40
    Top = 8
    Width = 23
    Height = 22
    Hint = 'Print'
    Glyph.Data = {
      0A0B0C0D}
  end
  object OkText: TSpeedButton
    Left = 70
    Top = 8
    Width = 60
    Height = 22
    Caption = 'Print'
    Glyph.Data = {
      0A0B0C0D}
  end
  object OkCode: TSpeedButton
    Left = 140
    Top = 8
    Width = 23
    Height = 22
    Glyph.Data = {
      0A0B0C0D}
  end
  object OkAction: TSpeedButton
    Left = 170
    Top = 8
    Width = 23
    Height = 22
    Action = PrintAction
    Glyph.Data = {
      0A0B0C0D}
  end
  object Actions: TActionList
    object PrintAction: TAction
      Hint = 'Print'
    end
  end
end
