unit DLT.T170k.IndexProjectScope;

/// <summary>Twin of run_index_project_scope.ps1: `index --project X.dproj` scans the COMPILE CLOSURE (plus sibling .dfm files and the project file), never the machine's library folders. Fixture App.dproj / App.dpr (UsedUnit, Main) with Helper reached via uses, Main.pas + Main.dfm (a form), and Orphan.pas referenced by nothing. Assertion 1 (cheap, first): `--dry-run` exits 0, no resolved scope entry lies outside the project tree, none is an IDE library / registry path. Assertion 2 (only when 1 held): the real index exits 0, indexes zero files outside the project tree, indexes UsedUnit.pas, Helper.pas, Main.pas, App.dpr and Main.dfm and does NOT index Orphan.pas.</summary>
/// <remarks>All 11 checks of the runner, one test case each (ids = the runner's Check names). The runner exits after assertion 1 when it failed (never starts a machine-wide index); the twin records the remaining checks as failed with "skipped" and never starts the real index in that case. Spawned engine on a scratch folder deleted at the end of the fixture. Category t170k.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_index_project_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t170k')]
  TDLT170kIndexProjectScopeTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ProjectScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.TwinKit,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170k.Common;

const
  CDpr =
    'program App;'#10 +
    ''#10 +
    'uses'#10 +
    '  UsedUnit in ''UsedUnit.pas'','#10 +
    '  Main in ''Main.pas'';'#10 +
    ''#10 +
    'begin'#10 +
    '  DoWork;'#10 +
    'end.'#10;
  CUsed =
    'unit UsedUnit;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'uses'#10 +
    '  Helper;'#10 +
    ''#10 +
    'procedure DoWork;'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'procedure DoWork;'#10 +
    'begin'#10 +
    '  HelpMe;'#10 +
    'end;'#10 +
    ''#10 +
    'end.'#10;
  CHelper =
    'unit Helper;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'procedure HelpMe;'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'procedure HelpMe;'#10 +
    'begin'#10 +
    'end;'#10 +
    ''#10 +
    'end.'#10;
  COrphan =
    'unit Orphan;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'procedure Nobody;'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'procedure Nobody;'#10 +
    'begin'#10 +
    'end;'#10 +
    ''#10 +
    'end.'#10;
  CMain =
    'unit Main;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'uses'#10 +
    '  Vcl.Forms, Vcl.StdCtrls;'#10 +
    ''#10 +
    'type'#10 +
    '  TfrmMain = class(TForm)'#10 +
    '    btnGo: TButton;'#10 +
    '    procedure btnGoClick(Sender: TObject);'#10 +
    '  end;'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    '{$R *.dfm}'#10 +
    ''#10 +
    'procedure TfrmMain.btnGoClick(Sender: TObject);'#10 +
    'begin'#10 +
    'end;'#10 +
    ''#10 +
    'end.'#10;
  CDfm =
    'object frmMain: TfrmMain'#10 +
    '  Left = 0'#10 +
    '  Top = 0'#10 +
    '  Caption = ''index-project-scope fixture'''#10 +
    '  object btnGo: TButton'#10 +
    '    Left = 8'#10 +
    '    Top = 8'#10 +
    '    Caption = ''Go'''#10 +
    '    OnClick = btnGoClick'#10 +
    '  end'#10 +
    'end'#10;
  CDproj =
    '<?xml version="1.0" encoding="utf-8"?>'#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '    <PropertyGroup>'#10 +
    '        <MainSource>App.dpr</MainSource>'#10 +
    '        <ProjectVersion>20.3</ProjectVersion>'#10 +
    '        <Platform>Win64</Platform>'#10 +
    '        <Config Condition="''$(Config)''==''''">Debug</Config>'#10 +
    '    </PropertyGroup>'#10 +
    '    <ItemGroup>'#10 +
    '        <DelphiCompile Include="App.dpr">'#10 +
    '            <MainSource>MainSource</MainSource>'#10 +
    '        </DelphiCompile>'#10 +
    '        <DCCReference Include="UsedUnit.pas"/>'#10 +
    '        <DCCReference Include="Main.pas"/>'#10 +
    '    </ItemGroup>'#10 +
    '</Project>'#10;

/// <summary>Records the checks of assertion 2 as failed, as the runner never reaches them.</summary>
procedure SkipRest(pRec: TS8Rec; const pIds: array of string);
begin
  for var Id: string in pIds do
    pRec.Add(Id, False, 'skipped: the scope assertions failed');
end;

procedure TDLT170kIndexProjectScopeTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1ProjectScopeCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t170k-projscope');
  try
    var Proj: string:= Fx.P('proj');
    Fx.Put('proj\App.dpr', CDpr);
    Fx.Put('proj\UsedUnit.pas', CUsed);
    Fx.Put('proj\Helper.pas', CHelper);
    Fx.Put('proj\Orphan.pas', COrphan);
    Fx.Put('proj\Main.pas', CMain);
    Fx.Put('proj\Main.dfm', CDfm);
    Fx.Put('proj\App.dproj', CDproj);
    var Dproj: string:= Fx.P('proj\App.dproj');
    var Db: string:= Fx.P('projscope.sqlite');
    var Dry: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dproj, '--db', Db, '--platform', 'Win64', '--dry-run', '--quiet']);
    FRec.Add('index --project --dry-run exits 0', Dry.ExitCode = 0, 'exit=' + IntToStr(Dry.ExitCode));
    var Scope: TList<string>:= TList<string>.Create;
    try
      for var L: string in Dry.Both.Replace(#13#10, #10).Split([#10]) do
        if TRegEx.IsMatch(L, '^\s\s([A-Za-z]:\\|\\\\)') then
          Scope.Add(L.Trim);
      var Outside: Integer:= 0;
      var First: string:= '';
      var LibLike: Integer:= 0;
      for var S: string in Scope do
      begin
        if not S.StartsWith(Proj, True) then
        begin
          Inc(Outside);
          if First = '' then
            First:= S;
        end;
        if TRegEx.IsMatch(S, 'embarcadero|\\Raize\\|CatalogRepository|Spring4D|OmniThread', [roIgnoreCase]) then
          Inc(LibLike);
      end;
      FRec.Add('no scope entry lies outside the project tree', Outside = 0, 'first offenders: ' + First);
      FRec.Add('no IDE library / registry path in the index scope', LibLike = 0, 'count=' + IntToStr(LibLike));
      if (Dry.ExitCode <> 0) or (Outside <> 0) or (LibLike <> 0) then
      begin
        SkipRest(FRec, ['index --project exits 0', 'ZERO indexed files outside the project tree', 'UsedUnit.pas is indexed', 'Helper.pas is indexed', 'Main.pas is indexed',
          'App.dpr is indexed', 'Main.dfm is indexed', 'Orphan.pas is NOT indexed']);
        Exit;
      end;
    finally
      Scope.Free;
    end;
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dproj, '--db', Db, '--platform', 'Win64', '--quiet']);
    FRec.Add('index --project exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode));
    var Files: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT path FROM files ORDER BY path');
    var Stray: Integer:= 0;
    for var I: Integer:= 0 to Files.Count - 1 do
      if not Files.Cell(I, 'path').StartsWith(Proj, True) then
        Inc(Stray);
    FRec.Add('ZERO indexed files outside the project tree', Stray = 0, 'count=' + IntToStr(Stray));
    FRec.Add('UsedUnit.pas is indexed', TT170k.HasLeaf(Files, 'path', 'UsedUnit.pas'));
    FRec.Add('Helper.pas is indexed', TT170k.HasLeaf(Files, 'path', 'Helper.pas'));
    FRec.Add('Main.pas is indexed', TT170k.HasLeaf(Files, 'path', 'Main.pas'));
    FRec.Add('App.dpr is indexed', TT170k.HasLeaf(Files, 'path', 'App.dpr'));
    FRec.Add('Main.dfm is indexed', TT170k.HasLeaf(Files, 'path', 'Main.dfm'));
    FRec.Add('Orphan.pas is NOT indexed', not TT170k.HasLeaf(Files, 'path', 'Orphan.pas'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT170kIndexProjectScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170kIndexProjectScopeTest.T1ProjectScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ProjectScopeCheck', ['index --project --dry-run exits 0', 'no scope entry lies outside the project tree', 'no IDE library / registry path in the index scope',
    'index --project exits 0', 'ZERO indexed files outside the project tree', 'UsedUnit.pas is indexed', 'Helper.pas is indexed', 'Main.pas is indexed', 'App.dpr is indexed',
    'Main.dfm is indexed', 'Orphan.pas is NOT indexed']);
  TDUnitX.RegisterTestFixture(TDLT170kIndexProjectScopeTest);

end.
