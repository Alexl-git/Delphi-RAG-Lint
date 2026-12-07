unit DLT.T4bs5.Cycles1523Fixhint;

/// <summary>Twin of run_v1523_cycles_fixhint.ps1 (1.52.3 CYCLES-FIXHINT): the `Fix it` hint of `cycles --plan --no-hub-surface` (text) and of `cycles --causes --format json --no-hub-surface` carries --no-hub-surface in every dry_run / apply command; the same json WITHOUT the flag carries commands that never name it (positive control).</summary>
/// <remarks>Same 6 checks as the runner. Fixture: tests\cyclefix\shop (the .pas / .dpr / .dproj files are copied). The engine is SPAWNED (DLT.T3s1.Common). Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_cycles_fixhint.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5Cycles1523FixhintTest = class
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
    procedure T1Cycles1523FixhintCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

const
  Flag = '--no-hub-surface';

/// <summary>The dry_run / apply command strings of a json plan.</summary>
/// <param name="pText">The cycles output.</param>
/// <returns>The command texts.</returns>
function JsonCmds(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pText, '(?:dry_run|apply)"\s*:\s*"(.*?[^\\])"\s*[,}\r\n]') do
    Result:= Result + [M.Groups[1].Value];
end;

/// <summary>Number of strings that do (or do not) name the flag.</summary>
/// <param name="pList">The strings.</param>
/// <param name="pNamed">True: count those naming the flag; False: those not naming it.</param>
/// <returns>The count.</returns>
function Count(const pList: TArray<string>; pNamed: Boolean): Integer;  // dl:ok boolean-flag-parameter@ef77 -- REVIEWED 2026-12-06 DTEST4B: helper mirrors the runner switch (named / not named); a split adds nothing
begin
  Result:= 0;
  for var S: string in pList do
    if S.Contains(Flag) = pNamed then
      Inc(Result);
end;

procedure TDLT4bs5Cycles1523FixhintTest.SetupFixture;
const
  MinCmds = 2;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5fixhint');
  try
    var Tree: string:= Fx.P('shop');
    TDirectory.CreateDirectory(Tree);
    for var F: string in TDirectory.GetFiles(TT4s.Repo('tests\cyclefix\shop')) do
      if TT4s.Rx(TPath.GetExtension(F), '^\.(pas|dpr|dproj)$') then
        TFile.Copy(F, TPath.Combine(Tree, TPath.GetFileName(F)), True);
    var Dproj: string:= TPath.Combine(Tree, 'Shop.dproj');
    var Db: string:= Fx.P('shop.sqlite');
    TT3.Go(Fx, ['index', '--project', Dproj, '--db', Db]);
    var Base: TArray<string>:= ['--db', Db, '--project', Dproj, '--library-db', 'none'];
    var Run: TFunc<TArray<string>, TDLProcResult>:=
      function(pArgs: TArray<string>): TDLProcResult
      begin
        Result:= TT3.Go(Fx, pArgs + Base);
      end;
    var A: TDLProcResult:= Run(['cycles', '--plan', Flag]);
    var Lines: TArray<string>:= nil;
    for var L: string in A.StdOut.Split([#10]) do
      if TT4s.Rx(L, '^\s*(dry run|apply)\s*:') then
        Lines:= Lines + [L];
    FRec.Add('a: text plan prints dry run / apply lines', Length(Lines) >= MinCmds, 'n=' + IntToStr(Length(Lines)) + ' exit=' + IntToStr(A.ExitCode));
    FRec.Add('a: every dry run / apply line names --no-hub-surface', (Count(Lines, False) = 0) and (Length(Lines) >= MinCmds));
    var B: TDLProcResult:= Run(['cycles', '--causes', '--format', 'json', Flag]);
    var Cmds: TArray<string>:= JsonCmds(B.StdOut);
    FRec.Add('b: json carries dry_run / apply commands', Length(Cmds) >= MinCmds, 'n=' + IntToStr(Length(Cmds)) + ' exit=' + IntToStr(B.ExitCode));
    FRec.Add('b: every json command names --no-hub-surface', (Count(Cmds, False) = 0) and (Length(Cmds) >= MinCmds));
    var C: TArray<string>:= JsonCmds(Run(['cycles', '--causes', '--format', 'json']).StdOut);
    FRec.Add('c: control: the default json carries commands', Length(C) >= MinCmds, 'n=' + IntToStr(Length(C)));
    FRec.Add('c: control: and none names --no-hub-surface', Count(C, True) = 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5Cycles1523FixhintTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5Cycles1523FixhintTest.T1Cycles1523FixhintCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Cycles1523FixhintCheck', ['a: text plan prints dry run / apply lines', 'a: every dry run / apply line names --no-hub-surface',
    'b: json carries dry_run / apply commands', 'b: every json command names --no-hub-surface', 'c: control: the default json carries commands',
    'c: control: and none names --no-hub-surface']);
  TDUnitX.RegisterTestFixture(TDLT4bs5Cycles1523FixhintTest);

end.
