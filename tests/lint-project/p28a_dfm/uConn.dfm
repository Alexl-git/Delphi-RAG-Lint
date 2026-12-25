object dmConn: TdmConn
  object conMain: TFDConnection
    Params.Strings = (
      'User_Name=app'
      'Password=sample-only')
    LoginPrompt = False
  end
  object conAdo: TADOConnection
    ConnectionString = 'Provider=X;User ID=app;Password=sample-only;Data Source=srv'
  end
  object conAsk: TFDConnection
    Params.Strings = (
      'User_Name=app'
      'PWD=sample-only'
      'Password='
      'PasswordChar=x')
    Password = ''
  end
  object lbHint: TLabel
    Caption = 'Password: ask the administrator'
  end
end
