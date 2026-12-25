unit DLT.T4bs3.RequiredTextPrefilter;

/// <summary>Twin of run_required_text_prefilter.ps1: the required-text pre-filter of gettickcount-wraparound keeps the paren-less and the UPPERCASE call forms, yields nothing for a comment / string mention or a file that never names the API, and the rule still produces a finding overall (SANITY).</summary>
/// <remarks>Same 5 checks as the runner (one test per Check line). The four fixture units are the runner here-strings verbatim (fixtures\u*.pas.txt) in one scratch folder. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_required_text_prefilter.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs3')]
  TDLT4bs3RequiredTextPrefilterTest = class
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
    procedure T1RequiredTextPrefilterCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4bs3.Common;

procedure TDLT4bs3RequiredTextPrefilterTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs3rtp');
  try
    for var Name: string in ['uBare.pas', 'uCalled.pas', 'uProse.pas', 'uClean.pas'] do
      Fx.Put(Name, TT4b.Fix(Name + '.txt'));
    TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.Db]);
    var Out: string:= TT3.Go(Fx, ['lint-all', '--db', Fx.Db, '--quiet', '--enable', 'gettickcount-wraparound']).Both;
    var Hits: TFunc<string, Integer>:=
      function(pFile: string): Integer
      begin
        Result:= 0;
        for var L: string in Out.Split([#10]) do
          if L.Contains(pFile) and L.Contains('gettickcount-wraparound') then
            Inc(Result);
      end;
    var Total: Integer:= 0;
    for var L: string in Out.Split([#10]) do
      if L.Contains('gettickcount-wraparound') then
        Inc(Total);
    FRec.Add('the paren-LESS form is still reported (the only form ORM3 actually has)', Hits('uBare.pas') >= 1, Out);
    FRec.Add('the parenthesised + UPPERCASE form is still reported (filter is case-insensitive)', Hits('uCalled.pas') >= 1, Out);
    FRec.Add('a comment/string mention yields no finding (the QUERY declines, not the filter)', Hits('uProse.pas') = 0, Out);
    FRec.Add('a file that never mentions it yields no finding', Hits('uClean.pas') = 0, Out);
    FRec.Add('SANITY: gettickcount-wraparound produced at least one finding overall', Total >= 1, 'if this is 0 the rule is disabled or the pre-filter silenced it entirely');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs3RequiredTextPrefilterTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs3RequiredTextPrefilterTest.T1RequiredTextPrefilterCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RequiredTextPrefilterCheck', ['the paren-LESS form is still reported (the only form ORM3 actually has)',
    'the parenthesised + UPPERCASE form is still reported (filter is case-insensitive)',
    'a comment/string mention yields no finding (the QUERY declines, not the filter)',
    'a file that never mentions it yields no finding',
    'SANITY: gettickcount-wraparound produced at least one finding overall']);
  TDUnitX.RegisterTestFixture(TDLT4bs3RequiredTextPrefilterTest);

end.