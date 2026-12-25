unit DLT.T3s1.Inheritdoc;

/// <summary>Twin of run_v162_INHERITDOC.ps1 (v162 INT 3b): doc-drift honours &lt;inheritdoc/&gt;: a class method documented only with it gets no "has no &lt;param&gt; tag" and no "has no &lt;returns&gt; tag"; a method whose hand-written comment documents one param still fires both.</summary>
/// <remarks>Same two checks as the runner (I1, I2 -> 2 tests). The unit is the runner's array, kept as tests\dltester\areas\t3s1\fixtures\inhdoc_1.txt; the project is indexed through a .dpr as the runner does. The engine is the HERMETIC engine copy (the runner's Get-HermeticEngine), SPAWNED. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_INHERITDOC.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1InheritdocTest = class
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
    procedure T1InheritdocCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

procedure TDLT3s1InheritdocTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1inhdoc');
  try
    var Text: string:= TT3.Fix('inhdoc_1.txt');
    Fx.Put('uInh.pas', Text);
    Fx.Put('Inh.dpr', 'program Inh;'#10'uses'#10'  uInh in ''uInh.pas'';'#10'begin'#10'end.'#10);
    var Db: string:= Fx.P('inh.sqlite');
    TT3.Go(Fx, ['index', '--project', Fx.P('Inh.dpr'), '--db', Db], True);
    var F: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--project', Fx.P('Inh.dpr'), '--rule', 'doc-drift'], True);
    // a doc-drift finding sits on the doc block's line, the line above the declaration
    var LineCtl: Integer:= TT3.LineOfText(Text, '    /// <inheritdoc/>');
    var LineTrg: Integer:= TT3.LineOfText(Text, '    /// <summary>Reads another value.</summary>');
    var AtCtl: Integer:= 0;
    var AtTrg: string:= '';
    var All: string:= '';
    for var X: TTwinFind in F do
      if X.Rule = 'doc-drift' then
      begin
        All:= All + (if All = '' then '' else ' | ') + IntToStr(X.Line) + ': ' + X.Msg;
        if (X.Line = LineCtl) or (X.Line = LineCtl + 1) then
          Inc(AtCtl);
        if (X.Line = LineTrg) or (X.Line = LineTrg + 1) then
          AtTrg:= AtTrg + X.Msg + #10;
      end;
    FRec.Add('I1 <inheritdoc/> method: no doc-drift finding', AtCtl = 0, All);
    FRec.Add('I2 CONTROL: a method that documents one param still reports the other two and the missing <returns>',
      AtTrg.Contains('pKey') and AtTrg.Contains('pDefault') and AtTrg.Contains('no <returns> tag'), All);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s1InheritdocTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1InheritdocTest.T1InheritdocCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1InheritdocCheck', ['I1 <inheritdoc/> method: no doc-drift finding', 'I2 CONTROL: a method that documents one param still reports the other two and the missing <returns>']);
  TDUnitX.RegisterTestFixture(TDLT3s1InheritdocTest);

end.