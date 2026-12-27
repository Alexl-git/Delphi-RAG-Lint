unit uThr;

interface

uses
  System.Classes;

type
  TJob = class(TThread)
  protected
    procedure Execute; override;
  end;

  TKeep = class(TThread)
  protected
    procedure Execute; override;
  end;

  TTell = class(TThread)
  protected
    procedure Execute; override;
    procedure ShowEnd;
  end;

procedure RunTwice;
procedure RunFresh;
procedure RunOnce(AFree: Boolean);

implementation

uses
  System.SysUtils;

procedure RunTwice;
var
  T: TJob;
  I: Integer;
begin
  T:= TJob.Create(True);
  for I:= 0 to 1 do
    if I = 0 then
    begin
      T.FreeOnTerminate:= True;
      T.Start;
    end
    else
      T.WaitFor; // HIT freeonterminate-then-wait
end;

procedure RunFresh;
var
  T: TJob;
  I: Integer;
begin
  for I:= 0 to 1 do
  begin
    T:= TJob.Create(True);
    if I = 0 then
    begin
      T.FreeOnTerminate:= True;
      T.Start;
    end
    else
    begin
      T.Start;
      T.WaitFor; // OK freeonterminate-then-wait
      T.Free; // OK freeonterminate-then-wait
    end;
  end;
end;

procedure RunOnce(AFree: Boolean);
var
  T: TJob;
begin
  T:= TJob.Create(True);
  if AFree then
  begin
    T.FreeOnTerminate:= True;
    T.Start;
  end
  else
  begin
    T.Start;
    T.WaitFor; // OK freeonterminate-then-wait
    T.Free; // OK freeonterminate-then-wait
  end;
end;

procedure TJob.Execute; // HIT exception-escapes-thread
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    try
      L.LoadFromFile('a.txt');
    except
      on E: Exception do Writeln(E.Message);
    end;
  finally
    L.SaveToFile('b.txt');
    L.Free;
  end;
end;

procedure TKeep.Execute; // OK exception-escapes-thread
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    try
      L.LoadFromFile('a.txt');
    except
      on E: Exception do Writeln(E.Message);
    end;
  finally
    L.Free;
  end;
end;

procedure TTell.ShowEnd;
begin
  Writeln('done');
end;

procedure TTell.Execute; // OK exception-escapes-thread
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    try
      L.LoadFromFile('a.txt');
    except
      on E: Exception do Writeln(E.Message);
    end;
  finally
    L.Free;
    TThread.Synchronize(nil, ShowEnd);
  end;
end;

end.
