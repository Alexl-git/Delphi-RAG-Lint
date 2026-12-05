unit Sonar2Pos;

{ v165 S2a positive fixture: every line marked FIRE must report that rule. }

interface

procedure Run(var N: Integer; var Ok: Boolean);

implementation

uses
  System.SysUtils;

const
  CAwsKey = 'AKIAQ7ZK2M9XPLB4TV8N'; // FIRE secret-literal-value
  CGithub = 'ghp_a1B2c3D4e5F6g7H8i9J0k1L2m3N4o5P6q7R8'; // FIRE secret-literal-value
  CSlack = 'xoxb-123456789012-abcdefghij'; // FIRE secret-literal-value
  CStripe = 'sk_live_4eC39HqLyjWDarjtT1zdp7dc'; // FIRE secret-literal-value
  CGoogle = 'AIzaSyD3b9k2Lq8Vn5RxT1uYw7Pz4Mc6Hf0JgEs'; // FIRE secret-literal-value
  CPem = '-----BEGIN RSA PRIVATE KEY-----'; // FIRE secret-literal-value
  CInnocent = 'Header: ghp_a1B2c3D4e5F6g7H8i9J0k1L2m3N4o5P6q7R8'; // FIRE secret-literal-value

procedure Run(var N: Integer; var Ok: Boolean);
begin
  try
    N := StrToInt('x');
  except
    on E: Exception do // FIRE catch-all-not-handled
      Inc(N);
  end;
  try
    N := StrToInt('y');
  except
    on Exception do // FIRE catch-all-not-handled
      Ok := False;
  end;
  try
    N := StrToInt('z');
  except
    on E: System.SysUtils.Exception do // FIRE catch-all-not-handled
    begin
      N := 0;
      Ok := False;
    end;
  end;
  try
    N := StrToInt('w');
  except
    on E: Exception do // FIRE catch-all-not-handled
      N := Length(Catalog) + Dialog;
  end;
end;

end.
