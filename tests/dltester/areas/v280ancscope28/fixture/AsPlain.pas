unit AsPlain;

{ IUnknown is the alias of System here: AsStrange has a class of that name, and nobody uses it }

interface

type
  IPlain = interface(IUnknown)
  end;

  IPlainQualified = interface(System.IUnknown)
  end;

  TNoSuchForm = class(System.TForm)
  end;

implementation

end.
