unit DLT.T5bs2.ParameterTypeTooWide;

/// <summary>Twin of run_parameter_type_too_wide.ps1: the parameter-type-too-wide project rule reports exactly the NARROW routines of the narrowparam fixture, ships ON, and follows the proof (a body that needs the declared type loses its finding).</summary>
/// <remarks>One test per Check of the runner. The engine is SPAWNED (TT3.Go); the fixture tests\fixtures\refactor\narrowparam is copied into the scratch folder. Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_parameter_type_too_wide.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2ParameterTypeTooWideTest = class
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
    procedure T1ParameterTypeTooWideCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs2.Common;

const
  cRule = 'parameter-type-too-wide';
  cMinNarrow = 4;
  cMinOther = 12;

function RegexLines(const pFile, pPattern: string): TArray<Integer>;
begin
  Result:= nil;
  var Ls: TArray<string>:= TFile.ReadAllLines(pFile, TEncoding.ASCII);
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], pPattern, [roIgnoreCase]) then
      Result:= Result + [I + 1];
end;

function RuleLines(pFx: TC4Fx; const pExtra: array of string): TArray<Integer>;
begin
  var A: TArray<string>:= ['lint-all', '--db', pFx.Db, '--library-db', 'none'];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= TT5.RuleLines(TT5.Json(pFx, A), cRule, '*NpUse.pas');
end;

procedure TDLT5bs2ParameterTypeTooWideTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2ptw');
  try
    Fx.CopyFixture('tests\fixtures\refactor\narrowparam', 'fx');
    var Use: string:= Fx.P('fx\NpUse.pas');
    var Dproj: string:= Fx.P('fx\NarrowParam.dproj');
    TT3.Go(Fx, ['index', '--project', Dproj, '--db', Fx.Db, '--library-db', 'none']);

    var Want: TArray<Integer>:= RegexLines(Use, '//\s*NARROW \w+\s*$');
    var Other: TArray<Integer>:= RegexLines(Use, '//\s*(REFUSE [a-z-]+|NONE)\s*$');
    FRec.Add('C0 control: the fixture holds NARROW and non-NARROW routines', (Length(Want) >= cMinNarrow) and (Length(Other) >= cMinOther), 'narrow=' + IntToStr(Length(Want)) + ' other=' + IntToStr(Length(Other)));
    var Got: TArray<Integer>:= RuleLines(Fx, ['--rule', cRule]);
    FRec.Add('RUN 1 exactly the NARROW lines fire', TT5.Show(Got) = TT5.Show(Want), 'got [' + TT5.Show(Got) + '] want [' + TT5.Show(Want) + ']');
    var Hit: Integer:= 0;
    for var L: Integer in Got do
      if TT3.Has(Other, L) then
        Inc(Hit);
    FRec.Add('RUN 1 no REFUSE / NONE line fires', Hit = 0, IntToStr(Hit));
    var Msg: string:= '';
    var Seen: Integer:= 0;
    for var F: TTwinFind in TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--library-db', 'none', '--rule', cRule]) do
      if F.Rule = cRule then
      begin
        if Seen = 0 then
          Msg:= F.Msg;
        Inc(Seen);
      end;
    FRec.Add('RUN 1 the message names parameter and narrower type', (Seen > 0) and TRegEx.IsMatch(Msg, 'pP', [roIgnoreCase]) and TRegEx.IsMatch(Msg, '\bT(Base|Mid|Root)\b', [roIgnoreCase]), Msg);

    var OnAll: TArray<Integer>:= RuleLines(Fx, []);
    FRec.Add('RUN 2 plain lint-all: the rule ships ON (1.52, ruling B7) -- exactly the NARROW lines', TT5.Show(OnAll) = TT5.Show(Want), 'got [' + TT5.Show(OnAll) + ']');

    var Lines: TArray<string>:= TFile.ReadAllLines(Use, TEncoding.ASCII);
    var Victim: Integer:= (if Length(Want) > 0 then Want[0] else 0);
    var Decl: string:= (if (Victim > 0) and (Victim <= Length(Lines)) then Lines[Victim - 1] else '');
    FRec.Add('C1 control: the victim is a declaration line', TRegEx.IsMatch(Decl, 'procedure \w+\(pP: TLeaf\)', [roIgnoreCase]), Decl);
    var Name: string:= TRegEx.Match(Decl, 'procedure (\w+)\(').Groups[1].Value;
    var T: string:= TFile.ReadAllText(Use, TEncoding.ASCII);
    var Body: TMatch:= TRegEx.Match(T, '(?s)procedure THost\.' + Name + '\(pP: TLeaf\);\s*begin(.*?)end;');
    if Body.Success then
    begin
      var G: TGroup:= Body.Groups[1];
      T:= T.Remove(G.Index - 1, G.Length).Insert(G.Index - 1, #13#10'  pP.LeafOnly;'#13#10);
      TFile.WriteAllText(Use, T, TEncoding.ASCII);
      TT3.Go(Fx, ['index', '--project', Dproj, '--db', Fx.Db, '--library-db', 'none']);
      var After: TArray<Integer>:= RuleLines(Fx, ['--rule', cRule]);
      var Expect: TArray<Integer>:= nil;
      for var L: Integer in Want do
        if L <> Victim then
          Expect:= Expect + [L];
      FRec.Add('RUN 3 a body that needs TLeaf: only its finding goes', TT5.Show(After) = TT5.Show(Expect), 'got [' + TT5.Show(After) + '] want [' + TT5.Show(Expect) + ']');
    end
    else
      FRec.Add('RUN 3 a body that needs TLeaf: only its finding goes', False, 'body of the victim not found: ' + Name);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2ParameterTypeTooWideTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2ParameterTypeTooWideTest.T1ParameterTypeTooWideCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ParameterTypeTooWideCheck', ['C0 control: the fixture holds NARROW and non-NARROW routines', 'RUN 1 exactly the NARROW lines fire', 'RUN 1 no REFUSE / NONE line fires', 'RUN 1 the message names parameter and narrower type',
    'RUN 2 plain lint-all: the rule ships ON (1.52, ruling B7) -- exactly the NARROW lines', 'C1 control: the victim is a declaration line', 'RUN 3 a body that needs TLeaf: only its finding goes']);
  TDUnitX.RegisterTestFixture(TDLT5bs2ParameterTypeTooWideTest);

end.
