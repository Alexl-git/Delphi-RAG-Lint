unit uX2Use;

interface

procedure Run(const N: string; Ch: Char);

implementation

uses
  X2.Lib.Strs, uX2Enc;

type
  TX2Rec = record
    Lib: Integer;
  end;

procedure Run(const N: string; Ch: Char);
var
  E: TX2Enc;
  Rec: TX2Rec;
  B: array[0..3] of Byte;
  I: Integer;
begin
  E:= TX2Enc.Create;
  I:= X2.Lib.Strs.X2Cmp(1, 2);
  I:= I + E.GetBytes('A=' + N + '|');
  I:= I + E.GetBytes('abc');
  I:= I + E.GetBytes(Ch);
  I:= I + E.Put('a' + N);
  I:= I + E.Take('b' + N);
  I:= I + System.Length(N);
  System.FillChar(B, SizeOf(B), 0);
  I:= I + Rec.Lib;
  I:= I + System.NotAnIntrinsicX2(N);
  Rec.Lib:= I;
  E.Free;
end;

end.
