unit uFsNo;

{ Fixture of DLTester twin DLT.T2l1.Hb, preset format-settings: nothing writes FormatSettings -> NO (a-never-happens). }

interface

uses
  System.SysUtils;

function Show(pValue: Double): string;

implementation

function Show(pValue: Double): string;
begin
  Result:= FloatToStr(pValue);
end;

end.
