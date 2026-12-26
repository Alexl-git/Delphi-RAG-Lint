unit uTakesError;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.SysUtils, Vcl.StdCtrls;

type
  TLoader = class
  private
    FLabel: TLabel;
    FSeen: Integer;
    procedure Filter(AError: TObject);
  public
    procedure Alias;
    procedure Shown;
    procedure Lost;
  end;

implementation

procedure Work;
begin
  StrToInt(ParamStr(1));
end;

procedure TLoader.Filter(AError: TObject);
begin
  if AError is EConvertError then Inc(FSeen);
end;

{ silent: the object goes on under another name }
procedure TLoader.Alias;
var
  Exc: TObject;
begin
  try
    Work;
  except
    on E: Exception do
    begin
      Exc := E;
      Filter(Exc);
    end;
  end;
end;

{ silent: the user reads it }
procedure TLoader.Shown;
begin
  try
    Work;
  except
    FLabel.Caption := 'not a number';
  end;
end;

procedure TLoader.Lost;
begin
  try
    Work;
  except  // HIT
    Inc(FSeen);
  end;
end;

end.
