unit DLT.V210fixgate2.LocaleSinkFix;

/// <summary>locale-sensitive-conversion autofix (2.1 N32): a Format with a float specifier whose text goes into a persistence
/// sink (`.AsString :=`, WriteString, AddPair, SetValue, .Values[..]) gains `, TFormatSettings.Invariant`, as StrToFloat /
/// FloatToStr / StrToCurr / CurrToStr in a sink already did. Before 2.1 the fixer took no Format call (a 168-finding corpus:
/// 0 fixed, 4 of them a Format in a sink).</summary>
/// <remarks>Controls: the same Format assigned to a local (display text, intent unknown) is NOT rewritten, and a FloatToStr
/// in a sink is still rewritten. Ungated (--no-compile-gate): the edit is text-only. Category v210fixgate2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The Format-in-a-sink shape of the locale-sensitive-conversion fixer.</summary>
  [TestFixture]
  [Category('v210fixgate2')]
  TDLV210Fixgate2LocaleSinkTest = class
  strict private
    FFx: TT4e7Fx;
  public
    /// <summary>Creates the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The sink Format and the sink FloatToStr are rewritten; the local Format is left alone.</summary>
    [Test] procedure FormatInSinkIsFixed;
  end;

implementation

uses
  System.SysUtils,
  DLT.T2c4.Common;

const
  UNIT_NAME = 'LocSink.pas';
  SOURCE =
    'unit LocSink;'#13#10 +
    #13#10 +
    'interface'#13#10 +
    #13#10 +
    'uses'#13#10 +
    '  System.SysUtils, Data.DB, System.IniFiles;'#13#10 +
    #13#10 +
    'procedure Store(pF: TField; pIni: TCustomIniFile; pV: Double);'#13#10 +
    #13#10 +
    'implementation'#13#10 +
    #13#10 +
    'procedure Store(pF: TField; pIni: TCustomIniFile; pV: Double);'#13#10 +
    'var'#13#10 +
    '  S: string;'#13#10 +
    'begin'#13#10 +
    '  pF.AsString:= Format(''MMC(A,%9.7f,B)'', [pV]);'#13#10 +
    '  S:= Format(''%.2f'', [pV]);'#13#10 +
    '  pIni.WriteString(''a'', ''v'', FloatToStr(pV));'#13#10 +
    '  if S = '''' then Exit;'#13#10 +
    'end;'#13#10 +
    #13#10 +
    'end.'#13#10;

procedure TDLV210Fixgate2LocaleSinkTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210locsink');
end;

procedure TDLV210Fixgate2LocaleSinkTest.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLV210Fixgate2LocaleSinkTest.FormatInSinkIsFixed;
begin
  FFx.Put(UNIT_NAME, SOURCE);
  var Run: TC4Res:= FFx.Run(['lint', '--in', FFx.P(UNIT_NAME), '--library-db', 'none', '--rule', 'locale-sensitive-conversion',
    '--fix', '--fix-rule', 'locale-sensitive-conversion', '--apply', '--no-backup', '--no-compile-gate']);
  Assert.AreEqual(0, Run.Code, Run.Out);
  var Text: string:= FFx.Text(UNIT_NAME);
  Assert.Contains(Text, 'pF.AsString:= Format(''MMC(A,%9.7f,B)'', [pV], TFormatSettings.Invariant);', 'the sink Format: ' + Text);
  Assert.Contains(Text, 'S:= Format(''%.2f'', [pV]);', 'control: the local Format is left alone');
  Assert.Contains(Text, 'FloatToStr(pV, TFormatSettings.Invariant)', 'control: the sink FloatToStr is still fixed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210Fixgate2LocaleSinkTest);

end.
