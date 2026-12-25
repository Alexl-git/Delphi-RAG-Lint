unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TBox = class(TObject)
    N: Integer;
  end;

  TSys = class(System.TObject)
  end;

  TEmpty = class(TObject);

  TOther = class(TBox)
  end;

procedure Run;
begin
  Writeln(TBox.ClassParent.ClassName, ' ', TOther.ClassParent.ClassName, ' ', TBox.InstanceSize, ' ', TSys.ClassParent.ClassName, TEmpty.ClassParent.ClassName, TEmpty.ClassName);
end;

end.
