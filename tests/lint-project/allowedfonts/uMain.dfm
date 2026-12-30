object MainForm: TMainForm
  Left = 0
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  object FollowsForm: TLabel
    Left = 8
    Caption = 'Font of the form'
  end
  object OwnFont: TLabel
    Left = 8
    Font.Height = -11
    Font.Name = 'Arial'
    ParentFont = False
  end
  object AllowedFont: TLabel
    Left = 8
    Font.Height = -11
    Font.Name = 'inter text'
    ParentFont = False
  end
  object OnlyBold: TLabel
    Left = 8
    Font.Style = [fsBold]
    ParentFont = False
  end
  object FontIsUndone: TLabel
    Left = 8
    Font.Name = 'Verdana'
    ParentFont = True
  end
  object Box: TPanel
    Left = 8
    Font.Name = 'Segoe UI'
    ParentFont = False
    object FollowsBox: TLabel
      Left = 8
    end
  end
  object Chooser: TFontDialog
    Font.Name = 'Cambria'
  end
  object Grid: TDBGrid
    TitleFont.Name = 'Inter Display'
    Columns = <
      item
        FieldName = 'NAME'
        Title.Font.Name = 'Georgia'
      end>
  end
end
