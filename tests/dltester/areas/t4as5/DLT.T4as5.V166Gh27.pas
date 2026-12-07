unit DLT.T4as5.V166Gh27;

/// <summary>Twin of run_v166_GH27.ps1 (GitHub #27): `hover --qname` on an overloaded routine picks the first overload and names all of them on stderr, `--line` selects one (declaration or implementation line) and `--line 99` exits 1; a plain routine keeps its signature, header and parameter list.</summary>
/// <remarks>Same 12 checks as the runner, in the runner's order; every engine call is spawned. The fixture is the repo folder tests\fixtures\v166\gh27-hover-overload, copied to a scratch folder. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_GH27.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V166Gh27Test = class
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
    procedure T5Gh27Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.Process,
  DLT.T4as5.Common;

// A field of a hover --format json answer as text; empty when absent.
function HoverField(const pOut, pField: string): string;
begin
  Result:= '';
  var J: TJSONValue:= TT45.Json(pOut);
  try
    var V: TJSONValue:= nil;
    if J <> nil then
      V:= J.FindValue(pField);
    if V <> nil then
      Result:= V.Value;
  finally
    J.Free;
  end;
end;

procedure TDLT4as5V166Gh27Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as5gh27');
  try
    var I: TDLProcResult:= TT45.IndexFixture(Fx, 'tests\fixtures\v166\gh27-hover-overload', 'gh27');
    FRec.Add('fixture indexed', I.ExitCode = 0, TT45.Summary(I));
    var R: TDLProcResult:= TT45.Go(Fx, ['hover', '--qname', 'Ov.Put', '--format', 'json', '--db', Fx.Db]);
    var Er: string:= TT45.Err(R);
    FRec.Add('control: Put json without --line = first overload (def_line 3)', (R.ExitCode = 0) and (HoverField(R.StdOut, 'def_line') = '3'),
      'rc=' + IntToStr(R.ExitCode) + ' def_line=' + HoverField(R.StdOut, 'def_line'));
    FRec.Add('Put names its 2 overloads on stderr', TT45.Rx(Er, '2 overloads') and TT45.Rx(Er, '--line'), 'stderr=[' + Er + ']');
    FRec.Add('Put stderr lists both declaration lines', TT45.Rx(Er, '\b3\b') and TT45.Rx(Er, '\b4\b'), 'stderr=[' + Er + ']');
    R:= TT45.Go(Fx, ['hover', '--qname', 'Ov.Put', '--line', '4', '--format', 'json', '--db', Fx.Db]);
    Er:= TT45.Err(R);
    FRec.Add('--line 4 picks the second overload', (R.ExitCode = 0) and (HoverField(R.StdOut, 'def_line') = '4') and TT45.Rx(HoverField(R.StdOut, 'signature'), 'TObject'),
      'rc=' + IntToStr(R.ExitCode) + ' out=' + R.StdOut);
    FRec.Add('--line 4 prints no overload note', not TT45.Rx(Er, 'overloads'), 'stderr=[' + Er + ']');
    R:= TT45.Go(Fx, ['hover', '--qname', 'Ov.Put', '--line', '10', '--format', 'json', '--db', Fx.Db]);
    FRec.Add('--line 10 (implementation line) picks the second overload', (R.ExitCode = 0) and (HoverField(R.StdOut, 'def_line') = '4'), 'rc=' + IntToStr(R.ExitCode) + ' out=' + R.StdOut);
    R:= TT45.Go(Fx, ['hover', '--qname', 'Ov.Put', '--line', '99', '--db', Fx.Db]);
    Er:= TT45.Err(R);
    FRec.Add('--line 99 exits 1 and names the lines', (R.ExitCode = 1) and TT45.Rx(R.StdOut + Er, '3') and TT45.Rx(R.StdOut + Er, '4'),
      'rc=' + IntToStr(R.ExitCode) + ' out=[' + R.StdOut + '] err=[' + Er + ']');
    R:= TT45.Go(Fx, ['hover', '--qname', 'Ov.Twice', '--db', Fx.Db]);
    Er:= TT45.Err(R);
    FRec.Add('plain Twice prints its signature', (R.ExitCode = 0) and TT45.Rx(R.StdOut, TRegEx.Escape('(X: Integer): Integer')), 'out=[' + R.StdOut + ']');
    FRec.Add('control: plain Twice keeps the qname header', TT45.Rx(R.StdOut, '(?m)^Ov\.Twice\s*$'), 'out=[' + R.StdOut + ']');
    FRec.Add('control: Twice prints no overload note', not TT45.Rx(Er, 'overload'), 'stderr=[' + Er + ']');
    R:= TT45.Go(Fx, ['hover', '--qname', 'Ov.Twice', '--format', 'md', '--db', Fx.Db]);
    FRec.Add('control: md Twice lists the parameters', TT45.Rx(R.StdOut, '\*\*Parameters:\*\*'), 'out=[' + R.StdOut + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as5V166Gh27Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V166Gh27Test.T5Gh27Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5Gh27Check', ['fixture indexed', 'control: Put json without --line = first overload (def_line 3)', 'Put names its 2 overloads on stderr', 'Put stderr lists both declaration lines',
    '--line 4 picks the second overload', '--line 4 prints no overload note', '--line 10 (implementation line) picks the second overload', '--line 99 exits 1 and names the lines',
    'plain Twice prints its signature', 'control: plain Twice keeps the qname header', 'control: Twice prints no overload note', 'control: md Twice lists the parameters']);
  TDUnitX.RegisterTestFixture(TDLT4as5V166Gh27Test);

end.
