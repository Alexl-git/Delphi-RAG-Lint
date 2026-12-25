unit OldOle;

interface

type
  IStorageLike = class
  public
    function AddRef: Integer; virtual; abstract;
    function Commit: Integer; virtual; abstract;
  end;

implementation

end.
