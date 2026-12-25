unit DLT.T4as5.V1523Allowreason;

/// <summary>Twin of run_v1523_ALLOWREASON.ps1 (v1523 INT-W2b item e): `allow --apply --reason` on a line whose dl:ok marker already records ANOTHER rule keeps that rule's reviewed reason (A1 new rule appended, A2 re-hash on a shared marker), while a marker for this rule alone is re-stamped (A3) and the same --reason again is a byte-identical no-op (A4).</summary>
/// <remarks>Same 5 checks as the runner, in the runner's order (A4 reuses A1's file); every engine call is spawned. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_ALLOWREASON.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V1523AllowreasonTest = class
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
    procedure T5AllowreasonCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  DLT.T4as5.Common;

// Writes a fixture unit whose line 20 is pL1 and returns its path.
function NewFixture(pFx: TC4Fx; const pName, pL1: string): string;
begin
  pFx.Put(pName + '.pas', TT45.Ln(['unit ' + pName + ';', '', 'interface', '', 'procedure P;', '', 'implementation', '', 'uses', '  System.SysUtils;', '', 'procedure P;',
    'var', '  I: Integer;', '  S: string;', 'begin', '  S := '''';', '  for I := 0 to 999 do', '  begin', pL1, '', '  end;', 'end;', '', 'end.']));
  Result:= pFx.P(pName + '.pas');
end;

// Runs `allow --apply` on line 20 for concat-in-loop and returns line 20 of the file afterwards.
function Allow(pFx: TC4Fx; const pPath: string; const pExtra: array of string): string;
begin
  var A: TArray<string>:= ['allow', pPath, '--fix-line', '20', '--fix-rule', 'concat-in-loop', '--apply'];
  for var X: string in pExtra do
    A:= A + [X];
  TT45.Go(pFx, A);
  Result:= TFile.ReadAllLines(pPath)[19];
end;

procedure TDLT4as5V1523AllowreasonTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as5allowreason');
  try
    var Stamp: string:= 'REVIEWED ' + FormatDateTime('yyyy-mm-dd', IncDay(Now, -3));  // dl:ok magic-literal@efd7 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    var Today: string:= 'REVIEWED ' + FormatDateTime('yyyy-mm-dd', Now);
    // A1: NEW rule with --reason on a line that records another rule
    var P1: string:= NewFixture(Fx, 'NewRuleReason', '    S := S + IntToStr(I); // dl:ok other-rule@abcd -- ' + Stamp + ' other reason');
    var L: string:= Allow(Fx, P1, ['--reason', Today + ' bounded loop']);
    FRec.Add('A1 rule appended, neighbour reason kept, new reason appended',
      TT45.Rx(L, 'other-rule@abcd, concat-in-loop@[0-9a-f]{4} -- ' + TRegEx.Escape(Stamp + ' other reason; ' + Today + ' bounded loop') + '$'), L);
    // A2: re-hash of THIS rule on a shared marker with --reason
    var P2: string:= NewFixture(Fx, 'SharedRestamp', '    S := S + IntToStr(I); // dl:ok other-rule@abcd, concat-in-loop@ffff -- ' + Stamp + ' shared reason');
    L:= Allow(Fx, P2, ['--reason', Today + ' re-read']);
    FRec.Add('A2 neighbour reason kept, new reason appended',
      TT45.Rx(L, 'other-rule@abcd, concat-in-loop@[0-9a-f]{4} -- ' + TRegEx.Escape(Stamp + ' shared reason; ' + Today + ' re-read') + '$'), L);
    FRec.Add('A2 this rule re-hashed', not TT45.Rx(L, 'concat-in-loop@ffff'), L);
    // A3 (control): a marker for this rule alone is re-stamped
    var P3: string:= NewFixture(Fx, 'SoleRestamp', '    S := S + IntToStr(I); // dl:ok concat-in-loop@ffff -- ' + Stamp + ' bounded');
    L:= Allow(Fx, P3, ['--reason', Today + ' bounded, re-read']);
    FRec.Add('A3 sole-rule marker reason replaced', TT45.Rx(L, 'concat-in-loop@[0-9a-f]{4} -- ' + TRegEx.Escape(Today + ' bounded, re-read') + '$'), L);
    // A4 (control): the same --reason again on A1's line is a no-op
    var Snap: string:= TFile.ReadAllText(P1, TEncoding.ASCII);
    L:= Allow(Fx, P1, ['--reason', Today + ' bounded loop']);
    FRec.Add('A4 same --reason again leaves the file byte-identical', TFile.ReadAllText(P1, TEncoding.ASCII) = Snap, L);
    // A5 (ALLOWREASON23): a shared marker whose reason is re-stamped with only a newer REVIEWED date is not doubled
    var P5: string:= NewFixture(Fx, 'SharedRestampDate', '    S := S + IntToStr(I); // dl:ok other-rule@abcd, concat-in-loop@ffff -- ' + Stamp + ' shared reason');
    L:= Allow(Fx, P5, ['--reason', Today + ' shared reason']);
    FRec.Add('A5 same reason text with a newer stamp replaces the old segment',
      TT45.Rx(L, 'other-rule@abcd, concat-in-loop@[0-9a-f]{4} -- ' + TRegEx.Escape(Today + ' shared reason') + '$'), L);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as5V1523AllowreasonTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V1523AllowreasonTest.T5AllowreasonCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5AllowreasonCheck', ['A1 rule appended, neighbour reason kept, new reason appended', 'A2 neighbour reason kept, new reason appended', 'A2 this rule re-hashed',
    'A3 sole-rule marker reason replaced', 'A4 same --reason again leaves the file byte-identical', 'A5 same reason text with a newer stamp replaces the old segment']);
  TDUnitX.RegisterTestFixture(TDLT4as5V1523AllowreasonTest);

end.
