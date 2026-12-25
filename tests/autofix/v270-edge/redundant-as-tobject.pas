unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  IOne = interface
    ['{5C1E0B5C-0F5E-4C38-9D55-2D3A9A4E7B11}']
  end;

  TBox = class(TInterfacedObject, IOne)
  end;

procedure One(I: IOne; B: TBox);
begin
  Writeln((I as TObject).ClassName);
  if B <> nil then Writeln((B as TObject).ClassName);
  Writeln(Assigned(B as TObject));
end;

procedure Run;
var
  B: TBox;
begin
  B:= TBox.Create;
  One(B, nil);
end;

end.
