unit uWith;

interface

uses System.Classes, Vcl.Forms, Vcl.StdCtrls;
type
  TRow = class
    Count: Integer;
    Capacity: Integer;
  end;
  TFrm = class(TForm)
    Count: Integer;
    procedure Go;
  end;
implementation
procedure TFrm.Go;
begin
  with TRow.Create do
  begin
    Capacity := Count; // HIT with-hides-outer-symbol
    Free;
  end;
end;

end.
