unit uFixtureRegistry;

{ v158 ORMGEN S7: stands in for ORM3's uContainerConfig, the unit that registers every generated
  data service. Without it the fixture's _SERVER / _CLIENT units are named by the test program only
  and unit-used-by-no-unit reports them, which ORM3 never sees. }

interface

/// <summary>The data service classes the fixture registers, in a fixed order.</summary>
/// <returns>TDataService_ORMFIX_SERVER, _ORMFIX_CLIENT, _PLAINFIX_SERVER, _PLAINFIX_CLIENT.</returns>
function RegisteredServices: TArray<TClass>;

implementation

uses
  uORMFIX_SERVER,
  uORMFIX_CLIENT,
  uPLAINFIX_SERVER,
  uPLAINFIX_CLIENT;

function RegisteredServices: TArray<TClass>;
begin
  Result := [TDataService_ORMFIX_SERVER, TDataService_ORMFIX_CLIENT, TDataService_PLAINFIX_SERVER,
    TDataService_PLAINFIX_CLIENT];
end;

end.