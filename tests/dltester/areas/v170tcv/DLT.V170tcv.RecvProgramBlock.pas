unit DLT.V170tcv.RecvProgramBlock;

/// <summary>Twin of run_recv_program_block.ps1 (spec 2026-11-06-recv-undecidable): a dotted call in a PROGRAM's main block (`Application.Initialize` in the .dpr) has no enclosing routine, yet it must still bind to the library oracle name (Vcl.Forms.TApplication.*) as the same call in a unit does; a program whose OWN unit declares a unit-level `MyApp` is not answered from the library, and an unknown head stays unbound.</summary>
/// <remarks>Check for check with the runner (3 + 5 = 8 checks: library index, app index, the sites were read, P1..P5). The runner's dynamic "(got ...)" tails are the check detail, not part of the id. Every engine call is a TT3.Go from the scratch folder; the fixture units are written by the twin, no repo fixture. Category V170tcv.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_recv_program_block.ps1 twin.</summary>
  [TestFixture]
  [Category('V170tcv')]
  TDLV170tcvRecvProgramBlockTest = class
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
    procedure T1RecvProgramBlockCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  IdLib = 'V library index built';
  IdApp = 'V app index built';
  IdSites = 'V the sites were read';
  IdP1 = 'P1 App.dpr Application.Initialize -> external Vcl.Forms.TApplication.Initialize';
  IdP2 = 'P2 App.dpr Application.Run -> external Vcl.Forms.TApplication.Run';
  IdP3 = 'P3 uA.pas Application.Run -> external Vcl.Forms.TApplication.Run';
  IdP4 = 'P4 CONTROL App.dpr MyApp.Run gets no library name';
  IdP5 = 'P5 CONTROL App.dpr NoSuchHead.Run gets no library name';
  MinSites = 5;
  ColFile = 1;
  ColRcv = 2;
  ColName = 3;
  ColExt = 4;
  ColEdge = 5;
  SrcSystem = 'unit System;'#10'interface'#10'type'#10'  TObject = class'#10'  end;'#10'implementation'#10'end.'#10;
  SrcForms = 'unit Vcl.Forms;'#10'interface'#10'type'#10'  TApplication = class(TObject)'#10'  public'#10'    procedure Initialize;'#10
    + '    procedure Run;'#10'  end;'#10'var'#10'  Application: TApplication;'#10'  MyApp: TApplication;'#10'implementation'#10
    + 'procedure TApplication.Initialize; begin end;'#10'procedure TApplication.Run; begin end;'#10'end.'#10;
  SrcUnitA = 'unit uA;'#10'interface'#10'uses Vcl.Forms;'#10'type'#10'  TMine = class'#10'  public'#10'    procedure Run;'#10'  end;'#10
    + 'var'#10'  MyApp: TMine;'#10'procedure Go;'#10'implementation'#10'procedure TMine.Run; begin end;'#10'procedure Go;'#10'begin'#10
    + '  Application.Run;'#10'end;'#10'end.'#10;
  SrcDpr = 'program App;'#10#10'uses'#10'  Vcl.Forms,'#10'  uA in ''uA.pas'';'#10#10'begin'#10'  Application.Initialize;'#10
    + '  Application.Run;'#10'  MyApp.Run;'#10'  NoSuchHead.Run;'#10'end.'#10;
  SiteQuery = 'SELECT '''' p, f.path, r.receiver_text, r.name_text, coalesce(r.external_target,''''), coalesce(t.qualified_name,'''') '
    + 'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges c ON c.ref_id = r.id '
    + 'LEFT JOIN symbols t ON t.id = c.target_symbol_id WHERE r.kind = ''call'' AND r.receiver_text <> ''''';

function FindSite(const pRows: TTwinRows; const pFile, pRcv, pName: string): TArray<string>;
begin
  Result:= nil;
  for var R: TArray<string> in pRows.Rows do
    if (Length(R) > ColEdge) and SameText(ExtractFileName(R[ColFile]), pFile) and SameStr(R[ColRcv], pRcv) and SameStr(R[ColName], pName) then
      Exit(R);
end;

procedure TDLV170tcvRecvProgramBlockTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v170tcv-recvprog');
  try
    Fx.Put('lib\System.pas', SrcSystem);
    Fx.Put('lib\Vcl.Forms.pas', SrcForms);
    Fx.Put('app\uA.pas', SrcUnitA);
    Fx.Put('app\App.dpr', SrcDpr);
    var LibDb: string:= Fx.P('lib.sqlite');
    var AppDb: string:= Fx.P('app.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]);
    FRec.Add(IdLib, TFile.Exists(LibDb), LibDb);
    TT3.Go(Fx, ['index', '--project', Fx.P('app\App.dpr'), '--db', AppDb, '--library-db', LibDb]);
    FRec.Add(IdApp, TFile.Exists(AppDb), AppDb);
    var Rows: TTwinRows:= TT3.Sql(Fx, AppDb, SiteQuery);
    FRec.Add(IdSites, Length(Rows.Rows) >= MinSites, 'sites=' + IntToStr(Length(Rows.Rows)));
    var S: TArray<string>:= FindSite(Rows, 'App.dpr', 'Application', 'Initialize');
    FRec.Add(IdP1, (S <> nil) and SameStr(S[ColExt], 'Vcl.Forms.TApplication.Initialize'), 'got ext=' + (if S <> nil then S[ColExt] else '<none>'));
    S:= FindSite(Rows, 'App.dpr', 'Application', 'Run');
    FRec.Add(IdP2, (S <> nil) and SameStr(S[ColExt], 'Vcl.Forms.TApplication.Run'), 'got ext=' + (if S <> nil then S[ColExt] else '<none>'));
    S:= FindSite(Rows, 'uA.pas', 'Application', 'Run');
    FRec.Add(IdP3, (S <> nil) and SameStr(S[ColExt], 'Vcl.Forms.TApplication.Run'), 'got ext=' + (if S <> nil then S[ColExt] else '<none>'));
    S:= FindSite(Rows, 'App.dpr', 'MyApp', 'Run');
    FRec.Add(IdP4, (S <> nil) and (S[ColExt] = ''), 'got ext=' + (if S <> nil then S[ColExt] else '<none>'));
    S:= FindSite(Rows, 'App.dpr', 'NoSuchHead', 'Run');
    FRec.Add(IdP5, (S <> nil) and (S[ColExt] = ''), 'got ext=' + (if S <> nil then S[ColExt] else '<none>'));
  finally
    Fx.Free;
  end;
end;

procedure TDLV170tcvRecvProgramBlockTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV170tcvRecvProgramBlockTest.T1RecvProgramBlockCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RecvProgramBlockCheck', [IdLib, IdApp, IdSites, IdP1, IdP2, IdP3, IdP4, IdP5]);
  TDUnitX.RegisterTestFixture(TDLV170tcvRecvProgramBlockTest);

end.
