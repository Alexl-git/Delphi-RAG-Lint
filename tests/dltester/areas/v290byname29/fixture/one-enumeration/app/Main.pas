// repeated-type-switch: 3
unit Main;

{ the three case statements name values of TState of Types; the stranger has those names in another enumeration }

interface

uses
  Types;

procedure ShowNew(AJob: TJob);
procedure ShowOpen(AJob: TJob);
procedure ShowDone(AJob: TJob);

implementation

procedure ShowNew(AJob: TJob);
begin
  case AJob.State of
    stNew: Writeln('new');
    stRead: Writeln('read');
  end;
end;

procedure ShowOpen(AJob: TJob);
begin
  case AJob.State of
    stOpen: Writeln('open');
    stBusy: Writeln('busy');
  end;
end;

procedure ShowDone(AJob: TJob);
begin
  case AJob.State of
    stDone: Writeln('done');
    stLost: Writeln('lost');
  end;
end;

end.
