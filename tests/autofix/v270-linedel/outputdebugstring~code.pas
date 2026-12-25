unit Fixture;

interface

procedure Run;

implementation

uses
  Winapi.Windows, System.SysUtils, HelpBase;

function NextText: string;
begin
  Writeln('NextText');
  Result:= 'n';
end;

procedure Work(const pText: string);
begin
  OutputDebugString('plain');
  OutputDebugString(PChar(pText));
  OutputDebugString(PChar(NextText));
  OutputDebugString(PChar(IntToStr(NextId)));
  OutputDebugString(PChar(IntToStr(NextId())));
  Writeln('work');
end;

procedure Run;
begin
  Work('a');
end;

end.
