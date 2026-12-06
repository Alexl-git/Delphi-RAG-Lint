unit DLT.T4e4.UnusedPublicSharedUnit;

/// <summary>Twin of run_unused_public_shared_unit.ps1: unused-public-symbol must not call a SHARED unit's API dead -- a unit whose dl:shared header names a sibling project the index cannot open is undecided and gets NO finding (SHARED-UNIT-SCOPE, 1.41), while a non-shared unit keeps the original wording and the info severity (positive control).</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1. The engine is a SPAWNED engine (TT3.Go); the fixture and its folder index live in a TDLWorkDir folder. Both branches are asserted, as in the runner. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_public_shared_unit.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4UnusedPublicSharedUnitTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UnusedPublicSharedUnitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.T4e4.Common;

const
  KEYS: array[0..5] of string = (
  'U1',
  'U2',
  'U3',
  'U4',
  'U5',
  'U6');
  CHECKS: array[0..5] of string = (
  'index exits 0',
  'the SOLO unit orphan is reported (the rule ran; arms below are not vacuous)',
  'shared, sibling index unknown: the orphan is NOT reported (undecided)',
  'solo: KEEPS the original "possible dead public API" wording',
  'solo: severity stays info',
  'solo: carries no shared-unit caveat');

/// <summary>The runner's `($out -split "`n" | Where -match X) -join ' '`.</summary>
function LinesWith(const pText, pWord: string): string;
begin
  Result:= '';
  for var Ln: string in pText.Split([#10]) do
    if ContainsText(Ln, pWord) then
      Result:= Result + (if Result = '' then '' else ' ') + Ln;
end;

/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4UnusedPublicSharedUnitTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4UnusedPublicSharedUnitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4unusedpublicsharedunit');
  try
    // uShared: header declares TWO owning projects -> the index cannot prove dead. uSolo: no dl:shared header.
    Fx.Put('uShared.pas', TT4.L(['unit uShared;   // dl:shared AlphaProj, BetaProj', 'interface', 'procedure SharedOrphan;', 'implementation',
      'procedure SharedOrphan;', 'begin', 'end;', 'end.']));
    Fx.Put('uSolo.pas', TT4.L(['unit uSolo;', 'interface', 'procedure SoloOrphan;', 'implementation', 'procedure SoloOrphan;', 'begin', 'end;', 'end.']));
    Fx.Put('AlphaProj.dpr', TT4.L(['program AlphaProj;', 'uses uShared in ''uShared.pas'', uSolo in ''uSolo.pas'';', 'begin', 'end.']));
    Fx.Put('AlphaProj.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>AlphaProj.dpr</MainSource></PropertyGroup>' +
      '<ItemGroup><DCCReference Include="uShared.pas"/><DCCReference Include="uSolo.pas"/></ItemGroup></Project>');
    var Db: string:= Fx.P('fx.sqlite');
    var Ix: Integer:= TT4.Code(Fx, ['index', Fx.Work, '--db', Db]);
    Chk('U1', Ix = 0, 'exit ' + IntToStr(Ix));
    var Rep: string:= TT4.Both(Fx, ['lint-all', '--project', Fx.P('AlphaProj.dproj'), '--db', Db]);
    var Shared: string:= LinesWith(Rep, 'SharedOrphan');
    var Solo: string:= LinesWith(Rep, 'SoloOrphan');
    Chk('U2', Solo <> '', Rep);
    Chk('U3', Shared = '', Shared);
    Chk('U4', C4Rx(Solo, 'possible dead public API'), Solo);
    Chk('U5', C4Rx(Solo, '\[info\]'), Solo);
    Chk('U6', not C4Rx(Solo, 'not referenced within this project'), Solo);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4UnusedPublicSharedUnitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4UnusedPublicSharedUnitTest.T1UnusedPublicSharedUnitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1UnusedPublicSharedUnitCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4UnusedPublicSharedUnitTest);

end.