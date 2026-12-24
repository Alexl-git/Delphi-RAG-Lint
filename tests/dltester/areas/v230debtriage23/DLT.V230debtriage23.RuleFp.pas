unit DLT.V230debtriage23.RuleFp;

/// <summary>2.3 DEB triage (lane DEBTRIAGE23): public-field is silent on a public field of a TForm / TFrame / TDataModule
/// descendant (the IDE template's `public` section); locale-sensitive-conversion is silent on a conversion whose only
/// argument is a control's Caption / Text (a UI round trip in the user's own locale). Each keeps firing on its true case.</summary>
/// <remarks>Category v230debtriage23. Every case writes its fixture into its own folder and removes it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DEB triage rule refinements of the 2.3 wave.</summary>
  [TestFixture]
  [Category('v230debtriage23')]
  TDLV230DebTriage23Test = class
  public
    /// <summary>public-field: silent on a form, frame and data module descendant; still fires on a plain class, a thread
    /// and a class whose ancestor only starts with TForm.</summary>
    [Test] procedure PublicFieldFormDescendant;
    /// <summary>locale-sensitive-conversion: silent on StrToFloat(Control.Caption) and (Control.Text); still fires on a
    /// plain string, a non-caption property, a concatenation with a caption, FloatToStr and DateToStr.</summary>
    [Test] procedure LocaleCaptionRoundTrip;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Engine;

const
  { fixture line numbers the assertions name }
  PF_FORM     = 11; { TDt23Form.Saved }
  PF_FRAME    = 16; { TDt23Frame.Plan }
  PF_MODULE   = 21; { TDt23Module.Conn }
  PF_PLAIN    = 26; { TDt23Plain.Held }
  PF_THREAD   = 31; { TDt23Thread.Stopped }
  PF_LOOKALIKE = 36; { TDt23Lookalike(TFormatHelper).Fmt }
  LC_CAPTION  = 12; { StrToFloat(edtAql.Caption) }
  LC_TEXT     = 13; { StrToFloat(pnl.Parent.text) }
  LC_PLAIN    = 14; { StrToFloat(S) }
  LC_NAME     = 15; { StrToFloat(Rec.Name) }
  LC_FLOATTOSTR = 16; { FloatToStr(X) }
  LC_DATETOSTR  = 17; { DateToStr(Now) }
  LC_CONCAT   = 18; { StrToFloat(S + edt.Caption) }

function FixturePf: TArray<string>;
begin
  Result:= [
    'unit Dt23Pf;',
    '',
    'interface',
    '',
    'uses Vcl.Forms, System.Classes;',
    '',
    'type',
    '  TDt23Form = class(TForm)',
    '  public',
    '    { Public declarations }',
    '    Saved: Integer;',
    '  end;',
    '',
    '  TDt23Frame = class(TFrame)',
    '  public',
    '    Plan: Integer;',
    '  end;',
    '',
    '  TDt23Module = class(TDataModule)',
    '  public',
    '    Conn: Integer;',
    '  end;',
    '',
    '  TDt23Plain = class(TObject)',
    '  public',
    '    Held: Integer; procedure Touch;',
    '  end;',
    '',
    '  TDt23Thread = class(TThread)',
    '  public',
    '    Stopped: Boolean; procedure Touch;',
    '  end;',
    '',
    '  TDt23Lookalike = class(TFormatHelper)',
    '  public',
    '    Fmt: Integer; procedure Touch;',
    '  end;',
    '',
    'implementation',
    '',
    'end.'];
end;

function FixtureLc: TArray<string>;
begin
  Result:= [
    'unit Dt23Loc;',
    '',
    'interface',
    '',
    'procedure Run(const S: string; X: Double);',
    '',
    'implementation',
    '',
    'procedure Run(const S: string; X: Double);',
    'var R: Double; T: string;',
    'begin',
    '  R := StrToFloat(edtAql.Caption);',
    '  R := StrToFloat(pnl.Parent.text);',
    '  R := StrToFloat(S);',
    '  R := StrToFloat(Rec.Name);',
    '  T := FloatToStr(X);',
    '  T := DateToStr(Now);',
    '  R := StrToFloat(S + edt.Caption);',
    'end;',
    '',
    'end.'];
end;

/// <summary>Writes pLines as pUnit.pas in a fresh folder and runs `lint` with pExtra; returns the combined output.</summary>
function LintFixture(const pUnit: string; const pLines: TArray<string>; const pExtra: TArray<string>): string;
begin
  var LDir: string:= TDLWorkDir.New('v230debtriage23');
  try
    var LFile: string:= TPath.Combine(LDir, pUnit + '.pas');
    TFile.WriteAllText(LFile, string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
    var LArgs: TArray<string>:= ['lint', LFile];
    Result:= TDLEngine.Run(LArgs + pExtra, LDir).Both;
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

/// <summary>True when pOut holds a finding of pRule at pUnit.pas line pLine.</summary>
function Has(const pOut, pUnit: string; pLine: Integer; const pRule: string): Boolean;
begin
  Result:= False;
  for var LLine: string in pOut.Split([#10]) do
    if LLine.Contains(pUnit + '.pas:' + IntToStr(pLine) + ':') and LLine.Contains(' ' + pRule + ':') then Exit(True);
end;

procedure TDLV230DebTriage23Test.PublicFieldFormDescendant;
begin
  var LOut: string:= LintFixture('Dt23Pf', FixturePf, ['--rule', 'public-field']);
  Assert.IsTrue(Has(LOut, 'Dt23Pf', PF_PLAIN, 'public-field'), 'positive control, plain class: ' + LOut);
  Assert.IsTrue(Has(LOut, 'Dt23Pf', PF_THREAD, 'public-field'), 'positive control, TThread: ' + LOut);
  Assert.IsTrue(Has(LOut, 'Dt23Pf', PF_LOOKALIKE, 'public-field'), 'ancestor TFormatHelper is not TForm: ' + LOut);
  Assert.IsFalse(Has(LOut, 'Dt23Pf', PF_FORM, 'public-field'), 'TForm descendant: silent: ' + LOut);
  Assert.IsFalse(Has(LOut, 'Dt23Pf', PF_FRAME, 'public-field'), 'TFrame descendant: silent: ' + LOut);
  Assert.IsFalse(Has(LOut, 'Dt23Pf', PF_MODULE, 'public-field'), 'TDataModule descendant: silent: ' + LOut);
end;

procedure TDLV230DebTriage23Test.LocaleCaptionRoundTrip;
begin
  var LOut: string:= LintFixture('Dt23Loc', FixtureLc, ['--rule', 'locale-sensitive-conversion']);
  Assert.IsTrue(Has(LOut, 'Dt23Loc', LC_PLAIN, 'locale-sensitive-conversion'), 'positive control, plain string: ' + LOut);
  Assert.IsTrue(Has(LOut, 'Dt23Loc', LC_NAME, 'locale-sensitive-conversion'), 'a non-caption property: ' + LOut);
  Assert.IsTrue(Has(LOut, 'Dt23Loc', LC_FLOATTOSTR, 'locale-sensitive-conversion'), 'FloatToStr: ' + LOut);
  Assert.IsTrue(Has(LOut, 'Dt23Loc', LC_DATETOSTR, 'locale-sensitive-conversion'), 'DateToStr: ' + LOut);
  Assert.IsTrue(Has(LOut, 'Dt23Loc', LC_CONCAT, 'locale-sensitive-conversion'), 'a concatenation with a caption: ' + LOut);
  Assert.IsFalse(Has(LOut, 'Dt23Loc', LC_CAPTION, 'locale-sensitive-conversion'), 'StrToFloat(edt.Caption): silent: ' + LOut);
  Assert.IsFalse(Has(LOut, 'Dt23Loc', LC_TEXT, 'locale-sensitive-conversion'), 'StrToFloat(a.b.text): silent: ' + LOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230DebTriage23Test);

end.
