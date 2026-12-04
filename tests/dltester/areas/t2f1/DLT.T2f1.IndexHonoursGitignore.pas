unit DLT.T2f1.IndexHonoursGitignore;

/// <summary>`index` honours .gitignore by DEFAULT (a .private archive and a *.bak.pas glob are not indexed, a name shared with the
/// archive resolves to ONE symbol, an archive-only routine is absent), `--no-use-ignore` restores the old all-files behaviour (the
/// archive is indexed and the name collision is back) and `--use-ignore` is still accepted and means the default.</summary>
/// <remarks>Twin of tests\autotest\run_index_honours_gitignore.ps1 (8 checks -> 8 tests, same expectations; the runner's python
/// reader is replaced by the engine's `sql` verb). The three runs happen once, in the fixture set-up; category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_honours_gitignore.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexHonoursGitignoreTest = class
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
    procedure F1GitignoreCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T2f1.Common;

function Unit1(const pName, pRoutine: string): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10'function ' + pRoutine + ': Integer;'#10'implementation'#10'function ' + pRoutine + ': Integer;'#10 +
    'begin'#10'  Result := 1;'#10'end;'#10'end.'#10;
end;

function CountMatch(const pPaths: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var P: string in pPaths do
    if C4Rx(P, pPattern) then
      Inc(Result);
end;

function CountOf(pFx: TC4Fx; const pDb, pName: string): Integer;
begin
  var C: TArray<string>:= TT2f.Col0(pFx, pDb, Format('SELECT COUNT(*) FROM symbols WHERE name=''%s''', [pName]));
  Result:= (if Length(C) = 1 then StrToIntDef(C[0], -1) else -1);
end;

procedure TDLT2f1IndexHonoursGitignoreTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1gitignore');
  try
    Fx.Put('.gitignore', '.private/'#10'*.bak.pas'#10);
    Fx.Put('Live.pas', Unit1('Live', 'SharedRoutine'));
    Fx.Put('.private\Live.pas', Unit1('Live', 'SharedRoutine'));
    Fx.Put('Old.bak.pas', Unit1('OldBak', 'ArchivedOnly'));
    var Db1: string:= Fx.P('default.sqlite');
    Fx.Run(['index', Fx.Work, '--db', Db1, '--quiet']);
    var A: TArray<string>:= TT2f.Col0(Fx, Db1, 'SELECT path FROM files ORDER BY path');
    var All1: string:= string.Join(' | ', A);
    FRec.Add('D1', CountMatch(A, '^((?!\.private).)*Live\.pas$') = 1, All1);
    FRec.Add('D2', CountMatch(A, '\.private') = 0, All1);
    FRec.Add('D3', CountMatch(A, 'bak\.pas$') = 0, All1);
    FRec.Add('D4', CountOf(Fx, Db1, 'SharedRoutine') = 1, Format('SharedRoutine symbols=%d', [CountOf(Fx, Db1, 'SharedRoutine')]));
    FRec.Add('D5', CountOf(Fx, Db1, 'ArchivedOnly') = 0, Format('ArchivedOnly symbols=%d', [CountOf(Fx, Db1, 'ArchivedOnly')]));
    var Db2: string:= Fx.P('optout.sqlite');
    Fx.Run(['index', Fx.Work, '--db', Db2, '--no-use-ignore', '--quiet']);
    var B: TArray<string>:= TT2f.Col0(Fx, Db2, 'SELECT path FROM files ORDER BY path');
    FRec.Add('O1', CountMatch(B, '\.private') = 1, string.Join(' | ', B));
    FRec.Add('O2', CountOf(Fx, Db2, 'SharedRoutine') = 2, Format('SharedRoutine symbols=%d', [CountOf(Fx, Db2, 'SharedRoutine')]));
    var Db3: string:= Fx.P('explicit.sqlite');
    var Out3: string:= Fx.Run(['index', Fx.Work, '--db', Db3, '--use-ignore', '--quiet']).Out;
    var C: TArray<string>:= TT2f.Col0(Fx, Db3, 'SELECT path FROM files ORDER BY path');
    FRec.Add('U1', (CountMatch(C, '\.private') = 0) and not C4Rx(Out3, 'nknown'), Out3);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexHonoursGitignoreTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexHonoursGitignoreTest.F1GitignoreCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1GitignoreCheck', ['D1', 'D2', 'D3', 'D4', 'D5', 'O1', 'O2', 'U1']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexHonoursGitignoreTest);

end.
