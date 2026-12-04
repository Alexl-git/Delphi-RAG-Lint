unit EnumRulesNeg;

{ v165 ENUMRULES near misses: no rule may report anything here. }

interface

type
  TVerdict = (vNone, vAccept, vReject);
  TNatural = (nA = 0, nB = 1, nC);
  TPlain = (pA, pB, pC);
  TSub = 0..9;
  TFlagSet = set of TVerdict;
  TTwoConst = type SmallInt;
  TGappy = type SmallInt;
  TLonely = type SmallInt;
  TPlainAlias = TVerdict;
  TLabelText = type string;
  TCastGap = type SmallInt;
  TUnrelated = type SmallInt;

const
  Two_A: TTwoConst = 0;
  Two_B: TTwoConst = 1;
  Gap_A: TGappy = 0;
  Gap_B: TGappy = 5;
  Gap_C: TGappy = 9;
  Dup_A: Integer = 1;
  Dup_B: Integer = 2;
  Dup_C: Integer = 3;
  CastGap_A = SmallInt(0);
  CastGap_B = SmallInt(1);
  CastGap_C = SmallInt(7);
  Other_A = SmallInt(0);
  Other_B = SmallInt(1);
  Other_C = SmallInt(2);
  Txt_A: TLabelText = 'a';
  Txt_B: TLabelText = 'b';
  Txt_C: TLabelText = 'c';

procedure Check(AVerd: TVerdict; ACh: Char; ASub: TSub);

implementation

procedure Check(AVerd: TVerdict; ACh: Char; ASub: TSub);
begin
  if Char(ACh) = 'A' then Exit;
  if AVerd = vAccept then Exit;
  if Ord(AVerd) = 2 then Exit;
  if Char(AVerd) = ACh then Exit;
  AVerd := TVerdict(Ord(ACh));
  ASub := TSub(Ord('A'));
  case ACh of
    'A': Exit;
  end;
  case AVerd of
    vAccept: Exit;
  end;
end;

end.
