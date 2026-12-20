unit OwnTypes;

{ Types of this project that only share a member or type name with a lock: nothing reports. }

interface

type
  TLightweightMREWLog = record
    procedure BeginRead;
    procedure EndRead;
    procedure BeginWrite;
    procedure EndWrite;
  end;

  TStreamBox = class
    procedure BeginRead;
    procedure EndWrite;
    procedure Enter;
    procedure Leave;
  end;

  TRoom = class
  private
    FBox: TStreamBox;
    FLog: TLightweightMREWLog;
    FCount: Integer;
  public
    procedure Run(pLog: TLightweightMREWLog);
  end;

implementation

procedure TLightweightMREWLog.BeginRead;
begin
  Writeln('br');
end;

procedure TLightweightMREWLog.EndRead;
begin
  Writeln('er');
end;

procedure TLightweightMREWLog.BeginWrite;
begin
  Writeln('bw');
end;

procedure TLightweightMREWLog.EndWrite;
begin
  Writeln('ew');
end;

procedure TStreamBox.BeginRead;
begin
  Writeln('r');
end;

procedure TStreamBox.EndWrite;
begin
  Writeln('w');
end;

procedure TStreamBox.Enter;
begin
  Writeln('e');
end;

procedure TStreamBox.Leave;
begin
  Writeln('l');
end;

procedure TRoom.Run(pLog: TLightweightMREWLog);
begin
  FBox.BeginRead;
  Inc(FCount);
  FBox.EndWrite;
  FBox.Enter;
  FBox.Leave;
  FLog := pLog;
  FLog.BeginRead;
  Inc(FCount);
  FLog.EndWrite;
end;

end.
