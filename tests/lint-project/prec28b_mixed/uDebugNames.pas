unit uDebugNames;

{ outputdebugstring: a routine of the log is exempt, Login and Catalog only contain the letters (PREC28-B). }

interface

procedure WriteLog(const AText: string);
procedure TraceStep;
procedure Login;
procedure ShowCatalog;
procedure LoginDialog;

implementation

uses
  Winapi.Windows;

procedure WriteLog(const AText: string);
begin
  OutputDebugString(PChar(AText));
end;

procedure TraceStep;
begin
  OutputDebugString('step');
end;

procedure Login;
begin
  OutputDebugString('in'); // HIT
end;

procedure ShowCatalog;
begin
  OutputDebugString('list'); // HIT
end;

procedure LoginDialog;
begin
  OutputDebugString('ask'); // HIT
end;

end.