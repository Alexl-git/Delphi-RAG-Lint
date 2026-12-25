unit uFormat;

interface

uses
  System.SysUtils;

procedure Prepare;

implementation

procedure Prepare;
var
  FormatSettings: TFormatSettings;
begin
  FormatSettings := TFormatSettings.Create;
  FormatSettings.DecimalSeparator := '.';
  Writeln(FloatToStr(1.5, FormatSettings));
end;

procedure Leak;
begin
  FormatSettings.DecimalSeparator := '.'; // HIT
end;

end.
