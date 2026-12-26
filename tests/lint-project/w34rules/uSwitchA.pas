unit uSwitchA;

interface

type
  TPhase = (phIdle, phBusy, phDone);
  TShape = (shCircle, shSquare, shLine);
  TChartHost = class
    FState: TPhase;
    procedure A;
    procedure B;
  end;
  TPreproc = class
    FState: TShape;
    procedure C;
    procedure D;
  end;
  TDrawer = class
    FKind: TShape;
    function Area: Integer;
    function Edge: Integer;
    function Name: string;
  end;

implementation

procedure TChartHost.A;
begin
  case FState of // SPLIT
    phIdle: Writeln('a');
    phBusy, phDone: Writeln('b');
  end;
end;

procedure TChartHost.B;
begin
  case FState of // SPLIT
    phBusy: Writeln('a');
  end;
end;

procedure TPreproc.C;
begin
  case FState of // SPLIT
    shCircle: Writeln('a');
  end;
end;

procedure TPreproc.D;
begin
  case FState of // SPLIT
    TShape.shSquare: Writeln('a');
  end;
end;

function TDrawer.Area: Integer;
begin
  Result := 0;
  case FKind of // HIT
    shCircle: Result := 1;
  end;
end;

function TDrawer.Edge: Integer;
begin
  Result := 0;
  case FKind of // HIT
    shSquare: Result := 1;
  end;
end;

function TDrawer.Name: string;
begin
  case FKind of // HIT
    TShape.shLine: Result := 'l';
  else
    Result := '';
  end;
end;

end.