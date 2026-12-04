unit DLT.T2f1.IndexFolderIntoProjectDb;

/// <summary>A FOLDER target is valid only for a LIBRARY database: `index &lt;dir&gt; --db &lt;projectDb&gt;` is refused (exit non-zero, the message names
/// `--project`, the database is unchanged); the project form indexes only the members and stamps scan_type=project; a single FILE
/// into a project DB still works; a folder into a new database stamps library and a repeat folder scan still works; an UNSTAMPED
/// db in a _D-RAG folder is not refused.</summary>
/// <remarks>Twin of tests\autotest\run_index_folder_into_project_db.ps1 (14 checks -> 14 tests, same expectations). The runs
/// happen once, in the fixture set-up; category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_folder_into_project_db.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexFolderIntoProjectDbTest = class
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
    procedure F1FolderIntoProjectCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2f1.Common;

const
  PROJECT_FILES = 3;

function Unit1(const pName, pProc: string): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10'procedure ' + pProc + ';'#10'implementation'#10'procedure ' + pProc + ';'#10'begin'#10'end;'#10'end.'#10;
end;

function ScanType(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= string.Join(',', TT2f.Col0(pFx, pDb, 'SELECT value FROM schema_meta WHERE key=''scan_type'''));
end;

procedure TDLT2f1IndexFolderIntoProjectDbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1folderproj');
  try
    TDirectory.CreateDirectory(Fx.P('proj\_D-RAG'));
    Fx.Put('proj\uMemberA.pas', Unit1('uMemberA', 'MemberAThing'));
    Fx.Put('proj\uMemberB.pas', Unit1('uMemberB', 'MemberBThing'));
    Fx.Put('proj\uLooseNotAMember.pas', Unit1('uLooseNotAMember', 'LooseThing'));
    Fx.Put('proj\App.dpr', 'program App;'#10'uses'#10'  uMemberA in ''uMemberA.pas'','#10'  uMemberB in ''uMemberB.pas'';'#10'begin'#10'end.'#10);
    var ProjDb: string:= Fx.P('proj\_D-RAG\App.sqlite');
    var R1: TC4Res:= Fx.Run(['index', '--project', Fx.P('proj\App.dpr'), '--db', ProjDb]);
    var N1: Integer:= TT2f.FileCount(Fx, ProjDb);
    FRec.Add('1a', R1.Code = 0, 'exit=' + IntToStr(R1.Code));
    FRec.Add('1b', N1 = PROJECT_FILES, Format('expected 3 (App.dpr + 2 members), got %d -- 4 means the loose unit got in', [N1]));
    FRec.Add('1c', C4Rx(ScanType(Fx, ProjDb), 'project'), 'scan_type=' + ScanType(Fx, ProjDb));
    var R2: TC4Res:= Fx.Run(['index', Fx.P('proj'), '--db', ProjDb]);
    var N2: Integer:= TT2f.FileCount(Fx, ProjDb);
    FRec.Add('2a', R2.Code <> 0, 'exit=' + IntToStr(R2.Code) + ' -- 0 means it indexed');
    FRec.Add('2b', C4Rx(R2.Out, 'refusing to index a FOLDER') and C4Rx(R2.Out, '--project'), R2.Out);
    FRec.Add('2c', N2 = N1, Format('was %d, now %d -- the scope was widened', [N1, N2]));
    var RF: TC4Res:= Fx.Run(['index', Fx.P('proj\uMemberA.pas'), '--db', ProjDb]);
    FRec.Add('3a', RF.Code = 0, 'exit=' + IntToStr(RF.Code));
    FRec.Add('3b', TT2f.FileCount(Fx, ProjDb) = N1, Format('was %d, now %d', [N1, TT2f.FileCount(Fx, ProjDb)]));
    Fx.Put('lib\uLibOne.pas', 'unit uLibOne;'#10'interface'#10'implementation'#10'end.'#10);
    var LibDb: string:= Fx.P('lib\lib.sqlite');
    var R3: TC4Res:= Fx.Run(['index', Fx.P('lib'), '--db', LibDb]);
    FRec.Add('4a', R3.Code = 0, 'exit=' + IntToStr(R3.Code));
    FRec.Add('4b', C4Rx(ScanType(Fx, LibDb), 'library'), 'scan_type=' + ScanType(Fx, LibDb));
    var R4: TC4Res:= Fx.Run(['index', Fx.P('lib'), '--db', LibDb]);
    FRec.Add('4c', R4.Code = 0, 'exit=' + IntToStr(R4.Code) + ' -- RED means the refusal caught library databases too');
    TDirectory.CreateDirectory(Fx.P('anchorlike\_D-RAG'));
    Fx.Put('anchorlike\uAnchorOne.pas', 'unit uAnchorOne;'#10'interface'#10'implementation'#10'end.'#10);
    var R5: TC4Res:= Fx.Run(['index', Fx.P('anchorlike'), '--db', Fx.P('anchorlike\_D-RAG\p.sqlite')]);
    FRec.Add('5', R5.Code = 0, 'exit=' + IntToStr(R5.Code) + ' ' + R5.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexFolderIntoProjectDbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexFolderIntoProjectDbTest.F1FolderIntoProjectCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1FolderIntoProjectCheck', ['1a', '1b', '1c', '2a', '2b', '2c', '3a', '3b', '4a', '4b', '4c', '5']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexFolderIntoProjectDbTest);

end.
