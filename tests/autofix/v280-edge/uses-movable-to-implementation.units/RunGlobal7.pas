unit RunGlobal7;

interface

type
  ISay = interface
  end;

var
  GSay: ISay;

procedure Fill;

implementation

type
  TSay = class(TInterfacedObject, ISay)
    destructor Destroy; override;
  end;

destructor TSay.Destroy;
begin
  Writeln('global 7 released');
  inherited;
end;

procedure Fill;
begin
  GSay:= TSay.Create;
end;

end.
