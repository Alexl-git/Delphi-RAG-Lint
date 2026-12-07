unit uPfRec;

interface

type
  TPfRec = record
    public
      RecX: Integer;
  end;

  TPfPacked = packed record
  public
    PackedY: Integer;
  end;

  TPfClass = class
  public
    ClassZ: Integer;
  end;

  TPfObject = object
  public
    ObjectW: Integer;
  end;

implementation

end.
