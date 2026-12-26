unit uOuterRaise;

{ try-except-swallowed: Exception.RaiseOuterException and ThrowOuterException always raise (PREC28-B). }

interface

uses
  System.SysUtils;

type
  ELoadError = class(Exception);

procedure LoadWrapped;
procedure LoadThrown;
procedure LoadShown;
procedure LoadSilent;

implementation

procedure LoadWrapped;
begin
  try
    StrToInt('x');
  except
    on E: EConvertError do Exception.RaiseOuterException(ELoadError.Create('not a number'));
  end;
end;

procedure LoadThrown;
begin
  try
    StrToInt('x');
  except
    Exception.ThrowOuterException(ELoadError.Create('not a number'));
  end;
end;

procedure ShowErrorMessage(const AText: string);
begin
  Writeln(AText);
end;

procedure LoadShown;
begin
  try
    StrToInt('x');
  except
    ShowErrorMessage('not a number');
  end;
end;

procedure LoadSilent;
var
  N: Integer;
begin
  N:= 0;
  try
    N:= StrToInt('x');
  except // HIT
    Inc(N);
  end;
  if N > 9 then Exit;
end;

end.