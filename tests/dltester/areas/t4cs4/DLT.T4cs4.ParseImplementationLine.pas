unit DLT.T4cs4.ParseImplementationLine;

/// <summary>Twin of run_parse_implementation_line.ps1 (N-06 T2): the internal verb dump-parse-uses reports the 1-based line of a unit's `implementation` keyword (0 for a program) on its first line, `implementation_line&lt;TAB&gt;N`, and every uses entry as `use&lt;TAB&gt;section&lt;TAB&gt;unit&lt;TAB&gt;line`.</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1. Fixture tests\fixtures\cyclefix\incuses (IncB.pas -> 10, IncA.pas -> 12 with `uses IncB` in implementation at line 15 as positive control, IncUses.dpr -> 0). Spawned engine. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_parse_implementation_line.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4ParseImplementationLineTest = class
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
    procedure T1ImplLineCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  DLT.Paths,
  DLT.T3s1.Common;

const
  ID_B = 'IncB.pas implementation_line = 10';
  ID_A = 'IncA.pas implementation_line = 12';
  ID_POS = 'positive control: IncA.pas own uses IncB, implementation, line 15';
  ID_D = 'IncUses.dpr implementation_line = 0';

/// <summary>The output of `dump-parse-uses --file` split into lines.</summary>
function Dump(pFx: TC4Fx; const pFile: string): TStringList;
begin
  Result:= TStringList.Create;
  Result.Text:= TT3.Go(pFx, ['dump-parse-uses', '--file', pFile]).Both;
end;

/// <summary>The runner's ImplLine: the N of the single `implementation_line&lt;TAB&gt;N` line, '' when there is not exactly one.</summary>
function ImplLine(pLines: TStringList): string;
begin
  Result:= '';
  var Hits: Integer:= 0;
  for var L: string in pLines do
    if L.StartsWith('implementation_line'#9) then
    begin
      Inc(Hits);
      Result:= L.Split([#9])[1];
    end;
  if Hits <> 1 then
    Result:= '';
end;

procedure TDLT4cs4ParseImplementationLineTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4impline');
  try
    var Dir: string:= TDLPaths.Repo('tests\fixtures\cyclefix\incuses');
    var B: TStringList:= Dump(Fx, Dir + '\IncB.pas');
    var A: TStringList:= Dump(Fx, Dir + '\IncA.pas');
    var D: TStringList:= Dump(Fx, Dir + '\IncUses.dpr');
    try
      FRec.Add(ID_B, ImplLine(B) = '10', 'got ''' + ImplLine(B) + '''');
      FRec.Add(ID_A, ImplLine(A) = '12', 'got ''' + ImplLine(A) + '''');
      var Own: Integer:= 0;
      for var L: string in A do
        if L = 'use'#9'implementation'#9'IncB'#9'15' then
          Inc(Own);
      FRec.Add(ID_POS, Own = 1, A.Text);
      FRec.Add(ID_D, ImplLine(D) = '0', 'got ''' + ImplLine(D) + '''');
    finally
      B.Free;
      A.Free;
      D.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4ParseImplementationLineTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4ParseImplementationLineTest.T1ImplLineCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ImplLineCheck', [ID_B, ID_A, ID_POS, ID_D]);
  TDUnitX.RegisterTestFixture(TDLT4cs4ParseImplementationLineTest);

end.
