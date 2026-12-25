unit uWorkers;

interface

uses
  System.Classes;

type
  TCopyThread = class(TThread)
  protected
    procedure Execute; override;
  end;

  TMoveThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure Work;

implementation

procedure Work;
begin
  Writeln('work');
end;

procedure TCopyThread.Execute;
begin
  try
    try
      Work;
    except
      Writeln('failed');
    end;
  finally
    Writeln('done');
  end;
end;

procedure TMoveThread.Execute; // HIT
begin
  try
    Work;
  finally
    Writeln('done');
  end;
end;

end.
