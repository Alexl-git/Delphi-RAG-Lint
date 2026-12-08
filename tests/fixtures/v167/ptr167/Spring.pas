unit Spring;

{ 1.67 PTR167 fixture: the Spring4D shape (C:\Projects\spring4d\Source\Base\Spring.pas:2540) -- a PROJECT unit
  that declares a GENERIC record named Pointer<T>. The built-in type Pointer is not this type, not even in this
  unit (Touch, marker S1). Cardinal<T> is a second generic named like a built-in; TBox<T> is the generic twin of
  the non-generic Twins.TBox. }

interface

type
  Pointer<T> = record
    Value: T;
  end;

  Cardinal<T> = record
    Value: T;
  end;

  TBox<T> = record
    Value: T;
  end;

procedure Touch(Q: Pointer); // S1 a bare Pointer in the unit that declares Pointer<T>

implementation

procedure Touch(Q: Pointer);
begin
end;

end.
