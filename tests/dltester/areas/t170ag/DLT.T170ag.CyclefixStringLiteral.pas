unit DLT.T170ag.CyclefixStringLiteral;

/// <summary>B11 (1.44): a `cycles --plan` rewrites CODE on the lines it edits, never a string literal or a comment that merely
/// spells the same name. Four trees (r1one, r1two, r2, b4f): the untouched copy is built and run, a second copy is planned,
/// followed with tools\follow-cycle-plan.ps1, built and run; the code occurrence was rewritten, the literal and the comment are
/// byte-identical, the build is clean and the stdout equals the untouched build's. Positive control: the followed r1one with one
/// byte of its literal changed compiles and its stdout DIFFERS.</summary>
/// <remarks>Twin of the retired tests\autotest\run_cyclefix_cyc_string_literal.ps1: 40 checks -> 40 tests, check for check (the
/// runner has 10 Check lines; the four-case loop and the Keep lists expand to 40 at run time). Every msbuild goes through the dcc
/// gate (TAgDcc.Build); the follower runs in a spawned pwsh (PWSH-ALLOW row). The platform library DB is passed read only (the runner
/// copied 3.7 GB per run); its size and stamp are compared and a change fails pc2. RAD Studio or the library DB missing records
/// the runner's SKIP text for every id. Category t170ag.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_cyc_string_literal.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclefixStringLiteralTest = class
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
    procedure TT170agCyclefixStringLiteralCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e6.Common,
  DLT.T170ag.Common,
  DLT.T170ag.Dcc;

const
  CASE_COUNT = 4;

type
  TCase = record
    Tag, Fixture, Dproj, FileName, Old, New, Code: string;
    Keep: TArray<string>;
    R2: Boolean;
  end;

function MakeCase(const pTag, pFixture, pDproj, pFile, pOld, pNew, pCode: string; const pKeep: TArray<string>): TCase;  // dl:ok too-many-parameters@d978 -- TESTCONVAG: record builder for the runner case table, one field per parameter
begin
  Result.Tag:= pTag;
  Result.Fixture:= pFixture;
  Result.Dproj:= pDproj;
  Result.FileName:= pFile;
  Result.Old:= pOld;
  Result.New:= pNew;
  Result.Code:= pCode;
  Result.Keep:= pKeep;
  Result.R2:= False;
end;

function Cases: TArray<TCase>;
begin
  SetLength(Result, CASE_COUNT);
  Result[0]:= MakeCase('r1one', 'r1extend', 'R1Extend.dproj', 'R1Form.pas',
    'Writeln(Format(''[form] %s'', [R1TitleOf(pId)]));',
    'Writeln(Format(''[form] R1TitleOf R1Title.R1TitleOf %s'', [R1TitleOf(pId)])); // R1TitleOf stays in this comment { R1TitleOf }',
    'R1TitleOfPtr(pId)', ['''[form] R1TitleOf R1Title.R1TitleOf %s''', '// R1TitleOf stays in this comment { R1TitleOf }']);
  Result[1]:= MakeCase('r1two', 'r1two', 'R1Extend.dproj', 'R1Form.pas',
    'Writeln(Format(''[form] %d %s'', [R1TitleLen(pId), R1TitleOf(pId + 1)]));',
    'Writeln(Format(''[form] R1TitleLen %d R1TitleOf %s'', [R1TitleLen(pId), R1TitleOf(pId + 1)])); { R1TitleLen R1TitleOf }',
    'R1TitleLenPtr(pId)', ['''[form] R1TitleLen %d R1TitleOf %s''', '{ R1TitleLen R1TitleOf }']);
  Result[2]:= MakeCase('r2', 'memberwrite', 'MemberWrite.dproj', 'DemoUIConnect.pas', '', '', 'Port := Owner as IDemoGagePortSurface;',
    ['Writeln(''Owner is TDemoGagePort'');', 'Writeln(''Owner as TDemoGagePort, TDemoGagePort(Owner).X'');',
      '// : TDemoGagePort stays in this comment']);
  Result[2].R2:= True;
  Result[3]:= MakeCase('b4f', 'b4fbase', 'B4fBase.dproj', 'BfCanvas.pas',
    'Writeln(''paint '', (pShape as TBfShape).Name, '' width '', pWidth);',
    'Writeln(''paint TBfShape '', (pShape as TBfShape).Name, '' width '', pWidth); // pShape as TBfShape stays',
    '(pShape as TBfShapeBase).Name', ['''paint TBfShape ''', '// pShape as TBfShape stays']);
end;

function Ids: TArray<string>;
begin
  Result:= nil;
  for var C: TCase in Cases do
  begin
    Result:= Result + [C.Tag + '0', C.Tag + '0b', C.Tag + '1', C.Tag + '1b'];
    for var K: Integer:= 0 to High(C.Keep) do
      Result:= Result + [C.Tag + '2.' + IntToStr(K)];
    Result:= Result + [C.Tag + '2b', C.Tag + '3', C.Tag + '4'];
    if C.Tag = 'r1one' then
      Result:= Result + ['pc0', 'pc1', 'pc2'];
  end;
end;

procedure PrepR2(const pFile: string);
begin
  TAgDcc.EditFile(pFile, '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it'#10, '');
  TAgDcc.EditFile(pFile, 'procedure TDemoUIConnect.Attach;'#10'begin'#10'  if not (Owner is TDemoGagePort) then'#10'    Exit;'#10 +
    '  with Owner as TDemoGagePort do'#10'    Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));'#10'end;',
    'procedure TDemoUIConnect.Attach;'#10'var'#10'  Port: TDemoGagePort; // : TDemoGagePort stays in this comment'#10'begin'#10 +
    '  Port := nil;'#10'  if Owner is TDemoGagePort then Writeln(''Owner is TDemoGagePort'');'#10 +
    '  if Owner is TDemoGagePort then'#10'    Port := Owner as TDemoGagePort; Writeln(''Owner as TDemoGagePort, TDemoGagePort(Owner).X'');'#10 +
    '  if not Assigned(Port) or (Port = nil) then'#10'    Exit;'#10 +
    '  Port.Log.Add(Format(''ui connected (last gage %d)'', [Port.LastGage]));'#10'end;');
end;

procedure TDLT170agCyclefixStringLiteralTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
    FSkip:= 'SKIP: RAD Studio not installed'
  else if not TFile.Exists(AG_LIBRARY_WIN64) then
    FSkip:= 'SKIP: no platform library DB at ' + AG_LIBRARY_WIN64;
  if FSkip <> '' then
    Exit;
  var LibBefore: string:= TAg.Stamp(AG_LIBRARY_WIN64);
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170agstrlit');
  try
    var OutC: string:= '';
    var Out0R1: string:= '';
    for var C: TCase in Cases do
    begin
      var T: string:= C.Tag;
      var Base: string:= Fx.P(T + '-base');
      var Edit: string:= Fx.P(T + '-edit');
      for var D: string in [Base, Edit] do
      begin
        TAgDcc.CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\' + C.Fixture), D);
        if C.R2 then
          PrepR2(TPath.Combine(D, C.FileName))
        else
          TAgDcc.EditFile(TPath.Combine(D, C.FileName), C.Old, C.New);
      end;
      var EditFile: string:= TPath.Combine(Edit, C.FileName);
      FRec.Add(T + '0', TFile.ReadAllText(EditFile).Contains(C.Keep[0]), 'fixture edit');
      var Errs: string;
      var B0: Boolean:= TAgDcc.Build(Fx, TPath.Combine(Base, C.Dproj), Errs);
      FRec.Add(T + '0b', B0, Errs);
      var Out0: string:= TAgDcc.ProgramOut(TPath.Combine(Base, C.Dproj));
      var Dproj: string:= TPath.Combine(Edit, C.Dproj);
      var Db: string:= Fx.P(T + '.sqlite');
      Fx.IndexProject(Dproj, Db);
      Fx.OutOnly:= True;
      var Plan: TC4Res:= Fx.Run(['cycles', '--db', Db, '--plan', '--library-db', AG_LIBRARY_WIN64]);
      var PlanFile: string:= Fx.P('plan-' + T + '.out');
      TAgDcc.SavePlan(PlanFile, Plan.Out);
      FRec.Add(T + '1', Plan.Out.Contains(C.Code), C.Code);
      var FoOut: string;
      var FoExit: Integer:= TAgDcc.Follow(Fx, PlanFile, 1, Edit, FoOut);
      FRec.Add(T + '1b', FoExit = 0, FoOut);
      var Ft: string:= TFile.ReadAllText(EditFile);
      for var K: Integer:= 0 to High(C.Keep) do
        FRec.Add(T + '2.' + IntToStr(K), Ft.Contains(C.Keep[K]), 'byte-identical in the followed file: ' + C.Keep[K]);
      FRec.Add(T + '2b', Ft.Contains(C.Code), 'the followed file holds ' + C.Code);
      var B1: Boolean:= TAgDcc.Build(Fx, Dproj, Errs);
      FRec.Add(T + '3', B1, Errs);
      var Out1: string:= TAgDcc.ProgramOut(Dproj);
      FRec.Add(T + '4', (Out0 <> AG_NO_EXE) and (Out1 = Out0), 'stdout of the followed build differs from the untouched build');
      if T = 'r1one' then
      begin
        Out0R1:= Out0;
        FRec.Add('pc0', TAgDcc.EditFile(EditFile, '''[form] R1TitleOf R1Title.R1TitleOf %s''', '''[form] R1TitleOfPtr R1Title.R1TitleOf %s'''),
          'the literal was changed');
        var Bc: Boolean:= TAgDcc.Build(Fx, Dproj, Errs);
        FRec.Add('pc1', Bc, Errs);
        OutC:= TAgDcc.ProgramOut(Dproj);
      end;
    end;
    FRec.Add('pc2', (OutC <> AG_NO_EXE) and (OutC <> Out0R1) and (TAg.Stamp(AG_LIBRARY_WIN64) = LibBefore),
      'stdout must DIFFER (the compare has teeth); library DB stamp must be unchanged');
  finally
    Fx.Free;
  end;
end;

procedure TDLT170agCyclefixStringLiteralTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170agCyclefixStringLiteralTest.TT170agCyclefixStringLiteralCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT170agCyclefixStringLiteralCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170agCyclefixStringLiteralTest);

end.
