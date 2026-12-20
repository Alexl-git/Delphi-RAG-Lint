unit DLT.T2m1.Ooa1;

/// <summary>Twin of run_v156_OOA1.ps1: ambiguous-unit-reference (g06, project-wide) and assignment-narrows (g15) with positive and negative cases.</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_OOA1.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1Ooa1Test = class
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
    procedure M1Ooa1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions;

/// <summary>1-based line of the first line of a file that contains a text; 0 when none does.</summary>
function LineOf(const pFile, pText: string): Integer;
begin
  Result:= 0;
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains(pText) then
      Exit(I + 1);
end;

/// <summary>Number of lines that contain a text.</summary>
function CountMatch(const pLines: TArray<string>; const pText: string): Integer;
begin
  Result:= 0;
  for var S: string in pLines do
    if S.Contains(pText) then
      Inc(Result);
end;

/// <summary>Comma-joined numbers.</summary>
function Joined(const pList: TArray<Integer>): string;
begin
  Result:= '';
  for var N: Integer in pList do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
end;

/// <summary>Copies one fixture folder, indexes it into its _D-RAG scratch DB, runs lint-all for one rule (stdout text) and returns the lines that name the rule.</summary>
procedure RunFixture(pFx: TC4Fx; const pName, pRule: string; out pHits: TArray<string>; out pOut: string);
begin
  pFx.CopyFixture('tests\fixtures\v156\OOA1\' + pName, pName);
  var Db: string:= pFx.P(pName + '\_D-RAG\p.sqlite');
  TDirectory.CreateDirectory(ExtractFilePath(Db));
  TTwinKit.Eng(pFx, ['index', pFx.P(pName), '--db', Db]);
  pOut:= TTwinKit.Eng(pFx, ['lint-all', '--db', Db, '--rule', pRule]).StdOut;
  pHits:= nil;
  for var S: string in pOut.Split([#10]) do
    if S.Contains(pRule) then
      pHits:= pHits + [S.TrimRight([#13])];
end;
// positive-control: ambiguous-unit-reference
// positive-control: assignment-narrows
procedure TDLT2m1Ooa1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2mooa1');
  try
    var H06: TArray<string>;
    var Out06: string;
    RunFixture(Fx, 'g06', 'ambiguous-unit-reference', H06, Out06);
    FRec.Add('A1 bare call reported once', CountMatch(H06, 'uPosCall.pas') = 1, Out06);
    FRec.Add('A2 bare type name reported', CountMatch(H06, 'uPosType.pas') = 1, Out06);
    var Msg: string:= '';
    for var H: string in H06 do
      if H.Contains('uPosCall.pas') then
        Msg:= Msg + ' ' + H;
    FRec.Add('A3 message names the winning unit uB', Msg.Contains('uB', True), Out06);
    FRec.Add('A4 qualified reference is silent', not Out06.Contains('uNegQualified', True), Out06);
    FRec.Add('A5 own declaration is silent', not Out06.Contains('uNegOwn'), Out06);
    FRec.Add('A6 differing overloads are silent', not Out06.Contains('uNegOverload'), Out06);
    FRec.Add('A7 identical aliases are silent', not Out06.Contains('uNegAlias'), Out06);
    FRec.Add('A8 only one unit used is silent', not Out06.Contains('uNegOne'), Out06);
    FRec.Add('A9 local variable is silent', not Out06.Contains('uNegLocal'), Out06);
    FRec.Add('A10 declaring units are silent', not TRegEx.IsMatch(Out06, '(?<![A-Za-z])u[AB]\.pas', [roIgnoreCase]), Out06);

    var H15: TArray<string>;
    var Out15: string;
    RunFixture(Fx, 'g15', 'assignment-narrows', H15, Out15);
    var Src: string:= Fx.P('g15\uNarrow.pas');
    var Want: TArray<Integer>:= [LineOf(Src, 'Int := I64;'), LineOf(Src, 'Small := Int;'), LineOf(Src, 'Int := Total;'), LineOf(Src, 'Int := ABag.Big;')];
    var Got: TArray<Integer>:= nil;
    for var H: string in H15 do
    begin
      var M: TMatch:= TRegEx.Match(H, 'uNarrow\.pas[:(](\d+)', [roIgnoreCase]);
      if M.Success then
        Got:= Got + [StrToInt(M.Groups[1].Value)];
    end;
    TArray.Sort<Integer>(Want);
    TArray.Sort<Integer>(Got);
    FRec.Add('B1 the four narrowing assignments are reported', Joined(Want) = Joined(Got), 'want=' + Joined(Want) + ' got=' + Joined(Got) + ' out=' + Out15);
    FRec.Add('B2 cast, constant, masked, widening, same-width are silent', Length(Got) = 4, 'got=' + Joined(Got));  // dl:ok magic-literal@f4ec -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    FRec.Add('B3 nothing in the declaring unit', not Out15.Contains('uSrc.pas', True), Out15);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2m1Ooa1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1Ooa1Test.M1Ooa1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: ambiguous-unit-reference
// positive-control: assignment-narrows

initialization
  TC4Registry.Add('M1Ooa1Check', ['A1 bare call reported once', 'A2 bare type name reported', 'A3 message names the winning unit uB', 'A4 qualified reference is silent', 'A5 own declaration is silent', 'A6 differing overloads are silent', 'A7 identical aliases are silent', 'A8 only one unit used is silent', 'A9 local variable is silent', 'A10 declaring units are silent', 'B1 the four narrowing assignments are reported', 'B2 cast, constant, masked, widening, same-width are silent', 'B3 nothing in the declaring unit']);
  TDUnitX.RegisterTestFixture(TDLT2m1Ooa1Test);

end.