unit System;
interface
type
  TObject = class
    procedure Free;
  end;
  TArray<T> = array of T;
  TGUID = record
    D1: Integer;
  end;
  TProbe = record
  end;
implementation
procedure TObject.Free;
begin
end;
end.
