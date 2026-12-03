unit EnumRulesPos;

{ v165 ENUMRULES positive fixture: every line marked FIRE must report that rule; nothing else may. }

interface

type
  TVerdict = (vNone, vAccept, vReject);
  TLetterKind = (lkNone, lkA, lkB);
  TTest = (Elem1 = -2, Elem2 = 0, Elem3, Elem4); // FIRE enum-explicit-values-no-rtti
  TFlagKind = (fkNone = 0, fkA = 2, fkB = 4); // FIRE enum-explicit-values-no-rtti
  TFromOne = (foA = 1, foB, foC); // FIRE enum-explicit-values-no-rtti
  TInspLevel = type SmallInt; // FIRE const-group-enum
  TShortLevel = Byte; // FIRE const-group-enum
  TGrade = type SmallInt; // FIRE const-group-enum

const
  TInspLevel_None: TInspLevel = -1;
  TInspLevel_S1: TInspLevel = 0;
  TInspLevel_S2: TInspLevel = 1;
  TInspLevel_S3: TInspLevel = 2;
  SL_Low: TShortLevel = 5;
  SL_Mid: TShortLevel = 6;
  SL_High: TShortLevel = 7;
  TGrade_None = SmallInt(-3);
  TGrade_Low = SmallInt(-2);
  TGrade_Mid = SmallInt(-1);

procedure Check(AVerd: TVerdict; AKind: TLetterKind; ACh: Char);

implementation

procedure Check(AVerd: TVerdict; AKind: TLetterKind; ACh: Char);
begin
  if Char(AVerd) = 'A' then Exit; // FIRE enum-raw-literal
  if #65 <> AnsiChar(AKind) then Exit; // FIRE enum-raw-literal
  if Chr(Ord(AVerd)) = 'R' then Exit; // FIRE enum-raw-literal
  case Char(AKind) of // FIRE enum-raw-literal
    'A': Exit;
    'B': Exit;
  end;
  AVerd := TVerdict(Ord('A')); // FIRE enum-raw-literal
  AVerd := TVerdict(Byte('R')); // FIRE enum-raw-literal
  AKind := TLetterKind(Ord(#66)); // FIRE enum-raw-literal
  if ACh = 'A' then Exit;
end;

end.
