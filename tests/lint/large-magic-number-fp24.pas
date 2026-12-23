unit LargeMagicNumberFp24;

interface

implementation

procedure P;
var
  Days: Integer;
  Timeout: Integer;
  Blend: Integer;
  S: string;
begin
  Days := 365; // per year
  Days := 366;
  Days := 86400;
  Sleep(2500);
  S := Copy(S, 300, 400);
  Blend := 70 + 3; { explained by this comment }
  Timeout := 37211;
  Blend := 729; (* explained by this comment *)
  Blend := 70 + 5;
  Timeout := 41113; // an explained delay
end;

end.
