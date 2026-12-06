unit uIntf;

interface

type
  IStore = interface
    ['{6B1F6E52-5B0A-4C6E-9B39-0C5D2F7E1A01}']
    function Save(const Obj: TObject): Boolean;
  end;

  IDataSvc<T> = interface(IStore)
    ['{6B1F6E52-5B0A-4C6E-9B39-0C5D2F7E1A02}']
    function Load(const pObj: T): Boolean;
  end;

implementation

end.
