unit DLT.T3s6.FormsmapDfmNavFacts;

/// <summary>Twin of run_formsmap_dfm_nav_facts.ps1 (150 Y2, G14): forms-csv and menu-tree read each form's .dfm tree from the index's dfm_nav_nodes / dfm_nav_props fact tables instead of re-parsing the .dfm text. Identity: for every form fixture (formsmap, formsmap-scrub, -v4, -v6, -v8, -v9, dispatch-forms, menutree, dfm-nonascii and a generated one with a UTF-8-BOM and a Windows-1252 .dfm, non-ASCII captions, '+' continued and #nnn strings, a multi-line set, a collection with items and a TAction) forms-csv (and menu-tree --with-dfm where a project has .dfm menus) prints byte-identical output on the table path (default) and with DRAGLINT_NO_FILE_FACTS=1 (the text scan); only the time stamps are left out. Positive controls: ON1 / OFF1 (the DRAGLINT_DEBUG=1 lines `[dfm-nav] table` / `[dfm-nav] text`), STALE (a .dfm edited after the index is read from the text and the output shows the edit), U1-U3 (the UTF-8-BOM form's menu path and the non-ASCII caption).</summary>
/// <remarks>62 runner checks -> 62 tests, 1:1 (the ids are the runner's check names; data-dependent arms: ON1 / OFF1 exist only for fixture sets whose forms-csv reads a .dfm tree, the menu-tree pair only for sets whose .dfm files hold a TMainMenu / TdxBarManager / TPopupMenu; on the lane engine menutree and dfm-nonascii have no tree read, so they run "identity only", exactly as the runner's [note] lines). NOT twinned: the ABS arm (-BaseExe, an index built by an older engine; the runner skips it without that switch, so it is not among the 62). The generated fixture writes its non-ASCII bytes from character codes (this unit is 7-bit ASCII). The two debug environment variables are set in this process around ONE spawned engine call and cleared in a finally. Category t3s6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_formsmap_dfm_nav_facts.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s6')]
  TDLT3s6FormsmapDfmNavFactsTest = class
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
    procedure T1NavFactsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.DateUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s6.Common;

type
  /// <summary>One verb run with the debug environment.</summary>
  TNavRun = record
    /// <summary>Exit code.</summary>
    Code: Integer;
    /// <summary>stderr text.</summary>
    Err: string;
    /// <summary>stdout text.</summary>
    Out: string;
    /// <summary>Number of `[dfm-nav] table ` lines.</summary>
    Table: Integer;
    /// <summary>Number of `[dfm-nav] text ` lines.</summary>
    Text: Integer;
    /// <summary>The csv body without its footer (forms-csv runs only).</summary>
    Body: string;
  end;

/// <summary>Joins lines with CRLF.</summary>
function Lns(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + #13#10;
end;

/// <summary>Writes a generated fixture file in an encoding; the text gets CRLF line ends.</summary>
procedure PutGen(const pDir, pName, pText: string; pEnc: TEncoding);
begin
  TFile.WriteAllText(TPath.Combine(pDir, pName), pText.Replace(#13#10, #10).Replace(#10, #13#10), pEnc);
end;

/// <summary>Runs one verb with DRAGLINT_DEBUG=1 and, when pOff, DRAGLINT_NO_FILE_FACTS=1 for that call only.</summary>
function RunVerb(pFx: TC4Fx; const pArgs: array of string; pOff: Boolean): TNavRun;
begin
  SetEnvironmentVariable('DRAGLINT_DEBUG', '1');
  if pOff then
    SetEnvironmentVariable('DRAGLINT_NO_FILE_FACTS', '1');
  try
    var R: TDLProcResult:= TT3.Go(pFx, pArgs);
    Result.Code:= R.ExitCode;
    Result.Err:= R.StdErr;
    Result.Out:= R.StdOut;
    Result.Table:= TRegEx.Matches(R.StdErr, '\[dfm-nav\] table ').Count;
    Result.Text:= TRegEx.Matches(R.StdErr, '\[dfm-nav\] text ').Count;
    Result.Body:= '';
  finally
    SetEnvironmentVariable('DRAGLINT_DEBUG', nil);
    SetEnvironmentVariable('DRAGLINT_NO_FILE_FACTS', nil);
  end;
end;

/// <summary>The menu-tree/1 document without its time stamp. Since 2.7 --json gives this document; before, the switch was ignored and text came.</summary>
function WithoutStamp(const pJson: string): string;
begin
  Result:= TRegEx.Replace(pJson, '"generated":\s*"[^"]*"', '');
end;

/// <summary>The csv body without its footer (the footer carries a time stamp).</summary>
function CsvBody(const pPath: string): string;
begin
  if not TFile.Exists(pPath) then
    Exit('<no file>');
  Result:= TFile.ReadAllText(pPath);
  var I: Integer:= Result.LastIndexOf('"# forms-csv algorithm');
  if I >= 0 then
    Result:= Result.Substring(0, I);
end;

/// <summary>forms-csv over a project (or only a db) with the csv in the scratch folder; Body holds the csv without its footer.</summary>
function FormsCsv(pFx: TC4Fx; const pDb, pProj, pTag: string; pOff: Boolean): TNavRun;
begin
  var Csv: string:= pFx.P(pTag + '.csv');
  var Args: TArray<string>:= ['forms-csv', '--db', pDb, '--output', Csv];
  if pProj <> '' then
    Args:= ['forms-csv', '--project', pProj, '--db', pDb, '--output', Csv];
  Result:= RunVerb(pFx, Args, pOff);
  Result.Body:= CsvBody(Csv);
end;

procedure TDLT3s6FormsmapDfmNavFactsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s6navfacts');
  var Utf8Bom: TEncoding:= TUTF8Encoding.Create(True);
  var Cp1252: TEncoding:= TEncoding.GetEncoding(1252);  // dl:ok large-magic-number@b502, magic-literal@b502 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  try
    // the generated fixture (non-ASCII bytes are written from character codes, so the repo stays ASCII)
    var Gen: string:= Fx.P('navfx');
    TDirectory.CreateDirectory(Gen);
    var OUml: string:= Char($00D6);  // dl:ok magic-literal@b3a4 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var UUml: string:= Char($00DC);  // dl:ok magic-literal@7296 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var LUml: string:= Char($00FC);  // dl:ok magic-literal@817f -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var De: string:= Char($0414);  // dl:ok magic-literal@41ae -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    PutGen(Gen, 'NavFx.dpr', Lns(['program NavFx;', 'uses', '  Vcl.Forms,', '  uNavMain in ''uNavMain.pas'' {frmNavMain},', '  uNavChild in ''uNavChild.pas'' {frmNavChild},',
      '  uNavAnsi in ''uNavAnsi.pas'' {frmNavAnsi};', 'begin', '  Application.Initialize;', '  Application.CreateForm(TfrmNavMain, frmNavMain);', '  Application.Run;', 'end.']), TEncoding.ASCII);
    PutGen(Gen, 'NavFx.dproj', Lns(['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '  <PropertyGroup>', '    <MainSource>NavFx.dpr</MainSource>', '  </PropertyGroup>', '  <ItemGroup>',
      '    <DCCReference Include="uNavMain.pas"><Form>frmNavMain</Form><FormType>dfm</FormType></DCCReference>',
      '    <DCCReference Include="uNavChild.pas"><Form>frmNavChild</Form><FormType>dfm</FormType></DCCReference>',
      '    <DCCReference Include="uNavAnsi.pas"><Form>frmNavAnsi</Form><FormType>dfm</FormType></DCCReference>', '  </ItemGroup>', '</Project>']), TEncoding.ASCII);
    PutGen(Gen, 'uNavMain.pas', Lns(['unit uNavMain;', 'interface', 'uses', '  System.Classes, Vcl.Forms, Vcl.Menus, Vcl.StdCtrls, Vcl.ActnList, Vcl.ComCtrls, uNavChild, uNavAnsi;', 'type',
      '  TfrmNavMain = class(TForm)', '    mnuMain: TMainMenu;', '    mnuFile: TMenuItem;', '    mnuOpen: TMenuItem;', '    alMain: TActionList;', '    actAnsi: TAction;', '    btnAnsi: TButton;',
      '    sbMain: TStatusBar;', '    procedure mnuOpenClick(Sender: TObject);', '    procedure actAnsiExecute(Sender: TObject);', '  end;', 'var', '  frmNavMain: TfrmNavMain;', 'implementation', '{$R *.dfm}',
      'procedure TfrmNavMain.mnuOpenClick(Sender: TObject);', 'begin', '  TfrmNavChild.Create(Self).ShowModal;', 'end;', 'procedure TfrmNavMain.actAnsiExecute(Sender: TObject);', 'begin',
      '  TfrmNavAnsi.Create(Self).Show;', 'end;', 'end.']), TEncoding.ASCII);
    PutGen(Gen, 'uNavMain.dfm', Lns(['object frmNavMain: TfrmNavMain', '  Left = 0', '  Top = 0', '  Caption = ''Hauptfenster ''#220''bersicht''', '  Menu = mnuMain', '  object mnuMain: TMainMenu',
      '    object mnuFile: TMenuItem', '      Caption = ''&Datei''', '      object mnuOpen: TMenuItem', '        Caption = ''' + OUml + '&ffnen '' +', '          ''' + De + 'a''', '        OnClick = mnuOpenClick',
      '      end', '    end', '  end', '  object alMain: TActionList', '    object actAnsi: TAction', '      Caption = ''Gr' + LUml + 'n &Ansicht''', '      OnExecute = actAnsiExecute', '    end', '  end',
      '  object btnAnsi: TButton', '    Action = actAnsi', '    Anchors = [akLeft,', '      akTop]', '  end', '  object sbMain: TStatusBar', '    Panels = <', '      item', '        Text = ''x = y''',
      '        Width = 50', '      end>', '  end', 'end']), Utf8Bom);
    PutGen(Gen, 'uNavChild.pas', Lns(['unit uNavChild;', 'interface', 'uses', '  System.Classes, Vcl.Forms;', 'type', '  TfrmNavChild = class(TForm)', '  end;', 'var', '  frmNavChild: TfrmNavChild;',
      'implementation', '{$R *.dfm}', 'end.']), TEncoding.ASCII);
    PutGen(Gen, 'uNavChild.dfm', Lns(['object frmNavChild: TfrmNavChild', '  Caption = ''Child''', 'end']), TEncoding.ASCII);
    PutGen(Gen, 'uNavAnsi.pas', Lns(['unit uNavAnsi;', 'interface', 'uses', '  System.Classes, Vcl.Forms, Vcl.StdCtrls;', 'type', '  TfrmNavAnsi = class(TForm)', '    btnOk: TButton;',
      '    procedure btnOkClick(Sender: TObject);', '  end;', 'var', '  frmNavAnsi: TfrmNavAnsi;', 'implementation', '{$R *.dfm}', 'procedure TfrmNavAnsi.btnOkClick(Sender: TObject);', 'begin', '  Close;', 'end;',
      'end.']), TEncoding.ASCII);
    PutGen(Gen, 'uNavAnsi.dfm', Lns(['object frmNavAnsi: TfrmNavAnsi', '  Caption = ''' + UUml + 'ber (ANSI)''', '  object btnOk: TButton', '    Caption = ''' + UUml + 'bernehmen''', '    OnClick = btnOkClick',
      '  end', 'end']), Cp1252);

    // fixtures: copy each into the scratch folder (a scratch _D-RAG must not land in the repo)
    var Names: TArray<string>:= ['formsmap', 'formsmap-scrub', 'formsmap-v4', 'formsmap-v6', 'formsmap-v8', 'formsmap-v9', 'dispatch-forms', 'menutree', 'dfm-nonascii', 'navfx'];
    var NavBody: string:= '';
    var TreeSets: Integer:= 0;
    for var Name: string in Names do
    begin
      var Dir: string:= (if Name = 'navfx' then Gen else Fx.P('fx-' + Name));
      if Name <> 'navfx' then
        Fx.CopyFixture('tests\fixtures\' + Name, 'fx-' + Name);
      TDirectory.CreateDirectory(TPath.Combine(Dir, '_D-RAG'));
      TFile.WriteAllText(TPath.Combine(Dir, '_D-RAG\drag-lint-project.json'), '{ "ownRoots": ["."] }');
      var Db: string:= Fx.P(Name + '.sqlite');
      var Ri: TDLProcResult:= TT3.Go(Fx, ['index', Dir, '--db', Db]);
      FRec.Add(Name + ' index exits 0', Ri.ExitCode = 0, 'exit=' + IntToStr(Ri.ExitCode));
      var Proj: string:= '';
      var Projs: TArray<string>:= TDirectory.GetFiles(Dir, '*.dproj');
      TArray.Sort<string>(Projs);
      if Length(Projs) > 0 then
        Proj:= Projs[0];
      var ROn: TNavRun:= FormsCsv(Fx, Db, Proj, Name + '-on', False);
      var ROff: TNavRun:= FormsCsv(Fx, Db, Proj, Name + '-off', True);
      FRec.Add(Name + ' forms-csv exits 0 on both paths', (ROn.Code = 0) and (ROff.Code = 0), 'on=' + IntToStr(ROn.Code) + ' off=' + IntToStr(ROff.Code));
      FRec.Add(Name + ' ID forms-csv byte-identical ON vs OFF', ROn.Body = ROff.Body, 'on=' + IntToStr(Length(ROn.Body)) + ' off=' + IntToStr(Length(ROff.Body)) + ' chars');
      if (ROn.Table + ROn.Text + ROff.Table + ROff.Text) > 0 then
      begin
        Inc(TreeSets);
        FRec.Add(Name + ' ON1 trees read from the table', (ROn.Table > 0) and (ROn.Text = 0), 'table=' + IntToStr(ROn.Table) + ' text=' + IntToStr(ROn.Text));
        FRec.Add(Name + ' OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text', (ROff.Table = 0) and (ROff.Text > 0), 'table=' + IntToStr(ROff.Table) + ' text=' + IntToStr(ROff.Text));
      end;
      if Name = 'navfx' then
        NavBody:= ROn.Body;
      var HasMenuDfm: Boolean:= False;
      if Proj <> '' then
        for var D: string in TDirectory.GetFiles(Dir, '*.dfm') do
          if TRegEx.IsMatch(TFile.ReadAllText(D, TEncoding.ASCII), 'TMainMenu|TdxBarManager|TPopupMenu', [roIgnoreCase]) then
            HasMenuDfm:= True;
      if HasMenuDfm then
      begin
        var MOn: TNavRun:= RunVerb(Fx, ['menu-tree', '--project', Proj, '--db', Db, '--with-dfm', '--json'], False);
        var MOff: TNavRun:= RunVerb(Fx, ['menu-tree', '--project', Proj, '--db', Db, '--with-dfm', '--json'], True);
        FRec.Add(Name + ' ID menu-tree --with-dfm byte-identical ON vs OFF', (MOn.Code = MOff.Code) and MOn.Out.TrimLeft.StartsWith('{') and (WithoutStamp(MOn.Out) = WithoutStamp(MOff.Out)), 'code ' + IntToStr(MOn.Code) + '/' + IntToStr(MOff.Code) + ' len ' + IntToStr(Length(MOn.Out)) + '/' + IntToStr(Length(MOff.Out)));
        FRec.Add(Name + ' ON1 menu-tree reads the table', (MOn.Table > 0) and (MOn.Text = 0), 'table=' + IntToStr(MOn.Table) + ' text=' + IntToStr(MOn.Text));
      end;
    end;
    FRec.Add('forms-csv read .dfm trees in at least 7 fixture sets (not vacuous)', TreeSets >= 7, 'sets=' + IntToStr(TreeSets));  // dl:ok magic-literal@b4f6 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check

    // U1 / U2: the UTF-8-BOM form decoded properly (row of the child form)
    var T: TFormsCsv:= TT3s6.ParseFormsCsv(NavBody, 0);
    // forms-csv writes every non-ASCII char as \uXXXX (lowercase hex)
    var WantChild: string:= 'Main menu: Datei > ' + #$5C + 'u00d6ffnen ' + #$5C + 'u0414a';
    FRec.Add('U1 child form opened by the UTF-8-BOM menu path', T.HasRow('frmNavChild') and (T.Cell('frmNavChild', 'How to open') = WantChild), 'want [' + WantChild + '] got [' + T.Cell('frmNavChild', 'How to open') + ']');
    FRec.Add('U2 action caption decoded from the UTF-8-BOM .dfm', T.HasRow('frmNavAnsi') and T.Cell('frmNavAnsi', 'How to open').Contains('Gr' + #$5C + 'u00fcn Ansicht'), 'got [' + T.Cell('frmNavAnsi', 'How to open') + ']');

    // U3: menu-tree --with-dfm shows the UTF-8-BOM form's menu (base: the BOM file gave no root)
    var U3: TNavRun:= RunVerb(Fx, ['menu-tree', '--project', TPath.Combine(Gen, 'NavFx.dproj'), '--db', Fx.P('navfx.sqlite'), '--with-dfm'], False);
    FRec.Add('U3 menu-tree --with-dfm lists the UTF-8-BOM form menu', (U3.Code = 0) and C4Rx(U3.Out, 'Datei'), 'code=' + IntToStr(U3.Code) + ' out=[' + U3.Out + ']');

    // STALE: edit the .dfm after the index; the table must not answer it
    var MainDfm: string:= TPath.Combine(Gen, 'uNavMain.dfm');
    var Txt: string:= TFile.ReadAllText(MainDfm, Utf8Bom);
    TFile.WriteAllText(MainDfm, Txt.Replace('&Datei', '&Datei2'), Utf8Bom);
    TFile.SetLastWriteTimeUtc(MainDfm, IncMinute(TTimeZone.Local.ToUniversalTime(Now), 5));  // dl:ok magic-literal@46ae -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var NavProj: string:= TPath.Combine(Gen, 'NavFx.dproj');
    var SOn: TNavRun:= FormsCsv(Fx, Fx.P('navfx.sqlite'), NavProj, 'stale-on', False);
    var SOff: TNavRun:= FormsCsv(Fx, Fx.P('navfx.sqlite'), NavProj, 'stale-off', True);
    FRec.Add('STALE edited .dfm read from text on the default path', TRegEx.Matches(SOn.Err, '\[dfm-nav\] text [^\r\n]*uNavMain\.dfm').Count > 0, SOn.Err);
    FRec.Add('STALE output shows the edit and equals the text path', C4Rx(SOn.Body, 'Datei2') and (SOn.Body = SOff.Body));
  finally
    Cp1252.Free;
    Utf8Bom.Free;
    Fx.Free;
  end;
end;

procedure TDLT3s6FormsmapDfmNavFactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s6FormsmapDfmNavFactsTest.T1NavFactsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REG: formsmap index exits 0
  //REG: formsmap forms-csv exits 0 on both paths
  //REG: formsmap ID forms-csv byte-identical ON vs OFF
  //REG: formsmap ON1 trees read from the table
  //REG: formsmap OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text
  //REG: formsmap-scrub index exits 0
  //REG: formsmap-scrub forms-csv exits 0 on both paths
  //REG: formsmap-scrub ID forms-csv byte-identical ON vs OFF
  //REG: formsmap-scrub ON1 trees read from the table
  //REG: formsmap-scrub OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text
  //REG: formsmap-v4 index exits 0
  //REG: formsmap-v4 forms-csv exits 0 on both paths
  //REG: formsmap-v4 ID forms-csv byte-identical ON vs OFF
  //REG: formsmap-v4 ON1 trees read from the table
  //REG: formsmap-v4 OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text
  //REG: formsmap-v6 index exits 0
  //REG: formsmap-v6 forms-csv exits 0 on both paths
  //REG: formsmap-v6 ID forms-csv byte-identical ON vs OFF
  //REG: formsmap-v6 ON1 trees read from the table
  //REG: formsmap-v6 OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text
  //REG: formsmap-v6 ID menu-tree --with-dfm byte-identical ON vs OFF
  //REG: formsmap-v6 ON1 menu-tree reads the table
  //REG: formsmap-v8 index exits 0
  //REG: formsmap-v8 forms-csv exits 0 on both paths
  //REG: formsmap-v8 ID forms-csv byte-identical ON vs OFF
  //REG: formsmap-v8 ON1 trees read from the table
  //REG: formsmap-v8 OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text
  //REG: formsmap-v8 ID menu-tree --with-dfm byte-identical ON vs OFF
  //REG: formsmap-v8 ON1 menu-tree reads the table
  //REG: formsmap-v9 index exits 0
  //REG: formsmap-v9 forms-csv exits 0 on both paths
  //REG: formsmap-v9 ID forms-csv byte-identical ON vs OFF
  //REG: formsmap-v9 ON1 trees read from the table
  //REG: formsmap-v9 OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text
  //REG: formsmap-v9 ID menu-tree --with-dfm byte-identical ON vs OFF
  //REG: formsmap-v9 ON1 menu-tree reads the table
  //REG: dispatch-forms index exits 0
  //REG: dispatch-forms forms-csv exits 0 on both paths
  //REG: dispatch-forms ID forms-csv byte-identical ON vs OFF
  //REG: dispatch-forms ON1 trees read from the table
  //REG: dispatch-forms OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text
  //REG: menutree index exits 0
  //REG: menutree forms-csv exits 0 on both paths
  //REG: menutree ID forms-csv byte-identical ON vs OFF
  //REG: menutree ID menu-tree --with-dfm byte-identical ON vs OFF
  //REG: menutree ON1 menu-tree reads the table
  //REG: dfm-nonascii index exits 0
  //REG: dfm-nonascii forms-csv exits 0 on both paths
  //REG: dfm-nonascii ID forms-csv byte-identical ON vs OFF
  //REG: navfx index exits 0
  //REG: navfx forms-csv exits 0 on both paths
  //REG: navfx ID forms-csv byte-identical ON vs OFF
  //REG: navfx ON1 trees read from the table
  //REG: navfx OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text
  //REG: navfx ID menu-tree --with-dfm byte-identical ON vs OFF
  //REG: navfx ON1 menu-tree reads the table
  //REGISTRY-BEGIN
  TC4Registry.Add('T1NavFactsCheck', [
    'forms-csv read .dfm trees in at least 7 fixture sets (not vacuous)', 'U1 child form opened by the UTF-8-BOM menu path',
    'U2 action caption decoded from the UTF-8-BOM .dfm', 'U3 menu-tree --with-dfm lists the UTF-8-BOM form menu',
    'STALE edited .dfm read from text on the default path', 'STALE output shows the edit and equals the text path', 'formsmap index exits 0',
    'formsmap forms-csv exits 0 on both paths', 'formsmap ID forms-csv byte-identical ON vs OFF', 'formsmap ON1 trees read from the table',
    'formsmap OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text', 'formsmap-scrub index exits 0', 'formsmap-scrub forms-csv exits 0 on both paths',
    'formsmap-scrub ID forms-csv byte-identical ON vs OFF', 'formsmap-scrub ON1 trees read from the table',
    'formsmap-scrub OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text', 'formsmap-v4 index exits 0', 'formsmap-v4 forms-csv exits 0 on both paths',
    'formsmap-v4 ID forms-csv byte-identical ON vs OFF', 'formsmap-v4 ON1 trees read from the table',
    'formsmap-v4 OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text', 'formsmap-v6 index exits 0', 'formsmap-v6 forms-csv exits 0 on both paths',
    'formsmap-v6 ID forms-csv byte-identical ON vs OFF', 'formsmap-v6 ON1 trees read from the table',
    'formsmap-v6 OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text', 'formsmap-v6 ID menu-tree --with-dfm byte-identical ON vs OFF',
    'formsmap-v6 ON1 menu-tree reads the table', 'formsmap-v8 index exits 0', 'formsmap-v8 forms-csv exits 0 on both paths',
    'formsmap-v8 ID forms-csv byte-identical ON vs OFF', 'formsmap-v8 ON1 trees read from the table',
    'formsmap-v8 OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text', 'formsmap-v8 ID menu-tree --with-dfm byte-identical ON vs OFF',
    'formsmap-v8 ON1 menu-tree reads the table', 'formsmap-v9 index exits 0', 'formsmap-v9 forms-csv exits 0 on both paths',
    'formsmap-v9 ID forms-csv byte-identical ON vs OFF', 'formsmap-v9 ON1 trees read from the table',
    'formsmap-v9 OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text', 'formsmap-v9 ID menu-tree --with-dfm byte-identical ON vs OFF',
    'formsmap-v9 ON1 menu-tree reads the table', 'dispatch-forms index exits 0', 'dispatch-forms forms-csv exits 0 on both paths',
    'dispatch-forms ID forms-csv byte-identical ON vs OFF', 'dispatch-forms ON1 trees read from the table',
    'dispatch-forms OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text', 'menutree index exits 0', 'menutree forms-csv exits 0 on both paths',
    'menutree ID forms-csv byte-identical ON vs OFF', 'menutree ID menu-tree --with-dfm byte-identical ON vs OFF', 'menutree ON1 menu-tree reads the table',
    'dfm-nonascii index exits 0', 'dfm-nonascii forms-csv exits 0 on both paths', 'dfm-nonascii ID forms-csv byte-identical ON vs OFF', 'navfx index exits 0',
    'navfx forms-csv exits 0 on both paths', 'navfx ID forms-csv byte-identical ON vs OFF', 'navfx ON1 trees read from the table',
    'navfx OFF1 DRAGLINT_NO_FILE_FACTS=1 reads the text', 'navfx ID menu-tree --with-dfm byte-identical ON vs OFF', 'navfx ON1 menu-tree reads the table']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s6FormsmapDfmNavFactsTest);

end.
