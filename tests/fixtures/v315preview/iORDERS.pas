unit iORDERS;

interface

type
  ImcORDERS = interface
    ['{5E2F7C61-3A0B-4C54-9C0A-7D1D2B6E9A10}']
    function getTITLE: string;
    procedure setTITLE(const Value: string);
    property TITLE: string read getTITLE write setTITLE;
  end;

implementation

end.
