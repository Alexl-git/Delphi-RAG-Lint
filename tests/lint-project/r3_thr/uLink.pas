unit uLink;

interface

type
  EBroken = class(TObject);

  TLink = class
  private
    FCount: Integer;
    procedure Log(const AText: string);
    procedure Work;
    function GetNext: Integer;
  public
    Handle: THandle;
    procedure Run;
    procedure RunSome;
    procedure RunAgain;
    procedure RunLate;
    procedure RunHalf;
    procedure RunOpen; virtual;
    procedure Tick;
    property Next: Integer read GetNext;
  end;

implementation

uses
  System.SysUtils;

procedure TLink.Log(const AText: string);
begin
  Writeln(AText);
end;

procedure TLink.Work;
begin
  FCount:= StrToInt('1');
end;

function TLink.GetNext: Integer;
begin
  Result:= StrToInt('2');
end;

procedure TLink.Run;
begin
  FCount:= 0;
  try
    Work;
  except
    on E: Exception do Log(E.Message);
  end;
end;

procedure TLink.RunSome;
begin
  try
    Work;
  except
    on E: EConvertError do Log(E.Message);
  end;
end;

procedure TLink.RunAgain;
begin
  try
    Work;
  except
    on E: Exception do
    begin
      Log(E.Message);
      raise;
    end;
  end;
end;

procedure TLink.RunLate;
begin
  try
    Work;
  except
    on E: Exception do Log(E.Message);
  end;
  Work;
end;

procedure TLink.RunHalf;
begin
  if FCount > 0 then
    try
      Work;
    except
      Log('broken');
    end
  else
    Work;
end;

procedure TLink.RunOpen;
begin
  try
    Work;
  except
    Log('broken');
  end;
end;

procedure TLink.Tick;
begin
  Inc(FCount);
end;

end.