unit DLT.T4fs13.TypeatIndexFirst;

/// <summary>Twin of run_typeat_index_first.ps1 (1.52 EXTGAPS D7b): typeat / hover answer a bare identifier from the INDEXED ref first. Fixture: AaTool declares the property TTool.Application, ZzGlob a global Application; the program uses both (AaTool first), so a by-name lookup reaches the property first; the ref binds ZzGlob.Application. Optional arm: `uses Vcl.Forms` binds an external target (typeat and `usages --name Vcl.Forms.Application` agree).</summary>
/// <remarks>Twin of run_typeat_index_first.ps1; 8 checks as the runner (1:1, same labels). The runner's library arm runs only when the index holds an external_target Vcl.Forms.Application (its SKIP otherwise): the twin asserts the same condition and Assert.Pass-es the three library tests when it does not hold. The library DB is a scratch COPY of the platform library (DLT.T3s5b.Common TT3s5bLib), never the real file. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_typeat_index_first.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13TypeatIndexFirstTest = class
  strict private
    FRec: TC4Rec;
    FLibArm: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S13TypeatCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s5b.Common,
  DLT.T4f.Common;

const
  IdIdx = 'index fixture exits 0';
  IdBind = 'resolver binds the program ref to ZzGlob.Application';
  IdTy1 = 'typeat names ZzGlob.Application';
  IdTy2 = 'typeat does NOT name the class property AaTool.TTool.Application';
  IdQ = 'AaTool.TTool.Application still indexed';
  IdLib1 = 'typeat on a library-bound ref names Vcl.Forms.Application';
  IdLib2 = 'typeat on a library-bound ref does NOT name AaTool.TTool.Application';
  IdLib3 = 'usages --name Vcl.Forms.Application counts the library-bound read';
  SrcTool = '''
    unit AaTool;

    interface

    type
      TTool = class
      private
        FApplication: Integer;
      public
        property Application: Integer read FApplication write FApplication;
      end;

    implementation

    end.
    ''';
  SrcGlob = '''
    unit ZzGlob;

    interface

    type
      TApp = class
      public
        procedure Run;
      end;

    var
      Application: TApp;

    implementation

    procedure TApp.Run;
    begin
    end;

    end.
    ''';
  SrcDpr = '''
    program IdxFirst;

    uses
      AaTool,
      ZzGlob;

    begin
      Application.Run;
    end.
    ''';
  SrcDpr2 = '''
    program IdxVcl;

    uses
      AaTool,
      Vcl.Forms;

    begin
      Application.Initialize;
    end.
    ''';
  RefSql = 'select s.qualified_name from refs r join files f on f.id=r.file_id join symbols s on s.id=r.symbol_id where f.path like ''%IdxFirst.dpr'' and r.name_text=''Application''';
  ExtSql = 'select r.external_target from refs r join files f on f.id=r.file_id where f.path like ''%IdxVcl.dpr'' and r.name_text=''Application'' and r.external_target is not null';

procedure TDLT4fs13TypeatIndexFirstTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-typeat');
  try
    var Eng: string:= TT3.Exe;
    var Work: string:= Fx.Work;
    Fx.Put('src\AaTool.pas', SrcTool);
    Fx.Put('src\ZzGlob.pas', SrcGlob);
    Fx.Put('src\IdxFirst.dpr', SrcDpr);
    var Db: string:= TT4fDb.Guard(Fx.P('idx.sqlite'));
    var Ix: TDLProcResult:= TDLProcess.Run(Eng, ['index', Fx.P('src'), '--db', Db], Work);
    FRec.Add(IdIdx, Ix.ExitCode = 0, Ix.Both);
    var RefOut: string:= TDLProcess.Run(Eng, ['sql', '--db', Db, '--query', RefSql], Work).Both;
    FRec.Add(IdBind, TRegEx.IsMatch(RefOut, 'ZzGlob\.Application'), RefOut);
    var Out1: string:= TDLProcess.Run(Eng, ['typeat', Fx.P('src\IdxFirst.dpr') + ':8:3', '--db', Db], Work).Both;
    FRec.Add(IdTy1, TRegEx.IsMatch(Out1, 'Resolved:\s+ZzGlob\.Application\s*(\r|\n|$)'), Out1);
    FRec.Add(IdTy2, not TRegEx.IsMatch(Out1, 'AaTool\.TTool\.Application'), Out1);
    var Q: string:= TDLProcess.Run(Eng, ['query', '--qname', 'AaTool.TTool.Application', '--db', Db], Work).Both;
    FRec.Add(IdQ, TRegEx.IsMatch(Q, 'AaTool\.TTool\.Application'), Q);

    Fx.Put('src2\AaTool.pas', SrcTool);
    Fx.Put('src2\IdxVcl.dpr', SrcDpr2);
    var Db2: string:= TT4fDb.Guard(Fx.P('idx2.sqlite'));
    var IdxArgs: TArray<string>:= ['index', Fx.P('src2'), '--db', Db2];
    if TT3s5bLib.Available then
      IdxArgs:= IdxArgs + ['--library-db', TT3s5bLib.Path];
    TDLProcess.Run(Eng, IdxArgs, Work);
    var Ext: string:= TDLProcess.Run(Eng, ['sql', '--db', Db2, '--query', ExtSql], Work).Both;
    FLibArm:= TRegEx.IsMatch(Ext, 'Vcl\.Forms\.Application');
    if FLibArm then
    begin
      var Out2: string:= TDLProcess.Run(Eng, ['typeat', Fx.P('src2\IdxVcl.dpr') + ':8:3', '--db', Db2], Work).Both;
      FRec.Add(IdLib1, TRegEx.IsMatch(Out2, 'Resolved:\s+Vcl\.Forms\.Application'), Out2);
      FRec.Add(IdLib2, not TRegEx.IsMatch(Out2, 'AaTool\.TTool\.Application'), Out2);
      var U: string:= TDLProcess.Run(Eng, ['usages', '--name', 'Vcl.Forms.Application', '--db', Db2], Work).Both;
      FRec.Add(IdLib3, TRegEx.IsMatch(U, 'reads: 1\b'), U);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs13TypeatIndexFirstTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13TypeatIndexFirstTest.T1S13TypeatCheck(const pId: string);
begin
  if ((pId = IdLib1) or (pId = IdLib2) or (pId = IdLib3)) and not FLibArm then
  begin
    Assert.Pass('SKIP: library-bound ref: no external_target Vcl.Forms.Application (library DB ' + TT3s5bLib.Source + ' missing or does not bind)');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S13TypeatCheck', [IdIdx, IdBind, IdTy1, IdTy2, IdQ, IdLib1, IdLib2, IdLib3]);
  TDUnitX.RegisterTestFixture(TDLT4fs13TypeatIndexFirstTest);

end.
