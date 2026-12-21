unit uLs3Other;

{ Fixture of DLTester area v210lintspeed3a (lane N25): a class in a SECOND file, so a
  per-file cache keyed wrongly would hand it the first file's refs. }

interface

uses
  uLs3Metrics;

type
  TGamma = class
  private
    FB: THelperB;
    FA: THelperA;
  public
    procedure Ping;
    procedure Pong;
  end;

implementation

procedure TGamma.Ping;
begin
  FB.Go;
end;

procedure TGamma.Pong;
begin
  FA.Run;
end;

end.
