unit uHold;

interface

uses
  System.Classes, System.SysUtils;

type
  IThing = interface
    ['{0C6B2B0E-7E0B-4F0D-9C43-1B5B5B0F1A15}']
    procedure Go;
  end;

procedure Find(var AThing: IThing; AComp: TComponent);
procedure Use(AComp: TComponent);

implementation

procedure Find(var AThing: IThing; AComp: TComponent);
begin
  Supports(AComp, IThing, AThing); // HIT interface-holder-of-non-refcounted
end;

procedure Use(AComp: TComponent);
var
  T: IThing;
begin
  if Supports(AComp, IThing, T) then T.Go; // OK interface-holder-of-non-refcounted
end;

end.
