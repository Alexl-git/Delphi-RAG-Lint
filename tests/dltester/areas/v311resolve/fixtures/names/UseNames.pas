unit UseNames;

interface

uses
  Lib.Base, Lib.Plain;

type
  TMine = class(TLibPanel)
    procedure Go(AList: TLibList; var AValue: Integer);
  end;

  TCount = class(TLibCounter)
    procedure Go(AList: TLibList; var AValue: Integer);
  end;

implementation

procedure TMine.Go(AList: TLibList; var AValue: Integer);
var
  Rect: TLibRect;
begin
  if Assigned(AList) then Inc(AValue);
  AList:= TLibList.Create;
  Rect:= TLibRect(AList);
  try
    raise ELibError.Create('x');
  except
    on E: ELibError do AValue:= Rect.Left;
  end;
end;

procedure TCount.Go(AList: TLibList; var AValue: Integer);
begin
  if Assigned(AList) then
    Inc(AValue);
end;

end.