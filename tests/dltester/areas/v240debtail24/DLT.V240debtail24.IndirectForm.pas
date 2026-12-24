unit DLT.V240debtail24.IndirectForm;

/// <summary>2.4 DEBTAIL24: public-field is silent on a public field of a class that reaches TForm / TFrame / TDataModule
/// through a PROJECT base form (the ancestor chain is walked in the index), and still fires on a plain class.</summary>
/// <remarks>Category v240debtail24. The fixture is indexed into a scratch DB (no library) and linted with --db; the
/// workdir is removed afterwards. The no-index control lives in v230debtriage23 (direct ancestors only).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>public-field ancestor-chain walk.</summary>
  [TestFixture]
  [Category('v240debtail24')]
  TDLV240DebTail24Test = class
  public
    /// <summary>Indirect form, frame and data module descendants are silent; a plain class and a TThread descendant fire.</summary>
    [Test] procedure PublicFieldIndirectForm;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Engine;

const
  L_INDIRECT_FORM = 12; { TDt24Child.Held }
  L_INDIRECT_FRAME = 19; { TDt24FrameKid.Plan }
  L_INDIRECT_MODULE = 26; { TDt24ModKid.Conn }
  L_PLAIN = 31; { TDt24Plain.Held }
  L_THREAD = 36; { TDt24Thread.Stopped }

function Fixture: TArray<string>;
begin
  Result:= [
    'unit Dt24Pf;',
    '',
    'interface',
    '',
    'uses Vcl.Forms, System.Classes;',
    '',
    'type',
    '  TDt24Base = class(TForm)',
    '  end;',
    '  TDt24Child = class(TDt24Base)',
    '  public',
    '    Held: Integer;',
    '  end;',
    '',
    '  TDt24FrameBase = class(TFrame)',
    '  end;',
    '  TDt24FrameKid = class(TDt24FrameBase)',
    '  public',
    '    Plan: Integer;',
    '  end;',
    '',
    '  TDt24ModBase = class(TDataModule)',
    '  end;',
    '  TDt24ModKid = class(TDt24ModBase)',
    '  public',
    '    Conn: Integer;',
    '  end;',
    '',
    '  TDt24Plain = class(TObject)',
    '  public',
    '    Held: Integer; procedure Touch;',
    '  end;',
    '',
    '  TDt24Thread = class(TThread)',
    '  public',
    '    Stopped: Boolean; procedure Touch;',
    '  end;',
    '',
    'implementation',
    '',
    'end.'];
end;

function Has(const pOut: string; pLine: Integer): Boolean;
begin
  Result:= False;
  for var LLine: string in pOut.Split([#10]) do
    if LLine.Contains('Dt24Pf.pas:' + IntToStr(pLine) + ':') and LLine.Contains(' public-field:') then Exit(True);
end;

procedure TDLV240DebTail24Test.PublicFieldIndirectForm;
begin
  var LDir: string:= TDLWorkDir.New('v240debtail24');
  try
    var LSrc: string:= TPath.Combine(LDir, 'src');
    TDirectory.CreateDirectory(LSrc);
    var LFile: string:= TPath.Combine(LSrc, 'Dt24Pf.pas');
    TFile.WriteAllText(LFile, string.Join(#13#10, Fixture) + #13#10, TEncoding.ASCII);
    var LDb: string:= TPath.Combine(LDir, 'dt24.sqlite');
    var LIdx: string:= TDLEngine.Run(['index', LSrc, '--db', LDb, '--library-db', 'none'], LDir).Both;
    var LOut: string:= TDLEngine.Run(['lint', LFile, '--db', LDb, '--library-db', 'none', '--rule', 'public-field'], LDir).Both;
    Assert.IsTrue(Has(LOut, L_PLAIN), 'positive control, plain class: ' + LOut + LIdx);
    Assert.IsTrue(Has(LOut, L_THREAD), 'positive control, TThread: ' + LOut);
    Assert.IsFalse(Has(LOut, L_INDIRECT_FORM), 'form via a project base form: silent: ' + LOut);
    Assert.IsFalse(Has(LOut, L_INDIRECT_FRAME), 'frame via a project base frame: silent: ' + LOut);
    Assert.IsFalse(Has(LOut, L_INDIRECT_MODULE), 'data module via a project base module: silent: ' + LOut);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240DebTail24Test);

end.
