unit type_name_suffix;

{ type-name-suffix (1.67 RC-P, PRO-GAPS P3.1): an attribute class (direct parent named *Attribute)
  should be named *Attribute, a helper type *Helper. Lines marked FIRE must report; every other
  declaration must stay silent. }

interface

uses
  System.Generics.Collections;

type
  TMyBase = class
  end;

  // BAD: attribute class without the Attribute suffix
  TMark = class(TCustomAttribute)             // FIRE
  end;

  // BAD: record helper without the Helper suffix
  TStrX = record helper for string            // FIRE
  end;

  // BAD: class helper without the Helper suffix
  TObjX = class helper for TObject            // FIRE
  end;

  // BAD: qualified parent name
  TQualMark = class(System.TCustomAttribute)  // FIRE
  end;

  // GOOD
  TMarkAttribute = class(TCustomAttribute)
  end;

  // BAD: descends from an attribute class whose own name ends in Attribute
  TSubMark = class(TMarkAttribute)            // FIRE
  end;

  TStringXHelper = record helper for string
  end;

  TObjectXHelper = class helper for TObject
  end;

  // GOOD: the suffix test ignores case
  TLowerattribute = class(TCustomAttribute)
  end;

  // NEAR-MISS: parent is not an attribute
  TFoo = class(TMyBase)
  end;

  // NEAR-MISS: a generic list OF attributes is not an attribute class
  TListAttr = TList<TCustomAttribute>;

  // NEAR-MISS: only the FIRST parent is the ancestor; a second one is an interface
  TBar = class(TInterfacedObject, IInterface)
  end;

  // NEAR-MISS: metaclass of an attribute
  TMarkClass = class of TCustomAttribute;

  // NEAR-MISS: forward declaration
  TLater = class;

  TLater = class(TMyBase)
  end;

implementation

end.