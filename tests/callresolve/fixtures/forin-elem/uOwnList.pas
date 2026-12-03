unit uOwnList;

interface

type
  { A project type named like a library list: nothing here is known about it. }
  IReadOnlyList<T> = interface
    function Next: Integer;
  end;

implementation

end.
