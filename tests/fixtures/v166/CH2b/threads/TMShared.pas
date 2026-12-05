unit TMShared;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  ICache = interface
    ['{6B1F7D7C-2C55-4C1E-9E39-3A1C9F0E5A11}']
    procedure Put(const pKey: string);
  end;

  ILog = interface
    ['{6B1F7D7C-2C55-4C1E-9E39-3A1C9F0E5A12}']
    procedure Write(const pText: string);
  end;

  TMainForm = class(TForm)
    StatusLabel: TLabel;
  end;

var
  GCounter: Integer;
  GLastError: string;
  MainForm: TMainForm;

procedure ShowStatus(const pText: string);
procedure CountUp;

implementation

procedure ShowStatus(const pText: string);
begin
  MainForm.StatusLabel.Caption:= pText;
end;

procedure CountUp;
begin
  Inc(GCounter);
end;

end.
