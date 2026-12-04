unit Sonar2Neg;

{ v165 S2a negative fixture: near misses of secret-literal-value and catch-all-not-handled.
  Nothing in this unit may report either rule. }

interface

procedure Run(var N: Integer; var Ok: Boolean);

implementation

uses
  System.SysUtils;

const
  CDoc = 'AKIAIOSFODNN7EXAMPLE';
  CDummy = 'AKIAXXXXXXXXXXXXXXXX';
  CShort = 'ghp_short';
  CLower = 'akiaq7zk2m9xplb4tv8n';
  CPublic = '-----BEGIN PUBLIC KEY-----';
  CProse = 'Use AKIA keys for the service account';
  CTest = 'sk_test_4eC39HqLyjWDarjtT1zdp7dc';
  CTinySlack = 'xoxb-123';

procedure Log(const S: string);
begin
  Writeln(S);
end;

procedure Run(var N: Integer; var Ok: Boolean);
begin
  try
    N := StrToInt('a');
  except
    on E: Exception do
    begin
    end;
  end;
  try
    N := StrToInt('b');
  except
    on E: Exception do
      raise;
  end;
  try
    N := StrToInt('c');
  except
    on E: Exception do
      Writeln(E.Message);
  end;
  try
    N := StrToInt('d');
  except
    on E: Exception do
      Log('failed');
  end;
  try
    N := StrToInt('e');
  except
    on E: EConvertError do
      Inc(N);
  end;
  try
    N := StrToInt('f');
  except
    on E: Exception do
      Abort;
  end;
  try
    N := StrToInt('g');
  except
    on E: Exception do
      Ok := (E is EConvertError);
  end;
end;

end.
