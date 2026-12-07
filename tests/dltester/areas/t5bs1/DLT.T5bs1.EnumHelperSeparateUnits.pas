unit DLT.T5bs1.EnumHelperSeparateUnits;

/// <summary>Twin of tests\lint-project\enum-helper-separate-units\run_enum_helper_separate_units.ps1: enum-helper-separate-units fires (lint-all and lint-project) when an enum and its helper live in different units and names both, stays silent for a same-unit pair, ignores an unrelated same-named enum (symbol-id match), is registered ON by default in the rules catalog and fires on a bare run.</summary>
/// <remarks>17 Checks -> 17 tests. The refactor fixtures (tests\\refactor\\fixtures\\enumhelper) are copied to three scratch folders. The runner's message checks run only when a finding exists; the twin fails them when none does (never vacuous). Spawned engine. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_enum_helper_separate_units.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1EnumHelperSeparateUnitsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1EnumHelperSeparateUnitsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULE = 'enum-helper-separate-units';
  FIXTURES = 'tests\refactor\fixtures\enumhelper';
  IDS: array[0..16] of string = ('lint-all: cross-unit fixture FIRES enum-helper-separate-units', 'lint-all: message names the helper unit (ModeHelperUnit)',
    'lint-all: message names the enum unit (Mode)', 'lint-all: message names the helper type (TModeHelper)', 'lint-all: message names the enum type (TMode)',
    'lint-project: cross-unit fixture FIRES enum-helper-separate-units', 'lint-all: same-unit fixture -> NO enum-helper-separate-units finding',
    'lint-project: same-unit fixture -> NO enum-helper-separate-units finding', 'lint-all: genuine TMode/TModeHelper pair still FIRES (identity match preserved)',
    'lint-all: unrelated ModeUnrelated.pas TMode produces NO finding (symbol-id match kills the FP)', 'lint-all: exactly 1 finding total (genuine pair only, no FP duplicate)',
    'lint-project: unrelated ModeUnrelated.pas TMode produces NO finding', 'lint-project: exactly 1 finding total (genuine pair only, no FP duplicate)',
    'catalog: enum-helper-separate-units is registered', 'catalog: enum-helper-separate-units is ON by default (default_enabled=true)',
    'BARE lint-all (no config/disable) FIRES enum-helper-separate-units (ON by default at runtime)', 'BARE lint-project (no config/disable/--rule) FIRES enum-helper-separate-units (ON by default at runtime)');

/// <summary>Copies named fixture files of the enumhelper folder into a scratch subfolder.</summary>
procedure Put(pFx: TC4Fx; const pSub: string; const pNames: array of string);
begin
  for var N: string in pNames do
    TT5.Stage(pFx, FIXTURES, pSub, N);
end;

/// <summary>Findings of the rule from lint-all or lint-project on a DB.</summary>
function Hits(pFx: TC4Fx; const pVerb, pDb: string): TArray<TTwinFind>;
begin
  Result:= TT5.OfRule(TT3.Finds(pFx, [pVerb, '--db', pDb]), RULE);
end;

/// <summary>Whether a message matches a pattern, false for no finding.</summary>
function MsgHas(const pSet: TArray<TTwinFind>; const pRx: string): Boolean;
begin
  Result:= (Length(pSet) > 0) and C4Rx(pSet[0].Msg, pRx);
end;

/// <summary>Number of findings whose message matches.</summary>
function CountMsg(const pSet: TArray<TTwinFind>; const pRx: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pSet do
    if C4Rx(F.Msg, pRx) then
      Inc(Result);
end;

procedure TDLT5bs1EnumHelperSeparateUnitsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1enumhelper');
  try
    Put(Fx, 'cross', ['Mode.pas', 'ModeHelperUnit.pas']);
    var CrossDb: string:= Fx.P('cross.sqlite');
    TT3.Go(Fx, ['index', Fx.P('cross'), '--db', CrossDb]);
    var CrossAll: TArray<TTwinFind>:= Hits(Fx, 'lint-all', CrossDb);
    FRec.Add(IDS[0], Length(CrossAll) >= 1);
    FRec.Add(IDS[1], MsgHas(CrossAll, 'ModeHelperUnit'));
    FRec.Add(IDS[2], MsgHas(CrossAll, '\bMode\b'));
    FRec.Add(IDS[3], MsgHas(CrossAll, 'TModeHelper'));
    FRec.Add(IDS[4], MsgHas(CrossAll, 'TMode'));
    FRec.Add(IDS[5], Length(Hits(Fx, 'lint-project', CrossDb)) >= 1);
    Put(Fx, 'same', ['already_has_helper.pas']);
    var SameDb: string:= Fx.P('same.sqlite');
    TT3.Go(Fx, ['index', Fx.P('same'), '--db', SameDb]);
    FRec.Add(IDS[6], Length(Hits(Fx, 'lint-all', SameDb)) = 0);
    FRec.Add(IDS[7], Length(Hits(Fx, 'lint-project', SameDb)) = 0);
    Put(Fx, 'fp', ['Mode.pas', 'ModeHelperUnit.pas', 'ModeUnrelated.pas']);
    var FpDb: string:= Fx.P('fp.sqlite');
    TT3.Go(Fx, ['index', Fx.P('fp'), '--db', FpDb]);
    var FpAll: TArray<TTwinFind>:= Hits(Fx, 'lint-all', FpDb);
    FRec.Add(IDS[8], CountMsg(FpAll, '\bMode\.pas\b|\bMode\b') >= 1);
    FRec.Add(IDS[9], CountMsg(FpAll, 'ModeUnrelated') = 0);
    FRec.Add(IDS[10], Length(FpAll) = 1, IntToStr(Length(FpAll)) + ' finding(s)');
    var FpProj: TArray<TTwinFind>:= Hits(Fx, 'lint-project', FpDb);
    FRec.Add(IDS[11], CountMsg(FpProj, 'ModeUnrelated') = 0);
    FRec.Add(IDS[12], Length(FpProj) = 1, IntToStr(Length(FpProj)) + ' finding(s)');
    var Reg: Boolean:= False;
    var OnByDefault: Boolean:= False;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['rules', '--json']).StdOut);
    try
      var Rs: TJSONValue:= (if J = nil then nil else J.FindValue('rules'));
      if Rs is TJSONArray then
        for var E: TJSONValue in TJSONArray(Rs) do
          if C4Str(E, 'id') = RULE then
          begin
            Reg:= True;
            OnByDefault:= E.FindValue('default_enabled') is TJSONTrue;
          end;
    finally
      J.Free;
    end;
    FRec.Add(IDS[13], Reg);
    FRec.Add(IDS[14], OnByDefault);
    FRec.Add(IDS[15], Length(Hits(Fx, 'lint-all', CrossDb)) >= 1);
    FRec.Add(IDS[16], Length(Hits(Fx, 'lint-project', CrossDb)) >= 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1EnumHelperSeparateUnitsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1EnumHelperSeparateUnitsTest.T1EnumHelperSeparateUnitsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1EnumHelperSeparateUnitsCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT5bs1EnumHelperSeparateUnitsTest);

end.
