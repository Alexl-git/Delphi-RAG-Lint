unit GTwin;
{ Classes of one name that differ in their type parameters only; the bodies stand in another order than the declarations. }
interface
type
  TBox = class
    procedure Put;
  end;
  TBox<T> = class
    procedure Put;
  end;
  TBox<K; V: class, constructor> = class
    procedure Put;
  end;
  TOut = class
  type
    TIn = class
      procedure Go;
    end;
  end;
  TOut<T> = class
  type
    TIn = class
      procedure Go;
    end;
  end;
procedure One;
procedure Two;
procedure Three;
procedure Four;
procedure Five;
implementation
procedure One; begin Writeln('plain'); end;
procedure Two; begin Writeln('one parameter'); end;
procedure Three; begin Writeln('two parameters'); end;
procedure Four; begin Writeln('inner of plain'); end;
procedure Five; begin Writeln('inner of generic'); end;
procedure TBox.Put;
begin
  One;
end;
procedure TBox<K, V>.Put;
begin
  Three;
end;
procedure TBox<T>.Put;
begin
  Two;
end;
procedure TOut.TIn.Go;
begin
  Four;
end;
procedure TOut<T>.TIn.Go;
begin
  Five;
end;
end.
