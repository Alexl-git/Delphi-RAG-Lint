unit DLT.V169lintfp2.RoutineBodies;

/// <summary>1.69 LINT-FP2: duplicate-global-decl says "identical" of two routines only when their bodies were compared
/// (ORM3 DarkModeIsEnabled: one header in two units, the bodies never looked at).</summary>
/// <remarks>Every name must still be reported; only the verdict in the message changes. Category v169lintfp2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>One index of four units, one test per verdict.</summary>
  [TestFixture]
  [Category('v169lintfp2')]
  TDLV169LintFp2RoutineBodiesTest = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function MsgOf(const pName: string): string;
    procedure IsIdentical(const pName: string);
    procedure IsUnproven(const pName: string);
  public
    /// <summary>Writes the units, indexes them and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: equal bodies (comments, case and spacing apart) are identical.</summary>
    [Test] procedure SameBody_Identical;
    /// <summary>One header, two bodies: reported, never called identical.</summary>
    [Test] procedure OtherBody_NotProven;
    /// <summary>A string literal's case is part of the body.</summary>
    [Test] procedure OtherLiteralCase_NotProven;
    /// <summary>Equal bodies that name a constant private to each unit are not proven identical; the message names it.</summary>
    [Test] procedure BodyNamesUnitPrivateConst_NotProven;
    /// <summary>Equal bodies that name an interface constant declared differently per unit are not proven identical.</summary>
    [Test] procedure BodyNamesOtherGlobal_NotProven;
    /// <summary>No body in the source (external): not proven identical.</summary>
    [Test] procedure External_NotProven;
    /// <summary>Control: a name declared once, in a unit both use, keeps the bodies identical.</summary>
    [Test] procedure BodyNamesSharedRoutine_Identical;
    /// <summary>Control: a local or member that happens to share a name with a global of an unrelated unit is no doubt.</summary>
    [Test] procedure LocalNamedAsFarGlobal_Identical;
    /// <summary>String constants that differ in letter case only DIFFER.</summary>
    [Test] procedure ConstLiteralCase_Differs;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  UNIT_ONCE = 'unit uOnce;'#13#10'interface'#13#10'function OnceOnly: Integer;'#13#10'implementation'#13#10 +
    'function OnceOnly: Integer;'#13#10'begin'#13#10'  Result:= 1;'#13#10'end;'#13#10'end.'#13#10;
  UNIT_FAR = 'unit uFar;'#13#10'interface'#13#10'var'#13#10'  FarIdx: Integer;'#13#10'implementation'#13#10'end.'#13#10;
  DECLS =
    'interface'#13#10'uses uOnce;'#13#10 +
    'function FSame(A: Integer): Integer;'#13#10'function FOther(A: Integer): Integer;'#13#10'function FText: string;'#13#10 +
    'function FPriv: Integer;'#13#10'function FGlob: Integer;'#13#10'function FExt: Integer; stdcall;'#13#10'function FOnce: Integer;'#13#10 +
    'function FLocal: Integer;'#13#10'const'#13#10;
  TAIL_SAME =
    'function FExt; external ''kernel32.dll'' name ''GetTickCount'';'#13#10 +
    'function FPriv: Integer;'#13#10'begin'#13#10'  Result:= K_PRIV;'#13#10'end;'#13#10 +
    'function FGlob: Integer;'#13#10'begin'#13#10'  Result:= K_GLOB;'#13#10'end;'#13#10 +
    'function FOnce: Integer;'#13#10'begin'#13#10'  Result:= OnceOnly;'#13#10'end;'#13#10 +
    'function FLocal: Integer;'#13#10'var'#13#10'  FarIdx: Integer;'#13#10'begin'#13#10'  FarIdx:= 4;'#13#10'  Result:= FarIdx;'#13#10'end;'#13#10'end.'#13#10;
  UNIT_A =
    'unit uRtnA;'#13#10 + DECLS + '  K_GLOB = 1;'#13#10'  K_TEXT = ''Ab c'';'#13#10'implementation'#13#10'const'#13#10'  K_PRIV = 1;'#13#10 +
    'function FSame(A: Integer): Integer;'#13#10'begin'#13#10'  Result:= A + 1;'#13#10'end;'#13#10 +
    'function FOther(A: Integer): Integer;'#13#10'begin'#13#10'  Result:= A + 1;'#13#10'end;'#13#10 +
    'function FText: string;'#13#10'begin'#13#10'  Result:= ''Ab'';'#13#10'end;'#13#10 + TAIL_SAME;
  UNIT_B =
    'unit uRtnB;'#13#10 + DECLS + '  K_GLOB = 2;'#13#10'  K_TEXT = ''ab c'';'#13#10'implementation'#13#10'const'#13#10'  K_PRIV = 2;'#13#10 +
    'function FSame(A: Integer): Integer;'#13#10'begin'#13#10'  { one more }'#13#10'  result := a+1; // done'#13#10'end;'#13#10 +
    'function FOther(A: Integer): Integer;'#13#10'begin'#13#10'  Result:= A - 1;'#13#10'end;'#13#10 +
    'function FText: string;'#13#10'begin'#13#10'  Result:= ''ab'';'#13#10'end;'#13#10 + TAIL_SAME;

{ TDLV169LintFp2RoutineBodiesTest }

procedure TDLV169LintFp2RoutineBodiesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169lintfp2-rtn');
  FFx.Put('src\uOnce.pas', UNIT_ONCE);
  FFx.Put('src\uFar.pas', UNIT_FAR);
  FFx.Put('src\uRtnA.pas', UNIT_A);
  FFx.Put('src\uRtnB.pas', UNIT_B);
  FFx.Put('empty.json', '{ }');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none', '--quiet']).ExitCode, 'index exit code');
  FAll:= TTwinKit.Lint(FFx, ['lint-all', '--db', FFx.Db, '--config', FFx.P('empty.json'), '--quiet', '--library-db', 'none']);
end;

procedure TDLV169LintFp2RoutineBodiesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169LintFp2RoutineBodiesTest.MsgOf(const pName: string): string;
begin
  Result:= '';
  for var F: TTwinFind in FAll do
    if (F.Rule = 'duplicate-global-decl') and StartsText(pName + ' is declared', F.Msg) then Result:= F.Msg;
  Assert.AreNotEqual('', Result, pName + ' must be reported in every case');
end;

procedure TDLV169LintFp2RoutineBodiesTest.IsIdentical(const pName: string);
begin
  var M: string:= MsgOf(pName);
  Assert.IsTrue(M.Contains('declarations are identical,') and not M.Contains('DIFFER') and not M.Contains('not proven'), M);
end;

procedure TDLV169LintFp2RoutineBodiesTest.IsUnproven(const pName: string);
begin
  var M: string:= MsgOf(pName);
  Assert.IsTrue(M.Contains('not proven identical') and not M.Contains('are identical,') and not M.Contains('DIFFER'), M);
end;

procedure TDLV169LintFp2RoutineBodiesTest.SameBody_Identical;
begin
  IsIdentical('FSame');
end;

procedure TDLV169LintFp2RoutineBodiesTest.OtherBody_NotProven;
begin
  IsUnproven('FOther');
end;

procedure TDLV169LintFp2RoutineBodiesTest.OtherLiteralCase_NotProven;
begin
  IsUnproven('FText');
end;

procedure TDLV169LintFp2RoutineBodiesTest.BodyNamesUnitPrivateConst_NotProven;
begin
  IsUnproven('FPriv');
  Assert.Contains(MsgOf('FPriv'), 'K_PRIV');
end;

procedure TDLV169LintFp2RoutineBodiesTest.BodyNamesOtherGlobal_NotProven;
begin
  IsUnproven('FGlob');
  Assert.Contains(MsgOf('FGlob'), 'K_GLOB');
end;

procedure TDLV169LintFp2RoutineBodiesTest.External_NotProven;
begin
  IsUnproven('FExt');
end;

procedure TDLV169LintFp2RoutineBodiesTest.BodyNamesSharedRoutine_Identical;
begin
  IsIdentical('FOnce');
end;

procedure TDLV169LintFp2RoutineBodiesTest.LocalNamedAsFarGlobal_Identical;
begin
  IsIdentical('FLocal');
end;

procedure TDLV169LintFp2RoutineBodiesTest.ConstLiteralCase_Differs;
begin
  Assert.Contains(MsgOf('K_TEXT'), 'DECLARATIONS DIFFER');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169LintFp2RoutineBodiesTest);

end.