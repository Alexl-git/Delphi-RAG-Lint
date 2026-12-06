unit DLT.T4cs3.HardcodedPathStage2;

/// <summary>Twin of run_hardcoded_path_stage2.ps1: B7 Stage 2, one interprocedural hop: a first-party callee that assigns a literal path to a var/out parameter (BuildPath(FN)) or returns one (FN := DefaultPath, with and without parens) makes the sink in the linted file a warning; it stays silent when the callee computes from the environment, takes the argument BY VALUE, has no body in the index, or two same-named callees exist in different files (ambiguous).</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner Check names). Fixtures fixtures\stage2_*.txt (verbatim from the runner here-strings); spawned hermetic index of the scratch folder and lint-all (--output file, --quiet); only `warning` findings count (info is the ruling-2 backstop), mapped to the routine whose header precedes the line. Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hardcoded_path_stage2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3HardcodedPathStage2Test = class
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
    procedure T1HardcodedPathStage2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4cs3.Common;

const
  ID_PARSED = 'control: the fixture units parsed';
  ID_ANY = 'control: Stage 2 reported something at all';
  ID_VAROUT = '(b) var/out parameter fires';
  ID_BARE = '(a) function result fires -- BARE call';
  ID_PARENS = '(a) function result fires -- PARENS';
  ID_ENV = 'SILENT: callee computes from the environment';
  ID_VALUE = 'SILENT: argument passed BY VALUE';
  ID_THIRD = 'SILENT: callee has no body in the index';
  ID_AMBIG = 'SILENT: two same-named callees in different files';

/// <summary>True when the routine name is among the reported routines.</summary>
function Reported(const pHit: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var H: string in pHit do
    Result:= Result or (H = pName);
end;

procedure TDLT4cs3HardcodedPathStage2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3stage2');
  try
    Fx.Put('uAmbigA.pas', TT4cs3.Fixture('stage2_ambig_a.txt'));
    Fx.Put('uAmbigB.pas', TT4cs3.Fixture('stage2_ambig_b.txt'));
    Fx.Put('uStage2.pas', TT4cs3.Fixture('stage2_main.txt'));
    var Db: string:= Fx.P('p.sqlite');
    var Rep: string:= Fx.P('rep.txt');
    var Idx: string:= TT4cs3.Eng(Fx, ['index', Fx.Work, '--db', Db]).Both;
    TT4cs3.Eng(Fx, ['lint-all', '--db', Db, '--output', Rep, '--quiet']);
    FRec.Add(ID_PARSED, not TT4cs3.Rx(Idx, '-> 0 symbols'), 'a parse failure would make every silent-arm pass by silence');
    var Src: TArray<string>:= TFile.ReadAllLines(Fx.P('uStage2.pas'));
    var Hit: TArray<string>:= nil;
    var Out1: TArray<string>:= nil;
    if TFile.Exists(Rep) then
      Out1:= TFile.ReadAllLines(Rep);
    for var L: string in Out1 do
    begin
      var M: TMatch:= TRegEx.Match(L, 'uStage2\.pas:(\d+):\d+\s+\[(\w+)\]\s+hardcoded-absolute-path', [roIgnoreCase]);
      if (not M.Success) or (M.Groups[2].Value <> 'warning') then
        Continue;
      var Ln: Integer:= StrToInt(M.Groups[1].Value);
      var R: string:= '?';
      for var I: Integer:= 0 to Ln - 1 do
      begin
        if I >= Length(Src) then
          Break;
        var H: TMatch:= TRegEx.Match(Src[I], '^(?:procedure|function)\s+(\w+)\s*(?:\(|:|;)', [roIgnoreCase]);
        if H.Success then
          R:= H.Groups[1].Value;
      end;
      Hit:= Hit + [R];
    end;
    FRec.Add(ID_ANY, Length(Hit) > 0, 'hits=' + IntToStr(Length(Hit)));
    FRec.Add(ID_VAROUT, Reported(Hit, 'FiresVarOut'), 'BuildPath(FN) then a sink');
    FRec.Add(ID_BARE, Reported(Hit, 'FiresFuncResultBare'), 'FN := DefaultPath;  (no parens)');
    FRec.Add(ID_PARENS, Reported(Hit, 'FiresFuncResultParens'), 'FN := DefaultPath();');
    FRec.Add(ID_ENV, not Reported(Hit, 'SilentFromEnvironment'));
    FRec.Add(ID_VALUE, not Reported(Hit, 'SilentValueParam'), 'cannot carry a value back');
    FRec.Add(ID_THIRD, not Reported(Hit, 'SilentThirdParty'), 'third-party / unresolvable');
    FRec.Add(ID_AMBIG, not Reported(Hit, 'SilentAmbiguous'), 'cross-file ambiguity -> refuse');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3HardcodedPathStage2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3HardcodedPathStage2Test.T1HardcodedPathStage2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HardcodedPathStage2Check', [
    ID_PARSED,
    ID_ANY,
    ID_VAROUT,
    ID_BARE,
    ID_PARENS,
    ID_ENV,
    ID_VALUE,
    ID_THIRD,
    ID_AMBIG]);
  TDUnitX.RegisterTestFixture(TDLT4cs3HardcodedPathStage2Test);

end.