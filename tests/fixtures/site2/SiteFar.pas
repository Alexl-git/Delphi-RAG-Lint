unit SiteFar;

{ Fixture of DLTester twin DLT.T3s2.Site2Depth: a unit unrelated to the edited one. }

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