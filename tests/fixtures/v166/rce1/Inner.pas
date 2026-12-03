unit Inner;

interface

uses
  System.SysUtils;

type
  EAppError = class(Exception);

procedure Load;

implementation

procedure Work;
begin
end;

procedure Load;
begin
  try
    Work;
  except
    on E: Exception do raise EAppError.Create('load: ' + E.Message);  // FIRE raise-in-except-without-inner
  end;
  try
    Work;
  except
    on E: Exception do
    begin
      raise EAppError.CreateFmt('%s failed', [E.ClassName]);  // FIRE raise-in-except-without-inner
    end;
  end;
  try
    Work;
  except
    on E: Exception do
      Exception.RaiseOuterException(EAppError.Create('load'));
  end;
  try
    Work;
  except
    on E: Exception do raise EAppError.Create('load failed');
  end;
  try
    Work;
  except
    on E: Exception do raise EAppError.Create(E.Message, E);
  end;
  try
    Work;
  except
    raise;
  end;
end;

end.
