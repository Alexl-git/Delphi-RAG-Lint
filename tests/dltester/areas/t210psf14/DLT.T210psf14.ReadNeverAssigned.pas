unit DLT.T210psf14.ReadNeverAssigned;
// positive-control: read-never-assigned

/// <summary>Twin of run_read_never_assigned.ps1: read-never-assigned fires on exactly the five TRIGGER markers of uRnaDecl.pas (message names the global), stays silent on the twenty CONTROL markers, is ON by default and off under --disable, and once five exempting writes are turned into reads the five positive controls fire too.</summary>
/// <remarks>One test per Check of the runner (same names, the per-marker Checks expanded); the scenario runs once in SetupFixture. The engine is SPAWNED (TT3.Go). The runner's own LineOf reads the ORIGINAL fixture, as here. Category t210psf14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_read_never_assigned.ps1 twin.</summary>
  [TestFixture]
  [Category('t210psf14')]
  TDLT210psf14ReadNeverAssignedTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ReadNeverAssignedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs2.Common,
  DLT.T210psf14.Common;

type
  TRnaEdit = array[0..3] of string;

const
  CRule = 'read-never-assigned';
  CTriggers: array[0..4] of string = ('TRIGGER-FIELD', 'TRIGGER-OBJ', 'TRIGGER-GLOBAL', 'TRIGGER-BARENAME', 'TRIGGER-QUALIFIED');
  CControls: array[0..19] of string = ('CONTROL-CROSSUNIT', 'CONTROL-SELFWRITE', 'CONTROL-HARDCAST', 'CONTROL-WITH', 'CONTROL-VARARG',
    'CONTROL-OUTARG', 'CONTROL-RTLVAR', 'CONTROL-PROPSETTER', 'CONTROL-UNREAD', 'CONTROL-ADDR',
    'CONTROL-PUBLISHED', 'CONTROL-DEFAULTSECTION', 'CONTROL-INIT', 'CONTROL-VALUEINIT',
    'CONTROL-ABSBASE', 'CONTROL-ABSOLUTE', 'CONTROL-INC', 'CONTROL-TYPEDCONST', 'CONTROL-UNRESOLVED', 'CONTROL-SETTEXTBUF');
  CEdits: array[0..4] of TRnaEdit = (
    ('U', 'TRnaHolder(pObj).FCast:= 3;', 'RnaShow(TRnaHolder(pObj).FCast);', 'CONTROL-HARDCAST'),
    ('U', 'with H do FWith:= 5;', 'with H do RnaShow(FWith);', 'CONTROL-WITH'),
    ('D', 'Fill(FVarArg);', 'RnaShow(FVarArg);', 'CONTROL-VARARG'),
    ('D', 'read FSize write FSize;', 'read FSize;', 'CONTROL-PROPSETTER'),
    ('D', 'GInitSec:= 4;', 'RnaShow(GInitSec);', 'CONTROL-INIT'));

function CountAtLine(const pSet: TArray<TTwinFind>; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pSet do
    if F.Line = pLine then
      Inc(Result);
end;

function InDecl(const pAll: TArray<TTwinFind>): TArray<TTwinFind>;
begin
  Result:= TT5.OfRule(pAll, CRule, 'uRnaDecl.pas');
end;

procedure TDLT210psf14ReadNeverAssignedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t210psf14rna');
  try
    TT5.CopySrc(Fx, 'tests\lint-project\read-never-assigned', 'src');
    var Decl: string:= Fx.P('src\uRnaDecl.pas');
    var Db: string:= Fx.P('rna.sqlite');
    // The runner gets ShlObj's IFileViewer.Show(var pvsi) from the platform library manifest beside -Exe; the battery's engine copy has no manifest, so the twin indexes a stand-in library unit with the same var-mode Show.
    TDirectory.CreateDirectory(Fx.P('lib'));
    TFile.WriteAllText(Fx.P('lib\uRnaShlObj.pas'), 'unit uRnaShlObj;'#13#10'interface'#13#10'type'#13#10'  IRnaFileViewer = interface'#13#10'    function Show(var pvsi: Integer): Integer;'#13#10'  end;'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
    var Lib: string:= Fx.P('lib.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib]);
    FRec.Add('index exits 0', TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]).ExitCode = 0);

    var A: TArray<TTwinFind>:= InDecl(TT5.Json(Fx, ['lint-all', '--db', Db, '--db', Lib, '--rule', CRule]));
    FRec.Add('run 1: exactly 5 findings', Length(A) = 5, 'count=' + IntToStr(Length(A)));
    for var T: string in CTriggers do
      FRec.Add(T + ' fires', CountAtLine(A, TP14.MarkerLine(Decl, T)) = 1);
    var Msg: TArray<TTwinFind>:= nil;
    for var F: TTwinFind in A do
      if F.Line = TP14.MarkerLine(Decl, 'TRIGGER-GLOBAL') then
        Msg:= Msg + [F];
    FRec.Add('message names the global', (Length(Msg) = 1) and Msg[0].Msg.ToLower.Contains('glimit'));
    for var C: string in CControls do
      FRec.Add(C + ' stays silent', CountAtLine(A, TP14.MarkerLine(Decl, C)) = 0);

    var Def: TArray<TTwinFind>:= InDecl(TT5.Json(Fx, ['lint-all', '--db', Db, '--db', Lib]));
    FRec.Add('run 1b ON by default: plain lint-all gives the same 5', Length(Def) = 5, 'count=' + IntToStr(Length(Def)));

    var R2: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Db, '--db', Lib, '--disable', CRule]);
    FRec.Add('run 2 is not vacuous (lint-all returned findings)', Length(R2) > 0);
    FRec.Add('run 2 --disable: no finding of the rule', Length(InDecl(R2)) = 0);

    var Sd: string:= Fx.P('src\uRnaDecl.pas');
    var Su: string:= Fx.P('src\uRnaUse.pas');
    var Td: string:= TFile.ReadAllText(Sd, TEncoding.ASCII);
    var Tu: string:= TFile.ReadAllText(Su, TEncoding.ASCII);
    for var E: TRnaEdit in CEdits do
    begin
      var Txt: string:= if E[0] = 'D' then Td else Tu;
      FRec.Add('fixture spells ''' + E[1] + '''', Txt.Contains(E[1]));
      if E[0] = 'D' then
        Td:= Td.Replace(E[1], E[2])
      else
        Tu:= Tu.Replace(E[1], E[2]);
    end;
    TFile.WriteAllText(Sd, Td, TEncoding.ASCII);
    TFile.WriteAllText(Su, Tu, TEncoding.ASCII);
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var C3: TArray<TTwinFind>:= InDecl(TT5.Json(Fx, ['lint-all', '--db', Db, '--db', Lib, '--rule', CRule]));
    FRec.Add('run 3: 5 triggers + 5 positive controls', Length(C3) = 10, 'count=' + IntToStr(Length(C3)));
    for var E: TRnaEdit in CEdits do
      FRec.Add('run 3 ' + E[3] + ' fires once its write is gone', CountAtLine(C3, TP14.MarkerLine(Decl, E[3])) = 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT210psf14ReadNeverAssignedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210psf14ReadNeverAssignedTest.T1ReadNeverAssignedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['index exits 0', 'run 1: exactly 5 findings'];
  for var T: string in CTriggers do
    Result:= Result + [T + ' fires'];
  Result:= Result + ['message names the global'];
  for var C: string in CControls do
    Result:= Result + [C + ' stays silent'];
  Result:= Result + ['run 1b ON by default: plain lint-all gives the same 5', 'run 2 is not vacuous (lint-all returned findings)', 'run 2 --disable: no finding of the rule'];
  for var E: TRnaEdit in CEdits do
    Result:= Result + ['fixture spells ''' + E[1] + ''''];
  Result:= Result + ['run 3: 5 triggers + 5 positive controls'];
  for var E: TRnaEdit in CEdits do
    Result:= Result + ['run 3 ' + E[3] + ' fires once its write is gone'];
end;

initialization
  TC4Registry.Add('T1ReadNeverAssignedCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT210psf14ReadNeverAssignedTest);

end.