unit Flows;

interface

type
  TFlow = class
    procedure Flush;
  end;

  TFileFlow = class(TFlow)
    procedure Lock;
  end;

  TDeepFlow = class(TFileFlow)
    procedure Mark;
  end;

  IRow = interface
  end;

  IRow<T> = interface(IRow)
  end;

  TLink<K, V> = record
    procedure Reset;
  end;

  TWalker<T> = class
    function GetCurrent: T;
    property Current: T read GetCurrent;
  end;

  TBook<K, V> = class
    function GetItem(const AKey: K): V;
    function GetEnumerator: TWalker<TLink<K, V>>;
    property Items[const AKey: K]: V read GetItem; default;
  end;

implementation

end.