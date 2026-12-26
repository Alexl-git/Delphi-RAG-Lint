unit DLT.T4cs2.IncludeUsesLint;

/// <summary>Twin of run_include_uses_lint.ps1 (N-06 T5): a lint finding about a uses entry that lives in a {$I} include is reported on the HOST file at the include line, with the suffix " (in include &lt;Name.inc&gt;, line &lt;n&gt;)". Fixture includeuses\HostL.pas: used-unit-not-resolvable NoSuchIncUnit -> HostL.pas line 16 with the suffix (line 3); positive control NoSuchInlineUnit on its own line 9 without a suffix; unused-unit-in-uses Leaf -> line 16, suffix line 2; fixture cyclefix\incuses: lint IncB.pas circular-uses -> line 12 (the {$I}).</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine (lint output depends on process state: findings are read with --json from a fresh process); both fixture folders are copied into the scratch folder. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_include_uses_lint.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IncludeUsesLintTest = class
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
    procedure T1IncludeUsesLintCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  ID_A_ONE = 'a: one used-unit-not-resolvable for NoSuchIncUnit';
  ID_A_LINE = 'a: on HostL.pas at the {$I} line 16';
  ID_A_SUFFIX = 'a: message suffix names the include and its line';
  ID_B_LINE = 'b: positive control: NoSuchInlineUnit on its own line 9';
  ID_B_NOSUFFIX = 'b: positive control: an inline row carries no suffix';
  ID_C_LINE = 'c: unused-unit-in-uses Leaf on HostL.pas line 16';
  ID_C_SUFFIX = 'c: suffix names the include line 2';
  ID_D_LINE = 'd: lint IncB.pas circular-uses at the {$I} line 12';
  HOST = 'HostL.pas';

/// <summary>The findings whose message mentions a word.</summary>
function WithWord(const pAll: TArray<TTwinFind>; const pWord: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Msg.Contains(pWord) then
      Result:= Result + [F];
end;

procedure TDLT4cs2IncludeUsesLintTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2incuseslint');
  try
    Fx.CopyFixture('tests\fixtures\cyclefix\incuses', 'incuses');
    Fx.CopyFixture('tests\fixtures\includeuses', 'includeuses');
    var Db: string:= Fx.P('includeuses.sqlite');
    TT3.Go(Fx, ['index', '--project', Fx.P('includeuses\IncUsesX.dproj'), '--db', Db, '--library-db', 'none']);

    { 2.8: the rule judges nothing without a platform library }
    Fx.Put('lib\uRtlStandIn.pas', 'unit uRtlStandIn;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite')]);
    var Fs: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', 'used-unit-not-resolvable', '--library-db', Fx.P('lib.sqlite')]);
    var Fi: TArray<TTwinFind>:= WithWord(Fs, 'NoSuchIncUnit');
    var Fn: TArray<TTwinFind>:= WithWord(Fs, 'NoSuchInlineUnit');
    FRec.Add(ID_A_ONE, Length(Fi) = 1, 'findings=' + IntToStr(Length(Fs)));
    var X: TTwinFind:= Default(TTwinFind);
    if Length(Fi) > 0 then
      X:= Fi[0];
    FRec.Add(ID_A_LINE, SameText(X.FileName, HOST) and (X.Line = 16), 'got ' + X.FileName + ':' + IntToStr(X.Line));  // dl:ok magic-literal@4e9d -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(ID_A_SUFFIX, X.Msg.EndsWith(' (in include HostL.Uses.inc, line 3)'), 'msg: ' + X.Msg);
    var Y: TTwinFind:= Default(TTwinFind);
    if Length(Fn) > 0 then
      Y:= Fn[0];
    FRec.Add(ID_B_LINE, Y.Line = 9, 'got ' + IntToStr(Y.Line));  // dl:ok magic-literal@0521 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(ID_B_NOSUFFIX, (Length(Fn) = 1) and not Y.Msg.Contains('in include'), 'msg: ' + Y.Msg);

    var Us: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', 'unused-unit-in-uses', '--library-db', 'none']);
    var Ul: TArray<TTwinFind>:= nil;
    for var F: TTwinFind in WithWord(Us, '''Leaf''') do
      if SameText(F.FileName, HOST) then
        Ul:= Ul + [F];
    var Z: TTwinFind:= Default(TTwinFind);
    if Length(Ul) > 0 then
      Z:= Ul[0];
    FRec.Add(ID_C_LINE, (Length(Ul) = 1) and (Z.Line = 16), 'findings=' + IntToStr(Length(Us)) + ' line=' + IntToStr(Z.Line));  // dl:ok magic-literal@e1a6 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(ID_C_SUFFIX, Z.Msg.EndsWith(' (in include HostL.Uses.inc, line 2)'), 'msg: ' + Z.Msg);

    var Db2: string:= Fx.P('incuses.sqlite');
    TT3.Go(Fx, ['index', '--project', Fx.P('incuses\IncUses.dproj'), '--db', Db2, '--library-db', 'none']);
    var Cf: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Fx.P('incuses\IncB.pas'), '--db', Db2, '--rule', 'circular-uses', '--library-db', 'none']);
    var C: TTwinFind:= Default(TTwinFind);
    if Length(Cf) > 0 then
      C:= Cf[0];
    FRec.Add(ID_D_LINE, (Length(Cf) = 1) and (C.Line = 12), 'findings=' + IntToStr(Length(Cf)) + ' line=' + IntToStr(C.Line));  // dl:ok magic-literal@3026 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IncludeUsesLintTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IncludeUsesLintTest.T1IncludeUsesLintCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IncludeUsesLintCheck', [ID_A_ONE, ID_A_LINE, ID_A_SUFFIX, ID_B_LINE, ID_B_NOSUFFIX, ID_C_LINE, ID_C_SUFFIX, ID_D_LINE]);
  TDUnitX.RegisterTestFixture(TDLT4cs2IncludeUsesLintTest);

end.
