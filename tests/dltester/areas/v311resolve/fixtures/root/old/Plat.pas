unit Plat;

interface

{$IFDEF LINUX}
procedure LoadPlat(const AName: string);
{$ENDIF}

implementation

{$IFDEF LINUX}
procedure LoadPlat(const AName: string);
begin
end;
{$ENDIF}

end.
