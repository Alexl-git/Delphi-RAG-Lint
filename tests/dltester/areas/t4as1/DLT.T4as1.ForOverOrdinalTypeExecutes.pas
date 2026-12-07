unit DLT.T4as1.ForOverOrdinalTypeExecutes;

/// <summary>Twin of run_for_over_ordinal_type_executes.ps1: used-before-assignment treats a for loop over an ordinal TYPE (Low(TGrade)..High(TGrade)) as a guaranteed path, while a for over an open/dynamic array variable stays reportable.</summary>
/// <remarks>Same 4 checks as the runner (2 controls, the fix, the soundness control). The engine is SPAWNED with --rules-dir at the repo rules (as the runner's -RulesDir); lint output is the text form, parsed for used-before-assignment: Local "name". Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_for_over_ordinal_type_executes.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1ForOverOrdinalTypeExecutesTest = class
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
    procedure T1ForOrdinalCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4as1.Common;

procedure TDLT4as1ForOverOrdinalTypeExecutesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1forord');
  try
    Fx.Put('uForOrd.pas', TT4.Ln(['unit uForOrd;', '', 'interface', '', 'type', '  TGrade = (gA, gB, gC);', '', 'procedure PType;',
      'procedure PDyn(const ADyn: array of Integer);', 'procedure PStraight;', 'procedure PUnassigned(Flag: Boolean);', '', 'implementation', '',
      'procedure PType;', 'var', '  G     : TGrade;', '  TallyT: array[TGrade] of Integer;', '  NT    : Integer;', 'begin',
      '  for G := Low(TGrade) to High(TGrade) do TallyT[G] := 0;', '  NT := TallyT[gA];', '  Writeln(NT);', 'end;', '',
      'procedure PDyn(const ADyn: array of Integer);', 'var', '  I    : Integer;', '  SumsD: array[0..2] of Integer;', '  MD   : Integer;', 'begin',
      '  for I := Low(ADyn) to High(ADyn) do SumsD[0] := ADyn[I];', '  MD := SumsD[0];', '  Writeln(MD);', 'end;', '',
      'procedure PStraight;', 'var', '  TallyS: array[TGrade] of Integer;', '  NS    : Integer;', 'begin', '  TallyS[gA] := 0;', '  NS := TallyS[gA];',
      '  Writeln(NS);', 'end;', '', 'procedure PUnassigned(Flag: Boolean);', 'var', '  QCtl: Integer;', '  NQ  : Integer;', 'begin',
      '  if Flag then QCtl := 1;', '  NQ := QCtl;', '  Writeln(NQ);', 'end;', '', 'end.']));
    var Txt: string:= TT4.Go(Fx, ['lint', Fx.P('uForOrd.pas'), '--rules-dir', TDLPaths.Repo('rules')]).Both;
    var Named: string:= '';
    for var M: TMatch in TRegEx.Matches(Txt, 'used-before-assignment: Local "(\w+)"') do
      Named:= Named + ',' + M.Groups[1].Value.ToLower + ',';
    var Det: string:= 'reported: ' + Named;
    FRec.Add('a plainly may-unassigned local IS reported (rule is on)', Named.Contains(',qctl,'), Det);
    FRec.Add('a straight-line element write is not reported (pre-existing)', not Named.Contains(',tallys,'));
    FRec.Add('array written only in for G := Low(TGrade) to High(TGrade) is NOT reported', not Named.Contains(',tallyt,'), Det);
    FRec.Add('array written only in for I := Low(ADyn) to High(ADyn) IS still reported', Named.Contains(',sumsd,'), Det);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1ForOverOrdinalTypeExecutesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1ForOverOrdinalTypeExecutesTest.T1ForOrdinalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ForOrdinalCheck', ['a plainly may-unassigned local IS reported (rule is on)', 'a straight-line element write is not reported (pre-existing)',
    'array written only in for G := Low(TGrade) to High(TGrade) is NOT reported', 'array written only in for I := Low(ADyn) to High(ADyn) IS still reported']);
  TDUnitX.RegisterTestFixture(TDLT4as1ForOverOrdinalTypeExecutesTest);

end.
