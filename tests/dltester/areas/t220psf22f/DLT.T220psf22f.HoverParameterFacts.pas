unit DLT.T220psf22f.HoverParameterFacts;

/// <summary>Twin of run_hover_parameter_facts.ps1: hovering a PARAMETER describes that parameter (kind parameter, signature "const ALineText: string", summary = its own &lt;param&gt; text, not the routine's summary), and the routine's own hover is unchanged (positive control).</summary>
/// <remarks>The runner SKIPped (exit 77) unless the 300 MB drag-lint self-index existed, so it guarded nothing on a clean machine. The twin indexes a copy of src\lint\DRagLint.Lint.ReviewMarker.pas (the unit that declares the subject TReviewMarkers.Parse) into a scratch DB itself. One test per Check of the runner (same ids). Category t220psf22f.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_parameter_facts.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psf22f')]
  TDLT220psf22fHoverParameterFactsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1HoverParameterFactsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.T3s1.Common;

const
  ROUTINE = 'DRagLint.Lint.ReviewMarker.TReviewMarkers.Parse';

function Hover(pFx: TC4Fx; const pDb, pQName: string): TJSONObject;
begin
  Result:= nil;
  var Text: string:= TT3.Go(pFx, ['hover', '--qname', pQName, '--db', pDb, '--format', 'json']).Both;
  var A: Integer:= Pos('{', Text);
  var B: Integer:= Text.LastIndexOf('}') + 1;
  if (A < 1) or (B <= A) then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Copy(Text, A, B - A + 1));
  if V is TJSONObject then
    Result:= TJSONObject(V)
  else
    V.Free;
end;

function Str(pObj: TJSONObject; const pName: string): string;
begin
  Result:= pObj.GetValue<string>(pName, '');
end;

procedure TDLT220psf22fHoverParameterFactsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t220psf22fhov');
  try
    TDirectory.CreateDirectory(Fx.P('src'));
    TFile.Copy(TDLPaths.Repo('src\lint\DRagLint.Lint.ReviewMarker.pas'), Fx.P('src\DRagLint.Lint.ReviewMarker.pas'), True);
    var Db: string:= Fx.P('hov.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);

    var Par: TJSONObject:= Hover(Fx, Db, ROUTINE + '.ALineText');
    var R: TJSONObject:= nil;
    try
      FRec.Add('parameter hover returns a model', Par <> nil);
      if Par <> nil then
      begin
        FRec.Add('kind is parameter', Str(Par, 'kind') = 'parameter', Str(Par, 'kind'));
        FRec.Add('signature carries the const modifier', Str(Par, 'signature') = 'const ALineText: string', Str(Par, 'signature'));
        FRec.Add('summary is the <param> text', Str(Par, 'summary').StartsWith('One source line'), Str(Par, 'summary'));
      end
      else
        FRec.Add('kind is parameter', False, 'no model');
      R:= Hover(Fx, Db, ROUTINE);
      FRec.Add('routine hover returns a model', R <> nil);
      if (Par <> nil) and (R <> nil) then
      begin
        FRec.Add('the routine has a summary of its own', Str(R, 'summary') <> '', Str(R, 'summary'));
        FRec.Add('the parameter summary is NOT the routine summary', Str(Par, 'summary') <> Str(R, 'summary'));
      end;
      if R <> nil then
      begin
        var K: string:= Str(R, 'kind');
        FRec.Add('routine kind is a method', (K = 'method') or (K = 'class method') or (K = 'function') or (K = 'procedure'), K);
        FRec.Add('routine signature is the full one', Str(R, 'signature').Contains('ALineText'), Str(R, 'signature'));
        var Ps: TJSONArray:= R.GetValue('params') as TJSONArray;
        FRec.Add('routine still lists its params', (Ps <> nil) and (Ps.Count >= 1));
      end;
    finally
      Par.Free;
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT220psf22fHoverParameterFactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psf22fHoverParameterFactsTest.T1HoverParameterFactsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HoverParameterFactsCheck', ['parameter hover returns a model', 'kind is parameter', 'signature carries the const modifier', 'summary is the <param> text', 'routine hover returns a model', 'the routine has a summary of its own', 'the parameter summary is NOT the routine summary', 'routine kind is a method', 'routine signature is the full one', 'routine still lists its params']);
  TDUnitX.RegisterTestFixture(TDLT220psf22fHoverParameterFactsTest);

end.
