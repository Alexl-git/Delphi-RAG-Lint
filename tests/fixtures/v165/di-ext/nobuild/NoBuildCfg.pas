unit NoBuildCfg;

{ Fixture v165 D3b: the only registrations of the project, and a Build of a report
  builder (no container) that must not count. }

interface

procedure ConfigureAll;

type
  TReportBuilder = class
    function Build: string;
  end;

implementation

function TReportBuilder.Build: string;
begin
  Result := '';
end;

procedure ConfigureAll;
var
  Rep: TReportBuilder;
  S: string;
begin
  S := Rep.Build;  { a Build of a class that is no container is not the container Build }
  GlobalContainer.RegisterType<TAlphaImpl>.Implements<IAlpha>;  // FIRE di-build-missing
  GlobalContainer.RegisterType<TBetaImpl>.Implements<IBeta>;
end;

end.