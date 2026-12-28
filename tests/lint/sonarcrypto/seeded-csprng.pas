unit seededcsprng;

// Fixture of rule seeded-csprng: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

const
  FIXED_SEED = 12345;
  SEED_TEXT = 'constant seed';
  SEED_EXPR = 3 * 7;

procedure Seed(lRng: TRandomStream; lGen: TSecureRandom; const pEntropy: TBytes; pSeed: Int64; var Opts: TVerifyOptions; var pOptions: TSampleOptions;
  pReplicas: TReplicaSet; pPlant: TPlant; pSource: TkbmRandomPCG);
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
  lRng.Seed := FIXED_SEED;  {FIRE}
  lGen.SetSeed(FIXED_SEED);  {FIRE}
  RandomSeed(SEED_TEXT, 13);  {FIRE}
  RAND_seed(PAnsiChar(SEED_TEXT), 13);  {FIRE}
  lGen.SetSeed(SEED_EXPR);
  lGen.SetSeed(BUFFER_SIZE_UNKNOWN);
  lRng.Seed := Length(pEntropy);
  lRng.Randomize;
  Opts.Seed := FIXED_SEED;
  Opts.Seed := 7;
  pOptions.Seed := FIXED_SEED;
  { 2.11: a seed that is no start value of a random generator }
  pReplicas.AddSeed('localhost:27017');
  pPlant.Seed := 5;
  pPlant.Seed := FIXED_SEED;
  pPlant.SetSeed(FIXED_SEED);
  FState.Seed := 0;
  { the name says it where the type does not, and the type where the name does not }
  FRandom.Seed := 1;  {FIRE}
  FRandom.SetSeed(FIXED_SEED);  {FIRE}
  pSource.Seed := 1;  {FIRE}
  pSource.Seed := FIXED_SEED;  {FIRE}
end;

end.
