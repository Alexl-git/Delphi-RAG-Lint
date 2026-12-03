unit DLT.T2c2.ContextCallersScopedToTarget;

/// <summary>`context` Callers section is scoped to the TARGET: a Create bound to another type, an unresolved
/// Create on a foreign type, the unbound member-access twin of a call bound to another method, and an
/// unbound value-receiver call are NOT listed as callers of the target; real sites stay listed.</summary>
/// <remarks>Twin of tests\autotest\run_context_callers_scoped_to_target.ps1 (9 checks -> 9 tests, same
/// expectations and uC.pas line numbers). Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_context_callers_scoped_to_target.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ContextCallersScopedToTargetTest = class
  strict private
    FDb: string;
    FAlpha: string;
    FRun: string;
    FBuild: string;
    FGo: string;
    function CallersOf(const pBundle: string): string;
    function Bundle(const pDir, pTask: string): string;
  public
    /// <summary>Writes and indexes the fixture and builds the four Callers sections.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>P1 POSITIVE CONTROL TAlpha.Create lists its real call site (uC.pas:18).</summary>
    [Test] procedure AlphaCreateListsRealSite;
    /// <summary>P2 POSITIVE CONTROL a non-constructor member keeps its variable-receiver caller (A.Run, uC.pas:21).</summary>
    [Test] procedure RunKeepsVariableReceiverCaller;
    /// <summary>P3 POSITIVE CONTROL a class method lists its own qualified call site (TAlpha.Build(1), uC.pas:22).</summary>
    [Test] procedure BuildListsQualifiedSite;
    /// <summary>T1 a Create the resolver bound to ANOTHER type (TBeta.Create, uC.pas:19) is not listed.</summary>
    [Test] procedure OtherTypeCreateNotListed;
    /// <summary>T2 an unresolved Create on a FOREIGN type (TStringList.Create, uC.pas:20) is not listed.</summary>
    [Test] procedure ForeignTypeCreateNotListed;
    /// <summary>T3 the unbound member-access twin of a call bound to ANOTHER method (TBeta.Build(2), uC.pas:23) is not listed.</summary>
    [Test] procedure MemberAccessTwinNotListed;
    /// <summary>P4 POSITIVE CONTROL the unit-level Go keeps its bare and unit-qualified sites (uC.pas:24, uC.pas:25).</summary>
    [Test] procedure UnitLevelGoKeepsItsSites;
    /// <summary>T4 an unbound value-receiver call (S.Go, uC.pas:26) is not a caller of the unit-level uA.Go.</summary>
    [Test] procedure ValueReceiverCallNotListed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c2.Common;

const
  SKIP_HEADING = 3;
  UA_TEXT = '''
    unit uA;

    interface

    type
      TAlpha = class(TObject)
      public
        constructor Create;
        procedure Run;
        class procedure Build(N: Integer);
      end;

      TBeta = class(TObject)
      public
        constructor Create;
        class procedure Build(N: Integer);
        procedure Go;
      end;

    procedure Go;

    implementation

    constructor TAlpha.Create;
    begin
      inherited Create;
    end;

    procedure TAlpha.Run;
    begin
    end;

    class procedure TAlpha.Build(N: Integer);
    begin
    end;

    class procedure TBeta.Build(N: Integer);
    begin
    end;

    procedure TBeta.Go;
    begin
    end;

    procedure Go;
    begin
    end;

    constructor TBeta.Create;
    begin
      inherited Create;
    end;

    end.
    ''';
  UC_TEXT = '''
    unit uC;

    interface

    procedure UseThem;

    implementation

    uses
      Classes, uA;

    procedure UseThem;
    var
      A: TAlpha;
      B: TBeta;
      S: TStringList;
    begin
      A := TAlpha.Create; { ALPHA_SITE }
      B := TBeta.Create; { BETA_SITE }
      S := TStringList.Create; { FOREIGN_SITE }
      A.Run; { RUN_SITE }
      TAlpha.Build(1); { ALPHA_BUILD_SITE }
      TBeta.Build(2); { BETA_BUILD_SITE }
      Go; { GO_SITE }
      uA.Go; { GO_QUAL_SITE }
      S.Go; { GO_VALUE_SITE }
    end;

    end.
    ''';

function TDLT2c2ContextCallersScopedToTargetTest.Bundle(const pDir, pTask: string): string;
begin
  Result:= TC2.Ctx(FDb, pTask, ['--context', '0'], pDir).StdOut;
end;

function TDLT2c2ContextCallersScopedToTargetTest.CallersOf(const pBundle: string): string;
begin
  Result:= '';
  var I: Integer:= pBundle.IndexOf('## Callers');
  if I < 0 then
    Exit;
  Result:= pBundle.Substring(I);
  var J: Integer:= Result.IndexOf(#10 + '## ', SKIP_HEADING);
  if J > 0 then
    Result:= Result.Substring(0, J);
end;

procedure TDLT2c2ContextCallersScopedToTargetTest.SetupFixture;
begin
  var Src: string;
  var Dir: string:= TC2.NewDir('ContextCallersScopedToTarget', Src);
  TC2.Put(Src, 'uA.pas', UA_TEXT);
  TC2.Put(Src, 'uC.pas', UC_TEXT);
  FDb:= TPath.Combine(Dir, 'fx.sqlite');
  TC2.Index(Src, FDb, Dir);
  FAlpha:= CallersOf(Bundle(Dir, 'modify uA.TAlpha.Create'));
  FRun:= CallersOf(Bundle(Dir, 'modify uA.TAlpha.Run'));
  FBuild:= CallersOf(Bundle(Dir, 'modify uA.TAlpha.Build'));
  FGo:= CallersOf(Bundle(Dir, 'modify uA.Go'));
end;

procedure TDLT2c2ContextCallersScopedToTargetTest.IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), FDb);
end;

procedure TDLT2c2ContextCallersScopedToTargetTest.AlphaCreateListsRealSite;
begin
  Assert.IsTrue(TC2.Has(FAlpha, 'uC\.pas:18:'), 'callers section: ' + FAlpha);
end;

procedure TDLT2c2ContextCallersScopedToTargetTest.RunKeepsVariableReceiverCaller;
begin
  Assert.IsTrue(TC2.Has(FRun, 'uC\.pas:21:'), 'callers section: ' + FRun);
end;

procedure TDLT2c2ContextCallersScopedToTargetTest.BuildListsQualifiedSite;
begin
  Assert.IsTrue(TC2.Has(FBuild, 'uC\.pas:22:'), 'callers section: ' + FBuild);
end;

procedure TDLT2c2ContextCallersScopedToTargetTest.OtherTypeCreateNotListed;
begin
  Assert.IsFalse(TC2.Has(FAlpha, 'uC\.pas:19:'), 'callers section: ' + FAlpha);
end;

procedure TDLT2c2ContextCallersScopedToTargetTest.ForeignTypeCreateNotListed;
begin
  Assert.IsFalse(TC2.Has(FAlpha, 'uC\.pas:20:'), 'callers section: ' + FAlpha);
end;

procedure TDLT2c2ContextCallersScopedToTargetTest.MemberAccessTwinNotListed;
begin
  Assert.IsFalse(TC2.Has(FBuild, 'uC\.pas:23:'), 'callers section: ' + FBuild);
end;

procedure TDLT2c2ContextCallersScopedToTargetTest.UnitLevelGoKeepsItsSites;
begin
  Assert.IsTrue(TC2.Has(FGo, 'uC\.pas:24:') and TC2.Has(FGo, 'uC\.pas:25:'), 'callers section: ' + FGo);
end;

procedure TDLT2c2ContextCallersScopedToTargetTest.ValueReceiverCallNotListed;
begin
  Assert.IsFalse(TC2.Has(FGo, 'uC\.pas:26:'), 'callers section: ' + FGo);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ContextCallersScopedToTargetTest);

end.
