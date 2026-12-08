unit DLT.T4e4.UsesClauseAlignedDots;

/// <summary>Twin of run_uses_clause_aligned_dots.ps1: a qualified unit name with whitespace around its dots (`, App.Aligned    .Used`) is ONE unit and every uses-clause parser reads it as one -- reconcile-project must not report it EXTRA, and the compile closure must contain it; a genuinely orphaned listed unit must still be EXTRA (positive control).</summary>
/// <remarks>3 runner checks -> 3 tests, 1:1. The EXTRA section is cut with the runner's exact pattern (a multi-line lookahead that, without (?m), runs to the end of the report -- kept as is so the twin agrees with the runner). The engine is a SPAWNED engine (TT3.Go); the fixture lives in a TDLWorkDir folder. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uses_clause_aligned_dots.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4UsesClauseAlignedDotsTest = class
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
    procedure T1UsesClauseAlignedDotsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLT.T4e4.Common;

const
  KEYS: array[0..2] of string = (
  'A1',
  'A2',
  'A3');
  CHECKS: array[0..2] of string = (
  'App.Aligned.Used is NOT reported as EXTRA',
  'App.Truly.Orphan IS reported as EXTRA',
  'closure contains App.Aligned.Used');



/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4UsesClauseAlignedDotsTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4UsesClauseAlignedDotsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4usesclausealigneddots');
  try
    // App.Aligned.Used is reached ONLY through a column-aligned uses entry in uMid.pas; App.Truly.Orphan is in the .dproj and reached from nowhere.
    Fx.Put('App.Aligned.Used.pas', TT4.L(['unit App.Aligned.Used;', 'interface', 'function AlignedValue: Integer;', 'implementation', 'function AlignedValue: Integer;',
      'begin', '  Result := 7;', 'end;', 'end.']));
    Fx.Put('App.Truly.Orphan.pas', TT4.L(['unit App.Truly.Orphan;', 'interface', 'function OrphanValue: Integer;', 'implementation', 'function OrphanValue: Integer;',
      'begin', '  Result := 9;', 'end;', 'end.']));
    // THE FIXTURE'S WHOLE POINT is the spacing on the next uses entry.
    Fx.Put('uMid.pas', TT4.L(['unit uMid;', 'interface', 'uses', '  System.SysUtils', '  , App.Aligned    .Used', '  ;', 'function MidValue: Integer;', 'implementation',
      'function MidValue: Integer;', 'begin', '  Result := AlignedValue;', 'end;', 'end.']));
    Fx.Put('App.dpr', TT4.L(['program App;', 'uses', '  uMid in ''uMid.pas'';', 'begin', '  Writeln(MidValue);', 'end.']));
    Fx.Put('App.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10'    <MainSource>App.dpr</MainSource>'#10'  </PropertyGroup>'#10 +
      '  <ItemGroup>'#10'    <DCCReference Include="uMid.pas"/>'#10'    <DCCReference Include="App.Aligned.Used.pas"/>'#10 +
      '    <DCCReference Include="App.Truly.Orphan.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10);
    var Rep: string:= TT4.Both(Fx, ['reconcile-project', Fx.P('App.dproj')]);
    var Extra: string:= '';
    var M: TMatch:= TRegEx.Match(Rep, '(?s)EXTRA \(\d+\)[^\r\n]*\r?\n(.*?)(?=^\s*(MISSING|STALE|Run a full)|\z)', [roIgnoreCase]);
    if M.Success then
      Extra:= M.Groups[1].Value;
    Chk('A1', not C4Rx(Extra, 'App\.Aligned\.Used'), Extra);
    Chk('A2', C4Rx(Extra, 'App\.Truly\.Orphan'), Rep);
    var Clo: string:= TT4.Both(Fx, ['selftest', 'closure', '--project', Fx.P('App.dproj')]);
    Chk('A3', C4Rx(Clo, 'App\.Aligned\.Used\.pas'), Clo);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4UsesClauseAlignedDotsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4UsesClauseAlignedDotsTest.T1UsesClauseAlignedDotsCheck(const pId: string);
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
  TC4Registry.Add('T1UsesClauseAlignedDotsCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4UsesClauseAlignedDotsTest);

end.