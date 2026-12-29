object BaseForm: TBaseForm
  OnCreate = FormCreate
  object Holder: TPart
    Partner = Linked
    Left = 8
    Top = 8
  end
  object Linked: TPart
    Left = 40
    Top = 8
  end
  object Loner: TLoner
    Left = 72
    Top = 8
  end
  object Box: TPart
    Left = 104
    Top = 8
    object Inner: TPart
      Left = 8
      Top = 40
    end
  end
  object Overridden: TPart
    Left = 136
    Top = 8
  end
  object FarLinked: TPart
    Left = 168
    Top = 8
  end
  object Coded: TPart
    Left = 200
    Top = 8
  end
  object First: TPart
    Left = 232
    Top = 8
  end
  object Second: TPart
    Left = 264
    Top = 8
  end
end
