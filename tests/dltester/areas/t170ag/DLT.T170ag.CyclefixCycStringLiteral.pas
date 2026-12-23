unit DLT.T170ag.CyclefixCycStringLiteral;

/// <summary>Twin of the retired tests/autotest/run_cyclefix_cyc_string_literal.ps1 (B11, 1.44): a cycle plan rewrites CODE on the lines it edits, never a string literal or a comment that merely spells the same name.</summary>
/// <remarks>40 checks -> 40 tests, check for check (per tree: 0 edit applied, 0b untouched copy builds, 1 plan holds the rewritten code, 1b the follower
/// applies the cycle, one 2 check per kept literal / comment, 2b followed file holds the code, 3 followed copy builds, 4 stdout identical; then the
/// positive control pc0-pc2 on r1one). The script runs once in [SetupFixture] into a TC4Rec. Every msbuild goes through the dcc gate; the follower is
/// the native port DLT.T170ag.Follow (no pwsh child). The platform library DB (or the copy DLTESTER_AG_LIBRARY_DB names) is passed read only; the
/// runner copied it into its scratch folder. RAD Studio or the library DB missing records the runner's SKIP text for every id. Category t170ag.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_cyc_string_literal.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclefixCycStringLiteralTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT170agCyclefixCycStringLiteralCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T4e6.Common,
  DLT.T170ag.Common,  // dl:unit DLT.T170ag.Common accepted
  DLT.T170ag.Dcc,  // dl:unit DLT.T170ag.Dcc accepted
  DLT.T170ag.Follow;

type
  TEdit = record
    Old: string;
    New: string;
  end;

  /// <summary>One tree: a fixture copy with edits that spell the name inside a string and a comment.</summary>
  TStrCase = record
    Tag: string;
    Fixture: string;
    Dproj: string;
    UnitFile: string;
    Edits: TArray<TEdit>;
    Code: string;
    Keep: TArray<string>;
  end;

const
  R2_DROP = '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it'#10;
  R2_OLD = 'procedure TDemoUIConnect.Attach;'#10'begin'#10'  if not (Owner is TDemoGagePort) then'#10'    Exit;'#10 +
    '  with Owner as TDemoGagePort do'#10'    Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));'#10'end;';
  R2_NEW = 'procedure TDemoUIConnect.Attach;'#10'var'#10'  Port: TDemoGagePort; // : TDemoGagePort stays in this comment'#10'begin'#10'  Port := nil;'#10 +
    '  if Owner is TDemoGagePort then Writeln(''Owner is TDemoGagePort'');'#10'  if Owner is TDemoGagePort then'#10 +
    '    Port := Owner as TDemoGagePort; Writeln(''Owner as TDemoGagePort, TDemoGagePort(Owner).X'');'#10 +
    '  if not Assigned(Port) or (Port = nil) then'#10'    Exit;'#10 +
    '  Port.Log.Add(Format(''ui connected (last gage %d)'', [Port.LastGage]));'#10'end;';
  PC_OLD = '''[form] R1TitleOf R1Title.R1TitleOf %s''';
  PC_NEW = '''[form] R1TitleOfPtr R1Title.R1TitleOf %s''';
  CASE_COUNT = 4;

function Ed(const pOld, pNew: string): TEdit;
begin
  Result.Old:= pOld;
  Result.New:= pNew;
end;

function Cases: TArray<TStrCase>;
begin
  SetLength(Result, CASE_COUNT);
  Result[0].Tag:= 'r1one';
  Result[0].Fixture:= 'r1extend';
  Result[0].Dproj:= 'R1Extend.dproj';
  Result[0].UnitFile:= 'R1Form.pas';
  Result[0].Edits:= [Ed('Writeln(Format(''[form] %s'', [R1TitleOf(pId)]));',
    'Writeln(Format(''[form] R1TitleOf R1Title.R1TitleOf %s'', [R1TitleOf(pId)])); // R1TitleOf stays in this comment { R1TitleOf }')];
  Result[0].Code:= 'R1TitleOfPtr(pId)';
  Result[0].Keep:= [PC_OLD, '// R1TitleOf stays in this comment { R1TitleOf }'];
  Result[1].Tag:= 'r1two';
  Result[1].Fixture:= 'r1two';
  Result[1].Dproj:= 'R1Extend.dproj';
  Result[1].UnitFile:= 'R1Form.pas';
  Result[1].Edits:= [Ed('Writeln(Format(''[form] %d %s'', [R1TitleLen(pId), R1TitleOf(pId + 1)]));',
    'Writeln(Format(''[form] R1TitleLen %d R1TitleOf %s'', [R1TitleLen(pId), R1TitleOf(pId + 1)])); { R1TitleLen R1TitleOf }')];
  Result[1].Code:= 'R1TitleLenPtr(pId)';
  Result[1].Keep:= ['''[form] R1TitleLen %d R1TitleOf %s''', '{ R1TitleLen R1TitleOf }'];
  Result[2].Tag:= 'r2';
  Result[2].Fixture:= 'memberwrite';
  Result[2].Dproj:= 'MemberWrite.dproj';
  Result[2].UnitFile:= 'DemoUIConnect.pas';
  Result[2].Edits:= [Ed(R2_DROP, ''), Ed(R2_OLD, R2_NEW)];
  Result[2].Code:= 'Port := Owner as IDemoGagePortSurface;';
  Result[2].Keep:= ['Writeln(''Owner is TDemoGagePort'');', 'Writeln(''Owner as TDemoGagePort, TDemoGagePort(Owner).X'');',
    '// : TDemoGagePort stays in this comment'];
  Result[3].Tag:= 'b4f';
  Result[3].Fixture:= 'b4fbase';
  Result[3].Dproj:= 'B4fBase.dproj';
  Result[3].UnitFile:= 'BfCanvas.pas';
  Result[3].Edits:= [Ed('Writeln(''paint '', (pShape as TBfShape).Name, '' width '', pWidth);',
    'Writeln(''paint TBfShape '', (pShape as TBfShape).Name, '' width '', pWidth); // pShape as TBfShape stays')];
  Result[3].Code:= '(pShape as TBfShapeBase).Name';
  Result[3].Keep:= ['''paint TBfShape ''', '// pShape as TBfShape stays'];
end;

function CheckIds: TArray<string>;
begin
  Result:= nil;
  for var C: TStrCase in Cases do
  begin
    Result:= Result + [C.Tag + '0', C.Tag + '0b', C.Tag + '1', C.Tag + '1b'];
    for var K: Integer:= 1 to Length(C.Keep) do
      Result:= Result + [C.Tag + '2.' + IntToStr(K)];
    Result:= Result + [C.Tag + '2b', C.Tag + '3', C.Tag + '4'];
  end;
  Result:= Result + ['pc0', 'pc1', 'pc2'];
end;

{ The --library-db of the plans: DLTESTER_AG_LIBRARY_DB (a COPY, for lanes that must not open the real one) or the platform library. }
function LibDb: string;
begin
  Result:= GetEnvironmentVariable('DLTESTER_AG_LIBRARY_DB');
  if Result = '' then
    Result:= AG_LIBRARY_WIN64;
end;

{ Copies the .pas / .dpr / .dproj files of one fixture folder (not recursive): Copy-Tree. }
procedure CopyTree(const pFrom, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
  begin
    var Ext: string:= LowerCase(TPath.GetExtension(F));
    if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') then
      TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
  end;
end;

{ One tree of the runner's loop. Returns the followed copy folder and the untouched copy's stdout. }
procedure RunCase(pRec: TC4Rec; pFx: TT4e6Fx; const pCase: TStrCase; out pEdit, pOut0: string);
begin
  var T: string:= pCase.Tag;
  var Base: string:= pFx.P(T + '-base');
  pEdit:= pFx.P(T + '-edit');
  for var D: string in [Base, pEdit] do
  begin
    CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\' + pCase.Fixture), D);
    for var E: TEdit in pCase.Edits do
      TAgDcc.EditFile(TPath.Combine(D, pCase.UnitFile), E.Old, E.New);
  end;
  pRec.Add(T + '0', TFile.ReadAllText(TPath.Combine(pEdit, pCase.UnitFile)).Contains(pCase.Keep[0]), 'the fixture edit applied');
  var Errs: string;
  var Built1: Boolean:= TAgDcc.Build(pFx, TPath.Combine(Base, pCase.Dproj), Errs);
  pRec.Add(T + '0b', Built1, Errs);
  pOut0:= TAgDcc.ProgramOut(TPath.Combine(Base, pCase.Dproj));
  var Dproj: string:= TPath.Combine(pEdit, pCase.Dproj);
  var Db: string:= pFx.P(T + '.sqlite');
  pFx.IndexProject(Dproj, Db);
  pFx.OutOnly:= True;
  var Plan: TC4Res:= pFx.Run(['cycles', '--db', Db, '--plan', '--library-db', LibDb]);
  var PlanFile: string:= pFx.P('plan-' + T + '.out');
  TFile.WriteAllBytes(PlanFile, TEncoding.UTF8.GetBytes(Plan.Out));
  pRec.Add(T + '1', Plan.Out.Contains(pCase.Code), 'the plan rewrites the code occurrence: ' + pCase.Code);
  var FoOut: string;
  var FoExit: Integer:= TCycleFollow.Run(PlanFile, 1, pEdit, False, FoOut);
  pRec.Add(T + '1b', FoExit = 0, FoOut.Replace(#10, ' | '));
  var Followed: string:= TFile.ReadAllText(TPath.Combine(pEdit, pCase.UnitFile));
  for var K: Integer:= 0 to High(pCase.Keep) do
    pRec.Add(T + '2.' + IntToStr(K + 1), Followed.Contains(pCase.Keep[K]), 'byte-identical in the followed file: ' + pCase.Keep[K]);
  pRec.Add(T + '2b', Followed.Contains(pCase.Code), 'the followed file holds the rewritten code');
  var Built2: Boolean:= TAgDcc.Build(pFx, Dproj, Errs);
  pRec.Add(T + '3', Built2, Errs);
  var Out1: string:= TAgDcc.ProgramOut(Dproj);
  pRec.Add(T + '4', (pOut0 <> AG_NO_EXE) and (Out1 = pOut0), 'stdout of the followed build differs from the untouched build');
end;

{ TDLT170agCyclefixCycStringLiteralTest }

procedure TDLT170agCyclefixCycStringLiteralTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= TAgDcc.SkipReason;
  if FSkip <> '' then
    Exit;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170agstrlit');
  try
    var Edit: string;
    var Out0: string;
    for var C: TStrCase in Cases do
    begin
      RunCase(FRec, Fx, C, Edit, Out0);
      if C.Tag = 'r1one' then
      begin
        // the positive control of the runner: the followed r1one with one byte of its literal changed
        FRec.Add('pc0', TAgDcc.EditFile(TPath.Combine(Edit, C.UnitFile), PC_OLD, PC_NEW), 'the literal was changed');
        var Errs: string;
        var Built3: Boolean:= TAgDcc.Build(Fx, TPath.Combine(Edit, C.Dproj), Errs);
        FRec.Add('pc1', Built3, Errs);
        var OutC: string:= TAgDcc.ProgramOut(TPath.Combine(Edit, C.Dproj));
        FRec.Add('pc2', (OutC <> AG_NO_EXE) and (OutC <> Out0), 'stdout must DIFFER from the untouched build (the compare has teeth)');
      end;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170agCyclefixCycStringLiteralTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170agCyclefixCycStringLiteralTest.TT170agCyclefixCycStringLiteralCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT170agCyclefixCycStringLiteralCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT170agCyclefixCycStringLiteralTest);

end.
