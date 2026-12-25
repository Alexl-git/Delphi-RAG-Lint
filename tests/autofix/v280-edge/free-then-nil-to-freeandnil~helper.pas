unit Fixture;

{ A class helper with a Free: `T.Free` calls it, FreeAndNil does not. }

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TThing = class
    destructor Destroy; override;
  end;
  TObjectHelp = class helper for TThing
    procedure Free;
  end;

destructor TThing.Destroy;
begin
  Writeln('gone');
  inherited;
end;

procedure TObjectHelp.Free;
begin
  Writeln('helper');
  Destroy;
end;

procedure KeepHelper;
var
  T: TThing;
begin
  T:= TThing.Create;
  T.Free;
  T:= nil;
end;

procedure Run;
begin
  KeepHelper;
end;

end.