unit uEndsItself;

{ object-leak: Destroy, Release and FreeOnTerminate let the object go (PREC28-B). }

interface

uses
  System.Classes;

type
  TVisit = class
  public
    procedure Release;
    procedure Touch;
  end;

procedure RunOnce(AThread: TThreadClass);
procedure CallRelease;
procedure CallDestroy;
procedure CallNothing;

implementation

procedure TVisit.Release;
begin
  Free;
end;

procedure TVisit.Touch;
begin
  Writeln('touch');
end;

type
  TWorker = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TWorker.Execute;
begin
  Writeln('work');
end;

procedure RunOnce(AThread: TThreadClass);
var
  Worker: TWorker;
begin
  Worker := TWorker.Create(True);
  Worker.FreeOnTerminate := True;
  Worker.Start;
end;

procedure CallRelease;
var
  Visit: TVisit;
begin
  Visit := TVisit.Create;
  Visit.Touch;
  Visit.Release;
end;

procedure CallDestroy;
var
  Visit: TVisit;
begin
  Visit := TVisit.Create;
  Visit.Touch;
  Visit.Destroy;
end;

procedure CallNothing;
var
  Visit: TVisit;
begin
  Visit := TVisit.Create; // HIT
  Visit.Touch;
end;

end.
