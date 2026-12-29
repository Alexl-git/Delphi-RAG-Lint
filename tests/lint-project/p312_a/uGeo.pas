unit uGeo;

interface

type
  TPoint = record
    X, Y: Integer;
  end;

  TRect = record
    Left, Top, Right, Bottom: Integer;
    function Width: Integer;
    function Height: Integer;
  end;

  TPen = class
  public
    Width: Integer;
  end;

  TControlBase = class
  public
    Width: Integer;
    Height: Integer;
    Left: Integer;
  end;

  IMedia = interface
    ['{0A2C4F33-2A1B-4C6D-9E10-1B2C3D4E5F60}']
    procedure Play;
  end;

implementation

function TRect.Width: Integer;
begin
  Result:= Right - Left;
end;

function TRect.Height: Integer;
begin
  Result:= Bottom - Top;
end;

end.