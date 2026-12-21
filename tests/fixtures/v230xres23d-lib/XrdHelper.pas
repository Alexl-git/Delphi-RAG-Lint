unit XrdHelper;

{ 2.3 XRES23D fixture: a project class helper with generic methods for the library TArray. }

interface

uses
  System.Generics.Collections;

type
  TXrdArrayHelper = class helper for TArray
  public
    class function Add<T>(var Values: TArray<T>; Item: T): Integer; static;
    class procedure Drop<T>(var Values: TArray<T>; Index: Integer); static;
    class procedure Hello; static;
    class function Contains<T>(const Values: TArray<T>; Item: T): Boolean; static;
  end;

  TXrdUtil = class
  public
    class function Pick<T>(const A: TArray<T>): T; static;
  end;

implementation

class function TXrdArrayHelper.Add<T>(var Values: TArray<T>; Item: T): Integer;
begin
  Result:= Length(Values);
  SetLength(Values, Result + 1);
  Values[Result]:= Item;
end;

class procedure TXrdArrayHelper.Drop<T>(var Values: TArray<T>; Index: Integer);
begin
  Delete(Values, Index, 1);
end;

class procedure TXrdArrayHelper.Hello;
begin
end;

class function TXrdArrayHelper.Contains<T>(const Values: TArray<T>; Item: T): Boolean;
begin
  Result:= False;
end;

class function TXrdUtil.Pick<T>(const A: TArray<T>): T;
begin
  Result:= A[0];
end;

end.
