unit uKept;

{ raw-memory-leak: a routine of the unit stores the record it is given, or only reads it. }

interface

type
  PJob = ^TJob;

  TJob = record
    Id : Integer;
    Job: PJob;
  end;

  TQueue = class
  private
    FLast: PJob;
    procedure Deliver(AJob: PJob; AWait: Boolean);
    procedure Show(AJob: PJob; AWait: Boolean);
  public
    procedure Post(AId: Integer);
    procedure Print(AId: Integer);
  end;

implementation

procedure TQueue.Deliver(AJob: PJob; AWait: Boolean);
begin
  if AWait then
    FLast^.Job := AJob
  else
    FLast := AJob;
end;

procedure TQueue.Show(AJob: PJob; AWait: Boolean);
begin
  if AWait then
    WriteLn(AJob^.Id);
end;

procedure TQueue.Post(AId: Integer);
var
  Job: PJob;
begin
  New(Job); // OK raw-memory-leak
  Job.Id := AId;
  Deliver(Job, True);
end;

procedure TQueue.Print(AId: Integer);
var
  Job: PJob;
begin
  New(Job); // HIT raw-memory-leak
  Job.Id := AId;
  Show(Job, True);
end;

end.