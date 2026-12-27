unit Data.DB;

interface

type
  TField = class
  private
    FText: string;
  public
    property AsString: string read FText write FText;
  end;
  TStringField = class(TField)
  end;
  TIntegerField = class(TField)
  end;
  TAutoIncField = class(TIntegerField)
  end;

implementation

end.