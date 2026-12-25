unit Fixture;

{ Procedures named Fix.. must be rewritten by a plain --fix, FixLib.. only with the platform library, Keep.. never. }

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Classes;

type
  TOdd = class
  end;
  TRaiser = class
  private
    function GetValue: Integer;
  public
    property Value: Integer read GetValue;
  end;
  ITell = interface
  end;
  TTell = class(TInterfacedObject, ITell)
    destructor Destroy; override;
  end;

function TRaiser.GetValue: Integer;
begin
  raise TOdd.Create;
end;

destructor TTell.Destroy;
begin
  inherited;
  raise TOdd.Create;
end;

procedure RaiseOdd;
begin
  raise TOdd.Create;
end;

procedure FixConversion(const S: string);
var
  N: Integer;
begin
  N:= 0;
  try
    N:= StrToInt(S);
  except
    Writeln('no number');
  end;
  Writeln(N);
end;

procedure FixDivision(A, B: Integer);
var
  N: Integer;
begin
  N:= -1;
  try
    if B <> 5 then N:= A div B;
  except
    Writeln('no division');
  end;
  Writeln(N);
end;

procedure FixRaiseOfAnException;
begin
  try
    raise Exception.Create('x');
  except
    Writeln('caught');
  end;
end;

procedure FixOwnList;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    try
      L.LoadFromFile('no such file');
    except
      Writeln('no file');
    end;
  finally
    L.Free;
  end;
end;

procedure KeepCallOfARoutine;
begin
  try
    try
      RaiseOdd;
    except
      Writeln('caught the odd one');
    end;
  except
    Writeln('outer');
  end;
end;

procedure KeepRaiseOfNoException;
begin
  try
    try
      raise TOdd.Create;
    except
      Writeln('caught 1');
    end;
  except
    Writeln('outer 1');
  end;
end;

procedure KeepProperty(R: TRaiser);
var
  N: Integer;
begin
  N:= 0;
  try
    try
      N:= R.Value;
    except
      Writeln('caught 2');
    end;
  except
    Writeln('outer 2');
  end;
  Writeln(N);
end;

procedure KeepReleaseOfAnInterface;
var
  T: ITell;
begin
  T:= TTell.Create;
  try
    try
      T:= nil;
    except
      Writeln('caught 3');
    end;
  except
    Writeln('outer 3');
  end;
end;

procedure KeepRaiseInANestedRoutine;

  procedure Odd2;
  begin
    raise TOdd.Create;
  end;

begin
  try
    try
      Odd2();
    except
      Writeln('caught 4');
    end;
  except
    Writeln('outer 4');
  end;
end;

procedure KeepRaiseOfAVariable;
var
  O: TObject;
begin
  O:= TOdd.Create;
  try
    try
      raise O;
    except
      Writeln('caught 5');
    end;
  except
    Writeln('outer 5');
  end;
end;

function OddCompare(List: TStringList; Index1, Index2: Integer): Integer;
begin
  raise TOdd.Create;
end;

procedure KeepCallbackOfAList;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    try
      try
        L.Add('b');
        L.Add('a');
        L.CustomSort(OddCompare);
      except
        Writeln('caught 6');
      end;
    except
      Writeln('outer 6');
    end;
  finally
    L.Free;
  end;
end;

procedure Run;
var
  R: TRaiser;
begin
  FixConversion('12');
  FixConversion('twelve');
  FixDivision(4, 0);
  FixDivision(4, 2);
  FixRaiseOfAnException;
  FixOwnList;
  KeepCallOfARoutine;
  KeepRaiseOfNoException;
  R:= TRaiser.Create;
  try
    KeepProperty(R);
  finally
    R.Free;
  end;
  KeepReleaseOfAnInterface;
  KeepRaiseInANestedRoutine;
  KeepRaiseOfAVariable;
  KeepCallbackOfAList;
end;

end.