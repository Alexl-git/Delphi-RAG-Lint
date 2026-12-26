unit uLockChain;

{ Each routine calls the one below twice, so the releases that nobody took add up to 16384. The reader of locks keeps them as a set. }

interface

uses
  System.SyncObjs;

var
  GLock: TCriticalSection;

implementation

uses
  System.IOUtils;

procedure P0;
begin
  GLock.Leave;
end;

procedure P1;
begin
  P0;
  P0;
end;

procedure P2;
begin
  P1;
  P1;
end;

procedure P3;
begin
  P2;
  P2;
end;

procedure P4;
begin
  P3;
  P3;
end;

procedure P5;
begin
  P4;
  P4;
end;

procedure P6;
begin
  P5;
  P5;
end;

procedure P7;
begin
  P6;
  P6;
end;

procedure P8;
begin
  P7;
  P7;
end;

procedure P9;
begin
  P8;
  P8;
end;

procedure P10;
begin
  P9;
  P9;
end;

procedure P11;
begin
  P10;
  P10;
end;

procedure P12;
begin
  P11;
  P11;
end;

procedure P13;
begin
  P12;
  P12;
end;

procedure P14;
begin
  P13;
  P13;
end;

procedure Quiet;
begin
  GLock.Enter;
  try
    GLock.ToString;
  finally
    GLock.Leave;
  end;
end;

procedure Loud;
begin
  GLock.Enter;
  try
    TFile.ReadAllText('a');  // HIT
    P14;
    TFile.ReadAllText('b');
  finally
    GLock.Leave;
  end;
end;

end.
