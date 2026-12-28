unit DLT.T5bs2.UnusedEnumValue;

/// <summary>Twin of run_unused_enum_value.ps1: the unused-enum-value project rule fires on exactly the TRIGGER values (ON by default), the type-level dl:ok silences its values and counts as used, --rule / --disable work, and removing the implicit use or the marker makes the values fire.</summary>
/// <remarks>One test per Check of the runner. Marker lines are read from the repo fixture (as the runner's LineOf does). The engine is SPAWNED (TT3.Go). Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_enum_value.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2UnusedEnumValueTest = class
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
    procedure T1UnusedEnumValueCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Masks,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs2.Common;

const
  CRule = 'unused-enum-value';
  CDir = 'tests\lint-project\unused-enum-value';
  CWant = 3;
  CTriggers: array[0..2] of string = ('TRIGGER-UNUSED', 'TRIGGER-ALSO', 'TRIGGER-SPARE');
  CControls: array[0..11] of string = ('CONTROL-READ', 'CONTROL-LOWHIGH', 'CONTROL-CAST', 'CONTROL-ORD', 'CONTROL-SUCC', 'CONTROL-PROP', 'CONTROL-NONE',
    'CONTROL-TYPEMARK-A', 'CONTROL-TYPEMARK-B', 'CONTROL-FILLER-0', 'CONTROL-FILLER-1', 'CONTROL-ZERO');
  CLoop = 'for I:= Low(TIterated) to High(TIterated) do N:= N + 1;';
  CMarkText = '// dl:ok unused-enum-value -- REVIEWED 2026-10-28 values mirror stored ordinals';

function LineOfText(const pFile, pText: string): Integer;
begin
  var M: TArray<Integer>:= TT5.MarkerLines(pFile, pText);
  if Length(M) <> 1 then
    raise EArgumentException.CreateFmt('text ''%s'' found %d times in the fixture', [pText, Length(M)]);
  Result:= M[0];
end;

procedure TDLT5bs2UnusedEnumValueTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2enum');
  try
    var Fixture: string:= TDLPaths.Repo(CDir + '\uUnusedEnum.pas');
    TDirectory.CreateDirectory(Fx.P('src'));
    TFile.Copy(Fixture, Fx.P('src\uUnusedEnum.pas'), True);
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    FRec.Add('index exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var MarkedLine: Integer:= LineOfText(Fixture, 'TTypeMarked = (');
    var AllUsedLine: Integer:= LineOfText(Fixture, 'TAllUsed = (');

    var All: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Fx.Db]);
    FRec.Add('run 1 is not vacuous (lint-all returned findings)', Length(All) > 0, 'total=' + IntToStr(Length(All)));
    var A: TArray<TTwinFind>:= TT5.OfRule(All, CRule);
    FRec.Add('run 1 ON by default: exactly 3 findings', Length(A) = CWant, 'count=' + IntToStr(Length(A)));
    for var T: string in CTriggers do
    begin
      var L: Integer:= TT5.LineOf(Fixture, T);
      FRec.Add(T + ' fires', TT5.CountAt(A, L) = 1, 'line=' + IntToStr(L));
    end;
    var Msg: string:= '';
    var Seen: Boolean:= False;
    for var F: TTwinFind in A do
      if (not Seen) and (F.Line = TT5.LineOf(Fixture, 'TRIGGER-UNUSED')) then
      begin
        Msg:= F.Msg;
        Seen:= True;
      end;
    FRec.Add('message names the type and value', Seen and MatchesMask(Msg, '*TMixed.mxUnused*'), Msg);
    for var C: string in CControls do
    begin
      var L: Integer:= TT5.LineOf(Fixture, C);
      FRec.Add(C + ' stays silent', TT5.CountAt(A, L) = 0, 'line=' + IntToStr(L));
    end;
    var Unused: TArray<TTwinFind>:= TT5.OfRule(All, 'review-marker-unused');
    FRec.Add('type-level marker is NOT reported unused', TT5.CountAt(Unused, MarkedLine) = 0, 'line=' + IntToStr(MarkedLine));
    FRec.Add('positive control: a type marker with nothing to suppress IS reported unused', TT5.CountAt(Unused, AllUsedLine) = 1, 'line=' + IntToStr(AllUsedLine));
    var Stale: Integer:= TT5.CountAt(TT5.OfRule(All, 'review-marker-stale'), MarkedLine);
    FRec.Add('unhashed type marker: exactly one no-@hash hint, on the type line', Stale = 1, 'count=' + IntToStr(Stale));

    FRec.Add('run 2 --rule: same 3 findings', Length(TT5.OfRule(TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--rule', CRule]), CRule)) = CWant);
    var R2d: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--disable', CRule]);
    FRec.Add('run 2 --disable: no finding of the rule', Length(TT5.OfRule(R2d, CRule)) = 0, 'total=' + IntToStr(Length(R2d)));

    var Sc: string:= Fx.P('src\uUnusedEnum.pas');
    var Txt: string:= TFile.ReadAllText(Sc, TEncoding.ASCII);
    FRec.Add('fixture spells the Low/High loop', Txt.Contains(CLoop));
    FRec.Add('fixture spells the type marker', Txt.Contains(CMarkText));
    TFile.WriteAllText(Sc, Txt.Replace(CLoop, 'N:= N + 1;').Replace(CMarkText, '// marker removed'), TEncoding.ASCII);
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var C3: TArray<TTwinFind>:= TT5.OfRule(TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--rule', CRule]), CRule);
    FRec.Add('run 3 Low/High removed -> TIterated.itB fires', TT5.CountAt(C3, TT5.LineOf(Fixture, 'CONTROL-LOWHIGH')) = 1, 'count=' + IntToStr(Length(C3)));
    FRec.Add('run 3 type marker removed -> tmUnusedA fires', TT5.CountAt(C3, TT5.LineOf(Fixture, 'CONTROL-TYPEMARK-A')) = 1);
    FRec.Add('run 3 type marker removed -> tmUnusedB fires', TT5.CountAt(C3, TT5.LineOf(Fixture, 'CONTROL-TYPEMARK-B')) = 1);
    FRec.Add('run 3 fillers stay silent without any marker', TT5.CountAt(C3, TT5.LineOf(Fixture, 'CONTROL-FILLER-0')) = 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2UnusedEnumValueTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2UnusedEnumValueTest.T1UnusedEnumValueCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['index exits 0', 'run 1 is not vacuous (lint-all returned findings)', 'run 1 ON by default: exactly 3 findings'];
  for var T: string in CTriggers do
    Result:= Result + [T + ' fires'];
  Result:= Result + ['message names the type and value'];
  for var C: string in CControls do
    Result:= Result + [C + ' stays silent'];
  Result:= Result + ['type-level marker is NOT reported unused', 'positive control: a type marker with nothing to suppress IS reported unused',
    'unhashed type marker: exactly one no-@hash hint, on the type line', 'run 2 --rule: same 3 findings', 'run 2 --disable: no finding of the rule',
    'fixture spells the Low/High loop', 'fixture spells the type marker', 'run 3 Low/High removed -> TIterated.itB fires',
    'run 3 type marker removed -> tmUnusedA fires', 'run 3 type marker removed -> tmUnusedB fires', 'run 3 fillers stay silent without any marker'];
end;

initialization
  TC4Registry.Add('T1UnusedEnumValueCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT5bs2UnusedEnumValueTest);

end.
