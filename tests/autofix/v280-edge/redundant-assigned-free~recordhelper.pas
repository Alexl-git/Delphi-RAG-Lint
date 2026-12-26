unit Fixture;

{ A record helper with a Free is for no class: the class still has TObject's Free. }

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TPlain = class
    destructor Destroy; override;
  end;

  TNumbers = array of Integer;

  TNumbersHelper = record helper for TNumbers
    procedure Free;
  end;

  TPoint2 = record
    X, Y: Integer;
  end;

  TPoint2Helper = record helper for TPoint2
    procedure Free;
  end;

destructor TPlain.Destroy;
begin
  Writeln('plain gone');
  inherited;
end;

procedure TNumbersHelper.Free;
begin
  Writeln('numbers ', Length(Self));
  Self:= nil;
end;

procedure TPoint2Helper.Free;
begin
  X:= 0;
end;

procedure FixPlainClass(A: TPlain);
begin
  if Assigned(A) then A.Free;
end;

procedure FixFreeAndNil(A: TPlain);
begin
  if A <> nil then FreeAndNil(A);
  Writeln('set: ', A <> nil);
end;

procedure KeepArray(A: TNumbers);
begin
  if A <> nil then A.Free;
end;

procedure Run;
var
  P: TPoint2;
begin
  FixPlainClass(nil);
  FixPlainClass(TPlain.Create);
  FixFreeAndNil(nil);
  FixFreeAndNil(TPlain.Create);
  KeepArray(nil);
  KeepArray([1, 2]);
  P.X:= 1;
  P.Free;
  Writeln(P.X);
end;

end.