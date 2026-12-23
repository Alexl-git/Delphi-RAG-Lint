unit DLT.V240idxflags24.IndexFlags;

/// <summary>2.4 IDXFLAGS24 (DEEPLIB24 findings 1 and 2): an explicit `--deep` / `--shallow` re-parses a file whose
/// stored parse has the other depth, and a run with the depth unchanged (or not named) still skips it; a folder walk
/// with `--exclude-under &lt;dir&gt;` prunes that tree but keeps its rows in the database, and the root matches in
/// slash and relative form.</summary>
/// <remarks>D1/D4/E1/E3/E4 are RED on 2.3.0 (no depth check; an excluded tree was evicted; a `/` or relative root
/// pruned nothing). D2/D3/D5/E2 are the controls: no re-parse when the depth did not change or was not named, and the
/// excluded walk still leaves a new file under the root unindexed. Category v240idxflags24.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Index depth and --exclude-under checks, one test per check id.</summary>
  [TestFixture]
  [Category('v240idxflags24')]
  TDLV240IdxFlagsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every index pass once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure IdxFlagsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T2f1.Common;

const
  DEP_UNIT =
    'unit Dep;'#13#10#13#10'interface'#13#10#13#10'procedure P;'#13#10#13#10'implementation'#13#10#13#10 +
    'var'#13#10'  G: Integer;'#13#10#13#10'procedure P;'#13#10'var'#13#10'  X: Integer;'#13#10'begin'#13#10 +
    '  X:= G;'#13#10'  G:= X + 1;'#13#10'end;'#13#10#13#10'end.'#13#10;
  READS_SQL =
    'SELECT COUNT(*) FROM refs r JOIN files f ON f.id = r.file_id WHERE substr(lower(f.path), -8) = ''\dep.pas'' ' +
    'AND r.kind IN (''read'', ''member-access'')';

function ReadRefs(pFx: TC4Fx; const pDb: string): Integer;
begin
  var V: TArray<string>:= TT2f.Col0(pFx, pDb, READS_SQL);
  Result:= if Length(V) = 1 then StrToIntDef(V[0], -1) else -1;
end;

function HasPath(pFx: TC4Fx; const pDb, pTail: string): Boolean;
begin
  Result:= False;
  for var P: string in TT2f.Col0(pFx, pDb, 'SELECT path FROM files') do
  begin
    if P.EndsWith(pTail, True) then
    begin
      Exit(True);
    end;
  end;
end;

procedure TDLV240IdxFlagsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240idxflags24');
  try
    { --- depth --- }
    Fx.Put('d\Dep.pas', DEP_UNIT);
    var Dir: string:= Fx.P('d');
    var DbS: string:= Fx.P('ds.sqlite');
    Fx.Run(['index', Dir, '--shallow', '--db', DbS]);
    var Shallow0: Integer:= ReadRefs(Fx, DbS);
    var R1: TC4Res:= Fx.Run(['index', Dir, '--deep', '--db', DbS]);
    var Deep1: Integer:= ReadRefs(Fx, DbS);
    FRec.Add('D1', (Shallow0 = 0) and (Deep1 > 0) and C4Rx(R1.Out, 'Depth: re-parsed 1 file'),
      Format('shallow reads=%d deep reads=%d | %s', [Shallow0, Deep1, R1.Out]));
    var R2: TC4Res:= Fx.Run(['index', Dir, '--deep', '--db', DbS]);
    FRec.Add('D2', C4Rx(R2.Out, 'skipped 1 up-to-date') and not C4Rx(R2.Out, 'Depth: re-parsed'), R2.Out);
    var DbD: string:= Fx.P('dd.sqlite');
    Fx.Run(['index', Dir, '--db', DbD]);
    var R3: TC4Res:= Fx.Run(['index', Dir, '--deep', '--db', DbD]);
    FRec.Add('D3', C4Rx(R3.Out, 'skipped 1 up-to-date') and not C4Rx(R3.Out, 'Depth: re-parsed'), R3.Out);
    var R4: TC4Res:= Fx.Run(['index', Dir, '--shallow', '--db', DbD]);
    var Shallow4: Integer:= ReadRefs(Fx, DbD);
    FRec.Add('D4', (Shallow4 = 0) and C4Rx(R4.Out, 'Depth: re-parsed 1 file'), Format('reads=%d | %s', [Shallow4, R4.Out]));
    var R5: TC4Res:= Fx.Run(['index', Dir, '--db', DbD]);
    FRec.Add('D5', C4Rx(R5.Out, 'skipped 1 up-to-date') and not C4Rx(R5.Out, 'Depth: re-parsed'), R5.Out);

    { --- --exclude-under --- }
    Fx.Put('t\keep\A.pas', TT2f.TinyUnit('A'));
    Fx.Put('t\skip\B.pas', TT2f.TinyUnit('B'));
    var Root: string:= Fx.P('t');
    var Skip: string:= Fx.P('t\skip');
    var DbE: string:= Fx.P('e.sqlite');
    Fx.Run(['index', Root, '--db', DbE]);
    var BBefore: Boolean:= HasPath(Fx, DbE, '\skip\B.pas');
    Fx.Put('t\skip\C.pas', TT2f.TinyUnit('C'));
    var RE: TC4Res:= Fx.Run(['index', Root, '--exclude-under', Skip, '--db', DbE]);
    FRec.Add('E1', BBefore and HasPath(Fx, DbE, '\skip\B.pas') and HasPath(Fx, DbE, '\keep\A.pas'), RE.Out);
    FRec.Add('E2', not HasPath(Fx, DbE, '\skip\C.pas'), RE.Out);
    var DbF: string:= Fx.P('f.sqlite');
    var RF: TC4Res:= Fx.Run(['index', Root, '--exclude-under', Skip.Replace('\', '/'), '--db', DbF]);
    FRec.Add('E3', HasPath(Fx, DbF, '\keep\A.pas') and not HasPath(Fx, DbF, '\skip\B.pas'), RF.Out);
    var DbR: string:= Fx.P('r.sqlite');
    var RR: TC4Res:= Fx.Run(['index', Root, '--exclude-under', 't\skip', '--db', DbR]);
    FRec.Add('E4', HasPath(Fx, DbR, '\keep\A.pas') and not HasPath(Fx, DbR, '\skip\B.pas'), RR.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLV240IdxFlagsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV240IdxFlagsTest.IdxFlagsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('IdxFlagsCheck', ['D1', 'D2', 'D3', 'D4', 'D5', 'E1', 'E2', 'E3', 'E4']);
  TDUnitX.RegisterTestFixture(TDLV240IdxFlagsTest);

end.
