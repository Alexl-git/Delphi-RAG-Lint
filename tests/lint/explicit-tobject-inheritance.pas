unit ExplicitTObjectInheritance;

interface

type
  IFoo = interface
    procedure Go;
  end;

  TFoo = class(TObject)
  private
    FN: Integer;
  end;

  TQual = class(System.TObject)
    FM: Integer;
  end;

  TShort = class(TObject);

  TPlain = class
    FK: Integer;
  end;

  TWithIntf = class(TObject, IFoo)
    procedure Go;
  end;

  TMeta = class of TObject;

implementation

procedure TWithIntf.Go;
begin
end;

end.