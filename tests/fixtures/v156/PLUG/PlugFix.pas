unit PlugFix;

interface

function Classify(AValue: Integer): string;
procedure Outer(AFlag: Boolean);

implementation

uses
  System.SysUtils;

function Classify(AValue: Integer): string;
begin
  if AValue < 0 then
    Result:= 'negative'
  else if AValue = 0 then
    Result:= 'zero'
  else if AValue < 10 then
    Result:= 'small'
  else
    Result:= 'large';
end;

procedure Outer(AFlag: Boolean);

  procedure Inner;
  begin
    if AFlag then
      Writeln('inner');
  end;

begin
  try
    Inner;
  except
  end;
end;

end.
