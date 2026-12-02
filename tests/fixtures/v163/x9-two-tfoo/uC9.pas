unit uC9;

interface

uses
  uA9, uB9;

procedure DoIt(const X: uA9.TFoo); overload;
procedure DoIt(const X: uB9.TFoo; const Tag: Integer = 0); overload;

implementation

procedure DoIt(const X: uA9.TFoo);
begin
end;

procedure DoIt(const X: uB9.TFoo; const Tag: Integer);
begin
end;

end.
