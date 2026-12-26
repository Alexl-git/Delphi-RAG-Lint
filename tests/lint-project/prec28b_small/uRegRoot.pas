unit uRegRoot;

{ registry-hklm-write: the object is rooted below the current user before it writes (PREC28-B). }

interface

uses
  System.Win.Registry, Winapi.Windows;

procedure UserFallback(AReg: TRegistry);
procedure Machine(AReg: TRegistry);

implementation

procedure UserFallback(AReg: TRegistry);
begin
  AReg.RootKey:= HKEY_LOCAL_MACHINE;
  if not AReg.OpenKeyReadOnly('Software\Demo') then
  begin
    AReg.RootKey:= HKEY_CURRENT_USER;
    if AReg.OpenKey('Software\Demo', True) then AReg.WriteString('Name', 'x');
  end;
end;

procedure Machine(AReg: TRegistry);
begin
  AReg.RootKey:= HKEY_LOCAL_MACHINE;
  if AReg.OpenKey('Software\Demo', True) then AReg.WriteString('Name', 'x'); // HIT
end;

end.
