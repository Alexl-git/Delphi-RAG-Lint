unit DLT.V230dataclump23.OneFinding;

/// <summary>2.3 DATACLUMP23: data-clump reports ONE finding per anchor routine (a routine group that shares 4+
/// parameters is also several 3-parameter groups; each used to be a finding at the same line), and
/// enum-explicit-values-no-rtti reports one finding per declaration.</summary>
/// <remarks>Fixtures are written into the scratch folder, indexed, and linted with `lint-all --rule`. Controls: two
/// clumps with different anchors stay two findings; one finding per enum declaration. Category v230dataclump23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One finding per site (DATACLUMP23).</summary>
  [TestFixture]
  [Category('v230dataclump23')]
  TDLV230dataclump23OneFindingTest = class
  strict private
    FFx: TC4Fx;
    function Lint(const pName, pRule: string; const pUnit: string): TArray<string>;
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>RED before the fix: an overload pair sharing 4 parameters is one clump finding, not several.</summary>
    [Test] procedure OverloadPairIsOneFinding;
    /// <summary>CONTROL: two distinct clumps with different anchors stay two findings.</summary>
    [Test] procedure TwoDistinctClumpsStayTwo;
    /// <summary>CONTROL: the single-clump finding still names the parameters.</summary>
    [Test] procedure SingleClumpStillReported;
    /// <summary>CONTROL: one enum-explicit-values finding per declaration.</summary>
    [Test] procedure EnumExplicitOnePerDeclaration;
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T4as5.Common;

const
  CRoutineDecl = '(pLeft: Integer; pTop: Integer; pWidth: Integer; pHeight: Integer)';
  CRoutine3 = '(pLeft: Integer; pTop: Integer; pWidth: Integer)';
  CRoutineB3 = '(pAlpha: Integer; pBeta: Integer; pGamma: Integer)';

function TDLV230dataclump23OneFindingTest.Lint(const pName, pRule, pUnit: string): TArray<string>;
begin
  FFx.Put(pName + '\' + pName + '.pas', pUnit);
  var Db: string:= FFx.P(pName + '.sqlite');
  var Ix: TDLProcResult:= TT45.Go(FFx, ['index', FFx.P(pName), '--db', Db]);
  Assert.AreEqual(0, Ix.ExitCode, 'index exits 0');
  var R: TDLProcResult:= TT45.Go(FFx, ['lint-all', '--db', Db, '--library-db', 'none', '--rule', pRule]);
  Result:= nil;
  for var L: string in R.StdOut.Split([#10]) do
    if L.Contains('] ' + pRule + ':') then
      Result:= Result + [L.Trim];
end;

procedure TDLV230dataclump23OneFindingTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v230dataclump23');
end;

procedure TDLV230dataclump23OneFindingTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV230dataclump23OneFindingTest.OverloadPairIsOneFinding;
begin
  var Src: string:= TT45.Ln(['unit OvPair;', 'interface',
    'procedure Draw' + CRoutine3 + '; overload;',
    'procedure Draw' + CRoutineDecl + '; overload;',
    'procedure Move2' + CRoutineDecl + ';',
    'procedure Zed' + CRoutineDecl + ';',
    'implementation',
    'var GSink: Integer;',
    'procedure Draw' + CRoutine3 + '; begin GSink:= pLeft + pTop + pWidth; end;',
    'procedure Draw' + CRoutineDecl + '; begin GSink:= pLeft - pTop - pWidth - pHeight; end;',
    'procedure Move2' + CRoutineDecl + '; begin GSink:= pLeft * pTop * pWidth * pHeight; end;',
    'procedure Zed' + CRoutineDecl + '; begin GSink:= pLeft - pTop + pWidth - pHeight; end;',
    'end.']);
  var F: TArray<string>:= Lint('ovpair', 'data-clump', Src);
  Assert.IsTrue(Length(F) = 1, 'one finding for the anchor routine: ' + string.Join(' | ', F));
end;

procedure TDLV230dataclump23OneFindingTest.TwoDistinctClumpsStayTwo;
begin
  var Src: string:= TT45.Ln(['unit TwoClumps;', 'interface',
    'procedure AlphaBox' + CRoutine3 + ';',
    'procedure BetaBox' + CRoutine3 + ';',
    'procedure GammaBox' + CRoutine3 + ';',
    'procedure ZetaBox' + CRoutineB3 + ';',
    'procedure EtaBox' + CRoutineB3 + ';',
    'procedure ThetaBox' + CRoutineB3 + ';',
    'implementation',
    'var GSink: Integer;',
    'procedure AlphaBox' + CRoutine3 + '; begin GSink:= pLeft + pTop + pWidth; end;',
    'procedure BetaBox' + CRoutine3 + '; begin GSink:= pLeft - pTop - pWidth; end;',
    'procedure GammaBox' + CRoutine3 + '; begin GSink:= pLeft * pTop * pWidth; end;',
    'procedure ZetaBox' + CRoutineB3 + '; begin GSink:= pAlpha + pBeta + pGamma; end;',
    'procedure EtaBox' + CRoutineB3 + '; begin GSink:= pAlpha - pBeta - pGamma; end;',
    'procedure ThetaBox' + CRoutineB3 + '; begin GSink:= pAlpha * pBeta * pGamma; end;',
    'end.']);
  var F: TArray<string>:= Lint('twoclumps', 'data-clump', Src);
  Assert.IsTrue(Length(F) = 2, string.Join(' | ', F));
end;

procedure TDLV230dataclump23OneFindingTest.SingleClumpStillReported;
begin
  var Src: string:= TT45.Ln(['unit OneClump;', 'interface',
    'procedure AlphaBox' + CRoutine3 + ';',
    'procedure BetaBox' + CRoutine3 + ';',
    'procedure GammaBox' + CRoutine3 + ';',
    'implementation',
    'var GSink: Integer;',
    'procedure AlphaBox' + CRoutine3 + '; begin GSink:= pLeft + pTop + pWidth; end;',
    'procedure BetaBox' + CRoutine3 + '; begin GSink:= pLeft - pTop - pWidth; end;',
    'procedure GammaBox' + CRoutine3 + '; begin GSink:= pLeft * pTop * pWidth; end;',
    'end.']);
  var F: TArray<string>:= Lint('oneclump', 'data-clump', Src);
  Assert.IsTrue(Length(F) = 1, 'one finding');
  Assert.IsTrue(F[0].Contains('pleft: integer'), F[0]);
end;

procedure TDLV230dataclump23OneFindingTest.EnumExplicitOnePerDeclaration;
begin
  var Src: string:= TT45.Ln(['unit EnGap;', 'interface', 'type',
    '  TGap = (gA = 1, gB = 5, gC = 9);',
    '  TFlag = (fA = 1, fB = 2, fC = 4);',
    'implementation', 'end.']);
  var F: TArray<string>:= Lint('engap', 'enum-explicit-values-no-rtti', Src);
  Assert.IsTrue(Length(F) = 2, string.Join(' | ', F));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230dataclump23OneFindingTest);

end.
