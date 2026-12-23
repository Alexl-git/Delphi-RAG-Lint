unit uQMiss;

interface

uses
  XqI, XqA, Missing.Kit;

procedure QLog(const S: string; N: Integer); overload;
procedure Go;

implementation

procedure QLog(const S: string; N: Integer);
begin
end;

procedure Go;
begin
  QLog.InfoA;
end;

end.