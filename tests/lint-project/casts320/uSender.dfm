object SenderForm: TSenderForm
  object cbMode: TCombo
    OnChange = ModeChange
    OnExit = ModeExit
  end
  object cbWide: TWideCombo
    OnChange = ModeChange
    OnExit = ModeLater
    OnEnter = ModeCalled
    OnClick = ModeReplaced
    OnDblClick = ModeNested
    OnKeyUp = Inherited1
  end
  object edName: TEdit
    OnExit = ModeExit
  end
  object grList: TGrid
    Columns.OnChange = PartChange
  end
end
