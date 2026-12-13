unit Spring;

{ EXT169 COPY-PTR fixture: the Spring4D shape (C:\Projects\spring4d\Source\Base\Spring.pas:2540) -- a PROJECT unit
  that declares a GENERIC record named Pointer<T>. The built-in type Pointer is not this type. }

interface

type
  Pointer<T> = record
    Value: T;
  end;

implementation

end.