unit uQMid;

interface

uses
  XqI, XqA, XqMid, XqB;

procedure QLog(const S: string; N: Integer); overload;
procedure Go;

implementation

procedure QLog(const S: string; N: Integer);
begin
end;

procedure Go;
begin
  QLog.InfoB;
end;

end.