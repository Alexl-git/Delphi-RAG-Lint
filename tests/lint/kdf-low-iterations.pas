unit KdfLowIterations;

interface

procedure Run(const P, S: TBytes; Iter: Integer);

implementation

type
  TdxPBKDF2 = class
    class function DeriveKey(const P, S: TBytes; N, L: Integer): TBytes; static;
  end;
  THashBuilder = class
    function BuildForPbkdf2(const S: TBytes; N: Integer): TBytes;
  end;

class function TdxPBKDF2.DeriveKey(const P, S: TBytes; N, L: Integer): TBytes;
begin
  Result := P;
end;

function THashBuilder.BuildForPbkdf2(const S: TBytes; N: Integer): TBytes;
begin
  Result := S;
end;

procedure Run(const P, S: TBytes; Iter: Integer);
var
  B: TBytes;
  H: THashBuilder;
begin
  H := nil;
  B := TdxPBKDF2.DeriveKey(P, S, 1000, 32);  // HIT
  B := TdxPBKDF2.DeriveKey(P, S, 9999, 32);  // HIT
  B := TdxPBKDF2.DeriveKey(P, S, 600000, 32);  // MISS
  B := TdxPBKDF2.DeriveKey(P, S, Iter, 32);  // MISS
  B := TdxPBKDF2.DeriveKey(P, S, 10000, 32);  // MISS
  B := H.BuildForPbkdf2(S, 5000);  // HIT
  B := H.BuildForPbkdf2(S, 100000);  // MISS
  B := H.BuildForPbkdf2(S, Iter);  // MISS
end;

end.
