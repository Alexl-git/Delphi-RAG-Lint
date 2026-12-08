unit System.SysUtils;

{ Stand-in platform library for the opaque-to-analysis fixture. }

interface

function Format(const AFmt: string): string;
{ FP-F2: a lower-case PARAMETER named like the routine -- the exact-case lookup finds it and never retries. }
procedure SetDefaults(format: Integer);

implementation

function Format(const AFmt: string): string;
begin
  Result:= AFmt;
end;

procedure SetDefaults(format: Integer);
begin
end;

end.