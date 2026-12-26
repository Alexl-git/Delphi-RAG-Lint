unit uIntrinsics;

interface

type
  TDigits = set of 0..9;

  TLog = class
    procedure Writeln(out ALine: Integer);
    procedure Fill;
  end;

procedure Shown;
procedure Texts;
procedure Counted;
procedure Sets;
procedure Pointers;
procedure Filled;

implementation

uses
  System.SysUtils;

procedure TLog.Writeln(out ALine: Integer);
begin
  ALine := 1;
end;

{ a method of the name of a compiler routine fills its argument }
procedure TLog.Fill;
var
  Line: Integer;
begin
  Writeln(Line);
  System.Writeln(Line);
end;

procedure Shown;
var
  Never, Wide, Good: Integer;
begin
  Good := 1;
  System.Write(Good);
  Write('total ', Never); // HIT
  Write(Wide:8); // HIT
  Write(Good);
end;

procedure Texts;
var
  Number, Value, Code: Integer;
  Text: string;
begin
  Str(Number, Text); // HIT
  Val(Text, Value, Code);
  if Code = 0 then Write(Value);
end;

procedure Counted;
var
  Total, Rest, Step, Start: Integer;
begin
  Start := 0;
  Inc(Total); // HIT
  Dec(Rest, 2); // HIT
  Inc(Start, Step); // HIT
  Inc(Start);
end;

procedure Sets;
var
  Digits, Known: TDigits;
begin
  Known := [];
  Include(Digits, 1); // HIT
  Exclude(Known, 1);
end;

procedure Pointers;
var
  Block: PInteger;
  Item: TObject;
  Held: TObject;
begin
  New(Block);
  Dispose(Block);
  Held := nil;
  FreeAndNil(Held);
  FreeAndNil(Item); // HIT
end;

procedure Filled;
var
  Line: string;
  Number: Integer;
begin
  Readln(Number);
  Write(Number);
  Readln(Line);
end;

end.