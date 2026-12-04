unit DLT.T2f1.IndexFolderRefusalBeforeWrite;

/// <summary>`index &lt;folder&gt;` aimed at a PROJECT database is refused before anything writes to it: `--rebuild` exits 2, keeps every
/// project row and clears nothing; with the one-writer lock held by another run the folder is still refused AS A FOLDER; a plain
/// `index &lt;dir&gt;` is refused and keeps the rows; `index --project` on the same database still works.</summary>
/// <remarks>Twin of tests\autotest\run_index_folder_refusal_before_write.ps1 (6 checks -> 6 tests, same expectations). The runs
/// happen once, in the fixture set-up; the lock is held with fmShareExclusive. Category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_folder_refusal_before_write.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexFolderRefusalBeforeWriteTest = class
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
    procedure F1FolderRefusalCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DLT.T2f1.Common;

procedure TDLT2f1IndexFolderRefusalBeforeWriteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1folderrefuse');
  try
    Fx.Put('p\R.dpr', 'program R;'#10'uses'#10'  UR in ''UR.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('p\UR.pas', 'unit UR;'#10'interface'#10'procedure P;'#10'implementation'#10'procedure P;'#10'begin'#10'end;'#10'end.'#10);
    var Dir: string:= Fx.P('p');
    var Dpr: string:= Fx.P('p\R.dpr');
    var Db: string:= Fx.P('r.sqlite');
    var Seed: TC4Res:= Fx.Run(['index', '--project', Dpr, '--db', Db]);
    var N0: Integer:= TT2f.FileCount(Fx, Db);
    FRec.Add('seed', (Seed.Code = 0) and (N0 >= 2), Format('exit=%d files=%d', [Seed.Code, N0]));
    var R: TC4Res:= Fx.Run(['index', Dir, '--db', Db, '--rebuild']);
    var N1: Integer:= TT2f.FileCount(Fx, Db);
    FRec.Add('1', (R.Code = 2) and C4Rx(R.Out, 'refusing to index a FOLDER into a PROJECT database') and (N1 = N0),
      Format('exit=%d files %d -> %d', [R.Code, N0, N1]));
    FRec.Add('2', not C4Rx(R.Out, 'cleared \d+ indexed file'), R.Out);
    var Held: TFileStream:= TFileStream.Create(Db + '.indexing.lock', fmCreate or fmShareExclusive);
    try
      var L: TC4Res:= Fx.Run(['index', Dir, '--db', Db]);
      FRec.Add('3', (L.Code = 2) and C4Rx(L.Out, 'refusing to index a FOLDER') and not C4Rx(L.Out, 'another index run is writing'), 'out=' + L.Out.Trim);
    finally
      Held.Free;
    end;
    TFile.Delete(Db + '.indexing.lock');
    var P: TC4Res:= Fx.Run(['index', Dir, '--db', Db]);
    FRec.Add('4', (P.Code = 2) and (TT2f.FileCount(Fx, Db) = N0), 'exit=' + IntToStr(P.Code));
    var Ok: TC4Res:= Fx.Run(['index', '--project', Dpr, '--db', Db]);
    FRec.Add('5', (Ok.Code = 0) and (TT2f.FileCount(Fx, Db) = N0), 'exit=' + IntToStr(Ok.Code));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexFolderRefusalBeforeWriteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexFolderRefusalBeforeWriteTest.F1FolderRefusalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1FolderRefusalCheck', ['seed', '1', '2', '3', '4', '5']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexFolderRefusalBeforeWriteTest);

end.
