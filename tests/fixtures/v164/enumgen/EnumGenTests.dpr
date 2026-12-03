program EnumGenTests;

{ v164 ENUMGEN harness: plans candidates.json against Legacy.pas, checks the plan, and writes the generated unit
  GenEnums.pas + GenEnumsTests.pas into the folder given as the second parameter (the runner compiles them next).
  Parameters: <fixture dir> <out dir>. Exit 0 = every check passed. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils
  , System.IOUtils
  , System.StrUtils
  , DRagLint.FieldRepo.EnumGen in '..\..\..\..\src\sql\DRagLint.FieldRepo.EnumGen.pas'
  ;

var
  Failed: Integer = 0;
  Checks: Integer = 0;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  Inc(Checks);
  if pOk then Writeln('  [PASS] ', pName)
  else
  begin
    Inc(Failed);
    Writeln('  [FAIL] ', pName, ' ', pDetail);
  end;
end;

function FindSpec(const pPlan: TEnumGenPlan; const pType: string; out pSpec: TEnumGenSpec): Boolean;
begin
  Result:= False;
  pSpec:= Default(TEnumGenSpec);
  for var LSpec: TEnumGenSpec in pPlan.Specs do
    if LSpec.TypeName = pType then begin pSpec:= LSpec; Exit(True); end;
end;

function SkipReason(const pPlan: TEnumGenPlan; const pId: string): string;
begin
  Result:= '';
  for var LSkip: TEnumGenSkip in pPlan.Skips do
    if LSkip.Identity = pId then Exit(LSkip.Reason);
end;

function IsAscii7Crlf(const pText: string): Boolean;
begin
  Result:= True;
  for var LIdx: Integer:= 1 to Length(pText) do
  begin
    if Ord(pText[LIdx]) > 126 then Exit(False);
    if (pText[LIdx] = #10) and ((LIdx = 1) or (pText[LIdx - 1] <> #13)) then Exit(False);
  end;
end;

var
  FixDir, OutDir, LUnit, LTests: string;
  LPlan: TEnumGenPlan;
  LSpecA, LSpecB: TArray<TEnumGenSpec>;
  LSpec: TEnumGenSpec;
  LExisting: TArray<string>;
  LRaised: Boolean;
begin
  FixDir:= ParamStr(1);
  OutDir:= ParamStr(2);
  Writeln('E4 planning');
  LExisting:= TEnumGen.ScanTypeNames(TFile.ReadAllText(TPath.Combine(FixDir, 'Legacy.pas')));
  Check('Q-1 the legacy scan finds TTktVerd once (enum + helper)', (Length(LExisting) = 1) and (LExisting[0] = 'TTktVerd'), IntToStr(Length(LExisting)));
  LPlan:= TEnumGen.Plan(TFile.ReadAllText(TPath.Combine(FixDir, 'candidates.json')), LExisting);
  Check('P-0 4 enums planned, 5 skipped', (Length(LPlan.Specs) = 4) and (Length(LPlan.Skips) = 5), Format('%d/%d', [Length(LPlan.Specs), Length(LPlan.Skips)]));
  Check('P-1 TStatus: codes A R X are ordinals 65 82 88, members 0..88',
    FindSpec(LPlan, 'TStatus', LSpec) and (LSpec.CodeCount = 3) and (LSpec.MaxOrdinal = 88) and (LSpec.Members[65].Code = 'A')
    and (LSpec.Members[82].Code = 'R') and (LSpec.Members[88].Code = 'X'));
  Check('P-2 TStatus: ordinal 0 is _Undefined, a gap is a filler, captions name the members',
    (LSpec.Members[0].Name = 'Status_Undefined') and (LSpec.Members[1].Name = 'Status_Filler1') and (LSpec.Members[65].Name = 'Status_Active')
    and (LSpec.Members[82].Name = 'Status_Retired') and (LSpec.Members[88].Caption = 'Expired'));
  Check('P-3 the out-of-set database value Z=1 is reported, not added', (Length(LSpec.OutOfSet) = 1) and (LSpec.OutOfSet[0] = 'Z=1'));
  Check('P-4 TKind: integers 1..4, ordinal 0 _Undefined, 5 members',
    FindSpec(LPlan, 'TKind', LSpec) and (LSpec.MaxOrdinal = 4) and (LSpec.Members[0].Kind = gmUndefined) and (LSpec.Members[3].Name = 'Kind_N3'));
  Check('P-5 TLevel: -3..1 are bytes 253 254 255 0 1, exactly 256 members, 0 is a code (no _Undefined)',
    FindSpec(LPlan, 'TLevel', LSpec) and LSpec.HasNegative and (LSpec.MaxOrdinal = 255) and (Length(LSpec.Members) = 256)
    and (LSpec.Members[0].Kind = gmCode) and (LSpec.Members[253].Code = '-3') and (LSpec.Members[255].Name = 'Level_M1') and (LSpec.Members[2].Kind = gmFiller));
  Check('P-6 TSign: non-alnum codes C43 / C45, a and A differ only by case -> second name gets the ordinal',
    FindSpec(LPlan, 'TSign', LSpec) and (LSpec.Members[43].Name = 'Sign_C43') and (LSpec.Members[65].Name = 'Sign_A') and (LSpec.Members[97].Name = 'Sign_a_97'),
    LSpec.Members[Length(LSpec.Members) - 1].Name);
  Check('S-1 FMode: a multi-character code needs an owner map', Pos('not one character', SkipReason(LPlan, 'SYM:Orders.TOrder.FMode')) > 0, SkipReason(LPlan, 'SYM:Orders.TOrder.FMode'));
  Check('S-2 VERDICT: existing TTktVerd is skipped, not regenerated', Pos('already exists', SkipReason(LPlan, 'FIELD:VERDICT')) > 0, SkipReason(LPlan, 'FIELD:VERDICT'));
  Check('S-3 NOTE: low confidence', SkipReason(LPlan, 'FIELD:NOTE') = 'low confidence');
  Check('S-4 BIGCODE: 300 does not fit a byte', Pos('does not fit a byte', SkipReason(LPlan, 'FIELD:BIGCODE')) > 0, SkipReason(LPlan, 'FIELD:BIGCODE'));
  Check('S-5 CLASH: -1 and 255 share byte 255', Pos('share the byte 255', SkipReason(LPlan, 'FIELD:CLASH')) > 0, SkipReason(LPlan, 'FIELD:CLASH'));
  LRaised:= False;
  try
    TEnumGen.Plan('{"format":"other/1"}', nil);
  except
    on EEnumGenError do LRaised:= True;
  end;
  Check('P-7 a wrong format tag raises EEnumGenError', LRaised);
  Check('P-8 the summary names the out-of-set value and a skip', (Pos('OUT OF SET', TEnumGen.Summary(LPlan)) > 0) and (Pos('skipped FIELD:NOTE', TEnumGen.Summary(LPlan)) > 0));

  Writeln('E4 generation');
  LUnit:= TEnumGen.GenerateUnit('GenEnums', LPlan.Specs);
  LTests:= TEnumGen.GenerateTests('GenEnums', LPlan.Specs);
  Check('G-1 both outputs are 7-bit ASCII with CRLF only', IsAscii7Crlf(LUnit) and IsAscii7Crlf(LTests));
  Check('G-2 the unit has no explicit enum value', Pos('Status_Active =', LUnit) = 0);
  Check('G-3 the unit declares EEnumRange once and a helper per enum', (Pos('EGenEnumsEnumRange = class', LUnit) > 0) and (Pos('TStatusHelper = record helper for TStatus', LUnit) > 0)
    and (Pos('TLevelHelper = record helper for TLevel', LUnit) > 0));
  Check('G-4 TTktVerd is not generated', Pos('TTktVerd', LUnit) = 0);
  Check('G-5 DocInsight on the enum and the helper', (Pos('/// <summary>Closed code set of FIELD:STATUS', LUnit) > 0) and (Pos('/// <exception cref="EGenEnumsEnumRange">', LUnit) > 0));
  TFile.WriteAllText(TPath.Combine(OutDir, 'GenEnums.pas'), LUnit, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(OutDir, 'GenEnumsTests.pas'), LTests, TEncoding.ASCII);
  { INT-FIX-A: two generated units in one uses list declare two DISTINCT range exceptions (one per unit) }
  LSpecA:= nil;
  LSpecB:= nil;
  for LSpec in LPlan.Specs do
  begin
    if LSpec.TypeName = 'TStatus' then LSpecA:= [LSpec];
    if LSpec.TypeName = 'TLevel' then LSpecB:= [LSpec];
  end;
  Check('G-6 the exception name is per unit', (TEnumGen.RangeExcName('GenEnumsA') = 'EGenEnumsAEnumRange')
    and (TEnumGen.RangeExcName('Orm3.Enums') = 'EOrm3EnumsEnumRange') and (TEnumGen.RangeExcName('A') <> TEnumGen.RangeExcName('B')));
  Check('G-7 two units: each declares only its own exception class',
    (Length(LSpecA) = 1) and (Length(LSpecB) = 1)
    and (Pos('EGenEnumsAEnumRange = class', TEnumGen.GenerateUnit('GenEnumsA', LSpecA)) > 0)
    and (Pos('EGenEnumsBEnumRange = class', TEnumGen.GenerateUnit('GenEnumsB', LSpecB)) > 0)
    and (Pos('EEnumRange', TEnumGen.GenerateUnit('GenEnumsA', LSpecA) + TEnumGen.GenerateTests('GenEnumsA', LSpecA)) = 0));
  TFile.WriteAllText(TPath.Combine(OutDir, 'GenEnumsA.pas'), TEnumGen.GenerateUnit('GenEnumsA', LSpecA), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(OutDir, 'GenEnumsB.pas'), TEnumGen.GenerateUnit('GenEnumsB', LSpecB), TEncoding.ASCII);
  Writeln(IfThen(Failed = 0, 'PASS', 'FAIL'), ' (', Checks, ' checks)');  if Failed > 0 then ExitCode:= 1;
end.
