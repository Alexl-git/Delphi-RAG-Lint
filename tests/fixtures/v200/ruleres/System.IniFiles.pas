unit System.IniFiles;

{ Stub for LocalTime.pas. }

interface

type
  TCustomIniFile = class
  public
    procedure WriteDateTime(const ASection, AName: string; AValue: TDateTime);
  end;

  TIniFile = class(TCustomIniFile)
  end;

implementation

procedure TCustomIniFile.WriteDateTime(const ASection, AName: string; AValue: TDateTime);
begin
end;

end.
