program Depot;

{$APPTYPE CONSOLE}

uses
  Depot.Bundles in 'Depot.Bundles.pas',
  Depot.Lists in 'Depot.Lists.pas';

begin
  GetCallerBundle('x').Free;
end.
