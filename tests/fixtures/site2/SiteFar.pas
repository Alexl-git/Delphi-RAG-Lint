unit SiteFar;

{ Fixture of tests\autotest\run_v161_SITE2_depth.ps1: a unit unrelated to the edited one. }

interface

type
  /// <summary>Far away from the store.</summary>
  TFar = class
  public
    /// <summary>Does nothing.</summary>
    procedure Idle;
  end;

implementation

procedure TFar.Idle;
begin
end;

end.