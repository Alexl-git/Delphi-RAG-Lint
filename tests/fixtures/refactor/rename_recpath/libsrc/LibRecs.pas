unit LibRecs;

// NOT part of the project: the miniature platform library of retired runner run_rename_recpath.

interface

type
  TLibPoint = record
    X: Integer;
    Y: Integer;
  end;

  TLibShape = record
    Pts: array[0..1] of TLibPoint;
  end;

implementation

end.