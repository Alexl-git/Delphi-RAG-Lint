object frmApp: TfrmApp
  OnCreate = FormCreate
  object aevMain: TApplicationEvents
    OnMessage = aevMainMessage
  end
end
