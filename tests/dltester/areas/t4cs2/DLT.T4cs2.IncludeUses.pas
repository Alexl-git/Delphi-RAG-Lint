unit DLT.T4cs2.IncludeUses;

/// <summary>Twin of run_include_uses.ps1 (N-06 T4): a uses clause inside a {$I} include is extracted as unit_uses rows on the HOST file. cyclefix\incuses: IncB.pas gets ONE row IncA (section implementation, origin_path = the absolute .inc path, start_line 2 inside the .inc, include_line 12); IncA.pas's own `uses IncB` row stays inline (positive control: origin_path and include_line NULL); the IncA &lt;-&gt; IncB cycle shows in `cycles` and in lint-all circular-uses; --no-preprocess drops the include row. includeuses\HostI.pas: an {$I} in the interface gives row Leaf (interface, include_line 8, start_line 2); an {$I} inside {$IFDEF NEVER_DEFINED} gives no Dead row.</summary>
/// <remarks>16 runner checks -> 16 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine; both fixture folders are copied into the scratch folder; a NULL cell reads as '' in TTwinRows, which is what the runner's `$null -ne` tests ask. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_include_uses.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IncludeUsesTest = class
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
    procedure T1IncludeUsesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  ID_INC_IDX = 'incuses indexes (exit 0)';
  ID_A_ONE = 'a: IncB.pas has exactly one IncA row';
  ID_A_SECTION = 'a: section implementation';
  ID_A_ORIGIN = 'a: origin_path = the .inc';
  ID_A_START = 'a: start_line 2 (inside the .inc)';
  ID_A_INCLINE = 'a: include_line 12 (the {$I} in IncB.pas)';
  ID_B_CONTROL = 'b: positive control: IncA.pas has its own IncB row';
  ID_B_INLINE = 'b: IncA.pas rows are inline (origin NULL, include_line NULL)';
  ID_C_CYCLES = 'c: cycles prints a group naming IncA and IncB';
  ID_C_LINT = 'c: lint-all circular-uses names IncA and IncB';
  ID_D_NOPP = 'd: --no-preprocess -> no include row';
  ID_IU_IDX = 'includeuses indexes (exit 0)';
  ID_E_ONE = 'e: interface {$I} -> one Leaf row';
  ID_E_SECTION = 'e: section interface';
  ID_E_LINES = 'e: include_line 8, start_line 2';
  ID_F_DEAD = 'f: inactive {$I} -> no Dead row';
  Q_ROWS = 'SELECT u.unit_name, u.section, u.origin_path, u.start_line, u.include_line FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE f.path LIKE ''%';

/// <summary>The runner's `Index`: index --project with --library-db none (+ extra), in the scratch folder.</summary>
function IndexProj(pFx: TC4Fx; const pDproj, pDb: string; const pExtra: array of string): Integer;
begin
  var A: TArray<string>:= ['index', '--project', pDproj, '--db', pDb, '--library-db', 'none'];
  for var E: string in pExtra do
    A:= A + [E];
  Result:= TT3.Go(pFx, A).ExitCode;
end;

procedure TDLT4cs2IncludeUsesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2incuses');
  try
    Fx.CopyFixture('tests\fixtures\cyclefix\incuses', 'incuses');
    Fx.CopyFixture('tests\fixtures\includeuses', 'includeuses');
    var Db: string:= Fx.P('incuses.sqlite');
    var Rc: Integer:= IndexProj(Fx, Fx.P('incuses\IncUses.dproj'), Db, []);
    FRec.Add(ID_INC_IDX, Rc = 0, 'rc=' + IntToStr(Rc));
    var B: TTwinRows:= TT3.Sql(Fx, Db, Q_ROWS + 'IncB.pas''');
    var RowA: TArray<Integer>:= B.Idx(['unit_name', 'IncA']);
    FRec.Add(ID_A_ONE, Length(RowA) = 1, 'rows=' + IntToStr(B.Count));
    var R: Integer:= (if Length(RowA) >= 1 then RowA[0] else -1);
    FRec.Add(ID_A_SECTION, (R >= 0) and (B.Cell(R, 'section') = 'implementation'), 'got ''' + (if R >= 0 then B.Cell(R, 'section') else '') + '''');
    FRec.Add(ID_A_ORIGIN, (R >= 0) and SameText(B.Cell(R, 'origin_path'), Fx.P('incuses\IncB.Uses.inc')), 'got ''' + (if R >= 0 then B.Cell(R, 'origin_path') else '') + '''');
    FRec.Add(ID_A_START, (R >= 0) and (B.Cell(R, 'start_line') = '2'), '');
    FRec.Add(ID_A_INCLINE, (R >= 0) and (B.Cell(R, 'include_line') = '12'), '');
    var A: TTwinRows:= TT3.Sql(Fx, Db, Q_ROWS + 'IncA.pas''');
    FRec.Add(ID_B_CONTROL, A.CountWhere(['unit_name', 'IncB']) = 1, '');
    var NotInline: Integer:= 0;
    for var I: Integer:= 0 to A.Count - 1 do
      if (A.Cell(I, 'origin_path') <> '') or (A.Cell(I, 'include_line') <> '') then
        Inc(NotInline);
    FRec.Add(ID_B_INLINE, NotInline = 0, 'rows with origin/include_line=' + IntToStr(NotInline));

    var Cyc: string:= TT3.Go(Fx, ['cycles', '--db', Db]).StdOut;
    var Group: Integer:= 0;
    for var L: string in Cyc.Split([#10]) do
      if C4Rx(L, '\bIncA\b') and C4Rx(L, '\bIncB\b') then
        Inc(Group);
    FRec.Add(ID_C_CYCLES, Group >= 1, Cyc.Trim.Replace(#13#10, ' | '));
    var Fs: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', 'circular-uses', '--library-db', 'none']);
    var Named: Integer:= 0;
    for var F: TTwinFind in Fs do
      if C4Rx(F.Msg, '\bIncA\b') and C4Rx(F.Msg, '\bIncB\b') then
        Inc(Named);
    FRec.Add(ID_C_LINT, Named >= 1, 'findings=' + IntToStr(Length(Fs)));

    var DbN: string:= Fx.P('incuses-nopp.sqlite');
    IndexProj(Fx, Fx.P('incuses\IncUses.dproj'), DbN, ['--no-preprocess']);
    var BN: TTwinRows:= TT3.Sql(Fx, DbN, Q_ROWS + 'IncB.pas''');
    FRec.Add(ID_D_NOPP, BN.CountWhere(['unit_name', 'IncA']) = 0, 'rows=' + IntToStr(BN.Count));  // dl:ok duplicate-code@7d51 -- REVIEWED 2026-12-06 DTEST4C: see the sibling twin of the same runner family

    var Db2: string:= Fx.P('includeuses.sqlite');
    var Rc2: Integer:= IndexProj(Fx, Fx.P('includeuses\IncUsesX.dproj'), Db2, []);
    FRec.Add(ID_IU_IDX, Rc2 = 0, 'rc=' + IntToStr(Rc2));
    var H: TTwinRows:= TT3.Sql(Fx, Db2, Q_ROWS + 'HostI.pas''');
    var Leaf: TArray<Integer>:= H.Idx(['unit_name', 'Leaf']);
    var Li: Integer:= (if Length(Leaf) >= 1 then Leaf[0] else -1);
    FRec.Add(ID_E_ONE, Length(Leaf) = 1, 'rows=' + IntToStr(H.Count));
    FRec.Add(ID_E_SECTION, (Li >= 0) and (H.Cell(Li, 'section') = 'interface'), '');
    FRec.Add(ID_E_LINES, (Li >= 0) and (H.Cell(Li, 'include_line') = '8') and (H.Cell(Li, 'start_line') = '2'), '');
    FRec.Add(ID_F_DEAD, H.CountWhere(['unit_name', 'Dead']) = 0, '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IncludeUsesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IncludeUsesTest.T1IncludeUsesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IncludeUsesCheck', [ID_INC_IDX, ID_A_ONE, ID_A_SECTION, ID_A_ORIGIN, ID_A_START, ID_A_INCLINE, ID_B_CONTROL, ID_B_INLINE,
    ID_C_CYCLES, ID_C_LINT, ID_D_NOPP, ID_IU_IDX, ID_E_ONE, ID_E_SECTION, ID_E_LINES, ID_F_DEAD]);
  TDUnitX.RegisterTestFixture(TDLT4cs2IncludeUsesTest);

end.
