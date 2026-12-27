object DataForm: TDataForm
  Caption = 'Data'
  object Orders: TClientDataSet
    BeforePost = OrdersBeforePost
    AfterPost = OrdersAfterPost
    AfterScroll = OrdersAfterScroll
    OnCalcFields = OrdersCalcFields
  end
  object Items: TClientDataSet
    BeforePost = ItemsBeforePost
    AfterPost = ItemsAfterPost
    AfterScroll = ItemsAfterScroll
  end
  object Notes: TClientDataSet
    BeforePost = NotesBeforePost
    AfterPost = NotesAfterPost
    AfterScroll = NotesAfterScroll
  end
  object Parts: TClientDataSet
    AfterInsert = PartsAfterInsert
  end
end
