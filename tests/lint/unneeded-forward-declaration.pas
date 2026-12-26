unit UnneededForwardDeclaration;

interface

type
  TNode = class;

  TNode = class
  end;

  TNeeded = class;

  TUser = class
    FOther: TNeeded;
  end;

  TNeeded = class
  end;

  IData<T> = interface;

  IData = interface
  end;

  IData<T> = interface(IData)
  end;

  IWhen<T> = interface;

  TWhenUser = class
    FWhen: IWhen<Integer>;
  end;

  IWhen<T> = interface
  end;

implementation

end.
