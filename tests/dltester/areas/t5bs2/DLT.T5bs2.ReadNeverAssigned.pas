unit DLT.T5bs2.ReadNeverAssigned;

/// <summary>Twin of run_read_never_assigned.ps1: the read-never-assigned project rule fires on exactly the TRIGGER lines, stays silent on every CONTROL line, ships ON, honours --disable, and each of five exempting writes turned into a read makes its field fire (positive controls).</summary>
/// <remarks>One test per Check of the runner. Marker lines are read from the repo fixture uRnaDecl.pas (as the runner's LineOf does). The engine is SPAWNED (TT3.Go). Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_read_never_assigned.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2ReadNeverAssignedTest = class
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
    procedure T1ReadNeverAssignedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs2.Common;

const
  cRule = 'read-never-assigned';
  cDir = 'tests\lint-project\read-never-assigned';
  cTriggerCount = 5;
  cRun3Count = 10;
  cTriggers: array[0..4] of string = ('TRIGGER-FIELD', 'TRIGGER-OBJ', 'TRIGGER-GLOBAL', 'TRIGGER-BARENAME', 'TRIGGER-QUALIFIED');
  cControls: array[0..19] of string = ('CONTROL-CROSSUNIT', 'CONTROL-SELFWRITE', 'CONTROL-HARDCAST', 'CONTROL-WITH', 'CONTROL-VARARG',
    'CONTROL-OUTARG', 'CONTROL-RTLVAR', 'CONTROL-PROPSETTER', 'CONTROL-UNREAD', 'CONTROL-ADDR',
    'CONTROL-PUBLISHED', 'CONTROL-DEFAULTSECTION', 'CONTROL-INIT', 'CONTROL-VALUEINIT',
    'CONTROL-ABSBASE', 'CONTROL-ABSOLUTE', 'CONTROL-INC', 'CONTROL-TYPEDCONST', 'CONTROL-UNRESOLVED', 'CONTROL-SETTEXTBUF');
  // edit: in the Use unit (True) or the Decl unit, old text, new text, the marker it re-arms
  cEditInUse: array[0..4] of Boolean = (True, True, False, False, False);
  cEditOld: array[0..4] of string = ('TRnaHolder(pObj).FCast:= 3;', 'with H do FWith:= 5;', 'Fill(FVarArg);', 'read FSize write FSize;', 'GInitSec:= 4;');
  cEditNew: array[0..4] of string = ('RnaShow(TRnaHolder(pObj).FCast);', 'with H do RnaShow(FWith);', 'RnaShow(FVarArg);', 'read FSize;', 'RnaShow(GInitSec);');
  cEditMarker: array[0..4] of string = ('CONTROL-HARDCAST', 'CONTROL-WITH', 'CONTROL-VARARG', 'CONTROL-PROPSETTER', 'CONTROL-INIT');

function OfRule(const pAll: TArray<TTwinFind>): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if (F.Rule = cRule) and SameText(F.FileName, 'uRnaDecl.pas') then
      Result:= Result + [F];
end;

function CountAt(const pAll: TArray<TTwinFind>; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if F.Line = pLine then
      Inc(Result);
end;

procedure TDLT5bs2ReadNeverAssignedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2rna');
  try
    var Decl: string:= TDLPaths.Repo(cDir + '\uRnaDecl.pas');
    TT5.CopySrc(Fx, cDir, 'src');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    FRec.Add('index exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));

    var A: TArray<TTwinFind>:= OfRule(TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--rule', cRule]));
    FRec.Add('run 1: exactly 5 findings', Length(A) = cTriggerCount, 'count=' + IntToStr(Length(A)));
    for var T: string in cTriggers do
    begin
      var L: Integer:= TT5.LineOf(Decl, T);
      FRec.Add(T + ' fires', CountAt(A, L) = 1, 'line=' + IntToStr(L));
    end;
    var NMsg: Integer:= 0;
    var MsgOk: Boolean:= False;
    for var F: TTwinFind in A do
      if F.Line = TT5.LineOf(Decl, 'TRIGGER-GLOBAL') then
      begin
        Inc(NMsg);
        MsgOk:= F.Msg.ToUpper.Contains('GLIMIT');
      end;
    FRec.Add('message names the global', (NMsg = 1) and MsgOk);
    for var C: string in cControls do
    begin
      var L: Integer:= TT5.LineOf(Decl, C);
      FRec.Add(C + ' stays silent', CountAt(A, L) = 0, 'line=' + IntToStr(L));
    end;

    var Def: TArray<TTwinFind>:= OfRule(TT5.Json(Fx, ['lint-all', '--db', Fx.Db]));
    FRec.Add('run 1b ON by default: plain lint-all gives the same 5', Length(Def) = cTriggerCount, 'count=' + IntToStr(Length(Def)));

    var R2: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--disable', cRule]);
    FRec.Add('run 2 is not vacuous (lint-all returned findings)', Length(R2) > 0, 'total=' + IntToStr(Length(R2)));
    FRec.Add('run 2 --disable: no finding of the rule', Length(OfRule(R2)) = 0);

    var Sd: string:= Fx.P('src\uRnaDecl.pas');
    var Su: string:= Fx.P('src\uRnaUse.pas');
    var Td: string:= TFile.ReadAllText(Sd, TEncoding.ASCII);
    var Tu: string:= TFile.ReadAllText(Su, TEncoding.ASCII);
    for var I: Integer:= Low(cEditOld) to High(cEditOld) do
    begin
      FRec.Add('fixture spells ''' + cEditOld[I] + '''', (if cEditInUse[I] then Tu else Td).Contains(cEditOld[I]));
      if cEditInUse[I] then
        Tu:= Tu.Replace(cEditOld[I], cEditNew[I])
      else
        Td:= Td.Replace(cEditOld[I], cEditNew[I]);
    end;
    TFile.WriteAllText(Sd, Td, TEncoding.ASCII);
    TFile.WriteAllText(Su, Tu, TEncoding.ASCII);
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var C3: TArray<TTwinFind>:= OfRule(TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--rule', cRule]));
    FRec.Add('run 3: 5 triggers + 5 positive controls', Length(C3) = cRun3Count, 'count=' + IntToStr(Length(C3)));
    for var M: string in cEditMarker do
    begin
      var L: Integer:= TT5.LineOf(Decl, M);
      FRec.Add('run 3 ' + M + ' fires once its write is gone', CountAt(C3, L) = 1, 'line=' + IntToStr(L));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2ReadNeverAssignedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2ReadNeverAssignedTest.T1ReadNeverAssignedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['index exits 0', 'run 1: exactly 5 findings'];
  for var T: string in cTriggers do
    Result:= Result + [T + ' fires'];
  Result:= Result + ['message names the global'];
  for var C: string in cControls do
    Result:= Result + [C + ' stays silent'];
  Result:= Result + ['run 1b ON by default: plain lint-all gives the same 5', 'run 2 is not vacuous (lint-all returned findings)', 'run 2 --disable: no finding of the rule'];
  for var E: string in cEditOld do
    Result:= Result + ['fixture spells ''' + E + ''''];
  Result:= Result + ['run 3: 5 triggers + 5 positive controls'];
  for var M: string in cEditMarker do
    Result:= Result + ['run 3 ' + M + ' fires once its write is gone'];
end;

initialization
  TC4Registry.Add('T1ReadNeverAssignedCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT5bs2ReadNeverAssignedTest);

end.
