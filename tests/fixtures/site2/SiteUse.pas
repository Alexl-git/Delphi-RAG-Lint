unit SiteUse;

{ Fixture of tests\autotest\run_v161_SITE2_depth.ps1: a caller of the store; the runner edits this unit. }

interface

uses
  SiteCore;

type
  /// <summary>Runs one store round trip.</summary>
  TRunner = class
  private
    FStore: TStore;
  public
    /// <summary>Loads, then saves order 7.</summary>
    procedure Run;
  end;

implementation

procedure TRunner.Run;
begin
  FStore:= MakeStore;
  FStore.Load;
  FStore.Save(7);
end;

end.