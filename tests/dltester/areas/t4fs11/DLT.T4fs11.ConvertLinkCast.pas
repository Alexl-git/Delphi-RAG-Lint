unit DLT.T4fs11.ConvertLinkCast;

/// <summary>Twin of run_convert_link_cast.ps1: a `: CastName` suffix on a #link is SPLIT OFF the FromPath, not swallowed into it (convert-validate no longer reports the shipped sample's cast line as a missing path; --print-parsed shows the cast as a separate labelled field; the controls keep a dotted tail, a spaced tail and a colon-free link intact, and a really missing FromPath is still reported).</summary>
/// <remarks>Twin of run_convert_link_cast.ps1, check for check: 8 labels, each asserted with the runner's condition. The runner reads the real library DB read-only; the twin reads a scratch copy of it (TT3s5bLib, one copy per process) and, exactly like the runner, skips cases 1, 1b and 3 when the library DB is absent. The shipped convrules\sample.rules is read in place (never written). Category t4fs11.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_link_cast.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11ConvertLinkCastTest = class
  strict private
    FRec: TC4Rec;
    FSkip: TList<string>;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LinkCastCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs11.H2Common;

const
  LabSample = 'the shipped sample still carries the cast line this pins';
  Lab1 = '1. no false "FromPath not found" on the cast line (line 6)';
  Lab1b = '1b. and the corrupted path text appears nowhere in the output';
  Lab2 = '2. --print-parsed shows Cast as a SEPARATE labelled field';
  Lab3 = '3. CONTROL: a genuinely missing FromPath IS still reported';
  Lab4 = '4. CONTROL: a tail containing a DOT is not a cast';
  Lab5 = '5. CONTROL: a tail containing a SPACE is not a cast';
  Lab6 = '6. CONTROL: a link with no colon is untouched';
  RulesText = '#convert Vcl.Graphics.TFont -> Vcl.Graphics.TFont'#13#10 + '#link Height <- NoSuchProperty'#13#10 +
    '#link Name <- Inner.Shade : A.B'#13#10 + '#link Color <- Color : Not An Ident'#13#10 + '#link Pitch <- Pitch';

procedure TDLT4fs11ConvertLinkCastTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= TList<string>.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-linkcast');
  try
    var Sample: string:= TDLPaths.Repo('convrules\sample.rules');
    FRec.Add(LabSample, TH2.Match(TFile.ReadAllText(Sample, TEncoding.ASCII), '#link\s+Size\s+<-\s+Size\s*:\s*Round'),
      'if sample.rules changed, re-point this guard rather than deleting it');
    var HaveLib: Boolean:= TH2.LibAvailable;
    var LibDb: string:= '';
    if HaveLib then
      LibDb:= TT4fDb.Guard(TH2.LibPath);
    if HaveLib then
    begin
      var Val: string:= TT3.Go(Fx, ['convert-validate', '--rules', Sample, '--from', 'Vcl.Graphics.TFont', '--to', 'Vcl.Graphics.TFont', '--db', LibDb]).Both;
      FRec.Add(Lab1, not TH2.Match(Val, 'line 6: link FromPath not found'), 'got: ' + TH2.PickLines(Val, 'line 6', ' | '));
      FRec.Add(Lab1b, not TH2.Match(Val, 'Size\s*:\s*Round'), 'the swallowed form must be gone entirely');
    end
    else
    begin
      FSkip.Add(Lab1);
      FSkip.Add(Lab1b);
      FSkip.Add(Lab3);
    end;
    var Parsed: string:= TT3.Go(Fx, ['convert-validate', '--rules', Sample, '--print-parsed']).Both;
    var Line6: string:= TH2.PickLines(Parsed, '^line 6:', '');
    FRec.Add(Lab2, TH2.Match(Line6, '\[cast\s+Round\]') and not TH2.Match(Line6, 'Size\s*:\s*Round'),
      'got: ''' + Line6 + '''  -- re-joining it onto FromPath is exactly how the printer hid this bug');
    Fx.Put('cast.rules', RulesText);
    var P2: string:= TT3.Go(Fx, ['convert-validate', '--rules', Fx.P('cast.rules'), '--print-parsed']).Both;
    if HaveLib then
    begin
      var V2: string:= TT3.Go(Fx, ['convert-validate', '--rules', Fx.P('cast.rules'), '--from', 'Vcl.Graphics.TFont', '--to', 'Vcl.Graphics.TFont', '--db', LibDb]).Both;
      FRec.Add(Lab3, TH2.Match(V2, 'line 2: link FromPath not found'), 'if this went silent the validator is dead and cases 1/1b prove nothing');
    end;
    var L3: string:= TH2.PickLines(P2, '^line 3:', '');
    FRec.Add(Lab4, TH2.Match(L3, 'Inner\.Shade\s*:\s*A\.B') and not TH2.Match(L3, '\[cast'), 'got: ''' + L3 + '''');
    var L4: string:= TH2.PickLines(P2, '^line 4:', '');
    FRec.Add(Lab5, TH2.Match(L4, 'Color\s*:\s*Not An Ident') and not TH2.Match(L4, '\[cast'), 'got: ''' + L4 + '''');
    var L5: string:= TH2.PickLines(P2, '^line 5:', '');
    FRec.Add(Lab6, TH2.Match(L5, 'link Pitch <- Pitch') and not TH2.Match(L5, '\[cast'), 'got: ''' + L5 + '''');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11ConvertLinkCastTest.TearDownFixture;
begin
  FSkip.Free;
  FRec.Free;
end;

procedure TDLT4fs11ConvertLinkCastTest.T1LinkCastCheck(const pId: string);
begin
  if FSkip.Contains(pId) then
    Assert.Pass('SKIP: library db not present -- cases 1/1b/3 need it');
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LinkCastCheck', [LabSample, Lab1, Lab1b, Lab2, Lab3, Lab4, Lab5, Lab6]);
  TDUnitX.RegisterTestFixture(TDLT4fs11ConvertLinkCastTest);

end.
