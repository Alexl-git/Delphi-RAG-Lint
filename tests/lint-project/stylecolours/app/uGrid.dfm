object GridForm: TGridForm
  ClientHeight = 500
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HitGrid: TDBGrid
    Left = 8
    Top = 8
    Width = 300
    Height = 100
    Columns = <
      item
        Color = clAqua
        FieldName = 'NAME'
      end
      item
        Color = clAqua
        FieldName = 'CITY'
        Font.Color = clBlack
        Font.Height = -11
      end>
  end
end
