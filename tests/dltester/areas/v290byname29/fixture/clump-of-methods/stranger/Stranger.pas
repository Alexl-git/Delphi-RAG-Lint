unit Stranger;

interface

type
  IAddress = interface
    procedure PrintLabel(const AStreet, ATown, AZip: string);
    function IsComplete(const AStreet, ATown, AZip: string): Boolean;
    function OneLine(const AStreet, ATown, AZip: string): string;
  end;

implementation

end.
