unit uP26Types;

interface

type
  TP26HomA = class
  public
    procedure Fill(ACode, ACount: Integer);
    procedure Load(ACode: Integer);
  end;

  TP26HomB = class
  public
    procedure Fill(ACode, ACount: Integer);
    procedure Load(ACode: Integer);
  end;

  TP26HomC = class
  public
    procedure Fill(ACode, ACount: Integer);
    procedure Load(ACode: Integer);
  end;

  TP26HomD = class
  public
    procedure Fill(ACode, ACount: Integer);
    procedure Load(ACode: Integer);
  end;

  TP26Src = class
  public
    procedure Fill(var ABuf; ACount: Integer);
    procedure OnlyOnce(ACode: Integer);
  end;

  TP26Hid = class
  public
    procedure Fill(var ABuf; ACount: Integer);
  end;

  TP26HidHelper = class helper for TP26Hid
  public
    procedure Fill(ACode, ACount: Integer);
  end;

implementation

procedure TP26HomA.Fill(ACode, ACount: Integer);
begin
end;

procedure TP26HomA.Load(ACode: Integer);
begin
end;

procedure TP26HomB.Fill(ACode, ACount: Integer);
begin
end;

procedure TP26HomB.Load(ACode: Integer);
begin
end;

procedure TP26HomC.Fill(ACode, ACount: Integer);
begin
end;

procedure TP26HomC.Load(ACode: Integer);
begin
end;

procedure TP26HomD.Fill(ACode, ACount: Integer);
begin
end;

procedure TP26HomD.Load(ACode: Integer);
begin
end;


procedure TP26Src.Fill(var ABuf; ACount: Integer);
begin
end;

procedure TP26Src.OnlyOnce(ACode: Integer);
begin
end;

procedure TP26Hid.Fill(var ABuf; ACount: Integer);
begin
end;

procedure TP26HidHelper.Fill(ACode, ACount: Integer);
begin
end;

end.
