unit seededcsprng;

// Fixture of rule seeded-csprng: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

procedure Seed(lRng: TRandomStream; lGen: TSecureRandom; const pEntropy: TBytes; pSeed: Int64);
begin
  RAND_seed(PAnsiChar('0123456789abcdef'), 16);  {FIRE}
  RAND_add(PAnsiChar('fixed'), 5, 5.0);  {FIRE}
  RandomSeed('constant seed', 13);  {FIRE}
  lRng.Seed := 12345;  {FIRE}
  lGen.SetSeed(42);  {FIRE}
  RAND_seed(@pEntropy[0], Length(pEntropy));
  RAND_add(@pEntropy[0], Length(pEntropy), 32.0);
  RandomSeed;
  lRng.Seed := pSeed;
  lGen.SetSeed(pSeed);
  lRng.Randomize;
end;

end.
