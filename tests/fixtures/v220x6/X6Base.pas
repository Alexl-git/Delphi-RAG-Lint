unit X6Base;

interface

uses
  X6Logging;

procedure X6Log(const AMsg: string; ALoc: Integer); overload;
procedure X6Hide(const AMsg: string; ALoc: Integer);
procedure X6BaseRun;

implementation

procedure X6Log(const AMsg: string; ALoc: Integer);
begin
end;

procedure X6Hide(const AMsg: string; ALoc: Integer);
begin
end;

procedure X6BaseRun;
begin
  X6Log.Info('merged');
  X6Hide.Info('hidden');
  X6Log('own', 1);
end;

end.
