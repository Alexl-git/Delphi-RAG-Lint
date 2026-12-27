unit uAgain;

interface

uses
  System.Classes;

type
  TPlainThread = class(TThread)
  protected
    procedure Execute; override;
  end;
  TLoopThread = class(TThread)
  protected
    procedure Execute; override;
  end;
  TSomeThread = class(TThread)
  protected
    procedure Execute; override;
  end;
  TOuterThread = class(TThread)
  protected
    procedure Execute; override;
  end;
  TCarefulThread = class(TThread)
  protected
    procedure Execute; override;
  end;
  TKeptThread = class(TThread)
  protected
    procedure Execute; override;
  end;
  TAskedThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure RunAsked;
procedure RunLater;

implementation

uses
  System.SysUtils;

procedure Work;
begin
  Writeln(StrToInt('1'));
end;

procedure Report(const AText: string);
begin
  Writeln(StrToInt(AText));
end;

procedure TPlainThread.Execute; // HIT exception-escapes-thread
begin
  try
    Work;
  except
    on E: Exception do
    begin
      Report(E.Message);
      raise;
    end;
  end;
end;

procedure TLoopThread.Execute; // HIT exception-escapes-thread
begin
  while not Terminated do
    try
      Work;
    except
      Report('0');
      raise;
    end;
end;

procedure TSomeThread.Execute; // HIT exception-escapes-thread
begin
  try
    Work;
  except
    on E: EConvertError do raise EInvalidOpException.Create(E.Message);
    on E: Exception do Report(E.Message);
  end;
end;

procedure TOuterThread.Execute; // OK exception-escapes-thread
begin
  try
    try
      Work;
    except
      on E: Exception do raise EInvalidOpException.Create(E.Message);
    end;
  except
    on E: Exception do Report(E.Message);
  end;
end;

procedure TCarefulThread.Execute; // OK exception-escapes-thread
begin
  try
    Work;
  except
    on E: Exception do
      try
        if E.Message = '' then raise EInvalidOpException.Create('empty');
        Report(E.Message);
      except
        Terminate;
      end;
  end;
end;

procedure TKeptThread.Execute; // OK exception-escapes-thread
begin
  try
    Work;
  except
    on E: Exception do Report(E.Message);
  end;
end;

procedure TAskedThread.Execute; // OK exception-escapes-thread
begin
  try
    Work;
  except
    Report('0');
    raise;
  end;
end;

procedure RunAsked;
var
  T: TAskedThread;
begin
  T:= TAskedThread.Create(False);
  T.WaitFor;
  if T.FatalException <> nil then Writeln('failed');
  T.Free;
end;

procedure RunLater;
begin
  TThread.CreateAnonymousThread(
    procedure // HIT exception-escapes-thread
    begin
      try
        Work;
      except
        Report('0');
        raise;
      end;
    end).Start;
end;

end.