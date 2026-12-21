unit DLT.Area.V220f23c;

/// <summary>Area manifest "v220f23c": move-member slice 3 -- a class member moved to a class of ANOTHER unit: pull-up
/// across units (the body leaves its unit) and delegate across units, the uses entries the target unit gains
/// (interface or implementation, cycle checked), what it cannot see, visibility refused or widened with
/// --widen-visibility, --apply with and without the compile gate, the MCP tool.</summary>

interface

implementation

uses
  DLT.V220f23c.CrossUnit;

end.